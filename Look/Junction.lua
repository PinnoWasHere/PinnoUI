-- The junction model: Resolve measures facing geometry, Relate applies groups, policy and
-- obstruction, Degrade picks a detail level. Pure Lua 5.1, no client calls, no drawing.
-- Rects are { l, t, r, b } in whole physical pixels, y down, half-open.

local _, ns = ...
if not ns.ready then return end

local Junction = {}
ns.Junction = Junction

local floor, min, max, huge = math.floor, math.min, math.max, math.huge
local sort = table.sort

Junction.SIDES = { "top", "bottom", "left", "right" }

-- The edge field and the long-axis fields of each side.
local EDGE = { top = "t", bottom = "b", left = "l", right = "r" }
local ALONG = { top = { "l", "r" }, bottom = { "l", "r" }, left = { "t", "b" }, right = { "t", "b" } }

-- ------------------------------------------------------------------------------------
-- Rect and interval helpers.

local function finite(v)
    return type(v) == "number" and v == v and v ~= huge and v ~= -huge
end

-- A rect with four finite edges and a positive size.
function Junction.Readable(r)
    if type(r) ~= "table" then return false end
    if not (finite(r.l) and finite(r.t) and finite(r.r) and finite(r.b)) then return false end
    return r.r > r.l and r.b > r.t
end

function Junction.Overlaps(a, b)
    return a.l < b.r and b.l < a.r and a.t < b.b and b.t < a.b
end

function Junction.Width(r) return r.r - r.l end
function Junction.Height(r) return r.b - r.t end
function Junction.Area(r) return (r.r - r.l) * (r.b - r.t) end
function Junction.Short(r) return min(r.r - r.l, r.b - r.t) end

function Junction.Union(a, b)
    return { l = min(a.l, b.l), t = min(a.t, b.t), r = max(a.r, b.r), b = max(a.b, b.b) }
end

