local stub = require("stub")

-- The production target frame's test world (docs/tasks/p1-target.yaml): PenUltimate UI on Daylight
-- UI's unit frames after login, at 5120 x 1440 and UI scale 0.64, a Mage player and a target.
-- o.on turns target.enabled on and applies it; o.target is the target's unit table (nil: none).

local function mob(o)
    o = o or {}
    return { name = o.name or "Dark Iron Sapper", class = "WARRIOR", isPlayer = false, health = o.health or 64,
        maxHealth = o.maxHealth or 100, pct = o.pct or 64, power = o.power or 30, maxPower = 100, powerType = 1,
        powerToken = "RAGE", level = o.level or 58, reaction = o.reaction or 2, tapped = o.tapped,
        classification = o.classification or "normal", guid = o.guid or "Creature-0-1-1-1-1-0000SAPPER",
        dead = o.dead, inRange = o.inRange, spellRange = o.spellRange, boss = o.boss }
end

local function ally(o)
    o = o or {}
    return { name = o.name or "Briscol", class = o.class or "SHAMAN", isPlayer = true, health = 800, maxHealth = 1000,
        pct = 80, mana = 400, maxMana = 500, powerType = 0, powerToken = "MANA", level = o.level or 60, reaction = 5,
        offline = o.offline, ghost = o.ghost, dead = o.dead, guid = o.guid or "Player-1-0000ALLY" }
end

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", level = 60,
            guid = "Player-1-0000TEST" }, target = o.target })
        stub.SetScreen(5120, 1440, 0.64)
        if o.before then o.before() end
    end })
    if o.on ~= false then
        ns.mod.db.target.enabled = true
        ns.Player.Target.Apply()
    end
    return DUI, ns
end

local function setting(DUI, path) return DUI.API.GetSetting("UnitFrames", path) end

-- A new target (nil: none): the game's unit watch and the target event.
local function retarget(unit)
    stub.units.target = unit
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    stub.UnitWatch()
end

return { mob = mob, ally = ally, load = load, setting = setting, retarget = retarget }
