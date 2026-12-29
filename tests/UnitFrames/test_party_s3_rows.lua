local stub = require("stub")
local W = require("party_world")

local function rows(ns, i)
    local tile = ns.Party.Tile(i)
    T.truthy(tile.opts.auras, "the member uses the factory's aura set")
    return ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
end

-- As in test_target_range.lua, the client's composition stops at the
-- AuraContainer. The stub's GetEffectiveAlpha walks on through the holder.
local function composed(region)
    local a = 1
    while region do
        a = a * stub.Plain(region:GetAlpha())
        if region:GetObjectType() == "AuraContainer" then return a end
        region = region:GetParent()
    end
    error("live aura outside a container")
end

T.test("party S3: live icons and timers use row opacity times the member fade and range exactly once", function()
    local DUI, ns = W.Load()
    local P, s, tile = ns.Party, rows(ns, 1), ns.Party.Tile(1)
    local function check(buff, debuff, member)
        for _, kind in ipairs({ "buff", "debuff" }) do
            local row = s[kind]
            local want = (kind == "buff" and buff or debuff) * member
            for _, g in pairs(row.container.__groups) do
                if g.max > 0 then
                    local b = g.button
                    stub.AuraAssign(b, true)
                    T.truthy(b.__icon:IsVisible())
                    T.near(composed(b.__icon), want, 1e-6, kind .. " live icon")
                    T.near(composed(b.__time), want, 1e-6, kind .. " timer")
                end
            end
        end
        T.near(composed(s.dispel.container.__groups.dispel.button.__dispel.tex), member, 1e-6, "independent cue")
    end
    P.Set("buff.alpha", 0)
    check(0, 1, 1)
    P.Set("buff.alpha", 0.7)
    P.Set("debuff.alpha", 0)
    check(0.7, 0, 1)
    P.Set("debuff.alpha", 0.6)
    stub.units.party1.inRange = stub.Secret(false)
    tile.Range()
    check(0.7, 0.6, 0.45)
    tile.FadePaint(tile.Frame().frame, 0.8)
    check(0.7, 0.6, 0.8 * 0.45)
    P.Set("buff.alpha", 0.4)
    P.Set("debuff.grow", "left")
    check(0.4, 0.6, 0.8 * 0.45)
    stub.EnterCombat()
    stub.units.party1.inRange = stub.Secret(true)
    tile.Range()
    check(0.4, 0.6, 0.8)
    stub.LeaveCombat()
    DUI:Set("UnitFrames", "range.enabled", false)
    P.Set("debuff.grow", nil)
    check(0.4, 0.6, 0.8)
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S3: each slot has public Daylight holders with real client groups and the player's lists", function()
    local DUI, ns = W.Load({ on = false })
    DUI:Set("UnitFrames", "auraLists.watch.spells", "21562 17")
    DUI:Set("UnitFrames", "party.auras.buffs.only", "watch")
    DUI:Set("UnitFrames", "party.auras.debuffs.hide", "none")
    ns.Daylight.SetOwn("party.enabled", true)
    for i = 1, 5 do
        local S = rows(ns, i)
        local buff, debuff = S.buff, S.debuff
        for _, row in ipairs({ buff, debuff }) do
            T.truthy(row.container:GetName():find("^DaylightUIPluginAuras"), "pinned me.AuraRow")
            T.eq(row.container:GetParent(), row)
            T.eq(row.container:GetPoint(1) and select(2, row.container:GetPoint(1)), row == buff and debuff.container or row)
            T.eq(row:IsVisible(), i <= 2)
            T.truthy(row:GetNumPoints() > 0, "place the public holder")
            if i <= 2 then T.eq(row.container:GetUnit(), "party" .. i) end
        end
        local b, d = buff.container.__groups.buffs, debuff.container.__groups
        T.eq(b.filter, "HELPFUL")
        T.eq(b.max, 4)
        T.eq(d.mine.max, 3)
        T.eq(d.cure.max, 3)
        T.eq(d.rest.max, 3)
        T.truthy(d.cure.filter:find("RAID_PLAYER_DISPELLABLE", 1, true))
        T.truthy(b.button.__icon and d.rest.button.__time, "Daylight icon and timer")
        T.truthy(b.opts.candidateFilters.includeSpellIDs[21562])
        T.truthy(b.opts.candidateFilters.excludeSpellIDs[1229451])
        T.isnil(d.rest.opts.candidateFilters)
    end
    T.isnil(ns.Layout.Peek("party"), "no copies of the player's choices")
    local s = rows(ns, 1)
    local old = s.buff
    DUI:Set("UnitFrames", "party.auras.buffs.only", "none")
    T.falsy(old:IsVisible())
    T.isnil(s.buff.container.__groups.buffs.opts.candidateFilters.includeSpellIDs)
    DUI:Set("UnitFrames", "party.auras.debuffs.hide", "hidden")
    T.truthy(s.debuff.container.__groups.rest.opts.candidateFilters.excludeSpellIDs[1229451])
    DUI:Set("UnitFrames", "auraLists.hidden.spells", "17 116")
    T.truthy(s.buff.container.__groups.buffs.opts.candidateFilters.excludeSpellIDs[116])
    T.truthy(s.debuff.container.__groups.mine.opts.candidateFilters.excludeSpellIDs[17])
    W.Clean()
end)

