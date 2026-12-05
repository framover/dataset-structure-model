# invalid-nested-capture-group

A config that passes JSON Schema validation and whose `cohort` rule is `^sub-\d+(?:_c(\d+))?`: its first capture group sits inside the non-capturing group `(?:…)`. A reader must refuse it with error code `reference-integrity` and produce no records.

The first capture group of a `regex` rule must not be inside another group, capturing or not. Python `re` numbers a nested group and returns its text (`3` for `sub-02_c3`); MATLAB `regexp` returns a token only for a group that is not nested, so the same rule would give a different value in each reader. The portable spelling keeps the group at the top level: `^sub-\d+(_c\d+)?` with `normalize: strip_prefix`, or a second rule `_c(\d+)`.
