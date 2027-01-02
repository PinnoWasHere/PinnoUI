local stub = require("stub")
require("former_look").Use()

-- The quest list under PenUltimate UI's minimap (docs/tasks/p1-minimap.yaml, "quest list match";
-- DECISIONS D11, owner 2026-12-17). While the minimap is on, Daylight UI's Quests "Match the
-- minimap's width" is held off and the list's width is held so its box spans PenUltimate UI's drawn
-- map exactly. Off gives the player's own values back. The fake game lays nothing out: the
-- panel's edges are given from the map Daylight UI lays out.

local LEFT, BOTTOM = 1500, 700

local function load(saved, player)
    local QW = require("questworld")
    local world = QW.world({ quests = { QW.quest(1, "Westfall Stew") } })
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, quests = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }        -- the windows dress the list on a checked version alone
        if saved then _G.DaylightUIDB = saved end
        world()
        QW.panelWorld()
        stub.SetUnits({ player = { name = "Me", class = "SHAMAN", friend = true } })
    end })
    local P = stub.infopanel.Panel
    local panel = P.panel

    -- The panel is the map and its inset on each side, as Daylight UI lays it out.

    function panel:GetLeft() return LEFT end
    function panel:GetRight() return LEFT + (P.mapSize or 0) + 2 * (P.inset or 0) end
    function panel:GetBottom() return BOTTOM end
    function panel:GetTop() return BOTTOM + (P.mapSize or 0) + 2 * (P.inset or 0) end
    stub.SetScreen(5120, 1440, 0.64)
    stub.RunTimers()
    if not saved then
        DUI:Set("InfoPanel", "map.size", 320)
        DUI:Set("Quests", "box", true)
        for k, v in pairs(player or {}) do DUI:Set("Quests", k, v) end
    end
    stub.RunTimers()
    return DUI, ns
end

