local stub = require("stub")
local W = require("plates_world")
local H = require("hidden_world")
require("former_look").Use()

-- An enemy player whose class the client hides keeps the class color on the plate (docs/tasks/lane-look-plates.yaml): the
-- lines and the face in the class's own pair, the glow in the client's class color.

local ONE = "nameplate1"

local function load(o)
    o = o or {}
    o.before = H.Colors
    local DUI, ns = W.load(o)
    H.Hide(ONE)
    return DUI, ns
end

local function same(a, b, what)
    for i = 1, 3 do
        T.truthy(math.abs(a[i] - b[i]) < 1e-4, ("%s [%d]: %s vs %s"):format(what, i, tostring(a[i]), tostring(b[i])))
    end
end

local function skin(ns, p) return ns.Plates.States()[p] end
local function clean() T.eq(table.concat(stub.errors, "\n"), "") end

local function lines(housing)
    return W.Outline(housing)
end

local function inColor(ns, s, color, what)
    for _, key in ipairs({ "housing", "railHousing", "levelHousing" }) do
        local list = lines(s[key])
        T.truthy(#list > 0, what .. " " .. key .. ": drawn")
        for _, t in ipairs(list) do same(H.Line(ns, t), color, what .. " " .. key) end
    end
end

-- Plate p's lines, glow and face in hidden class token; lo: the face's start when it is not the class's.
local function inClass(ns, p, token, what, lo)
    local s, pair = skin(ns, p), ns.Style.M028.classes[token]
    inColor(ns, s, pair[1], what)
    same(H.Ink(s.housing.bloom.pool[1]), H.COLORS[token], what .. " glow")
    T.deq(H.Classes(ns, s.tex, "face"), { token }, what .. ": one class's layer shows")
    T.falsy(s.tex.face:IsShown(), what .. ": nothing doubles it")
    local t = s.tex.classes.face.layers[token]
    local g = t.__gradient
    same({ g[2].r, g[2].g, g[2].b }, lo or pair[1], what .. " face start")
    same({ g[3].r, g[3].g, g[3].b }, pair[2], what .. " face end")
    T.eq(g[2].a, ns.Plates.Opt("faceAlpha", s.set), what .. " face opacity")
    T.falsy(t.__wholeSheet, "the cell's size is given")
    local _, on = t:GetPoint(1)
    T.eq(on, s.tex.face, "it covers the face, track or whole")
    clean()
end

-- Plate p with no class layer: its face plain from color.
local function plainFace(ns, p, color, what)
    local s = skin(ns, p)
    T.deq(H.Classes(ns, s.tex, "face"), {}, what .. ": no class layer")
    T.truthy(s.tex.face:IsShown(), what .. ": the face shows")
    local g = s.tex.face.__gradient[2]
    same({ g.r, g.g, g.b }, color, what .. " face")
    clean()
end

T.test("plates hidden class: the plate has the class's lines, glow and face, targeted or not, for every class", function()
    local _, ns = load()
    for token in pairs(H.COLORS) do
        local p = W.show(ONE, W.hostilePlayer("Quickblade", token))
        inClass(ns, p, token, token)
        W.target(ONE)
        inClass(ns, p, token, token .. " targeted")
        W.target(nil)
        W.hide(ONE)
    end
end)

T.test("plates hidden class: a pooled plate goes to an NPC and back, its layers made once", function()
    local _, ns = load()
    local p = W.show(ONE, W.hostilePlayer("Quickblade", "SHAMAN"))
    inClass(ns, p, "SHAMAN", "first")
    local layers = skin(ns, p).tex.classes.face.layers
    local kept = {}
    for token, t in pairs(layers) do kept[token] = t end

    W.hide(ONE)
    H.Hide()
    T.eq(W.show(ONE, W.mob("Sapper")), p, "the same plate")
    inColor(ns, skin(ns, p), ns.Style.M028.reactions.HOSTILE[1], "NPC")
    plainFace(ns, p, ns.Style.M028.reactions.HOSTILE[1], "NPC")

    W.hide(ONE)
    H.Hide(ONE)
    W.show(ONE, W.hostilePlayer("Vex", "WARLOCK"))
    inClass(ns, p, "WARLOCK", "back")
    T.eq(skin(ns, p).tex.classes.face.layers, layers)
    for token, t in pairs(layers) do T.eq(t, kept[token], "no second layer") end

    H.Hide()
    ns.Plates.Repaint()
    plainFace(ns, p, ns.Style.M028.classes.WARLOCK[1], "the class told again")
end)

T.test("plates hidden class: a plate leaves its color to a new player on the same unit", function()
    local _, ns = load()
    local p = W.show(ONE, W.hostilePlayer("Quickblade", "SHAMAN"))
    W.hide(ONE)
    W.show(ONE, W.hostilePlayer("Vex", "DRUID"))
    inClass(ns, p, "DRUID", "the next player")
end)

T.test("plates hidden class: only a plate that needs the layers has them", function()
    local _, ns = load()
    W.show(ONE, W.hostilePlayer("Quickblade", "SHAMAN"))
    for unit, u in pairs({ nameplate2 = W.hostilePlayer("Seen", "ROGUE"), nameplate3 = W.mob("Sapper"), nameplate4 = W.neutral() }) do
        T.eq(skin(ns, W.show(unit, u)).tex.classes, nil, unit)
    end
end)

T.test("plates hidden class: an NPC and a unit the client will not call a player stay as they are", function()
    local _, ns = load()
    local npc = W.show(ONE, W.mob("Sapper"))
    plainFace(ns, npc, ns.Style.M028.reactions.HOSTILE[1], "NPC")
    W.hide(ONE)
    local was = UnitIsPlayer
    UnitIsPlayer = function(u) if u == ONE then return stub.Secret(true) end return was(u) end
    local p = W.show(ONE, W.hostilePlayer("Quickblade", "SHAMAN"))
    T.falsy(ns.Plates.Drawn(p), "not drawn, as before")
    UnitIsPlayer = was
    clean()
end)

T.test("plates hidden class: Daylight UI's color for enemy players, custom face colors and threat keep their place", function()
    local DUI, ns = load()
    local p = W.show(ONE, W.hostilePlayer("Quickblade", "SHAMAN"))
    local own, light, dark = { 0.9, 0.7, 0.1 }, { 0.1, 0.8, 0.3 }, { 0, 0.3, 0.1 }

    DUI:Set("Nameplates", "enemyPlayerColor", own)
    DUI:Set("Nameplates", "enemyPlayerBar", true)
    stub.RunTimers()
    inColor(ns, skin(ns, p), own, "enemy players' own")
    plainFace(ns, p, own, "enemy players' own")
    DUI:Set("Nameplates", "enemyPlayerBar", false)
    stub.RunTimers()
    inClass(ns, p, "SHAMAN", "off again")

    ns.mod.db.plates.other = { faceSource = "custom", faceLight = light, faceDark = dark }
    ns.Plates.Repaint()
    inColor(ns, skin(ns, p), ns.Style.M028.classes.SHAMAN[1], "custom face")
    plainFace(ns, p, light, "custom face")

    ns.mod.db.plates.other = { threatLook = "fill" }
    p.threatNow = { 0.92, 0.2, 0.18 }
    ns.Plates.Repaint()
    inClass(ns, p, "SHAMAN", "threat", p.threatNow)
end)

T.test("plates hidden class: a bar texture draws the class color flat, as on the unit frames", function()
    local _, ns = load()
    local p = W.show(ONE, W.hostilePlayer("Quickblade", "SHAMAN"))
    local file = ns.Media.BarFile
    ns.Media.BarFile = function() return "some-bar" end
    ns.Plates.Repaint()
    local s = skin(ns, p)
    T.deq(H.Classes(ns, s.tex, "face"), {})
    T.truthy(s.tex.face:IsShown())
    same(H.Ink(s.tex.face), H.COLORS.SHAMAN, "flat")
    ns.Media.BarFile = file
    ns.Plates.Repaint()
    inClass(ns, p, "SHAMAN", "flat bar again")
end)

T.test("plates hidden class: a secret tapped answer picks between the layers and the tapped face", function()
    local _, ns = load()
    local was, flag = UnitIsTapDenied, stub.Secret(false)
    UnitIsTapDenied = function(u) if u == ONE then return flag end return was and was(u) end
    local p = W.show(ONE, W.hostilePlayer("Quickblade", "SHAMAN"))
    local s = skin(ns, p)
    inClass(ns, p, "SHAMAN", "not tapped")
    T.truthy(s.tex.tap:IsShown())
    T.eq(stub.Plain(s.tex.classes.face.layers.SHAMAN:GetAlpha()), 1)
    flag = stub.Secret(true)
    ns.Plates.Repaint()
    T.eq(stub.Plain(s.tex.classes.face.layers.SHAMAN:GetAlpha()), 0)
    UnitIsTapDenied = was
    ns.Plates.Repaint()
    T.eq(s.tex.classes.face.layers.SHAMAN:GetAlpha(), 1, "whole again")
    clean()
end)

T.test("plates hidden class: switched off, the plate is Daylight UI's again; a refused layer is never called", function()
    local _, ns = load({ on = false })
    local p = W.show(ONE, W.hostilePlayer("Quickblade", "SHAMAN"))
    local native = W.snapshot(ns, p)
    W.switch(ns, true)
    inClass(ns, p, "SHAMAN", "on")
    W.switch(ns, false)
    T.deq(H.Classes(ns, skin(ns, p).tex, "face"), {})
    T.eq(W.snapshot(ns, p), native)

    W.switch(ns, true)
    local t = skin(ns, p).tex.classes.face.layers.SHAMAN
    W.forbid(t)
    ns.Plates.Repaint()
    T.falsy(ns.Plates.Drawn(p), "the plate steps back")
    W.allow(t)
    clean()
end)

T.test("plates hidden class: a repaint of 24 such plates makes no region and stays in budget", function()
    local _, ns = load()
    local units = {}
    for i = 1, 24 do units[i] = "nameplate" .. i end
    H.Hide(unpack(units))
    for i, unit in ipairs(units) do W.show(unit, W.hostilePlayer("Foe " .. i, i % 2 == 0 and "SHAMAN" or "DRUID")) end
    local made, real = 0, stub.Widget.CreateTexture
    stub.Widget.CreateTexture = function(...) made = made + 1 return real(...) end
    local t0 = os.clock()
    ns.Plates.Repaint()
    local ms = (os.clock() - t0) * 1000
    stub.Widget.CreateTexture = real
    print(string.format("    plates: a repaint of 24 hidden classes took %.1f ms in the test client", ms))
    T.eq(made, 0)
    T.truthy(ms < 250, "within a plain plate's budget (" .. ms .. " ms)")
    clean()
end)
