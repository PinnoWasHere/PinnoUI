local stub = require("stub")

-- The spark on a running cast's end (Style.CAST.burst; Media.COMIC.burst) on the real pinned
-- Daylight UI: it plays its drawings, grows in, goes with the cast, travels the way the fill does and
-- rests. A bar turns to a cast's end over a moment.

local function start(set)
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62,
            mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 } })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.API.MotionOn = function() return true end
    for key, value in pairs(set or {}) do ns.Player.Set(key, value) end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return ns
end

local function cast(ns, guid)
    stub.units.player.cast = { name = "Frostbolt", texture = 135846, duration = stub.Duration(1.5), spellID = 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", guid or "Cast-1", 116)
    local Ca = ns.Player.Production.cast
    for _ = 1, 40 do
        local f = Ca.revealer
        if f and f.__scripts.OnUpdate then stub.RunOnUpdate(f, 0.02) end
    end
end

local function done(guid)
    stub.units.player.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", guid or "Cast-1", 116)
end

local function burst(ns) return ns.Player.Production.cast.bar.mat.print.burst end
local function drawing(f) return table.concat({ f.art:GetTexCoord() }, " ") end
local function run(f, seconds, each)
    local t, now = 0, _G.GetTime
    _G.GetTime = function() return now() + t end
    while t < seconds - 1e-9 and f.__scripts.OnUpdate and f:IsShown() do
        t = t + 0.01
        f.__scripts.OnUpdate(f, 0.01)
        if each then each(f) end
    end
    _G.GetTime = now
end

T.test("cast burst: a running cast plays every drawing of the sheet", function()
    local ns = start()
    cast(ns)
    local seen, n = {}, 0
    run(burst(ns), 8 / ns.Style.CAST.burst.rate + 0.05, function(f)
        local at = drawing(f)
        if not seen[at] then seen[at], n = true, n + 1 end
    end)
    T.eq(n, 8, "drawings seen")
end)

T.test("cast burst: it grows in past its size and settles", function()
    local ns = start()
    cast(ns)
    local f = burst(ns)
    T.eq(f.art:GetWidth(), 0, "nothing at first")
    local largest = 0
    run(f, 0.3, function() largest = math.max(largest, f.art:GetWidth()) end)
    local settled = f.art:GetWidth()
    T.near(largest / settled, 1 + ns.Style.CAST.burst.pop, 0.05, "landing size")
    ns.Player.Production.cast.Paint()
    T.near(f.art:GetWidth(), settled, 1e-6, "a repaint does not land it again")
end)

T.test("cast burst: a finished cast bursts once and is gone", function()
    local ns = start()
    cast(ns)
    local f = burst(ns)
    run(f, 0.3)
    local size = f.art:GetWidth()
    done()
    T.truthy(f:IsShown(), "still there as the cast finishes")
    run(f, 0.15)
    T.truthy(f.art:GetWidth() > size * 1.3, "it swells")
    run(f, 0.2)
    T.truthy(not f:IsShown(), "it is gone after")
    ns.Player.Production.cast.Paint()
    T.truthy(not f:IsShown(), "a repaint does not bring it back")
end)

-- A duration at share of its span.
local function at(share)
    local d = stub.Duration(1.5)
    d.GetElapsedPercent = function() return share end
    d.GetRemainingPercent = function() return 1 - share end
    return d
end

local function interrupt(guid)
    stub.units.player.cast, stub.units.player.channel = nil, nil
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "player", guid or "Cast-1", 116)
end

T.test("cast burst: an interrupt stops the bar where the cast had got to", function()
    local ns = start()
    cast(ns)
    local bar = ns.Player.Production.cast.bar.mat.bar
    stub.units.player.cast.duration = at(0.4)
    stub.FireEvent("UNIT_SPELLCAST_DELAYED", "player", "Cast-1", 116)
    interrupt()
    T.near(stub.Plain(bar:GetValue()), 0.4, 1e-9, "a cast's fill stays")
    ns = start()
    stub.units.player.channel = { name = "Arcane Missiles", duration = at(0.4), spellID = 5143 }
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-2", 5143)
    interrupt("Cast-2")
    T.near(stub.Plain(ns.Player.Production.cast.bar.mat.bar:GetValue()), 0.6, 1e-9, "a channel's fill is what was left")
end)

T.test("cast burst: a finished cast still fills the bar", function()
    local ns = start()
    cast(ns)
    stub.units.player.cast.duration = at(0.9)
    stub.FireEvent("UNIT_SPELLCAST_DELAYED", "player", "Cast-1", 116)
    done()
    T.eq(stub.Plain(ns.Player.Production.cast.bar.mat.bar:GetValue()), 1, "full")
end)

