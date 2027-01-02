local stub = require("stub")
local W = require("carriers_world")

-- PenUltimate UI's PvP frames (PenUltimateUI/UnitFrames/Carriers.lua; docs/DECISIONS.md D31), on Daylight UI's real unit frames in a fake game.

local box = require("anchor_box")

local function inst(ns, i)
    local found
    ns.Carriers.Each(function(one, n) if n == i then found = one end end)
    return found
end

T.test("carriers: off as shipped, on takes Daylight UI's PvP frames, off gives them back", function()
    local DUI, ns = W.load({ on = false, units = 2 })
    T.eq(ns.DEFAULTS.arena.enabled, false, "ships off, as the focus does")
    T.eq(W.setting(DUI, "arena.enabled"), true, "Daylight UI's are on")
    T.isnil(W.button(1), "nothing is made while off")
    ns.Daylight.SetOwn("arena.enabled", true)
    stub.UnitWatch()
    T.eq(W.setting(DUI, "arena.enabled"), false, "Daylight UI's step aside")
    T.falsy(DaylightUIFrame_arena1:IsShown(), "and leave the screen")
    T.truthy(W.button(1):IsShown() and W.button(2):IsShown(), "each carrier has a frame")
    T.falsy(W.button(3):IsShown(), "and an empty unit none")
    ns.Daylight.SetOwn("arena.enabled", false)
    stub.UnitWatch()
    T.eq(W.setting(DUI, "arena.enabled"), true, "the player's switch is back")
    T.truthy(DaylightUIFrame_arena1:IsShown(), "and Daylight UI's frame with it")
    for i = 1, 3 do T.falsy(W.button(i):IsShown(), "PenUltimate UI's " .. i .. " is gone") end
end)

T.test("carriers: Daylight UI's off stays off, and its player turning it on again ends PenUltimate UI's", function()
    local DUI, ns = W.load({ units = 1, before = function() end })
    DUI:Set("UnitFrames", "arena.enabled", true)
    stub.UnitWatch()
    T.truthy(DaylightUIFrame_arena1:IsShown(), "theirs is back")
    for i = 1, 3 do T.falsy(W.button(i):IsShown(), "PenUltimate UI's " .. i .. " left") end
    T.falsy(ns.Player.Arena.StoodIn())
end)

T.test("carriers: clicks as Daylight UI's: left targets, right sets the focus, the portrait too, each on a fixed unit", function()
    local _, ns = W.load({ units = 3 })
    ns.Daylight.SetOwn("portraits.enabled", true)
    stub.RunTimers()
    for i = 1, 3 do
        local b, at = W.button(i), nil
        for _, kid in ipairs({ b:GetChildren() }) do if kid:GetAttribute("*type1") then at = kid end end
        T.truthy(at and at:IsShown(), "a click lands on portrait " .. i)
        for _, c in ipairs({ b, at }) do
            T.eq(c:GetAttribute("unit"), "arena" .. i)
            T.eq(c:GetAttribute("*type1"), "target")
            T.eq(c:GetAttribute("*type2"), "focus")
        end
    end
end)

T.test("carriers: the same class, name, level, percent and icons Daylight UI shows", function()
    local _, ns = W.load({ units = 2 })
    local one = inst(ns, 2)
    local f = one.Frame()
    T.eq(one.ClassToken(), "DRUID")
    T.eq(f.rail.name:GetText(), "Vivenna")
    T.eq(f.rail.level:GetText(), "60")
    T.truthy(f.power:IsShown(), "its power")
    for _, kind in ipairs({ "marker", "leader", "pvp" }) do T.truthy(one.icons.Of(kind), kind) end
    stub.units.arena2.raidTarget = 8
    stub.FireEvent("RAID_TARGET_UPDATE")
    stub.RunTimers()
    T.truthy(one.icons.Shows("marker"), "a raid marker")
end)

T.test("carriers: one who first turns up in a fight, and one who takes another's place, with no protected call", function()
    local _, ns = W.load({ units = 0 })
    stub.EnterCombat()
    local calls = {}
    for i = 1, 3 do
        for _, m in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "SetWidth", "SetHeight", "SetParent", "SetScale", "SetAttribute", "Show",
            "Hide", "SetFrameLevel" }) do
            local b = W.button(i)
            local old = b[m]
            b[m] = function(...)
                if not stub.watching then calls[#calls + 1] = i .. ":" .. m end
                return old(...)
            end
        end
    end
    local function come(i, unit)
        stub.units["arena" .. i] = unit
        stub.watching = true
        stub.UnitWatch()
        stub.watching = nil
        stub.FireEvent("ARENA_OPPONENT_UPDATE", "arena" .. i, "seen")
    end
    come(1, W.carrier(1))
    T.truthy(W.button(1):IsShown())
    T.eq(inst(ns, 1).Frame().rail.name:GetText(), "Dalinar")
    come(1, W.carrier(3))
    T.eq(inst(ns, 1).Frame().rail.name:GetText(), "Kelsier", "the new one's name")
    T.eq(table.concat(calls, " "), "", "nothing protected is touched")
    stub.LeaveCombat()
end)

T.test("carriers: a change made in a fight waits for its end", function()
    local DUI, ns = W.load({ units = 1, on = false })
    stub.EnterCombat()
    ns.Daylight.SetOwn("arena.enabled", true)
    T.isnil(W.button(1))
    stub.LeaveCombat()
    stub.RunTimers()
    stub.UnitWatch()
    T.truthy(W.button(1):IsShown() and W.button(2) and W.button(3), "all three are there after it")
    stub.EnterCombat()
    ns.Player.Arena.Set("w", 260 / ns.Player.REF)
    local was = W.button(2):GetWidth()
    stub.LeaveCombat()
    stub.RunTimers()
    T.truthy(W.button(2):GetWidth() > was, "every frame takes the width")
    T.near(W.button(1):GetWidth(), W.button(2):GetWidth(), 1e-6)
    T.eq(W.setting(DUI, "arena.enabled"), false)
end)

