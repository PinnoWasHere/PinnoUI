-- A speech bubble (Shells.lua, and the settings' preview): the words, one shape round them and its tail, and the speaker's name on a tag.
-- Style.BUBBLE has the looks and the layers, BubbleShape.lua the shapes, BubbleWords.lua the lines. Its place is the tail's tip. The words
-- are measured apart, on no bubble: one on the screen hangs on the game's, and may refuse to be measured.

local _, ns = ...
if not ns.ready then return end

local Render, Geometry, Style, Media, Shape, Words = ns.Render, ns.Geometry, ns.Style, ns.Media, ns.BubbleShape, ns.BubbleWords
local S = Style.BUBBLE

local Bubble = {}
ns.Bubble = Bubble

local DEFAULTS = Style.BubbleDefaults()

-- A bubble setting, plain, or its default.
local function get(key) return Style.BannerPlain(ns.Get("bubbles." .. key), DEFAULTS[key]) end
Bubble.Get = get

local LAYERS = {}
for _, l in ipairs(S.layers) do LAYERS[l[1]] = l end

-- A layer's color and opacity.
local function layer(key) return LAYERS[key][2], LAYERS[key][3] end

local PLAIN = { outline = "", shadow = false }
local TURNED = { outline = Render.TURNED, shadow = false }

-- == Lettering ==

-- The font and size of words of this kind at px high: the comic letters, or the font the player picked for headings.
local function face(kind, px)
    local of = S.faces[kind] and kind or "words"
    if Media.HeadingKey() ~= Media.TITLE then return Style.TYPE.title.font, px * S.own[of] end
    return S.faces[of][1], px * S.faces[of][2]
end

local ruler
local sizes, kept = {}, 0

-- The width and height in px of text in font at px high, on one line or as many as it has. Kept, for a bubble is drawn again after each change.
local function measure(text, font, px)
    local key = Media.FontFile(font) .. ":" .. px .. ":" .. text
    local s = sizes[key]
    if s then return s[1], s[2] end
    if not ruler then
        ruler = Render.Text(CreateFrame("Frame", nil, UIParent), "GameFontHighlight")
        ruler:SetPoint("CENTER", UIParent, "CENTER")
        ruler:Hide()
    end
    local unit = Geometry.Px(ruler, 1)
    Render.Font(ruler, font, px, PLAIN)
    ruler:SetText(text)
    if kept >= 400 then sizes, kept = {}, 0 end
    s = { (ruler:GetUnboundedStringWidth() or 0) / unit, (ruler:GetStringHeight() or 0) / unit }
    sizes[key], kept = s, kept + 1
    return s[1], s[2]
end

-- == The parts ==

local DARK = { lean = true, dark = true }

local function formOf(look, kind)
    if look == "lean" then return "panel" end
    return S.shaped[look] and S.forms[kind] or "balloon"
end

-- The layers of the shape's fill and of its shade, nil for none.
local function groundOf(look, kind)
    if DARK[look] then return "Dark", "DarkShade" end
    if not S.shaped[look] then return "Paper", "PaperShade" end
    return S.grounds[kind] or "Paper", S.shades[kind]
end

-- The setting the words take their color from, without its "Color". A shape of its own tells party talk already.
local function wordsOf(look, kind)
    if DARK[look] then return "Dark" .. S.words[kind] end
    return "Text" .. S.words[S.shaped[look] and kind == "party" and "say" or kind]
end

-- The lines round the shape, the lowest first, each { layer, from, to, heavy } in px past its edge. One lies a px under the next.
local function linesOf(look, form)
    local ink, white = S.line, S.edge
    if look == "lean" then return { { "Edge", ink - 1, ink + white, S.heavy }, { "Line", -1, ink, S.heavy } } end
    if look == "dark" then return { { "Line", white - 1, white + ink, S.heavy }, { "Edge", 0, white } } end
    if form == "whisper" then return { { "Whisper", -1, S.dash }, { "WhisperLine", -S.dash, S.dash, nil, true } } end
    return { { "Line", -0.5, ink, S.heavy } }
end

-- The points of pts x, y px further, for a line that is heavy or dashed.
local function moved(pts, x, y, heavy, dashed)
    local out = { heavy = heavy, dashed = dashed }
    for i, p in ipairs(pts) do out[i] = { p[1] + x, p[2] + y } end
    return out
end

-- The colored end of a leaning panel, over its left edge.
local function drawEnd(o, key, W, H, shape, x, y, k)
    if o.cap then o.cap:SetShown(key ~= nil) end
    if not key then return end
    o.cap = o.cap or Render.Unsnapped(Render.Solid(o.host, "BACKGROUND", -2))
    local top, foot, wide = shape.corners[1], shape.corners[4], S.cap * k
    Render.SoftQuad(o.cap, o.box, W, H, { { top[1] + x, top[2] + y }, { top[1] + x + wide, top[2] + y }, { foot[1] + x + wide, foot[2] + y },
        { foot[1] + x, foot[2] + y } }, Geometry.Px(o.host, 1))
    Render.Paint(o.cap, layer(key))
end

-- The speaker's name on a turned tag at the body's top left corner, in their class's color, a creature's in its own. one: the words are a
-- single line.
local function drawTag(o, who, form, shape, one, at, up, k)
    if o.tag then o.tag.host:SetShown(who ~= nil) end
    if not who then return end
    if not o.tag then
        local host = CreateFrame("Frame", nil, o.host)
        o.tag = { host = host, box = Render.Area(host, "ARTWORK", 0), fill = Render.Fan(host, "ARTWORK", 1), ink = Render.Ink(host, "ARTWORK", 2) }
        o.name = Render.Text(host, "GameFontHighlight")
        o.name:SetPoint("CENTER", o.tag.box, "CENTER")
        o.name:SetWordWrap(false)
    end
    local T, unit = S.tag, Geometry.Px(o.tag.host, 1)
    local font, size = face("words", 1)
    local px = math.max(6, T.words * k * (font == Style.TYPE.title.font and size or 1))
    local w, h = measure(who.name, font, px) / 2 + T.pad * k, T.high * k / 2
    local color, alpha = layer("Tag")
    if who.class then
        local pair = Style.MaterialPair("class", who.class)
        color = pair and pair[1] or Style.ClassColor(who.class)
    end

    -- Its corners round its middle, the longer sides turned up to the right and the ends a little loose.

    local cos, sin, lean = math.cos(T.turn), math.sin(T.turn), 3 * k
    local W, H = 2 * math.ceil(w + lean + 4), 2 * math.ceil(h + (w + lean) * sin + 4)
    local pts = { heavy = T.heavy }
    for i, p in ipairs({ { -w, -h }, { w + lean, -h - k }, { w, h - k }, { -w - lean, h } }) do
        pts[i] = { W / 2 + p[1] * cos + p[2] * sin, H / 2 + p[2] * cos - p[1] * sin }
    end
    local x = math.min(shape.x - 0.6 * shape.half, shape.x - 0.6 * w)
    local y = shape.top - (T.over[form] + (one and form ~= "burst" and T.single or 0)) * k
    o.tag.box:ClearAllPoints()
    o.tag.box:SetPoint("CENTER", at, "BOTTOM", x * unit, (up - y) * unit)
    o.tag.box:SetSize(W * unit, H * unit)
    Render.FanPaint(o.tag.fill, o.tag.box, pts, color, alpha)
    Render.InkPaint(o.tag.ink, o.tag.box, W, H, pts, -0.5, T.line, layer("Line"))
    Render.Font(o.name, font, px, TURNED)
    Render.TextColor(o.name, Style.Letters(color))
    o.name:SetText(who.name)
    o.name:SetRotation(T.turn)
end

-- == A bubble ==

-- A bubble on frame host.
function Bubble.New(host)
    local words = Render.Text(host, "GameFontHighlight")
    words:SetJustifyH("CENTER")
    words:SetWordWrap(true)
    return { host = host, words = words, box = Render.Area(host, "BACKGROUND", -8),
        low = Render.Fan(host, "BACKGROUND", -7), lowLine = Render.Ink(host, "BACKGROUND", -6),
        fill = Render.Fan(host, "BACKGROUND", -4), shade = Render.Ink(host, "BACKGROUND", -3),
        lines = { Render.Ink(host, "BORDER", 1), Render.Ink(host, "BORDER", 2) } }
end

-- Draws bubble o for text, said by who ({ kind, name, class }, BubbleTalk.lua), its words px high. The tail's tip lies up px over the middle of
-- frame at's bottom. Returns the px the bubble reaches from its tip: left, right and up.
function Bubble.Draw(o, text, who, px, at, up)
    local look, kind = get("look"), who.kind
    local form, k, unit = formOf(look, kind), px / S.high, Geometry.Px(o.host, 1)
    local font, size = face(kind, px)

    -- A line's height, from two texts that both have a break: one without can be measured another way. A font the client has yet to load
    -- has none.

    local _, two = measure("A\nA", font, size)
    local _, three = measure("A\nA\nA", font, size)
    local high = math.max(1, three - two)
    local said = Words.Lay(text, high, S.ratio, S.wide * k, kind == "yell" or get("capitals"), function(s) return (measure(s, font, size)) end)
    local shape = Shape.Of(form, said.widths, high, text, k)

    -- The box holds the shape in whole px, and every point hangs from it.

    local l, t, r, b = 0, 0, 0, 0
    for _, p in ipairs(shape.pts) do l, r, t, b = math.min(l, p[1]), math.max(r, p[1]), math.min(t, p[2]), math.max(b, p[2]) end
    local x, y = math.ceil(-l), math.ceil(-t)
    local W, H = x + math.ceil(r), y + math.ceil(b)
    local pts = moved(shape.pts, x, y)
    o.box:ClearAllPoints()
    o.box:SetPoint("TOPLEFT", at, "BOTTOM", -x * unit, (up + y) * unit)
    o.box:SetSize(W * unit, H * unit)

    local lines = linesOf(look, form)
    local out = lines[1][3]
    if look == "lean" then
        local low = moved(shape.pts, x + S.drop[1], y + S.drop[2])
        local c, a = layer("Shadow")
        Render.FanPaint(o.low, o.box, low, c, a)
        Render.InkPaint(o.lowLine, o.box, W, H, low, 0, out, c, a)
    else
        Render.FanAway(o.low)
        Render.InkAway(o.lowLine)
    end
    local ground, shade = groundOf(look, kind)
    Render.FanPaint(o.fill, o.box, pts, layer(ground))
    if shade then
        local reach = shade == "Party" and S.party or S.shade
        Render.ShadePaint(o.shade, o.box, W, H, pts, reach[1] * k, reach[2] * k, layer(shade))
    else
        Render.InkAway(o.shade)
    end
    for i, line in ipairs(o.lines) do
        local L = lines[i]
        if L then Render.InkPaint(line, o.box, W, H, moved(shape.pts, x, y, L[4], L[5]), L[2], L[3], layer(L[1])) else Render.InkAway(line) end
    end
    local cap = look == "lean" and S.ends[kind] or nil
    drawEnd(o, cap, W, H, shape, x, y, k)
    drawTag(o, look == "names" and who.name and who or nil, form, shape, #said.widths == 1, at, up, k)

    -- A little more room than the words measured, so no rounding wraps them anew.

    local words = o.words
    unit = Geometry.Px(words, 1)
    Render.Font(words, font, size, PLAIN)
    Render.TextColor(words, get(wordsOf(look, kind) .. "Color"))
    words:SetWidth((math.ceil(math.max(unpack(said.widths))) + 8) * unit)
    words:SetText(said.text)
    words:ClearAllPoints()
    words:SetPoint("CENTER", at, "BOTTOM", (shape.x + (cap and 4 * k or 0)) * unit, (up - shape.mid) * unit)
    return x + out, W - x + out, y + out
end

-- Takes the drawing off again.
function Bubble.Away(o)
    Render.FanAway(o.low)
    Render.FanAway(o.fill)
    Render.InkAway(o.lowLine)
    Render.InkAway(o.shade)
    for _, line in ipairs(o.lines) do Render.InkAway(line) end
    if o.cap then o.cap:Hide() end
    if o.tag then o.tag.host:Hide() end
    o.words:SetText("")
end
