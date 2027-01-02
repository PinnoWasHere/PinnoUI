local stub = require("stub")

-- Walks what Daylight UI holds in memory: every table and function upvalue reachable from its core and its
-- modules, its frames' own fields and scripts, and the fake game's waiting timers. And notes each read of live
-- state while a preview draws. test_preview_isolation.lua holds the surface previews to both.

local I = {}

local MODULES = { "nameplates", "buffs", "actionbars", "tooltip", "infopanel" }

local function isRegion(v) return type(v) == "table" and rawget(v, "__type") ~= nil end

local function parentOf(f)
    local ok, p = pcall(function() return f:GetParent() end)
    return ok and p or nil
end

-- Whether region f stands in one of roots (a set).
local function under(f, roots)
    for _ = 1, 60 do
        if not f then return false end
        if roots[f] then return true end
        f = parentOf(f)
    end
    return false
end

local function daylights(fn)
    local src = debug.getinfo(fn, "S").source or ""
    return src:find("DaylightUI", 1, true) ~= nil and not src:find("PenUltimateUI", 1, true) and not src:find("[/\\]tests[/\\]")
end

-- The functions waiting on the fake game's timers. The harness wraps the stub's runner, so it is looked for in
-- what the runner calls too.
function I.Timers()
    local function find(f, depth)
        for i = 1, 60 do
            local name, v = debug.getupvalue(f, i)
            if not name then return nil end
            if name == "timers" and type(v) == "table" then return v end
            local inner = depth > 0 and type(v) == "function" and find(v, depth - 1)
            if inner then return inner end
        end
    end
    return find(stub.RunTimers, 3) or error("isolation: the stub's timers")
end

local function word(k)
    if type(k) == "table" then return isRegion(k) and "<region>" or "<table>" end
    if type(k) == "function" then return "<function>" end
    if type(k) == "number" then return "#" end
    return tostring(k)
end

