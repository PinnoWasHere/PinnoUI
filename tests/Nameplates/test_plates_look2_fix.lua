local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates, the second look's fixes (docs/tasks/p2-plates.yaml "second_look_fixes";
-- temp/reviews/p2-plates-look2.md B1, B2, C1, C2).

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

local function gamePlate(unit) return C_NamePlate.GetNamePlateForUnit(unit) end

local FADES = { 1, 0.6, 0.24 }

-- A point's stack, bottom first; each region's share is its opacity times the clearness of
-- everything over it, as the client draws a faded plate (test_plates_look2.lua).
local function opacity(r)
    if not (r and r:IsVisible()) then return 0 end
    return r:GetAlpha() * r:GetParent():GetEffectiveAlpha()
end

local function shares(stack)
    local out, clear = {}, 1
    for i = #stack, 1, -1 do
        local o = opacity(stack[i])
        out[stack[i]] = (out[stack[i]] or 0) + o * clear
        clear = clear * (1 - o)
    end
    return out
end

-- == B1: Daylight UI's three-color health gradient ==
--
-- Style.PaintBarStops lays four pieces of its own over the whole fill, one sublevel over it
-- (Style.lua:4221-4241, 4273-4289). PenUltimate UI cannot reach them, so the veil stays over them
-- above the track while they show.

