-- A speech bubble (Shells.lua): one outline round the box and its tail, and one fill inside it, as textures of shell s's own frame, with no
-- mask and no line between the two. Every measure is in whole physical px from the shell's top left corner, x right and y down. The cut
-- corner and the tail's slope both run at 45 degrees, up to the right, with the inside on their upper left.

local _, ns = ...
if not ns.ready then return end

local Render, Geometry = ns.Render, ns.Geometry

local Bubble = {}
ns.Bubble = Bubble

local FILLS = { "body", "foot", "tail" }
local SIDES = { "top", "left", "right", "low", "stem", "under" }
local ENDS = { "corner", "slope" }

function Bubble.New(s)
    local o = { s = s, fill = {}, line = {}, soft = {}, ends = {} }
    for _, k in ipairs(FILLS) do o.fill[k] = Render.Solid(s, "BACKGROUND", -7) end
    for _, k in ipairs(SIDES) do
        o.line[k], o.soft[k] = Render.Solid(s, "BORDER", 0), Render.Solid(s, "BORDER", 0)
    end
    for _, k in ipairs(ENDS) do o.ends[k] = Render.Solid(s, "BORDER", 1) end
    return o
end

-- Texture t of bubble o from x0, y0 to x1, y1, hidden when that is empty. x, y: how far its lower right corner moves left and up.
local function lay(o, t, x0, y0, x1, y1, x, y)
    local on = x1 > x0 and y1 > y0
    t:SetShown(on)
    if not on then return end
    local px = Geometry.Px(o.s, 1)
    t:ClearAllPoints()
    Geometry.AtUnit(t, o.s, px, x0, y0, x1 - x0, y1 - y0)
    if x or y then t:SetVertexOffset(4, -(x or 0) * px, (y or 0) * px) end
end

-- The angled stretch k of bubble o's outline, thick px across, its outer edge from x0, y0 up to x1, y1. low, high: whether that end is
-- cut upright, along the side of the bubble it meets, or else level.
local function angled(o, k, thick, x0, y0, x1, y1, low, high)
    local px = Geometry.Px(o.s, 1)
    o.ends[k]:Show()
    Render.Angled(o.ends[k], o.s, thick * px, 1, -1, "TOPLEFT", x0 * px, -y0 * px, low, "TOPLEFT", x1 * px, -y1 * px, high)
end

-- Lays bubble o: m { w, h, cut, tip, tail }, the box's size, its cut corner (0: none), where the tail starts and how wide and high it is.
-- size: the outline's thickness in physical px, 0 for none.
function Bubble.Lay(o, m, size)
    local w, h, cut, tip, tail = m.w, m.h, m.cut, m.tip, m.tail

    -- Under 1 px the outline is one row at that strength. Over it, the last part of a px is a fainter row on the inside.

    local n = size > 0 and math.max(1, math.floor(size + 1e-9)) or 0
    local thick = size > 0 and math.max(1, size) or 0
    local part = thick - n > 1e-9 and thick - n or 0
    o.part, o.share = part, math.min(1, size)

    -- The fill ends under the middle of an angled line, whose soft edge then lies on nothing.

    local under = thick / math.sqrt(2)
    local low = cut > 0 and cut + under or 0
    lay(o, o.fill.body, 0, 0, w, h - low)
    lay(o, o.fill.foot, 0, h - low, w, h, low)
    lay(o, o.fill.tail, tip, h, tip + tail - under, h + tail - under, tail - under)

    -- The bottom goes on into the slope's joint by this much, which lies a little left of where the slope's outer edge ends.

    local join = math.ceil((math.sqrt(2) - 1) * n)
    local function sides(set, a, b)
        local on = b > a
        local floor, right = h - b, cut > 0 and w - cut or w - b
        local stem = a == 0 and h - b or h - a
        local function side(k, x0, y0, x1, y1, up)
            if on then lay(o, set[k], x0, y0, x1, y1, nil, up) else set[k]:Hide() end
        end
        side("top", a, a, w - a, b)
        side("left", a, b, b, floor)
        side("right", w - b, b, w - a, cut > 0 and h - cut or h - a)
        side("low", a, floor, tip + a, h - a)
        side("stem", tip + a, stem, tip + b, h + tail - a, b - a)
        side("under", tip + tail - join, floor, right, h - a)
    end
    sides(o.line, 0, n)
    sides(o.soft, n, part > 0 and n + 1 or n)

    if n == 0 or cut <= 0 then o.ends.corner:Hide() end
    if n == 0 then return o.ends.slope:Hide() end
    if cut > 0 then angled(o, "corner", thick, w - cut, h, w, h - cut, false, true) end
    angled(o, "slope", thick, tip, h + tail, tip + tail, h, true, tip + tail >= w)
end

-- Colors bubble o as laid: its fill in back at alpha backAlpha, its outline in c at alpha a.
function Bubble.Paint(o, back, backAlpha, c, a)
    for _, t in pairs(o.fill) do Render.Paint(t, back, backAlpha) end
    for _, t in pairs(o.line) do Render.Paint(t, c, a * o.share) end
    for _, t in pairs(o.soft) do Render.Paint(t, c, a * o.part) end
    for _, t in pairs(o.ends) do Render.Paint(t, c, a * o.share) end
end

function Bubble.Away(o)
    for _, set in ipairs({ o.fill, o.line, o.soft, o.ends }) do
        for _, t in pairs(set) do t:Hide() end
    end
end
