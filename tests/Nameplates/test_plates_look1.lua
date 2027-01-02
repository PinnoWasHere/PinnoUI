local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates, the owner's first look (docs/tasks/p2-plates.yaml "first look"; D11): the
-- rail layered behind the body, the ghost, the target and other settings sets, the target's
-- bloom, the cream name and the rail's width, overhang and offsets.

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-4), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]") end
end

-- A set's value as the player sets it on the page.
local function setIn(ns, set, key, v)
    ns.mod.db.plates[set] = ns.mod.db.plates[set] or {}
    ns.mod.db.plates[set][key] = v
    ns.Plates.Repaint()
end

-- == Layered rail (item 2) ==

T.test("look1: the rail stands under the bar and the body's edge; the body's bloom under the rail", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Elder Mottled Boar"))
    local s = skin(ns, p)
    T.truthy(s.rail:IsShown(), "the rail")
    local B = p.health:GetFrameLevel()
    local rail, edge = s.rail:GetFrameLevel(), s.housing.view.layer:GetFrameLevel()
    T.truthy(s.railHousing.view.layer:GetFrameLevel() < B, "the rail's stroke under the bar's well and face")
    T.truthy(s.levelHousing.view.layer:GetFrameLevel() < B, "the compartment's stroke too")
    T.truthy(edge > B, "the body's edge over the bar, so its top line stays whole over the rail")
    T.truthy(s.housing.under and s.housing.under:GetFrameLevel() < rail, "the body's bloom and shadow under the rail")
    noErrors()
end)

T.test("look1: the rail's housing runs on below its face by its foot, under the body's top line", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Elder Mottled Boar"))
    local s = skin(ns, p)
    local k, u = s.k, s.u
    local foot = ns.Construct.RailFoot(ns.Plates.Opt("railEdgeSize"), k)
    T.truthy(foot >= 1, "a foot")
    local H = s.railGeo.h
    near(s.railSpec.h, H + foot, "the housing's height: face and foot")
    near(s.levelSpec.h, H + foot, "the compartment's too")
    local _, _, _, _, y = s.rail:GetPoint(1)
    near(y, s.railBase - foot * u, "the housing's bottom foot px under the face's base", 1e-6)
    T.truthy(s.railSpec.w >= s.railGeo.w, "the bevel runs on along its line")
    noErrors()
end)

-- == Ghost (item 8) ==

T.test("look1: a drop holds the ghost past the fill, then the helper drains to the new health", function()
    local DUI, ns = W.load()
    local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
    local s = skin(ns, p)
    T.truthy(s.tex.ghost:IsShown(), "the ghost texture is on")
    T.eq(s.tex.ghost:GetParent(), p.health, "on Daylight UI's bar")
    T.eq(select(2, s.tex.ghost:GetPoint(1)), p.health:GetStatusBarTexture(), "from the fill's moving end")
    T.eq(select(2, s.tex.ghost:GetPoint(2)), s.ghostBar:GetStatusBarTexture(), "to the helper fill's")
    -- This world's health is secret, as the player's is in game: the helper takes it whole.

    local function value() return stub.Plain(s.ghostBar:GetValue()) end
    T.eq(value(), 80, "a fresh plate's helper at its health")
    stub.units.nameplate1.health = 30
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    T.eq(value(), 80, "the drop holds the lost part")
    T.truthy(s.ghost.holding, "waiting")
    stub.RunTimers()
    T.eq(value(), 30, "then drains to the new health")
    T.falsy(s.ghost.holding)
    W.hide("nameplate1")
    local q = W.show("nameplate1", W.mob("Sow", { health = 55, maxHealth = 100 }))
    T.eq(q, p, "Daylight UI reuses the plate")
    T.eq(value(), 55, "a new unit's helper snaps to its health, no ghost from the last")
    T.falsy(s.ghost.holding)
    local _ = DUI
    noErrors()
end)

T.test("look1: the ghost's color, opacity, wait and switch are per set; a secret health is passed whole", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
    local s = skin(ns, p)
    setIn(ns, "other", "ghostColor", { 0.1, 0.2, 0.3 })
    setIn(ns, "other", "ghostAlpha", 0.5)
    local r, g, b, a = s.tex.ghost:GetVertexColor()
    sameColor({ r, g, b }, { 0.1, 0.2, 0.3 }, "ghost color")
    near(a, 0.5, "ghost opacity")
    stub.units.nameplate1.health = stub.Secret(20)
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    T.truthy(s.ghost.holding, "a secret value holds, with nothing compared")
    stub.RunTimers()
    setIn(ns, "other", "ghost", false)
    T.falsy(s.tex.ghost:IsShown(), "off")
    noErrors()
end)

-- == Settings sets (item 1) ==

