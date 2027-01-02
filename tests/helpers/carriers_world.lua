local stub = require("stub")
local W = require("target_world")

-- The PvP frames' test world (PenUltimateUI/UnitFrames/Carriers.lua): the Target's world with enemy players on arena1 to arena3. o.units: how
-- many are there at login (0); o.on: false leaves PenUltimate UI's off.

local NAMES = { { "Dalinar", "WARRIOR", 1, "RAGE" }, { "Vivenna", "DRUID", 0, "MANA" }, { "Kelsier", "ROGUE", 3, "ENERGY" } }

local function carrier(i, o)
    local n = NAMES[i]
    local u = { name = n[1], class = n[2], isPlayer = true, enemy = true, health = 400 + 100 * i, maxHealth = 1000, pct = 40 + 10 * i,
        power = 30, maxPower = 100, powerType = n[3], powerToken = n[4], level = 60, reaction = 2, guid = "Player-1-0000ARENA" .. i }
    for k, v in pairs(o or {}) do u[k] = v end
    return u
end

-- Carrier i turns up, or is gone (unit nil), as the game tells of it.
local function seen(i, unit)
    stub.units["arena" .. i] = unit
    stub.UnitWatch()
    stub.FireEvent("ARENA_OPPONENT_UPDATE", "arena" .. i, unit and "seen" or "cleared")
end

local function load(o)
    o = o or {}
    local DUI, ns = W.load({ on = false, before = function()
        for i = 1, o.units or 0 do stub.units["arena" .. i] = carrier(i) end
        if o.before then o.before() end
    end })
    if o.on ~= false then
        ns.Daylight.SetOwn("arena.enabled", true)
        stub.UnitWatch()
        stub.RunTimers()
    end
    return DUI, ns
end

local function button(i) return _G["PenUltimateUIArenaFrame" .. i] end

return { load = load, carrier = carrier, seen = seen, button = button, setting = W.setting }
