local stub = require("stub")
local W = require("plates_world")

-- Bosses, rares, casters and enemy players in the colors Daylight UI gives them, on PenUltimate UI's plates
-- (docs/tasks/lane-final-holds.yaml).

local function lit(ns, p)
    local c = ns.Plates.States()[p].tex.face.__gradient[2]
    return ("%.3f %.3f %.3f"):format(c.r, c.g, c.b)
end
local function rgb(c) return ("%.3f %.3f %.3f"):format(c[1], c[2], c[3]) end

local MOBS = {
    { on = "bossBar", key = "bossColor", color = { 0.1, 0.9, 0.2 }, unit = function() return W.mob("Emperor", { classification = "worldboss", powerType = 1 }) end },
    { on = "rareBar", key = "rareColor", color = { 0.2, 0.3, 0.9 }, unit = function() return W.mob("Panzor", { classification = "rareelite", powerType = 1 }) end },
    { on = "casterBar", key = "casterColor", color = { 0.9, 0.2, 0.8 }, unit = function() return W.mob("Geomancer", { powerType = 0 }) end },
    { on = "enemyPlayerBar", key = "enemyPlayerColor", color = { 0.9, 0.7, 0.1 }, unit = function() return W.hostilePlayer() end },
}

for _, m in ipairs(MOBS) do
    T.test("plates kinds: " .. m.on .. " colors its mob, targeted or not, over custom face colors, and off gives the old color back", function()
        local DUI, ns = W.load({ class = "ROGUE" })
        local p = W.show("nameplate1", m.unit())
        local plain = W.show("nameplate2", W.mob("Sapper", { powerType = 1 }))
        local was, other = lit(ns, p), lit(ns, plain)
        DUI:Set("Nameplates", m.key, m.color)
        T.eq(lit(ns, p), was, "off, the color changes nothing")
        DUI:Set("Nameplates", m.on, true)
        stub.RunTimers()
        T.eq(lit(ns, p), rgb(m.color))
        T.eq(lit(ns, plain), other, "an ordinary mob keeps its own")
        W.target("nameplate1")
        T.eq(lit(ns, p), rgb(m.color), "targeted")
        for _, set in ipairs({ "target", "other" }) do ns.mod.db.plates[set] = { faceSource = "custom" } end
        ns.Plates.Repaint()
        T.eq(lit(ns, p), rgb(m.color), "over the custom face")
        ns.mod.db.plates.target, ns.mod.db.plates.other = nil, nil
        DUI:Set("Nameplates", m.on, false)
        stub.RunTimers()
        T.eq(lit(ns, p), was)
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

T.test("plates kinds: a mob tapped by someone else stays gray", function()
    local DUI, ns = W.load({ class = "ROGUE" })
    DUI:Set("Nameplates", "casterBar", true)
    stub.RunTimers()
    local p = W.show("nameplate1", W.mob("Geomancer", { powerType = 0, tapped = true }))
    T.truthy(p.tapped)
    T.eq(lit(ns, p), rgb(ns.Style.PLATES.tapped[1]))
end)

T.test("plates kinds: a boss a quest needs keeps the boss color, a caster takes the quest color", function()
    local DUI, ns = W.load({ class = "ROGUE" })
    _G.C_TooltipInfo = { GetUnit = function()
        local L = Enum.TooltipDataLineType
        return { lines = { { type = L.QuestTitle, leftText = "Wild Eyes" }, { type = L.QuestObjective, leftText = "Head: 0/1" } } }
    end }
    for _, m in ipairs(MOBS) do
        DUI:Set("Nameplates", m.key, m.color)
        DUI:Set("Nameplates", m.on, true)
    end
    local QUEST, OWN = { 0.5, 0.5, 0.1 }, { 0.3, 0.6, 0.8 }
    DUI:Set("Nameplates", "questColor", QUEST)
    DUI:Set("Nameplates", "questBar", true)
    stub.RunTimers()
    local boss, caster = W.show("nameplate1", MOBS[1].unit()), W.show("nameplate2", MOBS[3].unit())
    T.truthy(boss.questUnit and caster.questUnit)
    T.eq(lit(ns, boss), rgb(MOBS[1].color))
    T.eq(lit(ns, caster), rgb(QUEST))
    ns.mod.db.plates.other = { questSource = "custom", questColor = OWN }
    ns.Plates.Repaint()
    T.eq(lit(ns, boss), rgb(MOBS[1].color), "with a quest color of the set's own too")
    T.eq(lit(ns, caster), rgb(OWN))
end)
