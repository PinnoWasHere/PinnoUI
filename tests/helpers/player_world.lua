local stub = require("stub")

-- The player frame's test world, shared by test_player.lua and test_player_appearance.lua.

local function player(o)
    o = o or {}
    return { name = o.name or "Pinno", class = o.class or "MAGE", isPlayer = true, health = o.health or 620,
        maxHealth = o.maxHealth or 1000, pct = o.pct or 62, mana = o.mana or 300, maxMana = o.maxMana or 500,
        power = o.power, maxPower = o.maxPower, powerType = o.powerType or 0, powerToken = o.powerToken or "MANA",
        dead = o.dead, ghost = o.ghost, feign = o.feign, offline = o.offline, guid = "Player-1-0000TEST",
        leader = o.leader, pvp = o.pvp, level = o.level or 60 }
end

-- PenUltimate UI on Daylight UI's unit frames after login, at 5120 x 1440 and UI scale 0.64. o.on
-- turns the player module on (the Developer Studio's switch) and applies it. These tests hold
-- the Porcelain body as built before V2 became the default (owner, 2026-12-12), so each selects
-- architecture = "porcelain" (o.bare: none, for a test of first adoption, whose store must
-- be made by the Apply); the V2 body's tests are in test_player_v2.lua.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, 0.64)
        if o.before then o.before() end
    end })
    if not o.bare then ns.Player.Set("architecture", "porcelain") end
    if o.on ~= false then
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
    end
    return DUI, ns
end

local function setting(DUI, path) return DUI.API.GetSetting("UnitFrames", path) end

local function shown(ns)
    local f = ns.Player.Frame()
    return f ~= nil and f.frame:IsShown()
end

return { player = player, load = load, setting = setting, shown = shown }