T.test("party S3: combat reassignment, new occupant at one token, an empty slot and a mid-fight join", function()
    local _, ns = W.Load()
    local P, h = ns.Party, ns.Party.Header()
    local s, spare = rows(ns, 1), rows(ns, 4)
    local b, d, c = s.buff, s.debuff, s.dispel.container
    local extra, extraCue = spare.debuff, spare.dispel.container
    local function unit(u)
        for _, box in ipairs({ b.container, d.container, c }) do
            T.eq(box:GetUnit(), u)
            T.truthy(box:IsVisible())
        end
    end
    unit("party1")
    stub.EnterCombat()
    W.Assign(h:GetAttribute("child1"), "party2")
    unit("party2")
    local n, m, k = b.container.__refreshes, d.container.__refreshes, c.__refreshes
    stub.units.party2 = W.Member("Storm", "MAGE", 90)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.truthy(b.container.__refreshes > n and d.container.__refreshes > m and c.__refreshes > k)
    W.Assign(h:GetAttribute("child1"), nil)
    T.falsy(b:IsVisible())
    T.falsy(d:IsVisible())
    T.falsy(c:IsVisible())
    W.Assign(h:GetAttribute("child1"), "party1")
    unit("party1")
    stub.units.party4 = W.Member("Wind", "PRIEST", 93)
    W.Assign(h:GetAttribute("child4"), "party4")
    T.eq(spare.debuff, extra)
    T.eq(extra.container:GetUnit(), "party4")
    T.eq(extraCue:GetUnit(), "party4")
    T.truthy(extra:IsVisible() and extraCue:IsVisible())
    T.truthy(P.Set("buff.count", 6))
    T.truthy(P.Set("buff.count", 2))
    T.truthy(P.Pending())
    T.eq(s.buff, b)
    T.eq(s.debuff, d)
    T.eq(s.dispel.container, c)
    stub.LeaveCombat()
    T.eq(s.buff.container.__groups.buffs.max, 2)
    T.falsy(b:IsVisible())
    T.eq(s.debuff, d)
    T.eq(s.dispel.container, c)
    T.eq(stub.lockErrors, 0)
    ns.Daylight.SetOwn("party.enabled", false)
    T.falsy(s.buff:IsVisible() or s.debuff:IsVisible() or c:IsVisible())
    W.Clean()
end)

T.test("party S3: a replacement header button gets its own holders and no orphan can take the new token", function()
    local _, ns = W.Load()
    local h, s = ns.Party.Header(), rows(ns, 1)
    local old, oldRow, oldCue = h:GetAttribute("child1"), s.buff, s.dispel.container
    local b = CreateFrame("Button", nil, h, h:GetAttribute("template"))
    h:SetAttributeNoHandler("child1", b)
    ns.Party.Apply()
    W.Assign(b, "party2")
    local current = rows(ns, 1)
    T.truthy(current.buff ~= oldRow)
    T.falsy(oldRow:IsVisible() or oldCue:IsVisible())
    W.Assign(old, "party1")
    T.eq(current.buff.container:GetUnit(), "party2")
    T.eq(current.dispel.container:GetUnit(), "party2")
    T.truthy(current.buff:IsVisible())
    W.Clean()
end)

T.test("party S3: holder reuse across cosmetic edits, zero count and a return to the first layout", function()
    local _, ns = W.Load()
    local P, s = ns.Party, rows(ns, 1)
    local b, d = s.buff, s.debuff
    P.Set("aggro.offset", 0)
    P.Set("width", 280)
    P.Set("buff.side", "left")
    P.Set("buff.gap", 14)
    P.Set("buff.alpha", 0.67)
    P.Set("buff.color", { 0.3, 0.1, 0.2 })
    P.Set("buff.wellAlpha", 0.4)
    T.eq(s.buff, b)
    T.near(composed(b.container.__groups.buffs.button.__icon), 0.67)
    T.eq(s.debuff, d)
    P.Set("buff.count", 0)
    T.falsy(b:IsVisible())
    T.truthy(d:IsVisible() and s.dispel.container:IsVisible())
    P.Set("buff.count", nil)
    T.eq(s.buff, b)
    T.truthy(b:IsVisible())
    P.Set("debuff.grow", "left")
    T.falsy(d:IsVisible())
    T.eq(s.debuff.container.__groups.cure.max, 3)
    P.Set("debuff.grow", nil)
    T.eq(s.debuff, d)
    T.truthy(d:IsVisible())
    W.Clean()
end)