T.test("look1: the target and other sets are separate; saved values seed both", function()
    local _, ns = W.load()
    ns.mod.db.plates.nameSize = 13
    local p = W.show("nameplate1", W.mob("Elder Mottled Boar"))
    local q = W.show("nameplate2", W.mob("Elder Mottled Sow"))
    T.eq(ns.Plates.Opt("nameSize", "target"), 13, "the saved value seeds the target set")
    T.eq(ns.Plates.Opt("nameSize", "other"), 13, "and the other set")
    W.target("nameplate1")
    local s, t = skin(ns, p), skin(ns, q)
    T.eq(s.set, "target")
    T.eq(t.set, "other")
    setIn(ns, "target", "nameSize", 9)
    setIn(ns, "target", "edgeAlpha", 0.4)
    near(s.housing.last.border.alpha, 0.4, "the target's edge")
    near(t.housing.last.border.alpha, ns.Plates.Defaults().edgeAlpha, "the other plate's unmoved")
    T.eq(ns.Plates.Opt("nameSize", "other"), 13, "the other set unmoved")
    near(s.fontPx[s.nameText], 9 * s.k, "the target's name size")
    near(t.fontPx[t.nameText], 13 * t.k, "the other plate's name size")
    W.target("nameplate2")
    T.eq(s.set, "other", "a plate that loses the target takes the other set")
    near(s.housing.last.border.alpha, ns.Plates.Defaults().edgeAlpha)
    noErrors()
end)

T.test("look1: the page edits the chosen set only, with a reset to the default", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob())
    W.target("nameplate1")
    ns.Workspace.Open("plates")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(2)
    local function control(label)
        for _, row in ipairs(ns.Workspace.Window().page.rows or {}) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.o and c.o.label == label then return c end
            end
        end
    end
    T.eq(ns.Plates.Editing(), "target", "the page starts on the targeted plate")
    control("Settings for").o.set("other")
    T.eq(ns.Plates.Editing(), "other")
    control("Settings for").o.set("target")
    T.eq(ns.Plates.Editing(), "target")
    control("Edge opacity (%)").o.set(30)
    near(ns.Get("plates.target.edgeAlpha"), 0.3, "written to the target set")
    T.isnil(rawget(ns.mod.db.plates.other or {}, "edgeAlpha"), "the other set untouched")
    near(skin(ns, p).housing.last.border.alpha, 0.3, "the targeted plate repainted")
    local c = control("Edge opacity (%)")
    T.falsy(c.o.reset.isDefault(), "a reset mark")
    c.o.reset.run()
    near(ns.Get("plates.target.edgeAlpha"), ns.Plates.Defaults().edgeAlpha, "reset to the default")
    ns.Workspace.Close()
    noErrors()
end)

-- == Target bloom (item 3) ==

T.test("look1: the bloom takes the edge's color or its own, sized and spread per set", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob())
    W.target("nameplate1")
    local s = skin(ns, p)
    sameColor(s.housing.last.glow.color, s.edge, "the edge's color by default")
    setIn(ns, "target", "bloomSource", "custom")
    setIn(ns, "target", "bloomColor", { 0.9, 0.9, 1 })
    setIn(ns, "target", "bloomAlpha", 0.6)
    setIn(ns, "target", "bloomSize", 6)
    setIn(ns, "target", "bloomSpread", 2)
    local glow = s.housing.last.glow
    sameColor(glow.color, { 0.9, 0.9, 1 }, "its own color")
    near(glow.alpha, 0.6)
    near(glow.sigma, 6)
    near(glow.spread, 2)
    noErrors()
end)

-- == Cream name (item 9) ==

T.test("look1: the rail's name is cream on the other plates and the target, the edge in the reaction", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Elder Mottled Boar"))
    local q = W.show("nameplate2", W.mob("Elder Mottled Sow"))
    W.target("nameplate1")
    local cream = ns.Former.MODULE.plates.nameColor
    for _, s in ipairs({ skin(ns, p), skin(ns, q) }) do
        T.truthy(s.nameText:IsShown(), s.set .. ": the rail's name")
        local r, g, b = s.nameText:GetTextColor()
        sameColor({ r, g, b }, cream, s.set .. ": cream")
        sameColor(s.railSpec.border.color, ns.Style.M028.reactions.HOSTILE[1], s.set .. ": the reaction on the edge")
    end
    setIn(ns, "other", "nameColor", { 1, 0, 0 })
    local r = skin(ns, q).nameText:GetTextColor()
    near(r, 1, "the other set's own name color")
    r = skin(ns, p).nameText:GetTextColor()
    near(r, cream[1], "the target's stays cream")
    noErrors()
end)

-- == Rail width, overhang and offsets (items 6 and the overhang sketch) ==

