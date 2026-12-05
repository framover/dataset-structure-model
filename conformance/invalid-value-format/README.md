# invalid-value-format

A config that passes JSON Schema validation and whose `dashed` rule has the `valueFormat` `yyyy-M-d`. A reader must refuse it with error code `reference-integrity` and produce no records.

`M` and `d` are LDML tokens, and MATLAB `datetime` reads them, but they are outside the portable subset (`yyyy`, `yy`, `MM`, `MMM`, `dd`, `HH`, `mm`, `ss`, quoted literals and unquoted non-letters). A reader that passed the format to its language's date parser would give a value in MATLAB and none in Python. The portable spelling is `yyyy-MM-dd`, which accepts one-digit months and days between the dashes.

Refused for the same reason: any other unquoted letter (`yyyyMMddTHHmmss`, `DDD`, `SSS`, `hh a`), an unclosed quote, an empty quote (`''`), a format with no token, and a format that sets one component twice (`yyyy-yy`, `MM-MMM`).
