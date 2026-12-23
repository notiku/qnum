--!strict
--!native

local Core = require("./Core")
local Types = require("./Types")

type QNumData = Types.QNumData

-- Beyond this exponent difference, the smaller number is too small to change the result.
local MAX_EXPONENT_DIFFERENCE = 15

local Operations = {}

local function addParts(aMantissa: number, aExponent: number, bMantissa: number, bExponent: number): QNumData
	local difference = aExponent - bExponent

	-- Zero has exponent 0, so it must not count as larger than something like 1e-20.
	if bMantissa == 0 or (aMantissa ~= 0 and difference > MAX_EXPONENT_DIFFERENCE) then
		return Core.new(aMantissa, aExponent)
	elseif aMantissa == 0 or difference < -MAX_EXPONENT_DIFFERENCE then
		return Core.new(bMantissa, bExponent)
	end

	if difference >= 0 then
		return Core.new(aMantissa + bMantissa / 10 ^ difference, aExponent)
	else
		return Core.new(aMantissa / 10 ^ -difference + bMantissa, bExponent)
	end
end

--[[
	Adds two QNum values.
]]
function Operations.add(a: QNumData, b: QNumData): QNumData
	return addParts(a.mantissa, a.exponent, b.mantissa, b.exponent)
end

--[[
	Subtracts b from a.
]]
function Operations.sub(a: QNumData, b: QNumData): QNumData
	return addParts(a.mantissa, a.exponent, -b.mantissa, b.exponent)
end

--[[
	Multiplies two QNum values.

	Formula:
		(a.mantissa * b.mantissa) e (a.exponent + b.exponent)
]]
function Operations.mul(a: QNumData, b: QNumData): QNumData
	return Core.new(a.mantissa * b.mantissa, a.exponent + b.exponent)
end

--[[
	Divides a by b.

	Throws an error if b is zero.
]]
function Operations.div(a: QNumData, b: QNumData): QNumData
	assert(b.mantissa ~= 0, "QNum division by zero")

	return Core.new(a.mantissa / b.mantissa, a.exponent - b.exponent)
end

--[[
	Raises a QNum to a regular numeric power.

	Example:
		(1e6)^2 -> 1e12

	Special cases:
		0 ^ 0 is 1, the same as for regular numbers.
		0 ^ -1 throws an error, because it divides by zero.
		(-8) ^ 0.5 throws an error, because the result is not a real number.
]]
function Operations.pow(a: QNumData, power: number): QNumData
	assert(math.abs(power) < math.huge, "QNum power must be finite")

	if a.mantissa == 0 then
		assert(power >= 0, "QNum cannot raise zero to a negative power")
		return Core.new(if power == 0 then 1 else 0, 0)
	end

	assert(a.mantissa > 0 or power % 1 == 0, "QNum cannot raise a negative number to a fractional power")

	local size = math.abs(a.mantissa)
	local mantissa = size ^ power
	local exponent = a.exponent * power

	-- Too large or small for a regular number, so use logarithms.
	-- They are slightly less precise, which is why they are not used for everything.
	if mantissa > 1e300 or mantissa < 1e-300 then
		local digits = math.log10(size) * power
		local wholeDigits = math.floor(digits)

		mantissa = 10 ^ (digits - wholeDigits)
		exponent += wholeDigits
	end

	-- A negative number stays negative for odd powers.
	if a.mantissa < 0 and power % 2 == 1 then
		mantissa = -mantissa
	end

	return Core.new(mantissa, exponent)
end

return Operations
