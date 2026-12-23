--!strict
-- Run with: luau -O2 tests/bench.luau
-- Add --codegen to measure native code.

local QNum = require("../src")

local ITERATIONS = 200000
local ROUNDS = 7

local a, b = QNum.new(1.2345, 40), QNum.new(6.789, 38)
local small = QNum.new(1.15, 2)

-- Prints the fastest of several rounds, in nanoseconds per call.
local function bench(name: string, run: () -> ...any)
	local best = math.huge

	for _ = 1, ROUNDS do
		local start = os.clock()

		for _ = 1, ITERATIONS do
			run()
		end

		best = math.min(best, os.clock() - start)
	end

	print(string.format("%-24s %6.0f ns", name, best / ITERATIONS * 1e9))
end

-- stylua: ignore start
bench("add", function() return QNum.add(a, b) end)
bench("sub", function() return QNum.sub(a, b) end)
bench("mul", function() return QNum.mul(a, b) end)
bench("div", function() return QNum.div(a, b) end)
bench("pow", function() return QNum.pow(a, 3) end)
bench("a + b", function() return a + b end)
bench("gte", function() return QNum.gte(a, b) end)
bench("new (normalized)", function() return QNum.new(1.5, 6) end)
bench("new (1e200 mantissa)", function() return QNum.new(1e200, 6) end)
bench("fromNumber", function() return QNum.fromNumber(1250000) end)
bench("fromString 2.5B", function() return QNum.fromString("2.5B") end)
bench("format 115", function() return QNum.format(small) end)
bench("format 12.35Dc", function() return QNum.format(a) end)
-- stylua: ignore end
