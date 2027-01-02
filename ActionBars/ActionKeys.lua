local _, ns = ...
if not ns.ready then return end

local Style, Media, Geometry, Render, Daylight = ns.Style, ns.Media, ns.Geometry, ns.Render, ns.Daylight

-- The shapes of an action button (Study 071): Leaning keys, Cut corners and a square, which a comic page and plain buttons wear.
-- Daylight UI draws a shaped button already: its border, band, background, shadow and masks, their colors and every ease between them (ActionBars Skin.Shape, PaintShape). This gives
-- those pieces PenUltimate UI's art and places, and puts the key on a tag. So a proc, a press, the pointer, range and an empty slot
-- stay Daylight UI's to show.
--
-- K, a look (ActionBars.Keys): { shape ("lean", "cut" or "box"), line and ink (px), lineColor, inkColor, lit, tag, tagText, corner (the px
-- in from the button's corner its tag starts: inside the line unless given) }.

local ActionKeys = {}
ns.ActionKeys = ActionKeys

-- What each button wears: its pieces' table st -> { K, wide, icon, overlays, cds, tag, alpha, goal, made }.
local worn = setmetatable({}, { __mode = "k" })
local swipes = setmetatable({}, { __mode = "k" })   -- a cooldown -> the art its sweep has
local flashes = setmetatable({}, { __mode = "k" })  -- a masked flash -> true
local OVERLAYS = 6                                  -- the most washes Daylight UI lays over an icon, with holes among them

local function shaped(st)
    local w = worn[st]
    return w and w.K and w.K.shape and w or nil
end

-- Region t at button btn's box, wide units wider on each side and d px in, moved x and y units.
local function place(t, btn, wide, d, x, y)
    local at = Geometry.Px(btn, d)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", btn, "TOPLEFT", at - wide + (x or 0), -at + (y or 0))
    t:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", wide - at + (x or 0), at + (y or 0))
end

-- Texture t drawn wide units wider on each side than its box, which stays Daylight UI's to place.
local function widen(t, wide)
    if type(t) ~= "table" or not t.SetVertexOffset then return end
    for i = 1, 4 do t:SetVertexOffset(i, i <= 2 and -wide or wide, 0) end
end

-- The art of the shape in w for a box d px inside the button's sides.
local function artOf(w, d) return (Media.Nearest(Media.KEYS[w.shape], w.across - 2 * d)) end

-- Text fs in the comic face at its own size, which it returns. outlined: its outline and shadow stay.
local function face(fs, outlined)
    if type(fs) ~= "table" or not fs.GetFont then return end
    local _, size, flags = fs:GetFont()
    if type(size) ~= "number" or size <= 0 then return end
    Render.FontFace(fs, Media.FontFile(Style.KEYS.font), size, outlined and flags)
    if not outlined then fs:SetShadowOffset(0, 0) end
    return size
end

-- == The key's tag ==

local function tagShown(w, key)
    local text = key:GetText()
    local on = type(text) == "string" and text ~= ""
    for _, t in ipairs(w.tag.all) do t:SetShown(on) end
end

local function tagAlpha(w, a)
    w.alpha = a
    for _, t in ipairs(w.tag.all) do t:SetAlpha(a) end
end

-- Whether list was is the same plain values as now.
local function same(was, now)
    if not was or #was ~= #now then return false end
    for i = 1, #now do
        if was[i] ~= now[i] then return false end
    end
    return true
end

-- Text key and its tag in the corner of btn, H units tall. w keeps the tag and has the art and its room (wide). Daylight UI places and
-- colors the key with each draw. The tag is PenUltimate UI's and hangs on the key, so it is drawn again only when its look or the button's
-- size changed.
local function dressTag(btn, key, w, K, H)
    local S, wide = Style.KEYS[K.shape], w.wide
    if not w.tag then
        local home = key:GetParent()
        local function part(sub) return Render.Unsnapped(Render.Solid(home, "OVERLAY", sub)) end
        local T = { ink = part(-4), fill = part(-3), edge = part(-2) }
        T.all = { T.ink, T.fill, T.edge }
        T.mask = Render.Cutter(home, { T.ink, T.fill })
        w.tag = T
    end
    local z = face(key) or 0

    -- A color brings its own opacity, so the key's stands after it.

    local shown = key:GetAlpha()
    Daylight.ActionBars.Tint(key, K.tagText, "SetTextColor")
    key:SetAlpha(shown)

    -- The tag fills the corner inside the line. A leaning button's side runs in by slope for each unit down, and the tag's with it: the tag
    -- reaches a little past it, and the mask cuts it along the line.

    local corner = K.corner or K.line
    local lean, pad, line, out = z * S.lean, z * S.pad, Geometry.Px(btn, corner), Geometry.Px(btn, K.ink)
    local slope = 2 * wide / H
    local side = slope * z / 2
    key:ClearAllPoints()
    key:SetPoint("TOPLEFT", btn, "TOPLEFT", wide - slope * line - side + line + pad, -line)
    key:SetJustifyH("LEFT")

    local unit = Geometry.Px(btn, 1)
    local now = { btn, key, w.art.file, K.shape, H, wide, z, unit, line, out, K.tag[1], K.tag[2], K.tag[3],
        K.inkColor[1], K.inkColor[2], K.inkColor[3] }
    if same(w.tag.drawn, now) then return tagShown(w, key) end
    w.tag.drawn = now
    w.tag.mask:SetTexture(artOf(w, corner).file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    place(w.tag.mask, btn, wide, corner)
    local fill, ink = w.tag.fill, w.tag.ink
    fill:ClearAllPoints()
    fill:SetPoint("TOPLEFT", key, "TOPLEFT", -pad, 0)
    fill:SetPoint("BOTTOMRIGHT", key, "BOTTOMRIGHT", pad, 0)
    ink:ClearAllPoints()
    ink:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
    ink:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", out, -out)

    -- The client smooths no side of a plain texture, so a line with soft edges lies along the free end. Both fills end under it.

    local thick, rise = math.max(out, unit), 2 * lean / z
    local under = math.min(out / 2, unit)
    local past = Geometry.Px(btn, 2)
    local function lay(t, far)
        t:SetVertexOffset(1, side - past, 0)
        t:SetVertexOffset(2, -side - past, 0)
        t:SetVertexOffset(3, lean + far, 0)
        t:SetVertexOffset(4, -lean + far, 0)
    end
    lay(fill, out > 0 and under or -unit)
    lay(ink, under - out)
    local far = out > 0 and out * math.sqrt(1 + rise * rise) or 0
    Render.Angled(w.tag.edge, fill, thick, rise, -1, "BOTTOMRIGHT", far - lean - rise * out, -out, false, "TOPRIGHT", far + lean, 0, false)
    Render.Paint(fill, K.tag)
    Render.Paint(ink, K.inkColor)
    Render.Paint(w.tag.edge, out > 0 and K.inkColor or K.tag)
    tagShown(w, key)
end

-- == A button ==

-- Gives the shape pieces st their art: inner inside the border, outer for the line and the shadow, band for the ink.
local function skin(st, inner, outer, band)
    st.shapeMask:SetTexture(inner.file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    st.shapeHole:SetTexture(inner.hole, "CLAMPTOWHITE", "CLAMPTOWHITE")
    st.shapeShadow:SetTexture(outer.file)
    st.shapeOuter:SetTexture(outer.file)
    st.shapeBand:SetTexture(band.file)
    st.shapeBg:SetTexture(inner.file)
end

-- Gives the pieces st one art of shape for a box across px wide, 64 when that is not known.
function ActionKeys.Paper(st, shape, across)
    local art = Media.Nearest(Media.KEYS[shape], across or 64)
    skin(st, art, art, art)
end

-- Daylight UI's shape pieces st on btn, W x H units, in look K: PenUltimate UI's art and places. w gets the
-- shape, its box's width in px (across), its room on each side and the art inside the line.
local function dressShape(btn, st, w, K, W, H)
    local wide, edge = W * Style.KEYS[K.shape].wide, K.line + K.ink
    w.wide, w.shape, w.across = wide, K.shape, (W + 2 * wide) / Geometry.Px(btn, 1)
    w.art = artOf(w, edge)

    -- The line, the ink inside it, and the background, the first two open in the middle.

    skin(st, w.art, artOf(w, 0), artOf(w, K.line))
    place(st.shapeMask, btn, wide, edge)
    place(st.shapeHole, btn, wide, edge)
    place(st.shapeOuter, btn, wide, 0)
    place(st.shapeBand, btn, wide, K.line)
    place(st.shapeBg, btn, wide, edge)
    local D = Style.COMIC.drop
    place(st.shapeShadow, btn, wide, 0, W * Style.KEYS.dropX, -H * Style.KEYS.dropY)
    Render.Paint(st.shapeShadow, D.color, D.alpha)
    st.shapeOuter:SetShown(K.line > 0)
    st.shapeBand:SetShown(K.ink > 0)
    Daylight.ActionBars.Tint(st.shapeBand, K.inkColor)
    Daylight.ActionBars.Tint(st.shapeBg, Style.COMIC.panel)
end

-- For the Cooldown Manager's icons (CooldownKeys.lua).
ActionKeys.Art, ActionKeys.Place, ActionKeys.Face, ActionKeys.Shape, ActionKeys.Tag, ActionKeys.TagShown = artOf, place, face, dressShape, dressTag, tagShown

-- All that gives button btn its shape in look K: a list of plain values. o as for Dress.
local function madeOf(btn, o, K)
    local W, H = btn:GetSize()
    local now = { K, W, H, Geometry.Px(btn, 1), Geometry.Px(btn, K.line + K.ink), o.icon, o.shadow == true, #o.cds }
    for _, cd in ipairs(o.cds) do now[#now + 1] = cd end
    for i = 1, OVERLAYS do now[#now + 1] = o.overlays[i] or false end
    return now
end

-- Whether button btn, o and K as for Dress, still has the shape of its last Dress, so nothing of it needs drawing again.
function ActionKeys.Stands(btn, o, K)
    local w = shaped(o.st)
    return w ~= nil and w.made ~= nil and same(w.made, madeOf(btn, o, K))
end

-- Daylight UI just drew button btn in look K. o: st its pieces, icon, overlays the washes over it, cds its cooldowns, count, countAt
-- { point, x, y } its place on the button, which retail can hide from GetPoint, shade the shade at the icon's edges where it is to go,
-- shadow whether Daylight UI shows the shape's shadow, and crop(aspect) the icon's crop. stands: the shape was left as it is (Stands),
-- so only what Daylight UI set again is drawn.
function ActionKeys.Dress(btn, o, K, stands)
    local st = o.st
    local w = worn[st] or {}
    worn[st] = w
    w.K, w.made = K, nil
    face(o.count, true)
    for _, cd in ipairs(o.cds) do face(cd.GetCountdownFontString and cd:GetCountdownFontString(), true) end

    local W, H = btn:GetSize()
    local S, edge = Style.KEYS[K.shape], K.line + K.ink
    if not stands then dressShape(btn, st, w, K, W, H) end
    local wide, art = w.wide, w.art
    w.shade = o.shade
    if w.shade then w.shade:Hide() end

    -- The picture and its washes are drawn wider than the button, and the mask gives them its shape.

    local e = 2 * Geometry.Px(btn, edge)
    local c = o.crop((H - e) / math.max(1, W - e + 2 * wide))
    o.icon:SetTexCoord(c[1], c[2], c[3], c[4])
    if not stands then
        widen(o.icon, wide)
        for _, t in pairs(o.overlays) do widen(t, wide) end
    end
    w.icon, w.overlays, w.cds = o.icon, o.overlays, o.cds
    for _, cd in ipairs(o.cds) do
        place(cd, btn, wide, edge)
        swipes[cd] = art.file
        cd:SetSwipeTexture(art.file)
    end

    -- The count moves in from the bottom right corner, which leans away or is cut.

    local at = o.countAt
    if o.count and at and at[1] == "BOTTOMRIGHT" then
        o.count:ClearAllPoints()
        o.count:SetPoint(at[1], btn, at[1], at[2] - W * S.count, at[3])
    end
    dressTag(btn, st.key, w, K, H)
    tagAlpha(w, w.alpha or 1)
    w.made = madeOf(btn, o, K)
end

-- Daylight UI drew the button of pieces st in its own look again: PenUltimate UI's places on the icon and its washes go. The tag's
-- textures stay with the pieces for the next look.
function ActionKeys.Undress(st)
    local w = worn[st]
    if not (w and w.K) then return end
    if w.shade then w.shade:Show() end
    if w.icon then
        widen(w.icon, 0)
        for _, t in pairs(w.overlays) do widen(t, 0) end
        for _, cd in ipairs(w.cds) do
            swipes[cd] = nil
            cd:ClearAllPoints()
            cd:SetAllPoints(w.icon)
        end
    end
    if w.tag then
        for _, t in ipairs(w.tag.all) do t:Hide() end
    end
    worn[st] = { tag = w.tag }
end

-- A small plate on frame f in the lines of look K, for the tab over a list of the bar's. No K puts it away.
local plates = setmetatable({}, { __mode = "k" })
function ActionKeys.Plate(f, K)
    if not K then return Render.PlacardAway(plates[f]) end
    local W, H = Geometry.SizePx(f)
    if not W then return end
    plates[f] = plates[f] or Render.Placard(f, "BACKGROUND", 0)
    local o, D, C = plates[f], Style.KEYS, Style.COMIC
    local edge = K.line + K.ink
    W, H = math.max(1, W - 2 * edge), math.max(1, H - 2 * edge)
    Geometry.At(o.box, f, edge, edge, W, H)
    local lean = K.shape == "lean" and H * C.button.lean or 0
    Render.PlacardPaint(o, W, H, lean, lean, { color = C.button.fill, alpha = 1 }, { ink = K.ink, inkColor = K.inkColor, white = K.line,
        whiteColor = K.lineColor, x = W * D.dropX, y = H * D.dropY, shadow = C.drop.color, shadowAlpha = C.drop.alpha })
end

-- Daylight UI just colored the border of pieces st. The line has that color, and the ink inside it keeps its own.
function ActionKeys.Paint(st)
    local w = shaped(st)
    if not w then return end
    Daylight.ActionBars.Tint(st.shapeBand, w.K.inkColor)
    Daylight.ActionBars.Tint(st.shapeBg, Style.COMIC.panel)
end

-- The art of cooldown cd's sweep, or nil for Daylight UI's.
function ActionKeys.Swipe(cd) return swipes[cd] end

-- Texture flash, a copy of the icon of pieces st that lights over it, in the button's shape.
function ActionKeys.Flash(st, flash)
    local w = shaped(st)
    widen(flash, w and w.wide or 0)
    if (w ~= nil) == (flashes[flash] == true) then return end
    flashes[flash] = w and true or nil
    if w then flash:AddMaskTexture(st.shapeMask) else flash:RemoveMaskTexture(st.shapeMask) end
end

-- The key's text of pieces st may have changed. A second key in it loses its own color, which is made for a dark button.
function ActionKeys.Key(st)
    local w = shaped(st)
    if not (w and w.tag) then return end
    local text = st.key:GetText()
    if text == w.text then return end
    if type(text) == "string" and text:find("|c", 1, true) then
        text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        st.key:SetText(text)
    end
    w.text = text
    tagShown(w, st.key)
end

-- The key of pieces st goes to opacity key, on a slot with nothing in it when empty. The tag goes with it.
function ActionKeys.Fade(st, key, empty, snap)
    local w = shaped(st)
    if not (w and w.tag) then return end
    local goal = key * (empty and Style.KEYS.empty or 1)
    if w.goal == goal and not snap then return end
    w.goal = goal
    Daylight.ActionBars.Ease(w, w.alpha or goal, goal, snap, function(v) tagAlpha(w, v) end)
end
