-- The comic page (Study 091; Style.SHEET): what a large window of PenUltimate UI's own stands on. The settings window and the first-time setup
-- draw with it.
--
--   Sheet.Box      the window's box: its ink border, the white line round it and its flat shadow
--   Sheet.Page     the paper between the head and the foot
--   Sheet.Head     the strip on top, with the logo over its warm red corner
--   Sheet.Foot     the strip along the bottom
--   Sheet.Panel    a panel with an ink line round it, from its four corners, so any side may slant
--   Sheet.Splash   a panel with rays and dots in the class's color, its foot rising to the right
--
-- Each is made once on a frame, as that frame's own textures, so every child frame lies over it. Its paint function takes sizes in physical
-- px, with s the window's scale (Layout.Scale), and may run at each layout: what has not changed is not placed again. Nothing here
-- moves: a panel that comes and goes is made on a frame of its own, for Passage.

local _, ns = ...
if not ns.ready then return end

local Render, Style, Media, Geometry, Construct = ns.Render, ns.Style, ns.Media, ns.Geometry, ns.Construct
local C = Style.COMIC

local Sheet = {}
ns.Sheet = Sheet

local function px(n, s) return math.floor(n * s + 0.5) end

-- A line of n px at scale s, never less than one.
local function line(n, s) return math.max(1, px(n, s)) end

-- The corners of an upright panel w by h px at x, y.
local function square(x, y, w, h) return { { x, y }, { x + w, y }, { x + w, y + h }, { x, y + h } } end
Sheet.Square = square

local function solid(host, sub) return Render.Solid(host, "BACKGROUND", sub) end

local function tiled(host, layer, sub, file)
    local t = Render.Solid(host, layer, sub)
    t:SetTexture(file, "REPEAT", "REPEAT")
    return t
end

-- Where the rays' picture lies, from its middle x, y far px to the right (dir 1) or to the left (dir -1).
local function rays(x, y, far, dir)
    local high = far / Media.COMIC.sun.aspect
    return { x, y - high / 2, dir * far, high }
end

-- Where dots D (Media.COMIC) lie, their rows over high px from y down.
local function rows(D, x, y, high) return { x, y, high / D.rows * D.across, high } end

-- == The box ==

-- host: the window's frame. under: the frame the shadow is on (nil: host).
function Sheet.Box(host, under)
    return { host = host, ground = solid(host, -8), border = Render.Ink(host, "BORDER", 2), print = Render.BoxPrint(host, host, under) }
end

-- W by H px. The border lies inside the frame, the white line and the shadow outside it.
function Sheet.BoxPaint(o, W, H, s)
    local S, D, all = Style.SHEET, C.drop, square(0, 0, W, H)
    Render.Patch(o.ground, o.host, o.host, W, H, all)
    Render.Paint(o.ground, C.panel, 1)
    Render.InkPaint(o.border, o.host, W, H, all, -line(S.edge, s), 0, C.ink, 1)
    Render.BoxPrintLay(o.print, 0, { color = C.white, alpha = 1, size = line(S.keyline, s) },
        { color = D.color, alpha = D.alpha, size = px(D.x, s), y = px(D.y, s) })
end

-- == The page, the head and the foot ==

function Sheet.Page(host) return { host = host, fill = solid(host, -7) } end

function Sheet.PagePaint(o, W, H, s)
    local S = Style.SHEET
    local e, top, foot = line(S.edge, s), px(S.head, s), px(S.foot, s)
    Render.Patch(o.fill, o.host, o.host, W, H, square(e, top, W - 2 * e, H - top - foot))
    Render.Paint(o.fill, S.paper, 1)
end

-- lift: how many frame levels over host the logo lies, which hangs over the head's foot (nil: 9).
function Sheet.Head(host, lift)
    local over = CreateFrame("Frame", nil, host)
    over:SetAllPoints(host)
    over:SetFrameLevel(host:GetFrameLevel() + (lift or 9))
    local sun, dots = Media.COMIC.sun.file, Media.COMIC.inkDots.file
    local function art(sub, file) return tiled(host, "BACKGROUND", sub, file) end
    return { host = host, fill = solid(host, -6), rays = art(-5, sun), dots = art(-4, dots),
        corner = solid(host, -3), left = art(-2, sun), right = art(-2, sun), cornerDots = art(-1, dots),
        ink = solid(host, 0), white = solid(host, 1), rule = solid(host, 2), logo = Render.Logo(over) }
end

