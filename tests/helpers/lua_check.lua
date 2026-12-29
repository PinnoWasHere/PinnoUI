-- lua_ast checked against LuaJIT itself. require("lua_check") returns check(src): nil when
-- LuaJIT loads src and both lua_ast's token stream and its parse, printed back, compile to the
-- same bytecode as src; otherwise what failed.
--
-- The bytecode is compared through jit.util: each function's instructions, constants, child
-- functions and upvalue names. Line numbers are left out, since the printed source is laid
-- out anew. A template table is compared by its contents, because LuaJIT orders its slots by
-- the process's string table and string.dump of the same source can differ between loads.

local A = require("lua_ast")
local ju = require("jit.util")

local function ser(v)
    if type(v) == "string" then return string.format("%q", v) end
    if type(v) == "table" then
        local ks = {}
        for k, x in pairs(v) do ks[#ks + 1] = "[" .. ser(k) .. "]=" .. ser(x) end
        table.sort(ks)
        return "{" .. table.concat(ks, ",") .. "}"
    end
    if type(v) == "number" then return "number:" .. string.format("%.17g", v) end
    return type(v) .. ":" .. tostring(v)
end

local function walk(fn, out)
    local info = ju.funcinfo(fn)
    out[#out + 1] = string.format("F %d %s %d %d %d %d", info.params, tostring(info.isvararg), info.upvalues,
        info.nconsts, info.gcconsts, info.bytecodes)
    for pc = 1, info.bytecodes - 1 do out[#out + 1] = tostring((ju.funcbc(fn, pc))) end
    for i = 0, info.nconsts - 1 do out[#out + 1] = ser(ju.funck(fn, i)) end
    for i = 1, info.gcconsts do
        local k = ju.funck(fn, -i)
        if type(k) == "proto" then walk(k, out) else out[#out + 1] = ser(k) end
    end
    for i = 0, info.upvalues - 1 do out[#out + 1] = tostring(ju.funcuvname(fn, i)) end
    return out
end

local function code(src)
    local fn, err = loadstring(src, "=check")
    if not fn then return nil, err end
    return table.concat(walk(fn, {}), "\n")
end

return function(src)
    local want, err = code(src)
    if not want then return "LuaJIT does not load it: " .. err end
    local tk, terr = A.tokens(src)
    if not tk then return "the tokens: " .. terr end
    local vs = {}
    for _, t in ipairs(tk) do
        if t.t ~= "eof" then vs[#vs + 1] = t.v end
    end
    if code(table.concat(vs, " ")) ~= want then return "the token stream compiles to other bytecode" end
    local chunk, perr = A.parse(src)
    if not chunk then return "the parse: " .. perr end
    local ok, printed = pcall(A.print, chunk)
    if not ok then return "the print: " .. tostring(printed) end
    if code(printed) ~= want then return "the parse, printed, compiles to other bytecode" end
end
