local stub = require("stub")
local W = require("raid_world")

-- Daylight UI's party pets, party targets and raid pets beside PenUltimate UI's Party and Raid, and the first spots of its Focus
-- target and Pet target (docs/tasks/group-pets.yaml). Daylight UI's own secure buttons and pet header run here.

-- The unit of a secure button, as the game reads it for the unit watch and a click (SecureTemplates.lua, SecureButton_GetUnit).
local function unitOf(f)
    local unit = f:GetAttribute("unit")
    if unit == nil and f:GetAttribute("useparent-unit") then unit = f:GetParent():GetAttribute("unit") end
    if type(unit) ~= "string" then return nil end
    return (unit .. (f:GetAttribute("unitsuffix") or "")):gsub("^([^%d]+)([%d]+)[pP][eE][tT]", "%1pet%2") .. ""
end

-- The game's unit watch, in a fight too.
local function watch()
    stub.inSecure = (stub.inSecure or 0) + 1
    for f in pairs(stub.unitWatchers) do
        if f.__unitWatch == true then
            local u = unitOf(f)
            f:SetShown(u ~= nil and UnitExists(u) == true)
        end
    end
    stub.inSecure = stub.inSecure - 1
end

local function settle()
    stub.RunTimers()
    stub.RunDrivers()
    watch()
end

local function clean() T.eq(table.concat(stub.errors, "\n"), "") end

local function npc(unit, name)
    stub.units[unit] = { name = name, guid = "Creature-" .. name, health = 300, maxHealth = 600, pct = 50, reaction = 5,
        powerType = 0, powerToken = "MANA", mana = 10, maxMana = 20 }
end

local PETS, TARGETS = { ["partyPet.enabled"] = true }, { ["partyTarget.enabled"] = true }
local BOTH = { ["partyPet.enabled"] = true, ["partyTarget.enabled"] = true }

local function set(DUI, values)
    for path, v in pairs(values) do DUI:Set("UnitFrames", path, v) end
    settle()
end

-- party1 has a pet out and a target. o.on false: PenUltimate UI's Party is off.
local function party(values, on)
    local DUI, ns, UF = W.Load({ on = false, party = on ~= false })
    stub.SetGroup(true, false, 3)
    npc("partypet1", "Sable")
    npc("party1target", "Ogre")
    set(DUI, values)
    return DUI, ns, UF
end

local function button(i) return _G["PenUltimateUIPartyHeaderUnit" .. i] end

local rect = require("anchor_box")
local function box(f) return rect(f, button(1)) end

local function whole(at)
    for _, k in ipairs({ "l", "r", "t", "b" }) do
        if math.abs(at[k] - math.floor(at[k] + 0.5)) > 0.01 then return false end
    end
    return true
end

T.test("party pets: a member's pet shows beside PenUltimate UI's tile and takes clicks for that pet", function()
    local _, _, UF = party(PETS)
    local b = button(1)
    local p = b.pet
    T.truthy(p and p:IsVisible(), "shown")
    T.eq(unitOf(p), "partypet1", "what a click reads")
    T.eq(p.unitToken, "partypet1", "what Daylight UI draws")
    T.eq(p.nameText:GetText(), "Sable")
    T.eq(p.ownerClass, UF.UF.ClassOf("party1"), "in its owner's class color")
    T.eq(p:GetAttribute("*type1") .. " " .. p:GetAttribute("*type2"), "target togglemenu")
    T.truthy(p:IsProtected())
    T.falsy(button(2).pet:IsShown(), "party2 has none out")
    T.isnil(b.ptarget, "targets are off")
    clean()
end)

T.test("party targets: who a member targets shows, and nothing is made while both are off", function()
    local DUI = party({})
    T.isnil(button(1).pet)
    T.isnil(button(1).ptarget)
    set(DUI, TARGETS)
    local p = button(1).ptarget
    T.truthy(p and p:IsVisible())
    T.eq(unitOf(p), "party1target")
    T.eq(p.nameText:GetText(), "Ogre")
    npc("party1target", "Boar")
    stub.FireEvent("UNIT_TARGET", "party1")
    T.eq(p.nameText:GetText(), "Boar")
    set(DUI, { ["partyTarget.enabled"] = false })
    T.falsy(p:IsShown(), "off again")
    clean()
end)

