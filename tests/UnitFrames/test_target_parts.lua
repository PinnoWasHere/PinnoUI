local stub = require("stub")
local W = require("target_world")
local mob, ally, load, retarget = W.mob, W.ally, W.load, W.retarget

-- What a stand-in takes from Daylight UI's target frame and the Target rebuilds
-- (docs/tasks/p1-target.yaml): the aura rows by Daylight UI's target rules, the range fade, and
-- the swap's clean start.

local function rows(ns)
    local A = ns.PlayerAuras.For("target", "target")
    return A.Set()
end

local function counts(c)
    local out = {}
    for key, g in pairs(c.__groups) do out[key] = g.max end
    return out
end

T.test("target parts: aura rows on the target by Daylight UI's target rules: yours 5 and three others on one line, buffs 5", function()
    local _, ns = load({ target = mob() })
    local S = rows(ns)
    T.eq(S.unit, "target")
    T.truthy(S.rules, "the target's rules")
    local d, b = S.debuff, S.buff
    T.truthy(d and b, "both rows made")
    T.eq(d:GetUnit(), "target")
    local n = counts(d)
    T.eq(n.mine, 5)
    T.eq(n.rest, 3)
    T.eq(n.cure, 0, "no room left on the line")
    T.isnil(n.others, "the split stands, so no fallback group")
    T.eq(d.__groups.mine.filter, "HARMFUL|PLAYER")
    T.eq(d.__groups.cure.filter, "HARMFUL|!PLAYER|RAID_PLAYER_DISPELLABLE")
    T.eq(d.__groups.rest.filter, "HARMFUL|!PLAYER|!RAID_PLAYER_DISPELLABLE")
    T.truthy(d.__groups.mine.layout.layoutIndex < d.__groups.cure.layout.layoutIndex, "yours first")
    T.eq(counts(b).all, 5)
    T.eq(S.counts.debuff, 8)
    T.eq(stub.Holder(d), ns.Player.Target.Frame().frame, "on the target's button, so they hide with it")
end)

T.test("target parts: only yours with the debuff filter on mine; the buff filter picks purge or yours", function()
    local _, ns = load({ target = mob() })
    local inst = ns.Player.Target
    inst.Set("auras.debuffFilter", "mine")
    local S = rows(ns)
    local n = counts(S.debuff)
    T.eq(n.mine, 5)
    T.eq(n.rest, 0)
    T.eq(n.cure, 0)
    inst.Set("auras.buffFilter", "purge")
    n = counts(S.buff)
    T.eq(n.purge, 5)
    T.eq(n.all, 0)
    inst.Set("auras.buffFilter", "mine")
    T.eq(counts(S.buff).mine, 5)
    inst.Set("auras.debuffFilter", "all")
    n = counts(S.debuff)
    T.eq(n.rest, 3)
    T.eq(n.cure, 0, "no room left on the line")
end)

T.test("target parts: the others' count changed alone reaches the live groups", function()
    local _, ns = load({ target = mob() })
    local S = rows(ns)
    T.truthy(ns.Player.Target.Set("auras.maxOtherDebuffs", 2))
    local n = counts(S.debuff)
    T.eq(n.rest, 2, "the rest at the new count")
    T.eq(n.cure, 1, "the dispellable in the room left")
    T.eq(S.counts.debuff, 8, "the line holds eight")
end)

-- A one-line debuff row of ten icons, so the groups compete for room.
local function tenIcons(inst)
    inst.Set("auras.maxDebuffs", 8)
    inst.Set("auras.maxOtherDebuffs", 4)
    inst.Set("auras.debuffPerRow", 10)
    inst.Set("auras.debuffRows", 1)
end

T.test("target parts: a ten-icon row on a friend gives yours 8, the dispellable 2, the rest 0 (Daylight UI's order)", function()
    local _, ns = load({ target = ally() })
    tenIcons(ns.Player.Target)
    local n = counts(rows(ns).debuff)
    T.eq(n.mine, 8)
    T.eq(n.cure, 2, "on a unit you can help, the ones you can dispel claim the room first")
    T.eq(n.rest, 0)
end)

