local stub = require("stub")
local drawn = require("drawn")
require("former_look").Use()

-- The player frame's V2 health body (docs/tasks/player-v2-health-plan.md W5): the default
-- architecture, the material on the live health bar, its levels, the class cases, secret health,
-- the border flash on UNIT_COMBAT, PenUltimate UI's own ghost, the lifeless states, the predictions and
-- texts on the V2 bar, an architecture switch both ways, and D4 on the material's settings.

local function player(o)
    o = o or {}
    return { name = o.name or "Pinno", class = o.class or "DRUID", isPlayer = true, health = o.health or 620,
        maxHealth = o.maxHealth or 1000, pct = o.pct or 62, mana = 300, maxMana = 500, powerType = 0,
        powerToken = "MANA", dead = o.dead, ghost = o.ghost, guid = "Player-1-0000TEST", level = 60 }
end

-- PenUltimate UI after login at 5120 x 1440 and UI scale 0.64, the player module on and applied, the
-- body left at its default architecture. o.shipped: with nothing stored, for what an untouched profile takes.
local function load(o)
    o = o or {}
    local former = stub.pluginLoaded
    if o.shipped then stub.pluginLoaded = nil end
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, 0.64)
        if o.before then o.before() end
    end })
    stub.pluginLoaded = former
    if o.arch then ns.Player.Set("architecture", o.arch) end
    if o.on ~= false then
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
    end
    return DUI, ns
end

local function point(region, i)
    local p, rel, rp, x, y = region:GetPoint(i)
    return { p = p, rel = rel, rp = rp, x = x, y = y }
end

local function near3(a, b)
    for i = 1, 3 do if math.abs(a[i] - b[i]) > 1e-6 then return false end end
    return true
end

local function ends(t)
    local g = t.__gradient
    return { g[2].r, g[2].g, g[2].b, g[2].a }, { g[3].r, g[3].g, g[3].b, g[3].a }
end

T.test("player v2: the default body is the V2 material at the comic look's size", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.eq(P.Settings().architecture, "v2", "V2 is the default architecture")
    T.eq(f.px.W, ns.Style.COMIC.width, "its width")
    T.eq(f.px.H, ns.Style.COMIC.height, "its height")
    local m = f.health.material
    T.truthy(m, "the material is on the health bar")
    T.eq(f.material.mode, "chromatic")
    local lo, hi = ends(f.health:GetStatusBarTexture())
    T.truthy(near3(lo, ns.Style.M028.classes.DRUID[1]) and near3(hi, ns.Style.M028.classes.DRUID[2]), "Druid's pair")
    T.falsy(f.health.onFill.under:IsShown() or f.health.onFill.over:IsShown(), "no Porcelain base or tint")
    for _, it in ipairs(f.list) do
        T.falsy(it.key:find("^player:border") or it.key:find("^player:signature"), "no Porcelain border or signature: " .. it.key)
    end
    local power = 0
    for _, it in ipairs(f.list) do if it.key:find("^player:power") then power = power + 1 end end
    T.eq(power, 0, "the power strip draws its own rim on the material (p1-power)")
    T.truthy(f.power.material, "the power strip is on the material")
    T.eq(f.health:GetStatusBarTexture():GetTexture(), ns.Media.WHITE, "a white fill")
end)

