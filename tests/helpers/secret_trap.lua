-- The client's refusals over a fake secret. The fake game's secrets are tables, so `v == nil`,
-- `v or x` and `if v then` pass on them. Inside Trap.with, PenUltimate UI's named files load rewritten
-- (lua_ast's printer) so that every operand, truth test, index and key they read goes through a
-- check that raises on a secret, whatever the operation. That is this project's rule and stricter
-- than the client, which lets a secret number be truth-tested.

local A = require("lua_ast")
local H = require("pu_harness")
local stub = require("stub")

local Trap = {}

-- Every refusal since the last Trap.with, "file: what was read". A guard that swallows the error
-- leaves it here.
Trap.raised = {}

local HOOK = "__pui_secret_trap"

-- What each check reads, by the number it carries.
local reads = {}

local function check(v, n)
    if issecretvalue(v) then
        Trap.raised[#Trap.raised + 1] = reads[n]
        error(reads[n] .. ": a secret value was read", 2)
    end
    return v
end

-- The source at path with its checks in place.
local function rewritten(path)
    local ast, why = A.parse((assert(H.read(path), "cannot read " .. path)))
    assert(ast, path .. ": " .. tostring(why))
    local function use(s)
        local plain = s:gsub(HOOK .. "%(", ""):gsub(", %d+%)", ""):gsub("%s+", " ")
        reads[#reads + 1] = path:match("[^/]+$") .. ": " .. plain:sub(1, 80)
        return HOOK .. "(" .. s .. ", " .. #reads .. ")"
    end
    return A.print(ast, { use = use, test = use, iter = function(s) return s end })
end

local cache = {}

-- Runs f while each of files (names in PenUltimate UI's folder) loads with the checks.
function Trap.with(files, f)
    local set, real, was = {}, loadfile, rawget(_G, HOOK)
    for _, name in ipairs(files) do set[H.ROOT .. name] = true end
    Trap.raised = {}
    _G[HOOK] = check
    _G.loadfile = function(path, ...)
        if not set[path] then return real(path, ...) end
        cache[path] = cache[path] or rewritten(path)
        return assert(loadstring(cache[path], "@" .. path))
    end
    stub.ForgetCompiled()
    local ok, err = xpcall(f, debug.traceback)
    stub.ForgetCompiled()
    _G.loadfile, _G[HOOK] = real, was
    if not ok then error(err, 0) end
end

return Trap