local function near(a, b, what)
    T.truthy(type(a) == "number" and type(b) == "number" and math.abs(a - b) < 1e-6,
        what .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function on(ns, size)
    ns.mod.db.minimap.enabled = true
    if size then ns.mod.db.minimap.size = size end
    ns.Minimap.Apply()
    stub.RunTimers()
end

local function off(ns)
    ns.mod.db.minimap.enabled = false
    ns.Minimap.Apply()
    stub.RunTimers()
end

-- UIParent units per unit of frame f.
local function ui(f) return f:GetEffectiveScale() / UIParent:GetEffectiveScale() end

-- The list's box: its left and right edges in UIParent units, from the anchor its top-right
-- corner hangs on and the list's drawn width. The box reaches BOX_PAD past the list each side.
-- The anchor glides on Daylight UI's motion driver, which the fake game does not step, so its
-- goal is where it comes to rest.
local function box(DUI)
    local Tr = stub.quests.Tracker
    local s = ui(Tr.view)
    local pad = DUI:Get("Quests", "box") == true and Tr.BOX_PAD[1] * s or 0
    local a = _G.DaylightUITrackerAnchor
    local right = (a.goalX or a.x) + pad
    return right - Tr.view:GetWidth() * s - 2 * pad, right
end

-- PenUltimate UI's drawn map: the game's Minimap, as Daylight UI places it in the panel.
local function drawn()
    local _, _, l, r = _G.DaylightUI.MinimapSpan()
    return l, r, _G.Minimap:GetWidth() * ui(_G.Minimap)
end

local function lined(DUI, what)
    local l, r, w = drawn()
    near(r - l, w, what .. ": the span is the drawn map")
    local bl, br = box(DUI)

    -- By default the map's border fills the column before its left edge and the last one inside its right edge.

    near(bl, l - DaylightUI.Pixel.Px(UIParent, 1), what .. ": the box's left edge on the outside of the map's border")
    near(br, r, what .. ": the box's right edge on the outside of the map's border")
end

local QUESTS = { "matchMap", "width" }

-- Daylight UI's own fit: the box's edges on the map frame's, or the list on the map picture's.
local function own(DUI, what)
    local bl, br, ml, mr = _G.DaylightUI.MinimapSpan()
    local l, r = box(DUI)
    if DUI:Get("Quests", "box") ~= true then bl, br = ml, mr end
    near(l, bl, what .. ": the left edge where Daylight UI alone puts it")
    near(r, br, what .. ": the right edge where Daylight UI alone puts it")
end

T.test("minimap quests: the list's box spans the drawn map at 320, 336 and 360, across reloads", function()
    local DUI, ns = load(nil, { width = 250 })
    on(ns, 320)
    T.eq(ns.Minimap.State(), "on")
    T.eq(DUI:Get("Quests", "matchMap"), false, "matching held off")
    for _, path in ipairs(QUESTS) do
        T.truthy(DUI.APIReport.HeldBy("Quests", path) ~= nil, path .. " held")
    end
    lined(DUI, "320")

    for _, size in ipairs({ 336, 360 }) do
        ns.mod.db.minimap.size = size
        ns.Minimap.Apply()
        stub.RunTimers()
        T.eq(_G.Minimap:GetWidth(), size)
        lined(DUI, size .. " live")
    end

    for _, size in ipairs({ 320, 336, 360 }) do
        ns.mod.db.minimap.size = size
        ns.Minimap.Apply()
        stub.RunTimers()
        for i = 1, 2 do
            stub.FireEvent("PLAYER_LOGOUT")
            -- Logout saves the player's own values; a default (matching on) is saved as no value.
            T.truthy(DUI:Get("Quests", "matchMap") ~= false, size .. " reload " .. i .. ": the player's own matching is saved")
            T.eq(DUI:Get("Quests", "width"), 250, size .. " reload " .. i .. ": the player's own width is saved")
            DUI, ns = load(_G.DaylightUIDB)
            T.eq(ns.Minimap.State(), "on", size .. " reload " .. i)
            T.eq(DUI:Get("Quests", "matchMap"), false, size .. " reload " .. i .. ": matching held off")
            lined(DUI, size .. " reload " .. i)
        end
    end
end)

T.test("minimap quests: without the box the list itself spans the drawn map", function()
    local DUI, ns = load()
    on(ns, 336)
    DUI:Set("Quests", "box", false)
    stub.RunTimers()
    T.eq(ns.Minimap.State(), "on", "the box is no held path")
    lined(DUI, "no box")
    DUI:Set("Quests", "box", true)
    stub.RunTimers()
    lined(DUI, "box again")
end)

T.test("minimap quests: the list follows the quest list's own scale", function()
    local DUI, ns = load()
    on(ns, 336)
    for _, s in ipairs({ 1.25, 0.8 }) do
        stub.quests.Tracker.holder:SetScale(s)
        stub.RunTimers()
        lined(DUI, "list scale " .. s)
    end
end)

T.test("minimap quests: off and PenUltimate UI off give the player's values back", function()
    for _, own in ipairs({ { matchMap = true, width = 250 }, { matchMap = false, width = 300 } }) do
        local tag = "matchMap " .. tostring(own.matchMap)
        local DUI, ns = load(nil, own)
        on(ns, 336)
        T.eq(DUI:Get("Quests", "matchMap"), false, tag .. ": held off")
        off(ns)
        T.eq(DUI:Get("Quests", "matchMap"), own.matchMap, tag .. ": switch off, matching as it was")
        T.eq(DUI:Get("Quests", "width"), own.width, tag .. ": switch off, width as it was")
        for _, path in ipairs(QUESTS) do
            T.isnil(DUI.APIReport.HeldBy("Quests", path), tag .. ": " .. path .. " given back")
        end
        for _, list in pairs(_G.DaylightUIDB.pluginHolds or {}) do
            for _, h in pairs(list) do T.truthy(h.scope ~= "Quests", tag .. ": no record left for " .. h.path) end
        end

        on(ns, 336)
        ns.mod.db.enabled = false
        ns.Minimap.Apply()
        stub.RunTimers()
        T.eq(DUI:Get("Quests", "matchMap"), own.matchMap, tag .. ": PenUltimate UI off, matching as it was")
        T.eq(DUI:Get("Quests", "width"), own.width, tag .. ": PenUltimate UI off, width as it was")
        ns.mod.db.enabled = true
    end
end)

-- The map's own holds, as PenUltimate UI keeps them while its minimap is on.
local MAP = { "map.size", "map.shape", "data.enabled" }

local function mapHeld(DUI, ns, what)
    T.eq(ns.Minimap.State(), "on", what .. ": the minimap stays on")
    T.eq(ns.mod.db.minimap.enabled, true, what .. ": the minimap switch stays on")
    for _, p in ipairs(MAP) do
        T.truthy(DUI.APIReport.HeldBy("InfoPanel", p) ~= nil, what .. ": " .. p .. " still held")
    end
    T.eq(DUI:Get("InfoPanel", "map.size"), 336, what .. ": the held map size")
end

local function questsFree(DUI, what)
    for _, p in ipairs(QUESTS) do
        T.isnil(DUI.APIReport.HeldBy("Quests", p), what .. ": " .. p .. " given back")
    end
end

-- The player changes the quest list's Match or width in Daylight UI's options (D11, owner
-- 2026-12-17: "Only the quest list hold and leave minimap on").
local function playerChange(c)
    do
        local DUI, ns = load(nil, c.own)
        on(ns, 336)
        T.eq(DUI:Get("Quests", "matchMap"), false, c.tag .. ": held off first")
        DUI.WithSource("options", function() DUI:Set("Quests", c.path, c.value) end)
        stub.RunTimers()
        T.eq(DUI:Get("Quests", c.path), c.value, c.tag .. ": the player's value stands")
        if c.width then T.eq(DUI:Get("Quests", "width"), c.width, c.tag .. ": the width given back") end
        if c.match ~= nil then
            T.eq(DUI:Get("Quests", "matchMap"), c.match, c.tag .. ": matching is the player's own")
        end
        questsFree(DUI, c.tag)
        mapHeld(DUI, ns, c.tag)
        T.eq(ns.mod.db.minimap.questList, false, c.tag .. ": the quest list switch reads off")
        T.truthy(ns.Minimap.Styling(), c.tag .. ": PenUltimate UI's map still drawn")

        -- Layouts after the change never take the list again.

        DUI:Set("Quests", "box", false)
        stub.RunTimers()
        stub.quests.Tracker.holder:SetScale(1.25)
        ns.mod.db.minimap.size = 336
        ns.Minimap.Apply()
        stub.RunTimers()
        questsFree(DUI, c.tag .. ", later layouts")
        T.eq(DUI:Get("Quests", c.path), c.value, c.tag .. ", later layouts: the player's value stands")

        -- Across a reload the switch stays off and the map on.

        stub.FireEvent("PLAYER_LOGOUT")
        DUI, ns = load(_G.DaylightUIDB)
        T.eq(DUI:Get("Quests", c.path), c.value, c.tag .. ", reload: the player's value stands")
        questsFree(DUI, c.tag .. ", reload")
        mapHeld(DUI, ns, c.tag .. ", reload")
    end
end

T.test("minimap quests: a player's Match change ends only the quest-list hold", function()
    playerChange({ tag = "Match on", path = "matchMap", value = true, width = 226 })
end)

T.test("minimap quests: a player's width change ends only the quest-list hold", function()
    playerChange({ tag = "width 300", path = "width", value = 300, match = false,
        own = { matchMap = false, width = 250 } })
end)

T.test("minimap quests: the quest list switch back on holds the list again, off gives it back", function()
    local DUI, ns = load(nil, { width = 250 })
    on(ns, 336)
    DUI.WithSource("options", function() DUI:Set("Quests", "matchMap", true) end)
    stub.RunTimers()
    mapHeld(DUI, ns, "player's Match")
    T.eq(ns.mod.db.minimap.questList, false, "the switch reads off")

    -- The page's switch, as the player sets it.

    ns.Daylight.SetOwn("minimap.questList", true)
    stub.RunTimers()
    T.eq(DUI:Get("Quests", "matchMap"), false, "on again: matching held off")
    for _, p in ipairs(QUESTS) do
        T.truthy(DUI.APIReport.HeldBy("Quests", p) ~= nil, "on again: " .. p .. " held")
    end
    lined(DUI, "on again")
    mapHeld(DUI, ns, "on again")

    ns.Daylight.SetOwn("minimap.questList", false)
    stub.RunTimers()
    questsFree(DUI, "page off")
    T.eq(DUI:Get("Quests", "matchMap"), true, "page off: the player's matching back")
    T.eq(DUI:Get("Quests", "width"), 250, "page off: the player's width back")
    mapHeld(DUI, ns, "page off")
    own(DUI, "page off")
end)

T.test("minimap quests: a rival holding either path refuses only the quest-list part", function()
    for _, path in ipairs(QUESTS) do
        local DUI, ns = load()
        local value = path == "matchMap" and true or 280
        local rival = DUI.API.For("Rival").Override("Quests", path, value)
        T.truthy(rival, path .. ": the rival holds it")
        on(ns, 336)
        mapHeld(DUI, ns, path)
        T.isnil(ns.Minimap.Refused(), path .. ": the minimap itself is not refused")
        T.eq(ns.Minimap.QuestsRefused().path, path)
        T.eq(ns.Minimap.QuestsRefused().by, "Rival")
        T.eq(ns.mod.db.minimap.questList, true, path .. ": a rival is no player's choice; the switch stays on")
        for _, p in ipairs(QUESTS) do
            if p ~= path then T.isnil(DUI.APIReport.HeldBy("Quests", p), path .. ": " .. p .. " not left held") end
        end
        T.eq(DUI:Get("Quests", path), value, path .. ": the rival's value stands")

        -- The rival lets go: the next Apply holds the list.

        DUI.API.Off(rival)
        stub.RunTimers()
        ns.Minimap.Apply()
        stub.RunTimers()
        T.isnil(ns.Minimap.QuestsRefused(), path .. ": no refusal once the rival is gone")
        lined(DUI, path .. ", rival gone")
    end
end)

T.test("minimap quests: off puts the list back where Daylight UI alone puts it, at once and after a reload", function()
    for _, boxed in ipairs({ true, false }) do
        local tag = "box " .. tostring(boxed)
        local DUI, ns = load(nil, { width = 250 })
        DUI:Set("Quests", "box", boxed)
        stub.RunTimers()
        local bl0, br0 = box(DUI)
        own(DUI, tag .. ", never on")
        on(ns, 336)
        lined(DUI, tag .. ", on")
        off(ns)
        T.eq(DUI:Get("Quests", "matchMap"), true, tag .. ": matching back on")
        own(DUI, tag .. ", off")
        local bl, br = box(DUI)
        near(bl, bl0, tag .. ", off: left edge as never on")
        near(br, br0, tag .. ", off: right edge as never on")
        stub.FireEvent("PLAYER_LOGOUT")
        DUI, ns = load(_G.DaylightUIDB)
        own(DUI, tag .. ", off, reload")
    end
end)

-- A list the player moved in /dui unlock hangs at its saved spot (a CENTER offset with no
-- follows mark, as in the owner's profile) and never under the map, in Daylight UI alone too.
-- Off leaves it there, as wide as Daylight UI alone makes it.
T.test("minimap quests: a list moved by hand stays on its spot, as wide as Daylight UI alone makes it", function()
    local SPOT = { 2000.83, 133.33 }
    local function spot(DUI)
        DUI.DB.Positions()["quests.tracker"] = { SPOT[1], SPOT[2] }
        DUI.Movers.Apply("quests.tracker")
        stub.RunTimers()
    end
    local function where(DUI)
        local Tr = stub.quests.Tracker
        local point, _, rel, x, y = Tr.holder:GetPoint(1)
        return point .. rel .. x .. ":" .. y, Tr.view:GetWidth()
    end
    local DUI, ns = load(nil, { width = 250 })
    spot(DUI)
    local at0, w0 = where(DUI)
    T.eq(at0, "CENTERCENTER" .. SPOT[1] .. ":" .. SPOT[2], "Daylight UI alone: the list on its spot")
    on(ns, 336)
    off(ns)
    local at, w = where(DUI)
    T.eq(at, at0, "off: the list on its spot")
    near(w, w0, "off: as wide as Daylight UI alone makes it")
    T.truthy(DUI.DB.Positions()["quests.tracker"] ~= nil, "off: the player's spot kept")
end)

-- What put the list beside the map in the owner's game (2026-12-29): he set Daylight UI's width by hand, which turns the
-- switch off, and moved the list next to the map. Turning the switch on takes both back.
T.test("minimap quests: the page's switch turned on lines a list up again that was sized and moved by hand", function()
    local DUI, ns = load()
    on(ns, 326)
    lined(DUI, "at first")
    DUI.WithSource("options", function() DUI:Set("Quests", "width", 310) end)
    DUI.DB.Positions()["quests.tracker"] = { 2004.17, 138.33 }
    DUI.Movers.Apply("quests.tracker")
    stub.RunTimers()
    T.eq(ns.mod.db.minimap.questList, false, "fixture: his width turned the switch off")
    local holder = stub.quests.Tracker.holder
    T.eq((select(2, holder:GetPoint(1))), UIParent, "fixture: on his spot")

    ns.Workspace.Open("minimap")
    local switch
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.o.label == "Quest log" then switch = c end
        end
    end
    switch.o.set("wide")
    stub.RunTimers()
    local _, rel = holder:GetPoint(1)
    T.truthy(rel == _G.DaylightUITrackerAnchor or rel == "DaylightUITrackerAnchor", "it hangs under the map")
    T.eq(DUI:Get("Quests", "matchMap"), false)
    lined(DUI, "switched on")

    for _, size in ipairs({ 325, 340 }) do
        ns.Daylight.SetOwn("minimap.size", size)
        stub.RunTimers()
        lined(DUI, "then a map of " .. size)
    end
    ns.Workspace.Close()
end)

-- The filled columns at the ends of a border size px wide on a box from l to r, in UIParent units.
local function ends(ns, l, r, size)
    local one = DaylightUI.Pixel.Px(UIParent, 1)
    if size <= 0 then return l, r end
    return l + ns.Construct.Band(size).from * one, r + ns.Construct.Band(size, false, true).to * one
end

T.test("minimap quests: PenUltimate UI's border on the list is in line with the map's, whatever the size of each", function()
    local DUI, ns = load()
    on(ns, 336)
    ns.Daylight.SetOwn("windows.enabled", true)
    stub.RunTimers()
    local Tr = stub.quests.Tracker
    local pad = Tr.BOX_PAD[1] * ui(Tr.view)
    local function inLine(what)
        local bl, br = box(DUI)
        if DUI:Get("Quests", "box") ~= true then bl, br = bl - pad, br + pad end
        local l, r = drawn()
        local ml, mr = ends(ns, l, r, ns.Get("minimap.mapBorderSize"))
        local tl, tr = ends(ns, bl, br, ns.Get("windows.trackerOn") and ns.Get("windows.borderSize") or 0)
        near(tl, ml, what .. ": the left ends")
        near(tr, mr, what .. ": the right ends")
    end
    inLine("by default")
    for _, map in ipairs({ 0, 1, 1.25, 2, 3, 4 }) do
        ns.Daylight.SetOwn("minimap.mapBorderSize", map)
        for _, list in ipairs({ 0, 1, 1.25, 2, 3, 4 }) do
            ns.Daylight.SetOwn("windows.borderSize", list)
            stub.RunTimers()
            inLine(("the map %s px, the list %s px"):format(map, list))
        end
    end
    DUI:Set("Quests", "box", false)
    stub.RunTimers()
    inLine("Daylight UI's own box off")
    DUI:Set("Quests", "box", true)
    ns.Daylight.SetOwn("windows.trackerOn", false)
    stub.RunTimers()
    inLine("the tracker's own switch off")
end)
