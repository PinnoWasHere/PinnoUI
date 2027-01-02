-- Retail's talking head in the comic look (Study 078, look A): a dark leaning bar in an ink and a white line, a panel in the class's color with
-- printed dots behind the live head, the speaker on a gold tag with a mark for each line of the talk, and a thick voice line. Its switch, colors
-- and text sizes are on the Text banners page.
--
-- The game keeps the head, its voice and the clicks. Daylight UI keeps when the bar comes and goes, its place, size, words, and how all of it
-- opens, rises and fades. What is drawn here lies on Daylight UI's own frames, so it moves and fades with them.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Media, Passage = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Media, ns.Passage
local DH = Daylight.Head
local H, P, C = Style.HEAD, Style.PLACARD, Style.COMIC

local Look = {}
ns.HeadLook = Look

local on = false
local faces = setmetatable({}, { __mode = "k" })    -- Daylight UI's frame, or a sample -> what is drawn on it

function Look.On() return on end

-- What is drawn on f (tests), or nil.
function Look.Of(f) return faces[f] end

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

local ROW
for _, b in ipairs(Style.BANNERS.banners) do if b[1] == "head" then ROW = b end end
local class = ns.Player.OwnClass()
local function values() return Style.BannerValues(ns.Banners.Get, ROW, class) end

-- == What is drawn ==

