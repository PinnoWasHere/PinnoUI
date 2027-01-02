local _, ns = ...
if not ns.ready then return end

local Style, Media, Geometry, Construct, Render, Daylight = ns.Style, ns.Media, ns.Geometry, ns.Construct, ns.Render, ns.Daylight

-- The aura icons' Paper tags look (Study 071 B): a square icon in ink, its time on a paper tag that starts at the art's foot and
-- covers the frame there, and its stacks on a gold plate at the top right, as wide as the number. A debuff's tag and rim take its type's color. A
-- buff's are paper, with a time or without, unless P.purge colors those you can purge. Ink comes down over the art as the time runs out.
--
-- The client owns a live icon and locks it while auras are secret, so every size here is worked out from the icon's set
-- size. What depends on the aura is the client's to draw: the type's color (AddDispelTypeTexture), the ink (SetDurationBar)
-- and the plate (SetApplicationBar, shown from two stacks on). The tag and the ink stand on the icon's cooldown, which the
-- client shows only while a time runs, so an aura without one has no empty tag. A sample's cooldown never runs and is hidden, so
-- its tag stands on the icon. No piece may be as wide as the time's text: the client draws an empty text's as a line.

local AuraPaper = {}
ns.AuraPaper = AuraPaper

local function secret(v)
    local t = rawget(_G, "issecretvalue")
    return t ~= nil and t(v) == true
end

-- The room the tag and its ink take under an icon w units wide, in the same units.
function AuraPaper.Drop(P, w)
    if not P.tagged then return 0 end
    local frame = P.rim + P.line
    return w * math.max(0, P.tag * (1 - 2 * frame) + P.line - frame)
end

-- x to the nearest whole px. A half goes up, also when a scale's fraction leaves it a hair short.
local function whole(x) return math.floor(x + 0.5 + 1e-6) end

-- The ink's and the rim's thickness round an icon W px wide, both together, and the ink past the icon, in px.
local function shareOf(W, share) return share > 0 and math.max(1, whole(W * share)) or 0 end
local function edges(P, W)
    local line, rim = shareOf(W, P.line), shareOf(W, P.rim)
    return line, rim, rim + line, math.max(1, line)
end

-- The icon whose art is exactly art px wide in look P: its width, the frame inside it and the ink past it, in px. Shares
-- that leave no room for an art stop at WIDEST arts.
local WIDEST = 8
function AuraPaper.Around(P, art)
    for W = art, WIDEST * art do
        local _, _, edge, out = edges(P, W)
        if W - 2 * edge >= art or W == WIDEST * art then return W, edge, out end
    end
end

local function frame(parent, level)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f:EnableMouse(false)
    if level then f:SetFrameLevel(level) end
    return f
end

local function levelOf(f)
    local n = f:GetFrameLevel()
    if type(n) == "number" and not secret(n) then return n end
end

-- The tag's parts, made with an icon's first tag: a raid's icons, eight hundred at a login, wear none by default.
local function addTag(btn, m, o)
    local under = levelOf(o.cd or btn)
    m.tag = frame(not o.sample and o.cd or btn, under and under + 1)
    m.fill = Render.Unsnapped(Render.Solid(m.tag, "ARTWORK", 1))
    m.typed = Render.Unsnapped(Render.Solid(m.tag, "ARTWORK", 2))
    m.outline = Render.Ink(m.tag, "ARTWORK", 3)
end

