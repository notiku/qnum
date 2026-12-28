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

-- Regular numbers work in functions and operators.
local doubled: QNum.QNumValue = a * 2 + 1 - QNum.mul(plain, 0.5) / 3
local enough: boolean = QNum.gte(save.gold, 100) and QNum.isZero(0)
local anything: QNum.QNumLike = if enough then 5 else a
local negative: QNum.QNumValue = -a

-- Maths helpers return QNums, except the ones that describe a value.
local whole: QNum.QNumValue = QNum.floor(a) + QNum.ceil(plain) + QNum.round(2.5)
local limited: QNum.QNumValue = QNum.clamp(QNum.max(a, 0), QNum.min(b, plain), QNum.sqrt(QNum.abs(b)))
local digits: number = QNum.log10(a) + QNum.sign(plain)

-- Format options.
local options: QNum.FormatOptions =
	{ decimals = 1, smallDecimals = 2, trim = true, rounding = "up", notation = "scientific" }
local price: string = QNum.format(a, options)
	.. QNum.format(plain, 1)
	.. a:Format({ trim = true })
	.. QNum.toScientific(5)
QNum.setFormatDefaults({ rounding = "nearest" })
QNum.setFormatDefaults({})

-- restore returns the type it was given.
local loaded: SaveData = QNum.restore(save)
local isBig: boolean = QNum.isQNum(loaded.gold)

return {
	total,
	comparisons,
	text,
	mixed,
	affordable,
	label,
	withMethods,
	doubled,
	anything,
	negative,
	whole,
	limited,
	digits,
	price,
	isBig,
}
