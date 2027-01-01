-- Measuring only, no drawing. Screen pixels, secret-safe reads, placing a region by pixel,
-- and pure scale math.

local _, ns = ...
if not ns.ready then return end

local Pixel = ns.DUI.Pixel

local Geometry = {}
ns.Geometry = Geometry

local function readable(n)
    return type(n) == "number" and not (issecretvalue and issecretvalue(n))
end

-- Whether n is a plain number: never a secret, so it may be compared, kept and written back.
Geometry.Readable = readable

-- A frame that grows or shrinks (Passage.Whole) is drawn for the size it has at rest: frame -> the share of it that shows now.
local shares = {}

-- Says frame shows at share of its size, or at rest (nil).
function Geometry.Share(frame, share) shares[frame] = share end

-- The share of its size at rest that frame shows now, its parents' moves in it: 1 while none moves.
local function shareOf(frame)
    local share = 1
    if not next(shares) then return share end
    while frame do
        share = share * (shares[frame] or 1)
        frame = frame.GetParent and frame:GetParent()
    end
    return share
end
Geometry.ShareOf = shareOf

-- One physical pixel in frame's units.
local function unitOf(frame)
    local unit = Pixel.Unit(frame)
    return next(shares) and unit * shareOf(frame) or unit
end

-- Each frame's physical pixel in its units, while a layout runs under Geometry.KeepUnits.
local units

-- n physical pixels in frame's units.
function Geometry.Px(frame, n)
    if not (units and frame) then return n * unitOf(frame) end
    local unit = units[frame]
    if not unit then
        unit = unitOf(frame)
        units[frame] = unit
    end
    return n * unit
end

-- Runs f(...), reading each frame's pixel once into kept: a drag that lays the same frames out each step passes the same table until it ends.
-- No frame f lays out may change its scale in that time.
function Geometry.KeepUnits(kept, f, ...)
    local was = units
    units = kept
    ns.Daylight.Run(f, ...)
    units = was
end

-- A frame's size in physical pixels, or nil when it can't be read (secret or unset).
function Geometry.SizePx(frame)
    if type(frame) ~= "table" or not frame.GetWidth or not frame.GetHeight then return nil end
    local okW, w = pcall(frame.GetWidth, frame)
    local okH, h = pcall(frame.GetHeight, frame)
    if not (okW and okH) or not readable(w) or not readable(h) then return nil end
    local unit = Geometry.Px(frame, 1)
    return w / unit, h / unit
end

-- A region's edges l, r, t, b in screen pixels, or nil when they can't be read.
function Geometry.ScreenRect(region)
    local l, r, t, b = region:GetLeft(), region:GetRight(), region:GetTop(), region:GetBottom()
    if not (readable(l) and readable(r) and readable(t) and readable(b)) then return nil end
    local u = unitOf(region)
    return l / u, r / u, t / u, b / u
end

-- Whether region r is shown with a plain alpha over 0.
local function shownWithAlpha(r)
    local a = r:GetAlpha()
    return r:IsShown() == true and readable(a) and a > 0
end

-- The part of rect l, r, t, b (y up) inside rect cut.
local function within(cut, l, r, t, b)
    return math.max(l, cut[1]), math.min(r, cut[2]), math.min(t, cut[3]), math.max(b, cut[4])
end

-- What frame and everything shown under it draw, as one rect l, r, t, b in screen pixels (y
-- up): each shown region with alpha over 0, cut to every frame that clips it and to its masks that
-- hide all outside themselves (Render sets their bounds). Nil when nothing can be read.
function Geometry.Drawn(frame)
    local l, r, t, b
    local function walk(f, cut)
        if not shownWithAlpha(f) then return end
        if f.DoesClipChildren and f:DoesClipChildren() then
            local fl, fr, ft, fb = Geometry.ScreenRect(f)
            if not fl then return end
            if cut then fl, fr, ft, fb = within(cut, fl, fr, ft, fb) end
            cut = { fl, fr, ft, fb }
        end
        for _, g in ipairs({ f:GetRegions() }) do
            if shownWithAlpha(g) then
                local gl, gr, gt, gb = Geometry.ScreenRect(g)
                if gl and cut then gl, gr, gt, gb = within(cut, gl, gr, gt, gb) end
                for i = 1, gl and g.GetNumMaskTextures and g:GetNumMaskTextures() or 0 do
                    local mk = g:GetMaskTexture(i)
                    if mk.bounds then
                        local ml, mr, mt, mb = Geometry.ScreenRect(mk)
                        if ml then gl, gr, gt, gb = within({ ml, mr, mt, mb }, gl, gr, gt, gb) end
                    end
                end
                if gl and gr > gl and gt > gb then
                    l, r = math.min(l or gl, gl), math.max(r or gr, gr)
                    t, b = math.max(t or gt, gt), math.min(b or gb, gb)
                end
            end
        end
        for _, c in ipairs({ f:GetChildren() }) do walk(c, cut) end
    end
    walk(frame, nil)
    if not l then return nil end
    return l, r, t, b
end

-- Whether a bar shown under frame reads its fill outside itself. The client places a fill when it draws the bar, on a
-- cold start only once the texture has loaded; until then the fill, and all that hangs on it, reads a wrong place.
function Geometry.Unplaced(frame)
    if not frame:IsShown() then return false end
    if frame:GetObjectType() == "StatusBar" then
        local fill = frame:GetStatusBarTexture()
        local l, r, t, b = Geometry.ScreenRect(frame)
        local fl, fr, ft, fb
        if fill then fl, fr, ft, fb = Geometry.ScreenRect(fill) end
        if l and fl and (fl < l - 2 or fr > r + 2 or ft > t + 2 or fb < b - 2) then return true end
    end
    for _, c in ipairs({ frame:GetChildren() }) do if Geometry.Unplaced(c) then return true end end
    return false
