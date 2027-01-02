local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates, the lifecycle redesign (docs/tasks/p2-plates.yaml "Redesign"; Codex round 2,
-- temp/reviews/p2-plates-round2.md, B1 to B5): PenUltimate UI looks again whenever Daylight UI
-- rechecks or lays a plate out, a skin belongs to one lifecycle of its frame, the rail and its
-- texts stand on the combo row at their set sizes (D14), and the crest follows the rank.

local function skin(ns, p) return ns.Plates.States()[p] end
local function on(ns, p) local s = skin(ns, p); return s ~= nil and s.on == true end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-4), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

-- Overrides a game function for one unit while fn runs.
local function answering(name, unit, value, fn)
    local was = _G[name]
    _G[name] = function(a, b, ...)
        if a == unit or b == unit then return value end
        return was(a, b, ...)
    end
    local ok, err = pcall(fn)
    _G[name] = was
    if not ok then error(err, 0) end
end

-- Nothing of a skin shows and every Daylight UI piece it held is back.
local function clean(ns, p, what)
    local s = skin(ns, p)
    T.falsy(s.on, what .. ": not drawn")
    T.falsy(s.rail:IsVisible(), what .. ": no old rail")
    T.falsy(s.body:IsVisible(), what .. ": no old body")
    T.falsy(s.root and s.root:IsShown(), what .. ": the root hidden")
    for _, key in ipairs({ "well", "face", "tap", "veil", "hatch" }) do
        T.falsy(s.tex[key]:IsShown(), what .. ": the " .. key .. " hidden")
    end
    T.eq(p.body.holder:GetAlpha(), 1, what .. ": Daylight UI's border")
    T.eq(p.name:GetAlpha(), 1, what .. ": Daylight UI's name")
    T.eq(p.level:GetAlpha(), 1, what .. ": Daylight UI's level")
end

-- == B1: Daylight UI's rechecks decide ==

T.test("redesign B1: an alias token's recheck releases and recovers the plate (target)", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.hostilePlayer("Quickblade", "ROGUE"))
    W.target("nameplate1")
    T.truthy(on(ns, p))
    answering("UnitCanAttack", "nameplate1", stub.Secret(true), function()
        stub.FireEvent("UNIT_TARGETABLE_CHANGED", "target")
        stub.RunTimers()
        T.falsy(on(ns, p), "released through the alias")
        T.eq(p.name:GetAlpha(), 1, "Daylight UI's name back")
        T.falsy(skin(ns, p).rail:IsVisible())
    end)
    stub.FireEvent("UNIT_TARGETABLE_CHANGED", "target")
    stub.RunTimers()
    T.truthy(on(ns, p), "drawn again through the alias")
    T.eq(p.name:GetAlpha(), 0)
    stub.units.nameplate1.reaction = 5
    stub.FireEvent("UNIT_TARGETABLE_CHANGED", "target")
    stub.RunTimers()
    T.falsy(on(ns, p), "a friendly reaction through the alias releases it")
    noErrors()
end)

T.test("redesign B1: the late recheck sees an answer that changed after the event", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Lagging"))
    stub.FireEvent("UNIT_TARGETABLE_CHANGED", "nameplate1")
    T.truthy(on(ns, p), "still plain at the event")
    answering("UnitCanAttack", "nameplate1", stub.Secret(true), function()
        stub.RunTimers()
        T.falsy(on(ns, p), "released at Daylight UI's late recheck")
    end)
    noErrors()
end)

T.test("redesign B1: death and world entry recheck every plate", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("Grave Guard"))
    T.truthy(on(ns, p))
    stub.units.player.dead = true
    stub.units.nameplate1.hostile = false
    stub.FireEvent("PLAYER_DEAD")
    stub.RunTimers()
    T.falsy(on(ns, p), "PLAYER_DEAD: no longer attackable, released")
    stub.units.player.dead = nil
    stub.units.nameplate1.hostile = true
    stub.FireEvent("PLAYER_ALIVE")
    stub.RunTimers()
    T.truthy(on(ns, p), "PLAYER_ALIVE: attackable again, drawn")
    answering("UnitCanAttack", "nameplate1", stub.Secret(true), function()
        stub.FireEvent("PLAYER_ENTERING_WORLD")
        stub.RunTimers()
        T.falsy(on(ns, p), "PLAYER_ENTERING_WORLD: a secret answer releases it")
    end)
    noErrors()