-- visit(container, key, value, path) for every entry; no region skip(v) names is gone into.
local function walk(visit, skip)
    local seen, queue, at = {}, {}, 1
    local function add(v, path)
        local t = type(v)
        if (t ~= "table" and t ~= "function") or seen[v] or v == _G or v == stub then return end
        if t == "function" and not daylights(v) then return end
        if t == "table" and isRegion(v) and skip(v) then return end
        seen[v] = true
        queue[#queue + 1] = { v, path }
    end
    add(rawget(_G, "DaylightUI"), "DUI")
    for _, m in ipairs(MODULES) do add(stub[m], m) end
    for _, f in ipairs(I.Timers()) do add(f, "timer") end
    while queue[at] do
        local v, path = queue[at][1], queue[at][2]
        queue[at] = false
        at = at + 1
        if type(v) == "function" then
            for i = 1, 255 do
                local name, u = debug.getupvalue(v, i)
                if not name then break end
                visit(v, name, u, path .. "^" .. name)
                add(u, path .. "^" .. name)
            end
        else
            local region = isRegion(v)
            for k, x in next, v do
                if not (region and type(k) == "string" and k:sub(1, 2) == "__" and k ~= "__scripts") then
                    local p = path .. "." .. word(k)
                    visit(v, k, x, p)
                    add(k, p .. "(key)")
                    add(x, p)
                end
            end
        end
    end
end

local function fixtures(roots)
    local known = {}
    return function(v)
        if not isRegion(v) then return false end
        if known[v] == nil then known[v] = under(v, roots) end
        return known[v]
    end
end

-- Every place that holds a region under roots (a set): { [path] = how many }.
function I.Holding(roots)
    local out, fixture = {}, fixtures(roots)
    walk(function(_, k, v, path)
        if fixture(k) or fixture(v) then out[path] = (out[path] or 0) + 1 end
    end, fixture)
    return out
end

-- What Daylight UI holds now; pass it to Changed.
function I.Snapshot(roots)
    local held, paths = {}, {}
    walk(function(c, k, v, path)
        local t = held[c]
        if not t then t = {}; held[c], paths[c] = t, path:match("^(.*)[%.%^]") end
        t[k] = v
    end, fixtures(roots))
    return { held = held, paths = paths, timers = { unpack(I.Timers()) } }
end

local function show(v)
    if type(v) == "table" then return isRegion(v) and "a region" or "a table" end
    return type(v) == "function" and "a function" or tostring(v)
end

-- Each entry of snapshot s that is another value now, or new in a container it held, and each timer of
-- Daylight UI's begun since: sorted lines "path: before -> now".
function I.Changed(s)
    local out = {}
    local function note(c, k, was, now)
        out[#out + 1] = ("%s.%s: %s -> %s"):format(s.paths[c], word(k), show(was), show(now))
    end
    for c, was in pairs(s.held) do
        local now = {}
        if type(c) == "function" then
            for i = 1, 255 do
                local name, u = debug.getupvalue(c, i)
                if not name then break end
                now[name] = u
            end
        else
            local region = isRegion(c)
            for k, v in next, c do
                if not (region and type(k) == "string" and k:sub(1, 2) == "__" and k ~= "__scripts") then now[k] = v end
            end
        end
        for k, v in pairs(was) do if now[k] ~= v and v == v then note(c, k, v, now[k]) end end
        for k, v in pairs(now) do if was[k] == nil then note(c, k, nil, v) end end
    end
    local waiting = {}
    for _, f in ipairs(s.timers) do waiting[f] = true end
    for _, f in ipairs(I.Timers()) do
        if not waiting[f] and daylights(f) then out[#out + 1] = "timer: begun by Daylight UI, " .. debug.getinfo(f, "S").short_src:match("[^/\\]*$") end
    end
    table.sort(out)
    return out
end

-- == Live reads ==

local LIVE = { "^Unit%u", "^GetUnit", "^GetAction", "^HasAction", "^IsUsable", "^IsAction", "^IsCurrentAction", "^IsAutoRepeat",
    "^GetShapeshift", "^GetInventory", "^GetMoney$", "^GetCombat", "^GetCrit", "^GetHaste", "^GetMastery", "^GetDodge", "^GetParry",
    "^GetBlock", "^GetArmor", "^GetSpellBonus", "^GetSpellCrit", "^GetManaRegen", "^GetPower", "^GetComboPoints", "^GetXP",
    "^GetRested", "^GetNumGuild", "^GetGuild", "^IsInGuild", "^IsInGroup", "^IsInRaid", "^GetNumGroup", "^BNGet", "^GetNetStats",
    "^GetFramerate", "^GetZone", "^GetSubZone", "^GetPet", "^GetTotem", "^GetThreat", "^GetSpecialization", "^GetLoot", "^GetGameTime" }
local SPACES = { "C_UnitAuras", "C_ActionBar", "C_Container", "C_FriendList", "C_NamePlate", "C_TooltipInfo", "C_PvP", "C_PaperDollInfo",
    "C_CurrencyInfo", "C_QuestLog", "C_Map", "C_SwingTimer" }
local SPELL = { "GetSpellCooldown", "GetSpellCooldownDuration", "GetSpellCharges", "GetSpellPowerCost", "IsSpellUsable", "IsSpellInRange",
    "IsCurrentSpell", "IsAutoRepeatSpell" }

-- The callers of a game function, nearest first: "file:line < file:line".
local function caller()
    local out, level = {}, 3
    while #out < 5 do
        local d = debug.getinfo(level, "Sl")
        if not d then break end
        if d.what ~= "C" then out[#out + 1] = d.short_src:match("[^/\\]*$") .. ":" .. d.currentline end
        level = level + 1
    end
    return table.concat(out, " < ")
end

-- A read of the fake game's own.
local function idle()
    local d = debug.getinfo(3, "S")
    return d ~= nil and (d.source or ""):find("[/\\]tests[/\\]") ~= nil
end

-- Counts reads of live state from the next load on: { on = whether it counts, reads = { [name] = n } }. Every
-- file takes its own local of a game function as it loads, so the counters go in before the addons do.
function I.Spy()
    local spy = { on = false, reads = {}, from = {} }
    local undo = {}
    local function wrap(t, k, name)
        local real = rawget(t, k)
        if type(real) ~= "function" then return end
        local function counted(...)
            if spy.on and not idle() then
                spy.reads[name] = (spy.reads[name] or 0) + 1
                spy.from[name] = spy.from[name] or caller()
            end
            return real(...)
        end
        rawset(t, k, counted)
        undo[#undo + 1] = function() if rawget(t, k) == counted then rawset(t, k, real) end end
    end
    local load = stub.LoadPlugin
    stub.LoadPlugin = function(o)
        stub.LoadPlugin = load
        local before = o.before
        o.before = function(...)
            if before then before(...) end
            local names = {}
            for k in next, _G do names[#names + 1] = k end
            for _, k in ipairs(names) do
                if type(k) == "string" then
                    for _, p in ipairs(LIVE) do if k:find(p) then wrap(_G, k, k) break end end
                end
            end
            for _, space in ipairs(SPACES) do
                local t = rawget(_G, space)
                if type(t) == "table" then
                    local keys = {}
                    for k in next, t do keys[#keys + 1] = k end
                    for _, k in ipairs(keys) do if type(k) == "string" then wrap(t, k, space .. "." .. k) end end
                end
            end
            for _, k in ipairs(SPELL) do if type(C_Spell) == "table" then wrap(C_Spell, k, "C_Spell." .. k) end end
            if type(C_Item) == "table" then wrap(C_Item, "IsItemInRange", "C_Item.IsItemInRange") end
            stub.onReset = stub.onReset or {}
            table.insert(stub.onReset, function() for _, f in ipairs(undo) do f() end end)
        end
        return load(o)
    end
    return spy
end

function I.Reads(spy)
    local out = {}
    for name, n in pairs(spy.reads) do out[#out + 1] = name .. " x" .. n end
    table.sort(out)
    return table.concat(out, ", ")
end

return I
