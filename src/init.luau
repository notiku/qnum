--!strict
--!native
--!optimize 2

local Compare = require("@self/Compare")
local Core = require("@self/Core")
local Format = require("@self/Format")
local Leaderboard = require("@self/Leaderboard")
local Math = require("@self/Math")
local Meta = require("@self/Meta")
local Operations = require("@self/Operations")
local Suffix = require("@self/Suffix")
local Types = require("@self/Types")

-- The plain { mantissa, exponent } table.
export type QNumData = Types.QNumData

-- A QNum with operators and methods. It can be used anywhere QNumData is expected.
export type QNumValue = Types.QNumValue

-- What every function below accepts: a QNum, plain QNumData or a regular number.
export type QNumLike = Types.QNumLike

-- The options of QNum.format.
export type FormatOptions = Types.FormatOptions

local QNum = {}

-- Creates a new QNum value.
QNum.new = Core.new

-- Creates a QNum from a regular Roblox number.
QNum.fromNumber = Core.fromNumber

-- Creates a QNum from a string.
QNum.fromString = Core.fromString

-- Arithmetic. Like everywhere below, each value can be a QNum, plain data or a regular number.
QNum.add = Operations.add
QNum.sub = Operations.sub
QNum.mul = Operations.mul
QNum.div = Operations.div
QNum.pow = Operations.pow

-- Round to a whole number: floor(2.7) -> 2, ceil(2.1) -> 3, round(2.5) -> 3.
QNum.floor = Math.floor
QNum.ceil = Math.ceil
QNum.round = Math.round

-- abs removes the sign, neg flips it.
QNum.abs = Math.abs
QNum.neg = Math.neg

-- The smaller or larger of two values, and a value kept between two others.
QNum.min = Math.min
QNum.max = Math.max
QNum.clamp = Math.clamp

-- Returns the square root.
QNum.sqrt = Math.sqrt

-- Returns the base 10 logarithm as a regular number: 1e400 -> 400.
QNum.log10 = Math.log10

-- Returns -1, 0 or 1 as a regular number.
QNum.sign = Math.sign

-- Returns true if a value is zero.
QNum.isZero = Math.isZero

-- Compare two values.
QNum.eq = Compare.eq
QNum.gt = Compare.gt
QNum.lt = Compare.lt
QNum.gte = Compare.gte
QNum.lte = Compare.lte

-- Format a value for display, in scientific notation or with a suffix.
QNum.format = Format.format
QNum.toScientific = Format.toScientific
QNum.withSuffix = Format.withSuffix

-- Changes the options that format, toScientific, withSuffix and tostring use by default.
QNum.setFormatDefaults = Format.setDefaults

-- Convert between a suffix and its index: 1 <-> "k", 2 <-> "M", ...
QNum.getSuffix = Suffix.getSuffix
QNum.getSuffixIndex = Suffix.getSuffixIndex

-- Clones a QNum.
QNum.clone = Core.clone

-- Normalizes a QNum. Also gives plain data its operators and methods back.
QNum.normalize = Core.normalize

-- Returns true for QNums and for plain { mantissa, exponent } tables.
function QNum.isQNum(value: any): boolean
	return type(value) == "table" and type(value.mantissa) == "number" and type(value.exponent) == "number"
end

local function restoreTable(data: { [any]: any }, seen: { [any]: boolean })
	if seen[data] then
		return
	end

	seen[data] = true

	local metatable = getmetatable(data :: any)

	if QNum.isQNum(data) then
		-- Frozen tables and tables that already belong to something else stay as they are.
		if metatable == nil and not table.isfrozen(data) then
			data.mantissa, data.exponent = Core.parts(data.mantissa, data.exponent)
			setmetatable(data, Meta)
		end
	elseif metatable == nil then
		for _, child in data do
			if type(child) == "table" then
				restoreTable(child, seen)
			end
		end
	end
end

--[[
	Gives every QNum inside loaded data its operators and methods back, and returns the same data.

	DataStores and remotes only keep plain { mantissa, exponent } tables. Call this once on what
	you loaded or received, and `a + b`, `a == b` and `a:Format()` work again:

		local data = QNum.restore(dataStore:GetAsync(key))

	It changes the tables in place and looks through nested tables. Saving the data again works as before.
]]
function QNum.restore<T>(data: T): T
	if type(data) == "table" then
		restoreTable(data :: any, {})
	end

	return data
end

-- Converts a QNum back to a regular number.
QNum.toNumber = Core.toNumber

-- Converts a QNum to an integer that can be stored in an OrderedDataStore.
QNum.toLeaderboard = Leaderboard.toScore

-- Converts an integer from QNum.toLeaderboard back to a QNum.
QNum.fromLeaderboard = Leaderboard.fromScore

-- Object-style calls, such as value:Add(other).
QNum.Add = QNum.add
QNum.Sub = QNum.sub
QNum.Mul = QNum.mul
QNum.Div = QNum.div
QNum.Pow = QNum.pow
QNum.Format = QNum.format

-- Frozen, because every script shares these two.
QNum.zero = QNum.new(0, 0)
QNum.one = QNum.new(1, 0)
table.freeze(QNum.zero)
table.freeze(QNum.one)

-- Everything above goes into the metatable that all QNums share, which is what makes
-- value:Add(other) work. That table is also what this module returns, as in earlier versions.
local meta: any = Meta

for name, member in QNum :: any do
	meta[name] = member
end

meta.__index = Meta

-- Operators, such as a + b and a * 2. Lua derives > and >= from __lt and __le.
-- Comparing with a regular number needs the functions: QNum.gte(a, 100).
meta.__add = QNum.add
meta.__sub = QNum.sub
meta.__mul = QNum.mul
meta.__div = QNum.div
meta.__pow = QNum.pow
meta.__unm = QNum.neg
meta.__eq = QNum.eq
meta.__lt = QNum.lt
meta.__le = QNum.lte

-- Supports tostring(QNum).
function meta.__tostring(value: QNumData): string
	return Format.format(value)
end

return meta :: typeof(QNum)
