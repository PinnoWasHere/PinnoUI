-- The icons of Daylight UI's unit frames on PenUltimate UI's (FrameIcons.lua; docs/tasks/frame-icons.yaml): what shows, when it goes,
-- where it stands, at the player's Daylight UI settings, and with the values the client hides.
local stub = require("stub")
local S = require("secondary_world")
local R = require("raid_world")
local Rects = require("parity")

local function of(I, kind) return I.icons.Of(kind) end
local function motion(DUI)
    stub.RunTimers()
    local d = DUI.Motion.Driver()
    if d then stub.RunOnUpdate(d, 5) end
end
local function shows(I, kind)
    local t = of(I, kind)
    return t:IsVisible() and stub.Plain(t:GetAlpha()) > 0
end

-- Whether I's icon kind wears the cut-out name, in the art's own colors.
local function wears(I, kind, name, what)
    local t = of(I, kind)
    T.eq(t:GetTexture():match("Icons\\(%a+)%-%d+%.tga$"), name, what or kind)
    local r, g, b = t:GetVertexColor()
    T.eq(r + g + b, 3, name .. ": untinted")
end
local function fire(DUI, ...)
    stub.FireEvent(...)
    motion(DUI)
end

-- The fake header anchors no button, so a tile whose places are compared gets one here.
local function stand(tile)
    local b = tile.opts.button
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -300)
end

-- Whether regions a and b overlap on screen by more than a hair.
local function meet(a, b)
    local rect = Rects.Solver()
    local p, q = rect(a), rect(b)

    -- The fake game gives every letter 7 units. A percent's are 0.56 of its size (Asap Condensed 700).

    if rawget(b, "__type") == "FontString" and stub.Text(b):find("%%$") then
        local _, size = b:GetFont()
        local w, at = #"100%" * 0.56 * size * b:GetEffectiveScale(), b:GetJustifyH()
        local l = at == "LEFT" and q[1] or at == "RIGHT" and q[2] - w or (q[1] + q[2] - w) / 2
        q = { l, l + w, q[3], q[4] }
    end
    return math.min(p[2], q[2]) - math.max(p[1], q[1]) > 0.01 and math.min(p[3], q[3]) - math.max(p[4], q[4]) > 0.01
end

T.test("frame icons: a party member shows what the game says, in the cut-out art", function()
    local DUI, ns = R.Load({ on = false, party = true })
    local tile, u = ns.Party.Tile(1), stub.units.party1
    for _, kind in ipairs(tile.icons.kinds) do T.falsy(shows(tile, kind), "nothing to say: " .. kind) end
    u.raidTarget, u.leader, u.role, u.pvp, u.faction, u.summon = 8, true, "TANK", true, "Horde", "Pending"
    for _, e in ipairs({ "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_ROLES_ASSIGNED", "INCOMING_SUMMON_CHANGED" }) do
        fire(DUI, e)
    end
    fire(DUI, "UNIT_FACTION", "party1")
    T.truthy(shows(tile, "marker"))
    T.eq(of(tile, "marker"):GetTexture(), DUI.MEDIA .. "markers.png", "the game's own marks")
    for kind, name in pairs({ leader = "Leader", role = "Tank", pvp = "PvPHorde", summon = "SummonWaiting" }) do
        T.truthy(shows(tile, kind), kind)
        wears(tile, kind, name)
    end
    T.falsy(shows(ns.Party.Tile(2), "marker"), "its own unit alone")
    u.leader = false
    stub.FireEvent("PARTY_LEADER_CHANGED")
    stub.RunTimers()
    T.falsy(tile.icons.Shows("leader"), "the crown goes")
    R.Clean()
end)

