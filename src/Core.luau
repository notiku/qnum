--!strict
--!native

local Suffix = require("./Suffix")
local Types = require("./Types")

type QNumData = Types.QNumData

-- Mantissas are rounded to 12 decimals, so tiny floating point errors never add up.
local PRECISION = 1e12

local Core = {}

--[[
	Creates a new QNum from a mantissa and exponent.

	The mantissa ends up between 1 and 10 (or -1 and -10), and the exponent is a whole number.
	Zero is always { mantissa = 0, exponent = 0 }.

	Examples:
		Core.new(1.5, 6) -> { mantissa = 1.5, exponent = 6 }
		Core.new(125, 3) -> { mantissa = 1.25, exponent = 5 }
		Core.new(0.5, 3) -> { mantissa = 5, exponent = 2 }

	Throws an error for NaN and infinity.
]]
function Core.new(mantissaInput: number?, exponentInput: number?): QNumData
	local mantissa = mantissaInput or 0
	local exponent = exponentInput or 0
	local size = math.abs(mantissa)

	-- Infinity and NaN are the only numbers that do not give 0 here.
	if size - size ~= 0 or exponent - exponent ~= 0 then
		error(`QNum must be finite, got mantissa {mantissa} and exponent {exponent}`, 2)
	end

	if size == 0 then
		return { mantissa = 0, exponent = 0 }
	end

	-- Move a fractional exponent into the mantissa: 1e2.5 -> 3.16e2.
	if exponent % 1 ~= 0 then
		mantissa *= 10 ^ (exponent % 1)
		size = math.abs(mantissa)
		exponent = math.floor(exponent)
	end

	if size < 1 or size >= 10 then
		-- Below this, 10 ^ shift would lose precision.
		if size < 1e-300 then
			mantissa *= 1e300
			size *= 1e300
			exponent -= 300
		end

		local shift = math.floor(math.log10(size))
		mantissa /= 10 ^ shift
		exponent += shift
	end

	mantissa = math.round(mantissa * PRECISION) / PRECISION

	-- Rounding can turn 9.9999999999999 into 10.
	if mantissa >= 10 or mantissa <= -10 then
		mantissa /= 10
		exponent += 1
	end

	return { mantissa = mantissa, exponent = exponent }
end

--[[
	Returns a normalized copy of a QNum. See Core.new for the rules.
]]
function Core.normalize(value: QNumData): QNumData
	return Core.new(value.mantissa, value.exponent)
end

--[[
	Creates a QNum from a normal Roblox number.

	Example:
		Core.fromNumber(1250000) -> { mantissa = 1.25, exponent = 6 }
]]
function Core.fromNumber(numberValue: number): QNumData
	return Core.new(numberValue, 0)
end

--[[
	Converts a string into a QNum.

	Supports normal numbers ("1500"), scientific notation ("1.5e9") and suffixes ("1.5B", "1.5b", ".5M").
]]
function Core.fromString(text: string): QNumData
	assert(typeof(text) == "string", "QNum.fromString expected a string, got " .. typeof(text))

	local compact = string.gsub(text, "%s+", "")

	-- Checked before tonumber, because "1e400" does not fit in a normal number.
	local mantissaPart, exponentPart = string.match(compact, "^([%+%-]?[%d%.]+)[eE]([%+%-]?%d+)$")
	local mantissa, exponent = tonumber(mantissaPart), tonumber(exponentPart)

	if mantissa and exponent then
		return Core.new(mantissa, exponent)
	end

	local normalNumber = tonumber(compact)

	if normalNumber then
		return Core.fromNumber(normalNumber)
	end

	local numberPart, suffixPart = string.match(compact, "^([%+%-]?[%d%.]+)(%a+)$")
	local suffixedNumber = tonumber(numberPart)

	if not suffixedNumber or not suffixPart then
		error("Invalid QNum string: " .. text)
	end

	local suffixIndex = Suffix.getSuffixIndex(suffixPart)

	if not suffixIndex then
		error("Unknown QNum suffix: " .. suffixPart)
	end

	return Core.new(suffixedNumber, suffixIndex * 3)
end

--[[
	Creates a copy of a QNum.

	This prevents accidental mutation of the original value.
]]
function Core.clone(value: QNumData): QNumData
	return {
		mantissa = value.mantissa,
		exponent = value.exponent,
	}
end

--[[
	Converts a QNum back into a regular number.

	Warning:
		This can overflow or lose precision for extremely large values.
		Use this only for small values or temporary calculations.
]]
function Core.toNumber(value: QNumData): number
	local exponent = value.exponent

	-- 1.15 * 100 is 114.99999999999999, but 1150000000000 / 10^10 is exactly 115.
	if exponent >= -10 and exponent <= 12 then
		return math.round(value.mantissa * PRECISION) / 10 ^ (12 - exponent)
	end

	return value.mantissa * 10 ^ exponent
end

return Core
