--!strict
--!native
--!optimize 2

local Compare = require("./Compare")
local Core = require("./Core")
local Types = require("./Types")

type QNumValue = Types.QNumValue
type QNumLike = Types.QNumLike

local PRECISION = 1e12
local POWERS = Core.POWERS

-- A QNum holds 13 digits, so from 1e12 on there is nothing behind the decimal point.
local FIRST_WHOLE_EXPONENT = 12

local Math = {}

local function read(value: QNumLike): (number, number)
	if type(value) == "table" then
		return value.mantissa, value.exponent
	end

	return Core.split(value)
end

--[[
	Rounds to a whole number with the given rounding function (math.floor, math.ceil or math.round).
]]
local function toWhole(value: QNumLike, round: (number) -> number): QNumValue
	local mantissa, exponent = read(value)
	local size = math.abs(mantissa)

	-- Plain tables written by hand may not be normalized.
	if size >= 10 or (size < 1 and size > 0) or exponent % 1 ~= 0 then
		mantissa, exponent = Core.parts(mantissa, exponent)
	end

	if exponent >= FIRST_WHOLE_EXPONENT then
		return Core.new(mantissa, exponent)
	elseif exponent < -1 then
		-- Smaller than 0.1, so only the sign matters. Avoids dividing by huge powers of ten.
		return Core.new(round(if mantissa > 0 then 0.01 elseif mantissa < 0 then -0.01 else 0), 0)
	end

	-- The 13 digits as a whole number, divided by an exact power of ten. No error to round away.
	return Core.new(round(math.round(mantissa * PRECISION) / POWERS[13 - exponent]), 0)
end

--[[
	Rounds down to a whole number: 2.7 -> 2, -2.1 -> -3.
]]
function Math.floor(value: QNumLike): QNumValue
	return toWhole(value, math.floor)
end

--[[
	Rounds up to a whole number: 2.1 -> 3, -2.7 -> -2.
]]
function Math.ceil(value: QNumLike): QNumValue
	return toWhole(value, math.ceil)
end

--[[
	Rounds to the nearest whole number. Halves go away from zero: 2.5 -> 3, -2.5 -> -3.
]]
function Math.round(value: QNumLike): QNumValue
	return toWhole(value, math.round)
end

--[[
	Returns the value without its sign: -5 -> 5.
]]
function Math.abs(value: QNumLike): QNumValue
	local mantissa, exponent = read(value)

	return Core.new(math.abs(mantissa), exponent)
end

--[[
	Returns the value with the opposite sign: 5 -> -5.
]]
function Math.neg(value: QNumLike): QNumValue
	local mantissa, exponent = read(value)

	return Core.new(-mantissa, exponent)
end

--[[
	Returns -1 for negative values, 1 for positive values and 0 for zero, as a regular number.
]]
function Math.sign(value: QNumLike): number
	local mantissa = read(value)

	return math.sign(mantissa)
end

--[[
	Returns true if the value is zero.
]]
function Math.isZero(value: QNumLike): boolean
	local mantissa = read(value)

	return mantissa == 0
end

--[[
	Returns a copy of the smaller value.
]]
function Math.min(a: QNumLike, b: QNumLike): QNumValue
	return Core.clone(if Compare.compare(a, b) <= 0 then a else b)
end

--[[
	Returns a copy of the larger value.
]]
function Math.max(a: QNumLike, b: QNumLike): QNumValue
	return Core.clone(if Compare.compare(a, b) >= 0 then a else b)
end

--[[
	Returns the value, but not less than `low` and not more than `high`.
]]
function Math.clamp(value: QNumLike, low: QNumLike, high: QNumLike): QNumValue
	if Compare.compare(low, high) > 0 then
		error("QNum.clamp: low must not be greater than high", 0)
	end

	if Compare.compare(value, low) < 0 then
		return Core.clone(low)
	elseif Compare.compare(value, high) > 0 then
		return Core.clone(high)
	end

	return Core.clone(value)
end

--[[
	Returns the square root. Throws an error for negative values.
]]
function Math.sqrt(value: QNumLike): QNumValue
	local mantissa, exponent = read(value)

	if mantissa < 0 then
		error("QNum cannot take the square root of a negative number", 0)
	end

	-- Halving an odd exponent would leave half a digit, so move one digit into the mantissa first.
	if exponent % 2 ~= 0 then
		mantissa *= 10
		exponent -= 1
	end

	return Core.new(math.sqrt(mantissa), exponent / 2)
end

--[[
	Returns the base 10 logarithm as a regular number: 1e400 -> 400.
	Throws an error for zero and negative values.
]]
function Math.log10(value: QNumLike): number
	local mantissa, exponent = read(value)

	if mantissa <= 0 then
		error("QNum cannot take the logarithm of zero or a negative number", 0)
	end

	return math.log10(mantissa) + exponent
end

return Math
