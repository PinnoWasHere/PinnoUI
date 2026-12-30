local stub = require("stub")
local W = require("party_world")
require("former_look").Use()

-- The world with motion off, so each bar comes and goes at once.
local function load(...)
    local DUI, ns, UF = W.Load(...)
    ns.API.MotionOn = function() return false end
    return DUI, ns, UF
end

local function start(unit, name, locked, guid)
    local data = { name = name, spellID = 116, duration = stub.Duration(1.5), notInterruptible = locked }
    stub.units[unit].cast, stub.units[unit].channel = data, nil
    stub.FireEvent("UNIT_SPELLCAST_START", unit, guid or "A", data.spellID)
    return data
end

local function bar(tile)
    local c = tile.cast
    T.truthy(c and c.bar and c.bar.mat, "the unit's Ivory Pulse part")
    T.eq(tile.Parts()[1].cast, c)
    T.eq(stub.Holder(c.holder), tile.Frame().frame, "one range and member fade")
    T.falsy(c.holder:IsMouseEnabled())
    T.falsy(c.holder:IsProtected())
    T.truthy(c.Taken(), "its own to draw, with nothing of Daylight UI's taken")
    return c
end

-- The pin can return a copy with secret data fields. stub.Duration's
-- unique getter survives the copy. Both material bars must get that same timer.
local function drivenBy(c, d)
    local timer = c.bar.bar.__timer[1]
    T.eq(timer.GetRemainingDuration, d.GetRemainingDuration)
    T.eq(c.bar.mat.split.__timer[1], timer)
end

T.test("party S6: a real member drives the factory material, its split timer and its own range fade", function()
    local DUI, ns = load()
    local P = ns.Party
    local c, other = bar(P.Tile(1)), bar(P.Tile(2))
    T.falsy(c.holder:IsVisible())
    local d = start("party1", "Frostbolt")
    T.truthy(c.holder:IsVisible())
    T.falsy(other.holder:IsShown(), "no neighboring cast")
    T.eq(c.bar.mat.mode, "stops")
    drivenBy(c, d.duration)
    T.eq(c.bar.bar.__timer[3], Enum.StatusBarTimerDirection.ElapsedTime)
    T.eq(c.state.channel, false)
    T.eq(ns.Style.ToHex(c.bar.mat.last.stops[1]), "#88652C")
    T.truthy(c.bar.mat.print.line:IsShown(), "the line on the fill's end")
    d.duration = stub.Duration(2.5)
    stub.FireEvent("UNIT_SPELLCAST_DELAYED", "party1")
    drivenBy(c, d.duration)
    stub.units.party1.inRange = stub.Secret(false)
    P.Tile(1).Range()
    T.near(stub.Plain(c.holder:GetEffectiveAlpha()), 0.45)
    P.Tile(1).FadePaint(P.Tile(1).Frame().frame, 0.8)
    T.near(stub.Plain(c.holder:GetEffectiveAlpha()), 0.36)
    stub.units.party1.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_STOP", "party1")
    T.falsy(c.holder:IsShown())
    T.falsy(DUI.APIReport.StoodIn("playerCastbar"))
    T.falsy(DUI.APIReport.StoodIn("targetCastbar"))
    T.truthy(DUI.APIReport.StoodIn("party"))
    W.Clean()
end)

