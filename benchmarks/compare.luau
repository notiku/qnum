-- The same test for QNum, plain numbers and other big-number libraries for Roblox.
--
--   sh benchmarks/fetch.sh                       (once, downloads the other libraries)
--   luau -O2 --codegen benchmarks/compare.luau   (native code, as on Roblox servers)
--   luau -O2 benchmarks/compare.luau             (without native code, as on Roblox clients)
--
-- Every library does the same thing with the same two values, 1.2345e40 and 6.789e38.
-- Each cell is the fastest of 40 rounds of 20,000 calls, in nanoseconds per call. The rounds of
-- all libraries take turns, so a busy moment on the computer hits every library alike.

local QNum = require("../src")
local SerikaNum = require("./libs/serikanum/src")
local AlyaNum = require("./libs/alyanum/src")
local EternityNum = require("./libs/alyanum/bench/EternityNum")
local InfiniteMath = require("./libs/infinitemath/src/InfiniteMath")
local InfiniteMathRevised = require("./libs/infinitemath-revised/src/InfiniteMath")

local ITERATIONS = 20000
local ROUNDS = 40
local X, Y = 1.2345e40, 6.789e38

type Library = {
	name: string,
	make: (number) -> any,
	add: (any, any) -> any,
	mul: (any, any) -> any,
	div: (any, any) -> any,
	lt: (any, any) -> boolean,
	eq: (any, any) -> boolean,
	text: (any) -> string,
}

-- stylua: ignore start
local function withOperators(name: string, make: (number) -> any, text: (any) -> string): Library
	return {
		name = name,
		make = make,
		add = function(a, b) return a + b end,
		mul = function(a, b) return a * b end,
		div = function(a, b) return a / b end,
		lt = function(a, b) return a < b end,
		eq = function(a, b) return a == b end,
		text = text,
	}
end

local libraries: { Library } = {
	withOperators("plain number", function(n) return n end, function(a) return string.format("%.2f", a) end),
	{
		name = "QNum, functions",
		make = QNum.fromNumber,
		add = QNum.add, mul = QNum.mul, div = QNum.div, lt = QNum.lt, eq = QNum.eq,
		text = function(a) return QNum.format(a) end,
	},
	withOperators("QNum, operators", QNum.fromNumber, tostring),
	withOperators("SerikaNum 1.6.1 (OnoeNum)", SerikaNum.OnoeNum.new, tostring),
	withOperators("AlyaNum 1.3.1", AlyaNum.new, tostring),
	withOperators("InfiniteMath Revised 1.0.5", InfiniteMathRevised.new, function(a) return a:GetSuffix(true) end),
	withOperators("InfiniteMath 1.3.10", InfiniteMath.new, function(a) return a:GetSuffix(true) end),
	{
		name = "EternityNum 2",
		make = EternityNum.fromNumber,
		add = EternityNum.add, mul = EternityNum.mul, div = EternityNum.div, lt = EternityNum.le, eq = EternityNum.eq,
		text = function(a) return EternityNum.short(a) end,
	},
}
-- stylua: ignore end

local COLUMNS = { "new", "add", "mul", "div", "a < b", "text" }

-- cases[library][column] is the call to measure, and best[library][column] its fastest round.
local cases: { { () -> ...any } } = {}
local best: { { number } } = {}

-- stylua: ignore start
for index, library in libraries do
	local a, b = library.make(X), library.make(Y)

	cases[index] = {
		function() return library.make(X) end,
		function() return library.add(a, b) end,
		function() return library.mul(a, b) end,
		function() return library.div(a, b) end,
		function() return library.lt(a, b) end,
		function() return library.text(a) end,
	}
	best[index] = table.create(#COLUMNS, math.huge)
end
-- stylua: ignore end

for _ = 1, ROUNDS do
	for index in libraries do
		for column, run in cases[index] do
			local start = os.clock()

			for _ = 1, ITERATIONS do
				run()
			end

			best[index][column] = math.min(best[index][column], os.clock() - start)
		end
	end
end

print("Speed, in nanoseconds per call (lower is better)\n")
print(string.format("%-28s %6s %6s %6s %6s %6s %6s", "", table.unpack(COLUMNS)))

for index, library in libraries do
	local cells = table.create(#COLUMNS)

	for column, seconds in best[index] do
		cells[column] = seconds / ITERATIONS * 1e9
	end

	print(string.format("%-28s %6.0f %6.0f %6.0f %6.0f %6.0f %6.0f", library.name, table.unpack(cells)))
end

print("\nResults (a crash is shown as ERROR)\n")

local checks: { { name: string, run: (Library) -> any } } = {
	{
		name = "0.1 added 10 times is 1",
		run = function(library)
			local sum = library.make(0)

			for _ = 1, 10 do
				sum = library.add(sum, library.make(0.1))
			end

			return library.eq(sum, library.make(1))
		end,
	},
	{
		name = "1 added 1000 times is 1000",
		run = function(library)
			local sum = library.make(0)

			for _ = 1, 1000 do
				sum = library.add(sum, library.make(1))
			end

			return library.eq(sum, library.make(1000))
		end,
	},
	{
		name = "999999 as text",
		run = function(library)
			return library.text(library.make(999999))
		end,
	},
	{
		name = "1e300 * 1e300 as text",
		run = function(library)
			return library.text(library.mul(library.make(1e300), library.make(1e300)))
		end,
	},
}

for _, check in checks do
	print(check.name)

	for _, library in libraries do
		local ok, result = pcall(check.run, library)
		print(string.format("  %-28s %s", library.name, if ok then tostring(result) else "ERROR " .. tostring(result)))
	end
end
