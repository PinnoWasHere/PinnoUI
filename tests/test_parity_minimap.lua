local stub = require("stub")
local L = require("minimap_parity")

-- The Minimap page's preview is what PinnoUI draws round the live map (D17; minimap_parity.lua): every control,
-- the panel's scale, the texts the player picked, and the strip's size against its texts.

T.test("parity: minimap, every control", function()
    local w = L.load()
    w.DUI:Set("InfoPanel", "map.frameStyle.global", false)
    w:whole("minimap", "General", { { "Panel [XY]$", "they move the panel, and the preview has no place on the screen" },
        { "Custom glow color$", "swept below" }, { "Second glow color$", "swept below" },
        { "Accent gradient border$", "gray: Daylight UI's accent is the class color, one color" } })
    for _, c in ipairs({ "custom", "custom2" }) do
        w:put("minimap", "General", "Border glow", "soft")
        w:put("minimap", "General", "Glow color", c)
        w:put("minimap", "General", c == "custom" and "Custom glow color" or "Second glow color", { 0.9, 0.3, 0.1 })
        w:check("glow " .. c)
    end
    w:told(L.KNOWN)
    w:clean("Minimap")
end)

-- Two sides that both lack a piece compare equal, so what the live side draws is told first. The flat shadow is two strips.

T.test("parity: minimap, the live side draws its border, shadow and strip", function()
    local w = L.load()
    w:open("minimap", "General")
    w:check("as it opens")
    w:clean("as it opens")
    local seen = {}
    for _, p in ipairs(require("parity").Pieces(w.live)) do
        local part = p.name:match("^%a+")
        seen[part] = (seen[part] or 0) + 1
    end
    for _, part in ipairs({ "ring", "shade", "strip", "mail", "slot" }) do
        T.truthy((seen[part] or 0) >= (({ shade = 2, mail = 3 })[part] or 4), part .. " draws " .. tostring(seen[part]) .. " pieces")
    end
end)

-- Position is compared: ring, shadow and strip are measured from the ring's corner.
local function page(label, v)
    return { label .. " = " .. tostring(v), function(w) w:put("minimap", "General", label, v) end }
end

T.test("parity: minimap, the map's size and scale by the strip's texts", function()
    local w = L.load()
    w:open("minimap", "General")
    w:pairsOf("size", { page("Map size", 120), page("Map size", 250), page("Map size", 700) }, {
        page("Text size (px)", 24), page("Text size (px)", 6), page("Text size (px)", 12), page("Scale %", 50), page("Scale %", 200),
        page("Scale %", 100), page("Strip height (px)", 60), page("Gap under the map (px)", 40), page("Divider inset (px)", 12),
    })
    w:clean("sizes")
end)

T.test("parity: minimap, classes, picked texts and windows of other scales", function()
    for _, class in ipairs({ "MAGE", "PRIEST" }) do
        local w = L.load({ class = class, before = function(DUI)
            DUI:GetModule("InfoPanel").db.data.panels = { ["PinnoUI:minimap"] = { slot2 = "played", slot4 = "friends" } }
        end })
        w:open("minimap", "General")
        for _, k in ipairs({ 0.8, 1, 1.25 }) do
            w:windowAt(k)
            w:check(class .. " in a window at " .. k)
        end
        w:clean(class)
    end
end)

local function pick(i, name)
    return { name .. " in slot " .. i, function(w) w:pick(i, name) end }
end

T.test("parity: minimap, texts picked while the page is open, in room and short of it", function()
    local w = L.load()
    w:open("minimap", "General")
    w:pairsOf("picks", { page("Map size", 700), page("Map size", 250), page("Map size", 120) }, {
        pick(1, "speed"), pick(2, "system"), pick(3, "xp"), pick(4, "location"), pick(1, "durability"), pick(2, "ilvl"), pick(3, "combat"),
        pick(4, "social"), pick(1, "panel:empty"), pick(1, "gold"),
    })
    w:clean("picks")
end)

T.test("parity: minimap, the meter docked between the map and the strip", function()
    local w = L.load()
    w:open("minimap", "General")
    local function panel(path, v)
        return { path .. " = " .. tostring(v), function(o)
            o.DUI:Set("InfoPanel", path, v)
            o:tick(2)
        end }
    end
    w:pairsOf("meter", { page("Scale %", 100), page("Scale %", 150) }, {
        panel("map.meterSide", "below"), panel("meter.height", 90), panel("meter.enabled", false), panel("meter.enabled", true),
        panel("meter.detached", true), panel("meter.detached", false), panel("map.meterSide", "above"), panel("map.meterSide", "below"),
        panel("map.meterSide", "left"),
    })
    w:clean("meter")
end)

T.test("minimap preview: off, it holds nothing and touches no strip of the panel's", function()
    local w = L.load({ on = false })
    local DT = w.ns.Daylight and stub.infopanel and stub.infopanel.DataTexts
    local strips = DT and #DT.strips
    w:open("minimap", "General")
    T.eq(w.ns.Minimap.State(), "off")
    T.falsy(w.ns.Daylight.Minimap.Held())
    T.falsy(w.ns.Minimap.Frames().strip, "no live frame made")
    if DT then T.eq(#DT.strips, strips, "no strip added") end
    T.truthy(w.ns.WorkspaceMinimapPreview.Set().strip:IsVisible(), "the sample shows")
    T.falsy(w.DUI.testMode, "Daylight UI's test mode is as it was")
    T.truthy(w:note():find("Off:", 1, true), w:note())
end)

T.test("parity: minimap, Daylight UI's General scale", function()
    L.load():generalScale("minimap", nil, function() return _G.Minimap:GetEffectiveScale() end)
end)

-- Off, the page shows the square map its switch would hold, whatever the player's own is.

T.test("parity: minimap, off draws what on would, by a round frameless map over the meter", function()
    local P = require("parity")
    local function strip(on)
        local w = L.load({ on = on, before = function(DUI)
            for path, v in pairs({ ["map.shape"] = "round", ["map.noBox"] = true, ["map.meterSide"] = "below", ["meter.enabled"] = true }) do
                DUI:Set("InfoPanel", path, v)
            end
            stub.RunTimers()
        end })
        w:open("minimap", "General")
        w:tick(2)
        local set, map = w.ns.WorkspaceMinimapPreview.Set()
        local rect = P.Solver()
        local a, b = rect(map), rect(set.strip)
        return a[4] - b[3], a[2] - a[1], w
    end
    local onGap, onWide, w = strip(true)
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    T.eq(w:note():find("Off:", 1, true), nil)
    local offGap, offWide = strip(false)
    T.near(offGap, onGap, 1e-6, "how far under the map the strip hangs")
    T.near(offWide, onWide, 1e-6, "the map's width")
    T.truthy(onGap > 50, "the meter is between them: " .. onGap)
end)
