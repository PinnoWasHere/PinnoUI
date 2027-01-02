local stub = require("stub")
require("former_look").Use()

-- The player's power strip on the shared material (docs/tasks/p1-power.yaml; Study 030): E by
-- default under V2, the approved resource pairs, a resource with no pair, presets A, B and D, the
-- stored values and colors that keep winning (D4), the overlays that anchor to the strip, and the
-- Porcelain stops kept selectable.

local function player(o)
    o = o or {}
    return { name = "Pinno", class = o.class or "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62,
        mana = 300, maxMana = 500, power = o.power or 40, maxPower = o.maxPower or 100, powerType = o.powerType or 0,
        powerToken = o.powerToken or "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- PenUltimate UI after login at 5120 x 1440 and UI scale 0.64, the player module on, V2 by default.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns, ns.Player.Frame()
end

local function ends(bar)
    local g = bar:GetStatusBarTexture().__gradient
    return { g[2].r, g[2].g, g[2].b }, { g[3].r, g[3].g, g[3].b }, g[2].a
end

local function powerItems(f)
    local n = 0
    for _, it in ipairs(f.list) do if it.key:find("^player:power") then n = n + 1 end end
    return n
end

-- Switches the player's resource and tells the frame.
local function resource(kind, token)
    stub.units.player.powerType, stub.units.player.powerToken = kind, token
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
end

T.test("power: under V2 the strip draws E on the material, with no stops and no Porcelain border", function()
    local _, ns, f = load()
    local S, R = ns.Style, ns.Player.REF
    local m = f.power.material
    T.truthy(m, "the strip has the material")
    T.eq(ns.Player.Settings()["power.look"], "E", "E is the curated default")
    local stops = f.power.onFill and f.power.onFill.stopsTop
    T.falsy(stops and stops:IsShown(), "no formula stops over the fill")
    T.eq(powerItems(f), 0, "no Porcelain power border in the draw list")
    local r = f.powerMat
    local mana = S.M028.resources.MANA
    local from, to, a = ends(f.power)
    T.rgb(from, mana[1], "the fill starts at Mana's start")
    T.rgb(to, mana[2], "and ends at its end")
    T.eq(a, 1, "a full face")
    T.eq(r.cut, 5, "the study's 5 px angle")
    T.rgb(r.well, S.Hex("1a2022"), "well #1a2022")
    T.rgb(r.border.color, mana[2], "rim in the end color")
    T.eq(r.border.alpha .. "," .. r.border.size, "0.85,1.25", "rim .85 at 1.25 px")
    T.rgb(r.bloom.color, mana[2], "bloom in the end color")
    T.eq(table.concat({ r.bloom.alpha, r.bloom.sigma, r.bloom.spread }, ","), "0.3,3,1", "bloom .30 sigma 3 spread 1")
    T.eq(table.concat({ r.shadow.alpha, r.shadow.sigma, r.shadow.spread, r.shadow.x, r.shadow.y }, ","), "0.65,3,0,0,-2",
        "shadow .65, 2 px down")
    T.rgb(r.shadow.color, { 0, 0, 0 }, "a black shadow")
    T.eq(r.grain, S.R1.grain.alpha, "grain on")
    T.eq(r.glow, 0, "no vibrancy")
    T.eq(r.ghostOn, false, "the material's own ghost off")
    T.eq(r.identity.kind, "none", "no identity stroke")
    T.truthy(m.bloom.on and m.shadow.on, "bloom and shadow drawn")
    T.eq(r.w .. "x" .. r.h, f.pg.W .. "x" .. f.pg.P, "the strip's size stays as laid out today")
    T.near(r.scale, f.pg.k / R, 1e-12, "reference px through the frame's scale")
end)

T.test("power: Mana, Energy and Rage take their approved pairs exactly", function()
    local _, ns, f = load()
    local S = ns.Style
    local want = { { 0, "MANA", "0284c7", "38bdf8" }, { 3, "ENERGY", "ca8a04", "facc15" }, { 1, "RAGE", "991b1b", "dc2626" } }
    for _, w in ipairs(want) do
        resource(w[1], w[2])
        local from, to = ends(f.power)
        T.rgb(from, S.Hex(w[3]), w[2] .. " start #" .. w[3])
        T.rgb(to, S.Hex(w[4]), w[2] .. " end #" .. w[4])
        T.rgb(f.powerMat.border.color, S.Hex(w[4]), w[2] .. " rim in its end")
        T.rgb(f.powerMat.bloom.color, S.Hex(w[4]), w[2] .. " bloom in its end")
    end
end)

T.test("power: a resource with no approved pair keeps the color it resolves to, on the same material", function()
    local _, ns, f = load()
    resource(2, "FOCUS")
    T.isnil(ns.Style.MaterialPair("resource", "FOCUS"), "Focus has no pair")
    local S = ns.Player.ResourceBytes("FOCUS", 2)
    local c = { S[1] / 255, S[2] / 255, S[3] / 255 }
    local from, to = ends(f.power)
    T.rgb(from, c, "the resolved color at the start")
    T.rgb(to, c, "and at the end")
    T.rgb(f.powerMat.border.color, c, "the rim in it")
    T.truthy(f.power.material.bloom.on, "the same material: bloom drawn")
end)

T.test("power: presets A, B and D take phase-i-values.json's values", function()
    local _, ns, f = load()
    local P, S = ns.Player, ns.Style
    local mana = S.M028.resources.MANA
    local graphite = S.Hex("343e40")
    -- The former look stores E's values, which would win over a preset's.
    for key in pairs(ns.Layout.Store("player")) do
        if key:find("^power%.") and key ~= "power.look" then P.Reset(key) end
    end
    T.truthy(P.Set("power.look", "A"))
    local r = f.powerMat
    T.rgb(r.well, S.Hex("090b0c"), "A: well #090b0c")
    T.rgb(r.border.color, graphite, "A: graphite rim")
    T.eq(r.border.alpha .. "," .. r.border.size, "1,1.15", "A: rim 1 at 1.15 px")
    T.eq(r.bloom.alpha .. "," .. r.shadow.alpha .. "," .. r.grain, "0,0,0", "A: no bloom, shadow or texture")
    T.falsy(f.power.material.bloom.on or f.power.material.shadow.on, "A: nothing outside the strip")
    T.truthy(P.Set("power.look", "B"))
    r = f.powerMat
    T.rgb(r.well, S.Hex("1a2022"), "B: well #1a2022")
    T.rgb(r.border.color, mana[2], "B: rim in the end color")
    T.eq(r.border.alpha .. "," .. r.border.size, "0.55,1", "B: rim .55 at 1 px")
    T.eq(r.bloom.alpha .. "," .. r.shadow.alpha, "0,0.55", "B: no bloom, shadow .55")
    T.eq(r.grain, S.R1.grain.alpha, "B: texture on")
    T.truthy(P.Set("power.look", "D"))
    r = f.powerMat
    T.rgb(r.border.color, graphite, "D: graphite rim")
    T.eq(r.border.alpha .. "," .. r.border.size, "1,1", "D: rim 1 at 1 px")
    T.eq(r.shadow.alpha .. "," .. r.grain, "0.65," .. S.R1.grain.alpha, "D: shadow .65, texture on")
    for _, look in ipairs({ "A", "B", "D", "E" }) do
        T.truthy(P.Set("power.look", look))
        T.eq(f.powerMat.cut, 5, look .. ": the 5 px angle")
        T.eq(f.powerMat.shadow.y, -2, look .. ": the shadow's 2 px drop")
    end
end)

T.test("power: a stored zero, an equal-to-default value and a set color keep winning over the look (D4)", function()
    local _, ns, f = load()
    local P = ns.Player
    P.Reset("power.shadow.alpha")       -- untouched, though the former look stores E's
    T.truthy(P.Set("power.bloom.alpha", 0))
    T.eq(f.powerMat.bloom.alpha, 0, "zero kept")
    T.falsy(f.power.material.bloom.on, "zero draws nothing")
    T.truthy(P.Set("power.border.alpha", 0.85))
    T.eq(rawget(ns.Layout.Peek("player"), "power.border.alpha"), 0.85, "a value equal to E's is stored")
    T.truthy(P.Set("power.look", "B"))
    T.eq(f.powerMat.border.alpha, 0.85, "and stays through a look change")
    T.eq(f.powerMat.bloom.alpha, 0, "as does the zero")
    T.eq(f.powerMat.shadow.alpha, 0.55, "an untouched value follows the look")
    T.truthy(P.Set("power.border.size", 0))
    T.eq(f.powerMat.border.size, 0, "a rim of 0")
    local rim = 0
    for key in pairs(f.power.material.view.jk) do if key:find("^mat:border") then rim = rim + 1 end end
    T.eq(rim, 0, "draws nothing")
    T.truthy(P.Reset("power.border.size"))
    T.eq(f.powerMat.border.size, 1, "reset: B's 1 px")
end)

T.test("power: power, class and custom sources stay; a custom color keeps winning", function()
    local _, ns, f = load({ unit = { class = "DRUID" } })
    local P, S = ns.Player, ns.Style
    T.truthy(P.Set("power.source", "class"))
    local from, to = ends(f.power)
    T.rgb(from, S.M028.classes.DRUID[1], "class: the class pair's start")
    T.rgb(to, S.M028.classes.DRUID[2], "and its end")
    local c = { 0.2, 0.4, 0.6 }
    T.truthy(P.Set("power.source", "custom"))
    T.truthy(P.Set("power.custom", c))
    from, to = ends(f.power)
    T.rgb(from, c, "one custom color")
    T.rgb(to, c, "draws one color: its end follows it")
    T.truthy(P.Set("power.custom2", { 0.9, 0.1, 0.1 }))
    from, to = ends(f.power)
    T.rgb(from, c, "the custom start kept")
    T.rgb(to, { 0.9, 0.1, 0.1 }, "the custom end")
    T.truthy(P.Set("power.look", "A"))
    T.rgb((ends(f.power)), c, "a look change keeps the custom color")
    T.truthy(P.Set("power.source", "power"))
    T.rgb((ends(f.power)), S.M028.resources.MANA[1], "power: the resource's pair again")
end)

T.test("power: cost, regeneration, the ghost and the nested druid mana still anchor to the strip", function()
    local DUI, ns, f = load({ unit = { class = "DRUID" } })
    local fill = f.power:GetStatusBarTexture()
    local _, rel = f.cost.bar:GetPoint(1)
    T.eq(rel, fill, "the cost band on the strip's fill")
    T.truthy(f.cost.holder:GetFrameLevel() > f.power.material.over:GetFrameLevel(), "over the rim and grain")
    T.truthy(f.regen.holder:GetFrameLevel() > f.power.material.over:GetFrameLevel(), "regeneration too")
    T.truthy(f.text.layer:GetFrameLevel() > f.cost.holder:GetFrameLevel(), "text over them")
    DUI:Set("UnitFrames", "colors.ghost", "power")
    ns.Player.Refresh()
    stub.units.player.mana = 100
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    local g = f.power.ghost
    T.truthy(g and g.on, "the power ghost")
    T.eq(g.tex:GetMaskTexture(1), f.power.material.masks[2], "it wears the strip's angle")
    T.rgb({ g.tex:GetVertexColor() }, ns.Player.Settings()["power.ghost.color"], "in its own color")
    T.falsy(f.track:IsShown(), "no track under the strip's own well")

    -- Version 10 feedback: a plain rectangle showed past the strip's angled end where the cost
    -- preview or the regeneration sweep stood over it. Both now wear the strip's angles the way
    -- an outside ghost does, so neither ever draws past an angled end.
    local costFill = f.cost.bar:GetStatusBarTexture()
    T.eq(costFill:GetMaskTexture(1), f.power.material.masks[1], "the cost preview wears the strip's angle")
    T.eq(costFill:GetMaskTexture(2), f.power.material.tails[1], "and its far end")
    T.eq(f.cost.edge:GetMaskTexture(1), f.power.material.masks[1], "its edge too")
    local timerFill = f.regen.timer:GetStatusBarTexture()
    T.eq(timerFill:GetMaskTexture(1), f.power.material.masks[1], "the regeneration sweep wears the strip's angle")
    T.eq(timerFill:GetMaskTexture(2), f.power.material.tails[1], "and its far end")
    T.eq(f.regen.mark:GetMaskTexture(1), f.power.material.masks[1], "its mark too")
    resource(3, "ENERGY")
    T.truthy(f.mana:IsShown(), "cat form: the nested mana")
    local top = ns.Player.Nested(f.pg.P)
    T.eq(f.powerMat.h, top, "the strip repainted at the part above the mana")
    T.truthy(f.track:IsShown(), "the track shows through the separator")
    T.truthy(f.mana.onFill.stopsTop:IsShown(), "the nested mana keeps its stops")
    resource(0, "MANA")
    T.falsy(f.mana:IsShown(), "caster form")
    T.eq(f.powerMat.h, f.pg.P, "the whole strip again")
    T.falsy(f.track:IsShown())
end)

T.test("power: the Porcelain stops stay selectable, and the material comes back", function()
    local _, ns, f = load()
    local P = ns.Player
    T.truthy(P.Set("power.look", "porcelain"))
    local m = f.power.material
    T.falsy(m.past:IsShown() or m.over:IsShown() or m.under:IsShown(), "the material put away")
    T.truthy(f.power.onFill.stopsTop:IsShown(), "the formula stops draw")
    T.truthy(powerItems(f) > 0, "with the Porcelain power border")
    T.eq(P.Settings()["power.alpha"], ns.Style.UNIT_POWER.fillAlpha, "and the stops' opacity")
    T.truthy(P.Set("power.build", "A"))
    T.eq(#f.powerColors.stops, 3, "formula A still drawn")
    T.truthy(P.Set("power.look", "E"))
    T.truthy(m.over:IsShown() and m.bloom.on, "the material back")
    T.falsy(f.power.onFill.stopsTop:IsShown(), "the stops gone")
    T.eq(P.Settings()["power.build"], "A", "the stored formula kept for the stops")
end)

T.test("power: the Porcelain body keeps the stops; a hidden strip puts its bloom away", function()
    local _, ns, f = load()
    local P = ns.Player
    P.Reset("power.look")               -- untouched, though the former look stores E
    P.Set("power.bloom.alpha", 0.3)
    T.truthy(P.Set("architecture", "porcelain"))
    T.eq(P.Settings()["power.look"], "porcelain", "Porcelain follows its own stops")
    T.falsy(f.power.material.over:IsShown(), "the material away")
    T.truthy(P.Set("architecture", "v2"))
    T.truthy(f.power.material.under:IsShown(), "V2: back")
    T.truthy(P.Set("showPower", false))
    T.falsy(f.power.material.under:IsShown(), "a hidden strip leaves no bloom or shadow")
    T.truthy(P.Set("showPower", true))
    T.truthy(f.power.material.under:IsShown() and f.power.material.bloom.on, "shown: drawn whole again")
end)

T.test("power: secret power and a secret token reach only the setters", function()
    local _, ns, f = load()
    stub.units.player.mana, stub.units.player.maxMana = stub.Secret(250), stub.Secret(500)
    T.noerror(function() stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA") end, "a secret value")
    T.eq(stub.Plain(f.power:GetValue()), 250, "the strip holds it")
    stub.units.player.powerToken = stub.Secret("MANA")
    T.noerror(function() stub.FireEvent("UNIT_DISPLAYPOWER", "player") end, "a secret token")
    T.truthy(f.power.material.over:IsShown(), "still on the material")
end)

T.test("power: the ghost wears the strip's dots and the fill's slant, and goes with its dots", function()
    local DUI, ns, f = load()
    DUI:Set("UnitFrames", "colors.ghost", "power")
    ns.API.MotionOn = function() return true end
    ns.Player.Set("power.tone.alpha", 0.3)
    ns.Player.Set("power.slant.alpha", 1)
    ns.Player.Set("power.tail", 6)
    ns.Player.Refresh()
    local function spend(left)
        stub.units.player.mana = left
        stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    end
    spend(100)
    local m, g = f.power.material, f.power.ghost
    local dots, alpha = ns.Render.GhostDots(m)
    T.eq(g.tex, m.ghost, "the material's own ghost")
    T.truthy(g.tex:IsShown() and dots:IsShown(), "both show")
    T.eq(dots:GetTexture(), m.print.tone:GetTexture(), "the fill's own dots")
    T.near(alpha, f.powerMat.comic.tone.alpha * f.powerMat.ghostAlpha, 1e-6, "at the ghost's opacity")
    local held = m.ghostBar:GetStatusBarTexture()
    T.eq(select(2, m.print.ghostEnd:GetPoint(1)), held, "its end follows its own fill")
    for _, t in ipairs({ g.tex, dots }) do
        T.eq(t:GetMaskTexture(t:GetNumMaskTextures()), m.print.ghostEnd, "cut by its slant")
    end
    T.truthy(ns.Player.Set("power.ghost.color", { 1, 0, 0 }))
    T.rgb({ g.tex:GetVertexColor() }, { 1, 0, 0 }, "a color of its own")
    T.truthy(g.tex:IsShown() and dots:IsShown(), "a repaint keeps it")
    T.truthy(ns.Player.Set("power.ghost.alpha", 0))
    T.falsy(g.tex:IsShown() or dots:IsShown(), "opacity 0 draws neither")
    ns.Player.Set("power.ghost.alpha", 0.9)
    DUI:Set("UnitFrames", "colors.ghost", "none")
    ns.Player.Refresh()
    T.falsy(g.tex:IsShown() or dots:IsShown(), "switched off, neither shows")
end)