T.test("target parts: a ten-icon row on an enemy gives yours 8, the rest 2, the dispellable 0", function()
    local _, ns = load({ target = mob() })
    tenIcons(ns.Player.Target)
    local n = counts(rows(ns).debuff)
    T.eq(n.mine, 8)
    T.eq(n.rest, 2, "an enemy has nothing to dispel; the rest keep the room")
    T.eq(n.cure, 0)
end)

T.test("target parts: a switch from an enemy to a friend reorders the others' room and refreshes both rows", function()
    local _, ns = load({ target = mob() })
    tenIcons(ns.Player.Target)
    local S = rows(ns)
    local d, b = S.debuff.__refreshes or 0, S.buff.__refreshes or 0
    retarget(ally())
    T.truthy((S.debuff.__refreshes or 0) > d, "the debuffs read again for the new unit")
    T.truthy((S.buff.__refreshes or 0) > b, "the buffs read again for the new unit")
    local n = counts(S.debuff)
    T.eq(n.cure, 2)
    T.eq(n.rest, 0)
    d = S.debuff.__refreshes
    retarget(mob({ name = "Kobold", guid = "Creature-0-1-1-1-2-0000KOBOLD" }))
    T.truthy(S.debuff.__refreshes > d, "an enemy straight after another unit reads again too")
    n = counts(S.debuff)
    T.eq(n.rest, 2)
    T.eq(n.cure, 0)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target parts: a client that refuses the split keeps the others in one group at their count", function()
    local _, ns = load({ target = mob(), before = function()
        stub.refuseAuraFilters = { ["HARMFUL|!PLAYER|RAID_PLAYER_DISPELLABLE"] = true }
    end })
    local S = rows(ns)
    local n = counts(S.debuff)
    T.eq(n.mine, 5)
    T.eq(n.others, 3, "the others' count once, as Daylight UI's fallback")
    T.eq(S.counts.debuff, 8, "the row reserves yours and the others' count once")
    stub.refuseAuraFilters = nil
end)

T.test("target parts: the player's own rows keep their single groups", function()
    local _, ns = load({ target = mob() })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local P = ns.PlayerAuras.Set()
    T.isnil(P.rules)
    if P.debuff then T.truthy(P.debuff.__groups.all, "the player's debuffs in one group") end
end)

-- == Range ==

T.test("target parts: range dims an enemy by the spell picked on Daylight UI's range card; none picked, no dim", function()
    local DUI, ns = load({ target = mob({ spellRange = false }) })
    local f = ns.Player.Target.Frame()
    ns.Player.Target.Range()
    T.eq(f.frame:GetAlpha(), 1, "no spell picked: the target stays as it is")
    stub.knownSpells[133] = true
    DUI:Set("UnitFrames", "range.spell", "133")
    ns.Player.Target.Range()
    T.eq(f.range.read, "read")
    local dim = DUI.API.GetSetting("UnitFrames", "range.alpha")
    T.truthy(math.abs(f.frame:GetAlpha() - dim) < 1e-6, "out of range: Daylight UI's range alpha")
    stub.units.target.spellRange = true
    ns.Player.Target.Range()
    T.eq(f.frame:GetAlpha(), 1, "in range")
    DUI:Set("UnitFrames", "range.enabled", false)
    stub.units.target.spellRange = false
    ns.Player.Target.Range()
    T.eq(f.frame:GetAlpha(), 1, "range fade off")
end)

T.test("target parts: a group member by UnitInRange; a secret answer goes whole to SetAlphaFromBoolean", function()
    local _, ns = load({ target = ally() })
    local f = ns.Player.Target.Frame()
    stub.units.target.inParty = true
    local real = _G.UnitInParty
    _G.UnitInParty = function(u) return u == "target" end
    local seen
    local real2 = f.frame.SetAlphaFromBoolean
    f.frame.SetAlphaFromBoolean = function(self, v, a, b)
        seen = { v = v, a = a, b = b }
        return real2(self, v, a, b)
    end
    stub.units.target.inRange = stub.Secret(true)
    ns.Player.Target.Range()
    T.truthy(seen, "the secret answer went to SetAlphaFromBoolean")
    T.eq(seen.a, 1)
    T.truthy(seen.b < 1)
    T.eq(table.concat(stub.errors, "\n"), "", "no secret compared")
    _G.UnitInParty = real
end)