T.test("frame icons: the mark, crown, role and flag ease in and out, and never blink", function()
    stub.timeAnimations = true
    local DUI, ns = R.Load({ on = false, party = true })
    local tile, u = ns.Party.Tile(1), stub.units.party1
    local function pass()
        stub.Advance(1)
        stub.RunTimers()
    end
    local function all()
        for _, e in ipairs({ "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_ROLES_ASSIGNED" }) do stub.FireEvent(e) end
        stub.FireEvent("UNIT_FACTION", "party1")
        stub.RunTimersOnce()
    end
    u.raidTarget, u.leader, u.role, u.pvp, u.faction = 8, true, "TANK", true, "Alliance"
    all()
    for _, kind in ipairs({ "marker", "leader", "role", "pvp" }) do
        T.truthy(of(tile, kind):IsShown() and stub.AnimatedAlpha(of(tile, kind)) < 0.1, kind .. " starts clear")
    end
    pass()
    u.raidTarget, u.leader, u.role, u.pvp = nil, false, "NONE", false
    all()
    for _, kind in ipairs({ "marker", "leader", "role", "pvp" }) do
        T.truthy(of(tile, kind):IsShown(), kind .. " is still there as it goes")
    end
    pass()
    for _, kind in ipairs({ "marker", "leader", "role", "pvp" }) do T.falsy(of(tile, kind):IsShown(), kind .. " gone") end
    stub.timeAnimations = nil
    R.Clean()
end)

T.test("frame icons: ready check answers stay Daylight UI's time after the check, and no answer counts as not ready", function()
    local DUI, ns, UF = R.Load({ raid = 10 })
    local a, b = ns.Raid.Tile(2), ns.Raid.Tile(3)
    stub.units.raid2.ready, stub.units.raid3.ready = "waiting", "waiting"
    local after, hold = C_Timer.After, nil
    C_Timer.After = function(delay, fn)
        if delay > 1 then hold = math.max(hold or 0, delay) end
        return after(delay, fn)
    end
    stub.FireEvent("READY_CHECK", "Raider2", 30)
    stub.RunTimersOnce()
    wears(a, "ready", "Waiting")
    stub.units.raid2.ready = "ready"
    stub.FireEvent("READY_CHECK_CONFIRM", "raid2", true)
    stub.RunTimersOnce()
    wears(a, "ready", "Ready")
    stub.FireEvent("READY_CHECK_FINISHED")
    ns.Daylight.UnitIcons.Draw(b.icons.Host(), "ready")
    wears(b, "ready", "NotReady", "no answer")
    T.truthy(a.icons.Shows("ready"), "they stay")
    stub.RunTimers()
    motion(DUI)
    C_Timer.After = after
    T.truthy(hold > ns.Daylight.UnitIcons.Builder().READY_HOLD, "after Daylight UI forgets the check")
    T.falsy(shows(a, "ready"), "and go")
    T.falsy(shows(b, "ready"))
    R.Clean()
end)

T.test("frame icons: a rez turns from cast to offered on the dead member, and goes with life", function()
    local DUI, ns = R.Load({ raid = 10 })
    local tile, u = ns.Raid.Tile(4), stub.units.raid4
    u.dead, u.rez = true, true
    stub.FireEvent("UNIT_HEALTH", "raid4")
    fire(DUI, "INCOMING_RESURRECT_CHANGED")
    T.truthy(shows(tile, "rez"))
    T.eq(tile.icons.Host().rezStatus, "cast")
    wears(tile, "rez", "RezCast")
    u.rez = false
    stub.FireEvent("INCOMING_RESURRECT_CHANGED")
    stub.RunTimersOnce()
    T.eq(tile.icons.Host().rezStatus, "offer")
    wears(tile, "rez", "RezOffer")
    u.dead = false
    stub.FireEvent("UNIT_HEALTH", "raid4")
    T.isnil(tile.icons.Host().rezStatus, "at once, not as the offer runs out")
    motion(DUI)
    T.falsy(shows(tile, "rez"))
    R.Clean()
end)

T.test("frame icons: every value the client hides is passed on or left out, never read", function()
    local DUI, ns = R.Load({ raid = 10 })
    local tile, u = ns.Raid.Tile(2), stub.units.raid2
    u.raidTarget, u.leader, u.role, u.ready = stub.Secret(4), stub.Secret(true), stub.Secret("TANK"), stub.Secret("ready")
    for _, e in ipairs({ "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_ROLES_ASSIGNED", "READY_CHECK" }) do fire(DUI, e) end
    T.truthy(shows(tile, "marker"), "the client picks the mark itself")
    for _, kind in ipairs({ "leader", "role", "ready" }) do T.falsy(shows(tile, kind), kind) end
    fire(DUI, "UNIT_FACTION", stub.Secret("raid2"))
    R.Clean()
end)

