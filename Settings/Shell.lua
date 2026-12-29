-- The settings window's shell in draw lists (Study 059-J): the window's rim, title bar and footer,
-- the spine, center and column grounds, a card, a button and the preview world's frame. Each
-- builder returns a list for Render.Execute, its colors in the list's own context. Values are
-- Style.SHELL's, shapes Media.SHELL's.
--
-- A list is drawn at layout only. It is elastic (Render.Execute's pins): a grip drag stretches
-- it by its anchors, and the full layout at the release draws it at the new size.

local _, ns = ...
if not ns.ready then return end

local Style, Media, Layout = ns.Style, ns.Media, ns.Layout

local Shell = {}
ns.Shell = Shell

local floor, max, min = math.floor, math.max, math.min
local function round(n) return floor(n + 0.5) end

local SQUARE = { [1] = 0, [2] = 0, [3] = 0, [4] = 0 }
local CORNERS = { "TL", "TR", "BR", "BL" }

-- Corner radii at local scale s, whole px, each at most half of the smaller side.
local function radii(r, s, w, h)
    local out, most = {}, floor(min(w, h) / 2)
    for i = 1, 4 do out[i] = min(most, Layout.Px(r[i], s)) end
    return out
end

-- The radii n px further in.
local function inner(r, n)
    return { max(0, r[1] - n), max(0, r[2] - n), max(0, r[3] - n), max(0, r[4] - n) }
end

-- A new list with its colors by name; host names the view that draws it.
local function begin(host)
    local ctx = Style.PanelContext()
    ctx.host, ctx.n = host, 0
    return ctx
end

-- Adds an item in color c.
local function put(ctx, key, x, y, w, h, c, alpha, sub, o)
    if w <= 0 or h <= 0 then return end
    local it = { key = key, host = ctx.host, role = "body", layer = o and o.layer or "BACKGROUND", sub = sub or 0,
        x = x, y = y, w = w, h = h, alpha = alpha or 1, tint = { a = key }, grad = o and o.grad, file = o and o.file }
    ctx.colors[key] = c
    ctx[#ctx + 1] = it
    return it
end

-- Adds a w by h px piece of box b (x, y in the box), in b's color or its share of b's ramp.
local function piece(ctx, b, key, x, y, w, h)
    if w <= 0 or h <= 0 then return end
    if not b.ramp then return put(ctx, b.key .. key, b.x + x, b.y + y, w, h, b.color, b.alpha, b.sub) end
    local down = b.axis == "VERTICAL"
    local size = down and b.h or b.w
    local a, z = down and y or x, down and y + h or x + w
    local stops = { a }
    for _, stop in ipairs(b.ramp) do
        local at = round(stop[1] * size)
        if at > a and at < z then stops[#stops + 1] = at end
    end
    stops[#stops + 1] = z
    for i = 1, #stops - 1 do
        local p, q = stops[i], stops[i + 1]
        local name = b.key .. key .. i
        local from, to = Style.RampAt(b.ramp, p / size), Style.RampAt(b.ramp, q / size)
        ctx.colors[name .. "a"], ctx.colors[name .. "b"] = from, to
        -- A vertical gradient runs from the bottom.
        local grad = down and { "VERTICAL", from = name .. "b", to = name .. "a" }
            or { "HORIZONTAL", from = name .. "a", to = name .. "b" }
        if down then put(ctx, name, b.x + x, b.y + p, w, q - p, from, b.alpha, b.sub, { grad = grad })
        else put(ctx, name, b.x + p, b.y + y, q - p, h, from, b.alpha, b.sub, { grad = grad }) end
    end
end

-- The color of box b at x, y px in it.
local function colorAt(b, x, y)
    if not b.ramp then return b.color end
    return Style.RampAt(b.ramp, b.axis == "VERTICAL" and y / b.h or x / b.w)
end

-- The rounded corners of box b, each a quarter disc in the color at its middle.
local function corners(ctx, b, r)
    local at = { { 0, 0 }, { b.w - r[2], 0 }, { b.w - r[3], b.h - r[3] }, { 0, b.h - r[4] } }
    for i, name in ipairs(CORNERS) do
        local n = r[i]
        if n > 0 then
            local x, y = at[i][1], at[i][2]
            put(ctx, b.key .. name, b.x + x, b.y + y, n, n, colorAt(b, x + n / 2, y + n / 2), b.alpha, b.sub,
                { file = Media.Corner("round", name, n) })
        end
    end
end

-- Fills box b { key, x, y, w, h, r (px radii, or nil), color or ramp and axis ("HORIZONTAL" or
-- "VERTICAL"), alpha, sub }: whole in the middle, its corners rounded.
local function fill(ctx, b)
    local r = b.r or SQUARE
    corners(ctx, b, r)
    if b.axis == "VERTICAL" then
        local top, foot = max(r[1], r[2]), max(r[3], r[4])
        piece(ctx, b, "t", r[1], 0, b.w - r[1] - r[2], top)
        piece(ctx, b, "tl", 0, r[1], r[1], top - r[1])
        piece(ctx, b, "tr", b.w - r[2], r[2], r[2], top - r[2])
        piece(ctx, b, "m", 0, top, b.w, b.h - top - foot)
        piece(ctx, b, "b", r[4], b.h - foot, b.w - r[3] - r[4], foot)
        piece(ctx, b, "bl", 0, b.h - foot, r[4], foot - r[4])
        piece(ctx, b, "br", b.w - r[3], b.h - foot, r[3], foot - r[3])
    else
        local left, right = max(r[1], r[4]), max(r[2], r[3])
        piece(ctx, b, "l", 0, r[1], left, b.h - r[1] - r[4])
        piece(ctx, b, "lt", r[1], 0, left - r[1], r[1])
        piece(ctx, b, "lb", r[4], b.h - r[4], left - r[4], r[4])
        piece(ctx, b, "m", left, 0, b.w - left - right, b.h)
        piece(ctx, b, "r", b.w - right, r[2], right, b.h - r[2] - r[3])
        piece(ctx, b, "rt", b.w - right, 0, right - r[2], r[2])
        piece(ctx, b, "rb", b.w - right, b.h - r[3], right - r[3], r[3])
    end
end
Shell.Fill = fill

-- The rim of box b, t px thick, and its corners whole: what lies over the box hides the rest.
local function rim(ctx, b, t)
    local r = b.r or SQUARE
    corners(ctx, b, r)
    piece(ctx, b, "t", r[1], 0, b.w - r[1] - r[2], t)
    piece(ctx, b, "b", r[4], b.h - t, b.w - r[3] - r[4], t)
    piece(ctx, b, "l", 0, r[1], t, b.h - r[1] - r[4])
    piece(ctx, b, "r", b.w - t, r[2], t, b.h - r[2] - r[3])
end

-- == Window ==

-- The px the ink and the ring take outside the window's frame.
function Shell.RimPx() return Style.SHELL.window.ink + Style.SHELL.window.ring end

-- The window's rim, title bar and footer, W by H px at local scale s, for a view on the window's
-- frame. The ink and ring lie outside the frame.
function Shell.Window(host, W, H, s)
    local S = Style.SHELL
    local P = function(n) return Layout.Px(n, s) end
    local ctx = begin(host)
    local WN, TB, FT = S.window, S.title, S.footer
    local r = radii(WN.radius, s, W, H)
    local out = Shell.RimPx()
    rim(ctx, { key = "ring", x = -out, y = -out, w = W + 2 * out, h = H + 2 * out, r = inner(r, -out), color = WN.ringColor,
        sub = -8 }, WN.ring)
    rim(ctx, { key = "ink", x = -WN.ink, y = -WN.ink, w = W + 2 * WN.ink, h = H + 2 * WN.ink, r = inner(r, -WN.ink),
        color = S.ink, sub = -7 }, WN.ink)
    rim(ctx, { key = "edge", x = 0, y = 0, w = W, h = H, r = r, color = S.rim, sub = -6 }, 1)

    -- The title bar: its left and right parts meet on a slanted seam.
    local ri = inner(r, 1)
    local w, th = W - 2, P(TB.height) - 1
    local cut = P(TB.seamCut)
    local seam = min(round(w * TB.seam), w - cut - ri[2] - 2)
    local body = th - TB.line
    fill(ctx, { key = "titleR", x = 1, y = 1, w = w, h = body, r = { ri[1], ri[2], 0, 0 }, ramp = TB.right,
        axis = "HORIZONTAL", sub = -5 })
    fill(ctx, { key = "titleL", x = 1, y = 1, w = seam, h = body, r = { ri[1], 0, 0, 0 }, ramp = TB.left,
        axis = "HORIZONTAL", sub = -4 })
    put(ctx, "titleCut", 1 + seam, 1, cut, body, TB.left[#TB.left][2], 1, -4, { file = Media.SHELL.cutTL })
    put(ctx, "titleMid", 1, body, w, 1, S.inkMid, 1, -3)
    put(ctx, "titleInk", 1, 1 + body, w, TB.line, S.ink, 1, -3)

    -- The light along the window's top.
    local L = TB.light
    local lx, lw = P(L.inset), W - 2 * P(L.inset)
    local a, b = lx + round(lw * L.at), lx + round(lw * L.till)
    put(ctx, "light1", lx, 0, a - lx, 1, L.from, 1, -3, { grad = { "HORIZONTAL", 1, 1, 0, L.alpha } })
    put(ctx, "light2", a, 0, b - a, 1, L.to, 1, -3, { grad = { "HORIZONTAL", 1, 1, L.alpha, 1 } })
    put(ctx, "light3", b, 0, lx + lw - b, 1, L.to, 1, -3, { grad = { "HORIZONTAL", 1, 1, 1, 0 } })

    local fh = P(FT.height)
    fill(ctx, { key = "foot", x = 1, y = H - fh + FT.line, w = w, h = fh - FT.line - 1, r = { 0, 0, ri[3], ri[4] },
        ramp = FT.ramp, axis = "HORIZONTAL", sub = -5 })
    put(ctx, "footInk", 1, H - fh, w, FT.line, S.ink, 1, -3)
    put(ctx, "footMid", 1, H - fh + FT.line, w, 1, S.inkMid, 1, -3)

    -- Across, the stretch lies between the footer's last stop and the corners; down, between the
    -- bars.
    ctx.pinW, ctx.pinAt = W, round(1 + w * 0.82)
    ctx.pinH, ctx.pinAtY = H, floor(H / 2)
    return ctx
end

-- The spine's ground, w by h px at x, y in a W by H px window, with the shade inside its right
-- edge and the edge itself.
function Shell.Spine(host, x, y, w, h, H, s)
    local S = Style.SHELL
    local ctx = begin(host)
    fill(ctx, { key = "ground", x = x, y = y, w = w, h = h, ramp = S.spine, axis = "VERTICAL" })
    local d = Layout.Px(S.shade.size, s)
    put(ctx, "shade", x + w - 1 - d, y, d, h, S.shade.color, 1, 1, { grad = { "HORIZONTAL", 1, 1, 0, S.shade.alpha } })
    put(ctx, "edge", x + w - 1, y, 1, h, S.spineEdge, 1, 2)
    ctx.pinH, ctx.pinAtY = H, y + round(h * 0.8)
    return ctx
end

-- The center's ground, w by h px at x, y in a W by H px window.
function Shell.Center(host, x, y, w, h, W, H)
    local ctx = begin(host)
    fill(ctx, { key = "ground", x = x, y = y, w = w, h = h, ramp = Style.SHELL.center, axis = "HORIZONTAL" })
    ctx.pinW, ctx.pinAt = W, x + round(w * 0.5)
    ctx.pinH, ctx.pinAtY = H, y + floor(h / 2)
    return ctx
end

-- The preview column's ground, w by h px, with its left edge and the shade beside it. Its last px
-- is the window's rim.
function Shell.Column(host, w, h, s)
    local S = Style.SHELL
    local ctx = begin(host)
    fill(ctx, { key = "ground", x = 0, y = 0, w = w - 1, h = h, ramp = S.column, axis = "VERTICAL", sub = -8 })
    put(ctx, "edge", 0, 0, 1, h, S.columnEdge, 1, -6)
    put(ctx, "shade", 1, 0, Layout.Px(S.shade.size, s), h, S.shade.color, 1, -7,
        { grad = { "HORIZONTAL", 1, 1, S.shade.alpha, 0 } })
    ctx.pinH, ctx.pinAtY = h, round(h * 0.8)
    return ctx
end

-- == The preview world's frame ==

-- The rounded frame over the world's square edge, w by h px: the column's ground outside each
-- corner, the rim and the ink line inside it. top and foot are the column's colors at the world's
-- top and bottom.
function Shell.WorldFrame(host, w, h, s, top, foot)
    local S = Style.SHELL
    local ctx = begin(host)
    local r = radii(S.world.radius, s, w, h)
    for n, layer in ipairs({ { "ink", S.ink, 2 }, { "rim", S.rim, 1 }, { "ground", nil, 0 } }) do
        local i = layer[3]
        local q = inner(r, i)
        local at = { { i, i }, { w - i - q[2], i }, { w - i - q[3], h - i - q[3] }, { i, h - i - q[4] } }
        for c, name in ipairs(CORNERS) do
            if q[c] > 0 then
                put(ctx, layer[1] .. name, at[c][1], at[c][2], q[c], q[c], layer[2] or (c <= 2 and top or foot), 1, n,
                    { file = Media.Corner("outer", name, q[c]) })
            end
        end
    end
    -- Each line stops where its corners start.
    for n, line in ipairs({ { "ink", S.ink, 1 }, { "rim", S.rim, 0 } }) do
        local i = line[3]
        local key = "line" .. line[1]
        put(ctx, key .. "T", r[1], i, w - r[1] - r[2], 1, line[2], 1, n)
        put(ctx, key .. "B", r[4], h - i - 1, w - r[3] - r[4], 1, line[2], 1, n)
        put(ctx, key .. "L", i, r[1], 1, h - r[1] - r[4], line[2], 1, n)
        put(ctx, key .. "R", w - i - 1, r[2], 1, h - r[2] - r[3], line[2], 1, n)
    end
    return ctx
end

-- == Card ==

-- A card w by h px whose header plate is head px tall (0: none). o: framed (a rim all the way
-- round, the accent on the left), lit (a control inside holds the keys: the left line takes the
-- accent), accent.
function Shell.Card(host, w, h, head, s, o)
    local S = Style.SHELL
    local C = S.card
    local P = function(n) return Layout.Px(n, s) end
    local ctx = begin(host)
    local r = radii(C.radius, s, w, h)
    local x, y, bw, bh, br = 1, 0, w - 1, h, r
    if o.framed then
        fill(ctx, { key = "rim", x = 0, y = 0, w = w, h = h, r = r, color = S.rim, sub = -4 })
        x, y, bw, bh, br = P(C.framed.accent), 1, w - P(C.framed.accent) - 1, h - 2, inner(r, 1)
        put(ctx, "line", 0, 0, x, h, o.accent, 1, -2)
    else
        put(ctx, "line", 0, 0, 1, h, o.lit and o.accent or C.line, 1, -2)
    end
    fill(ctx, { key = "fill", x = x, y = y, w = bw, h = bh, r = br, ramp = C.fill, axis = "HORIZONTAL", sub = -3 })
    if head > 0 then
        local pw = bw - 2
        local cut = max(1, round(pw * C.cut))
        fill(ctx, { key = "plate", x = x + 1, y = y, w = pw - cut, h = head, ramp = C.plate, axis = "HORIZONTAL", sub = -1 })
        put(ctx, "plateCut", x + 1 + pw - cut, y, cut, head, C.plate[#C.plate][2], 1, -1, { file = Media.SHELL.cutBL })
        local R = C.rule
        local a, z = x + 1 + P(R.left), x + 1 + pw - P(R.right)
        local m = floor((a + z) / 2)
        put(ctx, "rule1", a, y + head - 1, m - a, 1, R.from, 1, 0, { grad = { "HORIZONTAL", 1, 1, R.fromAlpha, R.toAlpha } })
        put(ctx, "rule2", m, y + head - 1, z - m, 1, R.to, 1, 0, { grad = { "HORIZONTAL", 1, 1, R.toAlpha, 0 } })
    end
    ctx.pinW, ctx.pinAt = w, round(w * 0.8)
    return ctx
end

-- The card's dots (Render.Dots): the right of a w by h px card in two parts clear of its rounded
-- corners, each fading in from the left, x from the card's right edge.
function Shell.CardDots(w, h, s)
    local C = Style.SHELL.card
    local D, r = C.dots, radii(C.radius, s, w, h)
    local corner = max(r[2], r[3])
    local from = round(w * D.from)
    local mid = D.to * (w - corner - from) / max(1, w - from)
    return {
        { x = from - w, y = 0, w = w - corner - from, h = h, from = 0, to = mid },
        { x = -corner, y = r[2], w = corner - 1, h = h - r[2] - r[3], from = mid, to = D.to },
    }
end

-- The line beside the cards (059-J #content:before), h px tall.
function Shell.Gutter(host, h)
    local G = Style.SHELL.gutter
    local ctx = begin(host)
    local x, at = Layout.Px(G.x, 1), round(h * G.at)
    ctx.colors.to = G.to
    put(ctx, "line1", x, 0, 1, at, G.from, 1, 0, { grad = { "VERTICAL", from = "to", to = "line1" } })
    put(ctx, "line2", x, at, 1, h - at, G.to, 1, 0, { grad = { "VERTICAL", 1, 1, 0, 1 } })
    return ctx
end

-- == Button ==

-- A button w by h px. kind "plain", "primary" or "flat" (the preview's states); lit draws its rim
-- in the accent.
function Shell.Button(host, w, h, s, kind, lit, accent)
    local S = Style.SHELL
    local B = S.button
    local ctx = begin(host)
    if kind == "flat" then
        fill(ctx, { key = "rim", x = 0, y = 0, w = w, h = h, color = lit and accent or S.edge, sub = 0 })
        fill(ctx, { key = "fill", x = 1, y = 1, w = w - 2, h = h - 2, color = S.base, sub = 1 })
        return ctx
    end
    local top, foot, edge = B.top, B.foot, S.rim
    if kind == "primary" then
        local Q = B.primary
        top, foot = Style.Mix(Q.top[1], accent, Q.top[2]), Style.Mix(Q.foot[1], accent, Q.foot[2])
        edge = Style.Mix(S.rim, accent, Q.rim)
    end
    local r = radii(B.radius, s, w, h)
    fill(ctx, { key = "drop", x = 0, y = 1, w = w, h = h, r = r, color = S.ink, sub = 0 })
    fill(ctx, { key = "rim", x = 0, y = 0, w = w, h = h, r = r, color = lit and accent or edge, sub = 1 })
    fill(ctx, { key = "fill", x = 1, y = 1, w = w - 2, h = h - 2, r = inner(r, 1), ramp = { { 0, top }, { 1, foot } },
        axis = "VERTICAL", sub = 2 })
    return ctx
end

-- == Search (059-J .header-search, .search-result) ==

-- A box w by h px with a 1 px rim: the search field, or a result.
local function boxed(host, w, h, rim, body)
    local ctx = begin(host)
    put(ctx, "fill", 0, 0, w, h, body, 1, 0)
    put(ctx, "rimT", 0, 0, w, 1, rim, 1, 1)
    put(ctx, "rimB", 0, h - 1, w, 1, rim, 1, 1)
    put(ctx, "rimL", 0, 0, 1, h, rim, 1, 1)
    put(ctx, "rimR", w - 1, 0, 1, h, rim, 1, 1)
    return ctx
end

function Shell.SearchField(host, w, h)
    return boxed(host, w, h, Style.SHELL.rim, Style.SHELL.base)
end

-- lit: the share the pointer lights it by, 0 to 1. picked: the one Enter opens.
function Shell.SearchResult(host, w, h, lit, picked, accent)
    local R = Style.SHELL.result
    return boxed(host, w, h, picked and accent or R.rim, Style.Toward(R.fill, R.hover, picked and 1 or lit or 0))
end

-- The Inset Sweep over the field, whole: its rim and its wash in the accent.
function Shell.SearchSweep(host, w, h, accent)
    local W = Style.SHELL.search.wash
    local ctx = begin(host)
    put(ctx, "wash", 1, 1, w - 2, h - 2, accent, 1, 0, { grad = { "HORIZONTAL", 1, 1, W[1], W[2] } })
    put(ctx, "rimT", 0, 0, w, 1, accent, 1, 1)
    put(ctx, "rimB", 0, h - 1, w, 1, accent, 1, 1)
    put(ctx, "rimL", 0, 1, 1, h - 2, accent, 1, 1)
    put(ctx, "rimR", w - 1, 1, 1, h - 2, accent, 1, 1)
    return ctx
end

-- The line, t px wide, round the part of a preview under the pointer.
function Shell.Reveal(host, w, h, t, accent)
    local ctx = begin(host)
    put(ctx, "top", 0, 0, w, t, accent)
    put(ctx, "bottom", 0, h - t, w, t, accent)
    put(ctx, "left", 0, t, t, h - 2 * t, accent)
    put(ctx, "right", w - t, t, t, h - 2 * t, accent)
    return ctx
end

-- == Spine marker ==

-- The marker's box, w by h px at x, y: the accent line, a fill fading to the right with rounded
-- right corners, and its two hairlines. add(key, x, y, w, h, alpha, sub, o) takes each part; the
-- color is the accent's.
function Shell.Marker(add, x, y, w, h, line, s)
    local M = Style.SHELL.marker
    local r = min(Layout.Px(M.radius, s), floor(h / 2))
    local a = x + line
    local m = x + round(w * M.at)
    local z = x + w - r
    m = min(m, z)
    add("active", a, y, m - a, h, 1, 0, { grad = { "HORIZONTAL", 1, 1, M.from, M.mid } })
    add("active2", m, y, z - m, h, 1, 0, { grad = { "HORIZONTAL", 1, 1, M.mid, M.to } })
    add("activeTR", z, y, r, r, M.to, 0, { file = Media.Corner("round", "TR", r) })
    add("activeBR", z, y + h - r, r, r, M.to, 0, { file = Media.Corner("round", "BR", r) })
    add("activeR", z, y + r, r, h - 2 * r, M.to, 0)
    add("top", a, y, z - a, 1, M.top, 1)
    add("bottom", a, y + h - 1, z - a, 1, M.bottom, 1)
    add("arcTR", z, y, r, r, M.top, 1, { file = Media.SHELL.arcTR })
    add("arcBR", z, y + h - r, r, r, M.bottom, 1, { file = Media.SHELL.arcBR })
    add("line", x, y, line, h, 1, 2)
end