end

-- A region's rect in whole screen pixels from anchor's top left, y down, as { l, r, t, b },
-- or nil when either can't be read. Whole pixels, so two regions at the same spot give
-- the same rect.
function Geometry.RectIn(anchor, region)
    local al, _, at = Geometry.ScreenRect(anchor)
    local rl, rr, rt, rb = Geometry.ScreenRect(region)
    if not (al and rl) then return nil end
    local function px(n) return math.floor(n + 0.5) end
    return { l = px(rl - al), r = px(rr - al), t = px(at - rt), b = px(at - rb) }
end

-- == Pure scale math ==
--
-- Explicit effective scale and screen height in physical pixels; no frame and no game read.

local floor = math.floor

-- The nearest whole pixel, half up.
function Geometry.Snap(v) return floor(v + 0.5) end

-- The space between icons w units wide that stands each a whole number of px from the next, so every gap in the row is drawn as
-- wide: gap to the nearest px, never over the icon. px: one physical px in the same units.
function Geometry.EvenGap(w, gap, px)
    return math.max(floor((w + gap) / px + 0.5 + 1e-6), math.ceil(w / px - 1e-6)) * px - w
end

-- The size, whole and even, that holds v px.
function Geometry.Even(v) return 2 * floor((floor(v + 0.5) + 1) / 2) end

-- Sizes set on a screen 1440 px high at UI scale 0.64, as the same share of this screen's height, read as the addon loads
-- so a default follows the screen: px in physical px, whole and even, and units in UIParent's units.
local MADE_ON = { height = 1440, scale = 0.64 }

function Geometry.ScreenPx(px) return Geometry.Even(px * 768 / Pixel.perfect / MADE_ON.height) end

function Geometry.ScreenUnits(units) return floor(units * MADE_ON.scale / (Pixel.UIScale() or UIParent:GetScale() or 1) + 0.5) end

-- Physical pixels per logical unit: 1.2 at 0.64 on 1440, 1.0 at 0.5333.
function Geometry.PxPerUnit(scale, screenH) return screenH * scale / 768 end

-- Content authored in physical px at 1440 and 0.64, in whole pixels at this scale.
function Geometry.Authored(ref, scale, screenH)
    return floor(ref * scale * screenH / 768 / 1.2 + 0.5)
end

-- A span a..b in logical units as snapped physical endpoints and their length. Both ends
-- snap, so adjacent spans share an endpoint.
function Geometry.SnapSpan(a, b, scale, screenH)
    local k = Geometry.PxPerUnit(scale, screenH)
    local p0, p1 = floor(a * k + 0.5), floor(b * k + 0.5)
    return p0, p1, p1 - p0
end

-- The logical length of n physical pixels.
function Geometry.Logical(n, scale, screenH) return n / Geometry.PxPerUnit(scale, screenH) end

-- Places t on frame at x, y, w by h screen pixels from the top left of the box that frame
-- sits in. ox, oy is where frame's own top left sits in that box (0, 0 for the box itself).
function Geometry.At(t, frame, x, y, w, h, ox, oy)
    Geometry.AtUnit(t, frame, Geometry.Px(frame, 1), x, y, w, h, ox, oy)
end

-- Geometry.At with frame's physical pixel already read: unit is Geometry.Px(frame, 1). The
-- same points, for a caller placing many textures on one frame.
function Geometry.AtUnit(t, frame, unit, x, y, w, h, ox, oy)
    x, y = x - (ox or 0), y - (oy or 0)
    t:SetPoint("TOPLEFT", frame, "TOPLEFT", x * unit, -(y * unit))
    t:SetPoint("BOTTOMRIGHT", frame, "TOPLEFT", (x + w) * unit, -((y + h) * unit))
end

-- Geometry.At for a box laid out W by H px whose frame may be larger both ways. Each edge of the
-- item past its axis's pin (pinX, pinY) hangs from the frame's right or bottom; an item across a
-- pin stretches with the frame. A nil W or H keeps that axis on the top left.
function Geometry.AtElastic(t, frame, x, y, w, h, W, pinX, H, pinY)
    local x1, y1 = x + w, y + h
    local lp, rp, lx, rx = "LEFT", "LEFT", x, x1
    if W and pinX then
        if x >= pinX then lp, lx = "RIGHT", x - W end
        if x1 > pinX then rp, rx = "RIGHT", x1 - W end
    end
    local tp, bp, ty, by = "TOP", "TOP", -y, -y1
    if H and pinY then
        if y >= pinY then tp, ty = "BOTTOM", H - y end
        if y1 > pinY then bp, by = "BOTTOM", H - y1 end
    end
    local unit = unitOf(frame)
    t:SetPoint("TOPLEFT", frame, tp .. lp, lx * unit, ty * unit)
    t:SetPoint("BOTTOMRIGHT", frame, bp .. rp, rx * unit, by * unit)
end

-- Geometry.At for a box laid out W px wide whose frame may be wider: an item from column pin on
-- hangs from the frame's right, and one across pin keeps its left and stretches with the frame.
function Geometry.AtPinned(t, frame, x, y, w, h, W, pin, ox, oy)
    x, y = x - (ox or 0), y - (oy or 0)
    local unit = unitOf(frame)
    if x >= pin then
        t:SetPoint("TOPLEFT", frame, "TOPRIGHT", (x - W) * unit, -(y * unit))
    else
        t:SetPoint("TOPLEFT", frame, "TOPLEFT", x * unit, -(y * unit))
    end
    t:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", (x + w - W) * unit, -((y + h) * unit))
end
