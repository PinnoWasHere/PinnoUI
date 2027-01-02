local L = require("druid_parity")

-- The Druid bars page's preview (D17; druid_parity.lua) in each layout, and on Daylight UI's own player frame in place of
-- PenUltimate UI's.

-- Daylight UI's druid settings, written as its own options do, checked after each.
local function put(w, key, v)
    w.DUI:Set("UnitFrames", "druid." .. key, v)
    w:tick(1)
    w:check(key .. " = " .. tostring(v))
end

T.test("parity: druid bars, over the frame, form icons and a detached stack, with their own controls", function()
    local w = L.load()
    w:open("druidbars", "Layout")
    for _, layout in ipairs({ "over", "pills", "under" }) do
        put(w, "layout", layout)
        for _, attach in ipairs({ true, false }) do
            put(w, "attach", attach)
            for _, s in ipairs({ { "width", 130 }, { "growUp", true }, { "reverseFill", true }, { "iconSize", 31 }, { "height", 7 }, { "spacing", 5 } }) do
                put(w, s[1], s[2])
            end
        end
        for _, k in ipairs({ "width", "growUp", "reverseFill", "iconSize", "height", "spacing" }) do
            w.DUI:Set("UnitFrames", "druid." .. k, w.DUI:GetModule("UnitFrames").defaults.druid[k])
        end
    end
    w:clean("layouts")
end)

T.test("parity: druid bars, on Daylight UI's own player frame, mirrored and at each Furor rank", function()
    local w = L.load({ player = false })
    w:open("druidbars", "Look")
    w:check("on Daylight UI's player")
    w.DUI:Set("UnitFrames", "player.width", 260)
    w:tick(1)
    w:check("a wider player")
    for _, rank in ipairs({ "0", "3", "5" }) do put(w, "furor", rank) end
    w:clean("Daylight UI's player")
end)

T.test("parity: druid bars, PenUltimate UI's Player at its own width and scale, and General's scale", function()
    local w = L.load()
    local P = w.ns.Player
    w:open("druidbars", "Look")
    T.truthy(P.Set("w", 300))
    w:tick(1)
    w:check("a wider player")
    w.DUI.Movers.SetPieceScale(w.ns.Layout.MoverKey(P.KEY), 1.25)
    w:tick(1)
    w:check("a larger player")
    w:generalScale("druidbars", "Look", function() return w.bars.Holder():GetEffectiveScale() end)
    w:clean("the player's size")
end)
