--!strict

-- The metatable that every QNum shares. init.luau fills it with the functions and operators.
-- It lives in its own module, so the modules that create QNums can attach it right away
-- instead of returning plain tables that have to be wrapped afterwards.
local Meta = {}

return Meta
