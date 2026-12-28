--!strict

local Core = require("./Core")
local Types = require("./Types")

type QNumLike = Types.QNumLike
type QNumValue = Types.QNumValue

-- Keeps every score below 2^53, where regular numbers stop being exact integers.
local MAX_EXPONENT = 900000
local MAX_SCORE = MAX_EXPONENT * 1e10 + 9999999999

local Leaderboard = {}

--[[
	Turns a QNum into an integer for an OrderedDataStore. Larger QNums never get a smaller score.

	The score is the exponent followed by the first 10 digits of the mantissa:
		1.5e6 -> 6 1500000000

	Values below 1 become 0, and everything from 1e900001 shares the highest score.
]]
function Leaderboard.toScore(value: QNumLike): number
	local mantissa, exponent

	if type(value) == "table" then
		mantissa, exponent = value.mantissa, value.exponent
	else
		mantissa, exponent = Core.split(value)
	end

	if mantissa <= 0 or exponent < 0 then
		return 0
	elseif exponent > MAX_EXPONENT then
		return MAX_SCORE
	end

	-- Rounding to 12 decimals first avoids 1.15 * 1e9 ending up just below 1150000000.
	local digits = math.round(mantissa * 1e12) // 1000

	return exponent * 1e10 + digits
end

--[[
	Turns a score from Leaderboard.toScore back into a QNum with 10 digits of precision.
]]
function Leaderboard.fromScore(score: number): QNumValue
	if score <= 0 then
		return Core.new(0, 0)
	end

	return Core.new(score % 1e10 / 1e9, score // 1e10)
end

return Leaderboard
