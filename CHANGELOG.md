# Changelog

## 0.4.0

### Changed, and visible to players

**Displayed numbers are cut off instead of rounded to the nearest value.** This applies to `QNum.format`, `QNum.toScientific`, `QNum.withSuffix`, `tostring` and `:Format()`.

| Value     | 0.3.0     | 0.4.0     |
| --------- | --------- | --------- |
| `999999`  | `1.00M`   | `999.99k` |
| `1999`    | `2.00k`   | `1.99k`   |
| `1000000` | `1.00M`   | `1.00M`   |
| `1250`    | `1.25k`   | `1.25k`   |
| `12.7`    | `12`      | `12`      |

A player with 999,999 coins used to see `1.00M` and could not buy something for 1M. Below 1000 nothing changes, because 0.3.0 already cut digits off there.

To keep rounding to the nearest value, set it once in a module that the server and every client run:

```lua
QNum.setFormatDefaults({ rounding = "nearest" })
```

Two things differ from 0.3.0 with this option. It also applies below 1000, so `12.7` is `13` and `0.999` is `1.00`. And exact halves always round up, so `6935` is `6.94k`. 0.3.0 rounded some halves up and others down, and showed `6.93k` here.

**Numbers from `1e3003` on are written in scientific notation.** `1.5e3004` was `15.00e3003` and is now `1.50e3004`. `QNum.fromString` reads both.

### Added

- Regular numbers work everywhere a QNum does: `QNum.mul(coins, 2)`, `QNum.gte(coins, 100)`, `coins * 2`, `2 * coins`, `QNum.format(1500)`. Before, these raised "attempt to index number".
- Format options as a table: `decimals`, `smallDecimals`, `trim`, `rounding` (`"down"`, `"up"`, `"nearest"`) and `notation` (`"suffix"`, `"scientific"`). A number still means decimals.
- `QNum.setFormatDefaults(options)` sets the options for every call that does not give its own.
- Maths: `floor`, `ceil`, `round`, `min`, `max`, `clamp`, `abs`, `neg`, `sqrt`, `log10`, `sign`, `isZero`, and `-value`.
- `QNum.restore(data)` gives every QNum inside loaded or received data its operators and methods back.
- `QNum.isQNum(value)`.
- Types `QNum.QNumLike` and `QNum.FormatOptions`.
- A benchmark against other libraries (`benchmarks/compare.luau`), tests on every pull request, and a `QNum.rbxm` model file on each release for people without Wally.

### Faster

Measured with `luau` 0.743 on the same machine, 0.3.0 against 0.4.0:

| Call                             | Native code (servers) | Without (clients) |
| -------------------------------- | --------------------- | ----------------- |
| Add, subtract                    | about 38% faster      | about 17% faster  |
| Multiply                         | about 30% faster      | about 10% faster  |
| Divide                           | about 45% faster      | about 17% faster  |
| `fromNumber`                     | about 28% faster      | about 28% faster  |
| `format` of a number with suffix | about 3.8 times       | about 2.3 times   |

Comparing two QNums takes a few nanoseconds longer than in 0.3.0, because it now checks for regular numbers.

Results of add, subtract, multiply and `pow` are identical to 0.3.0 in 400,000 random cases. Divide, and `fromNumber` for numbers below 1, differ in the 13th digit in about 1 of 25,000 cases, where 0.4.0 is the correctly rounded one.

### Fixed

- Text is rounded with whole numbers, so no value can lose a digit to floating point errors on the way to the screen.
- `QNum.withSuffix` no longer writes `-0.00` for tiny negative numbers.
- Values that are neither a QNum nor a number give a clear error: "QNum expected a QNum or a number, got nil".

### Other changes

- Error messages for NaN, infinity and division by zero no longer start with a script name and line. The text after that is the same.
- `tests/bench.luau` moved to `benchmarks/qnum.luau`.
- The Wally package no longer contains the tests and benchmarks.
- `QNum.fromLeaderboard`, saved data and the leaderboard integers are unchanged. Data saved with 0.3.0 loads as before.

## 0.3.0

- Fixed comparisons with zero and between numbers of different signs.
- Fixed rounding errors that added up, so exact-price purchases always succeed.
- Fixed an endless loop for huge powers.
- Added `QNum.toLeaderboard` and `QNum.fromLeaderboard`.
- Added tests and a benchmark.

## 0.2.1 and earlier

See the [commit history](https://github.com/notiku/qnum/commits/main).
