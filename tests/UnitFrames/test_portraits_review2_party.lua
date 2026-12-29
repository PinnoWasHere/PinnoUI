local stub = require("stub")
local W = require("party_world")
local drawn = require("drawn")

-- Review round 2 (docs/tasks/p3-portraits-review2.md) for Party: painted strokes at the pitch
-- (4), the master switch in a fight with a large portrait (7) and the alignment and Y the player
-- sets (10). The fake header places no button, so each test stacks the members as the header
-- does: each under the last, yOffset apart.

local REF = 1.2
local LONG = "Wolfeschlegelsteinhausenbergerdorff"

local function partOf(tile)
    for _, p in ipairs(tile.Parts() or {}) do
        if p.Box then return p end
    end
end

local function overlap(a, b)
    return a.l < b.r - 1e-6 and b.l < a.r - 1e-6 and a.b < b.t - 1e-6 and b.b < a.t - 1e-6
end

local function load(o)
    local DUI, ns = W.Load(o)
    ns.Daylight.SetOwn("portraits.enabled", true)
    return DUI, ns
end

-- Stacks the header's buttons as SecureGroupHeaderTemplate does.
local function stack(ns)
    local header = ns.Party.Header()
    local prev
    for i = 1, 3 do
        local b = header:GetAttribute("child" .. i)
        if b then
            b:ClearAllPoints()
            if prev then
                b:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, header:GetAttribute("yOffset"))
            else
                b:SetPoint("TOPLEFT", header, "TOPLEFT", 0, 0)
            end
            prev = b
        end
    end
end

-- A member's portrait as painted (its box and the stroke's outer half past it, in whole px),
-- screen units.
local function painted(ns, tile)
    local f = tile.Frame()
    local r = drawn.own(partOf(tile).Box())
    local edge = ns.mod.db.portraits.edgeSize * f.px.k / REF / 2
    local e = math.ceil(edge - 1e-9) * ns.Geometry.Px(f.frame, 1) * f.frame:GetEffectiveScale()
    return { l = r.l - e, r = r.r + e, t = r.t + e, b = r.b - e }
end

-- Every region a member's aura rows draw: the rows, each private slot, the dispel square and tint.
local function rows(ns, tile)
    local out = {}
    local A = ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules)
    local S = A and A.Set()
    if not S then return out end
    for _, kind in ipairs({ "buff", "debuff" }) do
        if S[kind] and S[kind]:IsVisible() then out[kind] = S[kind] end
    end
    for i, slot in ipairs(S.private and S.private.slots or {}) do
        if slot:IsVisible() then out["private" .. i] = slot end
    end
    local d = S.dispel
    if d then
        for _, key in ipairs({ "square", "tint" }) do
            if d[key] and d[key]:IsVisible() then out["dispel." .. key] = d[key] end
        end
    end
    return out
end

T.test("party portraits review2 4: neighbors' painted portraits at the largest size overlap, the pitch held at the set spacing (D14)", function()
    for _, edge in ipairs({ 1.5, 6 }) do
        local _, ns = load()
        ns.Daylight.SetOwn("portraits.edgeSize", edge)
        ns.Daylight.SetOwn("portraits.partySize", 96)
        ns.Party.Set("spacing", 10)
        stack(ns)
        local a, b = painted(ns, ns.Party.Tile(1)), painted(ns, ns.Party.Tile(2))
        T.truthy(overlap(a, b), edge .. " px edge: " .. a.b .. " over " .. b.t)
        W.Clean()
    end
end)

T.test("party portraits review2 7: the master switch in a fight keeps the portrait, pitch and rows", function()
    local _, ns = load()
    ns.Daylight.SetOwn("portraits.partySize", 96)
    ns.Party.Set("debuff.side", "left")
    local tile = ns.Party.Tile(1)
    local box = partOf(tile).Box()
    local header = ns.Party.Header()
    local pitch, gap = header:GetAttribute("yOffset"), tile.Store()["debuff.gap"]
    T.truthy(box:IsShown())
    stub.EnterCombat()
    ns.Daylight.SetOwn("enabled", false)
    stub.FireEvent("PORTRAITS_UPDATED")
    T.truthy(box:IsShown(), "the portrait stays while the layout does")
    T.eq(header:GetAttribute("yOffset"), pitch, "the pitch stays")
    T.eq(tile.Store()["debuff.gap"], gap, "the rows keep their room")
    stub.LeaveCombat()
    stub.RunTimers()
    T.falsy(box:IsVisible(), "gone after the fight")
    W.Clean()
end)

T.test("party portraits review2 10: rows on the name short of the portrait leave its height and Y", function()
    local _, ns = load()
    stub.units.party1.name = LONG
    ns.Daylight.SetOwn("portraits.partySide", "right")
    ns.Daylight.SetOwn("portraits.partySize", 32)
    local tile = ns.Party.Tile(1)
    tile.Swap()
    T.truthy(tile.Store().rows.private.name, "the private slots stand on the name")
    local function top() return select(5, partOf(tile).Box():GetPoint(1)) end
    ns.Daylight.SetOwn("portraits.partyAlign", "center")
    local center = top()
    ns.Daylight.SetOwn("portraits.partyAlign", "top")
    local onTop = top()
    T.truthy(onTop > center + 1e-6, "the top edge sits higher than centered: " .. onTop .. " vs " .. center)
    ns.Daylight.SetOwn("portraits.partyY", 60)
    T.truthy(top() > onTop + 1e-6, "Y moves it up")
    -- The slots end short of the portrait even with the widest name.
    stack(ns)
    local pr = painted(ns, tile)
    for name, r in pairs(rows(ns, tile)) do
        local rr = drawn.own(r)
        T.falsy(rr and overlap(pr, rr), "its own " .. name)
    end
    W.Clean()
end)
