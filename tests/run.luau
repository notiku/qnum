--!strict
-- Run with: luau tests/run.luau
-- Run only the tests whose name contains some text: luau tests/run.luau -a "pow"

local QNum = require("../src")

type QNumData = { mantissa: number, exponent: number }

local filter: string? = ...
local passed, failed = 0, 0

local function test(name: string, run: () -> ())
	if filter and not string.find(name, filter, 1, true) then
		return
	end

	local ok, message = pcall(run)

	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		print(`FAIL  {name}\n      {message}`)
	end
end

local function expect(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {expected}, got {actual}`, 2)
	end
end

local function expectParts(value: QNumData, mantissa: number, exponent: number)
	if value.mantissa ~= mantissa or value.exponent ~= exponent then
		error(`expected {mantissa}e{exponent}, got {value.mantissa}e{value.exponent}`, 2)
	end
end

local function expectError(text: string, run: () -> ...any)
	local ok, message = pcall(run)

	if ok or not string.find(tostring(message), text, 1, true) then
		error(`expected an error with "{text}", got {if ok then "no error" else message}`, 2)
	end
end

local function isClose(actual: number, expected: number, tolerance: number): boolean
	return math.abs(actual - expected) <= math.abs(expected) * tolerance
end

local n = QNum.fromNumber
local random = 12345

-- Repeatable random numbers from 0 to 1, so a failure can be reproduced.
local function nextRandom(): number
	random = (random * 1103515245 + 12345) % 2147483648
	return random / 2147483648
end

-- Random numbers of both signs across many magnitudes, with some zeros.
local function randomNumber(maxExponent: number): number
	if nextRandom() < 0.05 then
		return 0
	end

	local sign = if nextRandom() < 0.5 then -1 else 1
	return sign * (1 + nextRandom() * 9) * 10 ^ math.floor((nextRandom() * 2 - 1) * maxExponent)
end

-- Comparisons

test("compare: zero and mixed signs", function()
	expect(QNum.gt(n(0), n(0.5)), false, "0 > 0.5")
	expect(QNum.lt(n(0), n(0.5)), true, "0 < 0.5")
	expect(QNum.gt(n(-1000), n(1)), false, "-1000 > 1")
	expect(QNum.lt(n(-1000), n(-1)), true, "-1000 < -1")
	expect(QNum.gt(n(0), n(-0.5)), true, "0 > -0.5")
	expect(QNum.gte(n(0), n(0)), true, "0 >= 0")
end)

test("compare: random numbers match regular numbers", function()
	for _ = 1, 50000 do
		local x, y = randomNumber(12), randomNumber(12)
		local a, b = n(x), n(y)
		-- Compare what was stored, because storing rounds to 13 digits.
		x, y = QNum.toNumber(a), QNum.toNumber(b)

		expect(QNum.gt(a, b), x > y, `{x} > {y}`)
		expect(QNum.lt(a, b), x < y, `{x} < {y}`)
		expect(QNum.gte(a, b), x >= y, `{x} >= {y}`)
		expect(QNum.lte(a, b), x <= y, `{x} <= {y}`)
		expect(QNum.eq(a, b), x == y, `{x} == {y}`)
	end
end)

test("compare: operators", function()
	expect(n(0) < n(0.5), true)
	expect(n(-1000) >= n(1), false)
	expect(n(5) == n(5), true)
	expect(n(5) ~= n(6), true)
end)

-- Rounding

test("rounding: adding 1 many times", function()
	local total = n(0)

	for _ = 1, 999 do
		total += n(1)
	end

	expect(QNum.format(total), "999")
	expect(total == n(999), true, "equal to 999")
end)

test("rounding: every integer below 1000 displays exactly", function()
	expect(QNum.format(n(0)), "0")

	for integer = 1, 999 do
		expect(QNum.format(n(integer)), tostring(integer))
		expect(QNum.format(n(-integer)), tostring(-integer))
	end
end)

test("rounding: every integer below 1,000,000 converts and displays exactly", function()
	for integer = 0, 999999 do
		local value = n(integer)

		if QNum.toNumber(value) ~= integer then
			error(`toNumber({integer}) returned {QNum.toNumber(value)}`)
		end

		-- Whole hundredths of a thousand have one correct text.
		if integer >= 1000 and integer % 10 == 0 then
			expect(QNum.format(value), string.format("%.2fk", integer / 1000))
		end
	end
end)

test("rounding: exact-price purchases always succeed", function()
	for _ = 1, 20000 do
		-- Collect money in random amounts, then buy something for the exact total.
		local wallet, price = n(0), 0

		for _ = 1, 10 do
			local cents = math.floor(nextRandom() * 100000)
			wallet += QNum.new(cents, -2)
			price += cents
		end

		local cost = QNum.new(price, -2)
		expect(wallet >= cost, true, `can afford {price} cents`)
		expect((wallet - cost).mantissa, 0, "left over")
	end
end)

-- Limits

test("limits: pow beyond regular numbers", function()
	local result = n(1.07) ^ 10500
	expect(result.exponent, 308)
	expect(isClose(result.mantissa, 3.38583, 1e-5), true, `mantissa {result.mantissa}`)

	local tiny = n(1.07) ^ -10500
	expect(tiny.exponent, -309)
	expect(isClose(tiny.mantissa, 10 / 3.38583, 1e-5), true, `mantissa {tiny.mantissa}`)

	expect((n(-9.5) ^ 1001).mantissa < 0, true, "odd power stays negative")
	expect((n(-9.5) ^ 1000).mantissa > 0, true, "even power turns positive")
end)

test("pow: direct and logarithm routes agree", function()
	-- 2^1200 needs logarithms, (2^600)^2 does not.
	local direct = (n(2) ^ 600) ^ 2
	local logarithm = n(2) ^ 1200
	expect(logarithm.exponent, direct.exponent)
	expect(isClose(logarithm.mantissa, direct.mantissa, 1e-10), true)
end)

test("pow: normal cases", function()
	expectParts(QNum.new(1, 6) ^ 2, 1, 12)
	expectParts(n(100) ^ 0.5, 1, 1)
	expectParts(n(1000) ^ 0.5, 3.162277660168, 1)
	expectParts(n(-2) ^ 3, -8, 0)
	expectParts(n(5) ^ 0, 1, 0)
	expectParts(n(2) ^ -1, 5, -1)
end)

test("pow: special cases", function()
	expectParts(n(0) ^ 0, 1, 0)
	expectParts(n(0) ^ 2, 0, 0)
	expectError("zero to a negative power", function()
		return n(0) ^ -1
	end)
	expectError("fractional power", function()
		return n(-8) ^ 0.5
	end)
	expectError("must be finite", function()
		return n(2) ^ math.huge
	end)
end)

test("limits: infinity raises an error", function()
	for _, bad in { math.huge, -math.huge } do
		expectError("must be finite", function()
			QNum.fromNumber(bad)
		end)
		expectError("must be finite", function()
			QNum.new(1, bad)
		end)
	end
end)

test("limits: NaN raises an error", function()
	expectError("must be finite", function()
		QNum.new(0 / 0, 0)
	end)
	expectError("must be finite", function()
		QNum.new(1, 0 / 0)
	end)
	expectError("must be finite", function()
		QNum.fromString("nan")
	end)
end)

test("limits: division by zero raises an error", function()
	expectError("division by zero", function()
		return n(1) / n(0)
	end)
end)

test("limits: smallest and largest regular numbers", function()
	expectParts(n(1.5e308), 1.5, 308)
	expectParts(n(2 ^ -1074), 4.940656458412, -324)
	expectParts(QNum.new(1, 2.5), 3.162277660168, 2)
end)

-- Arithmetic

test("add: zero and a tiny number", function()
	expectParts(QNum.add(n(0), n(1e-20)), 1, -20)
	expectParts(QNum.add(n(1e-20), n(0)), 1, -20)
	expectParts(QNum.sub(n(0), n(1e-20)), -1, -20)
	expectParts(QNum.add(n(1e30), n(1)), 1, 30)
end)

test("arithmetic: random numbers match regular numbers", function()
	for _ = 1, 50000 do
		local x, y = randomNumber(12), randomNumber(12)
		local a, b = n(x), n(y)
		-- Subtracting nearly equal numbers loses digits, so compare against the inputs.
		local size = math.max(math.abs(x), math.abs(y))

		expect(math.abs(QNum.toNumber(a + b) - (x + y)) <= size * 1e-11, true, `{x} + {y}`)
		expect(math.abs(QNum.toNumber(a - b) - (x - y)) <= size * 1e-11, true, `{x} - {y}`)
		expect(isClose(QNum.toNumber(a * b), x * y, 1e-11), true, `{x} * {y}`)

		if y ~= 0 then
			expect(isClose(QNum.toNumber(a / b), x / y, 1e-11), true, `{x} / {y}`)
		end
	end
end)

test("normalize: always one digit before the decimal point", function()
	for _ = 1, 50000 do
		local x = randomNumber(300)
		local value = n(x)
		local size = math.abs(value.mantissa)

		expect(x == 0 or (size >= 1 and size < 10), true, `{x}`)
		expect(isClose(value.mantissa, x / 10 ^ value.exponent, 1e-11), true, `{x}`)
	end

	expectParts(QNum.new(9.9999999999999, 0), 1, 1)
	expectParts(QNum.new(125, 3), 1.25, 5)
	expectParts(QNum.new(0.5, 3), 5, 2)
	expectParts(QNum.new(), 0, 0)
end)

-- Plain tables, as they come out of saved data and remotes

test("plain tables: every static function accepts them", function()
	local a: QNumData = { mantissa = 6, exponent = 3 }
	local b: QNumData = { mantissa = 2, exponent = 3 }
	local functions: any = QNum

	expectParts(functions.add(a, b), 8, 3)
	expectParts(functions.sub(a, b), 4, 3)
	expectParts(functions.mul(a, b), 1.2, 7)
	expectParts(functions.div(a, b), 3, 0)
	expectParts(functions.pow(a, 2), 3.6, 7)
	expect(functions.eq(a, b), false)
	expect(functions.gt(a, b), true)
	expect(functions.lt(a, b), false)
	expect(functions.gte(a, b), true)
	expect(functions.lte(a, b), false)
	expect(functions.format(a), "6.00k")
	expect(functions.withSuffix(a), "6.00k")
	expect(functions.toScientific(a), "6.00e3")
	expect(functions.toNumber(a), 6000)
	expect(functions.clone(a):Format(), "6.00k")
	expect(tostring(functions.normalize(a)), "6.00k")
	expect(getmetatable(a :: any), nil, "input metatable")
end)

test("plain tables: leaderboard", function()
	expect(QNum.toLeaderboard({ mantissa = 6, exponent = 3 }), 36000000000)
end)

test("methods: match the static functions", function()
	local a, b = n(6), n(2)
	expectParts(a:Add(b), 8, 0)
	expectParts(a:Sub(b), 4, 0)
	expectParts(a:Mul(b), 1.2, 1)
	expectParts(a:Div(b), 3, 0)
	expectParts(a:Pow(2), 3.6, 1)
	expect(n(1234):Format(1), "1.2k")
end)

-- Display

test("format: rounding up moves to the next suffix", function()
	expect(QNum.format(n(999999)), "1.00M")
	expect(QNum.format(n(-999999)), "-1.00M")
	expect(QNum.format(n(999994)), "999.99k")
	expect(QNum.withSuffix(n(999.999)), "1.00k")
	expect(QNum.toScientific(n(9999999)), "1.00e7")

	for index = 1, 1001 do
		local value = QNum.new(999.999, index * 3)
		expect(QNum.format(value), "1.00" .. QNum.getSuffix(index + 1))
	end
end)

test("format: below 1000", function()
	expect(QNum.format(n(0)), "0")
	expect(QNum.format(n(115)), "115")
	expect(QNum.format(n(12.7)), "12")
	expect(QNum.format(n(999.99)), "999")
	expect(QNum.format(n(-1.5)), "-1")
	expect(QNum.format(n(0.25)), "0.25")
	expect(QNum.format(n(0.29)), "0.29")
	expect(QNum.format(n(-0.25)), "-0.25")
	expect(QNum.format(n(0.25), 1), "0.2")
	expect(QNum.format(n(0.999)), "0.99")
	expect(QNum.format(n(0.001)), "0")
	expect(QNum.format(n(-0.001)), "0")
end)

test("format: unchanged output", function()
	expect(QNum.format(n(1250000)), "1.25M")
	expect(QNum.format(n(1250000), 0), "1M")
	expect(QNum.toScientific(n(1250000)), "1.25e6")
	expect(QNum.withSuffix(n(5)), "5.00")
	expect(tostring(n(2500000000)), "2.50B")
	expect(QNum.format(QNum.new(1.5, 3003)), "1.50e3003")
end)

-- Parsing

test("fromString: suffix casing and short forms", function()
	expectParts(QNum.fromString("1.5m"), 1.5, 6)
	expectParts(QNum.fromString("1.5K"), 1.5, 3)
	expectParts(QNum.fromString(".5M"), 5, 5)
	expectParts(QNum.fromString("-2 qd"), -2, 15)
end)

test("fromString: numbers", function()
	expectParts(QNum.fromString("1500"), 1.5, 3)
	expectParts(QNum.fromString("2.5e9"), 2.5, 9)
	expectParts(QNum.fromString("1E400"), 1, 400)
	expectParts(QNum.fromString("-1.5e-400"), -1.5, -400)
	expectParts(QNum.fromString("2.5B"), 2.5, 9)
end)

test("fromString: invalid text", function()
	for _, text in { "", ".", "abc", "1.2.3", "1.2.3M", "M", "1,5M" } do
		expectError("Invalid QNum string", function()
			QNum.fromString(text)
		end)
	end
end)

test("suffix: unknown suffixes are rejected quickly", function()
	local start = os.clock()

	for index = 1, 100 do
		expect(QNum.getSuffixIndex("Nope" .. index), nil)
	end

	expect(os.clock() - start < 0.01, true, "100 lookups under 10 ms")
	expectError("Unknown QNum suffix", function()
		QNum.fromString("5Nope")
	end)
end)

test("suffix: every suffix survives a round trip", function()
	for index = 1, 1200 do
		local suffix = QNum.getSuffix(index)
		expect(QNum.getSuffixIndex(suffix), index, suffix)
		expectParts(QNum.fromString("1.5" .. suffix), 1.5, index * 3)
	end

	expect(QNum.getSuffix(0), "")
end)

test("suffix: other casing never means a different suffix", function()
	for index = 1, 1000 do
		local lowercase = string.lower(QNum.getSuffix(index))
		local found = QNum.getSuffixIndex(lowercase)
		expect(found == index or found == nil, true, lowercase)
	end
end)

-- Shared values

test("constants: zero and one are frozen", function()
	expect(table.isfrozen(QNum.zero :: any), true)
	expect(table.isfrozen(QNum.one :: any), true)

	-- Results are always new tables that can be changed.
	expect(table.isfrozen(QNum.clone(QNum.zero) :: any), false)
	expect(table.isfrozen((QNum.zero + QNum.one) :: any), false)
end)

-- Leaderboards

test("leaderboard: known scores", function()
	expect(QNum.toLeaderboard(n(0)), 0)
	expect(QNum.toLeaderboard(n(0.5)), 0)
	expect(QNum.toLeaderboard(n(-100)), 0)
	expect(QNum.toLeaderboard(n(1)), 1000000000)
	expect(QNum.toLeaderboard(n(1500000)), 61500000000)
	expectParts(QNum.fromLeaderboard(0), 0, 0)
	expectParts(QNum.fromLeaderboard(61500000000), 1.5, 6)
end)

test("leaderboard: order is kept and scores are safe integers", function()
	for _ = 1, 50000 do
		local a = QNum.new(1 + nextRandom() * 9, math.floor(nextRandom() * 900010))
		local b = QNum.new(1 + nextRandom() * 9, a.exponent + math.floor(nextRandom() * 3) - 1)
		local scoreA, scoreB = QNum.toLeaderboard(a), QNum.toLeaderboard(b)

		expect(scoreA % 1, 0, "integer")
		expect(scoreA < 2 ^ 53, true, "below 2^53")
		expect(if QNum.gte(a, b) then scoreA >= scoreB else scoreA <= scoreB, true, "order")
	end

	local highest = QNum.toLeaderboard(QNum.new(9.999999999999, 900000))
	expect(highest < 2 ^ 53, true, "highest score")
	expect(QNum.toLeaderboard(QNum.new(1, 900001)), highest, "capped score")
end)

test("leaderboard: round trip keeps 10 digits", function()
	for _ = 1, 50000 do
		local value = QNum.new(math.floor(1e9 + nextRandom() * 8.9e9), math.floor(nextRandom() * 899990))
		expect(QNum.fromLeaderboard(QNum.toLeaderboard(value)) == value, true, tostring(value))
	end
end)

print(`\n{passed} passed, {failed} failed`)

if failed > 0 then
	error("Some tests failed", 0)
end
