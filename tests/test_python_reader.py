"""
The Python reference reader: passes every conformance case, and its pieces
behave as the extraction and listing contracts say.
"""
import json

import pytest

from conftest import CONFORMANCE_DIR, REPO_ROOT, minimal_config
from dsm import (Config, ConfigError, ExtractorRegistry, Listing, compare_results, listing, load_config,
                 validate_config, walk)
from dsm.cli import main
from dsm.conformance import FIXTURE_EXTRACTORS, run_case, run_cases
from dsm.extract import apply_slice, coerce, normalize, parse_temporal, value_format_problem, value_format_parts, value_format_regex
from dsm.listing import listing_from_dict, root_from_lines


# --------------------------------------------------------------------------- conformance

def pytest_generate_tests(metafunc):
    if "case_dir" in metafunc.fixturenames:
        dirs = sorted(p for p in CONFORMANCE_DIR.iterdir() if p.is_dir())
        metafunc.parametrize("case_dir", dirs, ids=[d.name for d in dirs])


def test_reader_passes_conformance_case(case_dir):
    result = run_case(case_dir, ExtractorRegistry(FIXTURE_EXTRACTORS))
    assert result.status == "pass", f"{case_dir.name}:\n  " + "\n  ".join(result.diffs)


def test_unregistered_extractor_skips_case_and_flags_records():
    case = CONFORMANCE_DIR / "function-extractor"
    assert run_case(case, ExtractorRegistry()).status == "skip"
    config = load_config(case / "config.json")
    with (case / "listing.json").open() as f:
        result = walk(config, listing_from_dict(json.load(f)), ExtractorRegistry())
    assert result.unresolved_extractors == {"session_number_from_folder_name"}
    sessions = [r for r in result.records if r.entity_type == "session"]
    assert sessions and all(any(i.code == "unresolved-extractor" for i in r.issues) for r in sessions)
    assert all("session_number" not in r.metadata for r in sessions)


# --------------------------------------------------------------------------- extraction contract

@pytest.mark.parametrize("spec,expected", [("0:4", "m110"), ("5:13", "20250510"), (":-4", "m110-20250510-001_raw"),
                                           (":", "m110-20250510-001_raw.tif"), ("-3:", "tif"), ("9:", "0510-001_raw.tif")])
def test_slices_are_python_slices(spec, expected):
    assert apply_slice("m110-20250510-001_raw.tif", spec) == expected


@pytest.mark.parametrize("fmt,text,data_type,expected", [
    ("yyyyMMdd", "20250523", "date", "2025-05-23"),
    ("yyyy_MM_dd", "2025_05_23", "date", "2025-05-23"),
    ("HH_mm_ss", "10_00_00", "time", "10:00:00"),
    ("yyyy-MM-dd'T'HHmmss", "2025-05-23T100000", "datetime", "2025-05-23T10:00:00"),
    ("yyMMdd", "170518", "date", "2017-05-18"),
    # two-digit years fall in 1969-2068
    ("yyMMdd", "690518", "date", "1969-05-18"),
    ("yyMMdd", "680518", "date", "2068-05-18"),
    # MMM is an English three-letter month abbreviation, matched without regard to case
    ("yyyy-MMM-dd", "2020-Nov-04", "date", "2020-11-04"),
    ("yyyy-MMM-dd", "2020-NOV-04", "date", "2020-11-04"),
    ("dd-MMM-yyyy'T'HH-mm-ss", "04-Nov-2020T12-46-06", "datetime", "2020-11-04T12:46:06"),
    ("yyyy-MMM-dd", "2020-nov-04", "date", "2020-11-04"),
    # a one-digit day or month is accepted where no digit can touch the token
    ("dd-MMM-yyyy", "4-Nov-2020", "date", "2020-11-04"),
    ("yyyy-MMM-dd", "2020-Nov-4", "date", "2020-11-04"),
    ("dd-MM-yyyy", "4-11-2020", "date", "2020-11-04"),
])
def test_ldml_formats_parse_to_iso(fmt, text, data_type, expected):
    assert parse_temporal(text, fmt, data_type) == expected


def test_unknown_month_abbreviation_is_no_value():
    assert coerce("2020-Nvo-04", {"dataType": "date"}, {"valueFormat": "yyyy-MMM-dd"}) is None
    assert coerce("2020-November-04", {"dataType": "date"}, {"valueFormat": "yyyy-MMM-dd"}) is None


