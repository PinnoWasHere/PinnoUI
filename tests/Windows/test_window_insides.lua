local stub = require("stub")
local R = require("reach")
local C = require("controls_world")
local L = require("parts_lists")

-- The insides of every window outside the 14 in the 14 windows' look (PenUltimateUI/Windows/WindowInsides.lua; docs/tasks/windows-insides.yaml), on
-- Daylight UI's real builders in a fake game. No window here has a name PenUltimate UI knows.

local function load(on)
    local DUI, ns = C.load(on)
    L.ns = ns
    return DUI, ns
end

-- A window of Daylight UI's kit with one of every shared piece.
local function window(DUI, name)
    local P, W = DUI.Win.Parts, DUI.Widgets
    local f = DUI.Win.New({ name = name or "SomeNewWindow", w = 600, h = 500 })
    f:Show()
    local o = { f = f, stack = P.Stack(f, {}), foot = P.Footer(f), rule = P.Rule(f, true) }
    o.rule:SetPoint("TOPLEFT", f, "TOPLEFT", 200, 0)
    o.rule:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 200, 0)
    function o.fill(picked)
        local s = o.stack
        s:Begin()
        o.section = s:Section("Heading")
        o.row = s:Row({ text = "A row" })
        o.lines = { s:Line({ text = "One", id = 1, picked = picked == 1 }), s:Line({ text = "Two", id = 2, picked = picked == 2 }) }
        o.tile = s:Items({ { name = "Linen Cloth", quality = 3, picked = picked == "tile" } })[1]
        s:End()
    end
    o.fill(1)
    o.foot:Set({ { text = "Go", primary = true }, { text = "Close" } })
    o.table = P.Table(f, { head = { { id = "name", text = "Name", fill = true } }, make = { line = function(b) P.ItemIcon(b, 20) end },
        fill = { line = function(b, d) P.SetItemIcon(b, 1, d.quality) end } })
    o.table:SetRows({ { kind = "line", quality = 4 }, { kind = "line" } })
    o.table:Pick(2)
    o.accent, o.class = W.Bar(f), W.Bar(f)
    W.BarAccent(o.accent)
    W.BarFrom(o.class, 0.2, 0.4, 0.6)
    L.frame(5)
    return o
end

local function lineOf(ns, line, role, what)
    T.eq(line:IsShown(), false, what .. ": Daylight UI's hidden")
    local v = ns.Windows.Values()[role]
    L.paints(ns.Windows.Overlay(line) or ns.Windows.StandIn(line), R.classColor(ns), v.alpha, what)
end

local function dressed(ns, o, what)
    local v, accent = ns.Windows.Values(), R.classColor(ns)
    lineOf(ns, o.section.line, "section", what .. "heading line")
    lineOf(ns, o.foot.frame.line, "footer", what .. "footer line")
    lineOf(ns, o.table.head.rule, "section", what .. "column line")
    lineOf(ns, o.rule, "section", what .. "divider")
    T.near(ns.Windows.StandIn(o.rule):GetWidth(), L.px(o.f, v.section.size), 1e-6, what .. "divider: its size")
    L.picked(ns, o.lines[1], what .. "picked line")
    L.hovers(ns, o.row, o.row.hi, what .. "row")
    L.paints(o.table:Row(2).pick, accent, 0.21, what .. "picked table row")
    T.eq(o.tile.bg:IsShown(), false, what .. "tile: Daylight UI's background hidden")
    T.eq(o.tile.edge:IsShown(), false, what .. "tile: Daylight UI's ring hidden")
    T.eq(o.table:Row(1).edge:IsShown(), false, what .. "table icon: Daylight UI's ring hidden")
    T.eq(o.accent.track:IsShown(), false, what .. "bar: Daylight UI's track hidden")
    L.paints(ns.Windows.StandIn(o.accent.track), v.track.color, v.track.alpha, what .. "bar track")
    R.near({ o.accent.fill.__gradient[2].r, o.accent.fill.__gradient[2].g, o.accent.fill.__gradient[2].b }, v.fill.pair[2], what .. "bar fill")
end

T.test("insides: a window PenUltimate UI has no name for wears the look inside, made before the look or after", function()
    for _, before in ipairs({ true, false }) do
        local DUI, ns = load(not before)
        local o = window(DUI)
        if before then
            T.eq(o.section.line:IsShown(), true, "fixture: Daylight UI's")
            R.set(ns, "enabled", true)
            L.frame(5)
        end
        dressed(ns, o, before and "before: " or "after: ")
        T.eq(ns.Windows.Pending(), 0)
        R.noErrors()
    end
end)

