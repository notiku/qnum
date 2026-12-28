--!strict
--!native
--!optimize 2

local Core = require("./Core")
local Meta = require("./Meta")
local Types = require("./Types")

type QNumLike = Types.QNumLike
type QNumValue = Types.QNumValue

local PRECISION = 1e12
local POWERS = Core.POWERS
local new = Core.new
local split = Core.split

-- Beyond this exponent difference, the smaller number is too small to change the result.
local MAX_EXPONENT_DIFFERENCE = 15

local Operations = {}

--[[
	About the short route at the end of add, sub, mul and div:

	Their results are nearly always within one digit of a normalized mantissa. Those are finished
	right there, which gives exactly what Core.new gives, without its logarithm. Everything else
	(zero, values that are not normalized, infinity, NaN) goes to Core.new.

	The route is written out in each function, because calling a shared function would cost
	about as much as the route saves.

	`exponent - math.floor(exponent) == 0` is only true for whole numbers that are not infinite.
]]

--[[
	Adds two values. Each can be a QNum or a regular number.
]]
function Operations.add(a: QNumLike, b: QNumLike): QNumValue
	local aMantissa, aExponent, bMantissa, bExponent

	if type(a) == "table" then
		aMantissa, aExponent = a.mantissa, a.exponent
	else
		aMantissa, aExponent = split(a)
	end

	if type(b) == "table" then
		bMantissa, bExponent = b.mantissa, b.exponent
	else
		bMantissa, bExponent = split(b)
	end

	local difference = aExponent - bExponent
	local mantissa, exponent

	-- Zero has exponent 0, so it must not count as larger than something like 1e-20.
	if bMantissa == 0 or (aMantissa ~= 0 and difference > MAX_EXPONENT_DIFFERENCE) then
		return new(aMantissa, aExponent)
	elseif aMantissa == 0 or difference < -MAX_EXPONENT_DIFFERENCE then
		return new(bMantissa, bExponent)
	elseif difference >= 0 then
		-- The lookup only misses for exponents that are not whole numbers.
		mantissa = aMantissa + bMantissa / (POWERS[difference + 1] or 10 ^ difference)
		exponent = aExponent
	else
		mantissa = aMantissa / (POWERS[1 - difference] or 10 ^ -difference) + bMantissa
		exponent = bExponent
	end

	local size = math.abs(mantissa)

	if size >= 1 and size < 100 and exponent - math.floor(exponent) == 0 then
		if size >= 10 then
			mantissa /= 10
			exponent += 1
		end

		mantissa = math.round(mantissa * PRECISION) / PRECISION

		if mantissa >= 10 or mantissa <= -10 then
			mantissa /= 10
			exponent += 1
		end

		return setmetatable({ mantissa = mantissa, exponent = exponent }, Meta) :: any
	end

	return new(mantissa, exponent)
end

--[[
	Subtracts b from a.
]]
function Operations.sub(a: QNumLike, b: QNumLike): QNumValue
	local aMantissa, aExponent, bMantissa, bExponent

	if type(a) == "table" then
		aMantissa, aExponent = a.mantissa, a.exponent
	else
		aMantissa, aExponent = split(a)
	end

	if type(b) == "table" then
		bMantissa, bExponent = b.mantissa, b.exponent
	else
		bMantissa, bExponent = split(b)
	end

	bMantissa = -bMantissa

	local difference = aExponent - bExponent
	local mantissa, exponent

	-- Zero has exponent 0, so it must not count as larger than something like 1e-20.
	if bMantissa == 0 or (aMantissa ~= 0 and difference > MAX_EXPONENT_DIFFERENCE) then
		return new(aMantissa, aExponent)
	elseif aMantissa == 0 or difference < -MAX_EXPONENT_DIFFERENCE then
		return new(bMantissa, bExponent)
	elseif difference >= 0 then
		-- The lookup only misses for exponents that are not whole numbers.
		mantissa = aMantissa + bMantissa / (POWERS[difference + 1] or 10 ^ difference)
		exponent = aExponent
	else
		mantissa = aMantissa / (POWERS[1 - difference] or 10 ^ -difference) + bMantissa
		exponent = bExponent
	end

	local size = math.abs(mantissa)

	if size >= 1 and size < 100 and exponent - math.floor(exponent) == 0 then
		if size >= 10 then
			mantissa /= 10
			exponent += 1
		end

		mantissa = math.round(mantissa * PRECISION) / PRECISION

		if mantissa >= 10 or mantissa <= -10 then
			mantissa /= 10
			exponent += 1
		end

		return setmetatable({ mantissa = mantissa, exponent = exponent }, Meta) :: any
	end

	return new(mantissa, exponent)
