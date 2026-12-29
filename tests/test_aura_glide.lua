local stub = require("stub")
local Client = require("aura_client")
local P = require("party_world")
local TW = require("target_world")

-- The aura rows above the Player and the Target stand over the eye art and move with it as a fight opens and closes it, in
-- the fight too (Eyes.lua, PlayerAuras.lua). A party member's buffs follow the last debuff on one line.

local function plain(v) return stub.Plain(v) end

local BUFF = { id = 1, icon = "renew", spellId = 1, left = 15, dur = 15, mine = true }
local DEBUFF = { id = 2, icon = "rend", spellId = 2, left = 12, dur = 12, mine = true, harmful = true }

-- The client refuses a container's new anchor in a fight, whatever it hangs off. It counts the tries.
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

local function world(who, auras)
    local back
    local _, ns = TW.load({ target = TW.mob(), before = function() back = Client.Install() end })
    local w = { ns = ns, back = back }
    if who == "target" then
        w.inst, w.set = ns.Player.Target, ns.PlayerAuras.For("target", "target").Set()
        w.f = w.inst.Frame()
    else
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
        w.inst, w.set, w.f = ns.Player.Production, ns.PlayerAuras.Set(), ns.Player.Frame()
    end
    w.tries = refuse(w.set)
    function w.Auras(list)
        Client.Update({ [who] = { auras = list, canAssist = who == "player" } })
    end
    w.Auras(auras or { BUFF })
    return w
end

-- How far the row's bottom is drawn over the frame's top, in the frame's px: its anchor, the size of the row it hangs off,
-- and how far its own animation carries it.
local function over(w, kind)
    local px = w.ns.Geometry.Px(w.f.frame, 1)
    local function stands(c)
        local _, rel, _, _, y = c:GetPoint(1)
        if rel == w.f.frame then return plain(y) end
        T.eq(rel, w.set.debuff, "on the frame, or on the debuffs")
        return stands(rel) + rel.__h + plain(y)
    end
    local c = w.set[kind]
    local y, g = stands(c), c.glide
    if g and g:IsPlaying() then
        local share = g.move:GetDuration() > 0 and math.min(1, (g.age or 0) / g.move:GetDuration()) or 1
        y = y + select(2, g.jump:GetOffset()) + select(2, g.move:GetOffset()) * share
    end
    return y / px
end

-- How far the row's bottom is over the eye art's top.
local function gap(w, kind) return over(w, kind) - w.set.lift / w.ns.Geometry.Px(w.f.frame, 1) end

-- One frame of dt seconds: the rows' animations, and what moves on the instance's frame.
local function tick(w, dt)
    for _, kind in ipairs({ "debuff", "buff" }) do
        local g = w.set[kind].glide
        if g and g ~= rawget(w, kind) then
            w[kind] = g
            hooksecurefunc(g, "Play", function(self) self.age = 0 end)
        end
        if g and g:IsPlaying() then g.age = (g.age or 0) + dt end
    end
    local function run(f)
        if f.__scripts and f.__scripts.OnUpdate then stub.RunOnUpdate(f, dt) end
        for _, child in ipairs({ f:GetChildren() }) do run(child) end
    end
    run(w.f.frame)
end

-- Everyone's fight begins, with the client's locks on, or ends.
local affecting = UnitAffectingCombat
local function fight(w, on)
    tick(w, 0)
    UnitAffectingCombat = on and function() return true end or affecting
    if on then stub.EnterCombat() else stub.LeaveCombat() end
    w.ns.Player.Fighting(on)
    stub.FireEvent("UNIT_FLAGS", "target")
end

-- Follows the row for most of a second: its longest step, how many it took, and the most and least it stood over the art.
local function follow(w, kind)
    local m = { long = 0, steps = 0, last = over(w, kind), most = -math.huge, least = math.huge }
    for _ = 1, 40 do
        tick(w, 0.02)
        local now, off = over(w, kind), gap(w, kind)
        if math.abs(now - m.last) > 0.01 then m.steps = m.steps + 1 end
        m.long, m.last = math.max(m.long, math.abs(now - m.last)), now
        m.most, m.least = math.max(m.most, off), math.min(m.least, off)
    end
    return m
end

