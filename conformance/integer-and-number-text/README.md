# integer-and-number-text

One folder level whose names are `<run>@<gain>`. `run` is an `integer` field read from the text before `@`, `gain` a `number` field read from the text after it. The case fixes which text is an integer and which is a number; text that is neither yields no value, and with no `defaultValue` the record carries `extraction-failed`.

Integer text is an optional sign and ASCII digits, and the value lies within ±(2^53 − 1). Number text is an optional sign, digits with an optional fraction (or a fraction alone), and an optional exponent.

| Folder | `run` | `gain` |
|--------|-------|--------|
| `007@1.5` | 7 (leading zeros are digits) | 1.5 |
| `+5@+2.50E-1` | 5 | 0.25 |
| `-3@-2` | -3 | -2 |
| `12@1,5` | 12 | no value: a comma is not part of a number |
| `8@8.` | 8 | no value: a fraction needs a digit |
| `1e3@1e3` | no value: an exponent is not integer text | 1000 |
| `3.0@.5` | no value: a fraction is not integer text | 0.5 |
| `1_000@1_0` | no value | no value: no digit separators |
| `0x10@0x10` | no value | no value: no hexadecimal |
| `1,000@nan` | no value | no value: `nan` is not a number |
| `9007199254740991@inf` | 9007199254740991, the largest integer | no value: `inf` is not a number |
| `9007199254740992@Infinity` | no value: outside ±(2^53 − 1) | no value |
| `12345678901234567890@3i` | no value | no value |

The conversion functions of the two reader languages accept different text (`int("1_000")` is 1000 in Python, `str2double("1,5")` is 15 in MATLAB), and a MATLAB double holds integers exactly only up to 2^53. A reader therefore tests the text against the grammar before converting it.
