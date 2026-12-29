local stub = require("stub")
local W = require("party_world")

local function active(ns, index)
    local t = ns.Party.Tile(index or 1)
    return ns.PlayerAuras.For(t.key, t.unit, t.description.auraRules).Set(), t.Frame()
end

T.test("party S3: unreadable list picks and sight answers stay out of comparisons and holder keys", function()
    local _, ns = W.Load({ on = false })
    local setting = ns.Daylight.Setting
    ns.Daylight.Setting = function(scope, path)
        if scope == "UnitFrames" and path:find("^party%.auras%.") then return stub.Secret("watch") end
        return setting(scope, path)
    end
    ns.Party.Set("buff.filter", "all")
    ns.Daylight.SetOwn("party.enabled", true)
    ns.Daylight.Setting = setting
    local s, f = active(ns)
    T.truthy(s.buff.container.__groups.buffs.opts.candidateFilters.excludeSpellIDs[1229451])
    local function unreadable()
        local visible = UnitIsVisible
        _G.UnitIsVisible = function() return stub.Secret(false) end
        local ok, err = pcall(stub.RunOnUpdate, f.rangeDriver, 0.5)
        _G.UnitIsVisible = visible
        assert(ok, err)
    end
    stub.EnterCombat()
    unreadable()
    T.truthy(s.dispel.container:IsVisible())
    stub.units.party1.visible = false
    stub.RunOnUpdate(f.rangeDriver, 0.5)
    unreadable()
    T.falsy(s.dispel.container:IsVisible())
    T.falsy(s.debuff:IsVisible(), "no split rows when flags are unavailable")
    T.truthy(s.buff:IsVisible(), "the helpful group needs no dispel flags")
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S3: a refused player-dispellable filter cannot fall back to all harmful auras", function()
    local _, ns = W.Load({ on = false })
    stub.refuseAuraFilters = { ["HARMFUL|RAID"] = true }
    ns.Daylight.SetOwn("party.enabled", true)
    stub.refuseAuraFilters = nil
    T.truthy(ns.Party.StoodIn())
    local s, f = active(ns)
    T.truthy(s.buff:IsVisible() and s.debuff:IsVisible())
    T.falsy(s.dispel.container)
    T.eq(stub.Text(f.text.percent), "86%")
    T.eq(stub.lockErrors, 0)
end)

T.test("party S3: a refused container retarget hides each stale Daylight row and its well until rebound", function()
    local _, ns = W.Load()
    local s, f = active(ns)
    local b, d = s.buff.container, s.debuff.container
    local buffUnit, debuffUnit = b.SetUnit, d.SetUnit
    ns.Party.Set("buff.wellAlpha", 0.4)
    ns.Party.Set("debuff.wellAlpha", 0.4)
    -- Point catches this error inside the pin. The public SetUnit still returns normally.
    local function refuse() error("refused row unit") end
    b.SetUnit, d.SetUnit = refuse, refuse
    stub.EnterCombat()
    W.Assign(ns.Party.Header():GetAttribute("child1"), "party2")
    T.eq(b:GetUnit(), "party1")
    T.eq(d:GetUnit(), "party1")
    T.falsy(s.buff:IsVisible() or s.debuff:IsVisible(), "previous member's rows visible")
    T.falsy(s.place.buff:IsVisible() or s.place.debuff:IsVisible())
    T.eq(s.dispel.container:GetUnit(), "party2")
    T.truthy(s.dispel.container:IsVisible())
    b.SetUnit = buffUnit
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.eq(b:GetUnit(), "party2")
    T.truthy(b:IsVisible() and s.place.buff:IsVisible())
    for _, seen in ipairs({ false, true }) do
        stub.units.party2.visible = seen
        stub.RunOnUpdate(f.rangeDriver, 0.5)
        T.falsy(d:IsVisible() or s.place.debuff:IsVisible())
    end
    d.SetUnit = debuffUnit
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.eq(d:GetUnit(), "party2")
    T.truthy(d:IsVisible() and s.place.debuff:IsVisible())
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    for _, err in ipairs(stub.errors) do T.truthy(err:find("refused row unit", 1, true), err) end
end)