-- The parts, made once. o: as AuraPaper.Dress takes it. tagged: the icon wears a tag now.
local function build(btn, o, tagged)
    local under = levelOf(o.cd or btn)
    local at = under and under + 1
    local m = { ink = Render.Solid(btn, "BACKGROUND", 2), rim = Render.Solid(btn, "BACKGROUND", 3), inner = Render.Solid(btn, "BACKGROUND", 5) }
    if tagged then addTag(btn, m, o) end

    if o.cd then
        local bar = CreateFrame("StatusBar", nil, o.cd)
        bar:EnableMouse(false)
        if at then bar:SetFrameLevel(at) end
        bar:SetStatusBarTexture(Media.WHITE)
        bar:SetOrientation("VERTICAL")
        bar:SetReverseFill(true)
        bar:SetClipsChildren(true)
        m.drain, m.dots = bar, Render.Solid(frame(bar), "ARTWORK", 1)
        m.dots:SetTexture(Media.COMIC.inkDots.file, "REPEAT", "CLAMP")
    end

    m.plate = CreateFrame("StatusBar", nil, btn)
    m.plate:EnableMouse(false)
    if at then m.plate:SetFrameLevel(at) end
    m.plateInk, m.plateFill = Render.Solid(m.plate, "ARTWORK", 1), Render.Solid(m.plate, "ARTWORK", 2)
    return m
end

-- The client snaps each side of a texture to a pixel, and on a half pixel a rounding error can put two sides a px apart on the same one.
-- So every piece stands this share of a px right of and under its place.
local HAIR = 0.02

-- Texture t on region at, d px inside each of its sides (outside for less than 0). px: one physical px.
local function inset(t, at, d, px)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", at, "TOPLEFT", (d + HAIR) * px, -(d + HAIR) * px)
    t:SetPoint("BOTTOMRIGHT", at, "BOTTOMRIGHT", (HAIR - d) * px, (d - HAIR) * px)
end

-- Takes tex from the client, which refuses a texture it already holds.
local function takeBack(btn, tex)
    if btn.RemoveDispelTypeTexture then Daylight.Guarded(btn.RemoveDispelTypeTexture, btn, tex) end
end

-- Tex in the aura's type color: the client's for a live icon, the sample's own otherwise. Hidden where there is none.
local function typed(btn, tex, o, P)
    if o.sample then
        local c = P.colors and not o.buff and (P.colors[o.sample.dispel] or P.none) or nil
        if c then Render.Paint(tex, c) end
        tex:SetShown(c ~= nil)
        return
    end
    takeBack(btn, tex)
    tex:Hide()
    if not P.colors then return end
    if o.buff then
        if not P.purge then return end
        Render.DispelTint(btn, tex, P.colors, P.colors.Magic, { helpful = true, withoutType = true })
    else
        Render.DispelTint(btn, tex, P.colors, P.none, { harmful = true, withoutType = true })
    end
end

-- An icon easing in: it drops into place as it fades in. The client plays it as the icon comes up, in a fight too. Move
-- and fade only, since a scale draws masked pieces as hard boxes. ms 0: none.
local function ease(btn, m, h, ms)
    if type(btn.AddAuraShownAnimation) ~= "function" then return end
    local e = m.ease
    if not e and ms <= 0 then return end
    if not e then
        local group = btn:CreateAnimationGroup()
        e = { up = group:CreateAnimation("Translation"), hide = group:CreateAnimation("Alpha"),
            down = group:CreateAnimation("Translation"), show = group:CreateAnimation("Alpha") }
        e.up:SetOrder(1)
        e.up:SetDuration(0)
        e.hide:SetOrder(1)
        e.hide:SetDuration(0)
        e.down:SetOrder(2)
        e.down:SetSmoothing("OUT")
        e.show:SetOrder(2)
        e.show:SetSmoothing("OUT")
        e.show:SetToAlpha(1)
        m.ease = e
        Daylight.Guarded(btn.AddAuraShownAnimation, btn, group)
    end
    local on = ms > 0 and Daylight.MotionOn()
    local lift, t, from = on and h * Style.AURA.paper.rise or 0, on and ms / 1000 or 0, on and 0 or 1
    e.up:SetOffset(0, lift)
    e.down:SetOffset(0, -lift)
    e.down:SetDuration(t)
    e.show:SetDuration(t)
    e.hide:SetFromAlpha(from)
    e.hide:SetToAlpha(from)
    e.show:SetFromAlpha(from)