local function near(a, b) return math.abs(a - b) < 1e-6 end

T.test("target parts: you and your own pet on the target are never range-dimmed by the group check", function()
    local _, ns = load({ target = mob() })
    local f = ns.Player.Target.Frame()
    local me = stub.units.player
    me.party, me.inRange = true, false
    retarget(me)
    ns.Player.Target.Range()
    T.eq(f.range.read, "none", "yourself: no group check")
    T.eq(f.frame:GetAlpha(), 1, "so no dim")
    local pet = { name = "Wolf", class = "WARRIOR", isPlayer = false, health = 50, maxHealth = 50, pct = 100,
        powerType = 2, powerToken = "FOCUS", level = 60, reaction = 5, party = true, inRange = false,
        guid = "Pet-0-1-1-1-1-0000WOLF" }
    stub.units.pet = pet
    retarget(pet)
    ns.Player.Target.Range()
    T.eq(f.range.read, "none", "your own pet: no group check")
    T.eq(f.frame:GetAlpha(), 1, "so no dim")
    stub.units.pet = nil
    retarget(ally())
    stub.units.target.party, stub.units.target.inRange = true, false
    ns.Player.Target.Range()
    T.eq(f.range.read, "read", "a party member is still range-checked")
end)

T.test("target parts: a new range alpha applies at once, the cast bar and aura rows dim with the frame", function()
    local DUI, ns = load({ target = mob({ spellRange = false }) })
    local inst = ns.Player.Target
    local f = inst.Frame()
    stub.knownSpells[133] = true
    DUI:Set("UnitFrames", "range.spell", "133")
    DUI:Set("UnitFrames", "range.alpha", 0.45)
    inst.Range()
    T.truthy(near(f.frame:GetAlpha(), 0.45), "out of range at .45")
    DUI:Set("UnitFrames", "range.alpha", 0.22)
    T.truthy(near(f.frame:GetAlpha(), 0.22), "the new alpha at once: " .. f.frame:GetAlpha())
    inst.Range()
    T.truthy(near(f.frame:GetAlpha(), 0.22), "and on the next reading")
    local S = rows(ns)
    T.truthy(near(S.debuff:GetAlpha(), 0.22), "the debuff row dims: " .. S.debuff:GetAlpha())
    T.truthy(near(S.buff:GetAlpha(), 0.22), "the buff row dims")
    local holder = inst.cast.holder
    T.truthy(near(holder:GetAlpha(), 0.22), "the cast bar dims: " .. holder:GetAlpha())

    -- The frame's fade at .5 reaches the rows with the range on top; the cast bar's own fade
    -- takes the range too.

    inst.FadePaint(f.frame, 0.5)
    T.truthy(near(f.frame:GetAlpha(), 0.11))
    T.truthy(near(S.debuff:GetAlpha(), 0.11), "the rows fade with the frame")
    inst.RangeKid(holder, 0.8)
    T.truthy(near(holder:GetAlpha(), 0.8 * 0.22), "the cast bar's own fade times the range")
    stub.units.target.spellRange = true
    inst.Range()
    T.truthy(near(S.buff:GetAlpha(), 0.5), "in range: the rows at the frame's fade")
    T.truthy(near(holder:GetAlpha(), 0.8), "the cast bar at its own fade")
end)

T.test("target parts: a secret range answer reaches the frame, the rows and the cast bar whole", function()
    local DUI, ns = load({ target = mob() })
    local inst = ns.Player.Target
    local f = inst.Frame()
    stub.knownSpells[133] = true
    DUI:Set("UnitFrames", "range.spell", "133")
    local seen = {}
    local S = rows(ns)
    for _, part in ipairs({ f.frame, S.debuff, S.buff, inst.cast.holder }) do
        local real = part.SetAlphaFromBoolean
        part.SetAlphaFromBoolean = function(self, v, a, b)
            seen[self] = issecretvalue(v)
            return real(self, v, a, b)
        end
    end
    stub.units.target.spellRange = stub.Secret(false)
    inst.Range()
    T.truthy(seen[f.frame], "the frame takes the secret whole")
    T.truthy(seen[S.debuff] and seen[S.buff] and seen[inst.cast.holder], "each part takes the secret whole")
    T.eq(table.concat(stub.errors, "\n"), "", "no secret compared")
end)

