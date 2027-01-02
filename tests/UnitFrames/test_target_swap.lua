local stub = require("stub")
local W = require("target_world")
local mob, ally, load, retarget = W.mob, W.ally, W.load, W.retarget

-- The Target on an occupant change and the states Daylight UI's target frame reads (docs/tasks/
-- p1-target.yaml, corrections round one): every hold is read again from the new unit, the
-- cast bar puts the old unit's away at once, the detached bar's mover follows the frame, and
-- dead is a word apart from whether the bar empties.

T.test("target swap: a mana-short ally's wait ends on a switch to a rage NPC; a health wake ends too", function()
    local _, ns = load({ target = ally() })
    local inst = ns.Player.Target
    T.truthy(inst.SetFade("fade", "fullMana", true))
    T.truthy(inst.SetFade("fade", "fullHealth", true))
    inst.FadeMana()
    T.truthy(inst.FadeWake(), "the ally's short mana holds the frame")
    retarget(mob())
    T.falsy(inst.FadeWake(), "the rage NPC holds nothing")
    stub.Advance(12)
    T.falsy(inst.FadeWake(), "still nothing twelve seconds later")

    -- A health change on the old unit wakes the frame; the new unit has had none.

    retarget(ally())
    stub.units.target.mana = 500
    inst.FadeMana()
    stub.units.target.health = 700
    stub.FireEvent("UNIT_HEALTH", "target")
    T.truthy(inst.FadeWake(), "the hit wakes the frame")
    retarget(mob({ name = "Kobold", guid = "Creature-0-1-1-1-2-0000KOBOLD" }))
    T.falsy(inst.FadeWake(), "the old unit's hit holds nothing on the new one")
end)

T.test("target swap: the old target's damage ghost holds nothing on the new one", function()
    local _, ns = load({ target = mob({ health = 90, pct = 90 }) })
    local f = ns.Player.Target.Frame()
    stub.units.target.health, stub.units.target.pct = 30, 30
    stub.FireEvent("UNIT_HEALTH", "target")
    local g = f.health.ghost
    T.truthy(g and g.holding, "the old target's hit holds the ghost")
    retarget(mob({ name = "Murloc", health = 70, pct = 70, guid = "Creature-0-1-1-1-2-0000MURLOC" }))
    T.falsy(g.holding, "the hold ends")
    T.falsy(g.fading)
    T.eq(stub.Plain(g.to), 70, "the ghost stands at the new target's health")
end)

T.test("target swap: an interrupted cast's label goes at once on a switch to an idle target", function()
    local _, ns = load({ target = mob() })
    local Ca = ns.Player.Target.cast
    local b = Ca.bar
    stub.units.target.cast = { name = "Shadow Bolt", spellID = 686, duration = stub.Duration(3) }
    stub.FireEvent("UNIT_SPELLCAST_START", "target", "Cast-1", 686)
    stub.units.target.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-1", 686)
    T.eq(stub.Text(b.label), rawget(_G, "INTERRUPTED") or "Interrupted", "the interrupt holds")
    T.truthy(Ca.state.holding)
    retarget(mob({ name = "Idle Kobold", guid = "Creature-0-1-1-1-2-0000KOBOLD" }))
    T.eq(stub.Text(b.label), "", "no old label on the new unit")
    T.falsy(b.frame:IsShown(), "put away at once, no closing reveal")
    T.falsy(Ca.state.holding, "the hold ends with its unit")
    T.isnil(Ca.state.outcome, "and its outcome")
    T.eq(Ca.state.reveal, 0)

    -- A new target already casting shows its own cast.

    stub.units.target = mob({ name = "Caster", guid = "Creature-0-1-1-1-3-0000CASTER" })
    stub.units.target.cast = { name = "Fireball", spellID = 133, duration = stub.Duration(2) }
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    stub.UnitWatch()
    T.truthy(Ca.state.active, "the new unit's cast")
    T.eq(stub.Text(b.label), "Fireball")
end)

T.test("target swap: a completed hold ends on a switch too", function()
    local _, ns = load({ target = mob() })
    local Ca = ns.Player.Target.cast
    Ca.state.holding, Ca.state.outcome = true, "completed"
    retarget(mob({ name = "Kobold", guid = "Creature-0-1-1-1-2-0000KOBOLD" }))
    T.falsy(Ca.state.holding)
    T.isnil(Ca.state.outcome)
end)

