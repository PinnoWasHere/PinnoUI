-- The mark of the quest you track in the quest tracker (Study 080): a leaning plate behind its row with a band of its heading's color, or a
-- pointer beside it (Style.TRACKER.tracked).
--
-- Daylight UI's list clips its rows, and both marks reach past them. So they stand on frames of PenUltimate UI's own beside the list, hang from the
-- row and are as visible as it is. Another quest's mark comes as the last one goes, so there are two. Nothing runs while none fades.

local _, ns = ...
if not ns.ready then return end

local Style, Passage, Render, Geometry = ns.Style, ns.Passage, ns.Render, ns.Geometry
local K, Q = ns.Windows.Kit, ns.Daylight.Windows.Quests

local Mark = {}
K.Tracker.Mark = Mark

local INK = Style.TRACKER.tracked
local MAKE = { plate = Render.Strip, pointer = Render.Pointer }
local pair = {}                                     -- the two marks: { plate, pointer, row, key, way }
local now                                           -- the one on the tracked quest, nil while none is
local last                                          -- the one drawn last, which may still be on its way out
local hung = false

-- A frame that shows what lies between the list's top edge and its foot, out units past its sides. level: over the list's own
-- frame, whose rows stand higher.
local function clip(T, out, level)
    local f = CreateFrame("Frame", nil, T.holder)
    f:EnableMouse(false)
    f:SetClipsChildren(true)
    f:SetPoint("TOP", T.rowsClip or T.view, "TOP")
    f:SetPoint("BOTTOM", T.view, "BOTTOM")
    f:SetPoint("LEFT", T.view, "LEFT", -out, 0)
    f:SetPoint("RIGHT", T.view, "RIGHT", out, 0)
    f:SetFrameLevel(T.view:GetFrameLevel() + level)
    return f
end

local function layer(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:EnableMouse(false)
    f:SetAllPoints(parent)
    f:SetFrameLevel(parent:GetFrameLevel())
    f:SetAlpha(0)
    return f
end

-- The plate lies under the rows, the pointer over the box's border.
local function hang()
    local T = Q.Tracker()
    if hung or not T then return hung end
    hung = true
    local under, over = clip(T, 24, 0), clip(T, 200, 8)
    for i = 1, 2 do pair[i] = { plate = MAKE.plate(layer(under)), pointer = MAKE.pointer(layer(over)) } end
    return true
end

-- Whether the mark the player picked shows anything.
function Mark.Draws()
    local v = K.values.tracker
    return v.point.alpha > 0 or K.values.tracked == "plate" and v.plate.alpha > 0
end

-- How far the plate goes over a row's top and under its last line, in units, with gap units under the row. A zone's tag can stand close over it.
function Mark.Reach(gap) return math.floor(gap / 3), math.min(5, math.max(0, gap - 1)) end

-- Draws mark o of kind way (Render.Strip, Render.Pointer) on row f, from top to foot units under its top, its title size units high, in its
-- heading's color c and the tracker's look v. aside: units further left, past an item button. The settings' sample draws with it too.
function Mark.Lay(o, way, f, top, foot, size, c, v, aside)
    local px = Geometry.Px(f, 1)
    local k = size / px / INK.size
    if way == "pointer" then k = k * v.point.size / INK.pointer.edge end
    local function at(n) return math.floor(n * k + 0.5) end
    local P, D = INK.pointer, INK.dots
    local mark = { color = c, alpha = v.point.alpha }
    o.box:ClearAllPoints()
    if way == "pointer" then
        local W, H = math.max(4, at(P.wide)), 2 * math.max(2, at(P.high / 2))
        o.box:SetPoint("RIGHT", f, "TOPLEFT", -at(P.gap) * px - aside, -size * 0.6)
        o.box:SetSize(W * px, H * px)
        return Render.PointerPaint(o, W, H, at(P.head), at(P.notch), math.max(1, at(P.ink)), mark)
    end
    local out, y = at(INK.out), math.floor(top / px + 0.5)
    local W, H = math.floor(f:GetWidth() / px + 0.5) + 2 * out, math.max(1, math.floor((foot - top) / px + 0.5))
    o.box:SetPoint("TOPLEFT", f, "TOPLEFT", -out * px, -y * px)
    o.box:SetSize(W * px, H * px)
    Render.StripPaint(o, W, H, math.floor(math.min(H, INK.cap * k) * INK.lean + 0.5), v.plate, mark, at(v.point.size), at(D.wide), D.alpha, D.pitch * k)
end

-- Mark m as visible as its row, its own fade and the list's are.
local function fade(m)
    local f = m.row
    if not f then return end
    local a = f:IsShown() and f:GetAlpha() or 0
    m[m.way].host:SetAlpha(Passage.Lit(m) * a * (f.dim or 1) * (1 - Passage.Lit(K.Tracker)))
end

function Mark.Fade() for _, m in ipairs(pair) do fade(m) end end

local function follow(f) for _, m in ipairs(pair) do if m.row == f then fade(m) end end end

-- False while the row's title has no size yet, or the pointer's is 0.
local function lay(m, f, q)
    local b, l, v = f.block, f.lines.title, K.values.tracker
    local size = l and select(2, l.label:GetFont())
    if not (size and Geometry.Readable(size)) or m.way == "pointer" and v.point.size <= 0 then return false end

    local gap = b.gap or 0
    local over, under = Mark.Reach(gap)
    Mark.Lay(m[m.way], m.way, f, -over, b.h - gap + under, size, v[Q.Kind(q)].color, v, Q.ItemRoom(q))
    return true
end

local function off()
    if now then Passage.Light(now, false, fade) end
    now = nil
end

-- Row f shows quest q now, or no quest.
function Mark.Row(f, q)
    if not (q and q.focus and q.state ~= "failed" and Mark.Draws() and hang()) then
        if now and now.row == f then off() end
        return
    end
    local way = K.values.tracked
    if not (now and now.row == f and now.key == f.key and now.way == way) then
        local m = last == pair[1] and pair[2] or pair[1]
        off()
        if m.way then m[m.way].host:SetAlpha(0) end
        Passage.Forget(m)
        now, last, m.row, m.key, m.way = m, m, f, f.key, way
        for _, name in ipairs({ "SetAlpha", "Hide", "Show" }) do K.HookOnce(f, name, follow) end
    end
    if not lay(now, f, q) then return off() end
    Passage.Light(now, true, fade)
    fade(now)
end
