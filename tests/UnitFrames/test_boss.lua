local stub = require("stub")
local W = require("boss_world")
local Forever = require("target_world")

-- PinnoUI's boss frames (PinnoUI/UnitFrames/Boss.lua), retail only, on Daylight UI's real unit
-- frames in a fake game.

local function inst(ns, i)
    local found
    ns.Boss.Each(function(one, n) if n == i then found = one end end)
    return found
end

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

T.test("boss: Forever has no boss units, so the module never builds", function()
    local _, ns = Forever.load({ on = false })
    T.isnil(ns.Player.UNITS.boss, "no description on Forever")
    T.isnil(ns.Boss, "the module did not run")
    T.isnil(_G.PinnoUIBossFrame1)
end)

T.test("boss: off as shipped on retail, on takes Daylight UI's five, off gives them back", function()
    local DUI, ns = W.load({ on = false, units = 2 })
    T.eq(ns.DEFAULTS.boss.enabled, false, "ships off")
    T.isnil(W.button(1), "nothing is made while off")
    ns.Daylight.SetOwn("boss.enabled", true)
    stub.UnitWatch()
    T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), false, "Daylight UI's steps aside")
    T.truthy(ns.Player.Boss.StoodIn())
    T.truthy(W.button(1):IsShown() and W.button(2):IsShown(), "each boss has a frame")
    T.falsy(W.button(3):IsShown(), "and an empty unit none")
    ns.Daylight.SetOwn("boss.enabled", false)
    stub.UnitWatch()
    T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), true, "the player's switch is back")
    for i = 1, 5 do T.falsy(W.button(i):IsShown(), "PinnoUI's " .. i .. " is gone") end
    noErrors()
end)

T.test("boss: all five slots render health, power, cast and debuff tags", function()
    local _, ns = W.load({ units = 5 })
    local seen = {}
    for i = 1, 5 do
        local one = inst(ns, i)
        local f = one.Frame()
        T.truthy(f.health, "health " .. i)
        T.truthy(f.power and f.power:IsShown(), "power " .. i)
        -- One description over five instances (Boss.lua's own comment): each slot's power bar
        -- must hang on its own frame (f.power's parent's parent), not share another slot's.
        T.eq(f.power:GetParent():GetParent(), f.frame, "power " .. i .. " sits on its own frame")
        T.falsy(seen[f.power], "power " .. i .. " is its own bar, not another slot's")
        seen[f.power] = true
        T.truthy(one.cast, "a cast bar object " .. i)
        T.truthy(one.AuraSet(), "an aura set " .. i)
    end
    noErrors()
end)

T.test("boss: the player's current target among the bosses gets a class-color outline, the rest none", function()
    local DUI, ns = W.load({ units = 3 })
    stub.units.target = stub.units.boss2
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    stub.RunTimers()
    local one, two, three = inst(ns, 1), inst(ns, 2), inst(ns, 3)
    T.truthy(one.mark and one.mark.View(), "the part exists")
    T.falsy(one.mark.View().layer:IsShown(), "not the player's target")
    T.truthy(two.mark.View().layer:IsShown(), "the player's current target")
    T.falsy(three.mark.View().layer:IsShown())
end)

T.test("boss: an interrupted cast renders as the existing cut visual", function()
    local _, ns = W.load({ units = 1 })
    local one = inst(ns, 1)
    local c = one.cast
    local u = stub.units.boss1
    -- The fault line is off (alpha 0) in PinnoUI's own look everywhere; turn it on to see the cut.
    ns.Player.Boss.Set("castFault.alpha", 1)
    stub.EnterCombat()
    u.cast = { name = "Frostbolt", spellID = 116, duration = stub.Duration(3) }
    stub.FireEvent("UNIT_SPELLCAST_START", "boss1", stub.Secret("A"), 116, 71)
    u.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_STOP", "boss1", stub.Secret("A"), stub.Secret(116), 71)
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "boss1", stub.Secret("A"), stub.Secret(116), stub.Secret("X"), 71)
    T.eq(c.state.outcome, "interrupted")
    T.truthy(c.state.holding and c.bar.mat.accents.fault:IsShown(), "the cut: the existing fault line")
    stub.LeaveCombat()
end)

T.test("boss: a secret health or power value during combat still drives the bar, no error", function()
    local S = stub.Secret
    local _, ns = W.load({ units = 0 })
    W.seen(1, W.boss(1, { name = S("Odium"), health = S(72), maxHealth = S(100), power = S(60), maxPower = S(100),
        classification = S("worldboss"), guid = S("Creature-0-1-1-1-1-0000BOSS1") }))
    T.truthy(W.button(1):IsShown())
    stub.EnterCombat()
    for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER" }) do
        stub.FireEvent(e, "boss1")
    end
    stub.RunTimers()
    stub.LeaveCombat()
    T.deq(stub.errors or {}, {}, "no error")
end)

T.test("boss: each frame fades on its own (Player.New's fade option), not a shared group", function()
    local _, ns = W.load({ units = 2 })
    local one, two = inst(ns, 1), inst(ns, 2)
    T.truthy(one.FadePaint, "the fade mechanism is wired")
    T.truthy(two.FadePaint, "every slot, not only the lead")
end)