end

-- Btn's text fs in the look's face, px tall, its own kept for AuraPaper.Away. A nameplate's text answers no size of its own.
-- Daylight UI casts a shadow from its texts and puts it back as it draws them. Under dark letters it only smears them.
-- Setting a font is slow, so a text that has it already is left alone.
local function face(btn, m, fs, P, px, outline)
    m.was = m.was or {}
    local want, tall = Media.FontFile(P.font), Geometry.Px(btn, math.max(1, px))
    local file, size, flags = fs:GetFont()
    if not (secret(file) or secret(size) or secret(flags)) and type(file) == "string" then
        if not m.was[fs] then
            local x, y = fs:GetShadowOffset()
            if secret(x) or secret(y) then x, y = nil, nil end
            m.was[fs] = { file, size, flags or "", x or 0, y or 0 }
        end
        fs:SetShadowOffset(0, 0)
        if file == want and math.abs(size - tall) < 0.001 and (flags or "") == (outline or "") then return end
    end
    Render.FontFace(fs, want, tall, outline)
end

-- The ink runs out px past the icon. The rim lies inside it, with a second line of ink inside the rim.
local function drawFrame(btn, m, o, P, z)
    local px = z.px
    inset(m.ink, btn, -z.out, px)
    Render.Paint(m.ink, P.ink)
    m.ink:SetShown(z.edge > 0)
    inset(m.rim, btn, 0, px)
    inset(m.inner, btn, z.rim, px)
    Render.Paint(m.inner, P.ink)
    m.inner:SetShown(z.rim > 0 and z.line > 0)
    if o.buff then
        Render.Paint(m.rim, P.edge or P.color)
        m.rim:SetShown(z.rim > 0)

        -- The client hides a type's color on a buff you cannot purge, so that color has a piece of its own over the paper.

        if P.purge and P.colors and z.edge > 0 then
            m.purge = m.purge or Render.Solid(btn, "BACKGROUND", 4)
            inset(m.purge, btn, 0, px)
            typed(btn, m.purge, o, P)
        elseif m.purge then
            takeBack(btn, m.purge)
            m.purge:Hide()
        end
    elseif P.colors and z.edge > 0 then
        typed(btn, m.rim, o, P)
    else
        takeBack(btn, m.rim)
        Render.Paint(m.rim, P.edge or P.none)
        m.rim:SetShown(z.rim > 0)
    end
end

-- The tag starts at the art's foot, as far past the art on each side as the ink past the icon, its right end leaning.
local function drawTag(btn, m, o, P, z)
    if m.tag then m.tag:SetShown(z.tagged) end
    if z.tagged then
        local px, T, out = z.px, z.T, z.out
        local w = z.art + 2 * out
        m.tag:ClearAllPoints()
        m.tag:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", (z.edge - out + HAIR) * px, (z.edge - HAIR) * px)
        m.tag:SetSize(w * px, T * px)

        -- The paper ends under the outline, whose slanted side has a soft edge.

        local pts = { { 0, 0 }, { w, 0 }, { w - T * Style.AURA.paper.lean, T }, { 0, T } }
        local q = Construct.Grow(pts, math.min(1, out / 2))
        local corners = { q[1], q[4], q[2], q[3] }
        Render.Quad(m.fill, m.tag, corners, px)
        Render.Quad(m.typed, m.tag, corners, px)
        Render.Paint(m.fill, P.edge or P.color, P.alpha)
        typed(btn, m.typed, o, P)
        Render.InkPaint(m.outline, m.tag, w, T, pts, 0, out, P.ink, 1)
    elseif m.typed then
        takeBack(btn, m.typed)
    end
end