for _, who in ipairs({ "player", "target" }) do
    T.test("aura glide: the " .. who .. "'s buffs rest on the eye art with no debuff up, and ride it up and down", function()
        local w = world(who)
        local st, k = w.inst.Store(), w.f.px.k / w.ns.Player.REF
        local low, off, travel = over(w, "buff"), gap(w, "buff"), (st["eyes.open"] - st["eyes.rest"]) * k
        T.truthy(off > 0 and off < 20 * k, "close over the resting art: " .. off)
        for _, step in ipairs({ { true, low + travel, "up" }, { false, low, "down" } }) do
            fight(w, step[1])
            local m = follow(w, "buff")
            T.near(m.last, step[2], 1.01, step[3])
            T.truthy(m.steps >= 5 and m.long < travel / 3, step[3] .. ": in " .. m.steps .. " steps, the longest " .. m.long)
            T.truthy(m.most - m.least < 8, step[3] .. ": with the art, " .. m.least .. " to " .. m.most)
        end
        T.eq(w.tries.n, 0, "no anchor the client would refuse")
        T.eq(stub.lockErrors, 0)
        T.eq(#stub.errors, 0)
        w.back()
    end)

    T.test("aura glide: the " .. who .. "'s buffs stand over a debuff, close up without it, and both rows ride together", function()
        local w = world(who, { BUFF, DEBUFF })
        local apart = over(w, "buff") - over(w, "debuff")
        T.truthy(apart > w.set.plan.debuff.h / w.ns.Geometry.Px(w.f.frame, 1), "clear of the icons and their times: " .. apart)
        fight(w, true)
        follow(w, "buff")
        T.near(over(w, "buff") - over(w, "debuff"), apart, 0.01, "in the fight")
        w.Auras({ BUFF })
        T.near(over(w, "buff"), over(w, "debuff"), 3, "the debuff ran out in the fight")
        fight(w, false)
        follow(w, "buff")
        w.Auras({ BUFF, DEBUFF })
        T.near(over(w, "buff") - over(w, "debuff"), apart, 0.01, "after it")
        T.eq(w.tries.n, 0)
        w.back()
    end)

    T.test("aura glide: the " .. who .. "'s rows follow the eye art switched off, still, or changed", function()
        local w = world(who)
        local low = over(w, "buff")
        w.inst.Set("eyes.on", false)
        T.truthy(over(w, "buff") < low, "down on the frame")
        fight(w, true)
        T.near(follow(w, "buff").long, 0, 1e-6, "no art, no move")
        fight(w, false)
        w.inst.Set("eyes.on", true)
        T.near(over(w, "buff"), low, 1e-6)
        w.inst.Set("eyes.rest", w.inst.Store()["eyes.open"])
        local high = over(w, "buff")
        T.truthy(high > low + 20, "on art that is always up")
        fight(w, true)
        T.near(follow(w, "buff").long, 0, 1e-6, "still")
        w.inst.Set("eyes.on", false)
        tick(w, 0.02)
        T.truthy(over(w, "buff") < low, "switched off in the fight")
        fight(w, false)
        w.inst.Set("eyes.on", true)
        T.near(over(w, "buff"), high, 1e-6)
        T.eq(w.tries.n, 0)
        w.back()
    end)

    T.test("aura glide: the " .. who .. "'s rows below never move", function()
        local w = world(who)
        w.inst.Set("auras.debuffSpot", "below")
        local below = over(w, "debuff")
        fight(w, true)
        T.near(follow(w, "debuff").last, below, 1e-6)
        fight(w, false)
        w.back()
    end)
end

T.test("aura glide: a fight that ends while the art is on its way up turns the rows with no jump", function()
    local w = world("player")
    local low = over(w, "buff")
    fight(w, true)
    for _ = 1, 5 do tick(w, 0.02) end
    local at = over(w, "buff")
    T.truthy(at > low + 5, "part of the way")
    fight(w, false)
    T.near(over(w, "buff"), at, 1.01, "where it was as the client lets go")
    local m = follow(w, "buff")
    T.near(m.last, low, 1.01)
    T.truthy(m.long < 12, "the longest step " .. m.long)
    w.back()
end)

T.test("aura glide: the interface hidden and shown in a fight finds the rows on the open art", function()
    local w = world("player")
    fight(w, true)
    local high = follow(w, "buff").last

    -- The client stops an animation whose frame is hidden.

    UIParent:Hide()
    for _, kind in ipairs({ "debuff", "buff" }) do w.set[kind].glide:Stop() end
    UIParent:Show()
    T.near(over(w, "buff"), high, 1.01)
    fight(w, false)
    w.back()
end)

T.test("aura glide: another target in a fight brings its rows up from the resting art", function()
    local w = world("target")
    local low = over(w, "buff")
    fight(w, true)
    local high = follow(w, "buff").last
    TW.retarget(TW.mob({ name = "Hogger", guid = "Creature-0-1-1-1-1-0000HOGGER" }))
    T.near(over(w, "buff"), low, 1.01, "from the resting art")
    T.near(follow(w, "buff").last, high, 1.01, "up again")
    T.eq(w.tries.n, 0)
    fight(w, false)
    w.back()
end)

T.test("aura glide: a frame first laid out in a fight (/reload) has its rows on the resting art after it", function()
    local w = world("player")
    local low = over(w, "buff")
    w.back()
    local back
    local _, ns = TW.load({ target = TW.mob(), before = function() back = Client.Install() end })
    UnitAffectingCombat = function() return true end
    stub.EnterCombat()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    UnitAffectingCombat = affecting
    stub.LeaveCombat()
    ns.Player.Fighting(false)
    local v = { ns = ns, inst = ns.Player.Production, set = ns.PlayerAuras.Set(), f = ns.Player.Frame() }
    Client.Update({ player = { auras = { BUFF }, canAssist = true } })
    T.near(follow(v, "buff").last, low, 1.01)
    T.eq(#stub.errors, 0)
    back()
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
