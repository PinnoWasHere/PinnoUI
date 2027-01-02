local stub = require("stub")

-- The minimap across reloads (docs/tasks/p1-minimap.yaml, "shrink on reload", owner 2026-12-17):
-- Daylight UI's quest list matches the minimap's width. A held map size changed in a batch hold
-- left the list at the old size until a reload, so a map sized to match the list looked smaller
-- after each reload. The fake game lays nothing out: the panel's edges are given, as Daylight
-- UI's own quest tests give them.

local function load(saved)
    local QW = require("questworld")
    local world = QW.world({ quests = { QW.quest(1, "Westfall Stew") } })
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, quests = true, before = function()
        if saved then _G.DaylightUIDB = saved end
        world()
        QW.panelWorld()
        stub.SetUnits({ player = { name = "Me", class = "SHAMAN", friend = true } })
    end })
    local panel = stub.infopanel.Panel.panel
    function panel:GetRight() return 1900 end
    function panel:GetLeft() return 1500 end
    function panel:GetBottom() return 700 end
    stub.SetScreen(5120, 1440, 0.64)
    stub.RunTimers()
    DUI:Set("Quests", "box", true)
    stub.RunTimers()
    return DUI, ns
end

-- The quest list's drawn width, and the width matching the map now asks for.
local function list()
    local Tr = stub.quests.Tracker
    return Tr.view:GetWidth(), Tr.Width()
end

local function near(a, b, what)
    T.truthy(type(a) == "number" and type(b) == "number" and math.abs(a - b) < 1e-6,
        what .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function on(ns, size)
    ns.mod.db.minimap.enabled = true
    ns.mod.db.minimap.size = size
    ns.Minimap.Apply()
    stub.RunTimers()
end

local HELD = { "map.size", "map.shape", "data.enabled" }

T.test("minimap reload: a held size change re-fits the quest list at once, and reloads change nothing", function()
    local DUI, ns = load()
    DUI:Set("InfoPanel", "map.size", 320)
    stub.RunTimers()
    on(ns, 320)
    T.eq(ns.Minimap.State(), "on")
    local drawn, asked = list()
    near(drawn, asked, "held 320: the list matches the map")
    local at320 = drawn

    -- The owner's step: Map size 336 on the page.

    ns.mod.db.minimap.size = 336
    ns.Minimap.Apply()
    stub.RunTimers()
    drawn, asked = list()
    T.eq(_G.Minimap:GetWidth(), 336)
    near(drawn, asked, "336 live: the list takes the new size at once, not at the next reload")
    T.truthy(drawn > at320, "the list grew with the map")
    local live = drawn

    for i = 1, 4 do
        stub.FireEvent("PLAYER_LOGOUT")
        T.eq(DUI:Get("InfoPanel", "map.size"), 320, "reload " .. i .. ": the player's own size is what is saved")
        DUI, ns = load(_G.DaylightUIDB)
        T.eq(ns.mod.db.minimap.size, 336, "reload " .. i .. ": the page keeps 336")
        T.eq(DUI:Get("InfoPanel", "map.size"), 336, "reload " .. i .. ": held at 336")
        T.eq(_G.Minimap:GetWidth(), 336, "reload " .. i .. ": the map drawn at 336")
        near((list()), live, "reload " .. i .. ": the list as wide as before the reload")
    end
end)

T.test("minimap reload: switching off gives the list the player's own size at once", function()
    local DUI, ns = load()
    DUI:Set("InfoPanel", "map.size", 320)
    stub.RunTimers()
    local own = list()
    on(ns, 336)
    ns.mod.db.minimap.enabled = false
    ns.Minimap.Apply()
    stub.RunTimers()
    T.eq(DUI:Get("InfoPanel", "map.size"), 320)
    local drawn, asked = list()
    near(drawn, asked, "the list matches the player's map")
    near(drawn, own, "as wide as before PenUltimate UI held it")
end)

T.test("minimap reload: all three paths are PenUltimate UI's, and a rival on the size refuses the hold", function()
    local DUI, ns = load()
    on(ns, 300)
    for _, path in ipairs(HELD) do
        T.truthy(DUI.APIReport.HeldBy("InfoPanel", path) ~= nil, path .. " held")
    end
    ns.mod.db.minimap.enabled = false
    ns.Minimap.Apply()
    stub.RunTimers()
    for _, path in ipairs(HELD) do
        T.isnil(DUI.APIReport.HeldBy("InfoPanel", path), path .. " given back")
    end
    for _, list in pairs(_G.DaylightUIDB.pluginHolds or {}) do
        for _, h in pairs(list) do
            for _, path in ipairs(HELD) do T.truthy(h.path ~= path, "no record left for " .. path) end
        end
    end
    local rival = DUI.API.For("Rival").Override("InfoPanel", "map.size", 280)
    T.truthy(rival, "the rival holds the size")
    on(ns, 300)
    T.eq(ns.Minimap.State(), "refused")
    T.eq(ns.Minimap.Refused().path, "map.size")
    for _, path in ipairs({ "map.shape", "data.enabled" }) do
        T.isnil(DUI.APIReport.HeldBy("InfoPanel", path), path .. " not left held")
    end
    T.eq(DUI:Get("InfoPanel", "map.size"), 280, "the rival's size stands")
    DUI.API.Off(rival)
end)
