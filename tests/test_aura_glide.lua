local stub = require("stub")
local P = require("party_world")
local TW = require("target_world")

-- The aura rows above the Player and the Target stand over the eye art and move with it as a fight opens and closes it, in
-- the fight too (Eyes.lua, PlayerAuras.lua). A party member's buffs follow the last debuff on one line.

local function plain(v) return stub.Plain(v) end

-- How far the row's bottom stands over the frame's top, in the frame's px.
local function over(ns, f, c)
    local _, rel, _, _, y = c:GetPoint(1)
    T.eq(rel, f.frame, "anchored to the frame itself")
    return plain(y) / ns.Geometry.Px(f.frame, 1)
end

-- One frame of dt seconds for what moves on instance I's frame.
local function tick(I, dt)
    local function run(f)
        if f.__scripts and f.__scripts.OnUpdate then stub.RunOnUpdate(f, dt) end
        for _, child in ipairs({ f:GetChildren() }) do run(child) end
    end
    run(I.Frame().frame)
end

local function world(who)
    local _, ns = TW.load({ target = TW.mob() })
    if who == "target" then
        return ns, ns.Player.Target, ns.PlayerAuras.For("target", "target").Set(), ns.Player.Target.Frame()
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return ns, ns.Player.Production, ns.PlayerAuras.Set(), ns.Player.Frame()
end

-- Everyone's fight begins, with the client's locks on, or ends.
local affecting = UnitAffectingCombat
local function fight(ns, on)
    UnitAffectingCombat = on and function() return true end or affecting
    if on then stub.EnterCombat() else stub.LeaveCombat() end
    ns.Player.Fighting(on)
    stub.FireEvent("UNIT_FLAGS", "target")
end