T.test("frame icons: the player's Daylight UI settings, live, while its own frames stay off", function()
    local DUI, ns = R.Load({ raid = 10 })
    local tile = ns.Raid.Tile(2)
    stub.units.raid2.role = "DAMAGER"
    fire(DUI, "PLAYER_ROLES_ASSIGNED")
    T.truthy(shows(tile, "role"))
    T.eq(ns.Daylight.Setting("UnitFrames", "raid.enabled"), false, "stood in for")
    local D = ns.Daylight
    for _, path in ipairs({ "raid.showRole", "raid.roleHideDamage", "party.readySize", "focus.showLevel", "target.markerSize" }) do
        T.falsy(D.SettingInfo("UnitFrames", path).disabled, path .. " rests")
    end

    -- Daylight UI's two "Show" rows save the opposite.

    T.truthy(D.SetSetting("UnitFrames", "raid.roleHideDamage", false))
    T.falsy(shows(tile, "role"), "no damage role")
    T.truthy(D.SetSetting("UnitFrames", "raid.roleHideDamage", true))
    T.truthy(D.SetSetting("UnitFrames", "raid.roleSize", 20))
    T.eq(of(tile, "role"):GetWidth(), 20)
    T.truthy(D.SetSetting("UnitFrames", "raid.roleHideInCombat", false))
    T.truthy(shows(tile, "role"), "out of a fight")
    stub.EnterCombat()
    motion(DUI)
    T.falsy(shows(tile, "role"), "hidden in a fight")
    stub.LeaveCombat()
    motion(DUI)
    T.truthy(shows(tile, "role"))
    T.truthy(D.ResetSetting("UnitFrames", "raid.roleSize"))
    T.eq(of(tile, "role"):GetWidth(), 11)

    -- A spot the player picks is Daylight UI's own, and a nudge moves it.

    stand(tile)
    D.SetSetting("UnitFrames", "raid.rolePos", "topleft")
    local rect = Rects.Solver()
    local was = rect(of(tile, "role"))
    T.truthy(was[1] - rect(tile.Frame().frame)[1] < 2 and rect(tile.Frame().frame)[3] - was[3] < 2, "in the corner")
    D.SetSetting("UnitFrames", "raid.roleX", 7)
    T.near(Rects.Solver()(of(tile, "role"))[1] - was[1], 7 * tile.Frame().frame:GetEffectiveScale(), 0.01)
    R.Clean()
end)

T.test("frame icons: Raid 20 takes Raid 10's settings until it has its own", function()
    local DUI, ns = R.Load({ raid = 20 })
    stub.inGroup, stub.inRaid, stub.groupSize = true, true, 20
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    local tile = ns.Raid.Tile(2)
    DUI:Set("UnitFrames", "raid.markerSize", 9)
    T.eq(of(tile, "marker"):GetWidth(), 9)
    DUI:Set("UnitFrames", "raid20.follow", false)
    DUI:Set("UnitFrames", "raid20.markerSize", 17)
    T.eq(of(tile, "marker"):GetWidth(), 17)
    DUI:Set("UnitFrames", "raid.markerSize", 12)
    T.eq(of(tile, "marker"):GetWidth(), 17, "its own")
    stub.inGroup, stub.inRaid, stub.groupSize = nil, nil, nil
    R.Clean()
end)

