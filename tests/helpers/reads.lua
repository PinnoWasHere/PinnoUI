local stub = require("stub")

-- Records what a live surface asks: each setting key its code reads, Daylight UI's and PenUltimate UI's, and each game
-- function it calls with the answers it got. The parity sweep (parity_reads.lua) tries what is found here, so a
-- setting or a state nobody listed fails it by name.
--
-- Settings are plain tables whose holders keep them, so each one is emptied in place into a shadow that a metatable
-- answers from. The Lua calls that would see the empty table (pairs, next, rawget, rawset, getmetatable,
-- setmetatable, wipe) are answered from the shadow in the addons' files. A list or a color is one value.

local R = {}

local real = { pairs = pairs, next = next, rawget = rawget, rawset = rawset, getmetatable = getmetatable,
    setmetatable = setmetatable, type = type }
local rget, rset, rnext = real.rawget, real.rawset, real.next

-- Files that ask for the page or a preview, never for the live surface.
local ASIDE = { "Workspace%a*Preview%.lua$", "[/\\]Options%.lua$", "[/\\]Options[/\\]", "[/\\]Sample%.lua$", "[/\\]Preview%a*%.lua$" }

-- Functions that read a setting for their caller.
local FOR_OTHERS = { "DaylightUI[/\\]BarFx%.lua$", "DaylightUI[/\\]Media%.lua$", "DaylightUI[/\\]DB%.lua$", "DaylightUI[/\\]Core%.lua$", "PenUltimateUI[/\\]PenUltimateUI%.lua$" }

-- What asks for no setting: a table told from a frame or a secret by a name no setting has, and the two functions of
-- Daylight UI's that go through whole tables without using a value: whether a table is its own (API.lua ours, asked
-- for each hook), and whether any general setting changed (Nameplates Manager.lua sigOf, every plate drawn again if so).
local NO_SETTING = { GetObjectType = true, __secret = true }
local WALKERS = { ours = "DaylightUI[/\\]API%.lua$", sigOf = "Nameplates[/\\]Manager%.lua$" }

local function any(src, list)
    for _, p in ipairs(list) do if src:find(p) then return true end end
    return false
end

local OFTEN, EVERY = 60, 16

