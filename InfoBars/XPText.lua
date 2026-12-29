-- The colors of the experience bar's level, percent and right texts (docs/tasks/lane-look-xptext.yaml).
--
-- A Class (dark) text is dark in the color of the fill under it and light on the bare track, as the
-- Player's texts are (Style.DarkInk, Render.TextSplit). The bar's fill is several rectangles in several
-- colors, all plain numbers, so each text is cut into zones (Render.TextZones) along the edges of the
-- rectangles it lies on, read from the draw list the bar was just drawn from. Until the player sets
-- Darkness, an ink that would not read there goes darker, or light on a fill too dark for any dark ink
-- (Style.InkOn).

local _, ns = ...
if not ns.ready then return end

local Layout, Render, Style, Geometry, XPBar = ns.Layout, ns.Render, ns.Style, ns.Geometry, ns.XPBar

local XPText = {}
ns.XPText = XPText

local max, min = math.max, math.min

-- Px past a text's measured ends that still count as under it.
local SLACK = 2

-- Where an ink moves to read (Style.InkOn).
local BLACK, WHITE = 0, 1

local function floats(b) return { b[1] / 255, b[2] / 255, b[3] / 255 } end

-- The fills in paint order, each with the draw list's items that make it up.
local FILLS = { { "rested", { "xp:rested" } }, { "banked", { "xp:banked" } },
    { "earned", { "xp:earned", "xp:earnedTop", "xp:earnedBottom" } } }

