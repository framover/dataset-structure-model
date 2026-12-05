# regex-zero-length-match

Every pattern of the level is a lookahead, so each one matches with a zero-length match or not at all. A pattern matches when the regular expression matches anywhere in the text, and a match of length zero is a match.

What it checks:

- `excludePatterns: ["^(?!sub-)"]` excludes every name that does not start with `sub-`: `notes/` is unmatched with reason `excluded`, the `sub-` folders are not excluded.
- `matchPattern: "^(?!.*_old$)"` accepts every name that does not end in `_old`: `sub-02_old/` is `no-match`, `sub-01/` and `sub-007/` are subjects.
- `validation.pattern: "^(?!00)"` on `subject_id` passes `01` and fails `007` with `validation-failed`; the record keeps the value.
- The file pattern `^(?!\.)(?=.*\.bin$)` takes `run1.bin` and leaves `.cache.bin` (hidden) and `run1.log` (not `.bin`).

A reader whose regex function reports only matches of non-zero length (MATLAB `regexp` without the `emptymatch` option) excludes nothing, matches no folder, fails every value and finds no file.