-- The stacks' digits on a plate C px high with ink out px thick: the size of their font, whole so the client draws them sharp, and
-- the room round them, in px.
local function digits(C, out)
    local S = Style.AURA.paper
    local inner = C - 2 * out
    local room = math.max(1, whole(inner * S.countRoom))
    return math.max(1, whole((inner - 2 * room) / S.digits)), room
end

-- Texture t on the plate, d px inside its top, right and foot, and past px left of the number. The client keeps a number's width to
-- itself in a fight, so the left side hangs on the text. Without one the plate is a square.
local function across(t, m, count, d, past, px)
    if not count then return inset(t, m.plate, d, px) end
    t:ClearAllPoints()
    t:SetPoint("TOPRIGHT", m.plate, "TOPRIGHT", (HAIR - d) * px, -(d + HAIR) * px)
    t:SetPoint("BOTTOMRIGHT", m.plate, "BOTTOMRIGHT", (HAIR - d) * px, (d - HAIR) * px)
    t:SetPoint("LEFT", count, "LEFT", (HAIR - past) * px, 0)
end

-- The stacks' plate fills the frame's corner and stands one px over its top.
local function drawPlate(btn, m, o, P, z)
    local px, out = z.px, z.out
    local _, room = digits(z.C, out)
    m.plate:ClearAllPoints()
    m.plate:SetPoint("TOPRIGHT", btn, "TOPRIGHT", (out + HAIR) * px, (out + 1 - HAIR) * px)
    m.plate:SetSize(z.C * px, z.C * px)
    across(m.plateInk, m, o.count, 0, room + out, px)
    across(m.plateFill, m, o.count, out, room, px)
    Render.Paint(m.plateInk, P.ink)
    Render.Paint(m.plateFill, P.countColor)
    if o.sample then return end
    if not (P.count > 0 and Daylight.Guarded(btn.SetApplicationBar, btn, m.plate, { minApplications = 2, maxApplications = 99 })) then

        -- A bar the client refused stays registered and fails every later update of the button.

        if btn.ClearApplicationBar then btn:ClearApplicationBar() end
        m.plate:Hide()
    end
end

-- The ink that comes down as the time runs out.
local function drawDrain(btn, m, o, P)
    if not m.drain then return end
    local on = P.drainAlpha > 0
        and Daylight.Guarded(btn.SetDurationBar, btn, m.drain, { direction = Enum.StatusBarTimerDirection.ElapsedTime }) == true
    m.drain:SetShown(on)
    if on then
        m.drain:ClearAllPoints()
        m.drain:SetAllPoints(o.icon)
        local fill, D = m.drain:GetStatusBarTexture(), Media.COMIC.inkDots
        local deep = o.h * Style.AURA.paper.dots
        Render.Paint(fill, P.drain, P.drainAlpha)
        m.dots:ClearAllPoints()
        m.dots:SetPoint("TOPLEFT", fill, "BOTTOMLEFT")
        m.dots:SetPoint("TOPRIGHT", fill, "BOTTOMRIGHT")
        m.dots:SetHeight(deep)
        m.dots:SetTexCoord(0, o.w * D.rows / (deep * D.across), 0, 1)
        Render.Paint(m.dots, P.drain, P.drainAlpha)
    elseif btn.ClearDurationBar then
        btn:ClearDurationBar()
    end
end

local function box(half) return { { -half, -half }, { -half, half }, { half, -half }, { half, half } } end