T.test("player v2: at UI scale 0.5333 every size maps through the effective scale", function()
    local _, ns = load({ before = function() stub.SetScreen(5120, 1440, 0.5333) end })
    local f = ns.Player.Frame()
    local k = f.px.k / 1.2
    T.near(k, 0.5333 / 0.64, 1e-3, "px per reference px")
    local W, H = f.px.W, f.px.H
    T.eq(W .. "x" .. H, "305x33", "366 x 40 reference px are 305 x 33 px")
    T.eq(f.material.scale, k, "the material takes the scale")
    local m = f.health.material
    T.near(m.masks[1]:GetWidth(), ns.Geometry.Px(f.health, 20 * k), 1e-9, "the angle scales")
    local C = ns.Construct
    T.eq(m.bloom.used, #C.SoftOutline(W, H, 10 * k, C.BlurSigma(5) * k, 0, 0, 3 * k), "the bloom scales")
    local border = 0
    for key in pairs(m.view.jk) do if key:find("^mat:border") then border = border + 1 end end
    T.eq(border, #C.BorderRing(W, H, 10 * k, 1.5 * k), "the border scales, whole under the rail (docs/tasks/rail-layered.yaml)")
end)

T.test("player v2: levels: clip L + 1, overlay L + 2, flash L + 3, predictions L + 4 and L + 5, text L + 6; the soft outlines under the bar", function()
    local _, ns = load()
    local f = ns.Player.Frame()
    local m, L = f.health.material, f.health:GetFrameLevel()
    T.eq(m.past:GetFrameLevel(), L + 1, "clip")
    T.eq(m.over:GetFrameLevel(), L + 2, "overlay")
    T.eq(m.flash.view.layer:GetFrameLevel(), L + 3, "flash")
    T.eq(m.under:GetFrameLevel(), math.max(0, f.frame:GetFrameLevel() - 1),
        "bloom and shadow under the frame's own level, where they stood before the bars rose over the rails")
    T.eq(L, f.frame:GetFrameLevel() + 1 + ns.Player.BODY_RISE, "the bars stand over the rails' levels")
    T.eq(m.under:GetParent(), f.health:GetParent(), "beside the bar, so it takes the frame's fade")
    T.truthy(ns.Render.SOFT_SUBLEVEL.shadow < ns.Render.SOFT_SUBLEVEL.bloom, "the shadow under the bloom")
    for _, k in ipairs({ "heals", "others", "absorbs", "healAbsorbs" }) do
        T.eq(f.predict[k]:GetFrameLevel(), L + 4, k)
    end
    T.eq(f.predict.over:GetFrameLevel(), L + 5, "overshield")
    T.eq(f.text.layer:GetFrameLevel(), L + 6, "text")
    T.truthy(ns.Player.Set("architecture", "porcelain"))
    T.eq(f.predict.heals:GetFrameLevel(), L + 2, "Porcelain's predictions at L + 2")
    T.eq(f.predict.over:GetFrameLevel(), L + 3)
    T.eq(f.text.layer:GetFrameLevel(), L + 4, "Porcelain's text at L + 4")
end)

T.test("player v2: health reaches the bar and the Both helper through setters, secret values included", function()
    local S = stub.Secret
    local _, ns = load({ unit = { health = S(400), maxHealth = S(1000), pct = S(40) } })
    local P, f = ns.Player, ns.Player.Frame()
    local m = f.health.material
    T.truthy(P.Set("health.mode", "both"))
    stub.FireEvent("UNIT_HEALTH", "player")
    T.eq(stub.Plain(f.health:GetValue()), 400, "the bar holds the secret value")
    T.eq(stub.Plain(m.split:GetValue()), 400, "the Both helper too")
    T.eq(stub.Plain(select(2, m.split:GetMinMaxValues())), 1000, "with the same range")
    T.eq(#stub.errors, 0, "no error reached the handler")
end)

T.test("player v2: class cases: a pair, the dark ink, an unknown class, a hidden class, by health", function()
    local _, ns = load({ unit = { class = "PRIEST" } })
    local P, f, R = ns.Player, ns.Player.Frame(), ns.Style.R1
    local lo, hi = ends(f.health:GetStatusBarTexture())
    T.truthy(near3(lo, ns.Style.M028.classes.PRIEST[1]) and near3(hi, ns.Style.M028.classes.PRIEST[2]), "Priest's pair")
    T.truthy(near3(f.material.identity.color, R.darkInk), "Priest's underline in the dark ink")
    T.truthy(P.Set("health.mode", "dark"))
    T.truthy(near3(f.material.identity.color, R.cream), "cream outside Chromatic")

    _, ns = load({ unit = { class = "BOGUS" } })
    f = ns.Player.Frame()
    lo, hi = ends(f.health:GetStatusBarTexture())
    local c = ns.Style.ClassColor("BOGUS")
    T.truthy(near3(lo, c) and near3(hi, c), "a class with no Study 027 pair: its class color at both ends")

    _, ns = load({ unit = { class = stub.Secret("MAGE") } })
    f = ns.Player.Frame()
    T.eq(f.material.mode, "flat", "a hidden class: flat")
    T.truthy(near3({ f.health:GetStatusBarTexture():GetVertexColor() }, R.dark), "in the Dark fill")
    T.eq(#stub.errors, 0, "no error")
end)

T.test("player v2: color by health is a flat curve color, only to setters", function()
    local made = {}
    _G.C_CurveUtil = {
        CreateColorCurve = function()
            local c = { color = true, points = {} }
            function c:AddPoint(x, col) self.points[#self.points + 1] = { x, col } end
            function c:SetType() end
            made[#made + 1] = c
            return c
        end,
        CreateCurve = function()
            local c = { points = {} }
            function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
            function c:SetType() end
            return c
        end,
    }
    local was = _G.UnitHealthPercent
    _G.UnitHealthPercent = function(u, scaled, curve)
        if type(curve) == "table" and curve.color then
            local p = curve.points[2][2]
            return { GetRGB = function() return stub.Secret(p.r), stub.Secret(p.g), stub.Secret(p.b) end }
        end
        return was(u, scaled, curve)
    end
    local ok, err = pcall(function()
        local _, ns = load()
        local P, f = ns.Player, ns.Player.Frame()
        T.truthy(P.Set("health.mode", "value"))
        stub.FireEvent("UNIT_HEALTH", "player")
        T.eq(f.material.mode, "flat", "flat under V2")
        local r = f.health:GetStatusBarTexture():GetVertexColor()
        T.truthy(issecretvalue(r), "the curve's secret answer went to the fill's setter")
        T.truthy(issecretvalue((f.health.material.glow[2]:GetVertexColor())), "and the glow's")
    end)
    _G.C_CurveUtil, _G.UnitHealthPercent = nil, was
    if not ok then error(err, 0) end
end)

-- The flash layer's shown strokes: how many, the last one's color, the topmost row (the outer
-- edge of the top border) and the strongest alpha.
local function flashStrokes(m)
    local n, color, top, most = 0, nil, nil, 0
    for _, t in pairs(m.flash.view.jk) do
        if t:IsShown() then
            n = n + 1
            local r, g, b = t:GetVertexColor()
            color = { r, g, b }
            local _, _, _, _, y = t:GetPoint(1)
            if not top or y > top then top = y end
            most = math.max(most, t:GetAlpha())
        end
    end
    return n, color, top, most
end

-- The flash outlines the whole body, the rail standing behind it (docs/tasks/rail-layered.yaml):
-- its rows above the body's top edge run under the rail's span as everywhere else along the top.
-- Read from the drawn pieces' screen rects.
local function flashOverRail(ns, f)
    local clip = require("chat_clip")
    local body = { clip.Screen(f.health) }
    local rail = { clip.Screen(f.rail.frame) }
    local u = ns.Geometry.Px(f.frame, 1) * f.frame:GetEffectiveScale()
    local under, beside = 0, 0
    for _, t in pairs(f.health.material.flash.view.jk) do
        if drawn.drawn(t) then
            local l, r, top = clip.Screen(t)
            if l and top > body[3] + 1e-6 then
                if r > rail[1] + u + 1e-6 and l < body[2] - 1e-6 then under = under + 1 end
                if l < rail[1] - u then beside = beside + 1 end
            end
        end
    end
    return under, beside
end

T.test("player v2: WOUND fades a crimson 2 px flash over the border, HEAL a green one; hit over heal", function()
    local _, ns = load()
    local f, R = ns.Player.Frame(), ns.Style.R1
    stub.timeTimers, stub.timeAnimations = true, true
    local m = f.health.material
    local fl, layer = m.flash, m.flash.view.layer
    local rest = m.strokeKey
    T.falsy(layer:IsShown(), "no flash at rest")
    stub.FireEvent("UNIT_COMBAT", "player", "WOUND", "", stub.Secret(120), 1)
    T.eq(fl.kind, "hit")
    T.truthy(layer:IsShown(), "the flash layer shows")
    local n, color, top, topA = flashStrokes(m)
    T.truthy(near3(color, R.hit), "crimson")
    T.eq(n, #ns.Construct.BorderRing(f.px.W, f.px.H, 10, 2), "the whole outline, 2 px")
    local under, beside = flashOverRail(ns, f)
    T.truthy(under > 0, "the flash above the body's top under the rail, over it")
    T.truthy(beside > 0, "the flash along the top beside the rail")
    T.near(top, ns.Geometry.Px(f.health, 1), 1e-9, "its outer row 1 px out: 2 px wide, centered on the edge")
    T.eq(topA, 1, "its whole pixels at full strength")
    T.near(stub.AnimatedAlpha(layer), 1, 1e-9, "the fade starts at 1")
    T.near(fl.out:GetDuration(), 0.34, 1e-9, "over the hit's 340 ms")
    T.eq(fl.out:GetSmoothing(), "NONE", "linear: the default smoothing")
    T.truthy(near3(f.material.border.color, ns.Style.M028.classes.DRUID[1]) and f.material.border.size == 1.5,
        "the border at rest is untouched")
    T.eq(m.strokeKey, rest, "and not rebuilt")
    stub.Advance(0.17)
    T.near(stub.AnimatedAlpha(layer), 0.5, 1e-6, "half way at 170 ms")
    stub.FireEvent("UNIT_COMBAT", "player", "HEAL", "", 80, 2)
    T.eq(fl.kind, "hit", "a heal while the hit fades is dropped")
    stub.Advance(0.17)
    T.near(stub.AnimatedAlpha(layer), 0, 1e-6, "clear at 340 ms")
    stub.RunTimers()
    T.falsy(layer:IsShown(), "the layer hidden once its fade ends")
    T.isnil(fl.kind)
    stub.FireEvent("UNIT_COMBAT", "player", "HEAL", "", 80, 2)
    n, color = flashStrokes(m)
    T.truthy(near3(color, R.heal), "the heal green")
    T.eq(n, #ns.Construct.BorderRing(f.px.W, f.px.H, 10, 1.5), "the whole outline at the border's rest size")
    under, beside = flashOverRail(ns, f)
    T.truthy(under > 0, "the heal flash above the body's top under the rail, over it")
    T.truthy(beside > 0, "the heal flash along the top beside the rail")
    T.near(fl.out:GetDuration(), 0.365, 1e-9, "over 365 ms")
    stub.Advance(0.1)
    stub.FireEvent("UNIT_COMBAT", "player", "WOUND", "", 1, 1)
    T.eq(fl.kind, "hit", "a hit takes over a heal's fade")
    T.near(stub.AnimatedAlpha(layer), 1, 1e-9, "from full strength")
    _, color = flashStrokes(m)
    T.truthy(near3(color, R.hit))
    stub.FireEvent("UNIT_COMBAT", "player", "DODGE", "", 0, 1)
    T.eq(fl.kind, "hit", "a dodge flashes nothing")
    stub.FireEvent("UNIT_COMBAT", "player", stub.Secret("HEAL"), "", 1, 1)
    T.eq(fl.kind, "hit", "a secret action is not read")
    T.eq(ns.Player.Frame().frame:GetScript("OnUpdate"), nil, "no OnUpdate")
    stub.timeTimers, stub.timeAnimations = nil, nil
end)

T.test("player v2: the flash fades take their own times, 0 draws none, a change takes the next flash", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    stub.timeTimers, stub.timeAnimations = true, true
    local fl = f.health.material.flash
    local layer = fl.view.layer
    T.truthy(P.Set("border.hitFade", 1000))
    stub.FireEvent("UNIT_COMBAT", "player", "WOUND", "", 1, 1)
    T.near(fl.out:GetDuration(), 1, 1e-9, "1000 ms")
    T.truthy(P.Set("border.hitFade", 200))
    T.near(fl.out:GetDuration(), 1, 1e-9, "the running fade keeps its time")
    stub.Advance(0.5)
    T.near(stub.AnimatedAlpha(layer), 0.5, 1e-6, "half way at 500 ms")
    stub.FireEvent("UNIT_COMBAT", "player", "WOUND", "", 1, 1)
    T.near(fl.out:GetDuration(), 0.2, 1e-9, "the next flash takes 200 ms")
    T.truthy(P.Set("border.hitFade", 0))
    stub.FireEvent("UNIT_COMBAT", "player", "WOUND", "", 1, 1)
    T.falsy(layer:IsShown(), "0 ms: no flash drawn")
    T.isnil(fl.kind)
    T.truthy(P.Set("border.healFade", 0))
    stub.FireEvent("UNIT_COMBAT", "player", "HEAL", "", 1, 1)
    T.falsy(layer:IsShown(), "nor for a heal")

    -- Rapid alternation: each event acts at once, hit over heal, and nothing is left behind.

    T.truthy(P.Set("border.hitFade", 300))
    T.truthy(P.Set("border.healFade", 300))
    for i, action in ipairs({ "WOUND", "HEAL", "WOUND", "HEAL" }) do
        stub.FireEvent("UNIT_COMBAT", "player", action, "", 1, 1)
        stub.Advance(0.05)
        stub.RunTimers()
        T.eq(fl.kind, "hit", i .. ": " .. action)
    end
    stub.Advance(0.3)
    stub.RunTimers()
    T.falsy(layer:IsShown(), "all faded")
    stub.FireEvent("UNIT_COMBAT", "player", "HEAL", "", 1, 1)
    T.eq(fl.kind, "heal")
    stub.FireEvent("UNIT_COMBAT", "player", "WOUND", "", 1, 1)
    stub.FireEvent("UNIT_COMBAT", "player", "HEAL", "", 1, 1)
    T.eq(fl.kind, "hit", "heal, hit, heal: the hit shows")
    stub.timeTimers, stub.timeAnimations = nil, nil
end)

T.test("player v2: the flash is registered while the frame runs and let go when it stops", function()
    local _, ns = load()
    local f = ns.Player.Frame()
    T.truthy(f.combatWatch, "watching")
    T.truthy(f.combat.__unitEvents.UNIT_COMBAT, "UNIT_COMBAT for the player")
    stub.timeTimers, stub.timeAnimations = true, true
    stub.FireEvent("UNIT_COMBAT", "player", "WOUND", "", 1, 1)
    local fl = f.health.material.flash
    T.truthy(fl.fade:IsPlaying(), "a fade runs")
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    T.isnil(f.combatWatch, "the handle let go")
    T.isnil(next(f.combat.__unitEvents), "no event left")
    T.falsy(fl.fade:IsPlaying() or fl.view.layer:IsShown(), "the flash ended at once on stop")
    stub.Advance(1)
    stub.RunTimers()
    stub.timeTimers, stub.timeAnimations = nil, nil
    T.eq(#stub.errors, 0)
end)

T.test("player v2: PenUltimate UI's ghost waits and drains on its own keys; Daylight UI's are not read or written", function()
    local DUI, ns = load()
    -- Daylight UI's own ghost is off with a long wait and a fade: none of it applies here.
    DUI:Set("UnitFrames", "colors.ghostDelay", 3)
    DUI:Set("UnitFrames", "colors.ghostDrain", "fade")
    local P, f = ns.Player, ns.Player.Frame()
    P.Refresh()
    local g = f.health.ghost
    local m = f.health.material
    T.truthy(g and g.on and g.own, "the material's ghost, on by PenUltimate UI's ghost.on")
    T.eq(g.helper, m.ghostBar, "driving the material's ghost bar")
    T.isnil(g.lift, "no lift")
    T.eq(DUI.API.GetSetting("UnitFrames", "colors.ghost"), "off", "Daylight UI's ghost stays off")
    stub.timeTimers = true
    stub.units.player.health = 400
    stub.FireEvent("UNIT_HEALTH", "player")
    T.eq(stub.Plain(m.ghostBar:GetValue()), 620, "the lost part held")
    T.truthy(m.ghost:IsShown())
    stub.Advance(0.81)
    stub.RunTimers()
    T.eq(stub.Plain(m.ghostBar:GetValue()), 400, "drained after PenUltimate UI's 0.8 s, not Daylight UI's 3 s")
    T.truthy(m.ghost:IsShown(), "drained, not faded")
    T.truthy(P.Set("ghost.style", "fade"))
    T.truthy(P.Set("ghost.delay", 0.5))
    stub.units.player.health = 300
    stub.FireEvent("UNIT_HEALTH", "player")
    stub.Advance(0.51)
    stub.RunTimers()
    T.truthy(g.fading or g.clear, "fades on ghost.style")
    stub.Advance(1)
    stub.RunTimers()
    T.truthy(g.clear, "cleared after the fade")
    T.truthy(P.Set("ghost.on", false))
    T.falsy(m.ghost:IsShown(), "ghost.on off hides it")
    stub.timeTimers = nil
    T.eq(DUI.API.GetSetting("UnitFrames", "colors.ghostDelay"), 3, "Daylight UI's settings untouched")
    T.eq(DUI.API.GetSetting("UnitFrames", "colors.ghostDrain"), "fade")
end)

T.test("player v2: dead and ghost show no fill or vibrancy, the bloom stays, and the state word; texts and predictions keep working", function()
    local _, ns = load({ unit = { dead = true, health = 0 } })
    local f = ns.Player.Frame()
    local m = f.health.material
    T.falsy(f.health:GetStatusBarTexture():IsShown(), "no fill while dead")
    for i = 1, 3 do T.falsy(m.glow[i]:IsShown(), "no glow while dead") end
    T.eq(f.text.amount:GetText(), ns.Daylight.Text("DEAD"))
    T.truthy(ns.Player.Set("shadow.alpha", 0.5))
    T.truthy(m.bloom.on and m.bloom.used > 0, "the bloom drawn at its default")
    T.truthy(m.bloom.pool[1]:IsShown(), "and shown while dead (Study 028: it persists at zero health)")
    T.truthy(m.shadow.pool[1]:IsShown(), "the shadow stays")
    stub.units.player.dead, stub.units.player.ghost, stub.units.player.health = false, true, 1
    stub.FireEvent("PLAYER_DEAD")
    T.eq(f.text.amount:GetText(), ns.Daylight.Text("GHOST"))
    T.truthy(m.bloom.pool[1]:IsShown(), "and as a ghost")
    stub.units.player.ghost, stub.units.player.health = false, 500
    stub.FireEvent("PLAYER_UNGHOST")
    T.truthy(f.health:GetStatusBarTexture():IsShown(), "the fill back")
    T.truthy(m.glow[1]:IsShown(), "the glow back")
    T.truthy(m.bloom.pool[1]:IsShown(), "the bloom still there")
    T.near(select(4, m.bloom.pool[1]:GetVertexColor()), 0.55, 1e-9, "at Study 028's 55%")
    T.truthy(f.text.name:GetText() ~= nil and f.text.name:GetText() ~= "", "the name")
    T.eq(f.text.name:GetParent(), f.text.layer, "texts on their layer")
    local fill = f.health:GetStatusBarTexture()
    local _, rel = f.predict.heals:GetPoint(1)
    T.eq(rel, fill, "the heal starts on the V2 fill's edge")
    T.truthy(f.predict.heals:IsShown(), "incoming heals shown")
end)

T.test("player v2: switching architecture and back keeps the player's values and swaps the body", function()
    local _, ns = load({ shipped = true })
    local P, f = ns.Player, ns.Player.Frame()
    local m = f.health.material

    T.truthy(P.Set("missing.color", { 0.1, 0.2, 0.3 }))
    T.truthy(P.Set("health.cut", 6))
    T.truthy(P.Set("architecture", "porcelain"))
    local st = P.Settings()
    T.eq(f.px.W, 348, "Porcelain's untouched width")
    T.eq(f.px.H, 40)
    T.truthy(near3(st["missing.color"], { 0.1, 0.2, 0.3 }), "the player's missing color kept")
    T.eq(st["border.alpha"], ns.Style.UNIT.borderAlpha, "an untouched shared key takes Porcelain's default")
    T.falsy(m.past:IsShown() or m.over:IsShown(), "the material put away")
    for _, mk in ipairs(m.masks) do T.eq(mk:GetTexture(), ns.Media.WHITE, "the angle off") end
    T.eq(f.health:GetStatusBarTexture():GetTexture(), ns.Media.Bars.Porcelain, "the Porcelain field back")
    local border = false
    for _, it in ipairs(f.list) do if it.key:find("^player:border") then border = true end end
    T.truthy(border, "the Porcelain border back")
    T.truthy(P.Set("architecture", "v2"))
    st = P.Settings()
    T.eq(f.px.W, ns.Style.COMIC.width, "V2's width again")
    T.eq(st["health.cut"], 6, "the player's cut kept")
    T.eq(st["border.alpha"], 1, "V2's border opacity again")
    T.truthy(m.past:IsShown() and m.over:IsShown(), "the material back")
    T.eq(f.health.ghost == nil or f.health.ghost.own == true, true, "the ghost follows the body")
    T.truthy(P.Reset("architecture"))
    T.isnil(rawget(ns.Layout.Peek("player"), "architecture"), "the reset follows the default again")
end)

T.test("player v2: D4: 0 hides each layer, nothing is floored, and opacity multiplies fill, pieces and glow", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local m = f.health.material
    T.truthy(P.Set("health.alpha", 0))
    T.falsy(f.health:GetStatusBarTexture():IsShown(), "body opacity 0 hides the fill")
    T.falsy(m.glow[1]:IsShown(), "and the glow")
    T.truthy(m.well:IsShown(), "the well stays")
    T.truthy(P.Set("health.alpha", 0.5))
    local _, hi = ends(f.health:GetStatusBarTexture())
    T.eq(hi[4], 0.5, "50% in the gradient's ends")
    T.truthy(P.Set("glow.strength", 0))
    for i = 1, 3 do T.falsy(m.glow[i]:IsShown(), "glow 0 hides it") end
    T.truthy(P.Set("glow.strength", 1))
    T.truthy(m.glow[1]:IsShown(), "glow 1 draws")
    T.truthy(P.Set("missing.alpha", 0))
    T.falsy(m.well:IsShown(), "well 0 hides it")
    T.truthy(P.Set("texture.grainAlpha", 0))
    T.falsy(m.grain:IsShown(), "grain 0 hides it")
    T.truthy(P.Set("border.size", 0.5))
    T.eq(P.Settings()["border.size"], 0.5, "a fraction kept, not floored")
    T.truthy(P.Set("health.cut", 0))
    T.eq(m.masks[1]:GetTexture(), ns.Media.WHITE, "cut 0 is square")
end)

T.test("player v2: ships off; the frame is built only when the module is switched on", function()
    local _, ns = load({ on = false })
    T.falsy(ns.Get("player.enabled") == true, "off by default")
    T.isnil(ns.Player.Frame(), "no frame")
end)

T.test("player v2: the Settings Preview draws the V2 body on its fixture", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local pv = ns.WorkspacePlayer.Preview()
    T.truthy(pv and pv.Frame(), "the preview instance")
    local pf = pv.Frame()
    T.truthy(pf.health.material, "with the material")
    T.eq(pf.combatWatch, nil, "no combat watch without events")
    T.eq(#stub.errors, 0)
    ns.Workspace.Close()
end)

-- == The V2 settings rows (W6) ==

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

-- Every control of the player's Appearance tab, by label.
local function appearance(ns)
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(4)
    stub.RunTimers()
    win = ns.Workspace.Window()
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and labelOf(c) then out[labelOf(c)] = out[labelOf(c)] or c end
        end
    end
    return out
end

-- Every control of the player's Appearance tab with the section it sits in: { section, control }.
local function sections(ns)
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(4)
    win = ns.Workspace.Window()
    local out, section = {}, nil
    for _, row in ipairs(win.page.rows) do
        if row.section then section = row.section.heading:GetText() end
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and labelOf(c) then out[#out + 1] = { section, c } end
        end
    end
    return out
end

-- The print under the bar is the combat edge here, with labels of its own.
local EDGE = { ["plate.color"] = "Combat edge color", ["plate.alpha"] = "Combat edge opacity", ["plate.x"] = "Combat edge X (px)",
    ["plate.y"] = "Combat edge Y (px)" }

T.test("player v2 page: every material row is on the Appearance tab, bound to its key, in its own range", function()
    local _, ns = load()
    local c = appearance(ns)
    local W, P = ns.Workspace, ns.Player
    for _, p in ipairs(ns.Style.MATERIAL_PROPS) do
        local ctl = c[W.MATERIAL_LABELS[p[1]]] or c[EDGE[p[1]]]
        T.truthy(ctl, "a control for " .. p[1])
        T.truthy(ctl.o.reset, p[1] .. " has a reset mark")
        if W.MATERIAL_WHEN[p[1]] then
            T.truthy(ctl.o.disabled(), p[1] .. " waits for its condition")
        else
            T.falsy(ctl.o.disabled(), p[1] .. " live under V2")
        end
        if type(p[4]) == "table" and p[4].lo then
            local k = ctl.o.max / p[4].hi
            T.eq(ctl.o.min, p[4].lo * k, p[1] .. ": the setting's own range, nothing raised")
        end
    end
    for _, kv in ipairs({ { "health.source", "custom" }, { "glow.source", "custom" }, { "bloom.source", "custom" },
        { "border.source", "custom" }, { "identity.source", "custom" }, { "tone.source", "custom" }, { "health.mode", "value" } }) do
        T.truthy(P.Set(kv[1], kv[2]))
    end
    for name in pairs(W.MATERIAL_WHEN) do
        T.falsy(c[W.MATERIAL_LABELS[name]].o.disabled(), name .. " live once its condition holds")
    end
    T.truthy(c["Architecture"], "the architecture choice")
    ns.Workspace.Close()
end)

T.test("player v2 page: every layer with a color has its color control in its own section", function()
    local _, ns = load()
    local want = {
        ["V2 fill"] = { "Chromatic colors", "Chromatic start color", "Chromatic end color", "Dark fill color",
            "Both start color", "Both middle color", "Low health", "Half health", "Full health" },
        ["V2 background"] = { "Health background color", "Health background opacity" },
        ["V2 ghost"] = { "Ghost color" }, ["V2 vibrancy"] = { "Vibrancy color", "Custom vibrancy color" },
        ["V2 bloom"] = { "Bloom color", "Custom bloom color" }, ["V2 shadow"] = { "Shadow color", "Shadow opacity" },
        ["V2 identity stroke"] = { "Identity color", "Custom identity color" },
        ["V2 border"] = { "Border color", "Custom border color", "Border opacity", "Hit flash color", "Heal flash color" },
        ["V2 angle"] = { "Angle size (px)" },
    }
    local at = {}
    for _, e in ipairs(sections(ns)) do
        local label = labelOf(e[2])
        at[label] = at[label] or e[1]
    end
    for section, labels in pairs(want) do
        for _, label in ipairs(labels) do T.eq(at[label], section, label) end
    end
    ns.Workspace.Close()
end)

T.test("player v2 page: the V2 border's and background's color and opacity change what is drawn", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local c = appearance(ns)
    local m = f.health.material
    T.truthy(near3(f.material.border.color, ns.Style.M028.classes.DRUID[1]), "the class color by default")
    T.truthy(c["Custom border color"].o.disabled(), "the custom color waits for its source")
    ns.Controls.Set(c["Border color"], "custom")
    ns.Controls.Set(c["Custom border color"], { 0.2, 0.4, 0.6 })
    T.truthy(near3(f.material.border.color, { 0.2, 0.4, 0.6 }), "the border drawn in the new color")
    local shown = 0
    for key, t in pairs(m.view.jk) do
        if key:find("^mat:border") and t:IsShown() then
            shown = shown + 1
            T.truthy(near3({ t:GetVertexColor() }, { 0.2, 0.4, 0.6 }), key)
        end
    end
    T.truthy(shown > 0, "border strokes drawn")
    ns.Controls.Set(c["Border opacity"], 40)
    T.eq(f.material.border.alpha, 0.4, "the border's opacity")
    ns.Controls.Set(c["Health background color"], { 0.3, 0.1, 0.1 })
    T.truthy(near3({ f.health.back:GetVertexColor() }, { 0.3, 0.1, 0.1 }), "the well in the new color")
    ns.Controls.Set(c["Health background opacity"], 50)
    T.eq(select(4, f.health.back:GetVertexColor()), 0.5, "the well at half")
    T.truthy(c["Custom border color"].o.reset and not c["Custom border color"].o.disabled(), "live under V2, with its reset")
    local raw = ns.Layout.Peek("player")
    T.truthy(near3(raw["border.color"], { 0.2, 0.4, 0.6 }), "the one shared key, border.color")
    T.truthy(P.Set("architecture", "porcelain"))
    c = appearance(ns)
    T.truthy(c["Custom border color"].o.disabled(), "the V2 row rests under Porcelain")
    local live = 0
    for _, e in ipairs(sections(ns)) do
        if labelOf(e[2]) == "Border color" and not e[2].o.disabled() then live = live + 1 end
    end
    T.eq(live, 1, "Porcelain's own row live, one per body")
    ns.Workspace.Close()
end)

T.test("player v2 page: each control's effect, persistence, reset, and a value kept across a switch", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local c = appearance(ns)
    ns.Controls.Set(c["Vibrancy %"], 80)
    T.eq(f.material.glow, 80, "the glow drawn at 80")
    T.eq(rawget(ns.Layout.Peek("player"), "glow.strength"), 80, "stored")
    ns.Controls.Set(c["Fill"], "both")
    T.eq(f.material.mode, "both", "the Both fill drawn")
    T.truthy(f.health.material.lo:IsShown(), "its pieces")
    ns.Controls.Set(c["Angle size (px)"], 6)
    T.eq(f.material.cut, 6, "a 6 px angle")
    ns.Controls.Set(c["Identity stroke"], "spine")
    T.eq(f.material.identity.kind, "spine")
    ns.Controls.Set(c["Ghost wait"], 1.5)
    T.eq(P.Settings()["ghost.delay"], 1.5)
    ns.Controls.Set(c["Architecture"], "porcelain")
    T.falsy(c["Angle size (px)"].o.disabled() == false, "the V2 rows rest under Porcelain")
    ns.Controls.Set(c["Architecture"], "v2")
    local st = P.Settings()
    T.eq(st["glow.strength"], 80, "kept across the switch")
    T.eq(st["health.cut"], 6)
    T.eq(st["health.mode"], "both")
    c["Vibrancy %"].o.reset.run()
    T.isnil(rawget(ns.Layout.Peek("player"), "glow.strength"), "reset: follows its default again")
    T.eq(f.material.glow, 0, "none, as shipped")
    ns.Workspace.Close()
end)

T.test("player v2 page: a value set equal to its default still shows its reset mark", function()
    local _, ns = load()
    local c = appearance(ns)
    local glow = c["Vibrancy %"]
    ns.Player.Reset("glow.strength")        -- the former look stores one
    T.truthy(glow.o.reset.isDefault(), "untouched: no mark")
    ns.Controls.Set(glow, 50)
    ns.Controls.Set(glow, 0)
    T.eq(rawget(ns.Layout.Peek("player"), "glow.strength"), 0, "the player's 0 is stored")
    T.falsy(glow.o.reset.isDefault(), "a mark, though 0 is the default")
    glow.o.reset.run()
    T.truthy(glow.o.reset.isDefault(), "reset")
    local fill = c["Health fill opacity"]
    T.truthy(ns.Player.Set("health.alpha", 1))
    T.falsy(fill.o.reset.isDefault(), "the page's own bindings follow presence too")
    ns.Workspace.Close()
end)
-- == Review round one (docs/tasks/player-v2-health.yaml): switching, D4 and the controls ==

local H = require("pu_harness")

-- Runs every plugin and Daylight UI OnUpdate the client would run, in 50 ms steps.
local function motion(seconds)
    for _ = 1, math.ceil(seconds / 0.05) do
        for _, d in ipairs(H.OnUpdateFrames()) do stub.RunOnUpdate(d.frame, 0.05) end
    end
end

local function alpha(t) return select(4, t:GetVertexColor()) end

T.test("player v2 F1: the ghost's opacity is the setting's on damage, 0 included", function()
    stub.AlphaRule = true
    local ok, err = pcall(function()
        for _, a in ipairs({ 0, 0.32, 0.78 }) do
            local _, ns = load()
            local P, f = ns.Player, ns.Player.Frame()
            T.truthy(P.Set("border.damageFlash", false))
            T.truthy(P.Set("ghost.alpha", a))
            local m = f.health.material
            stub.units.player.health = 400
            stub.FireEvent("UNIT_HEALTH", "player")
            T.truthy(f.health.ghost.holding, a .. ": the ghost holds")
            T.eq(m.ghost:GetAlpha(), a, a .. ": the ghost's one alpha is the setting")
            if a == 0 then T.falsy(m.ghost:IsShown(), "0 stays hidden") end
        end
    end)
    stub.AlphaRule = nil
    if not ok then error(err, 0) end
end)

T.test("player v2 F2: a body asked for in a fight waits for the layout; the drawn body keeps working whole", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local m = f.health.material
    T.truthy(P.Set("health.mode", "both"))
    stub.EnterCombat()
    T.truthy(P.Set("architecture", "porcelain"))
    stub.units.player.health, stub.units.player.maxHealth = 201, 870
    stub.FireEvent("UNIT_HEALTH", "player")
    T.eq(f.arch, "v2", "still V2 in the fight")
    T.eq(stub.Plain(m.split:GetValue()), 201, "the Both helper follows the bar")
    T.eq(stub.Plain(select(2, m.split:GetMinMaxValues())), 870)
    T.truthy(m.past:IsShown(), "the material stays drawn")
    stub.LeaveCombat()
    T.eq(f.arch, "porcelain", "applied once the fight ends")
    T.falsy(m.past:IsShown(), "the material put away")

    local _, ns2 = load({ arch = "porcelain" })
    local P2, f2 = ns2.Player, ns2.Player.Frame()
    stub.EnterCombat()
    T.truthy(P2.Set("architecture", "v2"))
    stub.FireEvent("UNIT_HEALTH", "player")
    T.eq(f2.health:GetStatusBarTexture():GetTexture(), ns2.Media.Bars.Porcelain, "Porcelain's field kept in the fight")
    T.isnil(f2.health.material, "no material made before the layout")
    stub.LeaveCombat()
    T.eq(f2.arch, "v2")
    T.truthy(f2.health.material and f2.health.material.past:IsShown(), "V2 drawn after the fight")
end)

T.test("player v2 F3: Porcelain gets its missing-health background back after a V2 well at 0", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("missing.alpha", 0))
    T.falsy(f.health.back:IsShown(), "the V2 well hidden at 0")
    T.truthy(P.Set("architecture", "porcelain"))
    T.truthy(P.Reset("missing.alpha"))
    T.truthy(f.health.back:IsShown(), "Porcelain's background shown")
    T.eq(alpha(f.health.back), ns.Style.UNIT.missingAlpha, "at Porcelain's 0.8")
end)

T.test("player v2 F4: switching keeps one ghost per body, painted when its body comes back", function()
    stub.AlphaRule = true
    local ok, err = pcall(function()
        local DUI, ns = load()
        DUI:Set("UnitFrames", "colors.ghost", "health")
        local P, f = ns.Player, ns.Player.Frame()
        local helpers = {}
        for i = 1, 3 do
            T.truthy(P.Set("architecture", "porcelain"))
            local g = f.health.ghost
            T.truthy(g and not g.own, "Porcelain's ghost " .. i)
            helpers[g.helper] = true
            T.near(alpha(g.tex), ns.Style.GHOST.alpha, 1e-9, "its resolved alpha, not white at 1")
            stub.units.player.health = 600 - i * 50
            stub.FireEvent("UNIT_HEALTH", "player")
            T.near(alpha(g.tex), ns.Style.GHOST.alpha, 1e-9, "and after damage")
            T.truthy(P.Set("architecture", "v2"))
        end
        T.eq(T.count(helpers), 1, "one helper made, kept across switches")
    end)
    stub.AlphaRule = nil
    if not ok then error(err, 0) end
end)

T.test("player v2 F5: a fade from before a switch or a disable never touches the next ghost", function()
    stub.AlphaRule = true
    local ok, err = pcall(function()
        local _, ns = load()
        local P, f = ns.Player, ns.Player.Frame()
        local m = f.health.material
        T.truthy(P.Set("border.damageFlash", false))
        T.truthy(P.Set("ghost.style", "fade"))
        T.truthy(P.Set("ghost.delay", 0.2))
        stub.timeTimers = true
        stub.units.player.health = 500
        stub.FireEvent("UNIT_HEALTH", "player")
        stub.Advance(0.21)
        stub.RunTimers()
        T.truthy(f.health.ghost.fading, "a fade runs")
        T.truthy(P.Set("architecture", "porcelain"))
        T.truthy(P.Set("architecture", "v2"))
        stub.units.player.health = 300
        stub.FireEvent("UNIT_HEALTH", "player")
        T.truthy(f.health.ghost.holding, "a new hold")
        motion(1)
        T.eq(m.ghost:GetAlpha(), 0.78, "the old fade did not run on")

        stub.Advance(0.21)
        stub.RunTimers()
        T.truthy(f.health.ghost.fading, "a second fade")
        ns.mod.db.player.enabled = false
        ns.Player.Apply()
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
        stub.units.player.health = 100
        stub.FireEvent("UNIT_HEALTH", "player")
        motion(1)
        T.eq(m.ghost:GetAlpha(), 0.78, "nor across a disable and enable")
        stub.timeTimers = nil
    end)
    stub.timeTimers, stub.AlphaRule = nil, nil
    if not ok then error(err, 0) end
end)

-- The highest alpha among the overlay's items whose key starts with prefix.
local function strokeAlpha(m, prefix)
    local most
    for key, t in pairs(m.view.jk) do
        if key:find("^mat:" .. prefix) and t:IsShown() then
            local a = t:GetAlpha()
            if not most or a > most then most = a end
        end
    end
    return most
end

T.test("player v2 F6: the identity stroke's opacity is the setting's, exactly", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("identity.weight", 2))
    for _, kind in ipairs({ "underline", "spine" }) do
        T.truthy(P.Set("identity.kind", kind))
        for _, a in ipairs({ 0.5, 1 }) do
            T.truthy(P.Set("identity.alpha", a))
            T.near(strokeAlpha(f.health.material, kind), a, 1e-9, kind .. " at " .. a)
        end
    end
end)

T.test("player v2 F7: saturation and brightness act on the V2 fill colors", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("health.saturation", 0))
    local lo, hi = ends(f.health:GetStatusBarTexture())
    T.near(lo[1], lo[2], 1e-3, "saturation 0: gray at the start")
    T.near(lo[2], lo[3], 1e-3)
    T.near(hi[1], hi[3], 1e-3, "and at the end")
    T.truthy(P.Set("health.saturation", 1))
    T.truthy(P.Set("health.brightness", 0.5))
    lo = ends(f.health:GetStatusBarTexture())
    T.near(lo[1], ns.Style.M028.classes.DRUID[1][1] * 0.5, 1e-6, "brightness halves the class pair")
    T.truthy(P.Set("health.mode", "dark"))
    lo = ends(f.health:GetStatusBarTexture())
    T.near(lo[1], ns.Style.R1.dark[1] * 0.5, 1e-6, "and the Dark fill")
end)

T.test("player v2 F8: leaving a number field unedited writes nothing; fields show their precision", function()
    local _, ns = load()
    local P = ns.Player
    local c = appearance(ns)
    T.eq(c["Grain opacity"].field:GetText(), "6.5", "the curated 6.5% reads 6.5")
    local function snapshot()
        local out = {}
        for k, v in pairs(ns.Layout.Peek("player")) do out[k] = type(v) == "table" and table.concat(v, ",") or tostring(v) end
        return out
    end
    local before = snapshot()
    local n = 0
    for label, ctl in pairs(c) do
        if ctl.field and ctl.o.min then
            local leave = ctl.field:GetScript("OnEditFocusLost")
            leave(ctl.field)
            n = n + 1
            T.deq(snapshot(), before, label .. ": nothing stored")
        end
    end
    T.truthy(n >= 10, "fields tried: " .. n)
    T.truthy(P.Set("border.size", 0.5))
    T.truthy(P.Set("architecture", "porcelain"))
    c = appearance(ns)
    local step = c["Border thickness"]
    T.eq(step.field:GetText(), "0.5", "Porcelain's stepper shows 0.5")
    step.field:GetScript("OnEditFocusLost")(step.field)
    T.eq(P.Settings()["border.size"], 0.5, "and leaving it keeps 0.5")
    ns.Workspace.Close()
end)

T.test("player v2 F9: turning a feature off ends what it is doing now", function()
    local _, ns = load()
    local P, f, R = ns.Player, ns.Player.Frame(), ns.Style.R1
    local m = f.health.material
    stub.timeTimers, stub.timeAnimations = true, true
    local fl = m.flash
    stub.FireEvent("UNIT_COMBAT", "player", "WOUND", "", 1, 1)
    T.truthy(fl.fade:IsPlaying() and fl.view.layer:IsShown(), "a flash fades")
    T.truthy(P.Set("border.damageFlash", false))
    T.falsy(fl.fade:IsPlaying() or fl.view.layer:IsShown(), "flash off: it ends at once")
    T.truthy(near3(f.material.border.color, ns.Style.M028.classes.DRUID[1]), "the border at rest")
    T.eq(f.material.border.size, 1.5)
    T.truthy(P.Set("border.damageFlash", true))
    stub.FireEvent("UNIT_COMBAT", "player", "WOUND", "", 1, 1)
    T.truthy(P.Set("architecture", "porcelain"))
    T.falsy(fl.fade:IsPlaying() or fl.view.layer:IsShown(), "a switch away ends the flash")
    T.truthy(P.Set("architecture", "v2"))
    T.falsy(fl.view.layer:IsShown(), "and it does not come back")

    T.truthy(P.Set("shadow.alpha", 0.5))
    T.truthy(m.shadow.on and m.under:IsShown(), "a shadow and the bloom drawn")
    T.truthy(P.Set("bloom.alpha", 0))
    T.falsy(m.bloom.on, "bloom 0: off at once")
    for i = 1, #m.bloom.pool do T.falsy(m.bloom.pool[i]:IsShown(), "bloom piece " .. i .. " hidden") end
    T.truthy(m.under:IsShown(), "the shadow stays")
    T.truthy(P.Set("shadow.alpha", 0))
    T.falsy(m.shadow.on or m.under:IsShown(), "shadow 0: off at once")
    for i = 1, #m.shadow.pool do T.falsy(m.shadow.pool[i]:IsShown(), "shadow piece " .. i .. " hidden") end

    stub.units.player.health = 400
    stub.FireEvent("UNIT_HEALTH", "player")
    T.truthy(f.health.ghost.holding, "a hold")
    T.truthy(P.Set("ghost.on", false))
    T.falsy(m.ghost:IsShown(), "ghost off mid-hold: hidden")
    T.falsy(P.GhostBusy(), "and its wait ended")
    T.truthy(P.Set("ghost.on", true))
    T.truthy(P.Set("ghost.style", "fade"))
    stub.units.player.health = 300
    stub.FireEvent("UNIT_HEALTH", "player")
    stub.Advance(0.81)
    stub.RunTimers()
    T.truthy(f.health.ghost.fading, "a fade runs")
    T.truthy(P.Set("ghost.on", false))
    T.falsy(m.ghost:IsShown(), "ghost off mid-fade: hidden")
    T.falsy(P.GhostBusy(), "and the fade ended")
    stub.Advance(1)
    stub.RunTimers()
    T.falsy(m.ghost:IsShown(), "no old timer shows it again")

    T.truthy(P.Set("glow.strength", 0))
    for i = 1, 3 do T.falsy(m.glow[i]:IsShown(), "glow 0: hidden at once") end
    T.truthy(P.Set("identity.kind", "none"))
    T.isnil(strokeAlpha(m, "underline"), "identity none: no stroke")
    stub.timeTimers, stub.timeAnimations = nil, nil
end)

-- Every part of the health body and its frames, counted.
local function parts(f)
    local n = f.health:GetNumRegions() + select("#", f.health:GetChildren()) + select("#", f.frame:GetChildren())
    for _, child in ipairs({ f.health:GetChildren() }) do n = n + child:GetNumRegions() end
    return n
end

T.test("player v2: switching bodies back and forth mid-hold, mid-fade and mid-flash keeps parts and paint whole", function()
    stub.AlphaRule = true
    local ok, err = pcall(function()
        local DUI, ns = load()
        DUI:Set("UnitFrames", "colors.ghost", "health")
        local P, f, R = ns.Player, ns.Player.Frame(), ns.Style.R1
        local m = f.health.material
        T.truthy(P.Set("missing.alpha", 0))
        T.truthy(P.Set("ghost.style", "fade"))
        T.truthy(P.Set("ghost.delay", 0.2))
        T.truthy(P.Set("shadow.alpha", 0.4))
        stub.timeTimers, stub.timeAnimations = true, true
        local count
        for i = 1, 4 do
            -- V2, mid-hold, mid-fade and mid-flash.
            stub.units.player.health = 900 - i * 100
            stub.FireEvent("UNIT_HEALTH", "player")
            if i % 2 == 0 then
                stub.Advance(0.21)
                stub.RunTimers()
            end
            stub.FireEvent("UNIT_COMBAT", "player", "WOUND", "", 1, 1)
            T.truthy(P.Set("architecture", "porcelain"))
            motion(0.5)
            stub.Advance(1)
            stub.RunTimers()
            T.falsy(m.past:IsShown() or m.over:IsShown(), i .. ": the material away")
            T.falsy(m.under:IsShown() or m.bloom.on or m.shadow.on, i .. ": the bloom and shadow away")
            T.falsy(m.flash.view.layer:IsShown() or m.flash.fade:IsPlaying(), i .. ": the flash ended with its body")
            for _, mk in ipairs(m.masks) do T.eq(mk:GetTexture(), ns.Media.WHITE, i .. ": no angle on Porcelain") end
            T.falsy(m.ghost:IsShown(), i .. ": the V2 ghost hidden")
            local c = f.colors
            local r, g, b, a = f.health:GetStatusBarTexture():GetVertexColor()
            T.truthy(near3({ r, g, b }, c.field) and math.abs(a - c.fieldAlpha) < 1e-9, i .. ": Porcelain's field painted")
            T.eq(alpha(f.health.back), 0, i .. ": its background at the shared 0")
            local pg = f.health.ghost
            T.truthy(pg and not pg.own, i .. ": Porcelain's ghost in use")
            T.near(alpha(pg.tex), ns.Style.GHOST.alpha, 1e-9, i .. ": painted at its alpha")

            T.truthy(P.Set("architecture", "v2"))
            stub.Advance(1)
            stub.RunTimers()
            motion(0.5)
            local res = f.material
            T.truthy(near3(res.border.color, ns.Style.M028.classes.DRUID[1]), i .. ": the border at rest")
            T.falsy(m.flash.view.layer:IsShown(), i .. ": no flash brought back")
            T.truthy(m.under:IsShown() and m.bloom.on and m.shadow.on, i .. ": the bloom and shadow back")
            T.near(select(4, m.bloom.pool[1]:GetVertexColor()), res.bloom.alpha, 1e-9, i .. ": the bloom at its alpha")
            T.near(select(4, m.shadow.pool[1]:GetVertexColor()), 0.4, 1e-9, i .. ": the shadow at its alpha")
            T.falsy(f.health.back:IsShown(), i .. ": the well at 0 hidden")
            local _, hi = ends(f.health:GetStatusBarTexture())
            T.eq(hi[4], res.alpha, i .. ": the fill at its alpha")
            T.eq(alpha(m.glow[1]), res.alpha, i .. ": the glow at its alpha")
            T.truthy(f.health.ghost.own, i .. ": the V2 ghost in use")
            T.falsy(m.ghost:IsShown(), i .. ": hidden until a hit")
            T.eq(m.ghost:GetAlpha(), res.ghostAlpha, i .. ": at its alpha")
            T.falsy(P.GhostBusy(), i .. ": nothing of the last body still runs")
            if not count then count = parts(f) else T.eq(parts(f), count, i .. ": no part made on a repeat switch") end
        end
        T.eq(T.count(f.health.ghosts), 2, "one ghost per body")
    end)
    stub.timeTimers, stub.timeAnimations, stub.AlphaRule = nil, nil, nil
    if not ok then error(err, 0) end
end)

T.test("player v2: every Appearance control is live under its body or off in place with its reason", function()
    local _, ns = load()
    local P = ns.Player
    local c = appearance(ns)
    local function off(label) return c[label].o.disabled() end
    T.truthy(off("Health color") and c["Health color"].o.reason():find("Porcelain"), "Porcelain's health color off, said why")
    T.truthy(off("Signature") and off("Health material") and off("Class tint"), "Porcelain's own rows off")
    T.falsy(off("Saturation %") or off("Brightness %") or off("Health fill opacity"), "the shared rows live")
    T.falsy(off("Vibrancy %"), "V2's rows live")
    T.truthy(P.Set("architecture", "porcelain"))
    c = appearance(ns)
    T.truthy(off("Vibrancy %") and c["Vibrancy %"].o.reason():find("V2"), "V2's rows off under Porcelain, said why")
    T.falsy(off("Health color") or off("Signature"), "Porcelain's rows live")
    ns.Workspace.Close()
end)

-- == The size rule (owner, 2026-12-12) ==

T.test("player v2 size: a fresh profile takes V2's curated size, not Daylight UI's frame", function()
    local DUI, ns = load({ on = false, shipped = true })
    DUI:Set("UnitFrames", "player.width", 250)
    DUI:Set("UnitFrames", "player.height", 60)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local f, raw = ns.Player.Frame(), ns.Layout.Peek("player")
    T.eq(f.px.W .. "x" .. f.px.H, ns.Style.COMIC.width .. "x" .. ns.Style.COMIC.height, "the curated size")
    T.isnil(rawget(raw, "w"), "no width stored")
    T.isnil(rawget(raw, "h"), "no height stored")
    T.eq(raw.adopted.w, 250, "Daylight UI's width kept for Porcelain")
    T.truthy(ns.Player.Set("architecture", "porcelain"))
    T.eq(f.px.W, 300, "Porcelain draws the adopted width, as before")
    T.eq(DUI.API.GetSetting("UnitFrames", "player.width"), 250, "Daylight UI's value untouched")
end)

T.test("player v2 size: a profile from before V2 takes the curated size once; Porcelain keeps its sizes", function()
    local _, ns = load({ on = false })
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.player = { w = 290, h = 33, inherited = true }
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local f, raw = ns.Player.Frame(), ns.Layout.Peek("player")
    T.eq(f.px.W .. "x" .. f.px.H, ns.Style.COMIC.width .. "x" .. ns.Style.COMIC.height, "V2's curated size")
    T.eq(rawget(raw, "architecture"), "v2", "the architecture stored, so it runs once")
    T.eq(raw.adopted.w .. "x" .. raw.adopted.h, "290x33", "the old sizes kept for Porcelain")
    T.truthy(ns.Player.Set("architecture", "porcelain"))
    T.eq(f.px.W, 348, "Porcelain draws the old width")
    local _, ns2 = load({ on = false })
    ns2.mod.db.instances = ns2.mod.db.instances or {}
    ns2.mod.db.instances.player = { w = 290, architecture = "porcelain", inherited = true }
    ns2.mod.db.player.enabled = true
    ns2.Player.Apply()
    T.eq(rawget(ns2.Layout.Peek("player"), "w"), 290, "a profile that chose Porcelain keeps its stored width")
end)

T.test("player v2 size: a size the owner sets after V2 is kept, through switches and reloads", function()
    local _, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    T.truthy(P.Set("w", 320 / 1.2))
    T.truthy(P.Set("architecture", "porcelain"))
    T.eq(f.px.W, 320, "kept under Porcelain")
    T.truthy(P.Set("architecture", "v2"))
    T.eq(f.px.W, 320, "and back under V2")
    local raw = ns.Layout.Peek("player")
    ns.Player.SizeRule(raw)
    T.eq(rawget(raw, "w"), 320 / 1.2, "the rule never runs again on it")
end)
-- Every shared key as the live frame resolved it (Player.Values via I.Colors) and as the store
-- resolves it, against body arch's defaults.
local SHARED = { "w", "h", "missing.color", "missing.alpha", "border.color", "border.alpha", "border.size" }

local function sharedFollow(ns, arch, what)
    local want = ns.Player.ARCHITECTURE[arch]
    local st, v = ns.Player.Settings(), ns.Player.Frame().values
    local drawn = { w = st.w, h = st.h, ["missing.color"] = v.missingColor, ["missing.alpha"] = v.missingAlpha,
        ["border.color"] = v.borderColor, ["border.alpha"] = v.borderAlpha, ["border.size"] = v.borderSize }
    for _, k in ipairs(SHARED) do
        local w = want[k]
        if type(w) == "table" then
            T.truthy(near3(drawn[k], w) and near3(st[k], w), what .. ": " .. k .. " is " .. arch .. "'s")
        else
            T.eq(drawn[k], w, what .. ": " .. k .. " drawn as " .. arch .. "'s")
            T.eq(st[k], w, what .. ": " .. k .. " resolved as " .. arch .. "'s")
        end
    end
end

T.test("player v2 F2: in a fight every default follows the body drawn until the layout applies the new one", function()
    for _, pair in ipairs({ { "v2", "porcelain" }, { "porcelain", "v2" } }) do
        local from, to = pair[1], pair[2]
        local _, ns = load({ arch = from ~= "v2" and from or nil, shipped = true })
        local P = ns.Player
        stub.EnterCombat()
        T.truthy(P.Set("architecture", to))
        stub.FireEvent("UNIT_DISPLAYPOWER", "player")
        sharedFollow(ns, from, from .. " to " .. to .. ", UNIT_DISPLAYPOWER")
        stub.FireEvent("UNIT_HEALTH", "player")
        sharedFollow(ns, from, from .. " to " .. to .. ", a health event")
        T.truthy(P.Set("glow.strength", 30))
        sharedFollow(ns, from, from .. " to " .. to .. ", a settings change")
        T.eq(P.Frame().arch, from, "still drawn as " .. from)
        stub.LeaveCombat()
        T.eq(P.Frame().arch, to, "applied after the fight")
        sharedFollow(ns, to, from .. " to " .. to .. ", after the fight")
    end
end)
-- == Colors (owner, 2026-12-12: "the Chromatic should ALSO allow for color") ==

T.test("player v2: Chromatic takes the class pair or the player's own; the vibrancy, bloom and border follow it or their own", function()
    local _, ns = load()
    local P, f, R = ns.Player, ns.Player.Frame(), ns.Style.M028
    local m = f.health.material
    local st = P.Settings()
    T.eq(st["health.source"], "class", "untouched under V2: the class pair")
    T.truthy(near3(st["health.custom"], R.classes.DRUID[1]) and near3(st["health.custom2"], R.classes.DRUID[2]),
        "the custom pair starts at the Study 028 pair")
    local function glowColor() return { m.glow[2]:GetVertexColor() } end
    local function bloomColor() return { m.bloom.pool[1]:GetVertexColor() } end
    T.truthy(near3(glowColor(), R.classes.DRUID[2]), "the edge glow in the fill's end color")
    T.truthy(near3(bloomColor(), R.classes.DRUID[1]), "the bloom in the fill's start color")
    T.truthy(P.Set("health.custom", { 0.1, 0.2, 0.9 }))
    local lo = ends(f.health:GetStatusBarTexture())
    T.truthy(near3(lo, R.classes.DRUID[1]), "a custom color waits for the custom source")
    T.truthy(P.Set("health.source", "custom"))
    T.truthy(P.Set("health.custom2", { 0.8, 0.1, 0.5 }))
    local hi
    lo, hi = ends(f.health:GetStatusBarTexture())
    T.truthy(near3(lo, { 0.1, 0.2, 0.9 }) and near3(hi, { 0.8, 0.1, 0.5 }), "the player's own gradient")
    T.truthy(near3(glowColor(), { 0.8, 0.1, 0.5 }), "the edge glow follows the end")
    T.truthy(near3(bloomColor(), { 0.1, 0.2, 0.9 }), "the bloom follows the start")
    T.truthy(near3(f.material.border.color, { 0.1, 0.2, 0.9 }), "and the border")
    T.truthy(P.Set("health.mode", "dark"))
    T.truthy(near3(bloomColor(), { 0.1, 0.2, 0.9 }), "the bloom keeps the pair's start under Dark")
    T.truthy(near3(f.material.border.color, { 0.1, 0.2, 0.9 }), "and the border too")
    T.truthy(P.Set("health.mode", "chromatic"))
    T.truthy(P.Set("health.saturation", 0))
    lo = ends(f.health:GetStatusBarTexture())
    T.truthy(math.abs(lo[1] - lo[2]) < 1e-6 and math.abs(lo[2] - lo[3]) < 1e-6, "saturation still applies on top")
    T.truthy(P.Set("health.saturation", 1))
    T.truthy(P.Set("glow.source", "custom"))
    T.truthy(P.Set("glow.custom", { 0.3, 0.9, 0.3 }))
    T.truthy(near3(glowColor(), { 0.3, 0.9, 0.3 }), "the edge glow's own color")
    T.truthy(P.Set("bloom.source", "custom"))
    T.truthy(P.Set("bloom.custom", { 0.9, 0.9, 0.1 }))
    T.truthy(near3(bloomColor(), { 0.9, 0.9, 0.1 }), "the bloom's own color")
    T.truthy(P.Set("bloom.alpha", 1))
    T.near(select(4, m.bloom.pool[1]:GetVertexColor()), 1, 1e-9, "opacity 100: solid")
    T.truthy(P.Set("bloom.saturation", 0))
    local bc = bloomColor()
    T.truthy(math.abs(bc[1] - bc[3]) < 1e-9, "saturation 0: a gray")
    T.truthy(P.Set("architecture", "porcelain"))
    T.eq(P.Settings()["health.source"], "custom", "the one key Porcelain shares")
    ns.Layout.Peek("player")["health.source"] = nil
    T.eq(P.Settings()["health.source"], "neutral", "untouched under Porcelain: its own default")
end)

-- == The text offsets (owner, 2026-12-12: "the text x y sliders don't show live") ==

T.test("player page: the text X and Y sliders show the selected text's offset and move it live while held", function()
    local DUI, ns = load()
    local P, f = ns.Player, ns.Player.Frame()
    local c = appearance(ns)
    local X, Y, pick = c["X"], c["Y"], c["Text"]
    local function at(fs) local _, _, _, x, y = fs:GetPoint(1) return x, y end

    -- A text's preview never moves the mover: its saved spot and the frame's point stay.

    local key = ns.Layout.MoverKey(ns.Player.KEY)
    local spot = { 10, 100 }
    DUI.DB.Positions()[key] = spot
    P.Layout()
    local function framePoint()
        local _, _, _, x, y = f.frame:GetPoint(1)
        return stub.Plain(x) .. "," .. stub.Plain(y)
    end
    local placed = framePoint()
    T.truthy(P.Set("percent.x", 12))
    ns.Workspace.Refresh()
    ns.Controls.Set(pick, "percent")
    T.eq(X.o.get(), 12, "the selected text's stored offset")
    T.eq(X.field:GetText(), "12", "in the number")
    ns.Controls.Set(pick, "name")
    T.eq(X.o.get(), 0, "another text: its own")
    T.eq(X.field:GetText(), "0")
    local x0, y0 = at(f.text.name)
    local writes = 0
    local set = P.Set
    P.Set = function(...) writes = writes + 1 return set(...) end
    ns.Controls.Set(X, 10)
    local x1 = at(f.text.name)
    T.near(x1 - x0, ns.Geometry.Px(f.frame, 10 * 1.2), 1e-6, "set to 10: the name moved 10 units on the live frame")
    P.Set = set
    T.eq(rawget(ns.Layout.Peek("player"), "name.x"), 10, "stored")
    T.near((at(f.text.name)) - x0, ns.Geometry.Px(f.frame, 12), 1e-6, "and drawn there")
    T.truthy(writes >= 1, "drawn through the setter")
    ns.Controls.Set(Y, -5)
    local _, y1 = at(f.text.name)
    T.near(y1 - y0, ns.Geometry.Px(f.frame, -6), 1e-6, "Y at -5: 5 units down")
    ns.Controls.Set(Y, 20)
    ns.Controls.Set(Y, -5)
    T.eq(P.Settings()["name.y"], -5)
    T.eq(DUI.DB.Positions()[key], spot, "the saved spot is the same table")
    T.eq(spot[1] .. "," .. spot[2] .. "," .. tostring(spot.at), "10,100,nil", "and holds the same spot")
    T.eq(framePoint(), placed, "the frame did not move")
    T.eq(P.Settings()["percent.x"], 12, "the other text untouched")
    X.o.reset.run()
    T.eq(X.o.get(), 0, "reset: back to 0, where the alignment puts it")
    T.near((at(f.text.name)), x0, 1e-6, "0 is the text's own place")
    ns.Workspace.Close()
end)

T.test("player v2 page: Chromatic colors shows Porcelain's other health sources as the class pair they draw", function()
    local _, ns = load()
    local P = ns.Player
    local c = appearance(ns)
    T.truthy(P.Set("health.source", "neutral"))
    T.eq(c["Chromatic colors"].o.get(), "class", "neutral draws the class pair under V2")
    T.truthy(P.Set("health.source", "value"))
    T.eq(c["Chromatic colors"].o.get(), "class")
    local lo = ends(ns.Player.Frame().health:GetStatusBarTexture())
    T.truthy(near3(lo, ns.Style.M028.classes.DRUID[1]), "and draws it")
    T.falsy(c["Chromatic colors"].o.reset.isDefault(), "a stored value keeps its reset mark")
    ns.Workspace.Close()
end)

-- == Prediction colors under V2 (docs/tasks/predict-colors.yaml) ==

-- What draws a layer: its slanted segment on the material, the bar itself in Porcelain.
local function drawn(bar)
    local s = bar.segment
    if s and s.striped then return s.stripes end
    return s and s.base or nil
end

local function color(bar)
    local r, g, b, a
    if drawn(bar) then r, g, b, a = drawn(bar):GetVertexColor() else r, g, b, a = bar:GetStatusBarColor() end
    return { r, g, b }, a
end

T.test("player v2 predictions: PenUltimate UI's own colors and opacities by default, in tintable stripes", function()
    local DUI, ns = load({ before = function() stub.HealCalc() end })
    local p, V, P = ns.Player.Frame().predict, ns.Style.PREDICTION_V2, ns.Player
    DUI:Set("UnitFrames", "colors.healAbsorbs", true)
    DUI:Set("UnitFrames", "colors.absorbColor", { 0.1, 0.2, 0.3 })
    T.eq(P.Settings()["predict.source"], "custom", "V2 draws its own colors while untouched")
    T.isnil(rawget(ns.Layout.Peek("player"), "predict.source"), "nothing stored")
    for _, k in ipairs({ { "heals", "heals" }, { "absorbs", "absorbs" }, { "over", "overshield" },
        { "healAbsorbs", "healAbsorbs" } }) do
        local c, a = color(p[k[1]])
        T.truthy(near3(c, V[k[2]]), k[2] .. ": V2's color, not Daylight UI's")
        T.near(a, V[k[2] .. "Alpha"], 1e-9, k[2] .. ": V2's opacity")
    end
    local stripes = DUI.API.Media("exec-stripes.png")
    T.eq(p.absorbs.segment.stripes:GetTexture(), stripes, "the absorb in white stripes a color can tint")
    T.eq(p.over.segment.stripes:GetTexture(), stripes, "and the overshield")
    T.falsy(p.heals.segment.striped, "the heals flat")
    for _, k in ipairs({ "heals", "absorbs", "over", "healAbsorbs" }) do
        for part, bar in pairs({ own = p[k], gate = p[k].segment.gate, edge = p[k].segment.edge }) do
            T.eq(bar:GetStatusBarTexture():GetTexture(), ns.Media.COMIC.clear, k .. " " .. part .. ": an upright fill with nothing to show")
        end
    end
    T.truthy(P.Set("predict.source", "daylight"))
    local c, a = color(p.absorbs)
    T.truthy(near3(c, { 0.1, 0.2, 0.3 }), "Daylight UI's colors stay selectable")
    T.near(a, ns.Style.PREDICTION.absorbsAlpha, 1e-9, "with Daylight UI's opacity")
    T.eq(p.absorbs.segment.stripes:GetTexture(), ns.Media.SHIELD, "and the game's shield art")
end)

T.test("player v2 predictions: each color and opacity is the instance's own, clamped, and resets to V2's", function()
    local DUI, ns = load({ before = function() stub.HealCalc() end })
    local p, V, P = ns.Player.Frame().predict, ns.Style.PREDICTION_V2, ns.Player
    DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
    T.truthy(P.Set("predict.ownHeals", { 0.9, 0.8, 0.1 }))
    T.truthy(P.Set("predict.ownHealsAlpha", 0.3))
    local c, a = color(p.heals)
    T.truthy(near3(c, { 0.9, 0.8, 0.1 }) and math.abs(a - 0.3) < 1e-9, "your heals, split by Daylight UI's Your heals")
    c, a = color(p.others)
    T.truthy(near3(c, V.heals) and math.abs(a - V.healsAlpha) < 1e-9, "everyone else's keep V2's")
    T.truthy(P.Set("predict.overshield", { 0.2, 0.3, 0.4 }))
    T.truthy(P.Set("predict.overshieldAlpha", 0.6))
    c, a = color(p.over)
    T.truthy(near3(c, { 0.2, 0.3, 0.4 }) and math.abs(a - 0.6) < 1e-9, "the overshield's own color and opacity")
    c = color(p.absorbs)
    T.truthy(near3(c, V.absorbs), "the absorb keeps its own")
    T.truthy(P.Set("predict.absorbsAlpha", 2))
    T.eq(P.Settings()["predict.absorbsAlpha"], 1, "an opacity is clamped to 0..1")
    T.truthy(P.Set("predict.healAbsorbsAlpha", 0))
    DUI:Set("UnitFrames", "colors.healAbsorbs", true)
    T.eq(select(2, color(p.healAbsorbs)), 0, "opacity 0 draws nothing")
    P.Reset("predict.overshield")
    P.Reset("predict.overshieldAlpha")
    c, a = color(p.over)
    T.truthy(near3(c, V.overshield) and math.abs(a - V.overshieldAlpha) < 1e-9, "reset: V2's again")
end)

T.test("player predictions: Porcelain keeps Daylight UI's colors; its own overshield follows its absorb until set", function()
    local DUI, ns = load({ arch = "porcelain", before = function() stub.HealCalc() end })
    local p, PR, P = ns.Player.Frame().predict, ns.Style.PREDICTION, ns.Player
    T.eq(P.Settings()["predict.source"], "daylight", "Porcelain follows Daylight UI by default")
    local c, a = color(p.absorbs)
    T.truthy(near3(c, PR.absorbs) and math.abs(a - PR.absorbsAlpha) < 1e-9, "Daylight UI's absorb")
    T.eq(p.absorbs:GetStatusBarTexture():GetTexture(), ns.Media.SHIELD, "in the game's shield art")
    T.truthy(P.Set("predict.source", "custom"))
    T.truthy(P.Set("predict.absorbs", { 0.7, 0.1, 0.1 }))
    c, a = color(p.over)
    T.truthy(near3(c, { 0.7, 0.1, 0.1 }), "the overshield follows the instance's absorb color")
    T.near(a, PR.overshieldAlpha, 1e-9, "at Porcelain's opacity")
    c, a = color(p.heals)
    T.near(a, PR.healsAlpha, 1e-9, "the heals at Porcelain's opacity")
    T.eq(p.absorbs:GetStatusBarTexture():GetTexture(), DUI.API.Media("exec-stripes.png"),
        "an own color wears stripes it can tint")
    T.truthy(P.Set("predict.overshield", { 0.1, 0.1, 0.7 }))
    T.truthy(near3((color(p.over)), { 0.1, 0.1, 0.7 }), "set: its own")
end)

T.test("player v2 predictions: own colors with secret amounts: the amounts reach only the setters", function()
    local S = stub.Secret
    local _, ns = load({ unit = { health = S(400), maxHealth = S(1000) } })
    stub.units.player.incoming, stub.units.player.absorbs = S(80), S(30)
    stub.FireEvent("UNIT_HEAL_PREDICTION", "player")
    local p = ns.Player.Frame().predict
    T.truthy(issecretvalue(p.heals:GetValue()), "the secret went to SetValue")
    T.truthy(ns.Player.Set("predict.absorbsAlpha", 0.5))
    T.truthy(ns.Player.Set("predict.heals", { 0.3, 0.9, 0.5 }))
    T.truthy(issecretvalue(p.absorbs:GetValue()), "a restyle leaves the amounts as they were")
    T.near(select(2, color(p.absorbs)), 0.5, 1e-9)
end)

T.test("player v2 page: a V2 predictions section holds the source, a color and an opacity for each layer, and the heal look", function()
    local _, ns = load()
    local want = { "Prediction colors", "Incoming heal look", "Incoming heals", "Incoming heals opacity", "Your heals",
        "Your heals opacity", "Absorbs", "Absorbs opacity", "Overshield", "Overshield opacity", "Heal absorbs",
        "Heal absorbs opacity" }
    local live, dead = {}, {}
    for _, e in ipairs(sections(ns)) do
        local label = labelOf(e[2])
        local off = e[2].o.disabled and e[2].o.disabled()
        if e[1] == "V2 predictions" then live[label] = not off end
        if e[1] == "Colors" then dead[label] = off end
    end
    for _, label in ipairs(want) do
        T.truthy(live[label], label .. ": live in V2 predictions")
        T.truthy(dead[label] ~= false, label .. ": the Colors row is off under V2")
    end
    local c = appearance(ns)
    ns.Controls.Set(c["Absorbs opacity"], 40)
    T.eq(rawget(ns.Layout.Peek("player"), "predict.absorbsAlpha"), 0.4, "stored as a share")
    T.near(select(2, color(ns.Player.Frame().predict.absorbs)), 0.4, 1e-9, "and drawn")
    ns.Controls.Set(c["Prediction colors"], "daylight")
    T.truthy(c["Absorbs opacity"].o.disabled(), "Daylight UI's colors: the own rows rest")
    ns.Workspace.Close()
end)
