-- A burst, and the heavy line round big lettering, drawn one way everywhere: the level on a window's burst, the level up and pull timer
-- banners, the death banner's words and the AFK clock. Style.BURST holds the shape and the lines' sizes, and Global appearance, Bursts, what
-- the player picked.
--
-- The client's own outlines are 1 or 2 px at any size, too thin on big letters. So a big text stands on copies of itself in the line's
-- color, set in a ring round it, one layer under it. They take its words, opacity and place.

local _, ns = ...
if not ns.ready then return end

local Geometry, Media, Render, Style = ns.Geometry, ns.Media, ns.Render, ns.Style
local S = Style.BURST

local Burst = {}
ns.Burst = Burst

local function global(key) return ns.Links.Global("burst." .. key) end

local function alike(a, b) return a == b or a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end

-- Whether what stands (nil: nothing) was painted from the same colors and the same 7 values. A slider's drag paints every frame, so what stands
-- as it should is left alone.
local function same(a, b)
    if not a or not alike(a.c1, b.c1) or not alike(a.c2, b.c2) or not alike(a.c3, b.c3) then return false end
    for i = 1, 7 do if a[i] ~= b[i] then return false end end
    return true
end

-- == The burst ==

local bursts = setmetatable({}, { __mode = "k" })   -- every burst made -> true

-- A burst on frame host, in layer from sublevel sub to the fourth over it: { box, fill }. The caller places box, which Burst.Paint sizes.
function Burst.New(host, layer, sub)
    local o = { host = host, box = Render.Area(host, layer, sub), fill = Render.Solid(host, layer, sub), white = Render.Ink(host, layer, sub + 1),
        ink = Render.Ink(host, layer, sub + 3) }
    o.fill:SetTexture(Media.COMIC.star.fill)
    o.fill:SetAllPoints(o.box)
    bursts[o] = true
    return o
end

-- The burst's corners in a box W by H px, its longest point R px high.
local function corners(W, H, R)
    local pts = {}
    for i = 0, 2 * S.points - 1 do
        local a = i * math.pi / S.points + S.turn
        local r = R * (i % 2 == 1 and S.short or 1) * (i % 4 == 0 and S.keep or 1)
        pts[i + 1] = { W / 2 + math.cos(a) * r * S.wide, H / 2 + math.sin(a) * r }
    end
    return pts
end

-- Paints burst o, R px from its middle to its longest point up, in color at alpha. unit: a px in the host's units, for a host whose scale
-- moves.
function Burst.Paint(o, R, color, alpha, unit)
    unit = unit or Geometry.Px(o.host, 1)
    local inkSize, inkColor, inkAlpha = global("lineSize"), global("lineColor"), alpha * global("lineOpacity")
    local whiteSize, whiteColor, whiteAlpha = global("edgeSize"), global("edgeColor"), alpha * global("edgeOpacity")
    local key = { R, alpha, unit, inkSize, inkAlpha, whiteSize, whiteAlpha, c1 = color, c2 = inkColor, c3 = whiteColor }
    if same(o.key, key) then return end
    o.key, o.last = key, { R, color, alpha, unit }
    o.white.unit, o.ink.unit = unit, unit
    local W, H = 2 * R * Media.COMIC.star.wide, 2 * R * Media.COMIC.star.high
    o.box:SetSize(W * unit, H * unit)
    Render.Paint(o.fill, color, alpha)
    o.fill:Show()
    local pts = corners(W, H, R)
    local ink, white = R * S.ink * inkSize, R * S.white * whiteSize
    local lap = ink > 0 and 0.5 or 0                -- each line runs a little under the next
    Render.InkPaint(o.white, o.box, W, H, pts, white > 0 and ink - lap or ink, ink + white, whiteColor, whiteAlpha)
    Render.InkPaint(o.ink, o.box, W, H, pts, -lap, ink, inkColor, inkAlpha)
end

function Burst.Away(o)
    o.key, o.last = nil, nil
    o.fill:Hide()
    Render.InkAway(o.white)
    Render.InkAway(o.ink)
