local stub = require("stub")
local W = require("party_world")

local function cue(ns, i)
    local t = ns.Party.Tile(i or 1)
    local d = ns.PlayerAuras.For(t.key, t.unit, t.description.auraRules).Set().dispel
    T.truthy(d and d.container, "a client-driven dispel square")
    return d, t.Frame()
end

local function group(d) return d.container.__groups.dispel end

-- The pin builds real groups but omits the template's UNIT_AURA delivery.
-- Model one slot on the visible container's current unit. In this party
-- I can cure Magic and only my teammate can cure Curse (Forever AuraUtil).
local function client(d)
    local box, g, debuffs = d.container, group(d), {}
    T.eq(box.__template, "CustomAuraContainerTemplate")
    local eligible = {
        ["HARMFUL|RAID"] = { Magic = true },
        ["HARMFUL|RAID_PLAYER_DISPELLABLE"] = { Magic = true, Curse = true },
    }
    local function update(unit)
        g.assigned = nil
        for _, kind in ipairs(debuffs[unit] or {}) do
            if eligible[g.filter][kind] then
                g.assigned = kind
                break
            end
        end
        stub.AuraAssign(g.button, g.assigned ~= nil)
    end
    box:RegisterEvent("UNIT_AURA")
    box:SetScript("OnEvent", function(self, _, unit)
        if self:IsVisible() and self:GetUnit() == unit then update(unit) end
    end)
    update(box:GetUnit())
    return debuffs
end

