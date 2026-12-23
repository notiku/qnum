--!strict

local Core = require("./Core")
local Suffix = require("./Suffix")
local Types = require("./Types")

type QNumData = Types.QNumData

local DEFAULT_DECIMALS = 2

local Format = {}

local function toFixed(number: number, decimals: number): string
	return string.format("%." .. tostring(decimals) .. "f", number)
end

--[[
	Rounds a number for display. If rounding reaches the limit, it moves on to the next unit.

	Example with limit 1000:
		999.99  -> "999.99", false
		999.999 -> "1.00", true
]]
local function roundWithLimit(number: number, decimals: number, limit: number): (string, boolean)
	local text = toFixed(number, decimals)

	if math.abs(tonumber(text) :: number) >= limit then
		return toFixed(number / limit, decimals), true
	end

	return text, false
end

--[[
	Formats a QNum using scientific notation.

	Example:
		1.25e6
]]
function Format.toScientific(value: QNumData, decimals: number?): string
	local text, movedUp = roundWithLimit(value.mantissa, decimals or DEFAULT_DECIMALS, 10)
	local exponent = if movedUp then value.exponent + 1 else value.exponent

	return string.format("%se%d", text, exponent)
end

--[[
	Formats a QNum using generated suffixes.

	Example:
		1.25e6 -> 1.25M
]]
function Format.withSuffix(value: QNumData, decimals: number?): string
	if value.mantissa == 0 then
		return "0"
	end

	local suffixIndex = math.max(value.exponent // 3, 0)
	local number = value.mantissa * 10 ^ (value.exponent - suffixIndex * 3)
	local text, movedUp = roundWithLimit(number, decimals or DEFAULT_DECIMALS, 1000)

	return text .. Suffix.getSuffix(if movedUp then suffixIndex + 1 else suffixIndex)
end

--[[
	Formats a QNum for normal display.

	1000 and up uses suffixes:          1250 -> "1.25k"
	1 to 1000 drops the decimals:       12.7 -> "12", -1.5 -> "-1"
	Below 1 keeps them, never rounding up: 0.25 -> "0.25", 0.999 -> "0.99", 0.001 -> "0"
]]
function Format.format(value: QNumData, decimals: number?): string
	if value.exponent >= 3 then
		return Format.withSuffix(value, decimals)
	end

	local number = Core.toNumber(value)
	local sign = math.sign(number)
	local size = math.abs(number)

	if size >= 1 then
		return tostring(sign * math.floor(size))
	end

	local places = decimals or DEFAULT_DECIMALS
	local scale = 10 ^ places
	-- 0.29 * 100 is 28.999999999999996, so allow for a tiny error before rounding down.
	local digits = math.floor(size * scale + 1e-9)

	return if digits == 0 then "0" else toFixed(sign * digits / scale, places)
end

return Format
