# regex-empty-capture

Three `regex` rules on one folder name. The value of a `regex` rule is the text of the first capture group, or of the whole match when the pattern has no capture group. When that text is empty the rule yields no value, exactly as when the pattern does not match.

What it checks:

- `cohort` is `^sub-\d+(_c\d+)?` with the prefix `_c` stripped. For `sub-01` and `sub-03_c` the pattern matches and the group takes no part in the match: no value, and with no `defaultValue` the record carries `extraction-failed`. `sub-02_c3` yields `3` and `sub-04_c1_w2` yields `1`.
- `suffix` is `^sub-\d+(.*)$`. For `sub-01` the group takes part in the match and captures nothing: no value, so the `defaultValue` `none` applies. The other names yield `_c3`, `_c` and `_c1_w2`.
- `wave` is `(_w\d+)?$` with the prefix `_w` stripped. A name without a `_w` suffix matches at its end with a zero-length match and an absent group: no value, so the `defaultValue` `0` applies. `sub-04_c1_w2` yields `2`.
- A reader does not fall back to the whole match when the pattern has a capture group: `cohort` of `sub-01` is not `sub-01`.

Regex engines report an absent group differently (`None` in Python `re`; in MATLAB `regexp` an empty token, or no token at all when the pattern's only group is absent), and MATLAB cannot tell an absent group from one that captured nothing. The rule is written on the text so that every reader can follow it.
