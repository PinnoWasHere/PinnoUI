local stub = require("stub")
local R = require("reach")
local BW = require("bagworld")
local NW = require("npcworld")
local CW = require("charworld")
require("former_look").Use()

-- Codex review 1 of p3-window-reach (docs/tasks/p3-window-reach-review1.md): findings 1, 2, 4, 5
-- and 9, each on the case the review gave.

local function frame(n)
    for _ = 1, n or 1 do
        stub.RunTimers()
        DaylightUI.Win.Followers.Tick()
        local d = DaylightUI.Win.Feel.Driver()
        if d then stub.RunOnUpdate(d, 1 / 30) end
        local m = DaylightUI.Motion.Driver()
        if m then stub.RunOnUpdate(m, 1 / 30) end
    end
end

-- The PenUltimate UI module's saved windows table in every profile of a saved DaylightUIDB.
local function savedWindows(sv)
    local out = {}
    for _, p in pairs(sv.profileData or {}) do
        local m = type(p) == "table" and type(p.modules) == "table" and p.modules.PenUltimateUI
        if type(m) == "table" and type(m.windows) == "table" then out[#out + 1] = m.windows end
    end
    return out
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

-- A logout: Daylight UI keeps only what differs from the defaults (DB.lua 1191-1204). Returns a
-- copy of the saved table, as the next load gets it.
local function logout()
    stub.FireEvent("PLAYER_LOGOUT")
    return copy(_G.DaylightUIDB)
end

local function loadSaved(saved)
    return R.load(function()
        BW.world()()
        _G.DaylightUIDB = saved
    end, { bags = true })
end

local function openBags()
    BW.OpenBags()
    T.truthy(DaylightUIBag:IsShown(), "fixture: the bags open")
    return DaylightUIBag
end

-- Finding 1. The reviewer's saved profile: the windows on with a background at 34%, saved by a
-- build before the per-window switches (no switch, no schema mark).
local function oldProfile()
    local _, ns = loadSaved(nil)
    R.set(ns, "enabled", true)
    R.set(ns, "bodyAlpha", 0.34)
    local sv = logout()
    for _, w in ipairs(savedWindows(sv)) do
        w.schema = nil
        for _, win in ipairs(ns.Style.WINDOW.windows) do w[win[1] .. "On"] = nil end
    end
    T.eq(#savedWindows(sv), 1, "fixture: one saved profile")
    local w = savedWindows(sv)[1]
    T.eq(w.enabled, true, "fixture: saved on")
    T.near(w.bodyAlpha, 0.34, 1e-9, "fixture: saved background")
    return sv
end

T.test("windows reach review 1: a profile saved before the switches, with the windows on, keeps the bags off", function()
    local DUI, ns = loadSaved(oldProfile())
    T.eq(ns.Windows.State(), "on", "the windows on, as saved")
    local f = openBags()
    R.native(DUI, ns, f, "the bags stay Daylight UI's")
    -- The Windows switch came with the look everywhere (D19), so it is on for a saved profile too.

    for _, s in ipairs(ns.Style.WINDOW.switches) do
        T.eq(ns.mod.db.windows[s[1] .. "On"], s[1] == "character" or s[1] == "other", s[2] .. "'s switch")
    end
    T.near(R.dressedOnShow(DUI, ns, DaylightUICharacter, "character"), 0.34, 1e-6,
        "the Character window keeps its saved background")
    R.noErrors()

    -- The next load keeps it: the switches and the mark are saved.

    local DUI2, ns2 = loadSaved(logout())
    local f2 = openBags()
    R.native(DUI2, ns2, f2, "the bags stay Daylight UI's after a reload")
    T.eq(ns2.mod.db.windows.schema, ns2.Windows.SCHEMA, "the mark is kept")

    -- The player's own choice turns a window on.

    R.set(ns2, "bagsOn", true)
    R.dressedAs(DUI2, ns2, f2, { body = 0.34, rule = 0.40, shadow = 0.26, shadowSize = 16 }, "bags on by the player")
    local DUI3, ns3 = loadSaved(logout())
    R.dressedAs(DUI3, ns3, openBags(), { body = 0.34, rule = 0.40, shadow = 0.26, shadowSize = 16 },
        "and stays on after a reload")
    R.noErrors()
end)

T.test("windows reach review 1: a fresh profile takes every window, and keeps them across a reload", function()
    local DUI, ns = loadSaved(nil)
    T.eq(ns.mod.db.windows.schema, ns.Windows.SCHEMA, "a fresh profile is marked")
    R.set(ns, "enabled", true)
    R.dressedAs(DUI, ns, openBags(), R.MAJOR, "bags")
    local DUI2, ns2 = loadSaved(logout())
    R.dressedAs(DUI2, ns2, openBags(), R.MAJOR, "bags after a reload")
    R.dressedOnShow(DUI2, ns2, DaylightUINpc, "the NPC window after a reload")
    R.noErrors()
end)

T.test("windows reach review 1: a profile saved off before the switches takes the shipped switches when turned on", function()
    local _, ns0 = loadSaved(nil)
    R.set(ns0, "bodyAlpha", 0.34)
    local sv = logout()
    for _, w in ipairs(savedWindows(sv)) do w.schema = nil end
    local DUI, ns = loadSaved(sv)
    R.set(ns, "enabled", true)
    R.dressedAs(DUI, ns, openBags(), { body = 0.34, rule = 0.40, shadow = 0.26, shadowSize = 16 }, "bags")
    R.noErrors()
end)

-- Finding 2. A peer paints the top line flat after Daylight UI's gradient, claiming nothing.
T.test("windows reach review 1: a peer's flat top line after Daylight UI's gradient does not repaint the windows again and again", function()
    local DUI, ns = R.load(NW.world({}))
    local calls = 0
    local seen, windows = {}, 0
    DUI.API.For("Peer").Paint("window", function(w, parts)
        calls = calls + 1
        if not seen[w] then seen[w], windows = true, windows + 1 end
        if type(parts.topLine) == "table" then parts.topLine:SetVertexColor(0.2, 0.4, 0.6, 1) end
    end)
    R.set(ns, "enabled", true)
    NW.Quest("COMPLETE", NW.Candles())
    frame(30)
    R.dressedAs(DUI, ns, DaylightUINpc, R.NPC, "fixture: npc dressed")
    calls = 0
    R.set(ns, "otherOn", false)
    for _ = 1, 60 do stub.RunTimersOnce() end
    local first = calls
    R.native(DUI, ns, DaylightUINpc, "npc given back")
    T.eq(ns.Windows.Pending(), 0, "nothing owed")
    for _ = 1, 60 do stub.RunTimersOnce() end
    print(("  peer callbacks: %d over the switch and 60 ticks, %d over 60 more"):format(first, calls - first))

    -- PenUltimate UI asks one repaint. Daylight UI repaints them itself as each of the switch's own paints ends.

    T.truthy(first <= 4 * windows, ("%d peer callbacks for %d windows"):format(first, windows))
    T.eq(calls - first, 0, "no more repaints")
    R.noErrors()
end)

-- Finding 2, the second half: a line that stays owed (its gradient never comes) is asked for on the
-- timed tries alone, however often the Character window paints in between.
T.test("windows reach review 1: a line that stays owed asks Daylight UI's repaint only on the timed tries", function()
    local DUI, ns = R.load(NW.world({}))
    R.set(ns, "enabled", true)
    NW.Quest("COMPLETE", NW.Candles())
    frame(30)
    local top = DaylightUINpc.topLine
    local grad = top.SetGradient
    top.SetGradient = function() end
    local offs = 0
    local off = DUI.API.Off

    -- The NPC window's tile paint stops with its switch (docs/tasks/p3-parts-npc.yaml): not a
    -- repaint asked for the line.

    local tiles = ns.Windows.QuestPaints().questitem
    T.truthy(tiles, "fixture: the NPC window's tile paint")
    DUI.API.Off = function(h, ...)
        if h ~= tiles then offs = offs + 1 end
        return off(h, ...)
    end
    R.set(ns, "otherOn", false)
    for _ = 1, 200 do stub.RunTimersOnce() end
    DUI.API.Off = off
    top.SetGradient = grad
    print(("  repaints asked: %d"):format(offs))
    T.truthy(offs <= ns.Windows.TRIES + 1, ("%d repaints asked, at most the timed tries %d and the first"):format(offs,
        ns.Windows.TRIES + 1))
    R.noErrors()
end)

-- Finding 4. A later painter claims nothing and paints the Character window's header rule.
T.test("windows reach review 1: a window shown after a hidden repaint keeps a later painter's header rule", function()
    local world = CW.world({ items = { Head = CW.item("Crown", { quality = 3 }) } })
    local DUI, ns = R.load(world)
    R.set(ns, "enabled", true)
    local f = DaylightUICharacter
    DUI.API.For("Peer").Paint("window", function(w, parts)
        if w == f and type(parts.rule) == "table" then parts.rule:SetVertexColor(0.9, 0.8, 0.7, 0.71) end
    end)
    ToggleCharacter("PaperDollFrame")
    DUI.Char.Follow.Tick()
    stub.RunTimers()
    T.near(R.vc(f.rule)[4], 0.71, 1e-6, "the later painter's rule on the opened window")
    f:Hide()
    stub.RunTimers()
    DUI.Win.Repaint(f)
    stub.RunTimers()
    T.near(R.vc(f.rule)[4], 0.71, 1e-6, "the later painter's rule after the hidden repaint")
    f:Show()
    stub.RunTimers()
    T.near(R.vc(f.rule)[4], 0.71, 1e-6, "the later painter's rule after reopening")
    T.truthy(ns.Windows.Body(f) and ns.Windows.Body(f):IsShown(), "the body painted as it shows")
    T.eq(R.shell(DUI, f):IsShown(), false, "the shell hidden")
    R.noErrors()
end)

-- Finding 5. Bags' header off hides its rule after the repaint (ApplyHeader); the tint goes too.
T.test("windows reach review 1: the bags draw no header tint while their header is off", function()
    local DUI, ns = loadSaved(nil)
    R.set(ns, "enabled", true)
    R.set(ns, "headerAlpha", 0.3)
    local f = openBags()
    local band = ns.Windows.Body(f).band
    T.truthy(band and band:IsShown(), "fixture: the tint with the header shown")
    DaylightUI:Set("Bags", "showHeader", false)
    stub.RunTimers()
    T.eq(f.rule:IsShown(), false, "fixture: Daylight UI hid the rule")
    T.falsy(band:IsShown(), "no tint with the header off")
    R.set(ns, "headerAlpha", 0.4)
    T.falsy(band:IsShown(), "and none after a look change")
    DaylightUI:Set("Bags", "showHeader", true)
    stub.RunTimers()
    T.truthy(band:IsShown(), "the tint back with the header")
    DaylightUI:Set("Bags", "showHeader", false)
    stub.RunTimers()
    T.falsy(band:IsShown(), "and gone again")
    R.dressedAs(DUI, ns, f, R.MAJOR, "bags")
    R.noErrors()
end)

-- Finding 9. A secret window switch or NPC color reads as its default, with no error.
T.test("windows reach review 1: a secret window switch or NPC color reads as its default", function()
    local DUI, ns = R.load(NW.world({}))
    local w = ns.mod.db.windows
    w.borderSource = "custom"
    w.borderColor = stub.Secret({ 1, 0, 0 })
    w.ruleColor = { stub.Secret(1), 0, 0 }
    w.ruleSource = stub.Secret("custom")
    w.otherOn = stub.Secret(false)
    R.set(ns, "enabled", true)
    NW.Quest("COMPLETE", NW.Candles())
    frame(30)
    R.dressedAs(DUI, ns, DaylightUINpc, R.NPC, "npc on by its default")
    local v = ns.Style.WindowValues(function(k) return w[k] end, "WARRIOR")
    T.deq(v.border.color, ns.Style.WindowValues(function() end, "WARRIOR").border.color, "the default custom color")
    T.eq(v.rule.pair[1], v.rule.color, "the rule on the class accent")
    R.noErrors()

    -- The switches are read through ns.Switch, which never compares a secret.

    local function source(name)
        local fh = assert(io.open(stub.PLUGIN_DIR .. name, "rb"))
        local text = fh:read("*a")
        fh:close()
        return text
    end
    T.falsy(source("Windows/Windows.lua"):find("get(Style.WindowSwitch", 1, true), "Windows.lua reads no switch raw")
    T.truthy(source("Settings/WorkspaceWindows.lua"):find("Style.WindowPlain(key, ns.Get(path), default())", 1, true),
        "the page reads each setting through Style.WindowPlain (its controls: test_windows_reach_review2)")
end)
