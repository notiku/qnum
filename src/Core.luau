--!strict
--!native
--!optimize 2

local Meta = require("./Meta")
local Suffix = require("./Suffix")
local Types = require("./Types")

type QNumLike = Types.QNumLike
type QNumValue = Types.QNumValue

-- Mantissas are rounded to 12 decimals, so tiny floating point errors never add up.
local PRECISION = 1e12

-- POWERS[n + 1] is 10 ^ n. Powers of ten are exact up to 10 ^ 22, and a lookup is faster than 10 ^ n.
local POWERS: { number } = table.create(23, 1)

for power = 0, 22 do
	POWERS[power + 1] = 10 ^ power
end

local Core = {}

Core.POWERS = POWERS

--[[
	Returns the mantissa and exponent of a normalized QNum, without creating a table.

	The mantissa ends up between 1 and 10 (or -1 and -10), and the exponent is a whole number.
	Zero is always mantissa 0 and exponent 0.

	Throws an error for NaN and infinity.
]]
local function parts(mantissa: number, exponent: number): (number, number)
	local size = math.abs(mantissa)

	-- Infinity and NaN are the only numbers that do not give 0 here.
	if size - size ~= 0 or exponent - exponent ~= 0 then
		error(`QNum must be finite, got mantissa {mantissa} and exponent {exponent}`, 0)
	end

	if size == 0 then
		return 0, 0
	end

	-- Move a fractional exponent into the mantissa: 1e2.5 -> 3.16e2.
	if exponent - math.floor(exponent) ~= 0 then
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

		-- Multiplying by an exact power of ten is more precise than dividing by 0.001.
		if shift > 0 then
			mantissa /= POWERS[shift + 1] or 10 ^ shift
		elseif shift >= -22 then
			mantissa *= POWERS[1 - shift]
		else
			mantissa /= 10 ^ shift
		end

		exponent += shift
	end

	mantissa = math.round(mantissa * PRECISION) / PRECISION

	-- Rounding can turn 9.9999999999999 into 10.
	if mantissa >= 10 or mantissa <= -10 then
		mantissa /= 10
		exponent += 1
	end

	return mantissa, exponent
end

Core.parts = parts

--[[
	Returns the mantissa and exponent of a regular number.

	The static functions call this for everything that is not a table,
	so it also reports values that are neither a QNum nor a number.
]]
function Core.split(value: any): (number, number)
	if type(value) ~= "number" then
		error(`QNum expected a QNum or a number, got {typeof(value)}`, 0)
	end

	local size = math.abs(value)

	-- Short route for numbers from 1 on, which is nearly all that games pass. It does what `parts`
	-- does for them. The upper limit also keeps infinity and NaN out.
	if size >= 1 and size < 1e300 then
		local exponent = math.floor(math.log10(size))
		local mantissa = math.round(value / (POWERS[exponent + 1] or 10 ^ exponent) * PRECISION) / PRECISION

		if mantissa >= 10 or mantissa <= -10 then
			return mantissa / 10, exponent + 1
		end

		return mantissa, exponent
	end

	return parts(value, 0)
end

local split = Core.split

--[[
	Creates a new QNum from a mantissa and exponent. See Core.parts for the rules.

	Examples:
		Core.new(1.5, 6) -> { mantissa = 1.5, exponent = 6 }
		Core.new(125, 3) -> { mantissa = 1.25, exponent = 5 }
		Core.new(0.5, 3) -> { mantissa = 5, exponent = 2 }
]]
function Core.new(mantissaInput: number?, exponentInput: number?): QNumValue
	local mantissa, exponent = parts(mantissaInput or 0, exponentInput or 0)

	return setmetatable({ mantissa = mantissa, exponent = exponent }, Meta) :: any
end

--[[
	Returns a normalized copy of a QNum. See Core.parts for the rules.
]]
function Core.normalize(value: QNumLike): QNumValue
	local mantissa, exponent

	if type(value) == "table" then
		mantissa, exponent = parts(value.mantissa, value.exponent)
	else
		mantissa, exponent = split(value)
	end

	return setmetatable({ mantissa = mantissa, exponent = exponent }, Meta) :: any
end

--[[
	Creates a QNum from a normal Roblox number.

	Example:
		Core.fromNumber(1250000) -> { mantissa = 1.25, exponent = 6 }
]]
function Core.fromNumber(numberValue: number): QNumValue
	if type(numberValue) ~= "number" then
		error(`QNum.fromNumber expected a number, got {typeof(numberValue)}`, 0)
	end

	local size = math.abs(numberValue)
	local mantissa, exponent

	-- The same short route as in Core.split.
	if size >= 1 and size < 1e300 then
		exponent = math.floor(math.log10(size))
		mantissa = math.round(numberValue / (POWERS[exponent + 1] or 10 ^ exponent) * PRECISION) / PRECISION

		if mantissa >= 10 or mantissa <= -10 then
			mantissa /= 10
			exponent += 1
		end
	else
		mantissa, exponent = parts(numberValue, 0)
	end

	return setmetatable({ mantissa = mantissa, exponent = exponent }, Meta) :: any
end

--[[
	Converts a string into a QNum.

	Supports normal numbers ("1500"), scientific notation ("1.5e9") and suffixes ("1.5B", "1.5b", ".5M").
]]
function Core.fromString(text: string): QNumValue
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
function Core.clone(value: QNumLike): QNumValue
	if type(value) == "table" then
		return setmetatable({ mantissa = value.mantissa, exponent = value.exponent }, Meta) :: any
	end

	local mantissa, exponent = split(value)

	return setmetatable({ mantissa = mantissa, exponent = exponent }, Meta) :: any
end

--[[
	Converts a QNum back into a regular number.

	Warning:
		This can overflow or lose precision for extremely large values.
		Use this only for small values or temporary calculations.
]]
function Core.toNumber(value: QNumLike): number
	if type(value) ~= "table" then
		-- Reports anything that is not a number.
		Core.split(value)
		return value
	end

	local exponent = value.exponent

	-- 1.15 * 100 is 114.99999999999999, but 1150000000000 / 10^10 is exactly 115.
	if exponent >= -10 and exponent <= 12 then
		return math.round(value.mantissa * PRECISION) / POWERS[13 - exponent]
	end

	return value.mantissa * 10 ^ exponent
end

return Core