-- The head of a W by H px window. live (a grip drag step at one scale): only the strip's rays and dots, which are cut anew as it widens. The
-- rest hangs from the window's sides.
function Sheet.HeadPaint(o, W, H, s, live)
    local S, host, unit = Style.SHEET, o.host, Geometry.Px(o.host, 1)
    local L, M = S.logo, S.mast
    local e, rule = line(S.edge, s), line(S.line, s)
    local top, foot = e, px(S.head, s) - rule
    local x0 = e + px(L.width, s)
    local x1 = x0 + px(L.lean, s)
    local cx, cy = e + px(L.ray, s), (top + foot) / 2
    local dots = rows(Media.COMIC.inkDots, 0, top, px(L.dots, s))
    local low = math.min(foot, top + dots[4])
    local function patch(t, pts, color, box)
        Render.Patch(t, host, host, W, H, pts, box, unit)
        if not live then Render.Paint(t, color, 1) end
    end

    local mast = { { x0, top }, { W - e, top }, { W - e, foot }, { x0, foot } }
    patch(o.rays, mast, M.ray, rays(cx, cy, W - e - cx, 1))
    patch(o.dots, { mast[1], mast[2], { W - e, low }, { x0, low } }, M.dot, dots)
    if live then return end
    patch(o.fill, mast, M.fill)

    -- The corner's end x px down the strip. It lies under the ink line.

    local function at(y) return x1 + (x0 - x1) * (y - top) / (foot - top) end
    local far = Media.COMIC.sun.aspect * math.max(x1 - cx, foot - top)
    patch(o.corner, { { e, top }, { x1, top }, { x0, foot }, { e, foot } }, L.fill)
    patch(o.left, { { e, top }, { cx, top }, { cx, foot }, { e, foot } }, L.rays, rays(cx, cy, far, -1))
    patch(o.right, { { cx, top }, { x1, top }, { x0, foot }, { cx, foot } }, L.rays, rays(cx, cy, far, 1))
    patch(o.cornerDots, { { e, top }, { x1, top }, { at(low), low }, { e, low } }, L.dot, dots)

    -- Measured across, a leaning line is wider than it is thick.

    local k = math.sqrt((x1 - x0) ^ 2 + (foot - top) ^ 2) / (foot - top) * s
    local function slash(t, l, color)
        local a, z = l[1] * k, (l[1] + l[2]) * k
        Render.SoftQuad(Render.Unsnapped(t), host, W, H, { { x1 + a, top }, { x1 + z, top }, { x0 + z, foot }, { x0 + a, foot } }, unit)
        Render.Paint(t, color, 1)
    end
    slash(o.ink, L.ink, C.ink)
    slash(o.white, L.white, S.paper)

    patch(o.rule, square(e, foot, W - 2 * e, rule), C.ink)
    Render.SizeLogo(o.logo, host, px(L.high, s))
    o.logo:ClearAllPoints()
    o.logo:SetPoint("TOPLEFT", host, "TOPLEFT", px(L.x, s) * unit, -px(L.y, s) * unit)
end

-- The px from the window's left where the head is free, past the logo's corner.
function Sheet.HeadFrom(s)
    local S = Style.SHEET
    return line(S.edge, s) + px(S.logo.width + S.logo.lean + S.logo.ink[2] + S.gutter, s)
end

function Sheet.Foot(host) return { host = host, fill = solid(host, -6), rule = solid(host, -5) } end

-- The foot of a W by H px window.
function Sheet.FootPaint(o, W, H, s)
    local S = Style.SHEET
    local e, high = line(S.edge, s), px(S.foot, s)
    Render.Patch(o.fill, o.host, o.host, W, H, square(e, H - high, W - 2 * e, high - e))
    Render.Paint(o.fill, S.raised, 1)
    Render.Patch(o.rule, o.host, o.host, W, H, square(e, H - high, W - 2 * e, line(S.line, s)))
    Render.Paint(o.rule, C.ink, 1)
end

-- == Panels ==

-- A panel on frame host, in layer (nil: BACKGROUND) at sublevel sub (nil: 0), its line at the next one.
function Sheet.Panel(host, layer, sub)
    layer, sub = layer or "BACKGROUND", sub or 0
    return { host = host, fill = Render.Solid(host, layer, sub), ink = Render.Ink(host, layer, sub + 1) }
end

-- Whether panel o stands as painted: its color and line are the same, and each corner is as far from region at's nearest sides as it was, so
-- it followed at by itself. A panel with a side that hangs from both sides of at, or a corner by at's middle, is always painted.
local function stands(o, at, W, H, pts, size, color, unit)
    local a, b, c, d, near = pts[1], pts[2], pts[3], pts[4], size + 2
    local mx, my = W / 2, H / 2
    local ax, bx, cx, dx = a[1] - mx, b[1] - mx, c[1] - mx, d[1] - mx
    local ay, by, cy, dy = a[2] - my, b[2] - my, c[2] - my, d[2] - my
    local fixed = ax * dx > 0 and bx * cx > 0 and ay * by > 0 and cy * dy > 0
        and math.min(math.abs(ax), math.abs(bx), math.abs(cx), math.abs(dx), math.abs(ay), math.abs(by), math.abs(cy), math.abs(dy)) > near
    local r, g, l = Style.Channels(color)
    local now, was = { size, unit, r, g, l }, o.hang
    for i, p in ipairs(pts) do

        -- From the far side below 0, so no distance reads as one from the near side.

        now[2 * i + 4] = p[1] < mx and p[1] or p[1] - W - 1
        now[2 * i + 5] = p[2] < my and p[2] or p[2] - H - 1
    end
    local same = fixed and was and o.hangAt == at and o.ink.on
    for i = 1, same and #now or 0 do same = same and now[i] == was[i] end
    o.hang, o.hangAt = fixed and now or nil, at
    return same