@pytest.mark.parametrize("fmt, text, data_type", [
    ("yyyyMMdd", "2023115", "date"),            # MM and dd touch a numeric token: two digits each
    ("yyyyMMdd", "202301151", "date"),          # the whole text must match
    ("HHmmss", "1230", "time"),
    ("yyyy-MM-dd", "23-01-15", "date"),         # yyyy is four digits
    ("yyyy-MM-dd", "02023-01-15", "date"),
    ("yyyy-MM-dd", "2023-01-15 ", "date"),      # no surrounding whitespace
    ("yyyy-MM-dd", "2023-01-015", "date"),      # at most two digits
    ("yyyy-MM-dd'T'HHmmss", "2023-01-15t101500", "datetime"),  # a literal is matched exactly
    ("yyyyMMdd", "20230230", "date"),           # a date that does not exist
    ("yyyyMMdd", "20231301", "date"),
    ("HHmmss", "240000", "time"),
    ("HHmmss", "236000", "time"),
    ("HHmmss", "235960", "time"),
    ("yyyyMMdd", "00000101", "date"),           # there is no year 0
    ("yyyyMMdd", "2023\u0661\u0661\u0660\u0665", "date"),    # digits are ASCII digits
])
def test_text_outside_the_value_format_is_no_value(fmt, text, data_type):
    assert coerce(text, {"dataType": data_type}, {"valueFormat": fmt}) is None


def test_value_format_widths_and_defaults():
    assert value_format_regex(value_format_parts("yyyyMMdd")) == "([0-9]{4})([0-9]{2})([0-9]{2})"
    assert value_format_regex(value_format_parts("yyyy-MM-dd")) == "([0-9]{4})\\-([0-9]{1,2})\\-([0-9]{1,2})"
    assert value_format_regex(value_format_parts("dd'T'HHmm")) == "([0-9]{1,2})T([0-9]{2})([0-9]{2})"
    assert value_format_regex(value_format_parts("dd'1'MM")) == "([0-9]{2})1([0-9]{2})"  # a digit in a literal touches both
    assert value_format_regex(value_format_parts("ddMMMyyyy")) == "([0-9]{1,2})([A-Za-z]{3})([0-9]{4})"
    assert value_format_problem("yyyyyy") == "it sets the year more than once"  # yyyy is read before yy
    # a component the format does not set: year 1900, month 1, day 1, 00:00:00
    assert parse_temporal("2025-05", "yyyy-MM", "date") == "2025-05-01"
    assert parse_temporal("0523", "MMdd", "date") == "1900-05-23"
    assert parse_temporal("10", "HH", "time") == "10:00:00"
    assert parse_temporal("20250523", "yyyyMMdd", "datetime") == "2025-05-23T00:00:00"
    assert parse_temporal("2023-1-5", "yyyy-MM-dd", "date") == "2023-01-05"


@pytest.mark.parametrize("fmt, reason", [
    ("yyyy-M-d", "the letter 'M' is not a token"),
    ("yyyyDDD", "the letter 'D' is not a token"),
    ("yyyyMMddTHHmmss", "the letter 'T' is not a token"),
    ("yyyyMMdd'T'HHmmss.SSS", "the letter 'S' is not a token"),
    ("yyyyMMdd hh a", "the letter 'h' is not a token"),
    ("yyyy''MM", "'' holds no text"),
    ("yyyy'MM", "a quote is not closed"),
    ("--", "it holds no token"),
    ("yyyy-yy", "it sets the year more than once"),
    ("MM-MMM", "it sets the month more than once"),
])
def test_value_format_outside_the_portable_subset(fmt, reason):
    assert reason in value_format_problem(fmt)
    doc = minimal_config()
    mapping = doc["dataLocations"][0]["filesystemSource"]["metadataMapping"]
    doc["metadataDefinitions"]["session_date"] = {"name": "session_date", "dataType": "date", "ofEntity": "session"}
    mapping.append({"metadataRef": "session_date", "extraction": {"method": "substring", "pattern": "0:8", "valueFormat": fmt, "entityLayoutLevel": "sessions"}})
    with pytest.raises(ConfigError) as e:
        validate_config(doc)
    assert e.value.code == "reference-integrity" and reason in str(e.value.problems)


def test_portable_value_formats_have_no_problem():
    for fmt in ("yyyyMMdd", "yyyy_MM_dd", "HH_mm_ss", "yyyy-MM-dd'T'HHmmss", "yyMMdd", "yyyy-MMM-dd", "ddMMyy", "yyyy-MM-dd_HHmmss", "HH:mm"):
        assert value_format_problem(fmt) is None


def test_normalize_modes():
    assert normalize("sub-m110", {"normalize": "strip_prefix", "normalizePattern": "sub-"}) == "m110"
    assert normalize("m110.raw", {"normalize": "strip_suffix", "normalizePattern": ".raw"}) == "m110"
    assert normalize("  AB ", {"normalize": "trim"}) == "AB"
    assert normalize("AB", {"normalize": "lowercase"}) == "ab"
    assert normalize("ab", {}) == "ab"


# --------------------------------------------------------------------------- listings

def test_root_from_find_output_infers_directories():
    root = root_from_lines("raw", "main", ["./m110/20250523_baseline/movie.tif", "m110/notes.txt", "", "# comment", "empty/"])
    assert root.entries == ["empty/", "m110/", "m110/20250523_baseline/", "m110/20250523_baseline/movie.tif", "m110/notes.txt"]


