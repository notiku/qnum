--!strict
-- Never executed. It only has to pass the strict type checker (see the README).

local QNum = require("../src")

type SaveData = {
	gold: QNum.QNumData,
}

local a: QNum.QNumValue = QNum.new(1, 3)
local b: QNum.QNumValue = QNum.fromString("2.5M")
local plain: QNum.QNumData = { mantissa = 5, exponent = 2 }
local save: SaveData = { gold = QNum.zero }

-- Operators return QNums, so they can be chained.
local total: QNum.QNumValue = (a + b - a) * b / a ^ 2
local comparisons: { boolean } = { a < b, a <= b, a > b, a >= b, a == b }

-- Methods can be chained too.
local text: string = a:Add(b):Sub(a):Mul(b):Div(a):Pow(2):Format(1)

-- Static functions accept plain data, QNums and a mix of both.
local mixed: QNum.QNumValue = QNum.add(plain, a)
local affordable: boolean = QNum.gte(save.gold, plain)
local label: string = QNum.format(plain)
local withMethods: QNum.QNumValue = QNum.normalize(plain)

-- QNums can be stored where plain data is expected.
save.gold = QNum.sub(save.gold, plain)

return { total, comparisons, text, mixed, affordable, label, withMethods }
