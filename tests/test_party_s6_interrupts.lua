local stub = require("stub")
local W = require("party_world")
local target = require("target_world")
require("former_look").Use()

-- Exercise the shared handler through each surface's own unit filter.
local function load(unit)
    local DUI, ns = W.Load()
    ns.API.MotionOn = function() return false end   -- each bar comes and goes at once
    local tile = ns.Party.Tile(1)
    if unit ~= "party1" then
        stub.units.target = target.mob()
        tile = unit == "player" and ns.Player.Production or ns.Player.Target
        ns.mod.db[unit].enabled = true
        tile.Apply()
    end
    return tile.cast, stub.units[unit], DUI, ns
end

local function start(unit, guid, id, channel)
    local u = stub.units[unit]
    u.cast, u.channel = nil, nil
    local spell = channel and 1949 or 116
    local data = { name = channel and "Hellfire" or "Frostbolt", spellID = spell, duration = stub.Duration(3) }
    u[channel and "channel" or "cast"] = data
    stub.FireEvent(channel and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", unit, guid, spell, id)
end

for _, unit in ipairs({ "party1", "player", "target" }) do
    local prefix = "party S6 " .. unit .. ": "

    T.test(prefix .. "STOP then INTERRUPTED holds the stopped cast exactly once", function()
        local c, u = load(unit)
        stub.EnterCombat()
        start(unit, stub.Secret("A"), 71)
        u.cast = nil
        stub.FireEvent("UNIT_SPELLCAST_STOP", unit, stub.Secret("A"), stub.Secret(116), 71)
        T.falsy(c.holder:IsShown(), "an ordinary stop still hides immediately")
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", unit, stub.Secret("A"), stub.Secret(116), stub.Secret("X"), 71)
        T.eq(c.state.outcome, "interrupted", "stopped A")
        T.truthy(c.state.holding and c.holder:IsShown() and c.bar.mat.accents.fault:IsShown())
        local n = c.state.holdN
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", unit, stub.Secret("A"), stub.Secret(116), nil, 71)
        T.eq(c.state.holdN, n, "no new timer")
        stub.RunTimers()
        T.falsy(c.holder:IsShown())
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", unit, stub.Secret("A"), stub.Secret(116), nil, 71)
        T.falsy(c.holder:IsShown(), "consumed interrupt")
        stub.LeaveCombat()
        T.eq(stub.lockErrors, 0)
        W.Clean()
    end)

    T.test(prefix .. "a late interrupt for A leaves the next cast of the same spell running", function()
        local c, u = load(unit)
        stub.EnterCombat()
        start(unit, stub.Secret("A"), 71)
        u.cast = nil
        stub.FireEvent("UNIT_SPELLCAST_STOP", unit, stub.Secret("A"), stub.Secret(116), 71)
        start(unit, stub.Secret("B"), 72)
        local timer = c.state.duration
        -- Both events can arrive after the unit query clears. Only the
        -- stored bar ID can distinguish these two secret casts.
        u.cast = nil
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", unit, stub.Secret("A"), stub.Secret(116), stub.Secret("X"), 71)
        T.falsy(c.state.holding, "B interrupted by A")
        T.eq(c.state.duration, timer)
        T.truthy(c.holder:IsShown())
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", unit, stub.Secret("B"), stub.Secret(116), nil, 72)
        T.eq(c.state.outcome, "interrupted")
        stub.LeaveCombat()
        T.eq(stub.lockErrors, 0)
        W.Clean()
    end)

    T.test(prefix .. "CHANNEL_STOP with interruptedBy holds, an ordinary stop closes", function()
        local c, u = load(unit)
        stub.EnterCombat()
        start(unit, "A", 71, true)
        u.channel = nil
        stub.FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", unit, "A", 1949, nil, 71)
        T.falsy(c.holder:IsShown())
        start(unit, "B", 72, true)
        -- SUCCEEDED can report the start of a channel.
        stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", unit, "B", 1949, 72)
        u.channel = nil
        stub.FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", unit, "B", 1949, stub.Secret("X"), 72)
        T.eq(c.state.outcome, "interrupted", "channel interrupted by X")
        T.truthy(c.state.holding and c.holder:IsShown())
        T.eq(c.state.tickCount, 0)
        start(unit, "C", 73, true)
        u.channel = nil
        stub.FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", unit, "B", 1949, "X", 72)
        stub.RunTimers()
        T.truthy(c.state.duration and not c.state.holding, "C survives B's stop and timer")
        stub.LeaveCombat()
        T.eq(stub.lockErrors, 0)
        W.Clean()
    end)

    T.test(prefix .. "SUCCEEDED cannot turn into an interrupt", function()
        local c, u = load(unit)
        start(unit, "A", 71)
        u.cast = nil
        stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", unit, "A", 116, 71)
        T.eq(c.state.outcome, "completed")
        local n, label = c.state.holdN, stub.Text(c.bar.label)
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", unit, "A", 116, "X", 71)
        T.eq(c.state.outcome, "completed", "late interrupt")
        T.eq(c.state.holdN, n)
        T.eq(stub.Text(c.bar.label), label)
        stub.FireEvent("UNIT_SPELLCAST_STOP", unit, "A", 116, 71)
        stub.RunTimers()
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", unit, "A", 116, nil, 71)
        T.falsy(c.holder:IsShown())
        W.Clean()
    end)

    T.test(prefix .. "Hellfire ticks wear both Ivory Pulse end masks", function()
        local c, _, DUI, ns = load(unit)
        local settings = unit == "party1" and ns.Party or unit == "player" and ns.Player or ns.Player.Target
        if unit == "party1" then
            settings.Set("width", 120)
            settings.Set("cast.height", 12)
        else
            DUI:Set("UnitFrames", "casts.channelTicks", true)
        end
        settings.Set("castShape.cut", 20)
        settings.Set("castShape.tail", 20)
        start(unit, "A", 71, true)
        local function clipped()
            local m = c.bar.mat
            T.eq(#c.state.ticks, 14)
            for _, t in ipairs(c.state.ticks) do
                T.truthy(t:IsShown())
                T.eq(t:GetNumMaskTextures(), 2, "Hellfire masks")
                for i, face in ipairs({ m.masks[1], m.tails[1] }) do
                    local mask = t:GetMaskTexture(i)
                    T.eq(mask:GetParent(), t:GetParent())
                    T.eq(mask:GetTexture(), face:GetTexture())
                    T.near(mask:GetWidth(), face:GetWidth())
                    T.eq(mask:GetPoint(), face:GetPoint())
                    T.eq(select(2, mask:GetPoint()), c.bar.bar)
                end
            end
        end
        clipped()
        if unit == "party1" then
            T.eq(c.bar.W, 120 - ns.Style.PARTY.strip.lane)
            T.eq(c.bar.H, 12)
            settings.Set("lean", "bottom")
        else
            settings.Set("cast.look", "porcelain")
            T.eq(c.state.ticks[1]:GetNumMaskTextures(), 0)
            settings.Set("cast.look", "ivory")
        end
        clipped()
        W.Clean()
    end)
end

T.test("party S6: absent bar IDs fall back to the event's cast GUID", function()
    local c, u = load("party1")
    start("party1", "A")
    start("party1", "B")
    u.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "party1", "A", 116)
    T.falsy(c.state.holding, "different GUID")
    stub.FireEvent("UNIT_SPELLCAST_STOP", "party1", "B", 116)
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "party1", "B", 116)
    T.truthy(c.state.holding)
    -- A synchronous STOP can arrive before the query has cleared.
    start("party1", "C")
    stub.FireEvent("UNIT_SPELLCAST_STOP", "party1", "C", 116)
    u.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "party1", "C", 116)
    T.truthy(c.state.holding, "C's event GUID survives a stale query")
    W.Clean()
