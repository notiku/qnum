--!strict
--!native
--!optimize 2

local Core = require("./Core")
local Suffix = require("./Suffix")
local Types = require("./Types")

type QNumLike = Types.QNumLike
type FormatOptions = Types.FormatOptions
type Rounding = Types.Rounding
type Notation = Types.Notation

local POWERS = Core.POWERS

-- A mantissa holds 13 digits: one before the decimal point and 12 after it.
local MANTISSA_DECIMALS = 12
local MANTISSA_SCALE = 1e12

-- Used when a call does not say otherwise. Changed with Format.setDefaults.
local defaultDecimals = 2
local defaultSmallDecimals: number? = nil
local defaultTrim = false
local defaultRounding: Rounding = "down"
local defaultNotation: Notation = "suffix"

local Format = {}

local function checkDecimals(decimals: any, name: string): number
	if type(decimals) ~= "number" or decimals % 1 ~= 0 or decimals < 0 or decimals > 100 then
		error(`QNum format option "{name}" must be a whole number from 0 to 100, got {decimals}`, 0)
	end

	return decimals
end

local function checkRounding(rounding: any): Rounding
	if rounding ~= "down" and rounding ~= "up" and rounding ~= "nearest" then
		error(`QNum format option "rounding" must be "down", "up" or "nearest", got {rounding}`, 0)
	end

	return rounding
end

local function checkNotation(notation: any): Notation
	if notation ~= "suffix" and notation ~= "scientific" then
		error(`QNum format option "notation" must be "suffix" or "scientific", got {notation}`, 0)
	end

	return notation
end

--[[
	Returns decimals, smallDecimals, trim, rounding and notation for a call.
	A number is the short form of { decimals = number }.
]]
local function readOptions(options: (number | FormatOptions)?): (number, number?, boolean, Rounding, Notation)
	if options == nil then
		return defaultDecimals, defaultSmallDecimals, defaultTrim, defaultRounding, defaultNotation
	elseif type(options) == "number" then
		return checkDecimals(options, "decimals"), defaultSmallDecimals, defaultTrim, defaultRounding, defaultNotation
	elseif type(options) ~= "table" then
		error(`QNum format options must be a number or a table, got {typeof(options)}`, 0)
	end

	local decimals, smallDecimals = options.decimals, options.smallDecimals
	local trim, rounding, notation = options.trim, options.rounding, options.notation

	local usedRounding: Rounding = if rounding == nil then defaultRounding else checkRounding(rounding)
	local usedNotation: Notation = if notation == nil then defaultNotation else checkNotation(notation)

	return if decimals == nil then defaultDecimals else checkDecimals(decimals, "decimals"),
		if smallDecimals == nil then defaultSmallDecimals else checkDecimals(smallDecimals, "smallDecimals"),
		if trim == nil then defaultTrim else trim,
		usedRounding,
		usedNotation
end

--[[
	Rounds a number that is stored as a whole number of digits.

	The number is digits / 10 ^ places. The result is that number times 10 ^ decimals,
	as a whole number, together with the decimals that were really used.

	Everything is done with whole numbers, so 1.15 never turns into 1.14.

	Example with 2 decimals, rounding down:
		digits 1159990000000, places 12 (1.15999)  ->  115, 2
]]
local function roundDigits(digits: number, places: number, decimals: number, rounding: Rounding): (number, number)
	-- The digits end after `places` decimals. Decimals beyond that are zeros, which are added as text.
	if decimals >= places then
		return digits, places
	end

	local divisor = POWERS[places - decimals + 1]

	-- More than 22 digits are cut off, so nothing is left of the 13 that exist.
	if not divisor then
		return if rounding == "up" and digits > 0 then 1 else 0, decimals
	end

	local kept = digits // divisor
	local rest = digits % divisor

	if rounding == "up" then
		if rest > 0 then
			kept += 1
		end
	elseif rounding == "nearest" then
		if rest * 2 >= divisor then
			kept += 1
		end
	end

	return kept, decimals