end

-- Paints panel o on region at, W by H px: pts are its four corners clockwise from the top left, in px from at's top left, y down. The ink
-- line lies outside them, size px wide (nil: Style.SHEET.line at scale s).
function Sheet.PanelPaint(o, at, W, H, pts, color, s, size)
    size = size or line(Style.SHEET.line, s)
    local unit = Geometry.Px(o.host, 1)
    if stands(o, at, W, H, pts, size, color, unit) then return end
    o.ink.unit = unit
    Render.Patch(o.fill, o.host, at, W, H, Construct.Grow(pts, size / 2), nil, unit)
    Render.Paint(o.fill, color, 1)
    Render.InkPaint(o.ink, at, W, H, pts, 0, size, C.ink, 1)
end

-- Shows a painted panel, or takes it away.
function Sheet.PanelShown(o, on)
    o.fill:SetAlpha(on and 1 or 0)
    if not on then Render.InkAway(o.ink) end
end

-- == The splash ==

function Sheet.Splash(host, layer, sub)
    layer, sub = layer or "BACKGROUND", sub or 0
    local sun = Media.COMIC.sun.file
    return { host = host, fill = Render.Solid(host, layer, sub), left = tiled(host, layer, sub + 1, sun), right = tiled(host, layer, sub + 1, sun),
        dots = tiled(host, layer, sub + 2, Media.COMIC.rise.file), ink = Render.Ink(host, layer, sub + 3) }
end

-- Takes splash o away, or lets the next paint show it.
function Sheet.SplashShown(o, on)
    for _, t in ipairs({ o.fill, o.left, o.right, o.dots }) do t:SetAlpha(on and 1 or 0) end
    if not on then Render.InkAway(o.ink) end
end

-- The colors of a splash in scene "mid", "dark" or "bright": its ground, its rays and its dots.
function Sheet.SplashColors(scene)
    local deep, scenes = Style.AccentDeep(), Style.SHEET.splash.scenes
    local k = scenes[scene] or scenes.mid
    local to = k.bright and C.white or C.ink
    return Style.Mix(deep, to, k[1]), Style.Mix(deep, to, k[2]), deep
end

-- The corners of a splash w by h px at x, y whose foot rises rise px to its right, its right end leaning lean px in to the foot (nil: 0).
function Sheet.SplashShape(x, y, w, h, rise, lean)
    return { { x, y }, { x + w, y }, { x + w - (lean or 0), y + h - rise }, { x, y + h } }
end

-- Paints splash o on region at, W by H px, at box { x, y, w, h } px in it. look: scene (nil: "mid"), rise (nil: Style.SHEET.splash's at scale
-- s), lean (nil: 0), x and y, the rays' middle as shares of the box (nil: Style.SHEET.splash's). live (a grip drag step): its colors stay as painted.
function Sheet.SplashPaint(o, at, W, H, box, look, s, live)
    local P, x, y, w, h = Style.SHEET.splash, box[1], box[2], box[3], box[4]
    local rise = look.rise or px(P.rise, s)
    local cx, cy = x + px(w, look.x or P.x), y + px(h, look.y or P.y)
    local size = line(Style.SHEET.line, s)
    local edge = Sheet.SplashShape(x, y, w, h, rise, look.lean)

    -- The art runs on under the middle of the line, whose edges are soft.

    local pts = Construct.Grow(edge, size / 2)
    local up = { cx, pts[1][2] }
    local mid = { cx, pts[4][2] + (pts[3][2] - pts[4][2]) * (cx - pts[4][1]) / (pts[3][1] - pts[4][1]) }
    local unit, ground, ray, dot = Geometry.Px(o.host, 1)
    if not live then ground, ray, dot = Sheet.SplashColors(look.scene) end
    local function patch(t, corners, color, alpha, picture)
        Render.Patch(t, o.host, at, W, H, corners, picture, unit)
        if not live then Render.Paint(t, color, alpha) end
    end
    patch(o.fill, pts, ground, 1)

    -- The rays reach the farthest corner, whichever side it is on.

    local far = size + math.max(cx - x, x + w - cx, 2 * Media.COMIC.sun.aspect * math.max(cy - y, y + h - cy))
    patch(o.left, { pts[1], up, mid, pts[4] }, ray, 1, rays(cx, cy, far, -1))
    patch(o.right, { up, pts[2], pts[3], mid }, ray, 1, rays(cx, cy, far, 1))
    local high = math.max(1, px(h, P.dots))
    local top = pts[4][2] - high
    patch(o.dots, { { pts[4][1], top }, { pts[3][1], top }, pts[3], pts[4] }, dot, P.dotAlpha, rows(Media.COMIC.rise, x, top, high))
    o.ink.unit = unit
    Render.InkPaint(o.ink, at, W, H, edge, 0, size, C.ink, 1)
end
