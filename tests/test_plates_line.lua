local stub = require("stub")
local W = require("plates_world")

-- The white line round the targeted plate is one line round the bar and the name together, behind both (owner, 2026-12-29:
-- "A", temp/comic-plates-work/nameplate-border-options.png), and comes and goes with a fade.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function setIn(ns, key, v)
    local db = ns.mod.db.plates
    db.target = db.target or {}
    db.target[key] = v
    ns.Plates.Repaint()
end

local function quads(s)
    local out = {}
    for _, key in ipairs({ "body", "rail", "gap" }) do
        for _, t in ipairs(s.round.inks[key].quads) do if t:IsVisible() then out[#out + 1] = t end end
    end
    return out
end
local function shown(s) return #quads(s) end

-- Where region r stands, worked out from its anchors: the client answers no measure on a plate. Screen px from the bar
-- holder's bottom left, y up: left, right, bottom, top.
local function at(R, where, axis)
    if axis == "x" then
        if where:find("LEFT") then return R[1] elseif where:find("RIGHT") then return R[2] end
        return (R[1] + R[2]) / 2
    end
    if where:find("TOP") then return R[4] elseif where:find("BOTTOM") then return R[3] end
    return (R[3] + R[4]) / 2
end

local function rect(r, base, depth)
    depth = depth or 0
    assert(depth < 30, "anchor chain too deep")
    if r == base then
        local e = base:GetEffectiveScale()
        return { 0, base:GetWidth() * e, 0, base:GetHeight() * e }
    end
    local e = r:GetEffectiveScale()
    local x, y = {}, {}
    for _, p in ipairs(rawget(r, "__points")) do
        if p[1] == "ALL" then return rect(p[2] or rawget(r, "__parent"), base, depth + 1) end
        local point, rel, relPoint, ox, oy = p[1], p[2], p[3], p[4], p[5]
        if type(rel) == "number" then rel, relPoint, ox, oy = nil, point, rel, relPoint end
        rel = rel or rawget(r, "__parent")
        relPoint = relPoint or point
        local R = rect(rel, base, depth + 1)
        local ax, ay = at(R, relPoint, "x") + (ox or 0) * e, at(R, relPoint, "y") + (oy or 0) * e
        x[point:find("LEFT") and "l" or point:find("RIGHT") and "r" or "c"] = ax
        y[point:find("TOP") and "t" or point:find("BOTTOM") and "b" or "c"] = ay
    end
    local w, h = rawget(r, "__w") or 0, rawget(r, "__h") or 0
    w, h = w * e, h * e
    local l = x.l or (x.r and x.r - w) or (x.c and x.c - w / 2)
    local rr = x.r or (l and l + w)
    local b = y.b or (y.t and y.t - h) or (y.c and y.c - h / 2)
    local t = y.t or (b and b + h)
    if x.l and x.r then rr = x.r end
    if y.b and y.t then t = y.t end
    return { l, rr, b, t }
end

-- The corners a line's texture is drawn with: top left, bottom left, top right, bottom right.
local moved = setmetatable({}, { __mode = "k" })
function stub.Widget.SetVertexOffset(t, i, x, y)
    moved[t] = moved[t] or {}
    moved[t][i] = { x, y }
end
local function corners(s, t)
    local r, e, out = rect(t, s.pieces.hp), t:GetEffectiveScale(), {}
    for i, c in ipairs({ { r[1], r[4] }, { r[1], r[3] }, { r[2], r[4] }, { r[2], r[3] } }) do
        out[i] = { c[1] + moved[t][i][1] * e, c[2] + moved[t][i][2] * e }
    end
    return out
end

T.test("line: under the rail and the level box, the body's black edge over both, at every size", function()
    local _, ns = W.load()
    W.show("nameplate1", W.mob("A Name Long Enough To Be Cut Off At The End"))
    W.target("nameplate1")
    stub.RunTimers()
    local s = skin(ns, stub.nameplates.Manager.byUnit.nameplate1)
    for _, size in ipairs({ 0.25, 1.25, 3, 6 }) do
        setIn(ns, "keylineSize", size)
        T.truthy(shown(s) > 0, size .. " px: drawn")
        for _, t in ipairs(quads(s)) do T.eq(t:GetParent(), s.line, "on its own frame") end
        local line = s.line:GetFrameLevel()
        for what, h in pairs({ rail = s.railHousing, level = s.levelHousing }) do
            T.truthy(h.host:IsShown() and line < h.host:GetFrameLevel(), size .. " px: under the " .. what)
            T.truthy(h.view.layer:GetFrameLevel() < s.housing.view.layer:GetFrameLevel(), "the body's black edge over the " .. what .. "'s foot")
        end
    end
    noErrors()
end)

T.test("line: it fades in on the new target and out on the old, keeping its look until it is gone", function()
    stub.timeAnimations = true
    local DUI, ns = W.load()
    local a, b = W.show("nameplate1", W.mob("First")), W.show("nameplate2", W.mob("Second"))
    DUI:Set("general", "motion", true)
    W.target("nameplate1")
    stub.Advance(1)
    stub.RunTimers()
    local one, two = skin(ns, a), skin(ns, b)
    T.truthy(ns.Passage.Moves(), "motion is on")
    T.truthy(ns.Passage.Shown(one.line), "on the target")
    T.falsy(two.line:IsShown(), "on no other plate")
    stub.units.target = stub.units.nameplate2
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    T.truthy(one.line:IsShown() and not ns.Passage.Shown(one.line), "on its way out, still drawn")
    T.truthy(shown(one) > 0 and one.keyline.alpha > 0, "its look kept meanwhile")
    T.truthy(two.line:IsShown() and stub.AnimatedAlpha(two.line) < 0.1, "coming in on the new target, not at once")
    stub.Advance(1)
    stub.RunTimers()
    T.falsy(one.line:IsShown(), "gone")
    T.eq(stub.AnimatedAlpha(two.line), 1, "whole")
    stub.timeAnimations = nil
    noErrors()
end)

T.test("line: a plate given to another unit starts without the last one's", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob("First"))
    W.target("nameplate1")
    stub.RunTimers()
    local s = skin(ns, p)
    T.truthy(s.line:IsShown())
    s.arrives = true
    s.p.isTarget = false
    W.target(nil)
    ns.Plates.Repaint()
    stub.RunTimers()
    T.falsy(s.line:IsShown(), "no line")
    noErrors()
end)