end

-- TWO_DIGITS[n + 1] is n written with two digits: "00" to "99".
local TWO_DIGITS: { string } = table.create(100, "")

for number = 0, 99 do
	TWO_DIGITS[number + 1] = string.format("%02d", number)
end

local SUFFIXES = Suffix.byIndex

-- WITH_POINT[n] writes a whole part, n decimals and an ending in one go: (1, 25, "k") -> "1.25k".
local WITH_POINT: { string } = {}
local NEGATIVE_WITH_POINT: { string } = {}

for decimals = 1, 22 do
	WITH_POINT[decimals] = "%d.%0" .. decimals .. "d%s"
	NEGATIVE_WITH_POINT[decimals] = "-%d.%0" .. decimals .. "d%s"
end

--[[
	Writes a whole number as text with a decimal point and an ending: 125 with 2 decimals -> "1.25k".

	`decimals` is how many of the digits belong behind the point,
	and `wanted` is how many decimals the text should show.
]]
local function write(
	kept: number,
	decimals: number,
	wanted: number,
	trim: boolean,
	negative: boolean,
	ending: string
): string
	if trim then
		while decimals > 0 and kept % 10 == 0 do
			kept //= 10
			decimals -= 1
		end

		wanted = decimals
	end

	-- Never "-0".
	if kept == 0 then
		negative = false
	end

	-- The usual case in one step.
	if wanted == decimals and decimals <= 22 then
		if decimals == 0 then
			return string.format(if negative then "-%d%s" else "%d%s", kept, ending)
		end

		local scale = POWERS[decimals + 1]

		return string.format(
			if negative then NEGATIVE_WITH_POINT[decimals] else WITH_POINT[decimals],
			kept // scale,
			kept % scale,
			ending
		)
	end

	local text = string.format("%d", kept)

	if decimals > 0 then
		-- 5 with 30 decimals starts with "0.000", so fill up with zeros before placing the point.
		if #text <= decimals then
			text = string.rep("0", decimals - #text + 1) .. text
		end

		text = string.sub(text, 1, #text - decimals) .. "." .. string.sub(text, -decimals)
	else
		text ..= "."
	end

	-- Decimals beyond the 13 digits of a QNum are zeros.
	return (if negative then "-" else "") .. text .. string.rep("0", wanted - decimals) .. ending
end

--[[
	Returns the size of a value as 13 digits, its exponent and whether it is negative.
	0.3 is 3000000000000 with exponent -1.
]]
local function readDigits(value: QNumLike): (number, number, boolean)
	local mantissa, exponent

	if type(value) == "table" then
		mantissa, exponent = value.mantissa, value.exponent

		-- Plain tables written by hand may not be normalized.
		if mantissa ~= 0 and (mantissa >= 10 or mantissa <= -10 or (mantissa < 1 and mantissa > -1)) then
			mantissa, exponent = Core.parts(mantissa, exponent)
		end
	else
		mantissa, exponent = Core.split(value)
	end

	local digits = math.round(math.abs(mantissa) * MANTISSA_SCALE)

	-- A mantissa such as 9.99999999999999, which only a table written by hand can hold.
	if digits >= 10 * MANTISSA_SCALE then
		return MANTISSA_SCALE, exponent + 1, mantissa < 0
	end

	return digits, exponent, mantissa < 0
end

local function scientificText(
	digits: number,
	exponent: number,
	negative: boolean,
	decimals: number,
	trim: boolean,
	rounding: Rounding
): string
	local kept, used = roundDigits(digits, MANTISSA_DECIMALS, decimals, rounding)

	-- 9.999 rounded to 10.00 is written as 1.00 with the next exponent.
	if kept >= 10 * POWERS[used + 1] then
		kept = POWERS[used + 1]
		exponent += 1
	end

	-- Joining text with a number is faster, but writes exponents from 1e15 on as "1e+15".
	local ending = if exponent > -1e15 and exponent < 1e15 then "e" .. exponent else string.format("e%d", exponent)

	return write(kept, used, decimals, trim, negative, ending)
end

local function suffixText(
	digits: number,
	exponent: number,
	negative: boolean,
	decimals: number,
	trim: boolean,
	rounding: Rounding
): string
	local suffixIndex = math.max(exponent // 3, 0)

	-- Past the last suffix with a name, scientific notation is the only clear way to write a number.
	if suffixIndex > Suffix.LAST_NAMED_INDEX then
		return scientificText(digits, exponent, negative, decimals, trim, rounding)
	end

	-- A suffix covers three digits before the decimal point, so fewer of the 13 digits are decimals.
	local kept, used = roundDigits(digits, MANTISSA_DECIMALS - (exponent - suffixIndex * 3), decimals, rounding)

	-- 999.999k rounded to 1000.00k is written as 1.00M.
	if kept >= 1000 * POWERS[used + 1] then
		if suffixIndex == Suffix.LAST_NAMED_INDEX then
			return scientificText(MANTISSA_SCALE, suffixIndex * 3 + 3, negative, decimals, trim, rounding)
		end

		kept = POWERS[used + 1]
		suffixIndex += 1
	end

	return write(kept, used, decimals, trim, negative, Suffix.getSuffix(suffixIndex))
end

--[[
	Formats a QNum using scientific notation.

	Example:
		1.25e6
]]
function Format.toScientific(value: QNumLike, options: (number | FormatOptions)?): string
	local decimals, trim, rounding = defaultDecimals, defaultTrim, defaultRounding

	if options ~= nil then
		local _
		decimals, _, trim, rounding = readOptions(options)
	end

	local digits, exponent, negative = readDigits(value)

	-- Short route for the usual options: "1.25e6". Gives the same text as scientificText.
	if decimals == 2 and rounding == "down" and not trim and exponent > -1e15 and exponent < 1e15 then
		local hundredths = digits // 1e10
		local text = hundredths // 100 .. "." .. TWO_DIGITS[hundredths % 100 + 1] .. "e" .. exponent

		return if negative then "-" .. text else text
	end

	return scientificText(digits, exponent, negative, decimals, trim, rounding)
end

--[[
	Formats a QNum using generated suffixes, also below 1000.

	Example:
		1.25e6 -> 1.25M
		5      -> 5.00
]]
function Format.withSuffix(value: QNumLike, options: (number | FormatOptions)?): string
	local decimals, trim, rounding = defaultDecimals, defaultTrim, defaultRounding

	if options ~= nil then
		local _
		decimals, _, trim, rounding = readOptions(options)
	end

	local digits, exponent, negative = readDigits(value)

	if digits == 0 then
		return "0"
	end

	return suffixText(digits, exponent, negative, decimals, trim, rounding)
end

--[[
	Formats a QNum for normal display. Digits are cut off unless the options say otherwise,
	so a player never sees more than they have.

	1000 and up uses suffixes:      1250 -> "1.25k", 999999 -> "999.99k"
	1 to 1000 drops the decimals:   12.7 -> "12", -1.5 -> "-1"
	Below 1 keeps them:             0.25 -> "0.25", 0.999 -> "0.99", 0.001 -> "0"

	Options:
		decimals       decimals next to a suffix (2)
		smallDecimals  decimals below 1000 (none from 1 to 1000, `decimals` below 1)
		trim           true drops zeros at the end: "60.00k" -> "60k"
		rounding       "down" (cut off), "up" (away from zero) or "nearest"
		notation       "suffix" or "scientific", for 1000 and up

	A number instead of a table is the short form of { decimals = number }.
]]
function Format.format(value: QNumLike, options: (number | FormatOptions)?): string
	local decimals, smallDecimals, trim, rounding, notation =
		defaultDecimals, defaultSmallDecimals, defaultTrim, defaultRounding, defaultNotation

	if options ~= nil then
		decimals, smallDecimals, trim, rounding, notation = readOptions(options)
	end

	-- The same as readDigits, written out because this is the function games call most.
	local mantissa, exponent

	if type(value) == "table" then
		mantissa, exponent = value.mantissa, value.exponent

		if mantissa ~= 0 and (mantissa >= 10 or mantissa <= -10 or (mantissa < 1 and mantissa > -1)) then
			mantissa, exponent = Core.parts(mantissa, exponent)
		end
	else
		mantissa, exponent = Core.split(value)
	end

	if mantissa == 0 then
		return "0"
	end

	local negative = mantissa < 0
	local digits = math.round(math.abs(mantissa) * MANTISSA_SCALE)

	-- A mantissa such as 9.99999999999999, which only a table written by hand can hold.
	if digits >= 10 * MANTISSA_SCALE then
		digits = MANTISSA_SCALE
		exponent += 1
	end

	if exponent < 3 then
		-- Short route for whole numbers from 1 to 1000 with the usual options: 115 -> "115".
		if exponent >= 0 and smallDecimals == nil and rounding == "down" then
			local whole = digits // POWERS[13 - exponent]

			return if negative then "-" .. whole else tostring(whole)
		end

		local wanted = smallDecimals or if exponent >= 0 then 0 else decimals
		local kept, used = roundDigits(digits, MANTISSA_DECIMALS - exponent, wanted, rounding)

		if kept == 0 then
			return "0"
		end

		local scale = POWERS[used + 1]

		-- Below 1000, unless rounding reached 1000.
		if not scale or kept < 1000 * scale then
			return write(kept, used, wanted, trim, negative, "")
		end

		digits, exponent = MANTISSA_SCALE, 3
	end

	if notation == "scientific" then
		return scientificText(digits, exponent, negative, decimals, trim, rounding)
	end

	-- Short route for the usual options: 1250 -> "1.25k". Gives the same text as suffixText.
	if decimals == 2 and rounding == "down" and not trim then
		local suffixIndex = exponent // 3
		local suffix = SUFFIXES[suffixIndex]

		if suffix then
			-- Cuts off all but two decimals. 12.345k has two digits before the point more than 1.2345k.
			local hundredths = digits // POWERS[11 - (exponent - suffixIndex * 3)]
			local text = hundredths // 100 .. "." .. TWO_DIGITS[hundredths % 100 + 1] .. suffix

			return if negative then "-" .. text else text
		end
	end

	return suffixText(digits, exponent, negative, decimals, trim, rounding)
end

--[[
	Sets what format, toScientific, withSuffix and tostring use when a call does not say otherwise.
	Options that are left out go back to the built-in ones, so an empty table resets everything.
	The server and each client have their own defaults.

	Example:
		Format.setDefaults({ trim = true, rounding = "nearest" })
]]
function Format.setDefaults(options: FormatOptions)
	if type(options) ~= "table" then
		error(`QNum.setFormatDefaults expected a table, got {typeof(options)}`, 0)
	end

	local decimals, smallDecimals = options.decimals, options.smallDecimals
	local trim, rounding, notation = options.trim, options.rounding, options.notation

	-- Check everything first, so a wrong option changes nothing.
	local newDecimals = if decimals == nil then 2 else checkDecimals(decimals, "decimals")
	local newSmallDecimals = if smallDecimals == nil then nil else checkDecimals(smallDecimals, "smallDecimals")
	local newRounding: Rounding = if rounding == nil then "down" else checkRounding(rounding)
	local newNotation: Notation = if notation == nil then "suffix" else checkNotation(notation)

	defaultDecimals = newDecimals
	defaultSmallDecimals = newSmallDecimals
	defaultTrim = trim == true
	defaultRounding = newRounding
	defaultNotation = newNotation
end

return Format
