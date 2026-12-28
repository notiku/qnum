--!strict

local Constants = require("./Constants")

-- Suffixes with a name end at index 1000 (10^3000). Larger ones look like "e3003".
local LAST_NAMED_INDEX = 1000

local SuffixByIndex: { [number]: string } = {}
local IndexBySuffix: { [string]: number } = {}

-- Lookup for other casing, such as "K" or "qd". 0 means that several suffixes match.
local IndexByLowercase: { [string]: number } = {}

local Suffix = {}

Suffix.LAST_NAMED_INDEX = LAST_NAMED_INDEX

-- The named suffixes by index, for code that looks up many of them.
Suffix.byIndex = SuffixByIndex

--[[
	Generates a suffix for a suffix index using American short-scale naming.

	Index examples:
		1   -> k       (thousand,   10^3)
		2   -> M       (million,    10^6)
		3   -> B       (billion,    10^9)
		4   -> T       (trillion,   10^12)
		5   -> Qd      (quadrillion, 10^15)
		11  -> Dc      (decillion,  10^33)
		12  -> UDc     (undecillion, 10^36)
		21  -> Vg      (vigintillion, 10^63)
		101 -> Ce      (centillion, 10^303)
		111 -> DcCe    (decicentillion, 10^333)
]]
local function generateSuffix(index: number): string
	if index <= #Constants.SETS then
		return Constants.SETS[index]
	end

	-- n is the ordinal in the -illion sequence (million=1, billion=2, ...).
	local n = index - 1
	local ones = n % 10
	local tens = n // 10 % 10
	local hundreds = n // 100

	return Constants.FIRST_ONES[ones + 1] .. Constants.SECOND_ONES[tens + 1] .. Constants.THIRD_ONES[hundreds + 1]
end

for index = 1, LAST_NAMED_INDEX do
	local suffix = generateSuffix(index)
	local lowercase = string.lower(suffix)

	SuffixByIndex[index] = suffix
	IndexBySuffix[suffix] = index
	IndexByLowercase[lowercase] = if IndexByLowercase[lowercase] == nil then index else 0
end

--[[
	Returns the suffix for a suffix index.

	Useful for testing or custom UI.
]]
function Suffix.getSuffix(index: number): string
	if index <= 0 then
		return ""
	end

	return SuffixByIndex[index] or string.format("e%d", index * 3)
end

--[[
	Returns the suffix index for a suffix, or nil if it is unknown.

	An exact match wins. Other casing only works when it can mean just one suffix.
]]
function Suffix.getSuffixIndex(suffix: string): number?
	local index = IndexBySuffix[suffix] or IndexByLowercase[string.lower(suffix)]

	if index and index > 0 then
		return index
	end

	-- Generated suffixes such as "e3003".
	local exponent = tonumber(string.match(suffix, "^e(%d+)$"))

	if exponent and exponent % 3 == 0 and exponent > LAST_NAMED_INDEX * 3 then
		return exponent / 3
	end

	return nil
end

return Suffix
