"""The extraction contract: evaluate metadataMapping rules on one entity path."""
import datetime as dt
import re
from typing import Any, Callable, Dict, List, Optional, Set, Tuple

from .config import TOKEN, Config

TEMPORAL = ("date", "time", "datetime")
MONTH_ABBREVIATIONS = ("Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec")
# The portable valueFormat tokens and the component each one sets; tried longest first, so that
# yyyy is read before yy and MMM before MM.
VALUE_FORMAT_TOKENS = {"yyyy": "year", "MMM": "month", "yy": "year", "MM": "month", "dd": "day",
                       "HH": "hour", "mm": "minute", "ss": "second"}


def value_format_parts(fmt: str) -> List[Tuple[str, str]]:
    """Split a valueFormat into ("token", name) and ("literal", text) parts, in order.

    Raises ValueError, with the reason, for a format outside the portable subset: a letter that is
    not a token and not quoted, an unclosed or empty quote, no token at all, or two tokens for one
    component.
    """
    parts, i = [], 0
    while i < len(fmt):
        if fmt[i] == "'":
            end = fmt.find("'", i + 1)
            if end == -1:
                raise ValueError("a quote is not closed")
            if end == i + 1:
                raise ValueError("'' holds no text")
            parts.append(("literal", fmt[i + 1:end]))
            i = end + 1
            continue
        for token in VALUE_FORMAT_TOKENS:
            if fmt.startswith(token, i):
                parts.append(("token", token))
                i += len(token)
                break
        else:
            if fmt[i].isascii() and fmt[i].isalpha():
                raise ValueError(f"the letter '{fmt[i]}' is not a token; put literal letters in single quotes")
            parts.append(("literal", fmt[i]))
            i += 1
    components = [VALUE_FORMAT_TOKENS[text] for kind, text in parts if kind == "token"]
    if not components:
        raise ValueError("it holds no token")
    repeated = sorted({c for c in components if components.count(c) > 1})
    if repeated:
        raise ValueError(f"it sets the {repeated[0]} more than once")
    return parts


def value_format_problem(fmt: str) -> Optional[str]:
    """Why a valueFormat is outside the portable subset, or None when it is inside."""
    try:
        value_format_parts(fmt)
    except ValueError as error:
        return str(error)
    return None


def value_format_regex(parts: List[Tuple[str, str]]) -> str:
    """The regular expression the whole text must match, one group per token.

    yyyy is four digits, yy two, MMM three letters. A two-letter numeric token is exactly two
    digits when a digit can stand directly before or after it (another numeric token, or a digit in
    a literal), because nothing else says where it ends. Otherwise it is one or two digits.
    """
    def digit_next_to(index: int, side: int) -> bool:
        neighbour = index + side
        if not 0 <= neighbour < len(parts):
            return False
        kind, text = parts[neighbour]
        if kind == "token":
            return text != "MMM"
        return (text[0] if side == 1 else text[-1]).isdigit()

    out = []
    for index, (kind, text) in enumerate(parts):
        if kind == "literal":
            out.append(re.escape(text))
        elif text == "yyyy":
            out.append("([0-9]{4})")
        elif text == "yy":
            out.append("([0-9]{2})")
        elif text == "MMM":
            out.append("([A-Za-z]{3})")
        elif digit_next_to(index, -1) or digit_next_to(index, 1):
            out.append("([0-9]{2})")
        else:
            out.append("([0-9]{1,2})")
    return "".join(out)


def parse_temporal(text: str, fmt: str, data_type: str) -> str:
    """Parse text with a valueFormat and return the ISO 8601 string for the data type.

    The whole text must match the format. A component the format does not set is year 1900,
    month 1, day 1, 00:00:00. A two-digit year lies in 1969-2068. Month names are the English
    three-letter abbreviations, in any letter case. Raises ValueError when the format is not
    portable, the text does not match, or the values are not a date and time that exists.
    """
    parts = value_format_parts(fmt)
    match = re.fullmatch(value_format_regex(parts), text)
    if match is None:
        raise ValueError(f"{text!r} does not match the format {fmt!r}")
    fields = {"year": 1900, "month": 1, "day": 1, "hour": 0, "minute": 0, "second": 0}
    tokens = [name for kind, name in parts if kind == "token"]
    for token, raw in zip(tokens, match.groups()):
        if token == "MMM":
            name = raw.capitalize()
            if name not in MONTH_ABBREVIATIONS:
                raise ValueError(f"{raw!r} is not an English month abbreviation")
            value = MONTH_ABBREVIATIONS.index(name) + 1
        elif token == "yy":
            value = int(raw) + (1900 if int(raw) >= 69 else 2000)
        else:
            value = int(raw)
        fields[VALUE_FORMAT_TOKENS[token]] = value
    parsed = dt.datetime(**fields)
    if data_type == "date":
        return parsed.date().isoformat()
    if data_type == "time":
        return parsed.time().isoformat()
    return parsed.isoformat()


class ExtractorRegistry:
    """Implementations of `function` extraction rules, keyed by extractorFunction."""

    def __init__(self, extractors: Optional[Dict[str, Callable]] = None):
        self._functions: Dict[str, Callable] = dict(extractors or {})

    def register(self, key: str, function: Optional[Callable] = None):
        if function is None:  # decorator form
            def decorator(fn):
                self._functions[key] = fn
                return fn
            return decorator
        self._functions[key] = function
        return function

    def get(self, key: str) -> Optional[Callable]:
        return self._functions.get(key)

    def __contains__(self, key: str) -> bool:
        return key in self._functions

    def keys(self):
        return sorted(self._functions)


