local stub = require("stub")
local W = require("import_world")

-- What a player of a release has: the saved file, every setting's value and where each frame stands. tests/release_snapshot.lua
-- writes it into tests/data/, and test_release_moves.lua checks that today's PenUltimate UI gives that player the same.

local Check = {}

-- ready: took PenUltimate UI's ready-made profile. own: had a Daylight UI profile and changed nothing in PenUltimate UI. set: the same player with
-- every color and number of PenUltimate UI's changed, so a setting that is renamed or no longer read shows.
Check.PLAYERS = { "own", "ready", "set" }
Check.WHO = { own = "with a profile of their own", ready = "with the ready-made profile", set = "with every color and number changed" }

local function words(v)
    if type(v) == "number" then return ("%.6g"):format(v) end
    if type(v) ~= "table" then return tostring(v) end
    local out = {}
    for i, x in ipairs(v) do out[i] = words(x) end
    return table.concat(out, " ")
end

-- A color or another list, saved as one value.
local function list(v) return v[1] ~= nil end

-- Every key a settings table answers for: the saved ones and those that follow a default.
local function keys(t)
    local out, mt = {}, getmetatable(t)
    for k in next, t do out[k] = true end
    for k in pairs(type(mt) == "table" and type(mt.follows) == "table" and mt.follows or {}) do out[k] = true end
    return out
end

local function walk(t, at, out)
    for k in pairs(keys(t)) do
        local v = t[k]
        if type(v) == "table" and not list(v) then walk(v, at .. tostring(k) .. "/", out)
        elseif v ~= nil and type(v) ~= "function" then out[at .. tostring(k)] = words(v) end
    end
    return out
end

local MARKS = { schema = true, start = true, comic = true, begun = true, columnHeight = true }

-- Changes every color and number a player can set.
local function change(t)
    for k in pairs(keys(t)) do
        local v = t[k]
        if type(v) == "table" and not list(v) then change(v)
        elseif type(v) == "table" and #v == 3 and type(v[1]) == "number" then t[k] = { 0.25, 0.5, 0.75 }
        elseif type(v) == "number" and not MARKS[k] then t[k] = v == 0 and 0 or v * 0.9 end
    end
end

function Check.Values(ns) return walk(ns.mod.db, "", {}) end

-- key -> its anchor, size and scale, for every frame that can be moved.
function Check.Places(DUI)
    local M, order = DUI.Movers, nil
    for i = 1, 10 do
        local name, v = debug.getupvalue(M.Labels, i)
        if name == "order" then order = v end
    end
    local saved, out = DUI.DB.Positions(), {}
    for _, key in ipairs(assert(order, "Movers.Labels keeps its list as order")) do
        local e = M.Get(key)
        local at = saved[key] or e.default
        if type(at) == "function" then at = at() end
        local place = {}
        for i, v in ipairs(at or {}) do
            place[i] = type(v) == "number" and ("%.1f"):format(v) or type(v) == "table" and (v:GetName() or "a frame") or tostring(v)
        end
        local w, h = e.frame:GetWidth(), e.frame:GetHeight()
        if w > 0 and h > 0 then place[#place + 1] = ("%.1f x %.1f"):format(w, h) end      -- an empty row has no size
        place[#place + 1] = ("scale %.3g"):format(M.Scale(key))
        out[key] = table.concat(place, " ")
    end
    return out
end

local MORE = { skins = true, tooltip = true, qol = true, quests = true, auctionhouse = true, procs = true }

-- Runs fn with the world of game: every module of Daylight UI, PenUltimate UI as it ships.
local function as(game, fn, ...)
    local load, plugin = stub.Load, stub.LoadPlugin

    -- PenUltimate UI's own list of files goes by the game too.

    stub.LoadPlugin = function(opts)
        opts.game = game
        return plugin(opts)
    end
    stub.Load = function(opts)
        opts.game = game
        if game == "retail" then
            local before = opts.before
            opts.before = function(...)
                require("retailworld").Player({ class = "WARRIOR" })
                return before(...)
            end
        end
        return load(opts)
    end
    W.more, W.asShipped = MORE, true
    local out = { pcall(fn, ...) }
    W.more, W.asShipped, stub.Load, stub.LoadPlugin = nil, nil, load, plugin
    if not out[1] then error(out[2], 0) end
    return unpack(out, 2)
end

local function saved(player)
    local file
    if player == "ready" then
        local F = require("first_login")
        file = F.playNow((F.login()))
    else
        file = W.without(function(D)
            D.Installer.Install("DPS/Tank")
            D.Installer.MarkSeen()
        end, {})
    end
    W.asShipped = true          -- F.login ends it
    local _, ns = W.load(file)
    if player == "set" then change(ns.mod.db) end
    return W.logout()
end

-- The settings and the places of a player who logs in on file.
function Check.Read(game, file)
    return as(game, function()
        local DUI, ns = W.load(file)
        T.eq(table.concat(stub.errors, "\n"), "", "errors as the player logs in")
        return Check.Values(ns), Check.Places(DUI)
    end)
end

-- What each player of the release has. The values of all but the first are only those that differ from the first's.
function Check.Snapshot(game)
    local out, first = {}, nil
    for _, player in ipairs(Check.PLAYERS) do
        local file = as(game, saved, player)
        local values, places = Check.Read(game, file)
        if first then
            for k in pairs(first) do if values[k] == nil then values[k] = false end end
            for k, v in pairs(first) do if values[k] == v then values[k] = nil end end
        end
        first = first or values
        out[player] = { saved = file, values = values, places = places }
    end
    return out
end

-- The version of the last release and what each of its players had, by player.
function Check.Release(game)
    local data = assert(loadfile(require("pu_harness").ROOT .. "tests/data/release_" .. game .. ".lua"))()
    local first = data.players[Check.PLAYERS[1]].values
    for _, p in pairs(data.players) do
        if p.values ~= first then
            local all = {}
            for k, v in pairs(first) do all[k] = v end
            for k, v in pairs(p.values) do all[k] = v or nil end
            p.values = all
        end
    end
    return data.version, data.players
end

-- Keys sorted, so the next release's file shows what changed.
local function source(v, pad)
    if type(v) ~= "table" then return type(v) == "string" and ("%q"):format(v) or type(v) == "number" and ("%.17g"):format(v) or tostring(v) end
    local order, lines = {}, {}
    for k in next, v do order[#order + 1] = k end
    if #order == 0 then return "{}" end
    table.sort(order, function(a, b)
        if type(a) == type(b) then return a < b end
        return type(a) == "number"
    end)
    for i, k in ipairs(order) do lines[i] = pad .. " [" .. source(k) .. "]=" .. source(v[k], pad .. " ") .. "," end
    return "{\n" .. table.concat(lines, "\n") .. "\n" .. pad .. "}"
end

function Check.Write(path, version, players)
    local fh = assert(io.open(path, "wb"))
    fh:write("-- Written by tests/release_snapshot.lua. Never edited by hand.\nreturn ", source({ version = version, players = players }, ""), "\n")
    fh:close()
end

return Check