end

-- == Big lettering ==

local RING = 12

-- The layer the copies of a text in each layer are in. The client draws every text of a layer at that layer's top, whatever its sublevel, so
-- copies in the text's own layer could cover it.
local UNDER = { BORDER = "BACKGROUND", ARTWORK = "BORDER", OVERLAY = "ARTWORK", HIGHLIGHT = "OVERLAY" }
local lined = setmetatable({}, { __mode = "k" })    -- text -> { copies, size, share (nil: no line), set, color, on, key }

local function words(o, fs)
    local s = fs:GetText()
    if o.said == s then return end
    o.said = s
    for _, t in ipairs(o.copies) do t:SetText(s) end
end

local function seen(o, fs)
    local on, alpha = o.on and fs:IsShown(), fs:GetAlpha()
    if o.up == on and o.alpha == alpha then return end
    o.up, o.alpha = on, alpha
    for _, t in ipairs(o.copies) do
        t:SetShown(on)
        t:SetAlpha(alpha)
    end
end

local function home(o, fs)
    for _, t in ipairs(o.copies) do t:SetParent(fs:GetParent()) end
end

local function follow(o, fs)
    for method, f in pairs({ SetText = words, SetFormattedText = words, SetAlpha = seen, Show = seen, Hide = seen, SetShown = seen, SetParent = home }) do
        hooksecurefunc(fs, method, function() if o.on then f(o, fs) end end)
    end
end

-- About four copies lie over each other in the line, so each is thinner than the line is to look.
local function thin(alpha) return 1 - (1 - alpha) ^ 0.25 end

local function ring(o, fs)
    local far, parent = o.size * o.share * global("textSize"), fs:GetParent()
    local layer = fs:GetDrawLayer()
    if not UNDER[layer] then
        layer = "BORDER"
        fs:SetDrawLayer(layer)
    end
    local color, alpha = global("textColor"), thin(global("textOpacity"))
    local was = o.on
    o.on = far > 0
    local file, size = fs:GetFont()
    local key = { far, layer, alpha, parent, file, size, c1 = color }
    if same(o.key, key) then
        if was ~= o.on then
            words(o, fs)
            seen(o, fs)
        end
        return
    end
    for i = 1, RING do
        local t = o.copies[i]
        if not t then
            t = Render.Text(parent)
            Render.Single(t)
            o.copies[i] = t
        elseif t:GetParent() ~= parent then
            t:SetParent(parent)
        end
        t:SetDrawLayer(UNDER[layer])
        o.set(t)
        o.color(t, color, alpha)
        local a = (i - 1) * 2 * math.pi / RING
        t:ClearAllPoints()
        t:SetPoint("CENTER", fs, "CENTER", math.cos(a) * far, math.sin(a) * far)
    end
    o.key = key
    words(o, fs)
    seen(o, fs)
end

-- Draws the heavy line round text fs, which has its font already and no outline of its own. size: its letters' in its own units, share: the
-- line's share of that (Style.BURST), set(t): gives a text the same font and size, color(t, c, a): its color (nil: Render.TextColor). With no
-- share the line goes.
function Burst.Letters(fs, size, share, set, color)
    local o = lined[fs]
    if not share then
        if not o then return end
        o.share, o.on = nil, false
        return seen(o, fs)
    end
    if not o then
        o = { copies = {} }
        lined[fs] = o
        follow(o, fs)
    end
    o.size, o.share, o.set, o.color = size, share, set, color or Render.TextColor
    ring(o, fs)
end

-- The copies under text fs, or nil while it has no line. Read only.
function Burst.LineOf(fs)
    local o = lined[fs]
    return o and o.on and o.copies or nil
end

-- Paints everything drawn again, once a setting changed.
function Burst.Refresh()
    for o in pairs(bursts) do if o.last then Burst.Paint(o, unpack(o.last, 1, 4)) end end
    for fs, o in pairs(lined) do if o.share then ring(o, fs) end end
end
