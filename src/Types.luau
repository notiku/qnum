--!strict

-- The plain data behind every QNum. This is what survives saving and remotes,
-- and every static QNum function accepts it.
export type QNumData = {
	mantissa: number,
	exponent: number,
}

-- What the static QNum functions accept: a QNum, plain QNum data or a regular number.
export type QNumLike = QNumData | number

-- "down" cuts digits off, "up" rounds away from zero, "nearest" rounds to the closest value.
export type Rounding = "down" | "up" | "nearest"

export type Notation = "suffix" | "scientific"

export type FormatOptions = {
	-- Decimals next to a suffix or in scientific notation. 2 unless set.
	decimals: number?,
	-- Decimals below 1000. Unless set: none from 1 to 1000, and `decimals` below 1.
	smallDecimals: number?,
	-- Drops zeros at the end: "60.00k" becomes "60k".
	trim: boolean?,
	-- "down" unless set.
	rounding: Rounding?,
	-- "suffix" unless set.
	notation: Notation?,
}

type Methods = {
	Add: (self: QNumData, other: QNumLike) -> QNumValue,
	Sub: (self: QNumData, other: QNumLike) -> QNumValue,
	Mul: (self: QNumData, other: QNumLike) -> QNumValue,
	Div: (self: QNumData, other: QNumLike) -> QNumValue,
	Pow: (self: QNumData, power: number) -> QNumValue,
	Format: (self: QNumData, options: (number | FormatOptions)?) -> string,
}

type Metatable = {
	__index: Methods,
	__add: (a: QNumLike, b: QNumLike) -> QNumValue,
	__sub: (a: QNumLike, b: QNumLike) -> QNumValue,
	__mul: (a: QNumLike, b: QNumLike) -> QNumValue,
	__div: (a: QNumLike, b: QNumLike) -> QNumValue,
	__pow: (a: QNumLike, power: number) -> QNumValue,
	__unm: (value: QNumData) -> QNumValue,
	__eq: (a: QNumData, b: QNumData) -> boolean,
	__lt: (a: QNumData, b: QNumData) -> boolean,
	__le: (a: QNumData, b: QNumData) -> boolean,
	__tostring: (value: QNumData) -> string,
}

-- A QNum with operators and methods, as returned by the QNum functions.
-- This needs the new type solver. The old one cannot treat a table with operators as plain
-- QNumData, so there a QNumValue is untyped instead of raising errors in code that saves it.
export type QNumValue = setmetatable<QNumData, Metatable>

return {}
