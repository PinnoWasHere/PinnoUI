local stub = require("stub")
local W = require("party_world")
require("former_look").Use()

local function load()
    local DUI, ns = W.Load()
    stub.HealCalc()
    DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
    DUI:Set("UnitFrames", "colors.healAbsorbs", true)
    return DUI, ns, ns.Party.Tile(1).Frame().predict, stub.units.party1
end

T.test("party S2: all five prediction channels follow the recipient and clear on death or disconnect", function()
    local _, ns, p, u = load()
    local tile = ns.Party.Tile(1)
    u.incoming, u.incomingMine, u.absorbs = 100, 65, stub.Secret(220)
    stub.EnterCombat()
    stub.FireEvent("UNIT_HEAL_PREDICTION", "party1")
    local function value(bar, n)
        T.truthy(bar:IsVisible())
        T.truthy(issecretvalue(bar:GetValue()), "client amount reached the widget")
        T.near(stub.Plain(bar:GetValue()), n)
    end
    value(p.heals, 65)
    value(p.others, 35)
    value(p.absorbs, 40)
    value(p.over, 220)
    T.eq(p.calc.healer, "player")
    T.truthy(issecretvalue(p.over.__alphaFromBoolean[1]))
    T.eq(stub.Plain(p.over:GetAlpha()), 1)
    u.healAbsorbs = 200
    stub.FireEvent("UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "party1")
    value(p.healAbsorbs, 100)
    value(p.heals, 0)
    value(p.others, 0)
    u.absorbs = 61
    stub.FireEvent("UNIT_ABSORB_AMOUNT_CHANGED", "party1")
    value(p.absorbs, 61)
    T.eq(stub.Plain(p.over:GetAlpha()), 0)
    for _, condition in ipairs({ "dead", "ghost", "offline" }) do
        u[condition] = true
        stub.FireEvent("UNIT_HEALTH", "party1")
        stub.FireEvent("UNIT_HEAL_PREDICTION", "party1")
        for _, bar in ipairs({ p.heals, p.others, p.absorbs, p.over, p.healAbsorbs }) do
            T.falsy(bar:IsVisible(), "a late prediction showed through " .. condition)
        end
        u[condition] = false
        stub.FireEvent("UNIT_HEALTH", "party1")
        value(p.absorbs, 61)
        value(p.healAbsorbs, 100)
    end
    W.Assign(ns.Party.Header():GetAttribute("child1"), "party2")
    T.eq(tile.unit, "party2")
    value(p.healAbsorbs, 0)
    value(p.absorbs, 0)
    T.eq(stub.Plain(p.over:GetAlpha()), 0)
    stub.LeaveCombat()
    W.Clean()
end)

T.test("party S2: all prediction fills and the overshield tip respect the body's two angled ends", function()
    local DUI, ns, p = load()
    local P, health = ns.Party, ns.Party.Tile(1).Frame().health
    -- Near zero or full health any one of the five bars can reach the cut.
    -- Let the client clip it, even when neither edge position is readable.
    local function check()
        local m = health.material
        for _, bar in ipairs({ p.heals, p.others, p.absorbs, p.over, p.healAbsorbs }) do
            local s = bar.segment
            for _, t in ipairs({ s.base, s.stripes }) do
                T.eq(t:GetNumMaskTextures(), 3, "its start, its end and the body's end")
                for i, mask in ipairs({ s.start, s.stop, s.far }) do T.eq(t:GetMaskTexture(i), mask) end
            end
            T.eq(select(2, s.start:GetPoint(1)), bar:GetStatusBarTexture(), "it starts where the amount does")
            T.eq(select(2, s.stop:GetPoint(1)), bar:GetStatusBarTexture(), "and ends where the amount does")
            local body = s.mirror and m.tails[1] or m.masks[1]
            local side, host = s.far:GetPoint(1)
            T.eq(side, s.mirror and "TOPLEFT" or "TOPRIGHT")
            T.eq(host, health)
            T.near(s.far:GetWidth(), body:GetWidth())
            T.eq(s.far:GetTexture(), body:GetTexture(), "cut as the body's own end is")
        end
    end
    check()
    DUI:Set("UnitFrames", "colors.overshieldReverse", true)
    P.Set("bevel", 0)
    check()
    P.Set("bevel", 5)
    P.Set("height", 34)
    check()
    W.Clean()
end)

T.test("party S2: nothing of a prediction is drawn past the body's box, where a mask's edge runs on", function()
    local _, ns, p = load()
    T.truthy(p.room:DoesClipChildren(), "clipped")
    T.eq(select(2, p.room:GetPoint(1)), ns.Party.Tile(1).Frame().health, "to the health bar")
    for _, bar in ipairs({ p.heals, p.others, p.absorbs, p.healAbsorbs, p.over }) do T.eq(bar:GetParent(), p.room) end
    W.Clean()
end)

T.test("party S2: color and opacity reach each mirrored prediction bar and an invisible overshield leaves no bright tip", function()
    local DUI, ns, p, u = load()
    local P = ns.Party
    local bars = { ownHeals = p.heals, heals = p.others, absorbs = p.absorbs, overshield = p.over, healAbsorbs = p.healAbsorbs }
    for i, key in ipairs(ns.Player.PREDICT_LAYERS) do
        local bar = bars[key]
        local color = { 0.1 * i, 0.45, 0.92 }
        T.truthy(P.Set("predict." .. key, color))
        T.truthy(P.Set("predict." .. key .. "Alpha", 0.12 * i))
        local s = bar.segment
        local r, g, b, a = (s.striped and s.stripes or s.base):GetVertexColor()
        T.near(r, color[1])
        T.near(g, color[2])
        T.near(b, color[3])
        T.near(a, 0.12 * i)
        T.eq(bar:GetReverseFill(), key ~= "overshield" and key ~= "healAbsorbs", key)
    end
    local anchor = P.Tile(1).Frame().health:GetStatusBarTexture()
    for _, bar in ipairs({ p.heals, p.others, p.absorbs }) do
        local near, parent, far = bar:GetPoint(1)
        T.eq(near, "TOPRIGHT")
        T.eq(parent, anchor)
        T.eq(far, "TOPLEFT")
        anchor = bar:GetStatusBarTexture()
    end
    u.absorbs = 400
    stub.FireEvent("UNIT_ABSORB_AMOUNT_CHANGED", "party1")
    P.Set("predict.overshieldAlpha", 0)
    local over = p.over.segment
    T.near(select(4, over.stripes:GetVertexColor()), 0, 1e-6, "the stripes hidden with the shield")
    T.near(select(4, over.base:GetVertexColor()), 0, 1e-6, "and its ground")
    T.near(select(4, over.ink:GetVertexColor()), 0, 1e-6, "and its line")
    P.Set("predict.overshieldAlpha", nil)
    T.truthy(select(4, over.stripes:GetVertexColor()) > 0)
    T.falsy(p.glow:IsShown(), "no upright tip on a slanted body")
    DUI:Set("UnitFrames", "colors.overshieldReverse", true)
    T.truthy(p.over:GetReverseFill())
    DUI:Set("UnitFrames", "colors.ownHealPaint", "heals")
    T.falsy(p.others:IsShown())
    T.eq(select(2, p.absorbs:GetPoint(1)), p.heals:GetStatusBarTexture())
    P.Set("predictHeals", false)
    T.falsy(p.heals:IsShown())
    T.falsy(p.healAbsorbs:IsShown())
    P.Set("predictAbsorbs", false)
    T.falsy(p.absorbs:IsShown())
    T.falsy(p.over:IsShown())
    W.Clean()
end)

T.test("party S2: a Glow tip or Flow heal goes with a member's death, ghost or disconnect, and draws again after it", function()
    local _, ns, p, u = load()
    for look, names in pairs({ glow = { "fit", "lineGate", "glowGate" }, flow = { "lineGate", "arrows" } }) do
        for _, from in ipairs({ "left", "right" }) do
            ns.Party.Set("fillFrom", from)
            ns.Party.Set("predict.look", look)
            u.incoming, u.incomingMine = 100, 65
            stub.FireEvent("UNIT_HEAL_PREDICTION", "party1")
            local k = p.lookParts
            local function drawn(want, what)
                for _, name in ipairs(names) do T.eq(k[name]:IsVisible(), want, look .. " from the " .. from .. ", " .. what .. ": " .. name) end
            end
            drawn(true, "healed")
            for _, condition in ipairs({ "dead", "ghost", "offline" }) do
                u[condition] = true
                stub.FireEvent("UNIT_HEALTH", "party1")
                drawn(false, condition)
                T.falsy(k.spill:IsVisible(), condition .. ": no gold")
                u.incoming, u.incomingMine = 0, 0
                stub.FireEvent("UNIT_HEAL_PREDICTION", "party1")
                u[condition] = false
                stub.FireEvent("UNIT_HEALTH", "party1")
                drawn(true, "after " .. condition)
                T.eq(stub.Plain(k.lineGate:GetValue()), 0, "after " .. condition .. ": the old heal is gone")
                u.incoming, u.incomingMine = 100, 65
                stub.FireEvent("UNIT_HEAL_PREDICTION", "party1")
                T.eq(stub.Plain(k.lineGate:GetValue()), 100, "after " .. condition .. ": a new heal")
            end
        end
    end
    T.eq(table.concat(stub.errors, "\n"), "")
    W.Clean()
end)

T.test("party S2: Flow's arrows drift again each time the heals show", function()
    local _, ns, p, u = load()
    ns.API.MotionOn = function() return true end
    u.incoming = 100
    ns.Party.Set("predict.look", "flow")
    stub.FireEvent("UNIT_HEAL_PREDICTION", "party1")
    local drift = p.lookParts.arrows.drift
    T.truthy(drift:IsPlaying())
    drift:Stop()                                    -- as the client does with a hidden frame's
    p.heals:Hide()
    p.heals:Show()
    T.truthy(drift:IsPlaying())
    W.Clean()
end)