T.test("insides: what a color means stays: a rarity, a class color's bar", function()
    local DUI, ns = load(false)
    local o = window(DUI)
    local g = o.class.fill.__gradient
    local lo, hi = { g[2].r, g[2].g, g[2].b }, { g[3].r, g[3].g, g[3].b }
    R.set(ns, "enabled", true)
    L.frame(5)
    g = o.class.fill.__gradient
    R.near({ g[2].r, g[2].g, g[2].b }, lo, "the dark end")
    R.near({ g[3].r, g[3].g, g[3].b }, hi, "the light end")
    T.eq(o.class.track:IsShown(), false, "its track is the look's")
    local rare = { DUI.Win.Parts.QualityColor(4) }
    local ring
    for _, t in ipairs({ o.table:Row(1):GetRegions() }) do
        if t:IsShown() and t:GetObjectType() == "Texture" and t ~= o.table:Row(1).edge then
            local c = R.vc(t)
            if math.abs(c[1] - rare[1]) + math.abs(c[2] - rare[2]) + math.abs(c[3] - rare[3]) < 1e-6 then ring = t end
        end
    end
    T.truthy(ring, "the icon's edge in its quality's color")
    R.noErrors()
end)

T.test("insides: a pick moves, a refill and a table's rows reused leave no look behind", function()
    local DUI, ns = load()
    local o = window(DUI)
    DUI.Win.Parts.PickLine(o.lines[1], false)
    DUI.Win.Parts.PickLine(o.lines[2], true)
    L.frame(20)
    L.picked(ns, o.lines[2], "the new pick")
    T.near(o.lines[1].pickEdge:GetWidth(), DUI.Win.Parts.PICK_EDGE, 1e-6, "the old one's edge is Daylight UI's again")
    o.fill("tile")
    L.frame(20)
    T.eq(ns.Windows.Overlay(o.section.line):IsShown(), true, "the reused heading")
    L.paints(o.tile.pick, R.classColor(ns), 0.21, "a picked tile")
    DUI.Win.Parts.PaintPick(o.tile, false)
    L.frame(5)
    local bg = nil
    for _, t in ipairs({ o.tile:GetRegions() }) do
        if t ~= o.tile.bg and t:IsShown() and t:GetDrawLayer() == "BACKGROUND" then bg = t break end
    end
    T.truthy(bg, "its housing is back")
    o.table:Pick(1)
    L.frame(20)
    T.eq(o.table:Row(2).pick:IsShown(), false, "the table's old pick")
    L.paints(o.table:Row(1).pick, R.classColor(ns), 0.21, "its new one")
    R.noErrors()
end)