T.test("party S6: secret spell, time, endpoints, GUID and interruptibility go straight to client widgets", function()
    local _, ns = load()
    local P = ns.Party
    P.Set("cast.height", 16)
    P.Set("castHatch.alpha", 0.3)
    local c, u = bar(P.Tile(1)), stub.units.party1
    local d = stub.Duration(stub.Secret(1.25))
    stub.EnterCombat()
    u.cast = { name = stub.Secret("Mystery"), spellID = stub.Secret(116), duration = d,
        notInterruptible = stub.Secret(true), tradeSkill = stub.Secret(true), texture = stub.Secret(44),
        from = stub.Secret(100), to = stub.Secret(800) }
    stub.FireEvent("UNIT_SPELLCAST_START", "party1", stub.Secret("A"), u.cast.spellID)
    local m = c.bar.mat
    T.truthy(c.holder:IsVisible())
    T.truthy(issecretvalue(c.bar.label:GetText()))
    T.truthy(c.bar.time:IsVisible())
    T.eq(c.bar.time:GetText().secretFormat, "%.1f")
    drivenBy(c, d)
    T.truthy(m.flagged and m.flagged.on)
    T.truthy(issecretvalue(m.flagged.view.layer.__alphaFromBoolean[1]))
    T.truthy(issecretvalue(m.accents.hatch.__alphaFromBoolean[1]))
    T.eq(stub.Plain(m.accents.hatch:GetAlpha()), 0.3, "the stripes at their own opacity")
    u.cast.notInterruptible = stub.Secret(false)
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTIBLE", "party1")
    T.eq(stub.Plain(m.accents.hatch:GetAlpha()), 0)
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", stub.Secret("A"), u.cast.spellID)
    T.falsy(c.state.holding, "no GUID match on a secret")
    stub.LeaveCombat() -- only the unrestricted read can choose the plain palette
    u.cast.notInterruptible = true
    stub.FireEvent("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "party1")
    T.eq(ns.Style.ToHex(m.last.stops[1]), "#3B444B")
    T.truthy(m.accents.hatch:IsShown())
    stub.EnterCombat()
    u.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "party1", stub.Secret("A"), stub.Secret(116))
    T.eq(c.state.outcome, "interrupted")
    T.truthy(c.state.holding and m.accents.fault:IsVisible())
    T.falsy(m.accents.hatch:IsShown())
    stub.FireEvent("UNIT_SPELLCAST_STOP", "party1")
    T.truthy(c.holder:IsVisible())
    stub.RunTimers()
    T.falsy(c.holder:IsShown())
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S6: a channel drains, refreshes ticks, hides for a missing duration and never completes as a cast", function()
    local _, ns = load()
    local P, u = ns.Party, stub.units.party2
    local c = bar(P.Tile(2))
    u.channel = { name = "Arcane Missiles", duration = stub.Duration(3), spellID = 5143 }
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", "party2", "B", 5143)
    T.truthy(c.state.channel and c.holder:IsVisible())
    T.eq(c.bar.bar.__timer[3], Enum.StatusBarTimerDirection.RemainingTime)
    drivenBy(c, u.channel.duration)
    T.eq(ns.Style.ToHex(c.bar.mat.last.stops[1]), "#516B77")
    T.eq(#c.state.ticks, 2)
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "party2", "B", 5143)
    T.falsy(c.state.holding)
    u.channel.spellID, u.channel.duration = stub.Secret(5143), stub.Duration(stub.Secret(2))
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_UPDATE", "party2")
    drivenBy(c, u.channel.duration)
    T.falsy(c.state.ticks[1]:IsShown())
    u.channel.duration = nil
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_UPDATE", "party2")
    T.falsy(c.holder:IsVisible())
    u.channel = nil
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "party2")
    T.falsy(c.state.active)
    W.Clean()
end)

T.test("party S6: swaps, same-token replacements, empty slots and combat joins rebind only the current cast", function()
    local _, ns = load()
    stub.UnitEventsKeepPlayer()
    local P, tile = ns.Party, ns.Party.Tile(1)
    local c, b = bar(tile), tile.opts.button
    start("party1", "First")
    stub.EnterCombat()
    stub.units.party1.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "party1", "A")
    T.truthy(c.state.holding)
    local nextCast = start("party2", "Second", nil, "B")
    W.Assign(b, "party2")
    T.eq(c, tile.cast)
    T.falsy(c.state.holding)
    drivenBy(c, nextCast.duration)
    stub.RunTimers()
    T.truthy(c.holder:IsShown(), "old interrupt expiry")
    start("party1", "Stale")
    drivenBy(c, nextCast.duration)
    stub.units.party2 = W.Member("Third", "PRIEST", 80)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.falsy(c.holder:IsShown())
    stub.LeaveCombat() -- a plain GUID for the completed hold
    start("party2", "Third", false, "C")
    T.truthy(c.holder:IsShown())
    stub.units.party2.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "party2", "C", 116)
    T.eq(c.state.outcome, "completed")
    stub.EnterCombat()
    W.Assign(b, nil)
    T.falsy(c.holder:IsShown())
    T.falsy(c.state.listening)
    start("party2", "Left")
    T.falsy(c.state.active)
    local spare = P.Tile(4)
    stub.units.party4 = W.Member("Fourth", "MAGE", 70)
    local later = start("party4", "Fourth")
    W.Assign(spare.opts.button, "party4")
    drivenBy(bar(spare), later.duration)
    W.Assign(b, "party1")
    stub.RunTimers()
    drivenBy(c, stub.units.party1.cast.duration)
    T.truthy(c.holder:IsVisible())
    stub.LeaveCombat()
    ns.Daylight.SetOwn("party.enabled", false)
    T.falsy(c.holder:IsShown() or c.state.listening)
    T.falsy(spare.cast.state.listening)
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S6: exactly Ironfell casts in test mode and the player's real cast returns on combat entry", function()
    local DUI, ns = load()
    local P = ns.Party
    P.Set("showPlayer", true)
    local me = bar(P.Tile(1))
    start("player", "Real")
    T.truthy(me.holder:IsVisible())
    DUI.SetTestMode(true)
    T.falsy(me.holder:IsVisible())
    local tank
    for _, order in ipairs({ "role", "name", "index" }) do
        P.Set("sortBy", order)
        local n = 0
        for i = 1, 5 do
            local t = P.Sample(i)
            local c = t.cast
            if c then T.falsy(c.state.listening) end
            if c and c.holder and c.holder:IsVisible() then
                n, tank = n + 1, t
                T.eq(stub.Text(t.Frame().rail.name), W.Named("Ironfell Stonehand"))
                T.eq(stub.Plain(c.bar.bar:GetValue()), ns.PlayerTiming.SAMPLE_VALUE)
            end
        end
        T.eq(n, 1)
    end
    P.Set("cast.on", false)
    T.falsy(tank.cast.holder:IsShown() or me.state.listening)
    P.Set("cast.on", true)
    T.truthy(tank.cast.holder:IsVisible())
    stub.EnterCombat()
    T.falsy(tank.cast.holder:IsShown())
    T.truthy(me.holder:IsVisible())
    drivenBy(me, stub.units.player.cast.duration)
    stub.LeaveCombat()
    W.Clean()