T.test("frame icons: at Daylight UI's defaults no icon covers a member's texts or dispel cue", function()
    local DUI, ns = R.Load({ raid = 10, party = true })
    local tile, u = ns.Raid.Tile(2), stub.units.raid2
    stand(tile)
    u.raidTarget, u.leader, u.role, u.summon, u.ready, u.rez = 8, true, "HEALER", "Pending", "ready", true
    for _, lean in ipairs({ "top", "bottom" }) do
        ns.Raid.Set("lean", lean, 10)
        for _, e in ipairs({ "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_ROLES_ASSIGNED", "READY_CHECK", "INCOMING_SUMMON_CHANGED",
            "INCOMING_RESURRECT_CHANGED" }) do fire(DUI, e) end
        local f = tile.Frame()
        local set = ns.PlayerAuras.For(tile.key, "raid2", "party").Set()
        for _, kind in ipairs(tile.icons.kinds) do
            T.truthy(shows(tile, kind), kind)
            T.falsy(meet(of(tile, kind), f.text.name), lean .. ": " .. kind .. " over the name")
            T.falsy(meet(of(tile, kind), f.text.percent), lean .. ": " .. kind .. " over the percent")
            T.falsy(meet(of(tile, kind), set.dispel.square), lean .. ": " .. kind .. " over the dispel cue")
        end
    end
    R.Clean()

    DUI, ns = R.Load({ on = false, party = true })
    tile, u = ns.Party.Tile(1), stub.units.party1
    stand(tile)
    u.raidTarget, u.leader, u.role, u.pvp, u.summon, u.ready, u.rez = 8, true, "HEALER", true, "Pending", "ready", true
    for _, from in ipairs({ "right", "left" }) do
        ns.Party.Set("fillFrom", from)
        stub.FireEvent("READY_CHECK")
        fire(DUI, "GROUP_ROSTER_UPDATE")
        local f = tile.Frame()
        local set = ns.PlayerAuras.For(tile.key, "party1", "party").Set()
        for _, kind in ipairs(tile.icons.kinds) do
            T.truthy(shows(tile, kind), kind)
            for name, region in pairs({ name = f.rail.name, level = f.rail.level, percent = f.text.percent, dispel = set.dispel.square }) do
                T.falsy(meet(of(tile, kind), region), "party, fill from " .. from .. ": " .. kind .. " over the " .. name)
            end
        end
    end
    R.Clean()
end)

T.test("frame icons: on the rail they widen it after the name, and give the room back", function()
    local DUI, ns = R.Load({ on = false, party = true })
    local tile, u = ns.Party.Tile(1), stub.units.party1
    local rail = tile.Frame().rail.frame
    stand(tile)
    u.name = "Marshalbriscol"
    fire(DUI, "UNIT_NAME_UPDATE", "party1")
    local wide = rail:GetWidth()
    u.raidTarget = 3
    fire(DUI, "RAID_TARGET_UPDATE")
    T.truthy(rail:GetWidth() > wide + 10, "room for the mark")
    local rect = Rects.Solver()
    local t, r = rect(of(tile, "marker")), rect(rail)
    T.truthy(t[1] >= r[1] and t[2] <= r[2] and t[4] >= r[4] and t[3] <= r[3], "inside the rail")
    u.raidTarget = nil
    fire(DUI, "RAID_TARGET_UPDATE")
    T.eq(rail:GetWidth(), wide)
    R.Clean()
end)

T.test("frame icons: with a portrait the crown, role and flag ride on it, the mark stays with the name", function()
    local DUI, ns = R.Load({ on = false, party = true })
    ns.Daylight.SetOwn("portraits.enabled", true)
    local tile, u = ns.Party.Tile(1), stub.units.party1
    u.raidTarget, u.leader, u.role, u.pvp = 8, true, "HEALER", true
    fire(DUI, "UNIT_FACTION", "party1")
    fire(DUI, "GROUP_ROSTER_UPDATE")
    local box = tile.PortraitSpot().box
    for _, kind in ipairs({ "leader", "role", "pvp" }) do
        T.eq(select(2, of(tile, kind):GetPoint(1)), box, kind)
    end
    T.eq(select(2, of(tile, "marker"):GetPoint(1)), tile.Frame().rail.frame)

    -- A member with no portrait to show, on the same button.

    ns.Daylight.SetOwn("portraits.fallback", "hide")
    u.isPlayer = false
    fire(DUI, "GROUP_ROSTER_UPDATE")
    T.isnil(tile.PortraitSpot())
    T.eq(select(2, of(tile, "leader"):GetPoint(1)), tile.Frame().rail.frame, "on the rail with the portrait away")
    u.isPlayer = true
    fire(DUI, "GROUP_ROSTER_UPDATE")
    T.eq(select(2, of(tile, "leader"):GetPoint(1)), box, "and back")
    ns.Daylight.SetOwn("portraits.enabled", false)
    T.eq(select(2, of(tile, "leader"):GetPoint(1)), tile.Frame().rail.frame, "back on the rail")
    R.Clean()
end)

