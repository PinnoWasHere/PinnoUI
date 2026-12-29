local stub = require("stub")
local W = require("party_world")

local function shown(tile)
    local a = tile.Frame().aggro
    return a and a.layer:IsVisible() or false
end

T.test("party S2: readable tanking alone lights a member, secret threat clears the outline without inspecting it", function()
    local _, ns = W.Load()
    local one, two, u = ns.Party.Tile(1), ns.Party.Tile(2), stub.units.party1
    stub.EnterCombat()
    for _, v in ipairs({ 0, 1, 2, 3, stub.Secret(3), 2, stub.Secret(0), 1 }) do
        u.threat = v
        stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "party1")
        T.eq(shown(one), not issecretvalue(v) and (v == 2 or v == 3))
        T.falsy(shown(two))
        T.eq(ns.Style.ToHex(one.Frame().material.border.color), ns.Style.ToHex(ns.Style.COMIC.ink), "the ink edge stays")
    end
    u.threat = 3
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "player")
    T.truthy(shown(one))
    u.threat = nil
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", stub.Secret("party1"))
    T.falsy(shown(one))
    u.threat = 2
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "party1")
    T.truthy(shown(one))
    u.threat = nil
    stub.LeaveCombat()
    T.falsy(shown(one), "a fight's end rereads threat")
    W.Clean()
end)

T.test("party S2: aggro follows the current living occupant and never queries an empty slot", function()
    local _, ns = W.Load()
    local tile, button = ns.Party.Tile(1), ns.Party.Header():GetAttribute("child1")
    stub.units.party1.threat = 3
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    T.truthy(shown(tile))
    stub.EnterCombat()
    stub.units.party1.dead = true
    stub.FireEvent("UNIT_HEALTH", "party1")
    T.falsy(shown(tile))
    stub.units.party1.dead = false
    stub.FireEvent("UNIT_FLAGS", "party1")
    T.truthy(shown(tile))
    W.Assign(button, "party2")
    T.falsy(shown(tile))
    stub.units.party2.threat = 2
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "party2")
    T.truthy(shown(tile))
    W.Assign(button, nil)
    T.falsy(tile.Frame().events:IsEventRegistered("UNIT_THREAT_SITUATION_UPDATE"))
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "player")
    T.falsy(shown(tile))
    stub.LeaveCombat()
    W.Clean()
end)

-- Sum coverage within a column or row. The contour must leave the ink rim in
-- place, with the outer stroke running parallel to the cut, including at its foot.
local function coverage(items, x, y)
    local a = 0
    for _, it in ipairs(items) do
        if it.x <= x and x < it.x + it.w and it.y <= y and y < it.y + it.h then a = a + it.alpha end
    end
    return a
end

T.test("party S2: the red 2.5 px stroke stands its offset outside the slanted body, independently editable", function()
    local _, ns = W.Load()
    local P, u = ns.Party, stub.units.party1
    for key, v in pairs({ width = 224, height = 30, bevel = 14, ["aggro.offset"] = 4 }) do T.truthy(P.Set(key, v)) end
    local tile = P.Tile(1)
    u.threat = 3
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "party1")
    local f, a = tile.Frame(), tile.Frame().aggro
    T.truthy(shown(tile))
    T.eq(a.layer:GetParent(), f.health)
    T.truthy(a.layer:GetFrameLevel() > f.health.material.view.layer:GetFrameLevel())
    local list = a.strokes
    T.eq(ns.Style.ToHex(list.colors.matBorder), "#F15B54")
    T.near(coverage(list, 80, -6), 0.25)
    T.near(coverage(list, 80, -5), 1)
    T.near(coverage(list, 80, -4), 1)
    T.near(coverage(list, 80, -3), 0.25)
    T.near(coverage(list, 80, -2), 0)
    T.near(coverage(list, 80, 33), 1)
    T.near(coverage(list, 1, 16), 1, 1e-6, "the left end's slant")
    T.near(coverage(list, -3, 25), 1)
    T.near(coverage(list, 225, 5), 1, 1e-6, "the right end's slant")
    T.near(coverage(list, 216, 25), 1)
    T.near(coverage(list, 225, 25), 0)
    T.truthy(next(a.jk), "a drawn outline, not just a plan")
    P.Set("aggro.color", ns.Style.Hex("123456"))
    P.Set("aggro.alpha", 0.6)
    P.Set("aggro.offset", 6)
    P.Set("aggro.size", 2)
    P.Set("bevel", 0)
    P.Set("width", 240)
    T.eq(ns.Style.ToHex(a.strokes.colors.matBorder), "#123456")
    T.near(coverage(a.strokes, 245, 12), 0.6)
    T.near(coverage(a.strokes, 246, 12), 0.6)
    T.near(coverage(a.strokes, 247, 12), 0)
    P.Set("aggro.size", 0)
    T.falsy(shown(tile))
    P.Set("aggro.size", nil)
    T.truthy(shown(tile))
    P.Set("aggro.alpha", 0)
    T.falsy(shown(tile))
    W.Clean()
end)
