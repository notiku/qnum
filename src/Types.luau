--!strict

-- The plain data behind every QNum. This is what survives saving and remotes,
-- and every static QNum function accepts it.
export type QNumData = {
	mantissa: number,
	exponent: number,
}

type Methods = {
	Add: (self: QNumData, other: QNumData) -> QNumValue,
	Sub: (self: QNumData, other: QNumData) -> QNumValue,
	Mul: (self: QNumData, other: QNumData) -> QNumValue,
	Div: (self: QNumData, other: QNumData) -> QNumValue,
	Pow: (self: QNumData, power: number) -> QNumValue,
	Format: (self: QNumData, decimals: number?) -> string,
}

type Metatable = {
	__index: Methods,
	__add: (a: QNumData, b: QNumData) -> QNumValue,
	__sub: (a: QNumData, b: QNumData) -> QNumValue,
	__mul: (a: QNumData, b: QNumData) -> QNumValue,
	__div: (a: QNumData, b: QNumData) -> QNumValue,
	__pow: (a: QNumData, power: number) -> QNumValue,
	__eq: (a: QNumData, b: QNumData) -> boolean,
	__lt: (a: QNumData, b: QNumData) -> boolean,
	__le: (a: QNumData, b: QNumData) -> boolean,
	__tostring: (value: QNumData) -> string,
}

-- A QNum with operators and methods, as returned by the QNum functions.
export type QNumValue = setmetatable<QNumData, Metatable>

return {}