-- An icon in look P as flat pieces, for the way it goes (Ending.lua): the one whose art is art px wide and shows icon. drained: its ink is
-- all the way down. words: its time, which may be secret.
function AuraPaper.Pieces(P, art, icon, drained, words)
    local W, edge, out = AuraPaper.Around(P, art)
    local _, rim = edges(P, W)
    local half, color = W / 2, P.edge or P.color
    local list = {}
    local function add(pts, c, a) list[#list + 1] = { pts = pts, color = c, alpha = a } end
    if edge > 0 then add(box(half + out), P.ink) end
    if rim > 0 then
        add(box(half), color)
        if edge > rim then add(box(half - rim), P.ink) end
    end
    list[#list + 1] = { pts = box(half - edge), icon = icon }
    if drained and P.drainAlpha > 0 then add(box(half - edge), P.drain, P.drainAlpha) end
    local T = whole(art * P.tag)
    if P.tagged and T >= 1 then
        local x, y, w = edge - out - half, half - edge, art + 2 * out
        local pts = { { x, y }, { x + w, y }, { x + w - T * Style.AURA.paper.lean, y + T }, { x, y + T } }
        local ink = Construct.Grow(pts, out)
        add({ ink[1], ink[4], ink[2], ink[3] }, P.ink)
        add({ pts[1], pts[4], pts[2], pts[3] }, color, P.alpha)
        local S = Style.AURA.paper
        list.words = { text = words, font = Media.FontFile(P.font), x = -T * S.lean / 2, y = y + T / 2, size = math.max(1, T * S.textSize), color = P.text }
    end
    return list, W
end

-- A copy of look P: the caller's colors may be the settings' own tables, which change in place.
local function copy(P)
    if type(P) ~= "table" then return P end
    local out = {}
    for key, v in pairs(P) do out[key] = copy(v) end
    return out
end

-- Whether two values of a look are the same: a color or the type colors by what they hold.
local function same(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for key, v in pairs(a) do
        if not same(v, b[key]) then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

-- The look's own parts, each with the fields of the look it is drawn from. The fields in none of them are the texts' and the ease's.
local PARTS = {
    { draw = drawFrame, from = { "ink", "line", "rim", "edge", "none", "colors", "purge", "color" } },
    { draw = drawTag, from = { "ink", "line", "rim", "edge", "none", "colors", "purge", "tag", "color", "alpha" } },
    { draw = drawPlate, from = { "ink", "line", "count", "countColor" } },
    { draw = drawDrain, from = { "drain", "drainAlpha" } },
}

local PLACED = { "w", "h", "px", "tagged", "buff", "time", "count", "sample", "dispel" }

-- Whether every part is to be drawn: the icon was not drawn yet, or stands otherwise.
local function moved(was, now)
    if not was then return true end
    for _, key in ipairs(PLACED) do
        if was[key] ~= now[key] then return true end
    end
    return false
end

-- Whether part draws from a field that differs between looks a and b.
local function differs(part, a, b)
    for _, key in ipairs(part.from) do
        if not same(a[key], b[key]) then return true end
    end
    return false
end

-- Draws icon button btn in look P (PlayerAuras' paperOf, GroupHeader.AuraLook). Run only while the button is not locked, at
-- its final scale. q keeps the parts. o: { icon, shade, cd, time, count, over (the texts' frame, if any), buff, w, h (units),
-- sample ({ dispel, time, count } of an icon that is not the client's) }. The look's own parts are drawn when what they show
-- changed. The icon, its shade and its texts are the button's, so they are placed each time.
function AuraPaper.Dress(btn, q, o, P)
    local S = Style.AURA.paper
    local px = Geometry.Px(btn, 1)
    local W = o.w / px
    local line, rim, edge, out = edges(P, W)
    local art, C = W - 2 * edge, shareOf(W, P.count)
    local T = whole(art * P.tag)
    local tagged = P.tagged and T >= 1 and (not o.sample or o.sample.time ~= nil)
    q.paper = q.paper or build(btn, o, tagged)
    local m = q.paper
    m.on = true
    if tagged and not m.tag then addTag(btn, m, o) end

    inset(o.icon, btn, edge, px)
    m.at, m.hair = (edge + HAIR) * px, HAIR * px
    if o.shade then o.shade:SetAlpha(0) end

    local now = { P = P, w = o.w, h = o.h, px = px, tagged = tagged, buff = o.buff, time = o.time, count = o.count, sample = o.sample ~= nil,
        dispel = o.sample and o.sample.dispel }
    local was, z = m.drawn, nil
    local all = moved(was, now)
    for _, piece in ipairs(PARTS) do
        if all or differs(piece, was.P, P) then
            z = z or { px = px, line = line, rim = rim, edge = edge, out = out, art = art, T = T, C = C, tagged = tagged }
            m.drawn = nil           -- an error leaves every part to be drawn again
            piece.draw(btn, m, o, P, z)
        end
    end
    if z then
        now.P = copy(P)
        m.drawn = now
    end

    -- With only the last minute's time shown (P.last), a tag would be empty until then, so that time stands on the art.

    if o.time then
        o.time:ClearAllPoints()
        if P.last then
            o.time:SetPoint("CENTER", btn, "BOTTOM", 0, T * px / 2)
        else
            o.time:SetPoint("CENTER", btn, "BOTTOM", -T * S.lean / 2 * px, (edge - T / 2) * px)
        end
        face(btn, m, o.time, P, T * S.textSize, P.last and "OUTLINE")
        Render.TextColor(o.time, P.last and P.color or P.text, (P.last or P.tagged) and 1 or 0)
    end

    local shown = P.count > 0
    if o.sample then m.plate:SetShown(shown and o.sample.count ~= nil) end
    if o.count then
        local size, room = digits(C, out)

        -- The digits stand room px over the plate's ink. The plate's foot is C px under its top, which is out + 1 over the icon's.

        local foot = 2 * out + 1 - C + room
        o.count:ClearAllPoints()
        o.count:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -room * px, (foot + Style.UNIT.ascent * size) * px)
        o.count:SetJustifyH("RIGHT")
        face(btn, m, o.count, P, size)
        Render.TextColor(o.count, P.text, shown and 1 or 0)
    end

    -- The texts stand over the tag, the ink and the plate.

    local under = o.over and levelOf(o.cd or btn)
    if under then o.over:SetFrameLevel(under + 3) end
    ease(btn, m, o.h, P.ease)
end

-- Whether icon still stands where the last Dress put it. Daylight UI's border puts it on a whole px each time it is
-- drawn, a hair from there, so an icon in its place had no border drawn over the look.
function AuraPaper.Stands(q, icon)
    local m = q.paper
    if not (m and m.at) then return false end
    local ok, _, _, _, x = Daylight.Guarded(icon.GetPoint, icon, 1)
    return ok and not secret(x) and type(x) == "number" and math.abs(x - m.at) < m.hair / 2
end

-- Takes the look off btn: its parts hide, and its texts and shade go back as they were made. The caller draws the border.
function AuraPaper.Away(btn, q, o)
    local m = q.paper
    if not (m and m.on) then return end
    m.on, m.drawn = nil, nil
    if not o.sample then
        takeBack(btn, m.rim)
        if m.typed then takeBack(btn, m.typed) end
        if m.purge then takeBack(btn, m.purge) end
        if btn.ClearApplicationBar then btn:ClearApplicationBar() end
        if btn.ClearDurationBar then btn:ClearDurationBar() end
        ease(btn, m, 0, 0)
    end
    for _, t in ipairs({ m.ink, m.rim, m.inner, m.plate }) do t:Hide() end
    if m.tag then m.tag:Hide() end
    if m.purge then m.purge:Hide() end
    if m.drain then m.drain:Hide() end
    if o.shade then o.shade:SetAlpha(1) end
    if o.time then
        o.time:ClearAllPoints()
        o.time:SetPoint("CENTER", btn, "TOP", 0, 0)
    end
    if o.count then
        local d = Style.AURA.countInset
        o.count:ClearAllPoints()
        o.count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -d, d)
        o.count:SetJustifyH("RIGHT")
    end
    for fs, was in pairs(m.was or {}) do
        Render.FontFace(fs, was[1], was[2], was[3])
        fs:SetShadowOffset(was[4], was[5])
    end
    m.was = nil
end