-- Intervals { u0, u1 } with [c0, c1) taken out, in order.
function Junction.Subtract(pieces, c0, c1)
    local out = {}
    for _, p in ipairs(pieces) do
        if c1 <= p[1] or c0 >= p[2] then
            out[#out + 1] = { p[1], p[2] }
        else
            if c0 > p[1] then out[#out + 1] = { p[1], c0 } end
            if c1 < p[2] then out[#out + 1] = { c1, p[2] } end
        end
    end
    return out
end

-- The longest interval in a list, 0 for none.
function Junction.Longest(pieces)
    local n = 0
    for _, p in ipairs(pieces) do n = max(n, p[2] - p[1]) end
    return n
end

-- The parts of rect clear of every rect in lists (a list of rect lists). A blocker takes
-- out its whole span along one axis: x when alongX is true, y when false, else the
-- rect's long axis. skip is one rect left out by identity.
function Junction.CutRect(rect, lists, skip, alongX)
    local wide = alongX
    if wide == nil then wide = rect.r - rect.l >= rect.b - rect.t end
    local lo, hi = wide and "l" or "t", wide and "r" or "b"
    local pieces = { { rect[lo], rect[hi] } }
    for _, list in ipairs(lists) do
        for _, b in ipairs(list) do
            if b ~= skip and Junction.Overlaps(rect, b) then
                pieces = Junction.Subtract(pieces, b[lo], b[hi])
                if #pieces == 0 then return {} end
            end
        end
    end
    local out = {}
    for _, p in ipairs(pieces) do
        if wide then
            out[#out + 1] = { l = p[1], t = rect.t, r = p[2], b = rect.b }
        else
            out[#out + 1] = { l = rect.l, t = p[1], r = rect.r, b = p[2] }
        end
    end
    return out
end

-- The longest run of rect along one axis clear of every rect in lists.
function Junction.FreeRun(rect, lists, skip, alongX)
    local lo, hi = alongX and "l" or "t", alongX and "r" or "b"
    if rect.r <= rect.l or rect.b <= rect.t then return 0 end
    local pieces = { { rect[lo], rect[hi] } }
    for _, list in ipairs(lists) do
        for _, b in ipairs(list) do
            if b ~= skip and Junction.Overlaps(rect, b) then pieces = Junction.Subtract(pieces, b[lo], b[hi]) end
        end
    end
    return Junction.Longest(pieces)
end

-- A component's reserve on one side: a number for every side, or { l, t, r, b }.
function Junction.Reserve(comp, side)
    local r = comp.reserve
    if type(r) == "table" then return r[EDGE[side]] or 0 end
    return r or 0
end

-- Whether a component's side may carry art.
function Junction.EdgeOn(comp, side)
    return not (type(comp.edges) == "table" and comp.edges[side] == false)
end

-- A side's span along its long axis.
function Junction.EdgeSpan(rect, side)
    local f = ALONG[side]
    return rect[f[1]], rect[f[2]]
end

-- ------------------------------------------------------------------------------------
-- Resolve: every facing pair, whatever the gap.

local function byId(x, y) return x.id < y.id end

-- One end of a candidate's span. ea and eb are each body's edge there; at is the span end.
local function node(index, at, ea, eb, a, b, startEnd)
    local step = ea > eb and ea - eb or eb - ea
    local long
    if step > 0 then
        if startEnd then long = ea < eb and a or b else long = ea > eb and a or b end
    end
    return { cand = index, at = at, kind = step == 0 and "L" or "T", turn = step == 0 and "convex" or "concave",
             step = step, long = long }
end

-- comps: { id, rect, ... } with readable rects. Returns { comps, byId, candidates, nodes }.
function Junction.Resolve(comps)
    local list, index = {}, {}
    for i = 1, #comps do
        local c = comps[i]
        local copy = {}
        for k, v in pairs(c) do copy[k] = v end
        copy.rect = { l = c.rect.l, t = c.rect.t, r = c.rect.r, b = c.rect.b }
        list[#list + 1] = copy
    end
    sort(list, byId)
    for _, c in ipairs(list) do index[c.id] = c end

    local candidates, nodes = {}, {}
    for i = 1, #list do
        local A = list[i]
        local ra = A.rect
        for j = i + 1, #list do
            local B = list[j]
            local rb = B.rect
            local gx = max(ra.l, rb.l) - min(ra.r, rb.r)
            local gy = max(ra.t, rb.t) - min(ra.b, rb.b)
            local axis
            if gx < 0 and gy >= 0 then
                axis = "y"
            elseif gy < 0 and gx >= 0 then
                axis = "x"
            elseif gx < 0 and gy < 0 then
                axis = gy >= gx and "y" or "x"
            end
            if axis then
                local a, b = A, B
                if axis == "y" then
                    if rb.t < ra.t or (rb.t == ra.t and rb.b < ra.b) then a, b = B, A end
                else
                    if rb.l < ra.l or (rb.l == ra.l and rb.r < ra.r) then a, b = B, A end
                end
                local p, q = a.rect, b.rect
                local cand = { a = a.id, b = b.id, axis = axis }
                local s0, s1
                if axis == "y" then
                    cand.gap, s0, s1, cand.offset = gy, max(p.l, q.l), min(p.r, q.r), q.l - p.l
                else
                    cand.gap, s0, s1, cand.offset = gx, max(p.t, q.t), min(p.b, q.b), q.t - p.t
                end
                cand.span = { u0 = s0, u1 = s1 }
                local n = #candidates + 1
                local lo, hi = axis == "y" and "l" or "t", axis == "y" and "r" or "b"
                cand.nodes = {
                    node(n, s0, p[lo], q[lo], a.id, b.id, true),
                    node(n, s1, p[hi], q[hi], a.id, b.id, false),
                }
                candidates[n] = cand
                nodes[#nodes + 1] = cand.nodes[1]
                nodes[#nodes + 1] = cand.nodes[2]
            end
        end
    end
    return { comps = list, byId = index, candidates = candidates, nodes = nodes }
end

-- ------------------------------------------------------------------------------------
-- Relate: groups, participation, obstruction, class, corners and ownership.

local FACING = { y = { "bottom", "top" }, x = { "right", "left" } }
Junction.FACING = FACING

-- Rank position of a component's role; roles not listed rank as accessories.
local function rankOf(rank, role)
    local acc
    for i, r in ipairs(rank) do
        if r == role then return i end
        if r == "accessory" then acc = i end
    end
    return acc or (#rank + 1)
end

-- Whether A outranks B: rank, then larger area, then id. Size of art never ranks.
function Junction.Outranks(rank, A, B)
    local ra, rb = rankOf(rank, A.role), rankOf(rank, B.role)
    if ra ~= rb then return ra < rb end
    local aa, ab = Junction.Area(A.rect), Junction.Area(B.rect)
    if aa ~= ab then return aa > ab end
    return A.id < B.id
end

-- The largest gap that still relates two components.
function Junction.MaxGap(A, B, mg)
    mg = mg or {}
    local short = min(Junction.Short(A.rect), Junction.Short(B.rect))
    local rel = floor((mg.rel or 0) * short + 0.5)
    if mg.mode == "fixed" then return mg.px or 0 end
    if mg.mode == "relative" then return rel end
    return min(mg.px or 0, rel)
end

-- The open corridor between a candidate's facing edges over its span.
local function corridor(c, A, B)
    local p, q = A.rect, B.rect
    if c.axis == "y" then
        return { l = c.span.u0, r = c.span.u1, t = p.b, b = q.t }
    end
    return { l = p.r, r = q.l, t = c.span.u0, b = c.span.u1 }
end

local function reject(list, c, reason)
    list[#list + 1] = { a = c.a, b = c.b, axis = c.axis, gap = c.gap, reason = reason }
end

-- Runs of one side, cut into classed segments by the contacts' pieces.
local function sideSegments(comp, side, claims, quiet)
    local u0, u1 = Junction.EdgeSpan(comp.rect, side)
    if not Junction.EdgeOn(comp, side) or quiet then
        return { { comp = comp.id, side = side, u0 = u0, u1 = u1, class = "quiet" } }
    end
    local marks = {}
    for _, cl in ipairs(claims or {}) do marks[#marks + 1] = cl end
    sort(marks, function(x, y) return x.u0 < y.u0 end)
    local out, at = {}, u0
    for _, m in ipairs(marks) do
        if m.u0 > at then out[#out + 1] = { comp = comp.id, side = side, u0 = at, u1 = m.u0, class = "exterior" } end
        out[#out + 1] = { comp = comp.id, side = side, u0 = m.u0, u1 = m.u1, class = m.class, contact = m.contact }
        at = m.u1
    end
    if at < u1 then out[#out + 1] = { comp = comp.id, side = side, u0 = at, u1 = u1, class = "exterior" } end
    return out
end

-- res: Resolve's output. cfg: groups, participate, standalone, decorate, rank, maxGap,
-- minSpan, cornerClear, quiet ({ [id] = { [side] = true } }). Returns the related model.
function Junction.Relate(res, cfg)
    cfg = cfg or {}
    local groups, part = cfg.groups or {}, cfg.participate or {}
    local alone, deco, quiet = cfg.standalone or {}, cfg.decorate or {}, cfg.quiet or {}
    local rank = cfg.rank or {}
    local minSpan, cornerClear = cfg.minSpan or 1, cfg.cornerClear or 0
    local comps, index = res.comps, res.byId
    local contacts, rejections = {}, {}

    for _, c in ipairs(res.candidates) do
        local A, B = index[c.a], index[c.b]
        local ga, gb = groups[c.a], groups[c.b]
        local why
        if A.unreadable or B.unreadable then
            why = "unreadable"
        elseif not ga or ga ~= gb then
            why = "group"
        elseif part[c.a] == false or part[c.b] == false then
            why = "participation"
        elseif alone[c.a] or alone[c.b] or deco[c.a] == false or deco[c.b] == false then
            why = "opted-out"
        elseif c.gap < 0 then
            why = "overlap"
        end

        local pieces
        if not why then
            pieces = { { c.span.u0, c.span.u1 } }
            local lane = corridor(c, A, B)
            local lo, hi = c.axis == "y" and "l" or "t", c.axis == "y" and "r" or "b"
            for _, X in ipairs(comps) do
                if X ~= A and X ~= B and Junction.Overlaps(X.rect, lane) then
                    pieces = Junction.Subtract(pieces, X.rect[lo], X.rect[hi])
                end
            end
            if #pieces == 0 then
                why = "obstructed"
            else
                local kept = {}
                for _, p in ipairs(pieces) do
                    if p[2] - p[1] >= minSpan then kept[#kept + 1] = p end
                end
                pieces = kept
                if #pieces == 0 then why = "short-span" end
            end
        end

        if not why and cornerClear > 0 then
            for _, n in ipairs(c.nodes) do
                if n.kind == "T" and n.step < cornerClear then why = "corner" end
            end
        end

        local class
        if not why then
            local sa, sb = FACING[c.axis][1], FACING[c.axis][2]
            if c.gap <= Junction.Reserve(A, sa) + Junction.Reserve(B, sb) then
                class = "attached"
            elseif c.gap <= Junction.MaxGap(A, B, cfg.maxGap) then
                class = "gapped"
            else
                why = "far"
            end
        end

        local owner, yielder
        if not why then
            local sa, sb = FACING[c.axis][1], FACING[c.axis][2]
            local first, second = A, B
            if Junction.Outranks(rank, B, A) then first, second = B, A end
            local function side(X) return X == A and sa or sb end
            if Junction.EdgeOn(first, side(first)) then
                owner, yielder = first, second
            elseif Junction.EdgeOn(second, side(second)) then
                owner, yielder = second, first
            else
                why = "opted-out"
            end
            if owner then
                contacts[#contacts + 1] = {
                    a = c.a, b = c.b, axis = c.axis, gap = c.gap, span = { u0 = c.span.u0, u1 = c.span.u1 },
                    pieces = pieces, class = class, owner = owner.id, yielder = yielder.id,
                    ranked = first.id, ownerSide = side(owner), yielderSide = side(yielder),
                    key = (c.a < c.b and c.a .. "|" .. c.b or c.b .. "|" .. c.a) .. ":" .. c.axis,
                    nodes = c.nodes,
                }
            end
        end
        if why then reject(rejections, c, why) end
    end

    -- Two contacts claiming one edge run means two bodies overlap: both turn standalone.
    local claims, bad = {}, {}
    for i, ct in ipairs(contacts) do
        for _, end_ in ipairs({ { ct.a, FACING[ct.axis][1] }, { ct.b, FACING[ct.axis][2] } }) do
            local k = end_[1] .. ":" .. end_[2]
            claims[k] = claims[k] or {}
            for _, p in ipairs(ct.pieces) do
                for _, other in ipairs(claims[k]) do
                    if other.i ~= i and p[1] < other.u1 and other.u0 < p[2] then bad[i], bad[other.i] = true, true end
                end
                claims[k][#claims[k] + 1] = { i = i, u0 = p[1], u1 = p[2] }
            end
        end
    end
    local kept = {}
    for i, ct in ipairs(contacts) do
        if bad[i] then reject(rejections, ct, "overlap") else kept[#kept + 1] = ct end
    end
    contacts = kept

    -- Segments: the owner keeps shared, the yielder's run is yielded, the rest exterior.
    local runs = {}
    for i, ct in ipairs(contacts) do
        for _, who in ipairs({ ct.owner, ct.yielder }) do
            local side = who == ct.owner and ct.ownerSide or ct.yielderSide
            local class = ct.class == "gapped" and "gapped" or (who == ct.owner and "shared" or "yielded")
            local k = who .. ":" .. side
            runs[k] = runs[k] or {}
            for _, p in ipairs(ct.pieces) do
                runs[k][#runs[k] + 1] = { u0 = p[1], u1 = p[2], class = class, contact = i }
            end
        end
    end
    local segments = {}
    for _, comp in ipairs(comps) do
        local q = quiet[comp.id] or {}
        for _, side in ipairs(Junction.SIDES) do
            local all = deco[comp.id] == false or q[side]
            for _, s in ipairs(sideSegments(comp, side, runs[comp.id .. ":" .. side], all)) do
                segments[#segments + 1] = s
            end
        end
    end

    -- Drawing priority: rank, then area, then id.
    local order = {}
    for _, comp in ipairs(comps) do order[#order + 1] = comp end
    sort(order, function(x, y) return Junction.Outranks(rank, x, y) end)
    for i, comp in ipairs(order) do order[i] = comp.id end

    return { comps = comps, byId = index, candidates = res.candidates, nodes = res.nodes,
             contacts = contacts, rejections = rejections, segments = segments, order = order }
end

-- ------------------------------------------------------------------------------------
-- Degrade: the detail level of one segment, from measured pixels only.

-- seg { u0, u1 }; comp { rect } (or space.short); space { depth, run, short }; params
-- holds the ladder and the art sizes. Returns the level 0-7 and the adjusted sizes.
function Junction.Degrade(seg, comp, space, params)
    local len = seg.u1 - seg.u0
    local short = space.short or Junction.Short(comp.rect)
    local depth = space.depth or 0
    local run = space.run or len
    local ladder = params.ladder or {}
    local level = 7
    for k = 1, min(#ladder, 7) do
        local R = ladder[k]
        if len >= R.len and short >= R.short and depth >= R.depth and run >= R.run then
            level = k - 1
            break
        end
    end
    local thick = max(1, min(params.thickness or 1, depth))
    if level >= 5 then thick = 1 end
    local accent = params.accent or 0
    if level >= 1 then accent = max(params.accentMin or 0, min(accent, floor(len / 4))) end
    accent = min(accent, floor(len / 2))
    return level, {
        level = level,
        thickness = thick,
        accent = accent,
        accentThickness = max(thick, min(params.accentThickness or thick, depth)),
        echo = level <= 1,
        caps = level <= 2,
        glow = level <= 3,
        bridge = level <= 5,
        standalone = level == 6,
        none = level == 7,
    }
end
