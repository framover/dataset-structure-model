# value-format-widths

One folder level whose names are `c<digits>_d<date>_t<digits>`, read with three `valueFormat`s: `compact` with `yyyyMMdd`, `dashed` with `yyyy-MM-dd`, `clock` with `HHmmss`. The case fixes how many digits a token takes and that the values must be a date and time that exists. Text that does not fit yields no value, and with no `defaultValue` the record carries `extraction-failed`.

The whole text must match the format. `yyyy` is four digits and `yy` two. `MM`, `dd`, `HH`, `mm` and `ss` are exactly two digits when a digit can stand directly before or after the token, as in `yyyyMMdd`, because nothing else says where the token ends; they are one or two digits when a literal or a month name separates them, as in `yyyy-MM-dd`.

| Folder | `compact` (`yyyyMMdd`) | `dashed` (`yyyy-MM-dd`) | `clock` (`HHmmss`) |
|--------|------------------------|-------------------------|--------------------|
| `c20230115_d2023-1-5_t101500` | 2023-01-15 | 2023-01-05 (one digit between literals) | 10:15:00 |
| `c2023115_d2023-01-15_t1230` | no value: seven digits | 2023-01-15 | no value: four digits |
| `c20230230_d23-01-15_t250000` | no value: 30 February | no value: `yyyy` is four digits | no value: hour 25 |
| `c20231301_d2023-01-015_t235959` | no value: month 13 | no value: three digits for `dd` | 23:59:59 |

The date parsers of the reader languages disagree on every "no value" cell above in one direction or the other (`strptime` reads `2023115` as 5 November, MATLAB `datetime` reads `23-01-15` as the year 23 and carries month 13 into the next year), so a reader matches the text against the format itself and builds the date from the parts.
