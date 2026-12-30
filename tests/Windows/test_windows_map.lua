local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local QW = require("questworld")
require("former_look").Use()

-- The world map in the Chromatic look (docs/tasks/p3-gamewindow.yaml): the game's map as Daylight
-- UI's Skins dress it, reached by the public "gamewindow" paint, beside Daylight UI's quest journal.

-- The quest world with the map, Daylight UI's Skins and Quests, and PinnoUI. The map's title bar
-- and buttons are built as Daylight UI's test_mapopen builds them (Blizzard_WorldMap.xml).
local function load(opts)
    opts = opts or {}
    local world = QW.world({ quests = Q.QUESTS, zone = "Elwynn Forest", map = true })
    local DUI, ns = stub.LoadPlugin({ module = true, quests = opts.quests ~= false, skins = true, before = function()
        stub.addonMeta.DaylightUI = { Version = opts.version or "3.4" }
        if opts.saved then _G.DaylightUIDB = opts.saved end
        world()
        local map = WorldMapFrame
        map.QuestLog = QuestMapFrame
        local border = CreateFrame("Frame", nil, map)
        map.BorderFrame = border
        border.CloseButton = CreateFrame("Button", nil, border)
        border.TitleContainer = CreateFrame("Frame", nil, border)
        border.TitleContainer.TitleText = border.TitleContainer:CreateFontString()
        border.MaximizeMinimizeFrame = CreateFrame("Frame", nil, border)
        border.MaximizeMinimizeFrame.MinimizeButton = CreateFrame("Button", nil, border.MaximizeMinimizeFrame)
        border.MaximizeMinimizeFrame.MaximizeButton = CreateFrame("Button", nil, border.MaximizeMinimizeFrame)
        map.SidePanelToggle = CreateFrame("Frame", nil, map)
        map.SidePanelToggle.OpenButton = CreateFrame("Button", nil, map.SidePanelToggle)
        map.SidePanelToggle.CloseButton = CreateFrame("Button", nil, map.SidePanelToggle)
        _G.UpdateUIPanelPositions = function() end
        map:SetSize(1000, 600)
        QuestMapFrame:SetPoint("TOPRIGHT", map, "TOPRIGHT", 0, -30)
        if opts.before then opts.before() end
    end })
    stub.RunTimers()
    return DUI, ns, stub.quests
end

local function open(qns)
    if qns then return Q.open(qns) end
    QW.ShowLog(true)
    Q.settle()
end

local function shellOf(DUI) return DUI.Style.GetShell(WorldMapFrame) end
local function topLine(DUI) return DUI.APIReport and stub.skins.Kit.TopLineOf(WorldMapFrame) end

-- The map wearing the shared look: Daylight UI's shell hidden under PinnoUI's quiet body.
-- hole: the quest log's area is left free (Daylight UI's journal covers it).
local function dressedAs(DUI, ns, what, hole)
    local map = WorldMapFrame
    T.eq(shellOf(DUI):IsShown(), false, what .. ": Daylight UI's shell hidden")
    local b = ns.Windows.Body(map)
    T.truthy(b and b:IsShown(), what .. ": PinnoUI's body")
    R.under(b, map, what)
    T.falsy(b:IsMouseEnabled(), what .. ": the body takes no clicks")
    T.isnil(b:GetScript("OnSizeChanged"), what .. ": no script on the body")
    local v = Q.values(ns, nil)
    local well = b.housing.well and R.vc(b.housing.well) or { 0, 0, 0, 0 }
    if hole then
        T.near(well[4], 0, 1e-6, what .. ": the well left out round the hole")
        R.near(R.vc(b.back.main), ns.Style.Hex("161819"), what .. ": background #161819")
        T.truthy(b.back.main:IsShown() and b.back.top:IsShown(), what .. ": the background round the hole")
        T.near(R.vc(b.back.main)[4], v.body.alpha, 1e-6, what .. ": its opacity")
    else
        R.near(well, ns.Style.Hex("161819"), what .. ": background #161819")
        T.near(well[4], v.body.alpha, 1e-6, what .. ": background opacity")
        T.falsy(b.back and b.back.main:IsShown(), what .. ": no hole pieces")
    end
    local top = b.shade.top
    T.truthy(top and top:IsShown(), what .. ": inner shadow")
    T.near(top.__gradient[3].a, 0.26, 1e-6, what .. ": inner shadow 26%")
    T.near(R.vc(topLine(DUI))[4], v.topLine.alpha, 1e-6, what .. ": the top line at the shared look's opacity")
    return b