local function pieces(p)
    local fill = p.health:GetStatusBarTexture()
    local _, sub = fill:GetDrawLayer()
    local out = {}
    for _, r in ipairs({ p.health:GetRegions() }) do
        if rawget(r, "__type") == "Texture" and r ~= fill and r:IsShown() then
            local layer, s = r:GetDrawLayer()
            if layer == "ARTWORK" and s == sub + 1 then out[#out + 1] = r end
        end
    end
    return out
end

local function threeStops(DUI)
    DUI:Set("Nameplates", "healthColor", "customGradient")
    DUI:Set("Nameplates", "healthGradient.count", 3)
    stub.RunTimers()
end

T.test("look2 fix B1: a three-color Daylight UI gradient keeps the veil over its pieces at every fade", function()
    stub.AlphaRule = true
    local DUI, ns = W.load()
    threeStops(DUI)
    local p = W.show("nameplate1", W.neutral("Elder Mottled Boar"))
    local s = skin(ns, p)
    T.truthy(s and s.on, "skinned")
    local list = pieces(p)
    T.eq(#list, 4, "Daylight UI's real painter laid its four pieces")
    T.truthy(select(5, s.tex.face:GetPoint(1)) < 0, "D's track")
    T.truthy(s.tex.veil:IsShown(), "the veil over the pieces above the track")
    for _, a in ipairs(FADES) do
        gamePlate("nameplate1"):SetAlpha(a)
        local st = { s.back, s.tex.well, s.fill }
        for _, t in ipairs(list) do st[#st + 1] = t end
        st[#st + 1] = s.tex.veil
        local sh = shares(st)
        local daylight = (sh[s.back] or 0) + (sh[s.fill] or 0)
        for _, t in ipairs(list) do daylight = daylight + (sh[t] or 0) end
        T.truthy(daylight <= (1 - a) + 1e-9,
            "the band shows Daylight UI's layers only through the veil's clearness at " .. a .. " (" .. daylight .. ")")
    end
    gamePlate("nameplate1"):SetAlpha(1)
    for _, t in ipairs(list) do T.eq(t:GetAlpha(), 1, "a piece keeps Daylight UI's alpha") end
    T.eq(s.fill:GetAlpha(), 1, "the fill under the pieces is Daylight UI's")

    -- The pieces taken off: the fill is held again and the veil goes.

    DUI:Set("Nameplates", "healthColor", "classGradient")
    stub.RunTimers()
    T.eq(#pieces(p), 0, "no pieces")
    T.eq(s.fill:GetAlpha(), 0, "the fill held again")
    T.falsy(s.tex.veil:IsShown(), "no veil over a held fill")

    -- Back to three colors; released, Daylight UI's gradient is whole.

    threeStops(DUI)
    T.eq(#pieces(p), 4)
    T.truthy(s.tex.veil:IsShown())
    W.switch(ns, false)
    T.eq(#pieces(p), 4, "released: Daylight UI's pieces still shown")
    for _, t in ipairs(pieces(p)) do T.eq(t:GetAlpha(), 1) end
    T.eq(s.fill:GetAlpha(), 1)
    stub.AlphaRule = nil
    noErrors()
end)

-- == B2: a refused new region while a skin is made ==

for _, which in ipairs({ "class layer", "back" }) do
    T.test("look2 fix B2: a refused " .. which .. " bars the lifecycle; the next one holds it", function()
        stub.AlphaRule = true
        local _, ns = W.load({ on = false })
        local p = W.show("nameplate1", W.mob())
        -- The public healthBack part is Style.BarBack of the bar (Plate.lua:3852).
        local r = which == "back" and rawget(_G, "DaylightUI").Style.BarBack(p.health) or p.classLayers.MAGE
        T.truthy(r, which .. " found")
        W.forbid(r)
        W.switch(ns, true)
        T.falsy(skin(ns, p) and skin(ns, p).on, "no skin this lifecycle")
        W.allow(r)
        W.hide("nameplate1")
        local u = W.hostilePlayer("Frostweave", "MAGE")
        u.classHidden = true
        local p2 = W.show("nameplate1", u)
        T.eq(p2, p, "the same frame reused")
        local s = skin(ns, p2)
        T.truthy(s and s.on, "skinned")
        T.truthy(s.classesHooked and s.backHooked and s.fillHooked, "every layer followed")
        local mage = p.classLayers.MAGE
        T.eq(mage:GetAlpha(), 0, "the Mage layer held")
        T.eq(s.back:GetAlpha(), 0, "the back held")
        T.falsy(s.tex.veil:IsShown(), "no veil over held layers")
        stub.AlphaRule = nil
        noErrors()
    end)
end

T.test("look2 fix B2: a class layer left unfollowed keeps the veil", function()
    stub.AlphaRule = true
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    s.classesHooked = false
    ns.Plates.Repaint()
    T.truthy(s.tex.veil:IsShown(), "the veil stands in while a class layer could show")
    T.eq(s.fill:GetAlpha(), 1, "the fill left Daylight UI's")
    for _, t in pairs(s.classes) do T.eq(t:GetAlpha(), 1) end
    stub.AlphaRule = nil
    noErrors()
end)

-- == C1: the ghost covers only the lost health ==
--
-- The stub lays out no bar fill, so a point's x on the bar is read from its anchor: a fill's
-- right end is its bar's value over its range, its left end 0 (reversed: the other way round).

local function fraction(bar)
    local lo, hi = bar:GetMinMaxValues()
    return (stub.Plain(bar:GetValue()) - lo) / (stub.Plain(hi) - lo)
end

local function xOf(s, rel, point, reverse)
    local bar
    if rel == s.fill then bar = s.bar elseif rel == s.ghostBar:GetStatusBarTexture() then bar = s.ghostBar end
    assert(bar, "the ghost hangs from a fill")
    local f = fraction(bar)
    local right = point:find("RIGHT") ~= nil
    if reverse then return right and 1 or 1 - f end
    return right and f or 0
end

local function ghostSpan(s, reverse)
    local g = s.tex.ghost
    local x = {}
    for i = 1, g:GetNumPoints() do
        local point, rel, relPoint = g:GetPoint(i)
        x[point] = xOf(s, rel, relPoint, reverse)
    end
    return x.TOPLEFT, x.BOTTOMRIGHT
end

local function hurt(unit, v)
    stub.units[unit].health, stub.units[unit].pct = v, v
    stub.FireEvent("UNIT_HEALTH", unit)
end

for _, reverse in ipairs({ false, true }) do
    T.test("look2 fix C1: the ghost spans the lost health only" .. (reverse and ", reversed" or ""), function()
        local DUI, ns = W.load()
        if reverse then
            DUI:Set("Nameplates", "reverseFill", true)
            stub.RunTimers()
        end
        local p = W.show("nameplate1", W.mob())
        local s = skin(ns, p)
        setIn(ns, "other", "track", 1)
        setIn(ns, "other", "faceAlpha", 1)
        T.truthy(s.tex.ghost:IsShown())
        local l, r = ghostSpan(s, reverse)
        near(r - l, 0, "steady health: no ghost", 1e-9)
        hurt("nameplate1", 10)
        l, r = ghostSpan(s, reverse)
        near(r - l, 0.17, "a drop: the lost 17 only", 1e-9)
        stub.RunTimers()
        stub.RunTimers()
        l, r = ghostSpan(s, reverse)
        near(r - l, 0, "drained", 1e-9)
        noErrors()
    end)
end

-- == C2: the flush rail's outline at the body's right corner ==
--
-- The emitted stroke lists, in px from the bar's left: the body's housing hangs on the bar, the
-- rail's at its frame's offset. Coverage is per column.

local function lastColumn(list, dx)
    local m = -math.huge
    for _, it in ipairs(list) do
        if it.alpha > 1e-9 and it.w > 0 then m = math.max(m, dx + it.x + it.w) end
    end
    return m
end

for _, set in ipairs({ "other", "target" }) do
    T.test("look2 fix C2: the " .. set .. " rail at full width keeps its outline inside the body's corner", function()
        local _, ns = W.load()
        local p = W.show("nameplate1", W.neutral("Elder Mottled Boar"))
        if set == "target" then W.target("nameplate1") end
        local s = skin(ns, p)
        T.eq(s.set, set)
        setIn(ns, set, "keylineAlpha", 0)       -- strokes, so the body's outline has columns to read
        setIn(ns, set, "railWidth", "full")
        for _, cut in ipairs({ 0, 5, 16 }) do
            setIn(ns, set, "railCut", cut)
            T.truthy(s.rail:IsShown(), "drawn at bevel " .. cut)
            local body = math.max(lastColumn(s.housing.strokes, 0), W.OutlineRight(s.housing, ns.Plates.BarBox(s)) / s.u)
            local dx = math.floor(select(4, s.rail:GetPoint(1)) / s.u + 0.5)
            -- A square rail draws plain strokes, a slanted one the outline.
            local rail = math.max(lastColumn(s.railHousing.strokes, dx), dx + W.OutlineRight(s.railHousing, s.railSpec.w * s.u) / s.u)
            T.truthy(rail <= body + 1e-9,
                "bevel " .. cut .. ": the rail's last column " .. rail .. " within the body's " .. body)

            -- The body's outline is a picture with a soft px past its edge, which a square rail's strokes have not.

            T.truthy(rail >= body - 1 - 2.5, "bevel " .. cut .. ": the rail still reaches the corner (" .. rail .. " of " .. body .. ")")
        end

        -- A rail past the body's right keeps its whole outline.

        setIn(ns, set, "railCut", 16)
        setIn(ns, set, "railOverhangRight", 10)
        local W0 = ns.Plates.BarBox(s) / s.u
        local dx = select(4, s.rail:GetPoint(1)) / s.u
        near(dx + s.railSpec.w, W0 + math.floor(10 * s.k + 0.5), "overhanging: the housing whole", 1)
        noErrors()
    end)
end
