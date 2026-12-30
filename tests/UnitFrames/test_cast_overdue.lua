local stub = require("stub")
local W = require("party_world")
local target = require("target_world")
require("former_look").Use()

-- A cast whose end the game never tells of: a unit gone out of range, or a spell with no stop event. The query keeps naming the cast,
-- as the client does for a unit it no longer hears.

local function load(unit)
    local DUI, ns = W.Load()
    ns.API.MotionOn = function() return false end   -- each bar comes and goes at once
    if unit == "party1" then return ns.Party.Tile(1).cast, ns, DUI end
    stub.units[unit] = unit == "player" and stub.units.player or target.mob()
    local inst = unit == "player" and ns.Player.Production or unit == "focus" and ns.Player.Focus or ns.Player.Target
    ns.mod.db[unit].enabled = true
    inst.Apply()
    return inst.cast, ns, DUI, inst
end

-- A cast or channel of secs on unit from now, its times hidden when hide.
local function set(unit, name, secs, channel, hide)
    local u, now = stub.units[unit], GetTime()
    local d = C_DurationUtil.CreateDuration()
    local from, to = now, now + secs
    d:SetTimeSpan(hide and stub.Secret(from) or from, hide and stub.Secret(to) or to)
    u.cast, u.channel = nil, nil
    u[channel and "channel" or "cast"] = { name = name, spellID = channel and 1949 or 116, duration = d,
        from = hide and stub.Secret(from * 1000) or from * 1000, to = hide and stub.Secret(to * 1000) or to * 1000 }
end

local function start(unit, name, secs, channel, hide)
    set(unit, name, secs, channel, hide)
    stub.FireEvent(channel and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", unit, name, channel and 1949 or 116)
end

local function pass(secs)
    stub.Advance(secs)
    stub.RunTimers()
end

local function gone(c, why)
    T.falsy(c.state.active, why .. ": no cast")
    T.falsy(c.holder:IsShown(), why .. ": hidden")
    T.eq(c.state.duration, nil, why .. ": no time left counting")
end

for _, unit in ipairs({ "party1", "player", "target", "focus" }) do
    local prefix = "cast overdue " .. unit .. ": "

    T.test(prefix .. "a cast and a channel with no end event close once their time is up, and stay closed", function()
        local c = load(unit)
        for _, channel in ipairs({ false, true }) do
            start(unit, channel and "Hellfire" or "Fire Shield", 3, channel)
            pass(2.9)
            T.truthy(c.state.active and c.holder:IsShown(), "runs to its end")
            pass(0.3)
            T.truthy(c.state.active, "a moment for a late end event")
            pass(0.5)
            gone(c, "overdue")
            c.Refresh()
            gone(c, "asked again")
        end
        start(unit, "Frostbolt", 2)
        T.truthy(c.state.active and c.holder:IsShown(), "the next cast shows")
        W.Clean()
    end)

    T.test(prefix .. "a cast with no length closes", function()
        local c = load(unit)
        start(unit, "Fire Shield", 0)
        pass(0.6)
        gone(c, "no length")
        W.Clean()
    end)

    T.test(prefix .. "with its times hidden the client's own timer closes it", function()
        local c = load(unit)
        stub.EnterCombat()
        start(unit, "Fire Shield", 3, false, true)
        pass(3.6)
        T.truthy(c.state.active, "nothing is read off a hidden time")
        T.eq(c.finish.__duration ~= nil, true, "the client has the time")
        c.finish:GetScript("OnCooldownDone")(c.finish)
        T.truthy(c.state.active, "a moment for a late end event")
        pass(0.6)
        gone(c, "overdue")
        start(unit, "Frostbolt", 2, false, true)
        T.truthy(c.state.active, "the next cast shows")
        stub.LeaveCombat()
        T.eq(stub.lockErrors, 0)
        W.Clean()
    end)

    T.test(prefix .. "a delayed cast runs to its new end, told of the delay or not", function()
        local c = load(unit)
        start(unit, "Frostbolt", 3)
        pass(2)
        set(unit, "Frostbolt", 2)
        stub.FireEvent("UNIT_SPELLCAST_DELAYED", unit, "Frostbolt", 116)
        pass(1.7)
        T.truthy(c.state.active and c.holder:IsShown(), "past the first end")
        set(unit, "Frostbolt", 1.5)
        pass(1)
        T.truthy(c.state.active and c.holder:IsShown(), "a delay with no event is read at the end")
        pass(1.1)
        gone(c, "at its new end")
        W.Clean()
    end)

    T.test(prefix .. "a success a moment after the end still shows the cast completed", function()
        local c = load(unit)
        start(unit, "Frostbolt", 3)
        pass(3.2)
        stub.units[unit].cast = nil
        stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", unit, "Frostbolt", 116)
        T.eq(c.state.outcome, "completed")
        pass(1)
        gone(c, "after its hold")
        W.Clean()
    end)
end

-- CooldownFrameTemplate has setAllPoints: with no parent the frame hangs on the bare screen, and the client refuses to join that to
-- UIParent's anchors.
T.test("cast overdue: a cast with its times hidden shows its bar where the client keeps anchor families apart", function()
    local make = CreateFrame
    _G.CreateFrame = function(kind, name, parent, template, ...)
        local f = make(kind, name, parent, template, ...)
        if not parent and template == "CooldownFrameTemplate" then
            local clear, place, loose = f.ClearAllPoints, f.SetPoint, false
            f.ClearAllPoints = function(self) loose = true; return clear(self) end
            f.SetPoint = function(self, ...)
                if not loose then
                    error("Action[SetPoint] failed because[SetPoint would result in anchor family connection]: attempted from: Cooldown:SetPoint.", 2)
                end
                return place(self, ...)
            end
        end
        return f
    end
    local ok, why = pcall(function()
        for _, unit in ipairs({ "party1", "player", "target", "focus" }) do
            local c = load(unit)
            stub.EnterCombat()
            start(unit, "Fire Shield", 3, false, true)
            T.truthy(c.state.active and c.holder:IsShown(), unit .. ": the bar shows")
            stub.LeaveCombat()
            W.Clean()
        end
    end)
    _G.CreateFrame = make
    if not ok then error(why, 0) end
end)

T.test("cast overdue: clearing the client's timer does not close the cast that follows", function()
    local c = load("target")
    stub.EnterCombat()
    start("target", "Fire Shield", 3, false, true)
    local f = c.finish
    local clear = f.Clear
    f.Clear = function(self) clear(self); self:GetScript("OnCooldownDone")(self) end
    start("target", "Frostbolt", 3, false, true)
    pass(1)
    T.truthy(c.state.active and c.holder:IsShown(), "the new cast runs on")
    stub.LeaveCombat()
    W.Clean()
end)

T.test("cast overdue: a success with no stop after it does not bring the cast back", function()
    local c = load("party1")
    start("party1", "Frostbolt", 3)
    pass(3.1)
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "Frostbolt", 116)
    T.eq(c.state.outcome, "completed")
    stub.RunTimersOnce()
    gone(c, "after its hold")
    W.Clean()
end)