end)

T.test("party S6: a connection or death event alone releases a stale cast and reconnect reads the current one", function()
    local _, ns = load()
    local c, u = bar(ns.Party.Tile(1)), stub.units.party1
    stub.EnterCombat()
    start("party1", "Old")
    u.offline, u.cast = true, nil
    stub.FireEvent("UNIT_CONNECTION", "party1", false)
    T.falsy(c.holder:IsVisible(), "no stop arrived on disconnect")
    u.offline = false
    u.channel = { name = stub.Secret("New"), duration = stub.Duration(stub.Secret(2)), spellID = stub.Secret(5143) }
    stub.FireEvent("UNIT_CONNECTION", "party1", true)
    T.truthy(c.holder:IsVisible() and c.state.channel)
    drivenBy(c, u.channel.duration)
    u.dead, u.channel = true, nil
    stub.FireEvent("UNIT_HEALTH", "party1")
    T.falsy(c.holder:IsVisible(), "death was the only event")
    u.dead = false
    stub.FireEvent("UNIT_FLAGS", "party1")
    start("party1", "Revived")
    T.truthy(c.holder:IsVisible())
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

for _, held in ipairs({ false, true }) do
    local what = held and "interrupt hold" or "cast GUID"
    T.test("party S6: removing party4 preserves party1's " .. what, function()
        local _, ns = load()
        local P, u = ns.Party, stub.units.party1
        local c, b = bar(P.Tile(1)), P.Tile(1).opts.button
        stub.units.party4 = W.Member("Fourth", "MAGE", 70)
        W.Assign(P.Tile(4).opts.button, "party4")
        start("party1", "Frostbolt", false, "A")
        if held then
            u.cast = nil
            stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "party1", "A", 116)
            T.truthy(c.state.holding)
        end
        local n = c.state.holdN
        stub.EnterCombat()
        stub.units.party4 = nil
        W.Assign(P.Tile(4).opts.button, nil)
        stub.FireEvent("GROUP_ROSTER_UPDATE")
        if held then T.truthy(c.state.holding, "hold survived unrelated removal") end
        T.eq(c.state.castGuid, "A", "same occupant")
        W.Assign(b, "party1")
        stub.FireEvent("UNIT_NAME_UPDATE", "party1")
        T.eq(c.state.castGuid, "A", "same token reassigned")
        T.eq(c.state.holdN, n)
        if not held then
            -- In combat the pin marks the success GUID secret.
            stub.LeaveCombat()
            u.cast = nil
            stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "party1", "A", 116)
            T.eq(c.state.outcome, "completed")
            stub.EnterCombat()
        end
        T.truthy(c.state.holding and c.holder:IsShown())
        stub.units.party1 = W.Member("Replacement", "MAGE", 90)
        stub.FireEvent("GROUP_ROSTER_UPDATE")
        T.falsy(c.state.holding or c.holder:IsShown(), "same token, new occupant")
        T.isnil(c.state.castGuid)
        stub.LeaveCombat()
        T.eq(stub.lockErrors, 0)
        W.Clean()
    end)
end

T.test("party S6: a member's bar fades in with its cast and out after it, with no jump", function()
    local _, ns = W.Load()
    local c = bar(ns.Party.Tile(1))
    local function alpha() return c.holder:IsShown() and c.bar.frame:IsShown() and stub.Plain(c.bar.frame:GetAlpha()) or 0 end
    local function run(to)
        local last, steps = alpha(), 0
        while c.revealer:GetScript("OnUpdate") do
            stub.RunOnUpdate(c.revealer, 1 / 60)
            local a = alpha()
            T.truthy(math.abs(a - last) < 0.15, "one frame's step: " .. last .. " to " .. a)
            last, steps = a, steps + 1
        end
        T.eq(last, to)
        T.truthy(steps >= 12, "over many frames: " .. steps)
    end
    start("party1", "Frostbolt")
    T.eq(alpha(), 0, "not there at once")
    run(1)
    local fill = { stub.Plain(c.bar.mat.fill:GetVertexColor()) }
    stub.units.party1.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_STOP", "party1", "A", 116)
    T.eq(alpha(), 1, "still whole as it ends")
    T.eq(table.concat({ stub.Plain(c.bar.mat.fill:GetVertexColor()) }, " "), table.concat(fill, " "), "in its own colors")
    run(0)
    T.falsy(c.holder:IsShown(), "then gone")
end)
