local stub = require("stub")
local W = require("party_world")

local states = { "dead", "ghost", "offline" }

-- Check the masked texture the game actually draws. A retained health value
-- must never put a partial gradient or stripes over the full-width well.
local function body(ns, tile, state, color, alpha)
    local f = tile.Frame()
    local m = f.health.material
    T.eq(stub.Text(f.text.percent), ns.Daylight.Text(state:upper()))
    T.truthy(f.text.percent:IsShown())
    local rgba = { m.well:GetVertexColor() }
    T.eq(ns.Style.ToHex(rgba), ns.Style.ToHex(color), state .. " well")
    T.rgb(rgba, color)
    T.near(rgba[4], alpha, 1e-6, state .. " opacity")
    T.eq(m.well:IsShown(), alpha > 0)
    T.eq(m.well:GetMaskTexture(1), m.masks[1])
    T.eq(m.fill:IsShown(), false, state .. " class fill")
    T.eq(m.accents.frame:IsShown(), false, state .. " stripes")
end

for _, state in ipairs(states) do
    T.test("party S7: " .. state .. " uses the whole missing-health well and recovers on reconnect or revival", function()
        local _, ns = W.Load()
        local P, u = ns.Party, stub.units.party1
        local tile = P.Tile(1)
        local f = tile.Frame()
        local event = state == "offline" and "UNIT_CONNECTION" or "UNIT_FLAGS"
        u.health, u.maxHealth, u.pct = stub.Secret(860), stub.Secret(1000), stub.Secret(86)
        u[state] = true
        stub.FireEvent(event, "party1")
        body(ns, tile, state, ns.Style.PARTY.well, 1)
        T.isnil(ns.Layout.Peek("party"))
        local well = ns.Style.Hex("293845")
        P.Set("well.color", well)
        P.Set("well.alpha", 0.61)
        stub.FireEvent("UNIT_HEALTH", "party1")
        body(ns, tile, state, well, 0.61)
        T.near(f.powerMat.alpha, 0.22)
        u[state] = false
        stub.FireEvent(event, "party1")
        T.eq(stub.Text(f.text.percent), "86%")
        T.truthy(f.health.material.fill:IsShown() and f.health.material.accents.frame:IsShown())
        T.rgb({ f.health.material.well:GetVertexColor() }, well)
        T.near(f.powerMat.alpha, 1)
        W.Clean()
    end)
end

T.test("party S7: the word selects the fill through feign, death, release, disconnect and replacement", function()
    local _, ns = W.Load()
    local P, u = ns.Party, stub.units.party1
    local tile = P.Tile(1)
    local f = tile.Frame()
    local dead, ghost, offline = ns.Style.Hex("512221"), ns.Style.Hex("354151"), ns.Style.Hex("313434")
    P.Set("state.dead.color", dead)
    P.Set("state.dead.alpha", 0.74)
    P.Set("state.ghost.color", ghost)
    P.Set("state.ghost.alpha", 0.48)
    P.Set("state.offline.color", offline)
    P.Set("state.offline.alpha", 0)
    P.Set("strip.fill.alpha", 0.6)
    P.Set("state.fillAlpha", 0.35)
    P.Set("fill.alpha", 0.8)
    stub.EnterCombat()
    u.dead, u.feign, u.classHidden = true, true, true
    stub.FireEvent("UNIT_HEALTH", "party1")
    body(ns, tile, "dead", dead, 0.74)
    T.eq(stub.Plain(f.health:GetValue()), 860)
    u.feign = false
    stub.FireEvent("UNIT_FLAGS", "party1")
    body(ns, tile, "dead", dead, 0.74)
    T.eq(stub.Plain(f.health:GetValue()), 0)
    u.ghost = true
    stub.FireEvent("UNIT_FLAGS", "party1")
    body(ns, tile, "ghost", ghost, 0.48)
    u.offline = true
    stub.FireEvent("UNIT_CONNECTION", "party1", false)
    body(ns, tile, "offline", offline, 0)
    u.dead, u.ghost = false, false
    P.Set("state.offline.alpha", 0.95)
    stub.FireEvent("UNIT_HEALTH", "party1")
    body(ns, tile, "offline", offline, 0)
    T.near(f.powerMat.alpha, 0.6 * 0.35)
    stub.LeaveCombat()
    body(ns, tile, "offline", offline, 0.95)
    stub.units.party1 = W.Member("New", "ROGUE", 55)
    W.Assign(tile.opts.button, "party1")
    T.eq(stub.Text(f.text.percent), "55%")
    T.rgb({ f.health.material.well:GetVertexColor() }, ns.Style.PARTY.well)
    T.truthy(f.health.material.fill:IsShown() and f.health.material.accents.frame:IsShown())
    T.near(f.material.alpha, 0.8)
    T.near(f.powerMat.alpha, 0.6)
    T.eq(stub.lockErrors, 0)
    W.Clean()
end)

local function controls(ns)
    ns.Workspace.Open("party")
    local win, fields = ns.Workspace.Window(), {}
    for _, tab in ipairs(T.sections(win)) do
        if tab.text:GetText() == "States" then
            tab:GetScript("OnClick")(tab)
            for _, row in ipairs(win.page.rows) do
                for _, c in ipairs(row.controls or {}) do
                    if c and c.o.key then fields[c.o.key] = c end
                end
            end
        end
    end
    return fields
