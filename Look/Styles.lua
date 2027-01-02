-- Junction styles. Each reads the related model, the space inputs and the art params,
-- and returns a draw list. None changes geometry or relationships, and none draws:
-- Render.Execute places the list. All art here is experimental.

local _, ns = ...
if not ns.ready then return end

local Junction = ns.Junction

local Styles = {}
ns.Styles = Styles

local min, max, floor, huge = math.min, math.max, math.floor, math.huge

local EDGE = { top = "t", bottom = "b", left = "l", right = "r" }
local HORIZONTAL = { top = true, bottom = true }

-- Draw sublevels by role; roles in SOLID block later art.
local SUB = { fill = 0, echo = 1, line = 2, seam = 2, accent = 3, inset = 4 }
local SOLID = { line = true, accent = true, seam = true }

-- Span ends of a contact by axis: the side each body's span edge lies on.
local START = { y = "left", x = "top" }
local FINISH = { y = "right", x = "bottom" }

-- ------------------------------------------------------------------------------------
-- The emitter: cuts each rect clear of bodies, exclusions and earlier solid art, then
-- keys and records the pieces.

local function emitter(rel, space, art, opts)
    local bodies = {}
    for _, c in ipairs(rel.comps) do bodies[#bodies + 1] = c.rect end
    for _, b in ipairs(space.blockers or {}) do bodies[#bodies + 1] = b end
    local roles, units = {}, {}
    for _, c in ipairs(rel.comps) do
        roles[c.id] = c.role
        units[c.id] = c.unit
    end
    local list = { mode = art.color or "neutral", roles = roles, units = units }
    return { rel = rel, space = space, art = art, host = opts.host, bodies = bodies, excl = space.exclude or {},
             solid = {}, insets = {}, list = list, count = {}, levels = {}, joints = {} }
end

local function alphaOf(art, role)
    local a = art.opacity or 1
    if role == "echo" then a = a * (art.echoAlpha or 1)
    elseif role == "inset" then a = a * (art.insetAlpha or 1)
    elseif role == "fill" then a = art.fillAlpha or 1 end
    return a
end

-- Emits rect as role under prefix, cut clear of what it may not touch. own is the host
-- body an inset hairline may sit on. alongX picks the cut axis.
local function put(E, prefix, host, role, rect, tint, alongX, own)
    if rect.r <= rect.l or rect.b <= rect.t then return end
    local lists = { E.bodies, E.excl }
    if role ~= "fill" then lists[3] = E.solid end
    if role == "inset" then lists[4] = E.insets end
    local art = E.art
    for _, p in ipairs(Junction.CutRect(rect, lists, own, alongX)) do
        local ck = prefix .. ":" .. role
        local n = (E.count[ck] or 0) + 1
        E.count[ck] = n
        local item = { key = ck .. ":" .. n, host = E.host or host, x = p.l, y = p.t, w = p.r - p.l, h = p.b - p.t,
                       role = role, layer = "ARTWORK", sub = SUB[role] or 2, level = 0, tint = tint }
        local a = alphaOf(art, role)
        if a < 1 then item.alpha = a end
        if art.blend and art.blend ~= "BLEND" then item.blend = art.blend end
        E.list[#E.list + 1] = item
        if SOLID[role] then E.solid[#E.solid + 1] = p end
        if role == "inset" then E.insets[#E.insets + 1] = p end
    end
end

-- ------------------------------------------------------------------------------------
-- Space: the used allowance on one side of a component.

local function usedDepth(space, comp, side)
    local res = Junction.Reserve(comp, side)
    local av = space.avail and space.avail[comp.id]
    local a = res
    if type(av) == "number" then
        a = av
    elseif type(av) == "table" and av[EDGE[side]] ~= nil then
        a = av[EDGE[side]]
    end
    return max(0, min(res, a))
end

-- A band thick px deep, off px out from a body's side, over a0..a1 along it.
local function band(R, side, off, thick, a0, a1)
    if side == "top" then return { l = a0, r = a1, t = R.t - off - thick, b = R.t - off } end
    if side == "bottom" then return { l = a0, r = a1, t = R.b + off, b = R.b + off + thick } end
    if side == "left" then return { l = R.l - off - thick, r = R.l - off, t = a0, b = a1 } end
    return { l = R.r + off, r = R.r + off + thick, t = a0, b = a1 }
end

-- The depth a side can use over u0..u1: its allowance, cut short by any body in front.
local function clearDepth(E, comp, side, u0, u1)
    local R = comp.rect
    local depth = usedDepth(E.space, comp, side)
    if depth <= 0 then return 0 end
    local area = band(R, side, 0, depth, u0, u1)
    for _, X in ipairs(E.bodies) do
        if X ~= R and Junction.Overlaps(X, area) then
            local d
            if side == "top" then d = R.t - X.b
            elseif side == "bottom" then d = X.t - R.b
            elseif side == "left" then d = R.l - X.r
            else d = X.l - R.r end
            depth = min(depth, max(0, d))
        end
    end
    return depth
end

-- ------------------------------------------------------------------------------------
-- Exterior: one run of a component's side drawn as its own edge treatment.

-- Blend pieces are this many px long along the run.
local BLEND_STEP = 2

-- Emits a line from..to as pieces. b0 and b1 blend the start or end toward a touching
-- neighbor: { first, second, self }, tint t running from 0.5 at the junction to self's
-- own color one zone in.
local function blendLine(E, prefix, id, R, side, th, from, to, tint, along, b0, b1)
    local zone = max(BLEND_STEP, E.art.accent or 10)
    local half = floor((to - from) / 2)
    local z0, z1 = b0 and min(zone, half) or 0, b1 and min(zone, half) or 0
    local function piece(b, z, d, atStart)
        local e = min(d + BLEND_STEP, z)
        local reach = (d + e) / 2 / z
        local t = b.self == b.first and 0.5 - 0.5 * reach or 0.5 + 0.5 * reach
        local p0, p1 = from + d, from + e
        if not atStart then p0, p1 = to - e, to - d end
        put(E, prefix, id, "line", band(R, side, 0, th, p0, p1), { a = b.first, b = b.second, t = t }, along)
    end
    for d = 0, z0 - 1, BLEND_STEP do piece(b0, z0, d, true) end
    put(E, prefix, id, "line", band(R, side, 0, th, from + z0, to - z1), tint, along)
    for d = 0, z1 - 1, BLEND_STEP do piece(b1, z1, d, false) end
end

-- The default end of a run: a body corner caps and, on top and bottom runs, closes the
-- corner square.
local function plainEnd(corner) return { square = corner, cap = corner, pull = 0 } end

-- Draws one run. j0 and j1 describe its ends: square, cap, pull (px held back from the
-- end), through (echo runs to the end) and blend.
local function exterior(E, comp, side, u0, u1, j0, j1)
    local art, R, id = E.art, comp.rect, comp.id
    local along = HORIZONTAL[side] == true
    local depth = clearDepth(E, comp, side, u0, u1)
    local run = depth > 0 and Junction.FreeRun(band(R, side, 0, depth, u0, u1), { E.excl }, nil, along) or 0
    local level, adj = Junction.Degrade({ u0 = u0, u1 = u1 }, comp, { depth = depth, run = run }, art)
    E.levels[id .. ":" .. side .. ":" .. u0] = level
    if level >= 7 then return end
    local prefix, tint = id .. ":" .. side, { a = id, b = id }
    local th, acc = adj.thickness, adj.caps and adj.accent or 0
    local c0 = j0.cap and acc >= 1
    local c1 = j1.cap and acc >= 1

    -- Top and bottom runs close the corner squares; side runs stop at the body.
    local a0, a1 = u0 + j0.pull, u1 - j1.pull
    if along then
        if j0.square then a0 = a0 - (c0 and adj.accentThickness or th) end
        if j1.square then a1 = a1 + (c1 and adj.accentThickness or th) end
    end
    if a1 - a0 < 1 then return end
    if c0 and c1 then acc = min(acc, floor((a1 - a0) / 2)) elseif c0 or c1 then acc = min(acc, a1 - a0) end
    if c0 then put(E, prefix, id, "accent", band(R, side, 0, adj.accentThickness, a0, a0 + acc), tint, along) end
    local l0, l1 = c0 and a0 + acc or a0, c1 and a1 - acc or a1
    if l1 > l0 then
        if j0.blend or j1.blend then
            blendLine(E, prefix, id, R, side, th, l0, l1, tint, along, j0.blend, j1.blend)
        else
            put(E, prefix, id, "line", band(R, side, 0, th, l0, l1), tint, along)
        end
    end
    if c1 then put(E, prefix, id, "accent", band(R, side, 0, adj.accentThickness, a1 - acc, a1), tint, along) end
    if adj.echo and depth >= th + 2 then
        local e0 = j0.through and u0 or u0 + j0.pull + acc
        local e1 = j1.through and u1 or u1 - j1.pull - acc
        put(E, prefix, id, "echo", band(R, side, th + 1, 1, e0, e1), tint, along)
    end
    if art.inset and level <= 4 then
        put(E, prefix, id, "inset", band(R, side, -1, 1, u0, u1), tint, along, R)
    end
end

-- Draws every run of a component's sides that renders as exterior. drawn(seg) says
-- whether a segment does.
local function exteriors(E, drawn)
    local rel = E.rel
    local bySide = {}
    for _, s in ipairs(rel.segments) do
        local k = s.comp .. ":" .. s.side
        bySide[k] = bySide[k] or {}
        bySide[k][#bySide[k] + 1] = s
    end
    for _, id in ipairs(rel.order) do
        local comp = rel.byId[id]
        for _, side in ipairs(Junction.SIDES) do
            local e0, e1 = Junction.EdgeSpan(comp.rect, side)
            local runStart, runEnd
            local function flush()
                if runStart then
                    local j0 = E.joints[id .. ":" .. side .. ":" .. runStart .. ":0"] or plainEnd(runStart == e0)
                    local j1 = E.joints[id .. ":" .. side .. ":" .. runEnd .. ":1"] or plainEnd(runEnd == e1)
                    exterior(E, comp, side, runStart, runEnd, j0, j1)
                end
                runStart = nil
            end
            for _, s in ipairs(bySide[id .. ":" .. side] or {}) do
                if drawn(s) then
                    if runStart and runEnd == s.u0 then runEnd = s.u1 else flush() runStart, runEnd = s.u0, s.u1 end
                else
                    flush()
                end
            end
            flush()
        end
    end
end

-- ------------------------------------------------------------------------------------
-- Contacts: the gap between two facing bodies, in span (u) and across (v) coordinates.

local function rectUV(axis, u0, u1, v0, v1)
    if axis == "y" then return { l = u0, r = u1, t = v0, b = v1 } end
    return { l = v0, r = v1, t = u0, b = u1 }
end

local function faces(ct, A, B)
    if ct.axis == "y" then return A.rect.b, B.rect.t end
    return A.rect.r, B.rect.l
end

-- The tint pair for shared art: colorFrom first, the other second.
local function colorPair(ct, art)
    local f = art.colorFrom or "owner"
    local other = function(id) return id == ct.a and ct.b or ct.a end
    if f == "yielder" then return ct.yielder, ct.owner end
    if f == "rank" then return ct.ranked, other(ct.ranked) end
    if f == ct.a or f == ct.b then return f, other(f) end
    return ct.owner, ct.yielder
end

local function tintAt(ct, art, t)
    local a, b = colorPair(ct, art)
    return { a = a, b = b, t = t }
end

-- Width of the outline run a bridge continues at one span end, or 0 when no side line
-- is drawn there.
local function bridgeWidth(E, ct, A, B, atStart, adj)
    local side = atStart and START[ct.axis] or FINISH[ct.axis]
    local at = atStart and ct.span.u0 or ct.span.u1
    local th = adj.level >= 5 and 1 or (E.art.thickness or 1)
    local any = false
    for _, X in ipairs({ A, B }) do
        local e0, e1 = Junction.EdgeSpan(X.rect, ct.axis == "y" and "top" or "left")
        if (atStart and e0 == at) or (not atStart and e1 == at) then
            local d = Junction.EdgeOn(X, side) and usedDepth(E.space, X, side) or 0
            th = min(th, d)
            any = true
        end
    end
    return any and th or 0
end

local SHARED = {}

-- Continuation: the owner's accent bridges the gap at each span end, so the union's
-- outline runs on along the yielder. The gap itself stays open.
function SHARED.continuation(E, plan)
    local ct, A, B, p, adj = plan.ct, plan.A, plan.B, plan.p, plan.adj
    local va, vb = faces(ct, A, B)
    if vb <= va then return end
    local tint = tintAt(ct, E.art, 0.5)
    local across = ct.axis == "x"
    if p[1] == ct.span.u0 then
        local w = bridgeWidth(E, ct, A, B, true, adj)
        if w >= 1 then put(E, ct.key, ct.owner, "accent", rectUV(ct.axis, p[1] - w, p[1], va, vb), tint, across) end
    end
    if p[2] == ct.span.u1 then
        local w = bridgeWidth(E, ct, A, B, false, adj)
        if w >= 1 then put(E, ct.key, ct.owner, "accent", rectUV(ct.axis, p[2], p[2] + w, va, vb), tint, across) end
    end
end

-- Seam: one shared border in the gap; two borders as a Lab experiment.
function SHARED.seam(E, plan)
    local ct, A, B, p, adj = plan.ct, plan.A, plan.B, plan.p, plan.adj
    local va, vb = faces(ct, A, B)
    local gap, th = vb - va, adj.thickness
    if gap < th then return end
    local tint, along = tintAt(ct, E.art, 0.5), ct.axis == "y"
    if (E.art.borders or 1) >= 2 and gap >= 2 * th + 1 then
        put(E, ct.key, ct.owner, "seam", rectUV(ct.axis, p[1], p[2], va, va + th), tint, along)
        put(E, ct.key, ct.owner, "seam", rectUV(ct.axis, p[1], p[2], vb - th, vb), tint, along)
    else
        local off = floor((gap - th) / 2)
        put(E, ct.key, ct.owner, "seam", rectUV(ct.axis, p[1], p[2], va + off, va + off + th), tint, along)
    end
end

-- Negative Space: complementary accents on the two faces, at opposite ends of each piece.
function SHARED.negative(E, plan)
    local ct, A, B, p, adj = plan.ct, plan.A, plan.B, plan.p, plan.adj
    local va, vb = faces(ct, A, B)
    local th = min(adj.thickness, vb - va)
    local acc = min(adj.accent, floor((p[2] - p[1]) / 2))
    if th < 1 or acc < 1 then return end
    local along = ct.axis == "y"
    put(E, ct.key, ct.owner, "accent", rectUV(ct.axis, p[1], p[1] + acc, va, va + th), tintAt(ct, E.art, 0.25), along)
    put(E, ct.key, ct.owner, "accent", rectUV(ct.axis, p[2] - acc, p[2], vb - th, vb), tintAt(ct, E.art, 0.75), along)
end

-- ------------------------------------------------------------------------------------
-- Touching pairs (gap 0). The faces have no room for art, so each style speaks in the
-- side reserves where the shared boundary meets the exterior outline:
--   Continuation: side runs pass straight across, no caps; OKLCH blends them.
--   Seam: the same, plus a tick (two for borders = 2) across the side reserve.
--   Standalone: each body's run stops short of the junction and keeps its corner cap.
--   Negative: the complementary form, one body articulated at each span end.
-- A touching pair that Relate rejected articulates in every style.

local SPAN_SIDE = { y = { "left", "right" }, x = { "top", "bottom" } }
local SPAN_FIELD = { y = { "l", "r" }, x = { "t", "b" } }

-- Records joint j for a run end, merging so an articulated end wins over a passing one.
local function joint(E, id, side, at, tag, j)
    local k = id .. ":" .. side .. ":" .. at .. ":" .. tag
    local old = E.joints[k]
    if old and (old.pull > 0 or j.pull == 0 and not j.through) then return end
    E.joints[k] = j
end

-- Seam ticks at one span end: across the side reserve, outward from the span. on lists
-- the bodies whose side edge sits at the end; one body means a step (T node).
local function ticks(E, ct, A, B, e, at, J, on, th)
    local side = SPAN_SIDE[ct.axis][e]
    local d = huge
    for _, X in ipairs(on) do
        d = min(d, Junction.EdgeOn(X, side) and usedDepth(E.space, X, side) or 0)
    end
    if d < 1 or d == huge then return end
    local rows
    local double = (E.art.borders or 1) >= 2
    if #on == 2 then
        local c = J - floor((th + 1) / 2)
        rows = double and { J - 1 - th, J + 1 } or { c }
    elseif on[1] == B then
        rows = double and { J + th, J + 2 * th + 1 } or { J + th }
    else
        rows = double and { J - 2 * th, J - 3 * th - 1 } or { J - 2 * th }
    end
    local u0, u1 = at - d, at
    if e == 2 then u0, u1 = at, at + d end
    local tint = tintAt(ct, E.art, 0.5)
    for _, v in ipairs(rows) do
        put(E, ct.key, ct.owner, "seam", rectUV(ct.axis, u0, u1, v, v + th), tint, ct.axis == "y")
    end
end

local function touching(E, style)
    local rel, art = E.rel, E.art
    local th = max(1, art.thickness or 1)
    local kept = {}
    for _, ct in ipairs(rel.contacts) do kept[ct.key] = ct end
    local classOf = {}
    for _, s in ipairs(rel.segments) do
        classOf[s.comp .. ":" .. s.side .. ":" .. s.u0 .. ":0"] = s.class
        classOf[s.comp .. ":" .. s.side .. ":" .. s.u1 .. ":1"] = s.class
    end
    for _, c in ipairs(rel.candidates) do
        local A, B = rel.byId[c.a], rel.byId[c.b]
        if c.gap == 0 and A and B and c.span.u1 > c.span.u0 then
            local key = (c.a < c.b and c.a .. "|" .. c.b or c.b .. "|" .. c.a) .. ":" .. c.axis
            local ct = kept[key]
            local pass = ct and (style == "continuation" or style == "seam")
            local blend
            if pass and art.color == "oklch" then
                local first, second = colorPair(ct, art)
                blend = { first = first, second = second }
            end
            local J = c.axis == "y" and A.rect.b or A.rect.r
            local facing = Junction.FACING[c.axis]
            for e, at in ipairs({ c.span.u0, c.span.u1 }) do
                local side, field = SPAN_SIDE[c.axis][e], SPAN_FIELD[c.axis][e]
                local on = {}
                for _, X in ipairs({ A, B }) do
                    if X.rect[field] == at then on[#on + 1] = X end
                end
                for _, X in ipairs(on) do
                    -- A's side run ends at J, B's starts there.
                    local tag = X == A and 1 or 0
                    local j
                    if pass or (style == "negative" and ct and (e == 1) ~= (X == A)) then
                        j = { square = false, cap = false, pull = 0, through = pass,
                              blend = blend and { first = blend.first, second = blend.second, self = X.id } }
                    else
                        j = { square = false, cap = true, pull = #on == 2 and 1 or th + 1 }
                    end
                    joint(E, X.id, side, J, tag, j)
                end
                -- At a step, the longer body's facing run turns there; it blends too.
                if #on == 1 and blend then
                    local Y = on[1] == A and B or A
                    local yside = Y == A and facing[1] or facing[2]
                    joint(E, Y.id, yside, at, e == 1 and 1 or 0,
                        { square = false, cap = false, pull = 0, blend = { first = blend.first, second = blend.second, self = Y.id } })
                end
                if pass and style == "seam" and #on > 0 then
                    local drawn = true
                    for _, X in ipairs(on) do
                        if classOf[X.id .. ":" .. side .. ":" .. J .. ":" .. (X == A and 1 or 0)] ~= "exterior" then drawn = false end
                    end
                    if drawn then ticks(E, ct, A, B, e, at, J, on, th) end
                end
            end
        end
    end
end

-- ------------------------------------------------------------------------------------
-- One pass for every style.

local function draw(style, rel, space, art, opts)
    local E = emitter(rel, space, art, opts)
    local modes, plans = {}, {}
    for i, ct in ipairs(rel.contacts) do
        local A, B = rel.byId[ct.a], rel.byId[ct.b]
        local short = min(Junction.Short(A.rect), Junction.Short(B.rect))
        local va, vb = faces(ct, A, B)
        for _, p in ipairs(ct.pieces) do
            local mode = "exterior"
            if style ~= "standalone" and (ct.class == "attached" or style == "negative") then
                local gapRect = rectUV(ct.axis, p[1], p[2], va, vb)
                local run = Junction.FreeRun(gapRect, { E.excl }, nil, ct.axis == "y")
                local level, adj = Junction.Degrade({ u0 = p[1], u1 = p[2] }, A, { depth = ct.gap, run = run, short = short }, art)
                E.levels[ct.key .. ":" .. p[1]] = level
                if level <= 5 then
                    mode = "shared"
                    plans[#plans + 1] = { ct = ct, A = A, B = B, p = p, adj = adj, gapRect = gapRect }
                elseif level == 7 then
                    mode = "none"
                end
            end
            modes[i .. ":" .. p[1]] = mode
        end
    end

    if art.fill and (style == "continuation" or style == "seam") then
        for _, plan in ipairs(plans) do
            if plan.ct.class == "attached" and plan.ct.gap > 0 then
                put(E, plan.ct.key, plan.ct.owner, "fill", plan.gapRect, tintAt(plan.ct, art, 0.5), plan.ct.axis == "y")
            end
        end
    end
    local shared = SHARED[style]
    if shared then
        for _, plan in ipairs(plans) do shared(E, plan) end
    end
    touching(E, style)

    exteriors(E, function(s)
        if s.class == "quiet" then return false end
        if s.class == "exterior" or style == "standalone" then return true end
        return modes[s.contact .. ":" .. s.u0] == "exterior"
    end)
    return E.list, E.levels
end

-- ------------------------------------------------------------------------------------
-- The styles. Each takes (related, space, art, opts) and returns (list, levels).
-- opts.host puts every item on one host (a collective overlay).

function Styles.Continuation(rel, space, art, opts) return draw("continuation", rel, space or {}, art or {}, opts or {}) end
function Styles.Seam(rel, space, art, opts) return draw("seam", rel, space or {}, art or {}, opts or {}) end
function Styles.Negative(rel, space, art, opts) return draw("negative", rel, space or {}, art or {}, opts or {}) end
function Styles.Standalone(rel, space, art, opts) return draw("standalone", rel, space or {}, art or {}, opts or {}) end

Styles.BY_NAME = {
    continuation = Styles.Continuation,
    seam = Styles.Seam,
    negative = Styles.Negative,
    standalone = Styles.Standalone,
}

-- The style by its profile name. An unknown name is an error, never another style.
function Styles.Run(name, rel, space, art, opts)
    local fn = Styles.BY_NAME[name]
    if not fn then error("PenUltimate UI: unknown junction style " .. tostring(name), 2) end
    return fn(rel, space, art, opts)
end
