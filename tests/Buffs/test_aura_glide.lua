local stub = require("stub")
local Client = require("aura_client")
local P = require("party_world")
local TW = require("target_world")
local H = require("pu_harness")

-- The aura rows above the Player and the Target stand over the eye art. As a fight starts they go to where it opens to and
-- stay there, and after it they come down with it (Eyes.lua, PlayerAuras.lua). A party member's buffs follow the last debuff
-- on one line.

local function plain(v) return stub.Plain(v) end

local BUFF = { id = 1, icon = "renew", spellId = 1, left = 15, dur = 15, mine = true }
local DEBUFF = { id = 2, icon = "rend", spellId = 2, left = 12, dur = 12, mine = true, harmful = true }

-- The client refuses a container's new anchor in a fight, whatever it hangs off, but not while the fight's start is told. It
-- counts the tries.
local function refuse(set)
    local tries = { n = 0 }
    for _, kind in ipairs({ "debuff", "buff" }) do
        local real = set[kind].SetPoint
        set[kind].SetPoint = function(...)
            if InCombatLockdown() and not stub.enteringCombat then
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
-- and how far the client has carried its icons.
local function over(w, kind)
    local px = w.ns.Geometry.Px(w.f.frame, 1)
    local function stands(c)
        local _, rel, _, _, y = c:GetPoint(1)
        if rel == w.f.frame then return plain(y) end
        T.eq(rel, w.set.debuff, "on the frame, or on the debuffs")
        return stands(rel) + rel.__h + plain(y)
    end
    return (stands(w.set[kind]) + (w.carried and w.carried[kind] or 0)) / px
end

-- How far the row's bottom is over the eye art's top.
local function gap(w, kind) return over(w, kind) - w.set.lift / w.ns.Geometry.Px(w.f.frame, 1) end

-- Notes the groups made on every frame from here on, for how far they carry it.
local groups = setmetatable({}, { __mode = "k" })
local make = stub.Widget.CreateAnimationGroup
stub.Widget.CreateAnimationGroup = function(self, ...)
    local g = make(self, ...)
    groups[self] = groups[self] or {}
    table.insert(groups[self], g)
    return g
end

-- One frame of dt seconds. An icon whose own drop has ended is carried by its container's animation again on every frame
-- (seen in game, 2026-12-30). Then what moves on the instance's frame.
local function tick(w, dt)
    w.carried = w.carried or { debuff = 0, buff = 0 }
    for _, kind in ipairs({ "debuff", "buff" }) do
        for _, g in ipairs(groups[w.set[kind]] or {}) do
            for _, a in ipairs(g:IsPlaying() and { g:GetAnimations() } or {}) do
                if a.GetOffset then w.carried[kind] = w.carried[kind] + select(2, a:GetOffset()) end
            end
        end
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

-- How visible a row's container is.
local function seen(w, kind) return w.set[kind]:GetAlpha() end
local function settled()
    for _, d in ipairs(H.OnUpdateFrames()) do
        if d.src:find("Passage", 1, true) then stub.RunOnUpdate(d.frame, 1) end
    end
end

