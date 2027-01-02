local stub, H, U, Sides = require("stub"), require("pu_harness"), require("unit_parity"), require("surface_parity")
local Scenes, Worlds = require("page_scenes"), require("page_worlds")

-- What each setting of a page changes: every control is set to other values, and each widget the addons touch meanwhile is
-- compared with how it looked before. A saved value that changed counts for nothing.

local M = {}

-- == The looks ==

-- The fields of a fake widget that a player sees.
local LOOK = { "__shown", "__alpha", "__points", "__w", "__h", "__scale", "__color", "__vertex", "__vertexAlpha",
    "__texture", "__atlas", "__texCoord", "__plainText", "__font", "__fontObject", "__textColor", "__gradient", "__rotation",
    "__desaturated", "__desaturation", "__level", "__strata", "__sublevel", "__layer", "__value", "__min", "__max",
    "__barColor", "__barTexture", "__thickness", "__shadowColor", "__shadowOffset", "__justifyH", "__blend",
    "__horizTile", "__vertTile", "__orientation", "__reverse", "__vertexOffsets", "__swipeColor", "__ignoreParentAlpha", "__mouse", "__clicks", "__wheel" }

local function byText(a, b) return tostring(a) < tostring(b) end
local DIGITS = "%.6g"
local function show(v, depth)
    if type(v) == "number" then return (DIGITS or v > -2 and v < 2 and "%.2f" or "%.1f"):format(v) end
    if type(v) ~= "table" then return tostring(v) end
    if rawget(v, "__type") or depth > 2 then return tostring(v) end
    local keys, out = {}, {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, byText)
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. show(v[k], depth + 1) end
    return "{" .. table.concat(out, ",") .. "}"
end

local function looks(w)
    local out = {}
    for i, k in ipairs(LOOK) do
        local v = rawget(w, k)
        out[i] = v == nil and (k == "__alpha" and "1" or "nil") or show(v, 0)
    end
    return out
end
local function look(w) return table.concat(looks(w), "|") end

-- One field of a widget, always the same table for the same two.
local fields = setmetatable({}, { __mode = "k" })
local function field(w, i)
    local of = fields[w] or {}
    fields[w] = of
    of[i] = of[i] or { widget = w, field = LOOK[i] }
    return of[i]
end

local stretch
local moved                                         -- widgets touched since the last look at them, while a scene plays
local function track()
    if M.tracking then return end
    M.tracking = true

    -- The client tells that a font was taken; the stub does not, and the addon then falls back to the game's own.
    local font = stub.Widget.SetFont
    stub.Widget.SetFont = function(...) font(...) return true end
    for k, fn in pairs(stub.Widget) do
        if type(k) == "string" and type(fn) == "function" and not (k:find("^Get") or k:find("^Is") or k:find("^Has") or k:find("^Can")) then
            stub.Widget[k] = function(self, ...)
                local e = stretch
                if e and type(self) == "table" then
                    if e[self] == nil then e[self] = look(self) end
                    if moved then moved[self] = true end
                end
                return fn(self, ...)
            end
        end
    end
end

local function where(w, win)
    local f = w
    while f do
        if f == win.specimen then return "preview" end
        if f == win.p.frame then return "settings" end
        if rawget(f, "__name") == "PenUltimateUIDropdownList" or rawget(f, "__name") == "DaylightUIAsk" then return "settings" end
        f = rawget(f, "__parent")
    end
    return "live"
end

local function seen(w, before, after)
    local p = rawget(w, "__parent")
    if type(p) == "table" and p.IsVisible and not p:IsVisible() then return false end
    return rawget(w, "__shown") or before:sub(1, 4) == "true"
end