end)

T.test("party S6: successful casts reject late interrupts even with completion disabled", function()
    local c, u, _, ns = load("party1")
    T.truthy(ns.Party.Set("castCompleted.hold", 0))
    start("party1", "A", 71)
    u.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "A", 116, 71)
    T.falsy(c.state.holding)
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "party1", "A", 116, "X", 71)
    T.falsy(c.state.holding, "successful A")
    T.falsy(c.holder:IsShown(), "no live cast left")
    stub.FireEvent("UNIT_SPELLCAST_STOP", "party1", "A", 116, 71)
    T.falsy(c.holder:IsShown())
    W.Clean()
end)

-- The pin stops at spellID. Supply Forever's later return slots when a bar
-- attaches mid-cast and never heard the START event.
for _, channel in ipairs({ false, true }) do
    local api = channel and "UnitChannelInfo" or "UnitCastingInfo"
    T.test("party S6: a cast found through " .. api .. " rejects an older bar ID", function()
        local c, _, _, ns = load("party1")
        local unit, key = "party3", channel and "channel" or "cast"
        stub.units[unit] = W.Member("New", "WARLOCK", 90)
        stub.units[unit][key] = { name = "New", spellID = 116, duration = stub.Duration(2) }
        local original = _G[api]
        _G[api] = function(u)
            if u ~= unit then return original(u) end
            local args = { original(u) }
            local index = channel and 11 or 10
            args[index] = 72
            return unpack(args, 1, index)
        end
        local ok, err = pcall(W.Assign, ns.Party.Tile(1).opts.button, unit)
        _G[api] = original
        assert(ok, err)
        T.truthy(c.state.duration)
        stub.units[unit][key] = nil
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", unit, stub.Secret("A"), stub.Secret(116), nil, 71)
        T.falsy(c.state.holding, "old bar ID")
        stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", unit, stub.Secret("B"), stub.Secret(116), nil, 72)
        T.eq(c.state.outcome, "interrupted")
        W.Clean()
    end)
end