T.test("party pets and targets: each side stands clear of the tile, its portrait and cast strip, the target past the pet", function()
    local DUI, ns = party(BOTH)
    ns.Daylight.SetOwn("portraits.enabled", true)
    ns.Daylight.SetOwn("portraits.party", true)
    for _, portrait in ipairs({ "left", "right" }) do
        ns.Daylight.SetOwn("portraits.partySide", portrait)
        for _, side in ipairs({ "right", "left", "below", "above" }) do
            set(DUI, { ["partyPet.spot"] = side, ["partyTarget.spot"] = side })
            local at = portrait .. " " .. side
            local b = button(1)
            local tile, pet, target = box(b), box(b.pet), box(b.ptarget)
            T.truthy(whole(pet) and whole(target), at .. ": on whole px")
            local st = ns.Party.Look(ns.Party.Settings())
            local k = ns.Layout.PxPerUnit() * ns.Layout.Scale(b) / ns.Player.REF
            local reach = side == portrait and math.floor(st.portraitPast[side] * k) or 0
            if side == portrait then T.truthy(reach > 10, at .. ": a portrait there") end
            if side == "right" then
                T.truthy(pet.l >= tile.r + reach + 1 and target.l >= pet.r + 1, at)
            elseif side == "left" then
                T.truthy(pet.r <= tile.l - reach - 1 and target.r <= pet.l - 1, at)
            elseif side == "below" then
                T.truthy(pet.t <= tile.b - math.floor(st["cast.height"] * ns.Player.REF * k) and target.t <= pet.b - 1, at)
            else
                T.truthy(pet.b >= tile.t + 1 and target.b >= pet.t + 1, at)
            end
        end
    end
    clean()
end)

T.test("party pets: Daylight UI's nudge and size move and size them live, beside the body and under the rail", function()
    local DUI, ns = party(PETS)
    local p = button(1).pet
    local was, tile = box(p), box(button(1))
    T.truthy((was.t + was.b) / 2 < (tile.t + tile.b) / 2, "centered on the body, under the rail")
    set(DUI, { ["partyPet.x"] = 20, ["partyPet.y"] = 10, ["partyPet.width"] = 120 })
    local now, one = box(p), ns.Geometry.Px(p, 1)
    T.near(now.l - was.l, 20 / one, 1)
    T.near(now.t - was.t, 10 / one, 1)
    T.near(p:GetWidth(), 120, 2 * one)
    clean()
end)

T.test("party pets: the aura rows on their side start past them, and come back", function()
    local DUI, ns = party({})
    ns.Party.Set("buff.anchor", "tile")
    ns.Party.Set("buff.side", "right")
    settle()
    local function left() return box(ns.PlayerAuras.For(ns.Party.Tile(1).key).Set().buff).l end
    local was = left()
    set(DUI, BOTH)
    T.truthy(left() >= box(button(1).ptarget).r, "past the pet and the target")
    set(DUI, { ["partyPet.spot"] = "left", ["partyTarget.enabled"] = false })
    T.near(left(), was, 0.01, "nothing on that side")
    clean()
end)

T.test("party pets: a new order and a member who joins in a fight have their pet and target at once", function()
    local _, _, UF = party(BOTH)
    npc("partypet2", "Grimlix")
    npc("partypet3", "Cinder")
    stub.units.party3 = W.Member("Rell", "HUNTER", 70)
    npc("party3target", "Wolf")
    stub.EnterCombat()
    stub.blocked = {}
    W.Assign(button(1), "party2")
    W.Assign(button(2), "party1")
    W.Assign(button(3), "party3")
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    settle()
    T.eq(unitOf(button(1).pet) .. " " .. button(1).pet.nameText:GetText(), "partypet2 Grimlix", "sorted anew")
    T.eq(button(1).pet.ownerClass, UF.UF.ClassOf("party2"))
    T.truthy(button(3).pet:IsVisible() and button(3).ptarget:IsVisible(), "the new member's")
    T.eq(button(3).pet.nameText:GetText() .. " " .. button(3).ptarget.nameText:GetText(), "Cinder Wolf")
    stub.LeaveCombat()
    settle()
    clean()
end)

T.test("party pets: someone new on the same unit is drawn anew", function()
    local _, _, UF = party(PETS)
    stub.units.party1 = W.Member("Rell", "HUNTER", 70)
    npc("partypet1", "Ash")
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    settle()
    T.eq(button(1).pet.nameText:GetText(), "Ash")
    T.eq(button(1).pet.ownerClass, UF.UF.ClassOf("party1"))
    clean()
end)

T.test("party pets: switched on in a fight they come after it, and nothing protected runs in it", function()
    local DUI = party({})
    stub.EnterCombat()
    set(DUI, BOTH)
    T.isnil(button(1).pet)
    clean()
    stub.LeaveCombat()
    settle()
    T.truthy(button(1).pet:IsVisible() and button(1).ptarget:IsVisible())
    clean()
end)