local function shatter(ns) return ns.Player.Production.cast.bar.mat.print.shatter end
local function alphaOf(t) return (select(4, t:GetVertexColor())) end
local function turn(ns, seconds)
    local f = ns.Player.Production.cast.turner
    for _ = 1, math.floor(seconds / 0.01 + 0.5) do
        if f.__scripts.OnUpdate then stub.RunOnUpdate(f, 0.01) end
    end
end

T.test("cast burst: an interrupt slashes the bar, holds still, then shatters it and leaves the crack", function()
    local ns = start()
    cast(ns)
    run(burst(ns), 0.3)
    local S, drawn, size = ns.Style.CAST.shatter, burst(ns).drawing, burst(ns).art:GetWidth()
    interrupt()
    local f = shatter(ns)
    run(f, S.freeze - 0.02)
    T.truthy(f.slash:IsShown(), "the slash is there")
    T.falsy(f.shards[1]:IsShown() or f.crack:IsShown() or f.flash:IsShown(), "nothing breaks yet")
    run(burst(ns), S.freeze - 0.02)
    T.eq(burst(ns).drawing, drawn, "the spark holds its drawing")
    T.near(burst(ns).art:GetWidth(), size, 1e-6, "and its size")
    run(f, 0.04)
    T.truthy(f.shards[1]:IsShown() and f.crack:IsShown() and f.flash:IsShown(), "it breaks")
    run(burst(ns), 0.1)
    T.falsy(burst(ns):IsShown(), "the spark is gone under the flash")
    local last, wide = {}, 0
    run(f, S.time, function()
        for i, t in ipairs(f.shards) do
            local a = t:IsShown() and alphaOf(t) or 0
            T.truthy(math.abs(a - (last[i] or 1)) < 0.12, "shard " .. i .. " fades with no jump")
            last[i] = a
        end
        T.truthy(f.crack:GetWidth() >= wide, "the crack only grows")
        wide = f.crack:GetWidth()
    end)
    T.falsy(f.slash:IsShown() or f.flash:IsShown() or f.shards[1]:IsShown(), "all of it has gone")
    T.truthy(f.crack:IsShown(), "the crack stays")
    ns.Player.Production.cast.Paint()
    T.falsy(f.slash:IsShown() or f.shards[1]:IsShown(), "a repaint does not play it again")
end)

T.test("cast burst: the bar jolts as it breaks and comes back to its place", function()
    local ns = start()
    cast(ns)
    local frame = ns.Player.Production.cast.bar.frame
    local function at() local _, _, _, x, y = frame:GetPoint(1); return x, y end
    local x, y = at()
    interrupt()
    local f, far = shatter(ns), 0
    run(f, ns.Style.CAST.shatter.freeze - 0.02, function() far = math.max(far, math.abs(at() - x)) end)
    T.eq(far, 0, "still while it is held")
    run(f, 1, function() far = math.max(far, math.abs(at() - x)) end)
    T.truthy(far > 0, "it moves")
    local x1, y1 = at()
    T.near(x1, x, 1e-9, "back across")
    T.near(y1, y, 1e-9, "back down")
    interrupt()
end)

T.test("cast burst: a bar hidden as it breaks is back in place, and the next cast is whole", function()
    local ns = start()
    cast(ns)
    local frame = ns.Player.Production.cast.bar.frame
    local _, _, _, x = frame:GetPoint(1)
    interrupt()
    local f = shatter(ns)
    run(f, 0.13)
    f:Hide()
    f.__scripts.OnHide(f)
    local _, _, _, x1 = frame:GetPoint(1)
    T.near(x1, x, 1e-9, "in place")
    cast(ns, "Cast-3")
    T.falsy(f:IsShown() or f.crack:IsShown(), "no slash and no crack")
    T.truthy(burst(ns):IsShown(), "the spark is there")
    interrupt("Cast-3")
    T.eq(shatter(ns).age, 0, "the next interrupt plays from its start")
end)