for _, who in ipairs({ "player", "target" }) do
    T.test("aura glide: the " .. who .. "'s buffs rest on the eye art with no debuff up, stay over it in a fight and come down with it", function()
        local w = world(who)
        local st, k = w.inst.Store(), w.f.px.k / w.ns.Player.REF
        local low, off, travel = over(w, "buff"), gap(w, "buff"), (st["eyes.open"] - st["eyes.rest"]) * k
        T.truthy(off > 0 and off < 20 * k, "close over the resting art: " .. off)
        stub.timeAnimations = true
        fight(w, true)
        T.near(over(w, "buff"), low + travel, 1.01, "where the art opens to")
        T.truthy(seen(w, "buff") < 0.1, "and fade in there")
        settled()
        T.eq(seen(w, "buff"), 1)
        T.near(follow(w, "buff").long, 0, 1e-6, "still for the whole fight")
        T.near(gap(w, "buff"), off, 1.01, "as close as at rest")
        fight(w, false)
        T.eq(seen(w, "buff"), 1, "no fade where it stood already")
        local m = follow(w, "buff")
        T.near(m.last, low, 1.01, "down")
        T.truthy(m.steps >= 5 and m.long < travel / 3, "in " .. m.steps .. " steps, the longest " .. m.long)
        T.truthy(m.most - m.least < 8, "with the art, " .. m.least .. " to " .. m.most)
        stub.timeAnimations = nil
        T.eq(w.tries.n, 0, "no anchor the client would refuse")
        T.eq(stub.lockErrors, 0)
        T.eq(#stub.errors, 0)
        w.back()
    end)

    T.test("aura glide: the " .. who .. "'s buffs stand over a debuff, close up without it, and both rows move together", function()
        local w = world(who, { BUFF, DEBUFF })
        local apart = over(w, "buff") - over(w, "debuff")
        T.truthy(apart > w.set.plan.debuff.h / w.ns.Geometry.Px(w.f.frame, 1), "clear of the icons and their times: " .. apart)
        fight(w, true)
        follow(w, "buff")
        T.near(over(w, "buff") - over(w, "debuff"), apart, 0.01, "in the fight")
        w.Auras({ BUFF })
        local lower = (w.set.plan.debuff.drop - w.set.plan.buff.drop) / w.ns.Geometry.Px(w.f.frame, 1)
        T.near(over(w, "buff"), over(w, "debuff") - lower, 0.01, "the debuff ran out in the fight: the tags end where its own did")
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
        T.near(over(w, "buff"), high, 1e-6, "switched off in the fight, it waits")
        fight(w, false)
        T.truthy(over(w, "buff") < low, "and is down after it")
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

T.test("aura glide: a fight that ends while the art is on its way up leaves the rows on the art", function()
    local w = world("player")
    local low, off = over(w, "buff"), gap(w, "buff")
    stub.timeAnimations = true
    fight(w, true)
    settled()
    for _ = 1, 5 do tick(w, 0.02) end
    fight(w, false)
    T.near(gap(w, "buff"), off, 1.01, "on the art, part of the way up")
    T.truthy(over(w, "buff") > low + 5)
    T.truthy(seen(w, "buff") < 0.1, "they fade in there")
    settled()
    T.eq(seen(w, "buff"), 1)
    local m = follow(w, "buff")
    T.near(m.last, low, 1.01)
    T.truthy(m.long < 12, "the longest step " .. m.long)
    stub.timeAnimations = nil
    w.back()
end)

T.test("aura glide: no change in a fight moves the rows: other targets, icons that come and go, none at all", function()
    local w = world("target", { BUFF, DEBUFF })
    fight(w, true)
    local buff, debuff = over(w, "buff"), over(w, "debuff")
    for i, auras in ipairs({ { BUFF, DEBUFF }, { DEBUFF }, { BUFF, DEBUFF } }) do
        TW.retarget(TW.mob({ name = "Hogger", guid = "Creature-0-1-1-1-1-000HOGGER" .. i }))
        w.Auras(auras)
        local m = follow(w, "debuff")
        T.near(m.last, debuff, 1e-6, "the debuffs, target " .. i)
        T.near(m.long, 0, 1e-6)
    end
    T.near(over(w, "buff"), buff, 1e-6)
    TW.retarget(nil)
    TW.retarget(TW.mob({ name = "Hogger", guid = "Creature-0-1-1-1-1-0000HOGGER" }))
    T.near(follow(w, "debuff").last, debuff, 1e-6, "a target after none")
    T.eq(w.tries.n, 0)
    fight(w, false)
    w.back()
end)

T.test("aura glide: a target taken after the fight started finds its rows over the open art", function()
    local w = world("target")
    TW.retarget(nil)
    fight(w, true)
    TW.retarget(TW.mob({ name = "Hogger", guid = "Creature-0-1-1-1-1-0000HOGGER" }))
    w.Auras({ BUFF })
    local m = follow(w, "buff")
    T.near(m.long, 0, 1e-6)
    T.truthy(gap(w, "buff") > 0, "over the art: " .. gap(w, "buff"))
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

T.test("aura rows: five buffs in a line made for five stay in it at any size", function()
    local list = {}
    for i = 1, 5 do list[i] = { id = i, icon = "renew", spellId = i, left = 15 + i, dur = 30, mine = true } end
    local w = world("target", list)
    w.inst.Set("auras.debuffGrow", "left")
    w.inst.Set("auras.buffGrow", "right")
    for size = 14, 30 do
        for spacing = 3, 9 do
            w.inst.Set("auras.buffSize", size)
            w.inst.Set("auras.buffSpacing", spacing)
            w.Auras(list)
            local placed = Client.Placed(w.set.buff)
            local y
            for _, btn in ipairs(placed) do
                local at = select(5, btn:GetPoint(1))
                T.near(at, y or at, 1e-6, ("size %d, spacing %d"):format(size, spacing))
                y = y or at
            end
        end
    end
    w.back()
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
                local drawn = L.elementWidth + L.elementSpacing - r.w
                T.near(drawn, r.gap, 0.51 * ns.Geometry.Px(s.debuff, 1), "the gap to the nearest px")
                local want = n > 0 and n * r.w + (n - 1) * drawn + GAP or 0
                T.near(wide + way * plain(select(4, s.buff.container:GetPoint(1))), want, 1e-6, ("%s, %s, %d icons"):format(side, key, n))
            end
        end
    end
    ns.Party.Set("auras.join", "stack")
    for _, g in pairs(s.debuff.container.__groups) do T.near(g.layout.elementSpacing, s.plan.debuff.gap, 0.51 * ns.Geometry.Px(s.debuff, 1), "two lines") end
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
