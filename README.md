# QNum

Big numbers for Roblox incremental games. QNum goes far past the `1e308` limit of regular numbers, stays exact where players notice, and stores every value as a plain `{ mantissa, exponent }` table that you can save and send as it is.

```lua
local QNum = require(ReplicatedStorage.Packages.QNum)

local coins = QNum.fromNumber(1500)
local reward = QNum.fromString("2.5e400")

coins = coins * 2 + reward          -- operators, also with regular numbers
print(coins)                        --> 25.00DTgCe
print(QNum.format(1004))            --> 1.00k
print(QNum.gte(coins, 1000))        --> true
```

## Why QNum

- **Exact where it matters.** Every result is rounded to 13 digits, so errors do not add up. `0.1` added ten times is exactly `1`, and coins that add up to a price are enough to pay it. In [the comparison](#comparison) QNum is the only library that gets both adding tests right.
- **Fast.** The fastest add, multiply, divide, compare and text of the libraries measured below.
- **Safe to save.** A QNum is a plain `{ mantissa, exponent }` table. It goes into a DataStore or through a remote without converting, and every function accepts what comes back.
- **Honest display.** `999,999` shows as `999.99k`, never as `1.00M`, so a player never sees more than they have. Prices can round up instead.
- **Leaderboards included.** One call turns a QNum into an integer for an `OrderedDataStore`.
- **Typed and tested.** Strict Luau types, and tests that anyone can run with one command.

### When you do not need it

- Your numbers stay below about `9e15`: use regular numbers. They are exact up to there and several times faster.
- Your numbers go past `1e9,000,000,000,000,000`: QNum's exponent is a regular number and stops being exact there. Libraries such as EternityNum or AlyaNum go further, at a lower speed.

## Installation

### With Wally

```toml
[dependencies]
QNum = "notiku/qnum@0.4.0"
```

```bash
wally install
```

Wally's link files do not pass on types by themselves. To get `QNum.QNumValue` and the other types in your editor, run [wally-package-types](https://github.com/JohnnyMorganz/wally-package-types) after each install:

```bash
rojo sourcemap default.project.json --output sourcemap.json
wally-package-types --sourcemap sourcemap.json Packages/
```

### Without Wally

Download `QNum.rbxm` from the [latest release](https://github.com/notiku/qnum/releases/latest) and drag it into `ReplicatedStorage` in Roblox Studio.

## Creating numbers

| Function                         | Example                                                     |
| -------------------------------- | ----------------------------------------------------------- |
| `QNum.fromNumber(n)`             | `QNum.fromNumber(1500)`                                     |
| `QNum.fromString(s)`             | `"1500"`, `"2.5e400"`, `"2.5B"`, `"1.5k"`                   |
| `QNum.new(mantissa?, exponent?)` | `QNum.new(1.5, 400)` is `1.5e400`                           |
| `QNum.zero`, `QNum.one`          | Frozen. Use `QNum.clone(QNum.zero)` for a table you change. |

Suffixes also work with other casing (`2.5b`, `1.5K`) when only one suffix can be meant.

NaN and infinity throw an error instead of ending up in your data.

## Arithmetic

`add`, `sub`, `mul`, `div` and `pow` exist as functions, operators and methods. Each value can be a QNum, plain `{ mantissa, exponent }` data or a regular number.

```lua
QNum.add(coins, reward)     coins + reward     coins:Add(reward)
QNum.mul(coins, 2)          coins * 2          coins:Mul(2)
QNum.pow(coins, 0.5)        coins ^ 0.5        coins:Pow(0.5)
```

Every function returns a new QNum and leaves its inputs alone.

Some powers have special rules:

| Power        | Result                                         |
| ------------ | ---------------------------------------------- |
| `0 ^ 0`      | `1`, the same as for regular numbers           |
| `0 ^ -1`     | Error, because it divides by zero              |
| `(-8) ^ 0.5` | Error, because the result is not a real number |

## Comparing

`eq`, `gt`, `lt`, `gte` and `lte`, also as `==`, `<`, `<=`, `>` and `>=` between two QNums.

```lua
if QNum.gte(coins, price) then ... end
if coins >= price then ... end
```

Luau only lets operators compare two values of the same kind. With a regular number, use the functions:

```lua
QNum.gte(coins, 100)   -- works
coins >= 100           -- error: attempt to compare number <= table
coins == 100           -- always false, without an error
```

## Maths

| Function                           | Result                                                |
| ---------------------------------- | ----------------------------------------------------- |
| `QNum.floor(v)`, `QNum.ceil(v)`    | Whole number below or above: `2.7` → `2`, `2.1` → `3` |
| `QNum.round(v)`                    | Nearest whole number: `2.5` → `3`, `-2.5` → `-3`      |
| `QNum.min(a, b)`, `QNum.max(a, b)` | The smaller or larger value                           |
| `QNum.clamp(v, low, high)`         | `v`, but not below `low` and not above `high`         |
| `QNum.abs(v)`, `QNum.neg(v)`, `-v` | Without sign, and with the opposite sign              |
| `QNum.sqrt(v)`                     | Square root                                           |
| `QNum.log10(v)`                    | Regular number: `1e400` → `400`                       |
| `QNum.sign(v)`                     | Regular number: `-1`, `0` or `1`                      |
| `QNum.isZero(v)`                   | `true` or `false`                                     |
| `QNum.toNumber(v)`                 | Regular number. Becomes `inf` above about `1.8e308`.  |

## Formatting

```lua
QNum.format(value)             -- 1.25M
QNum.toScientific(value)       -- 1.25e6
QNum.withSuffix(value)         -- 1.25M, and 5.00 instead of 5
tostring(value)                -- the same as QNum.format(value)
```

How `QNum.format` displays a value:

| Value         | Rule                               | Example                                          |
| ------------- | ---------------------------------- | ------------------------------------------------ |
| 1000 and up   | Suffix and two decimals            | `1250` → `1.25k`, `999999` → `999.99k`           |
| 1 to 1000     | Decimals are dropped               | `115` → `115`, `12.7` → `12`, `-1.5` → `-1`      |
| Below 1       | Two decimals                       | `0.25` → `0.25`, `0.999` → `0.99`, `0.001` → `0` |
| From `1e3003` | Scientific, the named suffixes end | `1.5e3004` → `1.50e3004`                         |

Digits are cut off, not rounded, so the text never shows more than the value.

### Options

Pass a table as the second argument to change this. A number is the short form of `{ decimals = number }`.

| Option          | Values                        | Default                                          |
| --------------- | ----------------------------- | ------------------------------------------------ |
| `decimals`      | `0` and up                    | `2`. Decimals next to a suffix, and below 1.     |
| `smallDecimals` | `0` and up                    | Decimals below 1000. Unset: see the table above. |
| `trim`          | `true`, `false`               | `false`. `true` drops zeros at the end.          |
| `rounding`      | `"down"`, `"up"`, `"nearest"` | `"down"`                                         |
| `notation`      | `"suffix"`, `"scientific"`    | `"suffix"`. Applies from 1000 on.                |

```lua
QNum.format(60000, { trim = true })                   -- 60k        instead of 60.00k
QNum.format(12.7, { smallDecimals = 1 })              -- 12.7       instead of 12
QNum.format(1004, { rounding = "up" })                -- 1.01k      a price never looks cheaper than it is
QNum.format(999999, { rounding = "nearest" })         -- 1.00M
QNum.format(1250000, { notation = "scientific" })     -- 1.25e6
QNum.format(1250000, 1)                               -- 1.2M
```

`"down"` cuts digits off and `"up"` rounds away from zero, also for negative numbers: `-1004` is `-1.00k` rounded down and `-1.01k` rounded up.

To use the same options everywhere, set them once. The server and each client have their own defaults, so a shared module is a good place for this:

```lua
QNum.setFormatDefaults({ trim = true })

print(QNum.format(60000))   -- 60k
print(tostring(coins))      -- uses the defaults too
```

`QNum.setFormatDefaults({})` goes back to the built-in ones.

`QNum.getSuffix(index)` and `QNum.getSuffixIndex(suffix)` convert between a suffix and its index (`1` ↔ `"k"`, `2` ↔ `"M"`, …) for your own display code.

## Saving and remotes

DataStores and remotes keep the plain `{ mantissa, exponent }` table and drop operators and methods. You do not have to convert anything to save a QNum:

```lua
profile.coins = coins
dataStore:SetAsync(key, profile)
```

After loading, pick one of two ways.

**Use the functions.** They accept plain data, so nothing else is needed:

```lua
profile.coins = QNum.add(profile.coins, reward)

if QNum.gte(profile.coins, price) then
	profile.coins = QNum.sub(profile.coins, price)
end
```

**Or restore once**, and use operators and methods again:

```lua
local profile = QNum.restore(dataStore:GetAsync(key))

profile.coins += reward
print(profile.coins:Format())
```

`QNum.restore` finds every QNum inside a table, also in nested tables, and gives it its operators back. It changes the tables in place, returns the same table, and leaves everything else alone. It works the same for data that arrives through a remote.

Without `restore`, operators on loaded values are a trap: `a + b` and `a < b` raise an error, and `a == b` is `false` without one.

`QNum.isQNum(value)` tells you whether a value is a QNum or plain QNum data.

## Leaderboards

An `OrderedDataStore` only accepts integers. `QNum.toLeaderboard` turns a QNum into an integer that sorts in the same order, and `QNum.fromLeaderboard` turns it back:

```lua
orderedStore:SetAsync(userId, QNum.toLeaderboard(coins))

local coins = QNum.fromLeaderboard(entry.value)
```

Scores keep 10 digits. Everything below 1 (including negative values) becomes 0, and everything from `1e900001` shares the highest score.

For the player list, use a `StringValue` in `leaderstats`, because an `IntValue` stops at about `9.2e18`:

```lua
local shown = Instance.new("StringValue")
shown.Name = "Coins"
shown.Value = QNum.format(coins)
shown.Parent = leaderstats
```

## Types

| Type                 | Meaning                                                          |
| -------------------- | ---------------------------------------------------------------- |
| `QNum.QNumValue`     | A QNum with operators and methods. What the functions return.    |
| `QNum.QNumData`      | The plain `{ mantissa, exponent }` table. Use it for saved data. |
| `QNum.QNumLike`      | `QNumData` or a regular number. What the functions accept.       |
| `QNum.FormatOptions` | The options of `QNum.format`.                                    |

A `QNumValue` can be stored wherever `QNumData` is expected.

The types need Luau's new type solver. The old solver cannot treat a table with operators as plain data, so there a `QNumValue` is untyped.

## Limits

- 13 significant digits. A regular number has 15 to 17, so QNum is slightly less precise for a single calculation and more reliable for running totals.
- Exponents are exact up to about `9e15`, which is `1e9,000,000,000,000,000`.
- Named suffixes end at `1e3003`. Larger numbers are written in scientific notation.

## Comparison

The same test for each library, measured with `luau` 0.743 on an Apple M4 that was busy with other work. Read the rows against each other, and against the plain number in the first row. Nanoseconds per call, lower is better.

With native code, as on Roblox servers:

| Library                    | From a number |  Add | Multiply | Divide | Compare | To text |
| -------------------------- | ------------: | ---: | -------: | -----: | ------: | ------: |
| Plain number               |            19 |   20 |       20 |     20 |      20 |     946 |
| **QNum 0.4.0**             |           100 |   84 |       64 |     67 |      40 |     115 |
| SerikaNum 1.6.1 (OnoeNum)  |            86 |  145 |      116 |    133 |      72 |     392 |
| InfiniteMath Revised 1.0.5 |            93 |  157 |      129 |    130 |     103 |     175 |
| AlyaNum 1.3.1              |            93 |  288 |      191 |    220 |      73 |     461 |
| InfiniteMath 1.3.10        |           596 |  554 |      522 |    576 |     395 |     301 |
| EternityNum 2              |           237 | 1157 |     1118 |   2587 |     874 |    2599 |

Without native code, as on Roblox clients:

| Library                    | From a number |  Add | Multiply | Divide | Compare | To text |
| -------------------------- | ------------: | ---: | -------: | -----: | ------: | ------: |
| Plain number               |            22 |   27 |       24 |     26 |      26 |     863 |
| **QNum 0.4.0**             |           197 |  260 |      179 |    220 |     108 |     259 |
| SerikaNum 1.6.1 (OnoeNum)  |           122 |  266 |      216 |    241 |     181 |     584 |
| InfiniteMath Revised 1.0.5 |           250 |  269 |      236 |    243 |     210 |     285 |
| AlyaNum 1.3.1              |           170 |  309 |      199 |    304 |     201 |     412 |
| InfiniteMath 1.3.10        |           653 |  934 |      875 |    899 |     660 |     417 |
| EternityNum 2              |           331 | 1968 |     1743 |   4005 |    1368 |    3444 |

QNum uses its functions here (`QNum.add(a, b)`). Its operators (`a + b`) take about 20 ns more. The plain number's text is `string.format("%.2f")`.

What the same run shows about results:

| Library                    | `0.1` added 10 times is `1` | `1` added 1000 times is `1000` | `999999` as text |
| -------------------------- | --------------------------- | ------------------------------ | ---------------- |
| Plain number               | no                          | yes                            |                  |
| **QNum 0.4.0**             | yes                         | yes                            | `999.99k`        |
| SerikaNum 1.6.1 (OnoeNum)  | yes                         | no                             | `1000K`          |
| InfiniteMath Revised 1.0.5 | yes                         | no                             | `999.99K`        |
| AlyaNum 1.3.1              | no                          | yes                            | `1M`             |
| InfiniteMath 1.3.10        | no                          | no                             | `999.99K`        |
| EternityNum 2              | no                          | yes                            | `999.99k`        |

Where QNum is not ahead:

- Turning a regular number into a QNum is a little slower than in SerikaNum, and on clients clearly slower.
- Without native code, adding is about level with SerikaNum and InfiniteMath Revised.
- EternityNum and AlyaNum hold far larger numbers. See [When you do not need it](#when-you-do-not-need-it).
- Libraries that are only in the Creator Store, such as Quicknum and GammaNum, are not in this test.

Run it yourself:

```bash
sh benchmarks/fetch.sh
luau -O2 --codegen benchmarks/compare.luau
```

`fetch.sh` downloads the other libraries at fixed commits into `benchmarks/libs`. See [benchmarks/compare.luau](./benchmarks/compare.luau) for what exactly is measured.

## Moving from another library

Saved data only needs converting once, when it is loaded.

**SerikaNum (OnoeNum)** saves the same `{ mantissa, exponent }` table. `QNum.restore(data)` or `QNum.normalize(value)` is all it takes.

**InfiniteMath** saves `{ first, second }`, which are mantissa and exponent:

```lua
local coins = QNum.new(saved.first, saved.second)
```

**EternityNum** saves `{ Sign, Layer, Exp }`. Layers 0 and 1 fit into a QNum, and that covers everything up to `1e9,000,000,000,000,000`:

```lua
local function fromEternityNum(saved)
	if saved.Layer == 0 then
		return QNum.fromNumber(saved.Sign * saved.Exp)
	elseif saved.Layer == 1 then
		return QNum.new(saved.Sign, saved.Exp)
	end

	error("This number is too large for QNum")
end
```

**Any other library**: write the number as text in scientific notation, such as `"1.5e400"`, and read it with `QNum.fromString`.

In your code, most calls map one to one:

| Other libraries                          | QNum                                        |
| ---------------------------------------- | ------------------------------------------- |
| `Lib.new(5)`                             | `QNum.fromNumber(5)`, or just `5` in a call |
| `a + b`, `a * b`, `a < b`                | The same                                    |
| `a:GetSuffix()`, `EN.short(a)`           | `QNum.format(a)` or `tostring(a)`           |
| `a:ConvertForLeaderboards()`, `lbencode` | `QNum.toLeaderboard(a)`                     |

## Development

Install the tools with `rokit install`, then run:

```bash
# Tests
luau tests/run.luau

# Strict type check
luau-lsp analyze --platform=standard --flag:LuauSolverV2=true src tests benchmarks/qnum.luau

# QNum's own benchmark (add --codegen for native code)
luau -O2 benchmarks/qnum.luau

# The model file for people without Wally
rojo build default.project.json --output QNum.rbxm
```

Tests and type check also run on every pull request.

See [CHANGELOG.md](./CHANGELOG.md) for what changed in each version.

## License

See [LICENSE](./LICENSE).
