--!strict
--!native
--!optimize 2

local Core = require("./Core")
local Types = require("./Types")

type QNumLike = Types.QNumLike

local Compare = {}

--[[
	Returns a positive number if a is greater, a negative number if b is greater, and 0 if they are equal.
	Each value can be a QNum or a regular number.
]]
local function compare(a: QNumLike, b: QNumLike): number
	local aMantissa, aExponent, bMantissa, bExponent

	if type(a) == "table" then
		aMantissa, aExponent = a.mantissa, a.exponent
	else
		aMantissa, aExponent = Core.split(a)
	end

	if type(b) == "table" then
		bMantissa, bExponent = b.mantissa, b.exponent
	else
		bMantissa, bExponent = Core.split(b)
	end

	-- The product is only positive when both have the same sign and neither is zero.
	-- In every other case the mantissas alone decide.
	if aExponent == bExponent or aMantissa * bMantissa <= 0 then
		return aMantissa - bMantissa
	end

	-- For negative numbers, the larger exponent is the smaller number.
	return if aMantissa > 0 then aExponent - bExponent else bExponent - aExponent
end

Compare.compare = compare

--[[
	Returns true if both values represent the same number.
]]
function Compare.eq(a: QNumLike, b: QNumLike): boolean
	return compare(a, b) == 0
end

--[[
	Returns true if a is greater than b.
]]
function Compare.gt(a: QNumLike, b: QNumLike): boolean
	return compare(a, b) > 0
end

--[[
	Returns true if a is less than b.
]]
function Compare.lt(a: QNumLike, b: QNumLike): boolean
	return compare(a, b) < 0
end

--[[
	Returns true if a is greater than or equal to b.
]]
function Compare.gte(a: QNumLike, b: QNumLike): boolean
	return compare(a, b) >= 0
end

--[[
	Returns true if a is less than or equal to b.
]]
function Compare.lte(a: QNumLike, b: QNumLike): boolean
	return compare(a, b) <= 0
end

return Compare