T.test("cast overdue: a unit that comes with a cast already over shows none, one still casting shows it", function()
    for _, unit in ipairs({ "target", "focus" }) do
        local c = load(unit)
        start(unit, "Frostbolt", 3)
        pass(1)
        stub.units[unit] = target.mob()
        set(unit, "Fire Shield", -4)
        c.Swap()
        gone(c, unit .. " swapped mid cast")
        set(unit, "Heal", 2)
        c.Swap()
        T.truthy(c.state.active and c.holder:IsShown(), "one still casting")
        pass(2.6)
        gone(c, unit .. " at its end")
        W.Clean()
    end
end)

T.test("cast overdue: a member out of range or replaced mid cast leaves no bar", function()
    local c, ns = load("party1")
    start("party1", "Fire Shield", 2)
    stub.units.party1.inRange = false
    ns.Party.Tile(1).Range()
    pass(2.6)
    gone(c, "out of range")
    start("party1", "Fire Shield", 2)
    pass(1)
    local other = W.Member("Other", "PRIEST", 80)
    other.cast = nil
    stub.units.party1 = other
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.RunTimers()
    gone(c, "another member")
    W.Clean()
end)

T.test("cast overdue: the bar fades out as after any cast", function()
    local c, ns = load("party1")
    ns.API.MotionOn = function() return true end
    start("party1", "Fire Shield", 1)
    local step = function() local f = c.revealer:GetScript("OnUpdate"); if f then f(c.revealer, 0.02) end; return f ~= nil end
    while step() do end
    pass(1.6)
    T.falsy(c.state.active)
    step()
    T.truthy(c.holder:IsShown() and c.state.reveal > 0 and c.state.reveal < 1, "on its way out")
    while step() do end
    T.falsy(c.holder:IsShown())
    W.Clean()
end)

T.test("cast overdue: a craft of several, its stops told, is not cut between two items", function()
    local c = load("player")
    local left = 2
    _G.C_TradeSkillUI = _G.C_TradeSkillUI or {}
    C_TradeSkillUI.GetRemainingRecasts = function() return left end
    local function craft()
        set("player", "Linen Bandage", 2)
        stub.units.player.cast.tradeSkill = true
        stub.FireEvent("UNIT_SPELLCAST_START", "player", "craft" .. left, 116)
    end
    craft()
    T.truthy(c.state.batch, "a batch")
    stub.Advance(2)
    stub.units.player.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "craft2", 116)
    stub.FireEvent("UNIT_SPELLCAST_STOP", "player", "craft2", 116)
    T.truthy(c.state.active and c.state.batch, "waits for the next item")
    left = 1
    stub.Advance(0.7)
    craft()
    T.truthy(c.state.active and c.state.batch, "the next item")
    stub.Advance(2.6)
    stub.RunTimers()
    gone(c, "an item whose stop never comes")
    W.Clean()
end)