T.test("party S3: test mode, a combat list change and stand-in release preserve the active unit", function()
    local DUI, ns = W.Load()
    local P = ns.Party
    local s = active(ns)
    local row, cue = s.buff, s.dispel.container
    DUI.SetTestMode(true)
    T.falsy(row:IsVisible() or cue:IsVisible())
    W.Assign(P.Header():GetAttribute("child1"), "party2")
    stub.EnterCombat()
    T.truthy(row:IsVisible() and cue:IsVisible())
    T.eq(row.container:GetUnit(), "party2")
    T.eq(cue:GetUnit(), "party2")
    DUI:Set("UnitFrames", "party.auras.buffs.hide", "none")
    T.truthy(P.Pending())
    T.eq(row, s.buff)
    stub.LeaveCombat()
    T.falsy(row:IsVisible())
    T.isnil(s.buff.container.__groups.buffs.opts.candidateFilters)
    T.eq(s.buff.container:GetUnit(), "party2")
    T.eq(s.dispel.container, cue)
    DUI:Set("UnitFrames", "party.enabled", true)
    T.falsy(P.StoodIn())
    T.falsy(s.buff:IsVisible() or cue:IsVisible())
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S3: no registration churn on ordinary repaints, and no stale holder after five repeated joins", function()
    local _, ns = W.Load()
    local P = ns.Party
    local s = active(ns)
    local buttons = s.dispel.container.__groups.dispel.buttons
    local first = buttons[1].__dispel
    P.Set("width", 254)
    P.Set("railHeight", 18)
    P.Set("debuff.side", "left")
    T.eq(buttons[1].__dispel, first, "geometry leaves client-owned textures alone")
    local button = P.Header():GetAttribute("child1")
    local row, other = s.buff, s.debuff
    stub.EnterCombat()
    for i = 1, 5 do
        local unit = i % 2 == 1 and "party2" or "party1"
        W.Assign(button, nil)
        W.Assign(button, unit)
        T.eq(row.container:GetUnit(), unit)
        T.eq(other.container:GetUnit(), unit)
        T.eq(s.dispel.container:GetUnit(), unit)
    end
    T.eq(buttons[1].__dispel, first)
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S3: a refused retarget cannot leave a previous member's square on screen", function()
    local _, ns = W.Load()
    local s, f = active(ns)
    local box, button = s.dispel.container, ns.Party.Header():GetAttribute("child1")
    local bind = box.SetUnit
    box.SetUnit = function() error("refused aura unit") end
    stub.EnterCombat()
    W.Assign(button, "party2")
    stub.RunOnUpdate(f.rangeDriver, 0.5)
    T.falsy(box:IsVisible())
    T.eq(s.buff.container:GetUnit(), "party2")
    T.truthy(s.debuff:IsVisible())
    box.SetUnit = bind
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.eq(box:GetUnit(), "party2")
    T.truthy(box:IsVisible())
    -- A new occupant of party2 needs a fresh read. SetUnit on that same
    -- token does nothing, even if the preceding read was refused.
    local refresh, n = box.UpdateAllAuras, box.__refreshes
    box.UpdateAllAuras = function() error("refused aura refresh") end
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.falsy(box:IsVisible())
    box.UpdateAllAuras = refresh
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.truthy(box.__refreshes > n, "read the replacement before showing its cue")
    T.truthy(box:IsVisible())
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
end)

T.test("party S3: a party enabled during an aura lock styles every prepared slot at creation", function()
    local _, ns = W.Load({ on = false })
    stub.SetRestriction("PvPMatch", true)
    ns.Party.Set("dispelTint.on", true)
    ns.Daylight.SetOwn("party.enabled", true)
    for i = 1, 5 do
        local s = active(ns, i)
        T.truthy(s.buff and s.debuff)
        local button = s.dispel.container.__groups.dispel.button
        T.eq(#button.__dispels, 2)
        T.eq(s.dispel.container:IsVisible(), i <= 2)
    end
    stub.SetRestriction("PvPMatch", false)
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("party S3: an unreadable permission leaves registered textures alone", function()
    local _, ns = W.Load()
    local s = active(ns)
    local b = s.dispel.container.__groups.dispel.button
    local check, registration = b.IsForbidden, b.__dispel
    b.IsForbidden = function() return stub.Secret(false) end
    ns.Party.Set("dispel.alpha", 0.67)
    T.eq(b.__dispel, registration)
    b.IsForbidden = check
    ns.Party.Set("dispel.alpha", 0.73)
    T.near(stub.Plain(b.__dispel.tex:GetParent():GetAlpha()), 0.73)
    W.Clean()
end)

T.test("party S3: range and row opacity multiply once, and a disabled well draws nothing", function()
    local _, ns = W.Load()
    local s = active(ns)
    local P, tile = ns.Party, ns.Party.Tile(1)
    T.isnil(s.place.buff)
    P.Set("buff.alpha", 0.7)
    P.Set("buff.color", { 0.18, 0.23, 0.28 })
    P.Set("buff.wellAlpha", 0.5)
    local well = s.place.buff
    T.truthy(well:IsVisible())
    local r, g, b, a = well:GetVertexColor()
    T.near(r, 0.18)
    T.near(g, 0.23)
    T.near(b, 0.28)
    T.near(a, 0.35)
    stub.units.party1.inRange = stub.Secret(false)
    tile.Range()
    T.near(stub.Plain(s.buff.container:GetAlpha()), 0.7 * 0.45)
    T.near(stub.Plain(s.debuff.container:GetAlpha()), 0.45)
    T.near(stub.Plain(s.dispel.container:GetAlpha()), 0.45)
    P.Set("buff.wellAlpha", nil)
    T.falsy(well:IsVisible())
    W.Clean()
end)
