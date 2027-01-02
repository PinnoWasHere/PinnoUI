local L = require("buffs_parity")

-- The Buffs page's preview is what Daylight UI's live bars draw with PenUltimate UI on them (D17; buffs_parity.lua):
-- every control, Daylight UI's own bar settings, and the two together.

T.test("parity: buffs, every control", function()
    local w = L.load()
    w:whole("buffs", "General")
    w:told(L.KNOWN)
    w:clean("Buffs")
end)

local function buffs(key, v)
    return { key .. " = " .. tostring(v), function(w) w.DUI:Set("Buffs", "settings." .. key, v) end }
end
local function page(label, v)
    return { label .. " = " .. tostring(v), function(w) w:put("buffs", "General", label, v) end }
end
local BARS = {
    buffs("iconSize", 18), buffs("iconSize", 48), buffs("iconSize", 30), buffs("borderPx", 5), buffs("borderPx", 1),
    buffs("spacing", 9), buffs("columns", 3), buffs("categoryRows", true), buffs("columns", 34), buffs("categoryRows", false),
    buffs("categoryGap", 0), buffs("growLeft", false), buffs("sortOrder", "longest"), buffs("showBackground", true),
    buffs("timePos", "bottom"), buffs("timePos", "middle"), buffs("showTimers", false), buffs("showTimers", true),
    buffs("timeSize", 16), buffs("countSize", 16), buffs("textOutline", "none"),
    buffs("debuff.iconSize", 22), buffs("debuff.borderPx", 4), buffs("debuff.columns", 2), buffs("debuff.growLeft", false),
    buffs("debuff.sortOrder", "longest"), buffs("debuff.filter", "dispel"), buffs("debuff.filter", "all"),
    buffs("debuff.bossOnly", true), buffs("debuff.bossOnly", false), buffs("debuff.maxTime", 25), buffs("debuff.showBackground", true),
}

T.test("parity: buffs, Daylight UI's bar settings one after another, in both looks and on both edges", function()
    local w = L.load()
    w:open("buffs", "General")
    w:pairsOf("bars", { page("Look", "paper") }, BARS)
    w:put("buffs", "General", "Look", "daylight")
    w:pairsOf("bars", { page("Edge color", "category"), page("Edge color", "custom") }, BARS)
    w:clean("Buffs")
end)

-- Through Daylight UI's own setters, with the page open.
local function category(words, f)
    return { words, function(w) f(w.BL.Categories, w.BL, w) end }
end

-- The player joins (or leaves) a group, told by the game.
local function grouped(on, raid)
    _G.IsInGroup, _G.IsInRaid = function() return on end, function() return raid == true end
    require("stub").FireEvent("GROUP_ROSTER_UPDATE")
end

T.test("parity: buffs, Daylight UI's categories changed with the page open", function()
    local w = L.load()
    w:open("buffs", "General")
    w:pairsOf("categories", { { "swept clock", function(w) w.ns.Daylight.SetOwn("buffs.swipe", true) end },
        { "no clock", function(w) w.ns.Daylight.SetOwn("buffs.swipe", false) end } }, {
        category("priest as one icon", function(C) C.SetConsolidate("priest", true) end),
        category("a gradient edge", function(C) C.SetStyle("mage", "gradient") end),
        category("a hidden category", function(C) C.SetHidden("warrior", true) end),
        category("another color", function(C) C.SetColor("druid", 0.1, 0.9, 0.9) end),
        category("moved up", function(C) C.Move("druid", -1) end),
        category("a buff put elsewhere", function(_, BL) BL.Classify.Assign("Battle Shout", "world") end),
        category("one icon only in a group, alone", function(_, _, w) w.DUI:Set("Buffs", "settings.consolidateOnlyGroup", true) end),
        category("one icon only in a group, in one", function() grouped(true) end),
        category("one icon only in a raid, in a party", function(_, _, w) w.DUI:Set("Buffs", "settings.consolidateOnlyRaid", true) end),
        category("one icon only in a raid, in one", function() grouped(true, true) end),
        category("alone again", function(_, _, w)
            grouped(false)
            w.DUI:Set("Buffs", "settings.consolidateOnlyRaid", false)
            w.DUI:Set("Buffs", "settings.consolidateOnlyGroup", false)
        end),
        category("priest as icons", function(C) C.SetConsolidate("priest", false) end),
    })
    w:clean("categories")
end)

T.test("parity: buffs, the bars' own scales and windows of other scales", function()
    local w = L.load()
    w.DUI:Set("Buffs", "settings.attach", false)
    w.DUI:Set("Buffs", "settings.debuff.attach", false)
    w:open("buffs", "General")
    for _, k in ipairs({ 0.5, 1.4 }) do
        w:pieceScale("buffs.buff", k)
        w:pieceScale("buffs.debuff", 2 - k)
        for _, win in ipairs({ 0.8, 1, 1.25 }) do
            w:windowAt(win)
            w:check(("bars at %s in a window at %s"):format(k, win))
        end
    end
    w:clean("scales")
end)

-- A bar on the info panel takes its handle's wheel too, and Daylight UI tells nobody it was placed (Movers.lua 364-366).
T.test("parity: buffs, the bars' own scales while they stand on the info panel", function()
    local w = L.load()
    w.DUI:Set("Buffs", "settings.attach", true)
    w.DUI:Set("Buffs", "settings.debuff.attach", true)
    w:open("buffs", "General")
    for _, k in ipairs({ 0.5, 1.4, 1 }) do
        w:pieceScale("buffs.buff", k)
        w:pieceScale("buffs.debuff", 2 - k)
        w:check(("attached bars at %s"):format(k))
    end
    w:clean("attached scales")
end)

-- The live edges take the new scale too, though Daylight UI restyles its buttons before its movers have it (Buffs.lua
-- follow).

T.test("parity: buffs, Daylight UI's General scale", function()
    L.load():generalScale("buffs", nil, function(o) return o.BL.Bar.frame:GetEffectiveScale() end)
end)