-- The fills on a W by H px bar drawn with list, topmost last: { name, x0, y0, x1, y1, items }. A fill
-- cut short by the border counts as reaching under it.
local function fills(list, W, H)
    local byKey, rim, out = {}, list.rim or 0, {}
    for i = 1, #list do byKey[list[i].key] = list[i] end
    for _, fill in ipairs(FILLS) do
        local g
        for _, key in ipairs(fill[2]) do
            local it = byKey[key]
            if it then
                g = g or { name = fill[1], x0 = W, y0 = H, x1 = 0, y1 = 0, items = {} }
                g.x0, g.y0 = min(g.x0, it.x), min(g.y0, it.y)
                g.x1, g.y1 = max(g.x1, it.x + it.w), max(g.y1, it.y + it.h)
                g.items[#g.items + 1] = it
            end
        end
        if g then
            if g.x0 <= rim then g.x0 = 0 end
            if g.y0 <= rim then g.y0 = 0 end
            if g.x1 >= W - rim then g.x1 = W end
            if g.y1 >= H - rim then g.y1 = H end
            out[#out + 1] = g
        end
    end
    return out
end

-- The colors fill g shows at the ends of its part inside box.
local function shades(g, box, colors)
    local out = {}
    for _, it in ipairs(g.items) do
        local x0, x1 = max(box.x0, it.x), min(box.x1, it.x + it.w)
        local y0, y1 = max(box.y0, it.y), min(box.y1, it.y + it.h)
        if x0 <= x1 and y0 <= y1 then
            local grad = it.grad
            if not grad then
                out[#out + 1] = colors[it.tint.a]
            else
                local a, b = colors[grad.from], colors[grad.to]
                local up = grad[1] == "VERTICAL"
                for _, at in ipairs(up and { y0, y1 } or { x0, x1 }) do
                    local k = up and 1 - (at - it.y) / it.h or (at - it.x) / it.w
                    out[#out + 1] = { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k }
                end
            end
        end
    end
    return out
end

-- The ink of text name in box over fill g.
local function fillInk(g, box, colors, c, st, name)
    local key = name .. ".dark"
    local ink = Style.DarkInk(floats(c.pairs[g.name][2]), st[key])
    local under = shades(g, box, colors)
    if Layout.Touched(st, key) or #under == 0 then return ink end
    return Style.InkOn(under, { ink, BLACK }, { Style.PANEL.text, WHITE })
end

-- The ink on the bare track. A track under half opacity shows the world, whose color nothing knows.
local function trackInk(c, st)
    local light, track = Style.PANEL.text, floats(c.track)
    if st.trackAlpha < 0.5 then return light end
    return Style.InkOn({ track }, { light, WHITE }, { Style.DarkInk(track), BLACK })
end

local function same(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end

-- The places in edges strictly between lo and hi, in order, with one far beyond at each end.
local function cuts(edges, lo, hi)
    local out, far = { -Render.SPLIT_REACH }, Render.SPLIT_REACH
    table.sort(edges)
    for _, v in ipairs(edges) do
        if v > lo and v < hi and v ~= out[#out] then out[#out + 1] = v end
    end
    out[#out + 1] = far
    return out
end

-- The middle of the part of a to b that lies between lo and hi.
local function middle(a, b, lo, hi) return (max(a, lo) + min(b, hi)) / 2 end

-- The zones (Render.TextZones) of text name in box { x0, y0, x1, y1 } on a bar H px tall with fills on,
-- in the draw list's colors, colors c (XPBar.Colors) and settings st. The outer zones reach far past the box, so a text
-- drawn wider than it measured still shows. Above and below the bar the text is light.
local function zones(on, colors, H, box, c, st, name)
    local under, inks, out, one = {}, {}, {}, true
    local rows = { 0, H }
    for _, g in ipairs(on) do
        if g.x0 < box.x1 and g.x1 > box.x0 and g.y0 < box.y1 and g.y1 > box.y0 then
            under[#under + 1] = g
            rows[#rows + 1], rows[#rows + 2] = g.y0, g.y1
        end
    end
    rows = cuts(rows, box.y0, box.y1)
    for r = 1, #rows - 1 do
        local top, bottom = rows[r], rows[r + 1]
        local y = middle(top, bottom, box.y0, box.y1)
        local edges, last = {}, nil
        for _, g in ipairs(under) do
            if y > g.y0 and y < g.y1 then edges[#edges + 1], edges[#edges + 2] = g.x0, g.x1 end
        end
        edges = cuts(edges, box.x0, box.x1)
        for i = 1, #edges - 1 do
            local x0, x1 = edges[i], edges[i + 1]
            local x = middle(x0, x1, box.x0, box.x1)
            local piece, ink
            for _, g in ipairs(under) do
                if x > g.x0 and x < g.x1 and y > g.y0 and y < g.y1 then piece = g end
            end
            if piece then
                inks[piece] = inks[piece] or fillInk(piece, box, colors, c, st, name)
                ink = inks[piece]
            elseif y < 0 or y > H then
                ink = Style.PANEL.text
            else
                inks.track = inks.track or trackInk(c, st)
                ink = inks.track
            end
            if last and same(last.ink, ink) then
                last.w = x1 - last.x
            else
                last = { x = x0, y = top, w = x1 - x0, h = bottom - top, ink = ink }
                out[#out + 1] = last
            end
            one = one and same(out[1].ink, ink)
        end
    end
    return one and { out[1] } or out
end

-- Where the text in field of face lies, in px, as XPBar.LayFace places it.
local function boxOf(face, field, st)
    local w, H = face[field]:GetStringWidth() / Geometry.Px(face.frame, 1), face.h
    local inset, size = Layout.Px(Style.XP.tagInset, face.scale), max(4, Layout.Px(XPBar.TextPx(st), face.scale))
    local x = math.floor(face.w / 2 + 0.5) - w / 2
    if field == "left" then x = inset elseif field == "right" then x = face.w - inset - w end
    return { x0 = x - SLACK, x1 = x + w + SLACK, y0 = (H - size) / 2, y1 = (H + size) / 2 }
end

-- Colors the shown texts of face, just drawn with settings st and colors c.
function XPText.Paint(face, st, c)
    local on
    for _, t in ipairs(XPBar.TEXTS) do
        local name, field = t[1], t[2]
        local fs = face[field]
        if fs:IsShown() then
            local source, alpha = st[name .. ".source"], st[name .. ".alpha"]
            if source == "class" then
                local function fade(key, n)
                    return Layout.Touched(st, name .. key) and st[name .. key] or floats(c.pairs.earned[n])
                end
                Render.TextSplit(fs, nil)
                Render.TextGradient(fs, fade(".from", 1), fade(".to", 2), alpha)
            else
                Render.TextGradient(fs, nil)
                local cut
                if source == "custom" then
                    cut = { { ink = st[name .. ".custom"] } }
                else
                    on = on or fills(face.list, face.w, face.h)
                    cut = zones(on, face.list.colors, face.h, boxOf(face, field, st), c, st, name)
                end
                Render.TextZones(fs, cut, alpha, face.origin)
            end
        end
    end
end
