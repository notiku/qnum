--!strict
--!native

local Compare = require("@self/Compare")
local Core = require("@self/Core")
local Format = require("@self/Format")
local Leaderboard = require("@self/Leaderboard")
local Operations = require("@self/Operations")
local Suffix = require("@self/Suffix")
local Types = require("@self/Types")

-- The plain { mantissa, exponent } table. Every function below accepts it.
export type QNumData = Types.QNumData

-- A QNum with operators and methods. It can be used anywhere QNumData is expected.
export type QNumValue = Types.QNumValue

local QNum = {}
QNum.__index = QNum

-- Adds operators and methods to a freshly created table.
local function wrap(data: QNumData): QNumValue
	return setmetatable(data, QNum) :: any
end

-- Creates a new QNum value.
function QNum.new(mantissa: number?, exponent: number?): QNumValue
	return wrap(Core.new(mantissa, exponent))
end

-- Creates a QNum from a regular Roblox number.
function QNum.fromNumber(numberValue: number): QNumValue
	return wrap(Core.fromNumber(numberValue))
end

-- Creates a QNum from a string.
function QNum.fromString(text: string): QNumValue
	return wrap(Core.fromString(text))
end

-- Adds two QNums.
function QNum.add(a: QNumData, b: QNumData): QNumValue
	return wrap(Operations.add(a, b))
end

-- Subtracts b from a.
function QNum.sub(a: QNumData, b: QNumData): QNumValue
	return wrap(Operations.sub(a, b))
end

-- Multiplies two QNums.
function QNum.mul(a: QNumData, b: QNumData): QNumValue
	return wrap(Operations.mul(a, b))
end

-- Divides a by b.
function QNum.div(a: QNumData, b: QNumData): QNumValue
	return wrap(Operations.div(a, b))
end

-- Raises a QNum to a numeric power.
function QNum.pow(a: QNumData, power: number): QNumValue
	return wrap(Operations.pow(a, power))
end

-- Compare two QNums.
QNum.eq = Compare.eq
QNum.gt = Compare.gt
QNum.lt = Compare.lt
QNum.gte = Compare.gte
QNum.lte = Compare.lte

-- Format a QNum for display, in scientific notation or with a suffix.
QNum.format = Format.format
QNum.toScientific = Format.toScientific
QNum.withSuffix = Format.withSuffix

-- Convert between a suffix and its index: 1 <-> "k", 2 <-> "M", ...
QNum.getSuffix = Suffix.getSuffix
QNum.getSuffixIndex = Suffix.getSuffixIndex

-- Clones a QNum.
function QNum.clone(value: QNumData): QNumValue
	return wrap(Core.clone(value))
end

-- Normalizes a QNum. Also gives plain data its operators and methods back.
function QNum.normalize(value: QNumData): QNumValue
	return wrap(Core.normalize(value))
end

-- Converts a QNum back to a regular number.
QNum.toNumber = Core.toNumber

-- Converts a QNum to an integer that can be stored in an OrderedDataStore.
QNum.toLeaderboard = Leaderboard.toScore

-- Converts an integer from QNum.toLeaderboard back to a QNum.
function QNum.fromLeaderboard(score: number): QNumValue
	return wrap(Leaderboard.fromScore(score))
end

-- Object-style calls, such as value:Add(other).
QNum.Add = QNum.add
QNum.Sub = QNum.sub
QNum.Mul = QNum.mul
QNum.Div = QNum.div
QNum.Pow = QNum.pow
QNum.Format = QNum.format

-- Operators, such as a + b. Lua derives > and >= from __lt and __le.
QNum.__add = QNum.add
QNum.__sub = QNum.sub
QNum.__mul = QNum.mul
QNum.__div = QNum.div
QNum.__pow = QNum.pow
QNum.__eq = QNum.eq
QNum.__lt = QNum.lt
QNum.__le = QNum.lte

-- Supports tostring(QNum).
function QNum.__tostring(value: QNumData): string
	return QNum.format(value)
end

-- Frozen, because every script shares these two.
QNum.zero = QNum.new(0, 0)
QNum.one = QNum.new(1, 0)
table.freeze(QNum.zero)
table.freeze(QNum.one)

return QNum
