# QNum

A big-number library for Roblox incremental games. Stores values as a normalized mantissa/exponent pair so calculations stay accurate well beyond what a regular `number` can represent.

## Installation

Add to your `wally.toml`:

```toml
[dependencies]
QNum = "notiku/qnum@0.3.0"
```

Then run:

```bash
wally install
```

## Usage

```lua
local QNum = require(Path.To.QNum)

local gold = QNum.fromNumber(1500)
local reward = QNum.fromString("2.5e9")

local total = gold + reward
print(total)              --> 2.50B
print(total:Format())     --> 2.50B
print(QNum.toScientific(total)) --> 2.50e9
```

### Precision

A QNum keeps 13 significant digits. Every result is rounded to that, so errors do not add up: adding 1 a thousand times gives exactly 1000.

NaN and infinity throw an error instead of ending up in your data.

### Types

`QNum.QNumValue` is a QNum with operators and methods. `QNum.QNumData` is the plain `{ mantissa, exponent }` table. Every static function accepts both.

The types need Luau's new type solver.

## API

### Constructors

| Function                         | Description                                                      |
| -------------------------------- | ---------------------------------------------------------------- |
| `QNum.new(mantissa?, exponent?)` | Builds a QNum from a mantissa and exponent.                      |
| `QNum.fromNumber(n)`             | Builds a QNum from a regular Roblox number.                      |
| `QNum.fromString(s)`             | Parses plain, scientific (`1.5e9`), or suffix (`2.5B`) notation. |

Suffixes also work with other casing (`2.5b`, `1.5K`) when only one suffix can be meant.

### Arithmetic

`add`, `sub`, `mul`, `div`, `pow` are available as static functions (`QNum.add(a, b)`), as instance methods (`a:Add(b)`), and via metamethods (`a + b`, `a - b`, `a * b`, `a / b`, `a ^ 2`).

Some powers have special rules:

| Power        | Result                                         |
| ------------ | ---------------------------------------------- |
| `0 ^ 0`      | `1`, the same as for regular numbers           |
| `0 ^ -1`     | Error, because it divides by zero              |
| `(-8) ^ 0.5` | Error, because the result is not a real number |

### Comparison

`eq`, `gt`, `lt`, `gte`, `lte` — also wired up to `==`, `<`, `<=`.

### Formatting

| Function                              | Example                       |
| ------------------------------------- | ----------------------------- |
| `QNum.format(value, decimals?)`       | `1.25M`                       |
| `QNum.toScientific(value, decimals?)` | `1.25e6`                      |
| `QNum.withSuffix(value, decimals?)`   | `1.25M`                       |
| `QNum.getSuffix(index)`               | `"k"`, `"M"`, `"B"`, `"T"`, … |
| `QNum.getSuffixIndex(suffix)`         | Inverse of `getSuffix`.       |

`tostring(value)` is equivalent to `QNum.format(value)`.

How `QNum.format` displays a value:

| Value        | Rule                                              | Example                                     |
| ------------ | ------------------------------------------------- | ------------------------------------------- |
| 1000 and up  | Rounded, with a suffix                            | `1250` → `1.25k`, `999999` → `1.00M`        |
| 1 to 1000    | Decimals are dropped                              | `115` → `115`, `12.7` → `12`, `-1.5` → `-1` |
| Below 1      | Decimals are kept, but never rounded up           | `0.25` → `0.25`, `0.999` → `0.99`           |
| Close to 0   | `0` when no digit is left after the decimals      | `0.001` → `0`                               |

### Utility

- `QNum.clone(value)`
- `QNum.normalize(value)`
- `QNum.toNumber(value)` — converts back to a regular number (may overflow for huge values)
- `QNum.zero`, `QNum.one` — frozen, so use `QNum.clone(QNum.zero)` if you need a table you can change
- `QNum.toLeaderboard(value)`, `QNum.fromLeaderboard(score)` — see [Leaderboards](#leaderboards)

## Saving and remotes

DataStores and remotes only keep the plain `{ mantissa, exponent }` table, without operators and methods. The static functions work on it directly:

```lua
data.gold = QNum.add(data.gold, reward)

if QNum.gte(data.gold, price) then
	data.gold = QNum.sub(data.gold, price)
end
```

To use operators and methods again, call `QNum.normalize`:

```lua
local gold = QNum.normalize(data.gold)
print(gold + reward)
```

Data saved with 0.2.1 or older may still contain small rounding errors. `QNum.normalize` removes those too, so call it once after loading.

## Leaderboards

An `OrderedDataStore` only accepts integers. `QNum.toLeaderboard` turns a QNum into an integer that sorts in the same order, and `QNum.fromLeaderboard` turns it back:

```lua
orderedStore:SetAsync(userId, QNum.toLeaderboard(gold))

local gold = QNum.fromLeaderboard(entry.value)
```

Scores keep 10 digits. Everything below 1 (including negative values) becomes 0, and everything from `1e900001` shares the highest score.

## Development

Install the tools with `rokit install`, then run:

```bash
# Tests
luau tests/run.luau

# Strict type check
luau-lsp analyze --platform=standard --flag:LuauSolverV2=true src tests

# Benchmark (add --codegen for native code)
luau -O2 tests/bench.luau
```

## License

See [LICENSE](./LICENSE).