T.test("frame icons: the target's mark and the focus's mark, crown, flag and level", function()
    local DUI, ns = S.load({ on = "focus", target = { name = "Hogger", isPlayer = false, level = 11, health = 5, maxHealth = 9, pct = 50, power = 1,
        maxPower = 2, powerType = 0, powerToken = "MANA", raidTarget = stub.Secret(7) }, focus = { name = "Gnasher", isPlayer = true, class = "MAGE", level = 60, health = 500, maxHealth = 1000,
        pct = 50, power = 1, maxPower = 2, powerType = 0, powerToken = "MANA", raidTarget = 4, leader = true, pvp = true, faction = "Alliance" } })
    motion(DUI)
    local I = ns.Player.Focus
    for _, kind in ipairs({ "marker", "leader", "pvp" }) do T.truthy(shows(I, kind), kind) end
    local f = I.Frame()
    T.eq(stub.Text(f.rail.level), "60")
    for _, kind in ipairs(I.icons.kinds) do
        T.falsy(meet(of(I, kind), f.rail.name), kind .. " over the name")
        T.falsy(meet(of(I, kind), f.text.percent), kind .. " over the percent")
    end
    T.falsy(meet(f.rail.level, f.rail.name), "the level clear of the name")
    local x = select(4, f.rail.name:GetPoint(1))
    T.truthy(ns.Daylight.SetSetting("UnitFrames", "focus.showLevel", false))
    T.eq(stub.Plain(f.rail.level:GetAlpha()) == 0 or not f.rail.level:IsShown(), true, "Daylight UI's switch")
    T.truthy(select(4, f.rail.name:GetPoint(1)) < x, "the name takes its place")
    ns.Daylight.SetSetting("UnitFrames", "focus.showLevel", true)
    stub.units.focus.raidTarget = nil
    fire(DUI, "RAID_TARGET_UPDATE")
    T.falsy(shows(I, "marker"))
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    fire(DUI, "PLAYER_TARGET_CHANGED")
    T.truthy(shows(ns.Player.Target, "marker"), "a hidden mark on the target")
end)

T.test("frame icons: each page's Icons section holds every setting its frame draws from, once", function()
    local _, ns = R.Load({ on = false })
    for name in pairs(ns.FrameIcons.KINDS) do
        local seen, want = {}, {}
        local real = ns.Workspace.Consumed
        ns.Workspace.Consumed = function(scope, path)
            local key = type(path) == "function" and path() or path
            seen[#seen + 1] = scope .. " " .. key:match("%.(.+)$")
        end
        ns.WorkspaceIcons.Rows(name, name == "raid" and function() return "raid" end or nil)
        ns.Workspace.Consumed = real
        for _, key in ipairs(ns.FrameIcons.Keys(name)) do want[#want + 1] = "UnitFrames " .. key end
        if name == "focus" or name == "arena" then
            for _, key in ipairs({ "showLevel", "levelTextSize", "levelColor", "levelCustom" }) do want[#want + 1] = "UnitFrames " .. key end
        end
        table.sort(seen)
        table.sort(want)
        T.eq(table.concat(seen, "\n"), table.concat(want, "\n"), name)
    end
end)

T.test("frame icons: nothing draws and nothing errors without Daylight UI's builder", function()
    local _, ns = R.Load({ on = false, party = true })
    ns.Daylight.UnitIcons.Builder = function() return nil end
    ns.Daylight.SetOwn("raid.enabled", true)
    R.Raid(10)
    stub.FireEvent("RAID_TARGET_UPDATE")
    stub.RunTimers()
    T.isnil(ns.Raid.Tile(2).icons.Of("marker"))
    R.Clean()
end)

T.test("frame icons: a rez offered to a dead member stays his when the roster moves another dead one to his place", function()
    local _, ns = require("raid_world").Load({ raid = 10 })
    local tile, u = ns.Raid.Tile(4), stub.units.raid4
    u.dead, u.rez = true, true
    stub.FireEvent("UNIT_HEALTH", "raid4")
    stub.FireEvent("INCOMING_RESURRECT_CHANGED")
    stub.RunTimersOnce()
    u.rez = false
    stub.FireEvent("INCOMING_RESURRECT_CHANGED")
    stub.RunTimersOnce()
    T.eq(tile.icons.Host().rezStatus, "offer")
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.RunTimersOnce()
    T.eq(tile.icons.Host().rezStatus, "offer", "the same member keeps it")
    local new = {}
    for k, v in pairs(stub.units.raid5) do new[k] = v end
    new.dead, new.rez, new.name, new.guid = true, false, "Someoneelse", "Player-zz"
    stub.units.raid4 = new
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.RunTimersOnce()
    T.eq(tile.icons.Host().rezStatus, nil, "the other has none")
end)