T.test("insides: Windows off gives each piece back exactly, in a fight too, and on takes it again", function()
    local DUI, ns = load(false)
    local o = window(DUI)
    local was = R.snap(o.f)
    R.set(ns, "enabled", true)
    L.frame(5)
    dressed(ns, o, "on: ")
    for _, fight in ipairs({ false, true }) do
        stub.combat = fight
        ns.Daylight.SetOwn("windows.otherOn", false)
        if not fight then stub.RunTimers() end
        T.eq(o.section.line:IsShown(), true, "the heading's line at once, fight " .. tostring(fight))
        T.eq(o.tile.bg:IsShown(), true, "the tile at once, fight " .. tostring(fight))
        T.near(o.lines[1].pickEdge:GetWidth(), DUI.Win.Parts.PICK_EDGE, 1e-6, "the pick at once, fight " .. tostring(fight))
        stub.combat = false
        stub.FireEvent("PLAYER_REGEN_ENABLED")
        L.frame(5)
        R.sameSnap(was, R.snap(o.f), "off, fight " .. tostring(fight))
        T.eq(ns.Windows.Pending(), 0, "nothing owed")
        R.set(ns, "otherOn", true)
        L.frame(5)
        dressed(ns, o, "on again: ")
    end
    R.set(ns, "enabled", false)
    L.frame(5)
    R.sameSnap(was, R.snap(o.f), "the windows off")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("insides: a setting reaches what shows at once and what is hidden in the frames after", function()
    local DUI, ns = load()
    local o, hidden = window(DUI), window(DUI, "AnotherWindow")
    hidden.f:Hide()
    R.set(ns, "sectionAlpha", 0.7)
    T.near(R.vc(ns.Windows.Overlay(o.section.line))[4], 0.7, 1e-6, "the open window")
    L.frame(30)
    T.near(R.vc(ns.Windows.Overlay(hidden.section.line))[4], 0.7, 1e-6, "the hidden one")
    R.set(ns, "washAlpha", 0.5)
    T.near(R.vc(o.lines[1].pick)[4], 0.5, 1e-6, "the picked line")
    R.set(ns, "sectionSize", 3)
    T.near(ns.Windows.Overlay(o.section.line):GetHeight(), L.px(o.f, 3), 1e-6, "the line's size")
    T.near(ns.Windows.StandIn(o.rule):GetWidth(), L.px(o.f, 3), 1e-6, "the divider's")
    R.noErrors()
end)

T.test("insides: filled in a fight it is dressed in the fight, for nothing there is protected", function()
    local DUI, ns = load()
    local o = window(DUI)
    stub.combat = true
    o.fill(2)
    L.frame(5)
    L.section(ns, o.section, "the heading")
    L.picked(ns, o.lines[2], "the pick")
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    L.frame(5)
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("insides: the 14 windows, Daylight UI's settings, PenUltimate UI's own frames and the reputation banner are left out", function()
    local DUI, ns = load()
    local rows = {}
    for _, row in ipairs(ns.WindowInsides.LEFT_OUT) do
        rows[row.id] = row
        T.truthy(type(row.why) == "string" and #row.why > 10, row.id .. " says why")
    end
    for id, name in pairs({ window = "DaylightUIGuild", options = "DaylightUIOptions", own = "PenUltimateUISomething", banner = "DaylightUIRepBanner" }) do
        local f = _G[name] or CreateFrame("Frame", name, UIParent)
        f:SetSize(300, 200)
        local rule, bar = DUI.Win.Parts.Rule(f), DUI.Widgets.Bar(f)
        DUI.Widgets.BarAccent(bar)
        L.frame(3)
        T.eq(rule:IsShown(), true, name .. ": its line is its own")
        T.eq(bar.track:IsShown(), true, name .. ": its bar too")
        T.eq(ns.WindowInsides.Why(rule), rows[id], name .. ": the row that says so")
    end
    R.noErrors()
end)

T.test("insides: Daylight UI's builders changed or gone cost the insides alone", function()
    local _, ns = C.load(false, nil, function(DUI) DUI.Win.Parts.Light = nil end)
    R.set(ns, "enabled", true)
    T.falsy(ns.WindowInsides.On(), "not on")
    T.eq(ns.Windows.State(), "on", "the windows are")
    R.noErrors()
end)

T.test("insides: a bar in a color the client hides keeps its fill", function()
    local DUI, ns = load()
    local f = C.room(ns, "SecretRoom")
    local bar = DUI.Widgets.Bar(f)
    local real, writes = ns.Render.PaintPair, 0
    ns.Render.PaintPair = function(...) writes = writes + 1 return real(...) end
    local is = issecretvalue
    _G.issecretvalue = function(v) return v == 0.123 or (is ~= nil and is(v)) end
    DUI.Widgets.BarFrom(bar, 0.123, 0.2, 0.3)
    _G.issecretvalue = is
    ns.Render.PaintPair = real
    T.eq(writes, 0, "not painted by PenUltimate UI")
    T.eq(bar.track:IsShown(), false, "its track is the look's")
    R.noErrors()
end)

T.test("window insides: white text stays easy to read on a row picked and under the pointer, in every class's color", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local S = ns.Style
    local function light(c)
        local sum = 0
        for i, share in ipairs({ 0.2126, 0.7152, 0.0722 }) do
            local v = c[i]
            sum = sum + share * (v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4)
        end
        return sum
    end
    local function over(under, c, a)
        local out = {}
        for i = 1, 3 do out[i] = under[i] + (c[i] - under[i]) * a end
        return out
    end
    local layer = {}
    for _, l in ipairs(S.WINDOW.layers) do layer[l[1]] = l end
    for _, class in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        for _, c in ipairs(S.MaterialPair("class", class)) do
            local row = over(over(layer.body[7], c, layer.wash[3]), c, layer.hover[3])
            T.truthy(1.05 / (light(row) + 0.05) >= 4.5, class .. ": white on the row")    -- WCAG AA
        end
    end
end)