T.test("target swap: a hunter feigning death reads dead with a full bar, as Daylight UI's UF.UnitState", function()
    local _, ns = load({ target = ally({ class = "HUNTER" }) })
    local inst = ns.Player.Target
    local f = inst.Frame()
    stub.units.target.dead, stub.units.target.feign = true, true
    stub.FireEvent("UNIT_HEALTH", "target")
    local state, lifeless = inst.State()
    T.eq(state, "dead", "the state word")
    T.falsy(lifeless, "the bar does not empty")
    T.eq(f.text.percent:GetText(), ns.Daylight.Text("DEAD"), "the word in the percent's place")
    T.truthy(f.health.material.fill:IsShown(), "the fill stays")
    stub.units.target.feign = nil
    stub.FireEvent("UNIT_HEALTH", "target")
    state, lifeless = inst.State()
    T.eq(state, "dead")
    T.truthy(lifeless, "really dead: the bar empties")
    retarget(ally({ ghost = true }))
    state, lifeless = inst.State()
    T.eq(state, "ghost")
    T.truthy(lifeless)
    T.falsy(f.health.material.fill:IsShown(), "a ghost's bar is empty")
end)

T.test("target swap: the player's own frame keeps its rule while feigning", function()
    local _, ns = load({ target = mob() })
    stub.units.player.dead, stub.units.player.feign = true, true
    T.isnil(ns.Player.Production.State(), "the player's frame reads feigning as alive")
    stub.units.player.dead, stub.units.player.feign = nil, nil
end)

T.test("target swap: a detached power bar's mover comes back when a target arrives", function()
    local DUI, ns = load({ target = mob() })
    local inst = ns.Player.Target
    local key = "plugin.PenUltimateUI.target.power"
    local f = inst.Frame()

    -- Detached with no target, then a target arrives (the review's case).

    retarget(nil)
    inst.Set("powerAt", "free")
    T.truthy(DUI.Movers.Get(key).suspended, "no target: the bar's mover is out of unlock mode")
    retarget(mob({ name = "Arriving", guid = "Creature-0-1-1-1-4-0000ARRIVE" }))
    T.truthy(f.powerHolder:IsShown(), "the bar shows with the frame")
    T.falsy(DUI.Movers.Get(key).suspended, "its mover comes back with it")
    T.falsy(DUI.Movers.Get(key).suspended, "in unlock mode with the bar")
    retarget(nil)
    T.falsy(f.powerHolder:IsShown())
    T.truthy(DUI.Movers.Get(key).suspended, "suspended with no target")
    retarget(mob({ name = "Kobold", guid = "Creature-0-1-1-1-2-0000KOBOLD" }))
    T.truthy(f.powerHolder:IsShown(), "the bar back")
    T.falsy(DUI.Movers.Get(key).suspended, "its mover back")

    -- In a fight the watch shows the button; the mover follows with nothing protected touched.

    retarget(nil)
    stub.secure = true
    stub.EnterCombat()
    retarget(mob())
    T.falsy(DUI.Movers.Get(key).suspended, "back in a fight too")
    stub.LeaveCombat()
    stub.secure = false
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == The crafting queue and the instant light belong to the player ==

T.test("target swap: a target's trade skill cast never takes the player's crafting queue or instant light", function()
    local _, ns = load({ target = mob() })
    local inst = ns.Player.Target
    inst.Set("cast.instant", true)
    local Ca = inst.cast
    _G.C_TradeSkillUI = { GetRemainingRecasts = function() return 2 end }
    stub.units.target.cast = { name = "Smelt Copper", spellID = 2657, tradeSkill = true, from = 1000, to = 3000,
        duration = stub.Duration(2) }
    stub.FireEvent("UNIT_SPELLCAST_START", "target", "Cast-5", 2657)
    T.truthy(Ca.state.active, "the target's own cast shows")
    T.isnil(Ca.state.batch, "no craft batch on another unit's cast")
    stub.units.target.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_STOP", "target", "Cast-5", 2657)
    _G.C_TradeSkillUI = nil

    local saved = { C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration, C_Spell.IsAutoRepeatSpell }
    C_Spell.GetSpellCooldown = function() return { isActive = true, isEnabled = true } end
    C_Spell.GetSpellCooldownDuration = function() return stub.Duration(1.5) end
    C_Spell.IsAutoRepeatSpell = function() return false end
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "target", "Cast-6", 1953)
    T.isnil(Ca.state.instant, "no instant light for another unit's spell")

    -- The player's own instance takes both, under the same game answers.

    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local P = ns.Player.Production.cast
    ns.Player.Set("cast.instant", true)
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-7", 1953)
    T.truthy(P.state.instant, "the player's instant lights")
    C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration, C_Spell.IsAutoRepeatSpell = saved[1], saved[2], saved[3]
    T.eq(table.concat(stub.errors, "\n"), "")
end)