T.test("look1: the rail runs the body's full width or a length, overhangs and moves", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Rock"))
    local s = skin(ns, p)
    local u, k = s.u, s.k
    local Wpx = ns.Plates.BarBox(s) / u
    local lw = math.floor(ns.Plates.Opt("levelWidth") * k + 0.5)
    local fit, start = s.railGeo.w, s.railBox.x
    setIn(ns, "other", "railWidth", "full")
    near(start + s.railGeo.w + lw, Wpx, "full: to the body's right", 1)
    T.truthy(s.railGeo.w > fit, "wider than the fit")
    setIn(ns, "other", "railWidth", "length")
    setIn(ns, "other", "railLength", 120)
    near(s.railGeo.w + lw, math.floor(120 * k + 0.5), "a length", 1)

    -- The overhang sketch (plates-sketch-overhang.png): full width, 20 px past the body's left
    -- over the debuff slot, the bevel dropping onto the body's top at its right.

    setIn(ns, "other", "railWidth", "full")
    setIn(ns, "other", "railOverhangLeft", 20)
    local ol = math.floor(20 * k + 0.5)
    local _, _, _, lx = s.levelBox:GetPoint(1)
    near(lx, (start - ol) * u, "the rail starts that far to the left", 1e-6)
    near(start - ol + s.railGeo.w + lw, Wpx, "and still ends at the body's right", 1)
    T.truthy(s.railSpec.cut > 0, "its right end beveled down onto the body")
    setIn(ns, "other", "railX", 4)
    local base = s.railBase
    setIn(ns, "other", "railY", -2)
    local _, _, _, x2, y2 = s.levelBox:GetPoint(1)
    near(x2, (start - ol + math.floor(4 * k + 0.5)) * u, "X moves it", 1e-6)
    near(s.railBase, base + math.floor(-2 * k + 0.5) * u, "Y moves the face's base", 1e-6)
    near(y2, s.railBase, "and the housing with it, flush past the body's left (no foot)", 1e-6)
    noErrors()
end)

-- == Daylight UI's target highlight ==

T.test("look1: the white target glow is Daylight UI's own ring; PenUltimate UI never writes its setting", function()
    local DUI, ns = W.load()
    DUI:Set("Nameplates", "targetStyle", "glow")
    local p = W.show("nameplate1", W.mob())
    W.target("nameplate1")
    local s = skin(ns, p)
    T.truthy(p.glow:IsShown(), "Daylight UI's glow ring round the target")
    T.falsy(ns.Plates.States()[p] and s.housing.under == p.glow, "not PenUltimate UI's bloom")
    T.eq(DUI:Get("Nameplates", "targetStyle"), "glow", "left as the player set it")
    noErrors()
end)

-- == The other plates as bright as Daylight UI's (item 10) ==

T.test("look1: the other set reaches a full, opaque face in its own colors; D stays the default", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    T.eq(ns.Plates.Opt("body", "other"), "D", "D Quiet Current by default")
    T.truthy(select(5, s.tex.face:GetPoint(1)) < 0, "the quiet track by default")
    setIn(ns, "other", "track", 1)
    setIn(ns, "other", "faceAlpha", 1)
    setIn(ns, "other", "wellAlpha", 1)
    setIn(ns, "other", "hatch", false)
    T.falsy(s.tex.veil:IsShown(), "a full-height face")
    local _, _, _, _, top = s.tex.face:GetPoint(1)
    T.eq(top, 0)
    setIn(ns, "other", "faceSource", "custom")
    setIn(ns, "other", "faceLight", { 1, 0.3, 0.2 })
    setIn(ns, "other", "faceDark", { 0.8, 0.1, 0.1 })
    local g = s.tex.face.__gradient
    sameColor({ g[2].r, g[2].g, g[2].b }, { 1, 0.3, 0.2 }, "its own light color")
    sameColor({ g[3].r, g[3].g, g[3].b }, { 0.8, 0.1, 0.1 }, "its own dark color")
    near(g[2].a, 1, "opaque")
    T.falsy(s.tex.hatch:IsShown(), "no hatch")
    noErrors()
end)

-- == Quest mobs (item 11) ==

T.test("look1: a quest mob takes Daylight UI's quest tint, the unit's pair or the set's own color", function()
    local DUI, ns = W.load()
    local p = W.show("nameplate1", W.mob("Vicious Night Web Spider"))
    local s = skin(ns, p)
    local pink = { 1, 0.42, 0.74 }
    DUI:Set("Nameplates", "questColor", pink)
    p.kind, p.questUnit = "quest", true
    ns.Plates.Repaint()
    local function lo()
        local g = s.tex.face.__gradient
        return { g[2].r, g[2].g, g[2].b }, g[2].a
    end
    T.eq(ns.Plates.Opt("questSource", "other"), "daylight", "follows Daylight UI by default")
    sameColor((lo()), pink, "Daylight UI's quest tint on the face")
    sameColor(s.housing.last.border.color, pink, "and the edge")
    setIn(ns, "other", "questSource", "pair")
    sameColor((lo()), ns.Style.M028.reactions.HOSTILE[1], "the unit's pair")
    sameColor(s.housing.last.border.color, ns.Style.M028.reactions.HOSTILE[1])
    setIn(ns, "other", "questSource", "custom")
    setIn(ns, "other", "questColor", { 0.2, 0.9, 0.4 })
    setIn(ns, "other", "questAlpha", 0.5)
    local c, a = lo()
    sameColor(c, { 0.2, 0.9, 0.4 }, "the set's own color")
    near(a, 0.5, "at its opacity")
    p.kind, p.questUnit = nil, nil
    ns.Plates.Repaint()
    sameColor((lo()), ns.Style.M028.reactions.HOSTILE[1], "not a quest mob: the pair")
    T.eq(ns.Get("Nameplates.questColor"), nil, "no PenUltimate UI key named for Daylight UI's")
    noErrors()
end)
