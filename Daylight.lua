-- The compatibility adapter: every Daylight UI call PenUltimate UI's production modules make.
-- Public API calls are wrapped so a missing one reads as unavailable. Internals (anything not
-- in API.md) are reached only here, each detected before use; docs/reference/internals.md
-- lists them. A module asks Available(name) and shows "unavailable" instead of erroring.

local addon, ns = ...
if not ns.ready then return end

local Daylight = {}
ns.Daylight = Daylight

local DUI, API = ns.DUI, ns.API

local function fn(t, name) return type(t) == "table" and type(t[name]) == "function" and t[name] or nil end

-- Runs f through Daylight UI's SafeReturn: its results, or nil after one reported error.
local function call(f, ...)
    if not f then return nil end
    local ok, a, b, c, d = DUI.SafeReturn(f, ...)
    if ok then return a, b, c, d end
    return nil
end

-- call for PenUltimate UI's own hooks and painters that claim nothing. Daylight UI fires PluginsChanged as each starts or
-- ends (Report.Count, API.lua 4147-4159); Daylight.OwnPaintStarting says so meanwhile.
local ownStart = false
local function quietly(f, ...)
    local was = ownStart
    ownStart = true
    local a, b, c, d = call(f, ...)
    ownStart = was
    return a, b, c, d
end

-- The magnifier on Daylight UI's search boxes (Options/Widgets.lua 2320).
function Daylight.SearchIcon() return DUI.MEDIA .. "ui-search.png" end

-- Daylight UI's own small white pictures by their file's name: "ui-check", "ui-chevron".
function Daylight.Picture(name) return DUI.MEDIA .. name .. ".png" end

-- Runs a game function under the same guard: true and its results, or false after one reported
-- error. Repeated errors are counted by Daylight UI, so a call that keeps raising does not spam.
function Daylight.Guarded(f, ...)
    if type(f) ~= "function" or not fn(DUI, "SafeReturn") then return false end
    return DUI.SafeReturn(f, ...)
end

-- Runs one of PenUltimate UI's own functions to its end: true and its results, or false after an
-- error. The error goes to Daylight UI's guard (reported once) when it has one, else to the
-- game's error handler. Either way the caller goes on, so its own guards reset.
local function keep(err) return err end

local function ran(ok, ...)
    if ok then return true, ... end
    local handler = type(geterrorhandler) == "function" and geterrorhandler()

    -- A handler that raises in turn is not let out either.

    if type(handler) == "function" then xpcall(handler, keep, (...)) end
    return false
end

function Daylight.Run(f, ...)
    if fn(DUI, "SafeReturn") then return DUI.SafeReturn(f, ...) end
    return ran(xpcall(f, keep, ...))
end

-- Runs f, then Daylight UI draws each of its modules again once for every setting f changed or held there (internal
-- DUI.Batch). One by one, each unit frame PenUltimate UI takes over has Daylight UI lay out all of its frames again. In a fight
-- Daylight UI puts the drawing off, and keeps the changes of the last batch alone, so they go one by one there.
function Daylight.Together(f)
    if fn(DUI, "Batch") and not InCombatLockdown() then DUI.Batch(f) else f() end
end

-- Runs f with each { table, key, value } of list in place, and puts every one back, an error included. True when f
-- ran to its end. A Settings Preview hands Daylight UI's own code a sample's facts so, for one draw.
function Daylight.StandIn(list, f)
    local real = {}
    for i, e in ipairs(list) do
        real[i] = { value = rawget(e[1], e[2]) }
        e[1][e[2]] = e[3]
    end
    local ok = Daylight.Run(f)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = real[i].value end
    return ok == true
end

-- A Daylight UI module's private namespace (internal), or nil while it is off.
local function moduleNs(name)
    local get = fn(DUI, "GetModule")
    if not get then return nil end
    local mod = call(get, DUI, name)
    if type(mod) ~= "table" or not mod.enabled then return nil end
    return type(mod.ns) == "table" and mod.ns or nil
end

-- == Meters (public, API 1.6) ==

Daylight.Meter = {}

function Daylight.Meter.Windows() return call(fn(API, "MeterWindows")) or {} end
function Daylight.Meter.Rows(id) return call(fn(API, "MeterRows"), id or "main") end
function Daylight.Meter.Modes() return call(fn(API, "MeterModes")) or {} end
function Daylight.Meter.SetMode(id, mode) return call(fn(API, "SetMeterMode"), id, mode) == true end
function Daylight.Meter.Reset() return call(fn(API, "ResetMeters")) end
function Daylight.Meter.Breakdown(id, rank) return call(fn(API, "OpenMeterBreakdown"), id, rank) end
function Daylight.Meter.Window(id) return call(fn(API, "GetMeterWindow"), id) end

-- A meter window's settings path: "meter" for the panel's, "threat" for the built-in threat
-- window, "meters.windows.<id>" for the player's own (internal layout).
function Daylight.Meter.Path(id)
    if id == nil or id == "main" then return "meter" end
    if id == "threat" then return "threat" end
    return "meters.windows." .. id
end

-- A meter window's setting (public read), or nil.
function Daylight.Meter.Setting(id, key)
    return Daylight.Setting("InfoPanel", Daylight.Meter.Path(id) .. "." .. key)
end

-- == Stand-ins (public me.StandIn, API 1.25) ==

-- PenUltimate UI draws a piece in Daylight UI's place by standing in for it: "meter:<id>" per
-- meter window, "threat", "xpbar", and the player frame ("player", UnitFrames scope). Daylight
-- UI switches its own off while held and puts the
-- player's value back on release, at logout, and after a crash. The meter's views, rows and
-- fight events keep running with the switch off (meter-hold probe, 2026-12-03).
--
-- A stand-in is taken only while Daylight UI's switch reads on, so a window the player had off
-- stays theirs, and kept only once the switch reads off. The player switching it back on ends
-- PenUltimate UI's until the module's next Give. A handle alone does not prove PenUltimate UI holds the
-- switch (docs/reference/internals.md).

local taken, yielded = {}, {}   -- what -> { h, scope, path, lost }; what -> true
local listener, hookedArrow

-- Each piece's switch: its scope and path, as Daylight UI's stand-in turns it off.
local SWITCHES = { xpbar = { "InfoPanel", "xp.enabled" }, threat = { "InfoPanel", "threat.enabled" },
    player = { "UnitFrames", "player.enabled" }, playerCastbar = { "UnitFrames", "playerCastbar.enabled" },
    swing = { "UnitFrames", "swing.enabled" }, target = { "UnitFrames", "target.enabled" },
    targetCastbar = { "UnitFrames", "targetCastbar.enabled" }, targettarget = { "UnitFrames", "targettarget.enabled" },
    focus = { "UnitFrames", "focus.enabled" }, focustarget = { "UnitFrames", "focustarget.enabled" },
    pet = { "UnitFrames", "pet.enabled" },
    party = { "UnitFrames", "party.enabled" },
    raid = { "UnitFrames", "raid.enabled" }, arena = { "UnitFrames", "arena.enabled" },
    boss = { "UnitFrames", "boss.enabled" },
    healermana = { "UnitFrames", "healerMana.enabled" } }

local function switchOf(what)
    local s = SWITCHES[what]
    if s then return s[1], s[2] end
    local id = type(what) == "string" and what:match("^meter:(.+)$")
    if id then return "InfoPanel", Daylight.Meter.Path(id) .. ".enabled" end
    return nil
end

local function infoPanel()
    local get = fn(DUI, "GetModule")
    local mod = get and call(get, DUI, "InfoPanel")
    if type(mod) ~= "table" or not mod.enabled then return nil end
    return mod
end

-- The info panel's fold arrow switches the main meter back on (internal Panel.arrow, a
-- Daylight UI frame). It stays hidden while main is held.
local function hideFoldArrow()
    local mod = infoPanel()
    local P = mod and type(mod.ns) == "table" and mod.ns.Panel
    local arrow = type(P) == "table" and P.arrow
    if not (type(arrow) == "table" and fn(arrow, "Hide") and fn(arrow, "HookScript")) then return end
    if hookedArrow ~= arrow then
        hookedArrow = arrow
        arrow:HookScript("OnShow", function(self) if taken["meter:main"] then self:Hide() end end)
    end
    arrow:Hide()
end

-- Calls cb(what) after each stand-in taken or given back, whoever ended it.
Daylight.HeldListeners = {}
function Daylight.OnHeld(cb) table.insert(Daylight.HeldListeners, cb) end

function Daylight.TellHeld(what)
    for _, cb in ipairs(Daylight.HeldListeners) do Daylight.Run(cb, what) end
end

local function drop(what)
    local t = taken[what]
    taken[what] = nil
    if next(taken) == nil and listener then
        Daylight.Release(listener)
        listener = nil
    end
    if t then
        Daylight.Release(t.h)

        -- A switch changed by others was drawn while the fold arrow was still held away (internal ns.RefreshMeters).

        local mod = what == "meter:main" and infoPanel()
        if mod and type(mod.ns) == "table" then call(fn(mod.ns, "RefreshMeters"), mod) end
        Daylight.TellHeld(what)
    end
    return t
end

-- The player, or another addon (source "plugin:<name>"), switched a held piece back on, also
-- while it was being taken: PenUltimate UI's yields. One switched off for good leaves the screen with it.
local function onSetting(scope, path, value, source)
    if scope ~= "InfoPanel" and scope ~= "UnitFrames" then return end
    local off = value == false
    if off then

        -- The hold's own write leaves Daylight UI keeping the player's value (internal APIReport.HeldBy). Any other
        -- write ends that, and is the player's value from then on.

        local heldBy = fn(DUI.APIReport, "HeldBy")
        if not heldBy or call(heldBy, scope, path) ~= nil then return end
    end

    -- A stand-in taken during this same event already has the switch off again.
    if Daylight.Setting(scope, path) ~= not off then return end
    local lost = {}
    for what, t in pairs(taken) do
        if t.scope == scope and t.path == path then lost[#lost + 1] = what end
    end
    for _, what in ipairs(lost) do
        if not off then yielded[what] = type(source) == "string" and source or true end
        local t = drop(what)
        if t and t.lost then t.lost() end
    end
end

-- Takes Daylight UI's piece what for PenUltimate UI. True while PenUltimate UI holds it; false when the
-- player has it off, its module is off, the stand-in did not switch it off, or the player
-- took it back (lost() ran then). Each call checks the switch again.
function Daylight.Take(what, lost)
    if yielded[what] then return false end
    local scope, path = switchOf(what)
    if not path then return false end
    local t = taken[what]
    if t then
        t.lost = lost or t.lost
        if Daylight.Setting(scope, path) == false then return true end
        yielded[what] = true
        drop(what)
        return false
    end
    local me = ns.me
    if not fn(me, "StandIn") or Daylight.Setting(scope, path) ~= true then return false end

    -- The listener and the claim come before the stand-in, so a switch back on during the
    -- stand-in itself is heard and yields. A hold that cannot hear it is not taken.

    if not listener and fn(me, "On") then
        listener = call(me.On, "SettingChanged", onSetting)
        if not listener then return false end
    end
    if what == "party" or what == "raid" then Daylight.LeaderTools() end
    if what == "meter:main" then Daylight.TourMeter() end
    local t = { scope = scope, path = path, lost = lost }
    taken[what] = t
    local h = call(me.StandIn, what)

    -- Daylight UI 3.1 lists no stand-in for its PvP frames or its boss frames, and 3.4 lists none
    -- for Healer Mana either, so each switch is held as it holds the others' (public me.Override).

    if h == nil and (what == "arena" or what == "boss" or what == "healermana") and taken[what] == t then
        h = call(fn(me, "Override"), scope, path, false)
    end
    if taken[what] ~= t then
        Daylight.Release(h)
        return false
    end
    t.h = h
    if h == nil or Daylight.Setting(scope, path) ~= false then
        drop(what)
        return false
    end
    if what == "meter:main" then hideFoldArrow() end
    Daylight.TellHeld(what)
    return true
end

-- Gives the piece back at once (the player's value comes back) and ends a yield, so the
-- module's next Take may take it again.
function Daylight.Give(what)
    yielded[what] = nil
    drop(what)
end

function Daylight.Holds(what) return taken[what] ~= nil end

-- == Daylight UI's tour (internal: core Tour.stops, DUI.SetTestSolo) ==

do

local wrapped

-- The meter's stop slides a folded meter out and folds it again as it leaves, and a held switch reads as folded. Held,
-- the stop writes no setting and lights PenUltimate UI's window. Set once a session, before the first stand-in.
function Daylight.TourMeter()
    local stops = type(DUI.Tour) == "table" and DUI.Tour.stops
    if wrapped or type(stops) ~= "table" or not fn(ns.me, "Wrap") then return end
    for _, stop in ipairs(stops) do
        if stop.id == "meter" and fn(stop, "enter") and fn(stop, "part") and fn(DUI, "SetTestSolo") then
            wrapped = true
            quietly(ns.me.Wrap, stop, "enter", function(original)
                if not taken["meter:main"] then return original() end
                DUI.SetTestSolo({ "meter" })
            end)
            quietly(ns.me.Wrap, stop, "part", function(original)
                local p = taken["meter:main"] and ns.Meter.Panel("main")
                if p then return p.frame end
                return original()
            end)
        end
    end
end

end

-- == The rows of Daylight UI's options (internal: core Options.GetPage, Key, Getter, Desc) ==

do

-- f(item, page) for each row of page id, once a page. A page is a plain table, too deep for me.Wrap.
local done = {}
function Daylight.EachRow(id, f)
    local page = call(fn(DUI.Options, "GetPage"), id)
    if type(page) ~= "table" or done[page] or type(page.groups) ~= "table" then return end
    done[page] = true
    for _, group in ipairs(page.groups) do
        for _, item in ipairs(type(group.items) == "table" and group.items or {}) do f(item, page) end
    end
end

-- Adds words to page id's description, in its header and its tooltip, or takes them off for nil.
local described = {}
function Daylight.PageNote(id, words)
    local page = call(fn(DUI.Options, "GetPage"), id)
    if type(page) ~= "table" or type(page.desc) ~= "string" then return end
    described[page] = described[page] or page.desc
    page.desc = words and DUI.L[described[page]] .. " " .. words or described[page]
end

-- Whether read's key is a switch PenUltimate UI holds, whose player had it on.
local function heldOn(page, key)
    local path = call(DUI.Options.Key, page, key)
    for _, t in pairs(taken) do if t.scope == page.scope and t.path == path then return true end end
    return false
end

-- answers: page id -> answer(key, path), which gives nil, or a state and words for the row's tooltip (HeldRows.lua).
-- "gone" grays the row, "hidden" hides it, and "live" has it read a held switch as on, so it is not gray for the hold.
-- A third thing it can give with "live": settings, by key, that the row reads as these values. A fourth: which frames the row is for,
-- added to its name on PenUltimate UI's pages, where PenUltimate UI has a row of the same name.
local worded, asks, askAt = false, {}, {}               -- askAt: scope.path -> the same, for a page whose keys are its paths
function Daylight.WatchRows(answers)
    local O = DUI.Options
    if not (fn(O, "Key") and fn(O, "GetPage")) then return end
    for id, answer in pairs(answers) do
        Daylight.EachRow(id, function(item, page)
            local key = type(item.key) == "string" and item.key or type(item.ends) == "table" and item.ends.on
                or type(item.alsoKeys) == "table" and item.alsoKeys[1]
            if type(key) ~= "string" then return end
            local function ask() return answer(key, page.mapKey and call(O.Key, page, key) or key) end
            asks[item] = ask
            if not page.mapKey then askAt[page.scope .. "." .. key] = ask end
            local disabled, hidden = fn(item, "disabled"), fn(item, "hidden")
            item.disabled = function(read)
                local state, _, as = ask()
                if state == "gone" then return true end
                if not disabled then return false end
                return disabled(state == "live" and function(k)
                    if as and as[k] ~= nil then return as[k] end
                    return heldOn(page, k) or read(k)
                end or read)
            end

            -- A row that never hides has no answer that hides it.

            if hidden then item.hidden = function(read) return hidden(read) or ask() == "hidden" end end
        end)
    end
    if worded or not (fn(ns.me, "Wrap") and fn(O, "Desc")) then return end
    worded = true
    quietly(ns.me.Wrap, O, "Desc", function(original, page, item)
        local desc = original(page, item)
        if not asks[item] then return desc end
        local _, words = asks[item]()
        if not words then return desc end
        return type(desc) == "string" and desc ~= "" and desc .. "\n\n" .. words or words
    end)
end

-- The name of the pair a row of the Gradients page sets, or nil (internal Gradients.GROUPS, Keys, Label: its rows have no key).
function Daylight.PairOf(item)
    local G = DUI.Gradients
    if item.type ~= "gradient" or not (fn(G, "Keys") and fn(G, "Label") and type(G.GROUPS) == "table") then return nil end
    for _, group in ipairs(G.GROUPS) do
        for _, key in ipairs(call(G.Keys, group.id) or {}) do
            if call(G.Label, key) == item.label then return key end
        end
    end
end

-- Which frames item is for, where PenUltimate UI has a row of the same name.
function Daylight.RowFor(item) return asks[item] and select(4, asks[item]()) end

-- Whether an answer says item does nothing while PenUltimate UI draws its part.
function Daylight.RowGone(item) return asks[item] ~= nil and asks[item]() == "gone" end

-- The same of a setting by its path.
function Daylight.SettingGone(scope, path)
    local ask = askAt[scope .. "." .. path]
    return ask ~= nil and ask() == "gone"
end

-- Whether item, at rest now, goes by a switch PenUltimate UI holds.
function Daylight.RowHeld(page, item)
    if not fn(item, "disabled") then return false end
    local read, held = DUI.Options.Getter(page), false
    call(item.disabled, function(key)
        held = held or heldOn(page, key)
        return read(key)
    end)
    return held
end

end

-- == The leader tools (internal: UnitFrames ns.Leader.Holder; core Options.GetPage "UnitFrames.leader";
-- docs/tasks/leader-tools.yaml) ==
--
-- A stand-in turns party.enabled and raid.enabled off, and Daylight UI's leader tools and their page read them. Both
-- are asked here with a held switch reading on. The settings are not touched, and with nothing held the answer is
-- Daylight UI's own.

do

-- cfg, a party or raid table of Daylight UI's settings, with its switch on while PenUltimate UI holds the piece.
local function shown(piece, cfg)
    if not taken[piece] or type(cfg) ~= "table" then return cfg end
    return setmetatable({ enabled = true }, { __index = cfg })
end

local wrapped = setmetatable({}, { __mode = "k" })

-- read, a page's reader of Daylight UI's settings, with the held switches on.
local function held(read)
    return function(key)
        if (key == "party.enabled" and taken.party) or (key == "raid.enabled" and taken.raid) then return true end
        return read(key)
    end
end

-- The rows of Daylight UI's pages that rule what stays beside PenUltimate UI's Party and Raid, by page: a pattern of their
-- keys. Daylight UI grays them with its party or raid off.
local ROWS = { ["UnitFrames.leader"] = "", ["UnitFrames.party"] = "^partyPet", ["UnitFrames.raid"] = "^raid%.pets%.",
    ["UnitFrames.raid20"] = "^raid%.pets%.", ["UnitFrames.raid40"] = "^raid%.pets%." }

local function ungray()
    for id, keys in pairs(ROWS) do
        Daylight.EachRow(id, function(item)
            local ours = keys == "" or type(item.key) == "string" and item.key:find(keys)
            local disabled = ours and fn(item, "disabled")
            if disabled then item.disabled = function(read) return disabled(held(read)) end end
        end)
    end
end

-- Set once a session, before the first party or raid stand-in, so Daylight UI never sees its tools' frames as gone.
function Daylight.LeaderTools()
    ungray()
    local u = moduleNs("UnitFrames")
    local L = u and u.Leader
    if not fn(L, "Holder") or wrapped[L] or not fn(ns.me, "Wrap") then return end
    wrapped[L] = quietly(ns.me.Wrap, L, "Holder", function(original, db)
        db = db or L.db
        if type(db) ~= "table" or not (taken.party or taken.raid) then return original(db) end
        return original(setmetatable({ party = shown("party", db.party), raid = shown("raid", db.raid) }, { __index = db }))
    end) or nil
end

end

-- == Party pets, party targets and raid pets (internal: UnitFrames ns.PartyPets, PartyTargets, RaidPets;
-- docs/tasks/group-pets.yaml) ==

do

local Pets = {}
Daylight.GroupPets = Pets

-- What stands beside a member, the one nearest the member first: Daylight UI's module for it, the field it keeps the
-- button in, and its settings.
Pets.KINDS = { "pet", "target" }
local BESIDE = { pet = { "PartyPets", "pet", "partyPet" }, target = { "PartyTargets", "ptarget", "partyTarget" } }

local function beside(kind)
    local u = moduleNs("UnitFrames")
    local P = u and u[BESIDE[kind][1]]
    return fn(P, "Layout") and fn(P, "Room") and type(P.GAP) == "number" and P or nil
end

-- Those the player has on, in order: { kind, side, w, h, gap, x, y }, in the units of the member's button.
function Pets.Rooms()
    local out = {}
    for _, kind in ipairs(Pets.KINDS) do
        local P = beside(kind)
        local side, w, h = call(P and P.Room)
        if type(side) == "string" and type(w) == "number" and type(h) == "number" then
            local path = BESIDE[kind][3]
            out[#out + 1] = { kind = kind, side = side, w = w, h = h, gap = P.GAP,
                x = tonumber(Daylight.Setting("UnitFrames", path .. ".x")) or 0,
                y = tonumber(Daylight.Setting("UnitFrames", path .. ".y")) or 0 }
        end
    end
    return out
end

function Pets.Of(b, kind) return b[BESIDE[kind][2]] end

-- Daylight UI's own secure button of kind on b, a member's button of PenUltimate UI's: made the first time, then sized,
-- styled and watched as the settings say. b.unitToken names the member. Out of combat only.
function Pets.Dress(b, kind)
    local P = beside(kind)
    if P then call(P.Layout, b) end
    return Pets.Of(b, kind)
end

-- Hides b's button of kind until the next Dress. Out of combat only.
function Pets.Rest(b, kind)
    local p = Pets.Of(b, kind)
    if not (p and p.watched) then return end
    UnregisterUnitWatch(p)
    p.watched = false
    p:Hide()
end

-- Draws b's button of kind again for someone new on the same unit.
function Pets.Again(b, kind)
    local p, P = Pets.Of(b, kind), beside(kind)
    if not (p and P) then return end
    call(fn(moduleNs("UnitFrames").UF, "RegisterUnitEvents"), p)
    call(fn(P, "Refresh"), p)
end

-- Calls laid() after Daylight UI lays its party out for a changed setting or style, and drawn(p) after it draws pet p
-- again. Once a session.
local hooked = false
function Pets.Watch(laid, drawn)
    local u = moduleNs("UnitFrames")
    if hooked or not (u and fn(u.Group, "Layout") and fn(u.PartyPets, "Refresh") and fn(ns.me, "Hook")) then return end
    hooked = true
    quietly(ns.me.Hook, u.Group, "Layout", function(group)
        if u.Party and group == u.Party.group then laid() end
    end)
    quietly(ns.me.Hook, u.PartyPets, "Refresh", drawn)
end

-- The raid's pets are Daylight UI's block of tiles on the game's pet header. While raid() answers PenUltimate UI's running
-- raid, { holder, edge, grid (Raid.Layout), visibility }, the block shows with it, hangs on edge and grows as it does, each
-- tile the raid tile's size plus Daylight UI's extras. Without an answer all of it is Daylight UI's own.
local raid
local over = setmetatable({}, { __mode = "k" })

local function config(original)
    local cfg, text, d = original()
    local r = raid()
    if not (r and cfg) then return cfg, text, d end
    local v = over[cfg]
    if not v then
        v = setmetatable({}, { __index = cfg })
        over[cfg] = v
    end

    -- Daylight UI scales the block as its own raid: k is the holder's units in the block's.

    local g, k = r.grid, r.holder:GetScale() / Daylight.Mover.Scale("unitframes.raid")
    local pets = type(cfg.pets) == "table" and cfg.pets or {}
    v.width = math.max(10, g.w * k + (tonumber(pets.extraWidth) or 0))
    v.height = math.max(8, g.h * k + (tonumber(pets.extraHeight) or 0))
    v.spacing, v.groupSpacing = g.gap * k, g.across * k
    v.direction, v.groups = g.rows and "rows" or "columns", g.groups
    v.growUp, v.growLeft, v.growCenter = g.up, g.left, false
    return v, text, d
end

local function wrapRaid(RP, u)
    local me = ns.me
    local opts = type(RP.group) == "table" and RP.group.opts
    if not (fn(me, "Wrap") and fn(RP, "Config") and fn(RP, "Shows") and fn(RP, "Settings") and fn(RP, "Place")
        and fn(RP, "Layout") and fn(opts, "visibility") and type(u.Raid) == "table") then return false end
    quietly(me.Wrap, RP, "Config", config)
    quietly(me.Wrap, RP, "Shows", function(original, cfg)
        if raid() then return RP.Settings(cfg).show == true end
        return original(cfg)
    end)
    quietly(me.Wrap, opts, "visibility", function(original, cfg)
        local r = raid()
        if r then return r.visibility end
        return original(cfg)
    end)
    quietly(me.Wrap, RP, "Place", function(original, cfg)
        local r = raid()
        if not r then return original(cfg) end
        Daylight.StandIn({ { u.Raid, "holder", r.edge } }, function() original(cfg) end)
    end)

    -- Its Layout asks the raid's own switches whether the raid shows in a party.

    quietly(me.Wrap, RP, "Layout", function(original, d)
        local r = raid()
        if r then d = setmetatable({ raid = { enabled = true, showInParty = r.grid.party } }, { __index = d }) end
        return original(d)
    end)

    -- On a handle of its own it first stands right of the raid.

    Daylight.Mover.StartAt(RP.KEY, function()
        local r = raid()
        return r and { "TOPLEFT", r.edge, "TOPRIGHT", 8, 0 } or nil
    end)
    return true
end

-- Lays the raid's pets out for the raid get() answers, or as Daylight UI's own with none. Out of combat only.
function Pets.Raid(get)
    local u = moduleNs("UnitFrames")
    local RP = u and u.RaidPets
    if type(RP) ~= "table" or not RP.header or type(u.module) ~= "table" then return end
    if not raid then
        raid = get
        if not wrapRaid(RP, u) then
            raid = nil
            return
        end
    end
    call(RP.Layout, u.module.db)
end

end

-- == The experience bar's tooltip (docs/tasks/xp-feedback.yaml) ==

do

-- The game's tooltip by a bar of PenUltimate UI's, filled and placed by Daylight UI's own calls (internal DUI.Tips; the
-- InfoPanel module's XP.PlaceTip and XP.AnchorTip). Without them, the game's own lines over the bar.
Daylight.XPTip = {}

-- lines: XPFeedback.TipLines'.
function Daylight.XPTip.Show(frame, lines)
    local tip, n, T = rawget(_G, "GameTooltip"), moduleNs("InfoPanel"), DUI.Tips
    if not tip then return end
    local XP, side = n and n.XP, Daylight.Setting("InfoPanel", "xp.tipSide")
    local placed = fn(XP, "PlaceTip") and fn(XP, "AnchorTip")
    if placed then call(XP.PlaceTip, frame, side) else tip:SetOwner(frame, "ANCHOR_TOP") end
    if fn(T, "Clear") and fn(T, "Title") and fn(T, "Line") and fn(T, "Gap") and fn(T, "Flush") then
        call(T.Clear)
        for _, l in ipairs(lines) do
            local c = l[4]
            if l[1] == "title" then call(T.Title, l[2], c and c[1], c and c[2], c and c[3])
            elseif l[1] == "gap" then call(T.Gap)
            else call(T.Line, l[2], l[3], c) end
        end
        call(T.Flush, tip)
    else
        for _, l in ipairs(lines) do
            local c = l[4] or ns.Style.TINT_WHITE
            if l[1] == "title" then tip:AddLine(l[2], c[1], c[2], c[3])
            elseif l[1] == "gap" then tip:AddLine(" ")
            else tip:AddDoubleLine(l[2], l[3], 1, 1, 1, c[1], c[2], c[3]) end
        end
    end
    tip:Show()
    if placed then call(XP.AnchorTip, frame, side) end
end

function Daylight.XPTip.Hide(frame)
    local tip = rawget(_G, "GameTooltip")
    if tip and tip:GetOwner() == frame then tip:Hide() end
end

end

-- Whether Take would be given what now: its switch is on and the player has not taken it back.
function Daylight.Offers(what)
    return not yielded[what] and Daylight.Setting(switchOf(what)) == true
end

-- True after a held piece was switched back on, until the module's next Give; and who did it:
-- "player", another addon's name, or nil when Daylight UI does not say. Daylight UI keeps the
-- outermost source, so a change made inside a stand-in ("hold") or inside PenUltimate UI's own call
-- names nobody.
function Daylight.Yielded(what)
    local y = yielded[what]
    if y == nil then return false end
    if y == "player" then return true, "player" end
    local name = type(y) == "string" and y:match("^plugin:(.+)$") or nil
    if name == addon then name = nil end
    return true, name
end

-- == Unit buttons of PenUltimate UI's own (public, API 1.25) ==

-- The player's click-cast bindings on a secure unit button (me.ClickCast): written out of
-- combat and kept when they change; with Clique loaded, the button goes in Clique's list.
-- Returns the handle for Daylight.Release, or nil (a button that can't cast, or the unit
-- frames module off).
function Daylight.ClickCast(button)
    local me = ns.me
    local h = fn(me, "ClickCast") and call(me.ClickCast, button)
    return h or nil
end

-- A row of auras on parent for unit, built and styled by Daylight UI as a unit frame's
-- (me.AuraRow): opts { kind, size, count, grow, down, hide, only }, with which another filter (Daylight.GroupAuras.Row), and
-- with timer false no time on its icons. The holder to place, or nil.
function Daylight.AuraRow(parent, unit, opts)
    local me, GA = ns.me, Daylight.GroupAuras
    local row = opts.which and GA.Row(parent, unit, opts)
    if row or opts.kind == "cc" then return row or nil end
    row = fn(me, "AuraRow") and call(me.AuraRow, parent, unit, opts)
    if type(row) ~= "table" then return nil end
    if opts.timer == false then GA.HideTime(row.container) end
    return row
end

-- The Party and Raid rows' icon look (docs/tasks/p2-group-auras.yaml). Daylight UI builds the
-- icons; PenUltimate UI paints its own rows' buttons after Daylight UI's paint, claiming nothing.
Daylight.GroupAuras = {}

-- The paint on every aura button, claiming nothing (public me.Paint "aura"); a handle or nil.
function Daylight.GroupAuras.Paint(paint)
    local me = ns.me
    if not fn(me, "Paint") then return nil end
    return quietly(me.Paint, "aura", paint, { owns = {} })
end

-- Whether a PluginsChanged comes from PenUltimate UI starting a painter that claims nothing, or starting or ending a hook.
function Daylight.OwnPaintStarting() return ownStart end

-- Gives a live icon's text the size, font, outline and shadow Daylight UI gives one of its texts size units tall
-- (internal Style.SetTextSize, which writes only a change). Style.Untrack then keeps the text out of Daylight UI's own
-- repaints, as the client owns it. False when either is missing.
function Daylight.GroupAuras.SizeText(fs, size)
    local S = DUI.Style
    if not (fn(S, "SetTextSize") and fn(S, "Untrack")) then return false end
    Daylight.Guarded(S.SetTextSize, fs, size)
    return Daylight.Guarded(S.Untrack, fs)
end

-- What me.AuraRow builds its rows from, for a Settings Preview that draws them on frames of its own (internal
-- UnitFrames Auras.KINDS, SPACING, ASPECT, TIME_SIZE, COUNT_SIZE, BORDER_PX, REFUSED; Auras.PluginRow). kind is
-- opts.kind. Returns { buff, gap, line, w, h (an icon's), time, count (text sizes), groups = { { key, filter, index,
-- cure }, ... } }, or nil when one is missing.
local ROW_KINDS = { debuffs = "debuff", buffs = "selfbuff", cc = "gcc" }
local function unitAuras()
    local n = moduleNs("UnitFrames")
    return type(n) == "table" and type(n.Auras) == "table" and n.Auras or nil
end

-- What Daylight UI writes a live icon's texts in now, read each time: { file, flags, ink (the time's color) }, a part nil
-- when it is missing (internal Style.FontFile, Style.Outline; UnitFrames Auras.TIME_COLOR).
function Daylight.GroupAuras.TextBase()
    local S, A = DUI.Style, unitAuras()
    return { file = call(fn(S, "FontFile")), flags = call(fn(S, "Outline")), ink = A and type(A.TIME_COLOR) == "table" and A.TIME_COLOR or nil }
end

-- General's settings no aura icon is drawn from. One not named here counts as drawn from.
Daylight.GroupAuras.STYLE_UNREAD = {}
for _, key in ipairs({ "barTexture", "barBack", "windowFont", "windowBar", "windowBack", "windowMotion", "lastNames", "rpNames",
    "smoothBars", "motion", "buttonGlow", "portraitFlare", "sounds", "soundKinds", "fadeIn", "fadeOpenWorldOnly",
    "fadeOpenWorldParts", "fadeOnFlight", "fadeGroups", "fadeAllWas", "numbers", "distance", "damage", "padFeatures",
    "padLootHigh", "magnet", "gridSnap", "hidePTRButton", "windowAlpha", "windowTint", "windowTintColor", "gameText", "sct" }) do
    Daylight.GroupAuras.STYLE_UNREAD[key] = true
end

-- Adds v to out as text, a table by its keys in order, without the keys in skip.
local function spell(out, v, skip)
    if type(v) ~= "table" then
        out[#out + 1] = tostring(v)
        return
    end
    local keys = {}
    for k in pairs(v) do
        if not (skip and skip[k]) then keys[#keys + 1] = k end
    end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    out[#out + 1] = "{"
    for _, k in ipairs(keys) do
        out[#out + 1] = tostring(k)
        spell(out, v[k])
    end
    out[#out + 1] = "}"
end

-- What an aura icon draws from Daylight UI's style now, as one string: General's settings, and what they come to where
-- another addon, the screen or the class has a say (internal Style.FONT, Accent, AccentPair, ClassColor, PickedShellStyle,
-- Gradients.RGB, Pixel.perfect). Nil when General cannot be read.
function Daylight.GroupAuras.StyleNow()
    local general, S = type(DUI.DB) == "table" and call(fn(DUI.DB, "General")), DUI.Style
    if type(general) ~= "table" or type(S) ~= "table" then return nil end
    local token = ns.Player and ns.Player.OwnClass()
    local _, shell = call(fn(S, "PickedShellStyle"))
    local out, view = {}, {}
    for k, v in pairs(general) do view[k] = v end

    -- Of the gradients' colors an icon draws the class's own alone, which is read below.

    if type(general.gradients) == "table" then
        view.gradients = {}
        for k, v in pairs(general.gradients) do
            if k ~= "colors" then view.gradients[k] = v end
        end
    end
    spell(out, view, Daylight.GroupAuras.STYLE_UNREAD)
    spell(out, { font = S.FONT or false, own = Daylight.Font.PlayerFont() or false, px = DUI.Pixel and DUI.Pixel.perfect or false,
        scale = UIParent:GetScale(), shell = tostring(shell), accent = { call(fn(S, "Accent")) }, pair = { call(fn(S, "AccentPair")) },
        class = token and { call(fn(S, "ClassColor"), token) } or false,
        gradient = token and { call(fn(DUI.Gradients, "RGB"), token) } or false })
    return table.concat(out, ";")
end

-- heard() runs each time Daylight UI takes other dispel colors into the table its icons are drawn from (a hook after
-- internal UnitFrames UF.ConfigureColors, which fills Auras.DISPEL_COLORS from colors.dispel*). False when either is
-- missing.
function Daylight.GroupAuras.OnDispelColors(heard)
    local n, A = moduleNs("UnitFrames"), unitAuras()
    local UF = n and n.UF
    if not (A and type(A.DISPEL_COLORS) == "table" and fn(UF, "ConfigureColors")) or type(hooksecurefunc) ~= "function" then return false end
    local function colors()
        local out = {}
        spell(out, A.DISPEL_COLORS)
        return table.concat(out, ";")
    end
    local was = colors()
    hooksecurefunc(UF, "ConfigureColors", function()
        local now = colors()
        if now == was then return end
        was = now
        Daylight.Run(heard)
    end)
    return true
end

-- Takes the time off the icons of an aura row's container (internal UnitFrames Auras.SetTimers).
function Daylight.GroupAuras.HideTime(container) call(fn(unitAuras(), "SetTimers"), container, false) end

-- The one client group of Daylight UI's own party and raid rows that shows which of kind ("debuffs", "cc", "buffs"): its kind and
-- its { key, filter, ids, yours } (internal UnitFrames Auras.KINDS gdebuff, gcc, tilebuff, REFUSED). A filter the client refused
-- gives way to every aura of the kind, as Daylight UI does. Nil when there is none.
Daylight.GroupAuras.TILE_KINDS = { debuffs = "gdebuff", cc = "gcc", buffs = "tilebuff" }
function Daylight.GroupAuras.Choice(kind, which)
    local A = unitAuras()
    kind = Daylight.GroupAuras.TILE_KINDS[kind]
    local K = A and type(A.KINDS) == "table" and A.KINDS[kind]
    if type(K) ~= "table" or type(K.groups) ~= "table" then return nil end
    local refused = type(A.REFUSED) == "table" and A.REFUSED or {}
    for _, key in ipairs({ which, "all" }) do
        for _, g in ipairs(K.groups) do
            if g.key == key and not refused[g.filter] then return kind, g end
        end
    end
end

-- A row of auras as Daylight UI's own party and raid frames build them (internal UnitFrames Auras.NewContainer, SetOwnSize,
-- SetTextSizes, SetTimers, SetSwipe, SetTips, AddGroup; AuraLists.Use), for the filters me.AuraRow does not offer. opts as
-- Daylight.AuraRow's, with which (Choice's), gap (units), timer, swipe and tips. Its icons let every click through to the member.
-- A list of spells the player's class has none of shows nothing. Nil when Daylight UI has no such row.
function Daylight.GroupAuras.Row(parent, unit, opts)
    local A, lists = unitAuras(), type(DUI.AuraLists) == "table" and DUI.AuraLists or nil
    local kind, group = Daylight.GroupAuras.Choice(opts.kind, opts.which)
    if not (group and fn(A, "NewContainer") and fn(A, "SetOwnSize") and fn(A, "AddGroup") and fn(lists, "Use")) then return nil end
    local side = opts.grow == "left" and "left" or "right"
    local holder = CreateFrame("Frame", nil, parent)

    -- The client builds a group's first buttons as it is added, so what they look like comes first.

    local size
    local c = call(A.NewContainer, holder, kind, side, unit, opts.down == true, function(box)
        size = A.SetOwnSize(box, opts.size, opts.gap)
        call(fn(A, "SetTextSizes"), box, nil, nil)
        call(fn(A, "SetTimers"), box, opts.timer == true)
        call(fn(A, "SetSwipe"), box, opts.swipe == true)
        call(fn(A, "SetTips"), box, opts.tips == true)
        lists.Use(box, { hide = opts.hide, only = opts.only, boss = false, maxTime = 0 })
    end, true)
    if not (c and size) then
        holder:Hide()
        return nil
    end
    if call(A.AddGroup, c, group.key) then Daylight.Guarded(c.SetAuraGroupMaxFrameCount, c, group.key, opts.count) end
    local w, h = opts.count * size[1] + (opts.count - 1) * opts.gap, size[2]
    local corner = (opts.down and "TOP" or "BOTTOM") .. (side == "left" and "RIGHT" or "LEFT")
    holder:SetSize(w, h)
    c:ClearAllPoints()
    c:SetPoint(corner, holder, corner, 0, 0)
    c:SetSize(w, h)
    holder.container = c
    function holder.SetUnit(u) call(fn(A, "Point"), c, u) end
    return holder
end

-- Whether a row's container has a group (Daylight UI's own list of them). One with none shows nothing, and the client lets only
-- a container with groups hang off another.
function Daylight.GroupAuras.Grouped(container)
    local groups = container and container.dluiGroups
    return type(groups) ~= "table" or next(groups) ~= nil
end

-- Keeps room units clear past the last icon of a row's container, and none in a row without icons: each icon takes that much more
-- of the line and the gap before the next gives it back (the client's AnchorUtil.ApplyFlowLayout). Its own padding would stand
-- in an empty row too. r: the icons' w, h and the gap the row was made with; gap: the one it has now. (Internal UnitFrames Auras.KINDS.)
function Daylight.GroupAuras.Trail(container, r, gap, room)
    local A = unitAuras()
    local K = A and type(A.KINDS) == "table" and A.KINDS[container.dluiKind]
    local id = table.concat({ r.w, r.h, gap, room }, ":")
    if not (K and type(container.dluiGroups) == "table") or container.puuiTrail == id then return end
    if not container.puuiTrail and room == 0 and gap == r.gap then return end
    local done = true
    for _, g in ipairs(K.groups) do
        if container.dluiGroups[g.key] then
            done = Daylight.Guarded(container.SetAuraGroupLayout, container, g.key, { layoutIndex = g.index, elementWidth = r.w + room,
                elementHeight = r.h, elementSpacing = gap - room, lineSpacing = r.gap + 4 }) and done
        end
    end
    container.puuiTrail = done and id or false
end

-- Daylight UI's own time and stack sizes on a row of kind (opts.kind), or nil.
function Daylight.GroupAuras.TextSizes(kind)
    local A = unitAuras()
    if A and type(A.TIME_SIZE) == "table" then return A.TIME_SIZE[ROW_KINDS[kind]], A.COUNT_SIZE end
end

-- which: the row is Daylight.GroupAuras.Row's with that filter; its group carries heals for a list of your class's spells.
function Daylight.GroupAuras.Plan(kind, size, which)
    local A = unitAuras()
    local tile, only
    if which then
        tile, only = Daylight.GroupAuras.Choice(kind, which)
        if not only then return nil end
    end
    kind = tile or ROW_KINDS[kind]
    if not A then return nil end
    for _, name in ipairs({ "KINDS", "SPACING", "TIME_SIZE" }) do
        if type(A[name]) ~= "table" or A[name][kind] == nil then return nil end
    end
    if not (type(A.ASPECT) == "number" and type(A.BORDER_PX) == "number") then return nil end
    local refused = type(A.REFUSED) == "table" and A.REFUSED or {}
    local p = { kind = kind, buff = kind == "selfbuff" or kind == "tilebuff", gap = A.SPACING[kind], line = A.SPACING[kind] + 4, w = size,
        h = math.floor(size * A.ASPECT + 0.5), time = A.TIME_SIZE[kind], count = A.COUNT_SIZE, groups = {} }

    if only then
        p.groups[1] = { key = only.key, filter = only.filter, index = only.index, heals = only.ids ~= nil }
        return p
    end

    -- The spare group stands in only where the client refused a part of the split.

    local split, whole = kind == "debuff", true
    for _, g in ipairs(A.KINDS[kind].groups) do
        if split and (g.key == "cure" or g.key == "rest") and refused[g.filter] then whole = false end
    end
    for _, spare in ipairs({ false, true }) do
        for _, g in ipairs(A.KINDS[kind].groups) do
            if not g.lazy and (g.fallback == true) == spare and not (spare and whole) and not refused[g.filter] then
                p.groups[#p.groups + 1] = { key = g.key, filter = g.filter, index = g.index, cure = g.halo == true }
            end
        end
    end
    return p
end

-- Gives a preview's own text the font, outline and shadow Daylight UI gives one of its texts size units tall
-- (Style.ApplyFont), without Style.Text, which keeps every text it makes to paint again. False when missing.
function Daylight.GroupAuras.Font(fs, size)
    local S = DUI.Style
    local general = type(DUI.DB) == "table" and fn(DUI.DB, "General") and call(DUI.DB.General)
    if not (type(general) == "table" and fn(S, "SetFace") and fn(S, "FontFile") and fn(S, "Outline") and type(S.TEXT_SHADOW) == "table") then
        return false
    end
    local drop = S.TEXT_SHADOW
    local shadow = general.textShadow == false and 0 or drop[3]
    fs:SetShadowOffset(drop[1], drop[2])
    call(S.SetFace, fs, call(S.FontFile), size * (tonumber(general.fontScale) or 1), call(S.Outline), shadow)
    fs:SetShadowColor(0, 0, 0, shadow)
    return true
end

-- Daylight UI's time format for a preview's button (Style.DurationFormatter), or nil. on false: one that writes nothing.
function Daylight.GroupAuras.TimeFormat(on) return call(fn(DUI.Style, "DurationFormatter"), on == false and 0 or nil) end

-- A lean shell of Daylight UI's on frame btn, as Style.Shell builds one: the outline (a buff's), its corner caps and
-- the shadow, in Daylight UI's own files. It is not among the shells Daylight UI lays out or lights again; its owner
-- calls Daylight.GroupAuras.LayShell. Nil when a part is missing.
function Daylight.GroupAuras.NewShell(btn, buff)
    local S, A = DUI.Style, unitAuras()
    local art = type(S) == "table" and S.SHELL_ART
    if not (A and type(art) == "table" and type(art.CORNER_COORDS) == "table" and fn(S, "LayoutShell")) then return nil end
    local s = ns.Render.LeanShell(btn, art, buff)
    s.opts = { noBackground = true, noBevel = true, borderPx = A.BORDER_PX, lean = true, noBorder = not buff }
    return s
end

-- What Daylight UI's borders, shadows and glows would take from class token where they take the live player's:
-- { accent = { lo, hi } or nil while the accent is not the class's, one (the accent as one color), class = rgb,
-- pair = { lo, hi } or nil }.
function Daylight.GroupAuras.ClassTones(token)
    local S, G = DUI.Style, DUI.Gradients
    local r, g, b = call(fn(S, "ClassColor"), token)
    local t = { class = r and { r, g, b } or nil, one = Daylight.ClassAccent(token) }
    local flat = call(fn(G, "Flat"))
    if t.one then
        local single = flat or Daylight.Fit.Ok("accent") or Daylight.Setting("general", "accent") ~= "classGradient"
        t.accent = single and { t.one, t.one } or { Daylight.ClassAccent(token, false, true), Daylight.ClassAccent(token, true) }
    end
    local lo, hi = nil, nil
    if call(fn(G, "Has"), token) then lo, hi = call(fn(G, "RGB"), token) end
    if lo and type(S.CLASS_LIFT) == "number" then
        local dark, half = {}, {}
        for i = 1, 3 do
            dark[i] = lo[i] + (hi[i] - lo[i]) * S.CLASS_LIFT
            half[i] = (dark[i] + hi[i]) / 2
        end
        t.pair = flat and { half, half } or { dark, hi }
    end
    return t
end

-- What a player of class token has a shell drawn from now: { look (General's values, with that class's accent and
-- colors), glow (the glow's two ends, or nil) }. For Daylight.GroupAuras.LayShell.
function Daylight.GroupAuras.ClassLook(token)
    local general, S = call(fn(DUI.DB, "General")), DUI.Style
    local t, look = Daylight.GroupAuras.ClassTones(token), {}
    for k, v in pairs(type(general) == "table" and general or {}) do look[k] = v end
    local one, accent = t.one, t.accent
    if not one then
        local r, g, b = call(fn(S, "Accent"))
        one = r and { r, g, b } or nil
    end
    if not accent then
        local lo, hi = call(fn(S, "AccentPair"))
        accent = lo and { lo, hi } or one and { one, one } or nil
    end
    local mode, edge = look.glowColor or "border", look.borderColor
    look.accentPair = accent
    for _, part in ipairs({ "border", "shadow" }) do
        if look[part .. "Color"] == "class" and t.class then look[part .. "Color"], look[part .. "Custom"] = "custom", t.class end
    end
    if look.shadowColor == "accent" then look.shadowColor, look.shadowCustom = "custom", one end

    -- An accent of one color sweeps no border.

    if accent and accent[1] == accent[2] then look.gradientBorder = false end
    local pair
    if mode == "class" then
        pair = t.class and { t.class, t.class } or accent
    elseif mode == "classGradient" then
        pair = t.pair or accent
    elseif mode == "accent" or mode == "border" and edge ~= "accent" and edge ~= "class" and edge ~= "custom" then
        pair = accent
    end
    return { look = look, glow = pair and { lo = pair[1], hi = pair[2] } or nil }
end

-- Lays shell s out for the scale it has and General's style of now (Style.LayoutShell): for the player's own class, or
-- with c, a Daylight.GroupAuras.ClassLook, for that class.
function Daylight.GroupAuras.LayShell(s, c)
    s.opts.look, s.opts.glowOver = c and c.look, c and c.glow
    call(fn(DUI.Style, "LayoutShell"), s)
end

-- The icon's inset in btn's units, the width of Daylight UI's icon border.
function Daylight.GroupAuras.Inset(btn)
    local A = unitAuras()
    return DUI.Pixel.Px(btn, A and A.BORDER_PX or 2)
end

-- A debuff's square edge and, on one you can dispel, the light behind it, handed to preview button btn as Daylight UI
-- hands them to the client (Auras.RegisterDispelEdge; Style.AuraHalo, PlaceAuraHalo). w: the icon's width. halo: the
-- light btn had. Returns its light.
function Daylight.GroupAuras.Dispel(btn, edge, cure, w, halo)
    local A, S = unitAuras(), DUI.Style
    if not A then return end
    local c = A.DEBUFF_BORDER
    if type(c) == "table" then ns.Render.Paint(edge, c, 1) end
    call(fn(A, "RegisterDispelEdge"), btn, edge)
    if not cure then return end
    halo = call(fn(S, "AuraHalo"), btn, A.DISPEL_COLORS, true, nil, halo)
    if halo then call(fn(S, "PlaceAuraHalo"), halo, btn, w) end
    return halo
end

-- Draws an aura row container's icon borders again, at the scale and in the style of now, once restrictions lift.
-- Daylight UI does it only for another border look (internal UnitFrames Auras.SetBorder, which tells looks with a glow
-- setting apart by their table), so it gets a new table of its own look: a glow that follows General's.
function Daylight.GroupAuras.Reborder(container)
    call(fn(unitAuras(), "SetBorder"), container, { glowPart = "general" })
end

function Daylight.Meter.Held(id) return taken["meter:" .. (id or "main")] ~= nil end

-- A hold an earlier PenUltimate UI build wrote into Daylight UI's switch itself, its player value
-- saved in store.meterPrior: written back (internal DUI:Set) and cleared once it reads back,
-- so the stand-in then records the player's value. Kept, with store.priorReport saying why,
-- while the info panel is off, when the write does not take, or when the record is ambiguous.
-- Returns true when no record is left.
function Daylight.Meter.RestorePrior(id, store)
    if type(store) ~= "table" or store.meterPrior == nil then return true end
    local report = store.priorReport
    if type(report) == "table" and report.reason == "ambiguous" then return false end
    local prior, now = store.meterPrior, Daylight.Meter.Setting(id, "enabled")
    if now == nil or not fn(DUI, "Set") then
        store.priorReport = { reason = "infopanel-off" }
        return false
    end
    if now ~= prior then call(DUI.Set, DUI, "InfoPanel", Daylight.Meter.Path(id) .. ".enabled", prior) end
    if Daylight.Meter.Setting(id, "enabled") ~= prior then
        store.priorReport = { reason = "write-failed" }
        return false
    end
    store.meterPrior, store.priorReport = nil, nil
    return true
end

-- == Meter behavior (internal: InfoPanel's meter views, report, breakdown, windows) ==

-- PenUltimate UI draws the meters; Daylight UI keeps doing what they do. These reach the views,
-- windows and popups Daylight UI's own meter uses, each detected first; a missing one reads
-- as unavailable (false, nil or an empty list).

local function meterNs()
    local P = moduleNs("InfoPanel")
    return P and type(P.Meter) == "table" and P or nil
end

-- Daylight UI's view of meter window id (Meter.ViewOf), or nil.
local function view(id)
    local P = meterNs()
    local viewOf = P and fn(P.Meter, "ViewOf")
    local m = viewOf and call(viewOf, id or "main")
    return type(m) == "table" and m or nil
end

-- The source Daylight UI shows at rank in window m (its own table, for its popups), or nil.
local function source(m, rank)
    local s = fn(m, "Sources") and call(m.Sources)
    return type(s) == "table" and type(rank) == "number" and s[rank] or nil
end

-- The window's fight choices, as Daylight UI's fight menu lists them: { key, label, text,
-- session, fight } each, Overall, then Current, then each earlier fight.
function Daylight.Meter.Fights(id)
    local m = view(id)
    local list = m and fn(m, "FightChoices") and call(m.FightChoices)
    return type(list) == "table" and list or {}
end

-- The choice the window shows now, picked the way Daylight UI's menu marks it, or nil.
function Daylight.Meter.Fight(id)
    local m = view(id)
    if not m then return nil end
    local choices = Daylight.Meter.Fights(id)
    local session = Daylight.Meter.Setting(id, "session")
    for _, c in ipairs(choices) do
        if (c.fight and c.fight == m.fight) or (not c.fight and not m.fight and c.session == session) then return c end
    end
    return choices[2]
end

-- Shows a fight choice in the window, as a pick from Daylight UI's fight menu does (same
-- fight across windows, current and overall settings included).
function Daylight.Meter.PickFight(id, choice)
    local m = view(id)
    local pick = m and fn(m, "PickFight")
    if not (pick and type(choice) == "table") then return false end
    call(pick, choice)
    return true
end

-- Toggles Daylight UI's report window for the window, beside anchor: the whole list, or the
-- spells of the player at rank (a Shift-click on their row).
function Daylight.Meter.Report(id, anchor, rank)
    local P, m = meterNs(), view(id)
    local R = P and P.Report
    local toggle = fn(R, "Toggle")
    if not (toggle and m) then return false end
    local who = rank and source(m, rank) or nil
    if rank and not who then return false end
    call(toggle, m, nil, who)
    local f = R.frame
    if anchor and type(f) == "table" and fn(f, "IsShown") and f:IsShown() then
        f:ClearAllPoints()
        f:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", -8, 0)
    end
    return true
end

-- Daylight UI's hover breakdown for the player at rank beside the row frame bar (it reads
-- bar.src, bar.meter and bar.name). refresh: keep it open and update its numbers. No rank
-- hides it.
function Daylight.Meter.Hover(id, bar, rank, refresh)
    local P = meterNs()
    local B = P and P.Breakdown
    if type(B) ~= "table" then return false end
    if not rank then
        if fn(B, "Hide") then call(B.Hide) end
        return true
    end
    local m = view(id)
    local src = m and source(m, rank)
    local f = fn(B, refresh and "Refresh" or "Show")
    if not (src and f and type(bar) == "table") then return false end
    bar.src, bar.meter = src, m
    if refresh then call(f) else call(f, bar) end
    return true
end

-- Damage-dealt modes, whose breakdown lists targets too. Daylight UI keeps this table local
-- (Breakdown.lua DEALT), so it is named here.
local DEALT = { damage = true, dps = true }

local function breakdownData()
    local P = meterNs()
    local B = P and P.Breakdown
    return fn(B, "Spells") and B or nil
end

-- Whether Daylight UI's hover breakdown data can be read (its Breakdown.Spells and the
-- window's view). False: PenUltimate UI shows Daylight UI's own popup instead.
function Daylight.Meter.HoverReadable(id)
    local m = breakdownData() and view(id)
    return m ~= nil and fn(m, "Mode") ~= nil and fn(m, "FightTitle") ~= nil
end

local function isSecret(v)
    local f = rawget(_G, "issecretvalue")
    return f ~= nil and f(v) == true
end
local function secret(v) return isSecret(v) end

-- How long the fight the window shows has run, in seconds, or nil when none is known or it is secret. Daylight UI's
-- header's order: the game's clock for the running or overall fight, the fight list's length, the fight's own.
function Daylight.Meter.Seconds(id)
    local m = view(id)
    if not m then return nil end
    local length
    if not m.fight and not (fn(m, "Sample") and call(m.Sample)) then
        local kind = fn(m, "SessionType") and call(m.SessionType)
        local clock = fn(rawget(_G, "C_DamageMeter"), "GetSessionDurationSeconds")
        if kind and clock then length = call(clock, kind) end
    end
    if type(length) ~= "number" and fn(m, "FightTitle") then length = select(2, call(m.FightTitle)) end
    if type(length) ~= "number" and fn(m, "Seconds") then
        length = call(m.Seconds, fn(m, "Sources") and select(2, call(m.Sources)) or nil)
    end
    if secret(length) then return nil end
    if type(length) == "number" and length >= 0 then return length end
end

-- Daylight UI's text for key (its translation table), or key.
function Daylight.Text(key)
    local L = type(DUI) == "table" and DUI.L
    local t = type(L) == "table" and L[key]
    return type(t) == "string" and t or key
end

-- Spells in Daylight UI's palette: colors[i] is spell i's { r, g, b } (Breakdown.SpellColors,
-- which keeps a spell's color fight to fight).
local function spellColors(B, spells, n)
    local out = {}
    local palette = type(B.SPELL_COLORS) == "table" and B.SPELL_COLORS
    local spot = palette and n > 0 and fn(B, "SpellColors") and call(B.SpellColors, spells, n)
    for i = 1, n do
        local c = type(spot) == "table" and palette[spot[i]]
        if type(c) == "table" then out[i] = c end
    end
    return out
end

-- The palette colors a list of spells takes, as SpellList's.
function Daylight.Meter.SpellColors(spells)
    local B = breakdownData()
    return B and spellColors(B, spells, #spells) or {}
end

-- The player at rank in window id, with Daylight UI's breakdown data and view, or nil.
local function picked(id, rank)
    if not Daylight.Meter.HoverReadable(id) then return nil end
    local B, m = breakdownData(), view(id)
    return B, m, source(m, rank)
end

-- The player's spells as Daylight UI lists them (Breakdown.Spells: merged, a death's hits in
-- deaths mode), every one, with their palette colors; or nil and the reason there is none.
function Daylight.Meter.SpellList(id, rank)
    local B, m, src = picked(id, rank)
    if not src then return nil end
    local spells, reason = call(B.Spells, src, m)
    if type(spells) ~= "table" then return nil, type(reason) == "string" and reason or nil end
    return spells, spellColors(B, spells, #spells)
end

-- The breakdown of the player at rank as data (public API.MeterBreakdown, 1.25): copies of
-- Daylight UI's target list and death log, or nil. Gated like the rest of the details data.
local function breakdown(id, rank)
    if not Daylight.Meter.HoverReadable(id) then return nil end
    local b = call(fn(API, "MeterBreakdown"), id or "main", rank)
    return type(b) == "table" and b or nil
end

-- A list's reason as Daylight UI writes it: "wait" is its "Available after combat".
local function reasonOf(b, list)
    local why = type(b.why) == "table" and b.why[list]
    return why == "wait" and Daylight.Text("Available after combat") or nil
end

-- The player's targets (or attackers) as Daylight UI lists them (merged by name, plain only),
-- or nil and the reason.
function Daylight.Meter.TargetList(id, rank)
    local b = breakdown(id, rank)
    if not b then return nil end
    if type(b.targets) ~= "table" then return nil, reasonOf(b, "targets") end
    return b.targets
end

-- The player's death in deaths mode (the row's death recap): the hits and heals before it,
-- oldest first, { ago, spell, icon, id, source, amount, heal, hp, overkill, killing } each;
-- or nil and the reason.
function Daylight.Meter.DeathList(id, rank)
    local b = breakdown(id, rank)
    if not b then return nil end
    if type(b.deaths) ~= "table" then return nil, reasonOf(b, "deaths") end
    return b.deaths
end

-- Who the row at rank is and what the window shows: { name, class, total, mode, fight }.
-- Name and total may be secret.
function Daylight.Meter.SourceInfo(id, rank)
    local _, m, src = picked(id, rank)
    if not src then return nil end
    local mode = call(m.Mode)
    return { name = src.name, class = src.classFilename, total = src.totalAmount,
        mode = type(mode) == "table" and mode.key or nil, fight = call(m.FightTitle) }
end

local function guidOf(src)
    local P = meterNs()
    local f = P and fn(P.Meter, "GuidOf")
    if not f then return nil end
    return call(f, src)
end

-- A handle that finds the player at rank again after the list changes: their source, plain
-- GUID or creature id (Meter.GuidOf, which knows other players in a fight by class and spec),
-- or their death in deaths mode. Nil when there is no such row.
function Daylight.Meter.Who(id, rank)
    local _, _, src = picked(id, rank)
    if not src then return nil end
    local who = { src = src }
    local r = src.deathRecapID
    if type(r) == "number" and not isSecret(r) and r > 0 then who.recap = r end
    who.guid, who.creature = guidOf(src)
    return who
end

-- The rank of the player who names in window id now, or nil when they left the list.
function Daylight.Meter.Find(id, who)
    local m = type(who) == "table" and view(id)
    local list = m and fn(m, "Sources") and call(m.Sources)
    for i, src in ipairs(type(list) == "table" and list or {}) do
        if src == who.src then return i end
        if who.recap then
            local r = src.deathRecapID
            if not isSecret(r) and r == who.recap then return i end
        elseif who.guid ~= nil or who.creature ~= nil then
            local g, c = guidOf(src)
            if (who.guid ~= nil and g == who.guid) or (who.guid == nil and c ~= nil and c == who.creature) then return i end
        end
    end
    return nil
end

-- What Daylight UI's hover breakdown lists for the player at rank in window id, read from
-- its data functions (Breakdown.Spells, Targets, SpellColors), never its frames. Nil when
-- they cannot be read; false when Daylight UI would show nothing; else
--   spells, targets   Daylight UI's entries { name, icon, amount, ... }, cut to its limits
--   colors            colors[i] is spell i's { r, g, b } (Daylight UI's info.spell palette)
--   reason            why there is no list yet ("Available after combat"), or nil
--   death             the spells are a death's last hits (no shares)
--   mode, fight       the mode key and the fight's title
--   class, total      the player's class token and total amount (may be secret)
--   width             Daylight UI's popup width in its units
-- Names and amounts may be secret.
function Daylight.Meter.HoverData(id, rank)
    if not Daylight.Meter.HoverReadable(id) then return nil end
    local B = breakdownData()
    local info = Daylight.Meter.SourceInfo(id, rank)
    if not info then return false end
    local spells, reason = call(B.Spells, select(3, picked(id, rank)), view(id))
    if type(spells) ~= "table" then spells = nil end
    if not spells and type(reason) ~= "string" then return false end
    local out = { reason = not spells and reason or nil, mode = info.mode, fight = info.fight,
        class = info.class, total = info.total, width = tonumber(B.WIDTH), spells = {}, targets = {}, colors = {} }
    if not spells then return out end
    local n = math.min(#spells, tonumber(B.ROWS) or 8)
    for i = 1, n do out.spells[i] = spells[i] end
    out.death = n > 0 and spells[1].death == true
    out.colors = spellColors(B, spells, n)
    if DEALT[info.mode] then
        local targets = Daylight.Meter.TargetList(id, rank)
        for i = 1, math.min(targets and #targets or 0, tonumber(B.TARGETS) or 3) do out.targets[i] = targets[i] end
    end
    return out
end

-- The windows Daylight UI draws itself, and the one its Meters page has the settings of (internal ns.MeterOptions picked and
-- Pick), the first of them when that is another. Nil when PenUltimate UI draws every one.
function Daylight.Meter.Left()
    local out = {}
    for _, w in ipairs(Daylight.Meter.Windows()) do
        if not Daylight.Holds(w.id == "threat" and "threat" or "meter:" .. w.id) then out[#out + 1] = w end
    end
    return out
end

function Daylight.Meter.Picked()
    local MO = (meterNs() or {}).MeterOptions
    local left = Daylight.Meter.Left()
    if not (left[1] and fn(MO, "Pick")) then return nil end
    for _, w in ipairs(left) do if w.id == MO.picked then return w.id end end
    MO.Pick(left[1].id)
    return left[1].id
end

function Daylight.Meter.Pick(id) call(fn((meterNs() or {}).MeterOptions, "Pick"), id) end

-- The kinds of meter window Daylight UI can make, in its order: { key, label } each (public
-- API.MeterPresets, 1.25). other: those that are not meter windows (the fight summary), which
-- PenUltimate UI does not draw.
function Daylight.Meter.Presets(other)
    local out = {}
    local list = call(fn(API, "MeterPresets"))
    for _, p in ipairs(type(list) == "table" and list or {}) do
        if (p.kind == "meter") ~= (other == true) then out[#out + 1] = { p.key, p.label } end
    end
    return out
end

-- How many windows of their own a player may have (internal Windows.MAX), or 0.
function Daylight.Meter.MaxWindows()
    local P = meterNs()
    local W = P and type(P.Windows) == "table" and P.Windows
    return W and tonumber(W.MAX) or 0
end

-- The player's own windows (public, 1.25): a new one from preset key (its id, or nil), removed
-- (the two built in cannot go), renamed, and moved one step up (-1) or down (1) their list.
function Daylight.Meter.AddWindow(key) return call(fn(API, "AddMeterWindow"), key) end
function Daylight.Meter.RemoveWindow(id) return call(fn(API, "RemoveMeterWindow"), id) == true end
function Daylight.Meter.RenameWindow(id, name) return call(fn(API, "RenameMeterWindow"), id, name) == true end
function Daylight.Meter.MoveWindow(id, delta) return call(fn(API, "MoveMeterWindow"), id, delta) == true end

-- == Fading as one picture ==

do

-- The fade group the area whose fade is at path in the settings of scope (PenUltimate UI's when nil) is in on Daylight UI's
-- Fade page, or nil (internal DUI.Fade.GroupOf).
local function fadeGroup(path, scope)
    local F = type(DUI.Fade) == "table" and DUI.Fade or nil
    local group = fn(F, "GroupOf") and call(F.GroupOf, scope or "PenUltimateUI", path)
    return type(group) == "table" and group or nil
end

function Daylight.FadeGroupName(path, scope)
    local group = fadeGroup(path, scope)
    return group and tostring(group.name) or nil
end

-- The opacity a fade area shows at while it is not faded (Fade.Read): its group's, else own's, the area's saved fade.
function Daylight.FadeOpacity(path, own, scope)
    local group = fadeGroup(path, scope)
    if group and type(group.fade) == "table" then own = group.fade end
    local v = type(own) == "table" and own.opacity
    if type(v) ~= "number" or isSecret(v) then return 1 end
    return math.max(0, math.min(1, v))
end

-- Whether the mouse brings Daylight UI's area with its fade at path in the settings of scope back: its group's choice,
-- else its own, and always while it is hushed (Fade.Goal).
function Daylight.FadeWakes(key, path, scope)
    if Daylight.Hushed(key) and not InCombatLockdown() then return true end
    local group = fadeGroup(path, scope)
    if group and type(group.fade) == "table" then return group.fade.mouseover ~= false end
    return Daylight.Setting(scope, path .. ".mouseover") ~= false
end

end

-- == Daylight UI's scenes ==
--
-- The campfire, the fishing and crafting scenes, the death screen and a flight hush Daylight UI's areas by the start of
-- their keys (internal DUI.Fade.Hush, Unhush). A plugin's areas have keys of their own, so each of PenUltimate UI's names the
-- area it stands for and is hushed with it.

do

local AREA = "plugin." .. addon .. "."
local OURS = addon .. ":"
local standsFor = {}    -- PenUltimate UI's area -> Daylight UI's
local hushes = {}       -- Daylight UI's hush -> the key starts it names

local function reaches(starts, key)
    for _, p in ipairs(starts) do
        if key:sub(1, #p) == p then return true end
    end
    return false
end

local function join(name, snap)
    local list = {}
    for mine, key in pairs(standsFor) do
        if reaches(hushes[name], key) then list[#list + 1] = AREA .. mine end
    end
    call(DUI.Fade.Hush, OURS .. name, list, snap)
end

local function ours(name) return name:sub(1, #OURS) == OURS end

if fn(DUI.Fade, "Hush") and fn(DUI.Fade, "Unhush") and fn(ns.me, "Hook") then
    quietly(ns.me.Hook, DUI.Fade, "Hush", function(name, starts, snap)
        if ours(name) then return end
        hushes[name] = starts
        join(name, snap)
    end)
    quietly(ns.me.Hook, DUI.Fade, "Unhush", function(name, snap)
        if ours(name) or not hushes[name] then return end
        hushes[name] = nil
        call(DUI.Fade.Unhush, OURS .. name, snap)
    end)
end

-- Registers a fade area of PenUltimate UI's (public me.RegisterFade) that stands for Daylight UI's area key. No other area's
-- key may start with def.key unless it is hushed with it. True when Daylight UI took it.
function Daylight.RegisterFade(def, key)
    if not fn(ns.me, "RegisterFade") or ns.me.RegisterFade(def) == false then return false end
    standsFor[def.key] = key
    for name in pairs(hushes) do join(name) end
    return true
end

-- Whether a scene or a flight hushes Daylight UI's area key now.
function Daylight.Hushed(key)
    for _, starts in pairs(hushes) do
        if reaches(starts, key) then return true end
    end
    return false
end

-- Whether a scene shows the player's cast itself, so no cast bar does (internal event "CastElsewhere", DUI.On). cb() runs
-- at each change.
local elsewhere, onElsewhere = false, {}
if fn(DUI, "On") then
    call(DUI.On, "CastElsewhere", function(on)
        elsewhere = on == true
        for _, cb in ipairs(onElsewhere) do Daylight.Run(cb) end
    end)
end

function Daylight.CastElsewhere() return elsewhere end
function Daylight.OnCastElsewhere(cb) onElsewhere[#onElsewhere + 1] = cb end

end

-- == The personal display's docked bars (internal: UnitFrames ns.Personal OnOwn, Dock, Carry; core Options.GetPage
-- "UnitFrames.personal") ==
--
-- Daylight UI's display carries the cast bar and the swing timers that stand on their own as it follows the camera, when
-- the player asks. It asks OnOwn whether there is one and moves them in Dock. PenUltimate UI's stand in both.

do

local Personal = {}
Daylight.Personal = Personal

-- The display's word for a bar -> { its word for how far that bar moves, Daylight UI's piece }.
local KINDS = { castbar = { "cast", "playerCastbar" }, swing = { "swing", "swing" } }
local bars = {}         -- the display's word -> a function giving PenUltimate UI's frames that stand on their own
local joined = false
local placed            -- the handle that hears PenUltimate UI's bars placed

local function display()
    local u = moduleNs("UnitFrames")
    local P = u and u.Personal
    return fn(P, "OnOwn") and fn(P, "Dock") and fn(P, "Carry") and P or nil
end

local function alone(kind)
    return bars[kind] and taken[KINDS[kind][2]] and bars[kind]() or {}
end

local function carry()
    local P = display()
    if not P then return end
    for kind in pairs(bars) do
        for _, f in ipairs(alone(kind)) do call(P.Carry, f, KINDS[kind][1]) end
    end
end

-- Daylight UI grays each switch by its own bar's place. While PenUltimate UI stands in, its bar's counts.
local function rows()
    local page = call(fn(DUI.Options, "GetPage"), "UnitFrames.personal")
    for _, group in ipairs(type(page) == "table" and type(page.groups) == "table" and page.groups or {}) do
        for _, item in ipairs(type(group.items) == "table" and group.items or {}) do
            local kind = type(item.key) == "string" and item.key:match("^personal%.(%l+)$")
            local disabled = KINDS[kind] and fn(item, "disabled")
            if disabled then
                item.disabled = function(read)
                    if not (bars[kind] and taken[KINDS[kind][2]]) then return disabled(read) end
                    return read("personal.enabled") ~= true or alone(kind)[1] == nil
                end
            end
        end
    end
end

-- frames(): PenUltimate UI's bars of kind ("castbar" or "swing") that stand on a mover of their own now.
function Personal.Follow(kind, frames)
    local P = display()
    if not (P and fn(ns.me, "Wrap") and fn(ns.me, "Hook") and fn(ns.me, "On")) then return end
    bars[kind] = frames
    placed = placed or ns.me.On("FramePlaced", function(key)
        if type(key) == "string" and key:find("^plugin%." .. addon .. "%.player%.") then call(P.Dock) end
    end)
    if joined then return end
    joined = true
    quietly(ns.me.Wrap, P, "OnOwn", function(original, which) return original(which) or alone(which)[1] ~= nil end)
    quietly(ns.me.Hook, P, "Dock", carry)
    rows()
end

-- PenUltimate UI's bars of kind are off.
function Personal.Leave(kind)
    bars[kind] = nil
    if next(bars) ~= nil or not placed then return end
    Daylight.Release(placed)
    placed = nil
end

end

-- == The personal display's look (internal: UnitFrames ns.Personal Angle, Shape, LayoutCombo, Layout, PaintHealth, UpdatePower, UpdateHealth,
-- FillSample, and its frame's body; ns.UF.HealthMode; core Style.GetShell, HideShell, BarBack, BorderPx, ClearBarStops) ==
--
-- Daylight UI lays the display out, fills its bars and writes its texts, on the live one and on the sample in the settings. PenUltimate UI hears each
-- layout and each paint, and answers how far its ends lean.

do

local P = Daylight.Personal
local heard = {}                                    -- the hooks and the wrap, while the look is on

local function plain(v) return not isSecret(v) and type(v) == "number" and v or nil end

local function parts()
    local mod = call(fn(DUI, "GetModule"), DUI, "UnitFrames")
    local u = type(mod) == "table" and mod.enabled and type(mod.ns) == "table" and mod.ns or nil
    local PR, S = u and u.Personal, type(DUI.Style) == "table" and DUI.Style
    for _, name in ipairs({ "Angle", "Shape", "LayoutCombo", "Layout", "PaintHealth", "UpdatePower", "UpdateHealth", "FillSample" }) do
        if not fn(PR, name) then return nil end
    end
    for _, name in ipairs({ "GetShell", "HideShell", "BarBack", "BorderPx" }) do
        if not fn(S, name) then return nil end
    end
    return PR, S, u, mod
end

-- Whether PenUltimate UI can draw the display.
function P.Available() return parts() ~= nil and fn(ns.me, "Wrap") ~= nil and fn(ns.me, "Hook") ~= nil end

-- Daylight UI's settings of the display, or nil.
function P.Settings()
    local _, _, _, mod = parts()
    local cfg = mod and type(mod.db) == "table" and mod.db.personal
    return type(cfg) == "table" and cfg or nil
end

-- The pieces of display h: { body, health, power, line, mana, cost, over, segments, pips }, or nil when one is missing. mana and cost can be.
-- segments: the bars past the health fill (its heals, the others' and the shield), once they are made.
function P.Pieces(h)
    local b = type(h) == "table" and h.body
    if not (type(b) == "table" and fn(b.health, "GetStatusBarTexture") and fn(b.power, "GetStatusBarTexture") and fn(b.separator, "SetAlpha")
        and fn(b.healthText, "GetParent")) then
        return nil
    end
    local segments = {}
    for _, key in ipairs({ "heals", "healsOther", "absorbs" }) do
        local s = b[key]
        if fn(s, "GetStatusBarTexture") and fn(s.wedge, "SetAlpha") then segments[#segments + 1] = s end
    end
    local pips = type(h.combo) == "table" and type(h.combo.pips) == "table" and h.combo.pips or {}
    return { body = b, health = b.health, power = b.power, line = b.separator, mana = b.altMana, cost = b.costHolder,
        over = b.healthText:GetParent(), segments = segments, pips = pips }
end

-- Hides Daylight UI's border and empty parts of a body or a pip, or shows them again. bars: the bars on it.
function P.Bare(frame, bars, bare)
    local _, S = parts()
    if not S then return end
    call(S.HideShell, call(S.GetShell, frame), bare)
    for _, bar in ipairs(bars) do
        local back = call(S.BarBack, bar)
        if fn(back, "SetShown") then back:SetShown(not bare) end
    end
end

-- How wide Daylight UI's border on frame is, in px: what lies inside it starts there.
function P.Border(frame)
    local _, S = parts()
    return S and plain(call(S.BorderPx, frame)) or 0
end

-- Which ends lean and which of those the other way, as the player picked them: right, left, right flipped, left flipped.
function P.Ends(cfg) return cfg.slant ~= false, cfg.slantLeft == true, cfg.slantUnder == true, cfg.slantUnderLeft == true end

-- What Daylight UI painted a bar of display h in when the player gave it a color of its own: the color at its left and at its right, or, third, one color
-- that may be secret. Nil for the class's or the resource's color, which PenUltimate UI has its own of. kind: "health" or "power".
function P.OwnColor(h, kind, cfg)
    local _, _, u = parts()
    local pick = cfg[kind == "health" and "colorHealth" or "colorPower"]
    local bar = type(h.body) == "table" and h.body[kind]
    if not (u and bar) then return nil end
    if kind == "health" then
        if pick == nil or pick == "player" or call(fn(u.UF, "HealthMode"), h.paint) == "class" then return nil end
    elseif bar.stanceN == nil then
        local shared = type(u.UF) == "table" and type(u.UF.colors) == "table" and u.UF.colors.power
        if pick == "global" then pick = shared end
        if pick == nil or pick == "player" or pick == "type" then return nil end
    end
    local lo, hi = Daylight.Plates.FillColors(bar:GetStatusBarTexture())
    if lo then return lo, hi end
    return nil, nil, { bar:GetStatusBarColor() }
end

-- Hides what Daylight UI fills a bar with, its many colors included (Style.ClearBarStops), or shows the fill again.
function P.Fill(bar, hidden)
    local _, S = parts()
    if hidden then call(fn(S, "ClearBarStops"), bar) end
    bar:GetStatusBarTexture():SetAlpha(hidden and 0 or 1)
end

-- The bar texture picked for this bar alone, or nil.
function P.Texture(h, kind, cfg)
    if type(cfg.media) ~= "table" or cfg.media[kind] == nil then return nil end
    return h.body[kind]:GetStatusBarTexture():GetTexture()
end

-- Turns the look on with o, or off with nil. lean(): how far the ends lean, unless the player set that for the display. laid(h, cfg), pips(h, cfg)
-- and painted(h, kind) hear display h laid out, its combo points laid out and its health or power bar painted. Daylight UI then lays it out again.
function P.Dress(o)
    local PR = parts()
    for _, h in ipairs(heard) do Daylight.Unhook(h) end
    wipe(heard)
    if not PR then return end
    if o then
        local function hear(name, f) heard[#heard + 1] = quietly(ns.me.Hook, PR, name, f) end
        heard[1] = quietly(ns.me.Wrap, PR, "Angle", function(original)
            local cfg = P.Settings()
            if not cfg or cfg.ownAngle == true then return original() end
            return o.lean()
        end)
        hear("Shape", function(h, cfg) o.laid(h, cfg) end)
        hear("LayoutCombo", function(h, cfg) o.pips(h, cfg) end)
        hear("PaintHealth", function(h) o.painted(h, "health") end)
        hear("UpdatePower", function() if PR.frame and not PR.frame.test then o.painted(PR.frame, "power") end end)
        hear("FillSample", function(h) o.painted(h, "power") end)

        -- A color that follows the health changes with it.

        hear("UpdateHealth", function()
            local h, cfg = PR.frame, P.Settings()
            if h and cfg and not h.test and call(fn(moduleNs("UnitFrames").UF, "HealthMode"), h.paint) == "gradient" then o.painted(h, "health") end
        end)
    end
    P.Relayout()
end

-- The angle the ends lean at now, across over down.
function P.Angle()
    local PR = parts()
    return PR and plain(call(PR.Angle)) or 0
end

-- Lays the live display out with Daylight UI's settings, while the player has it on.
function P.Relayout()
    local PR = parts()
    local cfg = P.Settings()
    if PR and cfg and cfg.enabled and PR.frame then call(PR.Layout, cfg) end
end

end

-- Asks Daylight UI's fade engine to draw frame to its own buffer while on, so the frame fades
-- as one picture and no piece shows through another (internal DUI.Fade.Whole, a reason per
-- asker). The buffer changes out of combat only; a change asked in a fight lands after it.
function Daylight.FadeWhole(frame, why, on)
    local F = type(DUI.Fade) == "table" and DUI.Fade or nil
    if type(frame) ~= "table" or not fn(F, "Whole") then return false end
    call(F.Whole, frame, why, on == true)
    return true
end

-- == Settings, unlock, movers ==

-- A Daylight UI setting (public read), or nil.
function Daylight.Setting(scope, path)
    return call(fn(API, "GetSetting"), scope, path)
end

-- The SharedMedia names Daylight UI's own font and bar picks hold, General's and each area's (internal Media.SLOTS, Media.lua
-- 87-109), as { kind, name }. An area whose module is not up yet gives none.
function Daylight.SharedPicks()
    local out = {}
    local function add(kind, pick)
        if type(pick) == "string" and pick:sub(1, 4) == "lsm:" then out[#out + 1] = { kind, pick:sub(5) } end
    end
    add("font", Daylight.Font.PlayerFont() or Daylight.Setting("general", "font"))
    add("statusbar", Daylight.Setting("general", "barTexture"))
    add("statusbar", Daylight.Setting("general", "barBack"))
    for _, slot in pairs(type(DUI.Media) == "table" and DUI.Media.SLOTS or {}) do
        add(slot.kind == "font" and "font" or "statusbar", Daylight.Setting(slot.scope, slot.key))
    end
    return out
end

-- Daylight UI builds an options row from its whole options registry on each read, and one
-- Settings redraw reads each of its rows several times. Inside Daylight.KeepRows a row is read
-- once and kept until the outermost KeepRows returns, a setting changes (SettingChanged) or
-- PenUltimate UI writes one. Outside it every read asks Daylight UI. Readers treat a row as read-only.

local rows = { depth = 0, at = nil, info = {}, default = {}, changes = 0 }

local function forgetRows() rows.info, rows.default = {}, {} end

if fn(ns.me, "On") then
    ns.me.On("SettingChanged", function()
        rows.changes = rows.changes + 1
        forgetRows()
    end)
end

-- How many settings changed this session, so a copy made from Daylight UI's settings knows when it is old.
function Daylight.Changes() return rows.changes end

-- Whether rows are kept now. A pass runs within one frame, so one still open in a later frame
-- ended in an error: it is closed then.
local function keeping()
    if rows.depth > 0 and rows.at ~= GetTime() then
        rows.depth = 0
        forgetRows()
    end
    return rows.depth > 0
end

local function ran(...)
    rows.depth = math.max(0, rows.depth - 1)
    if rows.depth == 0 then forgetRows() end
    return ...
end

-- Runs f(...) with options rows kept (above) and returns its results. f may nest.
function Daylight.KeepRows(f, ...)
    if not keeping() then
        forgetRows()
        rows.at = GetTime()
    end
    rows.depth = rows.depth + 1
    return ran(f(...))
end

local function rowKey(scope, path) return tostring(scope) .. "\1" .. tostring(path) end

-- The scopes with rows in a pick list (asRow).
rows.long = { ActionBars = true }

-- The unit frames whose rows rest in Daylight UI while its own frame is off. PenUltimate UI's frame in its place draws from them.
rows.frames = { target = true, focus = true, party = true, raid = true }

-- The unit of path when it is one of rows.frames' settings, else nil.
function rows.frameOf(scope, path)
    local unit = scope == "UnitFrames" and type(path) == "string" and path:match("^(%a+)%d*%.")
    return unit and rows.frames[unit] and not path:find("%.enabled$") and unit or nil
end

-- Runs f(...) with item's own rest test told that frame unit is on.
function rows.awake(item, unit, f, ...)
    local rests, key = item.disabled, unit .. ".enabled"
    if type(rests) ~= "function" then return call(f, ...) end
    item.disabled = function(get)
        return rests(function(k)
            if k == key then return true end
            return get(k)
        end)
    end
    local a, b = call(f, ...)
    item.disabled = rests
    return a, b
end

-- Runs f(scope, path, ...), one of Daylight UI's calls for a setting's row. A row in a pick list (Widgets.lua W.PickList, the list of
-- bars on its Bars page) hides, and refuses a write, while another thing is picked in Daylight UI's own window. For the call it goes by
-- its own hidden test (internal Options.FindRow, the row's inPick and baseHidden), and that window is drawn again after a write.
-- A frame's row rests, and refuses a write, while that frame is off; for the call the frame counts as on (rows.awake).
local function asRow(f, scope, path, ...)
    local unit = rows.frameOf(scope, path)
    local O = (unit or rows.long[scope]) and moduleNs(scope) and DUI.Options
    local row = fn(O, "FindRow") and call(O.FindRow, scope, path)
    local item = type(row) == "table" and row.item
    if unit and type(item) == "table" then return rows.awake(item, unit, f, scope, path, ...) end
    if not (type(item) == "table" and item.inPick) then return call(f, scope, path, ...) end
    local hidden = item.hidden
    item.hidden = item.baseHidden
    local a, b = call(f, scope, path, ...)
    item.hidden = hidden
    if f ~= API.SettingInfo then call(fn(API, "RefreshOptions")) end
    return a, b
end

-- API.SettingInfo walks every row of the scope for the row's place in it, most of a read's cost. Nothing here reads the place, so
-- the walk finds the row alone (internal Options.Rows). A module that is off has no rows, and looking for one costs a walk of them all.
local function readInfo(scope, path)
    local O = (scope == "general" or moduleNs(scope)) and DUI.Options
    local all = fn(O, "Rows")
    local only = all and fn(O, "FindRow") and call(O.FindRow, scope, path)
    if only then O.Rows = function() return { only } end end
    local info = asRow(fn(API, "SettingInfo"), scope, path)
    if only then O.Rows = all end
    return type(info) == "table" and info or nil
end

-- A setting's options row (public API.SettingInfo, API 1.26): { type, label, value, default,
-- isDefault, min, max, step, choices, hidden, disabled, locked, heldBy, ... }, or nil.
function Daylight.SettingInfo(scope, path)
    if not keeping() then return readInfo(scope, path) end
    local r, key = rows, rowKey(scope, path)
    local info = r.info[key]
    if info == nil then
        info = readInfo(scope, path) or false
        if r == rows then r.info[key] = info end
    end
    return info or nil
end

-- Saves a setting as the player's own, from a control the player used (public me.SetSetting).
-- PenUltimate UI never calls it on its own, but for what a switch the player turned starts from (Daylight.OnOwnLook).
function Daylight.SetSetting(scope, path, value)
    local me = ns.me
    forgetRows()
    local ok = fn(me, "SetSetting") ~= nil and asRow(me.SetSetting, scope, path, value) == true
    forgetRows()
    return ok
end

do
local storing, later = 0, nil

-- Saves one of PenUltimate UI's own module settings (public me.Set, API 1.23), from a control the
-- player used. Daylight UI refuses it while the PenUltimate UI module is off. True when it took.
function Daylight.SetOwn(path, value)
    local me = ns.me
    forgetRows()
    storing = storing + 1
    local ok = fn(me, "Set") ~= nil and call(me.Set, "PenUltimateUI", path, value) == true
    storing = storing - 1
    forgetRows()
    if storing == 0 and later then
        local f = later
        later = nil
        Daylight.Run(f)
    end
    return ok
end

-- Runs f now, or once after the setting PenUltimate UI is saving: a switch that holds several of Daylight UI's settings
-- tells of each one.
function Daylight.AfterOwn(f)
    if storing == 0 then return f() end
    later = f
end
end

-- Keeps Daylight UI's own switch in step with a PenUltimate UI piece's own switch, called from the
-- control the player used (never from login replaying a saved setting): no page shows a row for
-- Daylight UI's own switch, and a piece it ships off (Focus target, Healer Mana) could otherwise
-- never be taken, since the stand-in only engages while Daylight UI's switch already reads on.
-- Remembers only that PenUltimate UI turned it on (its own "<what>.nativeHeld" setting), never the
-- player's own choice, so turning PenUltimate UI's switch back off restores exactly what the player had:
-- a switch the player turned on themselves, in between, is left alone. A player who turns
-- Daylight UI's own switch back on while PenUltimate UI holds the piece is unaffected: that is the
-- existing yielded path (Daylight.Take), which this never touches. A piece PenUltimate UI holds reads
-- off because PenUltimate UI stands in for it, so turning it on again changes nothing.
function Daylight.SyncNativeSwitch(what, on)
    local scope, path = switchOf(what)
    if not path or on and Daylight.Holds(what) then return end
    local heldKey = what .. ".nativeHeld"
    if on then
        if Daylight.Setting(scope, path) ~= true then
            Daylight.SetOwn(heldKey, true)
            Daylight.SetSetting(scope, path, true)
        end
    elseif ns.IsOn(heldKey) then
        Daylight.SetOwn(heldKey, false)
        Daylight.SetSetting(scope, path, false)
    end
end

-- Puts a setting back to Daylight UI's default, from the player's reset (public me.ResetSetting).
function Daylight.ResetSetting(scope, path)
    local me = ns.me
    forgetRows()
    local ok = fn(me, "ResetSetting") ~= nil and asRow(me.ResetSetting, scope, path) == true
    forgetRows()
    return ok
end

local function copied(v)
    if type(v) ~= "table" or isSecret(v) then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copied(x) end
    return t
end

local function exactly(a, b)
    if isSecret(a) or isSecret(b) then return false end
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not exactly(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

do

-- What Daylight UI keeps of a setting while a plugin's me.Override holds it (internal DB.Root's pluginHolds, by DB.ActiveName;
-- API.lua 3112-3142): { was: the player's own value }, or nil while nothing holds it.
local function heldOver(scope, path)
    local root, name = call(fn(DUI.DB, "Root")), call(fn(DUI.DB, "ActiveName"))
    local all = type(root) == "table" and root.pluginHolds
    local mine = type(all) == "table" and all[name or "?"]
    local held = type(mine) == "table" and mine[scope .. "\1" .. path]
    return type(held) == "table" and held or nil
end

-- Notes a Daylight UI setting as saved now, the player's own value under a plugin's override.
-- The function it returns saves it again exactly, none included, through its options row. Internal DUI:Set is used only for what the row takes but
-- cannot hold (a value it snaps, one saved out of its range, or none), and for a setting with no
-- row of its own, which the page writes that way too (chat text size). A row that refuses the
-- player now (locked, hidden, disabled, held) keeps what it has. True when it is back; false in
-- another profile or when refused. Nil when it cannot be noted.
function Daylight.KeepSetting(scope, path)
    local put, profile = fn(DUI, "Set"), ns.mod and ns.mod.db
    local was = Daylight.Setting(scope, path)
    if not put or isSecret(was) then return nil end
    local held = heldOver(scope, path)
    if held then was = held.was end
    was = copied(was)
    return function()
        if (ns.mod and ns.mod.db) ~= profile then return false end
        if held and heldOver(scope, path) == held then return true end
        local function back()
            local over = heldOver(scope, path)
            if over then return exactly(over.was, was) end
            return exactly(Daylight.Setting(scope, path), was)
        end
        if back() then return true end
        local me = ns.me
        local how = was == nil and "ResetSetting" or "SetSetting"
        if not fn(me, how) then return false end
        forgetRows()
        local took, why = asRow(me[how], scope, path, copied(was))
        forgetRows()
        if back() then return true end
        if took ~= true and why ~= "value" and why ~= "no row" then return false end
        local ok = call(put, DUI, scope, path, copied(was)) == true
        forgetRows()
        return ok
    end
end

end

-- Whether a setting shows Daylight UI's default, as its row's reset arrow sees it (public
-- API.IsDefault, API 1.26): true or false, or nil when no row saves it.
local function readDefault(scope, path)
    local v = call(fn(API, "IsDefault"), scope, path)
    if v == nil then return nil end
    return v == true
end

function Daylight.IsDefault(scope, path)
    if not keeping() then return readDefault(scope, path) end
    local r, key = rows, rowKey(scope, path)
    local v = r.default[key]
    if v == nil then
        v = readDefault(scope, path)
        if v == nil then v = "none" end
        if r == rows then r.default[key] = v end
    end
    if v == "none" then return nil end
    return v
end

-- Daylight UI's default of a setting, or nil (public API.GetDefault).
function Daylight.DefaultOf(scope, path) return call(fn(API, "GetDefault"), scope, path) end

-- == The rows of its pages, for a settings page of PenUltimate UI's own (WorkspaceTheirs.lua) ==
--
-- A row is { page, item, rows }, Daylight UI's own tables, read and written as its options window does, and its card's rows.
-- shown(row) on it is the caller's own reason to leave it out, label the caller's name for it, done() what follows a change it
-- saved, and as(row) settings, key -> value, that decide whether it shows and rests in place of the saved ones, or nil (WorkspaceTheirs.lua).

do

local Rows = {}
Daylight.Rows = Rows

-- Page id's cards in its order, { name, title, note, rows }, or nil without the page. name is the card's in English.
function Rows.Cards(id)
    local O = DUI.Options
    local page = call(fn(O, "GetPage"), id)
    if type(page) ~= "table" or type(page.groups) ~= "table" then return nil end
    local out = {}
    for i, group in ipairs(page.groups) do
        local rows = {}
        for k, item in ipairs(type(group.items) == "table" and group.items or {}) do
            rows[k] = { page = page, item = item, rows = rows }
        end
        out[i] = { name = group.label, tab = group.tab, title = call(O.Text, group.label), note = group.desc and call(O.Text, group.desc) or nil, rows = rows }
    end
    return out
end

-- Picks what setting key belongs to on page id, where its rows go by a thing picked (internal group.reveal).
function Rows.PickFor(id, key)
    local page = call(fn(DUI.Options, "GetPage"), id)
    for _, group in ipairs(type(page) == "table" and page.groups or {}) do
        if call(fn(group, "reveal"), key) == true then return end
    end
end

-- The setting row saves now, its scope and path: a page's rows can go by a thing picked on it (the meters' windows). Nil for
-- one kept elsewhere, as the game's chat colors.
function Rows.Setting(row)
    local page, item = row.page, row.item
    local scope, path = call(fn(DUI.Options, "Saves"), page, item)
    if not path and type(item.key) == "string" then return page.scope, item.key end
    return scope, path
end

local function choicesOf(item)
    local values, order = item.values, item.order
    if item.choices then values, order = item.choices() end
    local out = {}
    for _, key in ipairs(order or DUI.Widgets.SortedKeys(values)) do
        if values[key] ~= nil then out[#out + 1] = { key = key, text = DUI.Options.Text(values[key]) } end
    end
    return out
end

local function mine(scope, path)
    local who = call(fn(DUI.APIReport, "HeldBy"), scope, path)
    local me = DUI.Plugins and DUI.Plugins.list and DUI.Plugins.list.PenUltimateUI
    return who ~= nil and (who == "PenUltimateUI" or me ~= nil and who == me.title)
end

-- item's answer named key ("hidden" or "disabled"), read with the settings in as (key -> value) in place of the saved ones.
local function answerAs(page, item, key, as)
    local read = DUI.Options.Getter(page)
    return fn(item, key) ~= nil and call(item[key], function(k)
        if as[k] ~= nil then return as[k] end
        return read(k)
    end) == true
end

-- Whether row has no place among PenUltimate UI's settings, which saves at path of scope and rests now when it is at rest.
local function noPlace(row, scope, path, rests)
    return row.shown and not row.shown(row) or Daylight.RowGone(row.item) or path and mine(scope, path) or rests and Daylight.RowHeld(row.page, row.item)
end

-- Whether row only picks which of its card's rows show, and none of them has a place for any pick.
local function picksNone(row)
    if row.item.type ~= "dropdown" or Rows.Setting(row) then return false end
    local any = false
    for _, other in ipairs(row.rows or {}) do
        local scope, path = Rows.Setting(other)
        if path then
            any = true
            if not noPlace(other, scope, path, DUI.Options.IsDisabled(other.page, other.item)) then return false end
        end
    end
    return any
end

local function readRow(row)
    local O, page, item = DUI.Options, row.page, row.item
    local whose = Daylight.RowFor(item)
    local info = { type = item.type, label = row.label or whose and O.Label(item) .. " (" .. whose .. ")" or O.Label(item), desc = O.Desc(page, item), hidden = O.IsHidden(page, item), disabled = O.IsDisabled(page, item) }

    local as = row.as and row.as(row)
    if as then info.hidden, info.disabled = answerAs(page, item, "hidden", as), answerAs(page, item, "disabled", as) end

    -- One that does nothing while PenUltimate UI draws its part, or rests for that alone, has no place among PenUltimate UI's settings, nor
    -- has one PenUltimate UI holds (public me.Override): a change would take it back and leave PenUltimate UI's part without it.

    local scope, path = Rows.Setting(row)
    if noPlace(row, scope, path, info.disabled) or picksNone(row) then
        info.hidden = true
    end

    -- A sample of a setting (lockWith its key) goes with that setting's row.

    for _, other in ipairs(not item.key and item.lockWith and row.rows or {}) do
        if other.item.key == item.lockWith and Rows.Read(other).hidden then info.hidden = true end
    end
    if not O.VALUE[item.type] then
        info.text = item.type == "button" and O.Text(type(item.text) == "function" and item.text() or item.text or item.label) or nil
        return info
    end
    info.value, info.isDefault = O.Get(page, item), O.IsDefault(page, item)
    info.min, info.max, info.step, info.unit, info.alpha = item.min, item.max, item.step, item.unit, item.alpha
    info.onRelease = item.onRelease
    if item.type == "dropdown" then
        info.choices, info.shows = choicesOf(item), item.preview
    end
    return info
end

-- What a row shows now, as Daylight.SettingInfo gives it, with desc, a button's text, and shows ("font" or "bar", how its
-- choices are drawn). Nil when it cannot be read. Kept inside KeepRows as SettingInfo's rows are.
function Rows.Read(row)
    if not keeping() then return call(readRow, row) end
    local info = rows.info[row]
    if info == nil then
        info = call(readRow, row) or false
        rows.info[row] = info
    end
    return info or nil
end

-- Whether the player may change row now.
local function free(row)
    local info = Rows.Read(row)
    return info ~= nil and not info.hidden and not info.disabled
end

-- What has to stand before a change to a page's rows can save, by page id. The welcome on landing has no size to save until
-- Daylight UI has made it, which is at the first landing of a session.
local FIRST = {
    ["QoL.flight"] = function()
        local F = (moduleNs("QoL") or {}).Flight
        if call(fn(DUI.Movers, "Scalable"), fn(F, "WelcomeSample") and F.WELCOME_MOVER) == false then
            call(F.WelcomeSample, true)
            call(F.WelcomeSample, false)
        end
    end,
}

local function through(f, ...)
    forgetRows()
    local ok = call(DUI.WithSource, "plugin:PenUltimateUI", f, ...)
    forgetRows()
    return ok
end

local function after(row, took)
    if took and row.done then row.done() end
    return took
end

-- Saves v for row exactly as it is: true when it took.
local function put(row, v)
    if v == nil or not free(row) then return false end
    if FIRST[row.page.id] then FIRST[row.page.id]() end
    return after(row, through(DUI.Options.Set, row.page, row.item, v) == true)
end

-- Saves v as the player's own, from a control the player used: true when it took.
function Rows.Set(row, v)
    if row.item.type == "slider" then v = call(DUI.Widgets.SnapValue, row.item, v) end
    return put(row, v)
end

function Rows.Reset(row)
    if not free(row) then return false end
    through(DUI.Options.ResetItem, row.page, row.item)
    return after(row, true)
end

-- Notes what row holds now. The function it returns saves it again and says whether it is back (Daylight.KeepSetting).
function Rows.Keep(row)
    local scope, path = Rows.Setting(row)
    if path and Daylight.Setting(scope, path) ~= nil then
        local undo = Daylight.KeepSetting(scope, path)
        return undo and function() return after(row, undo()) end
    end
    local info = Rows.Read(row)
    local was = info and copied(info.value)
    if was == nil then return nil end
    return function() return put(row, copied(was)) end
end

-- The sample Daylight UI draws over page id's settings, made under parent: its frame, and lay(), which draws it as it is set
-- now and gives its width and height in the frame's units: with width, in a box that wide and up to most high. Nil for a page
-- with none.
function Rows.Sample(id, parent, width, most)
    local page = call(fn(DUI.Options, "GetPage"), id)
    local s = call(fn(page, "sample"), parent)
    if type(s) ~= "table" or not (s.frame and fn(s, "Refresh")) then return nil end
    return s.frame, function()
        if width then s.frame:SetWidth(width) end
        local h = call(s.Refresh, width, most)
        return s.frame:GetWidth(), width and h or s.frame:GetHeight()
    end
end

-- Runs a button's action.
function Rows.Press(row)
    if free(row) then through(row.item.func) end
end

-- A row Daylight UI draws itself (a list, an editor): built once in frame, which is as wide as it will be.
function Rows.Build(row, frame) call(row.item.build, frame) end

-- Draws it as it is now and gives its height, in frame's units.
function Rows.Fit(row, frame)
    if row.item.update then call(row.item.update, frame) end
    local h = row.item.height and call(row.item.height, frame)
    return type(h) == "number" and h or DUI.Widgets.ROW_HEIGHT
end

end

function Daylight.Unlocked() return call(fn(API, "IsUnlocked")) == true end

-- Runs fn(profileData) on every profile Daylight UI builds: an import, a copy, a ready-made one
-- (internal DB.RegisterUpgrade; Profiles.Build runs the list before it fills the defaults). True
-- when RegisterUpgrade ran to its end; false when it is missing or raised (reported once).
function Daylight.OnProfileBuilt(f)
    local DB = type(DUI.DB) == "table" and DUI.DB or nil
    if type(f) ~= "function" or not fn(DB, "RegisterUpgrade") or not fn(DUI, "SafeReturn") then return false end
    return (DUI.SafeReturn(DB.RegisterUpgrade, f)) == true
end

-- Offers profile data as a ready-made one called name, in Daylight UI's setup guide and on its Profiles page (public
-- API.RegisterPack). It becomes a saved profile only when the player picks it, and is theirs from then on. shapes: { screen,
-- positions, chat }, the places by the screen's shape and the chat's size there. Daylight UI fits the nearest one.
function Daylight.OfferProfile(name, data, shapes)
    local ratio, best, off = UIParent:GetWidth() / UIParent:GetHeight(), nil, math.huge
    for _, s in ipairs(shapes) do
        local d = math.abs(s.screen[1] / s.screen[2] - ratio)
        if d < off then best, off = s, d end
    end
    data.screen, data.positions = best.screen, best.positions
    data.modules.PenUltimateUI.setup = "pack"                 -- its first login goes on into PenUltimate UI's own setup (Setup/Answers.lua)
    Daylight.pack, Daylight.packPlaces = name, best
    for k, v in pairs(best.chat or {}) do data.modules.Chat[k] = v end
    return call(fn(API, "RegisterPack"), addon, { label = name, author = "PinnoWasHere",
        desc = "The comic look, with Daylight UI set up and every frame placed to match.",
        profiles = { { name = name, data = data, sub = "The comic look, set up and placed." } } }) ~= nil
end

-- A setting held for a while is not the player's change, so it does not mark a new character as set up, which would keep the
-- setup guide from opening (internal DB.Keep, which DUI.Set calls for every change, and APIReport.Source).
function Daylight.HoldsKeepNothing()
    quietly(ns.me.Wrap, DUI.DB, "Keep", function(original)
        if call(fn(DUI.APIReport, "Source")) ~= "hold" then return original() end
    end)
end

-- On an account with no profile yet, the setup guide opens with PenUltimate UI's card picked, so its one button starts the look
-- (internal InstallerSteps.builders.welcome, and the page's defs, picked, Pick and Reset). The other cards are a click away.
function Daylight.LeadGuide()
    local key, steps = "pack:" .. addon, DUI.InstallerSteps
    quietly(ns.me.Wrap, type(steps) == "table" and steps.builders, "welcome", function(original, ...)
        local page = original(...)
        local reset = fn(page, "Reset")
        local function lead()
            local defs = page.defs
            if page.picked == nil and type(defs) == "table" and defs[key] and not defs.keep then call(fn(page, "Pick"), key, false) end
        end
        if reset then
            page.Reset = function() reset() lead() end
            lead()
        end
        return page
    end)
end

-- The ready-made profile's name, or nil in a build without it.
function Daylight.PackName() return Daylight.pack end

-- Where the ready-made profile puts a mover, x and y from the screen's middle (nil: nowhere), and its screen's width and height.
function Daylight.PackSpot(key)
    local at = Daylight.packPlaces
    local p = at and at.positions[key] or {}
    return p[1], p[2], at and at.screen[1], at and at.screen[2]
end

-- Whether there is a ready-made profile this character is not on yet (internal Profiles.PackOf, DB.Active().fromPack).
function Daylight.PackWaits()
    local active = call(fn(DUI.DB, "Active"))
    if not Daylight.pack or call(fn(DUI.Profiles, "PackOf"), Daylight.pack) == nil or type(active) ~= "table" then return false end
    return not (type(active.fromPack) == "table" and active.fromPack.id == addon)
end

-- Moves this character onto profile name. Daylight UI asks before the reload (internal Profiles.CurrentSlot, Choose). True when it took.
function Daylight.UseProfile(name)
    local P, root = DUI.Profiles, call(fn(DUI.DB, "Root"))
    if not (root and type(root.profileData[name]) == "table" and fn(P, "Choose") and fn(P, "CurrentSlot")) then return false end
    return Daylight.Run(function() P.Choose(P.CurrentSlot(), name) end) == true
end

-- Adds PenUltimate UI's ready-made profile as a new one, never over one the player has, runs fill(PenUltimate UI's settings in it, the name of the
-- profile in use) and moves this character onto it (internal Profiles.AddPreset). True when it took; the one in use stays as it is.
function Daylight.UsePack(fill)
    local P, DB = DUI.Profiles, DUI.DB
    local root, from = call(fn(DB, "Root")), call(fn(DB, "ActiveName"))
    if not (root and from and Daylight.PackWaits() and fn(P, "AddPreset")) then return false end
    local name, n = Daylight.pack, 2
    while root.profileData[name] do name, n = Daylight.pack .. " " .. n, n + 1 end
    local made = call(P.AddPreset, Daylight.pack, name)
    local p = made and root.profileData[made]
    if type(p) ~= "table" then return false end
    if type(p.modules.PenUltimateUI) ~= "table" then p.modules.PenUltimateUI = {} end
    fill(p.modules.PenUltimateUI, from)
    return Daylight.UseProfile(made)
end

-- The addons that draw what PenUltimate UI's setup modules would, by the module: { frames = "ElvUI", ... } (internal InstallerPages.Clashes, whose
-- entries name one of Daylight UI's modules and, for a part of one, the settings that turn that part on).
function Daylight.Clashes()
    local WHOLE = { ActionBars = "bars", Nameplates = "plates", Buffs = "buffs", Chat = "chat", Skins = "windows", UnitFrames = "frames" }
    local PART = { ["party and raid frames"] = "group", minimap = "map" }
    local out = {}
    for _, c in ipairs(call(fn(DUI.InstallerPages, "Clashes")) or {}) do
        local id = c.settings and PART[c.what] or not c.settings and WHOLE[c.module]
        if c.core then
            for _, e in ipairs({ "frames", "group", "plates", "bars", "buffs", "chat", "map", "windows" }) do out[e] = out[e] or c.label end
        elseif id then
            out[id] = out[id] or c.label
            if id == "frames" then out.group = out.group or c.label end
        end
    end
    local text = Daylight.CombatText
    out.text = text.Essentials() and "Glowey's Essentials" or text.Others()[1]
    return out
end

-- Whether Daylight UI's setup guide, or a plugin's, is open (internal InstallerUI.IsShown).
function Daylight.GuideOpen() return call(fn(DUI.InstallerUI, "IsShown")) == true end

-- Test mode's samples, and the checkboxes of its box, only for the parts shows(id) is true of (internal DUI.TestPartShown and TestBox.Layout,
-- which reads TestBox.parts, both wrapped with public me.Wrap). False when Daylight UI has not what it takes.
function Daylight.FilterTests(shows)
    local box = DUI.TestBox
    if not (fn(DUI, "TestPartShown") and fn(DUI, "SetTestMode") and fn(box, "Layout") and type(box.parts) == "table" and fn(ns.me, "Wrap")) then
        return false
    end
    local part = quietly(ns.me.Wrap, DUI, "TestPartShown", function(original, id) return original(id) and shows(id) end)
    local laid = part and quietly(ns.me.Wrap, box, "Layout", function(original)
        local some = {}
        for _, p in ipairs(box.parts) do if shows(p.key) then some[#some + 1] = p end end
        Daylight.StandIn({ { box, "parts", some } }, original)
    end)
    return laid ~= nil and laid ~= false
end

-- Whether test mode runs, and whether with a raid of forty (internal DUI.testMode, DUI.testRaid).
function Daylight.Testing() return DUI.testMode == true, DUI.testRaid == true end

-- Test mode on or off, with a raid of forty or not (internal DUI.SetTestMode, as /dui test). True when it is as asked.
function Daylight.SetTesting(on, raid)
    if on then DUI.testRaid = raid == true end
    return call(fn(DUI, "SetTestMode"), on) == true
end

-- Whether PenUltimate UI's part key shows a sample: its handles show in unlock mode, or test mode has it ticked.
function Daylight.Previewing(key)
    return ns.Layout.Unlocked() or Daylight.Testing() and Daylight.TestPartShown("plugin." .. addon .. "." .. key)
end

-- Register a /dui test checkbox and return a reader for that part (API.md:664).
-- IsPreviewing also answers true for unlocked movers, even with the box unticked.
function Daylight.RegisterTestPart(key, label, available)
    if not fn(DUI, "TestPartShown") or not call(fn(ns.me, "RegisterTestPart"), key, label, available) then return nil end
    local id = "plugin." .. addon .. "." .. key
    return function() return Daylight.TestPartShown(id) end
end

-- Whether /dui test's checkbox id is ticked: one of Daylight UI's own, or a plugin's by its full key (internal
-- DUI.TestPartShown). It makes its saved list on first use, so it is asked only while a test runs.
function Daylight.TestPartShown(id)
    local shown = call(fn(DUI, "TestPartShown"), id)
    return not isSecret(shown) and shown == true
end

-- == General font hold (public me.Override, API 1.23) ==

-- PenUltimate UI's General font held on Daylight UI's General font (general.font) while PenUltimate UI is
-- on. Daylight UI keeps the player's value in its own record and puts it back on release, at
-- logout and after a crash; the player changing it in Daylight UI ends the hold, and theirs
-- stands until PenUltimate UI's General font changes or PenUltimate UI is next switched on.
Daylight.Font = {}
local font = { h = nil, value = nil, was = nil, yielded = nil, busy = false, handle = nil }

local function onFont(scope, path, _, source)
    if font.busy or scope ~= "general" or path ~= "font" or not font.h or source == "hold" then return end
    font.yielded, font.h, font.value, font.was = font.value, nil, nil, nil
    if ns.Workspace and ns.Workspace.GeneralChanged then ns.Workspace.GeneralChanged() end
end

local function letGo()
    if font.h then
        font.busy = true
        Daylight.Release(font.h)
        font.busy = false
    end
    font.h, font.value, font.was = nil, nil, nil
end

-- Holds want (a Daylight UI font value) on general.font, or lets go with nil. True while held.
function Daylight.Font.Hold(want)
    if want ~= nil and font.h and font.value == want then return true end
    letGo()
    if want == nil then
        font.yielded = nil
        return false
    end
    if font.yielded == want then return false end
    font.yielded = nil
    local me = ns.me
    if not fn(me, "Override") then return false end
    font.was = Daylight.Setting("general", "font")
    font.busy = true
    local h = call(me.Override, "general", "font", want)
    font.busy = false
    if not h then
        font.was = nil
        return false
    end
    font.h, font.value = h, want
    if not font.handle and fn(me, "On") then font.handle = me.On("SettingChanged", onFont) end
    return true
end

-- The player's own General font while PenUltimate UI holds it, else nil (Daylight UI's is theirs).
function Daylight.Font.PlayerFont() return font.h and font.was or nil end

-- What is held now, or nil; and the value the player's change ended, or nil.
function Daylight.Font.Held() return font.h and font.value or nil, font.yielded end

-- == Action bar look hold (public me.Override, batch form) ==

-- PenUltimate UI's action button look held on Daylight UI's all-bars look (ActionBars `look.*`, the
-- shared look every bar and the Cooldown Manager read) while the module's switch is on. One
-- handle holds every row. Daylight UI keeps the player's values in its own record and puts them
-- back on release, at logout and after a crash. A player's change to any held row ends the whole
-- hold. Per-bar `barLooks` are never touched (read in DaylightUI_ActionBars/Skin.lua LookFor).
Daylight.ActionBars = {}
local bars = { h = nil, paths = nil, busy = false, handle = nil, onYield = nil }

local function sameValue(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(b) do if not sameValue(a[k], v) then return false end end
    for k in pairs(a) do if b[k] == nil then return false end end
    return true
end

local function onBars(scope, path, _, source)
    if bars.busy or scope ~= "ActionBars" or not bars.h or source == "hold" then return end
    if not (bars.paths and bars.paths[path]) then return end
    local cb = bars.onYield
    Daylight.ActionBars.Release()
    if cb then cb() end
end

-- Whether Daylight UI offers the hold call at all.
function Daylight.ActionBars.Available() return fn(ns.me, "Override") ~= nil end

-- Called once when the player's own change ends the hold.
function Daylight.ActionBars.OnYield(cb) bars.onYield = cb end

-- Gives the player's values back. Safe to call with nothing held.
function Daylight.ActionBars.Release()
    if bars.h then
        bars.busy = true
        Daylight.Release(bars.h)
        bars.busy = false
    end
    bars.h, bars.paths = nil, nil
end

-- Holds values ({ ["look.border"] = 2, ... }) on ActionBars. True while held; false when the
-- call is missing or Daylight UI refuses (another plugin holds a row, or no write took).
function Daylight.ActionBars.Hold(values)
    Daylight.ActionBars.Release()
    local me = ns.me
    if type(values) ~= "table" or not fn(me, "Override") then return false end
    bars.busy = true
    local h = call(me.Override, "ActionBars", values)
    bars.busy = false
    if not h then return false end
    bars.h, bars.paths = h, {}
    for path in pairs(values) do bars.paths[path] = true end

    -- A row another plugin holds is skipped by the batch, so every row must read back as asked.
    for path, want in pairs(values) do
        if not sameValue(Daylight.Setting("ActionBars", path), want) then
            Daylight.ActionBars.Release()
            return false
        end
    end
    if not bars.handle and fn(me, "On") then bars.handle = me.On("SettingChanged", onBars) end
    return true
end

function Daylight.ActionBars.Held() return bars.h ~= nil end

-- Whether PenUltimate UI draws look field its own way on the bars Daylight UI's look rows are for now, "all" or one bar (internal: the page's
-- "Settings for" row). SetKeys' values are over every bar's own look, and Hold's under it.
function Daylight.ActionBars.Rules(field)
    if Daylight.ActionBars.Keyed(field) then return true end
    if not (bars.paths and bars.paths["look." .. field]) then return false end
    local page = call(fn(DUI.Options, "GetPage"), "ActionBars.bars")
    for _, group in ipairs(type(page) == "table" and page.groups or {}) do
        for _, item in ipairs(group.items) do
            if item.label == "Settings for" and fn(item, "get") then return call(item.get) == "all" end
        end
    end
    return true
end

-- Gives the held look back and holds build()'s values (read with nothing held) inside one
-- Daylight UI batch (internal DUI.Batch), so the bars redraw once for both. Without Batch the
-- two run in turn. True while held.
function Daylight.ActionBars.Rehold(build)
    local held = false
    local function run()
        Daylight.ActionBars.Release()
        held = Daylight.ActionBars.Hold(build())
    end
    local batch = fn(DUI, "Batch")
    if batch then call(batch, run) else run() end
    return held
end

-- == Action bar panels (internal: ActionBars `ns.Bars.backs`, `Bars.PaintBack`) ==

-- Daylight UI draws one background panel per bar, or one around bars that touch, as a plain
-- frame in Bars.backs[key]. It parents each to its bar's holder and repaints it through
-- Bars.PaintBack on every show, hide, layout, move and setting change. PenUltimate UI reads the
-- frames and hooks PaintBack after Daylight UI with public me.Hook.
local panels = { hook = nil }

local function barsNs()
    local m = moduleNs("ActionBars")
    local B = m and m.Bars
    if type(B) == "table" and type(B.backs) == "table" and type(B.PaintBack) == "function" then return B end
    return nil
end

-- Whether the panels and the hook to follow them are both there.
function Daylight.ActionBars.PanelsAvailable()
    return barsNs() ~= nil and fn(ns.me, "Hook") ~= nil
end

-- Daylight UI's panel frames by bar key, or nil when the route is missing.
function Daylight.ActionBars.Panels()
    local B = barsNs()
    return B and B.backs or nil
end

-- Whether any bar has Daylight UI's panel behind it (internal Skin.LookFor).
function Daylight.ActionBars.Backed()
    local B, m = barsNs(), DUI:GetModule("ActionBars")
    local look = B and fn(m.ns.Skin, "LookFor")
    for _, def in ipairs(look and B.DEFS or {}) do
        local L = call(look, def.key)
        if type(L) == "table" and L.back == true then return true end
    end
    return false
end

-- Calls cb(panel) after each Daylight UI paint of a panel; nil stops it. True while hooked.
function Daylight.ActionBars.OnPanel(cb)
    local me = ns.me
    if cb == nil then
        if panels.hook and fn(me, "Unhook") then call(me.Unhook, panels.hook) end
        panels.hook = nil
        return false
    end
    if panels.hook then return true end
    local B = barsNs()
    if not (B and fn(me, "Hook")) then return false end
    panels.hook = call(me.Hook, B, "PaintBack", function(def)
        local f = type(def) == "table" and not def.sample and B.backs[def.key]
        if f then cb(f) end
    end)
    return panels.hook ~= nil
end

-- Each bar's own scale by its key, without General's (internal ActionBars Bars.DEFS, MoverKey; Movers.PieceScale).
function Daylight.ActionBars.Scales()
    local out, B = {}, barsNs()
    for _, def in ipairs(B and fn(B, "MoverKey") and B.DEFS or {}) do
        out[def.key] = Daylight.Mover.PieceScale(B.MoverKey(def))
    end
    return out
end

-- Dresses the buttons of bar key again (internal ActionBars Bars.buttons, Skin.Apply), out of combat.
function Daylight.ActionBars.Restyle(key)
    local m, B = moduleNs("ActionBars"), barsNs()
    local apply = m and fn(m.Skin, "Apply")
    for _, btn in ipairs(apply and type(B.buttons) == "table" and B.buttons[key] or {}) do call(apply, btn) end
end

-- == The bars' own shapes (internal: ActionBars Skin.LookFor, Shape, PaintShape, StyleSwipe, UpdateKey, UpdateEmpty, GetParts,
-- CropOf, Bars.PaintBacks, Ping.Setup, Buttons.State; core Palette.Paint, Motion.Tween) ==
--
-- A look for the bars alone: the Cooldown Manager and the controller's buttons keep the shared one. Each bar's look reads as Daylight
-- UI's with a few values over it, and a button is dressed (ActionKeys.lua) right after Daylight UI shapes it. Daylight UI shapes every
-- button again at each General setting. One whose shape would come out the same keeps it and only gets its colors, texts and crop.
--
-- The totem bar (internal: ActionBars Skin.EMPTY_ALPHA, Totems.SkinArrows, chevrons[which].tab, TotemSets.Skin, a totem button's
-- listHint; core Style.GetShell) wears the same look. The game's dark frame over its two end buttons goes, which Daylight UI leaves
-- drawn, and so does the shade at the small icons' edges. An empty choice is a whole button, and the tab over a list is a plate in
-- the buttons' lines.

do
local PLAIN = { cdm = true, pad = true, padRound = true, padWheel = true }
local TOTEM = "totem"
local keys = { over = nil, K = nil, hooked = false, looks = nil, totem = nil, tabs = setmetatable({}, { __mode = "k" }) }

local function skinNs()
    local m = moduleNs("ActionBars")
    local S, B = m and m.Skin, m and m.Bars
    for _, name in ipairs({ "LookFor", "Shape", "PaintShape", "StyleSwipe", "UpdateKey", "UpdateEmpty", "GetParts", "CropOf", "Apply" }) do
        if not fn(S, name) then return nil end
    end
    if type(B) ~= "table" or type(B.buttons) ~= "table" or type(DUI.Palette) ~= "table" then return nil end
    return S, B, m
end

-- Whether the bars can take a look of their own.
function Daylight.ActionBars.KeysAvailable()
    return skinNs() ~= nil and fn(ns.me, "Hook") ~= nil and fn(ns.me, "Wrap") ~= nil
end

-- L with the values over over it, live: L is Daylight UI's own table and may change in place.
local function laid(L, over, K)
    local c = {}
    for k, v in pairs(over) do c[k] = v end
    c.puuiKeys = K
    return setmetatable(c, { __index = L })
end

-- Where look L puts a button's count: { point, x, y }. S: Daylight UI's skin.
function Daylight.ActionBars.CountAt(S, L)
    local at = S.COUNT_POS[L.countPos] or S.COUNT_POS.bottomright
    return { at[1], at[2] + L.countX, at[3] + L.countY }
end

-- The game's frame over a totem bar's end button (MultiCastActionBarFrame.xml, $parentHighlight), or nil.
local ENDS = { "MultiCastSummonSpellButton", "MultiCastRecallSpellButton" }
local function rimOf(btn)
    for _, name in ipairs(ENDS) do
        if btn == _G[name] then
            local rim = _G[name .. "Highlight"]
            return type(rim) == "table" and rim or nil
        end
    end
end

-- Daylight UI's tab over a list of totems in look K, or as Daylight UI draws it with none.
local function dressTab(tab, K)
    if type(tab) ~= "table" or not (K or keys.tabs[tab]) or not fn(DUI.Style, "GetShell") then return end
    local shell = call(DUI.Style.GetShell, tab)
    if type(shell) ~= "table" then return end
    keys.tabs[tab] = true
    shell:SetAlpha(K and 0 or 1)
    ns.ActionKeys.Plate(tab, K)
end

local function dressTabs(m)
    local list = type(m.Totems) == "table" and m.Totems.chevrons
    for _, chev in pairs(type(list) == "table" and list or {}) do dressTab(chev.tab, keys.K) end
end

-- Calls each(btn) for every button of the game's totem bar and its list. Daylight UI keeps them in no list of its own.
local function totemButtons(each)
    for _, name in ipairs(ENDS) do each(_G[name]) end
    for i = 1, 12 do each(_G["MultiCastActionButton" .. i]) end
    local i = 1
    while _G["MultiCastFlyoutButton" .. i] do
        each(_G["MultiCastFlyoutButton" .. i])
        i = i + 1
    end
end

-- What ActionKeys.Dress is told of button btn, whose pieces are st.
local function toldKey(S, st, btn, icon, overlays, cds, L)
    return { st = st, icon = icon, overlays = overlays, cds = cds, count = btn.Count, countAt = Daylight.ActionBars.CountAt(S, L),
        shade = L.puuiTotem and st.shade or nil, shadow = L.shadow ~= false,
        crop = function(aspect) return S.CropOf(L, aspect) end }
end

local function hookKeys()
    if keys.hooked then return end
    local S, _, m = skinNs()
    local me, Keys = ns.me, ns.ActionKeys
    keys.hooked = true
    quietly(me.Wrap, S, "LookFor", function(original, key)
        local L = original(key)
        if key == "cdm" then return Daylight.Cooldowns.Look(L) end
        if not keys.over or key == nil or PLAIN[key] or type(L) ~= "table" then return L end
        local looks = key == TOTEM and keys.totem or keys.looks
        if not looks[L] then
            looks[L] = laid(L, keys.over, keys.K)
            looks[L].puuiTotem = key == TOTEM
        end
        return looks[L]
    end)
    local stood
    quietly(me.Wrap, S, "Shape", function(original, st, btn, s, icon, overlays, cds, L)
        stood = nil
        local K = L.puuiKeys
        if K and st.shape and L.glowPart == "off" and S.GetParts(btn) == st then
            local o = toldKey(S, st, btn, icon, overlays, cds, L)
            if Keys.Stands(btn, o, K) then
                stood = o
                S.PaintShape(st, nil, nil)
                return true
            end
        end
        return original(st, btn, s, icon, overlays, cds, L)
    end)
    quietly(me.Hook, S, "Shape", function(st, btn, _, icon, overlays, cds, L)
        if S.GetParts(btn) ~= st then return end
        local o = stood
        stood = nil
        if o then
            dressTab(btn.listHint, L.puuiKeys)
            return Keys.Dress(btn, o, L.puuiKeys, true)
        end
        Keys.Undress(st)
        local K, rim = L.puuiKeys, rimOf(btn)
        if rim then rim:SetAlpha(K and 0 or 1) end
        dressTab(btn.listHint, K)
        if not K then return end
        Keys.Dress(btn, toldKey(S, st, btn, icon, overlays, cds, L), K)
        local flash = fn(m.Buttons, "State") and m.Buttons.State(btn).pingFlash
        if flash then Keys.Flash(st, flash) end
    end)
    quietly(me.Hook, S, "PaintShape", function(st) Keys.Paint(st) end)
    quietly(me.Hook, S, "StyleSwipe", function(cd)
        local art = Keys.Swipe(cd)
        if art then cd:SetSwipeTexture(art) end
    end)
    quietly(me.Hook, S, "UpdateKey", function(btn)
        local st = S.GetParts(btn)
        if st then Keys.Key(st) end
    end)
    if type(m.Totems) == "table" and fn(m.Totems, "SkinArrows") then
        quietly(me.Hook, m.Totems, "SkinArrows", function() dressTabs(m) end)
    end
    quietly(me.Wrap, S, "UpdateEmpty", function(original, btn, snap)
        local st, was = S.GetParts(btn), S.EMPTY_ALPHA
        if st and st.shape and st.L.puuiTotem then S.EMPTY_ALPHA = 1 end
        call(original, btn, snap)
        S.EMPTY_ALPHA = was
        if st and type(st.egK) == "number" then Keys.Fade(st, st.egK, st.egB < 1, snap) end
    end)
end

-- Lays over ({ field = value }, Daylight UI's look fields) over each bar's look and dresses its buttons in K; nil gives them
-- back. The buttons are drawn again after combat.
function Daylight.ActionBars.SetKeys(over, K)
    if over and not Daylight.ActionBars.KeysAvailable() then return false end
    if not over and not keys.over then return true end
    if over then hookKeys() end
    keys.over, keys.K = over, K
    keys.looks, keys.totem = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
    Daylight.AfterCombat(function()
        local S, B, m = skinNs()
        if not S then return end
        for _, list in pairs(B.buttons) do
            for _, btn in ipairs(list) do if S.GetParts(btn) then call(S.Apply, btn) end end
        end
        totemButtons(function(btn) if type(btn) == "table" and S.GetParts(btn) then call(S.Apply, btn) end end)
        if fn(m.TotemSets, "Skin") then call(m.TotemSets.Skin) end
        dressTabs(m)
        if fn(B, "PaintBacks") then call(B.PaintBacks) end
    end, "bars:keys")
    return true
end

function Daylight.ActionBars.Keyed(field) return keys.over ~= nil and keys.over[field] ~= nil end

-- Colors piece t c, as Daylight UI does, so its next change of palette paints c again. how: "SetVertexColor" unless given.
function Daylight.ActionBars.Tint(t, c, how) call(DUI.Palette.Paint, t, how or "SetVertexColor", c, 1) end

-- Eases key from from to to at the speed of Daylight UI's own empty slots, calling step(v); at once with snap or motion off.
function Daylight.ActionBars.Ease(key, from, to, snap, step)
    local M = DUI.Motion
    if not (fn(M, "Tween") and type(M.FAST) == "number") then return step(to) end
    call(M.Tween, key, from, to, (snap or from == to or not Daylight.MotionOn()) and 0 or M.FAST, step)
end

-- The look a preview's button is drawn in.
Daylight.ActionBars.Laid = laid

-- == The Cooldown Manager's icons (internal: ActionBars Skin.ShapeCdm, PaintCdmShell, StyleSwipe, cdmGen; Cooldowns Place, Parts,
-- TextOf, IconOf, StyleNumbers, StyleIconText, PlaceCount, StyleKey, FollowHide, Refresh, RepaintKeys; CdmEffects GlowPaint, GlowFrame,
-- Sweep, Dip, StanceShown and its wash's __over; CdmWindow Set, Parts, Left, LENGTH; CdmRows Refresh, Owns and its pieces' frames;
-- CdmData Current, CurrentIndex, Dims; the holders of CdmAuras; core Widgets.GlowAround) ==
--
-- Daylight UI draws each icon's shape in one place, ShapeCdm: the game's own icons, its own, and those of a buff. The icon is dressed
-- (CooldownKeys.lua) right after it. A bar's square icon never goes through there and keeps the shared look.

local cdm = { over = nil, K = nil, hooked = false, inside = false, looks = nil, shells = nil, paint = nil }
Daylight.Cooldowns = {}

local CDM = {
    Skin = { "ShapeCdm", "PaintCdmShell", "StyleSwipe" },
    Cooldowns = { "Place", "Parts", "TextOf", "IconOf", "StyleNumbers", "StyleIconText", "PlaceCount", "StyleKey", "FollowHide", "Refresh", "RepaintKeys" },
    CdmEffects = { "GlowPaint", "GlowFrame", "Sweep", "Dip", "StanceShown" }, CdmWindow = { "Set", "Parts", "Left" }, CdmRows = { "Refresh" },
}

local function cdmNs()
    local S, _, m = skinNs()
    if not S or not fn(DUI.Widgets, "GlowAround") then return nil end
    for part, names in pairs(CDM) do
        for _, name in ipairs(names) do if not fn(m[part], name) then return nil end end
    end
    return m
end

-- Whether PenUltimate UI draws look field its own way on the Cooldown Manager's icons for now.
function Daylight.Cooldowns.Keyed(field) return cdm.over ~= nil and cdm.over[field] ~= nil end

function Daylight.Cooldowns.Available() return cdmNs() ~= nil and fn(ns.me, "Hook") ~= nil and fn(ns.me, "Wrap") ~= nil end

-- Look L of the Cooldown Manager as it reads now: with PenUltimate UI's values over it while an icon with a shape is drawn.
function Daylight.Cooldowns.Look(L)
    if not (cdm.inside and cdm.over) or type(L) ~= "table" then return L end
    cdm.looks[L] = cdm.looks[L] or laid(L, cdm.over)
    return cdm.looks[L]
end

-- Whose icon ShapeCdm draws on frame host with pieces st: an item, or a buff's holder, and which of its icons.
local function ownerOf(m, st, host)
    if m.Cooldowns.Parts(host) == st then return host, "item" end
    local up = host:GetParent()
    if type(up) ~= "table" then return nil end
    if up.underShape == st then return up, "under" end
    local above = up:GetParent()
    if type(above) ~= "table" then return nil end
    if type(up.shape) == "table" and up.shape == st then return above, "face" end
    local holder = above:GetParent()
    if type(holder) == "table" and type(holder.parts) == "table" and holder.parts[up] == st then return holder, "button" end
end

-- An item's count texts and the spot each has.
local function countsOf(m, item)
    local text, out = m.Cooldowns.TextOf(item), {}
    for key, name in pairs({ ChargeCount = "Current", Applications = "Applications" }) do
        local fs = type(item[key]) == "table" and item[key][name]
        if type(fs) == "table" and fs.GetFont then out[fs] = text and text.countSpot or "br" end
    end
    return out
end

-- How wide the icon of owner is (ownerOf), for one whose frame does not say: a holder's is noted on it, an item's is its piece's in the
-- layout, as CdmRows place gives it. Nil for an item the layout does not hold.
local function sizeOf(m, owner, what)
    if what ~= "item" then return owner.size end
    local Data, id = m.CdmData, owner.cooldownID
    if isSecret(id) or id == nil or not (fn(Data, "Current") and fn(Data, "CurrentIndex") and fn(Data, "Dims")) then return nil end
    local piece, set = rawget(_G, "DaylightUICdmPiece" .. Data.CurrentIndex() .. "_" .. tostring(id)), Data.Current()
    if not (piece and set.pieces[id]) then return nil end
    if owner:GetParent() ~= piece and not (fn(m.CdmRows, "Owns") and m.CdmRows.Owns(owner)) then return nil end
    local a, b = piece:GetEffectiveScale(), owner:GetEffectiveScale()
    if isSecret(a) or isSecret(b) then return nil end
    return select(2, Data.Dims(set, id)) * a / b
end

-- What CooldownKeys.Dress is told of the icon. size: its width where the frame keeps that secret, or nil.
local function told(m, st, host, icon, overlays, cds, L, size)
    local owner, what = ownerOf(m, st, host)
    if not owner then return nil end
    local text = owner.text
    if what == "item" then text = m.Cooldowns.TextOf(owner) end
    if what ~= "item" then size = owner.size end   -- a holder is sized after its icons are made
    local W, H = size, size
    if not size then W, H = host:GetSize() end
    local o = { host = host, W = W, H = H, icon = icon, overlays = overlays, cds = cds, over = {}, counts = {},
        look = { size = text and text.cdSize or L.cooldownSize, color = text and text.cdColor or L.cooldownTextColor, x = L.cooldownX,
            y = L.cooldownY, font = DUI.Style.FONT, outline = DUI.Style.Outline(), key = L.keybindSize } }
    local numbers = L.cooldownNumbers ~= false
    if text and type(text.numbers) == "boolean" then numbers = text.numbers end
    o.quiet = not numbers or owner.amountOn == true
    for i, cd in ipairs(cds) do o.over[i] = cd end
    if what == "item" then
        o.item, o.counts = owner, countsOf(m, owner)
        for fs in pairs(o.counts) do
            local f = fs:GetParent()
            if f ~= owner and f ~= owner.Cooldown then o.over[#o.over + 1] = f end
        end
        return o
    end
    if type(owner.weapon) == "table" then o.hand = owner.weapon.inv == 17 and "OH" or "MH" end
    if what == "under" then
        o.holder = owner
        return o
    end
    local parts = what == "face" and owner.face or st
    o.always, o.top = true, parts.top
    o.over[#o.over + 1] = parts.top
    if parts.count then o.counts[parts.count] = text and text.countSpot or "br" end
    return o
end

-- Whether item's time now is a buff's; nil when the game does not say.
local function buffed(item)
    if item.slotPhase == "totem" then return true end
    local viewer = fn(item, "GetViewerFrame") and item:GetViewerFrame()
    if not viewer then return false end
    if viewer == _G.BuffIconCooldownViewer then return true end
    local aura = item.wasSetFromAura
    if type(aura) == "nil" then return false end
    if DUI.IsSecret(aura) then return nil end
    return aura == true
end

-- Each item's cooldown tells of a new time and of its end.
local follows = setmetatable({}, { __mode = "k" })   -- cooldown -> its follow
local function watch(item, cd)
    if follows[cd] then return follows[cd]() end
    local Keys, was = ns.CooldownKeys, false
    local function follow()
        if not Keys.Has(item) then return end
        local now = buffed(item)
        if now ~= nil then was = now end
        local shown, seen = cd:IsShown(), item:IsVisible()
        if DUI.IsSecret(shown) or DUI.IsSecret(seen) then return end
        Keys.Follow(item, was, shown == true, not seen)
    end
    follows[cd] = follow
    for _, name in ipairs({ "SetCooldown", "SetCooldownFromDurationObject", "Clear" }) do
        if fn(cd, name) then hooksecurefunc(cd, name, follow) end
    end
    cd:HookScript("OnShow", follow)
    cd:HookScript("OnHide", follow)
    follow()
end

-- The wash of the stance you are in on item, or nil. Daylight UI marks it with the icon it covers (CdmEffects applyStance). The game can
-- keep what it says of an item's textures secret, in a fight or out of one, so none of them is asked.
local function washOf(item)
    for _, t in ipairs({ item:GetRegions() }) do
        if type(t.__over) == "table" then return t end
    end
end

local keyed = setmetatable({}, { __mode = "k" })   -- a key's text -> the frame its icon is known by

local function hookCdm()
    if cdm.hooked then return end
    hookKeys()
    cdm.hooked = true
    local m, me, Keys = cdmNs(), ns.me, ns.CooldownKeys
    local S, CD, Fx, CW = m.Skin, m.Cooldowns, m.CdmEffects, m.CdmWindow

    -- The look goes on icons that take a shape.

    quietly(me.Wrap, S, "PaintCdmShell", function(original, s)
        local was = cdm.inside
        cdm.inside = cdm.over ~= nil and s ~= nil and cdm.shells[s] == true
        original(s)
        cdm.inside = was
    end)
    quietly(me.Wrap, S, "ShapeCdm", function(original, st, host, s, icon, overlays, cds)
        if not cdm.over then
            Keys.Undress(st)
            return original(st, host, s, icon, overlays, cds)
        end

        -- A shape is drawn from the frame's width, which the game keeps secret while the frame hangs on one it hides. The width then
        -- comes from the layout. An icon the layout does not hold keeps the look it has, or Daylight UI's square one.

        local size
        if isSecret(host:GetWidth()) then
            local owner, what = ownerOf(m, st, host)
            size = owner and sizeOf(m, owner, what)
            if not size then
                if not st.shape then original(st, host, s, icon, overlays, cds) end
                return
            end
        end
        if s and not cdm.shells[s] then
            cdm.shells[s] = true
            S.PaintCdmShell(s)
        end
        cdm.inside = true
        local drew = DUI.SafeCall(original, st, size and ns.Render.StandIn(host, size) or host, s, icon, overlays, cds)
        local L = S.LookFor("cdm")
        cdm.inside = false

        -- The shape Daylight UI lends goes first, so it never shows when the icon cannot be dressed: it has no size yet, or is locked.

        if st.shape then Keys.Cover(st, cdm.K) end
        local o = drew and st.shape and told(m, st, host, icon, overlays, cds, L, size)
        if not o then return end
        Keys.Dress(st, o, cdm.K)
        if o.item and cds[1] then watch(o.item, cds[1]) end
    end)

    -- Daylight UI sets these after the shape, or on their own.

    quietly(me.Hook, S, "StyleSwipe", function(cd)
        local art = Keys.Swipe(cd)
        if art then cd:SetSwipeTexture(art) end
    end)
    quietly(me.Hook, CD, "Place", function(item) Keys.Placed(item) end)
    quietly(me.Hook, CD, "StyleNumbers", function(cd, t) Keys.Numbers(cd, t.cdSize, t.cdColor, t.numbers == true) end)
    quietly(me.Hook, CD, "PlaceCount", function(fs, icon, spot) Keys.Count(fs, icon, spot) end)
    quietly(me.Hook, CD, "StyleIconText", function(item)
        if not Keys.Has(item) then return end
        local icon = CD.IconOf(item)
        for fs, spot in pairs(countsOf(m, item)) do Keys.Count(fs, icon, spot) end
    end)
    quietly(me.Hook, CD, "StyleKey", function(fs, on)
        local frame = Keys.Has(on) and on or type(on) == "table" and on:GetParent()
        if not (frame and Keys.Has(frame)) then return end
        if not keyed[fs] then hooksecurefunc(fs, "SetText", function() Keys.KeyText(keyed[fs]) end) end
        keyed[fs] = frame
        Keys.Key(fs, frame)
    end)
    quietly(me.Hook, CD, "FollowHide", function(item) Keys.KeyFade(item, item.hideUp and item.up == true and 0 or 1) end)

    -- What happens to a spell.

    quietly(me.Hook, CD, "IconOf", function(item)
        if not Keys.Has(item) or Keys.Washed(item) or not Fx.StanceShown(item) then return end
        local wash = washOf(item)
        if wash then Keys.Wash(item, wash) end
    end)
    quietly(me.Wrap, Fx, "GlowPaint", function(original, ...)
        local c = original(...)
        cdm.paint = type(c) == "table" and (c.lo or c) or nil
        return c
    end)
    quietly(me.Hook, DUI.Widgets, "GlowAround", function(g, on)
        local item = type(g) == "table" and fn(g, "GetParent") and g:GetParent()
        if not (item and Keys.Has(item)) or Fx.GlowFrame(item) ~= g then return end
        if on then DUI.Widgets.GlowAround(g, false) else Keys.Glow(item, g, cdm.paint) end
    end)
    quietly(me.Wrap, Fx, "Sweep", function(original, item) if not Keys.Flash(item) then return original(item) end end)
    quietly(me.Wrap, Fx, "Dip", function(original, item)
        if not Keys.Has(item) then return original(item) end
        if not (fn(item, "GetViewerFrame") and InCombatLockdown()) then Keys.Dip(item) end
    end)
    quietly(me.Hook, CW, "Set", function(item)
        local p, left = CW.Parts(item), CW.Left(item)
        if p and p.icon and left then Keys.Left(item, p, left / CW.LENGTH) end
    end)
end

-- Lays over ({ field = value }, Daylight UI's look fields) over the look of the Cooldown Manager's icons and dresses them in K; nil gives
-- them back. The icons are drawn again after combat.
function Daylight.Cooldowns.SetKeys(over, K)
    if over and not Daylight.Cooldowns.Available() then return false end
    if not over and not cdm.over then return true end
    if over then hookCdm() end
    cdm.over, cdm.K, cdm.looks, cdm.shells = over, K, setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
    Daylight.AfterCombat(function()
        local m = cdmNs()
        if not m then return end

        -- A buff's icon is laid out again when Daylight UI's count of its looks moves.

        m.Skin.cdmGen = (m.Skin.cdmGen or 0) + 1
        call(m.Cooldowns.Refresh)
        call(m.CdmRows.Refresh)
        call(m.Cooldowns.RepaintKeys)
    end, "cdm:keys")
    return true
end

-- Runs step(p) as p goes from 0 to 1 in seconds; a new run of key ends the last.
function Daylight.Cooldowns.Tween(key, seconds, step) call(DUI.Motion.Tween, key, 0, 1, seconds, step) end
end

-- == A bar for the Settings Preview (internal: DUI.ActionButtonLook; ActionBars Bars.DEFS, KINDS.action Count and Base,
-- Config, MoverKey, Grid, Corner; Shape.Extent, Tall; Skin.HOTKEY's slot MEDIA.font, MACRO_Y, SWIPE_FILE; core
-- Movers.Scale, Pixel.Px, Style.Shell, DressText, ClassColor) ==
--
-- Daylight UI's first bar at the player's settings, on plain buttons. Its layout is worked out from the same
-- numbers, and each button is dressed with what Daylight UI offers for a button that is none of its bars'
-- (ActionButtonLook, which its OPie ring uses). So no button enters its skin tables, and no event of the
-- bars' reaches one.

do
local MAIN = "main"
local LOOK = { "Look", "BorderPx", "StyleShellOpts", "BorderOf", "CropOf", "Shape", "StyleCooldown", "Shorten", "Text", "Tint", "PaintBorder" }

local function sampleParts()
    local m, K = moduleNs("ActionBars"), type(DUI) == "table" and DUI.ActionButtonLook
    local B, Shape = m and m.Bars, m and m.Shape
    if not (type(B) == "table" and type(Shape) == "table" and type(K) == "table" and type(m.MEDIA) == "table") then return nil end
    for _, name in ipairs(LOOK) do if not fn(K, name) then return nil end end
    for _, name in ipairs({ "Config", "MoverKey", "Grid", "Corner" }) do if not fn(B, name) then return nil end end
    local kind = type(B.KINDS) == "table" and B.KINDS.action
    if not (fn(kind, "Count") and fn(kind, "Base") and fn(Shape, "Extent") and fn(Shape, "Tall") and type(DUI.Movers) == "table"
        and fn(DUI.Movers, "Scale") and type(DUI.Pixel) == "table" and fn(DUI.Pixel, "Px") and type(K.KEYBIND_POS) == "table"
        and type(K.COUNT_POS) == "table") then return nil end
    for _, def in ipairs(B.DEFS or {}) do
        if def.key == MAIN then return m, B, Shape, K, def, kind end
    end
    return nil
end

function Daylight.ActionBars.SampleAvailable() return sampleParts() ~= nil end

-- The first bar's look: Daylight UI's shared one, values ({ ["look.border"] = 2, ... }) over it, then the bar's own
-- changes, as Daylight UI lays them. A color that is the class's is given as class's own numbers, so nothing asks
-- the game for it. With shared, no bar's changes.
local function lookOf(m, K, values, class, own, keys, bar)
    local L, db = {}, call(m.Settings)
    for k, v in pairs(K.Look()) do L[k] = v end
    for path, v in pairs(values or {}) do L[path:match("^look%.(.+)$")] = v end
    local over = type(db) == "table" and type(db.barLooks) == "table" and db.barLooks[bar or MAIN]
    for k, v in pairs(type(over) == "table" and over or {}) do
        if L[k] ~= nil and type(v) == type(L[k]) then L[k] = v end
    end
    local r, g, b = DUI.Style.ClassColor(class)
    if r then
        if L.borderColor == "class" then L.borderColor, L.borderCustom = "custom", { r, g, b } end
        if L.edge == "class" then L.edge, L.edgeColor = "custom", { r, g, b } end
    end
    return own and Daylight.ActionBars.Laid(L, own, keys) or L
end

-- A button's own pieces over its plain parts: the shell, the inner shade and the key.
local function newPieces(K, btn, L)
    local p = { L = L }
    p.opts = { borderPx = function() return K.BorderPx(p.L) end, noBevel = true }
    p.shade = ns.Render.Solid(btn, "ARTWORK", 3)
    p.shade:SetTexture(K.SHADE_FILE)
    ns.Render.Paint(p.shade, ns.Style.GAME.black, K.SHADE)
    p.key = ns.Render.Text(btn.TextOverlayContainer)
    return p
end

local function put(fs, btn, at, x, y)
    fs:ClearAllPoints()
    fs:SetPoint(at[1], btn, at[1], at[2] + x, at[3] + y)
end

-- Dresses btn (its parts those of ActionButtonTemplate.xml; key: its key's name; cooling: on a cooldown) in look L.
local function dress(m, K, p, btn, L, aspect, key, cooling)
    local Style, S = DUI.Style, m.Skin
    p.L, p.cooling = L, cooling
    K.StyleShellOpts(p.opts, L, L.back == true and L.backBorder ~= false)
    p.back = Style.Shell(btn, p.opts)

    -- The icon inside the border, and its shade over it.

    local inset = DUI.Pixel.Px(btn, K.BorderPx(L))
    btn.icon:ClearAllPoints()
    btn.icon:SetPoint("TOPLEFT", btn, "TOPLEFT", inset, -inset)
    btn.icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -inset, inset)
    p.shade:SetAllPoints(btn.icon)
    local c = K.CropOf(L, aspect)
    btn.icon:SetTexCoord(c[1], c[2], c[3], c[4])
    btn.cooldown:SetAllPoints(btn.icon)
    K.StyleCooldown(btn.cooldown, L)

    -- The key, the count and the macro's name.

    local at = K.KEYBIND_POS[L.keybindPos] or K.KEYBIND_POS.topright
    Style.DressText(p.key, L.keybindSize, { slot = m.MEDIA.font, shadow = 1 })
    ns.Render.TextColor(p.key, L.keybindColor, 1)
    put(p.key, btn, at, L.keybindX, L.keybindY)
    p.key:SetJustifyH(at[1] == "TOPLEFT" and "LEFT" or at[1] == "BOTTOM" and "CENTER" or "RIGHT")
    p.key:SetText(L.shortKeys == true and K.Shorten(key) or key)
    p.key:SetAlpha(L.keybind == false and 0 or 1)
    K.Text(btn.Count, L.countSize)
    ns.Render.TextColor(btn.Count, L.countColor, 1)
    put(btn.Count, btn, Daylight.ActionBars.CountAt(K, L), 0, 0)
    K.Text(btn.Name, L.macroSize)
    ns.Render.TextColor(btn.Name, L.macroColor, L.macroNames ~= false and 1 or 0)
    put(btn.Name, btn, { "BOTTOM", 0, type(S) == "table" and S.MACRO_Y or 2 }, L.macroX, L.macroY)

    -- The shape and the border's color at rest, then what a cooldown does to the icon.

    K.Shape(p, btn, p.back, btn.icon, { p.shade }, { btn.cooldown }, L)
    ns.ActionKeys.Undress(p)
    if L.puuiKeys then
        ns.ActionKeys.Dress(btn, { st = p, icon = btn.icon, overlays = { p.shade }, cds = { btn.cooldown }, count = btn.Count,
            countAt = Daylight.ActionBars.CountAt(K, L), crop = function(of) return K.CropOf(L, of) end }, L.puuiKeys)
        ns.ActionKeys.Fade(p, L.keybind == false and 0 or 1, false, true)
    end
    p.rest = K.BorderOf(L)
    K.PaintBorder(p, L.borderColor == "accent" and K.LIT or p.rest or K.NORMAL)
    ns.ActionKeys.Paint(p)
    local alpha, tint = K.Tint(p)
    ns.Render.Paint(btn.icon, tint or ns.Style.GAME.white, alpha)
    btn.icon:SetDesaturation(cooling and L.cdGray and 1 or 0)
    p.shade:SetAlpha(alpha)
end

-- The bar's background behind its buttons, over the holder's own ground.
local function drawPanel(d, L)
    local f, pad, c = d.panel, L.backPad, L.backColor
    if not L.back then
        if f then f:Hide() end
        return nil
    end
    if not f then
        f = CreateFrame("Frame", nil, d.holder)
        f.opts = { noBevel = true }
        d.panel = f
    end
    f:SetPoint("TOPLEFT", d.holder, "TOPLEFT", -pad, pad)
    f:SetPoint("BOTTOMRIGHT", d.holder, "BOTTOMRIGHT", pad, -pad)
    local o, bare = f.opts, not L.backBorder
    o.bgColor, o.bgAlpha = { c[1], c[2], c[3] }, c[4] or 1
    o.noBorder, o.borderPx, o.shadowAlpha = bare, bare and 0 or nil, bare and 0 or nil
    o.glowFrom, o.glowOff = L, bare or nil
    DUI.Style.Shell(f, o)
    f:Show()
    return f
end

-- Draws the bar of buttons (each a plain check button) in holder: d = { holder, buttons, slots (each { key, cooldown
-- }), panel }. values: the look to draw over the player's (nil: Daylight UI's as it stands); class: the player's. Returns
-- the panel, or nil and false when it could not be drawn. over and keys: the bars' own look, as SetKeys takes it. grid: { icons, rows, pad ... },
-- a layout of the sample's own over the player's. d.dressed: the buttons dressed since anything changed, which keep it (each by
-- its place); d.only: the one to dress, when a preview is made over frames. Cooldowns.DrawSample takes both too.
local function dresses(d, i) return not (d.dressed and d.dressed[i]) and (d.only == nil or d.only == i) end

function Daylight.ActionBars.DrawSample(d, values, class, over, keys, grid)
    local m, B, Shape, K, def, kind = sampleParts()
    if not m then return nil, false end
    d.pieces = d.pieces or {}
    local panel
    local ok = Daylight.Privately(d.holder, class, function()
        local L, cfg = lookOf(m, K, values, class, over, keys), B.Config(def)
        if grid then cfg = setmetatable(grid, { __index = cfg }) end
        local n, base, size = kind.Count(def, cfg), kind.Base(def), cfg.size / 100
        local tall = base * Shape.Tall(cfg)
        d.holder:SetScale(DUI.Movers.Scale(B.MoverKey(def)))
        local w, h = Shape.Extent(cfg, n, base, false)
        d.holder:SetSize(math.max(w, 1), math.max(h, 1))
        panel = drawPanel(d, L)
        local corner = B.Corner(def, cfg):upper()
        local dx, dy = base + cfg.pad / size, tall + cfg.pad / size
        if corner:find("RIGHT", 1, true) then dx = -dx end
        if not corner:find("BOTTOM", 1, true) then dy = -dy end
        for i, btn in ipairs(d.buttons) do
            btn:SetShown(i <= n)
            if i <= n then
                local col, row = B.Grid(i, n, cfg)
                btn:SetScale(size)
                btn:SetSize(base, tall)
                btn:ClearAllPoints()
                btn:SetPoint(corner, d.holder, corner, col * dx, row * dy)
                if dresses(d, i) then
                    d.pieces[i] = d.pieces[i] or newPieces(K, btn, L)
                    dress(m, K, d.pieces[i], btn, L, tall / base, d.slots[i].key, d.slots[i].cooldown ~= nil)
                end
            end
        end
    end)
    return panel, ok == true
end

-- Draws sample icons of the Cooldown Manager in holder, side by side: d = { holder, buttons, slots (each { key, hand, cooldown, buff,
-- lit, left (0 to 1), ready }), size and gap in units }. values and class as for DrawSample, over and keys as Cooldowns.SetKeys takes
-- them. True when drawn.
function Daylight.Cooldowns.DrawSample(d, values, class, over, keys)
    local m, _, _, K = sampleParts()
    if not m then return false end
    local Keys = ns.CooldownKeys
    d.pieces = d.pieces or {}
    return Daylight.Privately(d.holder, class, function()
        local L, size = lookOf(m, K, values, class, over, nil, "cdm"), d.size
        local keyed = Daylight.Setting("ActionBars", "cdmKeybinds") == true
        L.keybind = keyed
        local look = { size = L.cooldownSize, color = L.cooldownTextColor, x = L.cooldownX, y = L.cooldownY, font = DUI.Style.FONT,
            outline = DUI.Style.Outline(), key = L.keybindSize }
        d.holder:SetScale(DUI.Movers.Scale())
        d.holder:SetSize(#d.buttons * (size + d.gap) - d.gap, size)
        local function draw(i, btn)
            local s, p = d.slots[i], d.pieces[i] or newPieces(K, btn, L)
            d.pieces[i] = p
            btn:SetSize(size, size)
            btn:SetPoint("TOPLEFT", d.holder, "TOPLEFT", (i - 1) * (size + d.gap), 0)
            dress(m, K, p, btn, L, 1, keyed and s.key or "", s.cooldown ~= nil and not s.buff)
            Keys.Dress(p, { host = btn, W = size, H = size, icon = btn.icon, overlays = { p.shade }, cds = { btn.cooldown },
                over = { btn.cooldown, btn.TextOverlayContainer }, counts = { [btn.Count] = "br" }, look = look, always = s.buff,
                top = btn.TextOverlayContainer, hand = s.hand, quiet = L.cooldownNumbers == false }, keys)
            Keys.Key(p.key, btn)
            if s.lit then
                p.glow = p.glow or CreateFrame("Frame", nil, btn)
                p.glow:SetAllPoints(btn)
                p.glow:SetFrameLevel(btn:GetFrameLevel() + 6)
                Keys.Glow(btn, p.glow)
            end
            if s.left then
                if not p.left then
                    local f = CreateFrame("Frame", nil, btn)
                    f:SetAllPoints(btn)
                    f:SetFrameLevel(btn:GetFrameLevel() + 7)
                    p.left = { frame = f }
                end
                Keys.Left(btn, p.left, s.left)
            end
        end
        for i, btn in ipairs(d.buttons) do if dresses(d, i) then draw(i, btn) end end
    end) == true
end
end

-- == The minimap (public me.Override, me.AddDataPanel, me.Paint; internals below) ==

-- PenUltimate UI's minimap (Study 035, Minimap.lua) holds three plain info panel settings while its
-- switch is on: map.shape and data.enabled in one batch me.Override, map.size in its own. No look
-- setting is held. A player's change to a held map path ends the whole hold, as for the action
-- bars. Daylight UI's map turned off ends it too, at once.
--
-- Daylight UI's quest list matches the map's frame, which PenUltimate UI hides. While the map is held,
-- Quests matchMap is held off and Quests width held so the list's box spans the drawn map
-- (Daylight.Minimap.FitQuests). The quest-list part stands apart: a player's change to either
-- path, or a rival on one, gives back only it and the fit's wrap, and the map stays held.
Daylight.Minimap = {}
local map = { h = nil, paths = nil, busy = false, handle = nil, onYield = nil, onSwitch = nil,
    q = nil, onQuests = nil, onQuestsYield = nil }

local releaseQuests

local function onMap(scope, path, value, source)
    if map.busy or source == "hold" then return end
    if scope == "Quests" then
        if map.q and path == "box" and map.onQuests then map.onQuests() end
        if not (map.q and map.q.paths[path]) then return end
        releaseQuests()
        if map.onQuestsYield then map.onQuestsYield() end
        return
    end
    if scope ~= "InfoPanel" then return end
    local cb = map.onSwitch
    if path == "map.enabled" then
        if value == true then
            if not map.h and cb then cb(true) end
        elseif map.h then
            Daylight.Minimap.Release()
            if cb then cb(false) end
        end
        return
    end
    if not (map.h and map.paths and map.paths[path]) then return end
    cb = map.onYield
    Daylight.Minimap.Release()
    if cb then cb() end
end

-- Whether the info panel module is on (internal GetModule("InfoPanel").enabled) and its map is
-- on (public GetSetting map.enabled).
function Daylight.Minimap.Available()
    return infoPanel() ~= nil and Daylight.Setting("InfoPanel", "map.enabled") == true
        and fn(ns.me, "Override") ~= nil and fn(ns.me, "AddDataPanel") ~= nil
end

function Daylight.Minimap.OnYield(cb) map.onYield = cb end
-- Called with false when Daylight UI's map turns off while held (the hold is already released),
-- with true when it turns on again while nothing is held.
function Daylight.Minimap.OnMapSwitch(cb) map.onSwitch = cb end

local fitWrap = nil

-- The quest list's holds given back: the fit's wrap first, so the layouts the release starts ask
-- Daylight UI's own fit, then matching, so the list matches again before the held width it no
-- longer reads goes.
releaseQuests = function()
    if fitWrap and fn(ns.me, "Unhook") then
        call(ns.me.Unhook, fitWrap)
        fitWrap = nil
    end
    local q = map.q
    if not q then return end
    map.q = nil
    map.busy = true
    Daylight.Release(q.match)
    Daylight.Release(q.width)
    for _, h in pairs(q.more) do Daylight.Release(h) end
    map.busy = false
end

-- Gives back only the quest list's part of the hold.
function Daylight.Minimap.ReleaseQuests() releaseQuests() end

-- Called with no arguments after a player's change to the quest list's matchMap or width while
-- held: the quest-list part is already given back, the map still held.
function Daylight.Minimap.OnQuestsYield(cb) map.onQuestsYield = cb end

function Daylight.Minimap.Release()
    releaseQuests()
    if map.h then
        map.busy = true
        for _, h in ipairs(map.h) do Daylight.Release(h) end
        map.busy = false
    end
    map.h, map.paths, map.want = nil, nil, nil
end

-- Whether something outside PenUltimate UI gave a held value back: Daylight UI puts every hold back at
-- PLAYER_LOGOUT (API.lua 3276-3278) and its layouts run on, with our handles already dropped.
local function putBack()
    for path, v in pairs(map.want or {}) do
        if not sameValue(Daylight.Setting("InfoPanel", path), v) then return true end
    end
    local q = map.q
    return q ~= nil and (Daylight.Setting("Quests", "matchMap") ~= false
        or not sameValue(Daylight.Setting("Quests", "width"), q.want))
end

-- The handle's own part for path, or nil: a batch handle's part (internal handle.parts, each
-- { scope, path, owner }, API.lua 3004-3019), or a one-path handle itself (the same fields). A
-- path another plugin holds gets no part in our batch and no handle of its own.
local function ownPart(h, path, scope)
    scope = scope or "InfoPanel"
    if type(h) ~= "table" or type(h.owner) ~= "string" then return nil end
    local parts = h.parts
    if parts == nil then parts = { h } end
    if type(parts) ~= "table" then return nil end
    for _, o in ipairs(parts) do
        if type(o) == "table" and o.scope == scope and o.path == path and o.owner == h.owner then
            return o
        end
    end
    return nil
end

-- Whether h holds scope.path for us and the setting reads want.
local function holding(h, scope, path, want)
    return ownPart(h, path, scope) ~= nil and Daylight.HeldBy(scope, path) ~= nil
        and sameValue(Daylight.Setting(scope, path), want)
end

-- == The quest list under the map (internal Quests ns.Tracker: built, view, holder, BOX_PAD;
-- DUI.QuestTrackerFit, wrapped with public me.Wrap) ==

-- Daylight UI's quest list, built and on, or nil.
local function questList()
    local m = moduleNs("Quests")
    local Tr = m and m.Tracker
    if type(Tr) ~= "table" or Tr.built ~= true or type(Tr.BOX_PAD) ~= "table" then return nil end
    local f = Tr.view or Tr.holder
    if not fn(f, "GetEffectiveScale") or type(Tr.BOX_PAD[1]) ~= "number" then return nil end
    return Tr, f
end

-- UIParent units per unit of f, or nil.
local function uiScale(f)
    local s, u = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(s) ~= "number" or type(u) ~= "number" or s <= 0 or u <= 0 then return nil end
    return s / u
end

-- The list's box padding each side in its own units, 0 with no box. out: as FitQuests has it.
local function questPad(Tr, out)
    return (Daylight.Setting("Quests", "box") == true or out.box) and Tr.BOX_PAD[1] or 0
end

-- The width, in the list's own units, that makes its box (or the list, with no box) as wide as
-- mapFrame is drawn and out past it. nil while either cannot be measured.
local function questWidth(mapFrame, out)
    local Tr, f = questList()
    if not (Tr and fn(mapFrame, "GetWidth")) then return nil end
    local w, ms, ls = mapFrame:GetWidth(), uiScale(mapFrame), uiScale(f)
    if type(w) ~= "number" or w <= 0 or not (ms and ls) then return nil end
    return (w * ms + ns.Geometry.Px(UIParent, out.left + out.right)) / ls - 2 * questPad(Tr, out)
end

-- Daylight UI's info panel hangs the list's top-right corner at the map frame's right edge less
-- the fit's pad (InfoPanel/Tracker.lua 151-158, MapSpan 125-144), and asks for the fit only while
-- matching. While held, the fit puts the box's right edge on the drawn map's right edge, or out.right px past it.
local function questFit()
    local Tr, f = questList()
    if not Tr then return nil end
    local pad = questPad(Tr, map.q.out) * (uiScale(f) or 1) - ns.Geometry.Px(UIParent, map.q.out.right)
    local mm, span = map.q.frame, fn(DUI, "MinimapSpan")
    local _, _, _, spanRight = call(span)
    local r = fn(mm, "GetRight") and mm:GetRight()
    local s = mm and uiScale(mm)
    if type(spanRight) == "number" and type(r) == "number" and s then
        pad = pad + spanRight - r * s
    end
    return { box = false, pad = pad }
end

local function wrapFit()
    local me = ns.me
    if fitWrap or not (fn(me, "Wrap") and fn(DUI, "QuestTrackerFit")) then return fitWrap ~= nil end
    fitWrap = call(me.Wrap, DUI, "QuestTrackerFit", function(original, ...)
        if map.q then return questFit() end
        return original(...)
    end)
    return fitWrap ~= nil
end

-- Called with no arguments when the quest list's box is turned on or off while held.
function Daylight.Minimap.OnQuests(cb) map.onQuests = cb end

function map.moreHeld(q, hold)
    for path, v in pairs(hold) do if not sameValue(q.wants[path], v) then return false end end
    for path in pairs(q.wants) do if hold[path] == nil then return false end end
    return true
end

-- Holds the paths of hold, each on its own, and gives back those no longer in it. Returns the first path another plugin holds.
function map.holdMore(q, hold)
    for path, v in pairs(q.wants) do
        if not sameValue(hold[path], v) then
            Daylight.Release(q.more[path])
            q.more[path], q.wants[path], q.paths[path] = nil, nil, nil
        end
    end
    for path, v in pairs(hold) do
        if q.wants[path] == nil then
            q.more[path] = call(ns.me.Override, "Quests", path, v)
            q.wants[path], q.paths[path] = v, true
            if not holding(q.more[path], "Quests", path, v) then return path end
        end
    end
end

-- Holds the quest list to mapFrame's drawn width while the map is held, out.left and out.right px past its sides, for the list's box
-- when Daylight UI or PenUltimate UI (out.box) draws one: matchMap off and the
-- width, each a one-path me.Override, the width taken again when it changes. True when held or
-- nothing is there to hold (no quest list, nothing measurable yet). Otherwise false, the path
-- another plugin holds and "Quests", with only the quest-list part released.
--
-- out.hold: more of the list's settings held with them, path to value.
--
-- A layout that our own hold or release starts is skipped: the map is mid-change then, and the
-- call that started it fits the list once it is done. So is one after Daylight UI put the holds
-- back at logout: taking them again then would save PenUltimate UI's values as the player's.
function Daylight.Minimap.FitQuests(mapFrame, out)
    if map.busy or not map.h or putBack() then return true end
    local w = questWidth(mapFrame, out)
    if not w then
        releaseQuests()
        return true
    end
    local me = ns.me
    if not fn(me, "Override") or not wrapFit() then return true end
    local q = map.q
    if q and q.frame == mapFrame and q.out.right == out.right and q.out.box == out.box and type(q.want) == "number"
        and math.abs(q.want - w) < 1e-6 and map.moreHeld(q, out.hold or {}) then return true end
    if not q then
        q = { paths = { matchMap = true, width = true }, more = {}, wants = {} }
        map.q = q
    end
    q.frame, q.out = mapFrame, out
    map.busy = true

    -- The width goes first, so the list is never drawn unmatched at the player's width.

    if q.width then Daylight.Release(q.width) end
    q.width = call(me.Override, "Quests", "width", w)
    q.want = w
    if not q.match then q.match = call(me.Override, "Quests", "matchMap", false) end
    local taken = map.holdMore(q, out.hold or {})
    map.busy = false
    local bad = taken or (not holding(q.width, "Quests", "width", w) and "width")
        or (not holding(q.match, "Quests", "matchMap", false) and "matchMap") or nil
    if bad then
        releaseQuests()
        return false, bad, "Quests"
    end

    -- The list hangs again at once (internal InfoPanel ns.Tracker.PlaceAnchor): the fit's pad
    -- follows the list's own scale, which no Daylight UI placement follows.

    Daylight.Minimap.PlaceQuests()
    return true
end

function Daylight.Minimap.QuestsHeld() return map.q ~= nil end

-- == What hangs under the info panel, over the quest list ==
--
-- Daylight UI hangs its list under its own panel, and lower by DUI.QuestTrackerTop (public me.Wrap).

-- The lowest edge the list keeps clear of, in UIParent units: ask() answers it, or nil for none. With a second answer true the list's
-- top lies on that edge (internal InfoPanel ns.Tracker.Corner: the spot this is taken from).
function Daylight.Minimap.QuestsClear(ask)
    map.clear = ask
    if map.topWrap or not (fn(ns.me, "Wrap") and fn(DUI, "QuestTrackerTop")) then return end
    map.topWrap = call(ns.me.Wrap, DUI, "QuestTrackerTop", function(original, ...)
        local top = original(...)
        local m = moduleNs("InfoPanel")
        local panel = m and type(m.Panel) == "table" and m.Panel.panel
        local low, on = map.clear()
        if on and m and fn(m.Tracker, "Corner") then
            local _, y = call(m.Tracker.Corner)
            if type(y) == "number" then return y - low end
        end
        local bottom = fn(panel, "GetBottom") and panel:GetBottom()
        local s = bottom and uiScale(panel)
        if not (low and s) or type(top) ~= "number" then return top end
        return top + math.max(0, bottom * s - low)
    end)
end

-- Hangs the list again.
function Daylight.Minimap.PlaceQuests()
    local m = moduleNs("InfoPanel")
    local T = m and m.Tracker
    if fn(T, "PlaceAnchor") and not InCombatLockdown() then call(T.PlaceAnchor) end
end

-- Clears the spot the player moved the list to, so it hangs under the info panel (internal Quests ns.Tracker.MOVER).
function Daylight.Minimap.HangQuests()
    local Tr = questList()
    if Tr and type(Tr.MOVER) == "string" then Daylight.Mover.ResetPosition(Tr.MOVER) end
end

-- The quest list's holder frame (internal Quests ns.Tracker.holder), or nil.
function Daylight.Minimap.QuestHolder()
    local Tr = questList()
    local h = Tr and Tr.holder
    return fn(h, "SetScale") and h or nil
end

-- The quest list as it stands (internal Quests ns.Tracker: holder, view, BOX_PAD, contentHeight, Folds), or nil: its frames, the box's
-- padding { sides, top, bottom } and the height of all its rows in the list's units, and whether its header is folded. Nil too while the
-- player has Questie's tracker in its place (Tracker.Wanted).
function Daylight.Minimap.Quests()
    local Tr = questList()
    if not (Tr and fn(Tr.holder, "IsShown") and fn(Tr.view, "GetHeight")) then return nil end
    if fn(Tr, "Wanted") and call(Tr.Wanted) == false then return nil end
    local folds = fn(Tr, "Folds") and call(Tr.Folds)
    return { holder = Tr.holder, view = Tr.view, pad = Tr.BOX_PAD, rows = tonumber(Tr.contentHeight) or 0,
        folded = type(folds) == "table" and folds.quests == true }
end

-- How visible the quest list is, 0 to 1: Daylight UI fades its holder, and hides it at 0 where the player wants none.
function Daylight.Minimap.QuestsAlpha()
    local h = Daylight.Minimap.QuestHolder()
    local a = h and h:IsShown() and h:GetAlpha() or 0
    if isSecret(a) or type(a) ~= "number" then return 1 end
    return a
end

-- Calls cb() whenever holder's opacity is set, or it shows or hides.
function Daylight.Minimap.OnQuestsAlpha(holder, cb)
    hooksecurefunc(holder, "SetAlpha", cb)
    holder:HookScript("OnShow", cb)
    holder:HookScript("OnHide", cb)
end

-- Whether the list takes the pointer. Off, every frame in it that did lets clicks and the wheel through; call it again after the list
-- changes its rows. On puts back what off took. Its item buttons are not in it: they are secure, in a frame of their own.
do
local quiet = {}
local function hushFrames(f)
    for _, c in ipairs({ f:GetChildren() }) do
        if c:IsMouseEnabled() and not c:IsProtected() then
            quiet[c] = true
            c:EnableMouse(false)
        end
        hushFrames(c)
    end
end

function Daylight.Minimap.QuestsMouse(on)
    local q = Daylight.Minimap.Quests()
    if not on then
        if not q then return end
        hushFrames(q.holder)
        q.view:EnableMouseWheel(false)
        return
    end
    if not next(quiet) then return end
    for f in pairs(quiet) do f:EnableMouse(true) end
    wipe(quiet)
    if q then q.view:EnableMouseWheel(q.rows > q.view:GetHeight() + 0.5) end
end
end

-- Whether the player moved the list to a spot of its own.
function Daylight.Minimap.QuestsMoved()
    local Tr = questList()
    return Tr ~= nil and type(Tr.MOVER) == "string" and Daylight.Mover.Saved(Tr.MOVER) ~= nil
end

-- Calls cb() after each change of the list's height (internal Quests ns.Tracker.SetHeight, public me.Hook). True once hooked.
function Daylight.Minimap.OnQuestRows(cb)
    local Tr = questList()
    if not (Tr and fn(Tr, "SetHeight") and fn(ns.me, "Hook")) then return false end
    return call(ns.me.Hook, Tr, "SetHeight", function() cb() end) ~= nil
end

-- The path held on its own, outside the batch.
local ALONE = "map.size"

-- Holds values on InfoPanel. True while every path reads back as asked and our own handle
-- holds it: a part of ours for the path, and a holder in Daylight UI's hold list. One holder per
-- path (API.lua 2991-2995), so that holder is our part. Otherwise false and the path that
-- failed, with nothing left held. The hold list's title is no proof: another plugin may carry
-- PenUltimate UI's title, and a batch skips a path it holds.
--
-- map.size is held on its own. A batch tells the info panel after its end but fires
-- SettingChanged for each path at once (Core.lua 1048-1091), so Daylight UI's quest list,
-- which re-fits to the map on that event (Quests/Tracker.lua 1491-1494), measured the old
-- size and kept it until a reload. A single hold lays the panel out before the event fires.
--
-- With mapFrame given, the quest list is held to it too (FitQuests). A refusal returns false,
-- the path and its scope; a Quests refusal leaves the map held.
function Daylight.Minimap.Hold(values, mapFrame, out)
    Daylight.Minimap.Release()
    local me = ns.me
    if type(values) ~= "table" or not fn(me, "Override") then return false end
    local batch, alone = {}, values[ALONE]
    for path, v in pairs(values) do
        if path ~= ALONE then batch[path] = v end
    end
    map.h, map.paths = {}, {}
    map.want = {}
    for path, v in pairs(values) do map.paths[path], map.want[path] = true, v end
    map.busy = true
    local h = next(batch) ~= nil and call(me.Override, "InfoPanel", batch) or nil
    local hs = alone ~= nil and call(me.Override, "InfoPanel", ALONE, alone) or nil
    map.busy = false
    if h then map.h[#map.h + 1] = h end
    if hs then map.h[#map.h + 1] = hs end
    if (next(batch) ~= nil and not h) or (alone ~= nil and not hs) then
        Daylight.Minimap.Release()
        return false, (alone ~= nil and not hs) and ALONE or nil, "InfoPanel"
    end
    for path, want in pairs(values) do
        if not holding(path == ALONE and hs or h, "InfoPanel", path, want) then
            Daylight.Minimap.Release()
            return false, path, "InfoPanel"
        end
    end
    if not map.handle and fn(me, "On") then map.handle = me.On("SettingChanged", onMap) end
    if mapFrame then return Daylight.Minimap.FitQuests(mapFrame, out) end
    return true
end

-- The meter's area while Daylight UI docks its meter under the map inside the panel (internal
-- InfoPanel ns.Panel: Dock(), bare, meterArea, meterClip), else nil. Its bottom is the map's
-- while the meter is folded and rides the meter's bottom as it slides out (Panel.lua 836-843).
function Daylight.Minimap.MeterBelow()
    local m = moduleNs("InfoPanel")
    local P = m and m.Panel
    if type(P) ~= "table" or not fn(P, "Dock") or P.bare == true then return nil end
    if call(P.Dock) ~= "below" then return nil end
    local ma = P.meterArea
    if not (fn(ma, "GetParent") and ma:GetParent() == P.meterClip) then return nil end
    return ma
end

-- Daylight UI's data strip on PenUltimate UI's frame (internal Broker.panels["PenUltimateUI:<key>"].strip),
-- or nil.
local function dataStrip(key)
    local m = moduleNs("InfoPanel")
    local B = m and m.Broker
    local p = type(B) == "table" and type(B.panels) == "table" and B.panels[addon .. ":" .. key]
    local s = type(p) == "table" and p.strip
    return fn(s, "Layout") and s or nil
end

-- Lays the slots of PenUltimate UI's data panel out again now, measured in their current font
-- (internal strip.Layout). False when it is missing.
function Daylight.Minimap.Relayout(key)
    local s = dataStrip(key)
    if not s then return false end
    call(s.Layout, false)
    return true
end

-- Calls cb() after each layout of PenUltimate UI's data panel (internal strip.Layout, public me.Hook)
-- and after each info panel layout (internal Panel.Layout). True once both are hooked.
local hookedLayout = { strip = nil, panel = nil }
function Daylight.Minimap.OnLayout(key, cb)
    local me = ns.me
    if not fn(me, "Hook") then return false end
    local s = dataStrip(key)
    if s and hookedLayout.strip ~= s then
        if call(me.Hook, s, "Layout", function() cb("strip") end) then hookedLayout.strip = s end
    end
    local m = moduleNs("InfoPanel")
    local P = m and m.Panel
    if fn(P, "Layout") and hookedLayout.panel ~= P then
        if call(me.Hook, P, "Layout", function() cb("panel") end) then hookedLayout.panel = P end
    end
    return hookedLayout.strip ~= nil and hookedLayout.panel ~= nil
end

-- True while our hook sits on the live layout of PenUltimate UI's data panel, so each slot move
-- reaches PenUltimate UI (internal strip.Layout).
function Daylight.Minimap.StripHooked(key)
    local s = dataStrip(key)
    return s ~= nil and hookedLayout.strip == s
end

function Daylight.Minimap.Held() return map.h ~= nil end

-- The zone name's text on the live map and the coordinates' frame (internal InfoPanel Minimap.location, coords), or nil while Daylight UI
-- shows no zone name.
function Daylight.Minimap.ZoneText()
    local m = moduleNs("InfoPanel")
    local M = m and m.Minimap
    local f, coords = M and M.location, M and M.coords
    if type(f) ~= "table" or type(f.text) ~= "table" or not f:IsShown() then return nil end
    return f.text, type(coords) == "table" and type(coords.text) == "table" and coords or nil
end

-- Has Daylight UI put the zone name and the coordinates back at the top of map mm (internal Minimap.PlaceTop, LOCATION_INSET).
function Daylight.Minimap.PlaceTexts(mm)
    local m = moduleNs("InfoPanel")
    local M = m and m.Minimap
    if not (M and fn(M, "PlaceTop") and type(M.location) == "table" and type(M.coords) == "table") then return end
    M.location:SetWidth(math.max(40, mm:GetWidth() - 2 * (tonumber(M.LOCATION_INSET) or 0)))
    call(M.PlaceTop, mm, M.location, M.coords)
end

-- Whether color c is the one Daylight UI gives a contested zone and one of no side (internal Minimap.ZONE_COLORS.contested).
function Daylight.Minimap.PlainZone(c)
    local m = moduleNs("InfoPanel")
    local colors = m and m.Minimap and m.Minimap.ZONE_COLORS
    local plain = type(colors) == "table" and colors.contested
    if type(plain) ~= "table" then return false end
    for i = 1, 3 do if type(plain[i]) ~= "number" or math.abs(plain[i] - c[i]) > 0.01 then return false end end
    return true
end

-- Calls cb() after Daylight UI writes the zone name or lays the texts at the live map's top (internal Minimap.UpdateLocation, PlaceTop).
-- DrawMapTexts lays a sample's through PlaceTop too, with the sample's frames in place of the live ones.
-- True once both are hooked.
function Daylight.Minimap.OnZone(cb)
    local m = moduleNs("InfoPanel")
    local M = m and m.Minimap
    if not (fn(M, "UpdateLocation") and fn(M, "PlaceTop") and fn(ns.me, "Hook")) then return false end
    return call(ns.me.Hook, M, "UpdateLocation", function() cb() end) ~= nil
        and call(ns.me.Hook, M, "PlaceTop", function(mm) if mm == rawget(_G, "Minimap") then cb() end end) ~= nil
end

-- == The info panel for the Settings Preview (internal: InfoPanel DataTexts TEXTS, each text's text(), broker and
-- plugin, the readers in SAMPLES, Long, MIN_GAP; Broker.EMPTY, ApplyPanel; ns.Panel laidWanted, panel, PAD, Layout; core
-- Style.BorderPx, Pixel.Px) ==
--
-- The texts picked for PenUltimate UI's strip, composed by Daylight UI's own text(). For that one call each reader of the
-- game's answers a sample's value. No strip of Daylight UI's own is made, since it keeps every one it ever made for
-- its repaints.

do
local function dataTexts()
    local m = moduleNs("InfoPanel")
    local DT = m and m.DataTexts
    if type(DT) == "table" and type(DT.TEXTS) == "table" then return DT, m end
    return nil
end

function Daylight.Minimap.SampleAvailable() return dataTexts() ~= nil end

-- The text key in slot i of PenUltimate UI's panel key (spec as for AddPanel), as Broker.lua's panelCfg reads it.
local function pickedText(DT, m, key, spec, i)
    local data = m.module and type(m.module.db) == "table" and m.module.db.data
    local saved = type(data) == "table" and type(data.panels) == "table" and data.panels[addon .. ":" .. key]
    local want = type(saved) == "table" and saved["slot" .. i] or spec.slots[i]
    if DT.TEXTS[want] then return want end
    return m.Broker and m.Broker.EMPTY or spec.slots[i]
end

-- The text shown in slot i of PenUltimate UI's panel key, and every choice of its menu, each { key, name }: none, then Daylight UI's
-- own order (Broker.lua openPick). Nil and none without the info panel.
function Daylight.Minimap.Picked(key, spec, i)
    local DT, m = dataTexts()
    return DT and pickedText(DT, m, key, spec, i)
end

function Daylight.Minimap.Picks()
    local DT, m = dataTexts()
    if not (DT and m.Broker and type(DT.ORDER) == "table" and type(DT.NAMES) == "table") then return {} end
    local out = { { m.Broker.EMPTY, DUI.L["None"] } }
    for _, k in ipairs(DT.ORDER) do out[#out + 1] = { k, DT.NAMES[k] } end
    return out
end

-- Saves text as the player's pick for slot i of panel key, where its menu saves it (nil: the panel's own again), and shows it on
-- the live strip. No options row has these picks, so me.SetSetting takes none. True when it took.
function Daylight.Minimap.Pick(key, i, text)
    local DT, m = dataTexts()
    if not (DT and fn(DUI, "Set")) then return false end
    local id = addon .. ":" .. key
    local ok = call(DUI.Set, DUI, "InfoPanel", "data.panels." .. id .. ".slot" .. i, text) == true
    local p = ok and type(m.Broker) == "table" and type(m.Broker.panels) == "table" and m.Broker.panels[id]
    if p then call(fn(m.Broker, "ApplyPanel"), p) end
    return ok
end

-- What each reader of the game answers for a sample.
local STATS = { crit = "21.4%", rcrit = "21.4%", scrit = "21.4%", ap = "612", rap = "612", sp = "184", hit = "6%" }
local SAMPLES = {
    ReadMoney = function() return 1234567 end, ReadDurability = function() return 18, {} end,
    ReadBags = function() return 3, 80, {} end, ReadFriends = function() return 4 end, ReadGuild = function() return 17 end,
    ReadSystem = function() return 120, 38 end, ReadClock = function() return 20, 45, 30 end, ReadXP = function() return 64 end,
    ReadXPRate = function() return 14100 end, ReadLocation = function() return DUI.L["Elwynn Forest"] end,
    ReadCoords = function() return 45.2, 61.8 end, InFight = function() return false end, SoundOn = function() return true end,
    Volume = function(channel) return channel == "music" and 0.3 or 0.8 end, ReadItemLevel = function() return 62, 64 end,
    ReadPlayed = function() return 1234567, 45678 end, ReadHearth = function() return DUI.L["Goldshire"], 754, true end,
    ReadProfessions = function() return { { name = DUI.L["Tailoring"], rank = 245, max = 300, primary = true },
        { name = DUI.L["Enchanting"], rank = 230, max = 300, primary = true } } end,
    ReadStat = function(_, id) return STATS[id] end, StatGroup = function() return "attack" end, ReadShards = function() return 8 end,
    ReadSoulBag = function() return 28, 6 end, ReadAmmo = function() return 140 end, ReadSpeed = function() return { now = 100, run = 100 } end,
    ReadSets = function() return {}, nil end,
}

-- n texts of a sample, in order: { { long, short }, ... }. keyOf(i) names the i-th. A text of another addon's shows its
-- name. ink(i): the color of its number, nil for the accent.
local function composed(DT, token, n, keyOf, ink)
    local list, out, at = Daylight.Classed(token), {}, 1
    for name, f in pairs(SAMPLES) do if fn(DT, name) then list[#list + 1] = { DT, name, f } end end
    if ink then list[#list + 1] = { DT, "Ink", function() return ink(at) end } end
    Daylight.StandIn(list, function()
        for i = 1, n do
            at = i
            local t = DT.TEXTS[keyOf(i)]
            local long, short
            if t.broker or t.plugin then long = t.name else long, short = call(fn(t, "text")) end
            if type(long) ~= "string" or long == "" then long = "+" end
            out[i] = { long, short or long }
        end
    end)
    for i = 1, n do out[i] = out[i] or { "+", "+" } end
    return out
end

-- The texts of panel key's slots (spec as for AddPanel), and the least room between two. token: the player's class. Nil
-- when Daylight UI has none.
function Daylight.Minimap.SampleTexts(key, spec, token)
    local DT, m = dataTexts()
    if not DT then return nil end
    return composed(DT, token, spec.count, function(i) return pickedText(DT, m, key, spec, i) end), tonumber(DT.MIN_GAP) or 8
end

-- The zone name, the coordinates, the clock and the framerate on frame map, a sample of the square map, in a sample's words for a
-- player of class token. Daylight UI's own code sizes, places and colors them, with d's frames standing in for its own for one
-- draw. d: what an earlier draw made, by MAP_TEXTS.
local MAP_TEXTS = { "location", "coords", "clock", "fps" }
function Daylight.Minimap.DrawMapTexts(d, map, token)
    local DT, m = dataTexts()
    local M, db, S = m and m.Minimap, m and m.module and m.module.db, DUI.Style
    local cfg = type(db) == "table" and db.map
    if not (type(cfg) == "table" and fn(M, "PlaceTop") and fn(M, "PlaceBottom") and fn(M, "PaintTexts") and fn(M, "LocationColor")
        and fn(DT, "FormatClock")) then return end
    Daylight.Privately(map, token, function()
        local list = { { M, "cfg", cfg } }
        for _, key in ipairs(MAP_TEXTS) do
            local f, c = d[key], cfg[key]
            if not f then
                f = CreateFrame("Frame", nil, map)
                f.text = S.Text(f, M.TEXT_SIZE, "CENTER", m.MEDIA.font)
                S.InkText(f.text, "VALUE")
                f.text:SetPoint("LEFT", f, "LEFT")
                f.text:SetPoint("RIGHT", f, "RIGHT")
                d[key] = f
            end
            f:SetFrameLevel(map:GetFrameLevel() + 5)
            f:SetShown(type(c) == "table" and c.enabled and true or false)
            list[#list + 1] = { M, key, f }
        end
        local clock = type(cfg.clock) == "table" and cfg.clock or {}
        local h, min, s = SAMPLES.ReadClock()
        d.location.text:SetWordWrap(false)
        d.location:SetWidth(math.max(40, map:GetWidth() - 2 * (tonumber(M.LOCATION_INSET) or 0)))
        d.location.text:SetText(SAMPLES.ReadLocation())
        d.coords.text:SetText(("%.1f, %.1f"):format(SAMPLES.ReadCoords()))
        d.clock.text:SetText(DT.FormatClock(h, min, clock.twentyFour, clock.seconds and s or nil))
        d.fps.text:SetText(("%.0f fps"):format((SAMPLES.ReadSystem())))
        Daylight.StandIn(list, function()
            M.PlaceTop(map, d.location, d.coords)
            M.PlaceBottom(map)
            M.PaintTexts()
            DUI.Palette.Paint(d.location.text, "SetTextColor", M.LocationColor(), 1)
        end)
    end)
end

-- The drop shadow Daylight UI's own slots have, on text fs (internal Style.DressShadow, kept nowhere). Daylight UI
-- writes it with the font, so a text whose font is held (HoldFont) keeps the one it had.
function Daylight.Minimap.Shadow(fs) call(fn(DUI.Style, "DressShadow"), fs) end

-- How far below the map the bottom of Daylight UI's meter stands on frame f (one at the panel's scale), in its
-- units: 0 unless the meter is out under the map in one box with it, as Daylight UI lays them (Panel.lua 720-733).
-- Asked of the map PenUltimate UI holds, a square one, whatever the player's own is while PenUltimate UI's is off.
function Daylight.Minimap.SampleMeter(f)
    local _, m = dataTexts()
    local P, M, db = m and m.Panel, m and m.Minimap, m and m.module and m.module.db
    local meter = type(db) == "table" and db.meter
    if not (type(meter) == "table" and tonumber(meter.height) and type(db.map) == "table" and fn(P, "Dock") and fn(M, "Round")) then return 0 end
    local alone = db.map.noBox == true and call(M.Round, { shape = "square" }) == true
    if alone or call(P.Dock) ~= "below" or P.laidWanted ~= true or meter.detached then return 0 end
    local edge = P.panel and fn(DUI.Style, "BorderPx") and call(DUI.Style.BorderPx, P.panel) or 0
    return meter.height + DUI.Pixel.Px(f, edge) + (tonumber(P.PAD) or 0)
end

-- Calls cb(picked) after Daylight UI fills a plugin's panel (picked true: a text picked by its menu), after it lays the info panel
-- out (the meter shown, folded or moved) and after it writes the zone's name on the map. The hooks (public me.Hook), for Unhook.
function Daylight.Minimap.OnLook(cb)
    local mod = type(DUI) == "table" and fn(DUI, "GetModule") and call(DUI.GetModule, DUI, "InfoPanel")
    local m = type(mod) == "table" and mod.ns
    if not (type(m) == "table" and fn(m.Broker, "ApplyPanel") and fn(m.Panel, "Layout") and fn(ns.me, "Hook")) then return {} end
    local function after() cb() end
    local out = {}
    out[1] = quietly(ns.me.Hook, m.Broker, "ApplyPanel", function() cb(true) end)
    out[#out + 1] = quietly(ns.me.Hook, m.Panel, "Layout", after)
    if fn(m.Minimap, "UpdateLocation") then out[#out + 1] = quietly(ns.me.Hook, m.Minimap, "UpdateLocation", after) end
    return out
end

-- == The data bar (internal: InfoPanel ns.DataBar frame, body, line, Apply, Cut and its constants, ns.Panel.Look,
-- ns.MEDIA.font, DataTexts Ink, SEP, ICON_UP, ICON_GAP; core Style.EndsOf, Shell, Slant, Clip, LayoutShell, PaintAccent; docs/tasks/databar-page.yaml) ==

local DataBar = {}
Daylight.DataBar = DataBar
DataBar.MOVER = "infopanel.databar"

-- Daylight UI's bar, the module's namespace and the bar's settings, or nil.
local function dataBar()
    if not Daylight.Fit.Ok("databar") then return nil end
    local _, m = dataTexts()
    local B, db = m and m.DataBar, m and m.module and m.module.db
    if not (type(B) == "table" and type(db) == "table" and type(db.databar) == "table") then return nil end
    if B.frame and B.body and B.line then return B, m, db.databar end

    -- Its mover comes with its frame, so a mover alone tells of a bar made another way.

    if call(fn(API, "GetMoverFrame"), DataBar.MOVER) then Daylight.Fit.Break("databar") end
    return nil
end

function DataBar.Available() return dataBar() ~= nil end

-- Whether the player has the bar on in Daylight UI.
function DataBar.On() return dataBar() ~= nil and Daylight.Setting("InfoPanel", "databar.enabled") == true end

-- Whether another plugin holds the bar's line: it claimed the line or the whole bar, or that cannot be read.
function DataBar.LineClaimed()
    local claimed = Daylight.Windows.Claimed
    return claimed("line", "infopanel") ~= false or claimed("dataBar", "infopanel") ~= false
end

local function readable(v) return not isSecret(v) and type(v) == "number" and v > 0 and v or nil end

-- The live bar's body, Daylight UI's own accent line on it, and the bar's width and height as last laid, each nil while it cannot be read.
-- Nil without the bar.
function DataBar.Pieces()
    local B = dataBar()
    if B then return B.body, B.line, readable(B.frame:GetWidth()), readable(B.frame:GetHeight()) end
    return nil
end

-- How thick (px) and how opaque Daylight UI draws its line.
function DataBar.LineLook()
    local B = dataBar()
    return tonumber(B and B.LINE_PX) or 3, tonumber(B and B.LINE_ALPHA) or 0.55
end

-- The bar as its settings have it: { on, wide, high, line: whether its accent line is on, left and right: how far that end's bottom corner
-- stands out from its top one, below 0 in from it, 0 for a straight end }.
function DataBar.Shape()
    local B, _, c = dataBar()
    if not B then return nil end
    local ends, under = DUI.Style.EndsOf(c.angled == true, c.flipLeft, c.angledRight ~= false, c.flipRight)
    local cut = B.Cut(c)
    local function out(side)
        if ends ~= side and ends ~= "both" then return 0 end
        return (under == side or under == "both") and cut or -cut
    end
    return { on = DataBar.On(), wide = math.floor(UIParent:GetWidth() * c.widthPct / 100), high = c.height, line = c.line == true,
        left = out("left"), right = out("right") }
end

-- Calls laid() after each time Daylight UI lays the bar (public me.Hook). True once it is watched.
local watched
function DataBar.Watch(laid)
    local B = dataBar()
    if not B or watched == B then return B ~= nil end
    if not (fn(ns.me, "Hook") and quietly(ns.me.Hook, B, "Apply", laid)) then return false end
    watched = B
    return true
end

-- The live bar as one table for DataBarLook.lua, or nil before it is made: { body, shell, line, tab, light, areas, strips }, areas the frame
-- of each strip of texts and strips their slots (each { text, icon, key }), as DrawSample gives them for the settings' sample.
function DataBar.Parts()
    local B = dataBar()
    if not (B and B.tab and B.light and B.leftArea and B.centerArea and B.rightArea) then return nil end
    return { body = B.body, shell = call(DUI.Style.GetShell, B.body), line = B.line, tab = B.tab, light = B.light,
        areas = { B.leftArea, B.centerArea, B.rightArea }, strips = { B.left, B.center, B.right } }
end

-- Whether the bar has a middle text, whose tab Daylight UI shows.
function DataBar.Middle()
    local B, m, c = dataBar()
    return B ~= nil and m.DataTexts.TEXTS[c.center] ~= nil
end

-- Calls slid(y) after the bar's body is set y under its place, and written(strip) after a strip's texts are written or laid.
function DataBar.Follow(slid, written)
    local B = dataBar()
    if not (B and fn(ns.me, "Hook")) then return false end
    local heard = Daylight.Fit.Heard("databar", written)
    for _, s in ipairs({ B.left, B.center, B.right }) do
        for _, name in ipairs({ "Update", "Layout" }) do quietly(ns.me.Hook, s, name, function() heard(s) end) end
    end
    return quietly(ns.me.Hook, B, "Slid", Daylight.Fit.Heard("databar", slid)) ~= nil
end

-- How far under its place the body is now.
function DataBar.Slid()
    local B = dataBar()
    return B and tonumber(B.slid) or 0
end

-- Has Daylight UI lay the whole bar, or only place its body, again.
function DataBar.Again()
    local B, m = dataBar()
    if B then call(B.Apply, m.module.db) end
end

function DataBar.Settle()
    local B = dataBar()
    if B then call(B.Slid, DataBar.Slid()) end
end

-- Has strip s write its texts anew, their numbers in color c, or in the picked one with nil.
function DataBar.Rewrite(s, c)
    for i = 1, #(s.keys or {}) do
        local slot = s.slots[i]
        if c then slot.ink, slot.inkCustom = "custom", c end
        slot.long, slot.short, slot.x = nil, nil, nil
    end
    call(s.Update)
end

-- The name of the picture Daylight UI puts before text key, or nil for one with a picture of its own.
function DataBar.Icon(key)
    local DT = dataTexts()
    local t = DT and DT.TEXTS[key]
    return t and not t.iconOf and not t.ownIcon and (t.icon or key) or nil
end

-- The worst gear's durability in percent (nil: none), and the two shares it warns at and turns bad.
function DataBar.Durability()
    local DT = dataTexts()
    if not DT then return nil end
    local low = call(DT.ReadDurability)
    return type(low) == "number" and low or nil, tonumber(DT.GEAR_WARN) or 0, tonumber(DT.GEAR_BAD) or 0
end

-- The dividers between the texts of area, gone or back. Daylight UI goes on showing them, so they lose their picture.
function DataBar.Dividers(area, on)
    local DT = dataTexts()
    for _, t in ipairs({ area:GetRegions() }) do
        if on then call(DUI.Palette.Paint, t, "SetColorTexture", DT.SEP) else ns.Render.Blank(t) end
    end
end

-- == The separate reputation bar (internal: InfoPanel ns.RepBar frame, bar, cfg, vertical, Read, Format, StandingName, Update, Apply; core
-- Style.GetShell) ==

local RepBar = {}
Daylight.RepBar = RepBar

local function repBar()
    if not Daylight.Fit.Ok("repbar") then return nil end
    local m = moduleNs("InfoPanel")
    local R = m and m.RepBar
    return type(R) == "table" and type(R.frame) == "table" and type(R.bar) == "table" and type(R.cfg) == "table" and R or nil
end

-- What the player set for this bar alone, over the experience bar's settings: { textSize, look }, each nil while it follows them. look is as
-- Daylight.LookColors gives it, with borderPx, borderAlpha and shadowPx.
function RepBar.Own()
    local out, size, t = {}, "rep.textSize", Daylight.Setting("InfoPanel", "rep.shell")
    if Daylight.IsDefault("InfoPanel", size) == false then out.textSize = tonumber(Daylight.Setting("InfoPanel", size)) end
    if type(t) == "table" and t.own == true then
        out.look = Daylight.LookColors(t)
        out.look.borderPx, out.look.borderAlpha, out.look.shadowPx = tonumber(t.borderPx) or 0, tonumber(t.borderAlpha) or 1, tonumber(t.shadowPx) or 0
    end
    return out
end

function RepBar.Available() return repBar() ~= nil end

-- The bar's frame while it shows and lies flat, or nil.
function RepBar.Frame()
    local R = repBar()
    return R and R.vertical ~= true and R.frame:IsShown() and R.frame or nil
end

-- The regions Daylight UI draws the bar with: its fill with the text on it, and its box.
function RepBar.Pieces()
    local R = repBar()
    if not R then return {} end
    return { R.bar, (call(DUI.Style.GetShell, R.frame)) }
end

-- What the bar shows, as XPBar.ReadRep gives it, also the sample Daylight UI shows to place it by. Nil with nothing to show, or a value the
-- client keeps to itself.
function RepBar.Read()
    local R = repBar()
    local d = R and call(R.Read)
    if type(d) ~= "table" or isSecret(d.value) or isSecret(d.max) or isSecret(d.label) or isSecret(d.rep) then return nil end
    if type(d.value) ~= "number" or type(d.max) ~= "number" or d.max <= 0 then return nil end
    local k = type(d.color) == "table" and d.color or {}
    return { value = d.value, max = d.max, rested = 0, banked = 0, known = false, rep = true, level = 1, label = d.label,
        reaction = type(d.rep) == "number" and d.rep or 0, color = type(k[1]) == "number" and { k[1], k[2], k[3] } or nil }
end

-- The texts the player picked for the bar, for read d: { name, numbers, percent, all: the three as Daylight UI writes them }, each nil when off.
function RepBar.Texts(d)
    local R = repBar()
    local c = R and R.cfg or {}
    local t, all = {}, {}
    if c.showName then t.name = d.label end
    if c.showText then t.numbers = ("%s / %s"):format(BreakUpLargeNumbers(d.value), BreakUpLargeNumbers(d.max)) end
    if c.showPercent then t.percent = ("%d%%"):format(math.floor(d.value / d.max * 100)) end
    for _, k in ipairs({ "name", "numbers", "percent" }) do all[#all + 1] = t[k] end
    t.all = #all > 0 and table.concat(all, "   ") or nil
    return t
end

-- Calls drawn() after Daylight UI draws or lays the bar (public me.Hook). True once it is watched.
function RepBar.Watch(drawn)
    local R = repBar()
    if not (R and fn(ns.me, "Hook")) then return false end
    local heard = Daylight.Fit.Heard("repbar", function() drawn() end)
    return quietly(ns.me.Hook, R, "Update", heard) ~= nil
end

-- == The loot feed (internal: QoL ns.LootFeed Rows, GAP, Refresh, a ribbon's entry, edge, name, count, y; core Style.GetShell, RelaySlant) ==

do
local Loot = {}
Daylight.LootFeed = Loot

local function feed()
    if not Daylight.Fit.Ok("loot") then return nil end
    local m = moduleNs("QoL")
    local F = m and m.LootFeed
    return type(F) == "table" and F or nil
end

function Loot.Available() return feed() ~= nil end
function Loot.Rows() return call(feed().Rows) or {} end
function Loot.Backed() return Daylight.Setting("QoL", "lootFeedBack") ~= false end
function Loot.Flipped() return Daylight.Setting("QoL", "lootFeedFlip") == true end

-- Daylight UI's own box of a ribbon at opacity a.
function Loot.Box(row, a)
    local s = call(DUI.Style.GetShell, row)
    if s then s:SetAlpha(a) end
end

-- Calls drawn(ribbon) after Daylight UI fills one: the last thing it does is lay its leaning ends. True once it is watched.
function Loot.Watch(drawn)
    if not fn(ns.me, "Hook") then return false end
    local heard = Daylight.Fit.Heard("loot", function(row)
        if type(row) == "table" and row.entry and row.edge and row.count and row.shine then drawn(row) end
    end)
    return quietly(ns.me.Hook, DUI.Style, "RelaySlant", heard) ~= nil
end

-- The room between two ribbons, nil for Daylight UI's own. It lays them out again.
local gap
function Loot.Space(v)
    local F = feed()
    if not F then return end
    gap = gap or F.GAP
    F.GAP = v or gap
    local ok, mod = Daylight.Guarded(DUI.GetModule, DUI, "QoL")
    if ok and mod and mod.db then call(F.Refresh, mod) end
end

-- == Its sample, for the settings' preview ==

Loot.MOVER = "qol.loot"

local function setting(key) return Daylight.Setting("QoL", key) end

local function sampleRow(host, F)
    local row = CreateFrame("Frame", nil, host)
    row.edge = ns.Render.Solid(row, "ARTWORK")
    row.edge:SetSize(F.ICON + 2, F.ICON + 2)
    row.icon = ns.Render.Icon(row, "OVERLAY")
    row.icon:SetPoint("TOPLEFT", row.edge, "TOPLEFT", 1, -1)
    row.icon:SetPoint("BOTTOMRIGHT", row.edge, "BOTTOMRIGHT", -1, 1)
    DUI.Style.CropIcon(row.icon)
    row.name = DUI.Style.Text(row, DUI.Style.SIZE.body, "LEFT", F.FONT)
    row.name:SetWordWrap(false)
    row.count = DUI.Style.Text(row, DUI.Style.SIZE.body, "LEFT", F.FONT)
    return row
end

-- What a ribbon's cut takes from its contents, at the icon's end and at the other.
local function cuts(F, flip)
    local function cut(key)
        if setting(key) == false then return 0 end
        local k = setting("lootFeedAngle")
        return F.ROW_H * (type(k) == "number" and k > 0 and k or F.SLANT)
    end
    local left, right = cut("lootFeedLeft"), cut("lootFeedRight")
    if flip then return right, left end
    return left, right
end

local function layRow(row, F)
    local e, flip, S = row.entry, Loot.Flipped(), DUI.Style
    local quality = { DUI.Win.Parts.QualityColor(e.quality or 1) }
    ns.Render.Paint(row.edge, quality)
    row.icon:SetTexture(e.money and F.CoinIcon(e.money) or e.icon)
    local size = setting("lootFeedTextSize")
    size = type(size) == "number" and size > 0 and size or S.SIZE.body
    S.SetTextSize(row.name, size)
    S.SetTextSize(row.count, size - 1)
    row.name:SetText(e.money and "+ " .. DUI.MoneyString(e.money) or e.name)
    ns.Render.TextColor(row.name, quality)
    if setting("lootFeedNameColor") == "white" then S.InkText(row.name, "VALUE") end
    local n = e.count or 1
    local count = e.skill and e.rank .. " / " .. e.max or n > 1 and "x" .. n or ""
    row.count:SetText(count)

    local near, far = cuts(F, flip)
    local left = near + F.PAD
    row.edge:ClearAllPoints()
    row.name:ClearAllPoints()
    row.count:ClearAllPoints()
    if flip then
        row.edge:SetPoint("RIGHT", row, "RIGHT", -left, 0)
        row.name:SetPoint("LEFT", row, "LEFT", far + F.PAD, 0)
    else
        row.edge:SetPoint("LEFT", row, "LEFT", left, 0)
        row.name:SetPoint("LEFT", row.edge, "RIGHT", 8, 0)
    end
    row.count:SetPoint("LEFT", row.name, "RIGHT", 4, 0)
    local counted = count ~= "" and row.count:GetStringWidth() + 4 or 0
    row.name:SetWidth(0)
    local name = math.min(row.name:GetStringWidth(), F.MAX_W - left - F.ICON - 10 - counted - F.PAD - far)
    row.name:SetWidth(name)
    row:SetSize(math.floor(left + F.ICON + 10 + name + counted + F.PAD + far + 0.5), F.ROW_H)
end

-- Lays Daylight UI's own made-up loot under host as its feed would, on frames of PenUltimate UI's; d is the caller's table for them, apart the room between two.
-- Returns the ribbons, and how wide and high they are together. Nil when the feed cannot be read.
function Loot.DrawSample(d, host, apart)
    local F = feed()
    if not (F and type(F.SAMPLE) == "table" and fn(F, "SampleEntry") and fn(F, "CoinIcon")) then return nil end
    local shown, most, wide, y = {}, setting("lootFeedMax") or F.MAX, 1, 0
    for i, given in ipairs(F.SAMPLE) do
        local row = d[i] or sampleRow(host, F)
        d[i] = row
        row:SetShown(i <= most)
        if i <= most then
            row.entry = F.SampleEntry(given)
            layRow(row, F)
            shown[#shown + 1] = row
            wide = math.max(wide, row:GetWidth())
        end
    end

    -- The newest stands where the feed grows from.

    local down, side = setting("lootFeedGrow") == "down", Loot.Flipped() and "TOPLEFT" or "TOPRIGHT"
    for i = 1, #shown do
        local row = shown[down and i or #shown + 1 - i]
        row:ClearAllPoints()
        row:SetPoint(side, host, side, 0, -y)
        y = y + F.ROW_H + apart
    end
    return shown, wide, y - apart
end
end

-- == The flight timer (internal: QoL ns.Flight Update, Refresh, LINE, PAD_X, its frame's pieces; core Style.InkText) ==

do
local Flight = {}
Daylight.Flight = Flight

local PIECES = { "box", "over", "label", "name", "bar", "start", "finish", "stops", "spark", "head", "from", "time", "leave" }

local function timer()
    if not Daylight.Fit.Ok("flight") then return nil end
    local m = moduleNs("QoL")
    local F = m and m.Flight
    return type(F) == "table" and F or nil
end

function Flight.Available() return timer() ~= nil end

-- Whether Daylight UI times flights on this game, its module on or off: on retail since 3.5.2, when its QoL lists the timer
-- with the features it starts.
function Flight.Here()
    if not Daylight.Retail() then return true end
    local mod = call(fn(DUI, "GetModule"), DUI, "QoL")
    local q = type(mod) == "table" and mod.ns
    for _, feature in ipairs(type(q) == "table" and q.features or {}) do if feature == q.Flight then return true end end
    return false
end

-- The timer's frame, or nil until Daylight UI made it.
function Flight.Frame()
    local holder = timer() and rawget(_G, "DaylightUIFlightTimer")
    local f = holder and holder.f
    if type(f) ~= "table" then return nil end
    for _, key in ipairs(PIECES) do
        if type(f[key]) ~= "table" then
            Daylight.Fit.Break("flight")
            return nil
        end
    end
    return f
end

function Flight.Title() return DUI.L["Flying to"] end
function Flight.PadX() return timer().PAD_X end
function Flight.Line() return timer().LINE end

-- Whether the player picked a font for the timer alone.
function Flight.OwnFont()
    local v = Daylight.Setting("QoL", "flightFont")
    return type(v) == "string" and v ~= "general"
end

-- The timer h of its units tall, and its handle with it.
function Flight.Size(h)
    local f = Flight.Frame()
    f:SetHeight(h)
    f:GetParent():SetHeight(h)
end

-- Calls drawn() after Daylight UI fills or lays out the timer. True once it is watched.
function Flight.Watch(drawn)
    local F = timer()
    if not (F and fn(ns.me, "Hook")) then return false end
    local heard = Daylight.Fit.Heard("flight", function() drawn() end)
    if quietly(ns.me.Hook, F, "Update", heard) == nil then return false end

    -- The test and unlock modes call the function Daylight UI had first.

    for _, event in ipairs({ "TestModeChanged", "TestPartChanged", "UnlockChanged" }) do call(fn(DUI, "On"), event, heard) end
    return true
end

-- Daylight UI lays out and colors the timer as its own again.
function Flight.Redraw()
    local f, F = Flight.Frame(), timer()
    if not f then return end
    call(DUI.Style.InkText, f.name, "TITLE")
    call(DUI.Style.InkText, f.from, "LABEL")
    local ok, mod = Daylight.Guarded(DUI.GetModule, DUI, "QoL")
    if ok and mod and mod.db then call(F.Refresh, mod) end
end

-- == Its sample, for the settings' preview ==

Flight.MOVER = "qol.flight"

-- The timer's pieces under host, on frames of PenUltimate UI's. Nil when Daylight UI's cannot be read.
function Flight.NewSample(host)
    local F, S = timer(), DUI.Style
    if not (F and type(F.SAMPLE) == "table" and type(F.SAMPLE.stops) == "table" and fn(F, "FormatTime")) then return nil end
    local f = CreateFrame("Frame", nil, host)
    f:SetPoint("TOPLEFT", host, "TOPLEFT", F.PAD_X, -F.PAD_Y)
    f.box, f.over, f.bar, f.stops = CreateFrame("Frame", nil, f), CreateFrame("Frame", nil, f), CreateFrame("StatusBar", nil, f), {}
    f.box:SetPoint("TOPLEFT", f, "TOPLEFT", -F.PAD_X, F.PAD_Y)
    f.box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", F.PAD_X, -F.PAD_Y)
    f.box:SetFrameLevel(f:GetFrameLevel())
    f.bar:SetFrameLevel(f:GetFrameLevel() + 4)
    f.bar:SetMinMaxValues(0, 1)
    f.over:SetFrameLevel(f:GetFrameLevel() + 8)
    f.over:SetAllPoints(f)
    for key, side in pairs({ label = "LEFT", name = "LEFT", from = "LEFT", time = "RIGHT" }) do
        f[key] = S.Text(f.over, S.SIZE.small, side, F.FONT)
        f[key]:SetWordWrap(false)
    end
    for i in ipairs(F.SAMPLE.stops) do f.stops[i] = ns.Render.Solid(f.over, "OVERLAY") end
    return f
end

-- Fills sample f with Daylight UI's own made-up flight, in the sizes and with the pieces the player's settings give the timer.
function Flight.FillSample(f)
    local F, S = timer(), DUI.Style
    local function setting(key) return Daylight.Setting("QoL", key) end
    local function size(key, own) return tonumber(setting(key)) or own end
    local flown, wide = F.SAMPLE, size("flightWidth", F.WIDTH)
    local p, line, back = flown.elapsed / flown.total, setting("flightLine") ~= false, setting("flightBack") ~= false
    f:SetWidth(wide)
    S.SetTextSize(f.label, size("flightTextSize", S.SIZE.small))
    S.SetTextSize(f.name, size("flightNameSize", F.NAME))
    S.SetTextSize(f.from, size("flightTextSize", S.SIZE.small))
    S.SetTextSize(f.time, size("flightTimeSize", S.SIZE.head))
    f.name:SetText(flown.name)
    f.from:SetText(flown.from)
    f.time:SetText(F.FormatTime(flown.total - flown.elapsed))
    call(S.InkText, f.time, "pop")
    f.label:SetShown(setting("flightLabel") ~= false)
    f.from:SetShown(setting("flightFrom") ~= false)
    f.time:SetShown(setting("flightTime") ~= false)
    f.bar:SetShown(line)
    f.bar:SetValue(p)
    for i, at in ipairs(flown.stops) do
        f.stops[i]:ClearAllPoints()
        f.stops[i]:SetPoint("CENTER", f.bar, "LEFT", at * wide, 0)
        f.stops[i]:SetShown(line and setting("flightStops") ~= false)
    end
    return call(S.Shell, f.box, { look = { "QoL", "flightFrame" }, noBackground = not back, noBevel = not back })
end

-- The room round the timer inside its box, across and down.
function Flight.Pad() return timer().PAD_X, timer().PAD_Y end
end

-- == Retail's talking head (internal: Skins ns.TalkingHead Layout, Paint, SetName, Line, Refresh, LINE, SIZES, SMALL, its frames' pieces; core
-- Style.GetShell, SetTextFont) ==

do
local Head = {}
Daylight.Head = Head

local PIECES = { "panel", "tab", "shade", "bar", "words", "text", "name", "count", "glow", "pips", "d" }

local function source()
    if not Daylight.Retail() or not Daylight.Fit.Ok("banner.head") then return nil end
    local m = moduleNs("Skins")
    local H = m and m.TalkingHead
    return type(H) == "table" and H or nil
end

function Head.Available() return source() ~= nil end

-- Whether f, one of its frames, has every piece the look reads.
local function whole(f)
    for _, key in ipairs(PIECES) do if type(f[key]) ~= "table" then return false end end
    return type(f.tall) == "number"
end

-- The live one, its fading copy and the test mode's sample, those that are made.
function Head.Frames()
    local H, out = source(), {}
    for _, key in ipairs({ "frame", "ghost", "sample" }) do
        local f = H and H[key]
        if type(f) == "table" and whole(f) then out[#out + 1] = f end
    end
    return out
end

function Head.Live() return source() and source().frame or nil end

-- Whether the player picked the small version.
function Head.Small() return Daylight.Setting("Skins", "talkingHeadSize") == "small" end

-- Its numbers in the version the player picked.
function Head.Numbers()
    local H = source()
    return H and (Head.Small() and H.SMALL or H) or nil
end

-- The voice line's height and the words' sizes, largest first, in the normal and the small version: nil gives Daylight UI's back. It lays
-- itself out again.
local own
function Head.Lay(line, small, sizes)
    local H = source()
    if not H then return end
    own = own or { H.LINE, H.SMALL.LINE, H.SIZES, H.SMALL.SIZES }
    H.LINE, H.SMALL.LINE = line or own[1], small or own[2]
    H.SIZES, H.SMALL.SIZES = sizes or own[3], sizes or own[4]
    if not H.frame then return end
    H.frame.d = nil                                 -- Refresh lays out again only for other numbers than these
    call(H.Refresh)
end

-- Daylight UI's own boxes of f at opacity a.
function Head.Boxes(f, a)
    for _, host in ipairs({ f.panel, f.tab }) do
        local s = call(DUI.Style.GetShell, host)
        if s then s:SetAlpha(a) end
    end
end

-- The words' font file, nil for Daylight UI's own.
function Head.Face(f, file) call(fn(DUI.Style, "SetTextFont"), f.text, file) end

-- Whether frame is the bar or the tab of one of them.
function Head.Owns(frame)
    for _, f in ipairs(Head.Frames()) do if f.panel == frame or f.tab == frame then return true end end
    return false
end

-- Calls laid(f) after Daylight UI laid out one of them, and drawn(f) after it painted one, named its speaker or started a line. True once watched.
function Head.Watch(laid, drawn)
    local H = source()
    if not (H and fn(ns.me, "Hook")) then return false end
    local function hear(name, cb)
        return quietly(ns.me.Hook, H, name, Daylight.Fit.Heard("banner.head", function(f)
            f = f or H.frame
            if type(f) == "table" and whole(f) then cb(f) end
        end)) ~= nil
    end
    return hear("Layout", laid) and hear("Paint", drawn) and hear("SetName", drawn) and hear("Line", drawn)
end
end

-- == Retail's boss timeline (internal: core BossTimeline Live, New, Along, SPAN, HOT_SIZE, its views' methods and pieces; core
-- Style.GetShell, CropIcon) ==

do
local Line = {}
Daylight.Timeline = Line

local METHODS = { "Layout", "Step", "Drop", "Dress", "Samples", "Cfg", "Upright", "At" }
local PIECES = { "frame", "lane", "tint", "ticks", "endGlow", "endLine", "entries", "order" }

local function source()
    if not Daylight.Retail() or not Daylight.Fit.Ok("banner.timeline") then return nil end
    return DUI.BossTimeline
end

function Line.Available() return source() ~= nil end

-- Whether v is a view with every piece and method the look uses.
local function whole(v)
    if type(v) ~= "table" then return false end
    for _, key in ipairs(PIECES) do if type(v[key]) ~= "table" then return false end end
    for _, key in ipairs(METHODS) do if type(v[key]) ~= "function" then return false end end
    return type(v.length) == "number" and type(v.thick) == "number"
end

-- The timeline on the screen, or nil until Daylight UI made it.
function Line.View()
    local v = source() and call(source().Live)
    return whole(v) and v or nil
end

-- How far along a track length long an ability due in seconds stands.
function Line.Along(length, seconds) return call(DUI.BossTimeline.Along, length, seconds) or 0 end
function Line.HotSize() return DUI.BossTimeline.HOT_SIZE end

-- Whether ability e waits at the track's far end: later than the track reaches, or its time is hidden.
function Line.Far(e)
    if issecretvalue and issecretvalue(e.raw) then return true end
    return e.now > DUI.BossTimeline.SPAN
end

function Line.Shell(v, a)
    local s = call(DUI.Style.GetShell, v.lane)
    if s then s:SetAlpha(a) end
end

function Line.Crop(t) call(DUI.Style.CropIcon, t) end
function Line.Redraw(v) call(v.Layout, v) end

-- A view under host with Daylight UI's samples, held still.
function Line.Sample(host)
    local v = source() and call(source().New, host)
    if not whole(v) then return nil end
    call(v.Samples, v, true)
    return v
end

-- Calls each function of by, named for a method, after that method ran on any view, with its arguments. True once watched. The views' methods
-- are a table API hooks do not reach.
function Line.Watch(by)
    local v = Line.View()
    local kind = v and getmetatable(v).__index
    if type(kind) ~= "table" then return false end
    for name, cb in pairs(by) do
        local heard = Daylight.Fit.Heard("banner.timeline", cb)
        hooksecurefunc(kind, name, function(...) Daylight.Run(heard, ...) end)
    end
    return true
end
end

-- == The combat text (public me.Override, API.GetSetting; internal: the paths of its message kinds, sct.kinds.<kind>.on) ==

do
local CT = {}
Daylight.CombatText = CT

-- Daylight UI's kinds that show what PenUltimate UI's text does. Its other ones (procs, warnings, power) go on.
local KINDS = { "hit", "spell", "avoid", "reduce", "heal", "hot" }
local held

-- Turns those kinds off while PenUltimate UI shows them, or gives them back.
function CT.Hold(on)
    if on == (held ~= nil) then return end
    if not on then
        Daylight.Release(held)
        held = nil
        return
    end
    local values = {}
    for _, kind in ipairs(KINDS) do values["sct.kinds." .. kind .. ".on"] = false end
    held = call(fn(ns.me, "Override"), "general", values)
end

-- Paints every line Daylight UI's combat text shows, and its low health and mana warnings, after its own paint (public me.Paint
-- "combattext", no claim). Returns a handle for Off, or nil.
function CT.Paint(paint) return quietly(fn(ns.me, "Paint"), "combattext", paint, { owns = {} }) end
function CT.Off(handle) call(fn(API, "Off"), handle) end

-- What Daylight UI still says in its stream id while PenUltimate UI shows those kinds, in its order (internal: CombatText.KIND_ORDER, KINDS.<kind>.label):
-- its kinds, and the name of each.
function CT.Kinds(id)
    local own, kinds, names, T = {}, {}, {}, DUI.CombatText
    for _, kind in ipairs(held and KINDS or {}) do own[kind] = true end
    for _, kind in ipairs(type(T) == "table" and T.KIND_ORDER or {}) do
        local at = "sct.kinds." .. kind
        if not own[kind] and Daylight.Setting("general", at .. ".on") == true and Daylight.Setting("general", at .. ".stream") == id then
            kinds[#kinds + 1] = kind
            names[#names + 1] = call(DUI.Options and DUI.Options.Text, T.KINDS[kind].label) or T.KINDS[kind].label
        end
    end
    return kinds, names
end

function CT.Says(id) return CT.Kinds(id)[1] ~= nil end

-- A sample of what Daylight UI's combat text still says, drawn by its own code on frame root (internal: CombatText.NewStage, Show, MESSAGES,
-- its stage's streams, their live lines and Clear). Nil without those. anchors: stream id -> the frame its lines come at. Next() says the next
-- one the player has on, and is true as it starts over; nil when all are off. Up(id): how many lines the stream has up. Clear() takes all away.
local SAYS = { { "SPELL_ACTIVE", "Overpower" }, { "ABSORB_ADDED", "", 860 }, { "SPELL_CAST", "Maelstrom Ready!" }, { "DAMAGE", 412 },
    { "HEAL", "", 918 }, { "INTERRUPT" }, { "DAMAGE_CRIT", 1386 }, { "ENERGIZE", 25 }, { "SPELL_DAMAGE", 684 }, { "DODGE" },
    { "PERIODIC_HEAL", "", 240 }, { "SPELL_AURA_START", "Battle Shout" }, { "HEAL_CRIT", "", 2140 }, { "SPELL_AURA_START_HARMFUL", "Rend" },
    { "BLOCK" }, { "PERIODIC_ENERGIZE", 15 }, { "ENTERING_COMBAT" }, { "HONOR_GAINED", 12 } }

local samples = setmetatable({}, { __mode = "k" })     -- a sample's root -> its stage
function CT.NewSample(root)
    local T = DUI.CombatText
    if not (type(T) == "table" and fn(T, "NewStage") and fn(T, "Show") and type(T.MESSAGES) == "table") then return nil end
    local stage = call(T.NewStage, root, {})
    if type(stage) ~= "table" or type(stage.streams) ~= "table" or not fn(stage, "Clear") then return nil end
    samples[root] = stage
    local s, n = { anchors = {} }, 0
    for id, one in pairs(stage.streams) do s.anchors[id] = one.anchor end
    function s.Next()
        local over = false
        for _ = 1, #SAYS do
            n = n % #SAYS + 1
            over = over or n == 1
            local m = SAYS[n]
            if Daylight.Setting("general", "sct.kinds." .. (T.MESSAGES[m[1]] or "other") .. ".on") == true and call(T.Show, stage, m[1], m[2], m[3]) then return over end
        end
        return nil
    end
    function s.Up(id) return #(stage.streams[id].live or {}) end
    function s.Clear() call(stage.Clear, stage) end
    return s
end

-- A line of the live combat text (internal: CombatText.Stage, Show, its stage's streams, their live lines, and spare). SayReady says that an
-- ability is ready and returns its line. EndLine(line, s) has one go within s seconds. Drop(key) takes the line of frame key away, and is
-- true if it was a live one.
local function live()
    local T = DUI.CombatText
    return type(T) == "table" and call(fn(T, "Stage")) or nil
end

local saying = false
function CT.SayReady(words)
    local stage = live()
    if not stage then return nil end
    saying = true
    local line = call(fn(DUI.CombatText, "Show"), stage, "SPELL_ACTIVE", words)
    saying = false
    return line
end

function CT.Saying() return saying end

function CT.EndLine(line, s)
    if type(line.life) == "number" and type(line.t) == "number" then line.life = math.min(line.life, line.t + s) end
end

-- Runs told(line, stream) after a line that names a spell the game calls out, such as "Maelstrom Ready!", live or in a sample. Paint has it as one of
-- its other messages, so the message's own name tells it apart (internal: Show, its message SPELL_CAST, a line's apiKind and apiStream).
function CT.OnCast(told)
    local T = DUI.CombatText
    if not (type(T) == "table" and fn(T, "Show")) then return end
    hooksecurefunc(T, "Show", function(stage, message)
        if message ~= "SPELL_CAST" or type(stage) ~= "table" then return end
        local one = stage.streams[Daylight.Setting("general", "sct.kinds.other.stream")]
        local line = one and one.live[#one.live]
        if line and line.apiKind == "other" then Daylight.Run(told, line, line.apiStream) end
    end)
end

-- Whether key is the frame of a line of the live text, not of a sample.
function CT.Live(key)
    local stage = live()
    return stage ~= nil and key:GetParent() == stage.root
end

-- Has the line of frame key, live or a sample's, stand room units high among the others and not swell in Daylight UI's way (internal: a line's
-- room and pop).
function CT.Room(key, text, room)
    for _, stage in ipairs({ live() or false, samples[key:GetParent()] or false }) do
        for _, one in pairs(stage and stage.streams or {}) do
            for _, line in ipairs(one.live) do
                if line.frame == key then line.room, line.pop = room, nil end
            end
        end
    end
    text:SetTextScale(1)
end

function CT.Drop(key)
    local stage = live()
    for _, one in pairs(stage and stage.streams or {}) do
        for i, line in ipairs(one.live) do
            if line.frame == key then
                key:Hide()
                table.remove(one.live, i)
                stage.spare[#stage.spare + 1] = line
                return true
            end
        end
    end
    return false
end

local function stream(id, key) return Daylight.Setting("general", "sct.streams." .. id .. "." .. key) end

-- The size in units and the seconds of a line of stream id, by the player's settings (internal: Lines.lua's sizeOf and its longer
-- critical), or nil.
function CT.Line(id, crit)
    local size, lasts = stream(id, crit and "critSize" or "size"), stream(id, "life")
    if type(size) ~= "number" or type(lasts) ~= "number" then return nil end
    return size * (tonumber(Daylight.Setting("general", "fontScale")) or 1), lasts * (crit and 1.15 or 1)
end

-- How far the lines of stream id reach from its place: left, right, down and up, in units, for texts letters long that come every s
-- (internal: Lines.lua's offset, GAP and makeRoom, and which way each stream leans). burst: what a ready ability's burst has more, in letter
-- heights: high, how far past its words at a side, and how many times as wide those are.
local LEANS = { slant = 0.34, arc = 0.7, fountain = 0.55 }
local SIDE = { hits = -1, heals = 1, notes = 0 }
local LETTER, GAP = 0.5, 4              -- a letter's width in letter heights, and the room between two lines
function CT.Reach(id, letters, every, moves, burst)
    local size, lasts = CT.Line(id, false)
    local big, long = CT.Line(id, true)
    if not (size and big) then return 0, 0, 0, 0 end
    local motion, far = moves and stream(id, "motion") or "stack", tonumber(stream(id, "dist")) or 0
    local tall = math.max(size, big)
    local high = burst and burst.high * tall or tall
    if motion == "stack" then far = 0 end
    local rows = math.min(tonumber(stream(id, "lines")) or 1, math.ceil(math.max(lasts, long) / every))
    local way = math.max(far, (rows - 1) * (size + GAP) + math.min(rows - 1, 1) * (high - tall)) + high / 2
    local lean, wide, side, align = far * (LEANS[motion] or 0), letters * LETTER * tall * (burst and burst.wide or 1) + (burst and 2 * burst.side * tall or 0), SIDE[id], stream(id, "align")
    local both = side == 0 or motion == "fountain"
    local left = (align == "RIGHT" and wide or align == "LEFT" and 0 or wide / 2) + ((both or side < 0) and lean or 0)
    local right = (align == "LEFT" and wide or align == "RIGHT" and 0 or wide / 2) + ((both or side > 0) and lean or 0)
    if motion == "fall" then return left, right, way, high / 2 end
    return left, right, high / 2, way
end

-- A sample of the game's own numbers over an enemy, as Daylight UI draws it for its page (DamageText.lua Sample), without the box it hangs
-- them on. Its frame, and lay(), which draws it as it is set now: how far it reaches to a side and up from where the numbers start, and
-- how high that is over the frame's foot, in units. Nil without it.
function CT.NewGameSample(parent)
    local frame, lay = Daylight.Rows.Sample("damage", parent, 200, 120)
    if not frame then return nil end
    local box = frame:GetChildren()
    if box then box:SetAlpha(0) end
    return frame, function()
        lay()
        local function set(key) return tonumber(Daylight.Setting("general", "damage." .. key)) or 1 end
        local big = 18 * 1.4 * set("size")
        return 65 * set("spread") + 6 + 2.6 * big / 2, 72 + 8 * set("height") + big, 32
    end
end

-- Gives text fs of such a line Daylight UI's own font back (internal: core GameFonts.CombatTextWanted, Style.FONT). It writes its color and
-- shadow itself at each line.
function CT.TheirLetters(fs, id, crit)
    local size, file = CT.Line(id, crit), call(fn(DUI.GameFonts, "CombatTextWanted")) or DUI.Style.FONT
    if size and type(file) == "string" then ns.Render.FontFace(fs, file, size, Daylight.Setting("general", "sct.outline")) end
end

-- The game's own numbers over what you and your pet hit, and what each switch said before PenUltimate UI set it. They are given back at
-- logout, so nothing of PenUltimate UI's stays in the game's settings.
local NUMBERS = { "floatingCombatTextCombatDamage_v2", "floatingCombatTextPetMeleeDamage_v2", "floatingCombatTextPetSpellDamage_v2" }
local was = {}

-- Sets those numbers to value, "0" or "1", or gives them back for nil. Out of a fight.
function CT.Numbers(value)
    if not C_CVar then return end
    for _, name in ipairs(NUMBERS) do
        local now = C_CVar.GetCVar(name)
        if now ~= nil then
            if value then was[name] = was[name] or now end
            local want = value or was[name]
            if want and want ~= now then C_CVar.SetCVar(name, want) end
            if not value then was[name] = nil end
        end
    end
end

-- Glowey's Essentials' Nameplate Damage: nil while it is off or not there, else what it shows { hurt, heal } beside your hits. It shows
-- neither while Daylight UI's combat text is on, which its "Turn Off Daylight UI's Combat Text" decides (NameplateText.lua OnSelf).
local ESSENTIALS, KEY = "DaylightEssentials", "plateText."
function CT.Essentials()
    if not C_AddOns.IsAddOnLoaded(ESSENTIALS) or Daylight.Setting(ESSENTIALS, KEY .. "enabled") ~= true then return nil end
    local you = Daylight.Setting(ESSENTIALS, KEY .. "replace") ~= false or Daylight.Setting("general", "sct.enabled") ~= true
    return { hurt = you and Daylight.Setting(ESSENTIALS, KEY .. "selfDamage") ~= false,
        heal = you and Daylight.Setting(ESSENTIALS, KEY .. "selfHeal") ~= false }
end

-- Runs heard() when a setting of its Nameplate Damage changes, or whether Daylight UI's combat text is on.
function CT.OnEssentials(heard)
    ns.me.On("SettingChanged", function(scope, path)
        local its = scope == ESSENTIALS and type(path) == "string" and path:find(KEY, 1, true) == 1
        if its or scope == "general" and path == "sct.enabled" then heard() end
    end)
end

-- Other addons that draw combat text and are on. Their settings are theirs, so PenUltimate UI only names them.
local OTHERS = { "NameplateSCT", "MikScrollingBattleText", "xCT_Plus", "Parrot" }
function CT.Others()
    local out = {}
    for _, name in ipairs(OTHERS) do
        if C_AddOns.IsAddOnLoaded(name) then out[#out + 1] = ns.Style.PlainText(C_AddOns.GetAddOnMetadata(name, "Title") or name) end
    end
    return out
end
end

-- == The AFK screen (internal: QoL ns.Afk Show, Read, Tick, ShowFact, Preview, Stage, HINT, p, up, its screen's pieces) ==

do
local Afk = {}
Daylight.Afk = Afk
Afk.MOVER = "qol.afk"

local function source()
    if not Daylight.Fit.Ok("afk") then return nil end
    local m = moduleNs("QoL")
    local A = m and m.Afk
    return type(A) == "table" and A or nil
end

function Afk.Available() return source() ~= nil end

-- Daylight UI's screen, or nil until it made it. It takes the keys and clicks that end it, and has its own opacity while the UI is gone.
function Afk.Frame()
    local s = source() and rawget(_G, "DaylightUIAfkScreen")
    if type(s) ~= "table" then return nil end
    local p = s.panel
    if s.dim and s.model and s.hint and type(p) == "table" and p.away and p.awayTime and p.clock and type(p.fact) == "table" and p.fact.head and p.fact.line then
        return s
    end
    Daylight.Fit.Break("afk")
    return nil
end

function Afk.Up() return source() ~= nil and source().up == true end

-- How far the screen has come up, 0 to 1.
function Afk.Share()
    local A = source()
    return A and type(A.p) == "number" and A.p or 0
end

-- What the screen says: { name, sub, guild, rows = { { label, value } }, hint }. Daylight UI leaves out what the client hides.
function Afk.Read()
    local A = source()
    local info = A and call(A.Read)
    if type(info) ~= "table" then return nil end
    return { name = info.name or "", sub = info.sub or "", guild = info.guild, rows = info.rows or {}, hint = A.HINT }
end

-- The time away and the time of day, as Daylight UI last wrote them.
function Afk.Times()
    local s = Afk.Frame()
    if not s then return "", "" end
    return s.panel.awayTime.shown or "", s.panel.clock.shown or ""
end

-- The fact it shows now, its heading and line, and how far that has faded in; nil without one.
function Afk.Fact()
    local s = Afk.Frame()
    local f = s and s.panel.fact
    if not (f and f.key and f:IsShown()) then return nil end
    return f.head:GetText() or "", f.line:GetText() or "", f:GetAlpha()
end

-- How far right and up, in UIParent's units, the player moved the screen's card in unlock mode.
function Afk.Moved()
    local stage = rawget(_G, "DaylightUIAfkStage")
    if type(stage) ~= "table" then return 0, 0 end
    local left, bottom, high = stage:GetLeft(), stage:GetBottom(), stage:GetHeight()
    if not (left and bottom) then return 0, 0 end
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    return left - W / 2 - H * 0.02, bottom + high / 2 - H / 2
end

-- Calls shown() as the screen comes up, and told() when a time or a fact on it changes. True once it is watched.
function Afk.Watch(shown, told)
    local A = source()
    if not (A and fn(ns.me, "Hook")) then return false end
    if quietly(ns.me.Hook, A, "Show", Daylight.Fit.Heard("afk", function() shown() end)) == nil then return false end
    for _, name in ipairs({ "Tick", "ShowFact" }) do quietly(ns.me.Hook, A, name, Daylight.Fit.Heard("afk", function() told() end)) end
    return true
end

-- Shows the screen without being away, as /dui afk does. Any key ends it.
function Afk.Try()
    local A = source()
    if A then call(A.Preview) end
end
end

-- Each strip of texts and its stretch of the accent (DataBar.lua strip).
local STRIPS = { { "left", 0, 0.42 }, { "center", 0.5, 0.5 }, { "right", 0.58, 1 } }

-- A texture on parent for one flat color, as Daylight UI makes its own (SetColorTexture).
local function flat(parent)
    local t = ns.Render.Solid(parent, "ARTWORK", 0)
    t:SetTexture(nil)
    return t
end

-- Fills strip z with the texts o.keys, not spread yet.
local function strip(z, o)
    local DT, S, n = o.DT, DUI.Style, #o.keys
    local function ink(i)
        if o.own then return o.own[1], o.own[2], o.own[3] end
        if o.c.numberColor == "class" then return S.ClassTextColor(o.token) end
        return o.ink({ ink = o.c.numberColor, inkCustom = o.c.numberCustom, spot = o.from + (o.to - o.from) * (n > 1 and (i - 1) / (n - 1) or 0.5) })
    end
    local texts = composed(DT, o.token, n, function(i) return o.keys[i] end, ink)
    for i, key in ipairs(o.keys) do
        local s, t = z.slots[i], DT.TEXTS[key]
        if not s then
            s = CreateFrame("Frame", nil, z)
            s.text = S.Text(s, o.size, "CENTER", o.font)
            s.text:SetWordWrap(false)
            s.icon = ns.Render.Solid(s, "ARTWORK", 0)
            s.icon:SetPoint("RIGHT", s.text, "LEFT", -DT.ICON_GAP, 0)
            z.slots[i], z.seps[i] = s, flat(z)
        end
        s.key = key
        S.SetTextSize(s.text, o.size)
        ns.Render.ColorFill(z.seps[i], DT.SEP, DT.SEP[4])
        s.words, s.short = texts[i][o.labels and 1 or 2], texts[i][2]

        -- The icon and the text stand in the slot's middle together.

        local file, coords, tint
        if t.iconOf then file, coords, tint = call(t.iconOf) else file = DUI.MEDIA .. "ui-data-" .. (t.icon or key) .. ".png" end
        local on, px = o.c.icons == true and not t.ownIcon and file ~= nil, o.size + DT.ICON_UP
        s.iconW = on and px + DT.ICON_GAP or 0
        s.text:ClearAllPoints()
        s.text:SetPoint("CENTER", s, "CENTER", s.iconW / 2, 0)
        s.icon:SetShown(on)
        if on then
            s.icon:SetSize(px, px)
            s.icon:SetTexture(file)
            ns.Render.WholeIcon(s.icon)
            if type(coords) == "table" then s.icon:SetTexCoord(unpack(coords)) end
            ns.Render.Tint(s.icon, not t.iconOf and { ink(i) } or tint or ns.Style.TINT_WHITE)
        end
    end
    z.count, z.least = n, tonumber(DT.MIN_GAP) or 8
end

-- The bar's frames and textures on host, as DataBar.lua Build makes them, without its hover light.
local function makeSample(d, host, B)
    local S = DUI.Style
    local body = CreateFrame("Frame", nil, host)
    body:SetPoint("TOPLEFT", host, "TOPLEFT")
    body:SetFrameLevel(host:GetFrameLevel() + 2)
    local tab = CreateFrame("Frame", nil, body)
    tab:SetFrameLevel(body:GetFrameLevel() + 1)
    tab:SetPoint("TOP", body, "TOP")
    tab:SetPoint("BOTTOM", body, "BOTTOM")
    S.Shell(body, { look = B.LOOK })
    S.Shell(tab, { noBorder = true, noBevel = true, noBackground = true, shadowAlpha = 0 })
    d.line, tab.fill = ns.Render.Solid(body, "OVERLAY", 0), flat(tab)
    ns.Render.ColorFill(tab.fill, ns.Style.TINT_WHITE)
    d.line:SetPoint("TOPLEFT", body, "TOPLEFT")
    d.line:SetPoint("TOPRIGHT", body, "TOPRIGHT")
    tab.fill:SetAllPoints(tab)
    S.Slant(body, "both", B.TAB_CUT)
    S.Slant(tab, "both", B.TAB_CUT)
    S.Clip(body, d.line, "outer")
    S.Clip(tab, tab.fill, "outer")
    d.zones = {}
    for i = 1, #STRIPS do
        local z = CreateFrame("Frame", nil, body)
        z:SetFrameLevel(body:GetFrameLevel() + 3)
        z.slots, z.seps = {}, {}
        d.zones[i] = z
    end
    d.zones[1]:SetPoint("LEFT", body, "LEFT", B.INSET, 0)
    d.zones[2]:SetPoint("CENTER", tab, "CENTER")
    d.zones[3]:SetPoint("RIGHT", body, "RIGHT", -B.INSET, 0)
    d.body, d.tab = body, tab
end

-- Draws the bar at its settings with sample texts on frame host, for a player of class token, as DataBar.lua Apply and
-- Zones lay it. d: what an earlier draw made: body, line (Daylight UI's accent line), tab with its fill, and zones, the three strips. A strip's
-- first count slots are not spread yet (Minimap.lua MM.SpreadSample): wide is its width, least the room between two, seps its dividers. Returns
-- the bar's shape and the body's shell, or nil. own: a color for the numbers in place of the picked one.
function DataBar.DrawSample(d, host, token, own)
    local B, m, c = dataBar()
    local shape = B and fn(m.Panel, "Look") and DataBar.Shape()
    if not shape then return nil end
    local DT, S = m.DataTexts, DUI.Style
    local drawn = Daylight.Privately(host, token, function()
        if not d.body then makeSample(d, host, B) end
        local ends, under = S.EndsOf(c.angled == true, c.flipLeft, c.angledRight ~= false, c.flipRight)
        local cut, middle = B.Cut(c), DT.TEXTS[c.center] ~= nil
        local tabW = middle and B.TAB_W or 0
        d.body:SetSize(shape.wide, shape.high)
        d.tab:SetWidth(math.max(1, tabW))
        d.tab:SetShown(middle)
        m.Panel.Look(d.body, B.LOOK)
        S.Slant(d.body, ends, ends and cut or 0, nil, under)
        S.Slant(d.tab, "both", cut, nil, select(2, S.EndsOf(true, c.flipLeft, true, c.flipRight)))
        S.LayoutShell(S.GetShell(d.body))
        S.LayoutShell(S.GetShell(d.tab))
        S.PaintAccent(d.tab.fill, B.TAB_ALPHA)
        S.PaintAccent(d.line, B.LINE_ALPHA)
        for i, at in ipairs(STRIPS) do
            local z, center, keys = d.zones[i], at[1] == "center", {}
            for k = 1, center and 1 or B.SIDE do
                local key = c[center and "center" or at[1] .. k]
                if DT.TEXTS[key] then keys[#keys + 1] = key end
            end
            z.wide = math.max(1, center and tabW - 2 * cut or (shape.wide - tabW) / 2 - 2 * B.INSET)
            z:SetSize(z.wide, shape.high)
            strip(z, { DT = DT, c = c, own = own, keys = keys, token = token, from = at[2], to = at[3], ink = DT.Ink, font = m.MEDIA.font,
                size = c.textSize + (center and B.CLOCK_UP or 0), labels = not center and c.labels == true })
        end
    end)
    if not drawn then return nil end
    return shape, S.GetShell(d.body)
end
end

-- The scale Daylight UI's info panel, and the map with it, has on the screen.
function Daylight.Minimap.PanelScale()
    local M = type(DUI) == "table" and DUI.Movers
    return fn(M, "Scale") and call(M.Scale, "infopanel") or 1
end

-- The shells that draw the box round the map: the public "infopanel" parts body, meterBox and
-- dataBox (API.Parts on GetMoverFrame("infopanel")), and the fold tab's shell through internal
-- Style.GetShell. name -> shell frame.
Daylight.Minimap.SHELLS = { "body", "meterBox", "dataBox", "arrow" }

function Daylight.Minimap.Shells()
    local holder = call(fn(API, "GetMoverFrame"), "infopanel")
    local parts = holder and call(fn(API, "Parts"), holder)
    if type(parts) ~= "table" then return {} end
    local S = type(DUI.Style) == "table" and DUI.Style or nil
    local out = {}
    for _, name in ipairs(Daylight.Minimap.SHELLS) do
        local f = parts[name]
        if name == "arrow" then f = f and fn(S, "GetShell") and call(S.GetShell, f) or nil end
        if type(f) == "table" and fn(f, "Hide") and fn(f, "HookScript") then out[name] = f end
    end
    return out
end

-- Calls cb(glyph, case) after Daylight UI colors the envelope it shows on the map for new mail (internal InfoPanel Minimap.PaintMail, on
-- Minimap.mail.glyph in Minimap.mail.case, which it fades). PaintMail() has Daylight UI color it again now.
function Daylight.Minimap.MailMap()
    local mod = infoPanel()
    local M = mod and type(mod.ns) == "table" and mod.ns.Minimap
    return fn(M, "PaintMail") and M or nil
end

function Daylight.Minimap.OnMail(cb)
    local M = Daylight.Minimap.MailMap()
    if not (M and fn(ns.me, "Hook")) then return nil end
    return call(ns.me.Hook, M, "PaintMail", function(d)
        if type(d) == "table" and type(d.glyph) == "table" and type(d.case) == "table" then cb(d.glyph, d.case) end
    end)
end

function Daylight.Minimap.PaintMail()
    local M = Daylight.Minimap.MailMap()
    if M and type(M.mail) == "table" then call(M.PaintMail, M.mail) end
end

-- Calls cb(d) after Daylight UI colors what it draws on the game's calendar or tracking button (internal InfoPanel Minimap.PaintButton:
-- d.kind "calendar" or "tracking", d.glyph the day's number or the magnifier, in d.case over the box d.shell, d.lit under the pointer, with
-- its menu open or an invite waiting).
function Daylight.Minimap.OnButton(cb)
    local mod = infoPanel()
    local M = mod and type(mod.ns) == "table" and mod.ns.Minimap
    if not (fn(M, "PaintButton") and fn(ns.me, "Hook")) then return nil end
    return call(ns.me.Hook, M, "PaintButton", function(d)
        if type(d) == "table" and type(d.glyph) == "table" and type(d.case) == "table" then cb(d) end
    end)
end

do

local function drawer()
    local mod = infoPanel()
    local D = mod and type(mod.ns) == "table" and mod.ns.Drawer
    return fn(D, "Layout") and fn(D, "CellOf") and fn(D, "Items") and D or nil
end

-- Calls cb() after Daylight UI lays out, opens or closes the drawer of addon buttons on the map (internal InfoPanel Drawer.Layout, Open, Close).
function Daylight.Minimap.OnDrawer(cb)
    local D = drawer()
    if not (D and fn(ns.me, "Hook")) then return nil end
    local h
    for _, name in ipairs({ "Layout", "Open", "Close" }) do h = fn(D, name) and call(ns.me.Hook, D, name, function() cb() end) or h end
    return h
end

-- That drawer, or nil before Daylight UI has made it (internal InfoPanel Drawer.glyph, strip, more, Items, CellOf): button, the one in the
-- map's corner, with its dots and lit; boxes, the shells round the button, the open drawer and each square in it; items, a { button, icon,
-- cell, menu } for each square, menu the one that opens the game's list of addons.
function Daylight.Minimap.Drawer()
    local D, S = drawer(), DUI.Style
    local g = D and D.glyph
    if not (type(g) == "table" and type(g.dots) == "table" and type(D.strip) == "table" and fn(S, "GetShell")) then return nil end
    local out = { button = g, dots = g.dots, lit = g.lit == true, boxes = {}, items = {} }
    local function box(f)
        local s = call(S.GetShell, f)
        if type(s) == "table" then out.boxes[#out.boxes + 1] = s end
    end
    box(g)
    box(D.strip)
    for _, thing in ipairs(call(D.Items) or {}) do
        local cell = call(D.CellOf, thing)
        if type(cell) == "table" then
            box(cell)
            local menu = thing == D.more
            local b = menu and cell.button or thing
            if type(b) == "table" then
                out.items[#out.items + 1] = { button = b, icon = type(b.icon) == "table" and fn(b.icon, "SetPoint") and b.icon or nil, cell = cell, menu = menu }
            end
        end
    end
    return out
end

end

-- How far that envelope's place is from the map's top left corner, in the map's units (internal Minimap.BUTTON_INSET).
function Daylight.Minimap.MailInset()
    local M = Daylight.Minimap.MailMap()
    return M and tonumber(M.BUTTON_INSET) or 4
end

do

-- The info panel's fade area (Panel.lua 1133), whose fade is at PANEL_FADE in the panel's settings.
local PANEL_AREA, PANEL_FADE = "InfoPanel.panel", "fade"

local function panelHolder()
    local m = moduleNs("InfoPanel")
    local h = m and m.Panel and m.Panel.holder
    return type(h) == "table" and fn(h, "GetAlpha") and h or nil
end

-- Calls cb() after Daylight UI fades its info panel or the map (internal InfoPanel Panel.holder). The map keeps an opacity
-- of its own (Minimap.lua Map.Follow). True once both are followed.
function Daylight.Minimap.OnFade(cb)
    local h, mm = panelHolder(), rawget(_G, "Minimap")
    if not (h and fn(mm, "SetAlpha")) then return false end
    hooksecurefunc(h, "SetAlpha", cb)
    hooksecurefunc(mm, "SetAlpha", cb)
    return true
end

-- The info panel's opacity now.
function Daylight.Minimap.PanelAlpha()
    local h = panelHolder()
    local a = h and h:GetAlpha()
    if type(a) ~= "number" or isSecret(a) then return 1 end
    return a
end

-- The info panel's opacity while nothing fades it.
function Daylight.Minimap.PanelOpacity()
    return Daylight.FadeOpacity(PANEL_FADE, { opacity = Daylight.Setting("InfoPanel", PANEL_FADE .. ".opacity") }, "InfoPanel")
end

-- The mouse is on what stands under the map (on) or left it: the panel comes back for it as for its own texts (internal
-- DUI.Fade.Show).
function Daylight.Minimap.Hover(on)
    call(fn(DUI.Fade, "Show"), PANEL_AREA, addon, on and Daylight.FadeWakes(PANEL_AREA, PANEL_FADE, "InfoPanel"))
end

end

-- The colors Daylight UI warns with in a data text, as "RRGGBB": running low, and nearly out (internal DataTexts WARN, BAD).
function Daylight.Minimap.Warnings()
    local m = moduleNs("InfoPanel")
    local DT, out = m and m.DataTexts, {}
    for _, c in ipairs(type(DT) == "table" and { DT.WARN, DT.BAD } or {}) do
        out[ns.Style.ToHex(c):sub(2)] = true
    end
    return out
end

-- Hosts Daylight UI's data strip on frame (public me.AddDataPanel). True when it took.
function Daylight.Minimap.AddPanel(key, frame, spec)
    return call(fn(ns.me, "AddDataPanel"), key, frame, spec) == true
end

-- Paints every data text slot after Daylight UI's paint (public me.Paint "datatext", no claim).
-- The handle for Daylight.Release, or nil.
function Daylight.Minimap.Paint(painter)
    return call(fn(ns.me, "Paint"), "datatext", painter)
end

-- Stops or starts Daylight UI writing its font, size, outline and shadow on a text (internal
-- Style.HoldFont). False when it is missing.
function Daylight.Minimap.HoldFont(fs, on)
    local S = type(DUI.Style) == "table" and DUI.Style or nil
    if not fn(S, "HoldFont") then return false end
    call(S.HoldFont, fs, on == true)
    return true
end

-- The player's class color as Daylight UI draws it (public API.ClassColor), or nil.
function Daylight.ClassColor(token)
    local r, g, b = call(fn(API, "ClassColor"), token)
    if type(r) ~= "number" then return nil end
    return { r, g, b }
end

-- The color of a player whose class the client hides, a Style.HiddenColor, or nil when it does not
-- (internal Gradients.HiddenClassID, HiddenClassColor; Gradients.lua 398-417). The id and the
-- channels are secret: only their types are read.
function Daylight.HiddenClass(unit)
    local G = DUI.Gradients
    local id = call(fn(G, "HiddenClassID"), unit)
    if type(id) == "nil" then return nil end
    local r, g, b = call(fn(G, "HiddenClassColor"), unit)
    if type(r) == "nil" then return nil end
    return ns.Style.HiddenColor(r, g, b, id)
end

-- Daylight UI's sheet for each class, by token: 4 x 4 cells with only that class's filled, white
-- (internal Gradients.CLASS_IDS, CLASS_SHEET). nil when they are missing. The class ids too.
function Daylight.ClassCells()
    local G = DUI.Gradients
    local ids, sheet = type(G) == "table" and G.CLASS_IDS, type(G) == "table" and G.CLASS_SHEET
    if type(ids) ~= "table" or type(sheet) ~= "string" then return nil end
    local out = {}
    for token, id in pairs(ids) do out[token] = sheet .. id .. ".png" end
    return out, ids
end

-- Mover internals (Movers.lua): the plugin API cannot read a mover's piece scale, reset its
-- spot alone, or save a mover still on its default spot after a resize or drag.
local function movers() return type(DUI) == "table" and type(DUI.Movers) == "table" and DUI.Movers or nil end

-- A PenUltimate UI mover's key without Daylight UI's plugin prefix, as the plugin API takes it.
local function ownKey(key) return type(key) == "string" and key:match("^plugin%.PenUltimateUI%.(.+)$") or nil end

Daylight.Mover = {}

function Daylight.Mover.Save(key)
    local M = movers()
    if fn(M, "Save") and fn(M, "Get") and M.Get(key) then call(M.Save, key, true) end
end

-- Calls f(key) after a mover attached to another frame takes a scale of its own: Daylight UI scales it and fires no
-- FramePlaced (internal Movers.SetPieceScale and Movers.Get(key).suspended, Movers.lua 364-367, 493-502). Returns the
-- hook (public me.Hook) for Daylight.Unhook, or nil.
function Daylight.Mover.OnAttachedScale(f)
    local M = movers()
    if not (ns.me and fn(ns.me, "Hook") and fn(M, "SetPieceScale") and fn(M, "Get")) then return nil end
    return quietly(ns.me.Hook, M, "SetPieceScale", function(key)
        local e = call(M.Get, key)
        if type(e) == "table" and e.suspended then f(key) end
    end)
end

function Daylight.Mover.PieceScale(key)
    local M = movers()
    return fn(M, "PieceScale") and call(M.PieceScale, key) or 1
end

-- Sets a PenUltimate UI mover's piece scale (public me.SetMoverScale, 1.25: Daylight UI's steps
-- and bounds, redrawn at once). One whose frame is not made yet has it saved for when it is.
-- False when it was not set.
function Daylight.Mover.SetPieceScale(key, v)
    local me, own, M = ns.me, ownKey(key), movers()
    if own and fn(M, "Get") and not M.Get(key) then return Daylight.Mover.SaveScale(key, v) end
    return own ~= nil and fn(me, "SetMoverScale") ~= nil and call(me.SetMoverScale, own, v) == true
end

-- Saves a piece scale for a mover not registered yet, as Movers.SetPieceScale saves one (internal
-- DB.General's frameScales in Movers' STEP, MIN and MAX, none for 1, then DB.Keep). The mover takes it
-- when it registers. whole: 1 is saved too, so SavedScale tells the player picked it.
function Daylight.Mover.SaveScale(key, v, whole)
    local M, general = movers(), type(DUI.DB) == "table" and call(fn(DUI.DB, "General"))
    if type(general) ~= "table" or not M or type(v) ~= "number" or v ~= v then return false end
    local step, lo, hi = tonumber(M.STEP), tonumber(M.MIN), tonumber(M.MAX)
    if not (step and lo and hi) then return false end
    v = math.floor(math.max(lo, math.min(hi, v)) / step + 0.5) * step
    if math.abs(v - 1) < 0.001 then v = whole and 1 or nil end
    if type(general.frameScales) ~= "table" then general.frameScales = {} end
    general.frameScales[key] = v
    call(fn(DUI.DB, "Keep"))
    return true
end

-- A mover's saved spot (a CENTER offset from UIParent's center, in its units), or nil when
-- the player never moved it (internal DB.Positions; Movers' store writes { x, y }).
function Daylight.Mover.Saved(key)
    local P = type(DUI.DB) == "table" and fn(DUI.DB, "Positions")
    local positions = P and call(P)
    local pos = type(positions) == "table" and positions[key]
    if type(pos) == "table" and type(pos[1]) == "number" and type(pos[2]) == "number" then return pos[1], pos[2] end
    return nil
end

-- A mover's default spot from Daylight UI's own table (a CENTER offset from UIParent's center,
-- in its units), or nil when it has none (internal Movers.DEFAULTS, Movers.lua:16-22). Movers.Apply
-- puts a frame with no saved spot there before the default its module registered.
function Daylight.Mover.Default(key)
    local M = movers()
    local d = M and type(M.DEFAULTS) == "table" and M.DEFAULTS[key]
    if type(d) == "table" and type(d[1]) == "number" and type(d[2]) == "number" then return d[1], d[2] end
    return nil
end

-- The mover's box over region too, for a frame that draws outside its own bounds: a cap on top
-- of its unlock handle (internal Movers.Handle), skinned and tinted as the handle
-- (Movers.lua makeHandle, PaintLock: public API.Skin at 0.55 and API.PaintAccent at 0.25, or
-- Movers.LOCK_TINT while locked). It is the handle's child, so it shows, fades and hides with
-- it; a press, drag, release or wheel on it runs the handle's own script. The handle keeps the
-- frame's size, so the saved spot stays the frame's center. nil region hides the cap.
--
-- Daylight UI makes and shows a handle only in Movers.Recheck (Movers.lua:2158-2170), which
-- Unlock, SetAreaShown (an unlock area ticked on) and Suspend (a piece back in use) call. A hook
-- after it caps the handle each time, from the region last given. While locked the cap takes
-- no mouse, from the moment Movers.Lock clears Movers.unlocked, through the handle's fade.
local caps, regions = {}, {}
local CAP_SCRIPTS = { "OnMouseDown", "OnMouseUp", "OnDragStart", "OnDragStop", "OnMouseWheel" }
local hooked

-- The cap takes the mouse (and the wheel, where the handle has a wheel script) while unlocked.
local function capMouse(cap, on)
    cap:EnableMouse(on)
    cap:EnableMouseWheel(on and cap.handle:GetScript("OnMouseWheel") ~= nil)
end

local function hookRecheck(M)
    if hooked or not fn(M, "Recheck") or type(hooksecurefunc) ~= "function" then return end
    hooked = true
    hooksecurefunc(M, "Recheck", function(key)
        if regions[key] and M.unlocked == true and not InCombatLockdown() then Daylight.Mover.Cap(key, regions[key]) end
    end)
end

function Daylight.Mover.Cap(key, region)
    local M = movers()
    regions[key] = region or nil
    hookRecheck(M)
    local h = fn(M, "Handle") and call(M.Handle, key)
    local cap = caps[key]
    if cap and cap.handle ~= h then
        cap:Hide()
        cap = nil
    end
    if not (h and region) then
        if cap then cap:Hide() end
        return cap
    end

    -- Locked: the handle fades and hides; the cap only lets go of the mouse. A fight's lock hides
    -- the handle at once (Movers.Lock), so nothing on the cap changes in the fight.

    if M.unlocked ~= true then
        if cap and not InCombatLockdown() then capMouse(cap, false) end
        return cap
    end
    if not cap then
        cap = CreateFrame("Frame", nil, h)
        cap.handle = h
        call(fn(API, "Skin"), cap, { bgAlpha = 0.55 })
        cap.tint = ns.Render.Solid(cap, "ARTWORK")
        cap.tint:SetAllPoints(cap)
        cap:RegisterForDrag("LeftButton")
        for _, name in ipairs(CAP_SCRIPTS) do
            cap:SetScript(name, function(_, ...)
                local run = h:GetScript(name)
                if run then return run(h, ...) end
            end)
        end
        caps[key] = cap
    end
    capMouse(cap, true)
    local locked = fn(M, "Locked") and call(M.Locked, key) == true
    local lockTint = type(M.LOCK_TINT) == "number" and M.LOCK_TINT or 0.1
    call(fn(API, "PaintAccent"), cap.tint, locked and lockTint or 0.25)
    cap:ClearAllPoints()
    cap:SetAllPoints(region)
    cap:Show()
    return cap
end

-- The size a mover's piece is drawn at: General's master scale times its piece scale, the
-- master alone with no key (internal Movers.Scale, the scale Movers.Apply sets on the frame).
-- Without it, public GetSetting's master times the piece scale. A missing or secret value
-- reads as 1.
local function positive(v)
    if secret(v) or type(v) ~= "number" or v <= 0 then return 1 end
    return v
end

function Daylight.Mover.Scale(key)
    local M = movers()
    if fn(M, "Scale") then return positive(call(M.Scale, key)) end
    return positive(Daylight.Setting("general", "scale")) * positive(key and Daylight.Mover.PieceScale(key) or 1)
end

do

-- Whether a mover is locked in unlock mode (internal Movers.Locked), nil when that cannot be
-- read. A locked piece is not moved or reset by hand. Movers.Locked saves an empty list where there is none
-- (internal DB.General's frameLocks), so it is asked only of one that is there.
function Daylight.Mover.Locked(key)
    local M = movers()
    if not fn(M, "Locked") then return nil end
    local general = call(fn(DUI.DB, "General"))
    return type(general) == "table" and type(general.frameLocks) == "table" and call(M.Locked, key) == true
end

-- Runs Movers[name] on mover key, out of a fight and unlocked only. False when it did not run.
local function act(name, key, ...)
    local M = movers()
    if InCombatLockdown() or not (fn(M, name) and fn(M, "Get") and M.Get(key)) then return false end
    if Daylight.Mover.Locked(key) ~= false then return false end
    return Daylight.Guarded(M[name], key, ...) == true
end

-- Puts a mover's frame at (x, y) as the X and Y boxes of Daylight UI's unlock editor do: the rest of its group moves the
-- same distance (internal Movers.SetExact).
function Daylight.Mover.SetExact(key, x, y) return act("SetExact", key, x, y) end

-- Puts a mover back on its default as a right click on its unlock handle does: spot, scale and anchor cleared, its group
-- left where it is (internal Movers.Reset).
function Daylight.Mover.Reset(key) return act("Reset", key) end

-- Puts a mover's frame back on its saved spot, or its home. Movers.Apply leaves a proxy (a frame Daylight UI places
-- itself), whose own onMoved does it.
local function settle(M, key)
    local e = fn(M, "Get") and M.Get(key)
    if e and e.proxy then call(fn(e, "onMoved"), key) else call(fn(M, "Apply"), key) end
end

-- A move of mover key that is saved once, with SetExact, so a group moves once. Show(x, y) puts the mover's frame there and saves
-- nothing; a protected frame waits for a fight's end. Cancel() puts it back. Done() saves the last spot shown, after a fight if one
-- runs and not in another profile. True when there was one.
function Daylight.Mover.Try(key)
    local M, profile, spot = movers(), ns.mod and ns.mod.db, nil
    local function same() return (ns.mod and ns.mod.db) == profile end
    local try = {}
    function try.Show(x, y)
        local e = fn(M, "Get") and M.Get(key)
        if not (e and same()) then return end
        spot = { x, y }
        if InCombatLockdown() and e.frame:IsProtected() then return end
        local r = e.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        e.frame:ClearAllPoints()
        e.frame:SetPoint("CENTER", UIParent, "CENTER", x / r, y / r)
    end
    function try.Cancel()
        spot = nil
        settle(M, key)
    end
    function try.Done()
        local to = spot
        spot = nil
        if not to then return false end
        Daylight.AfterCombat(function()
            if not same() then return end

            -- The group follows by the distance from where the frame stands, so it starts from its saved spot.

            settle(M, key)
            Daylight.Mover.SetExact(key, to[1], to[2])
        end, "move:" .. key)
        return true
    end
    return try
end

end

-- Puts a mover's frame at (x, y), a CENTER offset from UIParent's center in its units, saved as
-- a move by hand saves it and snapped to the pixel grid (internal Movers.MoveTo). It anchors the
-- frame, so it runs out of combat only. One of PenUltimate UI's whose frame is not made yet has the spot saved
-- for when it is. False when it was not set (a fight, a locked piece, no such mover). MoveTo reads
-- Movers.Locked itself, so without it nothing is called.
function Daylight.Mover.SetSpot(key, x, y)
    local M = movers()
    if InCombatLockdown() or not (fn(M, "MoveTo") and fn(M, "Get")) then return false end
    if Daylight.Mover.Locked(key) ~= false then return false end
    if not M.Get(key) then return ownKey(key) ~= nil and Daylight.Mover.SaveSpot(key, x, y) end
    return Daylight.Guarded(M.MoveTo, key, x, y) == true
end

-- Saves a spot for a mover not registered yet, as Movers.MoveTo saves one (internal DB.Positions, Pixel.Snap on
-- UIParent, then DB.Keep). The mover takes it when it registers.
function Daylight.Mover.SaveSpot(key, x, y)
    local positions = type(DUI.DB) == "table" and call(fn(DUI.DB, "Positions"))
    local Snap = type(DUI.Pixel) == "table" and fn(DUI.Pixel, "Snap")
    if type(positions) ~= "table" or not Snap then return false end
    positions[key] = { Snap(UIParent, x), Snap(UIParent, y) }
    call(fn(DUI.DB, "Keep"))
    return true
end

-- Puts the frame of mover key where its mover has it.
function Daylight.Mover.Place(key)
    local M = movers()
    if fn(M, "Apply") and fn(M, "Get") and M.Get(key) then call(M.Apply, key) end
end

-- Clears the saved spot only (scale and anchor stay), so the frame goes back to its home: now, or once
-- it is made for one of PenUltimate UI's not made yet.
function Daylight.Mover.ResetPosition(key)
    local M = movers()
    local P = type(DUI.DB) == "table" and fn(DUI.DB, "Positions")
    if not (P and fn(M, "Apply") and fn(M, "Get") and (M.Get(key) or ownKey(key))) then return false end
    local positions = call(P)
    if type(positions) ~= "table" then return false end
    positions[key] = nil
    if M.Get(key) then call(M.Apply, key) end
    return true
end

do

-- Ends what unlock mode is doing to a mover: a drag as a fight's start ends it (Movers.lua 2368-2380), a snap's glide
-- where it stands, each saved there, and its editor (internal Movers.Handle's moving, others and glide, Editor).
function Daylight.Mover.EndMove(key)
    local M = movers()
    local h = call(fn(M, "Handle"), key)
    if not h then return end
    if h.moving then
        h.others = nil
        call(h:GetScript("OnDragStop"), h)
    elseif h.glide then
        h.glide = nil
        call(fn(M, "Save"), key, true)
    end
    local editor = call(fn(M, "Editor"))
    if editor and editor.key == key then call(fn(M, "CloseEditor")) end
end

-- Shows or hides a mover's unlock handle as it is in use now, in unlock mode only (internal Movers.Recheck).
function Daylight.Mover.Recheck(key)
    call(fn(movers(), "Recheck"), key)
end

-- The piece scale saved for a mover, nil with none (internal DB.General's frameScales).
function Daylight.Mover.SavedScale(key)
    local general = call(fn(DUI.DB, "General"))
    local scales = type(general) == "table" and general.frameScales
    return type(scales) == "table" and scales[key] or nil
end

-- Hands what is saved for mover key from in a profile's positions and general tables (spot, scale, pinned
-- corner, group and lock) to each of keys that has none of its own, then forgets from's. Spots go last and
-- from's own goes after them, so a run cut short is finished by the next. True when there was something to
-- hand on.
local PIECES = { "frameScales", "frameAnchors", "frameGroups", "frameLocks" }
Daylight.Mover.PIECES = PIECES
local function handOn(positions, general, from, keys)
    local spot, saved = positions and positions[from], {}
    for _, name in ipairs(PIECES) do
        local t = general and general[name]
        if type(t) == "table" and t[from] ~= nil then saved[#saved + 1] = t end
    end
    if spot == nil and #saved == 0 then return false end
    for _, t in ipairs(saved) do
        for _, key in ipairs(keys) do

            -- A corner belongs to the spot it pins.

            local pinned = t == general.frameAnchors and positions and positions[key] ~= nil
            if t[key] == nil and not pinned then t[key] = copied(t[from]) end
        end
    end
    if spot ~= nil then
        for _, key in ipairs(keys) do
            if positions[key] == nil then positions[key] = copied(spot) end
        end
    end
    for _, t in ipairs(saved) do t[from] = nil end
    if positions then positions[from] = nil end
    return true
end

-- Hands on in the profile in use and places the movers. (Internal DB.Positions, DB.General and Movers.Apply.)
function Daylight.Mover.HandOn(from, keys)
    local M, DB = movers(), type(DUI.DB) == "table" and DUI.DB or nil
    if not (fn(DB, "Positions") and fn(DB, "General") and fn(M, "Get") and fn(M, "Apply")) then return end
    local positions, general = call(DB.Positions), call(DB.General)
    if type(positions) ~= "table" or type(general) ~= "table" then return end
    if not handOn(positions, general, from, keys) then return end
    for _, key in ipairs(keys) do
        if M.Get(key) then call(M.Apply, key) end
    end
end

-- Hands on in every shared profile as Daylight UI reads it (internal Profiles.Check, which an import and a
-- pack both pass). Profiles.Fit comes next, and on another screen it saves a first spot for each mover with
-- none, which would stand in the way of the player's.
function Daylight.Mover.HandOnImports(from, keys)
    local P = type(DUI.Profiles) == "table" and DUI.Profiles or nil
    if not fn(P, "Check") then return end
    hooksecurefunc(P, "Check", function(p)
        if type(p) ~= "table" then return end
        call(handOn, type(p.positions) == "table" and p.positions or nil,
            type(p.general) == "table" and p.general or nil, from, keys)
    end)
end

-- Unlock mode shows the handle of a mover in use only while shows(key) is true, and its box lists only the areas with one. Asked on each
-- Recheck (internal Movers.InUse, wrapped with public me.Wrap; Movers.Recheck and Movers.Areas read it). Nothing is suspended, moved or
-- saved. False when Daylight UI has not what it takes: every handle shows then.
--
-- A drag snaps to frames whose handles show (Movers.lua otherRects, kept in the handle's own others). The frames of the handles held back
-- are added to it where snaps(key) is true.
local function rectOf(f)
    local x, y = f:GetCenter()
    if not x then return nil end
    local r = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local w, h = f:GetWidth() * r / 2, f:GetHeight() * r / 2
    return { l = x * r - w, r = x * r + w, b = y * r - h, t = y * r + h }
end

function Daylight.Mover.Filter(shows, snaps)
    local M = movers()
    for _, name in ipairs({ "InUse", "Recheck", "Areas", "Keys", "Get", "Handle", "GroupOf", "Unlock", "Lock", "Editor", "CloseEditor" }) do
        if not fn(M, name) then return false end
    end
    if not (fn(ns.me, "Wrap") and fn(DUI, "Fire")) then return false end
    local inUse = M.InUse
    local wrapped = quietly(ns.me.Wrap, M, "InUse", function(original, key)
        return original(key) and (M.unlocked ~= true or shows(key))
    end)
    if not wrapped then return false end
    local function addRects(key, others)
        local group = M.GroupOf(key)
        for _, k in ipairs(M.Keys()) do
            local e = M.Get(k)
            local held = k ~= key and not e.suspended and (group == nil or M.GroupOf(k) ~= group) and inUse(k) and not shows(k) and snaps(k)
            local rect = held and (not e.proxy or e.frame:IsVisible()) and rectOf(e.frame)
            if rect then others[#others + 1] = rect end
        end
    end
    local heard = setmetatable({}, { __mode = "k" })
    hooksecurefunc(M, "Recheck", function(key)
        local h = M.Handle(key)
        if not h or heard[h] then return end
        heard[h] = true
        h:HookScript("OnDragStart", function() if type(h.others) == "table" then call(addRects, key, h.others) end end)
    end)
    return true
end

-- Every registered mover's key (internal Movers.Keys).
function Daylight.Mover.Keys() return call(fn(movers(), "Keys")) or {} end

-- Unlock mode on, true when it is, or off (internal Movers.Unlock, Movers.Lock).
function Daylight.Mover.Unlock() return call(fn(movers(), "Unlock")) == true end
function Daylight.Mover.Lock() call(fn(movers(), "Lock")) end

-- Shows and hides every handle as the filter answers now. The editor closes with its piece's handle. Everything that listens to unlock mode
-- is told again, so the box of areas is laid for the handles there are (internal DUI.Fire "UnlockChanged").
function Daylight.Mover.RecheckAll()
    local M = movers()
    for _, key in ipairs(M.Keys()) do
        local h = M.Handle(key)
        if h and not M.InUse(key) then h:SetAlpha(1) end    -- taken away in the middle of unlock mode's fade
        call(M.Recheck, key)
    end
    local editor = M.Editor()
    if editor and editor.key and not M.InUse(editor.key) then call(M.CloseEditor) end
    call(DUI.Fire, "UnlockChanged", true)
end

-- Daylight UI's ways to a piece's settings open what S has instead, while it has them: S.Has(mover key) and S.OpenMover(key) for the
-- Options button of the unlock editor, and S.ICONS, header name -> place, with S.Open(place), for the headers' options icons. Set once
-- a session. (Internal Movers.OptionsOf and OpenOptions, OptionsPanel.Show, Widgets.IconRow and IconRowsOf, wrapped with public me.Wrap.)
local shortcuts
function Daylight.Shortcuts(S)
    local me, M, W, P = ns.me, movers(), DUI.Widgets, DUI.OptionsPanel
    if shortcuts or not fn(me, "Wrap") then return end
    shortcuts = true
    if fn(M, "OptionsOf") and fn(M, "OpenOptions") and fn(M, "Lock") then
        -- The editor shows its button for a piece that has a page.
        quietly(me.Wrap, M, "OptionsOf", function(original, key)
            local page, jump, also = original(key)
            if not page and S.Has(key) then page = "home" end
            return page, jump, also
        end)
        quietly(me.Wrap, M, "OpenOptions", function(original, key)
            if not S.Has(key) or Daylight.StoodDown() then return original(key) end
            M.Lock()
            S.OpenMover(key)
        end)
    end
    if not (fn(W, "IconRow") and fn(W, "IconRowsOf") and fn(P, "Show")) then return end

    -- An icon's click runs whole, so a meter's still picks its window; only the options window it asks for stays shut.

    local asking, asked
    quietly(me.Wrap, P, "Show", function(original, ...)
        if not asking then return original(...) end
        asked = true
    end)
    local function seat(row)
        local b = row.icons and row.icons.options
        local click = b and b:GetScript("OnClick")
        if not click then return end
        b:SetScript("OnClick", function(...)
            if not ns.IsOn("enabled") or Daylight.StoodDown() then return click(...) end
            asking, asked = true, false
            call(click, ...)
            asking = false
            if asked then S.Open(S.ICONS[row.name]) end
        end)
    end
    for name in pairs(S.ICONS) do
        for _, row in ipairs(W.IconRowsOf(name)) do seat(row) end
    end
    quietly(me.Wrap, W, "IconRow", function(original, ...)
        local row = original(...)
        if S.ICONS[row.name] and fn(row, "Add") then
            local add = row.Add
            function row.Add(key, ...)
                local b = add(key, ...)
                if key == "options" then seat(row) end
                return b
            end
        end
        return row
    end)
end

-- A button on the unlock bar whose click leaves unlock mode on (internal Movers.AddBarButton, BarButtons: a button added there locks first).
-- widest: the longest words it will have, which its width fits. shown(): whether it is there. Returns set(words), to call once unlock mode is on.
function Daylight.Mover.BarButton(widest, shown, click)
    local M = movers()
    if not (fn(M, "AddBarButton") and fn(M, "BarButtons")) then return function() end end
    call(M.AddBarButton, widest, click, shown)
    local button
    return function(words)
        for _, b in ipairs(button and {} or M.BarButtons()) do
            if type(b.text) == "table" and b.text:GetText() == widest then
                button = b
                b:SetScript("OnClick", click)
            end
        end
        if button then button.text:SetText(words) end
    end
end

-- Where a Daylight UI mover the player never moved stands: spot(d) answers a default in place of d, Daylight UI's own, or
-- nil to keep d (internal Movers.Get(key).default, read by Movers.Apply; { point, frame, relPoint, x, y }). Places it
-- now, after a fight if one runs. A saved spot wins as ever.
local starts = {}
function Daylight.Mover.StartAt(key, spot)
    local M = movers()
    local e = fn(M, "Get") and fn(M, "Apply") and M.Get(key)
    if type(e) ~= "table" then return end
    if not starts[key] then
        local was = e.default
        e.default = function()
            local d = was
            if type(d) == "function" then d = d() end
            return starts[key](d) or d
        end
    end
    starts[key] = spot
    call(M.Apply, key)
end

-- Draws a mover's unlock handle over part of its frame: trim = { left, right, top, bottom (how far each side
-- comes in, in the frame's units at scale), scale, label, dy (its name, that far above the middle) }.
--
-- The handle itself (internal Movers.Handle) keeps the frame's whole box, because Daylight UI's drag, snap and
-- nudge take its center for the frame's saved spot. Its art hangs on a smaller box, the mouse finds only that
-- box, and Movers.Overlapping, CycleUnder and OpenEditor read its edges there. Daylight UI makes a handle in
-- Movers.Recheck, so the hook there trims it.
local trims, boxes = {}, {}
local EDGES = { "GetLeft", "GetRight", "GetTop", "GetBottom", "IsMouseOver" }

-- Hangs what hangs on from on to instead: f, and every region and frame inside it.
local function rehang(f, from, to)
    for i = 1, f:GetNumPoints() do
        local point, rel, relPoint, x, y = f:GetPoint(i)
        if rel == from then f:SetPoint(point, to, relPoint, x, y) end
    end
    if not f.GetRegions then return end
    for _, r in ipairs({ f:GetRegions() }) do rehang(r, from, to) end
    for _, c in ipairs({ f:GetChildren() }) do rehang(c, from, to) end
end

local function newBox(h, t)
    local box = CreateFrame("Frame", nil, h)
    for _, r in ipairs({ h:GetRegions() }) do
        if r:GetObjectType() == "FontString" and r:GetText() == t.label then
            r:SetPoint("CENTER", h, "CENTER", 0, t.dy)
        end
    end
    rehang(h, h, box)
    for _, name in ipairs(EDGES) do
        h[name] = function(_, ...) return box[name](box, ...) end
    end
    return box
end

local function trimHandle(M, key)
    local t, h = trims[key], call(M.Handle, key)
    if not (t and h) then return end
    local box = boxes[h] or newBox(h, t)
    boxes[h] = box
    local l, r, top, b = t.left * t.scale, t.right * t.scale, t.top * t.scale, t.bottom * t.scale
    box:SetPoint("TOPLEFT", h, "TOPLEFT", l, -top)
    box:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -r, b)
    h:SetHitRectInsets(l, r, top, b)
end

function Daylight.Mover.Trim(key, trim)
    local M = movers()
    if not (fn(M, "Handle") and fn(M, "Recheck")) then return end
    if next(trims) == nil then
        hooksecurefunc(M, "Recheck", function(k) trimHandle(M, k) end)
        if fn(M, "OpenEditor") and fn(M, "Editor") then
            hooksecurefunc(M, "OpenEditor", function(k)
                local h, editor = M.Handle(k), M.Editor()
                if boxes[h] and editor then
                    local point, _, relPoint, x, y = editor:GetPoint(1)
                    editor:SetPoint(point, boxes[h], relPoint, x, y)
                end
            end)
        end
    end
    trims[key] = trim
    trimHandle(M, key)
end

end

-- Where a mover's frame stands now: a CENTER offset from UIParent's center in its units, the
-- numbers Daylight UI's unlock editor shows in its X and Y boxes (internal Movers.Position).
-- nil while it cannot be read. A proxy's unlock handle may stand where its frame was at the last unlock, so
-- the frame is asked, and its saved spot while the game has not laid it out.
function Daylight.Mover.Position(key)
    local M = movers()
    local e = fn(M, "Position") and fn(M, "Get") and M.Get(key)
    if not e then return nil end
    local x, y
    if e.proxy then
        x, y = e.frame:GetCenter()
        if secret(x) or secret(y) or type(x) ~= "number" or type(y) ~= "number" then return Daylight.Mover.Saved(key) end
        local r = e.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return x * r - UIParent:GetWidth() / 2, y * r - UIParent:GetHeight() / 2
    end
    x, y = call(M.Position, key)
    if secret(x) or secret(y) or type(x) ~= "number" or type(y) ~= "number" then return nil end
    return x, y
end

-- Sets a Daylight UI mover's piece scale, the value its unlock handle's wheel sets (internal
-- Movers.SetPieceScale: Daylight UI's steps and bounds, redrawn at once). Out of combat only,
-- as the wheel. False when it was not set.
function Daylight.Mover.SetDaylightPieceScale(key, v)
    local M = movers()
    if InCombatLockdown() or type(v) ~= "number" then return false end
    if not (fn(M, "SetPieceScale") and fn(M, "Scalable") and call(M.Scalable, key) == true) then return false end
    return Daylight.Guarded(M.SetPieceScale, key, v) == true
end

-- Notes a mover's own scale as saved now. The function it returns saves it again exactly, none
-- included, and draws it (internal Movers.SetPieceScale and Apply, both of which wait for a
-- fight's end). True when it is back. Nil without the internals.
function Daylight.Mover.KeepScale(key)
    local M, profile = movers(), ns.mod and ns.mod.db
    local general = type(DUI.DB) == "table" and fn(DUI.DB, "General")
    if not (general and fn(M, "SetPieceScale") and fn(M, "Apply") and fn(M, "Get")) then return nil end
    local function saved()
        local g = call(general)
        local t = type(g) == "table" and g.frameScales
        return type(t) == "table" and t or nil
    end
    local t = saved()
    local was = t and t[key]
    return function()
        if (ns.mod and ns.mod.db) ~= profile then return false end
        local made = M.Get(key) ~= nil
        if made then call(M.SetPieceScale, key, type(was) == "number" and was or 1) end
        t = saved()
        if t and t[key] ~= was then
            t[key] = was
            if made then call(M.Apply, key) end
        end
        return true
    end
end

-- Notes a mover's saved spot now. The function it returns saves it again exactly, none included,
-- and places the frame, if it is made (Movers.Apply waits for a fight's end). True when it is back.
function Daylight.Mover.KeepSpot(key)
    local M, profile = movers(), ns.mod and ns.mod.db
    local P = type(DUI.DB) == "table" and fn(DUI.DB, "Positions")
    if not (P and fn(M, "Apply") and fn(M, "Get")) then return nil end
    local positions = call(P)
    if type(positions) ~= "table" then return nil end
    local was = copied(positions[key])
    return function()
        positions = call(P)
        if (ns.mod and ns.mod.db) ~= profile or type(positions) ~= "table" then return false end
        local made = M.Get(key) ~= nil
        if not (made or ownKey(key)) then return false end
        positions[key] = copied(was)
        if made then call(M.Apply, key) end
        return true
    end
end

-- == Saved places and the character, for PenUltimate UI's profiles (Profiles.lua) ==

-- What every mover key of PenUltimate UI's starts with.
Daylight.Mover.MINE = "plugin.PenUltimateUI."

-- The live tables that hold something by mover key: positions, and PIECES in Daylight UI's general
-- settings (internal DB.Positions, DB.General), by name. Then the names of those Daylight UI makes on first use and has not yet
-- (Movers.lua 218-219, 264-265, 579-592), and the general settings, where they go. It raises when they cannot be read,
-- so no profile is saved as if the player had moved nothing.
function Daylight.Mover.Tables()
    local DB = type(DUI.DB) == "table" and DUI.DB or nil
    local positions, general = call(fn(DB, "Positions")), call(fn(DB, "General"))
    if type(positions) ~= "table" or type(general) ~= "table" then error("Daylight UI's frame places cannot be read", 0) end
    local out, missing = { positions = positions }, {}
    for _, name in ipairs(Daylight.Mover.PIECES) do
        local t = general[name]
        if type(t) == "table" then out[name] = t else missing[name] = true end
    end
    return out, missing, general
end

-- This character's record in Daylight UI's saved settings, outside every profile (internal DB.Character, DB.lua
-- 394-409), and the name of the Daylight UI profile in use (internal DB.ActiveName). Nil without either.
function Daylight.Character()
    local DB = type(DUI.DB) == "table" and DUI.DB or nil
    local t, name = call(fn(DB, "Character")), call(fn(DB, "ActiveName"))
    if type(t) == "table" and type(name) == "string" then return t, name end
end

-- A player who never finished Daylight UI's setup guide runs on a profile it drops at logout; the first change
-- makes it a real one, but not while the guide is open (internal DB.Keep, DB.Unsaved, DB.lua 1145-1161). For a change
-- saved without a Daylight UI call. False when the profile will be dropped, and from the guide's first page on: it can
-- replace the profile later. Another plugin's guide replaces nothing.
function Daylight.KeepProfile()
    if call(fn(DUI.InstallerUI, "IsShown")) == true and call(fn(DUI.InstallerPlugins, "Running")) ~= true then return false end
    local DB = type(DUI.DB) == "table" and DUI.DB or nil
    call(fn(DB, "Keep"))
    return call(fn(DB, "Unsaved")) ~= true
end

-- Daylight UI's question with a secure Reload button, which waits for a fight's end (internal EditMode.AskReload).
function Daylight.AskReload(text) call(fn(DUI.EditMode, "AskReload"), text) end

-- == Threat (internal: InfoPanel's ThreatMeter) ==

Daylight.Threat = {}

local function threatMeter()
    local pns = moduleNs("InfoPanel")
    local TM = pns and pns.ThreatMeter
    if fn(TM, "Collect") and fn(TM, "Mob") then return TM end
end

-- The rows Daylight UI's threat window would show, copied (Collect reuses its list):
-- rows { name, class, unit, scaled, value, tank, me }, then secret, pull, max, the mob's
-- name. Nil when there is no mob. maxRows defaults to 10; pick is the mob ("target", "focus",
-- "smart"; "smart" when absent); sample forces Daylight UI's sample (unlock mode).
-- Secret rows come in Daylight UI's fixed order and are never compared here.
function Daylight.Threat.Rows(maxRows, pick, sample)
    local TM = threatMeter()
    if not TM then return nil end
    sample = sample or call(fn(TM, "Sample"))
    local mob = not sample and call(TM.Mob, pick or "smart") or nil
    local list, secret, pull, top = call(TM.Collect, maxRows or 10, mob, sample)
    if type(list) ~= "table" then return nil end
    local out = {}
    for i, e in ipairs(list) do
        out[i] = { name = e.name, class = e.class, unit = e.unit, scaled = e.scaled, value = e.value,
                   tank = e.tank, me = e.me }
    end
    return out, secret == true, pull, top, sample and TM.SAMPLE_TARGET or nil
end

-- Whether Daylight UI's own rule would show a threat window now: in combat, when someone else
-- could hold the mob, and only as the tank when auto says so (ThreatMeter.WindowWanted). The
-- held window's enabled flag is set aside: PenUltimate UI asks for its own window.
function Daylight.Threat.Wanted(auto)
    local TM = threatMeter()
    local wanted = TM and fn(TM, "WindowWanted")
    return wanted ~= nil and call(wanted, { enabled = true, auto = auto }, false) == true
end

-- Your standing on mob ("safe", "warn", "aggro"), from the game's plain threat status (core
-- DaylightUI.Threat.Level), or nil.
function Daylight.Threat.Level(mob)
    local T = type(DUI) == "table" and DUI.Threat
    return fn(T, "Level") and call(T.Level, "player", mob) or nil
end

-- Whether someone else could hold a mob: grouped or with a pet (core DaylightUI.Threat.Shared).
-- Absent, the same two public reads answer.
function Daylight.Threat.Shared()
    local T = type(DUI) == "table" and DUI.Threat
    if fn(T, "Shared") then return call(T.Shared) == true end
    local g, p
    if type(IsInGroup) == "function" then g = IsInGroup() end
    if type(UnitExists) == "function" then p = UnitExists("pet") end
    return (not secret(g) and g == true) or (not secret(p) and p == true)
end

-- == Your damage over time (internal: core DaylightUI.Dots) ==

Daylight.Dots = {}

-- What your damage over time on unit will still deal, a plain whole number, or nil (Dots.Left).
function Daylight.Dots.Left(unit)
    local left = call(fn(DUI.Dots, "Left"), unit)
    if secret(left) or type(left) ~= "number" or left <= 0 then return nil end
    return left
end

-- Whether a change told of the mob key is unit's: key nil is any mob's (Dots.KeyOf).
function Daylight.Dots.Is(unit, key)
    if type(key) == "nil" then return true end
    local mine = call(fn(DUI.Dots, "KeyOf"), unit)
    if secret(key) or secret(mine) then return true end
    return mine == key
end

-- Daylight UI follows your casts while someone wants it to (Dots.Want).
function Daylight.Dots.Want(on) call(fn(DUI.Dots, "Want"), "puui", on == true) end

-- f(key) hears each change: a cast, a tick, one that ran out (core DaylightUI.On, "DotsChanged"). Kept for good.
function Daylight.Dots.Watch(f) call(fn(DUI, "On"), "DotsChanged", f) end

-- Registers event on frame where the client knows it: false after a refusal, reported once, as
-- Daylight UI registers UNIT_HAPPINESS (Happiness.lua:246).
function Daylight.RegisterOptional(frame, event)
    return Daylight.Guarded(frame.RegisterEvent, frame, event) == true
end

-- Runs f now out of combat, else once the fight ends, after the layouts Daylight UI queued in it
-- (core DUI.AfterCombat runs its queue in order on PLAYER_REGEN_ENABLED). key replaces an
-- earlier f queued under it. Absent, PenUltimate UI's own wait for the fight's end runs it.
local waiting, waitFrame = {}, nil

function Daylight.AfterCombat(f, key)
    if not InCombatLockdown() then return Daylight.Run(f) end
    local after = fn(DUI, "AfterCombat")
    if after then
        call(after, function() Daylight.Run(f) end, "puui:" .. tostring(key))
        return
    end
    waiting[key or (#waiting + 1)] = f
    if waitFrame then return end
    waitFrame = CreateFrame("Frame")
    waitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    waitFrame:SetScript("OnEvent", function()
        local list = waiting
        waiting = {}
        for _, g in pairs(list) do Daylight.Run(g) end
    end)
end

-- Where Daylight UI's focus cast bar sits now: "power" (inside the focus frame, leaving with it),
-- "above", "below", "slide" or "free" (UnitFrames ns.CastBar.At, which moves an inside bar
-- below when the focus shows no power, stands its power free or draws a line style). Absent,
-- the public reads give the same answer for the plain styles. Nil when the unit frames are off.
function Daylight.FocusCastAt()
    local at = Daylight.Setting("UnitFrames", "focusCastbar.at")
    local uns = moduleNs("UnitFrames")
    local CB = uns and uns.CastBar
    if fn(CB, "At") then
        local v = call(CB.At, "focus", { at = at })
        if type(v) == "string" then return v end
    end
    if Daylight.Setting("UnitFrames", "focus.enabled") == nil then return nil end
    if at ~= "above" and at ~= "below" and at ~= "slide" and at ~= "free" then at = "power" end
    if at == "power" and (Daylight.Setting("UnitFrames", "focus.showPower") == false
        or Daylight.Setting("UnitFrames", "focus.powerAt") == "free") then
        return "below"
    end
    return at
end

-- == The flag and orb carriers (internal: UnitFrames ns.Blizzard.HideArena; read by name: the frames DaylightUIArenaHolder and
-- DaylightUIBossHolder) ==

Daylight.Carriers = {}

-- Hides the game's own frames for them, as Daylight UI does while its PvP frames are on. The game makes one on first use,
-- so it is asked again as a carrier turns up. A protected frame waits for a fight's end.
function Daylight.Carriers.HideGame()
    local uns = moduleNs("UnitFrames")
    call(fn(uns and uns.Blizzard, "HideArena"))
end

-- The right and top edges of Daylight UI's PvP frames, or its boss frames, from UIParent's center in its units: where they
-- stand now, else their default (Arena.lua, Boss.lua: 240 in from the screen's right edge, 160 or 64 over its middle).
function Daylight.Carriers.Spot(boss)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local holder = rawget(_G, boss and "DaylightUIBossHolder" or "DaylightUIArenaHolder")
    local right, top, edge, over, _

    -- Daylight UI's boss frames are made at login and moved to their saved place after PenUltimate UI asks.

    local x, y
    if boss and holder then x, y = Daylight.Mover.Saved("unitframes.boss") end
    if x then return x + holder:GetWidth() / 2, y + holder:GetHeight() / 2 end
    if holder then
        _, right, top = ns.Geometry.ScreenRect(holder)
        _, edge, over = ns.Geometry.ScreenRect(UIParent)
    end
    if not (right and top and edge and over) then return w / 2 - 240, boss and 64 or 160 end
    local px = ns.Geometry.Px(UIParent, 1)
    return w / 2 - (edge - right) * px, h / 2 - (over - top) * px
end

-- Where Daylight UI's focus frame stands, focus or none: its center from UIParent's and its size, in UIParent's units, or nil
-- with no such frame (read by name: DaylightUIFrame_focus).
function Daylight.FocusSpot()
    local f = rawget(_G, "DaylightUIFrame_focus")
    if not f then return nil end
    local l, r, t, b = ns.Geometry.ScreenRect(f)
    local L, R, T, B = ns.Geometry.ScreenRect(UIParent)
    if not (l and L) then return nil end
    local px = ns.Geometry.Px(UIParent, 1)
    return ((l + r) - (L + R)) / 2 * px, ((t + b) - (T + B)) / 2 * px, (r - l) * px, (t - b) * px
end

-- How hard unit is for the player, as Daylight UI colors a target's level (core
-- DaylightUI.LevelColor: the game's difficulty for the unit, else for a plain level), as
-- { r, g, b }; nil when absent or unanswered. level must be plain or nil. With no unit, a level under 1 (a boss's,
-- hidden) counts as far above yours, as the game answers for the boss itself.
function Daylight.LevelColor(unit, level)
    if not unit and level and level < 1 then level = 1000 end
    local f = type(DUI) == "table" and fn(DUI, "LevelColor")
    local c = f and call(f, unit, level) or nil
    if type(c) ~= "table" then return nil end
    local r, g, b = c.r or c[1], c.g or c[2], c.b or c[3]
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return nil end
    return { r, g, b }
end

-- Who interrupted a cast on unit, as Daylight UI's cast bars name them (core DaylightUI.Motion.KickerName):
-- the name and the class token for guid, the event's interrupter; nil when absent or unknown. All may be
-- secret: the name is for a text's setter only.
function Daylight.KickerName(guid, unit)
    local f = type(DUI) == "table" and fn(DUI.Motion, "KickerName")
    if not f then return nil end
    return call(f, guid, unit)
end

-- A unit's name as Daylight UI writes it on element (core DaylightUI.UnitName): last names, that element's
-- Name style and Total RP 3 names. Nil without one. May be secret: for SetText only.
function Daylight.UnitName(unit, element)
    local f = type(DUI) == "table" and fn(DUI, "UnitName")
    if not f then return nil end
    return call(f, unit, element)
end

-- A unit's first and last name (core DaylightUI.FullName), plain ones only: nil for a secret or missing one, and no last name on retail.
function Daylight.FullName(unit)
    local f = type(DUI) == "table" and fn(DUI, "FullName")
    if not f then return nil end
    local first, last = call(f, unit)
    if DUI.IsSecret(first) or type(first) ~= "string" or first == "" then return nil end
    if DUI.IsSecret(last) or type(last) ~= "string" or last == "" then last = nil end
    return first, last
end

-- What the client's function name answers for unit, or nil without it. May be secret.
function Daylight.Read(name, unit)
    local f = rawget(_G, name)
    if type(f) == "function" then return call(f, unit) end
end

-- A sample's plain name in element's Name style (core DaylightUI.StyleName, NameStyle). last may be nil.
-- Retail's characters have no last name.
function Daylight.StyleName(first, last, element)
    if Daylight.Retail() then last = nil end
    if not (type(DUI) == "table" and fn(DUI, "StyleName") and fn(DUI, "NameStyle")) then return first end
    return call(DUI.StyleName, first, last, call(DUI.NameStyle, element)) or first
end

-- Calls cb() when Total RP 3 learned or changed a name (internal DUI.On "NamesChanged"). Lasts the session.
function Daylight.OnNamesChanged(cb)
    if type(DUI) == "table" then call(fn(DUI, "On"), "NamesChanged", cb) end
end

function Daylight.Threat.UnitName(unit) return Daylight.UnitName(unit, "threat") end

-- A threat window's Daylight UI setting (threat.<key>), and a write through Daylight UI.
function Daylight.Threat.Setting(key) return Daylight.Setting("InfoPanel", "threat." .. key) end
function Daylight.Threat.Set(key, v) return fn(DUI, "Set") ~= nil and call(DUI.Set, DUI, "InfoPanel", "threat." .. key, v) == true end

-- Daylight UI's name style for threat rows (general lastNames.threat) and its choices.
function Daylight.Threat.NameStyle() return Daylight.Setting("general", "lastNames.threat") end
function Daylight.Threat.SetNameStyle(v) return fn(DUI, "Set") ~= nil and call(DUI.Set, DUI, "general", "lastNames.threat", v) == true end
function Daylight.Threat.NameStyles()
    local out, values, order = {}, type(DUI) == "table" and DUI.NAME_STYLES, type(DUI) == "table" and DUI.NAME_STYLE_ORDER
    if type(values) ~= "table" or type(order) ~= "table" then return out end
    for _, k in ipairs(order) do out[#out + 1] = { k, values[k] } end
    return out
end

-- == Chat (internal: the chat box of Daylight UI's Chat module) ==

Daylight.Chat = {}

local function box()
    local cns = moduleNs("Chat")
    local B = cns and cns.Box
    if fn(B, "Tabs") and fn(B, "Pick") then return B end
end

-- Daylight UI's chat holder: the frame its panel, box and tabs live in (the parent of the
-- public GetFrame("chat") panel), or nil while chat is off.
function Daylight.Chat.Holder()
    local panel = call(fn(API, "GetFrame"), "chat")
    return type(panel) == "table" and fn(panel, "GetParent") and panel:GetParent() or nil
end

-- How far the main chat panel has floated away (Daylight UI's "hides" modes): 1 shown, 0 gone
-- (internal Chat.float), or 1 when unknown.
function Daylight.Chat.Float()
    local cns = moduleNs("Chat")
    local k = cns and type(cns.Chat) == "table" and cns.Chat.float
    return type(k) == "number" and k or 1
end

-- The chat box's tab row (internal Box.main.row), or nil.
function Daylight.Chat.TabRow()
    local B = box()
    local row = B and type(B.main) == "table" and B.main.row
    return type(row) == "table" and fn(row, "GetBottom") and row or nil
end

-- The corner panel's message frame (public API.ChatLines("main")), or nil.
function Daylight.Chat.Lines()
    local f = call(fn(API, "ChatLines"), "main")
    return type(f) == "table" and fn(f, "GetTop") and f or nil
end

-- A Daylight UI chat setting (public read) and a write through Daylight UI.
function Daylight.Chat.Setting(key) return Daylight.Setting("Chat", key) end
function Daylight.Chat.Set(key, v) return fn(DUI, "Set") ~= nil and call(DUI.Set, DUI, "Chat", key, v) == true end

-- A sample line of the game's (its links and all) with the short tag and the time's color Daylight UI's settings give a real one of
-- event (internal Tags.Shorten), or the line as it is.
function Daylight.Chat.SampleLine(line, event)
    local tags = Daylight.Chat.Setting("shortTags") == true and moduleNs("Chat")
    return tags and call(fn(tags.Tags, "Shorten"), line, event) or line
end

-- The color code Daylight UI writes a line's time and the level beside a name in (internal Tags.stampColor), or nil.
function Daylight.Chat.StampInk()
    local tags = moduleNs("Chat")
    tags = tags and tags.Tags
    return type(tags) == "table" and type(tags.stampColor) == "string" and tags.stampColor or nil
end

-- Holds one chat setting at value while PenUltimate UI needs it (public me.Override, one setting).
-- Daylight UI keeps the player's value in its own record while held, so a crash puts it back
-- at the next login; API.Off, logout or the player's own change puts it back too. Returns the
-- handle, or nil when Daylight UI refuses (another plugin holds it, or the write failed).
function Daylight.Chat.Hold(key, value)
    local me = ns.me
    return fn(me, "Override") and call(me.Override, "Chat", key, value) or nil
end

-- The typing box's text size in units, as Daylight UI sets it (its Chat.lua, Chat.InputSize and inputFont): the box's own setting, else the
-- chat text's, else the size the game gave the box, which can differ from the lines'. nil when none can be read.
function Daylight.Chat.InputSize()
    local own = Daylight.Chat.Setting("inputSizeOwn") == true and Daylight.Chat.Setting("inputSize")
    local size = own or Daylight.Chat.Setting("textSize")
    if type(size) == "number" and size > 0 then return size end
    local box = rawget(_G, "ChatFrame1EditBox")
    size = type(box) == "table" and fn(box, "GetFont") and select(2, box:GetFont()) or nil
    if (issecretvalue and issecretvalue(size)) or type(size) ~= "number" or size <= 0 then return nil end
    return size
end

-- The game's typing box over frame, sized to it (public me.ChatInput, API 1.26). Returns the
-- handle for Daylight.Release, or nil (missing call, or another plugin has it).
function Daylight.Chat.Input(frame)
    local me = ns.me
    return fn(me, "ChatInput") and call(me.ChatInput, frame) or nil
end

-- The name of the channel at the start of the game's typing box (ChatFrameEditBox.lua 626-730): its texts, their color and the room the
-- words leave for them. The game writes all three again as the channel changes. Daylight UI writes the same ones (its Chat.lua,
-- ShortHeader and fontInput), so no more than those calls is made here.
do
    local Label = {}
    Daylight.Chat.Label = Label
    local PARTS = { "header", "headerSuffix", "languageHeader" }
    local given = setmetatable({}, { __mode = "k" })     -- box -> { text's own color by text, left: the inset PenUltimate UI wrote, by: how much of it is added }

    local function near(a, b) return math.abs(a - b) < 0.01 end
    local function plain(...)
        for i = 1, select("#", ...) do
            local v = select(i, ...)
            if type(v) ~= "number" or (issecretvalue and issecretvalue(v)) then return false end
        end
        return true
    end
    local function ink(c, r, g, b) return c ~= nil and near(r, c[1]) and near(g, c[2]) and near(b, c[3]) end

    -- The name's left and right edges in screen px and its own color, or nil when there is none or it cannot be read.
    function Label.Read(box)
        local first, right
        for _, k in ipairs(PARTS) do
            local fs = box[k]
            if type(fs) == "table" and fn(fs, "GetTextColor") and fs:IsShown() == true then
                local l, r = ns.Geometry.ScreenRect(fs)
                if not l then return nil end
                if r > l then
                    first = first or { left = l, fs = fs }
                    right = r
                end
            end
        end
        if not first or first.fs ~= box.header then return nil end
        local r, g, b = first.fs:GetTextColor()
        if not plain(r, g, b) then return nil end
        local o = given[box]
        if o and ink(o.ink, r, g, b) and o[first.fs] then r, g, b = unpack(o[first.fs]) end
        return { left = first.left, right = right, color = { r, g, b } }
    end

    -- Sets a part in font file and takes its outline and shadow off: black round letters on a tag, they fill the letters in. True when it changed something.
    local function bare(o, fs, file)
        if o.stuck then return false end
        local W = Daylight.Windows
        local _, _, flags = fs:GetFont()
        if W.HasPlainFace(fs) and ((issecretvalue and issecretvalue(flags)) or flags == "" or flags == nil) then return false end
        local x, y = fs:GetShadowOffset()
        local r, g, b, a = fs:GetShadowColor()
        o.shadow[fs] = o.shadow[fs] or plain(x, y, r, g, b, a) and { x, y, r, g, b, a } or nil
        o.stuck = not W.PlainFace(fs, true, file)
        fs:SetShadowColor(0, 0, 0, 0)
        return true
    end

    -- Colors the name, in plain letters of font file, and starts the words at screen px words.
    function Label.Write(box, color, words, file)
        local o = given[box] or { shadow = {} }
        given[box] = o
        for _, k in ipairs(PARTS) do
            local fs = box[k]
            if type(fs) == "table" and fn(fs, "SetTextColor") then
                local r, g, b = fs:GetTextColor()
                if plain(r, g, b) then
                    local ours = o[fs] and ink(o.ink, r, g, b)
                    if not ours then o[fs] = { r, g, b } end
                    if bare(o, fs, file) or not (ours and ink(color, r, g, b)) then ns.Render.TextColor(fs, color) end
                end
            end
        end
        o.ink = color
        local at = ns.Geometry.ScreenRect(box)
        local left, right, top, bottom = box:GetTextInsets()
        if not (at and plain(left, right, top, bottom)) then return end
        local want = (words - at) * ns.Geometry.Px(box, 1)
        if near(left, want) then return end
        o.by = want - left + (o.left and near(left, o.left) and o.by or 0)
        o.left = want
        box:SetTextInsets(want, right, top, bottom)
    end

    -- Gives back what Write changed, but for what the game has written since. A color that cannot be read is given back too: a dark
    -- name with no tag cannot be read either.
    function Label.Restore(box)
        local o = given[box]
        given[box] = nil
        if not o then return end
        for _, k in ipairs(PARTS) do
            local fs, was = box[k], type(box[k]) == "table" and o[box[k]]
            if was then
                local r, g, b = fs:GetTextColor()
                local ours = not plain(r, g, b) or ink(o.ink, r, g, b)
                if Daylight.Windows.HasPlainFace(fs) then Daylight.Windows.PlainFace(fs, false) end
                local s = o.shadow[fs]
                if s then
                    fs:SetShadowOffset(s[1], s[2])
                    fs:SetShadowColor(s[3], s[4], s[5], s[6])
                end
                if ours then ns.Render.TextColor(fs, was) end
            end
        end
        local left, right, top, bottom = box:GetTextInsets()
        if o.left and plain(left, right, top, bottom) and near(left, o.left) then box:SetTextInsets(left - o.by, right, top, bottom) end
    end
end

-- Paints Daylight UI's chat pieces with fn(frame, parts, info) after each of its own paints, claiming
-- the pieces named in owns (public me.Paint, kind "chat"). Returns the handle, or nil.
function Daylight.Chat.Paint(fn2, owns)
    local me = ns.me
    return fn(me, "Paint") and call(me.Paint, "chat", fn2, { owns = owns }) or nil
end

-- The second panel's accent top line (internal Box.side.topLine), or nil. The public "chat"
-- paint names only the corner panel's as boxTopLine; the claim on it covers both
-- (DaylightUI_Chat/Box.lua 1515-1530, 1812).
function Daylight.Chat.SideTopLine()
    local B = box()
    local t = B and type(B.side) == "table" and B.side.topLine
    return type(t) == "table" and fn(t, "SetVertexColor") and t or nil
end

-- The chat's public parts now (public API.Parts on the holder), or nil.
function Daylight.Chat.Parts()
    local holder = Daylight.Chat.Holder()
    local parts = holder and call(fn(API, "Parts"), holder)
    return type(parts) == "table" and parts or nil
end

-- The second panel's 1 px rule under its tabs (internal Box.side.rule), or nil. The public
-- "chat" parts name only the corner panel's rule.
function Daylight.Chat.SideRule()
    local B = box()
    local t = B and type(B.side) == "table" and B.side.rule
    return type(t) == "table" and fn(t, "SetAlpha") and t or nil
end

-- The conversation card's accent line (internal Convo.Card().top), or nil before the first
-- card opens (DaylightUI_Chat/Convo.lua 99-103).
function Daylight.Chat.CardLine()
    local cns = moduleNs("Chat")
    local card = cns and fn(cns.Convo, "Card") and call(cns.Convo.Card)
    local t = type(card) == "table" and card.top
    return type(t) == "table" and fn(t, "SetAlpha") and t or nil
end

-- A table of the chat module's namespace (internal), or nil.
local function chatTable(name)
    local cns = moduleNs("Chat")
    return cns and cns[name]
end

-- Calls cb() after internal function name of table t runs, through public me.Hook. The handle
-- for Daylight.Unhook, or nil.
local function after(t, name, cb)
    local me = ns.me
    if not (fn(t, name) and fn(me, "Hook")) then return nil end
    return call(me.Hook, t, name, function() cb() end)
end

-- Calls cb() after Daylight UI dresses a chat window (internal Chat.Dress). Daylight UI makes a
-- window's own panel and its typing box's shell there, and runs it for every window on each
-- pass (DaylightUI_Chat/Chat.lua 263-296, 377-404, 757-765), so a window or typing box made
-- later is caught before it shows.
function Daylight.Chat.OnDress(cb) return after(chatTable("Chat"), "Dress", cb) end

-- Calls cb() after Daylight UI opens its conversation card (internal Convo.Open), which builds
-- the card on first use and paints its accent line (Convo.lua 218-228).
function Daylight.Chat.OnCard(cb) return after(chatTable("Convo"), "Open", cb) end

-- Calls cb() after each of Daylight UI's chat paint passes (internal Chat.ApiPainted), once every
-- painter has run (Chat.lua 80-82, 1527; Feel.lua 223; API.lua 500-530).
function Daylight.Chat.OnPainted(cb) return after(chatTable("Chat"), "ApiPainted", cb) end

-- Calls cb(frame) after Daylight UI lays its band behind the lines of a panel's lines frame that name the player (internal Box.Glows),
-- which it does on each redraw and scroll of the lines (Box.lua 1377-1380). The handle for Daylight.Unhook, or nil.
function Daylight.Chat.OnLines(cb)
    local B, me = box(), ns.me
    if not (fn(B, "Glows") and fn(me, "Hook")) then return nil end
    return call(me.Hook, B, "Glows", cb)
end

-- The words Daylight UI marks in the chat, the player's name with them, in lower case, as keys (internal Extras.Words).
function Daylight.Chat.AlertWords()
    local out, list = {}, call(fn(chatTable("Extras"), "Words"))
    for _, w in ipairs(type(list) == "table" and list or {}) do out[w:lower()] = true end
    return out
end

-- The lines frames of the chat's panels (internal Box.main.frame and Box.side.frame).
function Daylight.Chat.LineFrames()
    local out = {}
    for _, side in ipairs({ false, true }) do
        local P = Daylight.Chat.Pane(side)
        if P and type(P.frame) == "table" then out[#out + 1] = P.frame end
    end
    return out
end

-- The Reply boxes of Daylight UI's whispers window and of its conversation card (internal Hub.Thread, Convo.Thread), each once it is made.
function Daylight.Chat.Replies()
    local out = {}
    for _, name in ipairs({ "Hub", "Convo" }) do
        local t = call(fn(chatTable(name), "Thread"))
        if type(t) == "table" and type(t.input) == "table" then out[#out + 1] = t.input end
    end
    return out
end

-- Whether Daylight UI's chat is on its Classic style, by its setting or the game's controller
-- mode (internal Box.On, Box.lua 70: what places the game's typing box, Chat.lua 620-660). The
-- saved style when Box.On cannot be read.
function Daylight.Chat.Classic()
    local cns = moduleNs("Chat")
    local B = cns and cns.Box
    if fn(B, "On") then
        local ok, on = DUI.SafeReturn(B.On)
        if ok then return on ~= true end
    end
    return Daylight.Chat.Setting("style") == "classic"
end

-- Whether Daylight UI's chat box is drawn in its Daylight style now: its tab row is shown
-- (internal Box.main.row, shown by Box.Apply while Box.On, Box.lua 1764-1765). In a fight a
-- style change waits for the fight's end before Box.Apply runs (Core.lua 1001-1004), while
-- Box.On reads the new style at once. True when the row cannot be read.
function Daylight.Chat.Drawn()
    local row = Daylight.Chat.TabRow()
    if not (row and fn(row, "IsShown")) then return true end
    return row:IsShown() == true
end

-- Whether a plugin stands in for Daylight UI's chat (me.StandIn "chat", internal
-- APIReport.StoodIn, API.lua 3045). PenUltimate UI never does, so it is always another plugin.
function Daylight.Chat.StoodIn()
    local R = type(DUI) == "table" and DUI.APIReport
    return fn(R, "StoodIn") ~= nil and call(R.StoodIn, "chat") == true
end

-- The plugin Daylight UI's hold list names for a setting (internal APIReport.HeldBy, API.lua
-- 2966-2975), or nil.
function Daylight.HeldBy(scope, path)
    local R = type(DUI) == "table" and DUI.APIReport
    local who = fn(R, "HeldBy") and call(R.HeldBy, scope, path) or nil
    return type(who) == "string" and who or nil
end

-- Calls cb() whenever a plugin starts or stops a paint, a hook or a text (internal DUI.On
-- "PluginsChanged", fired after a new painter's first paint, API.lua 623-645). Lasts the session.
-- False when DUI.On is missing.
function Daylight.OnPluginsChanged(cb)
    if not fn(DUI, "On") then return false end
    DUI.SafeReturn(DUI.On, "PluginsChanged", cb)
    return true
end

-- Calls cb() whenever a plugin takes or gives back a stand-in (internal DUI.On "StandInChanged",
-- API.lua 3096, 3121, 3135). Lasts the session. False when DUI.On is missing.
function Daylight.OnStandIn(cb)
    if not fn(DUI, "On") then return false end
    DUI.SafeReturn(DUI.On, "StandInChanged", cb)
    return true
end

-- Calls cb() whenever the game's controller mode turns on or off (internal DUI.On "PadChanged",
-- Pad.lua 1632-1641, on INPUT_DEVICE_INTERFACE_TRANSITION). Daylight UI's chat reads controller
-- mode at once (Box.On, Box.lua 70) and redraws after a fight (Chat.lua 1496). Lasts the session.
-- False when DUI.On is missing.
function Daylight.OnPadChanged(cb)
    if not fn(DUI, "On") then return false end
    DUI.SafeReturn(DUI.On, "PadChanged", cb)
    return true
end

-- Ends a hook (public me.Unhook).
function Daylight.Unhook(handle)
    local me = ns.me
    if handle ~= nil and fn(me, "Unhook") then quietly(me.Unhook, handle) end
end

-- Whether a paint, hook or hold handle is still running: false for nil, for the false a refused
-- me.Hook returns (API.lua 4003-4017) and for a table Daylight UI has marked dead (internal
-- field, API.lua 584-587, 4222-4224). Any other handle cannot say, so it counts as running.
function Daylight.Alive(handle)
    if handle == nil or handle == false then return false end
    return type(handle) ~= "table" or handle.dead ~= true
end

-- Ends a hold or a hook (public API.Off).
function Daylight.Release(handle)
    if handle ~= nil and fn(API, "Off") then call(API.Off, handle) end
end

-- The chat box's tabs { name, combat, side, unread }, and the picked index, or nil (public
-- API.ChatTabs).
function Daylight.Chat.Tabs()
    local list = fn(API, "ChatTabs") and call(API.ChatTabs)
    if type(list) ~= "table" or #list == 0 then return nil end
    local out, picked = {}, 1
    for i, t in ipairs(list) do
        out[i] = { name = t.name, combat = t.combat, side = t.side, unread = t.unread, picked = t.picked }
        if t.picked then picked = i end
    end
    return out, picked
end

-- == Chat tabs drawn by PenUltimate UI (public 1.23 and 1.26) ==

-- The public calls PenUltimate UI's own tabs need. Each runs the code a click on Daylight UI's
-- tabs runs, which renumbers each tab's messages and filters.
local TAB_CALLS = { "ChatTabs", "SelectChatTab", "AddChatTab", "RemoveChatTab", "MoveChatTab",
    "SetChatTabSide", "RenameChatTab", "ShowChatChannels" }

-- Whether PenUltimate UI can draw the chat's tabs: the public hide and every tab call are there.
function Daylight.Chat.CanDrawTabs()
    if not fn(ns.me, "HideChatTabs") then return false end
    for _, name in ipairs(TAB_CALLS) do
        if not fn(API, name) then return false end
    end
    return true
end

-- Moves tab from to to; the others close up (public API.MoveChatTab).
function Daylight.Chat.Move(from, to) return call(fn(API, "MoveChatTab"), from, to) end

-- Removes tab i; false for the corner panel's last tab (public API.RemoveChatTab).
function Daylight.Chat.Remove(i) return call(fn(API, "RemoveChatTab"), i) == true end

-- Moves tab i to the second panel (on) or back (public API.SetChatTabSide).
function Daylight.Chat.SetSide(i, on) return call(fn(API, "SetChatTabSide"), i, on == true) == true end

-- Renames tab i (public API.RenameChatTab).
function Daylight.Chat.Rename(i, name) return call(fn(API, "RenameChatTab"), i, name) == true end

-- Opens Daylight UI's Channels window for tab i (public API.ShowChatChannels).
function Daylight.Chat.Channels(i) return call(fn(API, "ShowChatChannels"), i) end

-- A new tab at the end, picked, and for a plain tab its Channels window opened, as Daylight
-- UI's own "+" does (public API.AddChatTab, SelectChatTab, ShowChatChannels). Its index, or nil.
function Daylight.Chat.New(combat, side)
    local n = call(fn(API, "AddChatTab"), combat == true, side == true)
    if type(n) ~= "number" then return nil end
    Daylight.Chat.Pick(n)
    if not combat then Daylight.Chat.Channels(n) end
    return n
end

-- Daylight UI's tabs out of their strip (true) or back (false) (public me.HideChatTabs).
function Daylight.Chat.HideTabs(on)
    local me = ns.me
    return fn(me, "HideChatTabs") ~= nil and call(me.HideChatTabs, on == true) == true
end

-- Calls back() after Daylight UI's tabs come back to their strip, whoever brought them back.
-- Daylight UI has no public event or quiet status read for who holds the tabs, so this hooks
-- internal Box.HideTabs, which public me.HideChatTabs(false) runs once the holder has let go
-- (API.lua:3584-3588; DaylightUI_Chat/Box.lua:1183-1189). False when the hook can't be made.
local tabsBack, tabsHooked
function Daylight.Chat.WatchTabsBack(back)
    tabsBack = back
    if tabsHooked then return true end
    local B = box()
    if not fn(B, "HideTabs") or type(hooksecurefunc) ~= "function" then return false end
    tabsHooked = true
    hooksecurefunc(B, "HideTabs", function(on)
        if on ~= true and tabsBack then tabsBack() end
    end)
    return true
end

-- The strip a pane's tabs sit in: the corner panel's (public GetFrame("chattabs")) or the
-- second panel's (internal Box.side.strip), or nil.
function Daylight.Chat.Strip(side)
    if not side then
        local f = call(fn(API, "GetFrame"), "chattabs")
        return type(f) == "table" and fn(f, "GetWidth") and f or nil
    end
    local B = box()
    local f = B and type(B.side) == "table" and B.side.strip
    return type(f) == "table" and fn(f, "GetWidth") and f or nil
end

-- One of the chat's two panels (internal Box.main and Box.side), or nil.
function Daylight.Chat.Pane(side)
    local B = box()
    local P = B and B[side and "side" or "main"]
    return type(P) == "table" and P or nil
end

-- The second panel's frame and its lines' spot, or nil before Daylight UI has built them (Box.lua 1629-1665).
-- The frame shows, fades and scales with the panel.
function Daylight.Chat.SidePanel()
    local P = Daylight.Chat.Pane(true)
    if P and fn(P.panel, "GetParent") and fn(P.area, "GetWidth") then return P.panel, P.area end
end

-- Starts moving a panel with the pointer, and ends it, as a drag of Daylight UI's own tab row does (internal
-- Box.MoveStart and Box.MoveStop, Box.lua 805-833): never while locked or in a fight, and the place saved with
-- its unlock handle's. MoveStart returns whether the panel moves.
function Daylight.Chat.MoveStart(side)
    local B, P = box(), Daylight.Chat.Pane(side)
    if not (P and P.holder and fn(B, "MoveStart") and fn(B, "MoveStop")) then return false end
    call(B.MoveStart, P)
    return P.moving == true
end

function Daylight.Chat.MoveStop(side) call(fn(box(), "MoveStop"), Daylight.Chat.Pane(side)) end

-- Whether the pointer is over a panel that shows.
function Daylight.Chat.Over(side)
    local P = Daylight.Chat.Pane(side)
    local f = P and P.holder
    return fn(f, "IsMouseOver") ~= nil and f:IsVisible() and f:IsMouseOver() == true
end

-- What copies the second panel's lines, as Daylight UI's icon there does (internal Copy.Show, Box.lua 1388), or
-- nil. Public API.ChatAction("copy") copies the corner panel's.
function Daylight.Chat.SideCopy()
    local C, P = chatTable("Copy"), Daylight.Chat.Pane(true)
    if not (fn(C, "Show") and P and P.frame) then return nil end
    return function() call(C.Show, P.frame) end
end

-- Daylight UI's one-line text prompt (internal Widgets.Prompt): title, start text, done(text).
function Daylight.Prompt(title, text, done)
    local W = type(DUI) == "table" and DUI.Widgets
    if not fn(W, "Prompt") then return false end
    call(W.Prompt, title, text, done)
    return true
end

-- Selects tab i and points the typing box at it, as a click does (public API.SelectChatTab).
function Daylight.Chat.Pick(i)
    return fn(API, "SelectChatTab") ~= nil and call(API.SelectChatTab, i) == true
end

-- == Chat header icons drawn by PenUltimate UI (public 1.28 icon rows, 1.26 chat actions) ==

-- Whether PenUltimate UI can draw the chat's header icons: the public hide, the row read, the
-- actions and the release are there.
function Daylight.Chat.CanDrawIcons()
    return fn(ns.me, "HideIcon") ~= nil and fn(API, "Icons") ~= nil and fn(API, "ChatAction") ~= nil
        and fn(API, "Off") ~= nil
end

-- Takes icon key out of row "chat" or "chatside" (public me.HideIcon). The handle for
-- Daylight.Release, or nil when Daylight UI refuses (another plugin hides it).
function Daylight.Chat.HideIcon(row, key)
    local me = ns.me
    return fn(me, "HideIcon") and call(me.HideIcon, row, key) or nil
end

-- A row's icons left to right, { key, shown, heldBy } each (public API.Icons), or {}.
function Daylight.Chat.Icons(row)
    local list = call(fn(API, "Icons"), row)
    return type(list) == "table" and list or {}
end

-- Runs a header icon's action: "whispers", "voice", "copy" or "lock" (public
-- API.ChatAction). False when it is missing or refused.
function Daylight.Chat.Action(name) return call(fn(API, "ChatAction"), name) == true end

-- The game's chat menu button, unseen over frame (public me.ChatMenuButton). The handle for
-- Daylight.Release, or nil (missing call, or another plugin has it).
function Daylight.Chat.MenuButton(frame)
    local me = ns.me
    return fn(me, "ChatMenuButton") and call(me.ChatMenuButton, frame) or nil
end

-- Unread whisper lines, the number on the whispers icon (public API.ChatWhispersUnread), 0 when
-- unknown.
function Daylight.Chat.WhispersUnread()
    local n = call(fn(API, "ChatWhispersUnread"))
    return type(n) == "number" and n or 0
end

-- Calls back(row, key) after another plugin lets go of its hide on an icon. Daylight UI has no
-- public event for it, so this hooks internal Widgets.IconDrop, which API.Off runs for each
-- hold it ends (API.lua:181-183; Options/Widgets.lua:2107-2117). The hide must be gone after
-- the drop. False when the hook can't be made.
local iconsBack, iconsHooked
function Daylight.Chat.WatchIconsBack(back)
    iconsBack = back
    if iconsHooked then return true end
    local W = type(DUI) == "table" and DUI.Widgets
    if not (fn(W, "IconDrop") and fn(W, "IconHeld")) or type(hooksecurefunc) ~= "function" then return false end
    iconsHooked = true
    hooksecurefunc(W, "IconDrop", function(h)
        if type(h) ~= "table" or h.what ~= "hide" or h.owner == addon or not iconsBack then return end
        if call(W.IconHeld, h.row, h.key, "hide") ~= nil then return end
        iconsBack(h.row, h.key)
    end)
    return true
end

-- == General ==

local function fadeTo(region, alpha, speed)
    if fn(API, "Fade") then call(API.Fade, region, alpha, speed) else region:SetAlpha(alpha) end
end

-- Eases a frame of PenUltimate UI's to alpha (public API.Fade, Daylight UI's motion setting
-- respected); speed "FAST", "NORMAL" or "SLOW". Sets it at once when the call is missing.
function Daylight.Fade(region, alpha, speed)
    fadeTo(region, alpha, speed)
end

-- Sets region's alpha at once and ends a running Fade of it, whatever the motion setting. It
-- starts no fade. API.Fade only sets a hidden region's alpha and leaves its ease running, so
-- the region shows for the call.
function Daylight.FadeStop(region, alpha)
    local shown = region:IsShown()
    if not shown then region:Show() end
    fadeTo(region, alpha, 0)
    if not shown then region:Hide() end
end

-- Whether a font file has the Russian alphabet (internal Style.HasCyrillic: Daylight UI's font
-- list marks its faces). Without it only the game's Cyrillic font counts.
function Daylight.HasCyrillic(file)
    if type(file) ~= "string" then return false end
    if ns.Media.CYRILLIC[file] then return true end
    local S = type(DUI) == "table" and DUI.Style
    if fn(S, "HasCyrillic") and call(S.HasCyrillic, file) == true then return true end
    return file:lower():match("([^\\/]+)$") == ns.Media.CYRILLIC_FILE
end

-- Escape for a window of PenUltimate UI's, as Daylight UI's own windows get it (internal
-- Motion.EscapeFor: a hidden stand-in on the game's Escape list whose hiding calls close).
-- Returns a handle for Daylight.EscapeShown, or nil: then Escape leaves the window open.
function Daylight.EscapeFor(close)
    local M = type(DUI) == "table" and DUI.Motion
    return fn(M, "EscapeFor") and call(M.EscapeFor, close) or nil
end

-- Puts the stand-in on (the window opened) or off without closing (the window closed).
function Daylight.EscapeShown(esc, on)
    local M = type(DUI) == "table" and DUI.Motion
    if esc and fn(M, "EscapeShown") then call(M.EscapeShown, esc, on) end
end

-- How long a speed takes, in seconds (public API.Speed), 0.12 for FAST when unknown.
function Daylight.Speed(speed)
    local t = type(API) == "table" and type(API.Speed) == "table" and API.Speed[speed]
    return type(t) == "number" and t or 0.12
end

function Daylight.MotionOn()
    local v = call(fn(API, "MotionOn"))
    return v ~= false
end

-- Daylight UI's bar animations on a bar of PenUltimate UI's (public API.BarMotion): kind "cast" or
-- "swing", style a key of API.BarMotions() or "none". False when refused or missing.
function Daylight.BarMotion(bar, kind, style, unit)
    return call(fn(API, "BarMotion"), bar, kind, style or "none", unit) == true
end

-- The same on a Settings Preview's bar. API.BarMotion keeps every bar it is given and works on it again at each style
-- change, whether it shows or not; this one keeps nothing with Daylight UI. The style's own drawing runs on a record
-- of PenUltimate UI's in the shape BarFx.Track makes (internal BarFx.DEFS, Pick, FILL_SUB). Flow copies the colors Daylight
-- UI painted a fill in, and it painted none of PenUltimate UI's, so Flow draws nothing here as it draws nothing live.
-- class: the token the player's accent is read for. Call again after the bar's size, colors or style change. False
-- when missing.
local sampleMotion = setmetatable({}, { __mode = "k" })
function Daylight.SampleMotion(bar, kind, style, class)
    local B = type(DUI) == "table" and DUI.BarFx
    if not (type(B) == "table" and type(B.DEFS) == "table" and fn(B, "Pick")) then return false end
    local s = sampleMotion[bar]
    if not s then
        if (style or "none") == "none" then return true end
        s = { bar = bar, kind = kind, speed = 1, flip = false, pieces = {} }
        s.cfg = function(key) if key == "style" then return s.picked end end
        sampleMotion[bar] = s
    end
    s.picked = style or "none"
    s.style = call(B.Pick, s)
    for key, p in pairs(s.pieces) do
        if key ~= s.style and B.DEFS[key] then call(B.DEFS[key].show, s, p, false) end
    end
    if not s.style then return true end
    bar:GetStatusBarTexture():SetDrawLayer("ARTWORK", B.FILL_SUB)
    local def = B.DEFS[s.style]
    if not def then return true end
    local p = s.pieces[s.style] or call(def.build, s)
    if not p then return false end
    s.pieces[s.style] = p
    local w, h = bar:GetWidth(), bar:GetHeight()
    if w > 0 then call(def.layout, s, p, w, h) end
    call(def.show, s, p, call(def.paint, s, p, nil, Daylight.ClassAccent(class, true), 1) ~= false)
    return true
end

-- == Daylight UI's own makers in a Settings Preview (internal: core Style Text, SetTextSize, DressText, Untrack, Accent,
-- AccentSweep, AccentPair, RestColorsOf, BackColor, LookOf; Palette.Paint; ShellGlow Colors, Untracked; Gradients KeyFor) ==
--
-- A surface's preview is drawn by Daylight UI's own makers of texts and shells. They note each piece in the lists
-- Daylight UI paints again after a change of style, whether it shows or not. So a preview's pieces are taken off
-- those lists as its draw ends, and get what a repaint would give them at its next draw. And what is colored by the
-- player's class takes token, so no draw asks the game for it.

local textSize = setmetatable({}, { __mode = "k" })   -- a preview's text -> the size Daylight UI last gave it

local lookOf = setmetatable({}, { __mode = "k" })     -- a look of the player's -> the same in a class's own colors
local piecesOf = setmetatable({}, { __mode = "k" })   -- a preview's root -> its texts and shells as keys

-- The stand-ins that give what is the player's class's token's. {} without a token.
function Daylight.Classed(token)
    local S, G, Glow = DUI.Style, DUI.Gradients, DUI.ShellGlow
    local list = {}
    local function put(t, name, f) if fn(t, name) then list[#list + 1] = { t, name, f(t[name]) } end end
    if type(token) ~= "string" then return list end
    local tones = Daylight.GroupAuras.ClassTones(token)
    put(G, "KeyFor", function(real) return function(unit) return unit == "player" and token or real(unit) end end)

    -- A look of the player's with its class colors told as custom ones.

    local function told(look)
        if type(look) ~= "table" or not tones.class then return look end
        local keys = {}
        for _, part in ipairs({ { "borderColor", "borderCustom" }, { "shadowColor", "shadowCustom" } }) do
            if look[part[1]] == "class" then keys[part[1]], keys[part[2]] = "custom", tones.class end
        end
        if next(keys) == nil then return look end
        local mine = lookOf[look] or setmetatable({}, { __index = look })
        lookOf[look] = mine
        for k in pairs(mine) do mine[k] = nil end
        for k, v in pairs(keys) do mine[k] = v end
        return mine
    end
    put(S, "RestColorsOf", function(real)
        return function(look, heavy) return real(told(type(look) == "table" and look or call(S.LookOf)), heavy) end
    end)
    put(S, "BackColor", function(real)
        return function(look)
            local l, base, c = call(S.LookOf, look), S.BACKGROUND, { call(fn(S, "RawClassColor"), token) }
            if not (type(l) == "table" and l.windowTint == "class" and type(base) == "table") then return real(look) end
            if not c[1] then return base end
            local k, out = tonumber(S.CLASS_BACK_MIX) or 0, {}
            for i = 1, 3 do out[i] = base[i] + (c[i] * 0.5 - base[i]) * k end
            return out
        end
    end)
    if tones.accent then
        local lo, hi, mid = tones.accent[1], tones.accent[2], Daylight.ClassAccent(token)
        local pair = lo ~= hi
        put(S, "Accent", function() return function() return mid[1], mid[2], mid[3] end end)
        put(S, "AccentSweep", function() return function() return pair and "class" or nil end end)
        put(S, "AccentPair", function() return function() if pair then return lo, hi end end end)
        put(S, "AccentAt", function()
            return function(t)
                if not pair or type(t) ~= "number" then return mid[1], mid[2], mid[3] end
                t = math.max(0, math.min(1, t))
                return lo[1] + (hi[1] - lo[1]) * t, lo[2] + (hi[2] - lo[2]) * t, lo[3] + (hi[3] - lo[3]) * t
            end
        end)
    end
    put(Glow, "Colors", function(real)
        return function(spec, s, over)
            if type(over) ~= "table" and spec.color == "class" and tones.class then return tones.class, tones.class end
            if type(over) ~= "table" and spec.color == "classGradient" and tones.pair then return tones.pair[1], tones.pair[2] end
            return real(spec, s, over)
        end
    end)
    return list
end

-- Runs f, which has Daylight UI make or draw what stands under frame root, for a player of class token. True when f
-- ran to its end.
function Daylight.Privately(root, token, f)
    local S, P, Glow = DUI.Style, DUI.Palette, DUI.ShellGlow
    if not (fn(S, "Untrack") and fn(S, "SetTextSize") and fn(S, "Text") and fn(P, "Paint")) then return false end
    local text, resize, dress, shell = S.Text, S.SetTextSize, S.DressText, S.Shell
    local pieces = piecesOf[root] or {}
    piecesOf[root] = pieces
    local list = Daylight.Classed(token)
    local function stand(t, name, f2) if fn(t, name) then list[#list + 1] = { t, name, f2 } end end
    stand(S, "Text", function(parent, size, ...)
        local fs = text(parent, size, ...)
        textSize[fs], pieces[fs] = size, true
        return fs
    end)
    stand(S, "Shell", function(frame, ...)
        local made = shell(frame, ...)
        if made then pieces[made] = true end
        return made
    end)
    stand(S, "SetTextSize", function(fs, size)
        textSize[fs], pieces[fs] = size, true
        return resize(fs, size)
    end)
    stand(S, "DressText", function(fs, size, ...)
        if size ~= nil and type(fs) == "table" then textSize[fs], pieces[fs] = size, true end
        return dress(fs, size, ...)
    end)
    stand(P, "Paint", function(obj, method, c, alpha)
        local set = type(obj) == "table" and type(c) == "table" and obj[method]
        if type(set) ~= "function" then return end
        if type(alpha) == "nil" then alpha = c[4] end
        if type(alpha) == "nil" then alpha = 1 end
        set(obj, c[1], c[2], c[3], alpha)
    end)
    stand(Glow, "Untracked", function() end)
    return Daylight.StandIn(list, function()
        for piece in pairs(pieces) do if textSize[piece] then resize(piece, textSize[piece]) end end
        local ok = Daylight.Run(f)
        for piece in pairs(pieces) do S.Untrack(piece) end
        if not ok then error("a preview was not drawn", 0) end
    end)
end

-- The bar animation choices (public API.BarMotions): { { key, label } }, "none" first.
function Daylight.BarMotions()
    local values, order = call(fn(API, "BarMotions"))
    local out = {}
    if type(values) ~= "table" or type(order) ~= "table" then return { { "none", "None" } } end
    for _, k in ipairs(order) do
        if type(values[k]) == "string" then out[#out + 1] = { k, values[k] } end
    end
    return out
end

-- Why Daylight UI's options have no page id now, or nil when they have it. A module that is off registers no
-- pages (internal Options.GetPage and GetModule, internals.md). Without GetPage every page counts as there.
function Daylight.PageMissing(id)
    local get = fn(type(DUI) == "table" and DUI.Options, "GetPage")
    if not get or call(get, id) then return nil end
    local name = id:match("^(%a+)%.")
    local mod = name and call(fn(DUI, "GetModule"), DUI, name)
    if type(mod) == "table" and not mod.enabled then return (mod.label or name) .. " is off in Daylight UI." end
    return "This version of Daylight UI has no such page."
end

-- Daylight UI's color for a power token { r, g, b } (0..1): its own override (mana) softened
-- toward gray by General softness and brightness, as its own bars draw it. Internal
-- (Style.PowerColor, internals.md); nil when absent, and the caller falls back to the game's.
function Daylight.PowerColor(token)
    if type(token) ~= "string" then return nil end
    local r, g, b = call(fn(type(DUI) == "table" and DUI.Style, "PowerColor"), token)
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return nil end
    return { r, g, b }
end

-- Opens the game's color picker the way Daylight UI's own swatches do (internal
-- DUI.Widgets.OpenColorPicker): onChange({ r, g, b }) on each pick, each step of a held drag
-- included (its onPreview, D15), and with the start color on Cancel. False when it is missing.
-- onClose(), when given, runs once the picker closes (Okay or Cancel), after Daylight UI's own
-- last pick; at once when no picker shows after opening. A picker opened again while one is
-- open closes the earlier one first.
local pickerClose, pickerHooked
local function closePicker()
    local close = pickerClose
    pickerClose = nil
    if close then close() end
end

function Daylight.OpenColorPicker(start, onChange, onClose)
    local W = type(DUI) == "table" and DUI.Widgets
    local open = fn(W, "OpenColorPicker")
    if not open then return false end
    closePicker()
    call(open, { start[1], start[2], start[3] }, onChange, nil, onChange)
    if not onClose then return true end

    -- Hooked after Daylight UI's own OnHide, which hands on a pick still held.

    local cp = rawget(_G, "ColorPickerFrame")
    if type(cp) == "table" and cp.IsShown and cp.HookScript and cp:IsShown() then
        if not pickerHooked then
            pickerHooked = true
            cp:HookScript("OnHide", closePicker)
        end
        pickerClose = onClose
    else
        onClose()
    end
    return true
end

-- Closes the color picker a control of PenUltimate UI's opened, keeping its last pick.
function Daylight.CloseColorPicker()
    if pickerClose then ColorPickerFrame:Hide() end
end

-- Whether a production module's Daylight UI sources are reachable now.
local SOURCES = {
    meter = function() return fn(API, "MeterRows") ~= nil and fn(API, "MeterWindows") ~= nil end,
    threat = function() return threatMeter() ~= nil end,
    chat = function() return box() ~= nil end,
}

function Daylight.Available(name)
    local test = SOURCES[name]
    return test ~= nil and test() == true
end

-- == Enemy nameplates (docs/tasks/p2-plates.yaml; internals.md "Nameplates") ==
--
-- PenUltimate UI paints Daylight UI's nameplates through the public me.Paint("nameplate") with no
-- claim, so Daylight UI keeps painting every plate itself. The reads below are internals of the
-- Nameplates module's plate (DaylightUI_Nameplates/Plate.lua at v3.0), each detected before use;
-- a missing one reads as nothing and the plate keeps Daylight UI's look.

Daylight.Plates = {}

local function plateNs() return moduleNs("Nameplates") end

-- Whether the Nameplates module is on and its Plate table is there.
function Daylight.Plates.Available()
    local n = plateNs()
    return type(n) == "table" and type(n.Plate) == "table" and fn(n.Plate, "PlaceSpots") ~= nil
end

-- The paint on every nameplate, claiming nothing; a handle for Daylight.Plates.Off.
function Daylight.Plates.Paint(paint)
    local me = ns.me
    if not fn(me, "Paint") then return nil end
    return call(me.Paint, "nameplate", paint, { owns = {} })
end

-- removed(frame) when Daylight UI lets a plate go (public FrameRemoved); a handle.
function Daylight.Plates.OnRemoved(removed)
    local me = ns.me
    if not fn(me, "On") then return nil end
    return call(me.On, "FrameRemoved", function(kind, frame)
        if kind == "nameplate" then removed(frame) end
    end)
end

function Daylight.Plates.Off(handle)
    if handle and fn(API, "Off") then call(API.Off, handle) end
end

-- A public Nameplates setting.
function Daylight.Plates.Setting(key) return Daylight.Setting("Nameplates", key) end

-- == Standalone buff and debuff bars (docs/tasks/p2-buffs.yaml) ==
--
-- All public: me.Paint("aura") (API 1.19), API.Off and API.IsModuleEnabled. The aura kind is
-- shared with the unit frames' icons; Buffs.lua tells the bars' buttons apart by their info.

Daylight.Buffs = {}

-- Whether Daylight UI's Buffs module is on.
function Daylight.Buffs.Available() return call(fn(API, "IsModuleEnabled"), "Buffs") == true end

-- The paint on every aura icon, claiming owns (a list of part names); a handle for Off, or nil.
function Daylight.Buffs.Paint(paint, owns)
    local me = ns.me
    if not fn(me, "Paint") then return nil end
    return call(me.Paint, "aura", paint, { owns = owns or {} })
end

function Daylight.Buffs.Off(handle)
    if handle and fn(API, "Off") then call(API.Off, handle) end
end

-- Has Daylight UI style every icon of both bars again (internal Buffs BL.EachBar and a bar's Restyle, Bar.lua:824,
-- 1419), which waits by itself while the client locks them.
function Daylight.Buffs.Restyle()
    local BL = moduleNs("Buffs")
    call(fn(BL, "EachBar"), function(bar) if fn(bar, "Restyle") then bar:Restyle() end end)
end

-- The player's PenUltimate UI settings, also before Daylight UI brings the module up (internal: DB.Module, as it does itself then).
function Daylight.Settings() return DUI.DB.Module("PenUltimateUI", DUI:GetModule("PenUltimateUI").defaults) end

-- Has cb(btn, parts, info) run for each button of the bars the game makes while it locks them (internal: core APIReport.MadeShared, which
-- Daylight UI's bars call as a button is made). The game locks a button once it is made, and Daylight UI holds every painter until the lock
-- lifts, which in a raid is on the way out. A weapon enchant the game does not draw is a plain button (no cooldown), made before it has
-- its size and laid out again as the enchants change, so its cb runs as each layout ends, which shows it (Bar.lua LayoutWeapons).
function Daylight.Buffs.OnLocked(cb)
    if not fn(DUI.APIReport, "MadeShared") or not fn(DUI, "Restricted") then return end
    quietly(ns.me.Hook, DUI.APIReport, "MadeShared", function(kind, btn, parts, info)
        if kind ~= "aura" then return end
        if type(info) == "table" and info.weapon and not parts.cooldown then
            hooksecurefunc(btn, "Show", function() if DUI.Restricted() then Daylight.Run(cb, btn, parts, info) end end)
        elseif DUI.Restricted() then
            cb(btn, parts, info)
        end
    end)
end

-- The size of a bar's button as Daylight UI set it, in its own units (internal: Widgets.Fit's edgeShape), or nil.
function Daylight.Buffs.SizeOf(btn)
    local s = btn.edgeShape
    if type(s) == "table" and type(s.w) == "number" and type(s.h) == "number" then return s.w, s.h end
end

-- == The room between a bar's rows and icons (internal: Buffs BL.Bar and BL.DebuffBar, their GroupLayout, ContainerOffset, Size,
-- Height, Setting, Scale, IsDebuff, Rows, ApplyFlow, PlaceContainer and MarkDirty) ==
--
-- Daylight UI leaves room for half a time over each row. A look with something under its icons asks for that much in its place.
--
-- Under such a look every gap in a row is as wide. Daylight UI adds 5 where one category of buffs ends (Bar.lua GroupLayout),
-- which is none here until the player sets another, and leaves the spacing alone after the weapon enchants it draws
-- itself (LayoutWeapons). Icons also stand whole px apart: off them, the screen draws one gap a px wider than the next.

do
local room              -- the room under an icon of a size, in the bar's units (nil: Daylight UI's rows)

local function roomy(bar)
    for _, name in ipairs({ "GroupLayout", "ContainerOffset", "Size", "Height", "Setting", "Scale", "IsDebuff", "Rows" }) do
        if not fn(bar, name) then return false end
    end
    return true
end

local function gapOf(bar) return bar:Setting("spacing") + room(bar:Size()) end

-- One px in the bar's units. A live bar's own frame is the game's, so its holder, at scale 1, is read.
local function pxOf(bar)
    if bar.holder then return ns.Geometry.Px(bar.holder, 1) / bar:Scale() end
    return ns.Geometry.Px(bar.frame, 1)
end

local CATEGORY_GAP = "settings.categoryGap"
function Daylight.Buffs.CategoryGapUnset() return Daylight.IsDefault("Buffs", CATEGORY_GAP) == true end

-- A bar's own reads of its settings. Its LayoutWeapons puts the category gap alone after the enchants, so that has the spacing in it.
local function setting(original, bar, key)
    local v = original(bar, key)
    if not room or type(v) ~= "number" or not bar.frame then return v end
    if key == "spacing" then return ns.Geometry.EvenGap(original(bar, "iconSize"), v, pxOf(bar)) end
    if key == "categoryGap" then
        local px = pxOf(bar)
        return bar:Setting("spacing") + (Daylight.Buffs.CategoryGapUnset() and 0 or ns.Geometry.Snap(v / px) * px)
    end
    return v
end

local function groupLayout(original, bar, ...)
    local o = original(bar, ...)
    if room and type(o) == "table" then
        o.lineSpacing, o.groupLineSpacing = gapOf(bar), gapOf(bar)
        if bar.frame and not bar:IsDebuff() then o.groupSpacing = o.groupSpacing - bar:Setting("spacing") end
    end
    return o
end

local function containerOffset(original, bar, ...)
    local x, y = original(bar, ...)
    if room and type(y) == "number" and y > 0 then y = bar:Height() + gapOf(bar) end
    return x, y
end

-- A bar of PenUltimate UI's own (NewSample) takes the live bars' room.
function Daylight.Buffs.SampleRoom(bar)
    if not roomy(bar) then return end
    local layout, offset, read = bar.GroupLayout, bar.ContainerOffset, bar.Setting
    function bar:Setting(key) return setting(read, self, key) end
    function bar:GroupLayout(...) return groupLayout(layout, self, ...) end
    function bar:ContainerOffset(...) return containerOffset(offset, self, ...) end
end

-- Has both bars lay their icons out again, after a change of the room or of what a px is.
function Daylight.Buffs.Relay()
    local BL = moduleNs("Buffs")
    for _, bar in pairs(type(BL) == "table" and { BL.Bar, BL.DebuffBar } or {}) do
        if roomy(bar) and bar.frame then
            call(fn(bar, "ApplyFlow"), bar)
            call(fn(bar, "MarkDirty"), bar)
            if bar.holder then call(fn(bar, "PlaceContainer"), bar) end
        end
    end
end

local wrapped = setmetatable({}, { __mode = "k" })
function Daylight.Buffs.Room(want)
    if want == room then return end
    room = want
    local BL = moduleNs("Buffs")
    if type(BL) ~= "table" or not fn(ns.me, "Wrap") then return end
    for _, bar in pairs({ BL.Bar, BL.DebuffBar }) do
        if roomy(bar) and not wrapped[bar] then
            wrapped[bar] = true
            quietly(ns.me.Wrap, bar, "Setting", setting)
            quietly(ns.me.Wrap, bar, "GroupLayout", groupLayout)
            quietly(ns.me.Wrap, bar, "ContainerOffset", containerOffset)
        end
    end
    Daylight.Buffs.Relay()
end

-- == Test mode's sample icons (internal: Buffs PreviewBar.lua's two frames, Widgets.CreateIconButton, Layout.Flow's rows,
-- BL.Preview.Active and BL.Fire) ==
--
-- Plain buttons that Daylight UI never hands to a painter. It styles one in full and places it last, so its SetPoint is
-- where a look goes on, and where its row takes the room asked for.

local TEST = { DaylightUIBuffsPreview = "buffs", DaylightUIDebuffsPreview = "debuffs" }
local heard

local function rowRoom(BL, btn, bar)
    local s = BL.DB.settings
    s = bar == "buffs" and s or s.debuff
    local live = bar == "buffs" and BL.Bar or BL.DebuffBar
    local w, h = Daylight.Buffs.SizeOf(btn)
    return h + s.spacing, math.ceil(BL.Widgets.TimeSize(w) / 2) + 1, live:Setting("spacing") - s.spacing + room(w)
end

-- Where the live bar would put an icon of a row that Daylight UI draws x along: past the last one of its row, whose places are in last.
local last = {}
local function along(BL, btn, bar, x, y)
    local live, was, w = bar == "buffs" and BL.Bar or BL.DebuffBar, last[bar], (Daylight.Buffs.SizeOf(btn))
    local at = 0
    if was and x ~= 0 and was.y == y then
        local s = BL.DB.settings
        local apart = math.abs(x - was.x) - w - (bar == "buffs" and s or s.debuff).spacing > 0.01
        at = was.at + (x < 0 and -1 or 1) * (w + live:Setting(bar == "buffs" and apart and "categoryGap" or "spacing"))
    end
    last[bar] = { x = x, y = y, at = at }
    return at
end

local function follow(btn, frame, bar)
    local BL, moving = moduleNs("Buffs"), false
    hooksecurefunc(btn, "SetPoint", function(_, edge, rel, at, x, y)
        if moving or not (heard and rel == frame and Daylight.Buffs.SizeOf(btn)) then return end
        if room then
            local h, had, want = rowRoom(BL, btn, bar)
            x = along(BL, btn, bar, x, y)
            moving = true
            y = y + math.floor(y / (h + had) + 0.5) * (want - had)
            btn:SetPoint(edge, rel, at, x, y)
            moving = false
            frame:SetHeight(math.max(frame:GetHeight(), select(2, Daylight.Buffs.SizeOf(btn)) - y))
        end
        local info = { bar = bar, helpful = bar == "buffs", test = true }
        if bar == "buffs" then
            info.timed = btn.entry and btn.entry.timed == true
        else
            info.timed, info.dispel = true, btn.sample and btn.sample.dispel
        end
        Daylight.Run(heard, btn, Daylight.Buffs.PartsOf(btn), info)
    end)
end

-- Has cb(btn, parts, info) run after each time Daylight UI draws one of test mode's icons; nil stops it. The ones on
-- screen are drawn again at once.
local followed = setmetatable({}, { __mode = "k" })
local watching = false
function Daylight.Buffs.OnTest(cb)
    heard = cb
    local BL = moduleNs("Buffs")
    if type(BL) ~= "table" or type(BL.Widgets) ~= "table" or not fn(ns.me, "Wrap") then return end
    local function note(btn, frame)
        local bar = frame and frame.GetName and TEST[frame:GetName() or ""]
        if not bar or followed[btn] then return end
        followed[btn] = true
        follow(btn, frame, bar)
    end
    if cb and not watching then
        watching = true
        quietly(ns.me.Wrap, BL.Widgets, "CreateIconButton", function(original, parent, ...)
            local btn = original(parent, ...)
            Daylight.Run(note, btn, parent)
            return btn
        end)
        for name in pairs(TEST) do
            local frame = rawget(_G, name)
            for _, btn in ipairs(frame and { frame:GetChildren() } or {}) do
                if btn.Icon and btn.Duration then note(btn, frame) end
            end
        end
    end
    if type(BL.Preview) == "table" and call(fn(BL.Preview, "Active")) == true then call(fn(BL, "Fire"), "AURAS_CHANGED") end
end
end

-- Hands the client fs as btn's timer, as Daylight UI's bars do (internals Style.SetAuraTime,
-- Style.lua:701, and the buff bar's warm curve Feel.TimeColor, Feel.lua:44; Bar.lua StyleButton
-- passes the curve on buffs and none on debuffs). Raises when either is missing or the client
-- refuses, so the caller can keep the order it had.
function Daylight.Buffs.SetTime(btn, fs, warm)
    local S = DUI and DUI.Style
    local set = fn(S, "SetAuraTime")
    if not set then error("Style.SetAuraTime unavailable", 2) end
    local color
    if warm then
        local BL = moduleNs("Buffs")
        local feel = BL and BL.Feel
        local curve = fn(feel, "TimeColor")
        if not curve then error("Buffs Feel.TimeColor unavailable", 2) end
        color = curve()
    end
    set(btn, fs, color)
end

-- == Buff and debuff bars for the Settings Preview (internal: Buffs BL.CreateBar, its bar's ApplyScale,
-- ApplyBackground, ApplyFlow, GroupLayout, SortDirection, InitButton, Restyle and RefreshCounts; BL.Spells.Sets,
-- BL.Classify.Resolve, BL.Layout.Flow and ConsolidateAllowed, BL.Categories.Order and Get, BL.Auras.BuffFilters,
-- DebuffFilters, DebuffGroup and DISPEL_FILTER, BL.Fire; core AuraLists.Changed) ==
--
-- A bar of Daylight UI's own making (Bar.lua BL.CreateBar) over a container of plain frames. It is on no list
-- of Daylight UI's, so nothing of its own reaches it, and Daylight UI's live code builds and styles its buttons.
-- Its groups are given here (sampleGroups), since Daylight UI's own pass (ApplyGroups) asks the game for the
-- group and holds the live icons' slides still. For the length of a draw Daylight UI is told of the fixtures' spells (Spells.Sets), reports no
-- button to plugins (APIReport.MadeShared, Painting) and restyles in a fight too (Restricted), since these
-- buttons are never the client's. All are put back before the draw returns.

do
local function buffsNs()
    local BL = moduleNs("Buffs")
    if type(BL) == "table" and fn(BL, "CreateBar") and type(BL.Layout) == "table" and fn(BL.Layout, "Flow")
        and type(BL.Spells) == "table" and fn(BL.Spells, "Sets") and type(BL.Classify) == "table" and fn(BL.Classify, "Resolve")
        and fn(BL.Layout, "ConsolidateAllowed") and type(BL.Categories) == "table" and fn(BL.Categories, "Order")
        and fn(BL.Categories, "Get") and type(BL.Auras) == "table" and fn(BL.Auras, "BuffFilters") and fn(BL.Auras, "DebuffFilters")
        and fn(BL.Auras, "DebuffGroup") and type(DUI.APIReport) == "table" and fn(DUI.Style, "Shell") and BL.DB then return BL end
    return nil
end

-- Calls cb() after each change of Daylight UI's buff categories, their colors, where a buff belongs, or the aura
-- lists, for the session: these run only as one of those settings changes, and each me.Hook has Daylight UI search every
-- global and its own tables (API.lua ours). Called again, it hooks only what was not there before.
local LOOKS = { CATEGORIES_CHANGED = true, CATEGORY_COLOR_CHANGED = true, OVERRIDES_CHANGED = true }
local followed = {}
function Daylight.Buffs.OnCategories(cb)
    local BL, lists = moduleNs("Buffs"), DUI.AuraLists
    if not fn(ns.me, "Hook") then return end
    if not followed.fire and fn(BL, "Fire") then
        followed.fire = quietly(ns.me.Hook, BL, "Fire", function(event) if LOOKS[event] then cb() end end)
    end
    if not followed.lists and fn(lists, "Changed") then followed.lists = quietly(ns.me.Hook, lists, "Changed", function() cb() end) end
end

local BAR_KEYS = { buff = "buffs.buff", debuff = "buffs.debuff" }

-- A bar of scope ("buff" or "debuff") on container frame, for a player of class token, or nil.
function Daylight.Buffs.NewSample(scope, frame, token)
    local BL = buffsNs()
    local bar = BL and call(BL.CreateBar, { scope = scope, moverKey = BAR_KEYS[scope] })
    if type(bar) ~= "table" then return nil end
    bar.frame = frame
    bar.groups, bar.buttons = {}, {}
    bar.consolidated, bar.memberCounts, bar.badged, bar.lastCount = {}, {}, {}, 0
    local bg = CreateFrame("Frame", nil, frame)
    bg:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    if not Daylight.Privately(frame, token, function() DUI.Style.Shell(bg, { look = bar:Look(), noBevel = true }) end) then return nil end
    bar.token = token
    bar.background = bg
    Daylight.Buffs.SampleRoom(bar)
    return bar
end

-- Tells bar's container its groups: a group for each buff category in the player's order, or the one the debuff
-- filter picks. sets: the spells of each category. group: { inGroup, inRaid }, what the player is in.
local function sampleGroups(BL, bar, sets, group)
    local c = bar.frame
    local function put(key, filter, o)
        if not bar.groups[key] then
            o.initializeFrame = function(btn) bar:InitButton(btn, key) end
            c:AddAuraGroup(key, filter, o)
            bar.groups[key] = true
            return
        end
        c:SetAuraGroupCandidateFilters(key, o.candidateFilters)
        c:SetAuraGroupLayout(key, o.layout)
        c:SetAuraGroupMaxFrameCount(key, o.maxFrameCount)
        c:SetAuraGroupSortMethod(key, nil, o.sortDirection)
    end
    local given = {}
    if bar:IsDebuff() then
        local key = call(BL.Auras.DebuffGroup) or "debuffs"
        given[key] = true
        put(key, key == "dispel" and BL.Auras.DISPEL_FILTER or "HARMFUL", { candidateFilters = BL.Auras.DebuffFilters(),
            sortDirection = bar:SortDirection(), maxFrameCount = math.huge, layout = bar:GroupLayout(1) })
        bar.debuffGroup = key
    else
        for i, id in ipairs(BL.Categories.Order()) do
            local cat = BL.Categories.Get(id)
            if cat then
                local one = not cat.hidden and BL.Layout.ConsolidateAllowed(cat, BL.DB.settings, group)
                given[id] = true
                bar.consolidated[id] = one or nil
                put(id, "HELPFUL", { candidateFilters = BL.Auras.BuffFilters(id, sets), sortDirection = bar:SortDirection(),
                    maxFrameCount = cat.hidden and 0 or one and 1 or math.huge, layout = bar:GroupLayout(i) })
            end
        end
    end
    for key in pairs(bar.groups) do
        if not given[key] then
            c:SetAuraGroupMaxFrameCount(key, 0)
            bar.consolidated[key] = nil
        end
    end
end

-- Runs Daylight UI's setup of sample bar for auras (each { id, name }) as the player's group stands (group), with
-- fill() between its groups and its counts, where the client would give the buttons their auras. True when it
-- ran to its end.
function Daylight.Buffs.DrawSample(bar, auras, group, fill)
    local BL = buffsNs()
    if not BL then return false end
    local R = DUI.APIReport
    local sets, made, painting, restricted = BL.Spells.Sets, R.MadeShared, R.Painting, DUI.Restricted
    local real = call(sets)
    if type(real) ~= "table" then return false end

    -- The spells Daylight UI knows, and the fixtures' by name, as it learns a buff it sees.

    local mine = { byCategory = {}, categorised = {}, category = {}, known = {} }
    for name, t in pairs(mine) do
        for k, v in pairs(real[name] or {}) do t[k] = v end
    end
    local copied = {}
    for _, a in ipairs(auras) do
        if not mine.known[a.id] then
            local cat = call(BL.Classify.Resolve, { kind = "aura", name = a.name }) or "other"
            if not copied[cat] then
                copied[cat] = {}
                for k, v in pairs(mine.byCategory[cat] or {}) do copied[cat][k] = v end
                mine.byCategory[cat] = copied[cat]
            end
            mine.byCategory[cat][a.id], mine.category[a.id], mine.known[a.id] = true, cat, true
            if cat ~= "other" then mine.categorised[a.id] = true end
        end
    end

    -- The counts on a category shown as one icon come from the fixtures too.

    bar.InvalidateMembers = function(self)
        self.membersCache, self.flow, self.freshEntries = nil, nil, {}
        for i, a in ipairs(auras) do
            self.freshEntries[i] = { kind = "aura", spellId = a.id, name = a.name, timed = true, expirationTime = a.left, index = i }
        end
    end
    BL.Spells.Sets = function() return mine end
    R.MadeShared, R.Painting = function() end, function() return false end
    DUI.Restricted = function() return false end
    local ok = Daylight.Privately(bar.frame, bar.token, function()
        bar:ApplyScale()
        bar:ApplyBackground()
        bar:ApplyFlow()
        bar:InvalidateMembers()
        sampleGroups(BL, bar, mine, group)
        bar:Restyle()
        fill()
        bar:RefreshCounts()
    end)
    BL.Spells.Sets, R.MadeShared, R.Painting, DUI.Restricted = sets, made, painting, restricted
    return ok == true
end

-- Daylight UI's port of the client's flow layout (Layout.lua): each element's place, and the row's size.
function Daylight.Buffs.Flow(bar, groups)
    local BL = buffsNs()
    return BL and call(BL.Layout.Flow, groups, bar:FlowOptions())
end

-- A button's parts and info as Daylight UI hands them to a painter (Bar.lua auraParts, InitButton).
function Daylight.Buffs.PartsOf(btn)
    return { icon = btn.Icon, edge = btn.Edge, edgeR = btn.EdgeR, caps = btn.Caps, shade = btn.Shade, duration = btn.Duration,
        count = btn.Count, cooldown = btn.Cooldown, badge = btn.Badge }
end
function Daylight.Buffs.SampleParts(bar, btn, group)
    return Daylight.Buffs.PartsOf(btn),
        { bar = bar:IsDebuff() and "debuffs" or "buffs", helpful = not bar:IsDebuff(), group = group }
end
end

-- == Totem timers (internal: ActionBars `ns.Totems.SkinTimers`; docs/tasks/p2-totems.yaml) ==
--
-- Daylight UI moves the game's totem timers (TotemFrame) above its player frame and dresses each
-- button in Totems.SkinTimers (DaylightUI_ActionBars/Totems.lua:356-369), which it runs after
-- every one of the game's timer updates. PenUltimate UI follows that pass with public me.Hook and
-- touches nothing of the game's or Daylight UI's: no hook on a game frame, no field on one.

Daylight.Totems = {}

do
local totems = { hook = nil }

local function totemsNs()
    local m = moduleNs("ActionBars")
    local T = m and m.Totems
    if type(T) == "table" and type(T.SkinTimers) == "function" then return T end
    return nil
end

-- Whether Daylight UI dresses the timers and PenUltimate UI can follow it.
function Daylight.Totems.Available() return totemsNs() ~= nil and fn(ns.me, "Hook") ~= nil end

-- Calls cb() after each of Daylight UI's timer passes; nil stops it. True while hooked. A
-- refused hook (me.Hook returns false, API.lua:4261-4275) leaves it unhooked and returns false.
function Daylight.Totems.OnSkin(cb)
    local me = ns.me
    if cb == nil then
        if totems.hook and fn(me, "Unhook") then call(me.Unhook, totems.hook) end
        totems.hook = nil
        return false
    end
    if totems.hook then return true end
    local T = totemsNs()
    if not (T and fn(me, "Hook")) then return false end
    local handle = call(me.Hook, T, "SkinTimers", function() cb() end)
    if type(handle) ~= "table" then return false end
    totems.hook = handle
    return true
end

-- Daylight UI's settings of its timers now: showTime, swipe, elements (never on retail, whose slots have none) and the
-- rest of Totems.Timers.
function Daylight.Totems.Timers()
    local T = totemsNs()
    return T and fn(T, "Timers") and T.Timers() or {}
end

-- The frames Daylight UI drew on the game's timer btn: { ring (its edge), top (its shade and both time texts) }, or nil
-- before it first dressed btn. It hangs the game's time text on top and the edge on the icon. mine(f): f is PenUltimate UI's.
function Daylight.Totems.Parts(btn, mine)
    local icon, text = btn.Icon, btn.Duration
    local top = type(text) == "table" and text.GetParent and text:GetParent()
    if not top or top == btn then return nil end
    for _, f in ipairs({ btn:GetChildren() }) do
        if f ~= top and f ~= icon and not mine(f) and f:GetNumPoints() == 2 and select(2, f:GetPoint(1)) == icon.Texture then
            return { ring = f, top = top }
        end
    end
end

-- The time left on the totem in slot, in Daylight UI's words. While the game keeps it secret, the text of the game's own
-- timer btn, which may be secret: only a text may take it.
function Daylight.Totems.TimeText(btn, slot)
    local start, duration
    if slot then start, duration = select(3, GetTotemInfo(slot)) end
    if secret(start) or secret(duration) or type(start) ~= "number" or type(duration) ~= "number" then
        return btn.Duration:GetText()
    end
    return duration > 0 and totemsNs().Time(start + duration - GetTime()) or ""
end

-- Timer width wide with more units in it, whole as Daylight UI's own.
local function wider(wide, more) return math.floor(wide + more + 0.5) end

-- Spaces the timers extra(parent, iconW) units further apart, nil for as Daylight UI does. Daylight UI lays them out again
-- with its next pass (Refit).
function Daylight.Totems.Room(extra)
    local T = totemsNs()
    totems.room = extra
    if not extra or totems.wrap or not (T and fn(T, "TimerWidth") and fn(ns.me, "Wrap")) then return end
    totems.wrap = quietly(ns.me.Wrap, T, "TimerWidth", function(original, tf, iconW, ...)
        local wide = original(tf, iconW, ...)
        return totems.room and wider(wide, totems.room(tf, iconW)) or wide
    end)
end

-- Runs Daylight UI's own pass over the timers, once no fight is on.
function Daylight.Totems.Refit()
    Daylight.AfterCombat(function()
        local T = totemsNs()
        if T then T.SkinTimers() end
    end, "totems:refit")
end

-- == Totem timers for the Settings Preview (internal: ActionBars ns.Totems Timers, TimerWidth, Time and TIME_SPOTS,
-- ns.MEDIA.font; core Style.Shell, SetShellColors, Soften, CropIcon, FontFile, SetFace, Outline, TEXT_SHADOW and INK.VALUE,
-- Pixel.Px) ==

local EDGE = 2      -- physical px (Totems.lua BORDER_PX)

Daylight.Totems.MOVER = "actionbars.totemtimers"

-- Whether the player has the timers on in Daylight UI.
function Daylight.Totems.On()
    return Daylight.Totems.Available() and Daylight.Setting("ActionBars", "totemTimers") ~= false
end

-- The name of the fade group the timers are in, on Daylight UI's Fade page, or nil.
function Daylight.Totems.FadeGroup() return Daylight.FadeGroupName("totemTimersFade", "ActionBars") end

local function sampleTotems()
    local T, m, S = totemsNs(), moduleNs("ActionBars"), DUI.Style
    if not (T and fn(T, "Timers") and fn(T, "TimerWidth") and fn(T, "Time") and type(T.TIME_SPOTS) == "table" and type(m.MEDIA) == "table"
        and type(DUI.Pixel) == "table" and fn(DUI.Pixel, "Px") and type(S.TEXT_SHADOW) == "table" and type(S.INK) == "table") then return nil end
    for _, name in ipairs({ "Shell", "SetShellColors", "Soften", "CropIcon", "FontFile", "SetFace", "Outline" }) do
        if not fn(S, name) then return nil end
    end
    return T, m.MEDIA.font
end

-- Daylight UI's pieces on timer btn: the edge's frame, black behind the icon, and over it the shade and the time.
local function pieces(btn)
    local R, icon, tex = ns.Render, btn.Icon, btn.Icon.Texture
    local p = { ring = CreateFrame("Frame", nil, btn), top = CreateFrame("Frame", nil, btn), back = R.Solid(btn, "BACKGROUND", 0) }
    p.ring:SetFrameLevel(icon:GetFrameLevel() + 1)
    p.top:SetFrameLevel(icon:GetFrameLevel() + 3)
    p.top:SetAllPoints(btn)
    p.back:SetTexture(nil)
    R.ColorFill(p.back, ns.Style.GAME.black, 1)
    p.back:SetAllPoints(tex)
    p.shade = R.Solid(p.top, "ARTWORK", 2)
    p.shade:SetTexture(DUI.MEDIA .. "inner-shadow.png")
    R.Paint(p.shade, ns.Style.GAME.black, 1)
    p.shade:SetAllPoints(tex)
    p.time = R.Text(p.top)
    p.time:SetJustifyH("CENTER")
    DUI.Style.CropIcon(tex)
    icon.Cooldown:SetAllPoints(tex)
    return p
end

-- Dresses the preview's timers as Daylight UI does at the player's settings and lays them in a row as the game does: d =
-- { holder (with TotemFrame's spacing), timers, each with a game timer's Icon, its slot and left (s) }. extra: as Room's.
-- True when drawn.
function Daylight.Totems.DrawSample(d, token, extra)
    local T, font = sampleTotems()
    if not T then return false end
    d.pieces = d.pieces or {}
    return Daylight.Privately(d.holder, token, function()
        local o, S, first = T.Timers(), DUI.Style, d.timers[1]
        d.holder:SetScale(o.size / 100)
        d.holder:SetAlpha(Daylight.FadeOpacity("totemTimersFade", { opacity = Daylight.Setting("ActionBars", "totemTimersFade.opacity") }, "ActionBars"))
        local edge = DUI.Pixel.Px(d.holder, EDGE)
        local wide, high = T.TimerWidth(d.holder, first.Icon:GetWidth(), edge, o.gap), first:GetHeight()
        if extra and not (totems.room and totems.wrap) then wide = wider(wide, extra(d.holder, first.Icon:GetWidth())) end
        for i, btn in ipairs(d.timers) do
            local p, tex = d.pieces[i] or pieces(btn), btn.Icon.Texture
            d.pieces[i] = p
            btn:SetWidth(wide)
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", d.holder, "TOPLEFT", (i - 1) * (wide + d.holder.spacing), 0)
            p.ring:ClearAllPoints()
            p.ring:SetPoint("TOPLEFT", tex, "TOPLEFT", -edge, edge)
            p.ring:SetPoint("BOTTOMRIGHT", tex, "BOTTOMRIGHT", edge, -edge)
            p.shell = S.Shell(p.ring, p.shell and p.shell.opts or { noBackground = true, noBevel = true, borderPx = EDGE, lean = true })
            local e = o.elements and ns.Style.TOTEMS.elements[btn.slot]
            S.SetShellColors(p.shell, e and { S.Soften(unpack(e.native)) } or nil)
            btn.Icon.Cooldown:SetDrawSwipe(o.swipe)
            S.SetFace(p.time, S.FontFile(font), o.timeSize, S.Outline(), S.TEXT_SHADOW[3])
            p.time:SetShadowOffset(S.TEXT_SHADOW[1], S.TEXT_SHADOW[2])
            p.time:SetShadowColor(0, 0, 0, S.TEXT_SHADOW[3])
            ns.Render.TextColor(p.time, S.INK.VALUE, 1)
            p.time:ClearAllPoints()
            p.time:SetPoint("CENTER", tex, T.TIME_SPOTS[o.timePos], 0, 0)
            p.time:SetText(o.showTime and T.Time(btn.left) or "")
        end
        d.holder:SetSize(#d.timers * wide + (#d.timers - 1) * d.holder.spacing, high)
    end)
end
end

local function region(v)
    return type(v) == "table" and type(v.GetObjectType) == "function" and v or nil
end

local IDENTITY = { "name", "level", "dragon" }

-- The plate's pieces PenUltimate UI reads and hides, into out (reused per plate). Required:
--   hp        the bar holder (Plate.lua:446): its level and whether it is shown (name-only and
--             badge minion plates hide it, Plate.lua:969)
--   holder    the body's holder, Daylight UI's border (Body.lua:89-113)
-- Optional decoration, nil when absent:
--   shell     the border's see-through shell (Body.lua:416-430)
--   outline   the target outline ring and its light (Plate.lua:487, 3428-3441)
--   copies    the name's class copies, token -> FontString (ct.name, Plate.lua:1652), when made;
--             their windows are never touched
--   subCopies the guild line's class copies, token -> FontString (ct.sub, Plate.lua:1654-1656),
--             when made; each hangs on the guild line's box (SetAllPoints)
--   classes   the class layers over the fill, token -> Texture (p.classLayers, Plate.lua:457;
--             Gradients.ClassLayers), shown for a unit whose class is secret
--   sample    Daylight UI's options preview (Plate.lua:439)
--   ring      the threat glow ring's eight textures, key -> Texture (p.threatGlow.pieces,
--             Plate.lua:490, 1825-1831), when every one is a region; glow, their frame, which Daylight UI shows and pulses
--   light     the threat pulse's light over the fill (p.threatLight, Plate.lua:496-501,
--             1975-1995)
--   faction   the faction crest by a player's name (p.factionIcon, Plate.lua:549-551), placed
--             left of the name's text by Plate.PlaceFaction (2593-2606); factionOn, whether
--             Daylight UI placed and shows it (p.factionOn, 2580-2585)
-- False when a required piece is missing: the plate keeps Daylight UI's look.
function Daylight.Plates.Pieces(p, out)
    if type(p) ~= "table" then return false end
    local hp, body = region(p.hp), p.body
    if not (hp and type(body) == "table" and region(body.holder)) then return false end
    out.hp, out.sample = hp, p.isSample == true
    out.holder, out.shell = body.holder, region(body.shell)
    out.outline = region(p.outline)
    local ct = p.classText
    out.copies = type(ct) == "table" and type(ct.name) == "table" and ct.name or nil
    out.subCopies = type(ct) == "table" and type(ct.sub) == "table" and ct.sub or nil
    out.classes = type(p.classLayers) == "table" and p.classLayers or nil
    local glow = p.threatGlow
    local ring = type(glow) == "table" and type(glow.pieces) == "table" and glow.pieces or nil
    if ring then
        for _, t in pairs(ring) do
            if not region(t) then
                ring = nil
                break
            end
        end
    end
    out.ring, out.glow = ring, ring and region(glow)
    out.light = region(p.threatLight)
    out.faction, out.factionOn = region(p.factionIcon), p.factionOn == true
    return true
end

-- Daylight UI places plate p's name, guild line and faction crest again, as it would on a fresh
-- layout: the spots marked stale (p.spotsStale, Plate.lua:2951-2957) and Plate.PlaceSpots run
-- (2939), which runs placeName and from it Plate.PlaceFaction (2782-2827). True when it ran. Not at a logout or a
-- reload: Daylight UI takes its defaults out of the settings then (DB.OnLogout, DB.lua:1193), and the game removes
-- the plates after it, with no name size left to place by (Plate.NameSize, 361).
function Daylight.Plates.Replace(p)
    local n = plateNs()
    local P = type(n) == "table" and n.Plate
    if type(p) ~= "table" or not fn(P, "PlaceSpots") then return false end
    local c = fn(P, "Cfg") and call(P.Cfg, p)
    if type(c) == "table" and c.nameSize == nil then return false end
    p.spotsStale = true
    local ok = DUI.SafeReturn(P.PlaceSpots, p)
    return ok == true
end

-- Whether Daylight UI fills a bar in three or more colors (internal Style.FillStops, Style.lua:
-- 3651-3653: the color list Style.PaintBarStops noted for the fill, dropped by any other paint).
-- Pieces of its own then lie over the whole fill (Style.lua:4221-4241, 4273-4289), which
-- PenUltimate UI cannot reach. True when the answer cannot be read.
function Daylight.Plates.Stops(fill)
    local S = type(DUI.Style) == "table" and DUI.Style or nil
    if not (fill and fn(S, "FillStops")) then return true end
    return call(S.FillStops, fill) ~= nil
end

-- Daylight UI lays its three-color pieces over bar again, each in the masks the fill wears now (internal
-- Style.LayBarStops, Style.lua:4533, by Style.SameMasks, 3947). It copies them only as it paints.
function Daylight.Plates.LayStops(bar)
    local S = type(DUI.Style) == "table" and DUI.Style or nil
    if fn(S, "LayBarStops") then DUI.SafeReturn(S.LayBarStops, bar) end
end

-- The colors Daylight UI painted a fill in, left and right ({ r, g, b } each; the same twice for a flat one), or nil
-- when it keeps none: a secret color, or three colors or more (internal Style.FillColors; Stops above).
function Daylight.Plates.FillColors(fill)
    local S = type(DUI.Style) == "table" and DUI.Style or nil
    if Daylight.Plates.Stops(fill) or not fn(S, "FillColors") then return nil end
    local lo, hi = call(S.FillColors, fill)
    if type(lo) ~= "table" or type(hi) ~= "table" then return nil end
    return lo, hi
end

-- The way Daylight UI's gradients run: "HORIZONTAL" or "VERTICAL" (internal Gradients.Orientation).
function Daylight.Plates.GradientWay()
    local G = DUI.Gradients
    return fn(G, "Orientation") and call(G.Orientation) or "HORIZONTAL"
end

-- The gradient on the class layers of token while the bars go by the class gradient (internal Gradients.Colors): two
-- colors, or nil.
function Daylight.Plates.LayerColors(token)
    local G = DUI.Gradients
    if Daylight.Plates.Setting("healthColor") ~= "classGradient" or not fn(G, "Colors") then return nil end
    local lo, hi = call(G.Colors, token)
    if type(lo) ~= "table" or type(hi) ~= "table" then return nil end
    return lo, hi
end

-- Daylight UI's shade over the health the player's damage over time will still take (internal p.dotVeil, core
-- DotsDraw.lua Dots.NewVeil): its frame, shown while there is any; the bar the client fills with that damage, back
-- from the health fill's end; and what it draws: the bar's fill, the wedge at its leaning end and the line there. Nil
-- when a piece is missing.
function Daylight.Plates.DotShade(p)
    local v = type(p) == "table" and region(p.dotVeil)
    local bar = v and region(v.bar)
    if not (bar and region(v.wedge) and region(v.edge) and fn(bar, "GetStatusBarTexture")) then return nil end
    return { veil = v, bar = bar, fill = bar:GetStatusBarTexture(), wedge = v.wedge, edge = v.edge }
end

-- The color picked for that shade ({ r, g, b, a }; internal Dots.Tint).
function Daylight.Plates.DotTint() return call(fn(DUI.Dots, "Tint")) end

-- The bar Daylight UI drew on the game's nameplate, its holder with the border, and whether a quest's count stands left of it (internal
-- Manager.byUnit, a plate's nameplate, and the public setting questPos). Nil while it draws none there.
function Daylight.Plates.Bar(nameplate)
    local n = plateNs()
    local M = type(n) == "table" and n.Manager
    for _, p in pairs(type(M) == "table" and type(M.byUnit) == "table" and M.byUnit or {}) do
        if p.nameplate == nameplate and Daylight.Plates.Usable(p) then
            local holder = type(p.body) == "table" and region(p.body.holder)
            return holder or nil, Daylight.Plates.QuestUnit(p) and Daylight.Plates.Setting("questPos") == "outleft"
        end
    end
end

-- Daylight UI's two bars past the health fill, for heals on their way and then a shield (internal p.heals, p.absorbs),
-- each { bar, fill }; none when either is missing.
function Daylight.Plates.Bands(p)
    local out = {}
    for i, key in ipairs({ "heals", "absorbs" }) do
        local bar = type(p) == "table" and region(p[key])
        if not (bar and fn(bar, "GetStatusBarTexture") and fn(bar, "GetStatusBarColor")) then return {} end
        out[i] = { bar = bar, fill = bar:GetStatusBarTexture() }
    end
    return out
end

-- == The player's interrupt (internal: core Interrupt Ready, its InterruptChanged event, Gradients.Mid) ==

do
local Kick = {}
Daylight.Kick = Kick

-- The color of a cast while the interrupt is on cooldown, or nil.
function Kick.Color()
    local G = DUI.Gradients
    if not fn(G, "Mid") then return nil end
    local r, g, b = call(G.Mid, "CAST_WAIT")
    return type(r) == "number" and { r, g, b } or nil
end

function Kick.On() return Daylight.Setting("UnitFrames", "casts.kickColor") == true end

-- Whether the interrupt is on cooldown. False without one, and where Daylight UI cannot tell.
function Kick.Waiting()
    local I = DUI.Interrupt
    return fn(I, "Ready") ~= nil and call(I.Ready) == false
end

-- Calls cb() when that may have changed. In a fight this comes with every cooldown.
local told
function Kick.Follow(cb)
    if not told then
        told = {}
        call(fn(DUI, "On"), "InterruptChanged", function()
            for _, f in ipairs(told) do Daylight.Run(f) end
        end)
    end
    told[#told + 1] = cb
end
end

-- == A plate's cast bar (internal: Nameplates ns.Cast Painted, Layout; core Interrupt PaintLook, NewLook, NewMark) ==
do
local function castNs()
    local n = plateNs()
    return type(n) == "table" and type(n.Cast) == "table" and n.Cast or nil
end

-- Plate p's cast bar c, and what of it a bar in its place needs: held, its border and strip; the texts; bar, whose value a preview or
-- an interrupt sets; mark, the clip and line of the interrupt's ready mark. Nil when a piece is missing.
function Daylight.Plates.CastParts(p)
    local c = type(p) == "table" and region(p.cast)
    local body, mark = c and c.body, c and c.kickMark
    if not (c and type(body) == "table" and type(mark) == "table") then return nil end
    local out = { c = c, bar = region(c.bar), text = region(c.text), time = region(c.time), target = region(c.target),
        clip = region(mark.clip), tick = region(mark.tick), holder = region(body.holder) }
    for _, key in ipairs({ "bar", "text", "time", "target", "clip", "tick", "holder" }) do
        if not out[key] then return nil end
    end
    out.held = { out.holder, out.bar, region(body.shell) }
    return out
end

-- The color cast bar c wears for the player's interrupt while Interrupt colors is on: the one of an interrupt on cooldown, or nil,
-- then whether the cast cannot be interrupted, maybe secret, or nil where Daylight UI does not show it.
function Daylight.Plates.CastKick(c)
    local k = c.look
    if type(k) ~= "table" or not k.on then return nil end
    local wait = k.waiting and Daylight.Kick.Color() or nil
    if DUI.IS_RETAIL then return wait, c.notInterruptible end
    return wait
end

-- Whether another painter claims the cast bar's fill or its background. nil when the owner list cannot be read.
function Daylight.Plates.CastClaimed()
    local R = DUI.APIReport
    if not fn(R, "Owned") then return nil end
    return call(R.Owned, "platecast", "fill") == true or call(R.Owned, "platecast", "back") == true
end

-- Whether plate p's cast bar is there.
function Daylight.Plates.CastShown(p)
    local c = p.cast
    return c ~= nil and c:IsShown() == true
end

-- Daylight UI lays plate p's cast bar out again.
function Daylight.Plates.CastLay(p)
    local C = castNs()
    if fn(C, "Layout") then DUI.SafeReturn(C.Layout, p) end
end

-- painted(p) after each paint of a plate's cast bar, and when the player's interrupt went on or came off cooldown in a cast. laid(p)
-- after each layout of it. True once Daylight UI's nameplates are there; asked again until then.
local following = false
function Daylight.Plates.FollowCast(painted, laid)
    if following then return true end
    local C, I = castNs(), DUI.Interrupt
    if not (fn(C, "Painted") and fn(C, "Layout") and fn(I, "PaintLook") and type(hooksecurefunc) == "function") then return false end
    following = true
    hooksecurefunc(C, "Painted", function(p) Daylight.Run(painted, p) end)
    hooksecurefunc(C, "Layout", function(p) Daylight.Run(laid, p) end)

    -- Only a change in the middle of a cast glides, and Daylight UI tells no plugin of it. Other bars' looks are no plate's.

    hooksecurefunc(I, "PaintLook", function(k, _, _, glide)
        local c = glide and k.bar:GetParent()
        local p = c and c.look == k and c:GetParent()
        if type(p) == "table" and p.cast == c then Daylight.Run(painted, p) end
    end)
    return true
end
end

-- Whether plate p can still be read and changed, by Daylight UI's own test (internal
-- Manager.Usable, Manager.lua:392-401): the plate, its bar holder p.hp and its cast bar p.cast
-- each not forbidden and answering GetEffectiveScale. Daylight UI uninstalls and reuses a plate
-- only under this test (Manager.lua:458-477). nil when the test cannot be read: then nothing is
-- drawn or undone on the plate.
function Daylight.Plates.Usable(p)
    local n = plateNs()
    local M = type(n) == "table" and n.Manager
    if type(p) ~= "table" or not fn(M, "Usable") then return nil end
    return call(M.Usable, p) == true
end

-- The space Daylight UI's combo row takes above plate p's bar holder (internal Combo.Lift,
-- Combo.lua:199-204), the lift Plate.PlaceSpots gives the name (Plate.lua:2937-2938). 0 when the
-- module has no Combo table, as PlaceSpots reads it; nil when Lift is missing or answers no
-- plain number, so the rail is not placed.
function Daylight.Plates.ComboLift(p)
    local n = plateNs()
    if type(n) ~= "table" then return nil end
    local C = n.Combo
    if C == nil then return 0 end
    if not fn(C, "Lift") then return nil end
    local v = call(C.Lift, p)
    if secret(v) or type(v) ~= "number" then return nil end
    return v
end

-- == Plate geometry, computed and never measured ==
--
-- The game's nameplate is a restricted region: the client refuses to measure it or any region
-- anchored to it (GetPoint included, seen in game on Forever 2026-12-16). Where PenUltimate UI needs
-- a plate's shapes it takes the numbers Daylight UI computed and stored, and works the rest out
-- the way Daylight UI does.

local function plain(v) return not secret(v) and type(v) == "number" and v or nil end

-- How far an end e of the border stands in from its side at the bar's top, T down and T in from
-- the line (Body.lua:78-81), less its cut when its line leans under (Body.InnerCut,
-- Body.lua:566-570). nil when the end's top, lean or slope is not a plain number.
local function endIn(e, H, T)
    if type(e) ~= "table" then return nil end
    local top, lean, slope = plain(e.top), plain(e.lean), plain(e.slope)
    if not (top and lean and slope) then return nil end
    local at = top + lean * T / H + T * slope
    local c = lean * (H - 2 * T) / H
    return c < 0 and at + c or at
end

-- The health bar's box inside plate p's bar holder, in units: width, height, how far its top
-- stands below the holder's, and how far its left stands in from it. Body.FitBar insets the bar from the holder by the border's depth
-- and each end's cut (Body.lua:595-606); the border's geometry is what Body.Layout keeps on
-- p.body.geo from the holder's size (W, H, T, and each end's top, lean and slope, Body.lua:450-481).
-- nil when a value is missing or not a plain number, or the box has no area.
function Daylight.Plates.BarBox(p)
    local body = type(p) == "table" and p.body
    local g = type(body) == "table" and body.geo
    if type(g) ~= "table" then return nil end
    local W, H, T = plain(g.W), plain(g.H), plain(g.T)
    if not (W and H and T) or H <= 0 then return nil end
    local lIn, rIn = endIn(g.l, H, T), endIn(g.r, H, T)
    if not (lIn and rIn) then return nil end
    local w, h = W - lIn - rIn, H - 2 * T
    if w <= 0 or h <= 0 then return nil end
    return w, h, T, lIn
end

-- The spot Daylight UI places the name at when it is one above the bar ("above", "outtopleft",
-- "outtopright": Plate.ABOVE, Plate.lua:2427), else nil. A spot the settings do not name
-- validly falls back to Daylight UI's default (Plate.SpotOf, Plate.lua:2443-2450); PenUltimate UI
-- answers nil for it.
local ABOVE = { above = true, outtopleft = true, outtopright = true }
function Daylight.Plates.NameSpot()
    local spot = Daylight.Plates.Setting("namePos")
    return type(spot) == "string" and ABOVE[spot] and spot or nil
end

-- The gap Daylight UI leaves between the bar and the name (internal Plate.NAME_GAP,
-- Plate.lua:90), or nil.
function Daylight.Plates.NameGap()
    local n = plateNs()
    local P = type(n) == "table" and n.Plate
    return type(P) == "table" and plain(P.NAME_GAP) or nil
end

-- Whether another painter claims the nameplate's name, level or dragon (internal
-- APIReport.Owned, API.lua:518-521; claims are kind-wide). PenUltimate UI claims nothing, so a
-- claim is always another plugin's. nil when the owner list cannot be read.
local function claimedAny(parts)
    local R = type(DUI) == "table" and DUI.APIReport
    if not fn(R, "Owned") then return nil end
    for _, part in ipairs(parts) do
        local v = call(R.Owned, "nameplate", part)
        if v == nil then return nil end
        if v == true then return true end
    end
    return false
end

function Daylight.Plates.Claimed() return claimedAny(IDENTITY) end

-- Whether another painter claims the nameplate's health fill or its background (the same
-- owner list); then PenUltimate UI steps back on every plate. nil when the list cannot be read.
local HEALTH = { "healthFill", "healthBack" }
function Daylight.Plates.HealthClaimed() return claimedAny(HEALTH) end

-- The threat color Daylight UI picked for the plate ({ r, g, b }, plain) and its state, or nil
-- (Plate.lua:2041). Set only while Daylight UI's threat colors are on.
function Daylight.Plates.Threat(p)
    local t = type(p) == "table" and p.threatNow or nil
    if type(t) ~= "table" or type(t[1]) ~= "number" then return nil end
    return t, p.threatState
end

-- The unit a plate shows now (Plate.lua:3776), for a paint that comes with no info: the first
-- paint of every plate when PenUltimate UI starts painting.
function Daylight.Plates.Unit(p)
    local u = type(p) == "table" and p.unit or nil
    return type(u) == "string" and not secret(u) and u or nil
end

-- The size plate p's bar was laid out at times the plate's own zoom (p.laid, p.scaleSet, Plate.Layout and
-- setScale), or nil.
function Daylight.Plates.Zoomed(p)
    local L = type(p) == "table" and p.laid
    if type(L) ~= "table" then return nil end
    local w, h, z = plain(L.w), plain(L.h), plain(p.scaleSet)
    if not (w and h and z) or w <= 0 or h <= 0 or z <= 0 then return nil end
    return w * z, h * z
end

-- Whether Daylight UI marked plate p as the player's target (p.isTarget, set by
-- Plate.UpdateTarget, Plate.lua:3346-3350). Missing reads as not the target.
function Daylight.Plates.IsTarget(p) return type(p) == "table" and p.isTarget == true end

-- The kind Daylight UI colors the plate's bar by ("player", "boss", "rare", "quest" or "caster"; p.kind,
-- Plate.MobKind, Plate.lua:2051-2054), or nil.
function Daylight.Plates.Kind(p)
    local k = type(p) == "table" and p.kind or nil
    return type(k) == "string" and k or nil
end

-- Whether Daylight UI found the mob to be one the player's quests still need (p.questUnit, set by
-- Plate.UpdateQuest from the quest marker's tooltip read, Plate.lua:3281-3285). Daylight UI reads
-- it while its quest marker or its quest bar color is on (c.quest or c.questBar); with both off
-- no mob reads as a quest mob.
function Daylight.Plates.QuestUnit(p) return type(p) == "table" and p.questUnit == true end

-- Whether Daylight UI found the mob tapped by someone else on a plain answer (Plate.lua:2095).
function Daylight.Plates.Tapped(p) return type(p) == "table" and p.tapped == true end

-- The Plate functions PenUltimate UI follows, each hooked after Daylight UI's own (Plate.lua at v3.0):
--   UpdateFriendly  Daylight UI's eligibility recheck (3757): Manager.Recheck on death,
--                   resurrection and world entry, Manager.RecheckUnit for any token with its late
--                   recheck, the plate's own UNIT_FACTION and UNIT_FLAGS (Manager.lua:685-712,
--                   1061-1076; Plate.lua:3700-3709)
--   Layout          every layout of a plate (928): size groups on a target change, Install,
--                   UpdateFriendly, Refresh, a UI scale change
--   UpdateTarget    the target flag, on every plate at each target change (3346)
--   UpdateDragon    the rank mark, on UNIT_CLASSIFICATION_CHANGED, UNIT_LEVEL and each update
--                   pass, with or without Daylight UI's level (2259, 3711-3714)
--   PlaceSpots      the name and guild line moved with no paint after (2935)
--   UpdateHealth    the health bar's value, with instant on a fresh plate (1104): the ghost
--   UpdateQuest     whether the mob is a quest mob (3281), on each quest log change (Manager.lua:630, Plate.lua:3585)
--   PlaceFaction    the faction crest placed by the name (2593), from placeName, the name's
--                   text and ShowFaction (2229-2230, 2580-2582, 2797, 2826)
--   PlaceStack      the box the game spaces stacked plates by (922, v3.5.2): FitStack fits it again
Daylight.Plates.HOOKS = { "UpdateFriendly", "Layout", "UpdateTarget", "UpdateDragon", "PlaceSpots", "UpdateHealth",
    "UpdateQuest", "PlaceFaction", "PlaceStack" }

-- after(p, ...) right after Daylight UI's Plate[method], with its arguments, run through Daylight.Run so an error stops
-- at PenUltimate UI. Hooked once per method for the session; a later call only swaps after. True
-- when hooked.
local plateHooked, plateAfter = {}, {}
function Daylight.Plates.Hook(method, after)
    plateAfter[method] = after
    if plateHooked[method] then return true end
    local n = plateNs()
    local P = n and n.Plate
    if not fn(P, method) or type(hooksecurefunc) ~= "function" then return false end
    plateHooked[method] = true
    hooksecurefunc(P, method, function(p, ...)
        local f = plateAfter[method]
        if f then Daylight.Run(f, p, ...) end
    end)
    return true
end

-- The box the game keeps stacked plates apart by, on plate p, fitted to a plate that is drawn strip times the bar's
-- height, and over units more, past the bar's top. No strip gives Daylight UI's box back: that one (Plate.Layout,
-- Plate.lua:1090-1115, v3.5.2) has room for the name with a guild or title line above it, and is full size while the
-- plates beside a target are smaller. Its room under the bar, for the cast bar, stays. One zoom for the target and the
-- rest: a box that changes makes the game move every plate. The game keeps plates nameplateOverlapV (1.1 as it comes)
-- times the box apart, so the box is that much lower than the plate. placed: Daylight UI has just placed the box, so it
-- is set again whole. Daylight UI compares only its own notes on the box (s.w, s.h, s.y), so it never sets it back in
-- between.
do
local function spread()
    local v = tonumber((call(fn(C_CVar, "GetCVar"), "nameplateOverlapV")))
    return v and v > 1 and v or 1
end
local fitted = setmetatable({}, { __mode = "k" })
function Daylight.Plates.FitStack(p, strip, over, placed)
    local s = region(type(p) == "table" and p.stack)
    local was = s and fitted[s]
    if not s or not (strip or was) or call(s.IsForbidden, s) ~= false then return end
    local n = plateNs()
    local cfg = type(n) == "table" and n.cfg
    local w, h, y = plain(p.stackW), plain(p.stackH), plain(p.stackY)
    if type(cfg) ~= "table" or not (w and h and y) then return end
    if strip then
        local bar = type(p.laid) == "table" and plain(p.laid.h)
        if not bar then return end
        local off, others = plain(cfg.offsetY) or 0, type(cfg.others) == "table" and plain(cfg.others.scale) or 1
        local z = math.min(1, others)
        local under = (h - bar) / 2 - (y - off)
        over = over + strip * bar
        w, h, y = w * z, (over + bar + under) * z / spread(), off + (over - under) / 2 * z
    end
    if not was then
        was = {}
        fitted[s] = was
    end
    if placed or was.w ~= w or was.h ~= h then
        was.w, was.h = w, h
        call(s.SetSize, s, w, h)
    end
    if placed or was.y ~= y then
        was.y = y
        call(s.ClearAllPoints, s)
        call(s.SetPoint, s, "CENTER", p.nameplate, "CENTER", 0, y)
    end
    if not strip then fitted[s] = nil end
end
end

-- A setting of Daylight UI's lays every plate out again (Manager.Refresh, Manager.lua:736-752), one that is zoomed
-- (the target, a threat state's size) at its zoom. Its edges then round for the zoom, up to a px from where they
-- stand on a plate just shown, which is laid out at the plates' own scale and zoomed after, and stay so when the
-- same change ends the zoom. This gives each plate p that wanted(p) names and was laid out so that first layout
-- again, as it would have it when next shown. A lit target glow likewise: Daylight UI's repaint leaves its right end
-- fainter than the sweep that lit it did (Plate.lua wipeDone). Hooked once, for the session.
do
local GLOW_END = { "RIGHT", "TOPRIGHT", "BOTTOMRIGHT" }
local relaid = false
function Daylight.Plates.LayFresh(wanted)
    if relaid then return true end
    local n = plateNs()
    local P, M = n and n.Plate, n and n.Manager
    if not (fn(P, "Layout") and fn(P, "UpdateTarget") and fn(M, "Refresh") and fn(M, "Each") and type(hooksecurefunc) == "function") then return false end
    relaid = true

    -- The size group each plate was in as its pieces were last laid out (Plate.Layout leaves them alone while its
    -- note p.laid says nothing changed).

    local laid = setmetatable({}, { __mode = "k" })
    hooksecurefunc(P, "Layout", function(p)
        local L, was = p.laid, laid[p]
        if type(L) ~= "table" then return end
        if was and was.gen == L.gen and was.w == L.w and was.h == L.h and was.base == L.base then return end
        was = was or {}
        laid[p] = was
        was.gen, was.w, was.h, was.base, was.zoomed = L.gen, L.w, L.h, L.base, p.sizeGroup ~= nil
    end)
    hooksecurefunc(M, "Refresh", function()
        local again = false
        call(M.Each, function(p)
            local group, glow = p.sizeGroup, p.isTarget and p.glow
            local zoomed = laid[p] ~= nil and laid[p].zoomed
            if not (zoomed or glow) or not wanted(p) or Daylight.Plates.Usable(p) ~= true then return end
            if zoomed then
                laid[p], p.sizeGroup, p.laid, p.markStyle = nil, nil, nil, nil
                call(P.Layout, p)
                call(P.UpdateTarget, p)

                -- A target was one of the others before, laid out at their size.

                if group == "target" and type(n.cfg) == "table" and type(n.cfg.others) == "table" then
                    p.sizeGroup = "others"
                    call(P.Layout, p)
                end
                if group then
                    p.sizeGroup = group
                    call(P.Layout, p)
                end
                again = true
            end
            if type(glow) == "table" and type(glow.pieces) == "table" and not glow.wipeDir then
                for _, key in ipairs(GLOW_END) do
                    if region(glow.pieces[key]) then glow.pieces[key]:SetAlpha(1) end
                end
            end
        end)

        -- The row of points spans the bar between its ends, which have moved.

        local C = again and type(n.Combo) == "table" and n.Combo
        local on = C and type(C.row) == "table" and C.row.plate
        if on and wanted(on) then
            call(C.Place)
            Daylight.Plates.Replace(on)
        end
    end)
    return true
end
end

-- == The buffs and debuffs round a plate (internal: Nameplates ns.Auras; core Style.PlaceAuraHalo) ==
--
-- Daylight UI's Auras.lua keeps an icon's pieces to itself and offers a plate's icons to no plugin, so they are found by the layer
-- order it makes them in (initSquare, newSample) while the game has not locked the icon yet. The game keeps a live icon's layers secret.
do
local KINDS = { debuffs = "debuffSize", cc = "ccSize", buffs = "buffSize", defensives = "defensiveSize" }   -- an enemy's rows, and the setting of each one's width
local parts = setmetatable({}, { __mode = "k" })     -- icon -> its pieces, or false for an icon of anything else
local glows = setmetatable({}, { __mode = "k" })     -- icon -> its refresh light's glow, made just before the light's edge

local function plateAuras()
    local n = plateNs()
    return type(n) == "table" and type(n.Auras) == "table" and n.Auras or nil
end

-- Frame's regions of one kind, the oldest first.
local function regionsOf(frame, kind)
    local out = {}
    for _, r in ipairs({ frame:GetRegions() }) do
        if r:GetObjectType() == kind then out[#out + 1] = r end
    end
    return out
end

-- Icon btn's pieces: icon, shade, time, count, cd (its Cooldown), top (the frame its texts are on, or nil for the icon).
local function find(btn)
    local out, drawn, _ = {}, {}, nil

    -- A buff's halo is made between its edge and its art.

    for _, r in ipairs(regionsOf(btn, "Texture")) do
        if r ~= glows[btn] then drawn[#drawn + 1] = r end
    end
    _, out.icon, out.shade = unpack(drawn)
    out.time, out.count = unpack(regionsOf(btn, "FontString"))
    for _, f in ipairs({ btn:GetChildren() }) do
        if f:GetObjectType() == "Cooldown" then
            out.cd = f
        elseif not out.time then
            out.time, out.count = unpack(regionsOf(f, "FontString"))
            out.top = out.time and f or nil
        end
    end
    return out.icon and out.time and out.count and out or nil
end

-- What row of a plate icon btn is in (KINDS), the plate and the row, or nil.
local function rowOf(btn)
    local row = btn:GetParent()
    local p = type(row) == "table" and row:GetParent()
    if type(p) ~= "table" or type(p.auras) ~= "table" or not region(p.hp) then return nil end
    return KINDS[row.kind] and type(row.buttons) == "table" and row.kind or nil, p, row
end

-- The height Daylight UI gives an icon w wide (Auras.lua heightOf).
local function heightOf(w)
    local A = plateAuras()
    return math.floor(w * (A and tonumber(A.ASPECT) or 0.88) + 0.5)
end

-- cb(btn, parts, w, h) each time Daylight UI has fitted a live icon, as the game makes it too, the only time it is not
-- locked in a fight or a raid. Fitting ends with the stacks' place (fitNow).
function Daylight.Plates.OnAuraFit(cb)
    if not fn(DUI.Style, "PlaceAuraHalo") then return end
    quietly(ns.me.Hook, DUI.Style, "PlaceAuraHalo", function(glow, btn, w)
        if glow then glows[btn] = glow end
        local q = parts[btn]
        if q == nil then
            local kind, p, row = rowOf(btn)
            q = kind and find(btn) or false
            parts[btn] = q
            if not q then return end
            q.kind, q.plate, q.row = kind, p, row
            hooksecurefunc(q.count, "SetPoint", function(_, point)
                if point ~= "BOTTOMRIGHT" or q.busy then return end
                q.busy = true
                Daylight.Run(cb, btn, q, q.w, heightOf(q.w))
                q.busy = nil
            end)
        end
        if q then q.w = w end
    end)
end

-- The refresh light's edge on icon btn, over the icon's own, once Daylight UI has made it (newLight).
function Daylight.Plates.AuraLight(btn, q)
    if q.kind == "debuffs" and not q.light and glows[btn] then
        local list = regionsOf(btn, "Texture")
        for i, r in ipairs(list) do
            if r == glows[btn] then q.light = list[i + 1] end
        end
    end
    return q.light
end

-- An icon's own places and clock back, as Daylight UI's fitNow has them.
function Daylight.Plates.AuraBack(btn, q)
    local T, icon, time, count = DUI.Pixel.Px(q.plate, plateAuras().BORDER_PX), q.icon, q.time, q.count
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", btn, "TOPLEFT", T, -T)
    icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -T, T)
    time:ClearAllPoints()
    time:SetPoint("CENTER", btn, "TOP", 0, 0)
    count:ClearAllPoints()
    count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 1, 0)
    if q.cd then q.cd:SetDrawSwipe(q.kind == "debuffs" and Daylight.Plates.Setting("debuffSwipe") == true) end
end

-- How far past the bar's end the inner side of the DoT skull's far edge is on plate p, or nil without a skull on that side: right, else
-- left. Daylight UI lays the skull over the start of the row there. Retail has none.
local function skullEnd(p, right)
    local n = plateNs()
    local P = type(n) == "table" and n.Plate
    if DUI.IS_RETAIL or p.friendly or Daylight.Plates.Setting("dotSkull") == false or not (region(p.dotSkull) and fn(P, "SpotOf")) then return nil end
    local spot, _, x = call(P.SpotOf, p, "skull")
    if spot ~= (right and "outright" or "outleft") then return nil end
    local gap = type(P.BESIDE_GAP) == "table" and tonumber(P.BESIDE_GAP.skull) or 3
    return gap + (right and 1 or -1) * (tonumber(x) or 0) + p.dotSkull:GetWidth()
end

-- The room between the skull and a row's ink, and between a row and the crowd control after it.
Daylight.Plates.SKULL_ROOM, Daylight.Plates.ROW_ROOM = 3, 3

-- Puts the crowd control's row f after plate p's debuffs row, on the side it grows to, level with its end nearest the bar.
local function setAfter(f, p, row, gap, up)
    local at = p.spotAt.debuffs
    local point = at and at.L.point or "BOTTOM"
    local v, left = point:find("^TOP") and "TOP" or "BOTTOM", point == "RIGHT"
    f:ClearAllPoints()
    f:SetPoint(v .. (left and "RIGHT" or "LEFT"), row, v .. (left and "LEFT" or "RIGHT"), left and -gap or gap, v == "TOP" and 0 or up)
end

-- How far a row at L moves, across and up, for a crowd control that stands after the debuffs, foot over their place, with ink of its
-- own. Daylight UI keeps room for it where it was, before the defensive, and none over the debuffs, where it is the taller one.
local function makeWay(p, what, L, foot, ink)
    local n = plateNs()
    local P, A = type(n) == "table" and n.Plate, plateAuras()
    if Daylight.Plates.Setting("cc") ~= true or not (fn(P, "SpotOf") and fn(A, "Room")) then return 0, 0 end
    local spot, debuffs = call(P.SpotOf, p, what), call(P.SpotOf, p, "debuffs")
    local across, high = call(A.Room, "cc")
    local gap, beside = tonumber(P.CHAIN_GAP) or 2, L.point == "LEFT" or L.point == "RIGHT"
    local x, y = 0, 0
    if what == "defensives" and call(P.SpotOf, p, "cc") == spot and not (beside and debuffs == spot) then
        if beside then x = -(across + gap) else y = -(high + gap) end
    end
    if not beside and debuffs == spot then y = y + math.max(0, high + foot + ink - select(2, call(A.Room, "debuffs"))) end
    return L.point == "RIGHT" and -x or x, L.point:find("^TOP") and -y or y
end

-- placed(what, point) gives how far up a row goes, how far its ink reaches past its icons, and whether it stands after the debuffs.
-- shown(btn, parts, aura, w, h) runs for each icon of Daylight UI's sample plates ({ dispel, time, count }). True once Daylight UI's
-- nameplates are there; asked again until then.
local following = false
function Daylight.Plates.FollowAuras(placed, shown)
    if following then return true end
    local A = plateAuras()
    if not (fn(A, "Place") and fn(A, "ShowSample") and type(hooksecurefunc) == "function") then return false end
    following = true
    hooksecurefunc(A, "Place", function(f, what, at, p)
        if not KINDS[what] then return end
        local L = at.L
        local up, ink, after = placed(what, L.point)
        local rows = after and (type(p.sampleAuras) == "table" and p.sampleAuras[what] == f and p.sampleAuras or p.auras)
        local first = type(rows) == "table" and region(rows.debuffs)
        if first then return setAfter(f, p, first, Daylight.Plates.ROW_ROOM + ink, up) end

        -- Beside the bar, clear of the skull. A row the player put farther out stays there.

        local x, right = L.x, L.point == "LEFT"
        if what == "buffs" or what == "defensives" then
            local ccUp, ccInk, moved = placed("cc", L.point)
            if moved then
                local dx, dy = makeWay(p, what, L, (placed("debuffs", "BOTTOM")) + ccUp, ccInk)
                x, up = x + dx, up + dy
            end
        end
        if at.rel == p.hp and (right or L.point == "RIGHT") then
            local past = skullEnd(p, right)
            past = past and past + Daylight.Plates.SKULL_ROOM + ink or 0
            x = right and math.max(x, past) or not right and math.min(x, -past) or x
        end
        if up == 0 and x == L.x then return end
        f:ClearAllPoints()
        f:SetPoint(L.point, at.rel, L.relPoint, x, L.y + up)
    end)
    hooksecurefunc(A, "ShowSample", function(p, what, list)
        local row = KINDS[what] and type(p.sampleAuras) == "table" and p.sampleAuras[what]
        if not row then return end
        local w = Daylight.Plates.AuraSize(what)
        for i, aura in ipairs(list) do
            local btn = row.icons[i]
            local q = parts[btn] or find(btn)
            parts[btn] = q or false
            if q then
                q.kind, q.plate = what, p
                Daylight.Run(shown, btn, q, aura, w, heightOf(w))
            end
        end
    end)
    return true
end

-- How wide a row's icons are.
function Daylight.Plates.AuraSize(what) return Daylight.Plates.Setting(KINDS[what]) end

-- Places row again on the plate it belongs to, where Daylight UI last put it.
function Daylight.Plates.PlaceAuras(p, what, row)
    local A, at = plateAuras(), type(p.spotAt) == "table" and p.spotAt[what]
    if at and at.L and fn(A, "Place") then call(A.Place, row, what, at, p) end
end
end

-- after(r, ...) right after each SetText or SetAlpha on one of the plate's pieces (the name's and
-- level's text; the name's, level's, dragon's and target outline's alpha, the outline's written
-- by Plate.UpdateHurtBar, Plate.lua:283-310). Hooked once per region; Daylight UI reuses its
-- plates, so the hook stays and does nothing on a plate PenUltimate UI does not draw.
local textHooked = setmetatable({}, { __mode = "k" })
function Daylight.Plates.HookText(fs, method, after)
    if not region(fs) or type(hooksecurefunc) ~= "function" or type(fs[method]) ~= "function" then return false end
    local set = textHooked[fs]
    if not set then
        set = {}
        textHooked[fs] = set
    end
    if set[method] then return true end
    set[method] = true
    hooksecurefunc(fs, method, after)
    return true
end

-- == A plate for the Settings Preview (internal: Nameplates ns.Sample New, ENEMY, threatView, inExecute; ns.Plate
-- Layout, UpdateTarget, PlaceSpots, SizeGroup, PaintDragon, DropRing, ShowFaction, PaintMobTarget, Plain,
-- ApplyThreatPulse; ns.Combo Mine, LayoutRow; ns.Cast.sample; core UnitName, StyleName, NameStyle, Motion.On, Threat
-- Shared, IsTank) ==
--
-- Daylight UI's own options preview (Sample.New, Sample.lua) is a real plate made by the live code and never
-- given a unit. PenUltimate UI makes one of its own and takes its scripts away, so Daylight UI's API never hears of
-- it and no other addon's paint or repaint reaches it. For the length of one draw Daylight UI is handed the
-- fixture: the mob, the threat it shows, whether the player has combo points, that a group is there to hold
-- threat, and whether the player is its tank. What that preview would ask of the player or make up (the
-- mob's target, a player's faction, the picked execute view) answers nothing. Daylight UI's motion rests
-- meanwhile, so a mark that would sweep in is drawn whole. All are put back before the draw returns, an error
-- included.

do
local function plateSampleParts()
    local n = plateNs()
    if type(n) ~= "table" then return nil end
    local S, P, C = n.Sample, n.Plate, n.Combo
    if not (fn(S, "New") and type(S.ENEMY) == "table" and type(DUI.Threat) == "table" and fn(DUI.Threat, "Shared")
        and fn(DUI.Threat, "IsTank") and fn(DUI, "UnitName") and fn(DUI.Motion, "On") and fn(DUI.Motion, "Tween") and fn(C, "LayoutRow") and fn(C, "Mine")
        and fn(DUI.Style, "BarBack")) then return nil end
    for _, name in ipairs({ "Layout", "UpdateTarget", "PlaceSpots", "SizeGroup", "PaintDragon", "DropRing", "ShowFaction",
        "PaintMobTarget", "Plain", "ApplyThreatPulse", "Dim", "ExecutePct", "PaintThreatPct" }) do
        if not fn(P, name) then return nil end
    end
    return S, P, C, n
end

local function none() end
local standIn = Daylight.StandIn

-- A sample plate on frame parent, for a player of class token, or nil: { frame, p, parts (as the public paint names
-- them) }.
function Daylight.Plates.NewSample(parent, token)
    local S = plateSampleParts()
    if not S then return nil end

    -- Made out of sight, since its scripts report it once it shows.

    local shown = parent:IsShown()
    parent:Hide()
    local s

    -- Its bars go on Daylight UI's list of animated ones only once they wear an animation (SampleMotion).

    local made = function() s = S.New("threat", parent) end
    local track = type(DUI.BarFx) == "table" and fn(DUI.BarFx, "Track")
    Daylight.Privately(parent, token, function() standIn(track and { { DUI.BarFx, "Track", none } } or {}, made) end)
    if type(s) == "table" and region(s.frame) then
        s.frame:SetScript("OnShow", nil)
        s.frame:SetScript("OnHide", nil)
    end
    parent:SetShown(shown)
    local p = type(s) == "table" and s.p
    if not (type(p) == "table" and fn(s, "Refresh") and region(p.health)) then return nil end
    p.sampleRepaint = nil
    return { frame = s.frame, p = p, s = s, parts = { health = p.health, healthFill = p.health:GetStatusBarTexture(),
        healthBack = DUI.Style.BarBack(p.health), name = p.name, guild = p.sub, level = p.level, dragon = p.dragon } }
end

-- Daylight UI's animations of sample d's bars (internal core BarFx.Pick, Track; Plate.FxCfg). A bar that wears one
-- goes on Daylight UI's list, which has no way out: each change of style and loading screen then puts it in step
-- again. off: every one rests, and that costs nothing more.
function Daylight.Plates.SampleMotion(d, off)
    local _, P = plateSampleParts()
    local B, p = type(DUI.BarFx) == "table" and DUI.BarFx, d.p
    if not (P and fn(B, "Track") and fn(B, "Pick") and fn(P, "FxCfg")) then return end
    d.moving = d.moving or {}
    for kind, bar in pairs({ health = p.health, power = type(p.power) == "table" and p.power.bar or nil }) do
        local was, cfg = d.moving[kind], call(P.FxCfg, p, kind)
        local on = not off and call(B.Pick, { bar = bar, kind = kind, cfg = cfg }) ~= nil
        if region(bar) and (on or was) and was ~= (on and "on" or "off") then
            d.moving[kind] = on and "on" or "off"
            call(B.Track, bar, kind, "plate", nil, not on and "none" or nil, cfg)
        end
    end
end

-- Whether the player is a tank, as Daylight UI finds it (Threat.lua readTank) but kept nowhere, and whether he is in
-- a dungeon or a raid. They ask the game, so neither is called from a draw.
local function told(name, ...)
    local f = rawget(_G, name)
    if type(f) ~= "function" then return nil end
    local ok, v = Daylight.Guarded(f, ...)
    if ok and not isSecret(v) then return v end
end

function Daylight.Plates.PlayerTank()
    if told("UnitGroupRolesAssigned", "player") == "TANK" then return true end
    local spec = told("GetSpecialization")
    return spec ~= nil and told("GetSpecializationRole", spec) == "TANK"
end

function Daylight.Plates.PlayerInside() return told("IsInInstance") == true end

-- Gives sample unit u what Daylight UI's own sample enemy has of a cast, auras, marks and predicted health.
function Daylight.Plates.FillSample(u)
    local S = plateSampleParts()
    for _, key in ipairs({ "cast", "debuffs", "cc", "defensives", "buffs", "marker", "dots", "heals", "absorbs", "quest" }) do
        if S then u[key] = S.ENEMY[key] end
    end
end

-- Draws sample d (NewSample) from o: unit (Daylight UI's sample fields), target (the player's target, or one of the
-- others while he has a target elsewhere), threat (its state's name, or nil), quest (a mob the player's quests need), combo (the row of points
-- shows), page (the settings page of Daylight UI's it stands over, or nil), full (it casts and has auras and marks: FillSample), levelColor (answers for the mob as DaylightUI.LevelColor does for a unit), always (it does so though the player has it off), tank (the player is one), inside (he is in a dungeon), class (his token), seats (the caller seats the points' row itself, Combo.PlateSample, so a row already laid out is left as it stands). Its frame takes the bar's size at the plate's own scale. True once drawn.
function Daylight.Plates.DrawSample(d, o)
    local S, P, C, n = plateSampleParts()
    if not S then return false end
    local s, p, cfg = d.s, d.p, n.cfg

    -- A page of the points shows their row though the player has it off, so his settings are read through a table
    -- that says it is on.

    local place = P.PlaceSpots
    if o.always and cfg.comboPoints ~= true then cfg = setmetatable({ comboPoints = true }, { __index = cfg }) end
    local fixture = {
        { DUI.Threat, "Shared", function() return true end },
        { DUI.Threat, "IsTank", function() return o.tank == true end },
        { C, "Mine", function() return o.combo == true end },
        { n, "cfg", cfg },
        { P, "hasTarget", true },

        -- Its pieces stand as a live plate's do. A sample's leave room for a skull and for the texts' widths.

        { P, "PlaceSpots", function(plate)
            plate.isSample = nil
            local ok = call(place, plate)
            plate.isSample = true
            return ok
        end },
    }
    local setScale = p.SetScale
    local rest = { { DUI.Motion, "On", function() return false end } }
    local sample = { { S, "ENEMY", o.unit }, { S, "threatView", o.threat }, { S, "inExecute", false }, { S, "enemyLine", nil },
        { S, "enemyKind", nil }, { P, "Plain", none },

        -- The refresh is at the plate's own scale, not 1, so what it lays out is not laid out again below. The points are.

        { p, "SetScale", function() setScale(p, tonumber(cfg.scale) or 1) end }, { C, "LayoutRow", none } }
    if o.full then
        sample[#sample + 1] = { DUI, "UnitName", function() return o.unit.victim end }
    else
        for _, name in ipairs({ "ShowFaction", "PaintMobTarget" }) do sample[#sample + 1] = { P, name, none } end
        sample[#sample + 1] = { DUI, "UnitName", none }
    end
    if type(n.Cast) == "table" then sample[#sample + 1] = { n.Cast, "sample", nil } end
    if o.levelColor and fn(DUI, "LevelColor") then sample[#sample + 1] = { DUI, "LevelColor", o.levelColor } end
    s.id = o.threat and "threat" or o.page or "plates"

    -- Its name in the player's name style, and its title where one shows (Plate.UpdateName, RoleOf). The target of a mob
    -- without power has an empty power bar when Daylight UI shows the target's alone (Power.Wanted).

    local u = o.unit
    u.name = fn(DUI, "StyleName") and fn(DUI, "NameStyle") and call(DUI.StyleName, u.called, nil, call(DUI.NameStyle, "nameplates")) or u.called
    u.job = not o.inside and u.title or nil
    if u.dry then
        local empty = o.target and cfg.powerShow == "target"
        u.power, u.powerToken = empty and 0 or nil, empty and "RAGE" or nil
    end

    -- The mob's kind, of those that color its bar (Plate.MobKind).

    local kind = u.special
    o.unit.kind = o.quest and cfg.questBar == true and "quest" or kind and cfg[kind .. "Bar"] == true and kind or o.unit.powerToken == "MANA" and cfg.casterBar == true and "caster" or nil
    p.laid = nil
    return Daylight.Privately(d.frame, o.class, function()
        Daylight.Plates.SampleMotion(d)
        if not standIn(fixture, function()
        local still = standIn(rest, function()
            if not standIn(sample, function() s.Refresh(1e5, 1e5) end) then error("the sample plate's refresh failed") end

            -- Daylight UI's preview is always the target with a raid marker, a quest mark and a share of the
            -- threat. The rest as its live plate has them.

            if not o.full then
                p.marker:Hide()
                p.dotVeil:Hide()
                p.dotSkull:Hide()
                p.mobTarget:Hide()
                P.ShowFaction(p, nil)
            end
            if not (o.threat or o.full) then p.threatPct:Hide() end
            if not (o.quest or o.full) then
                p.quest:Hide()
                p.questArt:Hide()
                p.questCount:Hide()
            end
            p.questUnit = o.quest == true and (cfg.quest == true or cfg.questBar == true) or nil
            p.kind = o.unit.kind

            -- In the live plate's order (Manager.lua UpdateTargets): laid out at the plates' own scale,
            -- marked, then put in its size group, whose zoom lays nothing out again.

            local base = tonumber(cfg.scale) or 1
            local scale = base
            local function size(name)
                local group = name and P.SizeGroup(cfg, name)
                scale = base * (type(group) == "table" and tonumber(group.scale) or 1)
                p.sizeGroup = name
                p:SetScale(scale)
                P.Layout(p)
            end
            p.sampleTarget = o.target == true
            p.spotsStale = true
            size(nil)
            P.PaintDragon(p, o.unit.classification)
            P.DropRing(p.outline)
            P.DropRing(p.glow)
            p.markStyle = nil
            P.UpdateTarget(p)
            -- A target was one of the others before, and keeps what it was laid out at then.

            local others = type(cfg.others) == "table" and cfg.others or {}
            local plain = (others.width or 1) == 1 and (others.height or 1) == 1 and (others.scale or 1) == 1
            local grouped = cfg.targetScale and not plain
            if o.target and grouped then size("others") end
            local name = o.target and cfg.targetScale and "target" or cfg.threatSize == true and o.threat or grouped and "others" or nil
            if name then size(name) end
            p.dimGoal = nil
            P.Dim(p, true)

            -- The laying out shows the light of the execute range; the mob is over it or in it.

            local low = P.ExecutePct(p)
            for _, light in ipairs(low and p.exec.lights or {}) do light:SetAlpha(o.unit.health / 100 <= low and 1 or 0) end
            if o.threat and p.threatPctOn then
                local mode = cfg.threatPctColor or "threat"
                P.PaintThreatPct(p.threatPct, mode, mode == "threat" and o.threat or nil)
            end
            if p.comboRow then
                local kind = p.comboRow.kind   -- retail's: as many points as you have now
                if kind then C.Count(p.comboRow, DUI.ResourceKinds.Max(kind, p.comboRow)) end
                local row = p.comboRow
                if not (o.seats and Daylight.PlateCombo.Size(row) and row.pipH == (cfg.comboHeight or C.HEIGHT)) then C.LayoutRow(row, p) end
                p.spotsStale = true
                P.PlaceSpots(p)
            end
            p:ClearAllPoints()
            p:SetPoint("CENTER", d.frame, "CENTER")
            d.frame:SetSize(p.hp:GetWidth() * scale, p.hp:GetHeight() * scale)
        end)
        if not still then error("the sample plate was not drawn") end

        -- The threat pulse and the outline's light ask for motion too, and start once it is back.

        P.ApplyThreatPulse(p, p.threatNow)
        if p.markStyle == "outline" and cfg.targetLight ~= "none" then
            local scale = p:GetScale()
            p.markStyle = nil
            p:SetScale(tonumber(cfg.scale) or 1)
            P.UpdateTarget(p)
            p:SetScale(scale)

            -- The light is whole at once: its fade in would run on in Daylight UI's motion after the draw.

            local ring = p.outline
            if ring.glowDots and fn(ring, "glowFadeStep") then
                local whole = 1
                DUI.Motion.Tween(ring.glowDots, whole, whole, 0)
                ring.glowFadeStep(whole)
            end
        end
        end) then error("the sample plate was not drawn", 0) end
    end)
end

-- Whether your class shows a resource in points on your target's plate now (Combo.lua wanted). Retail alone.
function Daylight.Plates.RetailPoints(class)
    local K = DUI.ResourceKinds
    local kind = K.PointsOf(class)
    return kind ~= nil and K.Applies(kind, class)
end

-- What those points are called: the class's own on retail ("Holy Power"), "Class points" for a class with none there.
function Daylight.Plates.PointsName(class)
    if not Daylight.Retail() then return "Combo points" end
    local kind = DUI.ResourceKinds.PointsOf(class)
    if not kind then return "Class points" end
    return kind.id == "comboPoints" and "Combo points" or kind.label
end

-- The label of the row that shows them: "Show combo points", "Show Holy Power".
function Daylight.Plates.PointsRow(class)
    return "Show " .. Daylight.Plates.PointsName(class):gsub("^C(%a+ points)$", "c%1")
end

-- The row of points on sample d, or nil.
function Daylight.Plates.SampleRow(d) return d.p.comboRow end
end

-- == Windows (public me.Paint "window"; the Character window's internals; docs/tasks/p3-window-shell.yaml) ==
--
-- Every reach below the Paint is guarded three ways (D12, D28): what the part needs was found there
-- and of the right shape (Daylight.Fit), each table and function is checked before use, and each
-- call runs under PenUltimate UI's own guard (Windows.Guard; me.Hook runs an after-hook under its own).
-- A failed check returns nil, and the window keeps Daylight UI's look. The public calls the
-- window dressing makes (Paint, Off, Unhook, Name) use no Daylight UI helper, so a lost fit
-- check calls no internal.

Daylight.Windows = {}

-- An error value the guard does not report: a piece that refused is kept and tried again.
Daylight.Windows.SILENT = setmetatable({}, { __tostring = function() return "PenUltimate UI: tried again" end })

local reported, reportedN = {}, 0
local SECRET_KEY, PLAIN_KEY = {}, {}

-- The game's own secret test. Nothing is compared, formatted or indexed before it.
local function secretValue(v)
    local is = rawget(_G, "issecretvalue")
    return type(is) == "function" and is(v) == true
end

local function hand(err)
    local handler = type(geterrorhandler) == "function" and geterrorhandler()
    if type(handler) == "function" then xpcall(handler, keep, err) end
end

local function text(err) return tostring(err) end

-- Reports err once. A secret error is passed on as it is, once a session, never compared or
-- formatted. An error whose text cannot be made is reported once, as one.
local function report(err)
    if secretValue(err) then
        if reported[SECRET_KEY] then return end
        reported[SECRET_KEY] = true
        return hand(err)
    end
    if rawequal(err, Daylight.Windows.SILENT) then return end
    local ok, key = xpcall(text, keep, err)
    if not ok or type(key) ~= "string" or secretValue(key) then key = PLAIN_KEY end
    if reported[key] then return end
    if reportedN < 200 then
        reported[key], reportedN = true, reportedN + 1
    end
    hand(err)
end

local function guarded(ok, ...)
    if ok then return true, ... end
    xpcall(report, keep, (...))
    if secretValue((...)) or not rawequal((...), Daylight.Windows.SILENT) then Daylight.Fit.Blame() end
    return false
end

-- Runs f under PenUltimate UI's own guard, with no Daylight UI helper: true and f's results, or false
-- after an error. Each error is reported once, to the game's error handler. Nothing in the
-- reporting can raise past it.
function Daylight.Windows.Guard(f, ...)
    if type(f) ~= "function" then return false end
    return guarded(xpcall(f, keep, ...))
end

local guard = Daylight.Windows.Guard

-- == Which parts of the look this Daylight UI can carry (D28; docs/tasks/newer-daylight.yaml) ==
--
-- A part is on when what it reaches in Daylight UI is there and has the shape this adapter was written for, whatever the version says. Each
-- part is judged once, at its first use. A part that fails stays Daylight UI's, and Compat.lua tells the player.
--
-- A row of Fit.PARTS: { id, words (for the player), at (the module whose namespace it needs, nil: the core), of (the part it belongs to),
-- locked (the versions it is on for: a tested one, or one its own internals were read for), core and own (what it needs in the core and in that namespace), ask(DUI) (whether the answers are as
-- expected), pages (one page of a window each: a missing one stays Daylight UI's alone, and the part is on) }.
-- A need is { path of a table, fn, number, string, table: the names of that kind it holds }.

do
local function everyFit()
local Fit = {}
Daylight.Fit = Fit

-- The versions (major.minor of DUI.VERSION) every internal below was read for. On any other a part that keeps raising goes off for the
-- session, and a locked one is off unless it names that version.
Fit.TESTED = { ["3.4"] = true, ["3.5"] = true }

-- The errors a part may raise on an untested version before it goes off.
Fit.LIMIT = 3

local function piece(t)
    if type(t) ~= "table" or type(t.GetObjectType) ~= "function" then return false end
    local kind = t:GetObjectType()
    return kind == "Texture" or kind == "MaskTexture" or kind == "Line" or kind == "FontString"
end

local function rgb(c) return type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number" end

-- The first full shell there is has the fields every box's look reads. An aura button's shell is lean: Daylight UI gives it no
-- background (Style.lua 1459-1466).
local function shellAsked(D)
    local S = D.Style
    local iter, state, s = S.Shells()
    repeat s = iter(state, s) until s == nil or not s.lean
    if s == nil then return true end
    return S.GetShell(s:GetParent()) == s and type(s.opts) == "table" and piece(s.bg) and piece(s.lit) and type(s.border) == "table"
        and piece(s.border.TOP) and type(s.band) == "table" and type(S.ShellLook(s)) == "table"
end

local function backAsked(D) return rgb(D.Style.BackColor()) and type(D.Style.BackAlpha()) == "number" end

local HELD = { "Style", fn = "HoldFont" }
local LIGHT = { "Win.Parts", fn = "Light" }

Fit.PARTS = {
    { "windows", "the windows' background and border" },
    { "lines", "the lines under window titles and tabs", of = "windows",
        core = { { "APIReport", fn = "Owned" }, { "Style", fn = "AccentPair PaintAccent" } },
        ask = function(D) return type(D.APIReport.Owned("window", "shell")) == "boolean" end },
    { "map", "the world map", of = "windows", core = { { "Style", fn = "BackHole" } } },
    { "character", "the insides of the Character window", of = "windows", at = "Character",
        pages = { { "PetPage", fn = "Refresh" } },
        own = { { "", fn = "Setting" }, { "Window", fn = "ShowPage Refresh" }, { "List", fn = "Draw PaintBar", number = "PICK_ALPHA" },
            { "Colors", fn = "Tab Line" }, { "Slots", fn = "Paint", table = "frames" }, { "Gear", fn = "QualityColor" } },
        core = { { "Style", fn = "Accent PaintAccent" }, { "Palette", fn = "Paint" }, { "Gradients", fn = "Has Colors" },
            { "Widgets", fn = "BarColor BarAccent BarPair BarFrom" } } },
    { "quests", "the quest journal and tracker", of = "windows", at = "Quests",
        own = { { "Journal", fn = "FillList FillQuest" }, { "Tracker", fn = "FitBox Look Queue", table = "BOX_PAD" }, { "Rows", fn = "Paint Hover Dim" },
            { "Details", fn = "Show", table = "HEAD" }, { "Look", fn = "PaintTexture Color PaintBar" }, { "Data", fn = "Objectives" } },
        core = { LIGHT, { "Win.Parts", fn = "QualityColor" }, { "Style", fn = "GetShell BarBack" }, { "Widgets", fn = "BarAccent BarFrom" } } },
    { "npc", "the insides of the NPC window", of = "windows", at = "NPC", core = { LIGHT },
        pages = { { "Window", fn = "PaintFooter" }, { "Shop", fn = "PaintFooter" }, { "Train", fn = "PaintFooter" } } },

    -- The functions these windows' hooks hear are added to their pages (LHOOKS, below).

    { "craft", "the insides of the Professions window", of = "windows", at = "Professions", core = { LIGHT }, pages = {} },
    { "book", "the insides of the Spellbook", of = "windows", at = "Book", core = { LIGHT }, pages = {} },
    { "guild", "the insides of the Guild window", of = "windows", at = "Guild", core = { LIGHT }, pages = {} },
    { "social", "the insides of the Social window", of = "windows", at = "Social", core = { LIGHT }, pages = {} },
    { "bags", "the insides of the bag and bank windows", of = "windows", at = "Bags", core = { { "Widgets", fn = "BarFrom BarAccent" } },
        own = { { "Categories", fn = "Color" } }, pages = {} },

    -- A slot is a secure button and the item in it is used by clicking it. Its hidden shell and its row are found by private fields, so one
    -- that means something else could leave a slot blank or make the game refuse its clicks in a fight.

    { "slots", "bag and bank slots", of = "windows", at = "Bags", locked = { ["3.4"] = true, ["3.5"] = true }, core = { { "Style", fn = "GetShell" } },
        own = { { "Items", fn = "Parts", table = "EMPTY" }, { "Layout", fn = "PaintRow" } }, pages = {} },

    { "boxes", "the boxes of everything else", of = "windows",
        core = { { "Style", fn = "Shells GetShell LayoutShell PaintShellColors CutShell SetShellColors LightShell ShellLook GetCut CutCorner "
            .. "IsHeavy EdgePieces BackColor BackAlpha", table = "BACKGROUND", number = "BACKGROUND_ALPHA" }, { "ShellGlow", fn = "Pieces" } },
        ask = function(D) return shellAsked(D) and backAsked(D) end },
    { "barborders", "the border colors of the pet, stance and bag buttons", of = "boxes", at = "ActionBars",
        own = { { "Skin", fn = "PaintBorder GetParts LookFor" } }, core = { { "ActionButtonLook", fn = "PaintBorder", table = "LIT NORMAL" } } },
    { "rolls", "the loot roll cards", of = "boxes", at = "Skins",
        own = { { "RollStack", fn = "Relayout Refresh Settings", table = "brackets" }, { "Kit", fn = "ShellOf" },
            { "RollCard", number = "HEAD ICON TIMER SUM FOOT" } }, core = { { "Motion", fn = "SlideIn Settle AlphaTo" } } },
    { "questions", "the question box", of = "boxes", core = { { "Win", fn = "Open Close" }, { "Win.Feel", fn = "Cancel Shift", number = "OPEN CLOSE" },
        { "Motion", fn = "Ghost PickedWindowMotion" } } },
    { "buttons", "buttons", of = "windows", after = "boxes",
        core = { { "Widgets", fn = "ButtonLook Glow GlowAround Close DressClose" }, { "Widgets.BUTTON.gleam", table = "color" }, { "Style", fn = "AccentPair" },
            { "Win.Parts", fn = "Tone" } },
        ask = function(D) return rgb(D.Widgets.BUTTON.gleam.color) end },
    { "controls", "sliders, switches, lists, fields and tabs", of = "windows",
        core = { { "Widgets", fn = "SwitchLook SliderLook Slider InputLook dropdown OpenMenu CloseMenu MenuRow Round Chip TabLook",
            number = "KNOB KNOB_BIG" }, { "Motion", fn = "Running" }, { "Style.INK", table = "WARN" } },
        ask = function(D) return not D.Motion.Running({}) end },
    { "skins", "the buttons and fields of the game's windows and of addons", of = "windows", at = "Skins",
        own = { { "Kit", fn = "Shell Paint ShellOf ButtonOf TraceOf TabOf RowOf InputOf Dropdown BareButton SideTab Tab Row InkGameText Item" },
            { "Kit.LOOK", table = "control input" }, { "WindowScale", fn = "Apply" }, { "NeedRoll", fn = "Pill" } } },
    { "insides", "the insides of the other windows", of = "windows", after = "boxes",
        core = { { "Win.Parts", fn = "Stack Footer Rule PickWash SetItemIcon Light QualityColor" }, { "Win.Parts.TableClass", fn = "SetRows" },
            { "Widgets", fn = "BarAccent BarFrom BarPair" } } },
    { "cards", "the detail cards", of = "insides", core = { { "Social.Detail", fn = "Set" } } },
    { "gear", "gear slots in the Inspect window", of = "insides", core = { { "Char.Slots", fn = "Paint" } } },
    { "talents", "talent trees", of = "insides", core = { { "Book.Talents", fn = "FillTree", number = "HEAD" } } },
    { "legacy", "the lists in Legacy", of = "insides",
        core = { { "Legacy.Trees", fn = "Build" }, { "Legacy.Challenges", fn = "Build" }, { "Legacy.Progress", fn = "Render" } } },
    { "lfg", "the group finder's form", of = "insides", core = { { "Lfg.Listing", fn = "Build LendNote Glow" }, { "Lfg.Panel", fn = "Build" } } },
    { "testbox", "the check boxes of the test and unlock modes", of = "controls",
        core = { { "TestBox", fn = "Layout" }, { "TestBox.Unlock", fn = "Layout" } } },

    { "tooltips", "the tooltips' border", at = "Tooltip",
        own = { { "Tooltip", fn = "Shell HeaderShell Skin PaintLight Settle ResetColors Line", string = "LOOK" }, { "Rich", fn = "On Bare" }, { "RichPanel", fn = "Get For Header Gap PaintWash PaintBar Tiles Tags" }, { "RichRead", fn = "Unit" },
            { "RichSpells", fn = "Read" }, { "RichWorld", fn = "Rank Tags DropShown MarkRank Words" }, { "RichItems", fn = "Tag" }, { "RichPill", fn = "Frame Fill" }, { "TipGhost", fn = "Of Take" } },
        core = { { "Style", fn = "Shells GetShell PaintShellColors ShellLook CutShell BackColor BackAlpha GetCut JoinEdge DressText", string = "CUT_MASK",
            table = "BACKGROUND", number = "BACKGROUND_ALPHA" }, { "Style.SHELL_ART", string = "CORNER" } },
        ask = function(D) return shellAsked(D) and backAsked(D) end },

    { "banner.level", "the level up banner", at = "QoL", own = { { "LevelUp", number = "WIDTH" } }, core = { HELD } },
    { "banner.zone", "the zone title", at = "QoL", own = { { "ZoneTitle", number = "WIDTH" } }, core = { HELD } },
    { "banner.rep", "the reputation banner", at = "QoL", own = { { "RepBanner", number = "WIDTH" } }, core = { HELD } },
    { "banner.death", "the death banner", at = "QoL", own = { { "LastLight", number = "NAME LINE_WIDTH" } }, core = { HELD } },
    { "banner.flight", "the landing banner", at = "QoL", own = { { "Flight", fn = "Welcome WelcomeSample", number = "WELCOME_W" } }, core = { HELD } },
    { "banner.quest", "the quest progress lines", at = "Quests", own = { { "Progress", fn = "Show", table = "rows" } }, core = { HELD } },
    { "banner.pull", "the pull timer", at = "UnitFrames", own = { { "Pull", fn = "Start Running" } }, core = { HELD } },

    { "banner.cc", "the crowd control alert", at = "Skins", own = { { "CcAlert", fn = "Layout Land" } },
        core = { HELD, { "Style", fn = "GetShell HideShell CropIcon" }, { "Motion", fn = "Settle" } } },

    { "accent", "its accent color", core = { { "Style", fn = "Accent AccentSweep SplashAt Pop InkText PaintAccentText" } } },
    { "loot", "the loot feed", at = "QoL", own = { { "LootFeed", fn = "Rows Refresh", number = "GAP" } }, core = { { "Style", fn = "GetShell RelaySlant" } } },
    { "flight", "the flight timer", at = "QoL", own = { { "Flight", fn = "Update Refresh", number = "PAD_X LINE" } }, core = { HELD, { "Style", fn = "SetFace InkText" } } },
    { "afk", "the AFK screen", at = "QoL", own = { { "Afk", fn = "Show Read Tick ShowFact Preview", string = "HINT" } } },
    { "repbar", "the reputation bar", at = "InfoPanel", own = { { "RepBar", fn = "Read Update Apply" } }, core = { { "Style", fn = "GetShell" } } },
    { "databar", "the line on the data bar", at = "InfoPanel", core = { { "Style", fn = "EndsOf GetShell" } },
        own = { { "DataBar", fn = "Apply Cut Slid" }, { "DataTexts", fn = "ReadDurability" } } },
}

if DUI.IS_RETAIL then
    table.insert(Fit.PARTS, { "banner.head", "the talking head", at = "Skins",
        own = { { "TalkingHead", fn = "Layout Paint SetName SetWords Line Refresh", number = "LINE MODEL_W TAB_X NAME_MAX", table = "SIZES SMALL" } },
        core = { { "Style", fn = "GetShell SetTextFont" } } })
    table.insert(Fit.PARTS, { "banner.timeline", "the boss timeline",
        core = { { "BossTimeline", fn = "Live New Along", number = "SPAN HOT_SIZE" }, { "Style", fn = "GetShell CropIcon" } } })
    table.insert(Fit.PARTS, { "finder", "the insides of the group finder", of = "insides", pages = {},
        core = { { "Lfg.Retail", fn = "ShowPage" }, { "Lfg.Retail.Find", fn = "Card FillPlaces" }, { "Lfg.Retail.Groups", fn = "State" } } })
end

local byId = {}
for _, p in ipairs(Fit.PARTS) do byId[p[1]] = p end

-- Adds the page of part id that function name of table t draws.
function Fit.Page(id, t, name)
    local pages = byId[id].pages
    pages[#pages + 1] = { t, fn = name }
end

-- == Judging ==

local verdict = {}                                  -- part -> whether it may dress
local shapes = {}                                   -- part -> whether what it reaches is there
local faults = {}                                   -- part -> how many errors it raised
local tripped = {}                                  -- part -> true once it went off for the session
local at = {}                                       -- the version, its major.minor and API number the verdicts are for, and whether it is a tested one

-- The API the adapter is written on: 1.32 or later of major version 1.
local function apiFits() return type(API) == "table" and API.major == 1 and type(API.minor) == "number" and API.minor >= 32 end

function Fit.Version() return type(DUI.VERSION) == "string" and DUI.VERSION or "?" end

-- The verdicts are dropped when the version changed.
local function fresh()
    if at.v == DUI.VERSION and at.minor == API.minor then return end
    local mm = Fit.Version():match("^(%d+%.%d+)")
    at.v, at.minor, at.mm, at.tested = DUI.VERSION, API.minor, mm, mm ~= nil and Fit.TESTED[mm] == true
    wipe(verdict)
    wipe(shapes)
end

local function tested()
    fresh()
    return at.tested
end

-- Module name's namespace, once its addon is loaded, and whether the player has the module on.
local function spaceOf(name)
    local get = fn(DUI, "GetModule")
    if not get then return nil end
    local ok, mod = xpcall(get, keep, DUI, name)
    if ok and type(mod) == "table" and type(mod.ns) == "table" then return mod.ns, mod.enabled and true or false end
    return nil
end

local KINDS = { fn = "function", number = "number", string = "string", table = "table" }

local function holds(root, needs)
    for _, need in ipairs(needs or {}) do
        local t = root
        for key in need[1]:gmatch("[^.]+") do t = type(t) == "table" and t[key] or nil end
        if type(t) ~= "table" then return false end
        for kind, is in pairs(KINDS) do
            for name in (need[kind] or ""):gmatch("%S+") do
                if type(t[name]) ~= is then return false end
            end
        end
    end
    return true
end

local function look(p)
    local own = p.at and spaceOf(p.at)
    if p.at and not own then return nil end
    if not (holds(DUI, p.core) and holds(own, p.own)) then return false end
    if not p.ask then return true end
    local ok, yes = xpcall(p.ask, keep, DUI)
    return ok and yes == true
end

-- Whether part p has what it reaches; nil while its module is not loaded.
local function shaped(p)
    fresh()
    local s = shapes[p]
    if s == nil then
        s = look(p)
        shapes[p] = s
    end
    return s
end

local function judge(id)
    local p = byId[id]
    if not apiFits() or tripped[id] or p.locked and not (tested() or p.locked[at.mm or ""]) or p.after and not Fit.Ok(p.after) then return false end
    return shaped(p)
end

local absent = {}                                   -- part -> the time its module was last found not loaded

-- Whether part id may dress now. Every hook asks on each call. A part whose module is not loaded is judged again on another frame.
function Fit.Ok(id)
    if at.v ~= DUI.VERSION or at.minor ~= API.minor then fresh() end
    local v = verdict[id]
    if v ~= nil then return v end
    local now = GetTime()
    if absent[id] == now then return true end
    v = judge(id)
    verdict[id], absent[id] = v, v == nil and now or nil
    return v ~= false
end

-- Whether part id's internals can be called: what gives a part back may use them after the part went off.
function Fit.There(id) return apiFits() and shaped(byId[id]) == true end

-- Whether the player has part id's module on in Daylight UI, and the part it belongs to works, but it does not.
function Fit.Off(id)
    local p = byId[id]
    if p.at and not select(2, spaceOf(p.at)) then return false end
    return not Fit.Ok(id) and not (p.of and not Fit.Ok(p.of))
end

-- Whether part id works but for a page or more of it.
function Fit.Partly(id)
    local p = byId[id]
    local own, is = nil, false
    if p.at then own, is = spaceOf(p.at) end
    return p.pages ~= nil and is and Fit.Ok(id) and not holds(own, p.pages)
end

function Fit.Words(id) return byId[id][2] end

-- == Errors in play ==

local blamed                                        -- the part whose code runs now, or nil

-- Compat.lua's, run on the frame after a part went off.
Fit.changed = nil

local due = false
local function tell()
    due = false
    if Fit.changed then Fit.changed() end
end

-- Part id does not work: off for the session on an untested version, given back on the next frame.
function Fit.Break(id)
    if tested() or tripped[id] then return end
    tripped[id] = true
    wipe(verdict)
    if due then return end
    due = true
    C_Timer.After(0, tell)
end

-- Counts one error of part id's.
function Fit.Fault(id)
    if tested() then return end
    faults[id] = (faults[id] or 0) + 1
    if faults[id] >= Fit.LIMIT then Fit.Break(id) end
end

-- An error the guard caught. Code no part has named is the windows'.
function Fit.Blame() Fit.Fault(blamed or "windows") end

-- Whether the part that runs now is part id or belongs to it.
local function within(id)
    local p = blamed
    while p do
        if p == id then return true end
        p = byId[p].of
    end
    return false
end

local function back(was, ...)
    blamed = was
    return ...
end

-- Daylight.Windows.Guard for part id's code: an error it catches counts against the part. A part that belongs to id keeps its own errors.
local guards = {}

function Fit.Guard(id)
    local g = guards[id]
    if not g then
        g = function(f, ...)
            local was = blamed
            if was ~= id and not within(id) then blamed = id end
            return back(was, Daylight.Windows.Guard(f, ...))
        end
        guards[id] = g
    end
    return g
end

-- Function f of part id's, for a hook. On an untested version its errors count.
function Fit.Heard(id, f)
    if tested() then return f end
    local run = Fit.Guard(id)
    return function(...) run(f, ...) end
end

-- The part of id's whose code runs now, or nil.
function Fit.Within(id) return blamed ~= id and within(id) and blamed or nil end

-- Whether every one of Daylight UI's pieces in list is a texture or a text. Anything else, a button of the game's too, is never hidden.
-- On a tested version they are known to be.
function Fit.Pieces(list)
    if at.tested then return true end
    for _, t in pairs(list) do if not piece(t) then return false end end
    return true
end
end
everyFit()
end

-- Whether the windows may be dressed now.
function Daylight.Windows.Checked() return Daylight.Fit.Ok("windows") end

-- Paints every Daylight UI window of kind ("window", the default, or "gamewindow": the game's
-- windows the Skins module dresses) after each of its own paints, claiming nothing (public
-- me.Paint, API 1.19). A handle for Off, or nil.
function Daylight.Windows.Paint(paint, kind)
    local me = ns.me
    if not fn(me, "Paint") then return nil end
    local ok, h = guard(me.Paint, kind or "window", paint, { owns = {} })
    if ok and h then return h end
    return nil
end

-- What Daylight UI draws a window's progress bar from (internal Widgets.Bar, Options/Widgets.lua 193-208, 2946-3011):
-- round and its nine-slice margin, the end caps' masks, and the bar texture and background picked on General (fill,
-- with shade its darkening copy when it has one; back), each nil with none picked. Files only: nothing is made.
function Daylight.Windows.BarArt()
    local root = type(DUI) == "table" and DUI.MEDIA
    if type(root) ~= "string" then return nil end
    local S, B = DUI.Style, DUI.Widgets or {}
    local art = { round = root .. "ui-round.png", slice = 10, left = root .. "mask-cap-l.png", right = root .. "mask-cap-r.png" }
    if fn(S, "SharedBar") and B.BAR_SLOT then art.fill = call(S.SharedBar, B.BAR_SLOT) end
    if fn(S, "SharedBack") and B.BACK_SLOT then art.back = call(S.SharedBack, B.BACK_SLOT) end
    if art.fill and fn(S, "ShadeOf") then art.shade = call(S.ShadeOf, art.fill) end
    return art
end

-- Stops a paint: Daylight UI repaints its windows' pieces at once (public API.Off). True when
-- API.Off ran to its end.
function Daylight.Windows.Off(handle)
    if not (handle and fn(API, "Off")) then return false end
    return (guard(API.Off, handle)) == true
end

-- Calls cb(scope, path) after each change of a Daylight UI setting (public me.On "SettingChanged",
-- fired after the module's own OnSettingChanged ran, Core.lua 1122-1134). Lasts the session. False
-- when me.On is missing or refused it.
function Daylight.Windows.OnSetting(cb)
    local me = ns.me
    if not fn(me, "On") then return false end
    local ok, h = guard(me.On, "SettingChanged", cb)
    return ok and h ~= nil
end

-- Calls cb() whenever a plugin starts or stops a paint, a hook or a text (internal DUI.On
-- "PluginsChanged", API.lua 824, 4158), under PenUltimate UI's own guard. Lasts the session. False when
-- DUI.On is missing or refused it.
function Daylight.Windows.OnPlugins(cb)
    if not (Daylight.Windows.Checked() and fn(DUI, "On")) then return false end
    return (guard(DUI.On, "PluginsChanged", cb)) == true
end

-- Ends a hook (public me.Unhook). True when me.Unhook ran to its end.
function Daylight.Windows.Unhook(handle)
    local me = ns.me
    if not (handle and fn(me, "Unhook")) then return false end
    return (guard(me.Unhook, handle)) == true
end

-- A window's name: its paint info's (API.md "window" info), else its global name.
function Daylight.Windows.Name(f, info)
    if type(info) == "table" and type(info.name) == "string" then return info.name end
    if not (type(f) == "table" and fn(f, "GetName")) then return nil end
    local ok, name = guard(f.GetName, f)
    return ok and type(name) == "string" and name or nil
end

-- Whether another painter claims a part of kind's windows (kind: "window", the default, or
-- "gamewindow"; internal APIReport.Owned, API.lua 628-631; claims are kind-wide). PenUltimate UI claims
-- nothing, so a claim is always another plugin's. nil when the owner list cannot be read: the
-- caller leaves the part as it is then.
function Daylight.Windows.Claimed(part, kind)
    if not Daylight.Windows.Checked() then return nil end
    local R = type(DUI) == "table" and DUI.APIReport
    if not fn(R, "Owned") then return nil end
    local ok, v = guard(R.Owned, kind or "window", part)
    if not ok or type(v) ~= "boolean" then return nil end
    return v
end

-- Whether the accent is a pair (internal Style.AccentPair, Style.lua 1129-1139): Daylight UI's top
-- line is then a white vertex color with a gradient over it (Windows/Frame.lua 496). nil when it
-- cannot be read.
function Daylight.Windows.AccentPaired()
    if not Daylight.Windows.Checked() then return nil end
    local S = type(DUI) == "table" and DUI.Style
    if not fn(S, "AccentPair") then return nil end
    local ok, a = guard(S.AccentPair)
    if not ok then return nil end
    return a ~= nil and a ~= false
end

-- The Character window's namespace (internal: GetModule("Character").ns, the core's DUI.Char;
-- Character/Module.lua 17-21) once its window is built and ready, or nil:
--   window                 the built window (Character/Window.lua 441-480)
--   window.tabs, .pages    made in Window.BuildHeader and Window.Build (Window.lua 136, 457):
--                          the window paints once before either exists (Win.Header, Frame.lua 230)
--   Window.ShowPage        shows a page (Window.lua 224-242)
--   Window.Refresh(now)    refills the header and the open page (Window.lua 294-311)
--   List.Draw(L)           draws a list page's rows (List.lua 325-404)
--   List.PaintBar(b, k, c) colors a bar's fill (List.lua 74-86)
--   Colors.Tab(t, a)       the picked tab's line color (Colors.lua 109)
--   Colors.Line(t, a)      a header's line color (Colors.lua 107)
--   Slots.Paint(h, e, o)   fills a gear slot (Slots.lua 329-388); Slots.frames, the window's slots (182-183)
--   Gear.QualityColor(q)   a quality's color (Gear.lua 230-234)

-- A module's namespace for the window dressing, read under PenUltimate UI's own guard (no Daylight UI
-- helper), or nil.
local function windowModule(name)
    local get = fn(DUI, "GetModule")
    if not get then return nil end
    local ok, mod = guard(get, DUI, name)
    if not ok or type(mod) ~= "table" or not mod.enabled then return nil end
    return type(mod.ns) == "table" and mod.ns or nil
end

-- The Character namespace, read once per sweep: from Daylight.Windows.Sweep until the next frame
-- (or the next Sweep). Outside a sweep it is read on each ask.
local sweepNs, sweepOn, sweepEnds = nil, false, false

local function sweepEnd()
    sweepEnds = false
    sweepOn, sweepNs = false, nil
end

function Daylight.Windows.Sweep()
    sweepNs = nil
    if sweepEnds then return end
    if not (type(C_Timer) == "table" and type(C_Timer.After) == "function") then return end
    sweepEnds, sweepOn = true, true
    C_Timer.After(0, sweepEnd)
end

-- Whether a sweep holds what it read: the namespace and the hooks seen whole stay as read.
function Daylight.Windows.Sweeping() return sweepOn end

local function characterNs()
    if not sweepOn then return windowModule("Character") end
    if sweepNs == nil then sweepNs = windowModule("Character") or false end
    return sweepNs or nil
end

local function charReady()
    local c = characterNs()
    if type(c) ~= "table" or type(c.window) ~= "table" then return nil end
    if type(c.window.tabs) ~= "table" or type(c.window.pages) ~= "table" then return nil end
    local W, L, C, S, G = c.Window, c.List, c.Colors, c.Slots, c.Gear
    if not (fn(W, "ShowPage") and fn(W, "Refresh") and fn(L, "Draw") and fn(L, "PaintBar")
        and fn(C, "Tab") and fn(C, "Line") and fn(S, "Paint") and type(S.frames) == "table"
        and fn(G, "QualityColor")) then
        return nil
    end
    return c
end

-- The same, while the part fits: what dresses the window.
local function charNs()
    if not Daylight.Fit.Ok("character") then return nil end
    return charReady()
end

Daylight.Windows.Character = {}
local Character = Daylight.Windows.Character

-- Whether the Character window's internals are all there and checked (charNs).
function Character.Available() return charNs() ~= nil end

-- The built window, or nil.
function Character.Frame()
    local c = charNs()
    return c and c.window or nil
end

-- The window's built pages by id (internal window.pages, Window.lua 208-221, 461), or an empty table.
function Character.Pages()
    local c = charNs()
    return c and c.window.pages or {}
end

-- Whether gear slot h is one of the Character window's own (not the inspect window's, which
-- shares Slots.Paint: Slots.lua 137-185).
function Character.OwnSlot(h)
    local c = charNs()
    return c ~= nil and type(h) == "table" and h.key ~= nil and c.Slots.frames[h.key] == h
end

-- The window's gear slots by key (internal Slots.frames), or an empty table.
function Character.Slots()
    local c = charNs()
    return c and c.Slots.frames or {}
end

-- A quality's color r, g, b as the window draws it (internal Gear.QualityColor), or nil.
function Character.QualityColor(q)
    local c = charNs()
    if not c then return nil end
    local ok, r, g, b = guard(c.Gear.QualityColor, q)
    if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then return { r, g, b } end
    return nil
end

-- Whether the player has the window's "Gradient bars" on (internal ns.Setting("gradient"),
-- Window.lua 57, List.lua 76). True when it cannot be read: Daylight UI's default.
function Character.GradientBars()
    local c = charNs()
    if not (c and fn(c, "Setting")) then return true end
    local ok, v = guard(c.Setting, "gradient")
    return not ok or v ~= false
end

-- The word over stat group g, in its own letters (internal Stats.LABEL), or nil.
function Character.StatLabel(g)
    local c = charNs()
    local words = c and type(c.Stats) == "table" and c.Stats.LABEL
    local word = type(words) == "table" and words[g]
    return type(word) == "string" and word or nil
end

-- The hooks Character.Hook can make: cbs key -> { table key in the namespace, function name }.
local HOOKS = {
    tab = { "Colors", "Tab" }, line = { "Colors", "Line" }, draw = { "List", "Draw" },
    bar = { "List", "PaintBar" }, slot = { "Slots", "Paint" }, page = { "Window", "ShowPage" },
    pet = { "PetPage", "Refresh" }, stats = { "CharacterPage", "RefreshStats" }, week = { "StatColumn", "Refresh" }, header = { "Window", "PaintHeader" },
    tabs = { "Window", "LayoutTabs" },
}

-- The header high units tall over the pages, its rule at foot and the close button's middle at mid (all from the window's top), or Daylight
-- UI's own again (nil): internal Window.HEADER and Window.H and the page host's top. The window grows by as much as the header,
-- so its pages keep their room and none is laid out or filled again. The window holds the game's slot buttons, so only out of a fight. True when done, false when it waits.
do

local headWas, headY
local function onto(r, side, y)
    for i = 1, r:GetNumPoints() do
        local p, to, at, x = r:GetPoint(i)
        if not side or p == side then r:SetPoint(p, to, at, x, y) end
    end
end

function Character.Header(high, foot, mid)
    local c = characterNs()
    local W, f = c and c.Window, c and c.window
    if not (type(W) == "table" and type(W.HEADER) == "number" and type(W.H) == "number" and type(f) == "table" and type(f.host) == "table") then
        return high == nil
    end
    local want = high or headWas or W.HEADER
    if math.abs(W.HEADER - want) < 0.01 then return true end
    if InCombatLockdown() then return false end
    if not headWas then
        headWas = W.HEADER
        headY = select(5, f.close:GetPoint(1))
    end
    W.H, W.HEADER = W.H - W.HEADER + want, want
    f.host:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -want)
    onto(f.rule, nil, high and -foot or -want)
    onto(f.close, "TOPRIGHT", high and f.close:GetHeight() / 2 - mid or headY)
    f:SetHeight(W.H)
    return true
end

end

-- Gear slot h painted again as Daylight UI does (internal Slots.Paint), or its words placed again (Slots.FitText).
function Character.PaintSlot(h)
    local c = characterNs()
    if not (c and h.entry and fn(c.Slots, "Paint")) then return false end
    return (guard(c.Slots.Paint, h, h.entry, h.opts or {}))
end

-- Whether slot h stands in a column beside the character (internal Gear.BOTTOM: the weapons under it).
function Character.SideSlot(h)
    local c = characterNs()
    for _, key in ipairs(c and type(c.Gear.BOTTOM) == "table" and c.Gear.BOTTOM or {}) do
        if key == h.key then return false end
    end
    return h.key ~= "Ammo"
end
function Character.FitSlot(h)
    local c = characterNs()
    return c ~= nil and fn(c.Slots, "FitText") ~= nil and (guard(c.Slots.FitText, h))
end

-- Page p's stats filled again (internal CharacterPage.RefreshStats).
function Character.FillStats(p)
    local c = characterNs()
    return c ~= nil and fn(c.CharacterPage, "RefreshStats") ~= nil and (guard(c.CharacterPage.RefreshStats, p))
end

-- Pet page p's footer filled again (internal PetPage.Read, PetPage.PaintFooter).
function Character.FillPetFoot(p)
    local c = characterNs()
    local P = c and c.PetPage
    if not (fn(P, "Read") and fn(P, "PaintFooter")) then return false end
    local ok, d = guard(P.Read)
    return ok and type(d) == "table" and (guard(P.PaintFooter, p, d))
end

-- The header's words and tabs filled and laid out again as Daylight UI does (internal Window.PaintHeader, Window.LayoutTabs).
function Character.FillHeader()
    local c = characterNs()
    if not (c and c.window and fn(c.Window, "PaintHeader") and fn(c.Window, "LayoutTabs")) then return false end
    return (guard(c.Window.PaintHeader)) and (guard(c.Window.LayoutTabs))
end

-- Each hook handle -> the table and function it hooked, and the function me.Hook put there.
local hookAt = setmetatable({}, { __mode = "k" })

-- Hooks after the window's internals through public me.Hook. cbs names what to hear: tab(tex, a),
-- line(tex, a), draw(L), bar(bar, key, rgb), slot(h, e), page(id), pet(page) (the Pet page's own
-- Refresh, Pet.lua 274-288, which paints its XP bar with Widgets.BarAccent), week(page) (retail's
-- stats column filled, StatColumn.lua 407; Forever has none). Returns cbs key ->
-- handle for each hook Daylight UI took (a refused one is left out), or nil when the internals are
-- not all there.
function Character.Hook(cbs)
    local c = charNs()
    local me = ns.me
    if not (c and fn(me, "Hook")) then return nil end
    local out = {}
    for key, at in pairs(HOOKS) do
        local cb = cbs[key]
        local t = c[at[1]]
        if cb and fn(t, at[2]) then
            local ok, h = guard(me.Hook, t, at[2], cb)
            if ok and type(h) == "table" and h.dead ~= true then
                out[key] = h
                hookAt[h] = { at = at, tbl = t, fn = rawget(t, at[2]), space = characterNs }
            end
        end
    end
    return out
end

-- Whether Daylight UI ended a paint or hook handle's registration, read under the fit check
-- only: marked dead (internal field, API.lua 584-587, 4222-4224). False when it cannot say. A
-- registration that is not ended holds Daylight UI's dispatcher record until public me.Unhook
-- retires it (API.lua 4271-4309, 4480-4492).
function Daylight.Windows.Ended(h)
    if not Daylight.Windows.Checked() or type(h) ~= "table" then return false end
    return h.dead == true
end

-- Whether a hook's dispatcher no longer sits where me.Hook put it, read under the fit check
-- only: the window's table is another, or another function sits in its place. A detached hook
-- hears nothing, but its registration lives on until me.Unhook. False when it cannot say.
function Daylight.Windows.Detached(h)
    if not Daylight.Windows.Checked() or type(h) ~= "table" then return false end
    local at = hookAt[h]
    if not at then return false end
    local c = at.space()
    if type(c) ~= "table" or c[at.at[1]] ~= at.tbl then return true end
    return rawget(at.tbl, at.at[2]) ~= at.fn
end

-- Daylight UI fills its own open page once, as it does when the page shows (the page's own
-- Refresh, internal Window.pages[id].Refresh, Window.lua 228-240), so hooks just made see the
-- page's pieces. Only the page: the header (the title, the tabs) is not painted again. Only when
-- the window is shown and the open page's id is in own (another addon's page is never refilled).
-- True when the page was filled or there is nothing to fill; false when a read failed, the page's
-- Refresh is not there, or it failed.
function Character.FillOwnPage(own)
    local c = charNs()
    if not c then return false end
    local f = c.window
    if not fn(f, "IsShown") then return false end
    local ok, shown = guard(f.IsShown, f)
    if not ok then return false end
    if shown ~= true then return true end
    local id = f.current
    if not (type(id) == "string" and own[id]) then return true end
    local page = f.pages[id]
    if type(page) ~= "table" then return true end
    local W = c.Window
    local def = type(W) == "table" and type(W.pages) == "table" and W.pages[id]
    if not fn(def, "Refresh") then return false end
    return (guard(def.Refresh, page)) == true
end

-- == Giving the Character window's pieces back ==
--
-- Each paints one piece as the painter of Daylight UI's that drew it does, with the arguments it
-- was drawn with, so the piece takes Daylight UI's look of now. None redraws a list or calls a
-- hooked painter of another piece. Each needs the fit check and only the internals it calls
-- itself: true once it ran, false when one of those is not there (the caller gives the piece back
-- another way), and it raises when Daylight UI's painter does.

local function charMod()
    if not Daylight.Windows.Checked() then return nil end
    return characterNs()
end

local function part(key, name)
    local c = charMod()
    return c and fn(c[key], name) or nil
end

local function core(key, name)
    if not Daylight.Windows.Checked() then return nil end
    return type(DUI) == "table" and fn(DUI[key], name) or nil
end

-- The picked tab's line (Colors.Tab, Colors.lua 109).
function Character.PaintTab(tex, a)
    local paint = part("Colors", "Tab")
    if not paint then return false end
    paint(tex, a)
    return true
end

-- A header's line (Colors.Line, Colors.lua 107).
function Character.PaintLine(tex, a)
    local paint = part("Colors", "Line")
    if not paint then return false end
    paint(tex, a)
    return true
end

-- The player's own progress fill as List.PaintBar paints the "accent" key (List.lua 70-86): the
-- accent's color flat with "Gradient bars" off (Widgets.BarColor), else the accent's pair
-- (Widgets.BarAccent), the accent of now.
function Character.PaintOwnFill(b)
    local c = charMod()
    local color, flat, pair = core("Style", "Accent"), core("Widgets", "BarColor"), core("Widgets", "BarAccent")
    if not (c and fn(c, "Setting") and color and flat and pair) then return false end
    if c.Setting("gradient") == false then
        local r, g, bl = color()
        flat(b, r, g, bl)
    else
        pair(b)
    end
    return true
end

-- A list bar's fill as List.PaintBar paints a key other than the accent (List.lua 74-86): rgb flat
-- with "Gradient bars" off (Widgets.BarColor), else the key's own pair (Gradients.Colors,
-- Widgets.BarPair), else a pair made from rgb (Widgets.BarFrom). args is { key, rgb }.
function Character.PaintFill(b, args)
    local key, rgb = type(args) == "table" and args[1], type(args) == "table" and args[2]
    if key == "accent" then return Character.PaintOwnFill(b) end
    local c = charMod()
    local G = c and DUI.Gradients
    local flat, pairOf, from = core("Widgets", "BarColor"), core("Widgets", "BarPair"), core("Widgets", "BarFrom")
    if not (fn(c, "Setting") and fn(G, "Has") and fn(G, "Colors") and flat and pairOf and from
        and type(rgb) == "table") then
        return false
    end
    if c.Setting("gradient") == false then
        flat(b, rgb[1], rgb[2], rgb[3])
    elseif key ~= nil and G.Has(key) then
        local lo, hi = G.Colors(key)
        pairOf(b, lo, hi, fn(G, "Orientation") and G.Orientation() or nil)
    else
        from(b, rgb[1], rgb[2], rgb[3])
    end
    return true
end

-- The Pet page's XP fill as its own Refresh paints it (Pet.lua 282): the accent's pair
-- (Widgets.BarAccent), whatever "Gradient bars" says.
function Character.PaintPetXP(b)
    local pair = core("Widgets", "BarAccent")
    if not pair then return false end
    pair(b)
    return true
end

-- == Quest surfaces (internal; docs/tasks/p3-quests.yaml) ==
--
-- Daylight UI's quest journal, objective tracker, quest page and tracker card report no window
-- paint. Their tracker rows ("questrow") and reward icons ("questitem") are public paints; every
-- other piece is reached through the Quests namespace (internal: GetModule("Quests").ns), behind
-- the fit check, under PenUltimate UI's own guard:
--   Journal.frame          the journal (Journal.lua 1599-1678): bg, edge, list (search, stack),
--                          quest (stack, footer); Journal.S.page "list" or "quest" (Journal.lua 56-57)
--   Journal.FillList       fills the list page (Journal.lua 404-460)
--   Journal.FillQuest      fills a quest's page, its footer last (Journal.lua 611-663)
--   Tracker.holder, box, view, content   the tracker's frames (Tracker.lua 1426-1447)
--   Tracker.FitBox(h)      sizes and shows Daylight UI's own box at each height step (Tracker.lua 501-509)
--   Tracker.Look()         the tracker's colors (Tracker.lua 353-358)
--   Rows.Paint(f, b, ...)  paints one block; a header block's rule (Rows.lua 476-498, 585-597)
--   Details.Show(q)        fills and shows the card (Details.lua 120-150); Details.card, Details.HEAD
--   Look.PaintTexture, Look.Color   the header rule's and a ready bar's colors (Look.lua 69-87, 30-34)
--   Data.Objectives(id)    a quest's objectives in the page's order, each with done (Data.lua 39-68)
-- and, in the core, Win.Parts.Light (the row hover's ease, Parts.lua 193-208), Win.Parts.QualityColor
-- (Parts.lua 1136-1145) and Motion.Tween (Motion.lua 596-610).

local function questsSpace() return windowModule("Quests") end
local function coreWin() return type(DUI) == "table" and DUI.Win or nil end

local function questsNs()
    if not Daylight.Fit.Ok("quests") then return nil end
    local q = questsSpace()
    if type(q) ~= "table" then return nil end
    local J, T, R, D, L = q.Journal, q.Tracker, q.Rows, q.Details, q.Look
    if not (fn(J, "FillList") and fn(J, "FillQuest") and fn(T, "FitBox") and fn(T, "Look") and fn(R, "Paint")
        and fn(D, "Show") and fn(L, "PaintTexture") and fn(L, "Color") and fn(q.Data, "Objectives")) then
        return nil
    end
    local W = coreWin()
    if not (type(W) == "table" and fn(W.Parts, "Light") and fn(W.Parts, "QualityColor")) then return nil end
    return q
end

Daylight.Windows.Quests = {}
local Quests = Daylight.Windows.Quests

-- Whether the Quests internals are all there and checked.
function Quests.Available() return questsNs() ~= nil end

-- The journal frame once built, or nil.
function Quests.Journal()
    local q = questsNs()
    local f = q and q.Journal.frame
    if type(f) ~= "table" or type(f.list) ~= "table" or type(f.quest) ~= "table" then return nil end
    return f
end

-- The holder the journal sits in with the mouse (internal Journal.holder, Journal.lua 1582-1590;
-- Journal.Follow sets its scale to the map's), or nil.
function Quests.Holder()
    local q = questsNs()
    local h = q and q.Journal.holder
    if type(h) ~= "table" or not fn(h, "SetScale") then return nil end
    return h
end

-- The journal's page now: "quest" or "list".
function Quests.JournalPage()
    local q = questsNs()
    local S = q and q.Journal.S
    return type(S) == "table" and S.page == "quest" and "quest" or "list"
end

-- The tracker's holder, Daylight UI's box, its view and content, or nil before it is built.
function Quests.Tracker()
    local q = questsNs()
    local T = q and q.Tracker
    if not (T and type(T.holder) == "table" and type(T.box) == "table" and type(T.view) == "table") then
        return nil
    end
    return T
end

-- The tracker's card once built, or nil.
function Quests.Card()
    local q = questsNs()
    local c = q and q.Details.card
    return type(c) == "table" and type(c.texts) == "table" and c or nil
end

-- The card's section headings by their words (Details.HEAD), or an empty table.
function Quests.Heads()
    local q = questsNs()
    local H = q and q.Details.HEAD
    local out = {}
    if type(H) == "table" then
        for _, w in pairs(H) do
            if type(w) == "string" then out[w] = true end
        end
    end
    return out
end

-- Whether tile sits on the journal's quest page. The "questitem" kind is the NPC window's too
-- (Npc/Window.lua 541-557). False while the journal is not built: no page, no tile of it.
function Quests.OnPage(tile)
    local f = Quests.Journal()
    local page = f and f.quest
    if type(page) ~= "table" then return false end
    local p = tile
    for _ = 1, 12 do
        if type(p) ~= "table" or not fn(p, "GetParent") then return false end
        local ok, up = guard(p.GetParent, p)
        if not ok then return false end
        if up == page then return true end
        p = up
    end
    return false
end

-- The done flags of the journal's open quest's objectives, in the page's order (FillQuest paints
-- one objective piece per Data.Objectives entry, then the money it still asks for), or nil.
function Quests.Done()
    local q = questsNs()
    local S = q and q.Journal.S
    local id = type(S) == "table" and S.quest or nil
    if not plain(id) then return nil end
    local ok, list = guard(q.Data.Objectives, id)
    if not (ok and type(list) == "table") then return nil end
    local out = {}
    for i, o in ipairs(list) do out[i] = type(o) == "table" and o.done == true end
    return out
end

-- A reward tile's quality color as Daylight UI drew its ring: the tile's spec.quality through
-- Parts.QualityColor (Parts.lua 1126-1145, 1228-1231). r, g, b, or nil while Daylight UI does
-- not know the quality.
function Quests.Quality(tile)
    local W = coreWin()
    local spec = type(tile) == "table" and rawget(tile, "spec")
    local q = type(spec) == "table" and spec.quality
    if not (Daylight.Windows.Checked() and type(W) == "table" and fn(W.Parts, "QualityColor") and plain(q)) then
        return nil
    end
    local ok, r, g, b = guard(W.Parts.QualityColor, q)
    if ok and plain(r) and plain(g) and plain(b) then return r, g, b end
    return nil
end

-- How far Daylight UI's box reaches round the tracker's list (Tracker.BOX_PAD: sides, top,
-- bottom), the top only while Daylight UI keeps that room clear: its own box on (Tracker.lua
-- 164-167, where the info panel hangs the list that much lower), or boxed. Nil when the pad is not there.
function Quests.BoxReach(boxed)
    local q = questsNs()
    local pad = q and q.Tracker.BOX_PAD
    if type(pad) ~= "table" or not (plain(pad[1]) and plain(pad[2]) and plain(pad[3])) then return nil end
    local top = (boxed or Daylight.Setting("Quests", "box") == true) and pad[2] or 0
    return pad[1], top, pad[3]
end

-- Whether Daylight UI's row hover ease can be followed: Motion.Tween, Motion.On and Motion.FAST
-- there (Motion.lua 14-17, 596-610).
function Quests.CanEase()
    local M = type(DUI) == "table" and DUI.Motion
    return Daylight.Windows.Checked() and fn(M, "Tween") and fn(M, "On") and plain(M.FAST) or false
end

-- Eases key from from to to as Daylight UI's row hover does (Motion.Tween at Motion.FAST, which
-- replaces the key's earlier ease; at once with motion off or instant), calling step(v) and
-- done(). False when Motion is not there or the ease raised.
function Quests.Ease(key, from, to, instant, step, done)
    local M = type(DUI) == "table" and DUI.Motion
    if not (Daylight.Windows.Checked() and fn(M, "Tween") and fn(M, "On") and plain(M.FAST)) then return false end
    local ok, motion = guard(M.On)
    local dur = (instant or not (ok and motion == true)) and 0 or M.FAST
    return (guard(M.Tween, key, from, to, dur, step, done)) == true
end

-- Whether Daylight UI's own ease runs on key now (internal Motion.Running, Motion.lua 642).
function Quests.Tweening(key)
    local M = type(DUI) == "table" and DUI.Motion
    if not (Daylight.Windows.Checked() and fn(M, "Running")) then return false end
    local ok, r = guard(M.Running, key)
    return ok and r == true
end

-- A Style.Shell's frame on frame (internal Style.GetShell, Style.lua 1376), or nil.
function Quests.Shell(frame)
    if not Daylight.Windows.Checked() then return nil end
    local S = type(DUI) == "table" and DUI.Style
    if not fn(S, "GetShell") then return nil end
    local ok, s = guard(S.GetShell, frame)

    -- The caller hides what this gives, so it is never the frame itself.

    return ok and type(s) == "table" and s ~= frame and type(s.opts) == "table" and s or nil
end

-- The list row hover's full alpha (internal Win.Parts.HI, Parts.lua 50: Parts.Light eases to it),
-- or nil.
function Quests.HoverTop()
    if not Daylight.Windows.Checked() then return nil end
    local P = type(DUI) == "table" and type(DUI.Win) == "table" and DUI.Win.Parts
    local hi = type(P) == "table" and P.HI
    local a = type(hi) == "table" and hi[4]
    return type(a) == "number" and a > 0 and a or nil
end

local QHOOKS = {
    qlist = { "Journal", "FillList" }, qpage = { "Journal", "FillQuest" }, qrow = { "Rows", "Paint" },
    qhover = { "Rows", "Hover" }, qdim = { "Rows", "Dim" },
    qbox = { "Tracker", "FitBox" }, qcard = { "Details", "Show" }, qlight = { "Parts", "Light", core = true },
}

-- Whether the core's row hover ease can be hooked: Win.Parts.Light there, under the fit check.
-- It serves the NPC window's rows as well as the quest surfaces', so it needs no Quests module.
function Quests.CanLight()
    local W = coreWin()
    return Daylight.Windows.Checked() and type(W) == "table" and fn(W.Parts, "Light") ~= nil
end

-- Hooks after the Quests internals through public me.Hook. cbs names what to hear: qlist(),
-- qpage(), qrow(f, block), qbox(h), qcard(q), and qlight(t, on, instant) after the core's row
-- hover ease. Returns cbs key -> handle for each hook Daylight UI took, or nil when nothing can be
-- hooked. qlight needs only the core (Quests.CanLight); the others the Quests internals.
function Quests.Hook(cbs)
    local q = questsNs()
    local me = ns.me
    if not ((q or Quests.CanLight()) and fn(me, "Hook")) then return nil end
    local out = {}
    for key, at in pairs(QHOOKS) do
        local cb = cbs[key]
        local space = at.core and coreWin or questsSpace
        local c = (at.core or q) and space() or nil
        local t = type(c) == "table" and c[at[1]] or nil
        if cb and fn(t, at[2]) then
            local ok, h = guard(me.Hook, t, at[2], cb)
            if ok and type(h) == "table" and h.dead ~= true then
                out[key] = h
                hookAt[h] = { at = at, tbl = t, fn = rawget(t, at[2]), space = space }
            end
        end
    end
    return out
end

-- Paints a quest kind ("questrow", "questitem") after each of Daylight UI's paints, claiming
-- nothing (public me.Paint). A handle for Off, or nil.
function Quests.Paint(kind, paint)
    local me = ns.me
    if not fn(me, "Paint") then return nil end
    local ok, h = guard(me.Paint, kind, paint, { owns = {} })
    if ok and h then return h end
    return nil
end

-- The tracker's header rule as Rows.Paint draws it (Look.PaintTexture "headerLine", 0.9).
function Quests.PaintHeaderRule(rule)
    local q = questsNs()
    if not q then return false end
    q.Look.PaintTexture(rule, q.Tracker.Look(), "headerLine", 0.9)
    return true
end

-- Daylight UI paints every row of its tracker again on the next frame (Tracker.Queue).
function Quests.Redraw()
    local q = questsNs()
    if q then guard(q.Tracker.Queue, false) end
end

do
local own = {}                                      -- name -> Daylight UI's own number

-- One of the units the tracker's rows are laid out with (internal Layout.lua 13-30: ZONE_TOP and ZONE_GAP, the room over and under a zone's
-- name; OBJ_X, where objectives start; "QUEST_GAP.normal", a field of a table, the room under a quest). nil: Daylight UI's own, given back
-- without the version check too. A change lays the list out again. glide: its rows go to their new places as they do when a quest comes.
function Quests.Room(name, units, glide)
    local q = questsNs() or not units and own[name] and questsSpace()
    local L, key = q and q.Layout, name
    local list, field = name:match("^(.+)%.(.+)$")
    if list and type(L) == "table" then L, key = L[list], field end
    if type(L) ~= "table" or type(L[key]) ~= "number" then return end
    own[name] = own[name] or L[key]
    units = units or own[name]
    if L[key] == units then return end
    L[key] = units
    guard(q.Tracker.Queue, glide == true)
end

local function number(name, or_)
    local q = questsNs()
    local v = q and type(q.Layout) == "table" and q.Layout[name]
    return type(v) == "number" and v or or_
end

-- Where a heading's words start under its row's top, and a quest's title at its left, in units (internal Layout.HEADER_TOP, TITLE_X).
function Quests.HeaderTop() return number("HEADER_TOP", 2) end
function Quests.TitleX() return number("TITLE_X", 18) end

-- How far down heading block blk its own line lies, in units (internal Rows.lua paintHeader).
function Quests.HeaderFoot(blk)
    return number("HEADER_TOP", 2) + (type(blk.textH) == "number" and blk.textH or 0) + number("HEADER_PAD", 3)
end
end

-- How visible the list inside its box is, 0 to 1 (internal Tracker.content, whose opacity Daylight UI leaves alone).
function Quests.Veil(a)
    local q = questsSpace()
    local c = type(q) == "table" and type(q.Tracker) == "table" and q.Tracker.content
    if fn(c, "SetAlpha") then guard(c.SetAlpha, c, a) end
end

-- The room quest q's item button takes at the left of the list, in the list's units, or 0 (internal Items.SIZE, Items.GAP).
function Quests.ItemRoom(q)
    if q.item == nil or Daylight.Setting("Quests", "itemSide") == "right" then return 0 end
    local n = questsNs()
    local I = n and n.Items
    local size, gap = type(I) == "table" and I.SIZE, type(I) == "table" and I.GAP
    return (type(size) == "number" and size or 24) + (type(gap) == "number" and gap or 10)
end

do
local function questClass(id)
    local kind = type(C_QuestInfoSystem) == "table" and call(C_QuestInfoSystem.GetQuestClassification, id) or nil
    return plain(kind) and kind or nil
end

-- The section of the list quest q ({ id, task }) belongs to: "world", "bonus", "campaign" or "quests".
function Quests.Kind(q)
    if q.task then return q.task == "world" and "world" or "bonus" end
    local K, kind = type(Enum) == "table" and Enum.QuestClassification, questClass(q.id)
    return kind ~= nil and type(K) == "table" and kind == K.Campaign and "campaign" or "quests"
end

-- == A quest's symbol, the game's own ==

-- "atlas:<name>" or "file:<path>" (Render.GameArt): the picture the game's log and map have for quest q of the tracker ({ id, state, task }).
-- nil when the client has none. A quest not ready yet has the mark it was offered with.
function Quests.Symbol(q)
    local U, K = rawget(_G, "QuestUtil"), type(Enum) == "table" and Enum.QuestClassification
    local ready = q.state == "ready"
    local art, atlas
    if q.task and not ready then
        art, atlas = q.task == "world" and "worldquest-icon" or "QuestBonusObjective", true
    elseif type(U) == "table" then
        local kind = type(K) == "table" and questClass(q.id) or nil
        local function is(name) return kind ~= nil and kind == K[name] end
        local often = is("Recurring") and type(Enum.QuestFrequency) == "table" and Enum.QuestFrequency.Daily or nil
        local legendary, campaign, calling, important, meta = is("Legendary"), is("Campaign"), is("Calling"), is("Important"), is("Meta")
        if ready then
            art, atlas = call(U.GetQuestIconActive, true, legendary, often, false, campaign, calling, important, meta)
        else
            art, atlas = call(U.GetQuestIconOffer, legendary, often, false, campaign, calling, important, meta)
        end
    end
    if type(art) ~= "string" then return nil end
    if atlas and not (type(C_Texture) == "table" and call(C_Texture.GetAtlasInfo, art)) then return nil end
    return (atlas and "atlas:" or "file:") .. art
end
end

-- A journal objective's bar fill as the page draws it (Journal.lua 517): the ready color's
-- pair once the objective is done or its bar full (Widgets.BarFrom), else the accent's
-- (Widgets.BarAccent, 0.9). done: the objective's own flag (Quests.Done). False when the bar's
-- value cannot be read.
function Quests.PaintObjBar(bar, done)
    local q = questsNs()
    local from, accent = core("Widgets", "BarFrom"), core("Widgets", "BarAccent")
    if not (q and from and accent and fn(bar, "GetValue")) then return false end
    local v = bar:GetValue()
    if done ~= true and not plain(v) then return false end
    if done == true or v >= 1 then
        from(bar, q.Look.Color(q.Tracker.Look(), "ready"))
    else
        accent(bar, 0.9)
    end
    return true
end

-- A tracker progress bar's fill and its empty part (internal Style.Bar, Style.BarBack: Style.lua 4034-4047,
-- 4071), or nil.
function Quests.BarFill(bar)
    if not (questsNs() and fn(bar, "GetStatusBarTexture") and fn(bar, "SetStatusBarColor")) then return nil end
    local ok, t = guard(bar.GetStatusBarTexture, bar)
    return ok and type(t) == "table" and t or nil
end

function Quests.BarBack(bar)
    local back = core("Style", "BarBack")
    if not back then return nil end
    local ok, t = guard(back, bar)
    return ok and type(t) == "table" and t or nil
end

-- Takes the accent's sweep and its extra colors off bar, so its fill is the bar texture alone (internal
-- Style.SetBarGradient, Style.ClearBarStops: Style.lua 4106-4124, 4293-4298). PaintTrackerBar puts them back.
function Quests.PlainBar(bar)
    local gradient, stops = core("Style", "SetBarGradient"), core("Style", "ClearBarStops")
    if gradient then gradient(bar, false) end
    if stops then stops(bar) end
end

-- A tracker progress bar as Rows.Paint colors it (Rows.lua 389, Look.PaintBar). A bar that has the sweep already
-- is not colored again (Style.lua 4110), so it is made plain first.
function Quests.PaintTrackerBar(bar)
    local q = questsNs()
    if not (q and fn(q.Look, "PaintBar")) then return false end
    Quests.PlainBar(bar)
    q.Look.PaintBar(bar, q.Tracker.Look())
    return true
end

-- The two ends of the color the player picked for the tracker's progress bars (internal Look.BarColor; the first and last of a gradient's
-- colors), or nil while they follow the accent.
function Quests.BarPair()
    local mode, q = Daylight.Setting("Quests", "colors.barMode"), questsNs()
    if mode == nil or mode == "accent" or not (q and fn(q.Look, "BarColor")) then return nil end
    if mode == "customGradient" and DUI.Gradients then
        local list = call(fn(DUI.Gradients, "Stops"), (q.Tracker.Look().c or {}).barGradient)
        if type(list) == "table" and list[1] then return { list[1], list[#list] } end
    end
    local r, g, b = call(q.Look.BarColor, q.Tracker.Look())
    return r and { { r, g, b }, { r, g, b } } or nil
end

-- The bar texture and background a tracker progress bar has now (internal Style.BarFile, Style.BackFile and the
-- Quests module's bar slot, MEDIA.bars.progress: Style.lua 3812-3821, 3999-4003; Rows.lua 179). Files only.
function Quests.BarArt()
    local file, back = core("Style", "BarFile"), core("Style", "BackFile")
    if not (file and back) then return nil end
    local q = questsNs()
    local bars = q and type(q.MEDIA) == "table" and q.MEDIA.bars
    local slot = type(bars) == "table" and bars.progress or nil
    return { fill = call(file, "fill", slot), back = call(back, slot and slot .. ".back" or nil) }
end

-- == The tracker's words for its settings sample (internal; nothing here is noted by Daylight UI) ==

-- Writes text on fs in the color the tracker gives name ("header", "zone", "objective", "count", "done"): Look.PaintText. False without it.
function Quests.Word(fs, name, text)
    local q = questsNs()
    if not (q and fn(q.Look, "PaintText")) then return false end
    return (guard(q.Look.PaintText, fs, q.Tracker.Look(), name, text)) == true
end

-- A quest title as the tracker writes it (Layout.lua titleLine): in capitals and with its level, as the player set each.
function Quests.TitleText(title, level)
    if Daylight.Setting("Quests", "capsTitles") == true then
        title = call(core("Style", "Upper"), title) or title:upper()
    end
    if Daylight.Setting("Quests", "questLevels") == true then title = "[" .. level .. "] " .. title end
    return title
end

-- The color of the title of a quest of that level (Look.LevelColor over Npc.Data.QuestColor), or nil.
function Quests.TitleColor(level)
    local q = questsNs()
    local data = q and type(DUI.Npc) == "table" and DUI.Npc.Data
    if not (fn(data, "QuestColor") and fn(q.Look, "LevelColor")) then return nil end
    local r, g, b = call(q.Look.LevelColor, q.Tracker.Look(), { diff = call(data.QuestColor, nil, level) })
    return r and { r, g, b } or nil
end

-- The word and color of a quest's tag of that kind (Look.TagWord, Look.Color), or nil while tags are off.
function Quests.Tag(kind)
    if Daylight.Setting("Quests", "questTags") == false then return nil end
    local q = questsNs()
    if not (q and fn(q.Look, "TagWord")) then return kind:upper() end
    local r, g, b = call(q.Look.Color, q.Tracker.Look(), kind)
    return call(q.Look.TagWord, kind), r and { r, g, b } or nil
end

-- The text sizes of the tracker's card (Details.SIZES: title, head, text) and the accent its headings take (Style.Pop), or nil.
function Quests.CardText()
    local q = questsNs()
    local s = q and q.Details.SIZES
    if type(s) ~= "table" or not (plain(s.title) and plain(s.head) and plain(s.text)) then return nil end
    local r, g, b = call(core("Style", "Pop"))
    return s, r and { r, g, b } or nil
end

-- The picture and color of a mark in the tracker: "progress" (a quest's ring) or "chevron" (Look.ICONS, RING, CHEVRON, CHEVRON_COLOR).
function Quests.Mark(name)
    local q = questsNs()
    local L = q and q.Look
    if not L then return nil end
    if name == "chevron" then return L.CHEVRON, L.CHEVRON_COLOR end
    return type(L.ICONS) == "table" and L.ICONS[name] or nil, L.RING
end

-- What the tracker (its own scale) and its card (General's) are drawn at (Tracker.MOVER, Details.lua's Movers.FollowScale).
function Quests.Scales()
    local q = questsNs()
    local key = q and q.Tracker.MOVER
    return Daylight.Mover.Scale(type(key) == "string" and key or nil), Daylight.Mover.Scale()
end

-- A texture painted in the accent at alpha a as Daylight UI paints a picked tile's wash
-- (internal Style.PaintAccent, Style.lua 1129-1139; Parts.PaintPick, Parts.lua 1208-1213, paints
-- it at 0.16). False when it is not there.
function Daylight.Windows.PaintAccent(tex, a)
    local paint = core("Style", "PaintAccent")
    if not paint then return false end
    paint(tex, a)
    return true
end

-- The line of picked tab b as Daylight UI paints it (internal Widgets.TabLook's Paint): in the tab's own color when it
-- stands for a thing that has one (b.ink: a specialization, on retail), else in the accent.
function Daylight.Windows.PaintTabLine(tex, b)
    local ink = rawget(b, "ink")
    if type(ink) ~= "table" then return Daylight.Windows.PaintAccent(tex, 1) end
    local paint = core("Palette", "Paint")
    if not paint then return false end
    paint(tex, "SetVertexColor", ink, 1)
    return true
end

-- The gap between two header tabs, in units (internal Win.TAB_GAP).
function Daylight.Windows.TabGap()
    local W = coreWin()
    return type(W) == "table" and type(W.TAB_GAP) == "number" and W.TAB_GAP or 14
end

-- A picked line's edge as Daylight UI paints it (Parts.PickLine, Parts.lua 1066): the accent up it.
function Daylight.Windows.PaintPickEdge(tex)
    local paint = core("Style", "PaintAccent")
    if not paint then return false end
    paint(tex, 1, "VERTICAL")
    return true
end

do
-- Holds window text fs (internal Style.HoldFont) and gives it font file (nil: its own) at its own size with no outline or shadow
-- (Style.SetFace), for dark letters on a light ground; on false lets it go, and Daylight UI writes its own font back, or this does on a text Daylight UI
-- does not write again (a sample's). False when not done.
local plainWas = setmetatable({}, { __mode = "k" })     -- text -> its outline, its shadow's opacity, its font and the one given

-- px reference px in a window's own units, at Daylight UI's text size.
local function refSize(px)
    local ok, scale = guard(fn(API, "GetSetting"), "general", "fontScale")
    return px / ns.Player.REF * (ok and type(scale) == "number" and scale > 0 and scale or 1)
end
Daylight.Windows.FontSize = refSize

-- Holds a window text as told above; px: its size in reference px (nil: its own, times larger).
function Daylight.Windows.PlainFace(fs, on, given, px, times)
    local hold, face = core("Style", "HoldFont"), core("Style", "SetFace")
    if not (hold and face) then return false end

    -- A text held already goes back to Daylight UI first, which writes the size it has now.

    if on and plainWas[fs] then guard(hold, fs, false) end
    local ok, file, size, flags = guard(fs.GetFont, fs)
    local plain = ok and not (secret(file) or secret(size) or secret(flags)) and type(file) == "string" and type(size) == "number"
    if not on then
        local was = plainWas[fs]
        plainWas[fs] = nil
        if not guard(hold, fs, false) then return false end
        local at, _, now = fs:GetFont()
        if was and plain and not (secret(now) or secret(at)) and now == "" and (was[1] ~= "" or was[4] and at == was[4]) then
            guard(face, fs, was[4] and at == was[4] and was[3] or file, was[5] or size, was[1], was[2])
        end
        return true
    end
    if not plain then return false end
    if not plainWas[fs] then
        local _, _, _, a = fs:GetShadowColor()
        plainWas[fs] = { type(flags) == "string" and flags or "", not secret(a) and type(a) == "number" and a or 0, file, given, times and size }
    end
    if not guard(hold, fs, true) then return false end
    return (guard(face, fs, given or file, px and refSize(px) or size * (times or 1), "", 0)) == true
end

-- Whether PlainFace holds text fs.
function Daylight.Windows.HasPlainFace(fs) return plainWas[fs] ~= nil end

local NO_SHADOW = 0

local function dress(fs, face, file, px)
    if not px then
        local _, size = fs:GetFont()
        if secret(size) or type(size) ~= "number" then return false end
        px = size
    end
    face(fs, file, px, "", 0)
    fs:SetShadowColor(0, 0, 0, NO_SHADOW)
    return true
end

-- Gives window text fs font file with no outline or shadow, px reference px high (nil: as it is), where Daylight UI has just written its
-- own. Daylight UI writes its own again at its next change of the text (Daylight.Windows.OwnFace now). False when not done.
function Daylight.Windows.TextFace(fs, file, px)
    local face = core("Style", "SetFace")
    if not face or plainWas[fs] then return false end
    local ok, done = guard(dress, fs, face, file, px and refSize(px))
    return ok and done
end

-- Daylight UI's own font on text fs again (internal Style.ApplyFont).
function Daylight.Windows.OwnFace(fs)
    local own = core("Style", "ApplyFont")
    return own ~= nil and guard(own, fs) or false
end

-- Calls cb(fs) each time Daylight UI has written text fs's font (internal Style.ApplyFont, which every text of its own goes through).
-- Hooked for the session.
function Daylight.Windows.OnFace(cb)
    local S = type(DUI) == "table" and DUI.Style
    if not fn(S, "ApplyFont") then return false end
    hooksecurefunc(S, "ApplyFont", cb)
    return true
end
end

-- Notes where tab b's picked line rests now (internal Parts.PickMemory(parent) and Parts.PickWash,
-- Parts.lua 960-1042): the same pick made again moves nothing and only keeps the row's place, so the
-- next pick's line travels from it. Only while Daylight UI's memory still names this line.
function Daylight.Windows.NotePick(b, line, rest)
    if not Daylight.Windows.Checked() then return false end
    local W = coreWin()
    local P = type(W) == "table" and W.Parts or nil
    if not (fn(P, "PickMemory") and fn(P, "PickWash") and type(line) == "table") then return false end
    local ok, mem = guard(P.PickMemory, b:GetParent())
    if not ok or type(mem) ~= "table" or mem.tex ~= line or mem.key ~= b then return false end
    local okS, shown = guard(line.IsShown, line)
    if not okS or shown ~= true then return false end
    return (guard(P.PickWash, b, line, true, b, nil, rest)) == true
end

-- == The NPC window's pages (internal; docs/tasks/p3-parts-npc.yaml, p3-parts-shop.yaml) ==
--
-- The window and its immersive scene report the public "window" paint for their shells; their talk
-- pages' parts are reached through the NPC namespace (internal: GetModule("NPC").ns), behind the
-- fit check, under PenUltimate UI's own guard:
--   Window.PaintFooter()   lays the open talk page's footer; Window.Fill ends with it on every
--                          fill (Npc/Window.lua 383-480, 519-523), and Window.Pick and the
--                          confirm step call it after the tiles' picks (200-210, 255-263)
--   Window.frame, scene    the talk window and the scene (1314-1339); each one's pages.talk with
--                          stack (Parts.Stack: pieces) and foot (Parts.Footer: frame.line, buttons)
--   Window.open            the one of them that is open, set before its page is filled and before
--                          Win.Open (Window.Show, 662-704), nil once closed (Window.Close, 740). A
--                          closed one's page stays shown under its hidden host.
-- Win.ShowPage calls the page's own Fill copy (Npc.TALK.Fill, saved at load, Npc/Window.lua 565,
-- Windows/Frame.lua 946), which a hook on Window.Fill never hears, so the footer's paint is the hook.
-- The vendor and trainer pages (Window.frame's pages.shop and pages.train, each with a stack and foot
-- of the same kind) end the same way:
--   Shop.PaintFooter()     ends Shop.Fill (Npc/Shop.lua 883-906: each opening, tab click and
--                          refill) and runs alone for the junk question (940-958)
--   Train.PaintFooter()    ends Train.Fill and Train.Pick (Npc/Train.lua 221-241, 399-465)

local function npcSpace() return windowModule("NPC") end

local function npcNs()
    if not Daylight.Fit.Ok("npc") then return nil end
    local n = npcSpace()
    local W = type(n) == "table" and n.Window or nil
    if not (type(W) == "table" and type(W.frame) == "table") then return nil end
    return n
end

Daylight.Windows.Npc = {}
local Npc = Daylight.Windows.Npc

local NHOOKS = { npage = { "Window", "PaintFooter" }, nshop = { "Shop", "PaintFooter" },
    ntrain = { "Train", "PaintFooter" } }

-- Whether the NPC window's host is there and checked, and with key (npage) that hook's footer paint.
function Npc.Available(key)
    local n = npcNs()
    local at = key and NHOOKS[key]
    return n ~= nil and (not at or fn(n[at[1]], at[2]) ~= nil)
end

-- Built page id of host f with its stack and footer, or nil.
local function pageOf(f, id)
    local pages = type(f) == "table" and f.pages
    local p = type(pages) == "table" and pages[id] or nil
    if type(p) ~= "table" or type(p.stack) ~= "table" or type(p.foot) ~= "table" then return nil end
    return p
end

-- The open host's page id ("talk", "shop", "train"; Window.open: the window or the scene), or nil
-- while neither is open.
function Npc.Page(id)
    local n = npcNs()
    return n and pageOf(n.Window.open, id) or nil
end

-- Hooks after the NPC internals through public me.Hook. cbs names what to hear: npage(), nshop()
-- and ntrain() after each footer paint of the talk, vendor and trainer page. Returns cbs key -> handle for each hook Daylight UI
-- took, or nil when the internals are not all there.
function Npc.Hook(cbs)
    local n = npcNs()
    local me = ns.me
    if not (n and fn(me, "Hook")) then return nil end
    local out = {}
    for key, at in pairs(NHOOKS) do
        local cb = cbs[key]
        local t = n[at[1]]
        if cb and fn(t, at[2]) then
            local ok, h = guard(me.Hook, t, at[2], cb)
            if ok and type(h) == "table" and h.dead ~= true then
                out[key] = h
                hookAt[h] = { at = at, tbl = t, fn = rawget(t, at[2]), space = npcSpace }
            end
        end
    end
    return out
end

-- == The Professions window and the Spellbook (internal; docs/tasks/p3-parts-lists.yaml) ==
--
-- Both report the public "window" paint for their shells. Their pages' parts are reached through
-- each module's namespace (internal: GetModule("Professions").ns and GetModule("Book").ns), behind
-- the fit check, under PenUltimate UI's own guard. Each function below is looked up in its table at
-- every call, so a hook on it hears each one:
--   List.Render(pane)      draws the recipe list, on every fill, search, chip and fold (Craft/List.lua
--                          412-465); List.pane has search, rarity, skill, mats, profit, slot, stack
--   List.PaintPick(id)     moves the pick (486-490); List.Patch(pane) rewrites the rows in place (370-409)
--   Recipe.Fill(pane, r)   fills the recipe side (Craft/Recipe.lua 650-701); Recipe.pane.stack
--   Make.Paint(r)          lays the footer (Craft/Make.lua 481-505); Make.ShowProgress(on) swaps it for
--                          the progress row (301-333); Make.foot, box (less, num, more), row (bar, stop)
--   Spells.Fill()          fills the abilities row (Craft/Spells.lua 229-276); Spells.row (line, icons)
--   Window.FitBar(f)       runs after the header painted the skill bar (Craft/Window.lua 89-160);
--                          Window.DockPanes() lays the docked panes (883-898); Window.frame, panes
--   View.Render, Apply     the linked profession's window (Craft/View.lua 38-69, 184-194); View.page
--   Book Window.Show(page) opens a page (Book/Window.lua 122-129); Window.frame.tabs
--   Book Spells.Render(page)    draws the spell list (Book/Spells.lua 844-900); Spells.page
--   Book Training.Render(page)  draws the training list (Book/Training.lua 327-391); Training.page
--   Book Talents.Search(text)   ends every fill, opening and resize of the trees (Book/Talents.lua
--                          1113-1129); Talents.Buttons(page) sets the footer (847-874); Talents.page
--   Guild Window.ShowTab(id)    opens a page, tab and all (Guild/Window.lua 129-145); Window.frame.tabs,
--                          motd, alert
--   Guild Clubs.Fill()     fills the left column (Guild/Clubs.lua 257-276); Clubs.frame
--   Guild Roster.Footer()  lays the roster's tools and footer, at each draw and at a fight's start and
--                          end (Guild/Roster.lua 765-812); Roster.Render(keep) draws the page (818-836)
--   Guild Card.Fill(r)     fills the member card (Guild/Card.lua 320-356); Card.frame
--   Guild Chat.Pick(sid)   ends every opening of the page, Chat.Render() every refresh (Guild/Chat.lua
--                          390-410, 605-616); Chat.page
--   Guild News.Render, Info.Render    draw their pages (Guild/News.lua 300-311; Guild/Info.lua 168-229)
--   Social Window.ShowTab(id)   opens a page (Social/Window.lua 198-206); Window.frame.tabs
--   Social Friends.Render, Allies.Render, Requests.Render, Raid.Render    draw their pages
--                          (Social/Friends.lua 448-512; Allies.lua 187-223; Requests.lua 111-134;
--                          Raid.lua 451-504)
--   Social Friends.PaintDetail, Allies.PaintDetail    fill the card beside the list, last in every pick
--                          (Friends.lua 348-353; Allies.lua 144-149)
--   Social Friends.RenderFriendsOf()    fills the card's back (Friends.lua 617-645);
--                          Friends.HideFriendsOf() turns it to its front (669-673)

Daylight.Windows.Lists = {}
local Lists = Daylight.Windows.Lists

local function craftSpace() return windowModule("Professions") end
local function bookSpace() return windowModule("Book") end
local function guildSpace() return windowModule("Guild") end
local function socialSpace() return windowModule("Social") end

-- Hook name -> the window it serves, its namespace and the function it hears. The guild's Chat page is
-- written by index, because test_ownership_discovery reads a "Chat", "key" pair as a Chat setting.
local LHOOKS = {
    clist = { "List", "Render", craftSpace }, cpick = { "List", "PaintPick", craftSpace },
    cpatch = { "List", "Patch", craftSpace }, crecipe = { "Recipe", "Fill", craftSpace },
    cfoot = { "Make", "Paint", craftSpace }, cmake = { "Make", "ShowProgress", craftSpace },
    cspells = { "Spells", "Fill", craftSpace }, chead = { "Window", "FitBar", craftSpace },
    cdock = { "Window", "DockPanes", craftSpace }, cview = { "View", "Render", craftSpace },
    cviewfit = { "View", "Apply", craftSpace },
    bhead = { "Window", "Show", bookSpace }, bspells = { "Spells", "Render", bookSpace },
    btrain = { "Training", "Render", bookSpace }, btalent = { "Talents", "Search", bookSpace },
    bfoot = { "Talents", "Buttons", bookSpace },
    ghead = { "Window", "ShowTab", guildSpace }, gclubs = { "Clubs", "Fill", guildSpace },
    gtools = { "Roster", "Footer", guildSpace }, groster = { "Roster", "Render", guildSpace },
    gcard = { "Card", "Fill", guildSpace }, gchat = { [1] = "Chat", [2] = "Pick", [3] = guildSpace },
    gchatmore = { [1] = "Chat", [2] = "Render", [3] = guildSpace }, gnews = { "News", "Render", guildSpace },
    ginfo = { "Info", "Render", guildSpace },
    shead = { "Window", "ShowTab", socialSpace }, sfriends = { "Friends", "Render", socialSpace },
    sfcard = { "Friends", "PaintDetail", socialSpace }, sfback = { "Friends", "RenderFriendsOf", socialSpace },
    sfturn = { "Friends", "HideFriendsOf", socialSpace },
    sallies = { "Allies", "Render", socialSpace }, sacard = { "Allies", "PaintDetail", socialSpace },
    srequests = { "Requests", "Render", socialSpace }, sraid = { "Raid", "Render", socialSpace },
}

-- The Bags, Bank and bank-and-alts windows (docs/tasks/p3-parts-bags.yaml), GetModule("Bags").ns. One
-- set of functions serves all three, so each window has a hook of its own on them:
--   Window.Relayout(f)     lays a window out, in all three views (DaylightUI_Bags/Window.lua 1364-1435)
--   Window.FillDirty(f)    runs at each opening, and fills what changed (1459-1476)
--   Window.UpdateFreeBar(f, free, total, role)  colors the capacity bar (1280-1288)
--   Layout.PaintRule(rule, r, g, b)  colors a category's line, no color for a folded one (Layout.lua 242-249)
--   Items.Ring(p, color)   colors a slot's ring: its item, hover, a lit bag, new loot (Items.lua 490-504)
--   Slots.Paint(b, tex, quality)  fills a bag of the strip over the window (Slots.lua 40-50)
-- Each slot's fill is the public "bagslot" paint (Slot below names what stands for it here).

local function bagSpace() return windowModule("Bags") end

for _, id in ipairs({ "bags", "bank", "viewer" }) do
    LHOOKS[id .. "Layout"] = { "Window", "Relayout", bagSpace }
    LHOOKS[id .. "Open"] = { "Window", "FillDirty", bagSpace }
    LHOOKS[id .. "Bar"] = { "Window", "UpdateFreeBar", bagSpace }
    LHOOKS[id .. "Rule"] = { "Layout", "PaintRule", bagSpace }
    LHOOKS[id .. "Slot"] = { "Items", "Parts", bagSpace }
    LHOOKS[id .. "Ring"] = { "Items", "Ring", bagSpace }
    LHOOKS[id .. "Strip"] = { "Slots", "Paint", bagSpace }
end

-- Retail's group finder (internal Lfg/Retail/Window.lua, Find.lua), as a namespace with its window in it:
--   Window.ShowPage(id)    turns to a page (Window.lua)
--   Window.Header()        runs after every page Daylight UI fills again (Window.lua)
--   Find.Card(page)        ends each fill of a list of groups (Find.lua)

local finder
local function finderSpace()
    local R = type(DUI.Lfg) == "table" and DUI.Lfg.Retail
    if type(R) ~= "table" then return nil end
    finder = finder or setmetatable({ Window = R }, { __index = R })
    return finder
end

if DUI.IS_RETAIL then
    LHOOKS.fhead = { "Window", "ShowPage", finderSpace }
    LHOOKS.fkeys = { "Window", "Header", finderSpace }
    LHOOKS.ffind = { "Find", "Card", finderSpace }
end

-- A bag window's hooks on its slots.
local function onSlots(name) return name:match("^%a-(%u%a+)$") == "Slot" or name:find("Ring$") ~= nil or name:find("Strip$") ~= nil end

local LPART = { [craftSpace] = "craft", [bookSpace] = "book", [guildSpace] = "guild", [socialSpace] = "social", [bagSpace] = "bags",
    [finderSpace] = "finder" }

-- The part of the look hook name belongs to (Daylight.Fit).
function Lists.Part(name)
    local part = LPART[LHOOKS[name][3]]
    return part == "bags" and onSlots(name) and "slots" or part
end

for name, at in pairs(LHOOKS) do Daylight.Fit.Page(Lists.Part(name), at[1], at[2]) end

local LSPACE = { craft = craftSpace, book = bookSpace, guild = guildSpace, social = socialSpace,
    bags = bagSpace, bank = bagSpace, viewer = bagSpace, other = finderSpace }

Daylight.Windows.Bags = {}
local Bags = Daylight.Windows.Bags

-- Window id's frame in the Bags namespace n, or nil before it is built.
function Bags.Frame(n, id)
    local f
    if id == "viewer" then
        f = type(n.Viewer) == "table" and n.Viewer.window
    else
        f = n[id == "bank" and "bank" or "window"]
    end
    return type(f) == "table" and type(f.set) == "table" and f or nil
end

-- Window id's strip of bags over it, or nil.
function Bags.Strip(n, id)
    local at = id == "bags" and n.Slots or id == "bank" and n.Bank or nil
    local s = type(at) == "table" and at.strip
    return type(s) == "table" and type(s.slots) == "table" and s or nil
end

-- Calls each(b) for every slot button whose list row Daylight UI fills, for the session, whether or not the look is on and fits: a row stays on its
-- button as the button leaves the window's slots, and Daylight UI keeps no list of those (internal Layout.PaintRow(btn), Layout.lua
-- 1032-1067, after Layout.List made or laid the row, 1273-1274, and each fill of its slot).
function Bags.FollowRows(each)
    local ok, mod = guard(DUI.GetModule, DUI, "Bags")
    local n = ok and type(mod) == "table" and mod.ns
    if type(n) == "table" and fn(n.Layout, "PaintRow") then hooksecurefunc(n.Layout, "PaintRow", each) end
end

-- Every slot button window f has now: its slots, then the second buttons of new items.
function Bags.Buttons(f)
    local out = {}
    if fn(f.set, "Slots") then
        for _, s in ipairs(f.set.Slots()) do out[#out + 1] = s.button end
    end
    if fn(f.set, "Twins") then
        for _, b in ipairs(f.set.Twins()) do out[#out + 1] = b end
    end
    return out
end

-- A slot's pieces: color (its ring's), lit (its bag is hovered), hoverT (the hover's ease, 0 to 1).
function Bags.Pieces(n, b)
    local ok, p = guard(n.Items.Parts, b)
    return ok and type(p) == "table" and p or nil
end

-- The ring color of an empty slot, a table compared by identity.
function Bags.Empty(n) return type(n.Items) == "table" and n.Items.EMPTY or nil end

-- A category's own color { r, g, b }, or nil when it takes the accent (Recent).
function Bags.GroupColor(n, key)
    if not fn(n.Categories, "Color") then return nil end
    local ok, r, g, b = guard(n.Categories.Color, key)
    if ok and plain(r) and plain(g) and plain(b) then return { r, g, b } end
    return nil
end

-- The capacity bar's role as the footer reads it (Window.UpdateFooter, Window.lua 1260-1265):
-- "BAD", "WARN" or "pop". Only the bags warn. nil with no slots: Daylight UI leaves the bar uncolored.
function Bags.Role(n, f)
    if not fn(f.set, "Free") then return nil end
    local bag = f.kind == "bag"
    local ok, free, total = guard(f.set.Free, bag)
    if not (ok and plain(free) and plain(total) and total > 0) then return nil end
    if not bag then return "pop" end
    local W = n.Window
    return (free <= (W.FREE_BAD or -1) and "BAD") or (free <= (W.FREE_WARN or -1) and "WARN") or "pop"
end

-- The capacity bar's fill as Window.UpdateFreeBar colors it for role.
function Bags.PaintFree(bar, role)
    local from, accent = core("Widgets", "BarFrom"), core("Widgets", "BarAccent")
    if not (from and accent) then return false end
    local c = (role == "BAD" or role == "WARN") and DUI.Style.INK[role]
    if c then from(bar, c[1], c[2], c[3]) else accent(bar) end
    return true
end

-- A tool icon's color at rest (Style.INK.LABEL; Options/Widgets.lua 1840-1853), or nil.
function Bags.Label()
    local S = Daylight.Windows.Checked() and type(DUI) == "table" and DUI.Style
    local c = type(S) == "table" and type(S.INK) == "table" and S.INK.LABEL
    return type(c) == "table" and c or nil
end

-- The namespace of window id (a key of LSPACE) while its window is built, or nil.
function Lists.Space(id)
    if not Daylight.Fit.Ok(LPART[LSPACE[id]]) then return nil end
    local n = LSPACE[id]()
    if LSPACE[id] == bagSpace then return type(n) == "table" and Bags.Frame(n, id) and n or nil end
    local W = type(n) == "table" and n.Window or nil
    if type(W) ~= "table" or type(W.frame) ~= "table" then return nil end
    return n
end

-- Whether hook name's function is in namespace n (Lists.Space).
function Lists.Has(n, name)
    local at = LHOOKS[name]
    return type(n) == "table" and fn(n[at[1]], at[2]) ~= nil and Daylight.Fit.Ok(Lists.Part(name))
end

-- Hooks after one of the functions above through public me.Hook. A handle, or nil when it is not
-- there or Daylight UI refused it.
function Lists.Hook(n, name, cb)
    local me = ns.me
    if not (Lists.Has(n, name) and fn(me, "Hook")) then return nil end
    local at = LHOOKS[name]
    local t = n[at[1]]
    local ok, h = guard(me.Hook, t, at[2], cb)
    if not (ok and type(h) == "table" and h.dead ~= true) then return nil end
    hookAt[h] = { at = at, tbl = t, fn = rawget(t, at[2]), space = at[3] }
    return h
end

-- == The world map's quest-log hole (internal; docs/tasks/p3-gamewindow.yaml) ==
--
-- While Daylight UI's journal covers the quest log, the map's own background leaves the log's area
-- free, so the journal's opacity alone counts (Journal.lua 1510-1526 calls Style.BackHole on the
-- map's shell; Style.lua 2258-2299 lays the background round it). The shell is the public
-- "gamewindow" paint's shell part; its hole is an internal field.

Daylight.Windows.Map = {}
local Map = Daylight.Windows.Map

local function styleTable() return type(DUI) == "table" and DUI or nil end

-- Whether the hole can be read and heard.
function Map.Available() return Daylight.Windows.Checked() and Daylight.Fit.Ok("map") end

-- The hole on shell (internal s.hole, Style.lua 2264-2266): { region, top, right, bottom } with
-- plain numbers, top px below the region's top where the area starts, right and bottom the window
-- past the region. nil for no hole, or one that cannot be read whole.
function Map.Hole(shell)
    if not (Daylight.Windows.Checked() and type(shell) == "table") or secret(shell) then return nil end
    local ok, h = guard(rawget, shell, "hole")
    if not ok or type(h) ~= "table" or secret(h) then return nil end
    local r = h.region
    if type(r) ~= "table" or secret(r) or not fn(r, "GetLeft") then return nil end
    local top, right, bottom = plain(h.top or 0), plain(h.right), plain(h.bottom)
    if not (top and right and bottom) then return nil end
    return { region = r, top = top, right = right, bottom = bottom }
end

-- Hooks after Style.BackHole(s, hole) through public me.Hook on the core's Style table: cb(s,
-- hole). A handle, or nil when it is not there or Daylight UI refused it.
function Map.Hook(cb)
    local me = ns.me
    if not (Map.Available() and fn(me, "Hook")) then return nil end
    local S = DUI.Style
    local ok, h = guard(me.Hook, S, "BackHole", cb)
    if not (ok and type(h) == "table" and h.dead ~= true) then return nil end
    hookAt[h] = { at = { "Style", "BackHole" }, tbl = S, fn = rawget(S, "BackHole"), space = styleTable }
    return h
end

-- == Druid form bars (internal; docs/tasks/p2-druid.yaml) ==
--
-- Daylight UI's druid form bars (UnitFrames DruidBars.lua) have no public route. Its rows are
-- read through Bars.Rows, its layout is followed by a hook after Bars.Update (which paints every
-- shown row), and each row's shell is hidden with Style.HideShell while PenUltimate UI draws the
-- housing. Every internal is detected first; a missing one reads as unavailable.

Daylight.DruidBars = {}

local function druidBars()
    local n = moduleNs("UnitFrames")
    local B = n and n.DruidBars
    if not (fn(B, "Rows") and fn(B, "Update") and fn(B, "Holder")) then return nil end
    return B
end

local function shellCalls()
    local S = DUI and DUI.Style
    if fn(S, "GetShell") and fn(S, "HideShell") and fn(S, "BarBack") then return S end
    return nil
end

-- Whether the bars and the calls PenUltimate UI dresses them with are there.
function Daylight.DruidBars.Available()
    return druidBars() ~= nil and shellCalls() ~= nil and type(hooksecurefunc) == "function"
end

-- Daylight UI's rows (Bars.Rows) in its stacking order: mana, rage, energy. Each is a Frame with
-- power { key, token }, bar and faint (status bars), on, and on the energy row secret, sbase and
-- sgain (the secret prediction's pieces). An empty list while unavailable.
function Daylight.DruidBars.Rows()
    local B = druidBars()
    local rows = B and call(B.Rows)
    return type(rows) == "table" and rows or {}
end

-- One hook after Bars.Update, set once per module namespace. It runs the dressing's after() first,
-- then each watcher. Whether the hook is in place.
local druidHooked = setmetatable({}, { __mode = "k" })
local druidAfter, druidValues
local druidWatchers = setmetatable({}, { __mode = "k" })

local function hookDruidBars()
    local B = druidBars()
    if not B or type(hooksecurefunc) ~= "function" then return false end
    if not druidHooked[B] then
        druidHooked[B] = true
        hooksecurefunc(B, "Update", function()
            if druidAfter then Daylight.Run(druidAfter) end
            for _, w in pairs(druidWatchers) do Daylight.Run(w) end
        end)
        if fn(B, "Values") then
            hooksecurefunc(B, "Values", function() if druidValues then Daylight.Run(druidValues) end end)
        end
    end
    return true
end

-- Runs after() after every Bars.Update, Daylight UI's own and Relayout's. A later call replaces
-- after(). False while unavailable.
function Daylight.DruidBars.After(after)
    druidAfter = after
    return hookDruidBars()
end

-- Runs cb() after every Bars.Values: each power event, and ten times a second while the energy climbs. A
-- later call replaces cb.
function Daylight.DruidBars.AfterValues(cb)
    druidValues = cb
    return hookDruidBars()
end

-- Runs watch() after every Bars.Update too, under key; a nil watch removes it. Kept while the
-- bars are absent, so it starts with the hook. Whether the hook is in place.
function Daylight.DruidBars.Watch(key, watch)
    if key == nil then return false end
    druidWatchers[key] = type(watch) == "function" and watch or nil
    return hookDruidBars()
end

-- Whether Daylight UI's mana row shows now (Bars.ShowsMana: the row on and the stack shown), the
-- signal Daylight UI's own thin mana strip steps aside for. False while unavailable.
function Daylight.DruidBars.ShowsMana()
    local B = druidBars()
    if not fn(B, "ShowsMana") then return false end
    hookDruidBars()
    return call(B.ShowsMana) == true
end

-- Lays the rows out again as Daylight UI does on a shift (Bars.Update(true)): each shown row is
-- painted in Daylight UI's colors, then the hook runs. Guarded; nothing while unavailable.
function Daylight.DruidBars.Relayout()
    local B = druidBars()
    if B then call(B.Update, true) end
end

-- A row bar's empty part (Style.BarBack), or nil. Daylight UI colors it on each paint and
-- never shows or hides it, so PenUltimate UI's hide holds until it shows it again.
function Daylight.DruidBars.Back(bar)
    local S = DUI and DUI.Style
    local back = fn(S, "BarBack") and call(S.BarBack, bar)
    return type(back) == "table" and back or nil
end

-- Takes a row bar's many-color pieces off (Style.ClearBarStops, Style.lua:4293-4299). With three
-- or more colors Daylight UI lays pieces of its own over the whole fill (4221-4241, 4273-4289);
-- its next paint of the bar (Bars.Update) lays them again. Whether it ran.
function Daylight.DruidBars.Stops(bar)
    local S = DUI and DUI.Style
    if type(bar) ~= "table" or not fn(S, "ClearBarStops") then return false end
    call(S.ClearBarStops, bar)
    return true
end

-- Whether Stops can take a bar's many-color pieces off (Style.ClearBarStops is there).
function Daylight.DruidBars.CanClearStops()
    return fn(DUI and DUI.Style, "ClearBarStops") ~= nil
end

-- Whether a row bar was painted in three or more colors (Style.FillStops on its fill,
-- Style.lua:3651-3653): true or false, or nil while that cannot be read.
function Daylight.DruidBars.HasStops(bar)
    local S = DUI and DUI.Style
    if type(bar) ~= "table" or not fn(S, "FillStops") or type(bar.GetStatusBarTexture) ~= "function" then
        return nil
    end
    local fill = bar:GetStatusBarTexture()
    if not fill then return nil end
    return call(S.FillStops, fill) ~= nil
end

-- The color Daylight UI paints a druid row's time gain in (Style.PowerColor, the call its row
-- paint makes, DruidBars.lua:383-386): r, g, b, or nil.
function Daylight.DruidBars.PowerColor(token)
    local S = DUI and DUI.Style
    if not fn(S, "PowerColor") then return nil end
    local r, g, b = call(S.PowerColor, token)
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return nil end
    return r, g, b
end

-- Runs Daylight UI's value pass again (Bars.Values(true)), which sizes the secret Energy pieces
-- from the bar's width. Guarded; nothing while unavailable.
function Daylight.DruidBars.Values()
    local B = druidBars()
    if fn(B, "Values") then call(B.Values, true) end
end

-- Hides row's Daylight UI shell (border, band, shadow, background, glow) or shows it again
-- (Style.HideShell, made for an addon that draws a frame's edge itself). Whether it ran.
function Daylight.DruidBars.Shell(row, hidden)
    local S = shellCalls()
    local s = S and call(S.GetShell, row)
    if not s then return false end
    call(S.HideShell, s, hidden == true)
    return true
end

-- == Daylight UI's accent while PenUltimate UI is on (internal: core Style.Accent, AccentSweep, SplashAt, Pop, InkText, PaintAccentText, wrapped
-- through public me.Wrap; DUI.NotifyStyleChanged; Win.Parts.Hex, Tooltip RichPanel Text Line Row Section, Book Spells.PaintCell, Bags
-- Layout.PaintHeading, Quests Look.PaintText Mode; docs/tasks/lane-final-accent.yaml) ==
--
-- Everything Daylight UI paints in its accent asks these three at each paint. Held, they answer the player's class color
-- as one flat color. The player's pick (General accent) is neither read nor written. Its words in the accent (Pop, InkText's "pop" and
-- PaintAccentText) take that color as it reads on PenUltimate UI's grounds (ns.Style.AccentWords). So do the words it colors with Accent's own
-- answer: those in a color code, on a tooltip's card, in the spellbook, the bags and the tracker.

do

local handles = {}

-- The player's class, read once a hold, or nil while it cannot be read: Daylight UI answers itself then.
local mine
local function class()
    mine = mine or ns.Player.OwnClass()
    return mine
end

-- These run at every paint in the accent. me.Wrap catches an error in one and has Daylight UI answer.
local function color(original, ...)
    local token = class()
    if token then
        local r, g, b = API.ClassColor(token)
        if not isSecret(r) then return r, g, b end
    end
    return original(...)
end

-- The accent as words, or nil while the class or its color cannot be read.
local function accentWords()
    local token = class()
    if not token then return nil end
    local r, g, b = API.ClassColor(token)
    if isSecret(r) then return nil end
    return ns.Style.AccentWords(r, g, b)
end

local function words(original, ...)
    local c = accentWords()
    if not c then return original(...) end
    return c[1], c[2], c[3]
end

-- Daylight UI's painter of a text, or nil where it has none: the text then keeps Daylight UI's color.
local function painter() return fn(DUI.Palette, "Paint") end

local HOLD = { Accent = color, SplashAt = color, Pop = words,
    InkText = function(original, fs, role, a)
        local paint = role == "pop" and painter()
        local c = paint and accentWords()
        if not c then return original(fs, role, a) end
        paint(fs, "SetTextColor", c, a or 1)
    end,
    PaintAccentText = function(original, fs, text)
        original(fs, text)
        local paint = painter()
        local c = paint and accentWords()
        if c then paint(fs, "SetTextColor", c, 1) end
    end,
    AccentSweep = function(original) if not class() then return original() end end }

-- Color c for words: the accent's as it reads, any other as it is.
local function read(c)
    local token = type(c) == "table" and not isSecret(c[1]) and class()
    if not token then return c end
    local r, g, b = API.ClassColor(token)
    if isSecret(r) or c[1] ~= r or c[2] ~= g or c[3] ~= b then return c end
    return ns.Style.AccentWords(r, g, b)
end

-- Text fs again as it reads, where it was just painted in the accent.
local function reread(fs)
    local c, paint = { fs:GetTextColor() }, painter()
    if not paint or isSecret(c[1]) or not class() then return end
    local a = ns.Style.Accent()
    for i = 1, 3 do if math.abs(c[i] - a[i]) > 0.002 then return end end
    paint(fs, "SetTextColor", ns.Style.AccentWords(), c[4] or 1)
end

local function sentence(original, p, words, c, ...) return original(p, words, read(c), ...) end

-- { module (nil: Win.Parts), table, function, wrap }: a missing one keeps Daylight UI's color.
local WORDS = {
    { nil, "Parts", "Hex", function(original, c) return original(read(c)) end },
    { "Tooltip", "RichPanel", "Text", sentence },
    { "Tooltip", "RichPanel", "Line", sentence },
    { "Tooltip", "RichPanel", "Row", function(original, p, label, value, c, labelColor, ...)
        return original(p, label, value, read(c), read(labelColor), ...)
    end },
    { "Tooltip", "RichPanel", "Section", function(original, p, title, c)
        return original(p, title, read(c or class() and ns.Style.Accent() or nil))
    end },
    { "Book", "Spells", "PaintCell", function(original, b, ...)
        original(b, ...)
        reread(b.rank)
    end },
    { "Bags", "Layout", "PaintHeading", function(original, h, ...)
        original(h, ...)
        reread(h.text)
    end },
    { "Quests", "Look", "PaintText", function(original, fs, look, name, text)
        original(fs, look, name, text)
        if DUI:GetModule("Quests").ns.Look.Mode(look, name) == "accent" then reread(fs) end
    end },
}

function Daylight.AccentHeld() return handles[1] ~= nil end

-- Puts the class color on Daylight UI's accent or takes it off. Daylight UI repaints once for each change, after a fight.
function Daylight.HoldAccent(on)
    on = on and Daylight.Fit.Ok("accent") and fn(ns.me, "Wrap") ~= nil
    if on == Daylight.AccentHeld() then return end
    if on then
        for name, f in pairs(HOLD) do handles[#handles + 1] = quietly(ns.me.Wrap, DUI.Style, name, f) or nil end
        for _, w in ipairs(WORDS) do
            local home = w[1] and moduleNs(w[1]) or not w[1] and DUI.Win
            local t = home and home[w[2]]
            if fn(t, w[3]) then handles[#handles + 1] = quietly(ns.me.Wrap, t, w[3], w[4]) or nil end
        end
    else
        for _, h in ipairs(handles) do Daylight.Unhook(h) end
        wipe(handles)
        mine = nil
    end
    call(DUI.NotifyStyleChanged)
end

end

-- == General's settings that draw nothing (internal: core DUI.NoRepaint, wrapped through public me.Wrap; DUI.Modules, Fire,
-- AfterCombat, Options.sliderHeld) ==
--
-- Daylight UI paints everything it and its plugins draw again at each General setting. The ones below are read only as
-- something plays, opens, fades or is dragged, so they skip that. Any setting not named here is painted as ever. Other
-- addons are still told: a plugin's OnStyleChanged and each StyleChanged run. Only PenUltimate UI's own answers are left out.

do

local QUIET = {}
for _, path in ipairs({ "sounds", "soundKinds", "windowMotion", "portraitFlare", "padLootHigh", "hidePTRButton", "fadeIn",
    "fadeOpenWorldOnly", "fadeOpenWorldParts", "fadeOnFlight", "fadeAllWas",
    "damage.size", "damage.spread", "damage.height" }) do QUIET[path] = true end

local handle, telling, due

function Daylight.DrawsNothing(path)
    return type(path) == "string" and (QUIET[path] or QUIET[path:match("^(%w+)%.")]) == true
end

local function tell()
    if type(DUI.Options) == "table" and DUI.Options.sliderHeld then return C_Timer.After(0, tell) end
    due = false
    DUI.AfterCombat(function()
        for _, mod in DUI.Modules() do
            if mod.madeBy and mod.madeBy ~= addon and mod.enabled and fn(mod, "OnStyleChanged") then call(mod.OnStyleChanged, mod) end
        end
        telling = true
        call(DUI.Fire, "StyleChanged")
        telling = false
    end, "puui:quiet")
end

local on = fn(ns.me, "On")
if on and fn(ns.me, "Wrap") and fn(DUI, "NoRepaint") and fn(DUI, "Modules") and fn(DUI, "Fire") and fn(DUI, "AfterCombat") then
    handle = quietly(ns.me.Wrap, DUI, "NoRepaint", function(original, path)
        return original(path) or ns.IsOn("enabled") and Daylight.DrawsNothing(path)
    end)
end

if handle then
    ns.me.On = function(event, f, ...)
        if event ~= "StyleChanged" or type(f) ~= "function" then return on(event, f, ...) end
        return on(event, function(...) if not telling then return f(...) end end, ...)
    end
    on("SettingChanged", function(scope, path)
        if due or scope ~= "general" or not (ns.IsOn("enabled") and Daylight.DrawsNothing(path)) then return end
        due = true
        C_Timer.After(0, tell)
    end)
end

end

-- == A redraw that leaves standing shapes alone (internal: core Style.LayoutSlant, PlaceSoftRing, GetSlant, GetShell, BorderPx,
-- ResyncMasks, Pixel.Px, Palette.Apply) ==
--
-- Each General setting makes Daylight UI place every frame's slanted ends and its shadow and glow again, most frames two or
-- three times, though a color or a texture moves none of them. During a redraw both functions note what they placed a shape
-- from. Asked again with the same, they leave it. Colors, textures and texts are painted as ever. Outside a redraw a call only
-- drops the note, so a note always tells of the last placing.

do

local S, P = DUI.Style, DUI.Pixel
local PIECES = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT", "TOP", "BOTTOM", "LEFT", "RIGHT" }
local slants, rings = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local shrunk = setmetatable({}, { __mode = "k" })   -- a settings preview's host -> true
local redrawing = false
local now, NONE = {}, {}

local function measure(f, method)
    local ok, v = pcall(f[method], f)
    if ok and not issecretvalue(v) and type(v) == "number" then return v end
    return nil
end

local function drops(ref)
    local d = type(ref) == "table" and ref.drop
    if type(d) == "table" then return d.left, d.right end
    return d, d
end

-- What a slant's masks are placed from (Style.lua slantMeasure, relayInputs and LayoutSlant), into t. How many values, or nil
-- when they do not tell: a size the game keeps secret, or masks shared with another frame.
local function slantFrom(t, frame, sl)
    local w, h = measure(frame, "GetWidth"), measure(frame, "GetHeight")
    if not (w and h) then return nil end
    local shell, ref = S.GetShell(frame), sl.ref
    t[1], t[2], t[3], t[4], t[5] = sl.side or false, sl.cut or 0, sl.under or false, w, h
    t[6], t[7], t[8] = P.Px(frame, S.BorderPx(frame)), P.Px(frame, 1), shell and shell.radius or 0
    t[9], t[10] = ref and ref.frame or false, ref and ref.height or false
    t[11], t[12] = drops(ref)
    t[13] = #sl.clips
    local n = 13
    for _, clip in ipairs(sl.clips) do
        local owner = clip.tex:GetParent()
        if owner ~= frame and owner ~= shell then
            local up = owner and owner:GetParent()
            if up ~= frame and up ~= shell then return nil end
        end
        local far, on, off = clip.until_, clip.masked or NONE, clip.stopped or NONE
        if type(far) == "function" then far = far() end
        t[n + 1], t[n + 2], t[n + 3], t[n + 4], t[n + 5] = clip.tex, clip.inset, far, clip.only, clip.near
        t[n + 6], t[n + 7], t[n + 8], t[n + 9] = on.left, on.right, off.left, off.right
        n = n + 9
    end
    return n
end

-- The same for a soft ring (Style.PlaceSoftRing), with which of its pieces show.
local function ringFrom(t, s, set, reach, geo, art)
    local seam, angled = s.seam, geo.angled
    t[1], t[2], t[3], t[4], t[5], t[6] = s, reach, geo.T, geo.R, angled.left, angled.right
    t[7], t[8], t[9], t[10], t[11] = geo.under, geo.cut, geo.joined, geo.H, geo.refH
    t[12], t[13], t[14], t[15] = geo.seamT, geo.seamB, seam and seam.TOP, seam and seam.BOTTOM
    t[16], t[17], t[18], t[19] = art.square, art.round, art.hollow, P.Px(s, 1)
    t[20], t[21] = drops(geo.sl and geo.sl.ref)
    for i, key in ipairs(PIECES) do
        local shown = set[key]:IsShown()
        if issecretvalue(shown) then return nil end
        t[21 + i] = shown
    end
    return 21 + #PIECES
end

local function note(notes, key, from, ...)
    local rec = notes[key] or {}
    rec.n = from(rec, ...)
    notes[key] = rec
end

local function stands(rec, from, ...)
    if not (rec and rec.n) then return false end
    local n = from(now, ...)
    if n ~= rec.n then return false end
    for i = 1, n do if rec[i] ~= now[i] then return false end end
    return true
end

local placeSlant, placeRing = fn(S, "LayoutSlant"), fn(S, "PlaceSoftRing")

local function laySlant(frame)
    local sl = S.GetSlant(frame)
    if not sl then return end
    if not redrawing then
        slants[frame] = nil
        return placeSlant(frame)
    end
    if stands(slants[frame], slantFrom, frame, sl) then
        for _, clip in ipairs(sl.clips) do S.ResyncMasks(clip.tex) end
        return
    end
    placeSlant(frame)
    note(slants, frame, slantFrom, frame, sl)
end

local function layRing(s, set, reach, geo, art)
    if not redrawing then
        rings[set] = nil
        return placeRing(s, set, reach, geo, art)
    end
    if stands(rings[set], ringFrom, s, set, reach, geo, art) then return end
    placeRing(s, set, reach, geo, art)
    note(rings, set, ringFrom, s, set, reach, geo, art)
end

local function over() redrawing = false end

-- What stands in host is laid out at its live frame's scale and shown at another (WPv.NewStage), so its borders keep their width.
function Daylight.ShownShrunk(host) shrunk[host] = true end

local function isShrunk(frame)
    while frame do
        if shrunk[frame] then return true end
        frame = frame:GetParent()
    end
    return false
end

local known = placeSlant and placeRing and fn(P, "Px")
for _, name in ipairs({ "GetSlant", "GetShell", "BorderPx", "ResyncMasks" }) do known = known and fn(S, name) end

-- A redraw goes on in this frame.
local function began()
    if redrawing or not ns.IsOn("enabled") then return end
    redrawing = true
    C_Timer.After(0, over)
end

-- Palette.Apply is a redraw's first step.
if known and fn(DUI.Palette, "Apply") and fn(ns.me, "Hook") and quietly(ns.me.Hook, DUI.Palette, "Apply", began) then
    S.LayoutSlant, S.PlaceSoftRing = laySlant, layRing
    -- Daylight UI's scale reaches some frames after their borders are laid out, so those are laid out again at the end, those on
    -- the screen first. A redraw that goes over several frames spreads them too. A hidden one waits until it is next shown, as
    -- Daylight UI has it. The game answers nothing about a buff's icon in a raid or a fight, so those are left out then, also when
    -- the fight starts before their turn. A settings preview keeps its live frame's borders at any fit, so its own are left out.
    if fn(ns.me, "On") then
        local function lay(s)
            if not (s.lean and DUI.Restricted()) then S.LayoutShell(s) end
        end
        ns.me.On("StyleChanged", function()
            if not ns.IsOn("enabled") then return end
            local seen, unseen, kept = {}, {}, DUI.Restricted()
            for _, rec in pairs(rings) do
                local s = rec[1]
                if rec.n and not s.dirty and not (kept and s.lean) and P.Px(s, 1) ~= rec[19] and not isShrunk(s) then
                    if not Daylight.Unseen(s) then seen[s] = true elseif s.alwaysLayout then unseen[s] = true else s.dirty = true end
                end
            end
            for s in pairs(seen) do Daylight.Late(lay, s) end
            for s in pairs(unseen) do Daylight.Late(lay, s) end
        end)
    end
end

-- == A redraw over several frames (internal: core DUI.RepaintStyle, NotifyStyleChanged, FlushHeldStyle, Fire, SafeCall,
-- SafeCallAs, AfterCombat, NoRepaint, DB.General, DB.Root, Media.SLOTS, Style.RetextureBars, SharedBar, SharedBack, BarFile,
-- BackFile, BarFx.Refresh, Movers.ApplyAll, APIReport.Styled, and the modules' OnStyleChanged, Refresh and what PARTS names) ==
--
-- Daylight UI's redraw is a list of calls: its own painting, each module, then whoever listens. For a General setting
-- the same calls run, but only its own painting (every text, and the borders and windows on screen for FIRST_SLICE) runs at
-- once. The borders and windows left over come after the modules, which lay out many of them themselves. The rest follow,
-- REDRAW_SLICE a frame, the unit frames first. The unit frames and the action bars go a part at a time, and their hidden
-- parts come after every module, HIDDEN_SLICE a frame, with only the listeners behind them. A later redraw starts over and
-- does what was left too. In a fight they wait for its end, as Daylight UI's do. Anything else that asks for a redraw gets
-- Daylight UI's whole one.
--
-- During a redraw the profile is looked up once a frame, and bars are given their textures again only when one is another file.
-- In a function of its own, for the file's own locals are near Lua's limit.

function Daylight.SpreadRedraws()
    Daylight.SpreadRedraws = nil
    Daylight.REDRAW_SLICE = 16                          -- ms a frame
    Daylight.HIDDEN_SLICE = 8                           -- the same for hidden parts
    Daylight.FIRST_SLICE = 60                           -- ms the borders and windows get in the first frame
    local DB, Media, me = DUI.DB, DUI.Media, ns.me
    local asked, told = 0, 0                            -- redraws asked for since the last, and those a General setting asked for
    local steps, at                                     -- the calls left, and the next one
    local spreading = false                             -- a call of them runs
    local files                                         -- each bar slot's files as the bars were last given them
    local driver = CreateFrame("Frame")
    driver:Hide()

    -- Whether calls of a redraw are still to come, and whether the next one is for a hidden part, so all before them are done.
    function Daylight.RedrawLeft() return steps ~= nil, steps ~= nil and steps[at] ~= nil and steps[at].late == true end

    -- f() with the profile looked up once.
    local function quick(f)
        local general, root = DB.General, DB.Root
        local g, sv = general(), root()
        DB.General, DB.Root = function() return g end, function() return sv end
        local ok, err = xpcall(f, keep)
        DB.General, DB.Root = general, root
        if not ok then error(err, 0) end
    end

    -- What the unit frames' and the action bars' redraw calls for each part. "" is the module's own table.
    local PARTS = {
        UnitFrames = { [""] = { "PlaceOwnFades", "SetEnabled", "PlacePlayerAuras", "PlaceFocusAuras", "PlacePetAuras" },
            UF = { "Layout", "UpdateAll" }, CastBar = { "Layout", "PipsUp" }, Personal = { "Layout", "Dock", "PlaceAuras" },
            Auras = { "Apply", "SlideRoom", "Place", "RepaintBorders" }, Raid = { "LayoutNow" }, Resources = { "Layout" },
            PowerBar = { "RegenApply" }, DruidBars = { "Layout" }, Swing = { "Layout" }, HealerMana = { "Layout" }, Combo = { "Layout" },
            Happiness = { "Layout" }, Blizzard = { "Apply" }, Layers = { "Apply" }, Test = { "Reapply" } },
        ActionBars = { Skin = { "Apply" }, PadSkin = { "Apply" }, Totems = { "Apply" }, Buttons = { "PaintAll" }, Keys = { "UpdateText" },
            Cooldowns = { "Refresh" } },
    }
    -- These go over what the calls before them laid out, so they are made again after the hidden parts.
    local OVER = { ["Buttons.PaintAll"] = true, ["Keys.UpdateText"] = true, ["Layers.Apply"] = true }
    local watched = {}

    -- Another refresh of the module came between: the parts left were asked for with settings that may be old, so its whole
    -- call takes their place.
    local function again(name)
        if spreading or not steps then return end
        local whole
        for i = #steps, at, -1 do
            if steps[i].name == name then whole = table.remove(steps, i).whole end
        end
        if whole then table.insert(steps, at, whole) end
    end

    -- The module whose whole redraw this call is, with its table.
    local function moduleOf(s)
        for name in pairs(PARTS) do
            local mod = DUI:GetModule(name)
            if mod and s.f == mod.OnStyleChanged and type(mod.ns) == "table" then return name, mod.ns end
        end
    end

    local function make(s)
        if s.label then return DUI.SafeCallAs(s.label, s.f, unpack(s, 1, s.n)) end
        return DUI.SafeCall(s.f, unpack(s, 1, s.n))
    end

    -- Where the listeners start in the calls left.
    local function listeners()
        local i = at
        while steps[i] and not steps[i].listener do i = i + 1 end
        return i
    end

    -- Runs f(...) with the hidden parts of the redraw that goes on, or now without one. For what must be right before it shows
    -- and is not on screen. A redraw that starts over keeps it.
    function Daylight.Late(f, ...)
        if not steps then return f(...) end
        table.insert(steps, listeners(), { f = f, late = true, keep = true, n = select("#", ...), ... })
    end

    -- Whether frame is known to be off the screen.
    function Daylight.Unseen(frame)
        local ok, v = pcall(frame.IsVisible, frame)
        return ok and not issecretvalue(v) and not v
    end

    -- Whether the part a call is for is hidden now.
    local function hidden(s)
        for i = 1, s.n do
            local o = s[i]
            if type(o) == "table" and not fn(o, "IsVisible") then o = o.holder end
            if fn(o, "IsVisible") then return Daylight.Unseen(o) end
        end
        return false
    end

    -- Makes a module's call with those of its parts put next in the list in their order, and the hidden ones after every module.
    local function expand(s, name, m)
        local held, out = {}, {}
        local function hold(t, key, part, with)
            local f = type(t) == "table" and fn(t, key)
            if not f then return end
            held[#held + 1] = { t, key, rawget(t, key) }
            t[key] = with or function(...)
                out[#out + 1] = { label = s.label, f = f, name = name, whole = s, over = part and OVER[part .. "." .. key], n = select("#", ...), ... }
            end
        end
        for part, keys in pairs(PARTS[name]) do
            for _, key in ipairs(keys) do hold(part == "" and m or m[part], key, part) end
        end
        for _, stack in ipairs(m.Stacks and m.Stacks.list or {}) do hold(stack, "Layout") end
        hold(m.Party and m.Party.group, "Layout")
        hold(DUI.APIReport, "Styled")
        -- Every frame is put on its spot as a call of its own, a hidden one too: its scale must be on before its module lays
        -- its borders. The rest of ApplyAll comes with the movers' own listener.
        hold(DUI.Movers, "ApplyAll", nil, function()
            for _, key in ipairs(DUI.Movers.Keys()) do
                out[#out + 1] = { label = s.label, f = DUI.Movers.Apply, name = name, whole = s, n = 1, key }
            end
        end)
        -- The bars' animations are put in step by a call of their own further on.
        for i = at, #steps do
            if DUI.BarFx and steps[i].f == DUI.BarFx.Refresh then hold(DUI.BarFx, "Refresh", nil, function() end) break end
        end
        make(s)
        for i = #held, 1, -1 do held[i][1][held[i][2]] = held[i][3] end

        local last = listeners()
        local function late(p)
            p.late = true
            table.insert(steps, last, p)
            last = last + 1
        end
        local shown, over, any = {}, {}, false
        for _, p in ipairs(out) do
            if hidden(p) then
                late(p)
                any = true
            else
                shown[#shown + 1] = p
                if p.over then over[#over + 1] = p end
            end
        end
        for i = #shown, 1, -1 do table.insert(steps, at, shown[i]) end
        last = last + #shown
        for _, p in ipairs(any and over or {}) do
            local copy = {}
            for k, v in pairs(p) do copy[k] = v end
            late(copy)
        end

        local owner = name == "ActionBars" and m.Bars or m
        if not watched[name] and fn(owner, "Refresh") then
            watched[name] = true
            quietly(me.Hook, owner, "Refresh", function() again(name) end)
        end
    end

    local function layShell(s) if s.dirty then S.LayoutShell(s) end end

    -- Makes Daylight UI's own painting. A border or window over FIRST_SLICE is marked as Daylight UI marks a hidden one.
    local function paintAll(s)
        local lay, held = S.LayoutShell, {}
        S.LayoutShell = function(shell)
            shell.dirty = true
            held[#held + 1] = shell
        end
        make(s)
        S.LayoutShell = lay
        local from, to = debugprofilestop(), listeners()
        for _, shell in ipairs(held) do
            if debugprofilestop() - from < Daylight.FIRST_SLICE then
                DUI.SafeCall(layShell, shell)
            else
                table.insert(steps, to, { f = layShell, n = 1, shell })
            end
        end
    end

    -- Runs the calls up to first whatever they take, then more until REDRAW_SLICE is used.
    local function run(first)
        local list, from = steps, debugprofilestop()
        spreading = true
        began()
        quick(function()
            repeat
                local s = list[at]
                at = at + 1
                local name, m = moduleOf(s)
                if name then expand(s, name, m) elseif s.f == S.RepaintAll then paintAll(s) else make(s) end
            until at > #list or at > first and debugprofilestop() - from >= (list[at].late and Daylight.HIDDEN_SLICE or Daylight.REDRAW_SLICE)
        end)
        spreading = false
        if at > #list then steps = nil end
        driver:SetShown(steps ~= nil)
    end

    driver:SetScript("OnUpdate", function()
        if not InCombatLockdown() then return run(at) end
        driver:Hide()
        DUI.AfterCombat(function() driver:SetShown(steps ~= nil) end, "puui:redraw")
    end)

    -- The calls of a redraw, not made yet, and how many of them are Daylight UI's own painting. The palette's are made.
    local function collect(original)
        local fire, safe, safeAs = DUI.Fire, DUI.SafeCall, DUI.SafeCallAs
        local list, core = {}, 0
        DUI.Fire = function(name, ...)
            if name == "StyleChanged" then
                local from = #list + 1
                fire(name, ...)
                for i = from, #list do list[i].listener = true end
                return
            elseif name ~= "RepaintCore" then
                return fire(name, ...)
            end
            DUI.SafeCall = function(f, ...) list[#list + 1] = { f = f, n = select("#", ...), ... } return true end
            DUI.SafeCallAs = function(label, f, ...) list[#list + 1] = { label = label, f = f, n = select("#", ...), ... } return true end
            fire(name, ...)
            core = #list
        end
        local ok, err = xpcall(original, keep)
        DUI.Fire, DUI.SafeCall, DUI.SafeCallAs = fire, safe, safeAs
        if not ok then error(err, 0) end
        return list, core
    end

    local function redraw(original)
        local spread = asked > 0 and asked == told
        local kept = {}
        for i = steps and at or 1, steps and #steps or 0 do
            if steps[i].keep then kept[#kept + 1] = steps[i] end
        end
        asked, told, steps = 0, 0, nil
        driver:Hide()
        if not ns.IsOn("enabled") or InCombatLockdown() or not spread then
            if ns.IsOn("enabled") then quick(original) else original() end
            if #kept > 0 then
                steps, at = kept, 1
                driver:Show()
            end
            return
        end
        local list, core = collect(original)
        for _, s in ipairs(kept) do table.insert(list, core + 1, s) end
        if #list == 0 then return end
        for i = core + 1, #list do
            if moduleOf(list[i]) == "UnitFrames" then table.insert(list, core + 1, table.remove(list, i)) break end
        end
        steps, at = list, 1
        -- The chat's edge follows the border's thickness, and the chat hears of it as a listener, after the hidden parts.
        local chat = DUI:GetModule("Chat")
        local lay = chat and chat.enabled and type(chat.ns) == "table" and chat.ns.Chat and fn(chat.ns.Chat, "Layout")
        if lay then table.insert(steps, listeners(), { f = lay, n = 0 }) end
        run(core)
    end

    -- Every bar slot's files now.
    local function answers()
        local out = { S.BarFile("fill") or false, S.BarFile("seamless") or false, S.BackFile() or false }
        for id in pairs(Media.SLOTS) do out[id .. ":bar"], out[id .. ":back"] = S.SharedBar(id) or false, S.SharedBack(id) or false end
        return out
    end

    local function sameFiles(a, b)
        for k, v in pairs(a) do if b[k] ~= v then return false end end
        for k in pairs(b) do if a[k] == nil then return false end end
        return true
    end

    local known = type(Media) == "table" and type(Media.SLOTS) == "table"
    for _, name in ipairs({ "RepaintStyle", "NotifyStyleChanged", "FlushHeldStyle", "Fire", "SafeCall", "SafeCallAs", "AfterCombat", "NoRepaint" }) do
        known = known and fn(DUI, name)
    end
    for _, name in ipairs({ "RetextureBars", "SharedBar", "SharedBack", "BarFile", "BackFile" }) do known = known and fn(S, name) end

    if known and fn(DB, "General") and fn(DB, "Root") and fn(me, "Wrap") and fn(me, "Hook") and fn(me, "On")
        and quietly(me.Wrap, DUI, "RepaintStyle", redraw) then
        quietly(me.Hook, DUI, "NotifyStyleChanged", function() asked = asked + 1 end)
        quietly(me.Wrap, DUI, "FlushHeldStyle", function(original)
            local was = asked
            original()
            asked = was
        end)
        -- The game's own scale goes on at once, before the redraw.
        if fn(DUI.Pixel, "SetUIScale") then
            quietly(me.Wrap, DUI.Pixel, "SetUIScale", function(original, v)
                local was = asked
                original(v)
                told = told + asked - was
            end)
        end
        me.On("SettingChanged", function(scope, path)
            if scope == "general" and not DUI.NoRepaint(path) then told = told + 1 end
        end)
        local retexture = S.RetextureBars
        S.RetextureBars = function()
            local now = ns.IsOn("enabled") and answers() or nil
            if spreading and files and sameFiles(files, now) then return end
            retexture()
            files = now
        end
    end
end
Daylight.SpreadRedraws()

end

-- == Daylight UI's "Show everything only when something changes" switch (internal: core Fade.SetAllFloat, Batch) ==
--
-- It sets each part's fade one by one, and each bar's makes every bar be laid out and dressed again. Together they are one.

if fn(ns.me, "Wrap") and fn(DUI.Fade, "SetAllFloat") and fn(DUI, "Batch") then
    quietly(ns.me.Wrap, DUI.Fade, "SetAllFloat", function(original, on)
        if not ns.IsOn("enabled") then return original(on) end
        DUI.Batch(function() original(on) end)
    end)
end

-- == Daylight UI's class icons while PenUltimate UI is on (internal: core DUI.ClassIcon and the places that ask it, wrapped through
-- public me.Wrap; docs/tasks/lane-look-classicons.yaml) ==
--
-- Every place but its own unit frames and their gallery asks DUI.ClassIcon(token, who, icon) for a class's file and coordinates. Held, it
-- answers PenUltimate UI's round portrait, since each of those icons is a circle by its art or by a mask. A friendly nameplate's icon,
-- a meter row's and a list's are too small for a portrait and get the symbol of the player's spec, or of the class while that is
-- not known (ClassSpecs.lua). The picked set is neither read nor written.

do

local SIZE = 44                                     -- the largest place, in units
local handles, stood = {}, nil
local art                                           -- the Portraits page's collection while held
local plate, high                                   -- px high of the symbol being drawn, and units of a friendly plate's
local unsure                                        -- whose icon is being drawn is a guess
local bare = setmetatable({}, { __mode = "k" })     -- the plates whose icon has its halo hidden

-- A symbol's size over that of Daylight UI's icon: its outline is outside the shape.
local SYMBOL = 1.32

local function icon(original, token, who, ...)
    if plate then
        local file, l, r, t, b = ns.Media.ClassSymbol(token, plate, not unsure and ns.ClassSpecs.Of(token, who) or nil)
        if file then return file, l, r, t, b end
    end
    local file = ns.Media.RoundIcon(art, token, SIZE * ns.Layout.PxPerUnit())
    if not file then return original and original(token, who, ...) end
    return file, 0, 1, 0, 1
end

local function done(...)
    plate, high, unsure = nil, nil, nil
    return ...
end

-- A wrap whose place draws the symbol, units high.
local function symbolAt(units)
    return function(original, ...)
        plate = units * ns.Layout.PxPerUnit()
        return done(original(...))
    end
end

-- Daylight UI's own meter rows. In a fight it can only guess whose a row is, so the class's symbol shows.
local function meterSymbol(original, token, src)
    plate = 18 * ns.Layout.PxPerUnit()
    unsure = type(src) == "table" and src.isLocalPlayer ~= true and isSecret(src.sourceGUID)
    return done(original(token, src))
end

local function space(name)
    local m = call(fn(DUI, "GetModule"), DUI, name)
    return type(m) == "table" and type(m.ns) == "table" and m.ns or {}
end

local function wrap(t, name, f)
    if fn(t, name) then handles[#handles + 1] = quietly(ns.me.Wrap, t, name, f) or nil end
end

-- The symbols on friendly plates: a whole number of px high, so the file is drawn texel for texel. The symbol's own outline
-- does the work of Daylight UI's halo.
local function symbols(P)
    if not (fn(P, "ShowClassIcon") and fn(P, "ClassIconSize") and fn(P, "Cfg")) then return end
    local function measure(p, units)
        local px = ns.Geometry.Px(p, 1)
        local n = math.floor(units * SYMBOL / px + 0.5)
        return n, n * px
    end
    local daylight = P.ClassIconSize
    wrap(P, "ClassIconSize", function(original, p, c)
        if high then return high end
        local _, units = measure(p, original(p, c))
        return units
    end)
    wrap(P, "ShowClassIcon", function(original, p, token, ...)
        if p.friendly and token then plate, high = measure(p, daylight(p, P.Cfg(p))) end
        local was = p.friendly and p.classIconOn and p.classIcon:IsVisible()
        done(original(p, token, ...))
        if p.friendly and p.classIconOn and token then
            local tex = p.classIcon.icon
            ns.ClassSpecs.Turn(tex, token, ns.ClassSpecs.Of(token, ... or p.unit), was, 1, tex:GetTexture(), Daylight.Corners(tex))
        end
        local halo = p.friendly and type(p.classIcon) == "table" and p.classIcon.halo
        if halo and not bare[p] then
            bare[p] = true
            halo:Hide()
        end
    end)

    -- A plate that grows (your target) is drawn from the sheet of its new size.
    wrap(P, "ApplyScale", function(original, p)
        local was = p.scaleSet
        original(p)
        if p.classIconOn and p.scaleSet ~= was then P.ShowClassIcon(p, P.ClassIconToken(p)) end
    end)
end

-- Texture t's left, right, top and bottom coordinates.
function Daylight.Corners(t)
    local l, top, _, b, r = t:GetTexCoord()
    return l, r, top, b
end

-- The friendly plates' icons again: the player's with that guid, or everyone's for nil.
function Daylight.RepaintPlateIcons(guid)
    local N = space("Nameplates")
    local P = N.Plate
    if not (fn(P, "ShowClassIcon") and fn(P, "ClassIconToken") and fn(N.Manager, "Each")) then return end
    local function again(p)
        if guid then
            local theirs = p.classIconOn and p.unit and UnitGUID(p.unit)
            if isSecret(theirs) or theirs ~= guid then return end
        end
        P.ShowClassIcon(p, P.ClassIconToken(p))
    end
    call(N.Manager.Each, again)
end

-- The talent tree the player who has the most points in, 1 to 3, or nil while it is not known. who: a unit or a GUID.
function Daylight.TopTree(who)
    local S = type(DUI) == "table" and DUI.Specs
    if isSecret(who) or type(who) ~= "string" then return nil end
    local data = call(fn(S, who:find("^Player%-") and "ByGUID" or "Of"), who)
    local top = type(data) == "table" and data.top
    return not isSecret(top) and type(top) == "number" and top or nil
end

-- Retail: the game's id of the spec a player of class has (a unit or a GUID), or nil while it is not known. Nil on Forever.
function Daylight.GameSpec(class, who)
    if not DUI.IS_RETAIL or isSecret(who) or type(who) ~= "string" or who == "sample" then return nil end
    local id = call(fn(space("UnitFrames").UnitSpec, who:find("^Player%-") and "OfGuid" or "Of"), who, class)
    return not isSecret(id) and type(id) == "number" and id or nil
end

-- Asks Daylight UI to look up specs for PenUltimate UI while on.
function Daylight.UseSpecs(on)
    local S = type(DUI) == "table" and DUI.Specs
    call(fn(S, "Use"), "PenUltimateUI", on == true)
end

-- Calls cb(guid) when a player's spec gets known or changes, the player's own too. Lasts the session.
function Daylight.OnSpecKnown(cb)
    call(fn(DUI, "On"), "SpecKnown", cb)
    call(fn(DUI, "On"), "PlayerSpec", cb)
end

-- What no style change draws again: nameplates, the head of an open conversation and the spellbook's own icon.
local function repaint()
    local C, B = space("Chat"), type(DUI.Book) == "table" and DUI.Book.Window
    Daylight.RepaintPlateIcons()
    for _, at in ipairs({ "Convo", "Hub" }) do
        local t = call(fn(C[at], "Thread"))
        if type(t) == "table" and t.c and C.Thread then call(fn(C.Thread, "Head"), t) end
    end
    local f = type(B) == "table" and B.frame
    local own = type(f) == "table" and f.portrait and ns.Player.OwnClass()
    if own and fn(DUI, "ClassIcon") then
        local file, l, r, t, b = DUI.ClassIcon(own)
        if file then
            f.portrait:SetTexture(file)
            f.portrait:SetTexCoord(l, r, t, b)
        end
    end
end

function Daylight.ClassIconsHeld() return art ~= nil end

-- Puts the portraits of collection on Daylight UI's class icons, or gives its own back for nil. What is drawn changes at once,
-- and the windows with their next style change, after a fight.
function Daylight.HoldClassIcons(collection)
    if collection and not fn(ns.me, "Wrap") then return end
    if collection == art then return end
    local was = art
    art = collection
    if not art then
        for _, h in ipairs(handles) do Daylight.Unhook(h) end
        wipe(handles)
        for p in pairs(bare) do p.classIcon.halo:Show() end
        wipe(bare)
        if stood and DUI.ClassIcon == stood then DUI.ClassIcon = nil end
        stood = nil
    elseif not was then

        -- Daylight UI's unit frames bring the function. With their addon off there is none, and each place draws its own art.

        if fn(DUI, "ClassIcon") then
            wrap(DUI, "ClassIcon", icon)
        else
            stood = function(token, who) return icon(nil, token, who) end
            DUI.ClassIcon = stood
        end
        symbols(space("Nameplates").Plate)
        wrap(space("InfoPanel").Rows, "ClassIcon", meterSymbol)
        wrap(DUI.Style, "ClassIcon", symbolAt(18))
        local S = type(DUI.Social) == "table" and DUI.Social or {}
        wrap(S.Friends, "Spec", symbolAt(44))
        wrap(S.Allies, "Spec", symbolAt(44))
    end
    ns.ClassSpecs.Watch(art ~= nil)
    repaint()

    -- Going on or off, the accent asks for the same repaint (HoldAccent).

    if was and art or not Daylight.Fit.Ok("accent") then call(DUI.NotifyStyleChanged) end
end

end

-- == The accent of a class (internal: core Style.RawClassColor, Style.CLASS_LIFT, Gradients.Has,
-- Gradients.RGB; Style.lua 785-808, 1080-1115) ==
--
-- While the player picks a class accent, Daylight UI works it out for the live player's class. A preview
-- shows another class, so its accent is worked out here for that class: the class color, or the middle of
-- the class pair with its dark end lifted, then eased toward gray by Color softness. That is for a Daylight UI whose
-- accent cannot be held (Daylight.HoldAccent). With one that can, a preview shows the class color, with PenUltimate UI off too.

-- The accent as { r, g, b } a player of class token has, or nil when the accent is not the class's or an
-- internal is gone. light: the color a bar animation lights with (BarFx.LightOf), the pair's light end while General's
-- gradients are on. dark: the pair's other end.
function Daylight.ClassAccent(token, light, dark)
    if Daylight.Fit.Ok("accent") then return type(token) == "string" and Daylight.ClassColor(token) or nil end
    local S, G = type(DUI) == "table" and DUI.Style, type(DUI) == "table" and DUI.Gradients
    local pick = Daylight.Setting("general", "accent")
    if type(token) ~= "string" or isSecret(pick) or (pick ~= "class" and pick ~= "classGradient") then return nil end
    local c
    if pick == "classGradient" and fn(G, "Has") and fn(G, "RGB") and call(G.Has, token) then
        local lo, hi = call(G.RGB, token)
        local lift = type(S) == "table" and S.CLASS_LIFT
        if type(lo) ~= "table" or type(hi) ~= "table" or type(lift) ~= "number" then return nil end
        c = {}
        local pair = (light or dark) and not call(fn(G, "Flat"))
        for i = 1, 3 do
            local low = lo[i] + (hi[i] - lo[i]) * lift
            c[i] = pair and (light and hi[i] or low) or (low + hi[i]) / 2
        end
    else
        local raw = fn(S, "RawClassColor")
        local r, g, b
        if raw then r, g, b = call(raw, token) end
        if not r then return nil end
        c = { r, g, b }
    end
    local k = Daylight.Setting("general", "accentSoftness")
    if isSecret(k) or type(k) ~= "number" or k <= 0 then return c end
    k = math.min(1, k)
    local gray = c[1] * 0.299 + c[2] * 0.587 + c[3] * 0.114
    for i = 1, 3 do c[i] = c[i] + (gray - c[i]) * k end
    return c
end

-- == Combo points (internal: UnitFrames ns.Combo, ns.combo, mod.db.combo, ns.frames.player;
-- core Style.GetShell, Style.BarBack, Style.Slant; docs/tasks/p2-combo.yaml) ==
--
-- Daylight UI's combo row is a child of its target frame (Combo.lua 31), which a stand-in hides.
-- PenUltimate UI wraps Combo.Layout with public me.Wrap: for the target's row only, the row's
-- target (and the player frame, for "Attach to: Player") reads as PenUltimate UI's frame for that
-- one call, so Daylight UI's own layout parents, places, stretches and sizes the row there.
-- Daylight UI keeps the count, the events, the colors and the lights.

Daylight.Combo = {}

local function unitFrames()
    local get = fn(DUI, "GetModule")
    local mod = get and call(get, DUI, "UnitFrames")
    if type(mod) ~= "table" or not mod.enabled or type(mod.ns) ~= "table" then return nil end
    return mod
end

local function styleOf()
    local S = type(DUI) == "table" and DUI.Style
    if fn(S, "GetShell") and fn(S, "BarBack") and fn(S, "Slant") then return S end
    return nil
end

local function pipsOk(row)
    if type(row) ~= "table" or type(row.pips) ~= "table" or #row.pips == 0 then return false end
    for _, pip in ipairs(row.pips) do
        if not (type(pip) == "table" and fn(pip.bar, "GetStatusBarTexture")) then return false end
    end
    return true
end

-- Daylight UI's target combo row, its Combo table and the unit frames module, or nil.
local function comboParts()
    local mod = unitFrames()
    local u = mod and mod.ns
    local C = u and u.Combo
    if not (fn(C, "Layout") and pipsOk(u.combo)) then return nil end
    return u.combo, C, mod
end

-- Whether the row can be dressed, and why not: the unit frames off, a class with no combo
-- points (Daylight UI makes no row), or a missing internal.
function Daylight.Combo.Available()
    local mod = unitFrames()
    if not mod then return false, "Daylight UI's unit frames are off." end
    local u = mod.ns
    if not fn(u.Combo, "Layout") then return false, "Daylight UI's combo points could not be found." end
    if u.combo == nil then return false, "Only rogues and druids have combo points." end
    if not (pipsOk(u.combo) and styleOf() and fn(ns.me, "Wrap")) then
        return false, "Daylight UI's combo points could not be found."
    end
    return true
end

-- Daylight UI's target combo row (row.pips, each { bar, full }), or nil.
function Daylight.Combo.Row()
    local row = comboParts()
    return row
end

-- Whether Daylight UI's test mode shows sample points on the row (row.test, Combo.lua 213-224).
function Daylight.Combo.Sampling(row) return row.test == true end

-- Calls cb() after Daylight UI's test mode puts sample points on a row or takes them off (internal
-- Combo.ShowSample, Combo.HideSample). The hooks, for Unhook.
function Daylight.Combo.OnSample(cb)
    local _, C = comboParts()
    local out = {}
    for _, name in ipairs({ "ShowSample", "HideSample" }) do out[#out + 1] = after(C, name, cb) end
    return out
end

-- The frame over row's pips that holds its lights (row.lights, Gradients.lua 719-735), or nil.
function Daylight.Combo.Lights(row)
    local top = row.lights
    return fn(top, "SetFrameLevel") and top or nil
end

-- The level Daylight UI's row stands at: one over the frame Daylight UI parents it to, its holder
-- when on its own, else its target frame (Combo.lua 31, 119), wherever PenUltimate UI has the row.
function Daylight.Combo.Level()
    local row = comboParts()
    return (Daylight.Combo.At() == "free" and Daylight.Combo.Holder() or row.target):GetFrameLevel() + 1
end

-- Hosted layouts in progress, the work waiting for the outermost one to unwind, and whether the
-- last Combo.Layout raised.
local comboDepth, comboLater, comboFailed = 0, {}, false

local function rethrow(err) error(err, 0) end

local function comboFlush()
    while comboDepth == 0 and #comboLater > 0 do
        Daylight.Run(table.remove(comboLater, 1))
    end
end

-- Runs f now, or once the hosted layout in progress has unwound and both frames are back.
function Daylight.Combo.Settled(f)
    if comboDepth == 0 then return Daylight.Run(f) end
    comboLater[#comboLater + 1] = f
end

-- The part of lo..hi a row's up / down offset may take by a PenUltimate UI frame, attached at anchor on side: none of it toward the frame, whose
-- cast bar, texts and power bar have that room. A row on its own goes where its handle is.
function Daylight.Combo.Limits(anchor, side, lo, hi)
    if anchor == "free" then return lo, hi end
    if side == "above" then return math.max(0, lo), hi end
    return lo, math.min(0, hi)
end

-- Combo settings cfg with its up / down offset inside those limits.
function Daylight.Combo.Clear(cfg)
    if cfg.anchor == "free" then return cfg end
    local y = tonumber(cfg.y) or 0
    local lo, hi = Daylight.Combo.Limits(cfg.anchor, cfg.side, -math.huge, math.huge)
    return setmetatable({ y = math.max(lo, math.min(hi, y)) }, { __index = cfg })
end

-- Wraps Combo.Layout. hosts(row) gives the frames to lay the row on (target, and player or
-- nil) and room(frame, row), the clearance Daylight UI reads on each ({ tab, foot }: a region the
-- row sits above, and the units it sits below the frame's bottom, in the row's units), or nil to
-- leave the call alone. after(row) runs after a hosted layout. The handle, or nil.
function Daylight.Combo.Wrap(hosts, after)
    local row, C, mod = comboParts()
    if not row or not fn(ns.me, "Wrap") then return nil end
    local u = mod.ns
    local h = call(ns.me.Wrap, C, "Layout", function(original, c, cfg, ...)
        local target, player, room = nil, nil, nil
        if c == u.combo then target, player, room = hosts(c) end
        if not target then return original(c, cfg, ...) end
        local frames = type(u.frames) == "table" and u.frames or nil
        local wasTarget, wasPlayer = c.target, frames and frames.player

        -- Both clearances are worked out before either frame changes. One that raises leaves
        -- both frames and the row as they were and fails the layout.

        local hostList = { target, player or nil }
        local ok, rooms = xpcall(function()
            local out = {}
            for _, f in ipairs(hostList) do out[f] = room and room(f, c) or false end
            return out
        end, keep)
        if not ok then
            comboFailed = true
            xpcall(Daylight.Run, keep, rethrow, rooms)
            return
        end
        local kept = {}
        for _, f in ipairs(hostList) do
            local r = rooms[f]
            kept[f] = { f.tab, f.foot }
            f.tab, f.foot = r and r.tab, r and r.foot
        end
        comboDepth = comboDepth + 1
        c.target = target
        if player and frames then frames.player = player end

        -- Daylight UI's layout runs under a local guard, so both frames come back before its
        -- error is reported through Daylight UI's guard. A handler that raises is not let out.

        local ok, err = xpcall(original, keep, c, Daylight.Combo.Clear(cfg), ...)
        c.target = wasTarget
        if player and frames then frames.player = wasPlayer end
        for f, k in pairs(kept) do f.tab, f.foot = k[1], k[2] end
        comboDepth = comboDepth - 1
        if ok then Daylight.Run(after, c) else comboFailed = true end
        comboFlush()
        if not ok then xpcall(Daylight.Run, keep, rethrow, err) end
    end)
    return h or nil
end

-- Lays the row out again with Daylight UI's settings (Combo.Layout through any wrap). Out of
-- combat only: the row may sit on a protected frame. True when the layout ran to its end.
function Daylight.Combo.Relayout()
    local row, C, mod = comboParts()
    local cfg = mod and type(mod.db) == "table" and mod.db.combo
    if not (row and type(cfg) == "table") or InCombatLockdown() then return false end
    comboFailed = false
    local ok = Daylight.Run(C.Layout, row, cfg)
    return ok == true and not comboFailed
end

-- The room a row laid out by cfg takes above and below its host, in the row's units.
local function comboRoom(C, cfg)
    if not (fn(C, "Height") and fn(C, "Lift")) then return 0, 0 end
    cfg = Daylight.Combo.Clear(cfg)
    if cfg.side == "above" then
        local lift = call(C.Lift, cfg)
        return type(lift) == "number" and lift or 0, 0
    end
    local h = call(C.Height, cfg)
    if type(h) ~= "number" then return 0, 0 end
    return 0, h + 4 - (cfg.y or 0)
end

-- The room the row takes past its host's own clearance (Combo.Height, Combo.Lift; the room
-- Daylight UI's own aura rows keep, Units.lua 266-271), above and below in the row's units, while
-- the row sits at at ("target" or "player"). 0, 0 for a row elsewhere, on its own, or off.
function Daylight.Combo.Room(at)
    local row, C, mod = comboParts()
    local cfg = mod and type(mod.db) == "table" and mod.db.combo
    if not (row and type(cfg) == "table" and cfg.enabled and row.at == (at or "target")) then return 0, 0 end
    return comboRoom(C, cfg)
end

-- == Retail's class resources (internal; UnitFrames Resources.lua) ==
--
-- On retail Daylight UI draws your class's points, runes and extra bars on its own player frame, which a
-- stand-in hides. PenUltimate UI wraps Resources.LayoutRow with public me.Wrap: a row attached to the player frame
-- reads PenUltimate UI's frame as that frame for the one call, so Daylight UI's own layout parents, stretches and
-- places it there. Daylight UI keeps the counts, the colors, the settings and the rows placed elsewhere.

Daylight.Resources = { up = 0, down = 0 }

do
-- Whether the game is retail (Core.lua DUI.IS_RETAIL). Everything PenUltimate UI does for retail alone asks this.
function Daylight.Retail() return DUI.IS_RETAIL == true end

local function resourceParts()
    local mod = Daylight.Retail() and unitFrames() or nil
    local Res = mod and mod.ns.Resources
    if fn(Res, "LayoutRow") and fn(Res, "Layout") and fn(Res, "Update") and fn(Res, "AnchorOf") and fn(ns.me, "Wrap") then return Res end
    return nil
end

function Daylight.Resources.Available() return resourceParts() ~= nil end

-- Whether class resource id is set to stand on the player frame.
function Daylight.Resources.OnFrame(id)
    local Res = resourceParts()
    local db = Res and unitFrames().db
    local cfg = db and type(db.resources) == "table" and db.resources[id]
    return type(cfg) == "table" and Res.AnchorOf(cfg, db) == "player"
end

-- Every kind of class resource, whatever your class. Empty off retail.
function Daylight.Resources.Kinds()
    local K = Daylight.Retail() and rawget(DUI, "ResourceKinds")
    return type(K) == "table" and type(K.LIST) == "table" and K.LIST or {}
end

-- The rows on the player frame that your class can have, in Daylight UI's order: { id, cfg, mine }, cfg its settings, mine
-- whether your spec has it. A form or a mount counts as had, since Daylight UI shows the row then without a new layout.
function Daylight.Resources.Rows()
    local Res, out = resourceParts(), {}
    local db = Res and unitFrames().db
    for _, r in ipairs(Res and Res.order or {}) do
        local cfg = type(db.resources) == "table" and db.resources[r.id]
        if type(cfg) == "table" and cfg.enabled and Res.AnchorOf(cfg, db) == "player" then
            local anyForm = setmetatable({ shows = false }, { __index = r.kind })
            out[#out + 1] = { id = r.id, cfg = cfg, mine = Res.sampling or DUI.ResourceKinds.Applies(anyForm, Res.class) }
        end
    end
    return out
end

-- Daylight UI's settings db with row id's own settings read through over, then as saved.
local function readThrough(db, id, over)
    local cfg = setmetatable(over, { __index = db.resources[id] })
    return setmetatable({ resources = setmetatable({ [id] = cfg }, { __index = db.resources }) }, { __index = db })
end

-- Wraps the layout. start() runs before a layout of all rows. host(id) gives the frame to hang the rows on and its room
-- above and below, in its units, or nil to leave them on Daylight UI's; and, for a row PenUltimate UI places itself, the
-- settings that row is laid out with in place of its own. raise(row, takes) runs after each row hung there, with the room it takes above, nil for a row PenUltimate UI places.
-- laid() runs after all of them, drawn(row) each time Daylight UI has written a row's amount, and left(row) after a row laid
-- out on Daylight UI's own frame. True when the wraps are in.
function Daylight.Resources.Wrap(start, host, raise, laid, drawn, left)
    local Res = resourceParts()
    if not Res then return false end
    local Rs = Daylight.Resources
    local one = call(ns.me.Wrap, Res, "LayoutRow", function(original, r, db, stack, ...)
        local cfg = db.resources and db.resources[r.id]
        local frame, head, foot, over
        if type(cfg) == "table" and Res.AnchorOf(cfg, db) == "player" then frame, head, foot, over = host(r.id) end
        if not frame then
            original(r, db, stack, ...)
            return left(r)
        end
        local player, tab, was = r.player, frame.tab, frame.foot
        local before = stack["player:above"] or 0
        r.player, frame.foot = frame, foot
        frame.tab = head > 0 and { IsShown = function() return true end, GetHeight = function() return head end } or nil
        local ok, err = xpcall(original, keep, r, over and readThrough(db, r.id, over) or db, over and {} or stack, ...)
        r.player, frame.tab, frame.foot = player, tab, was
        if not ok then error(err, 0) end
        if over then
            r.cfg = cfg
            return raise(r)
        end
        Rs.up = stack["player:above"] or 0
        raise(r, Rs.up - before)
    end)
    local all = one and call(ns.me.Wrap, Res, "Layout", function(original, ...)
        Rs.up, Rs.down = 0, 0
        start()
        original(...)
        laid()
    end)
    local each = all and call(ns.me.Wrap, Res, "Update", function(original, r, ...)
        original(r, ...)
        drawn(r)
    end)
    return each ~= nil and each ~= false
end

-- A pip's Daylight UI shell shown or hidden. Its bar and the bar's empty part stay.
function Daylight.Resources.Shell(pip, shown)
    local S = styleOf()
    local s = S and S.GetShell(pip)
    if fn(s, "SetAlpha") then s:SetAlpha(shown and 1 or 0) end
end

-- Cuts texture over, on a frame of the pip, as its bar's fill is cut. lean: how far the fill's moving end leans, in units
-- (0: upright), and over's with it.
function Daylight.Resources.Cut(pip, over, lean)
    local S = styleOf()
    if not (S and fn(S, "ClipLike") and fn(S, "FollowFill") and fn(S, "AngleFill")) then return end
    call(S.ClipLike, over, pip.bar:GetStatusBarTexture())
    call(S.FollowFill, pip.bar, over)
    call(S.AngleFill, pip.bar, lean > 0 and "right" or nil, lean, false)
end

-- Row id's fade in Daylight UI's settings: its table and its path, and whether the row fades by it: its own switch, or a
-- fade group it is in (Resources.lua FadesAlone).
function Daylight.Resources.Fade(id)
    local db = resourceParts() and unitFrames().db
    local cfg = db and type(db.resources) == "table" and db.resources[id]
    local path = "resources." .. id .. ".fade"
    if type(cfg) ~= "table" then return {}, path, false end
    return type(cfg.fade) == "table" and cfg.fade or {}, path, cfg.ownFade == true or Daylight.FadeGroupName(path, "UnitFrames") ~= nil,
        cfg.ownFade == true
end

-- Lays every row out again with Daylight UI's settings, once out of a fight.
function Daylight.Resources.Relayout()
    local Res = resourceParts()
    if Res then Daylight.AfterCombat(function() Daylight.Run(Res.Layout) end, "resources") end
end
end

-- == A sample row (the Settings Preview) ==
--
-- Daylight UI makes its row for rogues and druids alone, and that row is live. A preview draws a
-- private one of the same parts with the player's settings, placed as Combo.Layout places the live
-- row (Combo.lua 109-194) and colored by Daylight UI's own Gradients.PaintCombo. Its pips have no
-- Daylight UI shell: PenUltimate UI's look hides the shell, and making one reads the live player's class.

-- Daylight UI's Combo table, its settings and the unit frames module, whatever the class, or nil.
local function comboSetup()
    if Daylight.Retail() then return nil end   -- the points are on you there (Combo.lua Create)
    local mod = unitFrames()
    local C = mod and mod.ns.Combo
    local cfg = mod and type(mod.db) == "table" and mod.db.combo
    if fn(C, "Height") and type(cfg) == "table" and styleOf() and fn(DUI.Style, "BarFile") and fn(DUI.Gradients, "PaintCombo") then
        return C, cfg, mod
    end
    return nil
end

-- Whether combo settings cfg are on: true only for a plain true.
local function comboOn(cfg)
    local v = cfg.enabled
    return not isSecret(v) and v == true
end

-- == The icons on a unit frame (internal; docs/tasks/frame-icons.yaml) ==
--
-- Raid marker, leader crown, role, PvP flag, ready check, summon and rez, on a plain host frame that stands for one of
-- Daylight UI's frames. Its UnitFrames module reads, times and fades the ready check, summon and rez (internal ns.UF UpdateReady,
-- UpdateSummon, UpdateRez), places every icon (PlaceSpot) and gives the raid marker's art (MARKER_SHEET, MARKER_ROWS,
-- MARKER_COLS). The others wear the cut-out art (Media.ICONS), and ease on ns.Passage.
Daylight.UnitIcons = {
    FIELD = { marker = "marker", leader = "leaderIcon", role = "roleIcon", pvp = "pvpIcon", ready = "readyIcon",
        summon = "summonIcon", rez = "rezIcon" },
    SUBLEVEL = { marker = 0, pvp = 0, leader = 2, role = 2, ready = 3, summon = 3, rez = 3 },
    ROLE = { TANK = "tank", HEALER = "healer", DAMAGER = "damage" },
    SIDE = { Horde = "pvpHorde", Alliance = "pvpAlliance" },

    -- Daylight UI's update, the field it leaves the state in, and the art of each state.
    TIMED = {
        ready = { "UpdateReady", "readyStatus", { ready = "ready", notready = "notready", waiting = "waiting" } },
        summon = { "UpdateSummon", "summonStatus", { "summonWaiting", "summonYes", "summonNo" } },
        rez = { "UpdateRez", "rezStatus", { cast = "rezCast", offer = "rezOffer" } },
    },
}

-- The builder, kept once it is there: every tile asks for it several times a draw.
function Daylight.UnitIcons.Builder()
    local U = Daylight.UnitIcons
    if U.builder then return U.builder end
    local get = fn(DUI, "GetModule")
    local mod = get and call(get, DUI, "UnitFrames")
    local UF = type(mod) == "table" and type(mod.ns) == "table" and mod.ns.UF
    U.builder = type(UF) == "table" and UF or nil
    return U.builder
end

-- The raid markers' file, or nil.
function Daylight.UnitIcons.MarkerFile()
    local UF = Daylight.UnitIcons.Builder()
    return UF and UF.MARKER_SHEET or nil
end

-- Gives icon t the art key, or its own again at another size.
function Daylight.UnitIcons.Wear(t, key)
    t.art = key or t.art
    if not t.art then return end
    ns.Render.SetStatusIcon(t, t.art, t:GetWidth() / ns.Geometry.Px(t:GetParent(), 1))
    ns.Render.Paint(t, ns.Style.TINT_WHITE)
end

-- Gives host the icons of kinds, hidden. False while Daylight UI's builder is not there.
function Daylight.UnitIcons.Make(host, kinds)
    local U = Daylight.UnitIcons
    if not U.Builder() then return false end
    host.spec = {}
    for _, kind in ipairs(kinds) do
        local t = ns.Render.Icon(host)
        ns.Render.WholeIcon(t)
        t:SetDrawLayer("OVERLAY", U.SUBLEVEL[kind])
        if kind == "marker" then t:SetTexture(U.MarkerFile()) end
        t:Hide()
        host[U.FIELD[kind]] = t
    end
    return true
end

-- Puts host's icon kind at a Daylight UI spot of host.health, or outside host, padX and padY in and moved x and y, all in units.
function Daylight.UnitIcons.Place(host, kind, spot, padX, padY, x, y)
    local UF = Daylight.UnitIcons.Builder()
    if UF then call(fn(UF, "PlaceSpot"), host[Daylight.UnitIcons.FIELD[kind]], host, host.health, spot, padX, padY, x, y) end
end

-- Whether the client plainly says ask(unit) is true.
function Daylight.UnitIcons.Says(ask, unit)
    if type(ask) ~= "function" or type(unit) ~= "string" then return false end
    local v = ask(unit)
    if secret(v) then return false end
    return v == true
end

-- What the client plainly answers to ask(unit), or nil.
function Daylight.UnitIcons.Told(ask, unit)
    if type(ask) ~= "function" or type(unit) ~= "string" then return nil end
    local v = ask(unit)
    if secret(v) then return nil end
    return v
end

-- Shows or hides icon t, easing while animate.
function Daylight.UnitIcons.Flag(t, on, animate)
    if t.pinOn == on then return on end
    t.pinOn = on
    if animate then
        ns.Passage.Frame(t, on)
    else
        ns.Passage.End(t)
        t:SetShown(on)
    end
    return on
end

-- Puts the raid marker of unit u, or marker index, in t. Answers whether there is one: a hidden index goes whole to the client,
-- whose call fails when the unit has none.
function Daylight.UnitIcons.Marked(UF, t, u, index)
    if type(u) == "string" and type(index) == "nil" then index = GetRaidTargetIndex(u) end
    if secret(index) then return (pcall(t.SetSpriteSheetCell, t, index, UF.MARKER_ROWS, UF.MARKER_COLS)) end
    if type(index) ~= "number" then return false end
    t:SetSpriteSheetCell(index, UF.MARKER_ROWS, UF.MARKER_COLS)
    return true
end

-- Draws host's icon kind from its unit (host.unitToken) or from sample { marker, leader, role, pvp, faction, ready, summon, rez }.
-- The switches are host's show fields, hideLeaderFight, roleHideDamage and roleHideFight. A sample stands at once. Answers whether it shows.
function Daylight.UnitIcons.Draw(host, kind, sample)
    local U, UF = Daylight.UnitIcons, Daylight.UnitIcons.Builder()
    local t, u, animate = host[U.FIELD[kind]], host.unitToken, not sample
    if not (UF and t) then return false end
    if kind == "marker" then
        local on = host.showMarker and (not sample or type(sample.marker) == "number")
        return U.Flag(t, on and U.Marked(UF, t, not sample and u or nil, sample and sample.marker) or false, animate)
    elseif kind == "leader" then
        local on
        if sample then on = sample.leader == true else on = U.Says(UnitIsGroupLeader, u) end
        U.Wear(t, "leader")
        return U.Flag(t, host.showLeader and on and not (host.hideLeaderFight and UF.fighting == true) or false, animate)
    elseif kind == "pvp" then
        local on, side
        if sample then on, side = sample.pvp == true, sample.faction else on, side = U.Says(UnitIsPVP, u), U.Told(UnitFactionGroup, u) end
        if not (on and host.showPvP) then return U.Flag(t, false, animate) end
        U.Wear(t, type(side) == "string" and U.SIDE[side] or "pvp")
        return U.Flag(t, true, animate)
    elseif kind == "role" then
        local role
        if sample then role = sample.role else role = U.Told(UnitGroupRolesAssigned, u) end
        local art = type(role) == "string" and U.ROLE[role]
        if not (art and host.showRole) or host.roleHideDamage and role == "DAMAGER" or host.roleHideFight and UF.fighting == true then
            return U.Flag(t, false, animate)
        end
        U.Wear(t, art)
        return U.Flag(t, true, animate)
    end
    local update, field, art = unpack(U.TIMED[kind])
    U.Unpainted(t, fn(UF, update), host, sample, animate)
    U.Wear(t, art[host[field]])
    return t:IsShown() == true
end

-- Runs f(...) while Daylight UI's palette leaves t alone: it would keep t and paint it again when a color changes.
function Daylight.UnitIcons.Unpainted(t, f, ...)
    local P = DUI.Palette
    local paint = fn(P, "Paint")
    if paint then
        P.Paint = function(obj, ...)
            if obj ~= t then return paint(obj, ...) end
        end
    end
    call(f, ...)
    if paint then P.Paint = paint end
end

-- The seconds Daylight UI keeps the answers up after a ready check ends.
function Daylight.UnitIcons.ReadyHold()
    local UF = Daylight.UnitIcons.Builder()
    return UF and type(UF.READY_HOLD) == "number" and UF.READY_HOLD or 0
end

-- Whether Daylight UI's own combo points are on.
function Daylight.Combo.Enabled()
    local _, cfg = comboSetup()
    return cfg ~= nil and comboOn(cfg)
end

-- Where the attach setting puts the live row: "free", "player" or "target" (Combo.lua 109-114).
function Daylight.Combo.Place()
    local _, cfg, mod = comboSetup()
    if not cfg then return nil end
    local frames = mod.ns.frames
    if cfg.anchor == "free" then return "free" end
    return cfg.anchor == "player" and type(frames) == "table" and frames.player and "player" or "target"
end

-- The media slot of Daylight UI's combo points (internal UF.MEDIA), or nil.
function Daylight.Combo.Slot(mod)
    local media = type(mod.ns.UF) == "table" and mod.ns.UF.MEDIA
    return type(media) == "table" and type(media.combo) == "table" and media.combo.bar or nil
end

-- The texture its pips are filled with, or nil.
function Daylight.Combo.File()
    local C, _, mod = comboSetup()
    return C and call(DUI.Style.BarFile, nil, Daylight.Combo.Slot(mod)) or nil
end

-- A private row beside frame host with n points lit, or nil: it hears no event and has no holder.
function Daylight.Combo.SampleRow(host, n)
    local C, _, mod = comboSetup()
    if not C then return nil end
    local slot = Daylight.Combo.Slot(mod)
    local most = type(C.MAX) == "number" and C.MAX or 5
    local row = CreateFrame("Frame", nil, host:GetParent())
    row.pips, row.slot = {}, slot

    -- Plain bars: Style.Bar keeps every bar it makes and gives it a new texture at each style change.

    local function plain(pip)
        local bar = CreateFrame("StatusBar", nil, pip)
        bar:SetStatusBarTexture(call(DUI.Style.BarFile, nil, slot))
        return bar
    end
    for i = 1, most do
        local pip = CreateFrame("Frame", nil, row)
        pip.bar, pip.full = plain(pip), plain(pip)
        pip.bar:SetMinMaxValues(i - 1, i)
        pip.full:SetMinMaxValues(most - 1, most)
        pip.bar:SetValue(n)
        pip.full:SetValue(n)
        pip.full:SetAllPoints(pip.bar)
        pip.full:SetFrameLevel(pip.bar:GetFrameLevel() + 1)
        row.pips[i] = pip
    end
    return row
end

-- Places and colors sample row by frame host as the live row at at ("target" or "player"). head and
-- foot: the host's own room above and below it, in the row's units. class: the token the class color
-- mode reads. Returns the row's room above and below, or nil when it could not be drawn.
function Daylight.Combo.SampleLayout(row, host, at, head, foot, class)
    local C, cfg = comboSetup()
    if not C then return nil end
    local most = #row.pips
    local Snap, px = DUI.Pixel.Snap, DUI.Pixel.Px(row, 1)
    local tall = call(C.Height, cfg)
    if type(tall) ~= "number" then return nil end
    local gap = Snap(row, cfg.gap or C.GAP)
    local wide = cfg.size
    if cfg.stretch then wide = math.max(4, math.floor((host:GetWidth() - 16 - (most - 1) * gap) / most)) end
    local w, h = math.max(px, Snap(row, wide)), math.max(px, Snap(row, tall))

    -- The row starts 8 in from the host's inner end: the target's left, the player's right.

    local inner, outer, dir = "LEFT", "RIGHT", 1
    if at == "player" then inner, outer, dir = "RIGHT", "LEFT", -1 end
    local side, x = inner, dir * 8
    if not cfg.stretch and cfg.align == "center" then
        side, x = "", 0
    elseif not cfg.stretch and cfg.align ~= nil and cfg.align ~= "inner" then
        side, x = outer, -dir * 8
    end
    local above = cfg.side == "above"
    local y = above and 4 + head or -4 - foot
    row:ClearAllPoints()
    row:SetSize(most * (w + gap) - gap, h)
    row:SetPoint((above and "BOTTOM" or "TOP") .. side, host, (above and "TOP" or "BOTTOM") .. side,
        x + (cfg.x or 0), y + Daylight.Combo.Clear(cfg).y)
    for i, pip in ipairs(row.pips) do
        pip:ClearAllPoints()
        pip:SetPoint("TOPLEFT", row, "TOPLEFT", (i - 1) * (w + gap), 0)
        pip:SetSize(w, h)
        for _, bar in ipairs({ pip.bar, pip.full }) do bar:GetStatusBarTexture():SetTexture(call(DUI.Style.BarFile, nil, row.slot)) end
    end

    -- PaintCombo's class mode asks the live player, so the class color goes in as a picked one.

    local colors = cfg
    if cfg.colorMode == "class" then
        local raw = fn(DUI.Style, "RawClassColor")
        local r, g, b
        if raw then r, g, b = call(raw, class) end
        colors = setmetatable({ colorMode = "color", color = r and { r, g, b } or nil }, { __index = cfg })
    end
    if not Daylight.Run(DUI.Gradients.PaintCombo, row.pips, colors) then return nil end
    return comboRoom(C, cfg)
end

-- Where Daylight UI's last layout put the row: "target", "player", "free", or nil.
function Daylight.Combo.At()
    local row = comboParts()
    return row and row.at or nil
end

-- The free row's holder (Combo.lua 75-86), or nil.
function Daylight.Combo.Holder()
    local row = comboParts()
    local h = row and row.holder
    return type(h) == "table" and fn(h, "SetShown") and h or nil
end

-- The free row's holder shown or hidden with PenUltimate UI's target frame, while Daylight UI wants
-- it (holder.want, Combo.lua 118).
function Daylight.Combo.Follow(shown)
    local h = Daylight.Combo.Holder()
    if h then h:SetShown(h.want == true and shown == true) end
end

-- Frame h taken out of the pieces of Daylight UI's unit frame (taken true), or put back (internal
-- ns.frames[unit].pieces, Units.lua 1186-1198, 1375-1380). That list feeds the frame's fade area,
-- its mouseover and its range repaint (Units.lua 1219-1236, UnitFrames.lua 6619-6624), so while h
-- is out PenUltimate UI's frame is its one fade and range owner. True when h is where asked.
function Daylight.AdoptPiece(unit, h, taken)
    local mod = unitFrames()
    local frames = mod and type(mod.ns.frames) == "table" and mod.ns.frames
    local list = frames and type(frames[unit]) == "table" and frames[unit].pieces
    if not (h and type(list) == "table") then return false end
    local at
    for i = 2, #list do
        if list[i] == h then at = i break end
    end
    if taken and at then table.remove(list, at) end
    if not taken and not at then list[#list + 1] = h end
    return true
end

-- Frame h at alpha 1, then the fade area of Daylight UI's unit frame it is a piece of painted again
-- (internal DUI.Fade.Repaint).
function Daylight.FadeBackTo(unit, h)
    if not h then return end
    h:SetAlpha(1)
    local F = type(DUI.Fade) == "table" and DUI.Fade or nil
    if fn(F, "Repaint") then call(F.Repaint, "UnitFrames." .. unit) end
end

-- The free row's holder out of Daylight UI's target, or back in it.
function Daylight.Combo.Adopt(taken) return Daylight.AdoptPiece("target", Daylight.Combo.Holder(), taken) end

-- The free row's holder on the layer the player picked for it, else on frame's, Daylight UI's
-- target when nil (internal ns.Layers.Saved, ns.StrataOf; Layers.lua 498-503, Units.lua 381-396).
-- Daylight UI's own pass reaches only its target's pieces, which the holder leaves (Adopt).
function Daylight.Combo.Stratify(frame)
    local row, _, mod = comboParts()
    local h = Daylight.Combo.Holder()
    local Ly = mod and mod.ns.Layers
    if not (h and fn(Ly, "Saved") and fn(mod.ns, "StrataOf")) then return end
    local s = call(Ly.Saved, "target", "combo")
    h:SetFrameStrata(mod.ns.StrataOf({ strata = s and s.layer }, (frame or row.target):GetFrameStrata()))
end

-- The holder's fade given back to Daylight UI's target, whose pieces it is among.
function Daylight.Combo.FadeBack() Daylight.FadeBackTo("target", Daylight.Combo.Holder()) end

-- The full-row color Daylight UI last painted on a pip's full bar (Gradients.lua 656), or nil.
function Daylight.Combo.FullColor(pip)
    local full = type(pip) == "table" and pip.full
    if not fn(full, "GetStatusBarColor") then return nil end
    local r, g, b = full:GetStatusBarColor()
    for _, v in ipairs({ r, g, b }) do
        if type(v) ~= "number" or isSecret(v) then return nil end
    end
    return { r, g, b }
end

-- Daylight UI's shell on a pip shown (alpha 1) or hidden (0), and its bar's empty part.
function Daylight.Combo.Native(pip, shown)
    local S = styleOf()
    if not S then return end
    local s = S.GetShell(pip)
    if fn(s, "SetAlpha") then s:SetAlpha(shown and 1 or 0) end
    local back = S.BarBack(pip.bar)
    if fn(back, "SetShown") then back:SetShown(shown) end
end

-- A pip's ends made square (Style.Slant with no cut). Daylight UI's next layout gives the
-- player's ends back.
function Daylight.Combo.Square(pip)
    local S = styleOf()
    if S then call(S.Slant, pip, nil, 0) end
end

-- The pip's fill color as Daylight UI last painted it (pip.color, Gradients.lua 648, 651), or nil.
function Daylight.Combo.PipColor(pip)
    local c = type(pip) == "table" and pip.color
    if type(c) ~= "table" then return nil end
    for i = 1, 3 do
        if type(c[i]) ~= "number" or isSecret(c[i]) then return nil end
    end
    return { c[1], c[2], c[3] }
end

-- == The druid bars' place and sample (internal: UnitFrames DruidBars Rows, Holder, Layout, POWERS, state, OVER,
-- OVER_WIDTH, PILL_WIDTH, PILL_GAP; FormModel PredictRage, PredictEnergy; ns.UF OwnShell; ns.Layers Saved, ns.StrataOf;
-- ns.frames.player.pieces; Movers "unitframes.druidBars"; core Style.Text, SetTextSize, SetTextFont, InkText, CropIcon,
-- Pixel.Px, Health.Number, Widgets.Round, Tint, Win.MASK; docs/tasks/druid-bars-finish.yaml) ==

do
local DB = Daylight.DruidBars
DB.MOVER = "unitframes.druidBars"

local ROOT = "druid."

-- Daylight UI's druid bars, their settings and the unit frames' namespace, or nil.
local function druidParts()
    local B, mod = druidBars(), unitFrames()
    local cfg = B and mod and type(mod.db) == "table" and mod.db.druid
    if type(cfg) ~= "table" then return nil end
    return B, cfg, mod.ns
end

-- Whether the player has the bars on in Daylight UI.
function DB.On() return Daylight.Setting("UnitFrames", ROOT .. "enabled") == true end

local function layoutOf(cfg)
    return (cfg.layout == "over" or cfg.layout == "pills") and cfg.layout or "under"
end

local function gapOf(cfg) return math.max(0, tonumber(cfg.spacing) or 2) end

-- The rows' own width, nil while it is automatic (0).
local function widthOf(cfg)
    local w = tonumber(cfg.width) or 0
    return w > 0 and w or nil
end

-- The layout ("under", "over" or "pills"), whether the stack is attached to the player frame, the gap between two
-- rows, and the width picked for them (widthOf). Nil while unavailable.
function DB.Placing()
    local _, cfg = druidParts()
    if not cfg then return nil end
    return layoutOf(cfg), cfg.attach ~= false, gapOf(cfg), widthOf(cfg)
end

local homes = setmetatable({}, { __mode = "k" })    -- the stack's mover -> Daylight UI's own default for it

-- f() answers where a detached stack stands that the player never moved, as a mover's default: { point, frame, its
-- point, x, y }. Daylight UI's own place stands while f answers nil, and with no f (internal Movers.Get(key).default,
-- read by Movers.Apply).
function DB.FirstPlace(f)
    local M = movers()
    local e = fn(M, "Get") and M.Get(DB.MOVER)
    local home = type(e) == "table" and (homes[e] or e.default)
    if type(home) ~= "table" then return end
    homes[e] = home
    e.default = f and function() return f() or home end or home
end

-- Puts a detached stack on its saved place, else its first (internal Movers.Apply, which waits for a fight's end).
function DB.Place() call(fn(movers(), "Apply"), DB.MOVER) end

-- The frame the rows are in, and what a moved stack hangs from.
function DB.Holder()
    local B = druidBars()
    local h = B and call(B.Holder)
    return fn(h, "SetScale") and h or nil
end

-- Lays the stack out from its settings as Daylight UI does on a setting change (Bars.Layout): scale, place, level, rows.
function DB.Relay()
    local B, cfg = druidParts()
    if fn(B, "Layout") then call(B.Layout, cfg) end
end

-- The stack taken out of Daylight UI's player pieces, or put back (Units.lua 1196), so one frame fades it at a time.
function DB.Adopt(taken) return Daylight.AdoptPiece("player", DB.Holder(), taken) end

-- The stack on the layer the player picked for it, else on frame's, Daylight UI's player when nil.
function DB.Stratify(frame)
    local _, _, n = druidParts()
    local h, home = DB.Holder(), n and type(n.frames) == "table" and n.frames.player
    local under = frame or home
    if not (h and under and type(n.Layers) == "table" and fn(n.Layers, "Saved") and fn(n, "StrataOf")) then return end
    local s = call(n.Layers.Saved, "player", "druid")
    local want = n.StrataOf({ strata = s and s.layer }, under:GetFrameStrata())
    if h:GetFrameStrata() ~= want then h:SetFrameStrata(want) end
end

-- Whether the player picked the stack's level in Daylight UI's Layers.
function DB.LevelPicked()
    local h = DB.Holder()
    return h ~= nil and h.layerOwn == true
end

-- Notes how far each frame of the stack stands over its parent (UF.NoteLevels). Daylight UI notes each once, before it
-- first moves the holder, and keeps to it ever after, so this runs before PenUltimate UI moves a row.
function DB.NoteLevels()
    local _, _, n = druidParts()
    local h = DB.Holder()
    if h and type(n.UF) == "table" and fn(n.UF, "NoteLevels") then call(n.UF.NoteLevels, h) end
end

-- Row r's level as Daylight UI has it, from that note (r.levelOffset), or nil.
function DB.OwnLevel(r)
    local h = DB.Holder()
    return h and type(r.levelOffset) == "number" and h:GetFrameLevel() + r.levelOffset or nil
end

-- Gives a row's shell and fills square ends (Style.Slant, Style.AngleFill). Daylight UI's next layout angles them again.
-- Whether it ran.
function DB.Square(r)
    local S = type(DUI) == "table" and DUI.Style
    if not (fn(S, "Slant") and fn(S, "AngleFill")) then return false end
    call(S.Slant, r, nil, 0)
    call(S.AngleFill, r.bar, nil, 0)
    call(S.AngleFill, r.faint, nil, 0)
    return true
end

-- The width of Daylight UI's player frame, nil while it cannot be read, and whether its bars fill from the right
-- (f.growLeft): what the stack takes from it.
function DB.Home()
    local _, _, n = druidParts()
    local f = n and type(n.frames) == "table" and n.frames.player
    local w = f and f:GetWidth()
    return not isSecret(w) and type(w) == "number" and w > 0 and w or nil, f and f.growLeft == true or false
end

-- The stack's fade given back to Daylight UI's player.
function DB.FadeBack() Daylight.FadeBackTo("player", DB.Holder()) end

-- How opaque Daylight UI draws the faint part: Furor's chance of rage, and the energy still to come back.
function DB.FaintAlpha()
    local _, cfg = druidParts()
    return cfg and tonumber(cfg.faintAlpha) or 0.3
end

-- Whether the bars' texts follow Daylight UI's General font: neither their own font nor the player frame's power
-- text's, which they follow, is picked (DruidBars.lua:28).
function DB.FollowsFont()
    return Daylight.Setting("UnitFrames", ROOT .. "media.font") == "general"
        and Daylight.Setting("UnitFrames", "player.media.powerFont") == "general"
end

-- Puts a font file on a text of Daylight UI's, kept through its repaints; nil gives its own back.
function DB.FontFile(fs, file)
    local S = type(DUI) == "table" and DUI.Style
    if type(fs) == "table" and fn(S, "SetTextFont") then call(S.SetTextFont, fs, file) end
end

-- Calls f with each text that shows a row's number: its own, and the secret Energy's (one for each value).
function DB.EachNumber(r, f)
    if type(r.value) == "table" then f(r.value) end
    for _, s in pairs(type(r.steps) == "table" and r.steps or {}) do
        if type(s) == "table" and type(s.text) == "table" then f(s.text) end
    end
end

-- The form icon's rim, or nil.
function DB.Rim(r) return fn(r.rim, "SetVertexColor") and r.rim or nil end

-- == The sample ==
--
-- Daylight UI makes one stack and drives it with the live druid. The Settings Preview draws stacks of its own, one for
-- each form, of the same parts, sizes and places at the player's settings, with the values given. Its rows carry no Daylight
-- UI shell or bar fill: PenUltimate UI's dressing hides both.

function DB.SampleAvailable()
    local B, _, n = druidParts()
    return B ~= nil and type(B.POWERS) == "table" and type(n.FormModel) == "table" and fn(n.FormModel, "PredictRage")
        and fn(n.FormModel, "PredictEnergy") and type(DUI.Widgets) == "table" and fn(DUI.Widgets, "Round")
        and fn(DUI.Health, "Number") and true or false
end

-- What Daylight UI knows of the player's druid: the forms learned, and Furor's rank as last read. Nil on another class.
function DB.Known()
    local B, cfg = druidParts()
    local s = B and type(B.state) == "table" and B.state or {}
    local rank = cfg and tonumber(cfg.furor) or tonumber(s.furor)
    return type(s.knows) == "table" and s.knows or {}, rank and math.max(0, math.min(5, rank)) or nil
end

local function sampleBar(row)
    local bar = CreateFrame("StatusBar", nil, row)
    bar:SetStatusBarTexture(ns.Media.WHITE)
    return bar
end

local function sampleRow(holder, font, p)
    local S, W = DUI.Style, DUI.Widgets
    local r = CreateFrame("Frame", nil, holder)
    r.power, r.sample = p, true
    r.bar, r.faint = sampleBar(r), sampleBar(r)
    r.faint:SetAllPoints(r.bar)
    r.over = CreateFrame("Frame", nil, r)
    r.over:SetAllPoints(r)
    r.over:SetFrameLevel(r.bar:GetFrameLevel() + 4)
    r.label, r.value = S.Text(r.over, S.SIZE.tiny, "LEFT", font), S.Text(r.over, S.SIZE.tiny, "RIGHT", font)
    r.label:SetPoint("LEFT", r.bar, "LEFT", 3, 0)
    r.value:SetPoint("RIGHT", r.bar, "RIGHT", -3, 0)

    -- The round form icon of the Form icons layout.

    r.icon = CreateFrame("Frame", nil, r)
    r.icon:SetPoint("RIGHT", r, "LEFT", -2, 0)
    r.disc = W.Round(r.icon, "BACKGROUND")
    r.disc:SetAllPoints(r.icon)
    r.iconTex = ns.Render.Solid(r.icon, "ARTWORK", 0)
    r.iconTex:SetPoint("TOPLEFT", r.icon, "TOPLEFT", 1, -1)
    r.iconTex:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", -1, 1)
    S.CropIcon(r.iconTex)
    ns.Render.CutTo(r.iconTex, r.icon, DUI.Win.MASK)
    r.rim = W.Round(r.icon, "OVERLAY", 0, true)
    r.rim:SetAllPoints(r.icon)
    local art = ns.Media.DRUID_MANA
    if p.spell then art = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(p.spell) end
    r.iconTex:SetTexture(not isSecret(art) and art or nil)
    return r
end

-- A number as Daylight UI writes a live power's (raw false) or a prediction's (raw).
local function write(fs, format, v, most, raw)
    local pct = most > 0 and v * 100 / most or 0
    local function n(x) return raw and ("%d"):format(x) or DUI.Health.Number(x) end
    if format == "percent" then fs:SetFormattedText("%.0f%%", pct)
    elseif format == "valuemax" then fs:SetFormattedText("%s / %s", n(v), n(most))
    elseif format == "both" then fs:SetFormattedText("%s | %.0f%%", n(v), pct)
    else fs:SetFormattedText("%s", n(v)) end
end

-- One row's bar, faint part and number for o (DrawSample), as Bars.Values gives a live row its own.
local function fill(M, r, cfg, o)
    local p = r.power
    local own = o.power[p.key]
    local value, most, faint, raw = own[1], own[2], nil, false
    if p.kind and p.kind ~= o.form then
        raw = true
        if p.key == "rage" then
            local x = call(M.PredictRage, o.rank, most)
            value, faint = x.guaranteed, x.possible > x.guaranteed and x.possible or nil
        else
            local x = call(M.PredictEnergy, { base = o.energy, accrued = o.seconds }, o.rank, 0, most)
            value, faint = x.value, x.gain < x.cap and x.cap > 0 and x.cap or nil
        end
    end
    r.bar:SetMinMaxValues(0, most)
    r.bar:SetValue(value)
    r.faint:SetMinMaxValues(0, most)
    r.faint:SetValue(faint or 0)
    r.faint:SetShown(faint ~= nil)
    r.value:SetShown(cfg.showText ~= false)
    if cfg.showText ~= false then write(r.value, cfg.textFormat, value, most, raw) end
end

local function wants(cfg, o, p)
    local show = { mana = cfg.showMana, rage = cfg.showRage, energy = cfg.showEnergy }
    local mine = (p.kind or "caster") == o.form
    return show[p.key] ~= false and (p.kind == nil or o.knows[p.kind] ~= false) and (not mine or cfg.showFormBar == true)
end

-- Draws the stack of one form on frame host for a player of class token. d: what an earlier draw made: holder, rows (each
-- as a live row, on: whether it shows). o: form ("caster", "cat" or "bear"), knows (the forms learned), rank (Furor's),
-- power (the amount and the most of mana, rage and energy, by key), energy and seconds (held on leaving Cat Form, and spent
-- outside it since), wide (a row's width where it is the player frame's), reverse and scale (the attached stack's: its bars fill from the right).
-- The rows hang from the holder's top, as a frame's bottom edge. Returns the holder's size in its units, nil when no row
-- shows or it cannot be drawn.
function DB.DrawSample(d, host, token, o)
    local B, cfg, n = druidParts()
    if not (B and DB.SampleAvailable()) then return nil end
    local S, Px, M = DUI.Style, DUI.Pixel.Px, n.FormModel
    local layout, attached = layoutOf(cfg), cfg.attach ~= false
    local hung = attached and layout == "under"
    local w, h
    local ok = Daylight.Privately(host, token, function()
        if not d.holder then
            local holder, rows = CreateFrame("Frame", nil, host), {}
            for i, p in ipairs(B.POWERS) do rows[i] = sampleRow(holder, B.FONT, p) end
            d.holder, d.rows = holder, rows
        end
        d.holder:SetScale(attached and o.scale or Daylight.Mover.Scale(DB.MOVER))
        local own = fn(n.UF, "OwnShell") and call(n.UF.OwnShell, cfg)
        local general = call(fn(DUI.DB, "General"))
        local edge = Px(d.holder, own and own.borderPx or math.max(1, math.floor((type(general) == "table" and general.borderPx or 2) / 2)))
        local tall, gap = math.max(3, tonumber(cfg.height) or 6) + 2 * edge, gapOf(cfg)
        local icon = layout == "pills" and math.max(8, tonumber(cfg.iconSize) or 16) or 0
        local wide = not hung and widthOf(cfg) or layout == "over" and B.OVER_WIDTH or layout == "pills" and B.PILL_WIDTH or o.wide
        local size = math.max(6, math.min(tonumber(cfg.textSize) or S.SIZE.tiny, tall + 4))
        local shown = {}
        for _, r in ipairs(d.rows) do
            r.on = wants(cfg, o, r.power)
            r:SetShown(r.on)
            if r.on then shown[#shown + 1] = r end
        end
        if #shown == 0 then return end
        for i, r in ipairs(shown) do
            local slot = cfg.growUp == true and not hung and #shown - i or i - 1
            r:ClearAllPoints()
            r:SetSize(wide, tall)
            if layout == "pills" then
                r:SetPoint("BOTTOMLEFT", d.holder, "BOTTOMLEFT", slot * (icon + 2 + wide + B.PILL_GAP) + icon + 2, math.max(0, (icon - tall) / 2))
                r.icon:SetSize(icon, icon)
            else
                r:SetPoint("TOP", d.holder, "TOP", 0, -slot * (tall + gap))
            end
            r.icon:SetShown(icon > 0)
            r.bar:ClearAllPoints()
            r.bar:SetPoint("TOPLEFT", r, "TOPLEFT", edge, -edge)
            r.bar:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -edge, edge)
            local reverse = hung and o.reverse == true or not hung and cfg.reverseFill == true
            r.bar:SetReverseFill(reverse)
            r.faint:SetReverseFill(reverse)
            S.InkText(r.label, "LABEL")
            S.InkText(r.value, "VALUE")
            DUI.Widgets.Tint(r.disc, S.BACKGROUND, 0.9)
            r.label:SetText(r.power.key == "mana" and (rawget(_G, "MANA") or DUI.L["Mana"]) or DUI.L[r.power.key == "rage" and "Bear" or "Cat"])
            r.label:SetShown(cfg.showLabel ~= false and layout ~= "pills")
            S.SetTextSize(r.label, size)
            S.SetTextSize(r.value, size)
            fill(M, r, cfg, o)
        end
        w, h = wide, #shown * tall + (#shown - 1) * gap
        if layout == "pills" then w, h = #shown * (icon + 2 + wide) + (#shown - 1) * B.PILL_GAP, math.max(icon, tall) end
        d.holder:SetSize(w, h)
    end)
    if not ok then return nil end
    return w, h
end
end

-- == Combo points on the target's nameplate (internal: Nameplates ns.Combo, Combo.row, Combo.gen,
-- ns.Body.ClipLeft; core Style.AngleFill, Style.BarBack; docs/tasks/p2-combo.yaml) ==
--
-- Daylight UI keeps one nameplate combo row and moves it onto the target's plate (Combo.lua
-- 222-272). PenUltimate UI follows its Place, Paint and LayoutRow with public me.Hook. The row hangs
-- off a restricted region, so its pips are never measured: their size is the one Daylight UI's
-- layout worked out and kept on the row (Combo.lua 162-163).

Daylight.PlateCombo = {}

local plateComboHooks = {}
local plateComboAfter

local function plateComboParts()
    local n = plateNs()
    local C = type(n) == "table" and n.Combo
    local B = type(n) == "table" and n.Body
    if not (fn(C, "Place") and fn(C, "Paint") and fn(C, "LayoutRow") and fn(B, "ClipLeft")) then return nil end
    return C, B
end

local function plateStyle()
    local S = type(DUI) == "table" and DUI.Style
    if fn(S, "AngleFill") and fn(S, "BarBack") then return S end
    return nil
end

local function platePipsOk(row)
    if not pipsOk(row) then return false end
    for _, pip in ipairs(row.pips) do
        local b = pip.body
        if not (type(b) == "table" and region(b.holder) and fn(pip.full, "GetStatusBarTexture")) then return false end
    end
    return true
end

-- Whether the nameplate row can be dressed, and why not.
function Daylight.PlateCombo.Available()
    local n = plateNs()
    if type(n) ~= "table" then return false, "Daylight UI's nameplates are off." end
    local C = plateComboParts()
    if not C then return false, "Daylight UI's nameplate combo points could not be found." end
    if C.row == nil then return false, "Only rogues and druids have combo points." end
    if not (platePipsOk(C.row) and plateStyle() and fn(ns.me, "Hook")) then
        return false, "Daylight UI's nameplate combo points could not be found."
    end
    return true
end

-- Daylight UI's nameplate combo row (row.pips, each { body, bar, full }), or nil.
function Daylight.PlateCombo.Row()
    local C = plateComboParts()
    local row = C and C.row
    if not platePipsOk(row) then return nil end
    return row
end

-- The plate the row sits on (row.plate, Combo.lua 211, 240), or nil.
function Daylight.PlateCombo.Plate(row)
    local p = type(row) == "table" and row.plate
    return type(p) == "table" and p or nil
end

-- A pip's width and height as Daylight UI's layout set them (row.pipW, row.pipH, Combo.lua
-- 162-163), in the row's units; nil before a layout or when either is not a plain number.
function Daylight.PlateCombo.Size(row)
    if type(row) ~= "table" then return nil end
    local w, h = row.pipW, row.pipH
    if isSecret(w) or isSecret(h) or type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then
        return nil
    end
    return w, h
end

-- The gap between pips Daylight UI's layout set on the row (row.pipGap, Combo.lua 162-163, 171),
-- in the row's units, or nil when it is not a plain number.
function Daylight.PlateCombo.PipGap(row)
    local g = type(row) == "table" and row.pipGap
    if isSecret(g) or type(g) ~= "number" then return nil end
    return g
end

-- The pip shape Daylight UI's layout last set on the row (row.pipW, pipH, pipGap, pipBorder,
-- pipSlant, pipScale, pipGen; Combo.lua 158-163). Its layout skips the pips while these stay the
-- same. Both run on every power event, so neither makes a table or a string.

local SHAPE = { "pipW", "pipH", "pipGap", "pipBorder", "pipSlant", "pipScale", "pipGen" }

local function shapeValue(row, i)
    local v = row[SHAPE[i]]
    if isSecret(v) then return nil end
    local t = type(v)
    if t ~= "number" and t ~= "string" then return nil end
    return v
end

-- The shape copied into out (out[1..7]): true, or false when any value is missing or not plain.
function Daylight.PlateCombo.Shape(row, out)
    if type(row) ~= "table" then return false end
    for i = 1, #SHAPE do
        local v = shapeValue(row, i)
        if v == nil then return false end
        out[i] = v
    end
    return true
end

-- Whether the row's shape is the one Shape copied into shape.
function Daylight.PlateCombo.SameShape(row, shape)
    if type(row) ~= "table" then return false end
    for i = 1, #SHAPE do
        local v = shapeValue(row, i)
        if v == nil or v ~= shape[i] then return false end
    end
    return true
end

local function forbidden(r)
    local f = type(r) == "table" and r.IsForbidden
    if type(f) ~= "function" then return false end
    local ok, no = Daylight.Guarded(f, r)
    return not ok or no == true
end

-- Whether the client refuses region r (IsForbidden, the one method a refused region answers).
-- nil is not refused.
Daylight.PlateCombo.Refused = forbidden

-- A bar's fill texture, asked only once the bar answers: nil when it has none.
local function fillOf(bar)
    local ok, fill = Daylight.Guarded(bar.GetStatusBarTexture, bar)
    if ok then return fill end
    return nil
end

-- Whether every region of a pip the look and its give-back reach answers: the pip, its bar and
-- full-row bar and both their fills, the border holder, the shell when there is one, and the
-- bar's empty part. Each is asked on its own; a missing optional one is skipped.
function Daylight.PlateCombo.Answers(pip)
    if type(pip) ~= "table" or type(pip.body) ~= "table" then return false end
    local bar, full, body = pip.bar, pip.full, pip.body
    if forbidden(pip) or forbidden(bar) or forbidden(full) then return false end
    if forbidden(body.holder) or forbidden(body.shell) then return false end
    if forbidden(fillOf(bar)) then return false end
    if full ~= nil and forbidden(fillOf(full)) then return false end
    local S = plateStyle()
    if S and forbidden(call(S.BarBack, bar)) then return false end
    return true
end

-- after(kind, ...) after each of Daylight UI's Combo.Place (countOnly), Combo.Paint (row) and
-- Combo.LayoutRow (row, plate), and after Combo.Leave (plate). Hooked once for the session; a later
-- call swaps after. True while the first three are hooked: without Leave the row only goes at once.
function Daylight.PlateCombo.Hook(after)
    plateComboAfter = after
    local C = plateComboParts()
    local me = ns.me
    if not (C and fn(me, "Hook")) then return false end
    local all = true
    for _, name in ipairs({ "Place", "Paint", "LayoutRow", "Leave" }) do
        if not plateComboHooks[name] and fn(C, name) then
            local h = call(me.Hook, C, name, function(...)
                if plateComboAfter then plateComboAfter(name, ...) end
            end)
            plateComboHooks[name] = type(h) == "table" and h or nil
        end
        if not plateComboHooks[name] and name ~= "Leave" then all = false end
    end
    return all
end

-- Whether the row's plate going away is followed (Combo.Leave).
function Daylight.PlateCombo.HearsLeave() return plateComboHooks.Leave ~= nil end

-- The bars of a pip whose values say how full it is: its own, the full-row one and retail's ready one.
do
local PIP_BARS = { "bar", "full", "ready" }

-- What the row's bars show, into out: pip after pip, one value a bar. They may be secret and are only kept.
function Daylight.PlateCombo.Values(row, out)
    local n = 0
    for _, pip in ipairs(row.pips) do
        for _, k in ipairs(PIP_BARS) do
            n = n + 1
            out[n] = pip[k] and pip[k]:GetValue()
        end
    end
end

-- A second row like Daylight UI's, which hears no event and is on no plate, or nil.
function Daylight.PlateCombo.Twin()
    local C = plateComboParts()
    local twin = C and call(C.NewRow, UIParent)
    return platePipsOk(twin) and twin or nil
end

-- Twin put on plate p as Daylight UI puts the row (Combo.Place), with row's pips, colors and pip size, and values as Values
-- gave them. True when that ran.
function Daylight.PlateCombo.Match(twin, row, p, values)
    local C = plateComboParts()
    if not C then return false end
    if #twin.pips ~= #row.pips then call(C.Count, twin, #row.pips) end
    if #twin.pips ~= #row.pips then return false end
    twin.charged = row.charged
    twin.pipW, twin.pipH = twin.pipW or row.pipW, row.pipH
    twin:SetParent(p)
    twin:SetFrameLevel(p.hp:GetFrameLevel() + 2)
    if DUI.SafeReturn(C.Paint, twin) ~= true then return false end
    local n = 0
    for _, pip in ipairs(twin.pips) do
        for _, k in ipairs(PIP_BARS) do
            n = n + 1
            if pip[k] then pip[k]:SetValue(values[n]) end
        end
    end
    return true
end
end

-- Daylight UI's large solid mask image (Style.lua MASK_SOLID): the client blurs a stretched mask's
-- edge by half a texel, which shows with a small image.
function Daylight.SolidMask()
    local S = plateStyle()
    return S and S.MASK_SOLID or ns.Media.WHITE
end

-- A pip's own border shown (alpha 1) or hidden (0), its see-through shell when it has one
-- (Body.lua 406-430), and its bar's empty part.
function Daylight.PlateCombo.Native(pip, shown)
    local S = plateStyle()
    local b = pip.body
    b.holder:SetAlpha(shown and 1 or 0)
    if region(b.shell) then b.shell:SetAlpha(shown and 1 or 0) end
    local back = S and S.BarBack(pip.bar)
    if fn(back, "SetShown") then back:SetShown(shown) end
end

-- The moving ends of a pip's fills cut to a lean of cut units, the bottom to the left, as Body.FitBar
-- and Combo.LayoutRow set them (Body.lua 595-619), and their fixed ends left to PenUltimate UI's masks
-- (Render.ComboPaint). 0: square.
function Daylight.PlateCombo.Square(pip, cut)
    local _, B = plateComboParts()
    local S = plateStyle()
    if not (B and S) then return end
    for _, bar in ipairs({ pip.bar, pip.full }) do
        S.AngleFill(bar, cut > 0 and "right" or nil, cut, false)
        B.ClipLeft(bar, 0, false)
    end
end

-- Daylight UI's own share of the row's place on plate p, in units: the gap between the bar and the
-- row, the power bar's room under the bar included (Combo.lua layout), and whether the row stands
-- over the bar.
function Daylight.PlateCombo.Room(p)
    local C = plateComboParts()
    local above = Daylight.Plates.Setting("comboPosition") == "above"
    local gap = C and plain(C.GAP) or 0
    local N = plateNs()
    if above or not fn(N.Power, "Drop") then return gap, above end
    return gap + (plain(call(N.Power.Drop, p)) or 0), above
end

-- The row on plate p laid out w units wide by Daylight UI's own layout, then hung x units from the
-- left of region bar and y from its bottom (above: its top). That layout takes its width from the
-- bar it is handed, so it is handed a frame of PenUltimate UI's, never on the plate and free to measure.
-- True when it ran.
do
local stand
local standPlate = { ends = {} }
function Daylight.PlateCombo.Seat(row, p, bar, x, y, w, above)
    local C = plateComboParts()
    if not (C and region(bar)) then return false end
    stand = stand or CreateFrame("Frame", nil, UIParent)
    local share = plain(Daylight.Plates.Setting("comboWidth")) or 1
    stand:SetSize(w / math.max(share, 0.01), 1)
    local ends = type(p.ends) == "table" and p.ends or {}
    standPlate.hp, standPlate.ends.left, standPlate.ends.right = stand, ends.left, ends.right
    if DUI.SafeReturn(C.LayoutRow, row, standPlate) ~= true then return false end
    row:ClearAllPoints()
    if above then
        row:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", x, y)
    else
        row:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", x, -y)
    end
    return true
end
end

-- Daylight UI lays the pips out and paints them again, as after a style change: Combo.gen moved
-- on (Manager.lua 739), then Combo.Place. True when it ran.
function Daylight.PlateCombo.Relayout()
    local C = plateComboParts()
    if not C then return false end
    if type(C.gen) == "number" and not isSecret(C.gen) then C.gen = C.gen + 1 end
    local ok = DUI.SafeReturn(C.Place)
    return ok == true
end

-- == Tooltips (internal: the Tooltip module's shells; docs/tasks/p3-tooltips.yaml) ==
--
-- PenUltimate UI changes only the tooltips' border (D13): its color and opacity. The public "tooltip"
-- paint hands the Rich card's panel and pieces but not its shell (API.md 1192-1197), and Simple
-- has no paint at all, so every reach here is D12's third route: the Daylight UI version is one
-- whose tooltip code was read for this adapter, each table and function is checked first, and
-- each call runs under PenUltimate UI's own guard (Daylight.Windows.Guard). A failed check returns nil,
-- and the tooltip keeps Daylight UI's border. The shells (all Style.Shell, look "Tooltip"):
--   box       a skinned game tooltip's own (Tooltip.lua 210-283; Tip.Shell)
--   tab       a compare tooltip's "Equipped" tab (Tooltip.lua 289-306; Tip.HeaderShell)
--   card      the Rich card over a game tooltip, the fight's frame-only card too (Rich/Panel.lua
--             209-260, 1388-1398; RichPanel.Get(tip).shell)
--   pill      the fight's one-line unit card (Rich/Pill.lua 62-92; RichPill.frame.shell)
--   ghost     the fading copy of a Simple box and its tab (Ghost.lua 49-63, 183-200; TipGhost.Of)
-- Daylight UI's own settings previews (Rich/Sample.lua, Rich/Design.lua) are none of these: their
-- holders are plain frames, never a GameTooltip.

Daylight.Tooltips = {}
local Tips = Daylight.Tooltips

-- Whether the tooltips may be dressed now.
function Tips.Checked() return Daylight.Fit.Ok("tooltips") end

-- Whether Daylight UI's shell code can be called, for a tooltip given back too.
function Tips.Readable() return Daylight.Fit.There("tooltips") end

-- The Tooltip module's namespace (GetModule("Tooltip").ns, Module.lua 1-26) with the tables this
-- adapter reads, or nil: Tooltip (Tooltip.lua 18-19, LOOK 87), RichPanel (Rich/Panel.lua 23), RichPill
-- (Rich/Pill.lua 15), TipGhost (Ghost.lua 16). Read once and
-- kept until Tips.Forget, while the fit check holds; Daylight UI makes it once, at load.
local tipCache

local function tipNs()
    if not Tips.Checked() then return nil end
    if tipCache then return tipCache end
    local t = windowModule("Tooltip")
    if not t then return nil end
    tipCache = t
    return t
end

-- Reads the Tooltip module's namespace afresh at the next ask.
function Tips.Forget() tipCache = nil end

-- The core's Style (Style.lua) with the calls this adapter makes, or nil.
local function shellStyle()
    local S = type(DUI) == "table" and DUI.Style
    if not (fn(S, "Shells") and fn(S, "PaintShellColors")) then return nil end
    return S
end

-- Whether PrettyTooltip draws the tooltips (PrettyAside.Draws, PrettyAside.lua 33-40): the
-- Tooltip module then stands down (Module.lua 5-7, 23) and draws no shell of its own.
local function pretty()
    local PA = type(DUI) == "table" and DUI.PrettyAside
    local draws = fn(PA, "Draws")
    if not draws then return false end
    local ok, v = guard(draws)
    return not ok or v == true
end

function Tips.Available() return tipNs() ~= nil and shellStyle() ~= nil and not pretty() end

local function call1(t, name, ...)
    local f = fn(t, name)
    if not f then return nil end
    local ok, v = guard(f, ...)
    if ok then return v end
    return nil
end

local function frameOf(v) return type(v) == "table" and fn(v, "GetParent") ~= nil and v or nil end

-- Whether frame f is a game tooltip (a GameTooltip widget).
function Tips.IsTooltip(f)
    if not fn(f, "GetObjectType") then return false end
    local ok, what = guard(f.GetObjectType, f)
    return ok and what == "GameTooltip"
end

-- Whether frame f is forbidden, or its state cannot be read.
function Tips.Forbidden(f)
    local is = fn(f, "IsForbidden")
    if not is then return false end
    local ok, v = guard(is, f)
    return not ok or v == true
end

-- A shell's kind (above) and its base: the game tooltip it dresses, or for a ghost the ghost's
-- box. The third result is true for a tab (the tooltip's or the ghost's). nil for any other shell.
-- t: the Tooltip module's namespace.
function Tips.KindIn(t, s)
    local o = type(s) == "table" and rawget(s, "opts")
    if type(o) ~= "table" or o.look ~= t.Tooltip.LOOK or not frameOf(s) then return nil end
    local ok, owner = guard(s.GetParent, s)
    if not (ok and frameOf(owner)) then return nil end
    local Tip = t.Tooltip
    if call1(Tip, "Shell", owner) == s then return "box", owner end
    local okP, up = guard(owner.GetParent, owner)
    up = okP and frameOf(up) or nil
    if up and call1(Tip, "HeaderShell", up) == s then return "box", up, true end
    local tip = rawget(owner, "tip")
    if frameOf(tip) and call1(t.RichPanel, "Get", tip) == owner and Tips.IsTooltip(tip) then return "card", tip end
    local P = t.RichPill
    if type(P) == "table" and rawget(P, "frame") == owner then return "pill", owner end
    local g = up and rawget(up, "tip")
    if frameOf(g) and call1(t.TipGhost, "Of", g) == up then
        local box = frameOf(rawget(up, "box"))
        if box == owner then return "ghost", owner end
        if rawget(up, "tab") == owner and box then return "ghost", box, true end
    end
    return nil
end

function Tips.Kind(s)
    local t = tipNs()
    if not (t and shellStyle()) then return nil end
    return Tips.KindIn(t, s)
end

-- Every tooltip shell there is now (Style.Shells, Style.lua 1401), as f(shell, kind, base, tab).
function Tips.EachShell(f)
    local t, S = tipNs(), shellStyle()
    if not (t and S) then return end
    local ok, iter, state, first = guard(S.Shells)
    if not (ok and type(iter) == "function") then return end
    local found = {}
    local walked = guard(function()
        for s in iter, state, first do found[#found + 1] = s end
    end)
    if not walked then return end
    for _, s in ipairs(found) do
        local kind, base, tab = Tips.KindIn(t, s)
        if kind then f(s, kind, base, tab) end
    end
end

-- A game tooltip's box and tab shells, or nil.
function Tips.BoxShells(tip)
    local t = tipNs()
    if not t then return nil end
    return frameOf(call1(t.Tooltip, "Shell", tip)), frameOf(call1(t.Tooltip, "HeaderShell", tip))
end

-- The Rich card's shell over a game tooltip, and the card, or nil.
function Tips.CardShell(tip)
    local t = tipNs()
    local p = t and frameOf(call1(t.RichPanel, "Get", tip))
    if not p then return nil end
    return frameOf(rawget(p, "shell")), p
end

-- A card's tag's own shell, or nil.
function Tips.TagShell(t) return frameOf(call1(DUI.Style, "GetShell", t)) end

-- What a compare card's tag in color { r, g, b } says of the swap: "gain" or "loss" in the inks Daylight UI gives the game's changes
-- (Rich/Items.lua Items.Chip), nil in any other, as an addon's tag that says neither.
function Tips.ChangeOf(c)
    local S = shellStyle()
    local ink = S and S.INK
    if type(ink) ~= "table" then return nil end
    local function is(i) return type(i) == "table" and math.abs(i[1] - c[1]) + math.abs(i[2] - c[2]) + math.abs(i[3] - c[3]) < 0.01 end
    return is(ink.GOOD) and "gain" or (is(ink.DAMAGE) or is(ink.BAD)) and "loss" or nil
end

-- The Tooltip module's RichPanel (Rich/Panel.lua), or nil off the fit check or without one.
-- TipLook.lua sends a spell card's cast/cost/range/cooldown through its Tags instead of its
-- Tiles, so they size to their own words and wrap like a unit's "Rank 2" does.
function Tips.RichPanel()
    local t = tipNs()
    return t and t.RichPanel
end

-- The Tooltip module's RichSpells (Rich/Spells.lua), or nil off the fit check or without one.
-- TipLook.lua reads a spell's facts for a finisher's combo-point requirement, which Daylight
-- UI's own cost parsing doesn't recognize (it only knows Energy, Mana, Rage and Focus), so it
-- would otherwise sit as a plain fact instead of a tag.
function Tips.RichSpells()
    local t = tipNs()
    return t and t.RichSpells
end

-- What writes a creature's rank and level, or nil off the fit check: world and pill, Daylight UI's own tables (Rich/World.lua, Rich/Pill.lua),
-- line(tip, i), bare(text), tag(word, color) and bad, its color for a boss. TipLook.lua answers a rank and a hidden level in their place.
function Tips.Ranked()
    local t, S = tipNs(), shellStyle()
    if not (t and S and type(t.RichWorld) == "table" and type(t.RichPill) == "table") then return nil end
    return { world = t.RichWorld, pill = t.RichPill, line = t.Tooltip.Line, bare = t.Rich.Bare, tag = t.RichItems.Tag, bad = S.INK.BAD }
end

-- A word Daylight UI's own localization gives for key, in the player's language, or key itself
-- off the fit check or without one.
function Tips.Word(key)
    if not Tips.Checked() then return key end
    local ok, v = guard(function() return DUI.L[key] end)
    return ok and type(v) == "string" and v or key
end

-- Card p's header item without its icon (Rich/Panel.lua place.header): the name, the line under it and the tags beside the icon start at the
-- card's own side. The tags are put on their spots again (KeepTags, 824), or on a sample's (p.sampleSpots).
function Tips.SampleTags(p)
    local snap = DUI.Pixel.Snap
    for _, spot in ipairs(p.sampleSpots) do
        spot[1]:ClearAllPoints()
        spot[1]:SetPoint("TOPLEFT", p, "TOPLEFT", snap(p, spot[2]), -snap(p, spot[3]))
    end
end

-- A text that shows a secret (a creature's name inside a raid or a dungeon) answers GetPoint and its sizes in secrets. The numbers it is
-- placed with are plain, so a text given to Tips.Track has them noted from its next SetPoint on.
do
local placed = setmetatable({}, { __mode = "k" })   -- text -> { point, to, at, x, y }, empty until it is placed
function Tips.Track(fs)
    if placed[fs] then return end
    placed[fs] = {}
    hooksecurefunc(fs, "SetPoint", function(self, ...)
        local s = placed[self]
        s[1], s[2], s[3], s[4], s[5] = ...
    end)
end

-- The point text fs was last placed with, as noted; nil for one never given to Tips.Track.
function Tips.Placed(fs)
    local s = placed[fs]
    if s then return s[1], s[2], s[3], s[4], s[5] end
end
end

-- The height of one line of card p's text fs as Daylight UI measured it for the layout (Rich/Panel.lua lineHeight), or nil.
function Tips.LineHeight(p, fs)
    local t = tipNs()
    local slot = fs.slot or t and t.MEDIA and t.MEDIA.font
    local cache = slot and type(p.heights) == "table" and p.heights[slot]
    return cache and cache[fs.size] or nil
end

function Tips.NoIcon(p, item)
    local ic, t = item.icon, tipNs()
    if not ic then return end
    ic:Hide()
    local room = (item.spec.iconSize or 36) + (item.spec.iconGap or 12)
    local left = p.padX or t.RichPanel.PAD_X
    for _, fs in ipairs({ item.title, item.sub or nil }) do
        local point, to, at, _, y = fs:GetPoint(1)
        if DUI.IsSecret(y) then point, to, at, _, y = Tips.Placed(fs) end
        if point then fs:SetPoint(point, to, at, left, y) end
    end
    local mine = {}
    for _, tag in ipairs(item.tags or {}) do mine[tag] = true end
    for _, spot in ipairs(p.sampleSpots or p.tagSpots or {}) do
        if mine[spot[1]] and spot[2] >= left + room and not spot.moved then spot[2], spot.moved = spot[2] - room, true end
    end
    if p.sampleSpots then return Tips.SampleTags(p) end
    p.tagsAt = nil
    call1(t.RichPanel, "KeepTags", p)
end

-- Room under the header just added to card p, before its layout (place.header, Rich/Panel.lua 873-1014): h from its name to its tags, or
-- to the card's next item. A line under the name moves down with them, which TipLook.lua places.
function Tips.Room(p, item, h)
    local P = tipNs().RichPanel
    local spec, below = item.spec, item.sub and h - 2 or 0
    if item.tags then
        spec.tagGap = item.sub and (spec.tagGap or 5) + below or h
    else
        call1(P, "Gap", p, item.sub and (p.rowGap or P.ROW_GAP) + below or h)
    end
end

-- The unit card p was built for (Rich/Read.lua Read.Unit, as Rich.Build asks it), or nil.
function Tips.UnitOf(p)
    local t = tipNs()
    local unit = t and call1(t.RichRead, "Unit", p.tip)
    if DUI.IsSecret(unit) or type(unit) ~= "string" then return nil end
    return unit
end

-- The fight pill's shell and frame, or nil.
function Tips.PillShell()
    local t = tipNs()
    local f = t and type(t.RichPill) == "table" and frameOf(rawget(t.RichPill, "frame"))
    if not f then return nil end
    return frameOf(rawget(f, "shell")), f
end

-- The words of the rich card or the pill on frame f: a card's come from its pool (Rich/Panel.lua take), which only grows.
function Tips.Words(f)
    local pool = rawget(f, "pool")
    if type(pool) == "table" then return pool.text end
    return { f.level, f.name, f.room, f.pct }
end

-- Word fs of a tooltip with no outline, or (on false) with the one Daylight UI's settings give. Its size, font and shadow stay Daylight
-- UI's, which keeps this through its own changes. A preview's word (sample) stays off the list Daylight UI paints again.
function Tips.NoOutline(fs, on, sample)
    call1(DUI.Style, "DressText", fs, sample and fs.size or nil, { outline = on and "" or nil, untracked = sample })
end

-- A tooltip's ghost: its box's shell and box, and its tab's shell, or nil.
function Tips.GhostShells(tip)
    local t = tipNs()
    local g = t and call1(t.TipGhost, "Of", tip)
    if type(g) ~= "table" then return nil end
    local tab = frameOf(rawget(g, "tab"))
    return frameOf(rawget(g, "shell")), frameOf(rawget(g, "box")), tab and frameOf(rawget(tab, "shell"))
end

-- A plain tooltip's first line, its left and right text (Tooltip.lua Tip.Line), or nil: for one drawn as a Rich card (Rich.lua Rich.On), one
-- inside another tooltip, and one whose maker gave its first line a font of its own (textLeft1Font, SharedTooltipTemplates.xml).
function Tips.NameLine(tip)
    local t = tipNs()
    if not t or tip.IsEmbedded or (tip.textLeft1Font or "GameTooltipHeaderText") ~= "GameTooltipHeaderText" then return nil end
    if not (fn(tip, "NumLines") and fn(tip, "GetPadding")) or call1(t.Rich, "On", tip) ~= false then return nil end
    local left = call1(t.Tooltip, "Line", tip, 1)
    if not fn(left, "SetFontObject") then return nil end
    return left, call1(t.Tooltip, "Line", tip, 1, "Right")
end

-- The color Daylight UI tints tooltip tip in (Tooltip.lua Tip.Colors), a table it keeps while the color stays, or nil.
function Tips.TintOf(tip)
    local s = Tips.BoxShells(tip)
    local c = s and rawget(s, "curColor")
    return type(c) == "table" and c or nil
end

-- A tooltip's ghost while it fades (Ghost.lua 49-63, 299-354): its frame, the frame its words are on, its texts and icons in the order of the
-- tooltip's lines, and a mark of this fade. nil when none fades.
function Tips.GhostParts(tip)
    local t = tipNs()
    local g = t and frameOf(call1(t.TipGhost, "Of", tip))
    local run, words, texts, icons = g and rawget(g, "run"), g and frameOf(rawget(g, "words")), g and rawget(g, "texts"), g and rawget(g, "icons")
    if not (run and words and type(texts) == "table" and type(icons) == "table") then return nil end
    return { frame = g, words = words, texts = texts, icons = icons, run = run }
end

-- Daylight UI paints shell s's border colors again (Style.PaintShellColors, Style.lua 1948-1995),
-- with no layout: nothing moves and no size is read. Its last step is the shell's opts.onPaint
-- (1992-1994). True when it ran.
function Tips.Paint(s)
    local S = Tips.Readable() and shellStyle()
    if not S then return false end
    return (guard(S.PaintShellColors, s)) == true
end

-- Daylight UI's border pieces on shell s (Style.lua 1286-1337), all made with the shell: the
-- outline's, the heavy band's and its lit line. While dressed they all go clear, and PenUltimate UI's
-- thin ring and the skirt beside it draw in their place (Tips.Thin). A flat shell is never heavy
-- (Style.lua 1554-1557), so its band is left alone. { clear = {...}, edges = {...} }: edges are
-- the ones an accent of three or more colors lays stop pieces over (Style.lua 1827-1842, 1882-1893), the
-- outline's top and bottom and the band's.
local OUTLINE = { "border", "fillet", "slantFill", "lineSlant" }
local BAND = { "band", "bandSlant" }

function Tips.Pieces(s)
    local out = { clear = {}, edges = {} }
    local function add(set)
        if type(set) ~= "table" then return end
        for _, t in pairs(set) do
            if fn(t, "SetVertexColor") and Daylight.Fit.Pieces({ t }) then out.clear[#out.clear + 1] = t end
        end
    end
    for _, name in ipairs(OUTLINE) do add(rawget(s, name)) end
    local o = rawget(s, "opts")
    out.flat = type(o) == "table" and rawget(o, "flat") == true
    if not out.flat then
        for _, name in ipairs(BAND) do add(rawget(s, name)) end
        local lit = rawget(s, "lit")
        if fn(lit, "Hide") then out.lit = lit end
    end
    for _, set in ipairs({ rawget(s, "border") or {}, not out.flat and rawget(s, "band") or {} }) do
        out.edges[#out.edges + 1] = set.TOP
        out.edges[#out.edges + 1] = set.BOTTOM
    end
    return out
end

-- Shell s's background color and opacity as Daylight UI paints it (backOf, Style.lua 2242-2251).
function Tips.Back(s)
    local S = DUI.Style
    local o = s.opts
    local look = o.look or (type(o.window) == "string" and o.window) or nil
    local bgc = o.bgColor or ((o.window or o.panel or o.look) and S.BackColor(look)) or S.BACKGROUND
    local bgA = o.bgAlpha or ((o.window or o.look) and S.BackAlpha(look)) or S.BACKGROUND_ALPHA
    return bgc, bgA
end

-- == The thin border ==
--
-- Daylight UI lays a tooltip shell out with border T, outer curve R and cut (Style.lua 2627-2650,
-- 2206-2225): its background sits T in, its outline fills the T between. PenUltimate UI's thin ring
-- (Render.ThinRing) is the window border, W thick, along the same outer curve and cut, and its
-- skirt fills the T - W between the ring and Daylight UI's background in the background's color
-- and opacity, so the background reaches the ring. Daylight UI's borderPx stays as it is: it is
-- the edges' thickness and the background's inset, caps the corner curve at 3.4 times itself and
-- places the shadow, glow and Neon's core (Style.lua 2627-2650, 2720-2731, 2805-2808, 2836-2845;
-- ShellGlow.lua 426-451, 528-535). The ring reads T, R and the cut from the shell's last layout
-- (geo, Style.lua 2836-2838; Style.GetCut), never the frame's size.

-- Daylight UI's art the ring takes its shapes from: its corner (a solid quarter disc), the hole
-- masks that clear a corner's inside (Style.lua 1240-1243) and its cut mask (Style.lua 3237).
local function shellArt()
    local S = DUI.Style
    local holes = {}
    for key, file in pairs({ TOPLEFT = "tl", TOPRIGHT = "tr", BOTTOMLEFT = "bl", BOTTOMRIGHT = "br" }) do
        holes[key] = DUI.MEDIA .. "mask-hole-" .. file .. ".png"
    end
    return { corner = S.SHELL_ART.CORNER, cut = S.CUT_MASK, holes = holes }
end

-- == The light along the top ==
--
-- Daylight UI draws a colored line along a tooltip's top, inside the width of its border: a card's
-- and the pill's 1 px in and 2 high (Rich/Panel.lua 1236-1269; Rich/Pill.lua 102-105), with a run
-- of light over a card's (Panel.Sweep), and Very simple's in place of the top edge (Tooltip.lua
-- 355-388). Over PenUltimate UI's ring it reads as a second border, white on a priest. While dressed
-- each texture hangs from a hidden frame, so Daylight UI goes on placing, coloring and showing it
-- as it likes. Widget calls only, no internal.

-- The file's own locals are at Lua's limit, so what this keeps is on Tips.
Tips.home = setmetatable({}, { __mode = "k" })      -- a texture out of sight -> its own parent
Tips.unlit = setmetatable({}, { __mode = "k" })     -- shell -> true while its light is out of sight

function Tips.OutOfSight(t, away)
    local home = Tips.home
    if not fn(t, "SetParent") then return end
    if away and not home[t] then
        if not Tips.dark then
            Tips.dark = CreateFrame("Frame")
            Tips.dark:Hide()
        end
        home[t] = t:GetParent()
        t:SetParent(Tips.dark)
    elseif not away and home[t] then
        t:SetParent(home[t])
        home[t] = nil
    end
end

-- Shell s's light out of sight, or back. A card and the pill hold their shell as a field.
function Tips.Light(s, away)
    Tips.unlit[s] = away or nil
    Tips.OutOfSight(rawget(s, "tipLight"), away)
    local f = s:GetParent()
    if rawget(f, "shell") ~= s then return end
    local light, sweep = rawget(f, "light"), rawget(f, "sweep")
    if fn(light, "SetParent") then
        Tips.OutOfSight(light, away)
    else
        for _, t in ipairs(type(light) == "table" and light or {}) do Tips.OutOfSight(t, away) end
    end
    for _, t in ipairs(type(sweep) == "table" and sweep.halves or {}) do Tips.OutOfSight(t, away) end
end

-- The ring's own pieces on the frame Daylight UI keeps above a shell's contents for its corner caps
-- (s.over, Style.lua 1348-1359), so a card's banner, which starts at the card's very edge
-- (Rich/Panel.lua 1274-1316), does not tint the ring. The skirt stays under it with the background.
function Tips.Lift(s, ring)
    local over = rawget(s, "over")
    if not fn(over, "CreateTexture") then return end
    ring.over = over
    for _, set in ipairs({ ring.ring, ring.rim, { ring.line } }) do
        for _, t in pairs(set) do t:SetParent(over) end
    end
end

-- Shell s in the thin border: Daylight UI's own border pieces (p: Tips.Pieces(s)) clear, each by
-- paint(t, c, 0) (Render.Paint; a solid vertex color replaces a sweep's gradient, Style.lua
-- 1882-1905), after an edge's gradient stop pieces are put away (Style.JoinEdge, Style.lua
-- 1845-1851), the band's corner caps (made later, Style.lua 2595-2611) and the cut's lines too,
-- the lit line hidden and the light along the top put out of sight; then PenUltimate UI's ring in
-- v.color at v.alpha, v.size px thick, and its skirt in the background's color. Run from the shell's opts.onPaint, after Daylight UI's own
-- colors, on every paint and so after every layout. tab: s is a compare tab. Without its layout's
-- border and curve (geo) the shell keeps Daylight UI's border.
function Tips.Thin(s, p, paint, v, tab)
    local S = DUI.Style
    local geo = rawget(s, "geo")
    local T, R = type(geo) == "table" and geo.T, type(geo) == "table" and geo.R
    if type(T) ~= "number" or type(R) ~= "number" or secretValue(T) or secretValue(R) then
        Tips.Unthin(s)
        return false
    end
    local join = S.JoinEdge
    if join then
        for i = 1, #p.edges do join(p.edges[i]) end
    end
    local c = v.color
    local list = p.clear
    for i = 1, #list do paint(list[i], c, 0) end
    local cutEdge = rawget(s, "cutEdge")
    if cutEdge then
        paint(cutEdge.outline, c, 0)
        paint(cutEdge.band, c, 0)
    end
    if not p.flat then
        for _, t in pairs(rawget(s, "bandCap") or {}) do paint(t, c, 0) end
        if p.lit then p.lit:Hide() end
    end
    if not Tips.unlit[s] then Tips.Light(s, true) end

    local f = s:GetParent()
    -- The ring in the screen's px at the shell's scale of now, whatever scale T was laid out at (Tooltips.lua hears a new one).
    local unit = DUI.Pixel.Px(s, 1)
    local cut = 0
    if cutEdge then
        cut = S.GetCut(f) or 0
        if type(cut) ~= "number" or secretValue(cut) then cut = 0 end
    end
    local ring = ns.Render.ThinRingOf(s)
    if not ring then
        ring = ns.Render.ThinRing(s, shellArt(), cutEdge ~= nil)
        Tips.Lift(s, ring)
    end
    ns.Render.ThinRingLayout(ring, T, R, v.size * unit, cut, tab == true, unit)
    ns.Render.ThinRingPrint(ring, v, R, cut, tab == true)
    ns.Render.ThinRingBack(ring, rawget(s, "bg"), true)
    local bgc, bgA = Tips.Back(s)
    if s.opts.noBackground then bgA = 0 end
    ns.Render.ThinRingColors(ring, c, v.alpha, bgc, bgA)
    Daylight.Shells.TintGlow(s, c)
    return true
end

-- Shell s's thin border put away: PenUltimate UI's pieces hidden, Daylight UI's light back and its
-- background's inner cut mask taken off. Widget calls on PenUltimate UI's own pieces and the background only, no
-- internal, so it runs without the fit check too.
function Tips.Unthin(s)
    Tips.Light(s, false)
    local ring = ns.Render.ThinRingOf(s)
    if not ring then return end
    ns.Render.ThinRingAway(ring)
    ns.Render.ThinRingBack(ring, rawget(s, "bg"), false)
end

-- PenUltimate UI's ring on shell s, or nil. Read only (tests and the Studio).
function Tips.Own(s) return ns.Render.ThinRingOf(s) end

-- The calls that make or reuse tooltip shells, hooked after Daylight UI's: a key each.
Tips.HOOKS = {
    { "Tooltip", "Skin", "skin" },       -- Tooltip.lua 210-283: a game tooltip skinned, its tab too
    { "RichPanel", "For", "card" },      -- Rich/Panel.lua 209-260: a card made or reused
    { "RichPill", "Frame", "pill" },     -- Rich/Pill.lua 62-92: the pill made or reused
    { "TipGhost", "Take", "ghost" },     -- Ghost.lua 299-354: a ghost made or reused as a tooltip goes
    { "Tooltip", "PaintLight", "light" }, -- Tooltip.lua 355-388: Very simple's light, made at its first paint
    { "RichPanel", "PaintWash", "wash" }, -- Rich/Panel.lua 1190-1232: the last step of a card's layout
    { "RichPanel", "Header", "header" }, -- Rich/Panel.lua 536-590: a card's header added, before its layout
    { "RichPanel", "PaintBar", "bar" },  -- Rich/Panel.lua 365-396: a card's bar filled and colored
    { "Tooltip", "Settle", "settle" },   -- Tooltip.lua 444-449: the end of a fill, each show and each frame of the main tooltip
    { "Tooltip", "ResetColors", "reset" }, -- Tooltip.lua 458-474: a tooltip emptied or hidden
    { "Style", "CutShell", "cut" },      -- Style.lua 3267-3303: a card's or the pill's cut changed
}

-- Hooks one of Tips.HOOKS through public me.Hook: cb(...) with the call's own arguments. A record
-- { handle, tbl, name, fn } when it took, else nil. fn is the function the table held right after.
function Tips.HookOne(h, cb)
    local t, me = tipNs(), ns.me
    if not (t and fn(me, "Hook") and cb) then return nil end
    local tbl, name = h[1] == "Style" and shellStyle() or t[h[1]], h[2]
    if not fn(tbl, name) then return nil end
    local ok, handle = guard(me.Hook, tbl, name, cb)
    if not (ok and type(handle) == "table") then return nil end
    return { handle = handle, tbl = tbl, name = name, fn = rawget(tbl, name) }
end

-- Whether hook record rec still runs: its handle live (API.lua 4480-4492 marks an unhooked one
-- dead) and its function still the table's.
function Tips.Hooked(rec)
    if type(rec) ~= "table" or type(rec.handle) ~= "table" or rawget(rec.handle, "dead") then return false end
    return rawget(rec.tbl, rec.name) == rec.fn
end

-- == A tooltip for the Settings Preview (internal: Tooltip.Config, VerySimple, QualityColor, PaintLight, LightOf,
-- Size, FlatPx, LOOK, MIN_QUALITY, Line, PaintCoins, ShortenStats, ConvertDistances, LevelFormat, LEVEL_COLOR, AddID,
-- ITEM_ID, ItemLink, StackSize; Rich.Piece, Own; RichItems.Card, Info, Lift and its color tables; RichForeign.Read,
-- MoneyFrames; RichPanel.For, Scale, Repaint, and its card's tagSpots; core Pixel.Snap, Style.Shell, SetShellColors,
-- LayoutShell, GetShell) ==
--
-- A made-up item, as the game writes one, through what Daylight UI's own code does to an item's tooltip (Tooltip.lua
-- OnItemLines), in the look the player picked. A Rich card is then built from the lines by the card's own code
-- (Rich/Items.lua). A plain tooltip shows them in Daylight UI's box, in the game's tooltip fonts, which Daylight UI
-- sets to the player's sizes. On plain frames and a table of lines, so none of the game's tooltips is touched; what
-- the code would ask the game of the item is answered here. The card is reported to no plugin.

-- In a function of its own, for the file's own locals are near Lua's limit.

local function tooltipSample()
local standIn = Daylight.StandIn

local function sampleNs()
    local t = tipNs()
    if type(t) ~= "table" then return nil end
    local P, I, F, R, T = t.RichPanel, t.RichItems, t.RichForeign, t.Rich, t.Tooltip
    local need = { { P, "For", "Finish", "Scale", "Repaint" }, { I, "Card", "Info", "Lift" }, { F, "Read", "MoneyFrames" }, { R, "Piece", "Own" },
        { T, "Config", "VerySimple", "QualityColor", "PaintLight", "LightOf", "Size", "FlatPx", "Line", "PaintCoins", "ShortenStats",
            "ConvertDistances", "LevelFormat", "AddID", "ItemLink", "StackSize" } }
    for _, list in ipairs(need) do
        for i = 2, #list do if not fn(list[1], list[i]) then return nil end end
    end
    return t, P, I, F, R, T
end

function Tips.SampleAvailable() return sampleNs() ~= nil end

-- The scale Daylight UI's settings give a tooltip.
function Tips.SampleScale()
    local T = select(6, sampleNs())
    return T and T.Size() or 1
end

-- == The item ==

local ITEM = { id = 99001, quality = 4, level = 60, equip = "INVTYPE_ROBE", class = 4, subclass = 1 }

local function global(name, other)
    local v = rawget(_G, name)
    return type(v) == "string" and v ~= "" and v or other
end

-- The item's lines as the game writes them: { left, right, the left's color }.
local function written(quality)
    local W, G = DUI.L, ns.Style.GAME
    return {
        { W["Robe of the Evening Star"], nil, quality or G.white },
        { global("ITEM_BIND_ON_PICKUP", W["Binds when picked up"]) },
        { global(ITEM.equip, W["Chest"]), W["Cloth"] },
        { global("ARMOR_TEMPLATE", W["%s Armor"]):format(89) },
        { "+22 " .. W["Intellect"] }, { "+14 " .. W["Stamina"] }, { "+12 " .. W["Spirit"] },
        { global("DURABILITY_TEMPLATE", "Durability %d / %d"):format(100, 100) },
        { global("ITEM_SPELL_TRIGGER_ONEQUIP", "Equip:") .. " Increases damage and healing done by magical spells and effects by up to 23.", nil,
            G.green },
        { W["\"Woven under a falling star.\""], nil, G.yellow },
        { global("SELL_PRICE", "Sell Price") .. ": 2|A:coin-gold:12:12|a 41|A:coin-silver:12:12|a 50|A:coin-copper:12:12|a", sell = true },
    }
end

-- One side of a line, answering what Daylight UI asks of the game's text.
local Side = {
    GetText = function(self) return self.text end, SetText = function(self, v) self.text = v end, IsShown = function() return true end,
    Show = function() end,
    GetTextColor = function(self) return self[1], self[2], self[3] end,
    SetTextColor = function(self, r, g, b) self[1], self[2], self[3] = r, g, b end,
}
Side.__index = Side
local function side(words, r, g, b) return setmetatable({ text = words, r or 1, g or 1, b or 1 }, Side) end

-- A table of lines that takes more as a tooltip does.
local function lineTable()
    local tip = { rows = {} }
    function tip:NumLines() return #self.rows end
    function tip:GetName() return "PenUltimateUISampleTooltip" end
    function tip:AddDoubleLine(l, r, lr, lg, lb, rr, rg, rb)
        self.rows[#self.rows + 1] = { Left = side(l, lr, lg, lb), Right = side(r, rr, rg, rb) }
    end
    function tip:AddLine(l, r, g, b) self:AddDoubleLine(l, nil, r, g, b) end
    return tip
end

-- The item's lines once Daylight UI has changed them (Tooltip.lua OnItemLines): the table, how many of them are the
-- game's, and Daylight UI's own pieces by line for a Rich card.
local function changed(R, T, rich, quality)
    local tip, pieces, cfg = lineTable(), {}, T.Config()
    for _, l in ipairs(written(quality)) do
        local c = l[3] or ns.Style.GAME.white
        tip:AddDoubleLine(l[1], l[2], c[1], c[2], c[3])
        tip.rows[#tip.rows].sell = l.sell
    end
    local own = #tip.rows
    local ok = standIn({
        { T, "Line", function(t, i, which) return t.rows[i] and t.rows[i][which or "Left"] end },
        { R, "Piece", function(t, piece) pieces[#t.rows] = piece end },
    }, function()
        T.PaintCoins(tip, nil)
        if not rich then
            if cfg.greenStats then
                T.ShortenStats(tip)
            elseif type(DUI.Distance) == "table" and fn(DUI.Distance, "Meters") and DUI.Distance.Meters() then
                T.ConvertDistances(tip)
            end
            if cfg.itemLevel and T.LEVEL_COLOR then
                local c = T.LEVEL_COLOR
                tip:AddLine(T.LevelFormat():format(ITEM.level), c[1], c[2], c[3])
            end
        end
        if cfg.showIDs then T.AddID(tip, T.ITEM_ID, ITEM.id) end
    end)
    return ok and tip or nil, own, pieces
end

-- == A Rich card ==

-- The lines as the card reads them (Rich/Read.lua).
local function read(tip)
    local out, sell = {}, 11
    if type(Enum.TooltipDataLineType) == "table" and type(Enum.TooltipDataLineType.SellPrice) == "number" then
        sell = Enum.TooltipDataLineType.SellPrice
    end
    for i, row in ipairs(tip.rows) do
        local l, r = row.Left, row.Right
        local function words(v) return v.text ~= "" and v.text or nil end
        out[i] = { left = words(l), right = words(r), lc = { l[1], l[2], l[3] }, rc = { r[1], r[2], r[3] }, hasLC = words(l) ~= nil,
            hasRC = words(r) ~= nil, type = row.sell and sell or 0 }
    end
    return out
end

-- What the card asks the game of the item (Items.Info).
local function info(I, quality)
    local slot = rawget(_G, ITEM.equip)
    return { quality = ITEM.quality, color = quality, light = quality and I.Lift(quality) or nil, level = ITEM.level, class = ITEM.class,
        kind = DUI.L["Armor"], sub = DUI.L["Cloth"], armor = I.ARMOR_COLORS and I.ARMOR_COLORS[ITEM.subclass],
        kindColor = I.CLASS_COLORS and I.CLASS_COLORS[ITEM.class], slotColor = I.SLOT_COLORS and I.SLOT_COLORS[ITEM.equip], equip = ITEM.equip,
        slot = type(slot) == "string" and slot ~= "" and slot or DUI.L["Chest"], icon = ns.Media.TIP_SAMPLE }
end

local function card(d, host, P, I, F, R, T, quality)
    if not d.holder then
        d.holder = CreateFrame("Frame", nil, host)
        d.holder:SetPoint("TOPLEFT", host, "TOPLEFT")
        d.holder:SetSize(1, 1)
    end
    local tip, own, pieces = changed(R, T, true, quality)
    if not tip then return nil end
    local p = P.For(d.holder)

    -- A card that has shown before has its scale when its pieces are made, and its shell at that scale.

    p:SetScale(P.Scale())
    local lines, header = read(tip), P.Header
    local ok = standIn({
        { I, "Info", function() return info(I, quality) end }, { R, "Own", function() return own end },
        { P, "Header", function(q, spec)
            header(q, spec)
            ns.TipLook.Room(q)
        end },
        { T, "ItemLink", function() end }, { T, "StackSize", function() end }, { F, "MoneyFrames", function() end },
    }, function()
        F.Read(p, tip, #lines, lines, own, pieces)
        p.extraTags = nil
        I.Card(p, tip, nil, #lines, lines, quality and { I.Lift(quality), quality } or nil, quality ~= nil)
    end)
    if not ok then return nil end
    P.Repaint(p)

    -- A live card's tags stand on whole px of the screen. Here they stand on whole px of a card whose corner is on
    -- one, and Daylight UI, which would put them on the screen's again a frame later, finds none left to place.

    p.tagSpots, p.sampleSpots = {}, type(p.tagSpots) == "table" and p.tagSpots or {}
    Tips.SampleTags(p)
    for _, tag in ipairs(type(p.pool) == "table" and p.pool.tag or {}) do
        local s = DUI.Style.GetShell(tag)
        if s then DUI.Style.LayoutShell(s) end
    end
    return p.shell, p
end

-- == The plain tooltip ==

-- The lines' insets and gaps, and the least room between a line's two sides. The client's own code lays a tooltip
-- out and Blizzard's Lua and XML hold none of these numbers: SharedTooltipTemplates.xml:34-46 has only each right
-- text's anchor before a layout. They are the fake game's, for the owner to measure (p3-preview-surfaces.yaml).
local EDGE, GAP, BETWEEN = 10, 2, 20

local function text(d, key, side, head, words, color)
    local fs = d.texts[key]
    if not fs then
        fs = ns.Render.Text(d.box, "GameTooltipText", nil, "ARTWORK")
        d.texts[key] = fs
    end
    fs:SetFontObject(rawget(_G, head and "GameTooltipHeaderText" or "GameTooltipText"))
    fs:SetJustifyH(side)
    fs:SetText(words or "")
    ns.Render.TextColor(fs, color)
    fs:ClearAllPoints()
    fs:SetShown(words ~= nil)
    return fs
end

local function box(d, host, R, T, quality)
    if not d.box then
        d.box, d.texts = CreateFrame("Frame", nil, host), {}
        d.box:SetPoint("TOPLEFT", host, "TOPLEFT")
        d.box:SetFrameLevel(host:GetFrameLevel() + 2)
    end
    local tip = changed(R, T, false, quality)
    if not tip then return nil end
    local f, rows = d.box, tip.rows
    local wide, y = 0, EDGE
    local c = T.Config().qualityBorder and quality or nil
    for i, row in ipairs(rows) do
        local left = text(d, "l" .. i, "LEFT", i == 1, row.Left.text, row.Left)
        local right = text(d, "r" .. i, "RIGHT", i == 1, row.Right.text, row.Right)
        local room = i == 1 and ns.TipTitle.Sample(f, left, row.Left, c, #rows > 1) or 0
        left:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, -y)
        right:SetPoint("TOP", left, "TOP")
        right:SetPoint("RIGHT", f, "RIGHT", -EDGE, 0)
        wide = math.max(wide, left:GetStringWidth() + (row.Right.text and BETWEEN + right:GetStringWidth() or 0))
        local _, size = left:GetFont()
        y = y + (left:GetStringHeight() or size) + room + GAP
    end
    for i = #rows + 1, d.count or 0 do
        d.texts["l" .. i]:Hide()
        d.texts["r" .. i]:Hide()
    end
    d.count = #rows
    f:SetSize(wide + 2 * EDGE, y - GAP + EDGE)

    -- The quality's color: the border's, or Very simple's light along the top.

    local s = DUI.Style.Shell(f, { look = T.LOOK, flat = true, noBevel = true, borderPx = T.FlatPx })
    local very = T.VerySimple()
    DUI.Style.SetShellColors(s, not very and c or nil)
    T.PaintLight(s, f, very and T.LightOf(s, c) or nil)
    return s, f
end

-- Draws the item in frame host, at its scale, for a player of class token (d: what an earlier draw made). Returns the
-- tooltip's shell and its frame, or nil.
function Tips.DrawSample(d, host, token)
    local t, P, I, F, R, T = sampleNs()
    if not t then return nil end
    local shell, frame
    local list = {}
    if type(DUI.APIReport) == "table" and DUI.APIReport.Made then list[1] = { DUI.APIReport, "Made", function() end } end
    local ok = Daylight.Privately(host, token, function()
        standIn(list, function()
            local r, g, b = T.QualityColor(ITEM.quality)
            local quality = r and ITEM.quality >= (T.MIN_QUALITY or 2) and { r, g, b } or nil
            local rich = T.Config().style == "rich"
            if rich then shell, frame = card(d, host, P, I, F, R, T, quality) else shell, frame = box(d, host, R, T, quality) end
            if d.holder then d.holder:SetShown(rich) end
            if d.box then d.box:SetShown(not rich) end
        end)
    end)
    if not (ok and shell) then return nil end
    return shell, frame
end
end
tooltipSample()

-- == Every shell (internal: core Style.lua's shells; docs/tasks/global-shell.yaml) ==
--
-- What PenUltimateUI/Windows/Shells.lua reaches, under Daylight.Fit's checks and the parts' own guards. Daylight UI draws a box round a frame with
-- Style.Shell, whose layouts all end in Style.LayoutShell and whose recolors all run Style.PaintShellColors.

do
local function everyShell()
local Shells = {}
Daylight.Shells = Shells

local WEAK = { __mode = "k" }
local NONE = {}

local guard = Daylight.Fit.Guard("boxes")

local function core() return Daylight.Fit.Ok("boxes") and DUI.Style or nil end

-- == A look of its own ==
--
-- A part with Daylight UI's "global style" off has a border, shadow and background of its own (Style.LookOf). PenUltimate UI draws them on its own
-- box or placard, so each setting shows there.

-- The parts whose own look is drawn, by scope and the path of the look's table.
local OWN = { QoL = { flightFrame = true, bgFrame = true, lootFeedFrame = true }, InfoPanel = { frameStyle = true, ["map.frameStyle"] = true } }

local function copyColor(c) return type(c) == "table" and type(c[1]) == "number" and { c[1], c[2], c[3] } or nil end

-- The colors a look's table names, read by Daylight UI: { border, pair (what it sweeps between), shadow }, each nil for the look's own.
function Daylight.LookColors(t)
    local S = DUI.Style
    if not fn(S, "RestColorsOf") then return {} end
    local border, _, shadow, pair = S.RestColorsOf(t, false)
    local out = { border = t.borderColor ~= "shell" and copyColor(border) or nil, shadow = t.shadowColor ~= "black" and copyColor(shadow) or nil }
    if t.gradientBorder == true and fn(S, "AccentPair") then
        local lo, hi = S.AccentPair()
        pair = lo and hi and { lo, hi } or pair
    end
    if type(pair) == "table" and copyColor(pair[1]) and copyColor(pair[2]) then out.pair = { copyColor(pair[1]), copyColor(pair[2]) } end
    return out
end

-- The look of its own the part at path of scope has, or nil while it follows the shared one: { border, pair, borderAlpha, borderPx, shadow,
-- shadowAlpha, shadowPx, back, backAlpha, quality (the border is the item's color) }. A color is nil for the look's own.
function Daylight.OwnLook(scope, path)
    if not (OWN[scope] and OWN[scope][path]) then return nil end
    local t = Daylight.Setting(scope, path)
    if type(t) ~= "table" or t.global ~= false then return nil end
    local out, S = Daylight.LookColors(t), DUI.Style
    out.quality = t.borderColor == "quality"
    if out.quality then out.border = nil end
    out.borderAlpha, out.borderPx = tonumber(t.borderAlpha) or 1, tonumber(t.borderPx) or 1
    out.shadowAlpha, out.shadowPx = tonumber(t.shadowAlpha) or 0, tonumber(t.shadowPx) or 0
    out.backAlpha = tonumber(t.windowAlpha) or 1
    if t.windowTint ~= "daylight" and fn(S, "BackColor") then out.back = copyColor(S.BackColor({ scope, path })) end
    return out
end

-- The part shell s is a box of, as scope and path, or nil for any other.
function Shells.Part(s)
    if not fn(DUI.Style, "LookPath") then return nil end
    local scope, path = DUI.Style.LookPath(s.opts.look)
    if scope and OWN[scope] and OWN[scope][path] then return scope, path end
end

-- Calls changed(scope, path) after a setting of such a part's look changed. As the player turns its global style off, Daylight UI starts the
-- look from its General page, and what is still as there starts from what PenUltimate UI draws now in its place: start(scope, path) gives that by key.
function Daylight.OnOwnLook(start, changed)
    return Daylight.Windows.OnSetting(function(scope, path, value)
        if not OWN[scope] or type(path) ~= "string" then return end
        local at, key = path:match("^(.+)%.([^%.]+)$")
        if OWN[scope][path] then at = path end
        if not (at and OWN[scope][at]) then return end
        if key == "global" and value == false then
            for k, v in pairs(start(scope, at) or {}) do
                local full = at .. "." .. k
                local now = Daylight.Setting(scope, full)
                if Daylight.IsDefault(scope, full) or now == Daylight.Setting("general", k) then Daylight.SetSetting(scope, full, v) end
            end
        end
        changed(scope, at)
    end)
end

-- Whether the boxes fit this Daylight UI, asked by every hook.
function Shells.Fits() return Daylight.Fit.Ok("boxes") end

function Shells.Available() return core() ~= nil and fn(ns.me, "Hook") ~= nil end

-- == What a border color is ==
--
-- Told by the call that painted it and the table it was handed, never by its numbers. Daylight UI's resting border, its plain hairline and its
-- accent are PenUltimate UI's to color. Any other color is kept.

local plain = setmetatable({}, WEAK)                -- a table Daylight UI draws a resting border from -> true
local accent                                        -- shell -> the color table Style.LightShell left on it
local states                                        -- shell -> "rest", "accent" or "kept", as a skinned button's painter last said, or false

-- The color table to keep on shell s's border and the pair it sweeps between, if any. Else nil, nil and whether the border is lit in the accent.
function Shells.Signal(s)
    local o, is = s.opts, states[s]
    local pair = type(o.borderPair) == "table" and o.borderPair or nil
    local c = o.borderColor or (DUI.Style.IsHeavy(s) and o.bandColor) or (pair and pair[1])
    if type(c) ~= "table" or is == "rest" or is ~= "kept" and plain[c] then return nil end
    if is == "accent" or accent[s] == c then return nil, nil, true end

    -- A bubble keeps its shell's options as its look, made with the hairline in them (Chat Bubbles.lua 121-125).

    if is == nil then
        states[s] = false
        plain[c] = s:GetParent().look == o or nil
        if plain[c] then return nil end
    end
    return c, pair
end

-- After each layout, recolor and corner cut of a shell: laid(s), painted(s), cut(frame). painted(s) runs too when what the color is changed and
-- the color did not. The hooks' handles, or nil when one was refused.
function Shells.Hook(laid, painted, cut)
    local S = Shells.Available() and core()
    if not S then return nil end
    accent, states = setmetatable({}, WEAK), setmetatable({}, WEAK)
    plain[S.BAND_LIT or NONE] = true
    local function light(on)
        return function(s)
            local c, was = s.opts.borderColor, accent[s]
            accent[s] = on and c or nil
            if on ~= (was ~= nil and was == c) then painted(s) end
        end
    end
    local list = {
        { S, "LayoutShell", laid }, { S, "PaintShellColors", painted }, { S, "CutShell", cut },
        { S, "SetShellColors", light(false) }, { S, "LightShell", light(true) },
    }

    -- The one painter of a skinned button's border (ActionBars Skin.lua 917-983). p: the button's shell, look and state. color: the table the
    -- painter is handed. The accent is a resting border when it is the look's Border color and nothing lights the button.

    local ok, bars = guard(DUI.GetModule, DUI, "ActionBars")
    local K, A = ok and type(bars) == "table" and type(bars.ns) == "table" and bars.ns.Skin or nil, DUI.ActionButtonLook
    local function button(p, color)
        local s, L, why = p.back, p.L or NONE, p.borderState
        if type(s) ~= "table" or not s.opts then return end
        local lit, is = color == A.LIT, "kept"
        if color == A.NORMAL or color == p.rest or lit and not why and L.borderColor == "accent" then
            is = "rest"
        elseif lit or why == "hover" and L.hoverBorderMode == "accent" or why == "pressed" and L.pressBorderMode == "accent" then
            is = "accent"
        end
        if states[s] == is then return end
        states[s] = is
        painted(s)
    end
    if K and Daylight.Fit.Ok("barborders") then
        list[6] = { K, "PaintBorder", function(_, p) button(p, p.color) end }
        list[7] = { A, "PaintBorder", button }

        -- Buttons painted before now. Another addon's is known by the shared look's own color.

        for s in S.Shells() do
            local p = call(K.GetParts, s:GetParent())
            if type(p) == "table" and p.back == s then button(p, p.color) end
        end
        plain[(call(K.LookFor) or NONE).borderCustom or NONE] = true
    end
    for i, e in ipairs(list) do
        list[i] = quietly(ns.me.Hook, e[1], e[2], e[3])
        if type(list[i]) ~= "table" then
            for j = 1, i - 1 do Daylight.Windows.Unhook(list[j]) end
            return nil
        end
    end
    return list
end

-- Every shell there is now, as a list.
function Shells.All()
    local out, S = {}, core()
    if S then guard(function() for s in S.Shells() do out[#out + 1] = s end end) end
    return out
end

function Shells.Of(frame)
    local S = core()
    return S and call(S.GetShell, frame) or nil
end

-- The pieces Daylight UI makes with a shell (Style.lua 1268-1344), and those it adds later: the band's corner caps, a cut
-- corner's lines, a gradient edge's stops, the border glow's rings.
local pieces = setmetatable({}, WEAK)
local SETS = { "border", "fillet", "slantFill", "lineSlant", "band", "bandSlant", "shadow" }
local LATER = { "bandCap", "cutEdge", "holeParts" }

local function piecesOf(s)
    local out = pieces[s]
    if out then return out end
    out = {}
    local function add(t) if t and Daylight.Fit.Pieces({ t }) then out[#out + 1] = t end end
    for _, name in ipairs({ "bg", "lit", "bevelTop", "bevelBottom" }) do add(s[name]) end
    for _, name in ipairs(SETS) do
        for _, t in pairs(s[name] or NONE) do add(t) end
    end
    pieces[s] = out
    return out
end

local glow = {}

-- Whether piece t shows, and whether retail hides that from addons: such a piece counts as shown.
local function showing(t)
    local v = t:IsShown()
    if secretValue(v) then return true, true end
    return v == true, false
end

-- Hides Daylight UI's pieces of shell s and notes them in list as the shell's styleHid, which its next layout shows again (Style.lua
-- 2662-2666). A picked shell style's own list comes first in it (list.first entries) and its layer hides (2384-2424). cut: Daylight UI just
-- showed or hid the cut corner's lines, so they are noted anew. list.unread: a piece's state could not be read.
function Shells.Hide(s, list, cut)
    local S, had = DUI.Style, s.styleHid
    if had ~= list then
        for i = #list, 1, -1 do list[i] = nil end
        for i = 1, #(had or NONE) do list[i] = had[i] end
        list.style, list.first, list.unread = had, #list, false
        list.layer = s.styleLayer ~= nil and showing(s.styleLayer)
    elseif cut and s.cutEdge then
        for i = #list, list.first + 1, -1 do
            if list[i] == s.cutEdge.outline or list[i] == s.cutEdge.band then table.remove(list, i) end
        end
    end
    local n = #list
    local function away(t)
        local on, unread = showing(t)
        if on then
            t:Hide()
            if unread and tContains(list, t) then return end
            list.unread = list.unread or unread
            n = n + 1
            list[n] = t
        end
    end
    local made = piecesOf(s)
    for i = 1, #made do away(made[i]) end
    for _, name in ipairs(LATER) do
        for _, t in pairs(s[name] or NONE) do away(t) end
    end
    for _, set in ipairs({ s.border, s.band }) do
        for _, key in ipairs({ "TOP", "BOTTOM" }) do
            for _, t in ipairs(S.EdgePieces(set[key]) or NONE) do away(t) end
        end
    end
    if s.glow and DUI.ShellGlow then
        for i = #glow, 1, -1 do glow[i] = nil end
        DUI.ShellGlow.Pieces(s, glow)
        for i = 1, #glow do away(glow[i]) end
    end
    if s.styleLayer then s.styleLayer:Hide() end
    s.styleHid = list
end

-- == The border glow ==
--
-- Daylight UI's Border glow (ShellGlow.lua), which its General page and each section set, round a border of PenUltimate UI's: its functions make,
-- place and paint rings of its light, on PenUltimate UI's square outline and in PenUltimate UI's color. Off there, no ring is made.

local rings = setmetatable({}, WEAK)                -- region a glow lies round -> { wide, tight }: a ring's eight textures each

local function glows()
    local S, G = core(), DUI.ShellGlow
    if not (S and fn(S, "PlaceSoftRing") and fn(S, "WindowSlotOf") and type(S.SHELL_ART) == "table" and S.SHELL_ART.HALO) then return nil end
    for _, name in ipairs({ "Of", "OfLook", "MakeRing", "PaintRing", "TightPx" }) do
        if not fn(G, name) then return nil end
    end
    return S, G
end

-- Shell s's glow, or General's for "general": { px, a, tight, blend }, or nil for none. A box inside a window has none, which Daylight UI
-- itself notes only as it lays the shell out.
local function glowOf(S, G, s)
    if s == "general" then return G.OfLook(DUI.DB.General()) end
    local spec = not s.lean and G.Of(s)
    if not spec then return nil end
    if s.opts.window or s.opts.glowFrom then return spec end
    local owner = s:GetParent():GetParent()
    return not (owner and S.WindowSlotOf(owner)) and spec or nil
end

local function ringAway(set)
    for _, t in pairs(set or NONE) do t:Hide() end
end

function Shells.GlowAway(at)
    local r = rings[at]
    if not r then return end
    ringAway(r.wide)
    ringAway(r.tight)
end

-- Draws the glow of shell s ("general": General's own; false: none) round region at, as textures of host, from color lo at its left end to hi
-- at its right one.
function Shells.Glow(host, at, s, lo, hi)
    local S, G = glows()
    local spec = S and s and glowOf(S, G, s)
    if not spec then return Shells.GlowAway(at) end
    local r = rings[at] or {}
    rings[at] = r
    local own = at == s
    local geo = own and s.geo or NONE
    local high = Shells.High(at) or geo.H or 1
    geo = { T = 0, R = 0, angled = geo.angled or NONE, under = geo.under, cut = geo.cut or 0, sl = geo.sl, joined = geo.joined,
        H = high, refH = geo.joined and geo.refH or high, seamT = geo.seamT, seamB = geo.seamB }
    local corner = own and S.GetCut(s:GetParent()) or 0
    local function ring(name, px, a)
        if a <= 0 then return ringAway(r[name]) end
        local set = r[name] or G.MakeRing(host, true)
        r[name] = set
        S.PlaceSoftRing(at, set, DUI.Pixel.Px(at, px), geo, S.SHELL_ART.HALO)
        if corner > 0 or r.cut then
            r.cut = true
            S.CutCorner(s:GetParent(), corner, set.BOTTOM, set.RIGHT, set.BOTTOMRIGHT)
        end
        G.PaintRing(set, lo, hi, a, spec.blend)
    end
    ring("wide", spec.px, spec.a)
    ring("tight", G.TightPx(spec), spec.tight)
end

-- Daylight UI's own glow of shell s, which keeps its place there, in color c. The white line it can have along the middle of Daylight UI's
-- border is clear, since that border is.
function Shells.TintGlow(s, c)
    local g = s.glow
    if not (g and g.on) then return end
    local S, G = glows()
    local spec = S and G.Of(s)
    if not spec then return end
    G.PaintRing(g.wide, c, c, spec.a, spec.blend)
    if g.tight and spec.tight > 0 then G.PaintRing(g.tight, c, c, spec.tight, spec.blend) end
    for _, t in pairs(g.core or NONE) do ns.Render.Paint(t, c, 0) end
end

-- Whether shell s still holds what list hid: no layout of Daylight UI's ran since.
function Shells.Held(s, list) return s.styleHid == list end

-- A recolor shows the band's lit line again (Style.lua 1970).
function Shells.HideLit(s) s.lit:Hide() end

-- Shell s back as Daylight UI drew it, at once and with no layout: the pieces PenUltimate UI hid and a picked style's layer shown, what that style
-- hides left hidden, its colors painted again. Without the fit check only the pieces show. A list with a piece whose state could not be
-- read has Daylight UI lay the shell out, which decides each piece anew.
function Shells.Show(s, list)
    local S, first = core(), list.first or 0
    local ours = s.styleHid == list
    if ours then
        for i = first + 1, #list do list[i]:Show() end
        s.styleHid = list.style
        if list.layer and s.styleLayer then s.styleLayer:Show() end
    end
    if S then S.PaintShellColors(s) end
    if ours then
        for i = 1, first do list[i]:Hide() end
        if S and list.unread then S.LayoutShell(s) end
    end
end

-- Marks a hidden shell to be laid out as it next shows, as Daylight UI's own restyle does (Style.lua 4786). False for one on the screen, or one
-- Daylight UI can give no such script.
function Shells.Later(s)
    if s.alwaysLayout or s:IsVisible() then return false end
    s.dirty = true
    return true
end

-- Shell s's height, or nil while it has none or it cannot be read. Daylight UI's own note of it (geo.H) is 1 for a box laid out before it had a
-- place, as BigWigs' bars are (its Bars.lua styles a bar, then anchors it).
function Shells.High(s)
    local h = s:GetHeight()
    return ns.Geometry.Readable(h) and h > 0 and h or nil
end

-- What Daylight UI draws on shell s: whether it has a border and a background, its angled ends (left, right, under, cut and the
-- height they span, nil while it has none; pastLeft and pastRight, how far in each starts), its cut corner, its border's opacity, and the background's when its maker asked for one. Filled into t.
function Shells.Read(s, t)
    local S, o, geo = DUI.Style, s.opts, s.geo or NONE
    local _, bgA = Tips.Back(s)

    -- A box's maker can fade the background itself (InfoPanel Drawer.lua 158, 841).

    local faded = s.bg and s.bg:GetAlpha()
    if secretValue(faded) or type(faded) ~= "number" then faded = 1 end
    local alpha = o.noBorder and 0 or o.borderAlpha or S.ShellLook(s).borderAlpha
    t.alpha = alpha or 1
    t.border = (geo.T or 0) > 0 and t.alpha > 0
    t.back = o.noBackground ~= true and bgA * faded > 0
    t.own = faded < 1 and bgA * faded or o.bgAlpha
    local ends = geo.angled or NONE
    t.left, t.right = ends.left == true, ends.right == true
    t.under, t.cut, t.high, t.pastLeft, t.pastRight = geo.under, geo.cut or 0, Shells.High(s), 0, 0

    -- An end that carries on another frame's angle (a power line or cast bar hung under its unit frame) has the cut over both together,
    -- refH high, and starts part of the way in. A dropped end's angle starts that much lower (Style.lua 123-127, 2539-2556).

    local ref = geo.joined and geo.sl and geo.sl.ref
    if ref and t.high then
        local function past(side)
            local drop = ref.drop
            if type(drop) == "table" then drop = drop[side] end
            return geo.cut * math.max(0, geo.refH - (tonumber(drop) or 0) - t.high) / geo.refH
        end
        t.cut, t.pastLeft, t.pastRight = geo.cut * t.high / geo.refH, past("left"), past("right")
    end
    t.corner = s.cutEdge and S.GetCut(s:GetParent()) or 0
    return t
end

-- Textures of PenUltimate UI's on shell s follow its cut corner, size across (Style.CutCorner).
function Shells.Cut(s, size, list) DUI.Style.CutCorner(s:GetParent(), size, unpack(list)) end

-- The speech bubble whose box shell s is (internal Chat Bubbles.lua 102-145): { frame, words (its font string), band (the accent line),
-- tail (the tail's frame), slope (the tail's last line) }. False for any other box, nil for a bubble with no tail yet.
function Shells.Bubble(s)
    local f = s:GetParent()
    if f.look ~= s.opts then return false end
    local tail = type(f.tail) == "table" and f.tail
    if not (tail and f.band and tail.slope and f.text) then return nil end
    return fn(tail, "SetShown") and Daylight.Fit.Pieces({ f.band, tail.slope, f.text })
        and { frame = f, words = f.text, band = f.band, tail = tail, slope = tail.slope }
end

-- Calls cb() each time Daylight UI has painted bubble b (Shells.Bubble): the tail's slope is the last thing it colors (Bubbles.lua 180-181).
-- What it says is kept as b.text and b.color, the game's color for it, and b.new is set with each new line.
function Shells.OnBubble(b, cb)
    b.text, b.color, b.new = b.words:GetText(), { b.words:GetTextColor() }, true
    hooksecurefunc(b.words, "SetText", function(_, text) b.text, b.new = text, true end)
    hooksecurefunc(b.words, "SetTextColor", function(_, r, g, bl) b.color = { r, g, bl } end)
    hooksecurefunc(b.slope, "SetColorTexture", cb)
end

-- How high Daylight UI has bubble b's words, in physical px.
function Shells.BubbleWords(b) return (Daylight.Chat.Setting("bubbleSize") or 12) / ns.Geometry.Px(b.frame, 1) end

-- Daylight UI's own words, accent line and tail of bubble b, away or back.
function Shells.BubbleOwn(b, on)
    b.words:SetAlpha(on and 1 or 0)
    b.tail:SetShown(on)
    b.band:SetShown(on and Daylight.Chat.Setting("bubbleBand") ~= 0)
end

-- Daylight UI lays out and paints the bubbles on the screen again (internal Bubbles.Refresh).
function Shells.RedrawBubbles()
    local chat = windowModule("Chat")
    call(fn(chat and chat.Bubbles, "Refresh"))
end

-- Calls cb(s) after each change of shell s's size. False for a shell that takes no script: Daylight UI keeps those free of one, for the game
-- shows their frames itself (Style.lua 1379-1390).
function Shells.OnSized(s, cb)
    if s.alwaysLayout then return false end
    return (guard(s.HookScript, s, "OnSizeChanged", cb)) == true
end

-- The frames f sits in, f first, at most 16: at[i] the global name of the i-th or false; names the names there are, nearest first; own f's
-- own; top the frame past the last. A forbidden or unreadable frame ends the walk. In controller mode Daylight UI builds its settings pages in
-- an unnamed frame off the screen (Options/Panel.lua 1160-1168), which counts as the settings window here.
function Shells.Chain(f)
    local out = { at = {}, names = {} }
    local offstage = type(DUI.OptionsPanel) == "table" and DUI.OptionsPanel.offstage
    for i = 1, 16 do
        if type(f) ~= "table" or Tips.Forbidden(f) then break end
        local ok, name = guard(f.GetName, f)
        if not ok then break end
        if f == offstage then name = "DaylightUIOptions" end
        out[i], out.at[i] = f, false
        if type(name) == "string" and not secretValue(name) then
            out.at[i], out.names[#out.names + 1] = name, name
            if i == 1 then out.own = name end
        end
        ok, f = guard(f.GetParent, f)
        if not ok then break end
    end
    out.top = f
    return out
end

-- Whether frame f still sits in the frames of chain.
function Shells.SameChain(f, chain)
    for i = 1, #chain do
        if f ~= chain[i] or Tips.Forbidden(f) then return false end
        f = f:GetParent()
    end
    return f == chain.top
end

-- Whether Daylight UI made frame f as a window (Style.Shell's opts.window).
function Shells.Headed(f)
    local s = Shells.Of(f)
    return s ~= nil and s.opts.window ~= nil
end

-- Whether f is a panel of PrettyTooltip's or the tab above one, by the skin that dresses them (internal Skins PrettySkin.IsPanel,
-- Packs/Addons/PrettyTooltip.lua 62). It borders both in the item's or the spell school's color.
function Shells.Pretty(f, up)
    local skins = windowModule("Skins")
    local P = skins and skins.PrettySkin
    if not fn(P, "IsPanel") then return false end
    return P.IsPanel(f) == true or P.IsPanel(up) == true
end

-- Whether shell s is a part of the box round the map (Daylight.Minimap.SHELLS), by the public parts.
function Shells.MapBox(s)
    for _, box in pairs(Daylight.Minimap.Shells()) do if box == s then return true end end
    return false
end

-- The section whose look a shell follows (Style.LookPath): "Tooltip", "Chat", "Nameplates", or nil. A look with no section is a sample of
-- one of Daylight UI's themes.
function Shells.Section(s)
    local look = s.opts.look
    if type(look) == "table" then return look[1], look[1] == nil or s.opts.shellStyle ~= nil end
    return type(look) == "string" and look or nil, s.opts.shellStyle ~= nil
end

function Shells.Lean(s) return s.lean == true end

local function isButton(f)
    if type(f) ~= "table" then return false end
    local ok, yes = guard(f.IsObjectType, f, "Button")
    return ok and yes == true
end

Shells.IsButton = isButton

-- Whether shell s is a button's box: its frame is a button, or is an unnamed frame straight on one (a micro button's, a minimap button's, a
-- totem's tab). A headed panel is a window even on a button (Chat Tiles.lua 565). chain: Shells.Chain of its frame.
function Shells.Button(s, chain)
    if s.opts.window ~= nil then return false end
    return isButton(chain[1]) or chain.at[1] == false and isButton(chain[2])
end

-- Whether frame f is a background Daylight UI draws behind an action bar.
function Shells.BarPanel(f)
    for _, p in pairs(Daylight.ActionBars.Panels() or NONE) do if p == f then return true end end
    return false
end

-- Whether shell s is a bag or bank slot's: Daylight UI makes those from Items.SHELL (Bags Items.lua 27-37). Only the shell's options are
-- read, for a secure slot is left alone in a fight.
function Shells.Slot(s)
    local bags = windowModule("Bags")
    local like = bags and type(bags.Items) == "table" and bags.Items.SHELL
    if type(like) ~= "table" then return false end
    for k, v in pairs(like) do if s.opts[k] ~= v then return false end end
    return true
end
end
everyShell()
end

-- == Every button (internal: core Options/Widgets.lua and the Skins' Kit.lua; docs/tasks/global-controls.yaml) ==
--
-- What PenUltimateUI/Windows/WindowButtons.lua reaches, under Daylight.Fit's checks and the parts' own guards. Daylight UI draws a button in two ways:
-- - Widgets.ButtonLook(b, s): outline, band, fill and lit line on b, its state in s (b itself, or a table beside a game's button).
-- - Kit.Shell(host, "control"): four edges and a background on a game's or an addon's page, art or icon button, or on a frame round its icon.
-- A button is described by { frame (whose textures they are), button, pieces, again (the piece Daylight UI shows again by itself, its
-- place in pieces), s (ButtonLook's state) or shell (the Kit's) }.

do
local function everyButton()
local Buttons = {}
Daylight.Buttons = Buttons

local guard = Daylight.Fit.Guard("buttons")

local function widgets() return Daylight.Fit.Ok("buttons") and DUI.Widgets or nil end

-- Whether the buttons fit this Daylight UI, asked by every hook.
function Buttons.Fits() return Daylight.Fit.Ok("buttons") end

function Buttons.Available() return widgets() ~= nil and Daylight.Shells.Available() end

-- The Skins' namespace and its Kit, once their addon is loaded, whether or not the module is on yet.
local function kit()
    if not Daylight.Fit.Ok("skins") then return nil end
    local ok, mod = guard(DUI.GetModule, DUI, "Skins")
    local skins = ok and type(mod) == "table" and mod.ns
    if type(skins) ~= "table" then return nil end
    return skins.Kit, skins
end

Buttons.Kit = kit

local function looked(b, s)
    if not (type(s) == "table" and type(s.trace) == "table" and s.outline and s.band and s.fill and s.lit and s.Paint and s.Light) then return nil end
    local pieces = { s.outline, s.band, s.fill, s.lit }
    return Daylight.Fit.Pieces(pieces) and { frame = b, button = b, s = s, trace = s.trace, pieces = pieces, again = 4 } or nil
end

-- The button a Kit shell is on or lies round (Kit.Outline's holder is the button's own child), or nil. A check box is no button.
local function buttonAt(host)
    for _ = 1, 2 do
        if type(host) ~= "table" or Tips.Forbidden(host) then return nil end
        local ok, kind = guard(host.GetObjectType, host)
        if ok and (kind == "Button" or kind == "DropdownButton") then return host end
        ok, host = guard(host.GetParent, host)
        if not ok then return nil end
    end
end

local function boxed(shell)
    if not (type(shell) == "table" and shell.lite and shell.host and shell.bg) then return nil end
    local button = buttonAt(shell.host)
    if not button then return nil end
    local e = shell.edges
    local pieces = { e[1], e[2], e[3], e[4], shell.bg }
    return Daylight.Fit.Pieces(pieces) and { frame = shell.host, button = button, shell = shell, pieces = pieces, again = 5 } or nil
end

-- Whether button d can be clicked, and whether it is the primary action. Daylight UI and plugins also turn a button off with the game's
-- own Disable alone (QoL Trainer.lua 68).
function Buttons.State(d)
    local ok, live = guard(d.button.IsEnabled, d.button)
    if not ok or secretValue(live) then live = true end
    return live ~= false and not (d.s and d.s.off), d.s ~= nil and d.s.main == true
end

-- Runs f now and once a scale setting just changed is in use: while a slider is held a module takes it up to HELD_EVERY later, after a
-- fight if one began (Core.lua 1048-1066). key: one waiting call a caller (Daylight.AfterCombat).
function Buttons.AfterScale(f, key)
    f()
    C_Timer.After(2 * (DUI.HELD_EVERY or 0.1), function() Daylight.AfterCombat(f, key or "buttons.scale") end)
end

-- One pixel at button d's scale.
function Buttons.Unit(d) return DUI.Pixel.Unit(d.frame) end

-- What each callback of on hears of button d, for as long as it lives: painted(d) after Daylight UI painted it or showed its piece again,
-- stated(d) after it was turned on or off, over(d, hot) as the pointer comes and goes.
function Buttons.Watch(d, on)
    if d.shell then
        hooksecurefunc(d.pieces[d.again], "Show", function() on.painted(d) end)
        return Buttons.WatchTrace(d, on.over)
    end
    hooksecurefunc(d.s, "Paint", function() on.painted(d) end)
    hooksecurefunc(d.s, "Light", function(hot) on.over(d, hot == true) end)
    hooksecurefunc(d.trace, "Snap", function() on.over(d, false) end)

    -- The Skins paint a game's button as it is turned on or off. One of Daylight UI's or a plugin's own has no such script.

    if d.s ~= d.frame or d.frame:IsProtected() then return end
    for _, name in ipairs({ "Enable", "Disable", "SetEnabled" }) do hooksecurefunc(d.frame, name, function() on.stated(d) end) end
end

-- The hover trace of a Kit button d, once Daylight UI made one: over(d, hot) as it runs.
function Buttons.WatchTrace(d, over)
    local K = not d.trace and kit()
    local tr = K and K.TraceOf(d.button)
    if type(tr) ~= "table" then return end
    d.trace = tr
    hooksecurefunc(tr, "To", function(hot) over(d, hot == true) end)
    hooksecurefunc(tr, "Snap", function() over(d, false) end)
end

-- == A button's hover trace and main action's glow in another color ==
--
-- Daylight UI draws both in its accent (Options/Widgets.lua W.Trace, W.Glow, W.GlowAround). Their motion, timing, size, style and strength
-- stay its own. The trace's strips are colored after each of its steps. A glow reads its two colors from a table at each step, so it is
-- handed another table and nothing runs as it moves. A glow lit in its caller's own color keeps that.

local inks = setmetatable({}, { __mode = "k" })     -- a button, and its trace -> { color, color } while recolored
local around = setmetatable({}, { __mode = "kv" })  -- the frame a glow of W.GlowAround runs round -> the table that holds its lights
local followed = setmetatable({}, { __mode = "k" }) -- the traces whose steps are followed
local given = setmetatable({}, { __mode = "k" })    -- a recolored button -> the two colors Daylight UI gives its glow
local ink                                           -- the pair made last: every button shares one

local ACROSS, STRIPS = { "top", "bottom" }, { "top", "right", "left", "bottom" }

-- A trace -> whether it stays unseen: it runs square, so on a button with slanted ends it would stand out past them.
local still = setmetatable({}, { __mode = "k" })

-- With a gradient accent the top and bottom strips are drawn as a gradient, and take the color as one: a vertex color can leave the old one.
local function tintTrace(tr)
    if still[tr] ~= nil then for _, k in ipairs(STRIPS) do tr[k]:SetAlpha(still[tr] and 0 or 1) end end

    -- A color painted after this would bring its opacity back.

    if still[tr] then
        for _, g in ipairs(tr.gleams) do g:Hide() end
        return
    end
    local c = inks[tr]
    if not c or tr.p <= 0 then return end
    local Render, swept = ns.Render, DUI.Style.AccentPair() ~= nil
    Render.Paint(tr.left, c[1])
    Render.Paint(tr.right, c[1])
    for _, k in ipairs(ACROSS) do
        if swept then Render.PaintPair(tr[k], c[1], c[2]) else Render.Paint(tr[k], c[1]) end
    end
end

-- A lit glow drawn again where its clock stands, in the pair c.
local function tintGlow(host, c)
    host.glowColors = c
    local clock = host.glowDriver
    if clock:IsShown() then clock:GetScript("OnUpdate")(clock, 0) end
end

-- The glow of button b, one of Daylight UI's or a plugin's, in the pair c (nil: Daylight UI's again). Daylight UI writes its colors to
-- glowColorsKept each time it lights the glow, then draws from it: what it writes goes to given, and what it reads is c.
local function inkGlow(b, c)
    local own = given[b] or b.glowColorsKept or {}
    given[b] = c and own or nil
    b.glowColorsKept = c and setmetatable({}, { __index = c, __newindex = own }) or own
    if b.glowDriver then tintGlow(b, b.glowColorsKept) end
end

-- == A main action's own call ==
--
-- While PenUltimate UI moves a button itself (ButtonMotion.lua) Daylight UI's glow on it stays out: its clock is stopped and its lights hidden each
-- time it is lit. Whether it would be lit is still Daylight UI's to say.

local calling = setmetatable({}, { __mode = "k" })  -- a button -> whether Daylight UI has it glow
local hushed = setmetatable({}, { __mode = "k" })   -- a button -> true while its glow stays out

local function hush(host)
    host.glowDriver:Hide()
    for pool in pairs(host.glowUse) do for _, t in ipairs(pool) do t:Hide() end end
end

-- The glow whose lights are host's, on again where its clock stands.
local function unhush(host)
    host.glowDriver:Show()
    host.glowDriver:GetScript("OnUpdate")(host.glowDriver, 0)
end

-- Daylight UI lights a glow again as its button shows, so one that calls already is told of too.
local function noteCall(b, on)
    on = on == true
    if not on and not calling[b] then return end
    calling[b] = on
    ns.ButtonMotion.Called(b)
end

-- Whether button b is a main action whose glow Daylight UI has on.
function Buttons.Calls(b) return calling[b] == true end

-- Keeps Daylight UI's glow on button b out, or lets it back.
local function setHushed(b, on)
    if (hushed[b] == true) == on then return end
    hushed[b] = on or nil
    for _, host in ipairs({ b, around[b] }) do
        if host.glowDriver and (on or calling[b]) then (on and hush or unhush)(host) end
    end
end

-- Followed from the start, so a glow already running as the look goes on is known. While the look is off it is only noted.
local W = widgets()
if fn(W, "Glow") then
    hooksecurefunc(W, "Glow", function(b)
        noteCall(b, b.glowLive)
        if hushed[b] and b.glowDriver then guard(hush, b) end
    end)
end
if fn(W, "GlowAround") then
    hooksecurefunc(W, "GlowAround", function(host, on, shape)
        local frame = on and shape and shape.frame
        if not frame then
            if host.glowFrame and around[host.glowFrame] == host then noteCall(host.glowFrame, false) end
            return
        end
        noteCall(frame, not shape.lo and host.glowDriver ~= nil and host.glowDriver:IsShown())
        if hushed[frame] and not shape.lo and host.glowDriver then guard(hush, host) end
        around[frame] = not shape.lo and host or nil
        local c = inks[frame]
        if c and not shape.lo and host.glowDriver then guard(tintGlow, host, c) end
    end)
end

-- Button b's trace tr (nil: none yet) and glow in color, or in Daylight UI's again (nil). leans: the button's ends are slanted. moved:
-- PenUltimate UI moves the button itself, so neither shows.
function Buttons.Ink(b, tr, color, leans, moved)
    moved = color ~= nil and moved == true
    leans = color ~= nil and (leans == true or moved)
    setHushed(b, moved)
    local turned = tr and (still[tr] or false) ~= leans
    if turned then still[tr] = leans end
    if color and not (ink and ink[1] == color) then ink = { color, color } end
    local c = color and ink or nil
    if tr and inks[tr] ~= c then
        inks[tr] = c
        if not followed[tr] then
            followed[tr] = true
            hooksecurefunc(tr, "Draw", function() tintTrace(tr) end)
        end
        local light = color or DUI.Widgets.BUTTON.gleam.color
        for _, g in ipairs(tr.gleams) do ns.Render.Paint(g, light) end
        if c then tintTrace(tr) elseif tr.p > 0 then tr.Draw(tr.p, tr.gleams[1]:IsShown()) end
    end
    if turned then tintTrace(tr) end
    if inks[b] == c then return end
    inks[b] = c
    if tr and tr == b.trace then inkGlow(b, c) end
    local host = around[b]
    if host and host.glowDriver then tintGlow(host, c or host.glowColorsKept) end
end

-- The Skins' pale wash over a button of the game's under the pointer (Kit.HoverWash), which shows in one step: a texture in the layer the
-- client shows by itself, set in from the button's sides alike. Nil when there is none.
local function washOf(b)
    for _, t in ipairs({ b:GetRegions() }) do
        if t.GetDrawLayer and t:GetObjectType() == "Texture" and t:GetDrawLayer() == "HIGHLIGHT" and t:GetNumPoints() == 2 and t ~= b:GetHighlightTexture() then
            local _, _, _, x, y = t:GetPoint(1)
            local _, _, _, x2, y2 = t:GetPoint(2)
            if x > 0 and x == -y and x2 == -x and y2 == x then return t end
        end
    end
end

-- Keeps that wash off button d of the Skins' (on), or gives it back. It is looked for once the pointer is on the button (hot), as it shows.
function Buttons.Wash(d, on, hot)
    if not d.shell or not (d.wash or on and hot) then return end
    d.wash = d.wash or washOf(d.button)
    if d.wash then d.wash:SetAlpha(on and 0 or 1) end
end

-- Has close button b take the pointer from this far in from its own sides, in its units (out below 0), or, with none given, as Daylight UI has
-- it (Widgets.lua W.CloseReach). A protected one waits for the fight's end.
local reaches = setmetatable({}, { __mode = "k" })
function Buttons.Reach(b, left, right, top, bottom)
    local key = left and table.concat({ left, right, top, bottom }, ":") or nil
    if reaches[b] == key then return end
    reaches[b] = key
    local function set()
        if reaches[b] ~= key then return end
        if key then return b:SetHitRectInsets(left, right, top, bottom) end
        local w = widgets()
        if fn(w, "CloseReach") then w.CloseReach(b) end
    end
    if InCombatLockdown() and b:IsProtected() then return Daylight.AfterCombat(set) end
    set()
end

-- Calls each(button, x) for the X of every close button made from here on.
function Buttons.Crosses(each)
    local w, seen = widgets(), setmetatable({}, { __mode = "k" })
    if not (fn(w, "Close") and fn(w, "DressClose")) then return end
    hooksecurefunc(w, "Close", function(parent)
        guard(function()
            local b = select(-1, parent:GetChildren())
            if b and b.icon then each(b, b.icon) end
        end)
    end)
    hooksecurefunc(w, "DressClose", function(b)
        if seen[b] then return end
        seen[b] = true
        guard(function() each(b, w.DressClose(b)) end)
    end)
end

-- Follows the builders, for the session. on.made(d): a button Daylight UI made. on.toned(b): a button became the primary action or stopped
-- being it. on.boxed(shell, hot): a Kit shell's border painted, hot in the accent. on.scaled(): a game's window took a scale.
function Buttons.Follow(on)
    local K, skins = kit()
    local function after(t, name, f)
        if fn(t, name) then hooksecurefunc(t, name, function(...) guard(f, ...) end) end
    end
    after(widgets(), "ButtonLook", function(b, s)
        local d = looked(b, s or b)
        if d then on.made(d) else Daylight.Fit.Fault("buttons") end
    end)
    after(DUI.Win and DUI.Win.Parts, "Tone", on.toned)
    if not K then return end
    after(K, "Shell", function(host, look)
        local d = look == "control" and boxed(K.ShellOf(host))
        if d then on.made(d) end
    end)
    after(K, "Paint", function(shell, border)
        if shell then on.boxed(shell, border == K.SELECTED) end
    end)
    after(skins.WindowScale, "Apply", on.scaled)
end

-- Calls each(d) for every button, field, chip and tab (Controls.Finder) among the next n frames of the game after frame at (nil: from the
-- first), and gives the frame to go on after, or nil past the last. Daylight UI keeps no list of them, so a frame is asked by its fields and
-- the Kit's tables, with no call on it. A frame the client keeps from addons is passed over. One that raises
-- ends the call, and the next goes on after it.
function Buttons.Search(at, n, each)
    local open, K, skins = rawget(_G, "canaccesstable"), kit()
    local like, pill, control = K and K.LOOK.control, K and fn(skins.NeedRoll, "Pill"), Daylight.Controls.Finder()
    local function find(f)
        if rawget(f, "trace") then return looked(f, f) end
        if not K then return nil end
        local s = K.ButtonOf(f) or (pill and pill(f))
        if s then return looked(f, s) end
        s = K.ShellOf(f)
        if type(s) == "table" and s.lite and s.opts.bgAlpha == like.bgAlpha and s.opts.borderPx == like.borderPx then return boxed(s) end
    end
    guard(function()
        local f = at
        for _ = 1, n do
            f = EnumerateFrames(f)
            at = f
            if not f then return end
            local d = (open == nil or open(f) == true) and (find(f) or control(f))
            if d then each(d) end
        end
    end)
    return at
end
end
everyButton()
end

-- == Text banners (internal: QoL's LevelUp, ZoneTitle, RepBanner, LastLight and Flight, Quests' Progress and Look, UnitFrames' Pull;
-- Skins' CcAlert; docs/tasks/text-banners.yaml) ==
--
-- What PenUltimateUI/Popups/Banners.lua reaches, under Daylight.Fit's checks and the parts' own guards. A banner is one part, but for quest progress, whose three
-- rows are a part each:
--   { id, frame, middle = what a star's middle is, lead = Daylight UI's small words where PenUltimate UI draws its own, wide = the width its line reaches,
--     texts = { layer = font string }, veil = { what does not show in PenUltimate UI's look }, glow = { glow and flash },
--     bar = { bar, veil }, alert = { art = the icon's frame, icon, bar = what runs down, share = a sample's }, last = the text Daylight UI colors last in a show, kind = a quest line's, index = its row }

do
local function everyBanner()
local Banners = {}
Daylight.Banners = Banners

local MODULE = { level = "QoL", zone = "QoL", rep = "QoL", death = "QoL", flight = "QoL", quest = "Quests", pull = "UnitFrames", cc = "Skins" }
local TABLE = { level = "LevelUp", zone = "ZoneTitle", rep = "RepBanner", death = "LastLight", flight = "Flight", quest = "Progress", pull = "Pull",
    cc = "CcAlert" }

-- The mover each banner hangs on, whose scale it has. The crowd control alert hangs on the game's frame (Banners.AlertScale).
Banners.MOVER = { level = "qol.levelup", zone = "qol.zone", rep = "qol.rep", death = "qol.lastlight", flight = "qol.welcome",
    quest = "quests.progress", pull = "unitframes.pull", timeline = "boss.timeline" }

local function tableOf(id)
    if not Daylight.Fit.Ok("banner." .. id) then return nil end
    local ok, ns = guard(moduleNs, MODULE[id])
    local t = ok and type(ns) == "table" and ns[TABLE[id]]
    if type(t) == "table" then return t, ns end
    return nil
end

function Banners.Available(id) return tableOf(id) ~= nil end

local SLOT = { zone = "zoneTitleFont", flight = "flightFont" }

-- The font picked in Daylight UI for that banner alone, or nil.
function Banners.Font(id)
    local v = SLOT[id] and Daylight.Setting("QoL", SLOT[id])
    if isSecret(v) or type(v) ~= "string" or v == "general" then return nil end
    return v
end

-- General's Text size.
function Banners.TextScale()
    local v = Daylight.Setting("general", "fontScale")
    if isSecret(v) or type(v) ~= "number" or v <= 0 then return 1 end
    return v
end

-- == Colors that say something, or that the player picked in Daylight UI ==

local function rgb(t) return type(t) == "table" and type(t[1]) == "number" and t or nil end

-- A color setting of the zone title's in a zone of color status, or nil where Daylight UI draws its accent or a plain color. A line or a
-- subzone set to the name's color follows the zone's status with it.
local function zoneColor(path, status)
    local mode = Daylight.Setting("QoL", path)
    if mode == "zone" then return status end
    if mode == "custom" then return rgb(Daylight.Setting("QoL", path .. "Custom")) end
    if mode == "name" and Daylight.Setting("QoL", "zoneTitleColor") == "zone" then return status end
    return nil
end

local PVP_INK = { white = "VALUE", label = "LABEL" }

-- The color of a layer whose color is a setting of Daylight UI's (Style.BANNERS, setting), or nil: PenUltimate UI's stands in. frame: the banner
-- it is drawn on; a zone title's holds its zone's status color.
function Banners.Color(setting, frame)
    local c = zoneColor(setting, frame.pvpColor)
    if c or setting ~= "zoneTitlePvPColor" then return c end

    -- The PvP line has no color of PenUltimate UI's, so it keeps Daylight UI's plain ones.

    return DUI.Style.INK[PVP_INK[Daylight.Setting("QoL", setting)] or "TEXT"]
end

-- The sample's standing in its color (internal RepBanner.Color), or nil.
function Banners.StandingColor()
    local R = tableOf("rep")
    return fn(R, "Color") and rgb(call(R.Color, R.SAMPLE[2])) or nil
end

-- == The crowd control alert: the live one, its fading copy and the test mode's sample, each made when it is first needed ==

function Banners.AlertScale()
    local A = tableOf("cc")
    local v = A and A.game and A.game:GetScale()
    return not isSecret(v) and type(v) == "number" and v > 0 and v or 1
end

-- Calls cb(f) after Daylight UI laid out alert f. The hook, or nil.
function Banners.OnAlert(cb)
    local A = tableOf("cc")
    return A and fn(ns.me, "Hook") and quietly(ns.me.Hook, A, "Layout", function(f) guard(cb, f) end) or nil
end

-- Calls cb(f) as an effect lands on alert f, in place of Daylight UI's own short pop and slide of its pieces.
function Banners.OnAlertLand(cb)
    local A = tableOf("cc")
    return A and fn(ns.me, "Hook") and quietly(ns.me.Hook, A, "Land", function(f)
        guard(function()
            local pop = f.art.__duiPop
            if pop then pop:Stop() end
            DUI.Motion.Settle(f.words)
            cb(f)
        end)
    end) or nil
end

-- The seconds the effect that holds the player has left, or nil: it has no end, or the client hides it.
function Banners.HeldFor()
    local C, at = rawget(_G, "C_LossOfControl"), Constants and Constants.LossOfControlConsts
    local d = at and call(fn(C, "GetActiveLossOfControlData"), at.LOSS_OF_CONTROL_ACTIVE_INDEX)
    local left = not isSecret(d) and type(d) == "table" and d.timeRemaining
    return not isSecret(left) and type(left) == "number" and left or nil
end

-- Ends the fading copy f at once.
function Banners.EndCopy(f) f:Hide() end

-- Alert f as a part. The sample is laid out before Daylight UI names it.
function Banners.AlertPart(f)
    local A = tableOf("cc")
    local kind = f == A.frame and "frame" or f == A.ghost and "ghost" or "sample"
    return { id = "cc", frame = f, wide = 0, veil = {}, glow = {}, texts = { Name = f.name, Time = f.time },
        alert = { art = f.art, icon = f.icon, bar = f.bar, kind = kind, share = kind == "sample" and A.SAMPLE_FILL or nil } }
end

-- Whether frame is the icon of one of them.
function Banners.IsAlert(frame)
    local A = tableOf("cc")
    if not (A and frame) then return false end
    for _, key in ipairs({ "frame", "ghost", "sample" }) do if A[key] and A[key].art == frame then return true end end
    return false
end

local QUIET = { SILENCE = true, PACIFYSILENCE = true, SCHOOL_INTERRUPT = true }

-- Whether what holds the player stops only their casting. False where the client hides it.
function Banners.Quiet()
    local C, at = rawget(_G, "C_LossOfControl"), Constants and Constants.LossOfControlConsts
    local d = at and call(fn(C, "GetActiveLossOfControlData"), at.LOSS_OF_CONTROL_ACTIVE_INDEX)
    if isSecret(d) or type(d) ~= "table" or isSecret(d.locType) then return false end
    return QUIET[d.locType] == true
end

-- Takes Daylight UI's border off an alert's icon (on), or gives it back with its crop and its place.
function Banners.BareIcon(f, on)
    local S, A = DUI.Style, tableOf("cc")
    call(S.HideShell, S.GetShell(f.art), on)
    if on then return end
    call(S.CropIcon, f.icon)
    if A then call(A.Layout, f) end
end

-- Whether the death banner's main words are those of a return to life.
function Banners.Returned(s) return not isSecret(s) and s == DUI.L["Welcome back"] end

local BUILD = {
    level = function(L)
        local f = _G.DaylightUILevelUp
        return { frame = f, middle = f.roll, lead = f.label, wide = L.WIDTH, veil = { f.left, f.right, f.label }, glow = { f.haze, f.flare },
            texts = { Number = f.new, Old = f.old, Gains = f.gains, Talents = f.talents } }
    end,
    zone = function(Z)
        local f = _G.DaylightUIZoneTitle
        return { frame = f, wide = Z.WIDTH, veil = { f.left, f.right }, glow = { f.haze, f.gem, f.shine },
            texts = { Place = f.name, Sub = f.sub, Pvp = f.pvp }, last = f.pvp }
    end,
    rep = function(R)
        local f = _G.DaylightUIRepBanner
        local b = f.bar
        return { frame = f, wide = R.WIDTH, veil = { f.left, f.right }, glow = { f.haze },
            texts = { Tagged = f.standing, Faction = f.faction }, last = f.standing, bar = { bar = b, veil = function() return { b.track, b.fill, b.grain, b.trackGrain } end } }
    end,
    death = function(D)
        local f = _G.DaylightUILastLightTitle
        return { frame = f, wide = D.LINE_WIDTH, veil = { f.line.left, f.line.right }, glow = {},
            texts = { Name = f.name, Tagged = f.label } }
    end,
    flight = function(F)
        local f = _G.DaylightUIFlightWelcome
        return { frame = f, wide = F.WELCOME_W, veil = { f.left, f.right }, glow = { f.haze },
            texts = { Place = f.name, Tagged = f.label } }
    end,

    -- Daylight UI keeps the word under the number to itself: the only text of the frame's own.

    pull = function(P)
        local f, label = P.frame, nil
        for _, r in ipairs({ f:GetRegions() }) do if r:GetObjectType() == "FontString" then label = r end end
        return { frame = f, middle = P.num:GetParent(), wide = 0, veil = {}, glow = {}, texts = { Number = P.num, Tagged = label } }
    end,
    cc = function(A)
        local out = {}
        for _, key in ipairs({ "frame", "ghost", "sample" }) do if A[key] then out[#out + 1] = Banners.AlertPart(A[key]) end end
        return out
    end,
    quest = function(P)
        local out = {}
        for i, r in ipairs(P.rows) do
            out[i] = { frame = r, index = i, wide = P.W, veil = { r.tick }, glow = {}, texts = { Words = r.label, Count = r.count }, bar = { bar = r.bar } }
        end
        return out
    end,
}

-- Each banner's frame, by its global name, and the pieces of it BUILD reads.
local PIECES = {
    level = { "DaylightUILevelUp", "left right haze flare new old label gains talents" },
    zone = { "DaylightUIZoneTitle", "left right haze gem shine name sub pvp" },
    rep = { "DaylightUIRepBanner", "left right haze standing faction bar" },
    death = { "DaylightUILastLightTitle", "line name label" },
    flight = { "DaylightUIFlightWelcome", "left right haze name label body" },
}

-- Whether banner id's frame has its pieces; nil while Daylight UI has not made it. t: its table in Daylight UI.
local function whole(id, t)
    if id == "quest" then return true end
    if id == "cc" then
        if not t.game then return nil end
        for key in ("art icon name time bar"):gmatch("%S+") do if type(t.frame) ~= "table" or type(t.frame[key]) ~= "table" then return false end end
        return true
    end
    local f = id == "pull" and t.frame or PIECES[id] and rawget(_G, PIECES[id][1])
    if type(f) ~= "table" then

        -- Its mover comes with its frame, so a mover alone tells of a frame under another name.

        if call(fn(API, "GetMoverFrame"), Banners.MOVER[id]) then return false end
        return nil
    end
    if id == "pull" then return type(t.num) == "table" end
    for key in PIECES[id][2]:gmatch("%S+") do if type(f[key]) ~= "table" then return false end end
    return true
end

-- Whether a level up shows now (internal LevelUp.Showing).
function Banners.Leveling()
    local L = tableOf("level")
    return L ~= nil and call(fn(L, "Showing")) == true
end

-- Calls cb(lasts) after Daylight UI began to play a level up, which it holds for lasts seconds (internal LevelUp.Play). The hook, or nil.
function Banners.OnLevel(cb)
    local L = tableOf("level")
    if not (fn(L, "Play") and fn(ns.me, "Hook")) then return nil end
    return quietly(ns.me.Hook, L, "Play", function() guard(cb, not isSecret(L.HOLD) and type(L.HOLD) == "number" and L.HOLD or 6) end) or nil
end

-- Banner id's parts, or nil while Daylight UI has not made it. One it makes another way is off (Daylight.Fit).
function Banners.Parts(id)
    local t = tableOf(id)
    local is = t and whole(id, t)
    if not is then
        if is == false then Daylight.Fit.Break("banner." .. id) end
        return nil
    end
    local ok, out = xpcall(BUILD[id], keep, t)
    if not (ok and type(out) == "table") then
        Daylight.Fit.Break("banner." .. id)
        return nil
    end
    if out.frame then out = { out } end
    if not out[1] then return nil end
    for _, p in ipairs(out) do p.id = id end
    return out
end

-- Daylight UI makes the flight's banner at the first landing. Calls cb() after each of its two makers ran. The hooks, for Unhook.
function Banners.OnFlight(cb)
    local F = tableOf("flight")
    local out = {}
    for _, name in ipairs({ "Welcome", "WelcomeSample" }) do
        if fn(F, name) and fn(ns.me, "Hook") then out[#out + 1] = quietly(ns.me.Hook, F, name, function() cb() end) end
    end
    return out
end

-- Calls cb(row, kind) after Daylight UI drew a quest line on row ("count", "done" or "complete"; public me.Wrap). The hook, or nil.
function Banners.OnQuest(cb)
    local P = tableOf("quest")
    if not (fn(P, "Show") and fn(ns.me, "Wrap")) then return nil end
    return quietly(ns.me.Wrap, P, "Show", function(original, kind, ...)
        local row = original(kind, ...)
        if row then guard(cb, row, kind) end
        return row
    end) or nil
end

-- Lays a quest line's words, count and tick as one centered piece again, as Daylight UI does, once they have its font back. A secret line
-- has the row's width and is left alone.
function Banners.Fit(row)
    local words, count = row.label:GetText(), row.count:GetText()
    if isSecret(words) or isSecret(count) or words == nil then return end
    local w = row.label:GetStringWidth()
    if count and count ~= "" then w = w + 4 + row.count:GetStringWidth() end
    if row.tick:IsShown() then w = w + 4 + row.tick:GetWidth() end
    row.line:SetWidth(math.max(1, math.min(w, row:GetWidth())))
end

-- Takes a text's font from Daylight UI, or gives it back (internal Style.HoldFont: Daylight UI puts its own on again).
function Banners.HoldFont(fs, on)
    if fn(DUI.Style, "HoldFont") then guard(DUI.Style.HoldFont, fs, on) end
end

-- == A sample of each, for the Settings Preview ==
--
-- Each banner at rest, as Daylight UI lays it out, on frames of PenUltimate UI's: a part as Banners.Parts gives. The words are made up. Only what
-- shows once PenUltimate UI has dressed it is made, so Daylight UI's half lines are frames with a width alone.

local SAMPLE = {}

local function piece(parent, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f:SetPoint("CENTER")
    return f
end

local function words(parent, s, ...)
    local fs = ns.Render.Text(parent)
    fs:SetJustifyH("CENTER")
    if ... then fs:SetPoint(...) end
    fs:SetText(s)
    return fs
end

local function light(f, y, w, h, a)
    local t = ns.Render.Glow(f, DUI.MEDIA .. "char-glow.png")
    t:SetPoint("CENTER", f, "CENTER", 0, y)
    t:SetSize(w, h)
    t:SetAlpha(a)
    return t
end

local function inked(fs, c) ns.Render.TextColor(fs, c) end

function SAMPLE.level(L, host)
    local f = piece(host, L.WIDTH, 1)
    local roll = piece(f, 240, L.NUMBER + 10 + L.PAD * 2)
    roll:ClearAllPoints()
    roll:SetPoint("BOTTOM", f, "CENTER", 0, 6 - L.PAD)
    local sep = L.SEP
    local gains = words(f, table.concat({ "+18 Health", "+15 Mana", "+2 Strength", "+1 Stamina" }, sep), "TOP", f, "CENTER", 0, -12)
    return { frame = f, middle = roll, wide = L.WIDTH, glow = { light(f, 0, L.WIDTH * 1.1, L.HAZE, 0.45) },
        texts = { Number = words(roll, "28", "CENTER", roll, "CENTER", 0, 0), Gains = gains, Talents = words(f, "1 new talent point", "TOP", gains, "BOTTOM", 0, -6) } }
end

function SAMPLE.zone(Z, host)
    local f = piece(host, Z.WIDTH, 1)
    local name, sub = words(f, "Hillsbrad Foothills", "BOTTOM", f, "CENTER", 0, 6), words(f, "Tarren Mill", "TOP", f, "CENTER", 0, -8)
    local pvp = words(f, "(Contested Territory)", "TOP", sub, "BOTTOM", 0, -4)
    local haze, gem = light(f, 14, Z.WIDTH * 1.1, 90, 0), ns.Render.Solid(f, "OVERLAY")
    gem:SetTexture(Z.GEM)
    gem:SetPoint("CENTER")
    gem:SetSize(Z.GEM_SIZE, Z.GEM_SIZE)
    f.pvpColor = Z.COLORS.contested
    local function again()
        local size = Daylight.Setting("QoL", "zoneTitleNameSize")
        if isSecret(size) or type(size) ~= "number" then size = Z.NAME end
        haze:SetSize(Z.WIDTH * 1.1, size * 3.5)
        haze:SetAlpha(Daylight.Setting("QoL", "zoneTitleHaze") == true and Z.HAZE_ALPHA or 0)
        gem:SetShown(Daylight.Setting("QoL", "zoneTitleGem") == true)
        local on, subOn = Daylight.Setting("QoL", "zoneTitlePvP") ~= false, Daylight.Setting("QoL", "zoneTitleSub") ~= false
        sub:SetText(subOn and "Tarren Mill" or "")
        pvp:SetText(on and "(Contested Territory)" or "")
        pvp:ClearAllPoints()
        if subOn then pvp:SetPoint("TOP", sub, "BOTTOM", 0, -4) else pvp:SetPoint("TOP", f, "CENTER", 0, -8) end
        name:SetText(Daylight.Setting("QoL", "zoneTitleCaps") == true and "HILLSBRAD FOOTHILLS" or "Hillsbrad Foothills")
    end
    return { frame = f, wide = Z.WIDTH, glow = { haze, gem }, texts = { Place = name, Sub = sub, Pvp = pvp }, again = again }
end

function SAMPLE.rep(R, host)
    local f = piece(host, R.WIDTH, 1)
    local name, faction = words(f, "Honored", "BOTTOM", f, "CENTER", 0, 6), words(f, "Stormwind", "TOP", f, "CENTER", 0, -8)
    local bar = piece(f, R.BAR_W, DUI.Widgets and DUI.Widgets.BAR_H or 4)
    bar:ClearAllPoints()
    bar:SetPoint("TOP", faction, "BOTTOM", 0, -7)
    return { frame = f, wide = R.WIDTH, glow = { light(f, 0, R.WIDTH * 1.1, R.HAZE, 0.3) },
        texts = { Tagged = name, Faction = faction }, again = function() inked(name, Banners.StandingColor() or DUI.Style.INK.VALUE) end,
        bar = { bar = bar, share = R.SAMPLE[3], veil = function() return {} end } }
end

function SAMPLE.death(D, host)
    local f = piece(host, D.LINE_WIDTH + 140, D.NAME + 40)
    local name = words(f, "Rest a moment", "CENTER", f, "CENTER", 0, 0)
    return { frame = f, wide = D.LINE_WIDTH, glow = {},
        texts = { Name = name, Tagged = words(f, "YOU HAVE FALLEN", "BOTTOM", name, "TOP", 0, 6) } }
end

function SAMPLE.flight(F, host)
    local f = piece(host, F.WELCOME_W, 1)
    local body = piece(f, F.WELCOME_W, 80)
    body:ClearAllPoints()
    body:SetPoint("BOTTOM", f, "CENTER", 0, 0)
    local name = words(body, "Stormwind", "BOTTOM", body, "BOTTOM", 0, 6)
    name:SetWidth(F.WELCOME_W)
    name:SetWordWrap(false)
    local label = words(body, "WELCOME TO", "BOTTOM", body, "BOTTOM", 0, F.WELCOME_NAME + 10)
    return { frame = f, wide = F.WELCOME_W, glow = { light(f, 10, F.WELCOME_W * 1.1, 90, 0.35) },
        texts = { Place = name, Tagged = label } }
end

function SAMPLE.pull(P, host)
    local f = piece(host, P.SIZE * 3, P.SIZE * 1.6)
    local at = piece(f, P.SIZE * 3, P.SIZE)
    at:ClearAllPoints()
    at:SetPoint("CENTER", f, "CENTER", 0, P.SIZE * 0.15)
    local label = words(f, "PULL", "TOP", at, "BOTTOM", 0, -P.LABEL_GAP)
    return { frame = f, middle = at, wide = 0, glow = {}, texts = { Number = words(at, "3", "CENTER", at, "CENTER", 0, 0), Tagged = label } }
end

function SAMPLE.cc(A, host)
    local f = piece(host, A.game:GetSize())
    local art = piece(f, 1, 1)
    local icon = ns.Render.Solid(art)
    icon:SetTexture(A.SAMPLE_ICON)
    call(DUI.Style.CropIcon, icon)
    local over = piece(f, f:GetSize())              -- its texts are over the icon, as the alert's are
    local name, time = words(over, rawget(_G, "LOSS_OF_CONTROL_DISPLAY_STUN") or "Stunned", "LEFT"), words(over, A.SAMPLE_TIME, "RIGHT")
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    time:SetJustifyH("RIGHT")
    time:SetWidth(A.TIME)
    return { frame = f, wide = 0, glow = {}, texts = { Name = name, Time = time }, alert = { art = art, icon = icon, share = A.SAMPLE_FILL } }
end

function SAMPLE.quest(P, host, q)
    local out, all = {}, piece(host, P.W, P.ROW_H * P.ROWS)
    for i, e in ipairs({ { "Mudsnout Gnoll slain", "5/8", 5 / 8, "count" }, { "Mudsnout Shaman slain", "8/8", 1, "done" },
        { "Elixir of Suffering completed.", "", 1, "complete" } }) do
        local r = piece(all, P.W, P.ROW_H)
        r:ClearAllPoints()
        r:SetPoint("TOP", all, "TOP", 0, -(i - 1) * P.ROW_H)
        r.line = piece(r, 1, 14)
        r.line:ClearAllPoints()
        r.line:SetPoint("TOP", r, "TOP", 0, 0)
        r.label = words(r.line, e[1], "LEFT", r.line, "LEFT", 0, 0)
        r.label:SetWordWrap(false)
        r.label:SetJustifyH("LEFT")
        r.count = words(r.line, e[2], "LEFT", r.label, "RIGHT", 4, 0)
        r.count:SetJustifyH("LEFT")
        r.bar = piece(r, P.BAR_W, P.BAR_H)
        r.bar:ClearAllPoints()
        r.bar:SetPoint("TOP", r.line, "BOTTOM", 0, -P.GAP)
        out[i] = { frame = r, index = i, wide = P.W, glow = {}, texts = { Words = r.label, Count = r.count },
            bar = { bar = r.bar, share = e[3] }, kind = e[4] }
    end
    return out
end

-- Banner id's sample under frame host, or nil. Its parts are kept by the caller, and again() of each reads Daylight UI's settings anew.
function Banners.Sample(id, host)
    local t, q = tableOf(id)
    if not t then return nil end
    local ok, out = guard(SAMPLE[id], t, host, q)
    if not (ok and out) then return nil end
    if out.frame then out = { out } end
    for _, p in ipairs(out) do p.id, p.veil, p.sample = id, {}, true end
    return out
end
end
everyBanner()
end

-- == Standing down for an import ==
--
-- Daylight UI replaces the settings in use in place (an import, a pack's update, a reset, its setup guide's Finish) and
-- asks for a reload, which the player can put off. PenUltimate UI goes off whole before that, the way its Enabled switch
-- turns it off, so Daylight UI reads and replaces the player's own values. It stays off until the reload and saves
-- nothing. The setup guide notes values as it opens and can be closed unfinished: PenUltimate UI is off while it is open.
-- PenUltimate UI's own switch of profiles (Profiles.lua) goes the same way.

-- module: PenUltimate UI's module while it is down. final: what the reload finishes, false while PenUltimate UI can come back
-- without one. said: when the reason was last printed. Down: Daylight.StandDown's work (Daylight.WatchImports).
Daylight.Import = { module = nil, final = false, said = nil, Down = nil }

-- Whether PenUltimate UI is down. Says why in chat, once a frame.
function Daylight.StoodDown()
    local I = Daylight.Import
    if not I.module then return false end
    if I.said ~= GetTime() then
        I.said = GetTime()
        call(fn(DUI, "Print"), I.final and "PenUltimate UI is off until you reload to " .. I.final .. "."
            or "PenUltimate UI is off while the setup guide is open.")
    end
    return true
end

-- Turns PenUltimate UI off and runs f(its settings). It is off until the reload, which is there to do what, when f returns
-- true, else it is back on the next frame. Gives f's answer; an error of f's comes through.
function Daylight.StandDown(what, f) return Daylight.Import.Down(what, f) end

-- Called once, before PenUltimate UI's modules come up. (One function, for this file is at Lua's 200 locals.)
function Daylight.WatchImports()
    local I, P, D, M, me = Daylight.Import, DUI.Profiles, DUI.InstallerDraft, movers(), ns.me
    local gates, fit = {}, nil

    local function wrap(t, name, f)
        return fn(me, "Wrap") and fn(t, name) and quietly(me.Wrap, t, name, f) or nil
    end

    local function guideOpen()
        return call(fn(D, "Active")) == true and call(fn(DUI.InstallerPlugins, "Running")) ~= true
    end

    local function up()
        if not I.module or I.final or guideOpen() then return end
        for _, h in ipairs(gates) do Daylight.Unhook(h) end
        ns.mod, I.module, gates = I.module, nil, {}
        ns.ApplyAll()
    end
    local function upSoon() C_Timer.After(0, up) end

    -- Down at once, holds included. Unless finish or an open guide keeps it down, PenUltimate UI is back on the next frame:
    -- a refused or failed import changes nothing.
    local function down()
        if I.module then return end
        fit = nil
        Daylight.CloseColorPicker()
        Daylight.Run(ns.Workspace.Close)
        I.module = ns.mod
        ns.mod = { db = setmetatable({ enabled = false }, { __index = ns.mod.db }) }
        Daylight.Run(ns.ApplyAll)
        Daylight.Run(ns.ChatPanel.Settle)

        -- In a fight a protected frame waits for its end. Its hold is only a setting and goes back now.

        for what in pairs(taken) do Daylight.Give(what) end
        Daylight.Minimap.Release()

        -- Daylight UI's own ways to PenUltimate UI's settings are shut, and an import is fitted to the screen without its frames.

        gates[1] = wrap(DUI, "Set", function(original, self, scope, ...)
            if scope == addon and Daylight.StoodDown() then return false end
            return original(self, scope, ...)
        end)
        gates[#gates + 1] = wrap(M, "Keys", function(original)
            local out = {}
            for _, key in ipairs(original()) do if not ownKey(key) then out[#out + 1] = key end end
            return out
        end)
        gates[#gates + 1] = wrap(M, "SizeOf", function(original, key)
            if not ownKey(key) then return original(key) end
        end)
        upSoon()
    end

    local function finish(what)
        if not I.module or I.final then return end
        I.final, I.said = what or "finish the import", nil
        Daylight.StoodDown()
    end

    function I.Down(what, f)
        down()
        local old = {}
        for k, v in next, I.module.db do old[k] = v end
        local done = f(I.module.db)
        if done == true then

            -- What still reads or writes a setting before the reload finds the tables of before.

            ns.mod.db = setmetatable({ enabled = false }, { __index = old })
            finish(what)
        end
        return done
    end

    local function replaced(...)
        if ... ~= false then finish() end
        return ...
    end

    wrap(P, "ImportInto", function(original, ...)
        down()
        return original(...)
    end)
    wrap(P, "Replace", function(original, name, new)
        if name ~= DUI.DB.ActiveName() then return original(name, new) end
        down()
        return replaced(original(name, new))
    end)

    -- An import as a new profile keeps the player's own parts too. Daylight UI fits and builds it before it checks the
    -- name, so with a good name it is fitted and built again with PenUltimate UI down.

    wrap(P, "Fit", function(original, p, take)
        if take and not I.module then fit = { p, take } end
        return original(p, take)
    end)

    -- A copy or an export of the profile in use takes the player's own values of what a plugin holds, from Daylight UI's
    -- record of them (internal DB.Root's pluginHolds). With the held ones, every switch PenUltimate UI holds is off for good.

    local function own(original, ...)
        local DB = DUI.DB
        local root, name = call(fn(DB, "Root")), call(fn(DB, "ActiveName"))
        local p = root and root.profileData[name]
        local holds = root and type(root.pluginHolds) == "table" and root.pluginHolds[name]
        if not (p and holds and fn(DB, "GetPath") and fn(DB, "SetPath")) then return original(...) end
        local was = {}
        for _, h in pairs(holds) do
            local t = p.modules[h.scope]
            if h.scope == "general" then t = p.general end
            if type(t) == "table" then
                was[#was + 1] = { t, h.path, DB.GetPath(t, h.path) }
                DB.SetPath(t, h.path, h.was)
            end
        end
        local ok, out = DUI.SafeReturn(original, ...)
        for i = #was, 1, -1 do DB.SetPath(unpack(was[i], 1, 3)) end
        if ok then return out end
        return original(...)
    end
    wrap(P, "Snapshot", own)
    wrap(P, "Build", own)

    -- A copy of a profile holds a copy of its list of PenUltimate UI's profiles, which takes an id of its own: a way back is
    -- for the list with its id (Profiles.lua).

    local function made(name, ...)
        local root = name and call(fn(DUI.DB, "Root"))
        local mine = root and root.profileData[name].modules.PenUltimateUI
        if type(mine) == "table" and type(mine.profiles) == "table" then mine.profiles.id = nil end
        return name, ...
    end
    wrap(P, "Create", function(original, name, shared, from)
        local f = fit
        if shared and f and P.CheckName(name) then
            down()
            shared = P.Take(P.Fit(f[1], f[2]), f[2])
            finish()
        end
        fit = nil
        return made(original(name, shared, from))
    end)

    -- The setup guide's draft. A plugin's own guide replaces no settings.

    wrap(D, "Begin", function(original)
        if call(fn(DUI.InstallerPlugins, "Running")) ~= true then down() end
        return original()
    end)
    wrap(D, "Commit", function(original, target)
        if target ~= D.Profile() then finish() end
        original(target)
        upSoon()
    end)
    wrap(D, "Revert", function(original)
        original()
        upSoon()
    end)
end

-- == Every slider, switch, check box, dropdown, field, chip and tab (internal: core Options/Widgets.lua, the Skins' Kit.lua and Ace3.lua;
-- docs/tasks/global-controls-step2.yaml, global-controls-step3.yaml) ==
--
-- What PenUltimateUI/Windows/WindowControls.lua reaches, under Daylight.Fit's checks and the parts' own guards. A control is described by
-- { kind, frame (whose textures they are), at (the region the art is placed on), pieces } and what its kind needs:
-- - "switch": s, Widgets.SwitchLook's state. Widgets.Switch, Kit.Check and the Skins' Ace3 check boxes all end there.
-- - "slider": s, Widgets.SliderLook's state, and thumb, the client's own.
-- - "entry": s, Widgets.InputLook's state: the number box of a slider.
-- - "dropdown": Widgets.dropdown's box, or shell, the Kit's box of a game's or an Ace3 dropdown.
-- - "field": s, Widgets.InputLook's state. Every other typing box: Widgets.Input, TextArea and Kit.EditBox end there.
-- - "chip": s, the chip itself (Widgets.Chip).
-- - "tab": s, Widgets.TabLook's state. Widgets.Tab, Win.Tabs and Kit.Tab end there.
-- - "scroll": thumb, Daylight UI's own handle, which keeps its place and height unseen (Widgets.Scroll). bare: it has no track.
-- - "icon": shell, the Kit's box of a tab with no word (Kit.SideTab, Kit.Tab), and mark, what Daylight UI shows on the picked one.
-- widget: the Ace3 widget it belongs to.

do
local function everyControl()
local Controls = {}
Daylight.Controls = Controls

local WEAK = { __mode = "k" }

-- Whether the client keeps frame f from addons.
Controls.Forbidden = Tips.Forbidden

local guard = Daylight.Fit.Guard("controls")

local function widgets() return Daylight.Fit.Ok("controls") and DUI.Widgets or nil end

function Controls.Available() return widgets() ~= nil end

local function readable(n) return not secretValue(n) and type(n) == "number" and n > 0 and n or nil end

-- A region's width and height in its own units, each nil while the client hides or lacks it.
function Controls.Size(r)
    local ok, w, h = guard(r.GetSize, r)
    if not ok then return nil end
    return readable(w), readable(h)
end

-- == What each builder made ==

local function switch(b, s)
    s = s or b
    if not (s.track and s.knob and s.SetOn) then return nil end
    return { kind = "switch", frame = b, at = s.track, s = s, pieces = { s.track, s.knob } }
end

local function slider(sl, s)
    local thumb = type(s) == "table" and s.track and s.fill and s.Fill and sl:GetThumbTexture()
    if type(thumb) ~= "table" then return nil end
    local w = rawget(sl, "obj")
    return { kind = "slider", frame = sl, at = thumb, thumb = thumb, s = s, pieces = { s.track, s.fill },
        widget = type(w) == "table" and w.slider == sl and w or nil }
end

local function entry(box, s, widget)
    if not (type(s) == "table" and s.bg and s.edge and s.lit and s.Paint) then return nil end
    return { kind = "entry", frame = box, at = box, s = s, pieces = { s.bg, s.edge, s.lit }, widget = widget }
end

-- A game's box can be narrower than what Daylight UI draws on it (InputLook's pad), so the art goes where its background is.
local function field(box, s, widget)
    local d = entry(box, s, widget)
    if d then d.kind, d.at = "field", s.bg end
    return d
end

local function chip(b)
    if not (b and b.base and b.bg and b.edge and b.lit and b.text and b.SetOn and b.Paint) then return nil end
    return { kind = "chip", frame = b, at = b, s = b, pieces = { b.base, b.bg, b.edge, b.lit } }
end

-- The box round the game's own note in the group finder, drawn by hand there (Lfg Listing.lua 697). typed(): what is typed in. Daylight UI
-- tells of its focus alone, so the pointer does not light it.
local function note(page)
    local box, bg = page.noteBox, page.noteBg
    if not (box and bg and page.noteEdge and page.noteLit) then return nil end
    return { kind = "field", frame = box, at = bg, s = { Paint = function() end }, pieces = { bg, page.noteEdge, page.noteLit },
        typed = function() return type(LFGListingComment) == "table" and LFGListingComment.EditBox or box end }
end

-- A check box of the test mode's or unlock mode's box, drawn by hand there (TestBox.lua newRow). Refresh pops a tick it finds hidden, so the
-- tick stays shown with no picture (art).
local function tick(row)
    if not (row.box and row.check) then return nil end
    local s = setmetatable({ knob = row.check, SetOn = function() end }, { __index = row })
    return { kind = "switch", frame = row, at = row.box, s = s, pieces = { row.box }, art = row.check, on = row.on }
end

local function tab(b, s)
    s = s or b
    if not (s.line and s.lineRest and s.Paint) then return nil end
    return { kind = "tab", frame = b, at = s.lineRest, s = s, pieces = {} }
end

-- bare: its handle alone, with no track.
local function scroll(b)
    if not (type(b) == "table" and rawget(b, "track") and rawget(b, "thumb") and fn(b, "Wake") and fn(b, "Wheel")) then return nil end
    return { kind = "scroll", frame = b, at = b, thumb = b.thumb, bare = not b.track:IsShown(), pieces = { b.track, b.thumb } }
end

local function boxPieces(shell)
    local e = shell.edges
    return { shell.bg, e[1], e[2], e[3], e[4] }
end

-- The last texture made on frame in a draw layer: the Kit keeps no field for its chevron and its hover wash.
local function lastOn(frame, layer)
    local found
    for _, r in ipairs({ frame:GetRegions() }) do
        if r:GetObjectType() == "Texture" and r:GetDrawLayer() == layer then found = r end
    end
    return found
end

local side = setmetatable({}, WEAK)                 -- a side tab's box -> its row

local function icon(s, mark)
    if not (type(s) == "table" and s.lite and mark) then return nil end
    return { kind = "icon", frame = s.host, at = s.host, shell = s, mark = mark, pieces = boxPieces(s) }
end

-- A side tab is one of the Kit's rows, which knows the pointer. Its box can lie on a frame of its own, round the icon.
local function sideTab(row)
    if not (row and row.shell) then return nil end
    side[row.shell] = row
    return icon(row.shell, row.fill)
end

local function gameTab(K, b)
    local t = K.TabOf(b)
    if not t then return nil end
    if t.Pick then return tab(b, t) end
    return icon(K.ShellOf(b), t.line)
end

-- The Ace3 widget whose typing box e is, or nil.
local function widgetOf(e)
    local w = rawget(e, "obj")
    return type(w) == "table" and w.editbox == e and w or nil
end

-- A test that describes frame f when it is a field, chip or tab made before its builder was followed, by its fields and the Kit's tables
-- (Buttons.Search). The number of a slider made then is passed over with its slider, which leaves nothing to follow it by.
function Controls.Finder()
    local K = Daylight.Buttons.Kit()
    return function(f)
        if rawget(f, "lineRest") then return tab(f) end
        if rawget(f, "fillKey") then return chip(f) end
        if rawget(f, "Wheel") then return scroll(f) end
        local s = rawget(f, "Ease") and f or K and K.InputOf(f)
        if s then
            if not entry(f, s) or Controls.Forbidden(f) or Controls.Forbidden(s.bg) then return nil end
            local box = s.bg:GetParent()
            if Controls.Forbidden(box) then return nil end
            local up, w = box:GetParent(), widgetOf(box)
            if up and rawget(up, "slider") and rawget(up, "box") == box or w and w.slider then return nil end
            return field(box, s, w)
        end
        if not K then return nil end
        if K.TabOf(f) then return gameTab(K, f) end
        local row = K.RowOf(f)
        return row and row.normal == K.TAB_BORDER and sideTab(row) or nil
    end
end

-- Follows the builders for the session: on.made(d) for each control, on.boxed(shell, hot) for a Kit box's border, hot while the pointer
-- is on it, on.opened(owner) and on.closed() for the open list, on.scaled() for a game's window that took a scale. Again after the Skins
-- loaded, for theirs.
local core, skinned = false, false

local function after(t, name, f)
    if fn(t, name) then hooksecurefunc(t, name, function(...) guard(f, ...) end) end
end

local function followCore(W, on)
    local last                                      -- the slider Widgets.Slider is making
    local rounded                                   -- the frame Widgets.Round drew on last: at the end of Widgets.Chip, the chip
    local function made(d)
        if d and Daylight.Fit.Pieces(d.pieces) then on.made(d) else Daylight.Fit.Fault("controls") end
    end
    after(W, "SwitchLook", function(b, s) made(switch(b, s)) end)
    after(W, "SliderLook", function(sl, s)
        last = sl
        made(slider(sl, s))
    end)
    after(W, "Slider", function()
        local f = last and last:GetParent()
        local box = f and rawget(f, "slider") == last and rawget(f, "box")
        if box then made(entry(box, box)) end
    end)
    after(W, "InputLook", function(e, s)
        local w = widgetOf(e)
        made((w and w.slider and entry or field)(e, s or e, w))
    end)
    hooksecurefunc(W, "Round", function(b) rounded = b end)
    after(W, "Chip", function() made(chip(rounded)) end)
    after(W, "TabLook", function(b, s) made(tab(b, s)) end)

    -- A scrollbar is the last frame made on its parent.

    after(W, "Scroll", function(sf, opts)
        local up = opts and opts.parent or sf:GetParent()
        made(scroll((select(-1, up:GetChildren()))))
    end)

    -- A link is the last frame made on its parent. One with colors of its own (opts.own) keeps them.

    after(W, "Link", function(parent, _, opts)
        local b = not (opts and opts.own) and select(-1, parent:GetChildren()) or nil
        if type(b) == "table" and type(b.text) == "table" and type(b.line) == "table" and fn(b, "SetLabel") then on.link(b) end
    end)

    -- The group finder loads with the core, before its module is on.

    local ok, lfg = guard(DUI.GetModule, DUI, "GroupFinder")
    local Listing, noted = ok and type(lfg) == "table" and type(lfg.ns) == "table" and lfg.ns.Listing, nil
    after(Listing, "LendNote", function(page)
        noted = noted or note(page)
        if noted then made(noted) end
    end)
    after(Listing, "Glow", function() if noted then noted.s.Paint() end end)

    local ticks = setmetatable({}, WEAK)            -- a row -> its check box
    for _, t in ipairs(Daylight.Fit.Ok("testbox") and { DUI.TestBox, DUI.TestBox.Unlock } or {}) do
        local followed = false
        after(t, "Layout", function()
            for _, row in ipairs(t.box.rows) do
                ticks[row] = ticks[row] or tick(row)
                made(ticks[row])
            end
            if followed then return end
            followed = true
            hooksecurefunc(t.box, "Refresh", function()
                for _, row in ipairs(t.box.rows) do
                    local d = ticks[row]
                    if d and d.on ~= row.on then
                        d.on = row.on
                        d.s.SetOn()
                    end
                end
            end)
        end)
    end
    after(W, "dropdown", function(row)
        local b = row.control
        if not (b and b.bg and b.edge and b.arrow) then return made(nil) end
        made({ kind = "dropdown", frame = b, at = b, pieces = { b.bg, b.edge, b.arrow } })
    end)
    after(W, "OpenMenu", on.opened)
    after(W, "CloseMenu", on.closed)
end

-- The box the Skins put behind a menu of the game's (Packs/System.lua dressMenu). They give it a new OnUpdate each time, just before they dress
-- the menu's rows, so on.menu(holder, menu) runs at its first one, in the same frame.
local function followMenu(holder, on)
    local due = false
    local function first()
        if not due then return end
        due = false
        on.menu(holder, holder.menu)
    end
    hooksecurefunc(holder, "SetScript", function(_, name, f)
        if name ~= "OnUpdate" or not f or type(holder.menu) ~= "table" then return end
        due = true
        holder:HookScript("OnUpdate", first)
    end)
end

local menuBoxes = setmetatable({}, WEAK)

local function followSkins(K, skins, on)
    after(K, "Shell", function(host, look)
        if look ~= "window" or menuBoxes[host] or host.ignoreInLayout ~= true or host.includeInLayout ~= false then return end
        menuBoxes[host] = true
        followMenu(host, on)
    end)
    after(K, "Dropdown", function(dd)
        local s = K.ShellOf(dd)
        if not (type(s) == "table" and s.lite and s.opts.bgAlpha == K.LOOK.input.bgAlpha) then return end
        local d = { kind = "dropdown", frame = dd, at = dd, shell = s, pieces = boxPieces(s) }
        d.pieces[6] = lastOn(dd, "OVERLAY")
        on.made(d)
    end)

    -- An Ace3 dropdown's or media picker's box lies on a frame of its own, made just before its arrow's chevron (Ace3.lua dropBox).

    local waiting = setmetatable({}, WEAK)
    after(K, "Shell", function(host, look)
        local up = look == "input" and host:GetParent()
        local w = up and rawget(up, "obj")
        if type(w) ~= "table" or type(w.type) ~= "string" then return end
        local arrow = w.type == "Dropdown" and w.button or w.type:find("^LSM30_") and up.dropButton
        if arrow then waiting[arrow] = { host = host, widget = w } end
    end)
    after(K, "BareButton", function(arrow)
        local at = waiting[arrow]
        if not at then return end
        waiting[arrow] = nil
        local s = K.ShellOf(at.host)
        local d = { kind = "dropdown", frame = at.host, at = at.host, shell = s, pieces = boxPieces(s), widget = at.widget }
        d.pieces[6], d.pieces[7] = lastOn(arrow, "OVERLAY"), lastOn(arrow, "HIGHLIGHT")
        on.made(d)
    end)

    local function made(d) if d then on.made(d) end end
    after(K, "SideTab", function(b) made(sideTab(K.RowOf(b))) end)
    after(K, "Tab", function(b) made(gameTab(K, b)) end)
    after(K, "Paint", function(shell, border)
        if not shell then return end
        local row = side[shell]
        if row then on.boxed(shell, row.hover == true) else on.boxed(shell, border == K.ROW_HOVER) end
    end)
    after(skins.WindowScale, "Apply", on.scaled)
end

function Controls.Follow(on)
    local W = widgets()
    if W and not core then
        core = true
        followCore(W, on)
    end
    local K, skins = Daylight.Buttons.Kit()
    if W and K and not skinned then
        skinned = true
        followSkins(K, skins, on)
    end
end

-- Calls f(row, m) for each row of the game's menu, but the Skins' box behind it. m: wash, its light under the pointer, arrow, a submenu's,
-- choice, one of a group, and picked, the one that is, whose own dot goes for the bar, box and tick, a check box's, each a plain white texture
-- or the Skins' tick, words, those in a plain light color (another says something, such as an item's quality), and live, whether it can be
-- clicked. The client gives every piece back as new when it reuses the row.
local checkBoxes = setmetatable({}, WEAK)

local function menuKind(t)
    local atlas = t:GetAtlas()
    if type(atlas) ~= "string" then return checkBoxes[t] and "box" or nil end
    checkBoxes[t] = nil
    atlas = atlas:lower()
    if atlas:find("ticksquare", 1, true) then
        checkBoxes[t] = true
        return "box"
    end
    return atlas:find("tickradial", 1, true) and "radio" or nil
end

local function plainWords(fs)
    local r, g, b = fs:GetTextColor()
    if secret(r) or secret(g) or secret(b) then return false end
    local least = math.min(r, g, b)
    return least >= 0.6 and math.max(r, g, b) - least <= 0.25
end

function Controls.MenuRows(menu, holder, f)
    if Controls.Forbidden(menu) then return end
    for _, row in ipairs({ menu:GetChildren() }) do
        if row ~= holder and not Controls.Forbidden(row) and row:IsObjectType("Button") then
            local mark, tick = row.leftTexture1, row.leftTexture2
            local kind, shown = mark and menuKind(mark), tick ~= nil and tick:IsShown()
            local m = { wash = row.highlight, arrow = row.arrow, choice = kind == "radio", picked = kind == "radio" and shown, live = row:IsEnabled(), words = {} }
            if m.wash then m.wash:SetBlendMode("BLEND") end
            if m.picked then tick:SetAlpha(0) end
            if kind == "box" then
                mark:SetTexture(ns.Media.WHITE)
                mark:SetAlpha(1)
                m.box, m.tick = mark, shown and tick or nil
            end
            for _, r in ipairs({ row:GetRegions() }) do
                if r:GetObjectType() == "FontString" and plainWords(r) then m.words[#m.words + 1] = r end
            end
            f(row, m)
        end
    end
end

-- == One control ==

-- What each callback of on hears of control d for as long as it lives: sized(d, width) after Daylight UI sized a slider's knob, bared(d)
-- after it showed the knob (3.1 does at each value it writes, Options/Widgets.lua 3914-3916), filled(d)
-- after it laid the line up to the value, stated(d) after anything else its look follows, shown(d) after a box's background showed again,
-- open(d, is) as a game's or an Ace3 list opens and closes, hidden(d) as a slider, or a dropdown lit by its border, hides.
function Controls.Watch(d, on)
    local function hear(t, name, f)
        if fn(t, name) then hooksecurefunc(t, name, f) end
    end
    if d.kind == "switch" then
        hear(d.s, "SetOn", function() on.stated(d) end)
    elseif d.kind == "slider" then
        hear(d.thumb, "SetSize", function(_, w) on.sized(d, w) end)
        hear(d.thumb, "SetAlpha", function(_, a) if a ~= 0 then on.bared(d) end end)
        hear(d.s, "Fill", function() on.filled(d) end)
    elseif d.shell then
        hear(d.shell.bg, "Show", function() on.shown(d) end)
    else
        hear(d.s, "Paint", function() on.stated(d) end)
    end
    if d.mark then
        for _, name in ipairs({ "Show", "Hide" }) do hear(d.mark, name, function() on.stated(d) end) end
        return
    end
    if d.widget then
        hear(d.widget, "SetDisabled", function() on.stated(d) end)
        if d.kind == "dropdown" then
            hear(d.widget, "Fire", function(_, what)
                if what == "OnOpened" or what == "OnClosed" then on.open(d, what == "OnOpened") end
            end)
        end
    elseif d.shell and not d.frame:IsProtected() then
        hear(d.frame, "OnMenuOpened", function() on.open(d, true) end)
        hear(d.frame, "OnMenuClosed", function() on.open(d, false) end)
    end
    if d.kind == "slider" or d.shell and not d.frame:IsProtected() then
        d.frame:HookScript("OnHide", function() on.hidden(d) end)
    end
end

-- Whether control d takes input.
function Controls.Live(d)
    if d.kind == "switch" then return not d.s.off end
    return not (d.widget and d.widget.disabled)
end

-- The chips that switch something on and off, by the page that holds each in a field: a click on one turns it over and leaves every other as
-- it is. Every other chip of Daylight UI's jumps somewhere, opens a menu or is one of a set of which one is picked. The builder does not say
-- which, so a chip not named here, a plugin's too, is taken for one of those.
local SWITCHES = {
    { function() return windowModule("AuctionHouse") end, "BuyPage", "page", { "usable" } },
    { function() return Daylight.Windows.Lists.Space("craft") end, "List", "pane", { "rarity", "skill", "mats", "profit" } },
}

function Controls.Switches(b)
    for _, at in ipairs(SWITCHES) do
        local ok, n = guard(at[1])
        local part = ok and type(n) == "table" and n[at[2]]
        local page = type(part) == "table" and part[at[3]]
        for _, name in ipairs(type(page) == "table" and at[4] or {}) do
            if page[name] == b then return true end
        end
    end
    return false
end

-- The frame whose focus and pointer turn field d.
function Controls.Typed(d) return d.typed and d.typed() or d.frame end

-- The arrow Daylight UI draws on a page button b, the one texture there it turns, or nil.
function Controls.PageArrow(b)
    for _, r in ipairs({ b:GetRegions() }) do
        if r:GetObjectType() == "Texture" and r:GetDrawLayer() == "OVERLAY" and (r:GetRotation() or 0) ~= 0 then return r end
    end
end

-- Calls f(row, pieces) after the Skins dress a list row of the game's: pieces has wash, the light under the pointer, and fill, a picked one's.
function Controls.GameRows(f)
    local K = Daylight.Buttons.Kit()
    if K then after(K, "Row", function(row) f(row, K.RowOf(row)) end) end
end

-- Calls f(frame) after the Skins make the dark texts on a frame of the game's light, a dark one of PenUltimate UI's too.
function Controls.GameInk(f)
    local K = Daylight.Buttons.Kit()
    if K then after(K, "InkGameText", f) end
end

-- Calls f(text) after the Skins make one text of the game's light.
function Controls.GameLight(f)
    local K = Daylight.Buttons.Kit()
    if K then after(K, "Light", f) end
end

-- Calls f(frame, pieces) after the Skins draw a box on a frame of the game's, and f(bar) after they dress a scrollbar of its.
function Controls.GameShells(f)
    local K = Daylight.Buttons.Kit()
    if not K then return end
    after(K, "Shell", function(host)
        local s = K.ShellOf(host)
        if s then f(host, s.lite and { s.bg, unpack(s.edges) } or { s }) end
    end)
end

function Controls.GameScrolls(f)
    local K = Daylight.Buttons.Kit()
    if K then after(K, "ScrollBar", f) end
end

-- Calls f(button) after the Skins frame an item of the game's.
function Controls.GameItems(f)
    local K = Daylight.Buttons.Kit()
    if K then after(K, "Item", f) end
end

-- The Skins' frame on item b of the game's now, so what they draw there is there to be cleared.
function Controls.DressItem(b)
    local K = Daylight.Buttons.Kit()
    if K then guard(K.Item, b) end
end

-- The Skins' look on the game's button b, whose nine pieces of art their walk does not take for a button's.
function Controls.DressButton(b)
    local K = Daylight.Buttons.Kit()
    if not K or K.ButtonOf(b) then return end
    guard(K.Strip, b)
    guard(K.Button, b)
end

-- Tab d's line painted by Daylight UI again. Its Paint colors the word too, which keeps the color it had.
function Controls.RepaintTab(d)
    local c = { d.s.text:GetTextColor() }
    d.s.Paint(d.s.over)
    ns.Render.TextColor(d.s.text, c, c[4])
end

-- Whether icon tab d is the picked one.
function Controls.Picked(d) return d.mark:IsShown() == true end

-- Whether switch d is on, and whether Daylight UI slides its knob there now.
function Controls.Switched(d) return d.s.on == true, DUI.Motion.Running(d.s.knob) == true end

-- The side of the square a switch has room for, in units: Daylight UI's pill, or the smaller side of the check box it stands in.
function Controls.SwitchRoom(d)
    local _, pill = Controls.Size(d.at)
    local w, h = Controls.Size(d.frame)
    return math.max(pill or 0, w and h and math.min(w, h) or 0)
end

-- The side Daylight UI hangs its own switch d from, "LEFT" or "RIGHT", so a narrower one keeps in line there. nil for a check box.
function Controls.SwitchSide(d)
    if d.s ~= d.frame then return nil end
    local ok, point = guard(d.frame.GetPoint, d.frame, 1)
    return ok and type(point) == "string" and (point:match("LEFT") or point:match("RIGHT")) or nil
end

-- The frame whose pointer lights switch d when d's own takes no mouse: the row it sits in, or nil. A script there is no danger to the
-- game, for only Daylight UI's and addons' rows hold such a switch.
function Controls.PointerRow(d)
    if d.frame:IsMouseEnabled() then return nil end
    local up = d.frame:GetParent()
    if up and up:IsMouseEnabled() and not up:IsProtected() then return up end
    return nil
end

function Controls.Held(d) return d.s.held == true end

-- Whether the pointer is on slider d, by the width Daylight UI gave its knob now and before: it grows under the pointer.
function Controls.Over(d, now, was)
    local W = DUI.Widgets
    if now >= W.KNOB_BIG then return true end
    if now <= W.KNOB then return false end
    return now > (was or W.KNOB)
end

-- Holds slider d's knob unseen at one width, so the client moves it from end to end of PenUltimate UI's track; and gives it back.
function Controls.HoldKnob(d, size)
    d.thumb:SetAlpha(0)
    d.thumb:SetWidth(size)
    d.thumb:SetHeight(size)
end

function Controls.GiveKnob(d, over)
    local size = over and DUI.Widgets.KNOB_BIG or DUI.Widgets.KNOB
    d.thumb:SetSize(size, size)
    d.thumb:SetAlpha(1)
end

-- == The open list ==
--
-- Widgets.OpenMenu's one popup and its rows. A row keeps its hl (hover wash), check (tick), more (submenu chevron), text and title.

-- The popup's frame, its shell and the rows made so far, or nil before the first list.
function Controls.List()
    local W = widgets()
    local row = W and W.MenuRow(1)
    local strip = row and row:GetParent()
    local view = strip and strip:GetParent()
    local menu = view and view:GetParent()
    if not (menu and rawget(menu, "strip") == strip and type(menu.rows) == "table") then return nil end
    return menu, Daylight.Shells.Of(menu), menu.rows
end

-- on.filled(row) after Daylight UI filled a row, on.lit(row, is) as the pointer comes and goes.
function Controls.WatchRow(row, on)
    hooksecurefunc(row, "Show", on.filled)
    hooksecurefunc(row.hl, "Show", function() on.lit(row, true) end)
    hooksecurefunc(row.hl, "Hide", function() on.lit(row, false) end)
    hooksecurefunc(row.hl, "SetShown", function(_, is) on.lit(row, is == true) end)
end

-- filling() as Daylight UI opens the list again, before it fills the rows: it sets the popup's width there and nowhere else.
function Controls.WatchList(menu, filling) hooksecurefunc(menu, "SetWidth", filling) end

-- Whether a row asks "Click again", in Daylight UI's warning color.
function Controls.Warns(row)
    local r, g, b = row.text:GetTextColor()
    if secretValue(r) or secretValue(g) or secretValue(b) then return false end
    local w = DUI.Style.INK.WARN
    return math.abs(r - w[1]) + math.abs(g - w[2]) + math.abs(b - w[3]) < 0.01
end
end
everyControl()
end

-- == The insides of every window (internal: core Windows/Parts.lua, Options/Widgets.lua, Social/Detail.lua, Character/Slots.lua and
-- Book/Talents.lua; docs/tasks/windows-insides.yaml) ==
--
-- What PenUltimateUI/Windows/WindowInsides.lua reaches, under Daylight.Fit's checks and the parts' own guards: the builders Daylight UI's windows share.

do
local function everyInside()
local Insides = {}
Daylight.Insides = Insides

local WEAK = { __mode = "k" }

local guard = Daylight.Fit.Guard("insides")

local function widgets() return Daylight.Fit.Ok("insides") and DUI.Widgets or nil end

function Insides.Available() return widgets() ~= nil and Daylight.Shells.Available() end

-- A bar painted as Daylight UI last painted it: paint = { how = "accent", a }, { how = "from", r, g, b, a } or { how = "pair", o, lo, hi }.
function Insides.PaintBar(bar, paint)
    local W = widgets()
    if not W then return false end
    if paint.how == "accent" then
        W.BarAccent(bar, paint.a)
    elseif paint.how == "from" then
        W.BarFrom(bar, paint[1], paint[2], paint[3], paint.a)
    else
        W.BarPair(bar, CreateColor(unpack(paint.lo)), CreateColor(unpack(paint.hi)), paint.o)
    end
    return true
end

local function anySecret(...)
    for i = 1, select("#", ...) do if secretValue((select(i, ...))) then return true end end
    return false
end

-- The methods every Stack, and every Footer, shares. Daylight UI keeps both tables to itself, so they are read off one of each, made on a
-- frame nobody sees.
local function shared(make)
    local ok, one = guard(make, CreateFrame("Frame"))
    local mt = ok and type(one) == "table" and getmetatable(one)
    return type(mt) == "table" and type(mt.__index) == "table" and mt.__index or nil
end

local followed = false

-- Follows the builders for the session. Each of on's functions is told after Daylight UI's own ran:
--   filled(stack)              a Parts.Stack ended a fill: its pieces
--   columns(t)                 a Parts.Table took its rows: its head.rule
--   foot(foot)                 a Parts.Footer was laid: its frame.line
--   rule(t, parent, tall)      Parts.Rule made divider t
--   picked(b, wash, is)        Parts.PickWash showed or hid row or tile b's wash
--   icon(b, color)             Parts.SetItemIcon gave icon b its quality's color (nil: not known)
--   bar(bar, paint)            a Widgets.Bar was colored (PaintBar). paint.secret: in a color the client hides
--   card(d)                    a Social.Detail card was filled
--   slot(h, entry)             Slots.Paint filled gear slot h
--   tree(box, head)            a talent tree was filled, its heading head units high
--   ground(t, parent)          t is the ground of a card drawn by hand
--   reward(b)                  a Legacy reward's card was filled: b.bg
-- Nothing is told while on.quiet() is true: PenUltimate UI paints through one of Daylight UI's painters.
function Insides.Follow(on)
    local W = widgets()
    if followed or not W then return end
    followed = true
    local P, Fit = DUI.Win.Parts, Daylight.Fit

    -- part: the smaller part the builder belongs to, with its own errors.

    local function after(t, name, f, part)
        if part and not Fit.Ok(part) then return end
        local run = part and Fit.Guard(part) or guard
        hooksecurefunc(t, name, function(...)
            if not on.quiet() and (part == nil or Fit.Ok(part)) then run(f, ...) end
        end)
    end
    after(shared(P.Stack), "End", on.filled)
    after(shared(P.Footer), "Set", on.foot)
    after(P.TableClass, "SetRows", on.columns)
    after(P, "Rule", function(parent, tall)
        local t = select(parent:GetNumRegions(), parent:GetRegions())
        if t and t:GetObjectType() == "Texture" then on.rule(t, parent, tall == true) end
    end)

    -- A wash with a place of its own (home) is a tab's line or a card's name, no row. A list unpicks every row at each pick, so only one
    -- told of before is told of again as it goes.

    local lit = setmetatable({}, WEAK)              -- a row's wash told as shown -> true
    hooksecurefunc(P, "PickWash", function(b, wash, is, _, _, home)
        if not is and not lit[wash] or home ~= nil or on.quiet() or rawget(b, "pick") ~= wash then return end
        lit[wash] = is == true or nil
        guard(on.picked, b, wash, is == true)
    end)
    after(P, "SetItemIcon", function(b, _, quality)
        if not (b.edge and b.icon) then return end
        local r, g, bl
        if plain(quality) then r, g, bl = P.QualityColor(quality) end
        on.icon(b, r and { r, g, bl } or nil)
    end)

    local paints = setmetatable({}, WEAK)           -- bar -> its paint, one table a bar
    local function painted(bar, how, a)
        if type(bar) ~= "table" or not (bar.track and bar.fill) then return nil end
        local p = paints[bar] or {}
        paints[bar] = p
        p.how, p.a, p.secret = how, a, false
        return p
    end
    after(W, "BarFrom", function(bar, r, g, b, a)
        local p = painted(bar, "from", a)
        if not p then return end
        p[1], p[2], p[3], p.secret = r, g, b, anySecret(r, g, b, a)
        on.bar(bar, p)
    end)
    after(W, "BarPair", function(bar, lo, hi, o)
        local p = lo and hi and painted(bar, "pair")
        if not p then return end
        p.lo, p.hi, p.o = { lo.r, lo.g, lo.b, lo.a or 1 }, { hi.r, hi.g, hi.b, hi.a or 1 }, o
        p.secret = anySecret(unpack(p.lo)) or anySecret(unpack(p.hi))
        on.bar(bar, p)
    end)
    after(W, "BarAccent", function(bar, a)
        local p = painted(bar, "accent", a)
        if p then on.bar(bar, p) end
    end)

    local Social, C, Book = DUI.Social or {}, DUI.Char or {}, DUI.Book or {}
    after(Social.Detail, "Set", on.card, "cards")
    after(C.Slots, "Paint", on.slot, "gear")
    local T = Book.Talents
    after(T, "FillTree", function(box) if box.glow and box.tiles then on.tree(box, T.HEAD) end end, "talents")

    -- Drawn by hand, by no builder: the divider beside Legacy's lists and its reward cards (Legacy Trees.lua 360-366, Challenges.lua 470-473,
    -- Progress.lua 93-96), and the lines and grounds of the group finder's listing form and filters (Lfg Listing.lua 651-664, Panel.lua 342-345).

    local Legacy, Lfg = DUI.Legacy or {}, DUI.Lfg or {}
    for _, page in ipairs({ Legacy.Trees or false, Legacy.Challenges or false }) do
        after(page, "Build", function(p) if p.side.rule then on.rule(p.side.rule, p.side, true) end end, "legacy")
    end
    after(Legacy.Progress, "Render", function()
        local p = Legacy.Progress.page
        for _, b in ipairs(p and p.cards or {}) do if b.bg then on.reward(b) end end
    end, "legacy")
    after(Lfg.Listing, "Build", function(p)
        for _, t in ipairs(p.rules) do on.rule(t, p, false) end
        on.ground(p.saved.fill, p.saved)
    end, "lfg")
    after(Lfg.Panel, "Build", function() on.ground(Lfg.Panel.frame.fill, Lfg.Panel.frame) end, "lfg")
end
end
everyInside()
end

-- == Questions (internal: core Win.Open, Win.Close, Win.Feel.OPEN, CLOSE, Cancel and Shift, Motion.Ghost and
-- PickedWindowMotion; Popups/Questions.lua) ==

do
local function everyQuestion()
local Q = {}
Daylight.Questions = Q
local ASK = "DaylightUIAsk"

function Q.Available() return Daylight.Fit.Ok("questions") end

-- opened(f, lasts) after Daylight UI starts to show its question box f, closed(f, lasts) after it starts to hide it. lasts: its fade's seconds.
function Q.Watch(opened, closed)
    local W = DUI.Win
    local function hear(name, share, cb)
        quietly(ns.me.Hook, W, name, Daylight.Fit.Heard("questions", function(f)
            if f == rawget(_G, ASK) then cb(f, W.Feel[share]) end
        end))
    end
    hear("Open", "OPEN", opened)
    hear("Close", "CLOSE", closed)
end

-- Takes the place of question box f from Daylight UI, which would lift or sink it while it moves. False: a window motion of the player's
-- pick moves it.
function Q.Take(f)
    if DUI.Motion.PickedWindowMotion() then return false end
    DUI.Win.Feel.Cancel(f, "move")
    DUI.Win.Feel.Shift(f, 0)
    return true
end

-- cb(f) as the game has just hidden its window f, before Daylight UI fades an empty copy of its box in its place. True: cb shows its own.
function Q.WatchGone(cb)
    quietly(ns.me.Wrap, DUI.Motion, "Ghost", function(original, f, ...)
        if Daylight.Fit.Ok("questions") and not f:IsShown() and UIParent:IsVisible() and not f:IsForbidden() and f:GetAlpha() > 0.02 and cb(f) then
            return
        end
        return original(f, ...)
    end)
end

-- What a copy of a popup is made of, as Daylight UI makes its own: a window's box round f, and a button on it, which takes no click.
function Q.Box(f) API.Skin(f, { window = true }) end

function Q.Button(f)
    local b = API.Button(f, "")
    b:EnableMouse(false)
    return b
end

-- cb(f) after the game opens a popup of its own, f. It is heard where the game shows it: a script on the popup would run among the game's own.
function Q.WatchGame(cb)
    if type(rawget(_G, "StaticPopup_Show")) ~= "function" or type(rawget(_G, "StaticPopup_FindVisible")) ~= "function" then return end
    hooksecurefunc("StaticPopup_Show", function(which, _, _, data)
        local f = call(_G.StaticPopup_FindVisible, which, data)
        if f and not f:IsForbidden() then Daylight.Run(cb, f) end
    end)
end
end
everyQuestion()
end

-- == Loot roll cards (internal: Skins ns.RollStack, ns.Kit.ShellOf, a card's sweep, core Motion.SlideIn, Settle, AlphaTo; docs/tasks/lane-look-rolls.yaml) ==
--
-- What PenUltimateUI/Popups/RollCards.lua reaches, under Daylight.Fit's checks and the part's own guard. A card's pieces come from the public
-- "rollcard" paint.

do
local function everyRoll()
local Rolls = {}
Daylight.Rolls = Rolls

local function space()
    local ok, mod = Daylight.Fit.Guard("rolls")(DUI.GetModule, DUI, "Skins")
    return ok and type(mod) == "table" and mod.ns or nil
end

function Rolls.Available()
    return space() ~= nil and Daylight.Fit.Ok("rolls") and Daylight.Shells.Available()
end

-- cb() after each layout of the cards. A handle, or nil.
function Rolls.Hook(cb)
    local h = quietly(ns.me.Hook, space().RollStack, "Relayout", cb)
    return type(h) == "table" and h or nil
end

-- The lines beside copies of one item, made as they are first needed.
function Rolls.Brackets() return space().RollStack.brackets end

-- The shell round the icon of a card's parts.
function Rolls.IconShell(parts) return space().Kit.ShellOf(parts.icon:GetParent()) end

-- The cards that stand, in order.
function Rolls.Cards() return space().RollStack.Cards() end

-- Slides card in from dx units to the side over seconds, wait s from now, in place of Daylight UI's own short slide.
function Rolls.Come(card, dx, seconds, wait)
    DUI.Motion.Settle(card)
    DUI.Motion.SlideIn(card, dx, 0, seconds, wait)
end

-- Fades a card that leaves out over seconds and hides it then, in place of Daylight UI's own quick fade.
function Rolls.Go(card, seconds)
    DUI.Motion.AlphaTo(card, 1, 0)
    DUI.Motion.AlphaTo(card, 0, seconds, true)
end

-- The light that crosses a won card.
function Rolls.Light(card) return card.sweep end

-- Leaves more units between cards than the player's Spacing, from the next layout on. The setting itself stays as it is.
local more, roomy = 0, setmetatable({}, { __mode = "k" })   -- roomy: Daylight UI's settings -> the same with that room
local wrapped
function Rolls.Room(units)
    if units ~= more then more, roomy = units, setmetatable({}, { __mode = "k" }) end
    wrapped = wrapped or quietly(ns.me.Wrap, space().RollStack, "Settings", function(original)
        local s = original()
        if more == 0 or type(s) ~= "table" then return s end
        local out = roomy[s]
        if not out then
            out = {}
            for k, v in pairs(s) do out[k] = v end
            out.spacing = (s.spacing or 6) + more
            roomy[s] = out
        end
        return out
    end)
end

-- Gives the cards sizes of PenUltimate UI's ({ HEAD, ICON, TIMER, SUM, FOOT }, in units), or Daylight UI's own (nil), and lays them all out again.
-- Daylight UI fits a card's name and summary once per text, so each is fitted again.
local theirs
function Rolls.Sizes(given, cards)
    local C = space().RollCard
    if given and not theirs then
        theirs = {}
        for key in pairs(given) do theirs[key] = C[key] end
    end
    for key, n in pairs(given or theirs or {}) do C[key] = n end
    if not given then theirs = nil end
    for card in pairs(cards) do card.nameKey, card.sumKey, card.sumPips = nil, nil, nil end
    space().RollStack.Refresh()
end

-- The pieces of a card that the public paint does not name: its head, the frame its name is clicked on, its "1 of 2", the boxes of the
-- time and the summary, the players' marks, and the text Daylight UI measures names with.
function Rolls.More(card)
    return { head = card.head, hit = card.nameHit, dup = card.dup, timer = card.timerBox, foot = card.sumBox, ticks = card.ticks, measure = card.measure }
end
end
everyRoll()
end