def apply_slice(text: str, spec: str) -> str:
    start, stop = spec.split(":")
    return text[(int(start) if start else None):(int(stop) if stop else None)]


def normalize(value: str, rule: dict) -> str:
    mode = rule.get("normalize", "none")
    arg = rule.get("normalizePattern", "")
    if mode == "lowercase":
        return value.lower()
    if mode == "uppercase":
        return value.upper()
    if mode == "trim":
        return value.strip()
    if mode == "strip_prefix":
        return value[len(arg):] if arg and value.startswith(arg) else value
    if mode == "strip_suffix":
        return value[:-len(arg)] if arg and value.endswith(arg) else value
    return value


def coerce(value: Any, definition: dict, rule: dict) -> Any:
    """Type a raw extracted value per the definition's dataType. None when it cannot be typed."""
    data_type = definition.get("dataType", "string")
    try:
        if data_type in TEMPORAL:
            if isinstance(value, str) and rule.get("valueFormat"):
                return parse_temporal(value, rule["valueFormat"], data_type)
            return value
        if data_type == "integer":
            return int(value)
        if data_type == "number":
            return float(value)
        if data_type == "boolean":
            return value if isinstance(value, bool) else str(value).strip().lower() in ("true", "1", "yes")
        return value
    except (ValueError, TypeError):
        return None


def format_token(value: Any) -> str:
    return str(value)


def validate_value(value: Any, definition: dict) -> Optional[str]:
    """A problem description when the value violates the definition's validation, else None."""
    rules = definition.get("validation")
    if not rules:
        return None
    if "enum" in rules and value not in rules["enum"]:
        return f"{value!r} is not one of {rules['enum']}"
    if isinstance(value, str):
        if "pattern" in rules and re.search(rules["pattern"], value) is None:
            return f"{value!r} does not match {rules['pattern']!r}"
        if "minLength" in rules and len(value) < rules["minLength"]:
            return f"{value!r} is shorter than {rules['minLength']}"
        if "maxLength" in rules and len(value) > rules["maxLength"]:
            return f"{value!r} is longer than {rules['maxLength']}"
    if isinstance(value, (int, float)) and not isinstance(value, bool):
        if "minimum" in rules and value < rules["minimum"]:
            return f"{value} is below {rules['minimum']}"
        if "maximum" in rules and value > rules["maximum"]:
            return f"{value} is above {rules['maximum']}"
    return None


def level_name_for(rule: dict, level_names: List[str]) -> Optional[str]:
    ref = rule.get("entityLayoutLevel")
    if ref is None:
        return None
    return level_names[ref] if isinstance(ref, int) else ref


def component_for(rule: dict, level_names: List[str], rel_path: str) -> Optional[str]:
    """The path component a rule reads: a level's component, or the whole relative path."""
    ref = rule.get("entityLayoutLevel")
    if ref is None:
        return rel_path.rstrip("/")
    parts = rel_path.rstrip("/").split("/")
    index = ref if isinstance(ref, int) else level_names.index(ref)
    return parts[index] if index < len(parts) else None


def evaluate_fields(config: Config, loc_id: str, rel_path: str, entity_type: str, seed: Dict[str, Any],
                    registry: ExtractorRegistry, full_path: str) -> Tuple[Dict[str, Any], Set[str]]:
    """Evaluate every rule for fields of entity_type in one location on one path.

    Returns (values, unresolved): values maps each mapped field to its value or
    None; unresolved holds registry keys of function rules with no implementation.
    Templates are evaluated after the own-type fields they reference; ancestor
    identity comes in through seed.
    """
    level_names = config.level_names(loc_id)
    rules = config.rules_for(loc_id, entity_type)
    values: Dict[str, Any] = {}
    known = dict(seed)
    unresolved: Set[str] = set()
    pending = list(rules)
    pending_refs = {item["metadataRef"] for item in rules}
    while pending:
        progressed = False
        for item in list(pending):
            ref, rule = item["metadataRef"], item["extraction"]
            if rule["method"] == "template":
                deps = [t for t in TOKEN.findall(rule["pattern"]) if t in pending_refs and t != ref]
                if deps:
                    continue
            value = _evaluate(rule, config.definitions[ref], level_names, rel_path, known,
                              registry, full_path, loc_id, unresolved)
            values[ref] = value
            if value is not None:
                known[ref] = value
            pending.remove(item)
            pending_refs.discard(ref)
            progressed = True
        if not progressed:  # a dependency cycle; validation rejects these, so this is defensive
            for item in pending:
                values[item["metadataRef"]] = None
            break
    return values, unresolved


def _evaluate(rule, definition, level_names, rel_path, known, registry, full_path, loc_id, unresolved):
    method = rule["method"]
    if method == "fixed":
        return coerce(rule["value"], definition, rule)
    if method == "function":
        key = rule["extractorFunction"]
        function = registry.get(key)
        if function is None:
            unresolved.add(key)
            return None
        raw = function(full_path, level_name_for(rule, level_names), loc_id)
        return None if raw is None else coerce(raw, definition, rule)
    if method == "template":
        try:
            raw = TOKEN.sub(lambda m: format_token(known[m.group(1)]), rule["pattern"])
        except KeyError:
            return None
    elif method == "sidecar":  # DRAFT: not implemented by this reader
        unresolved.add("sidecar")
        return None
    else:
        component = component_for(rule, level_names, rel_path)
        if component is None:
            return None
        if method == "substring":
            raw = apply_slice(component, rule["pattern"])
        else:
            match = re.search(rule["pattern"], component)
            if match is None:
                return None
            raw = match.group(1) if match.groups() else match.group(0)
    if isinstance(raw, str):
        raw = normalize(raw, rule)
    return coerce(raw, definition, rule)