end)

T.test("redesign B1: a secret UnitIsPlayer fails closed; an NPC's nil answer does not", function()
    local _, ns = W.load()
    local u = W.mob("Masked")
    u.friend = true
    answering("UnitIsPlayer", "nameplate1", stub.Secret(true), function()
        T.falsy(on(ns, W.show("nameplate1", u)), "secret player answer with a plain friend")
    end)
    local q = W.show("nameplate2", W.mob("Plain Mob"))
    T.isnil(UnitIsPlayer("nameplate2"), "the pin's NPC answer")
    T.truthy(on(ns, q), "an NPC is skinned")
    noErrors()
end)

-- == B2: a refusal never outlives its lifecycle ==

T.test("redesign B2: a plate refused, then usable, then reused for a friendly player is clean", function()
    local _, ns = W.load({ friendly = true })
    local p = W.show("nameplate1", W.mob("A"))
    local s = skin(ns, p)
    T.truthy(s.on)
    local refused = { p, p.body.holder, s.tex.well }
    W.forbid(unpack(refused))
    ns.Plates.Repaint()
    W.allow(unpack(refused))
    ns.Plates.Repaint()
    local undone = not s.on and not s.rail:IsVisible() and p.name:GetAlpha() == 1 and s.refused
    W.hide("nameplate1")
    stub.units.nameplate1 = nil
    local q = W.show("nameplate2", W.friendPlayer("Navani"))
    T.eq(q, p, "Daylight UI reused the frame")
    clean(ns, q, "on friendly reuse")
    T.falsy(s.nameText:IsVisible(), "no old replacement name")
    W.switch(ns, false)
    clean(ns, q, "after disable")
    q.name:SetAlpha(0.8)
    near(q.name:GetAlpha(), 0.8, "a later native alpha stands")
    T.truthy(undone, "the refused skin was undone once usable and not drawn again in its lifecycle")
    noErrors()
end)

T.test("redesign B2: one refused texture at removal leaves the rest undone; the next lifecycle finishes", function()
    local _, ns = W.load({ friendly = true })
    local p = W.show("nameplate1", W.mob("A", { classification = "elite" }))
    local s = skin(ns, p)
    T.truthy(s.rail:IsShown())
    W.forbid(s.tex.well)
    W.hide("nameplate1")
    T.falsy(s.rail:IsVisible() or s.body:IsVisible(), "every frame of PenUltimate UI's hidden")
    T.eq(p.body.holder:GetAlpha(), 1, "border alpha back first")
    T.eq(p.name:GetAlpha(), 1, "name alpha back first")
    T.eq(p.level:GetAlpha(), 1, "level alpha back first")
    T.eq(p.dragon:GetAlpha(), 1, "dragon alpha back first")
    T.eq(table.concat(stub.errors, "\n"), "", "no refused call")
    T.falsy(s.on, "released")
    T.truthy(s.dirty, "the refused texture is owed")
    W.allow(s.tex.well)
    stub.units.nameplate1 = nil
    local q = W.show("nameplate2", W.friendPlayer("Navani"))
    T.eq(q, p)
    clean(ns, q, "on friendly reuse")
    T.falsy(s.dirty)
    W.switch(ns, false)
    clean(ns, q, "after disable")
    q.name:SetAlpha(0.8)
    near(q.name:GetAlpha(), 0.8, "the alpha hook is inert after disable")
    noErrors()
end)

-- == B3: the rail and its text over the combo row ==