local function name(w)
    if type(w) == "string" then return w end
    if w.field then return w.field .. " of " .. name(w.widget) end
    local parts = {}
    while w and #parts < 5 do
        parts[#parts + 1] = tostring(rawget(w, "__name") or rawget(w, "__type"))
        w = rawget(w, "__parent")
    end
    return table.concat(parts, " < ")
end

-- == The world ==

local function frames(w, n)
    for _ = 1, n do
        stub.Advance(0.05)
        for _, d in ipairs(H.OnUpdateFrames()) do stub.RunOnUpdate(d.frame, 0.05) end
        stub.RunTimers()
    end
end

-- The fields that change while nobody does anything: a sample's clock, a pulse.
local ticking = {}
local function idle(w)
    ticking, stretch = {}, {}
    local was = stretch
    for _ = 1, 15 do
        frames(w, 3)
        for x, before in pairs(was) do
            local after = look(x)
            if after ~= before then
                local now = looks(x)
                local i = 0
                for v in (before .. "|"):gmatch("(.-)|") do
                    i = i + 1
                    if v ~= now[i] then ticking[field(x, i)] = true end
                end
            end
        end
    end
    stretch = nil
end

-- Whether a look of x changed in a field that stands still by itself.
local function moves(x, before)
    local now, i = looks(x), 0
    for v in (before .. "|"):gmatch("(.-)|") do
        i = i + 1
        if v ~= now[i] and not ticking[field(x, i)] then return true end
    end
    return false
end

-- Runs fn and returns what it changed: { live = name of a widget, preview = name }.
local function changed(w, fn, quiet)
    local win = w.ns.Workspace.Window()
    stretch = {}
    local was = stretch
    fn()
    frames(w, 3)
    stretch = nil
    local out, touched, hits = {}, {}, {}
    for x, before in pairs(was) do
        local after = look(x)
        if before ~= after and moves(x, before) then
            touched[x] = true
            if not (quiet and quiet[x]) and seen(x, before, after) then
                local at = where(x, win)
                hits[x] = at
                if not out[at] then out[at] = name(x) end
            end
        end
    end
    return out, touched, hits
end

-- Every value a field of a widget on the screen has while scene plays, for those it changes: { [field] = { [value] = true } }. A field that
-- moves by itself says nothing about the widget's others.
local function trace(w, scene)
    local win, out = w.ns.Workspace.Window(), {}
    stretch = {}
    local was = stretch

    -- A play begins at another moment each time, so its steps land a hair apart.
    DIGITS = nil
    stub.timeTimers = true
    local said, live = {}, {}
    moved = {}
    local ok, err = pcall(scene[2], w, function(words)
        if words then said[words] = true end
        local now = moved
        moved = {}
        for x in pairs(now) do
            if live[x] == nil then live[x] = where(x, win) == "live" end
            if live[x] then
                local now = seen(x, "", "") and looks(x)
                for i = 1, #LOOK do
                    local f = field(x, i)
                    out[f] = out[f] or {}
                    out[f][now and now[i] or "-"] = true
                end
            end
        end
    end)
    stub.timeTimers, DIGITS = nil, "%.6g"
    stretch, moved = nil, nil
    if not ok then error(scene[1] .. ": " .. tostring(err), 0) end
    if next(said) then out["what it fades to"] = said end
    return out
end

local function same(a, b)
    for k in pairs(a) do if not b[k] then return false end end
    for k in pairs(b) do if not a[k] then return false end end
    return true
end

-- The widgets whose looks differ between two plays.
local function unlike(a, b)
    local out, none = {}, {}
    for x, v in pairs(a) do if not same(v, b[x] or none) then out[x] = true end end
    for x in pairs(b) do if not a[x] then out[x] = true end end
    return out
end

-- The scene in which values of setter set change the screen, or nil. A widget counts that looks the same each time the scene plays
-- without the value and differs both times it plays with it.
M.trace, M.unlike, M.name = trace, unlike, name
local function played(w, scenes, set, was, values, kept)
    for _, scene in ipairs(scenes) do

        -- One play for each value shows whether a closer look is worth its time. kept holds how the scene looks at rest.
        local rest = kept and kept[scene]
        if kept and not rest then
            trace(w, scene)
            rest = { trace(w, scene) }
            rest.quiet = unlike(rest[1], trace(w, scene))
            kept[scene] = rest
        end
        local likely = not rest
        for _, v in ipairs(rest and values or {}) do
            set(v)
            frames(w, 2)
            for x in pairs(unlike(rest[1], trace(w, scene))) do likely = likely or not rest.quiet[x] end
            set(was)
            frames(w, 2)
            if likely then break end
        end

        -- The play before the one that counts leaves each widget as value v has it.
        local function put(v)
            set(v)
            frames(w, 2)
            trace(w, scene)
        end
        if likely then put(was) end
        local base = likely and trace(w, scene)
        local quiet = likely and unlike(base, trace(w, scene))
        for _, v in ipairs(likely and values or {}) do
            put(v)
            local found = unlike(base, trace(w, scene))
            for x in pairs(quiet) do found[x] = nil end
            put(was)
            if next(found) then
                for x in pairs(unlike(base, trace(w, scene))) do found[x], quiet[x] = nil, true end
            end
            if next(found) then
                put(v)
                local more = trace(w, scene)
                put(was)
                local again = trace(w, scene)
                local differs, noise = unlike(base, more), unlike(base, again)
                for x in pairs(found) do
                    if differs[x] and not noise[x] then return scene[1], name(x) end
                end
            end
        end
    end
end

M.played = played
local WORLDS = { plates = "plates_parity", actionbars = "bars_parity", buffs = "buffs_parity", databar = "databar_parity",
    druidbars = "druid_parity", minimap = "minimap_parity", tooltips = "tooltips_parity", totems = "totems_parity", banners = "banners_parity" }
M.WORLDS = WORLDS

-- A tab whose settings show on another page's part is tried in that page's world.
M.ELSEWHERE = { ["general / Gradients"] = "plates" }
local function place(id, tab) return tab and M.ELSEWHERE[id .. " / " .. tab] or id end

local function mob(name, class, player)
    return { name = name, class = class, isPlayer = player, health = 640, maxHealth = 1000, pct = 64, mana = 300,
        maxMana = 500, power = 30, maxPower = 100, powerType = 0, powerToken = "MANA", level = 60, reaction = player and 5 or 2,
        guid = (player and "Player-1-0000" or "Creature-0-1-1-1-1-0000") .. name:upper() }
end

-- PenUltimate UI on all of Daylight UI, with a target, a focus and a pet.
function M.world(id, tab)
    track()
    id = place(id, tab)
    if WORLDS[id] then
        local L = require(WORLDS[id])
        local more = Worlds.MORE[id]
        local w = L.load(more and more.load)
        Scenes.game()
        if more then more.open(w) end
        return w
    end
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, infopanel = true, tooltip = true, qol = true, skins = true, quests = true,
        actionbars = true, nameplates = true, buffs = true, procs = true, auctionhouse = true, bags = id == "bags" or id == "windows" or id == "general" or nil, before = function()
            Sides.before()

            -- Party and raid take Daylight UI's place only with the game's secure header.
            stub.secure = true
            stub.TEMPLATES.SecureGroupHeaderTemplate = require("group_parity").Header
            Worlds.before(id)
            stub.SetScreen(2560, 1440, 0.64)
            stub.units.target = mob("Sapper", "WARRIOR", false)
            stub.units.targettarget = mob("Briscol", "SHAMAN", true)
            stub.units.focus = mob("Frost", "MAGE", true)
            stub.units.focustarget = mob("Briscol", "SHAMAN", true)
            stub.units.pet = mob("Dusk", "WARRIOR", false)
            Scenes.game()
        end })
    if type(C_Item) == "table" and not C_Item.GetItemNameByID then C_Item.GetItemNameByID = function() end end

    -- PenUltimate UI leaves a part alone once the player switches Daylight UI's own back on, so one it has already is not switched.
    for _, x in ipairs({ { "meter:main", "InfoPanel", "meter.enabled" }, { "threat", "InfoPanel", "threat.enabled" },
        id == "healermana" and { "healermana", "UnitFrames", "healerMana.enabled" } or nil }) do
        if not ns.Daylight.Holds(x[1]) then DUI:Set(x[2], x[3], true) end
    end

    -- The tests' harness begins with some parts off. A player has every one on.
    local parts = {}
    for key, d in pairs(ns.DEFAULTS) do if type(d) == "table" and d.enabled ~= nil then parts[#parts + 1] = key end end
    table.sort(parts)
    for _, key in ipairs(parts) do ns.Daylight.SetOwn(key .. ".enabled", true) end
    if id == "personal" then DUI:Set("UnitFrames", "personal.enabled", true) end
    for _ = 1, 3 do stub.RunTimers() end
    local w = Sides.new(Sides.class(), { DUI = DUI, ns = ns })
    Worlds.open(w, id)
    return w
end

-- == The sweep ==

-- Notes each setting written to Daylight UI's own scopes while fn runs.
local function writes(w, fn)
    local out, set = {}, w.DUI.Set
    w.DUI.Set = function(self, scope, path, v)
        if scope ~= "PenUltimateUI" then out[#out + 1] = { scope, path, v } end
        return set(self, scope, path, v)
    end
    local ok, err = pcall(fn)
    w.DUI.Set = set
    if not ok then error(err, 0) end
    return out
end

-- Whether the writes of a setting change the screen with PenUltimate UI off: what Daylight UI alone makes of it.
function M.alone(w, list)
    for _, set in ipairs(list) do
        local was = {}
        for i, x in ipairs(set) do was[i] = w.DUI:Get(x[1], x[2]) end
        -- What changes while nothing is set moves by itself.
        local quiet = {}
        for _ = 1, 4 do
            local _, moves = changed(w, function() for i, x in ipairs(set) do w.DUI:Set(x[1], x[2], was[i]) end end)
            for x in pairs(moves) do quiet[x] = true end
        end
        local d = changed(w, function() for _, x in ipairs(set) do w.DUI:Set(x[1], x[2], x[3]) end end, quiet)
        for i, x in ipairs(set) do w.DUI:Set(x[1], x[2], was[i]) end
        frames(w, 2)
        if d.live then return d.live end
    end
end

local function copy(v) return type(v) == "table" and { unpack(v) } or v end

-- The values to try on control c: as the unit pages' sweeps, and a low one of a slider, since some parts are clear at either end.
local function tries(c)
    local o, values = c.o, U.values(c)
    if not o.choices and type(o.min) == "number" and type(o.max) == "number" then
        local step = o.step or 1
        local v = o.min + math.max(1, math.floor((o.max - o.min) * 0.1 / step + 0.5)) * step
        values[#values + 1] = { v, tostring(v) }
    end
    return values
end

-- A few of them, first to last: a list of every font says no more than six do.
local function some(values)
    if #values <= 6 then return values end
    local out = {}
    for i = 0, 5 do out[i + 1] = values[1 + math.floor(i * (#values - 1) / 5)] end
    return out
end

-- Of the widgets in hits, those that look one way at value a and another at b each time set puts them there: { live = name, preview = name }.
-- What a repaint starts anew by itself differs between two looks at one value.
local function held(w, set, a, b, hits)
    local was = {}
    for i = 1, 4 do
        if i % 2 == 1 then set(a) else set(b) end
        frames(w, 8)
        was[i] = {}
        for x in pairs(hits) do was[i][x] = looks(x) end
    end
    local out = {}
    for x, at in pairs(hits) do
        if not out[at] then
            for i, v in ipairs(was[1][x]) do
                local other = was[2][x][i]
                if v ~= other and was[3][x][i] == v and was[4][x][i] == other and not ticking[field(x, i)] then out[at] = name(x) break end
            end
        end
    end
    return out
end

-- quick leaves the scenes out. Every control of the page: { [tab / section / label] = { live, preview, tries } } and their order.
function M.page(w, id, only, quick)
    local WS = w.ns.Workspace
    local at, order = {}, {}
    WS.Open(id)
    local tabs = {}
    for _, b in ipairs(rawget(_G, "T").sections(WS.Window())) do tabs[#tabs + 1] = b.text:GetText() end
    for _, tab in ipairs(tabs) do
        if not only or only[tab] then
            w:open(id, tab)
            frames(w, 4)
            Scenes.tab = tab
            idle(w)
            local done = {}

            -- Runs fn while the settings that brought s's control up stand as they did then.
            local function reached(s, fn)
                local was = {}
                for i, step in ipairs(s.chain or {}) do
                    was[i] = copy(step[1].get())
                    step[1].set(copy(step[2]))
                end
                frames(w, 2)
                local ok, err = pcall(fn)
                for i = #was, 1, -1 do s.chain[i][1].set(was[i]) end
                frames(w, 2)
                if not ok then s.error = tostring(err) end
            end
            local function visit(e, depth, chain)
                local key = tab .. " / " .. e.section .. " / " .. e.label
                if done[key] then return end
                done[key] = true
                local s = { tries = 0, writes = {}, chain = chain }
                at[key], order[#order + 1] = s, key
                local o, was = e.c.o, nil
                was = o.get()
                if type(was) == "table" then was = { unpack(was) } end
                local values, back = tries(e.c), U.keep(e.c)
                local ok, err = pcall(function()
                    -- What changes when the value it has is set again says nothing about it.
                    local _, quiet = changed(w, function() if was ~= nil then o.set(was) end end)
                    for _, v in ipairs(values) do
                        local resting = {}
                        for _, x in ipairs(w:controls()) do if U.off(x.c) then resting[x.section .. " / " .. x.label] = true end end
                        local d
                        local hits
                        local put = writes(w, function() d, _, hits = changed(w, function() o.set(v[1]) end, quiet) end)
                        if next(hits) then d = held(w, function(x) if x == nil then back() else o.set(copy(x)) end end, was, v[1], hits) end
                        if put[1] then s.writes[#s.writes + 1] = put end
                        s.tries = s.tries + 1
                        s.live, s.preview = s.live or d.live, s.preview or d.preview

                        -- A number or a color that shows needs no other value. A switch or a choice may bring up other rows.

                        if s.live and not o.choices and type(was) ~= "boolean" then break end
                        if depth < 3 then
                            for _, x in ipairs(w:controls()) do
                                if resting[x.section .. " / " .. x.label] and not U.off(x.c) then
                                    local longer = { unpack(chain or {}) }
                                    longer[#longer + 1] = { o, copy(v[1]) }
                                    visit(x, depth + 1, longer)
                                end
                            end
                        end
                    end
                end)
                if not ok then s.error = tostring(err) end
                pcall(function()
                    if o.reset and was == nil then o.reset.run() else o.set(was) end
                    frames(w, 2)
                end)
            end
            for _, e in ipairs(w:controls()) do if not U.off(e.c) then visit(e, 1) end end

            local function asleep()
                local out = {}
                for _, e in ipairs(w:controls()) do
                    local s = at[tab .. " / " .. e.section .. " / " .. e.label]
                    if s and not s.rests and not s.live then out[#out + 1] = { e, s } end
                end
                return out
            end

            -- One that changed nothing is tried again while a switch, a choice or an opacity of its section stands at each of its values.
            for _, pair in ipairs(asleep()) do
                local e, s = pair[1], pair[2]
                reached(s, function()
                    for _, x in ipairs(w:controls()) do
                        if s.live then return end
                        if x.section == e.section and x.label ~= e.label and not U.off(x.c) and (x.c.o.choices or type(x.c.o.get()) == "boolean" or x.label:lower():find("opacity", 1, true)) then
                            local was = copy(x.c.o.get())
                            for _, v in ipairs(tries(x.c)) do
                                pcall(function()
                                    x.c.o.set(copy(v[1]))
                                    frames(w, 2)
                                    if U.off(e.c) then return end
                                    local own = copy(e.c.o.get())
                                    local _, quiet = changed(w, function() if own ~= nil then e.c.o.set(copy(own)) end end)
                                    for _, y in ipairs(tries(e.c)) do
                                        local d, _, hits = changed(w, function() e.c.o.set(copy(y[1])) end, quiet)
                                        if next(hits) and own ~= nil then d = held(w, function(z) e.c.o.set(copy(z)) end, own, y[1], hits) end
                                        if d.live or d.preview and not s.preview then
                                            s.needs = (d.live and "live" or "preview") .. " with " .. x.label .. " = " .. v[2]
                                        end
                                        s.preview = s.preview or d.preview
                                        if d.live then s.live = s.needs break end
                                    end
                                    e.c.o.set(copy(own))
                                end)
                                if s.live then break end
                            end
                            pcall(function() x.c.o.set(was) frames(w, 2) end)
                        end
                    end
                end)
            end

            -- Then while the game plays each scene.
            local kept = {}
            for _, pair in ipairs(asleep()) do
                local e, s = pair[1], pair[2]
                reached(s, function()
                    local list = {}
                    for i, v in ipairs(tries(e.c)) do list[i] = v[1] end
                    local scene, what = played(w, (quick or Worlds.Still(id)) and {} or id == "banners" and Scenes.BANNER or Scenes.PAGES[place(id, tab)] or Scenes.ALL, function(v) if v ~= nil then e.c.o.set(copy(v)) end end, copy(e.c.o.get()), list, not s.chain and kept or {})
                    s.scene, s.live = scene, scene and scene .. ": " .. what
                end)
            end
            for _, e in ipairs(w:controls()) do
                local key = tab .. " / " .. e.section .. " / " .. e.label
                if not done[key] then done[key] = true at[key] = { rests = e.c.o.hidden and e.c.o.hidden() and "hidden" or "gray" } order[#order + 1] = key end
            end
        end
    end
    return at, order
end

-- The rows that only pick what the ones under them set or copy. Tried, they would leave the rest of the tab on another part.
local PICKS = { ["Settings for"] = true, ["Copy look from"] = true, ["Another bar"] = true }

-- The Combat text preview plays a round of numbers over and over, so a setting of one kind shows only while that kind is up: the parts of a
-- round to try each setting at. at(i) puts the preview at the i-th.
local MOMENTS = 6
local function at(w, i)
    local p = w.ns.WorkspaceCombatTextPreview.Shown("numbers")
    if p then p.now = w.ns.CombatText.EVERY * (10 + i / MOMENTS) end
end

-- The settings a player can use on one tab as the page opens, in order: { { key, moved, name } }, moved "screen", "preview" or nil for one
-- that changes neither at any of its values, name a widget it changes. only: any (one seen on either is not tried further), and i and n
-- (every n-th, from the i-th).
function M.rest(w, id, tab, only)
    only = only or {}
    w:open(id, tab)
    frames(w, 4)
    idle(w)
    local out, rounds = {}, id == "combattext" and (tab == "Numbers" or tab == "Colors")
    for nth, e in ipairs(w:controls()) do
        if nth % (only.n or 1) == (only.i or 1) % (only.n or 1) and not U.off(e.c) and not PICKS[e.label] then
            local o, was = e.c.o, copy(e.c.o.get())
            local back, moved, what = U.keep(e.c), nil, nil
            local function try(moment)
                local function put(v)
                    if moment then at(w, moment) end
                    if v == nil then back() else o.set(copy(v)) end
                end
                if moment then put(was) frames(w, 2) end
                for _, v in ipairs(some(tries(e.c))) do
                    local _, _, hits = changed(w, function() put(v[1]) end)
                    local d = next(hits) and held(w, put, was, v[1], hits) or {}
                    moved = d.live and "screen" or moved or d.preview and "preview"
                    what = d.live or what or d.preview
                    if moved == "screen" or only.any and moved then return end
                end
            end
            for moment = 1, rounds and MOMENTS or 1 do
                if not moved then try(rounds and moment or nil) end
            end
            back()
            frames(w, 2)
            out[#out + 1] = { tab .. " / " .. e.section .. " / " .. e.label, moved, what }
        end
    end
    return out
end

-- The names of page id's tabs.
function M.tabs(w, id)
    w.ns.Workspace.Open(id)
    local out = {}
    for _, b in ipairs(rawget(_G, "T").sections(w.ns.Workspace.Window())) do out[#out + 1] = b.text:GetText() end
    return out
end

-- == The check every release runs ==

-- The tabs each test file tries, { page, tab, ... } for one world of its own. "Cast bar 1/3" is the first of every three settings of that tab.
M.FILES = {
    ["a"] = { { "personal", "Bars and text 1/2" } },
    ["b"] = { { "personal", "Bars and text 2/2" } },
    ["c"] = { { "general", "Borders and glow", "Fading" } },
    ["d"] = { { "general", "Colors", "Endings", "Bursts" } },
    ["e"] = { { "plates", "Auras" } },
    ["f"] = { { "actionbars", "Look", "Bars", "Button text" } },
    ["g"] = { { "general", "Fonts", "Unit frames", "Cast bars", "Panels" } },
    ["h"] = { { "plates", "Texts and marks" }, { "afk", "Screen" } },
    ["i"] = { { "general", "Gradients 1/3" }, { "profiles", "Profiles", "Daylight UI profiles" } },
    ["j"] = { { "general", "Gradients 2/3" } },
    ["k"] = { { "general", "Gradients 3/3" } },
    ["l"] = { { "chat", "Appearance 1/2" } },
    ["m"] = { { "chat", "Appearance 2/2" } },
    ["n"] = { { "allunits", "Click-casting", "Aura lists", "Heals and dispels", "Range and leader tools" }, { "procs", "Alerts", "Every alert" } },
    ["o"] = { { "combattext", "Game's numbers 1/2" }, { "auction", "Window", "Buying and selling", "Prices" } },
    ["p"] = { { "combattext", "Game's numbers 2/2" }, { "npc", "Window" } },
    ["q"] = { { "tooltips", "Style and place 1/2" }, { "datatexts", "Texts", "Panel" } },
    ["r"] = { { "tooltips", "Style and place 2/2" }, { "cooldowns", "Layout", "Fading" } },
    ["s"] = { { "plates", "Cast bar 1/4" }, { "flight", "Flight timer" } },
    ["t"] = { { "plates", "Cast bar 2/4" }, { "databar", "Bar", "Look", "Slots", "Fade" } },
    ["u"] = { { "plates", "Cast bar 3/4" }, { "minimap", "General", "Buttons and tracking", "Clock and texts" } },
    ["v"] = { { "plates", "Cast bar 4/4" }, { "healermana", "General", "Colors", "Text", "Fade" } },
    ["w"] = { { "combattext", "Numbers 1/3" } },
    ["x"] = { { "combattext", "Numbers 2/3" } },
    ["y"] = { { "plates", "General", "Body", "Rail", "Combo points" }, { "totems", "Timers", "Look", "Animation", "Fade" } },
    ["z"] = { { "plates", "Special mobs", "Threat" }, { "tooltips", "What cards show" } },
    ["aa"] = { { "personal", "What shows", "Look", "Auras", "Fading" }, { "druidbars", "What shows", "Layout", "Look", "Text" } },
    ["ab"] = { { "plates", "Size and place 1/2" }, { "character", "Window" } },
    ["ac"] = { { "plates", "Size and place 2/2" }, { "general", "Moving frames" } },
    ["ad"] = { { "buffs", "Missing buffs 1/2" }, { "bags", "Bags", "Bank", "Alts", "Groups" } },
    ["ae"] = { { "buffs", "Missing buffs 2/2" }, { "combattext", "Colors", "Messages" } },
    ["af"] = { { "cooldowns", "Icons 1/2" }, { "xp", "Layout", "Content", "Appearance", "Gains", "Visibility", "Reputation" } },
    ["ag"] = { { "cooldowns", "Icons 2/2" } },
    ["ah"] = { { "plates", "Friendly plates" }, { "life", "Everyday", "Cursor and resting", "Battlegrounds", "Scenes" } },
    ["ai"] = { { "banners", "All banners", "Level up", "Zone title", "Quest progress", "Pull timer", "Boss down", "Reputation", "Death" }, { "portraits", "General", "Player", "Target", "PvP frames", "Party" } },
    ["aj"] = { { "banners", "Flight landing", "Crowd control alert", "Talking head", "Boss timeline" }, { "loot", "Loot feed", "Loot rolls" } },
    ["ak"] = { { "windows", "Windows", "Quest tracker", "Window options" }, { "chat", "Layout", "Visibility", "Messages", "Filters and alerts", "Message colors", "Whispers", "History", "Speech bubbles", "Second panel" } },
    ["al"] = { { "general", "Scale and motion 1/2" }, { "buffs", "General", "Buff bar", "Debuff bar", "Categories" } },
    ["am"] = { { "general", "Scale and motion 2/2" }, { "threat", "Windows", "Layout", "Content", "Appearance", "Visibility" } },
    ["an"] = { { "actionbars", "Button behavior", "Bag bar and menu" }, { "meters", "Windows", "Layout", "Content", "Appearance", "Visibility", "Details window", "Summary and threat windows" }, { "questtracker", "Layout", "Behavior", "Colors", "Fading" } },
    ["ao"] = { { "combattext", "Numbers 3/3" }, { "questjournal", "Map", "Marker and arrow" } },
}

-- "Cast bar 1/3" as "Cast bar", 1, 3.
local function part(tab)
    local name, i, n = tab:match("^(.-) (%d+)/(%d+)$")
    return name or tab, tonumber(i or 1), tonumber(n or 1)
end

-- The pages retail has none of.
local FOREVER = { druidbars = true }

-- Fails on a setting that changes nothing as its page opens, unless page_waits.lua says what it waits for, and on a wait that is over.
local function check(id, tabs)
    if FOREVER[id] and os.getenv("PENULTIMATEUI_GAME") == "retail" then return end
    local waits, w = require("page_waits")[id] or {}, M.world(id, (part(tabs[1])))
    local listed, dead, over = {}, {}, {}
    for _, page in pairs(M.FILES) do
        for _, at in ipairs(page) do if at[1] == id then for i = 2, #at do listed[part(at[i])] = true end end end
    end
    local here = {}
    for _, tab in ipairs(M.tabs(w, id)) do
        here[tab] = true
        T.truthy(listed[tab], id .. " / " .. tab .. " has no test: add it to M.FILES")
    end
    for _, tab in ipairs(tabs) do
        local name, i, n = part(tab)
        for _, r in ipairs(here[name] and M.rest(w, id, name, { any = true, i = i, n = n }) or {}) do
            local wait = waits[r[1]]
            if os.getenv("PAGE_REST") then print("REST", id, r[1], r[2] or "-", r[3] or "") end
            if not r[2] and not wait then dead[#dead + 1] = r[1] end
            if r[2] and wait and not wait.either then over[#over + 1] = r[1] end
        end
    end
    T.eq(table.concat(dead, "\n"), "", id .. ": settings that change nothing")
    T.eq(table.concat(over, "\n"), "", id .. ": settings that page_waits.lua says wait, and do not")
end

function M.register(list)
    for _, at in ipairs(list) do
        T.test("every setting changes something: " .. table.concat(at, " / "), function() check(at[1], { unpack(at, 2) }) end)
    end
end

return M