def test_listing_adds_missing_ancestors_and_rejects_bad_paths():
    doc = {"roots": [{"dataLocationIdentifier": "raw", "rootStoragePathIdentifier": "main", "entries": ["a/b/c.txt"]}]}
    assert listing_from_dict(doc).roots[0].entries == ["a/", "a/b/", "a/b/c.txt"]
    from dsm import ListingError
    with pytest.raises(ListingError):
        listing_from_dict({"roots": [{"dataLocationIdentifier": "raw", "rootStoragePathIdentifier": "main", "entries": ["../x"]}]})


def test_walk_real_directory(tmp_path):
    (tmp_path / "m110" / "20250523_baseline").mkdir(parents=True)
    (tmp_path / "m110" / "20250523_baseline" / "movie.tif").write_bytes(b"")
    (tmp_path / "temp").mkdir()
    root = listing.root_from_directory("raw", "main", tmp_path)
    config = Config(minimal_config())
    result = walk(config, Listing([root]))
    assert [r.entity_type for r in result.records] == ["subject", "session"]
    assert result.records[1].metadata == {"subject_id": "m110", "session_id": "baseline"}
    assert [u.path for u in result.unmatched] == ["temp/"]


# --------------------------------------------------------------------------- validation

def test_validate_config_reports_codes():
    doc = minimal_config()
    doc["dataLocations"][0]["filesystemSource"]["rootStoragePaths"][0]["isAvailable"] = True
    with pytest.raises(ConfigError) as e:
        validate_config(doc)
    assert e.value.code == "schema-validation"
    doc = minimal_config()
    doc["entityTypes"][0]["identifierRef"] = "missing"
    with pytest.raises(ConfigError) as e:
        validate_config(doc)
    assert e.value.code == "reference-integrity"


def test_draft_blocks_are_rejected_unless_allowed():
    doc = minimal_config()
    doc["dataLocations"][0]["filesystemSource"]["metadataMapping"].append(
        {"metadataRef": "session_id", "extraction": {"method": "sidecar", "filePattern": "*.json", "contentPath": "id"}})
    with pytest.raises(ConfigError) as e:
        validate_config(doc)
    assert e.value.code == "unsupported-draft"
    validate_config(doc, reject_draft=False)


def test_level_is_required_false_is_draft():
    doc = minimal_config()
    doc["dataLocations"][0]["filesystemSource"]["entityLayout"][0]["isRequired"] = False
    with pytest.raises(ConfigError) as e:
        validate_config(doc)
    assert e.value.code == "unsupported-draft"
    validate_config(doc, reject_draft=False)


def test_local_overlay_supplies_preferences(tmp_path):
    doc = minimal_config()
    (tmp_path / "ds.json").write_text(json.dumps(doc))
    (tmp_path / "ds.local.json").write_text(json.dumps({"preferences": {"defaultDataLocationIdentifier": "raw"}}))
    assert load_config(tmp_path / "ds.json").preferences == {"defaultDataLocationIdentifier": "raw"}


# --------------------------------------------------------------------------- comparison rules

def test_compare_is_order_and_message_insensitive():
    with (CONFORMANCE_DIR / "folder-hierarchy-basic" / "expected.json").open() as f:
        expected = json.load(f)
    actual = json.loads(json.dumps(expected))
    actual["records"].reverse()
    for record in actual["records"]:
        for loc in record["locations"]:
            loc["paths"].reverse()
        for issue in record.get("issues", []):
            issue["message"] = "different wording"
    actual["unmatched"].reverse()
    assert compare_results(expected, actual) == []
    actual["records"][0]["metadata"]["subject_id"] = "m999"
    assert compare_results(expected, actual)


# --------------------------------------------------------------------------- command line

def test_cli_validate_and_walk(capsys):
    case = CONFORMANCE_DIR / "raw-processed-matching"
    assert main(["validate", str(case / "config.json")]) == 0
    assert main(["validate", str(CONFORMANCE_DIR / "invalid-schema" / "config.json")]) == 1
    capsys.readouterr()
    assert main(["walk", str(case / "config.json"), str(case / "listing.json"), "--json"]) == 0
    out = json.loads(capsys.readouterr().out)
    with (case / "expected.json").open() as f:
        assert compare_results(json.load(f), out) == []
    assert main(["walk", str(case / "config.json"), str(case / "listing.json")]) == 0
    report = capsys.readouterr().out
    assert "session: 4" in report and "Unmatched: 3" in report


def test_cli_conformance(capsys):
    assert main(["conformance", str(CONFORMANCE_DIR)]) == 0
    out = capsys.readouterr().out
    case_count = sum(1 for p in CONFORMANCE_DIR.iterdir() if p.is_dir())
    assert f"{case_count} passed, 0 failed, 0 skipped" in out


def test_all_cases_run(capsys):
    results = run_cases(CONFORMANCE_DIR)
    assert {r.name for r in results} == {p.name for p in CONFORMANCE_DIR.iterdir() if p.is_dir()}
