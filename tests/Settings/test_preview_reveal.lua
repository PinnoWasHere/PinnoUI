local stub = require("stub")
local P = require("parity")
local U = require("unit_parity")
local GW = require("group_preview_world")
local S = require("settings_off")

-- Click to reveal (PenUltimateUI/Settings/WorkspaceReveal.lua; docs/tasks/preview-reveal.yaml): a part of a preview lights
-- under the pointer and a click on it opens the section that holds its settings. The fake game has no hit
-- test, so the pointer is put on a part's own place (solved from its anchors) and the client's OnEnter is
-- given by hand.

-- Runs fn with every region's edges where its anchors put them.
local function solved(fn)
    local Widget, keep, rect = stub.Widget, {}, P.Solver()
    for name, i in pairs({ GetLeft = 1, GetRight = 2, GetTop = 3, GetBottom = 4 }) do
        keep[name] = { rawget(Widget, name) }
        Widget[name] = function(self)
            local at = rect(self)
            return at and at[i] / self:GetEffectiveScale() or nil
        end
    end
    local ok, a, b, c = pcall(fn, rect)
    for name in pairs(keep) do Widget[name] = keep[name][1] end
    if not ok then error(a, 0) end
    return a, b, c
end

-- Puts the pointer at the share fx, fy of region (its middle unless given) and lets a frame pass. Gives the
-- place now under it.
local function point(ns, region, fx, fy)
    local L = ns.Workspace.Window().reveal
    return solved(function(rect)
        local at = rect(region)
        stub.cursorPos = { at[1] + (at[2] - at[1]) * (fx or 0.5), at[3] - (at[3] - at[4]) * (fy or 0.5) }
        L.places = nil
        local step = L.driver:GetScript("OnUpdate")
        if step then step(L.driver, 0.02) end
        return L.on
    end)
end

local function click(ns)
    local spot = ns.Workspace.Window().reveal.spot
    spot:GetScript("OnEnter")(spot)
    spot:GetScript("OnClick")(spot)
end

local function where(ns)
    local win = ns.Workspace.Window()
    return win.shown .. "/" .. win.pageTab.id
end