T.test("cast burst: the bar stays long enough to show it all, at any speed", function()
    for _, speed in ipairs({ 0.5, 1 }) do
        local ns = start({ ["castShatter.speed"] = speed })
        cast(ns)
        local real, waits = C_Timer.After, {}
        C_Timer.After = function(s, fn) waits[#waits + 1] = s; return real(s, fn) end
        interrupt()
        C_Timer.After = real
        T.truthy(math.max(unpack(waits)) >= ns.Style.CAST.shatter.time / speed, "held at speed " .. speed)
    end
end)

T.test("cast burst: with the shatter off an interrupt shrinks the spark away", function()
    local ns = start({ ["castShatter.on"] = false })
    cast(ns)
    local f = burst(ns)
    run(f, 0.3)
    local size = f.art:GetWidth()
    interrupt()
    T.eq(shatter(ns), nil, "nothing shatters")
    T.near(f.art:GetWidth(), size, 1e-6, "no jump")
    run(f, 0.15)
    T.truthy(f:IsShown() and f.art:GetWidth() < size * 0.6, "it shrinks")
    run(f, 0.1)
    T.falsy(f:IsShown(), "gone")
end)

T.test("cast burst: an interrupted bar holds, then turns from its running colors as its name gives way to the word", function()
    local ns = start()
    cast(ns)
    local Ca = ns.Player.Production.cast
    local before, seen = Ca.state.drawn[1], {}
    local real = ns.Render.TextColor
    ns.Render.TextColor = function(fs, ink, a)
        if fs == Ca.bar.label then seen[#seen + 1] = { a, fs:GetText() } end
        return real(fs, ink, a)
    end
    interrupt()
    turn(ns, ns.Style.CAST.shatter.freeze - 0.02)
    for i = 1, 3 do T.near(Ca.state.drawn[1][i], before[i], 1e-6, "first color " .. i) end
    T.eq(Ca.bar.label:GetText(), "Frostbolt", "the name is still there")
    turn(ns, 0.3)
    T.falsy(Ca.state.turn, "the turn ends")
    local red = ns.Style.CAST.states.interrupted[1]
    for i = 1, 3 do T.near(Ca.state.drawn[1][i], red[i], 1e-6, "last color " .. i) end
    local last = seen[1]
    for _, now in ipairs(seen) do
        T.truthy(math.abs(now[1] - last[1]) < 0.3, "the text fades with no jump")
        if now[2] ~= last[2] then T.truthy(last[1] < 0.2, "it changes only while faint") end
        last = now
    end
    T.eq(last[1], 1, "the word is whole")
    T.truthy(last[2] ~= "Frostbolt", "and it is the word")
end)

T.test("cast burst: its shards trail a channel's shrinking fill", function()
    local ns = start()
    cast(ns)
    local f = burst(ns)
    local casting = f.ahead
    stub.units.player.cast = nil
    stub.units.player.channel = { name = "Arcane Missiles", duration = stub.Duration(3), spellID = 5143 }
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-2", 5143)
    T.eq(burst(ns).ahead, -casting, "it faces the other way")
end)

T.test("cast burst: speed 0 and motion off keep it still", function()
    local ns = start({ ["castBurst.rate"] = 0 })
    cast(ns)
    T.truthy(burst(ns):IsShown(), "shown")
    T.eq(burst(ns).__scripts.OnUpdate, nil, "no driver at speed 0")
    done()
    T.truthy(not burst(ns):IsShown(), "no last burst")
    ns = start()
    ns.API.MotionOn = function() return false end
    cast(ns)
    T.eq(burst(ns).__scripts.OnUpdate, nil, "no driver with motion off")
end)

T.test("cast burst: a sample rests at its crack and plays its shards as one of its settings changes", function()
    local ns = start()
    local PT, s = ns.PlayerTiming, setmetatable({}, { __index = ns.Player.Store() })
    local b = PT.NewBar(_G.CreateFrame("Frame", nil, _G.UIParent), "sample")
    b.classOf, b.hidden = function() return "MAGE" end, function() return false end
    PT.LayIvory(b, s, { p = "cast", kind = "cast", W = 230, H = 16, k = 1, Href = 16, label = "castSpell", time = "castTime" })
    b.frame:Show()
    local function paint()
        local look = PT.IvoryState(s, "interrupted")
        look.sample = true
        ns.Render.MaterialPaint(b.mat, PT.IvoryValues(s, look, 230, 16, 1, false, false, false))
        return b.mat.print.shatter
    end
    local f = paint()
    T.truthy(f.crack:IsShown() and not f.shards[1]:IsShown(), "at rest")
    s["castShatter.color"] = { 0.1, 0.9, 0.3 }
    paint()
    T.truthy(f.shards[1]:IsShown(), "the shards show their new color")
    run(f, 1)
    T.falsy(f.shards[1]:IsShown(), "at rest again")
    paint()
    T.falsy(f.shards[1]:IsShown(), "a repaint alone plays nothing")
end)

T.test("cast burst: a cast that starts while the bar still shakes finds it in its place", function()
    local ns = start()
    cast(ns)
    local frame = ns.Player.Production.cast.bar.frame
    local function at() local _, _, _, x = frame:GetPoint(1); return x end
    local x = at()
    interrupt()
    run(shatter(ns), ns.Style.CAST.shatter.freeze + 0.02)
    T.truthy(at() ~= x, "it shakes")
    cast(ns, "Cast-2")
    T.near(at(), x, 1e-9, "in place")
    T.falsy(shatter(ns):IsShown() or shatter(ns).crack:IsShown(), "and whole")
end)