local function comboWorld(o)
    local DUI, ns = W.load({ class = o.class or "ROGUE" })
    DUI:Set("Nameplates", "comboPosition", "above")
    DUI:Set("Nameplates", "width", o.width)
    DUI:Set("Nameplates", "height", o.height)
    stub.RunTimers()
    for key, v in pairs(o.plates or {}) do ns.mod.db.plates[key] = v end
    return DUI, ns
end

-- Each replacement text at its set size, centered in its housing, and a text no taller than the
-- rail clear of the combo row; or Daylight UI's own identity. A rail taller than the room under
-- the aura rows overlaps them (D14). All in frame units: the rail's edges are, and GetFont
-- answers the size Render.Font set through Geometry.Px. True when the rail shows.
local function textClear(ns, p, what)
    local s = skin(ns, p)
    if not s.rail:IsVisible() then
        T.eq(p.name:GetAlpha(), 1, what .. ": Daylight UI's own name")
        return false
    end
    local H = s.railTop - s.railBase
    local lift = stub.nameplates.Combo.Lift(p)
    local _, _, T0 = ns.Plates.BarBox(s)
    for key, fs in pairs({ nameSize = s.nameText, levelSize = s.levelText }) do
        if fs:IsShown() then
            local _, size = fs:GetFont()
            near(size / s.u, ns.Plates.Opt(key, s.set) * s.k, what .. ": " .. key .. " as set", 1e-3)
            T.truthy(s.railBase >= (lift > 0 and T0 + lift or 0) - 1e-6, what .. ": the rail on the combo row")
            if size <= H + 1e-6 then
                T.truthy(s.railBase + (H - size) / 2 >= (lift > 0 and T0 + lift or 0) - 1e-6, what .. ": text clear of the combo row")
            end
        end
    end
    return true
end

T.test("redesign B3: on a tall wide plate the rail's text clears the combo row", function()
    local _, ns = comboWorld({ width = 300, height = 36 })
    local p = W.show("nameplate1", W.mob("Kel'Thuzad's Exceedingly Long-Winded Lieutenant", { classification = "elite" }))
    W.target("nameplate1")
    T.truthy(stub.nameplates.Combo.Lift(p) > 0)
    textClear(ns, p, "300x36 default text")
    noErrors()
end)

-- A rail that shows, at UI scales where a frame unit is not one physical pixel.
for _, scale in ipairs({ 0.64, 0.5333 }) do
    T.test("redesign B3: a shown rail's text clears the combo row at UI scale " .. scale, function()
        local _, ns = comboWorld({ width = 200, height = 16 })
        stub.SetScreen(5120, 1440, scale)
        stub.RunTimers()
        local p = W.show("nameplate1", W.mob("Lieutenant", { classification = "elite" }))
        W.target("nameplate1")
        local s = skin(ns, p)
        T.truthy(math.abs(ns.Geometry.Px(s.bar, 1) - 1) > 0.05, "a unit is not one pixel: " .. ns.Geometry.Px(s.bar, 1))
        T.truthy(stub.nameplates.Combo.Lift(p) > 0, "the combo row is above the bar")
        T.truthy(textClear(ns, p, "200x16 at " .. scale), "the rail shows")
        T.truthy(s.levelText:IsShown(), "the level shows")
        noErrors()
    end)
end

-- D14: the rail's height, the name's, the level's and the crest's sizes are drawn as set, on a
-- plate with no room for them over the combo row. Rail Y moves the rail and leaves its height.
T.test("D14 rail: height, name, level and crest sizes are drawn as set, overlapping what they meet", function()
    for _, c in ipairs({ { width = 300, height = 16, railY = 0 }, { width = 80, height = 4, railY = 0 },
        { width = 300, height = 16, railY = 60 } }) do
        local _, ns = comboWorld({ class = "MAGE", width = c.width, height = c.height,
            plates = { railHeight = 40, nameSize = 30, levelSize = 30, crestSize = 40, levelWidth = 12, railY = c.railY } })
        local p = W.show("nameplate1", W.mob("Kel'Thuzad's Exceedingly Long-Winded Lieutenant", { classification = "elite", level = 63 }))
        W.target("nameplate1")
        local s = skin(ns, p)
        local what = c.width .. "x" .. c.height .. " Y " .. c.railY .. ": "
        T.truthy(s.rail:IsShown(), what .. "the rail shows (" .. tostring(s.railWhy) .. ")")
        local k, u = s.k, s.u
        near((s.railTop - s.railBase) / u, math.floor(40 * k + 1e-6), what .. "rail height")
        local _, nsz = s.nameText:GetFont()
        near(nsz / u, 30 * k, what .. "name size", 1e-3)
        T.truthy(s.levelText:IsShown(), what .. "the level shows")
        local _, lsz = s.levelText:GetFont()
        near(lsz / u, 30 * k, what .. "level size", 1e-3)
        T.truthy(s.crest:IsShown(), what .. "the crest shows")
        near(s.crest:GetWidth() / u, math.floor(40 * k + 0.5), what .. "crest size", 1e-3)
    end
    noErrors()
end)