-- One line: every side ends where the next begins, and none runs between the bar and the name.
local function oneLine(s, what)
    local ends, n = {}, 0
    for _, t in ipairs(quads(s)) do
        n = n + 1
        for _, c in ipairs(corners(s, t)) do ends[#ends + 1] = { c, n } end
    end
    for _, e in ipairs(ends) do
        local met = false
        for _, o in ipairs(ends) do
            if o[2] ~= e[2] and math.abs(o[1][1] - e[1][1]) < 0.02 and math.abs(o[1][2] - e[1][2]) < 0.02 then met = true end
        end
        T.truthy(met, what .. ": side " .. e[2] .. " meets another at every corner")
    end
    local bar, rail = rect(s.body, s.pieces.hp)[4], rect(s.rail, s.pieces.hp)
    for _, t in ipairs(quads(s)) do
        local c = corners(s, t)
        local x = (c[1][1] + c[4][1]) / 2
        local y = (c[1][2] + c[4][2]) / 2
        T.falsy(math.abs(y - bar) < 3 and x > rail[1] and x < rail[2] - 8 * s.k, what .. ": none under the name")
    end
end

T.test("line: one round the bar and the name, for a short name, a long one, a ranked unit and every bevel", function()
    local _, ns = W.load()
    local cases = { short = W.mob("Boar"), long = W.mob("A Name Long Enough To Be Cut Off At The End"),
        elite = W.mob("Dark Iron Sapper", { classification = "elite" }) }
    for what, u in pairs(cases) do
        local s = skin(ns, W.show("nameplate1", u))
        W.target("nameplate1")
        stub.RunTimers()
        for _, cut in ipairs({ 0, 5, 12 }) do
            setIn(ns, "railCut", cut)
            oneLine(s, what .. ", bevel " .. cut)
        end
        setIn(ns, "railY", 20)
        T.eq(shown(s), 8, what .. ": a name moved off the bar has a line of its own")
        setIn(ns, "railY", 0)
        setIn(ns, "rail", false)
        T.eq(shown(s), 4, what .. ": no name, the bar's four sides")
        setIn(ns, "rail", true)
        W.hide("nameplate1")
    end
    noErrors()
end)

T.test("line: a secret name's line goes round the name's end too", function()
    local _, ns = W.load()
    local s = skin(ns, W.show("nameplate1", W.mob(stub.Secret("Hidden Name"))))
    W.target("nameplate1")
    stub.RunTimers()
    T.truthy(s.railFit, "the rail follows the name")
    local at = {}
    for key, ink in pairs(s.round.inks) do
        for _, t in ipairs(ink.quads) do if t:IsVisible() then at[key] = select(2, t:GetPoint(1)) end end
    end
    T.eq(at.rail, s.round.railSpan, "round the name, on the rail's own span")
    T.eq(at.gap, s.round.gapSpan, "from its end to the bar's")
    T.eq(select(2, s.round.gapSpan:GetPoint(1)), s.rail, "which starts at the rail's end")
    T.eq(at.body, s.body)
    noErrors()
end)

T.test("crest: in its own box at the name's end, inside the plate, the name before it", function()
    local _, ns = W.load()
    for i, c in ipairs({ { "secret", stub.Secret("Hidden Name") }, { "short", "Boar" }, { "long", "A Name Long Enough To Be Cut Off At The End" } }) do
        local what, name = c[1], c[2]
        local s = skin(ns, W.show("nameplate" .. i, W.mob(name, { classification = "elite" })))
        T.truthy(s.crest:IsShown() and s.crestBox.fill:IsShown(), what .. ": shown")
        T.eq(select(2, s.crest:GetPoint(1)), s.rail, what .. ": on the rail's end")
        if what ~= "secret" then
            local hp = s.pieces.hp
            local box, c, text = rect(s.crestBox.box, hp), rect(s.crest, hp), rect(s.nameText, hp)
            T.truthy(c[1] >= box[1] and c[2] <= box[2] and c[3] >= box[3] and c[4] <= box[4], what .. ": the crest inside its box")
            T.truthy(text[2] <= box[1] + 0.01, what .. ": the name ends before it")
            T.truthy(rect(s.rail, hp)[2] <= rect(s.body, hp)[2], what .. ": the box inside the plate")
        end
        ns.mod.db.plates.crestAlpha = 0
        ns.Plates.Repaint()
        T.falsy(s.crestBox.fill:IsShown() or s.crest:IsShown(), what .. ": at 0% neither")
        ns.mod.db.plates.crestAlpha = 1
    end
    noErrors()
end)

-- == The level badge ends flat on the bar (owner, 2026-12-29: temp/comic-plates-work/nameplate-badge-options.png, 1) ==

-- The left ends, in px from the bar's left, of the body's black edge and of the first compartment's fill, both on the body's top line.
local function meet(s)
    local k, b, r = s.k, s.bodySpec, s.railBox
    local up, cut = b.border.size * k / 2, b.cut * k
    local slope, lean = cut / b.h, r.lead / r.h
    local edge = cut + up * slope - up * math.sqrt(1 + slope * slope)
    local line = s.railSpec.border.size * k / 2 * math.sqrt(1 + lean * lean)
    return edge, r.x + lean * (r.h - r.foot - up) + line
end

for _, c in ipairs({ { 5 }, { 57 }, { 58, "elite" }, { 57, nil, 0 }, { 57, nil, 12 } }) do
    local level, rank, cut = c[1], c[2], c[3]
    T.test("plates: the level badge's fill never runs down past the bar's corner: level " .. level .. ", " .. (rank or "normal")
        .. ", bar slant " .. (cut or "as shipped"), function()
        local _, ns = W.load()
        local s = skin(ns, W.show("nameplate1", W.mob("Boar", { level = level, classification = rank })))
        for _, set in ipairs({ "other", "target" }) do
            if set == "target" then W.target("nameplate1") end
            if cut then
                ns.mod.db.plates.bodyCut = cut
                ns.Plates.Repaint()
            end
            T.eq(s.set, set)
            local edge, fill = meet(s)
            T.truthy(s.levelBox:IsShown() and fill >= edge - 1e-6, set .. ": the fill starts on the bar's line: " .. fill .. " past " .. edge)
            T.truthy(fill - edge < 1.01 or s.railBox.x == 0, set .. ": and no further along it than a px")
        end
        noErrors()
    end)
end