-- == Range and the full-health wait ==
--
-- Daylight UI's paintAlpha (UnitFrames.lua:6476-6508): a range answer, read or unchecked,
-- takes precedence; the full-health and mana waits (setFaded) apply only where the range gives
-- no answer. The frame, its aura rows and the cast bar take the same result whichever paint
-- comes last.

-- Records each part's last paint as text: its alpha, or the boolean pick.
local function watchPaint(parts)
    local last = {}
    for _, p in ipairs(parts) do
        local sa, sb = p.SetAlpha, p.SetAlphaFromBoolean
        p.SetAlpha = function(self, a)
            sa(self, a)
            last[self] = (issecretvalue(a) and "secret " or "") .. ("%.3f"):format(stub.Plain(a))
        end
        p.SetAlphaFromBoolean = function(self, v, a, b)
            sb(self, v, a, b)
            last[self] = ("pick(%s) %.3f %.3f"):format(issecretvalue(v) and "secret" or tostring(v), a, b)
        end
    end
    return last
end

-- One order of paints on a damaged target with the full-health wait on, fade .5, range alpha
-- .4: "fade" paints the fade then reads the range, "range" the other way round. o.curve gives
-- the client the health curve, whose answer is secret (UnitHealthPercent is SecretReturns);
-- without it the wait reads plain health. Returns the frame's, the two rows' and the cast
-- bar's last paints.
local function paintOrder(order, o)
    local wasCU, wasUHP = _G.C_CurveUtil, _G.UnitHealthPercent
    if o.curve then
        _G.C_CurveUtil = { CreateCurve = function()
            local c = { points = {} }
            function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
            function c:SetType() end
            return c
        end }
        _G.UnitHealthPercent = function(u, scaled, curve)
            if type(curve) == "table" then return stub.Secret(curve.points[1][2]) end
            return wasUHP(u, scaled, curve)
        end
    end
    local ok, got = pcall(function()
        local answer = o.answer
        if type(answer) == "nil" then answer = false end
        local DUI, ns = load({ target = mob({ spellRange = answer }) })
        local inst = ns.Player.Target
        local f = inst.Frame()
        T.truthy(inst.SetFade("fade", "fullHealth", true))
        stub.knownSpells[133] = true
        DUI:Set("UnitFrames", "range.spell", "133")
        DUI:Set("UnitFrames", "range.alpha", 0.4)
        DUI:Set("UnitFrames", "range.enabled", o.range ~= false)
        local R = rows(ns)
        local holder = inst.cast.holder
        local last = watchPaint({ f.frame, R.debuff, R.buff, holder })
        local function fade()
            inst.FadePaint(f.frame, 0.5)
            inst.RangeKid(holder, 0.5)
        end
        if order == "fade" then
            fade()
            inst.Range()
        else
            inst.Range()
            fade()
        end
        T.eq(table.concat(stub.errors, "\n"), "", "no secret compared")
        return { frame = last[f.frame], debuff = last[R.debuff], buff = last[R.buff], cast = last[holder] }
    end)
    _G.C_CurveUtil, _G.UnitHealthPercent = wasCU, wasUHP
    if not ok then error(got, 0) end
    return got
end

T.test("target parts: range takes precedence over the full-health wait in either order, plain and secret", function()
    local cases = {
        { "plain health, out of range", {}, "0.200" },
        { "plain health, in range", { answer = true }, "0.500" },
        { "secret curve, out of range", { curve = true }, "0.200" },
        { "secret curve, in range", { curve = true, answer = true }, "0.500" },
        { "secret answer", { answer = stub.Secret(false) }, "pick(secret) 0.500 0.200" },
        { "secret curve and answer", { curve = true, answer = stub.Secret(true) }, "pick(secret) 0.500 0.200" },
    }
    for _, c in ipairs(cases) do
        for _, order in ipairs({ "fade", "range" }) do
            local got = paintOrder(order, c[2])
            local at = c[1] .. ", " .. order .. " first"
            T.eq(got.frame, c[3], at .. ": the frame")
            T.eq(got.debuff, got.frame, at .. ": the debuff row matches the frame")
            T.eq(got.buff, got.frame, at .. ": the buff row matches the frame")
            T.eq(got.cast, got.frame, at .. ": the cast bar at the same fade matches the frame")
        end
    end
end)

