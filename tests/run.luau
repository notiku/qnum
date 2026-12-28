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

test("format: digits are cut off by default", function()
	expect(QNum.format(n(999999)), "999.99k")
	expect(QNum.format(n(-999999)), "-999.99k")
	expect(QNum.format(n(999994)), "999.99k")
	expect(QNum.format(n(1000000)), "1.00M")
	expect(QNum.format(n(-1000000)), "-1.00M")
	expect(QNum.format(n(1999)), "1.99k")
	expect(QNum.withSuffix(n(999.999)), "999.99")
	expect(QNum.toScientific(n(9999999)), "9.99e6")
	expect(QNum.toScientific(n(-9999999)), "-9.99e6")
	expect(tostring(n(999999)), "999.99k")
	expect(n(999999):Format(), "999.99k")
end)

test("format: every integer from 1000 to 999,999 is cut off exactly", function()
	for integer = 1000, 999999 do
		local expected = string.format("%d.%02dk", integer // 1000, integer % 1000 // 10)

		if QNum.format(n(integer)) ~= expected then
			error(`format({integer}) returned {QNum.format(n(integer))}, expected {expected}`)
		end
	end
end)

test("format: a total reached in small steps displays like the exact number", function()
	local total = n(0)

	for _ = 1, 1000000 do
		total += 1
	end

	expect(QNum.format(total), "1.00M")
	expect(total == n(1000000), true, "equal to 1,000,000")

	local cents = n(0)

	for _ = 1, 100000 do
		cents += 0.01
	end

	expect(QNum.format(cents), "1.00k")
	expect(QNum.format(cents - 0.01), "999")
	expect(QNum.format(cents - 0.01, { smallDecimals = 2 }), "999.99")
end)

test("format: rounding to the nearest value moves to the next suffix", function()
	local nearest: QNum.FormatOptions = { rounding = "nearest" }

	expect(QNum.format(n(999999), nearest), "1.00M")
	expect(QNum.format(n(-999999), nearest), "-1.00M")
	expect(QNum.format(n(999994), nearest), "999.99k")
	expect(QNum.format(n(999995), nearest), "1.00M")
	expect(QNum.withSuffix(n(999.999), nearest), "1.00k")
	expect(QNum.toScientific(n(9999999), nearest), "1.00e7")
	expect(QNum.format(n(1150), nearest), "1.15k")
	expect(QNum.format(n(1155), nearest), "1.16k")
	expect(QNum.format(n(1154.99), nearest), "1.15k")

	for index = 1, 1001 do
		local value = QNum.new(999.999, index * 3)
		expect(QNum.format(value, nearest), "1.00" .. QNum.getSuffix(index + 1))
	end
end)

test("format: rounding up never shows less than the value", function()
	local up: QNum.FormatOptions = { rounding = "up" }

	expect(QNum.format(n(1000), up), "1.00k")
	expect(QNum.format(n(1004), up), "1.01k")
	expect(QNum.format(n(1010), up), "1.01k")
	expect(QNum.format(n(1010.001), up), "1.02k")
	expect(QNum.format(n(999999), up), "1.00M")
	expect(QNum.format(n(999990), up), "999.99k")
	expect(QNum.format(n(-1004), up), "-1.01k")
	expect(QNum.format(n(57.8), up), "58")
	expect(QNum.format(n(57), up), "57")
	expect(QNum.format(n(999.5), up), "1.00k")
	expect(QNum.format(n(0.001), up), "0.01")
	expect(QNum.format(n(-0.001), up), "-0.01")
	expect(QNum.format(QNum.new(1, -50), up), "0.01")
	expect(QNum.toScientific(n(1001), up), "1.01e3")

	for index = 1, 1001 do
		local value = QNum.new(999.991, index * 3)
		expect(QNum.format(value, up), "1.00" .. QNum.getSuffix(index + 1))
	end
end)

test("format: rounding modes agree with exact whole-number maths", function()
	for _ = 1, 50000 do
		-- A value with 6 digits and a random suffix, so the expected text can be calculated exactly.
		local sixDigits = math.floor(100000 + nextRandom() * 900000)
		local index = 1 + math.floor(nextRandom() * 30)
		local shift = math.floor(nextRandom() * 3)
		local value = QNum.new(sixDigits / 100000, index * 3 + shift)
		local scaled = sixDigits * 10 ^ shift
		local suffix = QNum.getSuffix(index)

		local down = scaled // 1000
		local up = if scaled % 1000 > 0 then down + 1 else down
		local nearest = if scaled % 1000 >= 500 then down + 1 else down

		local function text(hundredths: number): string
			if hundredths >= 100000 then
				return "1.00" .. QNum.getSuffix(index + 1)
			end

			return string.format("%d.%02d%s", hundredths // 100, hundredths % 100, suffix)
		end

		expect(QNum.format(value), text(down), "down")
		expect(QNum.format(value, { rounding = "up" }), text(up), "up")
		expect(QNum.format(value, { rounding = "nearest" }), text(nearest), "nearest")
	end
end)

test("format: trim drops zeros at the end", function()
	local trim: QNum.FormatOptions = { trim = true }

	expect(QNum.format(n(60000), trim), "60k")
	expect(QNum.format(n(2500000), trim), "2.5M")
	expect(QNum.format(n(1250), trim), "1.25k")
	expect(QNum.format(n(100), trim), "100")
	expect(QNum.format(n(0.5), trim), "0.5")
	expect(QNum.format(n(1300), { trim = true, decimals = 0 }), "1k")
	expect(QNum.toScientific(n(1500000), trim), "1.5e6")
	expect(QNum.toScientific(n(1000000), trim), "1e6")
	expect(QNum.withSuffix(n(5), trim), "5")
end)

test("format: smallDecimals keeps decimals below 1000", function()
	expect(QNum.format(n(12.7), { smallDecimals = 1 }), "12.7")
	expect(QNum.format(n(57.89), { smallDecimals = 1 }), "57.8")
	expect(QNum.format(n(16), { smallDecimals = 2 }), "16.00")
	expect(QNum.format(n(16), { smallDecimals = 2, trim = true }), "16")
	expect(QNum.format(n(1.3), { smallDecimals = 2, trim = true }), "1.3")
	expect(QNum.format(n(0.25), { smallDecimals = 1 }), "0.2")
	expect(QNum.format(n(0.25), { smallDecimals = 0 }), "0")
	expect(QNum.format(n(-12.7), { smallDecimals = 1 }), "-12.7")
	expect(QNum.format(n(1250), { smallDecimals = 1 }), "1.25k")
	expect(QNum.format(n(12.75), { smallDecimals = 1, rounding = "nearest" }), "12.8")
	expect(QNum.format(n(999.96), { smallDecimals = 1, rounding = "nearest" }), "1.00k")
	expect(QNum.format(n(0.999), { rounding = "nearest" }), "1.00")
	expect(QNum.format(n(12.7), { rounding = "nearest" }), "13")
	expect(QNum.format(QNum.new(1, -50), { smallDecimals = 50 }), "0." .. string.rep("0", 49) .. "1")
	expect(QNum.format(QNum.new(1, -50), { smallDecimals = 52 }), "0." .. string.rep("0", 49) .. "100")
end)

test("format: scientific notation from 1000 on", function()
	local scientific: QNum.FormatOptions = { notation = "scientific" }

	expect(QNum.format(n(1250000), scientific), "1.25e6")
	expect(QNum.format(n(999), scientific), "999")
	expect(QNum.format(n(999.5), { notation = "scientific", rounding = "up" }), "1.00e3")
	expect(QNum.format(QNum.new(-1.5, 400), scientific), "-1.50e400")
end)

test("format: scientific notation after the last named suffix", function()
	expect(QNum.format(QNum.new(9.99, 3002)), "999.00" .. QNum.getSuffix(1000))
	expect(QNum.format(QNum.new(1.5, 3003)), "1.50e3003")
	expect(QNum.format(QNum.new(1.5, 3004)), "1.50e3004")
	expect(QNum.format(QNum.new(-1.5, 3005)), "-1.50e3005")
	expect(QNum.withSuffix(QNum.new(1.5, 3004)), "1.50e3004")
	expect(QNum.format(QNum.new(9.99999, 3002), { rounding = "nearest" }), "1.00e3003")
	expectParts(QNum.fromString(QNum.format(QNum.new(1.5, 3004))), 1.5, 3004)
end)

test("format: scientific notation matches the exact digits", function()
	for _ = 1, 50000 do
		local sixDigits = math.floor(100000 + nextRandom() * 900000)
		local exponent = math.floor((nextRandom() * 2 - 1) * 5000)
		local value = QNum.new((if nextRandom() < 0.5 then -1 else 1) * sixDigits / 100000, exponent)
		local sign = if value.mantissa < 0 then "-" else ""
		local hundredths = sixDigits // 1000

		expect(
			QNum.toScientific(value),
			string.format("%s%d.%02de%d", sign, hundredths // 100, hundredths % 100, exponent)
		)
		expect(
			QNum.toScientific(value, 5),
			string.format("%s%d.%05de%d", sign, sixDigits // 100000, sixDigits % 100000, exponent)
		)
	end

	expect(QNum.toScientific(n(0)), "0.00e0")
	expect(QNum.toScientific(QNum.new(1, -5)), "1.00e-5")
	expect(QNum.toScientific(QNum.new(1.5, 1e16)), "1.50e10000000000000000")
end)

test("format: more decimals than digits", function()
	expect(QNum.format(n(1250), 14), "1.25000000000000k")
	expect(QNum.format(n(125000), 14), "125.00000000000000k")
	expect(QNum.toScientific(n(1250), 20), "1.25000000000000000000e3")
	expect(QNum.format(n(0.5), 15), "0.500000000000000")

	local value = QNum.new(1.234567890123, 400)
	expect(QNum.toScientific(value, 12), "1.234567890123e400")
	expect(QNum.fromString(QNum.toScientific(value, 12)) == value, true, "round trip")
end)

test("format: wrong options raise an error", function()
	expectError('"decimals" must be a whole number', function()
		return QNum.format(n(1), 1.5)
	end)
	expectError('"decimals" must be a whole number', function()
		return QNum.format(n(1), -1)
	end)
	expectError('"smallDecimals" must be a whole number', function()
		return QNum.format(n(1), { smallDecimals = "2" } :: any)
	end)
	expectError('"rounding" must be', function()
		return QNum.format(n(1), { rounding = "floor" } :: any)
	end)
	expectError('"notation" must be', function()
		return QNum.format(n(1), { notation = "letters" } :: any)
	end)
	expectError("must be a number or a table", function()
		return QNum.format(n(1), "2" :: any)
	end)
end)

test("format: defaults can be changed and reset", function()
	QNum.setFormatDefaults({ rounding = "nearest", trim = true })
	expect(QNum.format(n(999999)), "1M")
	expect(tostring(n(2500000)), "2.5M")
	expect(QNum.format(n(999994), { trim = false }), "999.99k")
	expect(QNum.format(n(999999), { rounding = "down" }), "999.99k")

	-- A wrong option changes nothing.
	expectError('"rounding" must be', function()
		QNum.setFormatDefaults({ decimals = 5, rounding = "floor" } :: any)
	end)
	expect(QNum.format(n(999999)), "1M")

	QNum.setFormatDefaults({ decimals = 1, smallDecimals = 1, notation = "scientific" })
	expect(QNum.format(n(1250000)), "1.2e6")
	expect(QNum.format(n(12.75)), "12.7")

	QNum.setFormatDefaults({})
	expect(QNum.format(n(999999)), "999.99k")
	expect(QNum.format(n(12.75)), "12")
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

-- Regular numbers

test("numbers: every function accepts them", function()
	local a = n(6000)

	expectParts(QNum.add(a, 500), 6.5, 3)
	expectParts(QNum.add(500, a), 6.5, 3)
	expectParts(QNum.sub(a, 500), 5.5, 3)
	expectParts(QNum.sub(10000, a), 4, 3)
	expectParts(QNum.mul(a, 2), 1.2, 4)
	expectParts(QNum.mul(0.5, a), 3, 3)
	expectParts(QNum.div(a, 3), 2, 3)
	expectParts(QNum.div(3, a), 5, -4)
	expectParts(QNum.pow(2, 10), 1.024, 3)
	expectParts(QNum.add(1, 2), 3, 0)
	expectParts(QNum.mul(a, 0), 0, 0)
	expectParts(QNum.clone(1500), 1.5, 3)
	expectParts(QNum.normalize(1500), 1.5, 3)

	expect(QNum.eq(a, 6000), true)
	expect(QNum.eq(0, n(0)), true)
	expect(QNum.gt(a, 5999.99), true)
	expect(QNum.lt(a, 1e300), true)
	expect(QNum.gte(6000, a), true)
	expect(QNum.lte(a, -1), false)
	expect(QNum.gte(QNum.new(1, 400), 1e308), true)

	expect(QNum.format(1500), "1.50k")
	expect(QNum.toScientific(1500), "1.50e3")
	expect(QNum.withSuffix(1500), "1.50k")
	expect(QNum.toNumber(1500), 1500)
	expect(QNum.toLeaderboard(1500), 31500000000)
end)

test("numbers: operators", function()
	local a = n(6000)

	expectParts(a + 500, 6.5, 3)
	expectParts(500 + a, 6.5, 3)
	expectParts(a - 500, 5.5, 3)
	expectParts(10000 - a, 4, 3)
	expectParts(a * 2, 1.2, 4)
	expectParts(2 * a, 1.2, 4)
	expectParts(a / 3, 2, 3)
	expectParts(3 / a, 5, -4)
	expectParts(a ^ 2, 3.6, 7)
	expectParts(-a, -6, 3)
	expectParts(-n(0), 0, 0)
	expect(getmetatable((a * 2) :: any) == getmetatable(a :: any), true, "result is a QNum")

	-- Works as long as one side is a QNum.
	local plain: QNumData = { mantissa = 1, exponent = 3 }
	expectParts((plain :: any) + a, 7, 3)
end)

test("numbers: clear errors for other values", function()
	local functions: any = QNum

	for _, name in { "add", "sub", "mul", "div", "eq", "gt", "lt", "gte", "lte", "min", "max" } do
		expectError("QNum expected a QNum or a number, got nil", function()
			return functions[name](n(1), nil)
		end)
		expectError("QNum expected a QNum or a number, got string", function()
			return functions[name]("5", n(1))
		end)
	end

	for _, name in { "format", "toNumber", "toLeaderboard", "floor", "abs", "sqrt", "isZero", "clone" } do
		expectError("QNum expected a QNum or a number, got boolean", function()
			return functions[name](true)
		end)
	end

	expectError("QNum power must be a regular number", function()
		return functions.pow(n(2), n(2))
	end)
	expectError("QNum must be finite", function()
		return QNum.add(n(1), math.huge)
	end)
	expectError("QNum must be finite", function()
		return QNum.gt(n(1), 0 / 0)
	end)
end)

test("speed: the short route gives the same result as normalizing", function()
	for _ = 1, 100000 do
		local a = QNum.new(randomNumber(1), math.floor((nextRandom() * 2 - 1) * 40))
		local b = QNum.new(randomNumber(1), a.exponent + math.floor((nextRandom() * 2 - 1) * 18))

		local sum = QNum.add(a, b)
		local difference = a.exponent - b.exponent
		local expected = if b.mantissa == 0 or (a.mantissa ~= 0 and difference > 15)
			then a
			elseif a.mantissa == 0 or difference < -15 then b
			elseif difference >= 0 then QNum.new(a.mantissa + b.mantissa / 10 ^ difference, a.exponent)
			else QNum.new(a.mantissa / 10 ^ -difference + b.mantissa, b.exponent)

		if sum.mantissa ~= expected.mantissa or sum.exponent ~= expected.exponent then
			error(`add({a.mantissa}e{a.exponent}, {b.mantissa}e{b.exponent}) took a different route`)
		end

		local product = QNum.mul(a, b)
		expectParts(product, QNum.new(a.mantissa * b.mantissa, a.exponent + b.exponent).mantissa, product.exponent)

		if b.mantissa ~= 0 then
			local quotient = QNum.div(a, b)
			local direct = QNum.new(a.mantissa / b.mantissa, a.exponent - b.exponent)
			expect(quotient.exponent, direct.exponent, "div exponent")
			expect(math.abs(quotient.mantissa - direct.mantissa) <= 1e-12, true, "div mantissa")
		end
	end
end)

test("speed: values that are not normalized still work", function()
	local functions: any = QNum
	local a = { mantissa = 500, exponent = 0 }
	local b = { mantissa = 0.02, exponent = 2 }
	local c = { mantissa = 1, exponent = 2.5 }

	expectParts(functions.add(a, b), 5.02, 2)
	expectParts(functions.sub(a, b), 4.98, 2)
	expectParts(functions.mul(a, b), 1, 3)
	expectParts(functions.div(a, b), 2.5, 2)
	expectParts(functions.mul(c, c), 1, 5)
	expectParts(functions.add(c, c), 6.324555320337, 2)
	expectParts(functions.floor(a), 5, 2)
	expectParts(functions.floor(c), 3.16, 2)
	expect(functions.format(a), "500")
	expect(functions.format({ mantissa = 1500, exponent = 0 }), "1.50k")
	expect(functions.format({ mantissa = 9.99999999999999, exponent = 2 }), "1.00k")
end)

-- Maths

test("math: floor, ceil and round", function()
	expectParts(QNum.floor(n(2.7)), 2, 0)
	expectParts(QNum.floor(n(-2.1)), -3, 0)
	expectParts(QNum.ceil(n(2.1)), 3, 0)
	expectParts(QNum.ceil(n(-2.7)), -2, 0)
	expectParts(QNum.round(n(2.5)), 3, 0)
	expectParts(QNum.round(n(-2.5)), -3, 0)
	expectParts(QNum.round(n(2.4)), 2, 0)
	expectParts(QNum.floor(n(0)), 0, 0)
	expectParts(QNum.floor(n(0.5)), 0, 0)
	expectParts(QNum.floor(n(-0.5)), -1, 0)
	expectParts(QNum.ceil(n(0.05)), 1, 0)
	expectParts(QNum.ceil(n(-0.05)), 0, 0)
	expectParts(QNum.floor(QNum.new(1, -30)), 0, 0)
	expectParts(QNum.floor(QNum.new(-1, -30)), -1, 0)
	expectParts(QNum.ceil(QNum.new(1, -30)), 1, 0)
	expectParts(QNum.round(QNum.new(-1, -30)), 0, 0)
	expectParts(QNum.round(n(0.5)), 1, 0)
	expectParts(QNum.floor(n(1234567.89)), 1.234567, 6)
	expectParts(QNum.floor(n(123456789012.5)), 1.23456789012, 11)
	expectParts(QNum.floor(QNum.new(1.234567890123, 12)), 1.234567890123, 12)
	expectParts(QNum.floor(QNum.new(1.5, 400)), 1.5, 400)
	expectParts(QNum.floor(7.9), 7, 0)

	-- 0.7 + 0.1 is 0.7999999999999999 as a regular number, which floors to 7 after times 10.
	expectParts(QNum.floor((n(0.7) + 0.1) * 10), 8, 0)
end)

test("math: floor, ceil and round match regular numbers", function()
	for _ = 1, 50000 do
		-- Thousandths, so the regular number has one exact meaning.
		local thousandths = math.floor((nextRandom() * 2 - 1) * 1e9)
		local value = QNum.new(thousandths, -3)

		expect(QNum.toNumber(QNum.floor(value)), thousandths // 1000, `floor({thousandths} / 1000)`)
		expect(QNum.toNumber(QNum.ceil(value)), -(-thousandths // 1000), `ceil({thousandths} / 1000)`)

		local half = if thousandths >= 0 then (thousandths + 500) // 1000 else -((-thousandths + 500) // 1000)
		expect(QNum.toNumber(QNum.round(value)), half, `round({thousandths} / 1000)`)
	end
end)

test("math: abs, neg, sign and isZero", function()
	expectParts(QNum.abs(n(-5000)), 5, 3)
	expectParts(QNum.abs(n(5000)), 5, 3)
	expectParts(QNum.neg(n(5000)), -5, 3)
	expectParts(QNum.neg(n(0)), 0, 0)
	expect(QNum.sign(n(-5000)), -1)
	expect(QNum.sign(QNum.new(1, -400)), 1)
	expect(QNum.sign(n(0)), 0)
	expect(QNum.isZero(n(0)), true)
	expect(QNum.isZero(QNum.zero), true)
	expect(QNum.isZero(QNum.new(1, -400)), false)
	expect(QNum.isZero(n(5) - 5), true)
	expect(QNum.isZero(0), true)
end)

test("math: min, max and clamp", function()
	local small, big = n(5), QNum.new(1, 400)

	expectParts(QNum.min(small, big), 5, 0)
	expectParts(QNum.max(small, big), 1, 400)
	expectParts(QNum.min(big, 7), 7, 0)
	expectParts(QNum.max(n(-5), 0), 0, 0)
	expectParts(QNum.clamp(n(50), 0, 10), 1, 1)
	expectParts(QNum.clamp(n(-50), 0, 10), 0, 0)
	expectParts(QNum.clamp(n(5), 0, 10), 5, 0)
	expectParts(QNum.clamp(big, small, big), 1, 400)

	-- Always a new QNum, never the table that was passed in.
	local result = QNum.min(small, big)
	expect(rawequal(result, small), false)
	expect(tostring(QNum.max(QNum.zero, QNum.one) + 1), "2")

	expectError("low must not be greater than high", function()
		return QNum.clamp(n(5), 10, 0)
	end)
end)

test("math: sqrt and log10", function()
	expectParts(QNum.sqrt(n(16)), 4, 0)
	expectParts(QNum.sqrt(n(0)), 0, 0)
	expectParts(QNum.sqrt(n(2)), 1.414213562373, 0)
	expectParts(QNum.sqrt(QNum.new(1, 400)), 1, 200)
	expectParts(QNum.sqrt(QNum.new(1, 401)), 3.162277660168, 200)
	expectParts(QNum.sqrt(QNum.new(4, -401)), 6.324555320337, -201)
	expectParts(QNum.sqrt(1e6), 1, 3)
	expect(QNum.log10(QNum.new(1, 400)), 400)
	expect(QNum.log10(n(1000)), 3)
	expect(isClose(QNum.log10(QNum.new(5, 400)), 400.69897000433604, 1e-12), true)

	expectError("square root of a negative number", function()
		return QNum.sqrt(n(-1))
	end)
	expectError("logarithm of zero or a negative number", function()
		return QNum.log10(n(0))
	end)

	for _ = 1, 20000 do
		local value = QNum.new(1 + nextRandom() * 9, math.floor((nextRandom() * 2 - 1) * 1000))
		local root = QNum.sqrt(value)
		local back = root * root
		expect(
			back.exponent == value.exponent and math.abs(back.mantissa - value.mantissa) < 1e-10,
			true,
			"sqrt squared"
		)
	end
end)

-- Loaded data

test("restore: loaded data gets operators and methods back", function()
	local data = {
		coins = { mantissa = 1.5, exponent = 6 },
		name = "Player",
		level = 12,
		pets = {
			{ id = "cat", power = { mantissa = 2, exponent = 400 } },
			{ id = "dog", power = { mantissa = 0, exponent = 0 } },
		},
	}

	local restored: any = QNum.restore(data)
	expect(rawequal(restored, data), true, "same table")
	expect(restored.coins + 500000 == n(2000000), true, "a + number")
	expect(restored.coins == QNum.new(1.5, 6), true, "a == b")
	expect(restored.coins < restored.pets[1].power, true, "a < b")
	expect(restored.coins:Format(), "1.50M")
	expect(tostring(restored.pets[1].power), QNum.format(QNum.new(2, 400)))
	expect(restored.pets[2].power == QNum.zero, true, "zero")
	expect(restored.name, "Player")
	expect(restored.level, 12)
	expect(getmetatable(restored), nil, "the data itself stays plain")
	expect(getmetatable(restored.pets), nil)
end)

test("restore: special cases", function()
	local functions: any = QNum

	-- A single value.
	local single = functions.restore({ mantissa = 5, exponent = 2 })
	expect(tostring(single + 1), "501")

	-- Values that are not tables come back unchanged.
	expect(functions.restore(nil), nil)
	expect(functions.restore(5), 5)
	expect(functions.restore("text"), "text")

	-- Values that are not normalized, such as data saved by another library.
	local old = functions.restore({ gold = { mantissa = 1500, exponent = 0 } })
	expectParts(old.gold, 1.5, 3)

	-- QNums stay as they are, also frozen ones.
	local already = { zero = QNum.zero, value = n(5) }
	functions.restore(already)
	expect(rawequal(already.zero, QNum.zero), true)
	expect(already.value == n(5), true)

	-- Frozen plain tables are left alone instead of raising an error.
	local frozen = table.freeze({ mantissa = 5, exponent = 0 })
	functions.restore({ frozen = frozen })
	expect(getmetatable(frozen :: any), nil)

	-- Tables that refer to each other do not loop forever.
	local parent: any = { coins = { mantissa = 1, exponent = 3 } }
	parent.self = parent
	functions.restore(parent)
	expect(tostring(parent.coins), "1.00k")

	-- Objects of other libraries are not touched or looked through.
	local object = setmetatable({ inner = { mantissa = 1, exponent = 0 } }, {})
	functions.restore({ object = object })
	expect(getmetatable(object.inner :: any), nil)
end)

test("restore: restored data can be read like plain data again", function()
	local data: any = QNum.restore({ coins = { mantissa = 1.5, exponent = 6 } })
	local count = 0

	for key, value in data.coins do
		count += 1
		expect(type(key), "string")
		expect(type(value), "number")
	end

	expect(count, 2, "only mantissa and exponent")
end)

test("isQNum: QNums and plain data", function()
	expect(QNum.isQNum(n(5)), true)
	expect(QNum.isQNum({ mantissa = 5, exponent = 0 }), true)
	expect(QNum.isQNum({ mantissa = 5 }), false)
	expect(QNum.isQNum({ mantissa = "5", exponent = 0 }), false)
	expect(QNum.isQNum(5), false)
	expect(QNum.isQNum(nil), false)
	expect(QNum.isQNum("5"), false)
end)

test("module: the returned table is the metatable of every QNum", function()
	local module: any = QNum
	expect(getmetatable(n(5) :: any) == module, true, "fromNumber")
	expect(getmetatable((n(5) + 1) :: any) == module, true, "operator result")
	expect(getmetatable(QNum.floor(2.5) :: any) == module, true, "maths result")
	expect(getmetatable(QNum.zero :: any) == module, true, "zero")
	expect(module.__index == module, true, "__index")
	expect(n(5):Add(1) == n(6), true, "method")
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
