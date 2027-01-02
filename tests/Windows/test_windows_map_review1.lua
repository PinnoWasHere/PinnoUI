local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local QW = require("questworld")

-- The world map's fixes after Codex review 1 (docs/tasks/p3-gamewindow-review1.md): every signal
-- heard inside the game's or Daylight UI's code only asks for work on the next frame; the map
-- follows Skins' layout, its scale, late claims and a lost paint or hook; and nothing of
-- PenUltimate UI's runs inside the map, the quest journal in controller mode included.

local M = require("map_world")

local load, open, shellOf, topLine, skins = M.load, M.open, M.shellOf, M.topLine, M.skins
local dressedAs, native, fits, countPaints = M.dressedAs, M.native, M.fits, M.countPaints
local countTimers, oursInside, pad = M.countTimers, M.oursInside, M.pad

-- == 1. Hole changes wait for the next frame ==

T.test("map review1 1: a hole change paints nothing inside UpdateUIPanelPositions, Journal.Follow or Style.BackHole", function()
    local DUI, ns, qns = load()
    open(qns)
    R.set(ns, "enabled", true)
    Q.settle()
    dressedAs(DUI, ns, "fixture", true)
    local s = shellOf(DUI)
    local paints = countPaints(ns)
    for _, fight in ipairs({ false, true }) do
        local what = fight and "in a fight" or "out of a fight"
        stub.combat = fight
        paints.n = 0
        QuestMapFrame:Hide()
        UpdateUIPanelPositions(WorldMapFrame)
        T.isnil(s.hole, what .. ": fixture: Daylight UI's hole closed inside the game's call")
        T.eq(paints.n, 0, what .. ": nothing painted inside UpdateUIPanelPositions")
        stub.RunTimers()
        T.truthy(paints.n >= 1, what .. ": painted on the next frame")
        dressedAs(DUI, ns, what .. ": the log folded")

        paints.n = 0
        QuestMapFrame:Show()
        qns.Journal.Follow()
        T.truthy(s.hole, what .. ": fixture: the hole open again inside Journal.Follow")
        T.eq(paints.n, 0, what .. ": nothing painted inside Journal.Follow")
        DUI.Style.BackHole(s, s.hole and { region = s.hole.region, top = s.hole.top, right = s.hole.right,
            bottom = s.hole.bottom + 1 })
        T.eq(paints.n, 0, what .. ": nothing painted inside Style.BackHole")
        stub.RunTimers()
        T.truthy(paints.n >= 1, what .. ": painted on the next frame")
        dressedAs(DUI, ns, what .. ": the log back", true)
    end
    stub.combat = false
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 2. Skins' layout and every opening ==

T.test("map review1 2: the body follows Skins' Quest list beside the map, and each opening after Daylight UI places the map", function()
    local DUI, ns, qns = load()
    open(qns)
    R.set(ns, "enabled", true)
    Q.settle()
    local f = WorldMapFrame
    f.isMaximized = true
    EventRegistry:TriggerEvent("WorldMapMaximized")
    Q.settle()
    local w0, h0 = f:GetWidth(), f:GetHeight()
    fits(ns, "maximized beside the log")

    DUI:Set("Skins", "mapLogBeside", false)
    T.truthy(math.abs(f:GetWidth() - w0) > 1 or math.abs(f:GetHeight() - h0) > 1, "fixture: MapMove.Slim sized the map")
    Q.settle()
    fits(ns, "Quest list beside the map off")
    dressedAs(DUI, ns, "Quest list beside the map off", true)

    -- Changed while closed: Daylight UI sizes the map as it opens, and the body follows.
    QW.ShowLog(false)
    Q.settle()
    DUI:Set("Skins", "mapLogBeside", true)
    Q.settle()
    local closedW = f:GetWidth()
    open(qns)
    T.truthy(math.abs(f:GetWidth() - closedW) > 1, "fixture: the map sized as it opened")
    fits(ns, "reopened")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 3. The top line's thickness follows the map's scale ==

T.test("map review1 3: a 4 px top line stays 4 px at a saved 60% scale, opened, maximized and minimized", function()
    local DUI, ns, qns = load()
    R.set(ns, "topLineSize", 4)
    R.set(ns, "topLineAlpha", 1)
    R.set(ns, "enabled", true)
    local line = topLine()
    local f = WorldMapFrame
    T.eq(f:IsShown(), false, "fixture: dressed while closed")
    skins().mapScale = 0.6
    open(qns)
    T.near(f:GetScale(), 0.6, 1e-6, "fixture: opened at the saved 60%")
    T.near(line:GetHeight(), ns.Geometry.Px(f, 4), 1e-6, "opened at 60%: 4 px")

    -- A peer's later paint of the line's color, claiming nothing, stays as it painted it.
    local peer = DUI.API.For("Peer")
    local h = peer.Paint("gamewindow", function(_, parts)
        if parts.topLine then parts.topLine:SetVertexColor(0, 1, 0, 0.66) end
    end, { owns = {} })
    stub.RunTimers()

    f.isMaximized = true
    EventRegistry:TriggerEvent("WorldMapMaximized")
    Q.settle()
    T.near(f:GetScale(), 1, 1e-6, "fixture: maximized at scale 1")
    T.near(line:GetHeight(), ns.Geometry.Px(f, 4), 1e-6, "maximized: 4 px")
    T.near(R.vc(line)[2], 1, 1e-6, "the peer's color kept")
    T.near(R.vc(line)[4], 0.66, 1e-6, "the peer's opacity kept")

    -- The game's order (MapMove.lua 338-343): the event, then the game's own size.
    f.isMaximized = false
    EventRegistry:TriggerEvent("WorldMapMinimized")
    f:SetSize(702 + 333, 534)
    Q.settle()
    T.near(f:GetScale(), 0.6, 1e-6, "fixture: back at 60%")
    T.near(line:GetHeight(), ns.Geometry.Px(f, 4), 1e-6, "minimized: 4 px")
    DUI.API.Off(h)
    Q.settle()
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 4. A late claim, with no setting written after it ==

T.test("map review1 4: a peer's late claim on the title or the top line leaves the header as it should, with no setting after", function()
    local DUI, ns, qns = load()
    open(qns)
    R.set(ns, "topLineSize", 4)
    R.set(ns, "topLineAlpha", 1)
    R.set(ns, "enabled", true)
    Q.settle()
    local line = topLine()
    local v = Q.values(ns, nil)
    dressedAs(DUI, ns, "fixture", true)

    -- The title claimed: Daylight UI repaints the kind and the top line is PenUltimate UI's again.
    local peer = DUI.API.For("Peer")
    local h = peer.Paint("gamewindow", function() end, { owns = { "title" } })
    stub.RunTimers()
    T.near(R.vc(line)[4], v.topLine.alpha, 1e-6, "title claimed: the top line at PenUltimate UI's opacity")
    T.near(line:GetHeight(), ns.Geometry.Px(WorldMapFrame, 4), 1e-6, "title claimed: PenUltimate UI's size")
    DUI.API.Off(h)
    stub.RunTimers()

    -- The top line claimed: the peer's color, Daylight UI's own height.
    local native = DUI.Win and DUI.Win.LINE or 2
    h = peer.Paint("gamewindow", function(_, parts)
        if parts.topLine then parts.topLine:SetVertexColor(0, 1, 0, 0.71) end
    end, { owns = { "topLine" } })
    stub.RunTimers()
    T.near(R.vc(line)[4], 0.71, 1e-6, "top line claimed: the peer's look")
    T.near(line:GetHeight(), native, 1e-6, "top line claimed: Daylight UI's height again")

    -- Closed while claimed, the claim given up: PenUltimate UI's line again as it opens.
    QW.ShowLog(false)
    DUI.API.Off(h)
    stub.RunTimers()
    open(qns)
    T.near(R.vc(line)[4], v.topLine.alpha, 1e-6, "claim given up: PenUltimate UI's opacity")
    T.near(line:GetHeight(), ns.Geometry.Px(WorldMapFrame, 4), 1e-6, "claim given up: PenUltimate UI's size")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == 5. A closed map, or one whose switch is off ==

T.test("map review1 5: a closed map, its switch on or off, asks for nothing on the game's panel updates", function()
    local DUI, ns, qns = load()
    open(qns)
    R.set(ns, "enabled", true)
    Q.settle()
    QW.ShowLog(false)
    Q.settle()
    local paints = countPaints(ns)
    for _, mapOn in ipairs({ true, false }) do
        R.set(ns, "mapOn", mapOn)
        Q.settle()
        paints.n = 0
        local timers = countTimers()
        for _ = 1, 10 do UpdateUIPanelPositions(UIParent) end
        timers.stop()
        stub.RunTimers()
        T.eq(timers.n, 0, "switch " .. tostring(mapOn) .. ": no timer asked")
        T.eq(paints.n, 0, "switch " .. tostring(mapOn) .. ": nothing painted")
    end

    -- Open with its switch off: still nothing of the map's.
    open(qns)
    Q.set(ns, "mapOn", false)
    Q.set(ns, "otherOn", false)
    paints.n = 0
    local timers = countTimers()
    for _ = 1, 10 do UpdateUIPanelPositions(UIParent) end
    timers.stop()
    stub.RunTimers()
    T.eq(timers.n, 0, "open, switch off: no timer asked")
    T.eq(paints.n, 0, "open, switch off: nothing painted")
    native(DUI, ns, "switch off")
    R.noErrors()
end)

-- == 6. Nothing of PenUltimate UI's inside the map, in controller mode too ==

T.test("map review1 6: in controller mode no PenUltimate UI script sits inside the world map, the journal dressed as before", function()
    local DUI, ns, qns = load()
    R.set(ns, "enabled", true)
    local f = open(qns)
    for _, page in ipairs({ 3, 1, "list" }) do
        if page == "list" then qns.Journal.ShowList() else qns.Journal.ShowQuest(page) end
        Q.settle()
        T.eq(#oursInside(), 0, "mouse mode, page " .. page .. ": " .. table.concat(oursInside(), ", "))
    end

    -- Controller mode, where Daylight UI 3.4 puts the journal inside the quest panel, inside the map.
    pad(true)
    QW.ShowLog(false)
    open(qns)
    qns.Journal.ShowQuest(3)
    Q.settle()
    M.padSpot(qns, f)
    T.truthy(f.quest:IsVisible(), "fixture: the quest page open")
    local inside = oursInside()
    T.eq(#inside, 0, "PenUltimate UI code inside the world map: " .. table.concat(inside, ", "))
    Q.bodyAs(ns, f, Q.values(ns, "details"), "controller: the quest page dressed")
    dressedAs(DUI, ns, "controller: the map dressed", true)

    -- The footer's buttons keep their states: a hover, a disabled one.
    local buttons = f.quest.footer.buttons
    local track = buttons[2]
    local function housing(b)
        for _, c in ipairs({ b:GetChildren() }) do
            if rawget(c, "tint") then return c end
        end
    end
    track:GetScript("OnEnter")(track)
    T.truthy(housing(track).tint:IsShown(), "controller: the hover tint")
    track:GetScript("OnLeave")(track)
    T.falsy(housing(track).tint:IsShown(), "controller: the hover gone")
    local off
    for _, b in ipairs(buttons) do if b:IsShown() and b.off then off = b end end
    T.truthy(off, "fixture: a disabled button")
    local whole = Q.values(ns, "details").button.alpha
    T.near(({ housing(off).well:GetVertexColor() })[4] / whole, 0.42, 1e-6, "controller: the disabled housing at 42%")
    off.SetOff(false)
    T.near(({ housing(off).well:GetVertexColor() })[4] / whole, 0.42, 1e-6, "turned on: nothing inside Daylight UI's call")
    stub.RunTimers()
    T.near(({ housing(off).well:GetVertexColor() })[4] / whole, 1, 1e-6, "turned on: the housing whole on the next frame")
    off.SetOff(true)
    stub.RunTimers()
    T.near(({ housing(off).well:GetVertexColor() })[4] / whole, 0.42, 1e-6, "off again")

    -- The journal's body follows the panel's size on the next frame, with no script on it.
    local b = ns.Windows.Body(f)
    T.isnil(b:GetScript("OnSizeChanged"), "the journal's body is quiet")
    QuestMapFrame:SetSize(360, 560)
    f:SetSize(360, 560)
    EventRegistry:TriggerEvent("WorldMapMaximized")
    stub.RunTimers()
    T.near(b.housing.lastW, (ns.Geometry.SizePx(f)), 1e-6, "the journal's body at the new size")

    -- Opened again in a fight, on each page.
    stub.combat = true
    for _, page in ipairs({ 1, "list" }) do
        QW.ShowLog(false)
        open(qns)
        if page == "list" then qns.Journal.ShowList() else qns.Journal.ShowQuest(page) end
        Q.settle()
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
        inside = oursInside()
        T.eq(#inside, 0, "in a fight, page " .. page .. ": " .. table.concat(inside, ", "))
    end
    stub.combat = false
    pad(false)
    QW.ShowLog(false)
    open(qns)
    T.eq(f:GetParent(), qns.Journal.holder, "mouse again: the journal in its holder")
    T.eq(#oursInside(), 0)
    R.noErrors()
end)

-- == 7. Injected faults ==

T.test("map review1 7: a detached or ended hole hook is found on the next size signal and made again, never left dressing", function()
    for _, how in ipairs({ "detached", "ended" }) do
        local DUI, ns, qns = load()
        local orig = DUI.Style.BackHole
        open(qns)
        R.set(ns, "enabled", true)
        Q.settle()
        dressedAs(DUI, ns, how .. ": fixture", true)
        local h = ns.Windows.MapHook()
        if how == "detached" then DUI.Style.BackHole = orig else ns.me.Unhook(h) end
        DUI:Set("Quests", "journal", false)
        stub.RunTimers()
        WorldMapFrame.isMaximized = true
        EventRegistry:TriggerEvent("WorldMapMaximized")
        stub.RunTimers()
        T.truthy(ns.Windows.MapHook() and ns.Windows.MapHook() ~= h, how .. ": made again")
        DUI:Set("Quests", "journal", true)
        Q.settle()
        T.truthy(shellOf(DUI).hole, how .. ": fixture: Daylight UI's hole")
        dressedAs(DUI, ns, how .. ": the journal back", true)
        T.eq(ns.Windows.Pending(), 0, how .. ": nothing owed")
        R.noErrors()
    end
end)

T.test("map review1 7: a gamewindow paint refused keeps the map Daylight UI's; a stopped one is made again", function()
    local DUI, ns, qns = load()
    open(qns)
    R.set(ns, "enabled", true)
    Q.settle()
    dressedAs(DUI, ns, "fixture", true)

    -- Refused after the switch went off and on: nothing of the cached parts is dressed.
    R.set(ns, "mapOn", false)
    local paint0 = ns.me.Paint
    ns.me.Paint = function(kind, ...)
        if kind == "gamewindow" then return nil end
        return paint0(kind, ...)
    end
    R.set(ns, "mapOn", true)
    Q.settle()
    T.isnil(ns.Windows.GamePaint(), "refused")
    native(DUI, ns, "paint refused")
    ns.me.Paint = paint0
    ns.Windows.Apply()
    Q.settle()
    dressedAs(DUI, ns, "made", true)

    -- Stopped from outside: found on Daylight UI's own repaint of the line, and made again.
    local h = ns.Windows.GamePaint()
    DUI.API.Off(h)
    T.eq(h.dead, true, "fixture: stopped")
    stub.RunTimers()
    T.truthy(ns.Windows.GamePaint() and ns.Windows.GamePaint() ~= h, "made again with no Apply")
    dressedAs(DUI, ns, "made again", true)

    -- And by an Apply, with no repaint between.
    h = ns.Windows.GamePaint()
    h.dead = true
    ns.Windows.Apply()
    Q.settle()
    T.truthy(ns.Windows.GamePaint() ~= h, "Apply replaced it")
    dressedAs(DUI, ns, "after Apply", true)
    R.set(ns, "enabled", false)
    native(DUI, ns, "off")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)
