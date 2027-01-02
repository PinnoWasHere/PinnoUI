local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates in a group (docs/tasks/p2-plates.yaml "group look", D11 of 2026-12-17: "id
-- rather the plates look like what they do when im solo"). Each set's Threat look is Off by
-- default: a grouped plate looks as it does solo, with Daylight UI's threat border, glow ring and
-- pulse light held. Fill only puts the threat color on the face; Fill and Daylight UI's border and
-- glow adds those back. The Face options of each set change that set's plates in and out of a
-- threat fight.

local function near(a, b, what, tol)
    T.truthy(type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (tol or 1e-4),
        (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    T.truthy(type(a) == "table" and type(b) == "table", (what or "color") .. ": two colors")
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]") end
end

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

-- The face as { lo, hi, alpha }.
local function face(s)
    local g = s.tex.face.__gradient
    T.truthy(g, "the face has a gradient")
    return { lo = { g[2].r, g[2].g, g[2].b }, hi = { g[3].r, g[3].g, g[3].b }, a = g[2].a }
end

local function sameFace(a, b, what)
    sameColor(a.lo, b.lo, what .. ": light end")
    sameColor(a.hi, b.hi, what .. ": dark end")
    near(a.a, b.a, what .. ": opacity")
end

-- Daylight UI's threat colors as a group player turns them on: on the bar, the border and as a
-- glow, with the pulse.
local function threatOn(DUI)
    for _, key in ipairs({ "threat", "threatBar", "threatBorder", "threatGlow", "threatPulse" }) do
        DUI:Set("Nameplates", key, true)
    end
    stub.RunTimers()
end

-- The player's standing on unit's mob: status 3 (aggro) or 0 at 40 % (on someone else).
local function standing(unit, status, scaled)
    stub.units[unit].threatList = { player = { status = status, scaled = scaled or 0, raw = 0, value = 0 } }
    stub.FireEvent("UNIT_THREAT_LIST_UPDATE", unit)
    stub.RunTimers()
end

local function grouped(on)
    stub.inGroup = on and true or false
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    stub.RunTimers()
end

local AGGRO = { 0.92, 0.2, 0.18 }

-- Whether PenUltimate UI's glow shows round skin s: on Daylight UI's own glow frame, so it shows only with that.
local function glowing(s, p)
    return s.glow ~= nil and s.glow.frame:IsShown() and s.glow.frame:GetParent() == p.threatGlow and p.threatGlow:IsShown()
end

-- What a skinned plate shows of threat: its face, edge, bloom, glow, Daylight UI's ring and light.
local function look(s, p)
    local f = face(s)
    local body = s.housing.last
    return { face = f, edge = body.border.color, bloom = body.glow.color,
        ring = p.threatGlow.pieces.TOP:GetAlpha(), glow = glowing(s, p),
        light = p.threatLight:IsShown() }
end

-- == Off: the solo look in a group ==

for _, case in ipairs({ { "with aggro", 3, 100 }, { "without aggro", 0, 40 } }) do
    T.test("group: Off (the default) draws a grouped plate " .. case[1] .. " exactly as solo", function()
        local DUI, ns = W.load()
        threatOn(DUI)
        local p = W.show("nameplate1", W.mob())
        local s = skin(ns, p)
        T.eq(ns.Plates.Opt("threatLook", "other"), "off", "Off by default")
        standing("nameplate1", case[2], case[3])
        local solo = look(s, p)
        T.isnil(p.threatNow, "solo: no threat color")
        grouped(true)
        standing("nameplate1", case[2], case[3])
        T.truthy(p.threatNow, "grouped: Daylight UI picked a threat color")
        T.truthy(p.threatGlow:IsShown(), "Daylight UI shows its glow ring")
        local now = look(s, p)
        sameFace(now.face, solo.face, "the face")
        sameColor(now.edge, solo.edge, "the edge")
        sameColor(now.bloom, solo.bloom, "the bloom")
        T.eq(now.ring, 0, "Daylight UI's glow ring held")
        T.falsy(now.light, "Daylight UI's pulse light held hidden")
        T.eq(p.body.holder:GetAlpha(), 0, "Daylight UI's border held, as solo")
        grouped(false)
        noErrors()
    end)
end

T.test("group: solo, every Threat look draws the same plate", function()
    local DUI, ns = W.load()
    threatOn(DUI)
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    standing("nameplate1", 3, 100)
    local base = look(s, p)
    for _, v in ipairs({ "fill", "all", "off" }) do
        ns.mod.db.plates.other = { threatLook = v }
        ns.Plates.Repaint()
        local now = look(s, p)
        sameFace(now.face, base.face, v .. ": the face")
        sameColor(now.edge, base.edge, v .. ": the edge")
        T.falsy(now.light, v .. ": no pulse solo")
    end
    noErrors()
end)

-- == Fill only, and Fill with Daylight UI's border and glow ==

T.test("group: Fill only puts the threat color on the face and holds Daylight UI's border, glow and pulse", function()
    local DUI, ns = W.load()
    threatOn(DUI)
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    local solo = look(s, p)
    ns.mod.db.plates.other = { threatLook = "fill", threatAlpha = 0.7 }
    grouped(true)
    standing("nameplate1", 3, 100)
    local now = look(s, p)
    sameColor(now.face.lo, AGGRO, "the threat color at the face's light end")
    sameColor(now.face.hi, solo.face.hi, "the pair's dark end")
    near(now.face.a, 0.7, "the threat fill's opacity")
    sameColor(now.edge, solo.edge, "the edge stays the pair's")
    sameColor(now.bloom, solo.bloom, "and so does the bloom")
    T.eq(now.ring, 0, "glow ring held")
    T.falsy(now.light, "pulse light held hidden")
    grouped(false)
    noErrors()
end)

T.test("group: Fill and Daylight UI's border and glow shows all of Daylight UI's threat look", function()
    local DUI, ns = W.load()
    threatOn(DUI)
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    ns.mod.db.plates.other = { threatLook = "all" }
    grouped(true)
    standing("nameplate1", 3, 100)
    local now = look(s, p)
    sameColor(now.face.lo, AGGRO, "the threat fill")
    sameColor(now.edge, AGGRO, "Daylight UI's threat border on the edge")
    sameColor(now.bloom, AGGRO, "the bloom takes the edge's color")
    T.eq(now.ring, 0, "Daylight UI's square ring stays held")
    T.truthy(now.glow, "the glow shows")
    local g, body = s.glow.housing.last, s.housing.last
    sameColor(g.glow.color, AGGRO, "in the threat color")
    for _, key in ipairs({ "w", "h", "cut", "side", "lean" }) do T.eq(g[key], body[key], "its " .. key .. " is the plate's") end
    T.truthy(g.cut > 0 and g.tail.cut == body.tail.cut and g.tail.lean == body.tail.lean, "both ends lean")
    T.truthy(s.leans[p.threatLight], "the pulse light leans too")
    T.truthy(now.light, "Daylight UI's pulse light shows")
    grouped(false)
    noErrors()
end)

T.test("group: each set has its own Threat look", function()
    local DUI, ns = W.load()
    threatOn(DUI)
    local p = W.show("nameplate1", W.mob())
    local q = W.show("nameplate2", W.mob("Other"))
    W.target("nameplate1")
    ns.mod.db.plates.target = { threatLook = "all" }
    grouped(true)
    standing("nameplate1", 3, 100)
    standing("nameplate2", 3, 100)
    T.truthy(glowing(skin(ns, p), p), "the targeted plate: All")
    T.falsy(glowing(skin(ns, q), q), "the other plates: Off")
    sameColor(look(skin(ns, p), p).edge, AGGRO)
    grouped(false)
    noErrors()
end)

-- == Release ==

T.test("group: release gives Daylight UI's threat border, glow and pulse back exactly", function()
    local DUI, ns = W.load({ on = false })
    threatOn(DUI)
    grouped(true)
    local p = W.show("nameplate1", W.mob())
    standing("nameplate1", 3, 100)
    local native = W.snapshot(ns, p)
    T.truthy(p.threatLight:IsShown(), "Daylight UI's pulse shows natively")
    W.switch(ns, true)
    T.eq(p.threatGlow.pieces.TOP:GetAlpha(), 0, "held while drawn")
    T.falsy(p.threatLight:IsShown())
    W.switch(ns, false)
    T.eq(W.snapshot(ns, p), native, "the plates off: Daylight UI's plate as it was")

    -- Daylight UI changes its threat look while held: release gives its latest.

    W.switch(ns, true)
    standing("nameplate1", 0, 85)
    T.eq(p.threatGlow.pieces.TOP:GetAlpha(), 0, "still held")
    T.falsy(p.threatLight:IsShown())
    W.switch(ns, false)
    local after = W.snapshot(ns, p)
    W.switch(ns, true)
    ns.mod.db.plates.other = { threatLook = "all" }
    ns.Plates.Repaint()
    local s = skin(ns, p)
    W.switch(ns, false)
    T.eq(W.snapshot(ns, p), after, "a look switched to All gives the same plate back")
    T.falsy(glowing(s, p), "with no glow of PenUltimate UI's left")
    stub.units.nameplate1.threatList = nil
    grouped(false)
    noErrors()
end)

T.test("group: switching a drawn plate's look to All shows the glow and Daylight UI's pulse, and back ends both", function()
    local DUI, ns = W.load({ on = false })
    threatOn(DUI)
    grouped(true)
    local p = W.show("nameplate1", W.mob())
    standing("nameplate1", 3, 100)
    local shown = p.threatLight:IsShown()
    W.switch(ns, true)
    T.eq(p.threatGlow.pieces.TOP:GetAlpha(), 0)
    ns.mod.db.plates.other = { threatLook = "all" }
    ns.Plates.Repaint()
    local s = skin(ns, p)
    T.truthy(glowing(s, p))
    T.eq(p.threatLight:IsShown(), shown, "the light's shown state given back")
    ns.mod.db.plates.other = { threatLook = "fill" }
    ns.Plates.Repaint()
    T.falsy(glowing(s, p), "Fill only has no glow")
    ns.mod.db.plates.other = { threatLook = "all" }
    DUI:Set("Nameplates", "threatGlow", false)
    stub.RunTimers()
    T.falsy(glowing(s, p), "Daylight UI's own glow switch is off")
    grouped(false)
    noErrors()
end)

T.test("group: a friendly plate is identical with the plates on and off, grouped with threat colors on", function()
    local DUI, ns = W.load({ on = false, friendly = true })
    threatOn(DUI)
    grouped(true)
    local p = W.show("nameplate1", W.friendPlayer())
    local off = W.snapshot(ns, p)
    W.switch(ns, true)
    T.isnil(skin(ns, p), "no skin")
    T.eq(W.snapshot(ns, p), off, "on")
    W.switch(ns, false)
    T.eq(W.snapshot(ns, p), off, "off again")
    grouped(false)
    noErrors()
end)

-- == Migration ==

T.test("group: a saved Threat as fill, on or off, becomes Threat look Off", function()
    local _, ns = W.load({ on = false })
    local db = ns.mod.db.plates
    db.threatFill = true
    db.target = { threatFill = false }
    db.other = { threatFill = true, faceAlpha = 0.5 }
    ns.Plates.Apply()
    T.isnil(rawget(db, "threatFill"), "the flat key dropped")
    T.isnil(rawget(db.target, "threatFill"), "the target set's dropped")
    T.isnil(rawget(db.other, "threatFill"), "the other set's dropped")
    T.eq(db.other.faceAlpha, 0.5, "other keys kept")
    for _, set in ipairs({ "target", "other" }) do
        T.eq(ns.Plates.Opt("threatLook", set), "off", set .. ": Off")
    end
    noErrors()
end)

-- == The Face options, per set, in and out of a threat fight ==

local function openTab(ns, tab)
    ns.Workspace.Open("plates")
    ns.Workspace.SelectTab(tab)
    return ns.Workspace.Window()
end

local function controls(ns, tab)
    local out = {}
    for _, row in ipairs(openTab(ns, tab).page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local l = type(c) == "table" and c.label and T.label(c)
            if l then out[l] = c end
        end
    end
    return out
end

-- The face a set's options say: its own colors when Custom, the plate's pair otherwise.
local function wanted(ns, s, set)
    local O = ns.Plates.Opt
    local lo, hi = s.unitPair[1], s.unitPair[2]
    if O("faceSource", set) == "custom" then lo, hi = O("faceLight", set), O("faceDark", set) end
    return { lo = lo, hi = hi, a = O("faceAlpha", set) }
end

local OPTIONS = {
    { "Health bar color", function(c) c["Health bar color"].o.set("custom") end },
    { "Health bar gradient: light end", function(c) c["Health bar gradient: light end"].o.set({ 0.1, 0.3, 0.9 }) end },
    { "Health bar gradient: dark end", function(c) c["Health bar gradient: dark end"].o.set({ 0.05, 0.1, 0.2 }) end },
    { "Health bar opacity (%)", function(c) c["Health bar opacity (%)"].o.set(40) end },
}

for _, fight in ipairs({ "solo", "grouped with aggro" }) do
    for _, set in ipairs({ "target", "other" }) do
        for _, opt in ipairs(OPTIONS) do
            T.test(("face: %s on the %s set changes that set's plates, %s"):format(opt[1], set, fight), function()
                local DUI, ns = W.load()
                threatOn(DUI)
                local p = W.show("nameplate1", W.mob())
                local q = W.show("nameplate2", W.mob("Other"))
                W.target("nameplate1")
                if fight ~= "solo" then grouped(true) end
                standing("nameplate1", 3, 100)
                standing("nameplate2", 3, 100)
                local mine, theirs = skin(ns, set == "target" and p or q), skin(ns, set == "target" and q or p)
                T.eq(mine.set, set)
                local before = face(theirs)
                controls(ns, 1)["Settings for"].o.set(set)
                opt[2](controls(ns, 2))
                stub.RunTimers()
                sameFace(face(mine), wanted(ns, mine, set), set .. "'s plate")
                sameFace(face(theirs), before, "the other set's plate unchanged")
                ns.Workspace.Close()
                grouped(false)
                noErrors()
            end)
        end
    end
end
