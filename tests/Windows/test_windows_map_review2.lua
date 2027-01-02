local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local QW = require("questworld")
local M = require("map_world")
require("former_look").Use()

-- The world map's fixes after Codex review 2 (docs/tasks/p3-gamewindow-review2.md): every opening
-- waits for the next frame; the journal follows Skins; a minimize after a footer timer, a scale
-- reset and late claims each end in the right look; the footer drains once a frame; a refused
-- listener is made again; and the journal's holder scale holds in either order.

local load, open, shellOf, topLine = M.load, M.open, M.shellOf, M.topLine
local dressedAs, fits, countPaints = M.dressedAs, M.fits, M.countPaints

-- == 1. Every opening paints on the next frame ==

T.test("map review2 1: no opening paints the map inside the game's Show, first, after a closed change or the switch back on", function()
    local DUI, ns, qns = load()
    local f = WorldMapFrame
    local paints = countPaints(ns)

    -- Each case ends closed; opened, nothing is painted before the timers run.
    local function opens(what)
        T.eq(f:IsShown(), false, what .. ": fixture: closed")
        for _, fight in ipairs({ false, true }) do
            stub.combat = fight
            paints.n = 0
            QW.ShowLog(true)
            T.eq(paints.n, 0, what .. (fight and ", in a fight" or "") .. ": nothing painted inside Show")
            stub.RunTimersOnce()
            T.truthy(paints.n >= 1, what .. ": painted on the next frame")
            stub.combat = false
            Q.settle()
            dressedAs(DUI, ns, what, true)
            fits(ns, what)
            QW.ShowLog(false)
            Q.settle()
        end
    end

    -- First opening: the windows turned on while the map is closed.
    R.set(ns, "enabled", true)
    Q.settle()
    opens("first opening")

    -- A body setting changed while closed.
    R.set(ns, "borderSize", 3)
    Q.settle()
    opens("border changed while closed")

    -- The map's switch off and on again while closed.
    R.set(ns, "mapOn", false)
    Q.settle()
    R.set(ns, "mapOn", true)
    Q.settle()
    opens("switch back on")

    -- Daylight UI's paint run inside the opening, as Kit.Window's OnShow runs it when it finds the
    -- window's title (Kit.lua 749-753).
    f:HookScript("OnShow", function(self) DUI.APIReport.PaintedFrame(self) end)
    opens("Daylight UI's paint inside the opening")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- The journal's body housing painted at the journal's size and scale now.
local function journalFits(ns, j, what)
    local b = ns.Windows.Body(j)
    local w, h = ns.Geometry.SizePx(j)
    T.truthy(b and b:IsShown(), what .. ": the journal's body")
    T.near(b.housing.lastW, w, 1e-6, what .. ": the journal body's width")
    T.near(b.housing.lastH, h, 1e-6, what .. ": the journal body's height")
end

-- PenUltimate UI's housing on a footer button.
local function housing(b)
    for _, c in ipairs({ b:GetChildren() }) do
        if rawget(c, "tint") then return c end
    end
end

-- Each shown footer button's edge at 1 px at its scale now.
local function footerFits(ns, j, what)
    local n = 0
    for _, b in ipairs(j.quest.footer.buttons) do
        local o = housing(b)
        if b:IsShown() and o then
            n = n + 1
            T.near(o.edges.at, ns.Geometry.Px(o, 1), 1e-6, what .. ": a footer edge at 1 px")
        end
    end
    T.truthy(n > 0, what .. ": fixture: footer buttons shown")
end

-- The journal's height inherited from the map through its anchors, with no setter of its own (the
-- fake game lays nothing out; in game Journal.lua 1600 anchors it on the quest panel, which the
-- map's height carries).
local function inherits(j)
    local dh = WorldMapFrame:GetHeight() - j:GetHeight()
    j.GetHeight = function() return WorldMapFrame:GetHeight() - dh end
end

-- == 2. Skins' layout reaches the journal ==

T.test("map review2 2: Skins' Quest list beside the map resizes the journal on a maximized map, either input mode", function()
    for _, padOn in ipairs({ false, true }) do
        do
            local what = padOn and "controller" or "mouse"
            local DUI, ns, qns = load()
            M.pad(padOn)
            R.set(ns, "enabled", true)
            local j = open(qns)
            inherits(j)
            local f = WorldMapFrame
            f.isMaximized = true
            EventRegistry:TriggerEvent("WorldMapMaximized")
            Q.settle()
            journalFits(ns, j, what .. ": maximized")
            local h0 = j:GetHeight()
            DUI:Set("Skins", "mapLogBeside", false)
            T.truthy(math.abs(j:GetHeight() - h0) > 1, what .. ": fixture: the journal's height moved with the map")
            Q.settle()
            journalFits(ns, j, what .. ": Quest list beside the map off")
            fits(ns, what .. ": the map")
            T.eq(ns.Windows.Pending(), 0, what .. ": nothing owed")
            M.pad(false)
            R.noErrors()
        end
    end
end)

-- == 3. Minimize with a footer job already waiting ==

-- The minimize as the game runs it (Blizzard_WorldMap, MapMove.lua 338-343): the event first,
-- then the game's own size; Daylight UI's MapMove places the map again on the next frame.
local function minimize(f)
    f.isMaximized = false
    EventRegistry:TriggerEvent("WorldMapMinimized")
    f:SetSize(702 + 333, 534)
end

T.test("map review2 3: a minimize while a footer job holds the next frame ends with the map's body at the map's last size", function()
    for _, padOn in ipairs({ false, true }) do
        local what = padOn and "controller" or "mouse"
        local DUI, ns, qns = load()
        M.pad(padOn)
        R.set(ns, "enabled", true)
        local j = open(qns)
        qns.Journal.ShowQuest(3)
        Q.settle()
        local f = WorldMapFrame
        f.isMaximized = true
        EventRegistry:TriggerEvent("WorldMapMaximized")
        Q.settle()
        fits(ns, what .. ": maximized")

        -- A footer button laid out (a group change, a fight's start) asks for the footer's job first.
        local timers = M.countTimers()
        j.quest.footer.buttons[1]:Show()
        timers.stop()
        T.eq(timers.n, 1, what .. ": fixture: the footer's job holds the next frame")
        minimize(f)
        stub.RunTimersOnce()
        stub.RunTimersOnce()
        T.truthy(math.abs(f:GetHeight() - 534) > 1, what .. ": fixture: MapMove placed the map after the game's size")
        Q.settle()
        fits(ns, what .. ": minimized")
        dressedAs(DUI, ns, what .. ": minimized", true)
        T.eq(ns.Windows.Pending(), 0, what .. ": nothing owed")
        M.pad(false)
        R.noErrors()
    end
end)

-- == 4. Late claims keep the painters' order ==

T.test("map review2 4: a late claim repaints in the painters' order, so a later painter's color on the top line stays", function()
    local DUI, ns, qns = load()
    open(qns)
    R.set(ns, "topLineSize", 4)
    R.set(ns, "topLineAlpha", 1)
    R.set(ns, "enabled", true)
    Q.settle()
    local line = topLine()
    local v = Q.values(ns, nil)
    T.near(v.topLine.alpha, 1, 1e-6, "fixture: PenUltimate UI's opacity apart from Daylight UI's 0.7")
    dressedAs(DUI, ns, "fixture", true)
    local peer = DUI.API.For("Peer")

    -- One painter claims the title and colors the unclaimed top line.
    local h = peer.Paint("gamewindow", function(_, parts)
        if parts.topLine then parts.topLine:SetVertexColor(0, 1, 0, 0.69) end
    end, { owns = { "title" } })
    T.near(R.vc(line)[4], 0.69, 1e-6, "fixture: the peer's color at once")
    Q.settle()
    T.near(R.vc(line)[4], 0.69, 1e-6, "title claim and color: the peer's color stays")
    T.near(line:GetHeight(), ns.Geometry.Px(WorldMapFrame, 4), 1e-6, "title claim and color: PenUltimate UI's size")
    DUI.API.Off(h)
    Q.settle()
    T.near(R.vc(line)[4], v.topLine.alpha, 1e-6, "given up: PenUltimate UI's opacity")

    -- A title claimant and a separate color painter in the same frame.
    local other = DUI.API.For("Other")
    local h1 = peer.Paint("gamewindow", function() end, { owns = { "title" } })
    local h2 = other.Paint("gamewindow", function(_, parts)
        if parts.topLine then parts.topLine:SetVertexColor(0, 1, 0, 0.81) end
    end, { owns = {} })
    Q.settle()
    T.near(R.vc(line)[4], 0.81, 1e-6, "two painters: the later painter's color stays")
    DUI.API.Off(h2)
    DUI.API.Off(h1)
    Q.settle()
    T.near(R.vc(line)[4], v.topLine.alpha, 1e-6, "both given up: PenUltimate UI's opacity")

    -- The repaint is bounded: one claim change asks one repaint.
    local asks = 0
    local paint0 = ns.me.Paint
    ns.me.Paint = function(kind, ...)
        if kind == "gamewindow" then asks = asks + 1 end
        return paint0(kind, ...)
    end
    h = peer.Paint("gamewindow", function() end, { owns = { "title" } })
    Q.settle()
    ns.me.Paint = paint0
    T.eq(asks, 1, "one repaint asked for one claim change")
    T.near(R.vc(line)[4], v.topLine.alpha, 1e-6, "title claimed alone: PenUltimate UI's opacity")
    DUI.API.Off(h)
    Q.settle()
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 5. A right-click reset of the map's place and scale ==

T.test("map review2 5: MapMove's right-click reset brings the map, journal and footer to the new scale; a grip step asks nothing", function()
    for _, padOn in ipairs({ false, true }) do
        local what = padOn and "controller" or "mouse"
        local DUI, ns, qns = load()
        M.pad(padOn)
        R.set(ns, "topLineSize", 4)
        R.set(ns, "topLineAlpha", 1)
        R.set(ns, "enabled", true)
        local MM = stub.skins.MapMove
        DaylightUI:GetModule("Skins").db.mapScale = 0.6
        DaylightUI:GetModule("Skins").db.mapSpot = { 100, 700 }
        local j = open(qns)
        qns.Journal.ShowQuest(3)
        Q.settle()
        local f = WorldMapFrame
        T.near(f:GetScale(), 0.6, 1e-6, what .. ": fixture: opened at the saved 60%")
        local line = topLine()
        T.near(line:GetHeight(), ns.Geometry.Px(f, 4), 1e-6, what .. ": 4 px at 60%")

        -- A grip step asks for no work of PenUltimate UI's.
        local grip = MM.grip
        stub.cursorPos = { 1100, 250 }
        grip:GetScript("OnMouseDown")(grip, "LeftButton")
        local timers = M.countTimers()
        for i = 1, 5 do
            stub.cursorPos = { 1100 - 10 * i, 250 }
            MM.SizeStep()
        end
        timers.stop()
        T.eq(timers.n, 0, what .. ": no timer asked by a grip step")
        stub.FireEvent("GLOBAL_MOUSE_UP", "LeftButton")
        grip:GetScript("OnMouseUp")(grip, "LeftButton")
        Q.settle()
        T.near(line:GetHeight(), ns.Geometry.Px(f, 4), 1e-6, what .. ": 4 px after the grip's release")
        fits(ns, what .. ": the grip released")

        -- The right-click on the title bar: the game's mouse-up event, then MapMove's script.
        local s0 = f:GetScale()
        stub.FireEvent("GLOBAL_MOUSE_UP", "RightButton")
        MM.bar:GetScript("OnMouseUp")(MM.bar, "RightButton")
        T.truthy(math.abs(f:GetScale() - s0) > 0.01, what .. ": fixture: the reset scaled the map")
        Q.settle()
        T.near(line:GetHeight(), ns.Geometry.Px(f, 4), 1e-6, what .. ": 4 px after the reset")
        fits(ns, what .. ": the map's body after the reset")
        journalFits(ns, j, what .. ": after the reset")
        footerFits(ns, j, what .. ": after the reset")
        T.eq(ns.Windows.Pending(), 0, what .. ": nothing owed")
        M.pad(false)
        R.noErrors()
    end
end)

-- == 6. The footer drains once a frame ==

-- Counts the paints of the footer buttons' wells.
local function countWells(ns, j)
    local wells = {}
    for _, b in ipairs(j.quest.footer.buttons) do
        local o = housing(b)
        if o then wells[o.well] = true end
    end
    local c = { n = 0 }
    local orig = ns.Render.Paint
    ns.Render.Paint = function(t, ...)
        if wells[t] then c.n = c.n + 1 end
        return orig(t, ...)
    end
    c.stop = function() ns.Render.Paint = orig end
    return c
end

T.test("map review2 6: a Track click and a panel layout in one frame paint each footer button once, whichever job was asked first", function()
    for _, first in ipairs({ "footer", "follow" }) do
        local _, ns, qns = load()
        R.set(ns, "enabled", true)
        local j = qns.Journal.frame
        local shown = {}
        local function footer()
            qns.Journal.ShowQuest(3)
            Q.settle()
            for _, b in ipairs(j.quest.footer.buttons) do
                if b:IsShown() and housing(b) then shown[#shown + 1] = b end
            end
            shown[1]:Show()
            Q.settle()
        end

        -- The quest page visited before the first panel layout asks for the footer's job first;
        -- otherwise the journal's follow is asked first.
        QW.ShowLog(true)
        Q.settle()
        if first == "footer" then footer() end
        j:SetSize(QuestMapFrame:GetWidth(), QuestMapFrame:GetHeight())
        UpdateUIPanelPositions(WorldMapFrame)
        Q.settle()
        if first == "follow" then footer() end
        T.truthy(#shown >= 2, first .. ": fixture: footer buttons")

        -- Track clicked: the footer sets each button; the game lays its panels out; the journal grew.
        local wells = countWells(ns, j)
        for _, b in ipairs(shown) do b:SetEnabled(b:IsEnabled()) end
        UpdateUIPanelPositions(WorldMapFrame)
        j:SetSize(j:GetWidth() + 1, j:GetHeight())
        stub.RunTimersOnce()
        T.eq(wells.n, #shown, first .. ": each button painted once on the frame")
        Q.settle()
        wells.stop()
        footerFits(ns, j, first)
        R.noErrors()
    end
end)

-- == 7. A refused listener is made again, never twice ==

T.test("map review2 7: a refused journal, footer, SettingChanged or PluginsChanged listener is made again at the next Apply, once", function()
    local DUI, ns, qns = load()
    local made, refuse = {}, {}
    local hsf = _G.hooksecurefunc
    _G.hooksecurefunc = function(t, name, fn)
        if type(t) == "table" and refuse[name] and refuse[name](t) then
            refuse[name] = nil
            error(ns.Daylight.Windows.SILENT, 0)
        end
        if type(t) == "table" then made[tostring(t) .. name] = (made[tostring(t) .. name] or 0) + 1 end
        return hsf(t, name, fn)
    end
    local function isJournal(t) return t == qns.Journal.frame end
    local function isButton(t) return rawget(t, "SetOff") ~= nil end
    refuse.SetSize = isJournal
    refuse.Hover = isButton
    local on0, don0 = ns.me.On, DUI.On
    local refusedSetting, refusedPlugins = false, false
    ns.me.On = function(event, ...)
        if event == "SettingChanged" and not refusedSetting then
            refusedSetting = true
            return nil
        end
        return on0(event, ...)
    end
    DUI.On = function(event, ...)
        if event == "PluginsChanged" and not refusedPlugins then
            refusedPlugins = true
            error(ns.Daylight.Windows.SILENT, 0)
        end
        return don0(event, ...)
    end

    -- WindowButtons.lua follows a button it draws before a footer takes it, so it stays out.

    local left = ns.WindowButtons.LEFT_OUT
    left[#left + 1] = { id = "test", test = function() return true end }
    R.set(ns, "enabled", true)
    local j = open(qns)
    qns.Journal.ShowQuest(3)
    Q.settle()
    T.truthy(refusedSetting and refusedPlugins, "fixture: SettingChanged and PluginsChanged refused")
    T.truthy(refuse.SetSize == nil and refuse.Hover == nil, "fixture: the journal's SetSize and a Hover refused")
    ns.Windows.Apply()
    Q.settle()

    -- Each listener made once, none twice.
    -- WindowButtons.lua follows every button's SetEnabled for itself.

    for k, n in pairs(made) do T.eq(n, k:find("SetEnabled$") and math.min(n, 2) or 1, "made once: " .. k) end

    -- The journal follows a SetSize.
    j:SetSize(j:GetWidth() + 7, j:GetHeight())
    stub.RunTimers()
    journalFits(ns, j, "the journal's SetSize heard")

    -- The refused Hover: the tint shows.
    local hovered
    for _, b in ipairs(j.quest.footer.buttons) do
        if b:IsShown() and b:IsEnabled() and housing(b) then hovered = b end
    end
    hovered:GetScript("OnEnter")(hovered)
    T.truthy(housing(hovered).tint:IsShown(), "the hover tint")
    hovered:GetScript("OnLeave")(hovered)

    -- SettingChanged: Skins' layout reaches the map and the journal.
    inherits(j)
    local f = WorldMapFrame
    f.isMaximized = true
    EventRegistry:TriggerEvent("WorldMapMaximized")
    Q.settle()
    DUI:Set("Skins", "mapLogBeside", false)
    Q.settle()
    fits(ns, "SettingChanged heard")
    journalFits(ns, j, "SettingChanged heard")

    -- PluginsChanged: a late title claim gets PenUltimate UI's top line back.
    local h = DUI.API.For("Peer").Paint("gamewindow", function() end, { owns = { "title" } })
    stub.RunTimers()
    T.near(R.vc(topLine())[4], Q.values(ns, nil).topLine.alpha, 1e-6, "PluginsChanged heard")
    DUI.API.Off(h)
    Q.settle()
    _G.hooksecurefunc, ns.me.On, DUI.On = hsf, on0, don0
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 8. The journal's holder scale, in either order ==

T.test("map review2 8: with the mouse, maximize and minimize fit the journal and footer whether the timers or the holder's follow run first", function()
    for _, order in ipairs({ "timers first", "holder first" }) do
        local DUI, ns, qns = load()
        R.set(ns, "enabled", true)
        DaylightUI:GetModule("Skins").db.mapScale = 0.6
        local j = open(qns)
        qns.Journal.ShowQuest(3)
        Q.settle()
        local f = WorldMapFrame
        local holder = qns.Journal.holder
        T.eq(j:GetParent(), holder, order .. ": fixture: the journal in its holder")
        local function frames()
            for _ = 1, 4 do
                if order == "timers first" then
                    stub.RunTimersOnce()
                    stub.RunOnUpdate(holder, 1 / 30)
                else
                    stub.RunOnUpdate(holder, 1 / 30)
                    stub.RunTimersOnce()
                end
            end
        end
        f.isMaximized = true
        EventRegistry:TriggerEvent("WorldMapMaximized")
        frames()
        T.near(f:GetScale(), 1, 1e-6, order .. ": fixture: maximized at scale 1")
        journalFits(ns, j, order .. ": maximized")
        footerFits(ns, j, order .. ": maximized")
        minimize(f)
        frames()
        T.near(f:GetScale(), 0.6, 1e-6, order .. ": fixture: minimized at 60%")
        journalFits(ns, j, order .. ": minimized")
        footerFits(ns, j, order .. ": minimized")
        Q.settle()
        dressedAs(DUI, ns, order, true)
        T.eq(ns.Windows.Pending(), 0, order .. ": nothing owed")
        R.noErrors()
    end
end)