T.test("carriers: they start at Daylight UI's top right corner, and stack its way and its gap until the player picks", function()
    local DUI, ns = W.load({ units = 3 })
    local h, scale = PenUltimateUIArenaHolder, PenUltimateUIArenaHolder:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local home = ns.Player.Arena.Store().home
    T.near(home.x + h:GetWidth() * scale / 2, UIParent:GetWidth() / 2 - 240, 1, "right")
    T.near(home.y + h:GetHeight() * scale / 2, 160, 1, "top")

    -- From one frame to another in units.

    local function apart(from, a, to, b)
        local px = DUI.Pixel.Unit(h)
        return (box(W.button(from), h)[a] - box(W.button(to), h)[b]) * px
    end
    local function gap() return apart(1, "b", 2, "t") end
    T.near(gap(), 30, 1, "Daylight UI's gap")
    DUI:Set("UnitFrames", "arena.spacing", 50)
    T.near(gap(), 50, 1, "followed")
    ns.Player.Arena.Set("stack.gap", 10)
    T.near(gap(), 10, 1, "the player's own")
    DUI:Set("UnitFrames", "arena.spacing", 70)
    T.near(gap(), 10, 1, "wins")
    ns.Player.Arena.Set("stack.direction", "up")
    T.near(apart(2, "b", 1, "t"), 10, 1, "up")
    ns.Player.Arena.Set("stack.direction", "right")
    T.near(apart(2, "l", 1, "r"), 10, 1, "to the right")
    ns.Player.Arena.Set("stack.direction", "left")
    T.near(apart(1, "l", 2, "r"), 10, 1, "to the left")
end)

T.test("carriers: a setting reaches all three", function()
    local _, ns = W.load({ units = 3 })
    ns.Player.Arena.Set("rail.on", false)
    for i = 1, 3 do T.falsy(inst(ns, i).Frame().rail.frame:IsShown(), "no rail on " .. i) end
    ns.Player.Arena.Reset("rail.on")
    for i = 1, 3 do T.truthy(inst(ns, i).Frame().rail.frame:IsShown(), "the rail on " .. i) end
end)

T.test("carriers: secret values reach only the calls that take them", function()
    local S = stub.Secret
    local _, ns = W.load({ units = 0 })
    W.seen(1, W.carrier(1, { name = S("Dalinar"), class = S("WARRIOR"), health = S(400), maxHealth = S(1000), pct = S(40), power = S(30),
        maxPower = S(100), level = S(60), guid = S("Player-1-X"), raidTarget = S(8), reaction = S(2) }))
    T.truthy(W.button(1):IsShown())
    for _, e in ipairs({ "UNIT_HEALTH", "UNIT_POWER_FREQUENT", "UNIT_NAME_UPDATE", "UNIT_FACTION", "UNIT_FLAGS", "UNIT_LEVEL" }) do
        stub.FireEvent(e, "arena1")
    end
    stub.FireEvent("ARENA_OPPONENT_UPDATE", S("arena1"), S("seen"))
    stub.RunTimers()
    T.truthy(inst(ns, 1).ClassHidden(), "a hidden class is not guessed")
    T.deq(stub.errors or {}, {}, "no error")
end)

T.test("carriers: /dui test shows two in the live frames' places, and a carrier who comes takes his", function()
    local DUI, ns = W.load({ units = 0 })
    DUI.SetTestMode(true)
    stub.RunTimers()
    for i, key in ipairs({ "arena", "arena2" }) do
        local s = ns.UnitSamples.Sample(key)
        T.truthy(s, key .. " shows")
        local at, live = box(s.Frame().frame, W.button(i)), box(W.button(i), W.button(i))
        T.near(at.l, live.l, 0.6)
        T.near(at.t, live.t, 0.6)
        T.near(at.r, live.r, 0.6)
    end
    T.eq(ns.UnitSamples.Sample("arena2").Frame().rail.name:GetText():match("^%a+"), "Vivenna")

    -- The mover scales the holder, and the live buttons with it.

    PenUltimateUIArenaHolder:SetScale(1.5)
    DUI.SetTestMode(false)
    DUI.SetTestMode(true)
    stub.RunTimers()
    T.near(ns.UnitSamples.Sample("arena").Frame().frame:GetEffectiveScale(), W.button(1):GetEffectiveScale(), 1e-6, "their scale")
    W.seen(1, W.carrier(1))
    T.isnil(ns.UnitSamples.Sample("arena"), "the real one takes his frame")
    T.truthy(ns.UnitSamples.Sample("arena2"), "the other stays")
    DUI.SetTestMode(false)
    T.isnil(ns.UnitSamples.Sample("arena2"))
end)

T.test("carriers: the windows dress Daylight UI's frames only while they show", function()
    local DUI, ns = W.load({ units = 1, on = false })
    ns.Daylight.SetOwn("windows.enabled", true)
    stub.RunTimers()
    local s = DUI.Style.GetShell(DaylightUIFrame_arena1)
    T.truthy(ns.Shells.On(s), "dressed while PenUltimate UI's are off")
    ns.Daylight.SetOwn("arena.enabled", true)
    stub.RunTimers()
    T.falsy(ns.Shells.On(s), "left alone while they are on")
    ns.Daylight.SetOwn("arena.enabled", false)
    stub.RunTimers()
    T.truthy(ns.Shells.On(s), "dressed again")
end)