local cursors
local function hands()
    cursors = {}
    local set, reset = rawget(_G, "SetCursor"), rawget(_G, "ResetCursor")
    _G.SetCursor = function(c) cursors[#cursors + 1] = c end
    _G.ResetCursor = function() cursors[#cursors + 1] = "none" end
    stub.onReset = stub.onReset or {}
    table.insert(stub.onReset, function() _G.SetCursor, _G.ResetCursor = set, reset end)
end

-- What named finds: the card a control stands in, and its label.
local function cardOf(ns, page, c)
    local card
    for _, row in ipairs(page.rows) do
        if row.section then
            local title = row.section.o.title
            card = ns.Controls.SplitTitle(type(title) == "function" and title() or title or "")
        end
        for _, one in ipairs(row.controls or {}) do
            if one == c then return card end
        end
    end
end

-- Previews with no parts, and why.
local WITHOUT = {
    ["meters/details"] = "its tabs take clicks of their own", ["meters/more"] = "the main meter's look alone",
    ["profiles/profiles"] = "what a profile holds, in words", ["profiles/theirs"] = "what a profile holds, in words",
    ["combattext/damage"] = "the game's own numbers, and their settings are the page shown",
}

T.test("reveal: every part of every preview opens a place that exists", function()
    local ns = S.world(nil, true)
    hands()
    ns.Workspace.StepAhead = function() return false end
    DaylightUI:Set("general", "sct.kinds.other.stream", "hits")       -- a place no message comes at has no part and no card
    DaylightUI:Set("ActionBars", "look.back", true)     -- a bar panel, whose rows show while it does
    ns.Workspace.Open("general")
    local win, seen, pages = ns.Workspace.Window(), 0, {}
    local marked
    local mark = win.search.Mark

    -- A meter's page shows the rows of the header style picked, and the data bar's those of its look: a part of the other one is looked
    -- for under it.

    local function reveal(to)
        local looks = to.page == "meters" and { "totals", "readout" } or to.page == "databar" and { "leaning", "daylight" } or { "" }
        for i, look in ipairs(looks) do
            if to.page == "meters" then ns.Meter.Set("main", "headerStyle", look) end
            if to.page == "databar" then ns.Daylight.SetOwn("databar.look", look) end
            if look ~= "" then ns.Workspace.Refresh() end
            local ok = ns.Workspace.Reveal(to)
            if marked or not ok or i == #looks then return ok end
        end
    end
    function win.search:Mark(parent, x, y, ...)
        marked = { parent = parent, x = x, y = y }
        return mark(self, parent, x, y, ...)
    end
    for _, m in ipairs(win.search.o.modules()) do
        for _, tab in ipairs(m.tabs) do
            local pv = tab.preview or m.preview
            for _, part in ipairs(pv and pv.parts or {}) do
                local id, section, name = part.to.page, part.to.section, part.to.row
                local at = m.id .. "/" .. tab.id .. " to " .. id .. "/" .. section .. "/" .. (name or "")
                marked = nil
                T.truthy(reveal(part.to), at)
                T.eq(where(ns), id .. "/" .. section, at)

                -- The name inside the body makes way for the name rail, and its row with it: no press reaches it then.

                local away = name == "Show name" and not marked
                T.truthy(away or (marked ~= nil) == (name ~= nil), at .. ": marked")
                if marked then
                    local hit
                    for _, row in ipairs(win.page.rows) do
                        for _, c in ipairs(row.controls or {}) do
                            if c and c.shown and c.rowTop == marked.y and c.rowX == marked.x then hit = c end
                        end
                    end
                    local label = type(hit.o.label) == "function" and hit.o.label() or hit.o.label
                    T.truthy(cardOf(ns, win.page, hit) == name or ns.Controls.SplitUnit(label) == name, at .. ": landed on " .. label)
                end
                seen, pages[m.id] = seen + 1, true
            end
        end
    end
    T.truthy(seen > 200, seen .. " parts")
    local bare = {}
    for _, m in ipairs(win.search.o.modules()) do
        for _, tab in ipairs(m.tabs) do
            local pv = tab.preview or m.preview
            local at = m.id .. "/" .. tab.id
            if tab.specimen and not (pv and pv.parts and pv.parts[1]) and not WITHOUT[at] then bare[#bare + 1] = at end
        end
    end
    T.eq(table.concat(bare, " "), "", "previews with nothing to click")
end)

local function reveals(ns, page, list)
    for _, it in ipairs(list) do
        local region, to, back = it[1], it[2], it[3]
        T.truthy(region, to .. ": drawn")
        local on = point(ns, region, it.x, it.y)
        T.truthy(on, to .. ": a part under the pointer")
        T.eq(on.part.to.page .. "/" .. on.part.to.section, to)
        click(ns)
        T.eq(where(ns), to)
        ns.Workspace.Pick(page)
        ns.Workspace.SelectTab(back or 1)
        stub.RunTimers()
    end
end

T.test("reveal: a click on each part of the Player and the Target opens its section", function()
    local w = U.load({ class = "WARRIOR", combo = true })
    local ns = w.ns
    hands()
    for _, page in ipairs({ "player", "target" }) do
        local I = w:open(page)
        ns.Workspace.Window().world.ready = true
        local f, set = I.Frame(), I.AuraSet()
        local list = { { f.health, page .. "/appearance" }, { f.rail.frame, page .. "/appearance", y = 0.2 },
            { f.power, page .. "/appearance" }, { I.cast.bar.frame, page .. "/cast" },
            { set.buff.placed[1], page .. "/layout" }, { set.debuff.placed[1], page .. "/layout" } }
        for _, p in ipairs(I.Parts()) do
            if p.Box and p.Box():IsVisible() then list[#list + 1] = { p.Box(), "portraits/" .. page } end
        end
        if page == "player" then list[#list + 1] = { I.swing.lanes.main.b.frame, "player/swing" } end
        reveals(ns, page, list)
    end
end)

T.test("reveal: a click on each text and line of the damage meter opens its own row", function()
    local _, ns = stub.LoadPlugin({ module = true })
    hands()
    ns.Workspace.StepAhead = function() return false end
    ns.Workspace.Open("meters")
    ns.Workspace.Window().world.ready = true
    local function sample() return ns.WorkspaceMeter.Specimen() end
    local both = { { "title", "Title color" }, { "fight", "Current / Overall color" }, { "clock", "Fight clock color" },
        { "head", "Header line" } }
    local own = {
        readout = { { "caption", "Your total label color" }, { "amount", "Your total value color" },
            { "shareCaption", "Group share label color" }, { "share", "Group share value color" }, { "separator", "Line under the totals" } },
        totals = { { "label", "Totals label color" }, { "amount", "Totals value color" }, { "shareLabel", "Totals label color" },
            { "share", "Totals value color" }, { "rule", "Line over the totals" } },
    }
    for style, list in pairs(own) do
        ns.Meter.Set("main", "headerStyle", style)
        ns.Workspace.Refresh()
        stub.RunTimers()
        local p = sample()
        local parts = { title = p.title, fight = p.fightButton.text, clock = p.fightButton.clock, head = p.ruleView.jk.rule }
        for _, one in ipairs(both) do
            local on = point(ns, parts[one[1]])
            T.eq(on and on.part.to.row, one[2], style .. ": " .. one[1])
        end
        for _, one in ipairs(list) do
            local at = p[style]
            local on = point(ns, at[one[1]] or at.view.jk[one[1]])
            T.eq(on and on.part.to.section .. "/" .. on.part.to.row, "appearance/" .. one[2], style .. ": " .. one[1])
            click(ns)
            T.eq(where(ns), "meters/appearance")
            ns.Workspace.SelectTab(1)
        end
    end
end)

T.test("reveal: a click on a part of any party member opens its section", function()
    local _, ns = GW.load()
    hands()
    GW.open(ns, "party")
    ns.Workspace.Window().world.ready = true
    local g = GW.group(ns)
    for _, name in ipairs({ "Briscol", "Quickblade" }) do
        local f = GW.tileOf(g, name).Frame()
        reveals(ns, "party", { { f.health, "party/body", y = 0.9 }, { f.power, "party/power" }, { f.rail.frame, "party/rail", y = 0.1 } })
    end
end)

T.test("reveal: the part follows its size, goes with it when hidden, and the smaller one wins", function()
    local w = U.load({ class = "MAGE" })
    local ns, I = w.ns, w:open("player")
    hands()
    local win = ns.Workspace.Window()
    win.world.ready = true
    local f = I.Frame()
    local at = point(ns, f.power)
    T.eq(at.part.to.row, "Power fill", "the power bar lies in no other part's way")
    local h = at.h
    ns.Player.Set("powerHeight", 30)
    ns.Workspace.Refresh()
    T.truthy(point(ns, f.power).h > h, "taller with the bar")

    -- The button and the line stand where the part is drawn.

    solved(function(rect)
        local want, unit = rect(f.power), ns.Geometry.Px(win.worldFrame, 1) * win.worldFrame:GetEffectiveScale()
        local spot, ring = rect(win.reveal.spot), rect(win.reveal.ring)
        for i = 1, 4 do T.near(spot[i], want[i], unit, "edge " .. i) end
        T.truthy(ring[1] < spot[1] and ring[2] > spot[2] and ring[3] > spot[3] and ring[4] < spot[4], "the line is round it, not on it")
    end)

    f.power:Hide()
    local on = point(ns, f.power)
    T.truthy(not on or on.part.to.row ~= "Power strip", "hidden, it is no part")
    f.power:Show()

    local R = ns.WorkspaceReveal
    local big = { x = 0, y = 0, w = 100, h = 50, level = 9 }
    local small, over = { x = 10, y = 10, w = 20, h = 20, level = 1 }, { x = 10, y = 10, w = 20, h = 20, level = 2 }
    T.eq(R.Under({ big, small }, 15, 15), small, "the smaller, whatever is drawn over it")
    T.eq(R.Under({ over, small }, 15, 15), over, "as small: the one on top")
    T.eq(R.Under({ big, small }, 30, 15), big)
    T.eq(R.Under({ big, small }, 100, 15), nil)
end)

T.test("reveal: nothing lights at rest, off the parts, or while something is held", function()
    local w = U.load({ class = "MAGE" })
    local ns, I = w.ns, w:open("player")
    hands()
    local win = ns.Workspace.Window()
    win.world.ready = true
    local L, health = win.reveal, I.Frame().health
    local saved = ns.mod.db.player.enabled
    T.falsy(L.spot:IsShown())
    T.eq(L.ring:GetAlpha(), 0, "the preview is exact at rest")
    T.falsy(L.ring:IsMouseEnabled(), "the light takes no clicks")

    point(ns, health)
    T.truthy(L.spot:IsShown())
    T.eq(L.ring:GetAlpha(), 0, "no light until the pointer reaches the button")
    L.spot:GetScript("OnEnter")(L.spot)
    T.eq(L.lit, true)
    T.eq(#cursors, 0, "the pointer stays the game's own")
    T.eq(point(ns, win.worldFrame, 0.01, 0.01), nil, "the bare world is no part")
    T.falsy(L.spot:IsShown(), "and keeps its own mouse")
    L.spot:GetScript("OnHide")(L.spot)
    T.eq(L.lit, false)
    T.eq(#cursors, 0)

    local dragging = ns.Controls.Dragging
    ns.Controls.Dragging = function() return true end
    T.eq(point(ns, health), nil, "a slider is held")
    ns.Controls.Dragging = dragging
    win.sizing = true
    T.eq(point(ns, health), nil, "the window's grip is held")
    win.sizing = false
    T.truthy(point(ns, health))
    T.eq(ns.mod.db.player.enabled, saved)

    ns.Workspace.Pick("meters")
    for i, label in ipairs(ns.Workspace.TabLabels("meters")) do
        if label == "Details window" then ns.Workspace.SelectTab(i) end
    end
    T.eq(L.driver:GetScript("OnUpdate"), nil, "a page with no parts runs nothing")
    T.falsy(L.spot:IsShown())
    T.falsy(win.inputs.hint:IsShown())
end)

T.test("reveal: it works with the module off, in a fight, and saves only the page", function()
    local _, ns = GW.load()
    hands()
    GW.open(ns, "party")
    local win = ns.Workspace.Window()
    win.world.ready = true
    T.falsy(ns.Workspace.ModuleOn("party"))
    T.eq(win.inputs.hint:GetText(), "Click a part to open its settings.")
    T.truthy(win.inputs.hint:IsShown(), "beside the off note")
    local fight, set = InCombatLockdown, ns.Daylight.SetOwn
    local wrote = 0
    InCombatLockdown = function() return true end
    ns.Daylight.SetOwn = function(...) wrote = wrote + 1 return set(...) end
    T.truthy(point(ns, GW.tileOf(GW.group(ns), "Briscol").Frame().power))
    click(ns)
    InCombatLockdown, ns.Daylight.SetOwn = fight, set
    T.eq(where(ns), "party/power")
    T.eq(wrote, 0)
end)

T.test("reveal: a click on a part of the pages of one thing opens its own settings", function()
    local ns = S.world(nil, true)
    hands()
    ns.Workspace.StepAhead = function() return false end
    ns.Workspace.Open("general")
    local world = ns.Workspace.Window().world
    local function page(id, tab)
        ns.Workspace.Pick(id)
        ns.Workspace.SelectTab(tab or 1)
        stub.RunTimers()
        world.ready = true
    end
    page("buffs")
    local buff, debuff = ns.WorkspaceBuffsPreview.Views().buff.placed[1], ns.WorkspaceBuffsPreview.Views().debuff.placed[1]
    reveals(ns, "buffs", { { buff, "buffs/buffbar", y = 0.2 }, { debuff, "buffs/debuffbar", y = 0.2 }, { ns.Buffs.SamplePaper(buff).tag, "buffs/general", x = 0.03 } })
    page("xp")
    reveals(ns, "xp", { { ns.WorkspaceXP.InFront().frame, "xp/appearance", x = 0.2 }, { ns.WorkspaceXP.InFront().center, "xp/content" } })
    page("tooltips")
    reveals(ns, "tooltips", { { ns.WorkspaceTooltipPreview.Last().frame, "tooltips/style", x = 0.99, y = 0.01 } })
    page("questtracker")
    local at = ns.WindowPreview.Sample("tracker").at
    reveals(ns, "questtracker", { { at.rows[1].title.fs, "windows/tracker" }, { at.zoneWord.fs, "windows/tracker" } })
    page("windows")
    reveals(ns, "windows", { { ns.WindowPreview.Sample("window").parts[1].frame, "windows/general", x = 0.99, y = 0.99 } })
end)