T.test("party pets: a click-cast binding made later reaches the pets and targets", function()
    local _, _, UF = party(BOTH)
    _G.C_Spell.GetSpellName = function(id) return id == 139 and "Renew" or nil end
    UF.ClickCast.Bind("shift", "LeftButton", 139, "Renew")
    settle()
    for _, p in ipairs({ button(1).pet, button(1).ptarget }) do
        T.eq(p:GetAttribute("shift-type1"), "spell")
        T.eq(p:GetAttribute("shift-spell1"), "Renew")
    end
    clean()
end)

T.test("party pets: a pet fades with its member out of range", function()
    local DUI, ns = party(PETS)
    local p = button(1).pet
    T.near(stub.Plain(p:GetAlpha()), 1, 0.01)
    stub.units.party1.inRange = false
    ns.Party.Tile(1).Range()
    local dim = DUI:Get("UnitFrames", "range.alpha")
    T.near(stub.Plain(p:GetAlpha()), dim, 0.01)
    npc("partypet1", "Ash")
    stub.FireEvent("UNIT_PET", "party1")
    T.near(stub.Plain(p:GetAlpha()), dim, 0.01, "and stays so as another pet comes out")
    clean()
end)

T.test("party pets: your own tile has your target and never a pet", function()
    local _, ns = party(BOTH)
    npc("pet", "Mine")
    npc("target", "Boss")
    npc("playertarget", "Boss")
    ns.Party.Set("showPlayer", true)
    settle()
    local own = _G.PenUltimateUIPartySelf
    T.isnil(own.pet)
    T.truthy(own.ptarget:IsVisible())
    T.eq(own.ptarget.nameText:GetText(), "Boss")
    clean()
end)

T.test("party pets: with PenUltimate UI's Party off, Daylight UI's are its own, and PenUltimate UI's rest", function()
    local DUI, ns = party(BOTH)
    local p, q = button(1).pet, button(1).ptarget
    for _, path in ipairs({ "party.enabled", "enabled" }) do
        ns.Daylight.SetOwn(path, false)
        settle()
        T.falsy(p:IsShown() or q:IsShown() or p.watched or q.watched, path)
        T.eq(DUI:Get("UnitFrames", "party.enabled"), true)
        ns.Daylight.SetOwn(path, true)
        settle()
        T.truthy(p:IsVisible() and q:IsVisible(), path .. " on again")
        T.eq(button(1).pet, p, "the same buttons")
    end
    clean()
end)

T.test("pets: PenUltimate UI's stand-ins do not gray Daylight UI's rows for them, and the rest of those pages stays as it was", function()
    local DUI, ns = W.Load({ party = true })
    local function grayed(id, key)
        local page = DUI.Options.GetPage(id)
        for _, g in ipairs(page.groups) do
            for _, item in ipairs(g.items or {}) do
                if item.key == key then return DUI.Options.IsDisabled(page, item) end
            end
        end
        error(id .. " has no " .. key)
    end
    set(DUI, { ["partyPet.enabled"] = true, ["raid.pets.show"] = true })
    T.eq(grayed("UnitFrames.party", "partyPet.enabled"), false)
    T.eq(grayed("UnitFrames.party", "partyPet.spot"), false)
    T.eq(grayed("UnitFrames.party", "partyPetText.name"), false)
    T.eq(grayed("UnitFrames.raid", "raid.pets.show"), false)
    T.eq(grayed("UnitFrames.raid", "raid.pets.at"), false)
    T.eq(grayed("UnitFrames.party", "party.width"), true)
    set(DUI, { ["partyPet.enabled"] = false })
    T.eq(grayed("UnitFrames.party", "partyPet.spot"), true, "its own switch still grays it")
    for _, piece in ipairs({ "party", "raid" }) do
        ns.Daylight.SetOwn(piece .. ".enabled", false)
        DUI:Set("UnitFrames", piece .. ".enabled", false)
    end
    T.eq(grayed("UnitFrames.party", "partyPet.enabled"), true)
    T.eq(grayed("UnitFrames.raid", "raid.pets.show"), true)
end)

T.test("party pets: without Daylight UI's functions PenUltimate UI's Party still stands", function()
    local _, ns, UF = W.Load({ on = false })
    UF.PartyPets.Layout, UF.PartyTargets.Room, UF.RaidPets.Config = nil, nil, nil
    ns.Daylight.SetOwn("party.enabled", true)
    ns.Daylight.SetOwn("raid.enabled", true)
    settle()
    T.truthy(ns.Party.StoodIn() and ns.Raid.StoodIn())
    T.eq(#ns.Daylight.GroupPets.Rooms(), 0)
end)