-- == B4: every layout redraws from the plate's current size ==

-- The skin's cached geometry against the plate's size now.
local function current(ns, p, what)
    local s = skin(ns, p)
    local Wu, Hu = ns.Plates.BarBox(s)
    local _, hpx = ns.Geometry.SizePx(s.pieces.hp)
    local upx = ns.Geometry.Px(s.bar, 1)
    near(s.k, hpx / 16, what .. ": k")
    near(s.bodySpec.w, Wu / upx, what .. ": body width")
    near(s.bodySpec.h, Hu / upx, what .. ": body height")
    local track = ns.Plates.Opt("track")
    local top = s.target and 0 or Hu * (1 - track)
    near(s.paintSpec.top, top, what .. ": the D track's top")
end

T.test("redesign B4: other plates resized on a target change are redrawn at their new size", function()
    local DUI, ns = W.load()
    DUI:Set("Nameplates", "others.width", 0.5)
    DUI:Set("Nameplates", "others.height", 0.5)
    DUI:Set("Nameplates", "others.scale", 0.8)
    stub.RunTimers()
    local a = W.show("nameplate1", W.mob("First"))
    W.show("nameplate2", W.mob("Second"))
    current(ns, a, "no target")
    local before = skin(ns, a).k
    W.target("nameplate2")
    T.truthy(skin(ns, a).k < before, "the other plate shrank")
    current(ns, a, "another plate targeted")
    W.target(nil)
    near(skin(ns, a).k, before, "back to its size")
    current(ns, a, "target cleared")
    noErrors()
end)

-- == B5: the crest follows the rank ==

T.test("redesign B5: with Daylight UI's level off the crest follows rank changes", function()
    local DUI, ns = W.load()
    DUI:Set("Nameplates", "level", false)
    stub.RunTimers()
    local p = W.show("nameplate1", W.mob("Warden", { classification = "elite" }))
    local s = skin(ns, p)
    T.falsy(p.level:IsShown(), "Daylight UI's level is off")
    T.truthy(s.crest:IsShown(), "elite: the crest")
    T.eq(p.dragon:GetAlpha(), 0, "elite: Daylight UI's dragon held")
    stub.units.nameplate1.classification = "normal"
    stub.FireEvent("UNIT_CLASSIFICATION_CHANGED", "nameplate1")
    stub.RunTimers()
    T.falsy(s.crest:IsShown(), "normal: no crest")
    T.eq(p.dragon:GetAlpha(), 1, "normal: the dragon's alpha back")
    stub.units.nameplate1.classification = "rare"
    stub.FireEvent("UNIT_CLASSIFICATION_CHANGED", "nameplate1")
    stub.RunTimers()
    T.truthy(s.crest:IsShown(), "rare: the crest again")
    T.eq(s.rank, "rare")
    stub.units.nameplate1.classification = "normal"
    stub.units.nameplate1.level = -1
    stub.FireEvent("UNIT_LEVEL", "nameplate1")
    stub.RunTimers()
    T.eq(s.rank, "boss", "an unknown level reads as a boss")
    T.truthy(s.crest:IsShown())
    noErrors()
end)
