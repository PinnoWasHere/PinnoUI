local stub = require("stub")
local L = require("minimap_parity")
require("former_look").Use()

-- The texts on the map and on its strip, set on the Minimap page (docs/tasks/lane-map-texts.yaml): Daylight UI's own
-- settings and picks, changed in place, and a preview that draws them as the map does.

local PANEL = "PinnoUI:minimap"

local function row(w, label)
    for _, e in ipairs(w:controls()) do if e.label == label then return e.c end end
    error("no row " .. label)
end

local function saved(w, i)
    local p = w.DUI:GetModule("InfoPanel").db.data.panels
    return p and p[PANEL] and p[PANEL]["slot" .. i]
end

local function page(label, v)
    return { label .. " = " .. tostring(v), function(w) w:put("minimap", "General", label, v) end }
end

T.test("map texts: the page sets Daylight UI's own settings, and the live texts take them", function()
    local w = L.load()
    w:open("minimap", "General")
    local M = stub.infopanel.Minimap
    for label, at in pairs({ ["Zone name size"] = "location", ["Coordinates size"] = "coords", ["Clock size"] = "clock" }) do
        w:put("minimap", "General", label, 20)
        T.eq(w.DUI:Get("InfoPanel", "map." .. at .. ".textSize"), 20, label)
        T.eq(select(2, M[at].text:GetFont()), 20, label .. ", on the map")
    end
    w:put("minimap", "General", "Coordinates color", { 0.1, 0.2, 0.3 })
    T.near(select(3, M.coords.text:GetTextColor()), 0.3, 1e-6, "the coordinates' color")
    w:put("minimap", "General", "Show framerate", true)
    T.truthy(M.fps:IsShown(), "the framerate shows")
    row(w, "Clock size").o.reset.run()
    T.eq(w.DUI:Get("InfoPanel", "map.clock.textSize"), 11, "reset to Daylight UI's own")
    T.truthy(row(w, "Zone name custom color").o.disabled(), "it rests while the zone picks the color")
    w:put("minimap", "General", "Zone name color", "custom")
    T.falsy(row(w, "Zone name custom color").o.disabled())
end)

T.test("parity: minimap, the clock and the framerate alone and side by side, at the least and the most size", function()
    local w = L.load()
    w:open("minimap", "General")
    w:pairsOf("bottom", { page("Show framerate", true), page("Show clock", false), page("Show framerate", false), page("Show clock", true) }, {
        { "sizes 20 and 8", function(o)
            o.DUI:Set("InfoPanel", "map.clock.textSize", 20)
            o.DUI:Set("InfoPanel", "map.fps.textSize", 8)
        end },
        { "seconds", function(o) o.DUI:Set("InfoPanel", "map.clock.seconds", true) end },
        { "12 hours", function(o) o.DUI:Set("InfoPanel", "map.clock.twentyFour", false) end },
        { "no seconds", function(o) o.DUI:Set("InfoPanel", "map.clock.seconds", false) end },
    })
    w:clean("bottom")
end)

T.test("parity: minimap, the zone name in the color of each kind of zone, and alone or gone over the coordinates", function()
    local w = L.load()
    w:open("minimap", "General")
    local had = _G.C_PvP
    for _, kind in ipairs({ "sanctuary", "friendly", "hostile", "contested" }) do
        _G.C_PvP = setmetatable({ GetZonePVPInfo = function() return kind end }, { __index = had })
        stub.FireEvent("ZONE_CHANGED")
        w:tick(3)
        w:check(kind)
    end
    _G.C_PvP = had
    w:pairsOf("top", { page("Show zone name", false), page("Show zone name", true) },
        { page("Coordinates size", 20), page("Show coordinates", false), page("Show coordinates", true) })
    w:clean("top")
end)

T.test("strip texts: a pick on the page is the pick of the strip's own menu, both ways", function()
    local w = L.load()
    w:open("minimap", "General")
    local MM = w.ns.Minimap
    T.eq(row(w, "Strip text 2").o.get(), MM.SPEC.slots[2])
    T.truthy(row(w, "Strip text 2").o.reset.isDefault())

    w:put("minimap", "General", "Strip text 2", "durability")
    T.eq(saved(w, 2), "durability", "saved where the menu saves it")
    T.eq(rawget(MM.Slots()[2], "key"), "durability", "the live strip shows it at once")
    w:check("picked on the page")

    w:pick(2, "bags")
    stub.RunTimers()
    T.eq(row(w, "Strip text 2").value:GetText(), stub.infopanel.DataTexts.NAMES.bags, "the open page shows the menu's pick")
    w:check("picked in the menu")

    row(w, "Strip text 2").o.reset.run()
    stub.RunTimers()
    T.eq(saved(w, 2), nil, "nothing of the player's is left")
    T.eq(rawget(MM.Slots()[2], "key"), MM.SPEC.slots[2])
    w:check("reset")
    w:clean("picks")
end)

T.test("strip texts: the page's choices are the menu's, in its order", function()
    local w = L.load()
    w:open("minimap", "General")
    local W, open, keys, names = w.DUI.Widgets, w.DUI.Widgets.OpenMenu, nil, nil
    W.OpenMenu = function(_, k, n) keys, names = k, n end
    local s = w.ns.Minimap.Slots()[1]
    s.pick(s)
    W.OpenMenu = open
    local ours = row(w, "Strip text 1").o.choices()
    T.eq(#ours, #keys)
    for i, k in ipairs(keys) do
        T.eq(ours[i][1], k)
        T.eq(ours[i][2], names[k])
    end
end)

T.test("strip texts: picked while PinnoUI's minimap is off, they wait for it", function()
    local w = L.load({ on = false })
    w:open("minimap", "General")
    w:put("minimap", "General", "Strip text 1", "durability")
    T.eq(saved(w, 1), "durability")
    w.ns.Daylight.SetOwn("minimap.enabled", true)
    w.ns.Minimap.Apply()
    stub.RunTimers()
    T.eq(rawget(w.ns.Minimap.Slots()[1], "key"), "durability")
end)

T.test("map texts: a click on each in the preview opens its rows", function()
    local w = L.load()
    w:open("minimap", "General")
    w:put("minimap", "General", "Show framerate", true)
    local _, _, _, texts = w.ns.WorkspaceMinimapPreview.Set()
    local opens = {}
    for _, part in ipairs(w.ns.WorkspaceMinimapPreview.PARTS) do
        part.at(function(f)
            for key, t in pairs(texts) do if t == f then opens[key] = part.to.row end end
        end)
    end
    for _, key in ipairs(L.TEXTS) do T.truthy(opens[key] and row(w, opens[key]), key) end
end)