-- == The recorder ==
--
-- R.New{ files = { patterns of the surface's own files }, skip = { more files that are not it } }, made before
-- the addons load. It has
--   keys     { ["Scope:path"] = { [function that read it] = true } }
--   written  { ["Scope:path"] = true } since it was last emptied
--   asked    { [game function] = { [answer] = true } }
--   game     { [game function] = function } answers in the game's place from then on
--   aside    while true (a preview draws), nothing is noted
function R.New(o)

    -- So many addon functions outgrow the compiler's own limits, and it would start over again and again.

    if jit then require("jit.opt").start("maxtrace=16000", "maxmcode=131072", "sizemcode=256") end
    local spy = { keys = {}, written = {}, asked = {}, order = {}, game = {}, aside = false, files = o.files }
    local metas = real.setmetatable({}, { __mode = "k" })     -- converted table -> its { path, shadow, fallback }
    local kinds, byReader, misses = {}, {}, {}
    local frames = real.setmetatable({}, { __mode = "k" })    -- function -> { kind of its file, its name in a report }
    local walker = {}      -- function -> whether it is one of WALKERS

    local function frameOf(func)
        local d = debug.getinfo(func, "S")
        local src = d.source
        local k = kinds[src]
        if k == nil then
            k = src:sub(1, 1) ~= "@" and "none" or any(src, ASIDE) and "aside" or any(src, o.files) and "mine"
                or any(src, FOR_OTHERS) and "getter" or src:find("[/\\]tests[/\\]") and "none" or "other"
            kinds[src] = k
        end
        local f = { kind = k }
        if (k == "mine" or k == "other") and d.what ~= "C" then f.who = d.short_src:match("[^/\\]*$") .. ":" .. d.linedefined end
        frames[func] = f
        return f
    end

    -- Whether the surface's own code is what asks: one of its files is on the stack and no page or preview is.
    -- Answers the function that asks too, as file:line.
    local function asker(from)
        local mine, who = false, nil
        for level = from, from + 40 do
            local d = debug.getinfo(level, "f")
            if not d then break end
            local f = frames[d.func] or frameOf(d.func)
            local k = f.kind
            if k == "aside" then return false end
            if k == "mine" then mine = true end
            if not who then who = f.who end
        end
        return mine, who
    end

    -- A reader is asked after once for each setting it reads, and no more once a setting has three.

    -- walked: the asker goes through the whole table, and reads no key for itself.

    local function note(path, walked, key)
        if spy.aside or NO_SETTING[key] then return end
        local known = byReader[path]
        if known then
            if known.n >= 3 then return end
            local f = debug.getinfo(3, "f")
            if f and known[f.func] then return end
        end

        -- A setting others keep reading is asked after now and then once it has been often.

        local n = (misses[path] or 0) + 1
        if n > OFTEN and n % EVERY ~= 0 then
            misses[path] = n
            return
        end
        local w = debug.getinfo(3, "f")
        w = w and w.func
        if w and walker[w] == nil then
            local d = debug.getinfo(3, "nS")
            local file = WALKERS[d.name or ""]
            walker[w] = file ~= nil and d.source:find(file) ~= nil
        end
        local mine, who = asker(4)
        if not mine or walker[w] then
            misses[path] = n
            return
        end
        if not spy.keys[path] then
            spy.keys[path] = {}
            spy.order[#spy.order + 1] = path
            byReader[path] = { n = 0 }
        end
        local f = debug.getinfo(3, "f")
        byReader[path].n = byReader[path].n + 1
        if f then byReader[path][f.func] = true end
        if not walked then spy.keys[path][who or "?"] = true end
    end

    -- == Settings tables ==

    local function isMap(t)
        return real.type(t) == "table" and rget(t, 1) == nil and rget(t, "__type") == nil and (real.getmetatable(t) == nil or real.type(real.getmetatable(t)) == "table")
    end

    local convert
    local function shadowed(m, k, v)
        if isMap(v) then convert(v, m.path .. (m.path:find(":$") and "" or ".") .. tostring(k)) end
        rset(m.shadow, k, v)
    end
    local function pathOf(m, k)
        local p = m.paths[k]
        if not p then
            p = m.path .. (m.path:find(":$") and "" or ".") .. tostring(k)
            m.paths[k] = p
        end
        return p
    end

    function convert(t, path)
        if metas[t] then return t end
        local given = real.getmetatable(t)
        local m = { path = path, paths = {}, shadow = {}, given = given, fallback = given and rget(given, "__index") }
        for k, v in rnext, t do m.shadow[k] = v end
        for k in rnext, m.shadow do rset(t, k, nil) end
        metas[t] = m
        for k, v in rnext, m.shadow do if isMap(v) then convert(v, pathOf(m, k)) end end
        real.setmetatable(t, {
            __index = function(_, k)
                local v = m.shadow[k]
                if v == nil and m.fallback then
                    local f = m.fallback
                    if real.type(f) == "function" then v = f(t, k) else v = f[k] end
                end
                if not metas[v] then note(pathOf(m, k), nil, k) end
                return v
            end,
            __newindex = function(_, k, v)
                if real.type(k) == "number" then return rset(t, k, v) end
                spy.written[pathOf(m, k)] = true
                shadowed(m, k, v)
            end,
        })
        return t
    end
    spy.Convert = convert

    -- A copy of v with what its shadows hold. A plain table's pairs would find nothing.

    function spy.Copy(v)
        if real.type(v) ~= "table" then return v end
        local t, m = {}, metas[v]
        for k, x in rnext, v do t[k] = spy.Copy(x) end
        for k, x in rnext, m and m.shadow or {} do t[k] = spy.Copy(x) end
        return t
    end

    local function shadowNext(m, t, k)
        local n, v
        if k == nil or m.shadow[k] ~= nil then
            n, v = rnext(m.shadow, k)
            if n ~= nil then
                if not metas[v] then note(pathOf(m, n), true, n) end
                return n, v
            end
            k = nil
        end
        return rnext(t, k)
    end

    local put = {
        next = function(t, k)
            local m = metas[t]
            if m then return shadowNext(m, t, k) end
            return rnext(t, k)
        end,
        rawget = function(t, k)
            local m = metas[t]
            if not m then return rget(t, k) end
            local v = m.shadow[k]
            if v == nil then v = rget(t, k) end
            if not metas[v] then note(pathOf(m, k), nil, k) end
            return v
        end,
        rawset = function(t, k, v)
            local m = metas[t]
            if not m then return rset(t, k, v) end
            spy.written[pathOf(m, k)] = true
            shadowed(m, k, v)
            return t
        end,
        getmetatable = function(t)
            local m = metas[t]
            if m then return m.given end
            return real.getmetatable(t)
        end,
        setmetatable = function(t, mt)
            local m = metas[t]
            if not m then return real.setmetatable(t, mt) end
            m.given, m.fallback = mt, mt and rget(mt, "__index")
            return t
        end,
    }
    put.pairs = function(t)
        if metas[t] then return put.next, t, nil end
        return real.pairs(t)
    end
    local wipe = rawget(_G, "wipe")
    put.wipe = function(t)
        local m = metas[t]
        if not m then return wipe(t) end
        for k in rnext, m.shadow do spy.written[pathOf(m, k)] = true end
        m.shadow = {}
        for k in rnext, t do rset(t, k, nil) end
        return t
    end

    -- == Game functions ==

    local FACTS = { "^Unit%u", "^Is%u", "^Has%u", "^Can%u", "^Get%u", "^InCombat", "^BNGet" }
    local SPACES = { "C_UnitAuras", "C_ActionBar", "C_Container", "C_FriendList", "C_NamePlate", "C_TooltipInfo", "C_PvP",
        "C_PaperDollInfo", "C_CurrencyInfo", "C_QuestLog", "C_Map", "C_Spell", "C_Item", "C_Minimap" }

    -- Not of a unit, an aura, an item, an action or the world: the client's own frames, clock, language and settings.
    local PLAIN = { GetTime = true, GetLocale = true, GetBuildInfo = true, GetCursorPosition = true, GetScreenWidth = true,
        GetScreenHeight = true, GetPhysicalScreenSize = true, GetAppropriateTopLevelParent = true,
        GetTimePreciseSec = true, GetMouseFoci = true, GetFont = true }

    local undo = {}
    local function plain(v)
        if v == nil then return "nil" end
        if real.type(v) == "table" or real.type(v) == "userdata" or real.type(v) == "function" then return real.type(v) end
        if stub.IsSecret and stub.IsSecret(v) then return "secret" end
        return tostring(v)
    end
    local function answered(name, ...)
        if not spy.aside then
            local t = spy.asked[name]
            local words = plain((...))
            if select("#", ...) > 1 then words = words .. " " .. plain((select(2, ...))) end
            if not (t and t[words]) and asker(4) then
                if not t then t = {}; spy.asked[name] = t end
                t[words] = "new"
            end
        end
        return ...
    end

    -- spy.game[name]: what the game answers from now on in place of its own.

    local cvar = { GetCVar = true, GetCVarBool = true }
    local function wrap(t, k, name)
        local f = rget(t, k)
        if real.type(f) ~= "function" then return end
        local function counted(...)
            return answered(cvar[name] and name .. ":" .. tostring((...)) or name, (spy.game[name] or f)(...))
        end
        rset(t, k, counted)
        undo[#undo + 1] = function() if rget(t, k) == counted then rset(t, k, f) end end
    end

    -- == Loading ==

    -- Everything goes in before the addons load, since every file takes its own locals. A module's settings are
    -- turned as Daylight UI hands them out.
    local load = stub.LoadPlugin
    stub.LoadPlugin = function(opts)
        stub.LoadPlugin = load
        local before = opts.before
        opts.before = function(...)
            if before then before(...) end
            local names = {}
            for k in rnext, _G do names[#names + 1] = k end
            for _, k in ipairs(names) do
                if real.type(k) == "string" and not PLAIN[k] and any(k, FACTS) then wrap(_G, k, k) end
            end
            for _, space in ipairs(SPACES) do
                local t = rget(_G, space)
                if real.type(t) == "table" then
                    local ks = {}
                    for k in rnext, t do ks[#ks + 1] = k end
                    for _, k in ipairs(ks) do if real.type(k) == "string" then wrap(t, k, space .. "." .. k) end end
                end
            end
            local fire = stub.FireEvent
            stub.FireEvent = function(...)
                local DUI = rget(_G, "DaylightUI")
                if DUI and DUI.DB and DUI.DB.Module then
                    stub.FireEvent = fire
                    local DB = DUI.DB
                    local module, general = DB.Module, DB.General
                    DB.Module = function(name, ...) return convert(module(name, ...), name .. ":") end
                    DB.General = function(...) return convert(general(...), "general:") end
                end
                return fire(...)
            end
            stub.onReset = stub.onReset or {}
            table.insert(stub.onReset, function()
                stub.FireEvent = fire
                for _, f in ipairs(undo) do f() end
            end)
        end

        -- The addons alone get the calls that see the shadows; the fake game keeps Lua's own.

        local file = loadfile
        put._G = _G
        local env = real.setmetatable(put, { __index = _G, __newindex = _G })
        stub.ForgetCompiled()
        rset(_G, "loadfile", function(...)
            local chunk, err = file(...)
            return chunk and setfenv(chunk, env), err
        end)
        local ok, DUI, ns, UF = pcall(load, opts)
        rset(_G, "loadfile", file)
        stub.ForgetCompiled()
        if not ok then error(DUI, 0) end
        return DUI, ns, UF
    end
    return spy
end

return R
