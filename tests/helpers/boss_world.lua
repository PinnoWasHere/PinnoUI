local stub = require("stub")
local RW = require("retailworld")

-- The boss frames' test world (PenUltimateUI/UnitFrames/Boss.lua): Daylight UI's fake retail game with a
-- paladin player and up to five world bosses on boss1 to boss5. o.units: how many are there at
-- login (0); o.on: false leaves PenUltimate UI's off; o.class: the player's class ("PALADIN").

local function boss(i, o)
    o = o or {}
    local u = { name = o.name or ("Boss " .. i), isPlayer = false, classification = "worldboss",
        health = o.health or 72, maxHealth = o.maxHealth or 100, power = o.power or 60, maxPower = 100,
        powerType = o.powerType or 0, powerToken = o.powerToken or "MANA", level = -1, reaction = 2,
        guid = o.guid or ("Creature-0-1-1-1-1-0000BOSS" .. i) }
    for k, v in pairs(o) do u[k] = v end
    return u
end

-- Boss i turns up, or is gone (unit nil), as the game tells of it (Boss.lua's watch).
local function seen(i, unit)
    stub.units["boss" .. i] = unit
    stub.watching = true
    stub.UnitWatch()
    stub.watching = nil
    stub.FireEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
end

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, game = "retail", before = function()
        RW.Player({ class = o.class or "PALADIN" })
        for i = 1, o.units or 0 do stub.units["boss" .. i] = boss(i) end
        stub.SetScreen(5120, 1440, 0.64)
        if o.before then o.before() end
    end })
    if o.on ~= false then
        ns.Daylight.SetOwn("boss.enabled", true)
        stub.UnitWatch()
        stub.RunTimers()
    end
    return DUI, ns
end

local function button(i) return _G["PenUltimateUIBossFrame" .. i] end

return { load = load, boss = boss, seen = seen, button = button }
