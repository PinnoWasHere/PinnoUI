local stub = require("stub")
local W = require("raid_world")

-- Daylight UI's raid pets beside PenUltimate UI's Raid, and the first spots of its Focus target and Pet target
-- (docs/tasks/group-pets.yaml). The block is Daylight UI's own, on the game's pet header (stub.PetHeaders).

local function settle()
    stub.RunTimers()
    stub.RunDrivers()
end

local function clean() T.eq(table.concat(stub.errors, "\n"), "") end

-- n raid members, those in pets with one out.
local function raid(n, pets)
    W.Raid(n)
    for i = 1, n do stub.units["raid" .. i].subgroup = math.ceil(i / 5) end
    for _, i in ipairs(pets) do
        stub.units["raidpet" .. i] = { name = "Pet" .. i, guid = "Pet-" .. i, health = 3, maxHealth = 6, reaction = 5 }
    end
    stub.SetGroup(true, true, n)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    settle()
end

local function load(on, values)
    local mod = stub.LoadPlugin
    stub.LoadPlugin = function(o)
        local before = o.before
        o.before = function()
            before()
            stub.PetHeaders()
        end
        return mod(o)
    end
    local ok, DUI, ns, UF = pcall(W.Load, { on = on })
    stub.LoadPlugin = mod
    assert(ok, DUI)
    if not (values and values["raid.pets.show"] == false) then DUI:Set("UnitFrames", "raid.pets.show", true) end
    for path, v in pairs(values or {}) do DUI:Set("UnitFrames", path, v) end
    settle()
    return DUI, ns, UF
end