end

local function native(DUI, ns, what)
    T.eq(shellOf(DUI):IsShown(), true, what .. ": Daylight UI's shell")
    local b = ns.Windows.Body(WorldMapFrame)
    T.truthy(b == nil or not b:IsShown(), what .. ": no PinnoUI body")
end

-- The map as Daylight UI drew it, PinnoUI's body left out.
local function snap(ns) return R.snapOf(ns, WorldMapFrame) end

-- Each PinnoUI script on a frame inside the map (Daylight UI's test_mapopen rule).
local function oursInside()
    local out = {}
    for _, s in ipairs(stub.AddonScriptsInside(WorldMapFrame)) do
        if s:find("PinnoUI", 1, true) then out[#out + 1] = s end
    end
    return out
end

local function saved(w) return { profiles = { Default = { modules = { PinnoUI = { windows = w } } } } } end

T.test("windows map: one switch, on by default, schema 4; an old profile with the windows on keeps the map off", function()
    local _, ns = load()
    T.eq(ns.DEFAULTS.windows.mapOn, true, "on by default")
    T.eq(ns.Style.WindowSince("map"), 4)
    T.eq(ns.Style.WindowKind("map"), "gamewindow")
    T.eq(ns.Style.WINDOW.hosts.WorldMapFrame, "map")
    T.eq(ns.Windows.SCHEMA, 8)

    for _, schema in ipairs({ 3, 2 }) do
        local DUI, n = load({ saved = saved({ enabled = true, schema = schema, journalOn = false }) })
        local w = n.mod.db.windows
        T.eq(w.schema, 8, "schema " .. schema .. ": marked")
        T.eq(w.mapOn, false, "schema " .. schema .. ": the map kept off")
        T.eq(w.journalOn, false, "the player's own switch kept")
        T.eq(n.Windows.State(), "on")
        open()
        native(DUI, n, "schema " .. schema)
        T.falsy(n.Windows.GamePaint(), "schema " .. schema .. ": no game window paint")
    end
    local _, n1 = load({ saved = saved({ enabled = true }) })
    T.eq(n1.mod.db.windows.mapOn, false, "schema 1: the map off")
    T.eq(n1.mod.db.windows.characterOn, true, "the Character window kept")

    local DUI, n2 = load({ saved = saved({ enabled = false, schema = 3 }) })
    T.eq(n2.mod.db.windows.schema, 8)
    T.eq(n2.mod.db.windows.mapOn, true, "off: the shipped switch")
    open()
    R.set(n2, "enabled", true)
    dressedAs(DUI, n2, "turned on later", true)
    R.noErrors()
end)

T.test("windows map: wears the shared look, gives itself back by its switch, by Windows off and on a lost version", function()
    local DUI, ns = load({ quests = false })
    open()
    open()
    local before = snap(ns)
    R.set(ns, "enabled", true)
    local b = dressedAs(DUI, ns, "on")
    T.truthy(DUI.APIReport.Painting("gamewindow"), "the game window paint runs")
    T.truthy(ns.Windows.MapHook(), "the hole hook is made")
    T.eq(ns.Windows.Pending(), 0)

    -- Each shared layer reaches the map: a background and a top line of the player's.
    R.set(ns, "bodyAlpha", 0.4)
    T.near(R.vc(b.housing.well)[4], 0.4, 1e-6, "background 40%")
    R.set(ns, "topLineAlpha", 0.5)
    T.near(R.vc(topLine(DUI))[4], 0.5, 1e-6, "top line 50%")
    R.near(R.vc(topLine(DUI)), R.classColor(ns), "top line in the class color")
    R.set(ns, "borderSize", 3)
    R.set(ns, "shadowAlpha", 0)
    T.falsy(b.shade.top:IsShown(), "inner shadow at 0 draws nothing")
    R.set(ns, "bodyAlpha", 0.75)
    R.set(ns, "shadowAlpha", 0.26)

    -- Its own switch off: as Daylight UI drew it, the paint stopped, the top line by Daylight UI's
    -- own repaint.
    R.set(ns, "mapOn", false)
    native(DUI, ns, "map off")
    R.sameSnap(before, snap(ns), "map off")
    T.falsy(ns.Windows.GamePaint(), "map off: no game window paint")
    T.isnil(ns.Windows.MapHook(), "map off: the hole hook ended")
    T.eq(ns.Windows.Pending(), 0, "map off: nothing owed")
    T.truthy(DUI.APIReport.Painting("window"), "the window paint still runs for the other windows")
    R.set(ns, "mapOn", true)
    dressedAs(DUI, ns, "map on again")
    T.near(R.vc(topLine(DUI))[4], 0.5, 1e-6, "the player's top line again")

    R.set(ns, "enabled", false)
    native(DUI, ns, "windows off")
    R.sameSnap(before, snap(ns), "windows off")
    T.falsy(DUI.APIReport.Painting("gamewindow"), "windows off: no game window paint")
    T.eq(ns.Windows.Pending(), 0, "windows off: nothing owed")

    R.set(ns, "enabled", true)
    dressedAs(DUI, ns, "on")
    DUI.API.minor = 31
    R.set(ns, "bodyAlpha", 0.5)
    T.eq(ns.Windows.State(), "off", "an unchecked version dresses nothing")
    native(DUI, ns, "version lost")
    R.sameSnap(before, snap(ns), "version lost")
    T.falsy(DUI.APIReport.Painting("gamewindow"), "version lost: the paint stopped")
    T.eq(ns.Windows.Pending(), 0, "version lost: nothing owed")
    R.noErrors()
end)

T.test("windows map: closed at the switch, dressed as it opens; a peer's claim on the top line is its own", function()
    local DUI, ns = load({ quests = false })
    R.set(ns, "enabled", true)
    T.eq(WorldMapFrame:IsShown(), false, "fixture: the map closed")
    open()
    dressedAs(DUI, ns, "opened after the switch")

    local peer = DUI.API.For("Peer")
    local h = peer.Paint("gamewindow", function(_, parts)
        if parts.topLine then parts.topLine:SetVertexColor(0, 1, 0, 0.71) end
    end, { owns = { "topLine" } })
    R.set(ns, "topLineAlpha", 0.5)
    T.near(R.vc(topLine(DUI))[4], 0.71, 1e-6, "the peer's top line kept")
    DUI.API.Off(h)
    stub.RunTimers()
    R.set(ns, "enabled", false)
    native(DUI, ns, "off")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("windows map: beside the journal the body leaves the quest log's area free, as Daylight UI's background does", function()
    local DUI, ns, qns = load()
    local f = open(qns)
    local s = shellOf(DUI)
    T.truthy(s.hole and s.hole.region == QuestMapFrame, "fixture: Daylight UI's background leaves the log free")
    R.set(ns, "enabled", true)
    Q.settle()
    local b = dressedAs(DUI, ns, "beside the journal", true)
    local qm = QuestMapFrame

    -- The background round the log, laid as Daylight UI lays its own; the inner shadow stops at it.
    local function at(t, point)
        for i = 1, t:GetNumPoints() do
            local p, rel, relP, x, y = t:GetPoint(i)
            if p == point then return rel, relP, x, y end
        end
    end
    local rel, relP = at(b.back.main, "TOPRIGHT")
    T.eq(rel, qm, "the left piece ends at the log")
    T.eq(relP, "TOPLEFT")
    rel, relP = at(b.back.top, "BOTTOM")
    T.eq(rel, qm, "the top strip ends at the log's top")
    rel, relP = at(b.area, "RIGHT")
    T.eq(rel, qm, "the inner shadow's area ends at the log")
    T.eq(relP, "LEFT")
    T.eq(b.back.right:IsShown(), s.hole.right > 0, "a right strip only past the log")
    T.eq(b.back.bottom:IsShown(), s.hole.bottom > 0, "a bottom strip only past the log")

    -- A fully transparent journal: nothing of PinnoUI's or Daylight UI's under it.
    for _, k in ipairs({ "bodyAlpha", "borderAlpha", "shadowAlpha" }) do Q.set(ns, k, 0) end
    T.eq(f.bg:IsShown(), false, "Daylight UI's journal background hidden")
    T.truthy(not b.housing.well or R.vc(b.housing.well)[4] == 0, "the map's well draws nothing under the log")

    for k, a in pairs({ bodyAlpha = 0.75, borderAlpha = 0.78, shadowAlpha = 0.26 }) do Q.set(ns, k, a) end

    -- The log folded away: the hole closes, the well is whole again.
    qm:Hide()
    UpdateUIPanelPositions(WorldMapFrame)
    Q.settle()
    T.isnil(s.hole, "fixture: Daylight UI's background whole again")
    dressedAs(DUI, ns, "the log folded")
    for i = 1, b.area:GetNumPoints() do
        T.truthy(select(2, b.area:GetPoint(i)) ~= qm, "the inner shadow lines the whole body")
    end
    qm:Show()
    UpdateUIPanelPositions(WorldMapFrame)
    Q.settle()
    dressedAs(DUI, ns, "the log back", true)
    R.noErrors()
end)

T.test("windows map: the journal and map switches in either order each give back only their own", function()
    local DUI, ns, qns = load()
    local f = open(qns)
    local beforeMap, beforeJournal = snap(ns), R.snap(f.list)

    -- Map first, then the journal. The journal's list is compared: its quest page has its own
    -- switch (details), which stays on.
    R.set(ns, "enabled", true)
    Q.set(ns, "journalOn", false)
    dressedAs(DUI, ns, "map alone", true)
    Q.journalNative(ns, f, "journal off")
    Q.set(ns, "journalOn", true)
    Q.bodyAs(ns, f, Q.values(ns, "journal"), "journal on")
    dressedAs(DUI, ns, "map with the journal", true)
    Q.set(ns, "mapOn", false)
    native(DUI, ns, "map off, journal on")
    R.sameSnap(beforeMap, snap(ns), "map off, journal on")
    Q.bodyAs(ns, f, Q.values(ns, "journal"), "the journal stays dressed")
    Q.set(ns, "journalOn", false)
    Q.journalNative(ns, f, "both off")
    R.sameSnap(beforeJournal, R.snap(f.list), "both off: the journal as found")
    T.eq(ns.Windows.Pending(), 0)

    -- The journal first, then the map.
    Q.set(ns, "journalOn", true)
    Q.bodyAs(ns, f, Q.values(ns, "journal"), "journal alone")
    native(DUI, ns, "journal alone")
    Q.set(ns, "mapOn", true)
    dressedAs(DUI, ns, "map after the journal", true)
    Q.set(ns, "journalOn", false)
    Q.journalNative(ns, f, "journal off, map on")
    dressedAs(DUI, ns, "the map stays dressed", true)
    Q.set(ns, "mapOn", false)
    R.sameSnap(beforeMap, snap(ns), "both off: the map as found")
    R.sameSnap(beforeJournal, R.snap(f.list), "both off: the journal as found")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("windows map: keeps its function: pins, zoom and pan, the quest panel, and opening in a fight", function()
    local DUI, ns, qns = load()
    local map = WorldMapFrame
    local sc = map.ScrollContainer
    local pinsBefore = {}
    for pin in pairs(map.pinPools.QuestPinTemplate.activeObjects) do
        pinsBefore[pin] = { pin:IsShown(), pin:GetFrameLevel(), pin:GetParent() }
    end
    local canvasBefore = R.snap(sc)
    R.set(ns, "enabled", true)
    stub.combat = true
    open(qns)
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    dressedAs(DUI, ns, "opened in a fight", true)
    local inside = oursInside()
    T.eq(#inside, 0, "PinnoUI code inside the world map: " .. table.concat(inside, ", "))
    stub.combat = false

    -- The canvas (zoom and pan) takes the mouse over PinnoUI's body, and is as the game built it.
    local b = ns.Windows.Body(map)
    R.under(b, map, "the map")
    T.falsy(b:IsMouseEnabled())
    R.sameSnap(canvasBefore, R.snap(sc), "the canvas")
    for pin, was in pairs(pinsBefore) do
        T.eq(pin:IsShown(), was[1], "a quest pin's state")
        T.eq(pin:GetFrameLevel(), was[2], "a quest pin's level")
        T.eq(pin:GetParent(), was[3], "a quest pin's place")
    end
    if not DUI.IS_RETAIL then T.truthy(stub.skins.MapPins.frame, "Daylight UI's pins still drawn") end

    -- The quest panel toggled off and on, as the side toggle does (SetQuestLogPanelShown ends in
    -- UpdateUIPanelPositions): the body follows the hole, and nothing is owed.
    QuestMapFrame:Hide()
    UpdateUIPanelPositions(map)
    Q.settle()
    dressedAs(DUI, ns, "panel closed")
    QuestMapFrame:Show()
    UpdateUIPanelPositions(map)
    Q.settle()
    dressedAs(DUI, ns, "panel open", true)
    T.eq(ns.Windows.Pending(), 0)

    -- Closed and opened again in a fight.
    stub.combat = true
    QW.ShowLog(false)
    open(qns)
    dressedAs(DUI, ns, "opened again in a fight", true)
    T.eq(#oursInside(), 0)
    stub.combat = false
    R.noErrors()
end)

T.test("windows map: maximized onto the screen's corner, its border lies on the screen, with no script inside the map", function()
    local E = require("edge_world")
    local _, ns, qns = load()
    E.use()
    Q.set(ns, "enabled", true)
    open(qns)
    local map = WorldMapFrame
    local b = ns.Windows.Body(map)
    local function at(x, y)
        map:ClearAllPoints()
        map:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, -y)
        T.eq(#E.watching(b), 0, "nothing hangs on the map")
        EventRegistry:TriggerEvent("WorldMapMaximized")
        stub.RunTimers()
        local px = ns.Geometry.Px(map, 1)
        local function whole(v) return math.floor(v / px + 0.5) + 0 end
        return ("%d %d"):format(whole(select(5, b.edges.top:GetPoint(1))), whole(select(4, b.edges.left:GetPoint(1))))
    end
    T.eq(at(100, 100), "1 -1", "away: the px outside")
    T.eq(at(0, 0), "0 0", "maximized: the screen's own")
    T.eq(#oursInside(), 0, table.concat(oursInside(), ", "))
    R.noErrors()
end)

T.test("windows map: maximized, minimized or the log beside it, the body is painted again on the next frame", function()
    local DUI, ns = load({ quests = false })
    open()
    R.set(ns, "enabled", true)
    local b = ns.Windows.Body(WorldMapFrame)
    local w0 = b.housing.lastW
    WorldMapFrame:SetSize(1600, 900)
    b:SetSize(1600, 900)
    EventRegistry:TriggerEvent("WorldMapMaximized")
    T.eq(b.housing.lastW, w0, "nothing runs inside the game's call")
    stub.RunTimers()
    T.truthy(b.housing.lastW ~= w0, "painted at the new size on the next frame")
    local w1 = b.housing.lastW
    WorldMapFrame:SetSize(1000, 600)
    b:SetSize(1000, 600)
    UpdateUIPanelPositions(WorldMapFrame)
    stub.RunTimers()
    T.truthy(b.housing.lastW ~= w1, "after the panels are laid out again")
    WorldMapFrame:SetSize(800, 500)
    b:SetSize(800, 500)
    EventRegistry:TriggerEvent("WorldMapMinimized")
    stub.RunTimers()
    T.truthy(b.housing.lastW < w1, "minimized")
    dressedAs(DUI, ns, "resized")
    R.noErrors()
end)

T.test("windows map: a hole hook Daylight UI ended, or one it refuses, keeps Daylight UI's look; made again it dresses", function()
    local DUI, ns, qns = load()
    open(qns)
    R.set(ns, "enabled", true)
    dressedAs(DUI, ns, "on", true)
    local h = ns.Windows.MapHook()
    ns.me.Unhook(h)
    T.eq(h.dead, true)
    ns.Windows.Apply()
    stub.RunTimers()
    T.truthy(ns.Windows.MapHook() and ns.Windows.MapHook() ~= h, "made again")
    dressedAs(DUI, ns, "made again", true)

    -- Refused: the map stays Daylight UI's, its hole Daylight UI's own.
    local hook0 = ns.me.Hook
    ns.me.Hook = function(tbl, name, ...)
        if name == "BackHole" then return nil end
        return hook0(tbl, name, ...)
    end
    ns.me.Unhook(ns.Windows.MapHook())
    ns.Windows.Apply()
    stub.RunTimers()
    native(DUI, ns, "hook refused")
    T.isnil(ns.Windows.MapHook())
    ns.me.Hook = hook0
    ns.Windows.Apply()
    stub.RunTimers()
    dressedAs(DUI, ns, "hook back", true)
    R.set(ns, "enabled", false)
    native(DUI, ns, "off")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == Budgets ==

local function count(run)
    local jitOn = jit and jit.status()
    if jit then
        jit.off()
        jit.flush()
    end
    local ticks = 0
    debug.sethook(function() ticks = ticks + 1 end, "", 100)
    local ok, err = pcall(run)
    debug.sethook()
    if jit and jitOn then jit.on() end
    if not ok then error(err, 0) end
    return ticks * 100
end

-- A map drag (MapMove's grip, a step), and a frame of the journal following the map, Lua
-- instructions with the windows off and on.
local function costs(on)
    local DUI, ns, qns = load()
    open(qns)
    if on then R.set(ns, "enabled", true) end
    Q.settle()
    local M, J = stub.skins.MapMove, qns.Journal
    local grip = M.grip
    local map = WorldMapFrame

    -- A saved spot, as the player's first drag leaves it (MapMove save): the grip scales from it.
    DaylightUI:GetModule("Skins").db.mapSpot = { 100, 700 }
    local scale0 = map:GetScale()
    stub.cursorPos = { 1100, 250 }
    grip:GetScript("OnMouseDown")(grip, "LeftButton")
    T.truthy(grip.grab, "the grip took the drag")
    local drag = count(function()
        for i = 1, 10 do
            stub.cursorPos = { 1100 - 10 * i, 250 }
            M.SizeStep()
        end
    end)
    T.truthy(math.abs(map:GetScale() - scale0) > 0.01, "the drag scaled the map: " .. map:GetScale())
    grip:GetScript("OnMouseUp")(grip, "LeftButton")

    -- The holder takes the map's new scale on its first frame, and the journal follows it once.
    stub.RunOnUpdate(J.holder, 1 / 30)
    stub.RunTimers()
    local follow = count(function()
        for _ = 1, 30 do stub.RunOnUpdate(J.holder, 1 / 30) end
    end)
    if on then dressedAs(DUI, ns, "after the drag", true) end
    return drag, follow
end

T.test("windows map: a map drag and the journal's follow cost PinnoUI nothing", function()
    local dragOff, followOff = costs(false)
    local dragOn, followOn = costs(true)
    print(("    map grip drag, 10 steps: off %d, on %d; journal follow, 30 frames: off %d, on %d Lua instructions")
        :format(dragOff, dragOn, followOff, followOn))
    T.truthy(dragOn <= dragOff + 200, "the drag: " .. dragOn .. " against " .. dragOff)
    T.truthy(followOn <= followOff + 200, "the follow: " .. followOn .. " against " .. followOff)
    R.noErrors()
end)

-- The General tab's border size slider released with the map open and dressed beside the
-- journal: the mouse-up's Lua instructions, within the populated release budget
-- (test_windows_quests_perf.lua POPULATED_RELEASE).
local POPULATED_RELEASE = 199000

local function onTrack(c, frac)
    local hit = c.hit
    if hit:GetLeft() == nil then hit.GetLeft = function() return 100 end end
    if (hit:GetWidth() or 0) <= 0 and hit:GetNumPoints() >= 2 then
        local _, a, _, x1 = hit:GetPoint(1)
        local _, b, _, x2 = hit:GetPoint(2)
        if a == b and x2 > x1 then hit.GetWidth = function() return x2 - x1 end end
    end
    stub.cursorPos = { (hit:GetLeft() + frac * hit:GetWidth()) * hit:GetEffectiveScale(), 500 }
end

local function slider(ns, label)
    ns.Workspace.Open("windows")
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.o and c.o.label == label then return c end
        end
    end
    error("no slider " .. label)
end

local function release(ns, label, v)
    local c = slider(ns, label)
    local o = c.o
    onTrack(c, (v - o.min) / (o.max - o.min))
    _G.IsMouseButtonDown = function() return true end
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    _G.IsMouseButtonDown = function() return false end
    local n = count(function() c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton") end)
    T.near(o.get(), v, 1e-9, "the release stored " .. v)
    return n
end

T.test("windows map: a shared layer's release with the map open stays within the populated budget", function()
    local DUI, ns, qns = load()
    open(qns)
    R.set(ns, "enabled", true)
    Q.settle()
    dressedAs(DUI, ns, "fixture", true)
    local worst = 0
    for _, s in ipairs({ { "Border size (px)", 3 }, { "Background (%)", 40 }, { "Inner shadow (%)", 20 },
        { "Top line (%)", 50 } }) do
        local n = release(ns, s[1], s[2])
        print(("    %s to %d with the map open: %d Lua instructions"):format(s[1], s[2], n))
        worst = math.max(worst, n)
    end
    T.truthy(worst <= POPULATED_RELEASE, "worst release " .. worst .. " within " .. POPULATED_RELEASE)
    R.noErrors()
end)
