-- Construction accents: the approved corner art of Study 003 (a unit stack) and Study
-- 004-H (a party member), with 004-F B's unfolding reveal. Pure geometry, no drawing. The
-- output is a draw list for Render.Execute. Experimental, Lab only, owner approval of the
-- native values pending (docs/archive/look.md).
--
-- Every stroke sits one pixel outside the bodies it frames. Rects are { l, t, r, b } in
-- whole pixels, y down.

local _, ns = ...
if not ns.ready then return end

local Construct = {}
ns.Construct = Construct

local floor, max, min = math.floor, math.max, math.min

local function round(n) return floor(n + 0.5) end

-- == A filled shape ==

-- How far the way from a over b to c turns right (y down): above 0 at a corner that bulges out of a clockwise shape.
local function turn(a, b, c) return (b[1] - a[1]) * (c[2] - b[2]) - (b[2] - a[2]) * (c[1] - b[1]) end

-- Points and lines this near each other, in px, may touch once rounded.
local NEAR = 1e-6

-- Whether the triangle at point i of pts lies in the shape: it bulges, and no other point is in it. notches: the points where the whole
-- shape does not bulge. A triangle with any point in it has one of those in it.
local function clear(pts, i, notches)
    local n = #pts
    local a, b, c = pts[(i - 2) % n + 1], pts[i], pts[i % n + 1]
    if turn(a, b, c) <= 1e-9 then return false end
    local ax, ay, bx, by, cx, cy = a[1], a[2], b[1], b[2], c[1], c[2]
    local x0, x1, y0, y1 = min(ax, bx, cx) - NEAR, max(ax, bx, cx) + NEAR, min(ay, by, cy) - NEAR, max(ay, by, cy) + NEAR
    for i = 1, #notches do
        local p = notches[i]
        local x = p[1]
        if x > x0 and x < x1 then
            local y = p[2]
            if y > y0 and y < y1 and p ~= a and p ~= b and p ~= c and turn(a, b, p) >= 0 and turn(b, c, p) >= 0 and turn(c, a, p) >= 0 then
                return false
            end
        end
    end
    return true
end

-- Point q moved on along its side from p, until the side from q to r has moved lap px out, or two of them where the two sides nearly meet.
local function beyond(p, q, r, lap)
    local dx, dy, ex, ey = q[1] - p[1], q[2] - p[2], r[1] - q[1], r[2] - q[2]
    local long, side = math.sqrt(dx * dx + dy * dy), math.sqrt(ex * ex + ey * ey)
    if long < 1e-6 or side < 1e-6 then return q end
    local k = min(lap * side / max(math.abs(dx * ey - dy * ex), 1e-6), 2 * lap / long)
    return { q[1] + dx * k, q[2] + dy * k }
end