T.test("party S3: the game filters for my dispels and owns the colored texture, independently of the row", function()
    local _, ns = W.Load()
    local d = cue(ns)
    local g = group(d)
    T.eq(#d.container.__groupOrder, 1)
    T.eq(g.filter, "HARMFUL|RAID")
    T.eq(g.max, 1)
    T.eq(d.container:GetUnit(), "party1")
    T.falsy(d.container:IsMouseEnabled())
    T.isnil(g.opts.candidateFilters, "a row's hidden spells cannot mask a dispel")
    for _, btn in ipairs(g.buttons) do
        T.falsy(btn:IsMouseClickEnabled())
        T.falsy(btn:IsMouseMotionEnabled())
        T.truthy(btn.__dispel.tex.__handed)
        local o = btn.__dispel.opts
        T.eq(o.style, Enum.CustomAuraButtonDispelTypeTextureStyle.CustomAsset)
        T.truthy(o.showWhenHarmful)
        T.falsy(o.showWhenHelpful)
        local colors = o.customDispelColorMap
        for _, k in ipairs({ "Magic", "Disease", "Poison", "Curse", "Bleed", "Enrage", "None" }) do
            T.truthy(o.customDispelAssetMap[k].asset and colors[k], k)
        end
        T.near(colors.Magic.r, 114 / 255)
        T.near(colors.Magic.g, 182 / 255)
        T.near(colors.Magic.b, 1)
        T.truthy(colors.Poison.g > colors.Poison.r)
    end
    W.Clean()
end)

T.test("party S3: UNIT_AURA selects my Magic past another dispeller's Curse and clears it on removal", function()
    local _, ns = W.Load()
    local d = cue(ns)
    ns.Party.Set("debuff.count", 0)
    local debuffs, g = client(d), group(d)
    local tex = g.button.__dispel.tex
    local info = { isFullUpdate = stub.Secret(true), addedAuras = stub.Secret({}) }
    stub.EnterCombat()
    debuffs.party1 = { "Curse", "Magic" }
    debuffs.party2 = { "Magic" }
    stub.FireEvent("UNIT_AURA", "party2", info)
    T.falsy(tex:IsVisible(), "another member's debuffs cannot light this tile")
    stub.FireEvent("UNIT_AURA", "party1", info)
    T.eq(g.assigned, "Magic", "first debuff I can remove")
    T.truthy(tex:IsVisible())
    debuffs.party1 = { "Curse" }
    stub.FireEvent("UNIT_AURA", "party1", info)
    T.falsy(tex:IsVisible(), "UNIT_AURA clears the square when only Curse remains")
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S3: a failed refresh after SetUnit cannot strand the cue on the intermediate member", function()
    local _, ns = W.Load()
    local d = cue(ns)
    local box, button = d.container, ns.Party.Header():GetAttribute("child1")
    local debuffs, tex = client(d), group(d).button.__dispel.tex
    local refresh = box.UpdateAllAuras
    stub.EnterCombat()
    box.UpdateAllAuras = function(self)
        self.UpdateAllAuras = refresh
        error("first refresh refused after the new token was stored")
    end
    W.Assign(button, "party2")
    T.eq(box:GetUnit(), "party2")
    T.falsy(box:IsVisible())
    local cached = d.unit
    W.Assign(button, "party1")
    stub.LeaveCombat()
    debuffs.party2 = { "Magic" }
    stub.FireEvent("UNIT_AURA", "party2")
    T.falsy(tex:IsVisible(), "party2 lit party1 after combat")
    T.eq(cached, "party2", "cache follows the token even on failure")
    T.eq(box:GetUnit(), "party1")
    debuffs.party1 = { "Magic" }
    stub.FireEvent("UNIT_AURA", "party1")
    T.truthy(tex:IsVisible(), "the original member receives aura changes again")
    T.eq(stub.lockErrors, 0)
    T.eq(#stub.errors, 1)
    T.truthy(stub.errors[1]:find("first refresh refused", 1, true), stub.errors[1])
end)

T.test("party S3: an unreadable cue token after a failed refresh needs a real reread on retry", function()
    local _, ns = W.Load()
    local d = cue(ns)
    local box, button = d.container, ns.Party.Header():GetAttribute("child1")
    local read, refresh, n = box.GetUnit, box.UpdateAllAuras, box.__refreshes
    stub.EnterCombat()
    box.UpdateAllAuras = function(self)
        self.GetUnit = function() return stub.Secret("party2") end
        error("interrupted with unreadable unit")
    end
    W.Assign(button, "party2")
    T.falsy(box:IsVisible())
    box.GetUnit, box.UpdateAllAuras = read, refresh
    W.Assign(button, "party2")
    T.truthy(box.__refreshes > n, "retry skipped the refresh")
    T.eq(d.unit, "party2")
    T.truthy(box:IsVisible())
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    T.eq(#stub.errors, 1)
    T.truthy(stub.errors[1]:find("interrupted with unreadable unit", 1, true), stub.errors[1])
end)

local function underStroke(list, x, y)
    for _, it in ipairs(list) do
        if x >= it.x and x < it.x + it.w and y >= it.y and y < it.y + it.h and it.alpha > 0 then return true end
    end
    return false
end

T.test("party S3: all 36 pixels of the square win over the aggro stroke even at 8 px and zero offset", function()
    local _, ns = W.Load()
    ns.Party.Set("dispel.size", 6)
    local at = ns.Style.PARTY.dispel
    local d, f = cue(ns)
    stub.units.party1.threat = 3
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "party1")
    local function check(expected)
        T.truthy(f.aggro.layer:IsVisible())
        local b = group(d).button
        stub.AuraVisible(b, true)
        local tex = b.__dispel.tex
        T.truthy(tex:IsVisible())
        T.near(tex:GetEffectiveAlpha(), 1)
        local layer = tex:GetParent()
        T.eq(select(2, tex:GetPoint()), layer)
        T.eq(select(2, layer:GetPoint()), d.square)
        local pt, host, rel, dx, dy = d.square:GetPoint()
        T.eq(pt, "BOTTOMLEFT", "in the corner the slant leaves whole")
        T.eq(host, f.health)
        T.eq(rel, "BOTTOMLEFT")
        local px = ns.Geometry.Px(f.frame, 1)
        local w, h = ns.Geometry.SizePx(d.square)
        local x, y = dx / px, f.px.H - dy / px - h
        T.near(x, at.x)
        T.near(f.px.H - y - h, at.y)
        T.near(w, 6)
        T.near(h, 6)
        for _, other in ipairs({ f.aggro.layer, f.text.layer, f.health.material.view.layer, f.predict.over,
                f.rail.frame, f.power, f.predict.heals }) do
            T.eq(other:GetFrameStrata(), layer:GetFrameStrata())
            T.truthy(layer:GetFrameLevel() > other:GetFrameLevel(), "cue above all tile art")
        end
        local covered, visible = 0, 0
        for col = at.x, at.x + 5 do
            for row = f.px.H - at.y - 6, f.px.H - at.y - 1 do
                local hit = underStroke(f.aggro.strokes, col, row)
                if hit then covered = covered + 1 end
                if col + 0.5 > x and col + 0.5 < x + w and row + 0.5 > y and row + 0.5 < y + h
                        and (not hit or layer:GetFrameLevel() > f.aggro.layer:GetFrameLevel()) then
                    visible = visible + 1
                end
            end
        end
        T.eq(covered, expected, "actual overlapping pixels")
        T.eq(visible, 36)
    end
    check(0)
    ns.Party.Set("aggro.size", 8)
    ns.Party.Set("aggro.offset", 0)
    ns.Party.Set("dispelTint.on", true)
    check(32)
    W.Clean()
end)

T.test("party S3: unseen members cannot light the square from an unfiltered debuff, even without range fade", function()
    local DUI, ns = W.Load()
    local d, f = cue(ns)
    local u = stub.units.party1
    DUI:Set("UnitFrames", "range.enabled", false)
    stub.EnterCombat()
    for _, seen in ipairs({ false, true, false }) do
        u.visible = seen
        stub.RunOnUpdate(f.rangeDriver, 0.25)
        T.eq(d.container:IsVisible(), seen)
    end
    W.Assign(ns.Party.Header():GetAttribute("child1"), "party2")
    T.truthy(d.container:IsVisible())
    T.eq(d.container:GetUnit(), "party2")
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S3: per-type edits, rim and optional highlight wait out aura locks and respect the last choice", function()
    local _, ns = W.Load()
    local d = cue(ns)
    local b, P = group(d).button, ns.Party
    local function magic() return b.__dispel.opts.customDispelColorMap.Magic end
    T.eq(#b.__dispels, 1)
    stub.SetRestriction("PvPMatch", true)
    P.Set("dispel.Magic", { 0.8, 0.6, 0.4 })
    P.Set("dispel.Magic", { 0.2, 0.3, 0.4 })
    P.Set("dispel.size", 9)
    P.Set("dispel.alpha", 0.69)
    P.Set("dispelRim.alpha", 0.4)
    P.Set("dispelRim.size", 2)
    P.Set("dispelRim.color", { 0.5, 0.4, 0.3 })
    P.Set("dispelTint.on", true)
    P.Set("dispelTint.alpha", 0.23)
    P.Set("dispelTint.size", 16)
    T.near(magic().r, 114 / 255)
    T.eq(#b.__dispels, 1)
    stub.SetRestriction("PvPMatch", false)
    T.near(magic().r, 0.2)
    T.near(stub.Plain(b.__dispel.tex:GetParent():GetAlpha()), 0.69)
    T.near((ns.Geometry.SizePx(d.square)), 9)
    local rim = d.buttons[b]
    T.truthy(rim.rim:GetFrameLevel() < rim.face:GetFrameLevel())
    for i = 1, 4 do
        local r, g, blue, alpha = rim[i]:GetVertexColor()
        T.near(stub.Plain(r), 0.5)
        T.near(stub.Plain(g), 0.4)
        T.near(stub.Plain(blue), 0.3)
        T.near(stub.Plain(alpha), 0.4)
    end
    T.near(select(5, rim[1]:GetPoint(1)) * ns.Player.REF, 2)
    T.eq(#b.__dispels, 2, "one square and one highlight, no duplicate registrations")
    local tint = b.__dispels[2]
    T.near(tint.opts.customDispelColorMap.Magic.g, 0.3)
    T.near(stub.Plain(tint.tex:GetParent():GetAlpha()), 0.23)
    T.truthy(tint.tex:GetParent():GetFrameLevel() < b.__dispel.tex:GetParent():GetFrameLevel())
    T.near(select(2, ns.Geometry.SizePx(d.tint)), 16)
    P.Set("dispelTint.color", { 0.83, 0.7, 0.14 })
    T.near(b.__dispels[2].opts.customDispelColorMap.Poison.r, 0.83)
    P.Set("dispelTint.color", nil)
    T.near(b.__dispels[2].opts.customDispelColorMap.Magic.r, 0.2)
    T.near(b.__dispels[2].opts.customDispelColorMap.Poison.r, ns.Style.PARTY.dispel.colors.Poison[1])
    P.Set("dispelTint.on", false)
    T.eq(#b.__dispels, 1)
    T.falsy(tint.tex:IsVisible())
    P.Set("dispel.Magic", nil)
    T.near(magic().r, 114 / 255)
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)
