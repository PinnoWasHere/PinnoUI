local stub = require("stub")
local W = require("boss_world")
local Forever = require("target_world")

-- PenUltimate UI's boss frames (PenUltimateUI/UnitFrames/Boss.lua), retail only, on Daylight UI's real unit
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
    T.isnil(_G.PenUltimateUIBossFrame1)
end)

T.test("boss: on by default on retail, takes Daylight UI's five, off gives them back", function()
    local DUI, ns = W.load({ units = 2 })
    T.eq(ns.DEFAULTS.boss.enabled, true, "on by default")
    T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), false, "Daylight UI's steps aside")
    T.truthy(ns.Player.Boss.StoodIn())
    T.truthy(W.button(1):IsShown() and W.button(2):IsShown(), "each boss has a frame")
    T.falsy(W.button(3):IsShown(), "and an empty unit none")
    ns.Daylight.SetOwn("boss.enabled", false)
    stub.UnitWatch()
    T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), true, "the player's switch is back")
    for i = 1, 5 do T.falsy(W.button(i):IsShown(), "PenUltimate UI's " .. i .. " is gone") end
    noErrors()
end)

T.test("boss: a never-chosen profile picks up the new default; an explicit off from before stays off", function()
    local _, ns = W.load({ units = 1 })
    T.truthy(ns.IsOn("boss.enabled"), "a profile that never wrote the key reads the new default")
    T.truthy(ns.Player.Boss.StoodIn())

    local _, ns2 = W.load({ on = false, units = 1 })
    ns2.mod.db.boss.enabled = false
    ns2.Player.Boss.Apply()
    T.falsy(ns2.IsOn("boss.enabled"), "an explicit earlier off is not overridden")
    T.falsy(ns2.Player.Boss.StoodIn())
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

T.test("boss: the level the game hides is the skull, inside the name tag", function()
    local _, ns = W.load({ units = 2 })
    for i = 1, 2 do
        local rail = inst(ns, i).Frame().rail
        T.truthy(rail.skull and rail.skull:IsShown(), "the skull on " .. i)
        T.eq(rail.skull.icon, "skull")
        T.falsy(rail.level:IsShown(), "in the level's place")
        T.truthy(rail.skull:GetHeight() <= rail.frame:GetHeight() + 1e-6, "no taller than its tag")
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
    -- The fault line is off (alpha 0) in PenUltimate UI's own look everywhere; turn it on to see the cut.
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

-- A tester on retail with Daylight UI sent a picture of a boss frame that looked like Daylight
-- UI's own (a cogwheel-looking portrait badge and a plain layout), not Study 078's drawing. The
-- most likely cause: PenUltimate UI's stand-in cannot be taken while the fight is on (Daylight UI's own
-- switch is a protected setting), so a reload or a first login that lands mid-pull leaves
-- Daylight UI's own boss frame up for that whole fight. This proves the mechanism and its
-- recovery: nothing is taken in the fight, and the real frame comes up once it ends.

T.test("boss: on for the first time mid-fight (a reload during a pull) waits; nothing is taken until the fight ends", function()
    local DUI, ns = W.load({ on = false, units = 1, before = function() stub.combat = true end })
    T.truthy(ns.IsOn("boss.enabled"), "on by default; the fight is what holds the takeover back")
    T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), true, "nothing taken in the fight")
    T.falsy(ns.Player.Boss.StoodIn())
    T.isnil(W.button(1), "Daylight UI's own boss frame is still the one on screen")
    T.eq(ns.Player.Boss.Why(), "the change waits for the fight to end")
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), false, "taken at the fight's end")
    T.truthy(ns.Player.Boss.StoodIn())
    T.truthy(W.button(1):IsShown(), "PenUltimate UI's own boss frame takes over from the next pull on")
    T.deq(stub.errors or {}, {}, "no error")
end)

-- Daylight UI puts every override back at PLAYER_LOGOUT before anything saves, so its own boss
-- switch can read on again at any login, reconnects included, not only the very first time boss
-- frames turn on; a profile that simply has Daylight UI's own switch on looks the same. Boss.lua's
-- retake() checks again whenever a boss turns up or the fight ends and corrects it, out of combat.

T.test("boss: Daylight UI's own switch coming back on (a login race, or the profile itself) is corrected when a boss turns up", function()
    local DUI, ns = W.load({ units = 1 })
    T.truthy(ns.Player.Boss.StoodIn())
    -- Something put Daylight UI's own switch back on without touching PenUltimate UI's own hold: the
    -- login race this fix guards against, or the tester's profile simply having it on.
    DUI:GetModule("UnitFrames").db.boss.enabled = true
    T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), true, "set up: Daylight UI's own switch is back on")
    stub.FireEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
    T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), false, "a boss turning up corrects it, out of combat")
    noErrors()
end)

T.test("boss: the same slip stays Daylight UI's own through a fight, then corrects once it ends", function()
    local DUI, ns = W.load({ units = 1 })
    DUI:GetModule("UnitFrames").db.boss.enabled = true
    stub.EnterCombat()
    stub.FireEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
    T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), true,
        "mid-fight: Daylight UI's own boss frame stays up, nothing touches its secure buttons")
    stub.LeaveCombat()
    T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), false, "corrected once the fight ends")
    noErrors()
end)

T.test("boss: turned off after such a correction, Daylight UI's own stay for every later boss", function()
    local DUI, ns = W.load({ units = 1 })
    DUI:GetModule("UnitFrames").db.boss.enabled = true
    stub.FireEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
    T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), false, "fixture: corrected")
    ns.Daylight.SetOwn("boss.enabled", false)
    for _ = 1, 2 do
        stub.FireEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
        stub.EnterCombat()
        stub.LeaveCombat()
        T.eq(DUI.API.GetSetting("UnitFrames", "boss.enabled"), true, "Daylight UI's own")
        T.falsy(ns.Player.Boss.StoodIn())
    end
    noErrors()
end)

T.test("boss: first on, the frames hang from the top right corner Daylight UI's boss frames had, moved ones too", function()
    for _, spot in ipairs({ false, { 700, -60 } }) do
        local DUI, ns
        stub.pluginLoaded = function(p) p.DUI.DB.Positions()["unitframes.boss"] = spot or nil end
        DUI, ns = W.load()
        stub.pluginLoaded = nil
        local home, holder = ns.Player.Boss.Store().home, ns.Boss.Holder()
        local right, top = home.x + holder:GetWidth() / 2, home.y + holder:GetHeight() / 2
        local wantRight, wantTop = UIParent:GetWidth() / 2 - 240, 64
        if spot then
            local w, h = DaylightUIBossHolder:GetWidth(), DaylightUIBossHolder:GetHeight()
            wantRight, wantTop = spot[1] + w / 2, spot[2] + h / 2
        end
        T.near(right, wantRight, 1.5, "right")
        T.near(top, wantTop, 1.5, "top")
        noErrors()
    end
end)

T.test("boss: each frame fades on its own (Player.New's fade option), not a shared group", function()
    local _, ns = W.load({ units = 2 })
    local one, two = inst(ns, 1), inst(ns, 2)
    T.truthy(one.FadePaint, "the fade mechanism is wired")
    T.truthy(two.FadePaint, "every slot, not only the lead")
end)