-- Cuts polygon pts (clockwise, y down, no side across another) into parts of four corners, in Render.Quad's order, a triangle with its last
-- corner twice. None leaves the shape, however deep its notches. lap: the px each reaches over the next one.
function Construct.Cuts(pts, lap)
    local run, notches, out = {}, {}, {}
    for i, p in ipairs(pts) do
        run[i] = p
        if turn(pts[(i - 2) % #pts + 1], p, pts[i % #pts + 1]) <= 1e-9 then notches[#notches + 1] = p end
    end
    local at = 1
    while #run >= 3 do
        local n, i = #run, nil
        for k = 0, n - 1 do
            local j = (at + k - 1) % n + 1
            if clear(run, j, notches) then i = j break end
        end

        -- What is left has no area.

        if not i then break end
        local a, b, c = run[(i - 2) % n + 1], run[i], run[i % n + 1]
        local d
        table.remove(run, i)
        at = i > #run and 1 or i

        -- The next corner goes with it where the two make a part that bulges all round.

        if #run >= 3 and clear(run, at, notches) then
            local e = run[at % #run + 1]
            if turn(b, c, e) > 0 and turn(c, e, a) > 0 and turn(e, a, b) > 0 then
                d = e
                table.remove(run, at)
                if at > #run then at = 1 end
            end
        end
        local last = d or c
        if #run >= 3 and lap > 0 then
            local from = d and c or b
            a, last = beyond(b, a, last, lap), beyond(from, last, a, lap)
        end
        out[#out + 1] = d and { a, b, last, c } or { a, b, last, last }
    end
    return out
end

-- Concentration falloff: the far end of a run keeps 1 - FALL x concentration of the
-- corner's brightness.
Construct.FALL = 0.65

Construct.DEFAULTS = {
    length = 45,
    secondary = 0.82,
    quiet = 0.4,
    concentration = 0,
    primary = "left",
    weight = 1,
    weight2 = 1,
}

local function art(a)
    local out = {}
    for k, v in pairs(Construct.DEFAULTS) do out[k] = v end
    for k, v in pairs(a or {}) do out[k] = v end
    return out
end

-- A list builder: items share host; tint is the default, an item may name its own.
-- Keys are prefix:n.
local function builder(host, prefix, tint)
    local list, n = {}, 0
    local function add(x, y, w, h, alpha, grad, own)
        if w <= 0 or h <= 0 then return end
        n = n + 1
        list[#list + 1] = { key = prefix .. ":" .. n, host = host, role = "accent", layer = "ARTWORK", sub = 3,
                            x = x, y = y, w = w, h = h, alpha = alpha, grad = grad, tint = own or tint }
    end
    return list, add
end

-- Brightness at the two ends of a run, corner end first, as a gradient. A run from the
-- corner toward lower x or y gets its ends swapped, since gradients go min to max.
local function grad(orient, c, cornerAtMin)
    if not c or c <= 0 then return nil end
    local far = 1 - Construct.FALL * min(c, 1)
    if cornerAtMin then return { orient, 1, far } end
    return { orient, far, 1 }
end

-- An L-shaped accent of thickness t outside a body. side "left" puts the leg in the t
-- columns left of edgeX, "right" in the t columns from edgeX. The leg runs from row v to
-- the foot, which lies in the t rows above footY (at "top") or from footY (at "bottom"),
-- and runs len pixels from edgeX into the body's span. The leg owns the corner square,
-- so thick segments meet without overlap or gap. c is the concentration.
local function corner(add, side, edgeX, v, at, footY, len, t, alpha, c, tint)
    local x0 = side == "left" and edgeX - t or edgeX
    local f0 = at == "top" and footY - t or footY
    local top, bot = min(v, f0), max(v, f0 + t - 1)
    add(x0, top, t, bot - top + 1, alpha, grad("VERTICAL", c, at == "top"), tint)
    if side == "left" then
        add(edgeX, f0, len, t, alpha, grad("HORIZONTAL", c, true), tint)
    else
        add(edgeX - len, f0, len, t, alpha, grad("HORIZONTAL", c, false), tint)
    end
end

-- An interior Continuation corner of weight t inside body B on a side, at its "top" or
-- "bottom": whole-pixel filled rectangles, the leg leg px down (or up) the side's edge columns
-- and the foot len px along the edge rows, both counted from the body's corner. The two meet in the corner's t x t square, drawn by
-- the leg only.
local function inside(add, side, B, at, leg, len, t, alpha)
    t, leg, len = max(1, t), max(t, leg), max(t, len)
    local x0 = side == "left" and B.l or B.r - t
    local y0 = at == "top" and B.t or B.b - leg
    add(x0, y0, t, leg, alpha)
    local fy = at == "top" and B.t or B.b - t
    if side == "left" then add(B.l + t, fy, len - t, t, alpha) else add(B.r - len, fy, len - t, t, alpha) end
end

-- The other side.
local function other(side) return side == "left" and "right" or "left" end

-- A body's edge column on a side: its left edge, or its right edge.
local function edge(B, side) return side == "left" and B.l or B.r end

-- Study 003 on a unit stack: health, power and an optional cast, each { l, t, r, b }.
-- A primary accent rises from the health's middle on one side and runs along its top; the
-- other side's accent falls from the middle to the power's foot and runs back. Quiet
-- strokes mark the health's foot and the cast's head.
-- Player and target working default (ledger 1.9e): 4/3 exterior, a 2 px middle stroke at
-- 100% and 80% of the primary reach, a 3 px health-to-power gap. length is in 003 study units
-- (65 on a 280 px reference); callers scale it to the frame's width. Reach stays adjustable.
Construct.UNIT_STACK = { weight = 4, farWeight = 3, length = 65, gap = 3,
    support = { weight = 2, alpha = 1, reach = 0.8 } }

-- Party working default (ledger 1.9f): 3/2 exterior, the player/target middle stroke (2 px,
-- 100%, 80% reach) and a 3 px gap. 4/3 stays a supported heavier choice. length in 004-H
-- study units (45 on a 240 px reference).
Construct.UNIT_PARTY = { weight = 3, weight2 = 2, length = 45, gap = 3,
    support = { weight = 2, alpha = 1, reach = 0.8 } }

-- art.farWeight (px) sets the far, secondary exterior corner apart from the primary's.
function Construct.Stack(host, rects, a)
    a = art(a)
    local H, P, C = rects.health, rects.power, rects.cast
    local list, add = builder(host, host .. ":stack", a.tint)
    if not H then return list end
    local mid = H.t + floor((H.b - H.t) / 2)
    local foot = (P or H).b
    local L, c, w, w2 = a.length, a.concentration, a.weight, a.weight2
    local near = a.primary == "right" and "right" or "left"
    local far = other(near)
    corner(add, near, edge(H, near), mid, "top", H.t, L, w, 1, c)
    corner(add, far, edge(H, far), mid + 1, "bottom", foot, L, a.farWeight or w, 1, c)

    -- Quiet strokes at the secondary weight: 60% of the length on the near side, 90% on
    -- the far side. Each stays inside its gap, leaving a pixel clear of the next body.
    -- art.support { weight, alpha, reach } overrides their thickness, opacity and the near
    -- stroke's share of L.

    local q, ql, qf = a.quiet, round(L * 0.6), round(L * 0.9)
    if a.support then
        q, w2 = a.support.alpha or q, a.support.weight or w2
        if a.support.reach then ql = round(L * a.support.reach) end
    end
    local function run(sd, len) return sd == "left" and H.l - 1 or H.r - len + 1 end
    if P and P.t - H.b >= 2 then add(run(near, ql), H.b, ql, min(w2, P.t - H.b - 1), q) end
    if C and P and C.t - P.b >= 2 then
        local th = min(w2, C.t - P.b - 1)
        add(run(near, ql), C.t - th, ql, th, q)
        add(run(far, qf), C.t - th, qf, th, q)
    end
    return list
end

-- The foot of a member's responsive accent: below the power at rest, below the cast at
-- full reveal. amount 0..1 moves it between them.
function Construct.Foot(rects, amount)
    local H, P, C = rects.health, rects.power, rects.cast
    local rest = (P or H).b
    if not C then return rest end
    local full = max(rest, C.b)
    return rest + round((full - rest) * max(0, min(amount or 1, 1)))
end

-- The cast's visible rows at a reveal: from its top down to the moving foot.
function Construct.CastVisible(rects, amount)
    local C = rects.cast
    if not C then return 0 end
    return max(0, min(C.b - C.t, Construct.Foot(rects, amount) - C.t))
end

-- The supporting stroke (look.md `support`, Study 003-C): sw px thick and len long, flush under
-- the health H on side ("left" or "right"), a pixel clear of the power P. Nil when the gap
-- cannot hold it. Member, Aligned and the player's signature (Player.DrawList) draw it.
function Construct.Support(H, P, side, len, sw)
    if not P or len <= 0 or sw > P.t - H.b - 1 then return nil end
    return { x = side == "left" and H.l or H.r - len, y = H.b, w = len, h = sw }
end

-- Study 004-H Balanced Cadence on one party member. The primary side carries the strong
-- responsive junction, from the health's lower body down to the foot; the other side has
-- a quiet upper corner, a segmented side and a complementary lower edge at the secondary
-- intensity, colored by a.tint2 when set. reveal (0..1) unfolds the responsive accent
-- around a cast.
function Construct.Member(host, rects, a, reveal)
    a = art(a)
    local H, P = rects.health, rects.power
    local list, add = builder(host, host .. ":member", a.tint)
    if not H then return list end
    local h = H.b - H.t
    local L, c, s, w, w2 = a.length, a.concentration, a.secondary, a.weight, a.weight2
    local sl = round(L * 0.8)
    local ps = a.primary == "right" and "right" or "left"
    local ss = other(ps)
    local foot = Construct.Foot(rects, reveal or 0)
    local base = (P or H).b

    corner(add, ps, edge(H, ps), H.t + round(h * 0.6), "bottom", foot, L, w, 1, c)
    local t2 = a.tint2
    corner(add, ss, edge(H, ss), H.t + round(h * 0.4), "top", H.t, sl, w2, s, c, t2)
    local segTop, segBot = H.t + round(h * 0.6), H.b - 1
    local sx = ss == "left" and H.l - w2 or H.r
    if segBot > segTop then add(sx, segTop, w2, segBot - segTop, s * 0.8, nil, t2) end
    if P then corner(add, ss, edge(H, ss), P.t, "bottom", base, sl, w2, s, c, t2) end

    -- Optional inter-bar supporting stroke, art.support { weight, alpha, length or reach (share
    -- of L) }: flush
    -- under the health on the primary side, joined to the primary leg, a pixel clear of
    -- the power. Not drawn when the gap cannot hold it.

    local sup = a.support
    if sup and P then
        local r = Construct.Support(H, P, ps, sup.length or round(L * (sup.reach or 0.6)), sup.weight or 1)
        if r then add(r.x, r.y, r.w, r.h, sup.alpha or a.quiet, nil) end
    end
    return list
end

-- Study 007-C D1 Aligned Continuation on a raid tile: two corners on the same side with
-- equal horizontal reach. The primary rises V rows from the health's top and runs along
-- it; the secondary rises V rows from the stack's foot (power, else health) and runs under
-- it. L is round(width x reach), V round(health height x vertical). art: reach (0.6),
-- vertical (0.4), weight, weight2, secondary (opacity), relative (secondary length share,
-- 1), primary side, support { weight, alpha } (60% of L under the health, as in Member).
-- rects.outer (Study 007-G): the host's shell bounds. The two corners then sit flush
-- outside it, V measured from its top and bottom, L from its edge; the supporting stroke
-- stays on the real health and power boundary.
function Construct.Aligned(host, rects, a)
    a = art(a)
    local H, P, O = rects.health, rects.power, rects.outer
    local list, add = builder(host, host .. ":aligned", a.tint)
    if not H then return list end
    local w, h = H.r - H.l, H.b - H.t
    local L = round(w * (a.reach or 0.6))
    local V = round(h * (a.vertical or 0.4))
    local c, side = a.concentration, a.primary == "right" and "right" or "left"
    local B = O or H
    local top, foot = B.t, O and O.b or (P or H).b
    corner(add, side, edge(B, side), top + V - 1, "top", top, L, a.weight, 1, c)
    corner(add, side, edge(B, side), foot - V, "bottom", foot, round(L * (a.relative or 1)), a.weight2,
        a.secondary, c, a.tint2)
    local sup = a.support
    if sup and P then
        local r = Construct.Support(H, P, side, sup.length or round(L * 0.6), sup.weight or 1)
        if r then add(r.x, r.y, r.w, r.h, sup.alpha or a.quiet, nil) end
    end
    return list
end

-- == Study 008 Integrated Cadence (micro surfaces) ==

-- The three F1 paths of an n-px icon at main reach (0..1), local to the icon's top left,
-- each { alpha, pieces } with pieces in path order: { x, y, w, h, axis, dir }. axis is the
-- run's direction ("y" down a leg, "x" along a foot), dir +1 or -1. Formula from
-- F1-geometry.json: L = round(n x reach), V = round(n x 0.55),
-- F = min(n - 1, V + max(2, round(n x 0.18))), Q = round(L x 0.45). Primary 2 px rises L
-- from the bottom left corner and runs L along the bottom; secondary 1 px runs L along the
-- top to the right corner and falls V; foot 1 px falls from F to the bottom right and runs
-- Q back. The leg owns each corner square.
function Construct.MicroPaths(n, reach, a)
    a = a or {}
    local L = round(n * (reach or 0.65))
    local V = round(n * 0.55)
    local F = min(n - 1, V + max(2, round(n * 0.18)))
    local Q = round(L * 0.45)
    local w, w2, wf = a.weight or 2, a.weight2 or 1, a.footWeight or 1
    return {
        { alpha = 1, pieces = {
            { x = -w, y = n - L, w = w, h = L + w, axis = "y", dir = 1 },
            { x = 0, y = n, w = L, h = w, axis = "x", dir = 1 },
        } },
        { alpha = a.secondary or 0.8, pieces = {
            { x = n - L, y = -w2, w = L, h = w2, axis = "x", dir = 1 },
            { x = n, y = -w2, w = w2, h = V + w2, axis = "y", dir = 1 },
        } },
        { alpha = a.foot or a.secondary or 0.8, pieces = {
            { x = n, y = F, w = wf, h = n - F + wf, axis = "y", dir = 1 },
            { x = n - Q, y = n, w = Q, h = wf, axis = "x", dir = -1 },
        } },
    }, { L = L, V = V, F = F, Q = Q }
end

-- The rects of path p covering fractions s0..s1 (0..1) of its length, in the icon's local
-- pixels, whole pixels only.
function Construct.MicroSpan(p, s0, s1)
    local total = 0
    for _, pc in ipairs(p.pieces) do total = total + (pc.axis == "y" and pc.h or pc.w) end
    local a, b = max(0, s0) * total, min(1, s1) * total
    local out, at = {}, 0
    for _, pc in ipairs(p.pieces) do
        local len = pc.axis == "y" and pc.h or pc.w
        local lo, hi = max(a, at), min(b, at + len)
        if hi > lo then
            local u0, u1 = round(lo - at), round(hi - at)
            if u1 > u0 then
                if pc.axis == "y" then
                    local y0 = pc.dir > 0 and pc.y + u0 or pc.y + pc.h - u1
                    out[#out + 1] = { x = pc.x, y = y0, w = pc.w, h = u1 - u0 }
                else
                    local x0 = pc.dir > 0 and pc.x + u0 or pc.x + pc.w - u1
                    out[#out + 1] = { x = x0, y = pc.y, w = u1 - u0, h = pc.h }
                end
            end
        end
        at = at + len
    end
    return out
end

-- Integrated Cadence on an icon rect R { l, t, r, b } (square; n is its width). art: reach,
-- weight, weight2, footWeight, secondary, foot, opacity, tint. The base construction.
function Construct.Micro(host, R, a)
    a = a or {}
    local list, add = builder(host, host .. ":micro", a.tint)
    for _, p in ipairs(Construct.MicroPaths(R.r - R.l, a.reach, a)) do
        for _, pc in ipairs(p.pieces) do add(R.l + pc.x, R.t + pc.y, pc.w, pc.h, p.alpha * (a.opacity or 1)) end
    end
    return list
end

-- Study 008 motion (Motion-spec.md), for path index j (0 primary, 1 secondary, 2 foot).
-- Traveling: the highlighted span s0, s1 (fractions, clipped by MicroSpan) or nil.
-- Additive: the highlight's alpha. Unfolding: the share of the base path shown.
function Construct.Traveling(ms, interval, phase, j)
    local u = ((ms / interval + (phase or 0)) % 1) * 3 - j
    if u < 0 or u > 1 then return nil end
    return (125 * u - 25) / 100, (125 * u) / 100
end

function Construct.Additive(ms, interval, phase, j, intensity)
    local ph = (ms / interval + (phase or 0) - j * 0.16 + 100) % 1
    return (intensity or 1) * math.sin(math.pi * ph) ^ 5
end

function Construct.Unfolding(ageMs, duration, j)
    if ageMs >= duration then return 1 end
    return max(0, min(1, (ageMs / duration - j * 0.16) / 0.68))
end

-- A reveal amount that eases toward target at 1 per ms milliseconds and reverses from
-- where it is. Returns the new amount.
function Construct.Step(amount, target, dtMs, ms)
    if not ms or ms <= 0 then return target end
    local d = dtMs / ms
    if amount < target then return min(target, amount + d) end
    return max(target, amount - d)
end

-- Smooth easing of a linear amount, no overshoot.
function Construct.Ease(t)
    t = max(0, min(t, 1))
    return t * t * (3 - 2 * t)
end

-- == Study 009 architectural panels ==

-- Separation gaps above and below the hairline, px. Integrated Chromatic Separation (0/0) is
-- the fixed production construction (ledger 1.9d). Upper, Lower and Suspended are retired
-- 009 presets, kept for the Lab's history rounds.
Construct.PRESETS = { integrated = { 0, 0 }, upper = { 1, 0 }, lower = { 0, 2 }, suspended = { 1, 1 } }

-- Integrated Chromatic Separation (Structural Weight Standard v1.0, ledger 1.9d): 2 px
-- hairline at 80%, 2 px neutral ledge, no gaps.
-- Corners: 2/2 physical px interior Continuation corners, the curated default for every
-- architectural window (ledger 1.9ae). Hierarchy comes from reach, leg length, opacity and
-- orientation, not weight.
-- headerPad is the curated header's breathing room above and below its contents, as a share
-- of their size: the reference header of 18 around an 11 px title leaves 3.5 on each side. A
-- Header height the player sets replaces it (Construct.HeaderHeight). curatedCorner is the
-- corner weight the curated header reserves room for at least, so a lighter corner keeps the
-- 24 px reference header and a heavier one grows it.
Construct.PANEL = {
    header = 18, ledge = 2, hairline = 0.8, hairlinePx = 2, reach = 0.4, secondary = 0.48, secondaryAlpha = 0.8,
    primaryV = 15, secondaryV = 10, weight = 2, weight2 = 2, pad = 6, preset = "integrated", corners = "interior",
    headerPad = 3.5 / 11, titleSize = 11, curatedCorner = 3,
    -- An interior leg's visible length is primaryV or secondaryV plus these, the 4/3 the
    -- exterior legs were measured with (19 and 13 at the reference), whatever the weight.
    legPrimary = 4, legSecondary = 3,
}

-- A panel's architectural weights: Construct.PANEL's, or o.weights (Study 009-O calibration
-- and the Lab). Fields, px unless noted:
-- primary, secondary (corner strokes), hairline, ledge, gaps = { upper, lower } (this preset's),
-- hairlineAlpha (0-1), stack (false: the body starts below the separation instead of under
-- the header).
function Construct.Weights(preset, o)
    local S, W = Construct.PANEL, o and o.weights or {}
    preset = preset or S.preset
    local g = (W.gaps and W.gaps[preset]) or Construct.PRESETS[preset]
    return {
        primary = W.primary or S.weight, secondary = W.secondary or S.weight2,
        hairline = W.hairline or S.hairlinePx, ledge = W.ledge or S.ledge, upper = g[1], lower = g[2],
        hairlineAlpha = W.hairlineAlpha or S.hairline, stack = W.stack ~= false,
    }
end

-- The first content row below a panel's top: header, ledge, the preset's gaps around the
-- hairline, then the padding. o.header and o.pad (px) replace the defaults; the ledge,
-- hairline and gaps are physical px (Construct.Weights).
function Construct.PanelTop(preset, o)
    local S, K = Construct.PANEL, Construct.Weights(preset, o)
    return Construct.HeaderHeight(preset, o) + K.ledge + K.upper + K.hairline + K.lower + ((o and o.pad) or S.pad)
end

-- A header's contents in px: the title (o.titleSize, else o.textSize, else 11), the close
-- control's visible ink (o.closeSize, when the window has one) and the interior primary
-- corner's weight (0 for exterior corners).
local function headerParts(preset, o)
    local S, K = Construct.PANEL, Construct.Weights(preset, o)
    local text = (o and (o.titleSize or o.textSize)) or S.titleSize
    local close = (o and o.closeSize) or 0
    local corner = (o and (o.corners or S.corners)) == "exterior" and 0 or K.primary
    return text, close, corner
end

-- The smallest header its contents fit, in px: the taller of title and close ink with the
-- corner's weight on both sides, so the corner's foot never touches them. At the reference:
-- 11 + 2 x 2 = 15.
function Construct.HeaderFloor(preset, o)
    local text, close, corner = headerParts(preset, o)
    return math.ceil(max(text, close) + 2 * corner - 1e-6)
end

-- The curated header: the title plus breathing room above and below of headerPad times its
-- size and the corner's weight (at least curatedCorner), never under the floor. The breathing
-- room follows the type, not the close ink. At the reference: 11 + 2 x (3.5 + 3) = 24.
function Construct.HeaderNeed(preset, o)
    local text, _, corner = headerParts(preset, o)
    if corner > 0 then corner = max(corner, Construct.PANEL.curatedCorner) end
    return max(Construct.HeaderFloor(preset, o), math.ceil(text + 2 * (text * Construct.PANEL.headerPad + corner) - 1e-6))
end

-- The header's height from the configured one (o.header) and o.headerRule:
--   "set"    the player's height, raised to the floor (HeaderFloor). The room it leaves over
--            the contents is split evenly above and below.
--   "fixed"  the configured height as it is (chat's own construction).
--   other    the configured height grown to the curated header (HeaderNeed). An untouched
--            Header height setting reads this way.
-- The contents are never compressed to meet a smaller height.
function Construct.HeaderHeight(preset, o)
    local hd = (o and o.header) or Construct.PANEL.header
    local rule = o and o.headerRule
    if rule == "fixed" then return hd end
    if rule == "set" then return math.max(hd, Construct.HeaderFloor(preset, o)) end
    return math.max(hd, Construct.HeaderNeed(preset, o))
end

-- The header band of every architectural window: header, ledge, the preset's gap and the
-- accent hairline, each through layer(tint, y, h, alpha, sub, part) from the band's top, hd px
-- tall above the ledge, with weights K (Construct.Weights). Tinted header (Lab, owner
-- 2026-12-04): with tints T, header, ledge and gap are white or black at T's alphas times sup,
-- over a 009-P base or the flat body (the Pure Tonal gameplay window and chat). T comes from
-- Style.SeparationTints or Style.WindowTints; a set without a gap draws none. Without T the
-- 009 layer colors draw at sup. The hairline is K.hairlineAlpha times arch.
function Construct.HeaderBand(layer, hd, K, T, sup, arch)
    if T then
        layer(T.header.tint, 0, hd, T.header.alpha * sup, 2, "header")
        layer(T.ledge.tint, hd, K.ledge, T.ledge.alpha * sup, 2, "ledge")
        if T.gap then layer(T.gap.tint, hd + K.ledge, K.upper + K.hairline + K.lower, T.gap.alpha * sup, 2, "gap") end
    else
        layer("header", 0, hd, sup, 2, "header")
        layer("ledge", hd, K.ledge, sup, 2, "ledge")
        layer("gap", hd + K.ledge, K.upper + K.hairline + K.lower, sup, 2, "gap")
    end
    layer("accent", hd + K.ledge + K.upper, K.hairline, K.hairlineAlpha * arch, 3, "separation")
end

-- A Study 009 panel w by h px at x, y. Its layers carry tints "body", "header", "ledge",
-- "gap" and "accent" and alphas from o.background, o.support and o.architecture
-- (multipliers, 0 to 1). The Continuation corners, inside the body by default (o.corners
-- "exterior" grows them outward): primary along the top, secondary along the bottom, on
-- o.primary and o.secondary2 sides ("left" or "right"). The header is
-- Construct.HeaderHeight. Lengths scale with the panel: o.primaryV, o.secondaryV (px) replace
-- the defaults; o.reach is the primary's reach along the edge (0-1 of the width), and the
-- secondary's is o.secondaryReach (0-1 of the width, independent) or o.secondary of the
-- primary's. Weights come from Construct.Weights and stay whole physical px.
-- Returns the layer list (host o.back) and the stroke list (host o.host).
function Construct.Panel(x, y, w, h, o)
    o = o or {}
    local S = Construct.PANEL
    local K = Construct.Weights(o.preset, o)
    local hd = Construct.HeaderHeight(o.preset, o)
    local bg, sup, arch = o.background or 0.8, o.support or 0.8, o.architecture or 1
    local back, n = {}, 0
    local function layer(tint, ly, lh, alpha, sub)
        n = n + 1
        back[#back + 1] = { key = (o.prefix or "p") .. ":L" .. n, host = o.back or "back", role = "body",
                            layer = "BACKGROUND", sub = sub, x = x, y = y + ly, w = w, h = lh, alpha = alpha,
                            tint = { a = tint } }
    end
    local sep = hd + K.ledge + K.upper + K.hairline + K.lower
    if K.stack then layer("body", 0, h, bg, 0) else layer("body", sep, h - sep, bg, 0) end
    local T = o.tints and (not o.surface or o.surface.header == "tint") and o.tints
    Construct.HeaderBand(layer, hd, K, T, sup, arch)
    local strokes, add = builder(o.host or "art", (o.prefix or "p") .. ":c", { a = "accent" })
    local B = { l = x, t = y, r = x + w, b = y + h }
    local p = o.primary or "left"
    local s2 = o.secondary2 or other(p)
    local len = round(w * (o.reach or S.reach))
    local len2 = o.secondaryReach and round(w * o.secondaryReach) or round(len * (o.secondary or S.secondary))
    Construct.Material(back, x, y, w, h, o)
    if (o.corners or S.corners) == "exterior" then
        corner(add, p, edge(B, p), B.t + (o.primaryV or S.primaryV) - 1, "top", B.t, len, K.primary, arch)
        corner(add, s2, edge(B, s2), B.b - (o.secondaryV or S.secondaryV), "bottom", B.b, len2, K.secondary,
               S.secondaryAlpha * arch)
    else
        inside(add, p, B, "top", (o.primaryV or S.primaryV) + S.legPrimary, len, K.primary, arch)
        inside(add, s2, B, "bottom", (o.secondaryV or S.secondaryV) + S.legSecondary, len2, K.secondary,
               S.secondaryAlpha * arch)
    end
    return back, strokes
end

-- == 009-P window surface ==
--
-- o.surface = { header = "tint" } (nil: the flat 009 body). The unlit neutral graphite base
-- (#292929 > #171717 > #1A1B1B along (0,0)-(.8,1) of the panel, a texture from
-- tools/surface.py) replaces the body's flat fill at the background multiplier. No window is
-- lit (owner, 2026-12-07).
function Construct.Surface(x, y, w, h, o)
    local side = (o.primary or "left") == "left" and "left" or "right"
    return { key = (o.prefix or "p") .. ":surfaceBase", host = o.back or "back", role = "body", layer = "BACKGROUND",
        sub = 0, x = x, y = y, w = w, h = h, alpha = o.background or 1, file = ns.Media.SURFACE.base[side],
        tint = { a = "surface" } }
end

-- Puts the surface in a panel's layer list: its base takes the body's place.
function Construct.Material(back, x, y, w, h, o)
    if not o.surface then return end
    local base = Construct.Surface(x, y, w, h, o)
    local body = back[1]
    base.key, base.y, base.h = body.key, body.y, body.h
    back[1] = base
end

-- Continuous Edge on a meter row: the 1 px top line from the track's left to the fill's
-- end at full emphasis, then on to the track's end at 22%. Two disjoint spans, so no
-- part of the line is drawn twice. frac is the fill, 0 to 1.
function Construct.MeterEdge(x, y, w, frac, emphasis)
    emphasis = emphasis or 1
    local f = round(w * max(0, min(frac or 0, 1)))
    local out = {}
    if f > 0 then out[#out + 1] = { x = x, y = y, w = f, h = 1, alpha = emphasis } end
    if f < w then out[#out + 1] = { x = x + f, y = y, w = w - f, h = 1, alpha = 0.22 * emphasis } end
    return out
end

-- The reset mark's arrow (settings contract 5.8, ledger 1.9ai): an open ring turning
-- anticlockwise, its head at the upper right pointing into the gap, in an n by n px box.
-- radius, head (half width), length and drop (the ring's center below the box's) are shares
-- of n; the gap runs from gap[1] to gap[2] degrees, counted anticlockwise from the right.
-- Each pixel takes the share of its area the ideal ring and head cover (ss x ss samples), so
-- the stroke px wide ring draws as a core with partial neighbors. Returns 1 px tall runs
-- { x, y, w, a } (a = coverage) that never overlap, inside the box, kept per n and stroke.
Construct.RESET_INK = { radius = 0.33, head = 0.19, length = 0.26, drop = 0.05, gap = { 55, 125 }, ss = 8 }

local resetInks = {}

-- The farthest a point of a pixel lies from its center, a little over.
local HALF_PIXEL = 0.7072

function Construct.ResetInk(n, stroke)
    local id = n .. ":" .. stroke
    if resetInks[id] then return resetInks[id] end
    local R = Construct.RESET_INK
    local cx, cy, r = n / 2, n / 2 - R.drop * n, R.radius * n
    local hw, len = R.head * n, R.length * n
    local a1, a0 = R.gap[1], R.gap[2]
    local te = math.rad(a1)
    local nx, ny = math.cos(te), math.sin(te)
    local tx, ty = -ny, nx
    local px, py = cx + r * nx, cy + r * ny
    local tri = { { px + nx * hw, py + ny * hw }, { px - nx * hw, py - ny * hw }, { px + tx * len, py + ty * len } }
    local function side(x, y, a, b) return (x - b[1]) * (a[2] - b[2]) - (a[1] - b[1]) * (y - b[2]) end
    local function inHead(x, y)
        local d1, d2, d3 = side(x, y, tri[1], tri[2]), side(x, y, tri[2], tri[3]), side(x, y, tri[3], tri[1])
        local neg, pos = d1 < 0 or d2 < 0 or d3 < 0, d1 > 0 or d2 > 0 or d3 > 0
        return not (neg and pos)
    end
    local function inRing(x, y)
        local dx, dy = x - cx, y - cy
        if math.abs(math.sqrt(dx * dx + dy * dy) - r) > stroke / 2 then return false end
        local a = math.deg(math.atan2(dy, dx)) % 360
        return not (a > a1 and a < a0)
    end
    local ss, runs = R.ss, {}
    local headL, headR = min(tri[1][1], tri[2][1], tri[3][1]), max(tri[1][1], tri[2][1], tri[3][1])
    local headB, headT = min(tri[1][2], tri[2][2], tri[3][2]), max(tri[1][2], tri[2][2], tri[3][2])
    for row = 0, n - 1 do
        local run
        for col = 0, n - 1 do

            -- Only a pixel the ring or the head reaches is sampled.

            local dx, dy = col + 0.5 - cx, n - row - 0.5 - cy
            local ring = math.abs(math.sqrt(dx * dx + dy * dy) - r) <= stroke / 2 + HALF_PIXEL
            local head = col < headR and col + 1 > headL and n - row - 1 < headT and n - row > headB
            local hits = 0
            if ring or head then
                for i = 0, ss - 1 do
                    for j = 0, ss - 1 do
                        local x, y = col + (i + 0.5) / ss, n - (row + (j + 0.5) / ss)
                        if ring and inRing(x, y) or head and inHead(x, y) then hits = hits + 1 end
                    end
                end
            end
            local a = hits / (ss * ss)
            if run and run.a == a then
                run.w = run.w + 1
            else
                if run and run.a > 0 then runs[#runs + 1] = run end
                run = { x = col, y = row, w = 1, a = a }
            end
        end
        if run and run.a > 0 then runs[#runs + 1] = run end
    end
    resetInks[id] = runs
    return runs
end

-- Precision Line utility icons (ledger 1.9ak): square-ended line art traced from the approved
-- specimen (docs/evidence/precision-line/), in reference px of a 16 px frame, y down. Stroke
-- centerlines sit on whole px, so a 1.5 px stroke draws as two 75% pixels with 56% square
-- corners, as the specimen does. Ink may pass the frame: the lock and sliders rise above it,
-- the bubble's tail and the copy drop below it.
--   { "seg", ax, ay, bx, by }                a stroke with square ends
--   { "path", closed, x1, y1, x2, y2, ... }  a polyline with miter joins, square ends when open
--   { "shackle", lx, rx, top, footL, footR } a half ring through lx and rx, its apex at top,
--                                            each leg down to its foot (square end); a false
--                                            foot leaves that end free with a square cap
--   { "circle", cx, cy, r }                a whole ring
local function box(l, t, r, b) return { "path", true, l, t, r, t, r, b, l, b } end

Construct.ICON_INK = {
    frame = 16, ss = 16,
    chat = { { "path", true, 1, 1, 15, 1, 15, 12, 7, 12, 3, 16, 3, 12, 1, 12 } },
    lines = { { "seg", 1, 2, 15, 2 }, { "seg", 1, 8, 11, 8 }, { "seg", 1, 14, 15, 14 } },
    copy = { box(5, 1, 15, 12), { "path", false, 1, 5, 1, 16, 11, 16 } },
    unlock = { box(3, 7, 14, 16), { "shackle", 6, 14, -1, 7, false } },
    lock = { box(3, 7, 14, 16), { "shackle", 5, 12, -1, 7, 7 } },
    sliders = {
        { "seg", 1, 2, 15, 2 }, { "seg", 1, 8, 15, 8 }, { "seg", 1, 14, 15, 14 },
        { "seg", 5, 0, 5, 4 }, { "seg", 11, 6, 11, 10 }, { "seg", 6, 12, 6, 16 },
    },
    search = { { "circle", 9.5, 6, 4.5 }, { "seg", 6, 9.5, 2, 14 } },
}

-- Whether point x, y lies in primitive p (as expand returns it, in px); h is half the stroke.
--   { "seg", ax, ay, bx, by, cap0, cap1 }  a stroke; a square cap at each end flagged true
--   { "quad", x1, y1, ..., x4, y4 }        a convex quadrilateral (a miter join)
--   { "ring", cx, cy, r, whole }           the upper half of a ring, or all of it
local function inPrim(p, x, y, h)
    local kind = p[1]
    if kind == "seg" then
        local ax, ay, len, ux, uy = p[2], p[3], p.len, p.ux, p.uy
        local t = (x - ax) * ux + (y - ay) * uy
        local d = (y - ay) * ux - (x - ax) * uy
        return math.abs(d) <= h and t >= (p[6] and -h or 0) and t <= len + (p[7] and h or 0)
    elseif kind == "quad" then
        local sign = 0
        for i = 0, 3 do
            local ax, ay = p[2 + i * 2], p[3 + i * 2]
            local j = (i + 1) % 4
            local bx, by = p[2 + j * 2], p[3 + j * 2]
            local c = (bx - ax) * (y - ay) - (by - ay) * (x - ax)
            if c ~= 0 then
                local s = c > 0 and 1 or -1
                if sign == 0 then sign = s elseif s ~= sign then return false end
            end
        end
        return true
    elseif kind == "ring" then
        local dx, dy = x - p[2], y - p[3]
        return (dy <= 0 or p[5] == true) and math.abs(math.sqrt(dx * dx + dy * dy) - p[4]) <= h
    end
    return false
end

-- Whether primitive p may reach the pixel whose center is x, y.
local function reaches(p, x, y, h)
    if p.l >= x + 0.5 or p.r <= x - 0.5 or p.t >= y + 0.5 or p.b <= y - 0.5 then return false end
    local far = h + HALF_PIXEL
    if p[1] == "seg" then return math.abs((y - p[3]) * p.ux - (x - p[2]) * p.uy) <= far end
    if p[1] ~= "ring" then return true end
    local dx, dy = x - p[2], y - p[3]
    return math.abs(math.sqrt(dx * dx + dy * dy) - p[4]) <= far
end

-- The miter join at b between strokes a-b and b-c: b, the two outer stroke corners and the
-- point where the outer edges meet.
local function miter(ax, ay, bx, by, cx, cy, h)
    local ux, uy = bx - ax, by - ay
    local l = math.sqrt(ux * ux + uy * uy)
    ux, uy = ux / l, uy / l
    local vx, vy = cx - bx, cy - by
    l = math.sqrt(vx * vx + vy * vy)
    vx, vy = vx / l, vy / l
    local cross = ux * vy - uy * vx
    if math.abs(cross) < 1e-9 then return nil end
    local s = cross > 0 and -1 or 1
    local p1x, p1y = bx - uy * s * h, by + ux * s * h
    local p2x, p2y = bx - vy * s * h, by + vx * s * h
    local t = ((p2x - p1x) * vy - vx * (p2y - p1y)) / (ux * vy - vx * uy)
    return { "quad", bx, by, p1x, p1y, p1x + ux * t, p1y + uy * t, p2x, p2y }
end

-- A glyph's primitives scaled from the 16 px frame to n px and expanded for inPrim. Every
-- given coordinate lands on whole px; a shackle's center follows from its apex and width.
local function expand(glyph, n, h)
    local k, out = n / Construct.ICON_INK.frame, {}
    local function at(v) return floor(v * k + 0.5) end
    local function add(p) out[#out + 1] = p end
    for _, p in ipairs(glyph) do
        if p[1] == "seg" then
            add({ "seg", at(p[2]), at(p[3]), at(p[4]), at(p[5]), true, true })
        elseif p[1] == "path" then
            local closed, pts = p[2], {}
            for i = 3, #p, 2 do pts[#pts + 1] = { at(p[i]), at(p[i + 1]) } end
            local m = #pts
            for i = 1, closed and m or m - 1 do
                local a, b = pts[i], pts[i % m + 1]
                add({ "seg", a[1], a[2], b[1], b[2], not closed and i == 1, not closed and i == m - 1 })
            end
            for i = closed and 1 or 2, closed and m or m - 1 do
                local a, b, c = pts[(i - 2) % m + 1], pts[i], pts[i % m + 1]
                add(miter(a[1], a[2], b[1], b[2], c[1], c[2], h))
            end
        elseif p[1] == "circle" then
            add({ "ring", p[2] * k, p[3] * k, p[4] * k, true })
        elseif p[1] == "shackle" then
            local lx, rx, top = at(p[2]), at(p[3]), at(p[4])
            local r = (rx - lx) / 2
            local cy = top + r
            add({ "ring", lx + r, cy, r })
            for i, x in ipairs({ lx, rx }) do
                local foot = p[4 + i]
                if foot then
                    add({ "seg", x, cy, x, at(foot), false, true })
                else
                    add({ "seg", x, cy, x, cy + h, false, false })
                end
            end
        end
    end

    -- Each primitive's bounds l, t, r, b, padded by the stroke, and a stroke's length and direction.

    for _, p in ipairs(out) do
        if p[1] == "seg" then
            local dx, dy = p[4] - p[2], p[5] - p[3]
            p.len = math.sqrt(dx * dx + dy * dy)
            p.ux, p.uy = dx / p.len, dy / p.len
        end
        if p[1] == "ring" then
            p.l, p.r, p.t, p.b = p[2] - p[4] - h, p[2] + p[4] + h, p[3] - p[4] - h, p[3] + (p[5] and p[4] or 0) + h
        else
            local l, t, r, b = math.huge, math.huge, -math.huge, -math.huge
            for i = 2, p[1] == "quad" and 9 or 5, 2 do
                l, r, t, b = min(l, p[i]), max(r, p[i]), min(t, p[i + 1]), max(b, p[i + 1])
            end
            p.l, p.r, p.t, p.b = l - h, r + h, t - h, b + h
        end
    end
    return out
end

local iconInks = {}

-- The 1 px tall runs { x, y, w, a } of glyph name in an n px frame, stroke px wide, as ResetInk
-- returns them; x and y count from the frame's top left and may be negative. Each pixel takes
-- the share of its area the ideal strokes cover (ss x ss samples). Kept per name, n and stroke.
function Construct.IconInk(name, n, stroke)
    local id = name .. ":" .. n .. ":" .. stroke
    if iconInks[id] then return iconInks[id] end
    local glyph = Construct.ICON_INK[name]
    if type(glyph) ~= "table" then return {} end
    local h, ss, runs = stroke / 2, Construct.ICON_INK.ss, {}
    local prims = expand(glyph, n, h)
    local edge = floor(n / 4) + 2
    local near = {}
    for row = -edge, n + edge - 1 do
        local run
        for col = -edge, n + edge - 1 do

            -- Only primitives that may reach this pixel are sampled.

            local m = 0
            for _, p in ipairs(prims) do
                if reaches(p, col + 0.5, row + 0.5, h) then
                    m = m + 1
                    near[m] = p
                end
            end
            local hits = 0
            if m > 0 then
                for i = 0, ss - 1 do
                    for j = 0, ss - 1 do
                        local x, y = col + (i + 0.5) / ss, row + (j + 0.5) / ss
                        for q = 1, m do
                            if inPrim(near[q], x, y, h) then hits = hits + 1 break end
                        end
                    end
                end
            end
            local a = hits / (ss * ss)
            if run and run.a == a then
                run.w = run.w + 1
            else
                if run and run.a > 0 then runs[#runs + 1] = run end
                run = { x = col, y = row, w = 1, a = a }
            end
        end
        if run and run.a > 0 then runs[#runs + 1] = run end
    end
    iconInks[id] = runs
    return runs
end

-- CSS ease-in-out, cubic-bezier(.42, 0, .58, 1): progress for linear time t.
function Construct.EaseInOut(t)
    t = max(0, min(t, 1))
    local function bez(s, p1, p2) return 3 * (1 - s) * (1 - s) * s * p1 + 3 * (1 - s) * s * s * p2 + s * s * s end
    local s = t
    for _ = 1, 8 do
        local x = bez(s, 0.42, 0.58) - t
        local dx = 3 * (1 - s) * (1 - s) * 0.42 + 6 * (1 - s) * s * (0.58 - 0.42) + 3 * s * s * (1 - 0.58)
        if math.abs(x) < 1e-6 or dx == 0 then break end
        s = max(0, min(s - x / dx, 1))
    end
    return bez(s, 0, 1)
end

-- Elastic selection: the indicator span from { a, b } to { c, d } over duration ms. The
-- eased progress reaches the union of both spans at 48%, then resolves to the target.
-- Returns l, r at ms; at or past the duration it is exactly the target.
Construct.ELASTIC = { duration = 500, union = 0.48 }

function Construct.Elastic(ms, from, to, duration)
    duration = duration or Construct.ELASTIC.duration
    if ms >= duration then return to[1], to[2] end
    local p = Construct.EaseInOut(max(ms, 0) / duration)
    local u0, u1 = min(from[1], to[1]), max(from[2], to[2])
    local k = Construct.ELASTIC.union
    if p <= k then
        local s = p / k
        return from[1] + (u0 - from[1]) * s, from[2] + (u1 - from[2]) * s
    end
    local s = (p - k) / (1 - k)
    return u0 + (to[1] - u0) * s, u1 + (to[2] - u1) * s
end

-- == Shared primitives for the Phase 5 contracts ==
--
-- Pure: explicit inputs, plain returns. Rects are { x, y, w, h } in whole physical px, y down,
-- from the body's top left.

-- CSS cubic-bezier(x1, y1, x2, y2) as a function of linear time t, 0..1. x1 and x2 lie in
-- 0..1, so x rises with u; y1 and y2 may leave 0..1, and the curve then overshoots.
function Construct.Bezier(x1, y1, x2, y2)
    local cx = 3 * x1
    local bx = 3 * (x2 - x1) - cx
    local ax = 1 - cx - bx
    local cy = 3 * y1
    local by = 3 * (y2 - y1) - cy
    local ay = 1 - cy - by
    local function x(u) return ((ax * u + bx) * u + cx) * u end
    return function(t)
        t = max(0, min(t, 1))
        local u = t
        for _ = 1, 8 do
            local dx = (3 * ax * u + 2 * bx) * u + cx
            local e = x(u) - t
            if math.abs(e) < 1e-7 or dx == 0 then break end
            u = max(0, min(u - e / dx, 1))
        end
        if math.abs(x(u) - t) >= 1e-7 then
            local lo, hi = 0, 1
            for _ = 1, 50 do
                u = (lo + hi) / 2
                if x(u) < t then lo = u else hi = u end
            end
        end
        return ((ay * u + by) * u + cy) * u
    end
end

-- Elastic on whole pixels (settings contract 4.5). from and to are { top, bottom } in
-- physical px. Both ends snap and the drawn span is at least 1 px. A retarget passes the
-- last drawn span as from and restarts ms at 0.
function Construct.ElasticSnap(ms, from, to, duration)
    local a, b = Construct.Elastic(ms, from, to, duration)
    local top = round(a)
    return top, top + max(1, round(b) - top)
end

-- Chromatic Horizon (settings contract 5.1; ledger 1.9s item 7): the accent wash and line scale
-- along x from the left edge, 0 to 1 and back, over 500 ms on cubic-bezier(.2, .85, .25, 1). A
-- turn mid-way passes the drawn scale as from and restarts ms at 0, so it never restarts from 0
-- or 1.
Construct.HORIZON = { duration = 500 }
Construct.HorizonEase = Construct.Bezier(0.2, 0.85, 0.25, 1)

-- The settings controls' motion curve (059-J --ease): cubic-bezier(.22, .7, .2, 1).
Construct.ControlEase = Construct.Bezier(0.22, 0.7, 0.2, 1)

-- The search field's Inset Sweep (059-J .header-search:before): cubic-bezier(.16, 1, .3, 1).
Construct.SweepEase = Construct.Bezier(0.16, 1, 0.3, 1)

-- CSS's ease keyword: cubic-bezier(.25, .1, .25, 1) (059-J's Fuse hover growth).
Construct.CssEase = Construct.Bezier(0.25, 0.1, 0.25, 1)

-- The scale drawn ms after a turn from `from` toward `to`; exactly `to` at or past the duration.
function Construct.Horizon(ms, from, to, duration)
    duration = duration or Construct.HORIZON.duration
    if ms >= duration then return to end
    return from + (to - from) * Construct.HorizonEase(max(ms, 0) / duration)
end

-- The scaled span's width in whole px for a full width w at scale k. It keeps the left edge.
function Construct.HorizonSpan(w, k)
    return round(w * max(0, min(k, 1)))
end

-- == Chat's Architectural Tonal window (chat contract 3, 4.1 to 4.4; C3-R2, ledger 1.9ab) ==

-- Content sizes are reference px at local scale 1; primary, secondary, border, rule and
-- indicator are physical px at every scale. The corners are 2/2, as every architectural
-- window's (ledger 1.9ae). The header band under the header is the gameplay window's ledge
-- and separation (Construct.HeaderBand; chat contract 8.6). tabOffset lowers the tab row
-- inside the header (the authored +1 px of 8.6). The message area keeps padX at the sides,
-- msgTop under the separation and msgBottom at the bottom. The field sits still, inset from
-- the window's left, right and bottom edges; rule is its hairline. The game's typing box sits
-- pad px inside the field art at the left and right (chat contract 4.4 inner padding).
Construct.CHAT = {
    pad = 6, tabRow = 24, tabOffset = 1, padX = 7, msgTop = 7, msgBottom = 8, primaryLeg = 10, secondaryLeg = 9,
    reach = 0.40, secondaryReach = 0.24, primary = 2, secondary = 2, border = 1, rule = 1, indicator = 1,
    tabPad = 10, unread = 8, unreadGap = 3,

    -- room is a share of the typed text's size: the field's inside is at least that high, so the foot of a j stays off its line.

    field = { inset = 7, height = 24, pad = 7, edge = 3, room = 1.6 },
}
-- The unread superscript's raise has no value yet (chat contract U-C2; QUESTIONS Q-018).
Construct.CHAT.unreadRaise = nil

-- The header and message box from sizes in px as drawn: pad (above and below the tab row),
-- tabRow (configured) and need (what the tab row's contents take), tabOffset (the tab row's
-- drop, at most pad), padX, msgTop, msgBottom. The tab row is the larger of the configured row
-- and its contents (chat contract 8.5 item 3). Returns header, tabRow, tabTop and the message
-- area's insets from the window's edges.
function Construct.ChatFrame(g)
    local K = Construct.Weights()
    local row = max(g.tabRow, g.need or 0)
    local header = 2 * g.pad + row
    local drop = min(g.tabOffset or Construct.CHAT.tabOffset, g.pad)
    return { header = header, tabRow = row, tabTop = g.pad + drop, left = g.padX, right = g.padX,
        top = header + K.ledge + K.hairline + g.msgTop, bottom = g.msgBottom }
end

-- The window W by H px: body, border and header band on host o.back, corners on o.host. g is
-- Construct.ChatFrame's result with primaryLeg and secondaryLeg (px), reach and secondaryReach,
-- and primaryW and secondaryW (corner weights, whole physical px; 2 and 2 when absent).
-- o: background (body alpha), border (border alpha), tints (Style.WindowTints) and support
-- (the header band, as the meter takes it), architecture (corners and separation),
-- secondaryAlpha. The border runs beside the messages and along the bottom, below the band.
-- Each piece is drawn once: legs stop where their runs start.
function Construct.ChatWindow(W, H, g, o)
    local C, K = Construct.CHAT, Construct.Weights()
    local back, art = {}, {}
    local function put(list, key, host, tint, x, y, w, h, alpha, layer, sub)
        list[#list + 1] = { key = key, host = host, role = "body", layer = layer, sub = sub, x = x, y = y, w = w, h = h,
            alpha = alpha, tint = { a = tint } }
    end
    local bh, ah = o.back or "back", o.host or "art"
    local arch, b, ba = o.architecture or 1, C.border, o.border or 1
    local band = g.header + K.ledge + K.hairline
    put(back, "chat:body", bh, "chatBody", 0, 0, W, H, o.background or 0.8, "BACKGROUND", 0)
    put(back, "chat:borderB", bh, "chatBorder", 0, H - b, W, b, ba, "BACKGROUND", 1)
    put(back, "chat:borderL", bh, "chatBorder", 0, band, b, H - b - band, ba, "BACKGROUND", 1)
    put(back, "chat:borderR", bh, "chatBorder", W - b, band, b, H - b - band, ba, "BACKGROUND", 1)
    Construct.HeaderBand(function(tint, y, h, alpha, sub, part)
        put(back, "chat:" .. part, bh, tint, 0, y, W, h, alpha, "BACKGROUND", sub)
    end, g.header, K, o.tints, o.support or 0.8, arch)
    local p, q = max(1, g.primaryW or C.primary), max(1, g.secondaryW or C.secondary)
    local pr, sr = round(W * (g.reach or C.reach)), round(W * (g.secondaryReach or C.secondaryReach))
    local pl, sl = max(p, g.primaryLeg), max(q, g.secondaryLeg)
    put(art, "chat:pRun", ah, "accent", 0, 0, pr, p, arch, "ARTWORK", 0)
    put(art, "chat:pLeg", ah, "accent", 0, p, p, pl - p, arch, "ARTWORK", 0)
    local sa = arch * (o.secondaryAlpha or 0.8)
    put(art, "chat:sRun", ah, "accent", W - sr, H - q, sr, q, sa, "ARTWORK", 0)
    put(art, "chat:sLeg", ah, "accent", W - q, H - sl, q, sl - q, sa, "ARTWORK", 0)
    return back, art
end

-- The field w by h px on host at Chromatic Horizon scale k, 0 dormant to 1 active: Study 071's edit box. a: edge the px of ink round it and
-- edgeAlpha its opacity, alpha the ground's, line and lineAlpha the line inside it. Dormant it draws nothing. The ground and the ink come in
-- with k. The line's runs grow from the left edge; its left side comes in as they start and its right side as they reach it.
function Construct.ChatField(w, h, host, k, a)
    local span = Construct.HorizonSpan(w, k)
    local n = min(a.line, floor(h / 2))
    local e = a.edgeAlpha > 0 and a.edge or 0
    local out = {}
    local function put(key, layer, sub, x, y, iw, ih, alpha, tint)
        if iw <= 0 or ih <= 0 or alpha <= 0 then return end
        out[#out + 1] = { key = key, host = host, role = "body", layer = layer, sub = sub, x = x, y = y, w = iw, h = ih,
            alpha = alpha, tint = { a = tint } }
    end
    put("field:edgeTop", "BACKGROUND", 0, -e, -e, w + 2 * e, e, a.edgeAlpha * k, "chatInk")
    put("field:edgeBottom", "BACKGROUND", 0, -e, h, w + 2 * e, e, a.edgeAlpha * k, "chatInk")
    put("field:edgeLeft", "BACKGROUND", 0, -e, 0, e, h, a.edgeAlpha * k, "chatInk")
    put("field:edgeRight", "BACKGROUND", 0, w, 0, e, h, a.edgeAlpha * k, "chatInk")
    put("field:on", "BACKGROUND", 1, 0, 0, w, h, a.alpha * k, "chatFieldOn")
    put("field:lineOn", "ARTWORK", 0, 0, 0, span, n, a.lineAlpha, "accent")
    put("field:lineFoot", "ARTWORK", 0, 0, h - n, span, n, a.lineAlpha, "accent")
    put("field:lineLeft", "ARTWORK", 0, 0, n, n, h - 2 * n, a.lineAlpha * min(1, 5 * k), "accent")
    put("field:lineRight", "ARTWORK", 0, w - n, n, n, h - 2 * n, a.lineAlpha * max(0, 5 * k - 4), "accent")
    return out
end

-- Quiet Bracket on the spine: a 2 px left stroke and a 1 px top stroke over 42% of the box.
Construct.BRACKET = { reach = 0.42, left = 2, top = 1 }

-- The top stroke's length in px from the box's snapped left edge and its width in px.
function Construct.BracketRun(boxLeft, boxWidth)
    return round(boxLeft + Construct.BRACKET.reach * boxWidth) - boxLeft
end

-- Origin signature (unit contract 4.4, timing contract 4.4): weight n px, run 40% of the
-- width, leg caps in reference px.
Construct.SIGNATURE = { weight = 2, reach = 0.40, unitLeg = 13, timingLeg = 14, timingShare = 0.32 }

-- A run along the top edge and a leg down the side, n px thick, inside the body from its
-- outer row and column. mirrored puts it at the top right. Returns run and leg (the
-- contract's rects, which share the n x n corner) and paint, their union as disjoint rects
-- so the corner is painted once.
local function signature(W, n, R, L, mirrored)
    local run = { x = mirrored and W - R or 0, y = 0, w = R, h = n }
    local leg = { x = mirrored and W - n or 0, y = 0, w = n, h = L }
    local paint = { run }
    if L > n then paint[2] = { x = leg.x, y = n, w = n, h = L - n } end
    return run, leg, paint
end

-- A unit body W x H px at this scale and screen height.
-- reach (share of W) and leg (the leg's cap in reference px) default to the contract's.
function Construct.UnitSignature(W, H, scale, screenH, mirrored, n, reach, leg)
    local S = Construct.SIGNATURE
    local L = round(min(ns.Geometry.Authored(leg or S.unitLeg, scale, screenH), H / 3))
    return signature(W, n or S.weight, round(W * (reach or S.reach)), L, mirrored)
end

-- A detached timing bar W px wide whose reference height is Href (24 cast, 12 swing).
function Construct.TimingSignature(W, Href, scale, screenH, mirrored, n)
    local S = Construct.SIGNATURE
    local L = ns.Geometry.Authored(min(S.timingLeg, S.timingShare * Href), scale, screenH)
    return signature(W, n or S.weight, round(W * S.reach), L, mirrored)
end

-- Timing shell (timing contract 4.2) on a W x H px bar at progress 0..1: headX, the fill,
-- and the tracer and head n px thick (2 attached). reversed mirrors every rect. Tracer and
-- head are nil at headX 0.
function Construct.TimingShell(W, H, progress, n, reversed)
    n = n or 2
    local hx = round(W * max(0, min(progress or 0, 1)))
    local function at(x, y, w, h)
        if reversed then x = W - x - w end
        return { x = x, y = y, w = w, h = h }
    end
    local out = { headX = hx, fill = at(0, 0, hx, H) }
    if hx > 0 then
        out.tracer = at(0, H - n, hx, n)
        out.head = at(max(0, hx - n), 1, min(n, hx), H - 2)
    end
    return out
end

-- Experience bar lanes (XP contract 4.2): banked starts 56% down; split rested is 53% high.
-- The earned fill's middle stop sits 32% down (4.1 Stops; U-E2). paint is the section 6 order,
-- track to head, as the layer and sublevel Render.Execute sorts by; the tags are text above.
-- The ticks sit under the border, as Study 036 B draws them.
Construct.XP = { bankedY = 0.56, splitH = 0.53, split = 0.32,
    paint = { track = { "BACKGROUND", 0 }, rested = { "BACKGROUND", 1 }, banked = { "BACKGROUND", 2 },
        earned = { "BACKGROUND", 3 }, ticks = { "ARTWORK", 0 }, border = { "ARTWORK", 1 },
        trace = { "ARTWORK", 2 }, head = { "ARTWORK", 3 } } }

-- Experience bar geometry (XP contract 4.1, 4.2, 4.5) on a W x H px bar from displayed
-- values s { e, r, q, max, known }. lanes "overlap" (default), "split" or "full". In overlap
-- and split, rested and banked start at the earned end and each clips to the room left. In
-- full (Study 036 B) each is full height and they follow one another: banked from the earned
-- end, rested from banked's end, each clipped to the room left. Banked is 0 wide while unknown.
-- Overlap and split round each width on its own (xp.md 4.2). Full rounds the cumulative ends
-- and takes each width between them, so the segments tile with no gap and reach W at the max.
-- Trace and head are 1 px and nil at x 0.
function Construct.XPGeometry(W, H, s, lanes)
    local M = s.max or 0
    local function share(v, hi) return M > 0 and max(0, min((v or 0) / M, hi)) or 0 end
    local function at(f) return min(W, round(W * min(1, f))) end
    local e = share(s.e, 1)
    local x = round(W * e)
    local function ext(v) return min(W - x, round(W * share(v, 1 - e))) end
    local qy = round(H * Construct.XP.bankedY)
    local out = {
        x = x,
        earned = { x = 0, y = 0, w = x, h = H },
        rested = { x = x, y = 0, w = ext(s.r), h = lanes == "split" and round(H * Construct.XP.splitH) or H },
        banked = { x = x, y = qy, w = s.known and ext(s.q) or 0, h = H - qy },
    }
    if lanes == "full" then
        local q = s.known and share(s.q, 1 - e) or 0
        local qx = at(e + q)
        local rx = at(e + q + share(s.r, max(0, 1 - e - q)))
        out.banked = { x = x, y = 0, w = qx - x, h = H }
        out.rested = { x = qx, y = 0, w = rx - qx, h = H }
    end
    if x > 0 then
        out.trace = { x = 0, y = H - 1, w = x, h = 1 }
        out.head = { x = min(W - 1, x - 1), y = 1, w = 1, h = H - 2 }
    end
    return out
end

-- The experience bar's static draw list (XP contract 4.1, 4.2, 4.5, 6) on a W x H px bar from
-- displayed values s, appended to ctx (Style.XPContext: colors by tint name and the alphas) and
-- returned. The banked lane draws over rested and under the earned fill, only while s.known and
-- with width. The earned fill is two vertical gradients split at round(0.32 H): middle to top
-- stop above, bottom to middle stop below (SetGradient's first color is the bottom). The border
-- is a 1 px ring over every fill; the trace covers its bottom row for 0..x. o: host (the
-- view's id, "xp"), lanes, edge (false: no trace or head).
--
-- Study 036 B (D10): o.look "current" draws each segment as one full-height horizontal gradient
-- from its pair's start to its end (tints xpEarnedA to xpEarnedB, xpBankedA to B, xpRestedA to
-- B). o.border { size, alpha } draws the border inside the bar, size px wide, each pixel its
-- exact share (Construct.Ring), in xpBorder; size or alpha 0 draws none. Without o.border the
-- 1 px ring above draws. o.ticks { count, size, alpha } draws count lines size px wide at
-- i / (count + 1) of W, full height, in xpTick, each pixel its exact share (Construct.Cover).
-- In "current" the segments, ticks, trace and head stay inside every row the border touches, so a row it covers in part shows the track
-- alone and the border is one color all round; list.rim is how many px that takes on each side.
-- The last few XP shapes asked (the live bar and its Settings Preview each have theirs), by key.
local xpShapes, xpOrder, XP_KEEP = {}, {}, 8

local function kept(key, build)
    local v = xpShapes[key]
    if v then return v end
    v = build()
    xpShapes[key] = v
    xpOrder[#xpOrder + 1] = key
    if #xpOrder > XP_KEEP then xpShapes[table.remove(xpOrder, 1)] = nil end
    return v
end

-- The border's pixel runs inside a W by H px bar, size px wide.
local function ring(W, H, size)
    return kept("ring:" .. W .. ":" .. H .. ":" .. size, function()
        local box = { { 0, 0 }, { W, 0 }, { W, H }, { 0, H } }
        return Construct.Ring(box, Construct.Offset(box, -size))
    end)
end

-- Each of n ticks' pixel runs, size px wide, on a W by H px bar.
local function tickLines(W, H, n, size)
    return kept("ticks:" .. W .. ":" .. H .. ":" .. n .. ":" .. size, function()
        local lines = {}
        for i = 1, n do
            local x = W * i / (n + 1)
            local x0, x1 = Construct.Settle(x, size, 0, W)
            lines[i] = Construct.Cover({ { x0, 0, x1, H } })
        end
        return lines
    end)
end

function Construct.XPDrawList(W, H, s, ctx, o)
    o = o or {}
    local P, host, list = Construct.XP.paint, o.host or "xp", ctx or {}
    local alphas = list.alphas or {}
    local g = Construct.XPGeometry(W, H, s, o.lanes)
    local current, file, b = o.look == "current", o.file, o.border
    local rim = current and b and (b.alpha or 0) > 0 and math.ceil((b.size or 0) - 1e-9) or 0
    if 2 * rim >= min(W, H) then rim = 0 end
    list.rim = rim
    local function put(key, part, x, y, w, h, tint, alpha, grad, tex, v0, v1)
        if rim > 0 and part ~= "track" and part ~= "border" then
            local x1, y1 = min(x + w, W - rim), min(y + h, H - rim)
            local top, bottom = v0 or 0, v1 or 1
            x, w = max(x, rim), x1 - max(x, rim)
            local cut = max(y, rim)
            v0, v1 = top + (bottom - top) * (cut - y) / h, top + (bottom - top) * (y1 - y) / h
            y, h = cut, y1 - cut
        end
        if w <= 0 or h <= 0 then return end
        local p = P[part]
        list[#list + 1] = { key = "xp:" .. key, host = host, role = "body", layer = p[1], sub = p[2],
            x = x, y = y, w = w, h = h, alpha = alpha or 1, tint = { a = tint }, grad = grad, file = tex, v0 = v0, v1 = v1 }
    end
    local function across(name) return { "HORIZONTAL", from = name .. "A", to = name .. "B" } end
    put("track", "track", 0, 0, W, H, "xpTrack")
    local r = g.rested
    if current then put("rested", "rested", r.x, r.y, r.w, r.h, "xpRestedB", 1, across("xpRested"), file)
    else put("rested", "rested", r.x, r.y, r.w, r.h, "xpRested", 1, nil, file) end
    if s.known then
        local q = g.banked
        if current then put("banked", "banked", q.x, q.y, q.w, q.h, "xpBankedB", 1, across("xpBanked"), file)
        else put("banked", "banked", q.x, q.y, q.w, q.h, "xpBanked", 1, nil, file) end
    end
    if current then
        put("earned", "earned", 0, 0, g.x, H, "xpEarnedB", 1, across("xpEarned"), file)
    else

        -- Each half shows its own band of a bar texture, which spans the bar's height.

        local split = min(H, round(H * Construct.XP.split))
        put("earnedTop", "earned", 0, 0, g.x, split, "xpTop", 1, { "VERTICAL", from = "xpMid", to = "xpTop" }, file, 0, split / H)
        put("earnedBottom", "earned", 0, split, g.x, H - split, "xpBottom", 1, { "VERTICAL", from = "xpBottom", to = "xpMid" },
            file, split / H, 1)
    end
    local ticks = o.ticks
    if ticks and (ticks.size or 0) > 0 and (ticks.alpha or 0) > 0 then
        for i, runs in ipairs(tickLines(W, H, ticks.count or 9, ticks.size)) do
            for j, it in ipairs(runs) do
                put("tick:" .. i .. ":" .. j, "ticks", it.x, it.y, it.w, it.h, "xpTick", it.a * ticks.alpha)
            end
        end
    end
    if b then
        if (b.size or 0) > 0 and (b.alpha or 0) > 0 then
            for i, it in ipairs(ring(W, H, b.size)) do
                put("border:" .. i, "border", it.x, it.y, it.w, it.h, "xpBorder", it.a * b.alpha)
            end
        end
    else
        local ba = alphas.border
        put("borderTop", "border", 0, 0, W, 1, "xpBorder", ba)
        put("borderBottom", "border", 0, H - 1, W, 1, "xpBorder", ba)
        put("borderLeft", "border", 0, 1, 1, H - 2, "xpBorder", ba)
        put("borderRight", "border", W - 1, 1, 1, H - 2, "xpBorder", ba)
    end
    if o.edge ~= false and g.trace then
        local t, h = g.trace, g.head
        put("trace", "trace", t.x, t.y - rim, t.w, t.h, "xpEdge", alphas.trace)
        put("head", "head", h.x, h.y, h.w, h.h, "xpEdge", alphas.head)
    end
    return list
end

-- Experience bar motion (XP contract 4.6): glide ms and the rollover's two phase shares.
Construct.XP_MOTION = { glide = 1500, phase1 = 0.35, phase2 = 0.65 }

local XP_KEYS = { "e", "r", "q" }

local function copy(t)
    local o = {}
    for k, v in pairs(t) do o[k] = v end
    return o
end

local function easeOut(p) return 1 - (1 - p) ^ 3 end

local Motion = {}
Motion.__index = Motion

-- Experience bar motion with an injected clock. Snapshots are { e, r, q, max, level, known,
-- rep }; shown holds the displayed values. Apply and Frame take the time in ms and return
-- true while the caller's driver must run. No frame, no OnUpdate. glide in ms (default
-- 1500); motionOn false sets every change at once.
function Construct.XPMotion(snapshot, glide, motionOn)
    return setmetatable({ truth = copy(snapshot), shown = copy(snapshot), tracks = {},
        glide = glide or Construct.XP_MOTION.glide, on = motionOn ~= false }, Motion)
end

-- The glide in force: 0 with motion off.
function Motion:Ms()
    return (self.on and self.glide > 0) and self.glide or 0
end

-- True while a track runs or a rollover waits to wrap.
function Motion:Running()
    return next(self.tracks) ~= nil or self.pending ~= nil
end

-- Moves each track to its eased value at now; a finished track lands on its target.
function Motion:Sample(now)
    for key, t in pairs(self.tracks) do
        local p = max(0, min((now - t.start) / t.ms, 1))
        if p >= 1 then
            self.shown[key], self.tracks[key] = t.to, nil
        else
            self.shown[key] = t.from + (t.to - t.from) * easeOut(p)
        end
    end
end

-- A changed target restarts its track from the displayed value; an unchanged one keeps its
-- clock.
function Motion:StartTracks(target, now, ms)
    for _, key in ipairs(XP_KEYS) do
        local t = self.tracks[key]
        if not (t and t.to == target[key]) then
            if self.shown[key] == target[key] or ms <= 0 then
                self.tracks[key], self.shown[key] = nil, target[key]
            else
                self.tracks[key] = { from = self.shown[key], to = target[key], start = now, ms = ms }
            end
        end
    end
end

-- Banked visibility applies at once. Unknown clears the banked track and shows zero.
function Motion:ApplyKnown(target)
    self.shown.known = target.known
    if not target.known then self.tracks.q, self.shown.q = nil, 0 end
end

-- A new game snapshot. A level up by one fills to the old requirement over 35% of the
-- glide, then wraps and fills the new level over 65%. Several levels snap, then fill.
-- Motion off and a switch between XP and reputation apply at once. pending holds the
-- rollover's destination and its glide.
function Motion:Apply(target, now)
    self:Sample(now)
    local old = self.truth
    self.truth = copy(target)
    local ms = self:Ms()
    if ms == 0 or old.rep ~= target.rep then
        self.pending, self.tracks, self.shown = nil, {}, copy(target)
        return false
    end
    if self.pending then
        self:ApplyKnown(target)
        self.pending.next = copy(target)
        return true
    end
    if old.level ~= target.level and not target.rep then
        self.tracks = {}
        if target.level == old.level + 1 then
            self:ApplyKnown(target)
            self.pending = { next = copy(target), ms = ms }
            local s = self.shown
            self:StartTracks({ e = s.max, r = s.r, q = s.q }, now, Construct.XP_MOTION.phase1 * ms)
        else
            self.shown = copy(target)
            self.shown.e = 0
            self:StartTracks(target, now, ms)
        end
    else
        self:ApplyKnown(target)
        self.shown.max, self.shown.level = target.max, target.level
        self:StartTracks(target, now, ms)
    end
    return self:Running()
end

-- One driver tick. Ends a rollover's first phase once e has landed; phase 2 uses the
-- stored glide.
function Motion:Frame(now)
    self:Sample(now)
    local pending = self.pending
    if pending and not self.tracks.e then
        self.pending, self.tracks = nil, {}
        self.shown = copy(pending.next)
        self.shown.e = 0
        self:StartTracks(pending.next, now, Construct.XP_MOTION.phase2 * pending.ms)
    end
    return self:Running()
end

-- Global motion or the glide changed. With no glide left, a running glide stops on the
-- latest snapshot.
function Motion:SetMotion(on, glide)
    self.on, self.glide = on, glide or self.glide
    if self:Ms() == 0 then self.pending, self.tracks, self.shown = nil, {}, copy(self.truth) end
    return self:Running()
end

-- == Study 027 V2 material (docs/tasks/player-v2-health-plan.md) ==
--
-- Pure math for Render.Material. Lengths are physical px, y down from the chassis's top left.

-- The rows (or columns) a band from c - w / 2 to c + w / 2 touches, each { i, a } with a the
-- share of the row the band covers. A 1.25 px stroke on a whole-pixel edge is two rows at
-- 0.625; a 1.5 px stroke centered on 27.5 is 0.25, 1, 0.25.
function Construct.StrokeRows(c, w)
    local lo, hi = c - w / 2, c + w / 2
    local out = {}
    if w <= 0 then return out end
    for i = floor(lo), math.ceil(hi) - 1 do
        local a = min(hi, i + 1) - max(lo, i)
        if a > 1e-9 then out[#out + 1] = { i, a } end
    end
    return out
end

-- The area of the intersection of rects (each { x0, y0, x1, y1 }) with the pixel at x, y.
local function overlap(set, x, y)
    local x0, y0, x1, y1 = x, y, x + 1, y + 1
    for _, r in ipairs(set) do
        x0, y0, x1, y1 = max(x0, r[1]), max(y0, r[2]), min(x1, r[3]), min(y1, r[4])
        if x1 <= x0 or y1 <= y0 then return 0 end
    end
    return (x1 - x0) * (y1 - y0)
end

-- The share of the pixel at x, y the union of rects covers, by inclusion and exclusion.
local function union(rects, x, y)
    local n, a = #rects, 0
    for mask = 1, 2 ^ n - 1 do
        local set, k, m = {}, 0, mask
        for i = 1, n do
            if m % 2 == 1 then
                k = k + 1
                set[k] = rects[i]
            end
            m = floor(m / 2)
        end
        local s = overlap(set, x, y)
        if s > 0 then a = a + (k % 2 == 1 and s or -s) end
    end
    return a
end

-- A line size px thick centered at c, as the span it draws, moved as little as it takes to fill the pixel c lies in (one
-- under 1 px: to lie inside it), so 100% opacity draws one row in full. On a pixel edge that is the pixel before it, above or
-- left. The pixel depends on c alone, so two boxes that share an edge draw their borders on one row.
-- lo, hi: the room the line keeps inside, as the space between a border's two sides. One too thick for its room ignores it.
function Construct.Settle(c, size, lo, hi)
    local half = size / 2
    if lo and hi - lo >= size - 1e-9 then c = max(lo + half, min(hi - half, c)) else lo = nil end
    local p = math.ceil(c - 1e-9) - 1
    if lo then
        local first, last = math.ceil(lo - 1e-9), floor(hi + 1e-9) - 1
        if first <= last then p = max(first, min(last, p)) end
    end
    local up, down = p - (c - half), p + 1 - (c + half)
    c = c + max(min(up, down), min(0, max(up, down)))
    return c - half, c + half
end

-- The rows (or columns) a straight side of a border size px wide covers, in px from the box's edge, down and right positive: { from,
-- to } the rows it fills, a their strength (under 1 px one row, at size), before and after the covered share of the row on either
-- side of them. It lies as BorderRing's sides do (Construct.Settle); inside: wholly inside the box, far its right or bottom side.
function Construct.Band(size, inside, far)
    local lo, hi
    if inside then
        lo, hi = far and -size or 0, far and 0 or size
    else
        lo, hi = Construct.Settle(0, size)
    end
    local from, to = math.ceil(lo - 1e-9), floor(hi + 1e-9)
    if to <= from then
        from = floor(lo + 1e-9)
        return { from = from, to = from + 1, a = min(1, size), before = 0, after = 0 }
    end
    local function part(v) return v > 1e-9 and v or 0 end
    return { from = from, to = to, a = 1, before = part(from - lo), after = part(hi - to) }
end

-- The same for the left or top side of a box on the screen's own left or top edge, where the pixel before the edge is off the screen: the
-- right and bottom sides' rows, mirrored.
function Construct.ScreenBand(size, inside)
    local b = Construct.Band(size, inside, true)
    return { from = 0 - b.to, to = 0 - b.from, a = b.a, before = b.after, after = b.before }
end

-- The pixels the union of rects { x0, y0, x1, y1 } covers, as rects { x, y, w, h, a } with a
-- the covered share. Each pixel is in one rect, so overlapping strokes draw once. Runs of
-- equal coverage join along a row, then equal runs join down the rows.
function Construct.Cover(rects)
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, r in ipairs(rects) do
        x0, y0, x1, y1 = min(x0, floor(r[1])), min(y0, floor(r[2])), max(x1, math.ceil(r[3])), max(y1, math.ceil(r[4]))
    end
    -- Columns where a rect's edge falls; between two of them every pixel of a row has the same
    -- coverage, so one pixel stands for the span.

    local cuts, seen = {}, {}
    local function cut(x)
        if x >= x0 and x <= x1 and not seen[x] then
            seen[x] = true
            cuts[#cuts + 1] = x
        end
    end
    cut(x0)
    cut(x1)
    for _, r in ipairs(rects) do
        cut(floor(r[1]))
        cut(floor(r[1]) + 1)
        cut(math.ceil(r[3]) - 1)
        cut(math.ceil(r[3]))
    end
    table.sort(cuts)
    local out, open = {}, {}
    for y = y0, y1 - 1 do
        local row, near = {}, {}
        for _, r in ipairs(rects) do
            if r[2] < y + 1 and r[4] > y and r[3] > r[1] then near[#near + 1] = r end
        end
        local run
        local function close()
            if not (run and run.a > 1e-9) then return end
            local key = run.x .. ":" .. run.w .. ":" .. floor(run.a * 1e6 + 0.5)
            local up = open[key]
            if up and up.y + up.h == y then
                up.h = up.h + 1
                row[key] = up
            else
                out[#out + 1] = run
                row[key] = run
            end
        end
        for i = 1, #cuts - 1 do
            local x, span = cuts[i], cuts[i + 1] - cuts[i]
            local hit = {}
            for _, r in ipairs(near) do
                if r[1] < x + 1 and r[3] > x then hit[#hit + 1] = r end
            end
            local a = #hit > 0 and union(hit, x, y) or 0
            if run and math.abs(run.a - a) < 1e-9 then
                run.w = run.w + span
            else
                close()
                run = { x = x, y = y, w = span, h = 1, a = a }
            end
        end
        close()
        open = row
    end
    return out
end

-- The glow past the fill's edge (plan "Target" 5). The source blurs with stdDeviation sigma =
-- strength / 100 x factor px, which the browser draws as the Filter Effects spec's three box
-- blurs of n = floor(sigma x 3 sqrt(2 pi) / 4 + 0.5) px. The glow image holds that blur's
-- profile as a smooth curve of the same spread, three boxes of box = sqrt(n^2 - 1) px (box =
-- sigma x 3 sqrt(2 pi) / 4 under n = 2), reaching 1.5 box px. Three quads stack down the
-- chassis h px tall: two caps 1.5 box tall that fall off toward the top and bottom edge, and a
-- middle at full strength. v0 and v1 are the rows of the image each quad shows (0 the chassis
-- edge, 1 full). Caps that would meet split the height. Strength 0 or less is no glow; every
-- strength above it draws. scale is px per reference px (1 when nil): the reach scales with it.
local BOX = 3 * math.sqrt(2 * math.pi) / 4

function Construct.GlowQuads(strength, h, factor, scale)
    if type(strength) ~= "number" or strength <= 0 or h <= 0 then return nil end
    local s = strength / 100 * factor
    local n = floor(s * BOX + 0.5)
    local box = (n >= 2 and math.sqrt(n * n - 1) or s * BOX) * (scale or 1)
    local w = 1.5 * box
    local cap = min(w, h / 2)
    local v = cap / w
    return {
        sigma = s, box = box, w = w, cap = cap,
        quads = {
            { y = 0, h = cap, v0 = 0, v1 = v },
            { y = cap, h = h - 2 * cap, v0 = 1, v1 = 1 },
            { y = h - cap, h = cap, v0 = v, v1 = 0 },
        },
    }
end

-- The cast's leading glow (Study 030-B E): a box Construct.LEAD.width reference px wide on the
-- fill's free end, blurred by the source's stdDeviation Construct.LEAD.sigma, drawn as the browser
-- draws it (three boxes of box px, as Construct.GlowQuads). Media.SHAPES.leadGlow holds that
-- shape: across u the blurred box from -(width / 2 + 1.5 box) to its other end, along v the
-- falloff to the chassis's edge (0.5 at the edge row, 1 at 1.5 box). size is the box's width in
-- reference px; the blur scales with it, so the image keeps its shape. Three quads stack down the
-- chassis h px tall as GlowQuads' do: w is their width, centered on the edge; caps that would
-- meet split the height. Nil at size 0 or less.
Construct.LEAD = { width = 10, sigma = 3 }

function Construct.LeadBox(sigma)
    local n = floor(sigma * BOX + 0.5)
    return n >= 2 and math.sqrt(n * n - 1) or sigma * BOX
end

function Construct.LeadGlow(size, h, scale)
    if type(size) ~= "number" or size <= 0 or h <= 0 then return nil end
    local L = Construct.LEAD
    local f = size / L.width * (scale or 1)
    local box = Construct.LeadBox(L.sigma) * f
    local reach = 1.5 * box
    local w = L.width * f + 2 * reach
    local cap = min(reach, h / 2)
    local v = cap / reach
    return {
        box = box, w = w, cap = cap,
        quads = {
            { y = 0, h = cap, v0 = 0, v1 = v },
            { y = cap, h = h - 2 * cap, v0 = 1, v1 = 1 },
            { y = h - cap, h = cap, v0 = v, v1 = 0 },
        },
    }
end

-- The protected cast's hatch (Study 030-C C): lines Construct.HATCH.pitch reference px apart,
-- turned by angle degrees, each width wide in the source's pattern and clipped to its tile as the
-- browser draws a pattern. Media.SHAPES.hatch is one period of it across and down; the period in
-- px for a pitch of p px is p / |cos angle| across and p / |sin angle| down.
Construct.HATCH = { pitch = 6, width = 1.3, angle = -35 }

function Construct.HatchPeriod(p)
    local a = math.rad(Construct.HATCH.angle)
    return p / math.abs(math.cos(a)), p / math.abs(math.sin(a))
end

-- The interrupted cast's fault line (Study 030-C D: M6 12 H192, 2 px): on a W by H px chassis,
-- inset px in from each end, its middle bottom px over the chassis's bottom, width px thick, each
-- in reference px times k. { x, y, w, h } in px from the chassis's top left; nil when nothing
-- is left.
function Construct.FaultLine(W, H, k, o)
    local t = (o.width or 0) * k
    local x0, x1 = (o.inset or 0) * k, W - (o.inset or 0) * k
    local c = H - (o.bottom or 0) * k
    if t <= 0 or x1 <= x0 then return nil end
    return { x = x0, y = c - t / 2, w = x1 - x0, h = t }
end

-- The slant mask's image size for a mask px screen px across: the smallest image of
-- Construct.SLANT_SIZES that keeps about one texel to a pixel.
Construct.SLANT_SIZES = { 16, 32, 64, 128 }

function Construct.SlantSize(px)
    local sizes = Construct.SLANT_SIZES
    for _, n in ipairs(sizes) do
        if px < n * 1.4142 then return n end
    end
    return sizes[#sizes]
end

-- How long a flash shows: it starts at 1, drops by decay a second, and shows while it is
-- above threshold.
function Construct.FlashTime(decay, threshold)
    if type(decay) ~= "number" or decay <= 0 then return 0 end
    return max(0, 1 - (threshold or 0)) / decay
end

-- == Exact outlines: convex polygons, mitered offsets and their pixel coverage ==

local function signedArea(pts)
    local a = 0
    for i = 1, #pts do
        local p, q = pts[i], pts[i % #pts + 1]
        a = a + p[1] * q[2] - q[1] * p[2]
    end
    return a / 2
end

-- Convex polygon pts (each { x, y }) as its sides' lines { a, b, c, lo, hi }: a x + b y + c is
-- 0 or more inside, and lo and hi are its least and greatest rise over a unit pixel.
local function sides(pts)
    local turn = signedArea(pts) > 0 and 1 or -1
    local out = {}
    for i = 1, #pts do
        local p, q = pts[i], pts[i % #pts + 1]
        local a, b = (p[2] - q[2]) * turn, (q[1] - p[1]) * turn
        out[i] = { a, b, -(a * p[1] + b * p[2]), min(a, 0) + min(b, 0), max(a, 0) + max(b, 0) }
    end
    return out
end

-- The pixel square at x, y cut by the inside of line s.
local function clipLine(pts, s)
    local out = {}
    local n = #pts
    local a, b, c = s[1], s[2], s[3]
    for i = 1, n do
        local p, q = pts[i], pts[i % n + 1]
        local pa, qa = a * p[1] + b * p[2] + c, a * q[1] + b * q[2] + c
        if pa >= 0 then out[#out + 1] = p end
        if (pa >= 0) ~= (qa >= 0) then
            local t = pa / (pa - qa)
            out[#out + 1] = { p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t }
        end
    end
    return out
end

-- The area of the pixel at x, y inside the polygon with sides ls (sides). A pixel wholly on one
-- side of every line takes no clipping.
local function areaIn(ls, x, y)
    local cut
    for i = 1, #ls do
        local s = ls[i]
        local v = s[1] * x + s[2] * y + s[3]
        if v + s[5] <= 0 then return 0 end
        if v + s[4] < 0 then
            cut = cut or {}
            cut[#cut + 1] = s
        end
    end
    if not cut then return 1 end
    local c = { { x, y }, { x + 1, y }, { x + 1, y + 1 }, { x, y + 1 } }
    for i = 1, #cut do
        c = clipLine(c, cut[i])
        if #c < 3 then return 0 end
    end
    local a = 0
    for i = 1, #c do
        local p, q = c[i], c[i % #c + 1]
        a = a + p[1] * q[2] - q[1] * p[2]
    end
    return math.abs(a) / 2
end

-- What lies inside every side of convex polygon pts moved out by o (Construct.Offset's), with each
-- repeated corner dropped. Nil when nothing is left.
local function inside(pts, o)
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, p in ipairs(pts) do
        x0, y0, x1, y1 = min(x0, p[1]), min(y0, p[2]), max(x1, p[1]), max(y1, p[2])
    end
    local room = 1
    if type(o) == "table" then for _, d in ipairs(o) do room = max(room, d) end end
    local out = { { x0 - room, y0 - room }, { x1 + room, y0 - room }, { x1 + room, y1 + room }, { x0 - room, y1 + room } }
    for i, s in ipairs(sides(pts)) do
        local len = math.sqrt(s[1] * s[1] + s[2] * s[2])
        out = clipLine(out, { s[1], s[2], s[3] + (type(o) == "table" and o[i] or o) * len })
        if #out < 3 then return nil end
    end
    local kept = {}
    for i = 1, #out do
        local p, q = out[i], out[i % #out + 1]
        if math.abs(p[1] - q[1]) > 1e-9 or math.abs(p[2] - q[2]) > 1e-9 then kept[#kept + 1] = p end
    end
    if #kept < 3 or math.abs(signedArea(kept)) < 1e-9 then return nil end
    return kept
end

-- Convex polygon pts moved out by o (in when o is negative): each side's line moves o along its
-- outward normal and each corner is where the two moved lines meet (a miter join). Moved in,
-- a short side the offset uses up (a small bevel under a thick stroke) drops out, and its
-- neighbors meet in a square corner. o may be a list, one move for each side from its corner on.
-- Nil when the polygon turns over (an inner outline thicker than the body).
function Construct.Offset(pts, o)
    local n = #pts
    local turn = signedArea(pts) > 0 and 1 or -1
    local moves, lowest = type(o) == "table" and o or nil, math.huge
    local lines = {}
    for i = 1, n do
        local p, q = pts[i], pts[i % n + 1]
        local dx, dy = q[1] - p[1], q[2] - p[2]
        local len = math.sqrt(dx * dx + dy * dy)
        local nx, ny = dy / len * turn, -dx / len * turn
        local d = moves and moves[i] or o
        lowest = min(lowest, d)
        lines[i] = { p[1] + nx * d, p[2] + ny * d, dx, dy }
    end
    local out = {}
    for i = 1, n do
        local a, b = lines[(i - 2) % n + 1], lines[i]
        local den = a[3] * b[4] - a[4] * b[3]
        if math.abs(den) < 1e-12 then return nil end
        local t = ((b[1] - a[1]) * b[4] - (b[2] - a[2]) * b[3]) / den
        out[i] = { a[1] + a[3] * t, a[2] + a[4] * t }
    end

    -- A side whose moved stretch runs backwards is used up: the miter corners cross there.

    if lowest < 0 then
        for i = 1, n do
            local p, q, l = out[i], out[i % n + 1], lines[i]
            if (q[1] - p[1]) * l[3] + (q[2] - p[2]) * l[4] < 0 then return inside(pts, o) end
        end
    end
    if signedArea(out) * signedArea(pts) <= 0 then return nil end
    return out
end

-- The pixels between convex outline outer and convex outline inner (inside outer; nil for
-- none), as rects { x, y, w, h, a } with a the exact share covered. Within a row a pixel is
-- evaluated once per span between the columns an edge crosses; equal runs join down the rows.
function Construct.Ring(outer, inner)
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, p in ipairs(outer) do
        x0, y0, x1, y1 = min(x0, p[1]), min(y0, p[2]), max(x1, p[1]), max(y1, p[2])
    end
    x0, y0, x1, y1 = floor(x0), floor(y0), math.ceil(x1), math.ceil(y1)
    local outerSides, innerSides = sides(outer), inner and sides(inner)
    local out, open = {}, {}
    for y = y0, y1 - 1 do
        local seen, cuts = {}, {}
        local function cut(x)
            x = max(x0, min(x1, x))
            if not seen[x] then
                seen[x] = true
                cuts[#cuts + 1] = x
            end
        end
        cut(x0)
        cut(x1)
        for _, poly in ipairs({ outer, inner }) do
            for i = 1, #poly do
                local p, q = poly[i], poly[i % #poly + 1]
                if math.abs(q[2] - p[2]) > 1e-9 then

                    -- A slanted or upright side: every column it crosses in this row stands alone.

                    local ta = (y - p[2]) / (q[2] - p[2])
                    local tb = (y + 1 - p[2]) / (q[2] - p[2])
                    local lo, hi = max(0, min(ta, tb)), min(1, max(ta, tb))
                    if hi >= lo then
                        local xa, xb = p[1] + (q[1] - p[1]) * lo, p[1] + (q[1] - p[1]) * hi
                        for c = floor(min(xa, xb)), floor(max(xa, xb)) do
                            cut(c)
                            cut(c + 1)
                        end
                    end
                elseif p[2] >= y and p[2] <= y + 1 then
                    for _, x in ipairs({ p[1], q[1] }) do
                        cut(floor(x))
                        cut(floor(x) + 1)
                    end
                end
            end
        end
        table.sort(cuts)
        local row, run = {}, nil
        local function close()
            if not (run and run.a > 1e-9) then return end
            local key = run.x .. ":" .. run.w .. ":" .. floor(run.a * 1e6 + 0.5)
            local up = open[key]
            if up and up.y + up.h == y then
                up.h = up.h + 1
                row[key] = up
            else
                out[#out + 1] = run
                row[key] = run
            end
        end
        for i = 1, #cuts - 1 do
            local x, span = cuts[i], cuts[i + 1] - cuts[i]
            local a = areaIn(outerSides, x, y) - (innerSides and areaIn(innerSides, x, y) or 0)
            if a < 1e-9 then a = 0 end
            if run and math.abs(run.a - a) < 1e-9 then
                run.w = run.w + span
            else
                close()
                run = { x = x, y = y, w = span, h = 1, a = a }
            end
        end
        close()
        open = row
    end
    return out
end

-- The chassis's two ends from its angle and shape. The angle is cut px on the left end, or the
-- right when mirror; shape (nil: none) is { lean, tail }: lean "top" or "bottom" is the corner
-- the angle cuts ("top"), tail { cut, lean } the other end's own angle in px ("bottom" by
-- default; cut 0 or nil: square). Returns lc, lt, rc, rt: each end's cut and whether it cuts the
-- top corner.
function Construct.Ends(cut, mirror, shape)
    local s = shape or {}
    local t = s.tail or {}
    local mc, mt = cut or 0, s.lean ~= "bottom"
    local tc, tt = max(0, t.cut or 0), t.lean == "top"
    if mirror then return tc, tt, mc, mt end
    return mc, mt, tc, tt
end

-- A key for a shape: equal keys draw the same ends.
function Construct.ShapeKey(shape)
    if not shape then return "" end
    local t = shape.tail or {}
    local key = (shape.lean or "top") .. "/" .. (t.cut or 0) .. "/" .. (t.lean or "bottom")
    if (shape.inset or 0) > 0 then key = key .. "/i" .. shape.inset end
    if shape.corner then key = key .. "/c" end
    return key
end

-- How far in from its own side each end of the chassis stands, in px: shape.inset (0 when left
-- out) on the angled end, so an angle can start between two px while the chassis's box stays
-- whole px. Returns the left end's and the right end's.
function Construct.Insets(mirror, shape)
    local e = shape and shape.inset or 0
    if e <= 0 then return 0, 0 end
    if mirror then return 0, e end
    return e, 0
end

-- The V2 chassis on a W by H px body cut by an angle cut px wide at the top left (the top right
-- when mirror; shape as Construct.Ends and Construct.Insets): its corners, clockwise from the top
-- left. An angle slants across its whole end. With shape.corner each cut is a 45 degree corner
-- instead, cut px along both sides (Study 058-C-R2's portrait bevel), and a cut corner has two
-- vertices.
function Construct.Chassis(W, H, cut, mirror, shape)
    local lc, lt, rc, rt = Construct.Ends(cut, mirror, shape)
    if shape and shape.corner then
        local pts = {}
        local function add(x, y) pts[#pts + 1] = { x, y } end
        if lt and lc > 0 then add(0, lc); add(lc, 0) else add(0, 0) end
        if rt and rc > 0 then add(W - rc, 0); add(W, rc) else add(W, 0) end
        if not rt and rc > 0 then add(W, H - rc); add(W - rc, H) else add(W, H) end
        if not lt and lc > 0 then add(lc, H); add(0, H - lc) else add(0, H) end
        return pts
    end
    local li, ri = Construct.Insets(mirror, shape)
    return { { (lt and lc or 0) + li, 0 }, { (rt and W - rc or W) - ri, 0 }, { (rt and W or W - rc) - ri, H },
        { (lt and 0 or lc) + li, H } }
end

-- The chassis as { x0, y0, x1, y1 } when it is an upright rectangle (no angle, no corner), else nil.
-- Its four vertices must be the rectangle's four distinct corners, each edge horizontal or
-- vertical. A repeated vertex, a zero side or a slanted edge takes the ring scan.
local function uprightRect(pts)
    if #pts ~= 4 then return nil end
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, p in ipairs(pts) do
        x0, y0, x1, y1 = min(x0, p[1]), min(y0, p[2]), max(x1, p[1]), max(y1, p[2])
    end
    if not (x1 > x0 and y1 > y0) then return nil end
    local seen = {}
    for i, p in ipairs(pts) do
        local x, y = p[1], p[2]
        if (x ~= x0 and x ~= x1) or (y ~= y0 and y ~= y1) then return nil end
        local corner = (x == x0 and 0 or 1) + (y == y0 and 0 or 2)
        if seen[corner] then return nil end
        seen[corner] = true
        local q = pts[i % 4 + 1]
        if (q[1] == x) == (q[2] == y) then return nil end
    end
    return { x0, y0, x1, y1 }
end

-- The rectangle x0, y0 to x1, y1, or nil when it is empty.
local function rectOf(x0, y0, x1, y1)
    if x1 - x0 <= 1e-9 or y1 - y0 <= 1e-9 or (x1 - x0) * (y1 - y0) < 1e-9 then return nil end
    return { x0, y0, x1, y1 }
end

-- How far each side of convex polygon pts moves out (Construct.Offset's lists) to the outer and the inner edge of a stroke
-- size px wide, centered offset px outside it. An upright or level side settles on its pixel (Construct.Settle); a slanted
-- one stays.
local function strokeSides(pts, size, offset)
    local turn = signedArea(pts) > 0 and 1 or -1
    local far, near = {}, {}
    for i = 1, #pts do
        local p, q = pts[i], pts[i % #pts + 1]
        local dx, dy = q[1] - p[1], q[2] - p[2]
        far[i], near[i] = offset + size / 2, offset - size / 2
        if (dx == 0) ~= (dy == 0) then
            local at = dy == 0 and p[2] or p[1]
            local out = (dy == 0 and -dx or dy) * turn > 0 and 1 or -1
            local a, b = Construct.Settle(at + out * offset, size)
            if out > 0 then far[i], near[i] = b - at, a - at else far[i], near[i] = at - a, at - b end
        end
    end
    return far, near
end

-- How much of the pixel span [c, c + 1) lies in [a, b].
local function spanIn(a, b, c) return max(0, min(b, c + 1) - max(a, c)) end

-- The columns (or rows) from lo to hi where a pixel's share can change: each edge's pixel and
-- the one after it, in order.
local function breaks(lo, hi, edges)
    local seen, out = { [lo] = true, [hi] = true }, { lo, hi }
    for _, e in ipairs(edges) do
        for _, c in ipairs({ floor(e), floor(e) + 1 }) do
            c = max(lo, min(hi, c))
            if not seen[c] then
                seen[c] = true
                out[#out + 1] = c
            end
        end
    end
    table.sort(out)
    return out
end

-- Construct.Ring for two upright rectangles (inner nil for none). It covers each pixel as the scan
-- does, up to floating-point error, though its strips can split differently. A pixel's share is
-- its column's share times its row's, so it is read once for each span between the columns and
-- rows an edge crosses: the work does not grow with the size.
local function rectRing(outer, inner)
    local X0, Y0, X1, Y1 = floor(outer[1]), floor(outer[2]), math.ceil(outer[3]), math.ceil(outer[4])
    local xe, ye = { outer[1], outer[3] }, { outer[2], outer[4] }
    if inner then
        xe[3], xe[4], ye[3], ye[4] = inner[1], inner[3], inner[2], inner[4]
    end
    local cols, rowsAt = breaks(X0, X1, xe), breaks(Y0, Y1, ye)
    local out, open = {}, {}
    for j = 1, #rowsAt - 1 do
        local y, n = rowsAt[j], rowsAt[j + 1] - rowsAt[j]
        local oy = spanIn(outer[2], outer[4], y)
        local iy = inner and spanIn(inner[2], inner[4], y) or 0
        local row, run = {}, nil
        local function close()
            if not (run and run.a > 1e-9) then return end
            local key = run.x .. ":" .. run.w .. ":" .. floor(run.a * 1e6 + 0.5)
            local up = open[key]
            if up and up.y + up.h == y then
                up.h = up.h + 1
                row[key] = up
            else
                out[#out + 1] = run
                row[key] = run
            end
        end
        for i = 1, #cols - 1 do
            local x, span = cols[i], cols[i + 1] - cols[i]
            local a = spanIn(outer[1], outer[3], x) * oy - (inner and spanIn(inner[1], inner[3], x) * iy or 0)
            if a < 1e-9 then a = 0 end
            if run and math.abs(run.a - a) < 1e-9 then
                run.w = run.w + span
            else
                close()
                run = { x = x, y = y, w = span, h = 1, a = a }
            end
        end
        close()

        -- The span's other rows are the same row again, each joining the one above.

        for _, r in pairs(row) do r.h = r.h + n - 1 end
        open = row
    end
    return out
end

-- The border's pixels on a W by H px chassis cut by a cut px angle (mirrored when mirror; shape
-- as Construct.Ends), size px wide and centered offset px outside its outline. A straight side fills its whole pixel
-- (Construct.Settle), and an angled one is centered. The last few shapes are kept for reuse. Callers only read.
-- screen: which sides of a square chassis lie on the screen's own edge, "t", "l" or "tl" (Construct.ScreenBand; nil: none).
local rings, ringOrder = {}, {}
Construct.RING_KEEP = 16

function Construct.BorderRing(W, H, cut, size, mirror, shape, offset, screen)
    local key = W .. ":" .. H .. ":" .. cut .. ":" .. size .. (mirror and ":m" or "") .. ":" .. Construct.ShapeKey(shape)
    offset = offset or 0
    if offset ~= 0 then key = key .. ":o" .. offset end
    if screen then key = key .. ":" .. screen end
    local ring = rings[key]
    if ring then return ring end
    local body = Construct.Chassis(W, H, cut, mirror, shape)
    local rect = uprightRect(body)
    if rect then
        local function first(c, side)
            if not (screen and screen:find(side)) then return Construct.Settle(c, size) end
            local a, b = Construct.Settle(0 - c, size)
            return 0 - b, 0 - a
        end
        local l0, l1 = first(rect[1] - offset, "l")
        local t0, t1 = first(rect[2] - offset, "t")
        local r0, r1 = Construct.Settle(rect[3] + offset, size)
        local b0, b1 = Construct.Settle(rect[4] + offset, size)
        local outer = rectOf(l0, t0, r1, b1)
        ring = outer and rectRing(outer, rectOf(l1, t1, r0, b0)) or {}
    else
        local far, near = strokeSides(body, size, offset)
        local outer = Construct.Offset(body, far)
        ring = outer and Construct.Ring(outer, Construct.Offset(body, near)) or {}
    end
    rings[key] = ring
    ringOrder[#ringOrder + 1] = key
    if #ringOrder > Construct.RING_KEEP then rings[table.remove(ringOrder, 1)] = nil end
    return ring
end

-- The border's pixels (Construct.BorderRing, the angle at the top left) cut at column at into
-- two stretches: what lies left of it and what lies right of it. A run across the column is
-- split there. With at nil the whole ring is the left stretch. The joined swing housing draws
-- each hand's pigment on its own stretch (Study 030 E2-C).
function Construct.SplitRing(W, H, cut, size, at)
    local left, right = {}, {}
    for _, r in ipairs(Construct.BorderRing(W, H, cut, size)) do
        local x1 = r.x + r.w
        if not at or x1 <= at then
            left[#left + 1] = r
        elseif r.x >= at then
            right[#right + 1] = r
        else
            left[#left + 1] = { x = r.x, y = r.y, w = at - r.x, h = r.h, a = r.a }
            right[#right + 1] = { x = at, y = r.y, w = x1 - at, h = r.h, a = r.a }
        end
    end
    return left, right
end

-- The V2 chassis's strokes on a W by H px body with a cut px top-left angle, as a draw list for
-- Render.Execute. o: host, prefix, border { size, alpha, offset }, identity { kind, weight, alpha,
-- inset } (kind "underline" or "spine", anything else none). The identity stroke runs from the
-- cut to the end, whole and between the border's two sides where it fits, cut to the chassis where not; at any x from the cut
-- on, the chassis spans its full height. The border is the source's polygon stroke: centered on
-- the chassis's outline, its corners mitered (the angle's sharp corner included), each pixel
-- the exact share of the ring between the outline moved out and in by half the size
-- (Construct.BorderRing). Tints are "matBorder" and "matIdentity"; o.name and o.tint name the
-- border's keys and tint instead (the flash's own outline). o.mirror puts the angle at the top
-- right and o.shape gives the ends their lean and second cut (Construct.Ends). identity.span
-- sets the identity stroke's ends: "chassis" runs it where the chassis is full height, "inset"
-- also keeps it cut px in at a square end. Mirrored it is "inset" unless set, as the reference's
-- mirrored probe draws it (studio/study028/reference/Health-028.html); else "chassis". screen: Construct.BorderRing's.
function Construct.MaterialStrokes(W, H, cut, o)
    local list = {}
    local host, prefix = o.host, o.prefix or "mat"
    local function add(name, runs, alpha, sub, tint)
        for i, it in ipairs(runs) do
            list[#list + 1] = { key = prefix .. ":" .. name .. ":" .. i, host = host, role = "body", layer = "ARTWORK",
                sub = sub, x = it.x, y = it.y, w = it.w, h = it.h, alpha = it.a * alpha, tint = { a = tint } }
        end
    end
    local id = o.identity
    if id and (id.alpha or 0) > 0 and (id.weight or 0) > 0 and (id.kind == "underline" or id.kind == "spine") then
        local c = id.kind == "underline" and H - id.inset or id.inset
        local y0, y1 = Construct.Settle(c, id.weight, Construct.BorderRoom(H, o.border, id.weight))
        y0, y1 = max(0, y0), min(H, y1)
        local lc, _, rc = Construct.Ends(cut, o.mirror, o.shape)
        local span = id.span or (o.mirror and "inset" or "chassis")
        local x0, x1 = lc, W - rc
        if span == "inset" then x0, x1 = max(x0, cut), min(x1, W - cut) end
        if y1 > y0 and x1 > x0 then add(id.kind, Construct.Cover({ { x0, y0, x1, y1 } }), id.alpha, 1, "matIdentity") end
    end
    local b = o.border
    if b and (b.size or 0) > 0 and (b.alpha or 0) > 0 then
        add(o.name or "border", Construct.BorderRing(W, H, cut, b.size, o.mirror, o.shape, b.offset, o.screen), b.alpha, 2,
            o.tint or "matBorder")
    end
    return list
end

-- The rows, from and to, that border { size, alpha } (nil: none) leaves clear on an H px tall box for a line size px thick:
-- the whole box when it does not fit between them.
function Construct.BorderRoom(H, border, size)
    local rim = border and (border.alpha or 0) > 0 and border.size or 0
    if rim <= 0 then return 0, H end
    local _, top = Construct.Settle(0, rim)
    local bottom = Construct.Settle(H, rim)
    if bottom - top < size - 1e-9 then return 0, H end
    return top, bottom
end

-- == The power strip's pieces (Study 030 A and D; docs/tasks/p1-power.yaml) ==

-- The standard normal distribution function (Abramowitz and Stegun 7.1.26, within 1.5e-7).
function Construct.Phi(t)
    local z = math.abs(t) / math.sqrt(2)
    local s = 1 / (1 + 0.3275911 * z)
    local poly = ((((1.061405429 * s - 1.453152027) * s + 1.421413741) * s - 0.284496736) * s + 0.254829592) * s
    local e = 1 - poly * math.exp(-z * z)
    return t >= 0 and (1 + e) / 2 or (1 - e) / 2
end

-- The integral of Phi from minus infinity to t.
local function phiArea(t) return t * Construct.Phi(t) + math.exp(-t * t / 2) / math.sqrt(2 * math.pi) end

-- Rows of an H px tall strip as { y, h, a }, a each row's mean of value(y0, y1) over it, rows of
-- one value joined. Rows whose value is below 1e-4 are left out.
local function rows(H, y0, y1, mean)
    local out, run = {}, nil
    for y = max(0, floor(y0)), min(H, math.ceil(y1)) - 1 do
        local a = mean(y, y + 1)
        if a < 1e-4 then
            run = nil
        elseif run and math.abs(run.a - a) < 1e-6 and run.y + run.h == y then
            run.h = run.h + 1
        else
            run = { y = y, h = 1, a = a }
            out[#out + 1] = run
        end
    end
    return out
end

-- The rows y0 to y1 covers on an H px tall strip, each row's a its covered share.
function Construct.Rows(H, y0, y1)
    y0, y1 = max(0, y0), min(H, y1)
    if y1 <= y0 then return {} end
    return rows(H, y0, y1, function(a, b) return max(0, min(b, y1) - max(a, y0)) end)
end

-- A's bridge on a strip W px wide whose angle ends cut px in from its left: a band size px tall
-- over the strip's top from the angle's end to the right end, and a line lightSize px thick
-- standing on the strip's rim (o.border { size, alpha }) from a whole px, or on the top edge with none. The band stops at that edge, under
-- which the strip's own well lies. Items for Render.Execute, each pixel its exact share; y is the
-- strip's top in the list's space. o: host, prefix, size, alpha, lightSize, lightAlpha, y, border. Tints
-- "powerBridge" and "powerBridgeLight".
function Construct.PowerBridge(W, cut, o)
    local list = {}
    local y = o.y or 0
    local function add(name, x0, y0, y1, alpha, sub, tint)
        if not (alpha > 0 and y0 < y1 and W > x0) then return end
        for i, it in ipairs(Construct.Cover({ { x0, y0, W, y1 } })) do
            list[#list + 1] = { key = o.prefix .. name .. ":" .. i, host = o.host, role = "body", layer = "BACKGROUND",
                sub = sub, x = it.x, y = it.y + y, w = it.w, h = it.h, alpha = it.a * alpha, tint = { a = tint } }
        end
    end
    local rim = o.border and (o.border.alpha or 0) > 0 and o.border.size or 0
    local foot = rim > 0 and floor((Construct.Settle(0, rim))) or 0
    add("bridge", cut, -o.size, 0, o.alpha, 0, "powerBridge")
    add("bridgeLight", cut, foot - o.lightSize, foot, o.lightAlpha, 1, "powerBridgeLight")
    return list
end

-- D's inner glow: the face from y0 to y1 blurred by a Gaussian of sigma px and cut to an H px
-- tall strip. The blur is separable. Down the strip it is the rows (Rows' form), each the mean
-- of Phi((y - y0) / sigma) - Phi((y - y1) / sigma) over it. Along it, the face's start rises
-- over reach px from the strip's start and its end falls over reach either side of the fill's
-- edge; both use the soft edge image (Construct.SoftOutline's), reach 3 sigma. Nil at sigma 0
-- or less, or an empty face.
function Construct.InsetGlow(H, y0, y1, sigma)
    if type(sigma) ~= "number" or sigma <= 0 or y1 <= y0 then return nil end
    local R = Construct.SOFT_REACH * sigma
    local function mean(a, b)
        local function span(e) return sigma * (phiArea((b - e) / sigma) - phiArea((a - e) / sigma)) end
        return span(y0) - span(y1)
    end
    return { rows = rows(H, y0 - R, y1 + R, mean), reach = R }
end

-- == Soft outline: a blurred copy of the chassis outside it (bloom and shadow) ==
--
-- The chassis grown by spread px (a mitered offset, as the source's centered stroke of twice the
-- spread draws it), blurred by a Gaussian of sigma px (the spread drawn; Construct.BlurSigma),
-- moved ox, oy px (y down), drawn only outside the chassis. Past one side its value is
-- Phi(-d / sigma) of the distance d past that side; past a corner it is the blurred corner's,
-- the bivariate normal of its two sides' distances at rho, the dot product of their inward
-- normals (0 at a square corner, plus or minus cut over the slant's length at the angle's two).
-- Each side's reach is R = 3 sigma either way, and each piece maps that range onto an image: a
-- soft edge (Media.SHAPES.softEdge, across u), a wedge (softWedge[wedge], u and v; wedge is rho x
-- 10, rounded) or the full inside ("fill", solid). Pieces are { kind, x, y, w, h, wedge, coords =
-- { ULu, ULv, LLu, LLv, URu, URv, LRu, LRv } }, in px from the chassis's top left. Each wears the
-- angle's outside mask, 2 x cut wide over the chassis and white past it, so a piece is cut to
-- what lies outside the chassis's box or inside the mask. mirror puts the angle at the top right
-- and shape gives the ends their lean and second cut (Construct.Ends); each slanted end has its
-- own mask. A 45 degree corner (shape.corner) is drawn as a square one, outside the box alone. Nil at sigma 0 or
-- less.
Construct.SOFT_REACH = 3
Construct.SOFT_WEDGES = 9

-- The spread in px the browser draws for a Gaussian blur of stdDeviation s px: the Filter
-- Effects spec draws it as three box blurs d px wide, d from s, two of d and one of d + 1 when d
-- is even; their variance gives the sigma drawn (4.47 px at 5, 4.14 px at 4). Below a box of
-- 2 px, s itself. A CSS blur radius r is a stdDeviation of r / 2.
function Construct.BlurSigma(s)
    local d = floor(s * 3 * math.sqrt(2 * math.pi) / 4 + 0.5)
    if d < 2 then return s end
    local var = d % 2 == 0 and (2 * (d * d - 1) + ((d + 1) ^ 2 - 1)) / 12 or 3 * (d * d - 1) / 12
    return math.sqrt(var)
end

-- The wedge image for a corner whose sides' inward normals meet at dot product rho.
function Construct.SoftWedge(rho)
    local k = floor(rho * 10 + 0.5)
    return max(-Construct.SOFT_WEDGES, min(Construct.SOFT_WEDGES, k))
end

function Construct.SoftOutline(W, H, cut, sigma, ox, oy, spread, mirror, shape)
    if type(sigma) ~= "number" or sigma <= 0 then return nil end
    ox, oy, cut = ox or 0, oy or 0, max(0, cut or 0)
    if shape and shape.corner then cut, shape = 0, nil end
    local lc, _, rc = Construct.Ends(cut, mirror, shape)
    local R = Construct.SOFT_REACH * sigma
    local out = {}
    local function u(d) return 0.5 + d / (2 * R) end

    -- One piece over x0..x1, y0..y1 with image coordinates uv(x, y), cut to what lies outside
    -- the chassis's box or under a mask (x below 2 x the left cut, or above W less 2 x the
    -- right cut, each past its end's inset).

    local li, ri = Construct.Insets(mirror, shape)
    local maskEnd, maskStart = li + 2 * lc, (rc > 0 or ri > 0) and W - ri - 2 * rc or W
    local function piece(kind, x0, y0, x1, y1, uv, wedge)
        if x1 - x0 <= 1e-9 or y1 - y0 <= 1e-9 then return end
        local parts = {}
        local function keep(a, b, c, d) if c - a > 1e-9 and d - b > 1e-9 then parts[#parts + 1] = { a, b, c, d } end end
        local m0, m1 = max(y0, 0), min(y1, H)
        keep(x0, y0, x1, min(y1, 0))
        keep(x0, max(y0, H), x1, y1)
        keep(x0, m0, min(x1, maskEnd), m1)
        keep(max(x0, maskStart, maskEnd), m0, x1, m1)
        for _, p in ipairs(parts) do
            local a, b = uv(p[1], p[2])
            local c, d = uv(p[1], p[4])
            local e, f = uv(p[3], p[2])
            local g, h = uv(p[3], p[4])
            out[#out + 1] = { kind = kind, x = p[1], y = p[2], w = p[3] - p[1], h = p[4] - p[2], wedge = wedge,
                coords = { a, b, c, d, e, f, g, h } }
        end
    end

    -- The blurred shape: the chassis grown by spread and moved. Its left side runs from (lb,
    -- bottom) to (lt, top), its right side from (rt, top) to (rb, bottom).

    local body = Construct.Chassis(W, H, cut, mirror, shape)
    if (spread or 0) > 0 then body = Construct.Offset(body, spread) or body end
    local top, bottom = body[1][2] + oy, body[3][2] + oy
    local lt, rt, rb, lb = body[1][1] + ox, body[2][1] + ox, body[3][1] + ox, body[4][1] + ox
    local tall, mid = bottom - top, (top + bottom) / 2

    -- Each side: across is the distance past it (outward), at its x on a row, reach the width
    -- R across it takes along a row, rho its top corner's dot product of inward normals.

    local function sideOf(xt, xb, sign)
        local s = xb - xt
        local len = math.sqrt(s * s + tall * tall)
        return {
            reach = R * len / tall, rho = sign * s / len,
            across = function(x, y) return sign * ((x - xb) * tall - (y - bottom) * s) / len end,
            at = function(y) return xt + s * (y - top) / tall end,
        }
    end
    local L, Rs = sideOf(lt, lb, -1), sideOf(rt, rb, 1)
    local function past(sd, d) return function(x, y) return u(sd.across(x, y)), u(d(x, y)) end end
    local function above(_, y) return top - y end
    local function below(_, y) return y - bottom end

    -- Corners, each cut at the body's middle where it would meet the other on its side, each as
    -- wide as its side's band of reach over the corner's rows.

    local t1, b0 = min(top + R, mid), max(bottom - R, mid)
    piece("corner", min(L.at(top - R), L.at(t1)) - L.reach, top - R, lt + R, t1, past(L, above),
        Construct.SoftWedge(L.rho))
    piece("corner", min(L.at(b0), L.at(bottom + R)) - L.reach, b0, lb + R, bottom + R, past(L, below),
        Construct.SoftWedge(-L.rho))
    piece("corner", rt - R, top - R, max(Rs.at(top - R), Rs.at(t1)) + Rs.reach, t1, past(Rs, above),
        Construct.SoftWedge(Rs.rho))
    piece("corner", rb - R, b0, max(Rs.at(b0), Rs.at(bottom + R)) + Rs.reach, bottom + R, past(Rs, below),
        Construct.SoftWedge(-Rs.rho))

    -- Sides between their corners, and the full inside the sides leave.

    local function side(d) return function(x, y) return u(d(x, y)), 0.5 end end
    piece("edge", lt + R, top - R, rt - R, t1, side(above))
    piece("edge", lb + R, b0, rb - R, bottom + R, side(below))
    piece("edge", min(rt, rb) - Rs.reach, top + R, max(rt, rb) + Rs.reach, bottom - R, side(Rs.across))
    piece("edge", min(lt, lb) - L.reach, top + R, max(lt, lb) + L.reach, bottom - R, side(L.across))
    piece("fill", max(lt, lb) + L.reach, top + R, min(rt, rb) - Rs.reach, bottom - R, function() return 0, 0.5 end)
    return out
end

-- == Window rail (Studies 037 and 038; docs/tasks/p1-window-rail.yaml) ==
--
-- A window drawn as a tab rail over a body with a gap between them. Rects are { x, y, w, h } in
-- whole px, y down, from the anchor's top left.

-- The rail, body and content rects from g.tab, g.gap and g.pad (px, each rounded to whole px)
-- and one of two placements. g.window is the whole window: the rail at its top, the body under
-- the gap. g.content is the content rect given from outside: the body grows pad px around it and
-- the rail sits gap px above the body. outer holds both. A tab of 0 leaves the rail and the gap
-- out, so the body is the whole window.
function Construct.RailWindow(g)
    local tab = max(0, round(g.tab or 0))
    local gap = tab > 0 and max(0, round(g.gap or 0)) or 0
    local pad = max(0, round(g.pad or 0))
    local body, content
    if g.content then
        local c = g.content
        content = { x = c.x, y = c.y, w = max(0, c.w), h = max(0, c.h) }
        body = { x = c.x - pad, y = c.y - pad, w = content.w + 2 * pad, h = content.h + 2 * pad }
    else
        local o = g.window
        body = { x = o.x, y = o.y + tab + gap, w = max(0, o.w), h = max(0, o.h - tab - gap) }
        content = { x = body.x + pad, y = body.y + pad, w = max(0, body.w - 2 * pad), h = max(0, body.h - 2 * pad) }
    end
    local rail = { x = body.x, y = body.y - gap - tab, w = body.w, h = tab }
    local outer = { x = body.x, y = rail.y, w = body.w, h = body.h + gap + tab }
    return { rail = rail, body = body, content = content, outer = outer, tab = tab, gap = gap, pad = pad }
end

-- The rail tab's underline over the span l to r (px along the rail): o.size thick, o.inset in
-- from each rounded end, its bottom o.clear above the inner edge of the rail's lower stroke
-- (o.border wide, centered on the rail's bottom at tab). Its center sits at
-- tab - border / 2 - size / 2 - clear. Sizes may be fractional; the pixels come back as
-- Construct.Cover's rects { x, y, w, h, a }. Size 0 or a span shorter than the insets is none.
--
-- The line always has its full size at that center. When it does not fit inside the rail's
-- inner area, from border / 2 to tab - border / 2, it draws nothing. It never draws thinner. It
-- moves only to fill a whole pixel clear of the border as drawn (Construct.Settle, BorderRoom).
function Construct.RailUnderline(l, r, tab, o)
    local size, inset, border = o.size or 0, o.inset or 0, o.border or 0
    local x0, x1 = round(l) + inset, round(r) - inset
    local bottom = tab - border / 2 - (o.clear or 0)
    local top = bottom - size
    -- A band that fits exactly still draws: the fit allows for float rounding.

    local slack = 1e-9
    if size <= 0 or x1 <= x0 or top < border / 2 - slack or bottom > tab - border / 2 + slack then return {} end
    top, bottom = Construct.Settle((top + bottom) / 2, size, Construct.BorderRoom(tab, { size = border, alpha = 1 }, size))
    return Construct.Cover({ { x0, top, x1, bottom } })
end

-- == Identity rail (Study 030 G R1; docs/tasks/p1-player-rail.yaml) ==
--
-- A level, a divider and a name on a housing with one bevel. Unit-free: the caller measures and
-- passes numbers. d, sizes in reference px unless named px:
--   k                    px per reference px
--   height, cut          the housing and its bevel
--   flip                 false: square end on the left, bevel on the right; true: mirrored
--   level { x, base }    the level's start and its baseline above the bottom
--   divider { x, top, bottom, size }
--   name { x, base, pad }
--   nameW                the name's measured width in px, or nil when it cannot be measured
--                        (a secret name): the name's box then takes maxW
--   maxW                 the name's widest box in px
--   trail                px after the name's box and before the pad, for a cap (0 when left out)
--   base                 optional: the width before the bevel when the name box is empty;
--                        no pad, trail or last is added then
--   last                 optional: a box at the bevelled end, { w, gap } in px: its width, and the name's room before it, in place of the pad
-- Returns px from the rail's top left, y down: w, h, cut, side (the end the bevel cuts),
-- level { x, base, align } (x is the anchored edge), divider { x, y, w, h } or nil,
-- box (the level box's width, up to the divider), name { l, r, base, align }, trail { l, r } or nil and last { w } or nil. Flipped,
-- the shape and every place mirror and the texts anchor at their right edge.
-- The rail's chrome and height in px for description d (as Construct.IdentityRail takes it): its
-- width with an empty name box and no trail.
function Construct.IdentityRailChrome(d)
    local k = d.k or 1
    return round(d.name.x * k) + round(d.name.pad * k) + max(0, round(d.cut * k)), max(0, round(d.height * k))
end

function Construct.IdentityRail(d)
    local k = d.k or 1
    local H, cut = max(0, round(d.height * k)), max(0, round(d.cut * k))
    local maxW = max(0, floor(d.maxW or 0))
    local nl = round(d.name.x * k)
    local measured = type(d.nameW) == "number"
    local cw = measured and min(maxW, math.ceil(d.nameW - 1e-9)) or maxW
    local slack = (measured and d.nameW <= maxW) and 1 or 0
    local nr = nl + cw
    local trail = max(0, round(d.trail or 0))
    local bare = type(d.base) == "number" and measured and d.nameW <= 0
    local last = not bare and d.last or nil
    local W = nr + trail + (last and last.gap + last.w or round(d.name.pad * k)) + cut
    if bare then
        trail, nr, slack = 0, nl, 0
        W = max(0, round(d.base * k)) + cut
    end
    local dv = d.divider
    local dw = round(dv.size * k)
    if dv.size > 0 and dw < 1 then dw = 1 end
    local div
    local dy0, dy1 = round(dv.top * k), round(dv.bottom * k)
    if dw > 0 and dy1 > dy0 then div = { x = round(dv.x * k - dw / 2), y = dy0, w = dw, h = dy1 - dy0 } end
    local g = { w = W, h = H, cut = cut, side = d.flip and "left" or "right",
        level = { x = round(d.level.x * k), base = H - d.level.base * k, align = "LEFT" },
        divider = div, name = { l = nl, r = nr + slack, base = H - d.name.base * k, align = "LEFT" },
        box = round(dv.x * k),
        trail = trail > 0 and { l = nr, r = nr + trail } or nil, last = last and { w = last.w } or nil }
    if not d.flip then return g end
    g.level.x, g.level.align = W - g.level.x, "RIGHT"
    if div then div.x = W - div.x - div.w end
    g.name.l, g.name.r, g.name.align = W - g.name.r, W - g.name.l, "RIGHT"
    if g.trail then g.trail.l, g.trail.r = W - g.trail.r, W - g.trail.l end
    return g
end

-- == A rail layered behind its body (docs/tasks/rail-layered.yaml) ==

-- The px a rail's housing runs on below its face, for a border size px wide at k px per
-- reference px: half the border, whole px, so the bottom stroke lies wholly under the body's
-- top line.
function Construct.RailFoot(size, k)
    return max(0, math.ceil((size or 0) * (k or 1) / 2 - 1e-9))
end

-- Where a rail over a body begins, in whole px from the body's left, for its fill to end flat on the body's top line: past the corner where
-- the body's slant leaves that line. The body is h px high, its left side leaning cut px in to the top under a line edge px wide. The rail's
-- face is H px high, its left side leaning lead px in to the bottom under a line size px wide.
function Construct.RailStart(cut, h, edge, lead, H, size)
    if h <= 0 or H <= 0 then return 0 end
    local up, slope, lean = edge / 2, cut / h, lead / H
    local corner = cut + up * slope - up * math.sqrt(1 + slope * slope)
    return max(0, math.ceil(corner - lean * (H - up) - size / 2 * math.sqrt(1 + lean * lean) - 1e-9))
end

-- Geometry g (w, h and side in px, as Construct.IdentityRail gives it) with its housing run on
-- foot px below its face, the housing's bevel for it in reference px (cut is the face's, at k px
-- per reference px) and the bevelled end's inset in px. The slant runs on along its own line, so
-- the rail grows at its bevelled end by the slant's run over the foot. The frame grows by that
-- run rounded up to a whole px, and the angle stands in from the frame's side by what the
-- rounding added, so the face's outline keeps its px. A rail bevelled on the left moves its
-- places by the frame's growth, so they stay put. out.face is the face's height.
function Construct.RailWithFoot(g, cut, k, foot)
    if foot <= 0 or g.h <= 0 then return g, cut, 0 end
    local run = cut * k * foot / g.h
    local grow = max(0, math.ceil(run - 1e-9))
    local out = {}
    for key, v in pairs(g) do out[key] = v end
    out.face, out.h, out.w = g.h, g.h + foot, g.w + grow
    if g.side == "left" then
        local function moved(t, a, b)
            if not t then return nil end
            local c = {}
            for key, v in pairs(t) do c[key] = v end
            c[a] = c[a] + grow
            if b then c[b] = c[b] + grow end
            return c
        end
        out.level, out.name = moved(g.level, "x"), moved(g.name, "l", "r")
        out.divider, out.trail = moved(g.divider, "x"), moved(g.trail, "l", "r")
    end
    local inset = grow - run
    return out, cut * (g.h + foot) / g.h, inset > 1e-9 and inset or 0
end

-- == The threat window's dock ==

-- The order a dock setting tries its places. Beside the meter tries the other side next and never
-- falls to below, because below takes rows from the meter the player did not give up.
Construct.DOCK_TRY = { left = { "left", "right" }, right = { "right", "left" }, below = { "below" } }

-- Rects here are screen px { l, r, t, b } with y up, as Geometry.ScreenRect gives them. Touching
-- edges do not overlap; half a pixel of float noise is forgiven.
local EPS = 0.5

local function overlap(a, b)
    return a.l < b.r - EPS and b.l < a.r - EPS and a.b < b.t - EPS and b.b < a.t - EPS
end

local function within(a, s)
    return a.l >= s.l - EPS and a.r <= s.r + EPS and a.b >= s.b - EPS and a.t <= s.t + EPS
end

-- Whether rects a and b lie inside the screen and clear of every other meter window.
local function clear(q, a, b)
    for _, r in ipairs({ a, b }) do
        if q.screen and not within(r, q.screen) then return false end
        for _, o in ipairs(q.others or {}) do
            if overlap(r, o) then return false end
        end
    end
    return true
end

-- The window's rect and its tab's at one place beside or below meter rect m. Beside, the window's
-- top is level with the meter's and the tab rides its outer edge, tabTop down; below, the window
-- lies inside the meter's bottom and the tab hangs under the meter's bottom edge, tabTop in.
local function rects(q, m, side)
    local w, h, tw, th, top = q.w, q.h, q.tabW, q.tabH, q.tabTop or 0
    if side == "below" then
        return { l = m.l, r = m.r, t = m.b + h, b = m.b },
            { l = m.l + top, r = m.l + top + th, t = m.b, b = m.b - tw }
    end
    local tabT = m.t - top
    if side == "left" then
        return { l = m.l - w, r = m.l, t = m.t, b = m.t - h },
            { l = m.l - w - tw, r = m.l - w, t = tabT, b = tabT - th }
    end
    return { l = m.r, r = m.r + w, t = m.t, b = m.t - h },
        { l = m.r + w, r = m.r + w + tw, t = tabT, b = tabT - th }
end

-- Where a threat window docks. Pure geometry: no frame is read. q holds:
--   dock            "free", "left", "right" or "below"
--   w, h            the window's wanted size beside the meter; below takes the meter's width
--   meter           { rect, h, keep }: the docked-to meter window's rect (nil when the client
--                   gives none: room is taken on trust), its height and the px it keeps for its
--                   own header and one row; nil when no meter window is shown
--   gap             px between the meter's last row and a window below it
--   others          the rects of every other visible meter window
--   screen          the screen's rect (nil: unbounded)
--   tabW, tabH      the edge tab, across and along the edge; tabTop its inset along it
-- Returns { mode = "left" or "right", rect, tab }, { mode = "below", rect, tab, reserve } with
-- the px the meter gives up at its bottom, or { mode = "free" }. A docked window and its tab lie
-- wholly inside the screen and overlap no other meter window; below, the meter keeps one row.
function Construct.DockPlace(q)
    local m = q.meter
    local try = Construct.DOCK_TRY[q.dock]
    if not (try and m) then return { mode = "free" } end
    for _, side in ipairs(try) do
        local reserve = side == "below" and q.h + (q.gap or 0) or nil
        local fits = not reserve or (m.h or 0) - (m.keep or 0) >= reserve - EPS
        if fits then
            if not m.rect then return { mode = side, reserve = reserve } end
            local rect, tab = rects(q, m.rect, side)
            if clear(q, rect, tab) then return { mode = side, rect = rect, tab = tab, reserve = reserve } end
        end
    end
    return { mode = "free" }
end

-- == Ink outlines (the comic look) ==
--
-- A comic border is a run of quads, one an edge, their corners mitered. A quad has straight edges
-- of any angle, so it serves a slanted bar, a name tag and the eye panel alike.

-- Polygon pts (clockwise, y down) with every side moved d px out (in below 0). The sides from point pts.open on stay where they are.
function Construct.Grow(pts, d)
    local n, sides, out, whole = #pts, {}, {}, d
    for i = 1, n do
        d = i < (pts.open or n + 1) and whole or 0
        local a, b = pts[i], pts[i % n + 1]
        local dx, dy = b[1] - a[1], b[2] - a[2]
        local len = math.sqrt(dx * dx + dy * dy)
        sides[i] = { a[1] + dy / len * d, a[2] - dx / len * d, dx / len, dy / len }
    end
    for i = 1, n do
        local p, q = sides[(i - 2) % n + 1], sides[i]
        local cross = p[3] * q[4] - p[4] * q[3]
        if math.abs(cross) < 1e-6 then
            out[i] = { q[1], q[2] }
        else
            local t = ((q[1] - p[1]) * q[4] - (q[2] - p[2]) * q[3]) / cross
            out[i] = { p[1] + p[3] * t, p[2] + p[4] * t }
        end
    end
    return out
end

-- The way out of polygon pts (clockwise, y down) at its point i, between its two sides there: x, y, 1 long.
local function outward(pts, i)
    local n = #pts
    local a, p, b = pts[(i - 2) % n + 1], pts[i], pts[i % n + 1]
    local la, lb = math.sqrt((p[1] - a[1]) ^ 2 + (p[2] - a[2]) ^ 2), math.sqrt((b[1] - p[1]) ^ 2 + (b[2] - p[2]) ^ 2)
    local x = (p[2] - a[2]) / la + (b[2] - p[2]) / lb
    local y = -(p[1] - a[1]) / la - (b[1] - p[1]) / lb
    local long = max(math.sqrt(x * x + y * y), 1e-6)
    return x / long, y / long
end

-- The quads of an outline on pts from inner to outer px outside it (below 0: inside), each
-- { outer start, outer end, inner end, inner start, upright }, the way pts runs. upright: the
-- edge is taller than wide. The edges from point pts.open on have no line, and the outline ends flush on them.
-- pts.heavy, { x, y }: a brush's line. A side that faces that way is thicker by up to as many px.
function Construct.InkRing(pts, inner, outer)
    local far, near, out, n = Construct.Grow(pts, outer), Construct.Grow(pts, inner), {}, #pts
    local heavy = pts.heavy
    if heavy then
        for i, p in ipairs(far) do
            local x, y = outward(pts, i)
            local more = max(0, x * heavy[1] + y * heavy[2])
            far[i] = { p[1] + x * more, p[2] + y * more }
        end
    end
    for i = 1, n do
        local j = i % #pts + 1
        local a, b = pts[i], pts[j]
        if i < (pts.open or n + 1) then
            out[#out + 1] = { far[i], far[j], near[j], near[i], math.abs(b[2] - a[2]) > math.abs(b[1] - a[1]) }
        end
    end
    return out
end

-- The quads of a shade inside polygon pts along its sides that face right and down, as InkRing's: what a copy of pts moved x and y px up and
-- left leaves of it. over: the px it reaches past the edge, under the line there. Where the shape is thinner than that, its other side ends it.
function Construct.ShadeRing(pts, x, y, over)
    local far, n, near, out = Construct.Grow(pts, over), #pts, {}, {}
    local across = {}                                               -- how far each point lies to one side of the way the shade reaches
    for i, p in ipairs(pts) do across[i] = p[2] * x - p[1] * y end
    local slack = NEAR * (math.abs(x) + math.abs(y))
    local function shaded(i)
        local p, q = pts[i], pts[i % n + 1]
        return (q[2] - p[2]) * x - (q[1] - p[1]) * y > 0
    end
    local last = shaded(n)
    for i, p in ipairs(pts) do
        local on = shaded(i)
        if on or last then

            -- The share of the way that stays in the shape: up to the first side it meets, 0 where it leaves the shape at once.

            local a, b = pts[(i - 2) % n + 1], pts[i % n + 1]
            local px, py = p[1], p[2]
            local ax, ay, bx, by = px - a[1], py - a[2], b[1] - px, b[2] - py
            local past, ahead = ay * -x + ax * y, by * -x + bx * y      -- below 0: the way is on that side's inner side
            local bulges = ax * by - ay * bx >= 0
            local share = 1
            if bulges and (past > 0 or ahead > 0) or not bulges and past > 0 and ahead > 0 then share = 0 end

            -- Only a side with an end to each side of the way can meet it.

            local low, high, from = across[i] - slack, across[i] + slack, across[1]
            for k = 1, share > 0 and n or 0 do
                local to = across[k % n + 1]
                local q, r
                if not (from < low and to < low or from > high and to > high) then q, r = pts[k], pts[k % n + 1] end
                if q and q ~= p and r ~= p then
                    local ex, ey, wx, wy = r[1] - q[1], r[2] - q[2], q[1] - px, q[2] - py
                    local d = -x * ey + y * ex
                    if d > 1e-9 or d < -1e-9 then
                        local t = (wx * ey - wy * ex) / d
                        if t > 0 and t < share then
                            local u = (wx * -y + wy * x) / d
                            if u >= 0 and u <= 1 then share = t end
                        end
                    end
                end
                from = to
            end
            near[i] = { px - x * share, py - y * share }
        end
        last = on
    end
    for i, p in ipairs(pts) do
        if shaded(i) then
            local j = i % n + 1
            local dx, dy = pts[j][1] - p[1], pts[j][2] - p[2]
            out[#out + 1] = { far[i], far[j], near[j], near[i], math.abs(dy) > math.abs(dx) }
        end
    end
    return out
end

-- The one outline round a rail standing over its body, each given by its corners clockwise from the top left, y down (upright sides lean, level
-- sides are level). Clockwise from the body's bottom left, then the number of the point where the rail meets the body's top at its right, or
-- nil when its end reaches the body's. A step at a corner shorter than least px is left out. nil when the two do not overlap.
function Construct.Joined(rail, body, least)
    local top, foot = body[1][2], rail[4][2]
    if rail[1][2] >= top or foot < top or foot > body[4][2] then return nil end
    local function at(a, b, y) return a[1] + (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) end

    -- What lies between the rail's top corner and the body's bottom one on one side. way: 1 right, -1 left.

    local function side(rt, rb, bt, bb, way)
        local past, step = way * (rb[1] - at(bt, bb, foot)), way * (bt[1] - at(rt, rb, top))
        if past > least then return { rb, { at(bt, bb, foot), foot } } end
        if step > least then return { { at(rt, rb, top), top }, bt }, true end
        if past > 0 then return { { at(bt, bb, foot), foot } } end
        if step >= 0 then return { { at(rt, rb, top), top } } end
        local y = top + (foot - top) * step / (step + past)
        return { { at(bt, bb, y), y } }
    end
    local left, right, stepped = side(rail[1], rail[4], body[1], body[4], -1), side(rail[2], rail[3], body[2], body[3], 1)
    local out = { body[4] }
    for i = #left, 1, -1 do out[#out + 1] = left[i] end
    out[#out + 1], out[#out + 2] = rail[1], rail[2]
    local turn = stepped and #out + 1 or nil
    for _, p in ipairs(right) do out[#out + 1] = p end
    out[#out + 1] = body[3]
    return out, turn
end

-- A name tag W by H px: a slab whose ends lean in to the bottom, its top falling toward the free
-- end and its bottom rising there. side is the free end ("left" or "right"), cut px its lean; the
-- other end leans by slip of that. Returns its corners, clockwise from the top left, y down, and
-- the corners of the level box, box px wide at the other end (nil without one). out and lift are
-- how far past its body's end and over its top a tag stands. All but slip are shares of H.
Construct.TAG = { fall = 0.16, rise = 0.08, slip = 0.625, out = 0.24, lift = 0.12 }

function Construct.Tag(W, H, cut, side, box)
    local T = Construct.TAG
    local slip = cut * T.slip
    local function slab(x0, x1)
        local pts = { { x0, T.fall * H * (1 - x0 / W) }, { W, 0 }, { W - slip, H },
            { x1, H - T.rise * H * (1 - (x1 - cut) / max(1, W - slip - cut)) } }
        if side == "left" then return pts end
        local out = {}
        for i, j in ipairs({ 2, 1, 4, 3 }) do out[i] = { W - pts[j][1], pts[j][2] } end
        return out
    end
    local x = box and box > 0 and max(cut, W - box)
    return slab(0, cut), x and slab(x, x - slip) or nil
end

-- The box at the free right end of a tag W by H px (Construct.Tag), w px wide, its left side leaning as that end does: its corners clockwise
-- from the top left, and the middle of its face. All are px from the top left of the tag's last w + cut px. over: how far it reaches past
-- the tag's top, bottom and end, under the line round them.
function Construct.TagEnd(W, H, cut, w, over)
    local T = Construct.TAG
    local slip, A = cut * T.slip, w + cut
    local y0, y1 = T.fall * H, H - T.rise * H
    local function top(x) return T.fall * H * (W - A + x) / W end
    local function foot(x) return H - T.rise * H * (W - A + x - slip) / math.max(1, W - cut - slip) end
    local function right(y) return A - cut * (y - y0) / math.max(1, y1 - y0) end
    local a, b, c, d = top(cut) - over, y0 - over, y1 + over, foot(0) + over
    local x = (w + cut) / 2
    return { { right(a) - w, a }, { right(b) + over, b }, { right(c) + over, c }, { right(d) - w, d } }, { x, (top(x) + foot(x)) / 2 }
end

-- The eye panel over a chassis W px wide whose angled top corner is cut px in: h px tall, its
-- bottom foot px over the chassis's top. Its bottom corners stand over the chassis's top corners,
-- and its top runs out past both. lean: the px the chassis's far end leans out for each px up; the panel's near end follows on that
-- line. Returns its corners from the bottom left clockwise, y down from
-- the chassis's top, and its box { x, y, w, h }, which Media.COMIC.panel fills (tools/comic_assets.py).
Construct.EYE_PANEL = { { 34, 1 }, { 0, 0 }, { 156.24, 0.12 }, { 281.52, 0.167 }, { 394, 0.389 }, { 382, 1 }, w = 394 }

-- The line an interrupt cuts the panel along, as shares of its box's width at the top and the bottom.
Construct.EYE_CUT = { 0.654, 0.449 }

function Construct.EyePanel(W, h, cut, foot, mirror, lean)
    local P = Construct.EYE_PANEL
    local first, last = P[1][1], P[6][1]
    local sx = (W + foot * (lean or 0) - cut) / (last - first)
    local x0 = cut - first * sx
    local box = { x = x0, y = -foot - h, w = P.w * sx, h = h }
    local pts = {}
    for i = 1, 6 do pts[i] = { x0 + P[i][1] * sx, box.y + P[i][2] * h } end
    if not mirror then return pts, box end
    local out = {}
    for i = 1, 6 do out[i] = { W - pts[7 - i][1], pts[7 - i][2] } end
    box.x = W - box.x - box.w
    return out, box
end

-- Polygon pts (convex enough that line a b crosses it twice) cut along that line: its part on the
-- line's one side and its part on the other, each with the cut edge last and open (Construct.InkRing).
function Construct.CutPolygon(pts, a, b)
    local out = { {}, {} }
    local function side(p) return (b[1] - a[1]) * (p[2] - a[2]) - (b[2] - a[2]) * (p[1] - a[1]) end
    for i, p in ipairs(pts) do
        local q = pts[i % #pts + 1]
        local sp, sq = side(p), side(q)
        local h = sp <= 0 and 1 or 2
        out[h][#out[h] + 1] = p
        if (sp <= 0) ~= (sq <= 0) then
            local t = sp / (sp - sq)
            local x = { p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t }
            out[h][#out[h] + 1] = x
            out[h].open = #out[h]
            out[3 - h][#out[3 - h] + 1] = x
        end
    end
    for h, part in ipairs(out) do
        local turned = { open = #part }
        for i = 1, #part do turned[i] = part[(part.open + i - 1) % #part + 1] end
        out[h] = turned
    end
    return out[1], out[2]
end

-- The eye panel's corners pts (box its box) cut by an interrupt: its outer part, away from the
-- name, then its inner one, as Media.COMIC.cut orders their masks.
function Construct.EyeCut(pts, box, mirror)
    local top, foot = Construct.EYE_CUT[1], Construct.EYE_CUT[2]
    if mirror then top, foot = 1 - top, 1 - foot end
    local right, left = Construct.CutPolygon(pts, { box.x + top * box.w, box.y }, { box.x + foot * box.w, box.y + box.h })
    if mirror then return right, left end
    return left, right
end

-- Where a picture w over h = aspect stands so it covers the eye panel's box (Construct.EyePanel,
-- over a chassis W wide): view { x, y, zoom, rest } holds the shares of the picture that sit in the
-- box's middle and its zoom with the panel open (q 1); at rest (q 0) the middle is rest down and
-- the zoom E.zoom. Returns x, y, w, h in px, y down from the chassis's top.
function Construct.EyeArt(W, box, aspect, view, q, E, mirror)
    local bx = mirror and W - box.x - box.w or box.x
    local function mix(a, b) return a + (b - a) * q end
    local w = max(box.w, box.h * aspect) * mix(E.zoom, view.zoom)
    local h = w / aspect
    local x = bx - max(0, math.min(w - box.w, (view.x + E.drift * (1 - q)) * w - box.w / 2))
    local y = box.y - max(0, math.min(h - box.h, mix(view.rest, view.y) * h - box.h / 2))
    if mirror then x = W - x - w end
    return x, y, w, h
end
