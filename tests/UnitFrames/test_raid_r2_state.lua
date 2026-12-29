local stub = require("stub")
local W = require("raid_world")

-- The masked texture the game draws: the whole well, no class fill, no stripes.
local function body(ns, tile, state, color, alpha)
    local f = tile.Frame()
    local m = f.health.material
    T.eq(stub.Text(f.text.percent), ns.Daylight.Text(state:upper()))
    T.truthy(f.text.percent:IsShown())
    local rgba = { m.well:GetVertexColor() }
    T.eq(ns.Style.ToHex(rgba), ns.Style.ToHex(color), state .. " well")
    T.near(rgba[4], alpha, 1e-6, state .. " opacity")
    T.eq(m.fill:IsShown(), false, state .. " class fill")
    T.eq(m.accents.frame:IsShown(), false, state .. " stripes")
end

for _, state in ipairs({ "dead", "ghost", "offline" }) do
    T.test("raid R2: " .. state .. " fills the whole well, takes its own color and recovers", function()
        local _, ns = W.Load({ raid = 10 })
        local R, u = ns.Raid, stub.units.raid3
        local tile = R.Tile(3)
        local f = tile.Frame()
        local event = state == "offline" and "UNIT_CONNECTION" or "UNIT_FLAGS"
        u[state] = true
        stub.FireEvent(event, "raid3")
        body(ns, tile, state, ns.Style.RAID.well, 1)
        local own = ns.Style.Hex("512221")
        R.Set("state." .. state .. ".color", own)
        R.Set("state." .. state .. ".alpha", 0.6)
        body(ns, tile, state, own, 0.6)
        T.near(f.powerMat.alpha, R.Settings()["state.fillAlpha"], 1e-6, "the strip dims")
        R.Set("state." .. state .. ".color", nil)
        R.Set("well.color", ns.Style.Hex("293845"))
        body(ns, tile, state, ns.Style.Hex("293845"), 0.6)
        u[state] = false
        stub.FireEvent(event, "raid3")
        T.truthy(f.health.material.fill:IsShown(), "the class fill returns")
        T.near(f.powerMat.alpha, 1)
        T.truthy(stub.Text(f.text.percent):find("%%"), "the percent returns")
        W.Clean()
    end)
end

T.test("raid R2: the state word takes its own color, opacity and size", function()
    local _, ns = W.Load({ raid = 5 })
    local R, u = ns.Raid, stub.units.raid2
    local f = R.Tile(2).Frame()
    u.dead = true
    stub.FireEvent("UNIT_HEALTH", "raid2")
    R.Set("state.color", { 0.9, 0.2, 0.2 })
    R.Set("state.alpha", 0.5)
    R.Set("state.size", 12)
    local r, g, b = f.text.percent:GetTextColor()
    T.eq(ns.Style.ToHex({ stub.Plain(r), stub.Plain(g), stub.Plain(b) }), ns.Style.ToHex({ 0.9, 0.2, 0.2 }))
    T.near(stub.Plain(f.text.percent:GetAlpha()), 0.5)
    T.near(f.boxes.percent.px, 12)
    W.Clean()
end)

T.test("raid R2: an out-of-range member fades as a whole tile and comes back", function()
    local DUI, ns = W.Load({ raid = 5 })
    DUI:Set("UnitFrames", "range.enabled", true)
    local tile, u = ns.Raid.Tile(4), stub.units.raid4
    u.inRange = false
    tile.Range()
    T.near(stub.Plain(tile.Frame().frame:GetAlpha()), 0.45)
    u.inRange = true
    tile.Range()
    T.eq(stub.Plain(tile.Frame().frame:GetAlpha()), 1)
    T.eq(stub.Plain(ns.Raid.Tile(1).Frame().frame:GetAlpha()), 1, "the player never fades")
    W.Clean()
end)

local function aggro(tile)
    local a = tile.Frame().aggro
    return a and a.layer:IsVisible() or false
end

T.test("raid R2: readable aggro lights an outline inside the tile, over the rim, under the text", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    local tile, other, u = R.Tile(2), R.Tile(3), stub.units.raid2
    stub.EnterCombat()
    for _, v in ipairs({ 0, 3, stub.Secret(3), 2, 1 }) do
        u.threat = v
        stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "raid2")
        T.eq(aggro(tile), not issecretvalue(v) and (v == 2 or v == 3))
        T.falsy(aggro(other))
    end
    u.threat = 3
    stub.FireEvent("UNIT_THREAT_SITUATION_UPDATE", "raid2")
    local f = tile.Frame()
    local a, g = f.aggro, f.px
    T.truthy(#a.strokes > 0)
    -- 032 A: a 3 px stroke clipped to the tile, so it lies inside the whole tile.
    local bottom = 0
    for _, s in ipairs(a.strokes) do
        T.truthy(s.x >= -0.01 and s.y >= -0.01 and s.x + s.w <= g.W + 0.01 and s.y + s.h <= g.frameH + 0.01,
            "inside the tile")
        bottom = math.max(bottom, s.y + s.h)
    end
    T.truthy(bottom > g.H, "around the strip too")
    T.truthy(a.layer:GetFrameLevel() > R.Rim(f).host:GetFrameLevel(), "over the rim")
    T.truthy(a.layer:GetFrameLevel() < f.text.layer:GetFrameLevel(), "under the text")
    T.eq(ns.Style.ToHex(a.strokes.colors.matBorder), "#F15B54")
    u.dead = true
    stub.FireEvent("UNIT_HEALTH", "raid2")
    T.falsy(aggro(tile), "no aggro on the dead")
    u.dead = false
    stub.LeaveCombat()
    R.Set("aggro.color", { 0.2, 0.9, 0.2 })
    R.Set("aggro.size", 1)
    T.eq(ns.Style.ToHex(f.aggro.strokes.colors.matBorder), ns.Style.ToHex({ 0.2, 0.9, 0.2 }))
    T.truthy(aggro(tile))
    W.Clean()
end)

T.test("raid R2: heals and absorbs follow the recipient, the switch and the drain", function()
    local DUI, ns = W.Load({ raid = 5 })
    stub.HealCalc()
    DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
    local R, u = ns.Raid, stub.units.raid2
    local f = R.Tile(2).Frame()
    local p = f.predict
    u.incoming, u.incomingMine, u.absorbs = 100, 65, 40
    stub.FireEvent("UNIT_HEAL_PREDICTION", "raid2")
    stub.FireEvent("UNIT_ABSORB_AMOUNT_CHANGED", "raid2")
    T.truthy(p.heals:IsVisible(), "own heals")
    T.near(stub.Plain(p.heals:GetValue()), 65)
    T.truthy(p.others:IsVisible(), "others' heals")
    T.truthy(p.absorbs:IsVisible(), "absorbs")
    T.falsy(p.heals:GetReverseFill(), "heals grow from the left drain")
    R.Set("fillFrom", "right")
    T.truthy(p.heals:GetReverseFill(), "the drain flips the heals")
    T.truthy(f.health:GetReverseFill())
    R.Set("predict.ownHeals", { 0.1, 0.8, 0.3 })
    T.eq(ns.Style.ToHex(p.ownColor), ns.Style.ToHex({ 0.1, 0.8, 0.3 }))
    R.Set("predictHeals", false)
    stub.FireEvent("UNIT_HEAL_PREDICTION", "raid2")
    T.falsy(p.heals:IsVisible(), "heals off")
    W.Clean()
end)
