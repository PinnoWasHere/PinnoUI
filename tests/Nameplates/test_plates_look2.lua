local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates, the owner's second look (docs/tasks/p2-plates.yaml "second look"): the band
-- above the health track stays steady while the game fades the plate with the camera, and the
-- rail's corners stay whole at full width, at a length and overhanging either end.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function near(a, b, what, tol)
    T.truthy(type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (tol or 1e-4),
        (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function setIn(ns, set, key, v)
    ns.mod.db.plates[set] = ns.mod.db.plates[set] or {}
    ns.mod.db.plates[set][key] = v
    ns.Plates.Repaint()
end

-- == The band and the game's fade ==
--
-- The client fades each nameplate as a whole: its occluded alpha and its distance alphas move
-- with the camera (the plate-alpha probe saw the game plate at 1, 0.6 and 0.24 on one walk,
-- PenUltimateUIDevDB 2026-12-16 21:29). Every region under the plate takes that alpha on its own, so
-- a layer under another shows through it in proportion. Here a point of the plate is a stack of
-- regions, bottom first, and each region's share of what the eye sees is its opacity times the
-- clearness of everything over it.

-- A region's opacity: 0 unless it would draw, else its own alpha times its parents'.
local function opacity(r)
    if not (r and r:IsVisible()) then return 0 end
    return r:GetAlpha() * r:GetParent():GetEffectiveAlpha()
end

-- Each region's share of stack (bottom first), by region.
local function shares(stack)
    local out, clear = {}, 1
    for i = #stack, 1, -1 do
        local o = opacity(stack[i])
        out[stack[i]] = (out[stack[i]] or 0) + o * clear
        clear = clear * (1 - o)
    end
    return out
end

-- Daylight UI's layers under the body, bottom first: the back, then the fill and its class layers.
local function daylight(s)
    local list = { s.back, s.fill }
    for _, t in pairs(s.classes or {}) do list[#list + 1] = t end
    return list
end

-- The stack at a point of the fill: Daylight UI's back, PenUltimate UI's well, Daylight UI's fill and
-- class layers, then top, PenUltimate UI's layer there (the veil above the track, the face on it).
local function fillStack(s, top)
    local d = daylight(s)
    local st = { d[1], s.tex.well }
    for i = 2, #d do st[#st + 1] = d[i] end
    st[#st + 1] = top
    return st
end

-- Daylight UI's share of a stack.
local function fromDaylight(s, sh)
    local sum = 0
    for _, r in ipairs(daylight(s)) do sum = sum + (sh[r] or 0) end
    return sum
end

local function gamePlate(unit) return C_NamePlate.GetNamePlateForUnit(unit) end

local FADES = { 1, 0.6, 0.24 }

T.test("look2: the band above the track is the body's well alone, the same as the lost part, at every fade", function()
    stub.AlphaRule = true
    local _, ns = W.load()
    local p = W.show("nameplate1", W.neutral("Elder Mottled Boar"))
    local s = skin(ns, p)
    T.truthy(select(5, s.tex.face:GetPoint(1)) < 0, "D's track")
    for _, a in ipairs(FADES) do
        gamePlate("nameplate1"):SetAlpha(a)
        local band = shares(fillStack(s, s.tex.veil))
        local lost = shares({ s.back, s.tex.well })
        near(fromDaylight(s, band), 0, "no Daylight UI layer shows in the band at " .. a, 1e-9)
        near(band[s.tex.well] or 0, lost[s.tex.well] or 0, "the band reads as the well of the lost part at " .. a, 1e-9)
        near(band[s.tex.well], a, "one layer at the plate's alpha", 1e-9)
    end
    stub.AlphaRule = nil
    noErrors()
end)

T.test("look2: the face lies on the well alone, on the track, at full height and on the target", function()
    stub.AlphaRule = true
    local _, ns = W.load()
    local p = W.show("nameplate1", W.neutral("Elder Mottled Boar"))
    local s = skin(ns, p)
    local function check(what)
        for _, a in ipairs(FADES) do
            gamePlate("nameplate1"):SetAlpha(a)
            local face = shares(fillStack(s, s.tex.face))
            near(fromDaylight(s, face), 0, what .. ": no Daylight UI fill under the face at " .. a, 1e-9)
        end
    end
    check("the track")
    setIn(ns, "other", "track", 1)
    setIn(ns, "other", "faceAlpha", 1)
    check("full height")
    W.target("nameplate1")
    check("the target")
    stub.AlphaRule = nil
    noErrors()
end)

-- The client's StatusBar: its color is its fill texture's vertex color, alpha included.
local function clientBarColor()
    local was = stub.Widget.SetStatusBarColor
    stub.Widget.SetStatusBarColor = function(self, r, g, b, a)
        was(self, r, g, b, a)
        local fill = rawget(self, "__fill")
        if fill then rawset(fill, "__vertexAlpha", a == nil and 1 or a) end
    end
    return function() stub.Widget.SetStatusBarColor = was end
end

T.test("look2: Daylight UI's repaints keep its fill, back and class layers held; release gives back their last alpha", function()
    stub.AlphaRule = true
    local restore = clientBarColor()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Dark Iron Sapper"))
    local s = skin(ns, p)
    local fill, back = s.fill, s.back
    T.eq(fill, p.health:GetStatusBarTexture(), "the public healthFill part is the bar's fill")
    T.eq(fill:GetAlpha(), 0, "the fill held")
    T.eq(back:GetAlpha(), 0, "the back held")
    local _, layer = next(s.classes)
    T.eq(layer:GetAlpha(), 0, "a class layer held")
    p.health:SetStatusBarColor(1, 0.2, 0.2, 1)
    T.eq(fill:GetAlpha(), 0, "a bar color paint")
    fill:SetVertexColor(1, 1, 1, 1)
    T.eq(fill:GetAlpha(), 0, "a vertex color")
    fill:SetGradient("HORIZONTAL", CreateColor(1, 0, 0, 1), CreateColor(0, 1, 0, 1))
    T.eq(fill:GetAlpha(), 0, "a gradient")
    fill:SetVertexColorFromBoolean(stub.Secret(true), CreateColor(1, 1, 1, 1), CreateColor(0.5, 0.5, 0.5, 1))
    T.eq(stub.Plain(fill:GetAlpha()), 0, "a secret choice of two colors")
    back:SetVertexColor(0.1, 0.1, 0.1, 0.8)
    T.eq(back:GetAlpha(), 0, "the back's paint")
    layer:SetVertexColor(1, 1, 1, 1)
    T.eq(layer:GetAlpha(), 0, "a class layer's paint")
    W.switch(ns, false)
    T.eq(fill:GetAlpha(), 1, "release: the fill at its last painted alpha")
    near(back:GetAlpha(), 0.8, "the back at its own")
    T.eq(layer:GetAlpha(), 1, "the class layer at its own")
    p.health:SetStatusBarColor(0.2, 1, 0.2, 1)
    T.eq(fill:GetAlpha(), 1, "after release a paint is Daylight UI's alone")
    restore()
    stub.AlphaRule = nil
    noErrors()
end)

T.test("look2: with the face off Daylight UI's fill shows on the track and the veil covers it above", function()
    local _, ns = W.load()
    ns.mod.db.plates.faceAlpha = 0
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    T.falsy(s.tex.face:IsShown())
    T.eq(s.fill:GetAlpha(), 1, "the fill left Daylight UI's")
    T.truthy(s.tex.veil:IsShown(), "the veil above the track")
    setIn(ns, "other", "faceAlpha", 0.9)
    T.eq(s.fill:GetAlpha(), 0, "held again with the face")
    T.falsy(s.tex.veil:IsShown())
    noErrors()
end)

T.test("look2: a friendly player's plate keeps its fill and back", function()
    local _, ns = W.load({ friendly = true })
    local e = W.show("nameplate1", W.mob())
    local f = W.show("nameplate2", W.friendPlayer("Navani"))
    T.truthy(skin(ns, e).on)
    T.falsy(skin(ns, f) and skin(ns, f).on, "no skin on the friend")
    T.eq(f.health:GetStatusBarTexture():GetAlpha(), 1)
    noErrors()
end)

-- == The rail's corners ==
--
-- The rail stands behind the body. Its foot runs on under the body's top line, so it may have one
-- only where the body covers it; past either end of the body's top line it stands flush, its bottom stroke
-- on the body's top line (plates-fullrail-clip.png, plates-overhang-clip.png). Its end leans in
-- toward the foot, so a rail at full width stands wholly over the body.

-- The rail's drawn span from the body's left, px: the compartment's left to the housing's right.
local function span(ns, s)
    local u = s.u
    local _, _, _, lx = s.levelBox:GetPoint(1)
    local _, _, _, rx = s.rail:GetPoint(1)
    return lx / u, rx / u + s.railSpec.w
end

local function bodyW(ns, s) return ns.Plates.BarBox(s) / s.u end

-- A rail standing flush: no foot, its housing the face, on the body's top line.
local function flush(ns, s, what)
    T.eq(s.railFoot, 0, what .. ": no foot")
    near(s.railSpec.h, s.railGeo.h, what .. ": the housing is the face", 1e-9)
    near(s.levelSpec.h, s.railGeo.h, what .. ": the compartment too", 1e-9)
    near(select(5, s.rail:GetPoint(1)), s.railBase, what .. ": its bottom on the body's top line", 1e-6)
    near(select(5, s.levelBox:GetPoint(1)), s.railBase, what .. ": the compartment's too", 1e-6)
    T.eq(s.railSpec.inset or 0, 0, what .. ": its bevel on the face's own line")
end

for _, set in ipairs({ "other", "target" }) do
    T.test("look2: the " .. set .. " rail has a foot only over the body; past it the rail stands flush", function()
        local _, ns = W.load()
        local p = W.show("nameplate1", W.neutral("Elder Mottled Boar"))
        if set == "target" then W.target("nameplate1") end
        local s = skin(ns, p)
        T.eq(s.set, set)
        local k = s.k
        local W0 = bodyW(ns, s)

        local l, r = span(ns, s)
        local start = l
        T.truthy(s.railFoot > 0, "fit: a foot")
        T.truthy(l >= -1e-6 and r <= W0 + 1e-6, "fit: wholly over the body")
        near(select(5, s.rail:GetPoint(1)), s.railBase - s.railFoot * s.u, "fit: the foot under the face", 1e-6)

        setIn(ns, set, "railWidth", "full")
        l, r = span(ns, s)
        T.truthy(s.railFoot > 0 and l >= -1e-6 and r <= W0 + 1e-6, "full width: over the body, with its foot")
        near(select(5, s.rail:GetPoint(1)), s.railBase - s.railFoot * s.u, "full width: the foot under the face", 1e-6)
        near(r, W0, "full width: the rail's end at the body's right corner", 1)

        setIn(ns, set, "railOverhangRight", 10)
        flush(ns, s, "full width, overhang right")
        near(select(2, span(ns, s)), W0 + math.floor(10 * k + 0.5), "10 past the right", 1)

        setIn(ns, set, "railOverhangRight", 0)
        setIn(ns, set, "railOverhangLeft", 20)
        flush(ns, s, "full width, overhang left")
        near((span(ns, s)), start - math.floor(20 * k + 0.5), "20 further left", 1e-6)

        setIn(ns, set, "railWidth", "fit")
        flush(ns, s, "fit, overhang left")

        setIn(ns, set, "railOverhangLeft", 0)
        setIn(ns, set, "railWidth", "length")
        setIn(ns, set, "railLength", 400)
        flush(ns, s, "a length past the body")

        setIn(ns, set, "railLength", 120)
        T.truthy(s.rail:IsShown(), "a short length: drawn")
        l, r = span(ns, s)
        T.truthy(s.railFoot > 0 and r <= W0 + 1e-6,
            "a short length: over the body, with its foot (" .. s.railFoot .. ", " .. r .. " of " .. W0 .. ")")
        noErrors()
    end)
end