for _, who in ipairs({ "player", "target" }) do
    T.test("aura glide: the " .. who .. "'s rows ride the eye art up in a fight and down after it, never in one step", function()
        local ns, inst, set, f = world(who)
        local st, k = inst.Store(), f.px.k / ns.Player.REF
        local low, last = over(ns, f, set.debuff), nil
        T.truthy(low > st["eyes.rest"] * k, "over the resting art")
        T.truthy(over(ns, f, set.buff) > low, "the buffs over the debuffs")
        local rise = (st["eyes.open"] - st["eyes.rest"]) * k
        local function glide(from, to, what)
            last = from
            local steps = 0
            for _ = 1, 40 do
                tick(inst, 0.02)
                local now = over(ns, f, set.debuff)
                T.truthy(math.abs(now - last) < rise / 3, what .. ": no jump")
                if now ~= last then steps = steps + 1 end
                last = now
            end
            T.truthy(steps >= 5, what .. ": in " .. steps .. " steps")
            T.near(last, to, 1.01, what)
        end
        fight(ns, true)
        glide(low, low + rise, "up")
        fight(ns, false)
        glide(low + rise, low, "down")
        T.eq(stub.lockErrors, 0)
        T.eq(#stub.errors, 0)
    end)

    T.test("aura glide: the " .. who .. "'s rows come down to the frame with the eye art off, and rows below never move", function()
        local ns, inst, set, f = world(who)
        local low = over(ns, f, set.debuff)
        inst.Set("eyes.on", false)
        T.truthy(over(ns, f, set.debuff) < low, "down on the frame")
        inst.Set("eyes.on", true)
        T.near(over(ns, f, set.debuff), low, 1e-6)
        inst.Set("auras.debuffSpot", "below")
        local below = over(ns, f, set.debuff)
        fight(ns, true)
        tick(inst, 0.6)
        T.near(over(ns, f, set.debuff), below, 1e-6)
        fight(ns, false)
    end)
end

T.test("aura glide: a client that locks the containers moves them when the fight ends", function()
    local ns, inst, set, f = world("player")
    set.debuff.IsProtected = function() return true end
    set.buff.IsProtected = function() return true end
    local low = over(ns, f, set.debuff)
    fight(ns, true)
    tick(inst, 0.6)
    T.near(over(ns, f, set.debuff), low, 1e-6, "still")
    fight(ns, false)
    tick(inst, 0.6)
    T.near(over(ns, f, set.debuff), low, 1.01, "back on the resting art")
    T.eq(#stub.errors, 0)
end)

-- Every move of set's rows raises in a fight. Counts the tries.
local function refuse(set)
    local tries = { n = 0 }
    for _, kind in ipairs({ "debuff", "buff" }) do
        local real = set[kind].SetPoint
        set[kind].SetPoint = function(...)
            if InCombatLockdown() then
                tries.n = tries.n + 1
                error("refused")
            end
            return real(...)
        end
    end
    return tries
end

-- Follows the row for a second; its longest step, and where it ends.
local function follow(ns, inst, f, set)
    local long, last = 0, over(ns, f, set.debuff)
    for _ = 1, 50 do
        tick(inst, 0.02)
        stub.Advance(0.02)
        local driver = DaylightUI.Motion.Driver()
        if driver then stub.RunOnUpdate(driver, 0.02) end
        local now = over(ns, f, set.debuff)
        long, last = math.max(long, math.abs(now - last)), now
    end
    return long, last
end

T.test("aura glide: a move that raises in a fight is tried once, and the row waits for the art after it", function()
    local ns, inst, set, f = world("player")
    local low, tries = over(ns, f, set.debuff), refuse(set)
    fight(ns, true)
    follow(ns, inst, f, set)
    T.eq(tries.n, 1, "one try in the whole fight")
    T.near(over(ns, f, set.debuff), low, 1e-6, "still there")
    fight(ns, false)
    local long, last = follow(ns, inst, f, set)
    T.truthy(long <= 1.01, "no jump up to the open art: " .. long)
    T.near(last, low, 1.01)
    fight(ns, true)
    follow(ns, inst, f, set)
    T.eq(tries.n, 2, "tried again in the next fight")
    fight(ns, false)
end)

T.test("aura glide: a refused row eases to art that comes to rest elsewhere", function()
    local ns, inst, set, f = world("player")
    local low = over(ns, f, set.debuff)
    refuse(set)
    fight(ns, true)
    follow(ns, inst, f, set)
    inst.Set("eyes.rest", inst.Store()["eyes.rest"] + 30)
    fight(ns, false)
    follow(ns, inst, f, set)
    T.near(over(ns, f, set.debuff), low, 1e-6, "waits while the art moves")
    stub.RunTimers()
    local long, last = follow(ns, inst, f, set)
    T.truthy(last > low + 20, "on the higher art")
    T.truthy(long < (last - low) / 2, "in steps, longest " .. long)
end)

T.test("party line: the buffs hang off the last debuff, stay put when the debuffs are moved, and leave them for two lines", function()
    local _, ns = P.Load()
    local tile = ns.Party.Tile(1)
    local s = ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
    local function to() return select(2, s.buff.container:GetPoint(1)) end
    T.eq(to(), s.debuff.container, "on one line")
    T.eq(select(1, s.buff.container:GetPoint(1)), "TOPLEFT")
    local at = plain(select(4, s.buff.container:GetPoint(1)))
    ns.Party.Set("debuff.x", 12)
    T.eq(to(), s.debuff.container)
    T.near(plain(select(4, s.buff.container:GetPoint(1))), at - 12 / ns.Player.REF, 1e-6, "a moved debuff row does not drag the buffs")
    ns.Party.Set("debuff.x", nil)
    T.eq(to(), s.debuff.container)
    ns.Party.Set("auras.join", "stack")
    T.eq(to(), s.buff, "two lines")
    ns.Party.Set("auras.join", nil)
    for _, kind in ipairs({ "buff", "debuff" }) do
        ns.Party.Set(kind .. ".side", "left")
        ns.Party.Set(kind .. ".grow", "left")
    end
    T.eq(to(), s.debuff.container)
    T.eq(select(1, s.buff.container:GetPoint(1)), "TOPRIGHT", "mirrored on the left")
    ns.Party.Set("buff.y", 7)
    T.truthy(plain(select(5, s.buff.container:GetPoint(1))) ~= 0, "the buffs still move")
    T.eq(#stub.errors, 0)
    P.Clean()
end)

T.test("party line: with no debuff the buffs stand where the first would, and past the last one by the drawn gap", function()
    local _, ns = P.Load()
    local tile, GAP = ns.Party.Tile(1), ns.Style.PARTY.join / ns.Player.REF
    local s = ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
    for side, way in pairs({ right = 1, left = -1 }) do
        for _, kind in ipairs({ "buff", "debuff" }) do
            ns.Party.Set(kind .. ".side", side)
            ns.Party.Set(kind .. ".grow", side)
        end
        local r = s.plan.debuff
        for key, g in pairs(s.debuff.container.__groups) do
            for n = 0, 3 do

                -- The client's width of a row of n icons (AnchorUtil.ApplyFlowLayout).

                local L = g.layout
                local wide = math.max(n * L.elementWidth + math.max(n - 1, 0) * L.elementSpacing, 1)
                local want = n > 0 and n * r.w + (n - 1) * r.gap + GAP or 0
                T.near(wide + way * plain(select(4, s.buff.container:GetPoint(1))), want, 1e-6, ("%s, %s, %d icons"):format(side, key, n))
            end
        end
    end
    ns.Party.Set("auras.join", "stack")
    for _, g in pairs(s.debuff.container.__groups) do T.near(g.layout.elementSpacing, s.plan.debuff.gap, 1e-6, "two lines") end
    P.Clean()
end)

T.test("party line: the buffs' gap to the tile rests while they stand behind the debuffs", function()
    local _, ns = P.Load()
    local PA, S = ns.PlayerAuras, ns.Party.Settings
    T.truthy(PA.Joined(S()), "one line")
    ns.Party.Set("buff.side", "left")
    T.truthy(not PA.Joined(S()), "rows on different sides stay apart")
    ns.Party.Set("buff.side", nil)
    ns.Party.Set("auras.join", "stack")
    T.truthy(not PA.Joined(S()), "two lines")
    P.Clean()
end)