local function layer(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:EnableMouse(false)
    f:SetAllPoints(parent)
    return f
end

-- From back to front: the bar with the ground on it, the head, the voice line, the ground's edge, the words and the tag.
local function level(o)
    local f = o.of
    o.voice:SetFrameLevel(f.shade:GetFrameLevel())
    o.front:SetFrameLevel(f.bar:GetFrameLevel())
    o.tag:SetFrameLevel(f.words:GetFrameLevel())
end

local function build(f)
    local o = { of = f, marks = {}, spots = {}, homes = {} }
    faces[f] = o
    o.attic = CreateFrame("Frame", nil, f)
    o.attic:Hide()
    o.attic.holds = true

    o.card = Render.Placard(f.panel, "BACKGROUND", -4, 3)
    o.card.box:SetAllPoints(f.panel)
    o.ground = Render.Unsnapped(Render.Solid(f.panel, "BACKGROUND", -1))
    o.dots = Render.Unsnapped(Render.Solid(f.panel, "BACKGROUND", 0))
    o.dots:SetTexture(Media.COMIC.tone[10], "REPEAT", "CLAMP")

    o.voice = CreateFrame("StatusBar", nil, f.panel)
    o.voice:EnableMouse(false)
    o.voice:SetMinMaxValues(0, 1)
    o.voice:SetValue(0)
    o.well = Render.Unsnapped(Render.Solid(o.voice, "BACKGROUND", 0))
    o.over = Render.Unsnapped(Render.Solid(o.voice, "BACKGROUND", 1))

    o.front = layer(f.panel)
    o.cover = Render.Unsnapped(Render.Solid(o.front, "ARTWORK", 0))
    o.edge = Render.Ink(o.front, "ARTWORK", 1)

    o.tag = CreateFrame("Frame", nil, f.tab)
    o.tag:EnableMouse(false)
    o.plate = Render.Unsnapped(Render.Solid(o.tag, "BACKGROUND", -4))
    o.name = Render.Placard(o.tag, "ARTWORK", 0)
    o.words = Render.Text(o.tag)
    o.words:SetWordWrap(false)
    o.count = Render.Text(o.tag)

    if f.sample then return o end
    hooksecurefunc(f.words, "SetFrameLevel", function() if o.on then level(o) end end)
    hooksecurefunc(f.panel, "SetHeight", function() if o.on then Look.Shape(f) end end)
    hooksecurefunc(f.bar, "SetTimerDuration", function(_, ...)
        o.timer = { n = select("#", ...), ... }
        o.voice:SetTimerDuration(...)
    end)
    hooksecurefunc(f.bar, "SetValue", function(_, v)
        o.timer = nil
        o.voice:SetMinMaxValues(0, 1)
        o.voice:SetValue(v)
    end)
    if f.span then
        o.voice:SetTimerDuration(f.span, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.ElapsedTime)
    else
        o.voice:SetValue(f.bar:GetValue())
    end
    return o
end

-- Puts region r of Daylight UI's out of sight, or back. It goes on showing and placing it.
local function put(o, r, away)
    if away and not o.homes[r] then
        o.homes[r] = r:GetParent()
        r:SetParent(o.attic)
    elseif not away and o.homes[r] then
        r:SetParent(o.homes[r])
        o.homes[r] = nil
    end
end

-- The bar at the height it has now. Its corners hang from the panel's, so it follows the panel's width as that opens.
function Look.Shape(f)
    local o, d, v = faces[f], f.d, faces[f].v
    local px = Geometry.Px(f.panel, 1)
    local function N(x) return math.floor(x / px + 0.5) end
    local w, h, high = N(d.W), N(f.tall), N(d.LINE)
    local lean = d.CUT * f.tall / d.H / px
    local cut, slope = N(d.MODEL_W * H.ground), h * H.lean
    local low = h - high                            -- the voice line's top, and the top of the ink on it
    local top = low - H.over

    Render.PlacardPaint(o.card, w, h, 0, lean, { color = v.Card.color, alpha = v.Card.alpha }, P)

    -- The ground behind the head, and over the head's foot the bar's own color past the ground's edge.

    local ground = v.Ground
    Render.SoftQuad(o.ground, f.panel, w, h, { { 0, 0 }, { cut, 0 }, { cut - slope, h }, { 0, h } }, px)
    Render.Paint(o.ground, Style.Mix(ground.color, C.ink, H.dark), ground.alpha)
    Render.Quad(o.dots, f.panel, { { 0, 0 }, { 0, h }, { cut, 0 }, { cut - slope, h } }, px)
    local wide = h * Media.COMIC.toneAspect[10]
    o.dots:SetTexCoord(0, 0, 0, 1, cut / wide, 0, (cut - slope) / wide, 1)
    Render.Paint(o.dots, ground.color, ground.alpha)
    local far = N(d.MODEL_W) + 4
    Render.SoftQuad(o.cover, f.panel, w, h, { { cut, 0 }, { far, 0 }, { far, top }, { cut - slope * top / h, top } }, px)
    Render.Paint(o.cover, v.Card.color, v.Card.alpha)
    Render.InkPaint(o.edge, f.panel, w, h, { { cut, 0 }, { cut - slope, h }, { -1, h }, { -1, 0 }, open = 2 }, -H.divide / 2, H.divide / 2, C.ink, 1)

    -- The voice line, from the ground's edge to the bar's leaning end.

    local from, bar = cut - slope, v.Bar
    local function row(t, y0, y1)
        Render.SoftQuad(t, f.panel, w, h, { { from, y0 }, { w - lean * y0 / h, y0 }, { w - lean * y1 / h, y1 }, { from, y1 } }, px)
    end
    row(o.well, low, h)
    row(o.over, top, low)
    Render.Paint(o.well, H.well, bar.alpha)
    Render.Paint(o.over, C.ink, bar.alpha)
    o.voice:ClearAllPoints()
    o.voice:SetPoint("BOTTOMLEFT", f.panel, "BOTTOMLEFT", from * px, 0)
    o.voice:SetPoint("BOTTOMRIGHT", f.panel, "BOTTOMRIGHT", -lean * px, 0)
    o.voice:SetHeight(high * px)
    o.voice:SetStatusBarTexture(Media.BarFile(bar.texture))
    o.voice:SetStatusBarColor(bar.color[1], bar.color[2], bar.color[3], bar.alpha)
    Render.BarEnd(o.voice, high, bar.color, bar.alpha, C.barEnd.lean, C.barEnd.dots, { color = C.ink, alpha = 1, size = C.barEnd.line })
end

-- Texture t of the tag as a slab w by h px, x right and y down of the tag's corner, out px past its sides.
local function slab(o, t, x, y, w, h, lean, out, px)
    local at = o.spots[t] or Render.Area(o.tag, "BACKGROUND")
    o.spots[t] = at
    at:ClearAllPoints()
    at:SetPoint("TOPLEFT", o.tag, "TOPLEFT", x * px, -y * px)
    at:SetSize(w * px, h * px)
    Render.SlabOut(t, at, w, h, lean, out, 0, 0, px)
end

local function light(m, a) Render.Paint(m.tex, Style.Mix(H.off, m.color, a), 1) end

-- A mark for each line of the talk, lit up to the one spoken now, x px along the tag's row.
local function marks(o, x, high, px)
    local f, M = o.of, H.mark
    local n = f.shown or 0
    local k = math.min(1, high / (M.h * 1.8))
    local fresh = o.shown ~= n
    o.shown = n
    for i = 1, math.max(n, #o.marks) do
        local m = o.marks[i]
        if not m then
            m = { tex = Render.Unsnapped(Render.Solid(o.tag, "ARTWORK", 0)) }
            o.marks[i] = m
        end
        m.tex:SetShown(i <= n)
        if i <= n then
            local at, top = x + (i - 1) * M.step * k, (high - M.h * k) / 2
            slab(o, m.tex, at, top, M.w * k, M.h * k, M.lean * k, 0, px)
            m.color = o.v.Mark.color
            local lit = i <= (f.lit or 0)
            Passage.Light(m, lit, light, fresh)
            if Passage.Lit(m) == (lit and 1 or 0) then light(m, lit and 1 or 0) end
        end
    end
    return n > 0 and (M.w + (n - 1) * M.step) * k or 0
end

-- The speaker's tag on the bar's top edge.
function Look.Name(f)
    local o, d, v = faces[f], f.d, faces[f].v
    local px, T = Geometry.Px(o.tag, 1), H.tag
    local size = v.Tagged.size * (DH.Small() and T.small or 1) * Daylight.Banners.TextScale() / px
    Render.Font(o.words, ns.Banners.Get("font"), size, { outline = "", shadow = false })
    Render.TextColor(o.words, v.Tagged.color, v.Tagged.alpha)
    o.words:SetWidth(0)
    o.words:SetText(f.who)
    local w = o.words:GetStringWidth()
    w = not secret(w) and type(w) == "number" and math.min(w, d.NAME_MAX) or d.NAME_MAX / 2
    o.words:SetWidth(math.ceil(w) + 1)

    local high = Geometry.Even(size * T.tall)
    local lean = high * P.lean
    local wide = Geometry.Even(w / px + 2 * size * T.pad + lean)
    o.name.box:ClearAllPoints()
    o.name.box:SetPoint("TOPLEFT", o.tag, "TOPLEFT")
    o.name.box:SetSize(wide * px, high * px)
    Render.PlacardPaint(o.name, wide, high, lean, lean, { color = v.Tag.color, alpha = v.Tag.alpha }, Style.BANNERS.lines)
    o.words:ClearAllPoints()
    o.words:SetPoint("LEFT", o.tag, "LEFT", (size * T.pad + lean / 2) * px, 0)

    -- The marks, or the count of a long talk, on ink behind the tag's end.

    local M = H.mark
    local at = wide + M.pad
    local many = f.count:IsShown() and not f.sample
    o.count:SetShown(many)
    local room = marks(o, at, high, px)
    if many then
        Render.Font(o.count, ns.Banners.Get("font"), size * 0.9, { outline = "", shadow = false })
        Render.TextColor(o.count, v.Mark.color)
        o.count:SetText(("%d/%d"):format(f.lit, f.lines))
        o.count:ClearAllPoints()
        o.count:SetPoint("LEFT", o.tag, "LEFT", at * px, 0)
        room = o.count:GetStringWidth() / px
    end
    o.plate:SetShown(room > 0)
    local all = wide
    if room > 0 then
        all = at + room + M.pad
        slab(o, o.plate, wide - lean, 0, all - wide + lean, high, lean, 2, px)
        Render.Paint(o.plate, C.ink, v.Tag.alpha)
    end
    o.tag:ClearAllPoints()
    o.tag:SetPoint("TOPLEFT", f.tab, "TOPLEFT", 0, high * px * T.up - d.TAB_UP)
    o.tag:SetSize(all * px, high * px)
end

local function paint(f)
    local o = faces[f] or build(f)
    o.v = values()
    if not o.on then
        o.on = true
        for _, r in ipairs({ o.voice, o.front, o.tag }) do r:Show() end
        for _, t in ipairs({ o.ground, o.dots }) do t:Show() end
    end
    level(o)
    Look.Shape(f)
    Render.TextColor(f.text, o.v.Words.color, o.v.Words.alpha)
    if f.who ~= nil or f.named then Look.Name(f) end
end

-- Daylight UI's own look of f out of sight.
local function bare(f)
    local o = faces[f]
    DH.Boxes(f, 0)
    f.shade:SetAlpha(0)
    f.bar:SetAlpha(0)
    for _, r in ipairs({ f.glow, f.name, f.count }) do put(o, r, true) end
    for _, p in ipairs(f.pips) do
        put(o, p.full, true)
        put(o, p.hole, true)
    end
end

local function draw(f)
    if not on then return end
    paint(f)
    bare(f)

    -- The fading copy goes on from where the live line was.

    local o, live = faces[f], DH.Live()
    local from = live and live ~= f and not o.timer and f.holder == nil and faces[live]
    if from and from.timer then o.voice:SetTimerDuration(unpack(from.timer, 1, from.timer.n)) end
end

-- Daylight UI laid f out: the head stands on the bar's foot, in front of its own ground, down to the bar's lower edge.
local function laid(f)
    if not on then return end
    local foot = f.headY
    f.headY = f.headY - f.d.LINE
    f.headH = f.headH + foot - f.headY
    DH.Face(f, Media.FontFile(ns.Banners.Get("words")))
    draw(f)
end

local function away(f)
    local o = faces[f]
    if not (o and o.on) then return end
    o.on = false
    Render.PlacardAway(o.card)
    for _, r in ipairs({ o.voice, o.front, o.tag, o.ground, o.dots }) do r:Hide() end
    DH.Boxes(f, 1)
    f.shade:SetAlpha(1)
    f.bar:SetAlpha(1)
    for r in pairs(o.homes) do put(o, r, false) end
    DH.Face(f, nil)
end

-- == The settings' sample ==

local SAID = "The road ahead is long, but you don't walk it alone. Rest a while, then find me at the gates."

-- A sample under host with the player's own head, laid out as Daylight UI lays its own. Nil when its numbers cannot be read.
function Look.Sample(_, host)
    if not DH.Available() then return nil end
    local f = CreateFrame("Frame", nil, host)
    f.sample, f.who, f.lit, f.lines, f.shown = true, UnitName("player"), 1, 2, 2
    local base = host:GetFrameLevel()
    local function piece(parent, up)
        local p = CreateFrame("Frame", nil, parent)
        p:EnableMouse(false)
        p:SetFrameLevel(base + up)
        return p
    end
    f.tab, f.panel = piece(f, 2), piece(f, 3)
    f.model = CreateFrame("PlayerModel", nil, f)
    f.model:EnableMouse(false)
    f.model:SetFrameLevel(base + 4)
    f.shade, f.bar, f.words = piece(f.panel, 5), piece(f.panel, 6), piece(f.panel, 7)
    f.text, f.count = Render.Text(f.words), Render.Text(f.tab)
    f.text:SetJustifyH("LEFT")
    f.count:Hide()
    return { f }
end

function Look.PaintSample(f)
    local d = DH.Numbers()
    if not d then return end
    local px = Geometry.Px(f, 1)
    f.d, f.tall = setmetatable({ LINE = DH.Small() and H.small or H.line }, { __index = d }), d.H
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT")
    f:SetSize(d.W, d.H + d.STANDS)
    f.panel:ClearAllPoints()
    f.panel:SetPoint("BOTTOMLEFT")
    f.panel:SetSize(d.W, d.H)
    f.tab:ClearAllPoints()
    f.tab:SetPoint("TOPLEFT", f.panel, "TOPLEFT", d.TAB_X, d.TAB_UP)
    f.tab:SetSize(1, 1)
    f.model:ClearAllPoints()
    f.model:SetPoint("BOTTOMLEFT")
    f.model:SetSize(d.MODEL_W, d.H + d.STANDS)
    f.model:SetUnit("player")
    f.model:SetPortraitZoom(1)
    f.words:SetAllPoints(f.panel)

    local room = d.H - f.d.LINE - 2 * d.TEXT_AIR
    f.text:SetWidth(d.W - d.TEXT_X - d.TEXT_RIGHT)
    f.text:SetText(SAID)
    for size = values().Words.size, H.least, -1 do
        Render.Font(f.text, ns.Banners.Get("words"), size * Daylight.Banners.TextScale() / px, { outline = "", shadow = false })
        if (f.text:GetStringHeight() or 0) <= room then break end
    end
    f.text:ClearAllPoints()
    f.text:SetPoint("LEFT", f.panel, "BOTTOMLEFT", d.TEXT_X, (f.d.LINE + d.H) / 2)
    paint(f)
    faces[f].voice:SetValue(0.6)
end

-- == On and off ==

local function wanted() return ROW ~= nil and ns.ModuleOn("banners") and ns.Banners.Get("headOn") and DH.Available() end

local function sizes()
    local out = {}
    for size = values().Words.size, H.least, -1 do out[#out + 1] = size end
    return out[1] and out or { H.least }
end

local watched = false
function Look.Apply()
    local want = wanted()
    if want then
        watched = watched or DH.Watch(laid, draw)
        if not watched then return end
        if not on then
            on = true
            ns.Shells.Stale("head")
        end
        DH.Lay(H.line, H.small, sizes())
        for _, f in ipairs(DH.Frames()) do draw(f) end
    elseif on then
        on = false
        for f, o in pairs(faces) do if not f.sample and o.on then away(f) end end
        ns.Shells.Stale("head")
        DH.Lay()
    end
end

if not ROW then return end

Daylight.Windows.OnSetting(function(scope, path)
    if scope == "PenUltimateUI" and type(path) == "string" and (path == "enabled" or path == "banners.enabled" or path == "banners.font" or path == "banners.words"
        or path == "banners.size" or path:find("^banners%.head")) then
        Look.Apply()
    end
end)
ns.me.On("Login", Look.Apply)
ns.me.On("StyleChanged", Look.Apply)
