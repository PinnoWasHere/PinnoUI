-- A speech bubble (Shells.lua, and the settings' preview): the words, one shape round them and its tail, and the speaker's name on a tag.
-- Style.BUBBLE has the looks and the layers, BubbleShape.lua the shapes. Its place is the tail's tip. The words are measured apart, on no
-- bubble: one on the screen hangs on the game's, and may refuse to be measured.

local _, ns = ...
if not ns.ready then return end

local Render, Geometry, Style, Shape = ns.Render, ns.Geometry, ns.Style, ns.BubbleShape
local S = Style.BUBBLE

local Bubble = {}
ns.Bubble = Bubble

local DEFAULTS = Style.BubbleDefaults()

-- A bubble setting, plain, or its default.
local function get(key) return Style.BannerPlain(ns.Get("bubbles." .. key), DEFAULTS[key]) end
Bubble.Get = get

-- A layer's color and opacity.
local function layer(key) return get(key .. "Color"), DEFAULTS[key .. "Alpha"] and get(key .. "Alpha") or 1 end

local PLAIN = { outline = "", shadow = false }

-- == Measuring ==

local ruler
local sizes, kept = {}, 0

-- The width and height in px of text at px high, wrapped at wrap px (nil: never), and whether it is one line. Kept, for a bubble is drawn
-- again after each change.
local function measure(text, px, wrap)
    local key = px .. ":" .. (wrap or 0) .. ":" .. text
    local s = sizes[key]
    if s then return s[1], s[2], s[3] end
    if not ruler then
        ruler = Render.Text(CreateFrame("Frame", nil, UIParent), "GameFontHighlight")
        ruler:SetPoint("CENTER", UIParent, "CENTER")
        ruler:SetWordWrap(true)
        ruler:Hide()
    end
    local unit = Geometry.Px(ruler, 1)
    Render.Font(ruler, Style.TYPE.title.font, px, PLAIN)
    ruler:SetWidth(0)
    ruler:SetText(text)
    local wide = (ruler:GetUnboundedStringWidth() or 0) / unit
    local one = not wrap or wide <= wrap
    if not one then
        ruler:SetWidth(wrap * unit)
        wide = math.min(wrap, ruler:GetWrappedWidth() / unit)
    end
    if kept >= 100 then sizes, kept = {}, 0 end
    s = { math.ceil(wide), (ruler:GetStringHeight() or 0) / unit, one }
    sizes[key], kept = s, kept + 1
    return s[1], s[2], s[3]
end

-- == The parts ==

local DARK = { lean = true, dark = true }

local function formOf(look, kind)
    if look == "lean" then return "panel" end
    return S.shaped[look] and S.forms[kind] or "balloon"
end

local function groundOf(look, kind)
    if DARK[look] then return "Dark" end
    return S.shaped[look] and S.grounds[kind] or "Paper"
end

-- The layer the words take their color from. A shape of its own tells party talk already.
local function wordsOf(look, kind)
    if DARK[look] then return "Dark" .. S.words[kind] end
    return "Text" .. S.words[S.shaped[look] and kind == "party" and "say" or kind]
end

-- The lines round the shape, the lowest first, each { layer, from, to } in px past its edge. One lies a px under the next.
local function linesOf(look, form, kind)
    local ink, white, party = get("lineSize"), get("edgeSize"), get("partySize")
    if look == "lean" then return { { "Edge", ink - 1, ink + white }, { "Line", -1, ink } } end
    if look == "dark" then return { { "Line", white - 1, white + ink }, { "Edge", 0, white } } end
    if S.shaped[look] and kind == "party" then return { { "Line", party - 1, party + ink }, { "Party", 0, party } } end
    return { { "Line", 0, ink } }
end

-- The colored end of a leaning panel, over its left edge.
local function drawEnd(o, key, W, H, shape, x, y, k)
    if o.cap then o.cap:SetShown(key ~= nil) end
    if not key then return end
    o.cap = o.cap or Render.Unsnapped(Render.Solid(o.host, "BACKGROUND", -3))
    local left, top, foot, wide = shape.left + x, shape.top + y, 2 * shape.mid - shape.top + y, S.cap * k
    Render.SoftQuad(o.cap, o.box, W, H, { { left + shape.lean, top }, { left + shape.lean + wide, top }, { left + wide, foot }, { left, foot } },
        Geometry.Px(o.host, 1))
    Render.Paint(o.cap, layer(key))
end

-- The speaker's name on a tag at the body's top left corner, in their class's color, a creature's in its own.
local function drawTag(o, who, form, shape, at, up, k)
    if o.tag then o.tag.host:SetShown(who ~= nil) end
    if not who then return end
    if not o.tag then
        local host = CreateFrame("Frame", nil, o.host)
        o.tag = Render.Cell(host, "ARTWORK", 1)
        o.name = Render.Text(host, "GameFontHighlight")
        o.name:SetPoint("CENTER", o.tag.box, "CENTER")
        o.name:SetWordWrap(false)
    end
    local T, unit = S.tag, Geometry.Px(o.tag.host, 1)
    local own = k * get("nameSize")
    local px, line = math.max(6, T.words * own), T.line
    local W, H = measure(who.name, px) + math.ceil(2 * T.pad * own) + 2 * line, Geometry.Snap(T.high * own) + 2 * line
    local color, alpha = layer("Tag")
    if who.class then
        local pair = Style.MaterialPair("class", who.class)
        color = pair and pair[1] or Style.ClassColor(who.class)
    end
    local move = T.at[form]
    local x, foot = shape.left + move[1] * k - line, shape.top + (move[2] + T.high) * k + line
    o.tag.box:ClearAllPoints()
    o.tag.box:SetPoint("BOTTOMLEFT", at, "BOTTOM", x * unit, (up - foot) * unit)
    o.tag.box:SetSize(W * unit, H * unit)
    local ink, inkAlpha = layer("Line")
    Render.CellPaint(o.tag, W, H, H * Style.COMIC.button.lean, "plate", { color = color, alpha = alpha }, { color = ink, alpha = inkAlpha, size = line })
    Render.Font(o.name, Style.TYPE.title.font, px, PLAIN)
    Render.TextColor(o.name, Style.Letters(color))
    o.name:SetText(who.name)
end

-- == A bubble ==

-- A bubble on frame host. words: its font string, on host or on a frame over it.
function Bubble.New(host, words)
    return { host = host, words = words, box = Render.Area(host, "BACKGROUND", -8),
        shade = Render.Fan(host, "BACKGROUND", -7), shadeLine = Render.Ink(host, "BACKGROUND", -6),
        fill = Render.Fan(host, "BACKGROUND", -4), lines = { Render.Ink(host, "BORDER", 1), Render.Ink(host, "BORDER", 2) } }
end

-- Draws bubble o for text, said by who ({ kind, name, class }, BubbleTalk.lua), its words px high and set by their owner. The tail's tip lies
-- up px over the middle of frame at's bottom. Returns the px the bubble reaches from its tip: left, right and up.
function Bubble.Draw(o, text, who, px, at, up)
    local look, kind = get("look"), who.kind
    local form, k, unit = formOf(look, kind), px / S.high, Geometry.Px(o.host, 1)
    if kind == "yell" and look ~= "lean" then px = px * S.loud end
    local wrap = S.wrap * px / S.high
    local w, h, one = measure(text, px, wrap)
    local shape = Shape.Of(form, w, h, one, k)

    -- The box holds the shape in whole px, and every point hangs from it.

    local l, t, r, b = 0, 0, 0, 0
    for _, p in ipairs(shape.pts) do l, r, t, b = math.min(l, p[1]), math.max(r, p[1]), math.min(t, p[2]), math.max(b, p[2]) end
    local x, y = math.ceil(-l), math.ceil(-t)
    local W, H = x + math.ceil(r), y + math.ceil(b)
    local pts, low, drop = {}, {}, S.drop
    for i, p in ipairs(shape.pts) do
        pts[i] = { p[1] + x, p[2] + y }
        low[i] = { p[1] + x + drop[1], p[2] + y + drop[2] }
    end
    o.box:ClearAllPoints()
    o.box:SetPoint("TOPLEFT", at, "BOTTOM", -x * unit, (up + y) * unit)
    o.box:SetSize(W * unit, H * unit)

    local lines = linesOf(look, form, kind)
    local out = lines[1][3]
    if look == "lean" then
        local c, a = layer("Shadow")
        Render.FanPaint(o.shade, o.box, low, { x + drop[1], shape.mid + y + drop[2] }, c, a)
        Render.InkPaint(o.shadeLine, o.box, W, H, low, 0, out, c, a)
    else
        Render.FanAway(o.shade)
        Render.InkAway(o.shadeLine)
    end
    Render.FanPaint(o.fill, o.box, pts, { x, shape.mid + y }, layer(groundOf(look, kind)))
    for i, line in ipairs(o.lines) do
        local L = lines[i]
        if L then Render.InkPaint(line, o.box, W, H, pts, L[2], L[3], layer(L[1])) else Render.InkAway(line) end
    end
    local cap = look == "lean" and S.ends[kind] or nil
    drawEnd(o, cap, W, H, shape, x, y, k)
    drawTag(o, look == "names" and who.name and who or nil, form, shape, at, up, k)

    -- A little more room than the words measured, so no rounding wraps them anew.

    local words = o.words
    unit = Geometry.Px(words, 1)
    Render.Font(words, Style.TYPE.title.font, px, PLAIN)
    Render.TextColor(words, (layer(wordsOf(look, kind))))
    words:SetWidth((one and w + 8 or wrap + 1) * unit)
    words:ClearAllPoints()
    words:SetPoint("CENTER", at, "BOTTOM", (cap and 4 * k or 0) * unit, (up - shape.mid) * unit)
    return x + out, W - x + out, y + out
end

-- Takes the drawing off again. The words are their owner's.
function Bubble.Away(o)
    Render.FanAway(o.shade)
    Render.FanAway(o.fill)
    Render.InkAway(o.shadeLine)
    for _, line in ipairs(o.lines) do Render.InkAway(line) end
    if o.cap then o.cap:Hide() end
    if o.tag then o.tag.host:Hide() end
end