end

T.test("party S7: the saved dimmer still controls power alone after login", function()
    local _, ns = W.Load({ on = false })
    ns.Party.Set("state.fillAlpha", 0.18)
    ns.Party.Set("well.alpha", 0.8)
    ns.Party.Set("state.ghost.alpha", 0.5)
    stub.FireEvent("PLAYER_LOGOUT")
    local _, login = W.Load({ saved = _G.DaylightUIDB })
    local fields = controls(login)
    local power = fields["state.fillAlpha"].o
    T.eq(power.label, "Power fill opacity (%)", "dimmer label")
    T.near(power.get(), 18)
    local tile = login.Party.Tile(1)
    stub.units.party1.offline = true
    stub.FireEvent("UNIT_CONNECTION", "party1", false)
    body(login, tile, "offline", login.Style.PARTY.well, 0.8)
    T.near(tile.Frame().powerMat.alpha, 0.18)
    power.reset.run()
    T.near(tile.Frame().powerMat.alpha, 0.22)
    T.near(fields["state.ghost.alpha"].o.get(), 50)
    T.isnil(login.Layout.Peek("party")["state.offline.alpha"])
    login.Workspace.Close()
    W.Clean()
end)

T.test("party S7: States resets each swatch and opacity independently to the current well", function()
    local _, ns = W.Load({ on = false })
    local P, fields = ns.Party, controls(ns)
    T.isnil(ns.Layout.Peek("party"))
    local well, override = ns.Style.Hex("273026"), ns.Style.Hex("69394b")
    for _, state in ipairs(states) do
        local key = "state." .. state
        local color, alpha = fields[key .. ".color"], fields[key .. ".alpha"]
        T.truthy(color and alpha, key .. " controls")
        T.eq(color.kind, "swatch")
        T.eq(alpha.kind, "slider")
        T.eq(alpha.o.min, 0)
        T.eq(alpha.o.max, 100)
        T.truthy(color.o.reset.isDefault() and alpha.o.reset.isDefault())
        T.falsy(P.Set(color.o.key, { 1, stub.Secret(0.1), 0 }))
        T.falsy(P.Set(alpha.o.key, stub.Secret(0.3)))
        ns.Controls.Set(color, override)
        ns.Controls.Set(alpha, 37)
        T.falsy(color.o.reset.isDefault() or alpha.o.reset.isDefault())
    end
    P.Set("well.color", well)
    P.Set("well.alpha", 0.64)
    for _, state in ipairs(states) do
        local key = "state." .. state
        local color, alpha = fields[key .. ".color"].o, fields[key .. ".alpha"].o
        T.rgb(color.get(), override)
        color.reset.run()
        T.rgb(color.get(), well)
        T.near(alpha.get(), 37)
        alpha.reset.run()
        T.near(alpha.get(), 64)
        T.isnil(ns.Layout.Peek("party")[color.key])
        T.isnil(ns.Layout.Peek("party")[alpha.key])
    end
    P.Set("well.color", nil)
    P.Set("well.alpha", nil)
    for _, state in ipairs(states) do
        T.rgb(fields["state." .. state .. ".color"].o.get(), ns.Style.PARTY.well)
        T.near(fields["state." .. state .. ".alpha"].o.get(), 100)
    end
    T.isnil(P.Header())
    T.isnil(ns.Layout.Peek("player"))
    T.isnil(ns.Layout.Peek("target"))
    ns.Workspace.Close()
    W.Clean()
end)

T.test("party S7: test tiles follow state edits, reset and sorting without changing the power strip", function()
    local DUI, ns = W.Load({ solo = true })
    local P = ns.Party
    DUI.SetTestMode(true)
    local dawn, briscol = P.Sample(2), P.Sample(3)
    body(ns, briscol, "offline", ns.Style.PARTY.well, 1)
    body(ns, dawn, "dead", ns.Style.PARTY.well, 1)
    local fields, color = controls(ns), ns.Style.Hex("41312b")
    ns.Controls.Set(fields["state.dead.color"], color)
    ns.Controls.Set(fields["state.offline.alpha"], 43)
    P.Set("sortBy", "index")
    body(ns, P.Sample(1), "offline", ns.Style.PARTY.well, 0.43)
    body(ns, P.Sample(2), "dead", color, 1)
    T.near(briscol.Frame().powerMat.alpha, 0.22)
    T.near(dawn.Frame().powerMat.alpha, 0.22)
    fields["state.dead.color"].o.reset.run()
    fields["state.offline.alpha"].o.reset.run()
    body(ns, briscol, "offline", ns.Style.PARTY.well, 1)
    body(ns, dawn, "dead", ns.Style.PARTY.well, 1)
    -- Release the plain healer fixture without changing the approved sample roster.
    dawn.opts.fixture.UnitIsGhost = true
    dawn.Health()
    ns.Controls.Set(fields["state.ghost.color"], color)
    ns.Controls.Set(fields["state.ghost.alpha"], 29)
    body(ns, dawn, "ghost", color, 0.29)
    T.truthy(P.Sample(3).Frame().health.material.fill:IsShown())
    ns.Workspace.Close()
    DUI.SetTestMode(false)
    W.Clean()
end)
