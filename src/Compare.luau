--!strict
--!native

local Types = require("./Types")

type QNumData = Types.QNumData

local Compare = {}

--[[
	Returns a positive number if a is greater, a negative number if b is greater, and 0 if they are equal.
]]
local function compare(a: QNumData, b: QNumData): number
	-- The product is only positive when both have the same sign and neither is zero.
	-- In every other case the mantissas alone decide.
	if a.exponent == b.exponent or a.mantissa * b.mantissa <= 0 then
		return a.mantissa - b.mantissa
	end

	-- For negative numbers, the larger exponent is the smaller number.
	return if a.mantissa > 0 then a.exponent - b.exponent else b.exponent - a.exponent
end

--[[
	Returns true if both QNums represent the same number.
]]
function Compare.eq(a: QNumData, b: QNumData): boolean
	return compare(a, b) == 0
end

--[[
	Returns true if a is greater than b.
]]
function Compare.gt(a: QNumData, b: QNumData): boolean
	return compare(a, b) > 0
end

--[[
	Returns true if a is less than b.
]]
function Compare.lt(a: QNumData, b: QNumData): boolean
	return compare(a, b) < 0
end

--[[
	Returns true if a is greater than or equal to b.
]]
function Compare.gte(a: QNumData, b: QNumData): boolean
	return compare(a, b) >= 0
end

--[[
	Returns true if a is less than or equal to b.
]]
function Compare.lte(a: QNumData, b: QNumData): boolean
	return compare(a, b) <= 0
end

return Compare