end

--[[
	Multiplies two values.

	Formula:
		(a.mantissa * b.mantissa) e (a.exponent + b.exponent)
]]
function Operations.mul(a: QNumLike, b: QNumLike): QNumValue
	local aMantissa, aExponent, bMantissa, bExponent

	if type(a) == "table" then
		aMantissa, aExponent = a.mantissa, a.exponent
	else
		aMantissa, aExponent = split(a)
	end

	if type(b) == "table" then
		bMantissa, bExponent = b.mantissa, b.exponent
	else
		bMantissa, bExponent = split(b)
	end

	local mantissa = aMantissa * bMantissa
	local exponent = aExponent + bExponent
	local size = math.abs(mantissa)

	if size >= 1 and size < 100 and exponent - math.floor(exponent) == 0 then
		if size >= 10 then
			mantissa /= 10
			exponent += 1
		end

		mantissa = math.round(mantissa * PRECISION) / PRECISION

		if mantissa >= 10 or mantissa <= -10 then
			mantissa /= 10
			exponent += 1
		end

		return setmetatable({ mantissa = mantissa, exponent = exponent }, Meta) :: any
	end

	return new(mantissa, exponent)
end

--[[
	Divides a by b.

	Throws an error if b is zero.
]]
function Operations.div(a: QNumLike, b: QNumLike): QNumValue
	local aMantissa, aExponent, bMantissa, bExponent

	if type(a) == "table" then
		aMantissa, aExponent = a.mantissa, a.exponent
	else
		aMantissa, aExponent = split(a)
	end

	if type(b) == "table" then
		bMantissa, bExponent = b.mantissa, b.exponent
	else
		bMantissa, bExponent = split(b)
	end

	if bMantissa == 0 then
		error("QNum division by zero", 0)
	end

	local mantissa = aMantissa / bMantissa
	local exponent = aExponent - bExponent

	-- Two normalized mantissas give a result between 0.1 and 10.
	if mantissa < 1 and mantissa > -1 then
		mantissa *= 10
		exponent -= 1
	end

	local size = math.abs(mantissa)

	if size >= 1 and size < 100 and exponent - math.floor(exponent) == 0 then
		if size >= 10 then
			mantissa /= 10
			exponent += 1
		end

		mantissa = math.round(mantissa * PRECISION) / PRECISION

		if mantissa >= 10 or mantissa <= -10 then
			mantissa /= 10
			exponent += 1
		end

		return setmetatable({ mantissa = mantissa, exponent = exponent }, Meta) :: any
	end

	return new(mantissa, exponent)
end

--[[
	Raises a value to a regular numeric power.

	Example:
		(1e6)^2 -> 1e12

	Special cases:
		0 ^ 0 is 1, the same as for regular numbers.
		0 ^ -1 throws an error, because it divides by zero.
		(-8) ^ 0.5 throws an error, because the result is not a real number.
]]
function Operations.pow(a: QNumLike, power: number): QNumValue
	if type(power) ~= "number" then
		error(`QNum power must be a regular number, got {typeof(power)}`, 0)
	end

	assert(math.abs(power) < math.huge, "QNum power must be finite")

	local aMantissa, aExponent

	if type(a) == "table" then
		aMantissa, aExponent = a.mantissa, a.exponent
	else
		aMantissa, aExponent = split(a)
	end

	if aMantissa == 0 then
		assert(power >= 0, "QNum cannot raise zero to a negative power")
		return new(if power == 0 then 1 else 0, 0)
	end

	assert(aMantissa > 0 or power % 1 == 0, "QNum cannot raise a negative number to a fractional power")

	local size = math.abs(aMantissa)
	local mantissa = size ^ power
	local exponent = aExponent * power

	-- Too large or small for a regular number, so use logarithms.
	-- They are slightly less precise, which is why they are not used for everything.
	if mantissa > 1e300 or mantissa < 1e-300 then
		local digits = math.log10(size) * power
		local wholeDigits = math.floor(digits)

		mantissa = 10 ^ (digits - wholeDigits)
		exponent += wholeDigits
	end

	-- A negative number stays negative for odd powers.
	if aMantissa < 0 and power % 2 == 1 then
		mantissa = -mantissa
	end

	return new(mantissa, exponent)
end

return Operations
