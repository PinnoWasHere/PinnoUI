local stub = require("stub")
local H = require("pu_harness")
local W = require("raid_world")

local function set(ns, tile)
    return ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
end

T.test("raid R2: the dispel cue is the shared client slot, at the art's top left, above every layer", function()
    local _, ns = W.Load({ raid = 10 })
    local R, RA = ns.Raid, ns.Style.RAID
    local tile = R.Tile(2)
    local f = tile.Frame()
    local d = set(ns, tile).dispel
    T.truthy(d and d.container, "a client-driven dispel square")
    local g = d.container.__groups.dispel
    T.eq(g.filter, "HARMFUL|RAID")
    T.eq(g.max, 1)
    T.eq(d.container:GetUnit(), "raid2")
    T.falsy(d.container:IsMouseEnabled())
    local px = ns.Geometry.Px(f.frame, 1)
    local p, rel, rp, x, y = d.square:GetPoint(1)
    T.eq(p, "TOPLEFT")
    T.eq(rel, f.health)
    T.eq(rp, "TOPLEFT")
    T.eq(math.floor(x / px + 0.5), RA.dispel.x)
    T.eq(math.floor(-y / px + 0.5), RA.dispel.y)
    T.eq(math.floor(d.square:GetWidth() / px + 0.5), RA.dispel.size)
    T.truthy(d.level > f.aggro.layer:GetFrameLevel(), "above the aggro stroke")
    T.truthy(d.level > R.Rim(f).host:GetFrameLevel(), "above the rim")
    T.truthy(d.level > f.text.layer:GetFrameLevel(), "above the text")
    R.Set("lean", "bottom")
    p = d.square:GetPoint(1)
    T.eq(p, "TOPLEFT", "the square keeps the art's top left on a bottom lean")
    -- The square follows the member on a combat swap.
    stub.EnterCombat()
    W.Assign(R.Header(1):GetAttribute("child2"), "raid4")
    T.eq(d.container:GetUnit(), "raid4")
    stub.LeaveCombat()
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("raid R2: the cue's square, rim and highlight follow the Raid page", function()
    local _, ns = W.Load({ raid = 5 })
    local R = ns.Raid
    local s = R.Settings()
    T.eq(s["dispel.size"], ns.Style.RAID.dispel.size)
    T.eq(ns.Style.ToHex(s["dispel.Magic"]), "#72B6FF")
    R.Set("dispel.size", 8)
    R.Set("dispel.Magic", { 0.2, 0.4, 0.6 })
    local tile = R.Tile(2)
    local d = set(ns, tile).dispel
    local px = ns.Geometry.Px(tile.Frame().frame, 1)
    T.eq(math.floor(d.square:GetWidth() / px + 0.5), 8)
    T.eq(ns.Style.ToHex(d.look.square.colors.Magic), ns.Style.ToHex({ 0.2, 0.4, 0.6 }))
    R.Set("dispelTint.on", true)
    T.truthy(d.look.tint, "the highlight")
    W.Clean()
end)

T.test("raid R2: the buff row starts off, and rows take counts, anchors and offsets", function()
    local _, ns = W.Load({ raid = 5 })
    local R = ns.Raid
    local tile = R.Tile(2)
    local S = set(ns, tile)
    T.isnil(S.buff, "no buff row by default")
    R.Set("debuff.count", 0)
    T.falsy(S.debuff and S.debuff:IsShown(), "no debuff row")
    R.Set("debuff.count", 2)
    R.Set("debuff.x", 0)
    T.truthy(S.debuff, "a debuff row")
    T.eq(S.debuff.unit or S.debuff.__unit or "raid2", "raid2")
    local f = tile.Frame()
    local px = ns.Geometry.Px(f.frame, 1)
    R.Set("debuff.anchor", "center")
    local p, rel, rp, x0 = S.debuff:GetPoint(1)
    T.eq(rel, f.frame)
    T.eq(rp, "CENTER", "centered on the tile")
    R.Set("debuff.x", 6)
    local _, _, _, x1, y1 = S.debuff:GetPoint(1)
    T.near((x1 - x0) * S.debuff:GetScale() / px, 6, 0.01, "X moves only this row")
    R.Set("debuff.y", -4)
    local _, _, _, _, y2 = S.debuff:GetPoint(1)
    T.near((y2 - y1) * S.debuff:GetScale() / px, -4, 0.01)
    T.eq(p, "TOPLEFT")
    R.Set("debuff.count", 0)
    T.falsy(S.debuff and S.debuff:IsShown(), "count zero hides the row")
    W.Clean()
end)

T.test("raid R2: one private anchor per member, centered, registered for its unit and released", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    local tile = R.Tile(3)
    local actual = W.Private(tile.Frame().frame)
    T.eq(T.count(actual), 1, "one private slot")
    for _, a in pairs(actual) do
        T.eq(a.unitToken, "raid3")
        T.eq(a.auraIndex, 1)
        T.eq(a.iconInfo.borderScale, 0)
        local p, rel, rp = a.parent:GetPoint(1)
        T.eq(p, "CENTER")
        T.eq(rel, tile.Frame().frame)
        T.eq(rp, "CENTER")
        T.truthy(a.parent:GetFrameLevel() > tile.Frame().aggro.layer:GetFrameLevel(), "over aggro")
    end
    -- A swap in a fight hides the old icon now and registers the new member after it.
    stub.EnterCombat()
    W.Assign(R.Header(1):GetAttribute("child3"), "raid5")
    stub.LeaveCombat()
    stub.RunTimers()
    for _, a in pairs(W.Private(tile.Frame().frame)) do T.eq(a.unitToken, "raid5") end
    ns.Daylight.SetOwn("raid.enabled", false)
    stub.RunTimers()
    T.eq(T.count(W.Private(tile.Frame().frame)), 0, "switching the raid off releases every ID")
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

T.test("raid R2: the private slots fade in, and go at once when the member changes in a fight", function()
    stub.timeAnimations = true
    local DUI, ns = W.Load({ raid = 10 })
    DUI:Set("general", "motion", true)
    ns.Raid.Set("private.alpha", 0.5)
    local tile = ns.Raid.Tile(3)
    ns.Daylight.SetOwn("raid.enabled", false)
    stub.RunTimers()
    ns.Daylight.SetOwn("raid.enabled", true)
    local host
    for _ = 1, 10 do
        for _, a in pairs(W.Private(tile.Frame().frame)) do host = a.parent:GetParent() end
        if host then break end
        stub.RunTimers()
    end
    T.truthy(host, "fixture: a slot is registered")
    local function alpha() return stub.Plain(host:GetAlpha()) end
    T.eq(alpha(), 0, "not at once")
    H.StepFile("Passage%.lua$", ns.Passage.Seconds() / 2)
    T.truthy(alpha() > 0 and alpha() < 0.5, "coming in: " .. alpha())
    H.StepFile("Passage%.lua$", 1)
    T.eq(alpha(), 0.5, "it ends at the row's own opacity")
    stub.EnterCombat()
    W.Assign(ns.Raid.Header(1):GetAttribute("child3"), "raid5")
    T.falsy(host:IsShown(), "no other member's aura is left to see")
    stub.LeaveCombat()
    stub.timeAnimations = nil
    W.Clean()
end)

T.test("raid R2: a refused private removal stays outstanding and retries after the raid stops", function()
    local _, ns = W.Load({ raid = 5 })
    local holder = ns.Raid.Holder()
    T.eq(T.count(W.Private(holder)), 5)
    local remove = C_UnitAuras.RemovePrivateAuraAnchor
    local refused = 0
    C_UnitAuras.RemovePrivateAuraAnchor = function(id)
        if refused == 0 then
            refused = 1
            error("refused private removal")
        end
        return remove(id)
    end
    local ok, problem = pcall(function()
        ns.Daylight.SetOwn("raid.enabled", false)
        T.eq(refused, 1)
        T.eq(T.count(W.Private(holder)), 1, "the refused ID stays outstanding")
        stub.RunTimers()
    end)
    C_UnitAuras.RemovePrivateAuraAnchor = remove
    assert(ok, problem)
    T.eq(T.count(W.Private(holder)), 0, "the refused ID is retried")
    for _, err in ipairs(stub.errors) do T.truthy(err:find("refused private removal", 1, true), err) end
end)