T.test("target parts: with no range answer the full-health wait holds the frame and its rows, plain and secret", function()
    for _, order in ipairs({ "fade", "range" }) do
        local got = paintOrder(order, { range = false })
        T.eq(got.frame, "1.000", order .. " first: damaged, the wait holds the frame at its opacity")
        T.eq(got.debuff, got.frame, order .. " first: the debuff row with it")
        T.eq(got.buff, got.frame, order .. " first: the buff row with it")
        got = paintOrder(order, { range = false, curve = true })
        T.eq(got.frame, "secret 1.000", order .. " first: the curve's secret alpha whole")
        T.eq(got.debuff, got.frame, order .. " first: the debuff row takes the same curve")
        T.eq(got.buff, got.frame, order .. " first: the buff row takes the same curve")
    end
end)

-- == The swap ==

-- A real target swap goes through the PLAYER_TARGET_CHANGED event (I.Swap), not a direct
-- Range() call. The frame, its aura rows and its cast bar must still land on the same alpha
-- that way, plain or secret (owner's v12 report: on retail the body stayed lit while the
-- debuffs and cast bar faded for an out-of-range retarget in a fight).

T.test("target parts: a plain target swap to an out-of-range enemy fades the frame, its rows and its cast bar together", function()
    local DUI, ns = load({ target = mob({ spellRange = true }) })
    local inst = ns.Player.Target
    local f = inst.Frame()
    stub.knownSpells[133] = true
    DUI:Set("UnitFrames", "range.spell", "133")
    local S = rows(ns)
    retarget(mob({ name = "Other", spellRange = false }))
    local dim = DUI.API.GetSetting("UnitFrames", "range.alpha")
    T.truthy(near(f.frame:GetAlpha(), dim), "the frame fades: " .. f.frame:GetAlpha())
    T.truthy(near(S.debuff:GetAlpha(), dim), "the debuff row fades")
    T.truthy(near(inst.cast.holder:GetAlpha(), dim), "the cast bar fades")
end)

T.test("target parts: a secret target swap to an out-of-range enemy fades the frame, its rows and its cast bar together", function()
    local DUI, ns = load({ target = mob({ spellRange = true }) })
    local inst = ns.Player.Target
    local f = inst.Frame()
    stub.knownSpells[133] = true
    DUI:Set("UnitFrames", "range.spell", "133")
    local S = rows(ns)
    local seen = {}
    for _, part in ipairs({ f.frame, S.debuff, S.buff, inst.cast.holder }) do
        local real = part.SetAlphaFromBoolean
        part.SetAlphaFromBoolean = function(self, v, a, b)
            seen[self] = issecretvalue(v)
            return real(self, v, a, b)
        end
    end
    retarget(mob({ name = "Other", spellRange = stub.Secret(false) }))
    T.truthy(seen[f.frame], "the frame takes the secret whole")
    T.truthy(seen[S.debuff] and seen[S.buff] and seen[inst.cast.holder], "each part takes the secret whole")
    T.eq(table.concat(stub.errors, "\n"), "", "no secret compared")
end)

T.test("target parts: a target change ends the old unit's flash and ghost holds and starts the new one clean", function()
    local _, ns = load({ target = mob() })
    local f = ns.Player.Target.Frame()
    ns.Player.Target.Flash("WOUND")
    local m = f.health.material
    T.truthy(m.flash.kind == "hit" or m.flash.kind == nil)
    retarget(mob({ name = "Other", health = 90, pct = 90 }))
    T.isnil(m.flash.kind, "the flash ended")
    local g = f.health.ghost
    if g then
        T.falsy(g.holding, "no ghost hold carried over")
        T.falsy(g.fading)
    end
    T.eq(f.text.name:GetText(), "Other")
    T.eq(table.concat(stub.errors, "\n"), "")
end)
