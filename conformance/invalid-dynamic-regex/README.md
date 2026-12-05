# invalid-dynamic-regex

A config that passes JSON Schema validation and whose `excludePatterns` entry is `^tmp(?@pause(0))`. A reader must refuse it with error code `reference-integrity` and produce no records.

MATLAB `regexp` treats `(??expr)`, `(??@cmd)` and `(?@cmd)` as dynamic expressions: it evaluates `expr` as a nested expression and runs `cmd` as a MATLAB command, and it has no option that turns this off. A config is data and must not be able to run code in a reader, so a pattern that contains `(??` or `(?@` with an unescaped parenthesis is outside the portable subset in every pattern field: `matchPattern`, `excludePatterns`, a file pattern, `validation.pattern` and a `regex` extraction rule. Every reader refuses it, including readers whose regex engine would only report a syntax error, so that a config accepted by one reader is safe in all of them.

The command in this fixture, `pause(0)`, does nothing; a MATLAB reader that lacks the check runs it without effect.