local function tiles(UF)
    local out = {}
    for i = 1, 40 do
        local b = UF.RaidPets.header:GetAttribute("child" .. i)
        if b and b:IsVisible() and b:GetAttribute("unit") then out[#out + 1] = b end
    end
    return out
end

local rect = require("anchor_box")

-- The fake pet header takes no size of its own, so the block stands where its holder does.
local function box(ns, f) return rect(f, ns.Raid.Holder()) end

-- The right edge of the last group in use, from the grid.
local function lastEdge(ns, groups)
    local l = ns.Raid.Layout()
    groups = groups or math.ceil(GetNumGroupMembers() / 5)
    return (groups * l.w + (groups - 1) * l.across) / ns.Geometry.Px(ns.Raid.Holder(), 1)
end

T.test("raid pets: the raid's pets show beside PenUltimate UI's raid as tiles of its tiles' size", function()
    local DUI, ns, UF = load(true)
    raid(10, { 6, 7 })
    local list = tiles(UF)
    T.eq(#list, 2)
    T.eq(list[1]:GetAttribute("unit") .. " " .. list[2]:GetAttribute("unit"), "raidpet6 raidpet7")
    T.eq(list[1]:GetAttribute("*type1"), "target")
    local tile, holder, pet = rect(ns.Raid.Tile(1).Frame().frame, ns.Raid.Tile(1).Frame().frame), box(ns, ns.Raid.Holder()), box(ns, list[1])
    T.near(pet.r - pet.l, tile.r - tile.l, 2, "as wide as a tile")
    T.near(pet.t - pet.b, tile.t - tile.b, 2, "as tall")
    local block = box(ns, UF.RaidPets.holder)
    T.near(block.l - lastEdge(ns), 6 * ns.Layout.PxPerUnit() * ns.Layout.Scale(ns.Raid.Holder()) / ns.Player.REF, 2, "one gap right of the last group")
    T.near(block.t, holder.t, 1.5)
    DUI:Set("UnitFrames", "raid.pets.at", "left")
    DUI:Set("UnitFrames", "raid.pets.extraWidth", 20)
    settle()
    pet = box(ns, tiles(UF)[1])
    T.truthy(box(ns, UF.RaidPets.holder).r < holder.l, "left of it")
    T.near(pet.r - pet.l, tile.r - tile.l + 20 / ns.Geometry.Px(tiles(UF)[1], 1), 2, "wider by Daylight UI's extra")
    T.eq(DUI:Get("UnitFrames", "raid.enabled"), false, "Daylight UI's raid stays off")
    DUI:Set("UnitFrames", "raid.pets.show", false)
    settle()
    T.eq(#tiles(UF), 0, "switched off")
    clean()
end)

T.test("raid pets: they follow PenUltimate UI's tile size, growth and shown groups", function()
    local _, ns, UF = load(true)
    raid(10, { 1, 2, 7 })
    ns.Raid.Set("width", 120)
    ns.Raid.Set("direction", "rows")
    ns.Raid.Set("groups", 1)
    settle()
    local list = tiles(UF)
    T.eq(#list, 2, "group two is not shown")
    local tile, a, b = rect(ns.Raid.Tile(1).Frame().frame, ns.Raid.Tile(1).Frame().frame), box(ns, list[1]), box(ns, list[2])
    T.near(a.r - a.l, tile.r - tile.l, 2)
    T.near(a.t, b.t, 0.5, "in a row")
    T.truthy(b.l > a.r)
    clean()
end)

T.test("raid pets: a pet that comes out in a fight, a raid that grows past ten and one that ends", function()
    local _, ns, UF = load(true)
    raid(10, { 6 })
    stub.EnterCombat()
    stub.units.raidpet7 = { name = "Imp", guid = "Pet-7", health = 3, maxHealth = 6, reaction = 5 }
    stub.FireEvent("UNIT_PET", "raid7")
    settle()
    T.eq(#tiles(UF), 2)
    stub.LeaveCombat()
    settle()
    raid(20, { 6, 7, 15 })
    T.eq(#tiles(UF), 3)
    T.truthy(box(ns, UF.RaidPets.holder).l > lastEdge(ns), "still beside it")
    W.LeaveRaid()
    stub.SetGroup(false, false, 0)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    settle()
    T.eq(#tiles(UF), 0)
    clean()
end)

T.test("raid pets: a small raid with someone in a later group keeps that group clear, after a fight", function()
    local _, ns, UF = load(true)
    raid(10, { 6 })
    local real, moved = _G.GetRaidRosterInfo, false
    _G.GetRaidRosterInfo = function(i) return "Raider" .. i, 0, i == 10 and moved and 6 or math.ceil(i / 5) end
    stub.EnterCombat()
    moved = true
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    settle()
    T.truthy(box(ns, UF.RaidPets.holder).l < lastEdge(ns, 6), "not in the fight")
    stub.LeaveCombat()
    settle()
    T.truthy(box(ns, UF.RaidPets.holder).l > lastEdge(ns, 6))
    _G.GetRaidRosterInfo = real
    clean()
end)

T.test("raid pets: switched on in a raid they show at once", function()
    local DUI, _, UF = load(true, { ["raid.pets.show"] = false })
    raid(10, { 6 })
    T.eq(#tiles(UF), 0)
    DUI:Set("UnitFrames", "raid.pets.show", true)
    settle()
    T.eq(#tiles(UF), 1)
    clean()
end)

-- Everything Daylight UI's block is laid out by.
local function shape(UF)
    local h, holder = UF.RaidPets.header, UF.RaidPets.holder
    local out = {}
    for _, key in ipairs({ "unitWidth", "unitHeight", "point", "xOffset", "yOffset", "columnAnchorPoint", "columnSpacing", "unitsPerColumn",
        "maxColumns", "groupFilter", "showParty", "showRaid" }) do out[#out + 1] = key .. "=" .. tostring(h:GetAttribute(key)) end
    local point, rel, relPoint, x, y = holder:GetPoint(1)
    out[#out + 1] = table.concat({ point, rel == UF.Raid.holder and "Daylight UI's raid" or tostring(rel), relPoint, x, y }, " ")
    out[#out + 1] = tostring(h.__stateDriver and h.__stateDriver.visibility)
    return table.concat(out, "\n")
end

T.test("raid pets: with PenUltimate UI's Raid off again the block is Daylight UI's own to the last setting", function()
    local _, _, own = load(false)
    raid(10, { 6 })
    local want = shape(own)
    local _, ns, UF = load(true)
    raid(10, { 6 })
    T.truthy(shape(UF) ~= want)
    for _, path in ipairs({ "raid.enabled", "enabled" }) do
        ns.Daylight.SetOwn(path, false)
        settle()
        T.eq(shape(UF), want, path)
        T.eq(#tiles(UF), 1)
        ns.Daylight.SetOwn(path, true)
        settle()
    end
    clean()
end)

T.test("raid pets: PenUltimate UI's raid used in a party takes the party's pets along", function()
    local DUI, ns, UF = load(true)
    DUI:Set("UnitFrames", "party.enabled", false)
    DUI:Set("UnitFrames", "raid.showInParty", true)
    stub.units.partypet1 = { name = "Sable", guid = "Pet-S", health = 3, maxHealth = 6, reaction = 5 }
    stub.SetGroup(true, false, 3)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    settle()
    T.truthy(ns.Raid.Running())
    local list = tiles(UF)
    T.eq(#list, 1)
    T.eq(list[1]:GetAttribute("unit"), "partypet1")
    clean()
end)

T.test("raid pets: on a handle of their own they first stand by PenUltimate UI's raid, and a spot set by hand stays", function()
    local DUI, ns, UF = load(true, { ["raid.pets.at"] = "free" })
    raid(10, { 6 })
    T.truthy(box(ns, UF.RaidPets.holder).l > lastEdge(ns))
    DUI.DB.Positions()["unitframes.raidPets"] = { 300, 200 }
    DUI.Movers.Apply("unitframes.raidPets")
    ns.Raid.Set("width", 110)
    settle()
    local _, on, _, x, y = UF.RaidPets.holder:GetPoint(1)
    T.eq(on, UIParent)
    T.near(x, 300, 1)
    T.near(y, 200, 1)
    clean()
end)

-- == First spots ==

T.test("focus target and pet target: their first spot follows PenUltimate UI's Focus and Pet while those are on", function()
    for what, o in pairs({ focus = { "focustarget", "PenUltimateUIFocusFrame", "DaylightUIFrame_focus" },
        pet = { "pettarget", "PenUltimateUIPetFrame", "DaylightUIFrame_pet" } }) do
        local DUI, ns, UF = W.Load({ on = false })
        local f = UF.frames[o[1]]
        local function on() return (select(2, f:GetPoint(1))) end
        T.eq(on(), _G[o[3]], what)
        ns.Daylight.SetOwn(what .. ".enabled", true)
        settle()
        T.truthy(ns.Daylight.Holds(what))
        T.eq(on(), _G[o[2]], what .. " stood in")
        local _, _, _, x = f:GetPoint(1)
        T.eq(x > 0, what == "focus", "on Daylight UI's side")
        DUI.Movers.ApplyAll()
        T.eq(on(), _G[o[2]], "and at each layout")
        ns.Daylight.SetOwn(what .. ".enabled", false)
        settle()
        T.eq(on(), _G[o[3]], what .. " off again")
        clean()
    end
end)

T.test("focus target: a spot the player set stays, with PenUltimate UI's Focus on or off", function()
    local DUI, ns, UF = W.Load({ on = false })
    DUI.DB.Positions()["unitframes.focustarget"] = { 120, -80 }
    DUI.Movers.Apply("unitframes.focustarget")
    for _, on in ipairs({ true, false }) do
        ns.Daylight.SetOwn("focus.enabled", on)
        settle()
        T.eq(select(2, UF.frames.focustarget:GetPoint(1)), UIParent)
        local _, _, _, x, y = UF.frames.focustarget:GetPoint(1)
        T.near(x, 120, 1)
        T.near(y, -80, 1)
    end
    clean()
end)

T.test("focus target: PenUltimate UI's Focus switched on in a fight moves it after the fight", function()
    local _, ns, UF = W.Load({ on = false })
    stub.EnterCombat()
    ns.Daylight.SetOwn("focus.enabled", true)
    settle()
    T.eq(select(2, UF.frames.focustarget:GetPoint(1)), _G.DaylightUIFrame_focus)
    stub.LeaveCombat()
    settle()
    settle()
    T.eq(select(2, UF.frames.focustarget:GetPoint(1)), _G.PenUltimateUIFocusFrame)
    clean()
end)
