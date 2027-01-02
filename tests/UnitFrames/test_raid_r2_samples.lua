local stub = require("stub")
local W = require("raid_world")

local function test(DUI, on)
    DUI.SetTestMode(on)
    stub.RunTimers()
    stub.RunTickers()
end

local function count(R)
    local n = 0
    while R.Sample(n + 1) do n = n + 1 end
    return n
end

local function state(ns, tile)
    local f = tile.Frame()
    return stub.Text(f.text.percent), f
end

T.test("raid R2: /dui test shows twenty mixed samples, the player first with real name and class", function()
    local DUI, ns = W.Load({ raid = 10 })
    DUI:Set("UnitFrames", "range.enabled", true)
    local R = ns.Raid
    test(DUI, true)
    T.eq(count(R), 20, "twenty by default")
    local first = R.Sample(1).Frame()
    T.eq(stub.Text(first.text.name), stub.units.player.name, "the player's real name")
    T.eq(ns.Style.ToHex(first.material.from), ns.Style.ToHex(ns.Style.M028.classes[stub.units.player.class][1]),
        "the player's real class")
    local seen, classes, roles = {}, {}, {}
    for i = 1, 20 do
        local tile = R.Sample(i)
        local word, f = state(ns, tile)
        for _, s in ipairs({ "DEAD", "GHOST", "OFFLINE" }) do
            if word == ns.Daylight.Text(s) then seen[s] = (seen[s] or 0) + 1 end
        end
        if f.aggro and f.aggro.layer:IsVisible() then seen.aggro = (seen.aggro or 0) + 1 end
        if stub.Plain(f.frame:GetAlpha()) < 1 then seen.far = (seen.far or 0) + 1 end
        local d = ns.PlayerAuras.For(tile.key, tile.unit, "party").Set().dispel
        if d and d.sample and d.sample:IsVisible() then seen.dispel = (seen.dispel or 0) + 1 end
        local fx = R.Fixture(i)
        classes[select(2, fx.UnitClass(fx.unit))] = true
        if fx.role then roles[fx.role] = true end
    end
    T.eq(seen.DEAD, 1, "one dead")
    T.eq(seen.GHOST, 1, "one ghost")
    T.eq(seen.OFFLINE, 1, "one offline")
    T.eq(seen.aggro, 1, "one aggro")
    T.eq(seen.far, 1, "one out of range")
    T.eq(seen.dispel, 1, "one dispellable debuff")
    T.truthy(T.count(classes) >= 8, "mixed classes")
    T.truthy(roles.TANK and roles.HEALER and roles.DAMAGER, "mixed roles")
    T.falsy(R.Tile(1).Frame().frame:IsVisible(), "live art hidden")
    test(DUI, false)
    T.isnil(R.Sample(1))
    W.Clean()
end)

-- R3: the count follows the Raid page's size pick (raid-r3.yaml), not Daylight UI's own pages.
T.test("raid R2: the samples follow the Raid page's size", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    for _, n in ipairs({ 40, 10, 20 }) do
        T.truthy(R.SetEditing(n))
        test(DUI, true)
        T.eq(count(R), n)
        test(DUI, false)
    end
    W.Clean()
end)

T.test("raid R2: samples respect the groups shown, the part's checkbox and sorting", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    R.Set("groups", 3, 20)
    test(DUI, true)
    T.eq(count(R), 15, "three groups")
    R.Set("sortBy", "role")
    stub.RunTickers()
    local first = stub.Text(R.Sample(1).Frame().text.name)
    T.eq(first, stub.units.player.name, "the player stays first")
    local rank = { TANK = 1, HEALER = 2, DAMAGER = 3 }
    for gi = 1, 3 do
        local last = 0
        for j = gi == 1 and 2 or 1, 5 do
            local fx = R.Fixture((gi - 1) * 5 + j)
            T.truthy(rank[fx.role] >= last, "role order in group " .. gi)
            last = rank[fx.role]
        end
    end
    DUI.SetTestPartShown("plugin.PenUltimateUI.raid", false)
    stub.RunTickers()
    T.isnil(R.Sample(1), "unticked part shows no samples")
    DUI.SetTestPartShown("plugin.PenUltimateUI.raid", true)
    test(DUI, false)
    W.Clean()
end)
