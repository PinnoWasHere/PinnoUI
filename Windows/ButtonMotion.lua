-- How a button of the windows moves (Global appearance, Button animations): under the pointer dots sweep over it and a flat shadow grows
-- below it, pressed it darkens and the shadow closes, let go an outline snaps off it, and a main action calls for its click with a slash of
-- light over its face. One switch turns it all on or off (D42).
--
-- Windows.lua's drawButton lays each button out here and says how far the pointer lights it. All of it is textures of the button's own, drawn
-- by one driver that runs only while something moves or a main action calls: no script or frame sits on a button. Whether a main action
-- calls is Daylight UI's to say (Daylight.Buttons.Calls), so its own glow setting and motion switch rule here too.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry = ns.Daylight, ns.Style, ns.Render, ns.Geometry
local guard = Daylight.Fit.Guard("buttons")
local S = Style.COMIC.buttonMotion
local ART = ns.Media.COMIC.button

local Motion = {}
ns.ButtonMotion = Motion

local WEAK = { __mode = "k" }
local records = setmetatable({}, WEAK)              -- a housing's pieces -> its record
local byButton = setmetatable({}, WEAK)             -- a button -> the record laid on it last
local active = {}                                   -- record -> true while the driver draws it

-- Whether the buttons move this way, and not Daylight UI's.
function Motion.On() return ns.Links.Global("panel.buttonMotion") end

-- The windows' hover tint and edge in the color a button that moves this way lights in.
function Motion.Hover(tint, edge)
    local color = Style.COMIC.gold
    return { color = color, alpha = tint.alpha, size = tint.size }, { color = color, alpha = edge.alpha, size = edge.size }
end

local function out(p)
    p = math.max(0, math.min(1, p))
    return 1 - (1 - p) ^ 3
end

local function clamp(v) return math.max(0, math.min(1, v)) end

local driver = CreateFrame("Frame")
driver:Hide()

local function wake(m)
    active[m] = true
    driver:Show()
end

-- == A value on its way ==

local function toward(m, key, to, lasts, wait)
    local e = m[key]
    if e.to == to then return end
    e.from, e.to, e.t, e.lasts = e.at, to, -(wait or 0), lasts
end

local function move(e, dt)
    if e.at == e.to then return end
    e.t = e.t + dt
    local p = ns.Passage.Moves() and out(e.t / e.lasts) or 1
    e.at = p >= 1 and e.to or e.from + (e.to - e.from) * p
end

local function still(e) return e.at == e.to end

-- == Drawing ==
--
-- Sizes are for a button S.height px tall, and grow with it through m.k. Along a button x runs from its left end to its right one, both
-- leaning alike, so whatever stands between two of its x follows the slant.

local function texture(m, key, sub, cell)
    local t = m.parts[key]
    if not t then
        t = Render.Unsnapped(Render.Solid(m.b, "BACKGROUND", sub))
        if cell then t:SetTexture(ART.file) end
        m.parts[key] = t
    end
    return t
end

local function hide(m, key)
    local t = m.parts[key]
    if t then t:Hide() end
end

-- Part key from x a to b and from y0 to y1 px, cut to the button's face, in px from its edges.
local function band(m, key, sub, cell, a, b, y0, y1, color, alpha)
    local lo, hi = math.max(a, m.edge), math.min(b, m.w - m.lean - m.edge)
    if alpha <= 0 or hi <= lo or y1 <= y0 then return hide(m, key) end
    local t = texture(m, key, sub, cell)
    local function x(at, y) return at + m.lean * (1 - y / m.h) end
    Render.Quad(t, m.at, { { x(lo, y0), y0 }, { x(lo, y1), y1 }, { x(hi, y0), y0 }, { x(hi, y1), y1 } }, m.unit)
    if cell then
        local wide, tall = cell[2] - cell[1], cell[4] - cell[3]
        t:SetTexCoord(cell[1] + wide * (lo - a) / (b - a), cell[1] + wide * (hi - a) / (b - a), cell[3] + tall * y0 / m.h, cell[3] + tall * y1 / m.h)
    end
    Render.Paint(t, color, alpha)
    t:Show()
end

-- Dots that shrink away behind a front at x px. The front steps by whole dots, so they grow and shrink where they stand.
local function dots(m, key, cell, front, color, alpha)
    local step = S.dots.step * m.k
    front = math.floor(front / step) * step
    band(m, key, -4, cell, front - cell.wide * m.k, front, m.edge, m.h - m.edge, color, alpha)
end

local function outline(m, key, far, wide, color, alpha)
    local o = m.parts[key]
    if alpha <= 0 or wide <= 0 then
        if o then Render.InkAway(o) end
        return
    end
    if not o then
        o = Render.Ink(m.b, "BACKGROUND", -3)
        m.parts[key] = o
    end
    local w, h, l = m.w, m.h, m.lean
    Render.InkPaint(o, m.at, w, h, { { l, 0 }, { w, 0 }, { w - l, h }, { 0, h } }, far * m.k, (far + wide) * m.k, color, alpha)
end

-- The part of the button's shape, moved by px right and down, that the button leaves free.
local function shadow(m, by)
    if by <= 0.05 then
        hide(m, "right")
        return hide(m, "below")
    end
    local w, h, l = m.w, m.h, m.lean
    local slip = l * by / h
    local right, below = texture(m, "right", -8), texture(m, "below", -8)
    Render.Quad(right, m.at, { { w - slip, by }, { w - l, h }, { w + by, by }, { w - l + by, h + by } }, m.unit)
    Render.Quad(below, m.at, { { by + slip, h }, { by, h + by }, { w - l, h }, { w - l + by, h + by } }, m.unit)
    for _, t in ipairs({ right, below }) do
        Render.Paint(t, Style.COMIC.drop.color)
        t:Show()
    end
end

local function drawPointer(m)
    local heat, press = m.heat, m.press.at
    local moved = heat > 0 or press > 0
    if not (moved or m.drawn) then return end
    m.drawn = moved
    local face = m.w - m.lean
    shadow(m, S.shadow * (m.lean > 0 and 1 or S.square) * m.k * heat * (1 - press))
    band(m, "shade", -5, nil, 0, face, m.edge, m.h - m.edge, S.pressed, S.press.alpha * press)
    local a = m.lean > 0 and S.dots.alpha * m.dim * math.min(1, heat * 2) * (1 - S.dots.press * press) or 0
    dots(m, "dots", ART.hover, (S.dots.from + (m.w / m.k + S.dots.past) * heat) * m.k, m.lit, a)
end

local function drawSnap(m)
    local v = m.snap and m.snap / S.snap.time
    if not v or v >= 1 then
        m.snap = nil
        return outline(m, "snap", 0, 0, m.lit, 0)
    end
    local q = out(v)
    outline(m, "snap", S.snap.from + S.snap.reach * q, S.snap.wide * (1 - q) + S.snap.least, m.lit, m.dim * clamp(v / S.snap.rise) * (1 - v))
end

-- == A main action's call ==

-- A slash of light: a pale band and a thin one cross the face along its slant, dots fading out behind.
local function drawCall(m)
    local C, a, color = S.slash, m.call.at, Style.COMIC.gold
    local u = (m.clock - C.wait) % C.every / C.time
    if a <= 0 or u < 0 or u >= 1 then
        for _, key in ipairs({ "trail", "bright", "thin" }) do hide(m, key) end
        return
    end
    local at = C.from + (m.w / m.k - C.from + C.past) * (1 - (1 - u) ^ C.slow)
    dots(m, "trail", ART.trail, (at - C.trail) * m.k, color, a * C.dots)
    for _, key in ipairs({ "bright", "thin" }) do
        local d = C[key]
        band(m, key, -3, ART.band, (at + d.x) * m.k, (at + d.x + d.wide) * m.k, m.edge, m.h - m.edge,
            key == "thin" and color or Style.Mix(color, Style.COMIC.white, S.pale), a)
    end
end

local function draw(m)
    drawPointer(m)
    drawSnap(m)
    drawCall(m)
end

-- == The driver ==

local function pushed(m)
    if not (m.hot and m.live) or type(m.b.GetButtonState) ~= "function" then return false end
    local ok, state = guard(m.b.GetButtonState, m.b)
    return ok and not (issecretvalue and issecretvalue(state)) and state == "PUSHED"
end

local function calls(m) return m.live and Daylight.Buttons.Calls(m.b) end

-- One step of record m. False once nothing of it moves.
local function stepButton(m, dt)
    if not m.b:IsVisible() then
        m.snap, m.clock = nil, 0
        m.press.at, m.press.to, m.call.at, m.call.to = 0, 0, 0, 0
        draw(m)
        return false
    end
    local down, moves = pushed(m), ns.Passage.Moves()
    if m.down and not down and m.hot and moves then m.snap = 0 elseif m.snap then m.snap = m.snap + dt end
    m.down = down
    toward(m, "press", down and 1 or 0, down and S.press.down or S.press.up)
    move(m.press, dt)

    local wanted = calls(m)
    local calling = wanted and moves and not m.hot
    toward(m, "call", calling and 1 or 0, calling and S.call.back or S.call.away, m.was and S.call.wait)
    m.was = m.hot
    move(m.call, dt)
    m.clock = (m.call.at > 0 or calling) and m.clock + dt or 0
    draw(m)
    return m.hot or wanted and moves or m.snap ~= nil or not still(m.press) or not still(m.call)
end

driver:SetScript("OnUpdate", function(self, dt)
    local now = {}
    for m in pairs(active) do now[#now + 1] = m end
    for _, m in ipairs(now) do
        local ok, more = guard(m.step, m, dt)
        if not (ok and more) then active[m] = nil end
    end
    if not next(active) then self:Hide() end
end)

-- == For the housing (Windows.lua) ==

local function away(m)
    active[m] = nil
    for _, t in pairs(m.parts) do if t.quads then Render.InkAway(t) else t:Hide() end end
end

-- Lays out what moves on button b, whose housing's pieces are o (o.moves: whether it moves this way). at: the region the housing covers, w by h px (nil: not known yet), its
-- ends leaning lean px and its border edge px; live: it can be clicked; hot: the pointer is on it; lit { color, alpha }: the hover edge.
function Motion.Lay(b, o, at, w, h, lean, edge, live, hot, lit)
    local m = records[o]
    if not (o.moves and w and h) then
        if m then away(m) end
        return
    end
    if not m then
        m = { b = b, step = stepButton, parts = {}, heat = 0, clock = 0, press = { at = 0, to = 0 }, call = { at = 0, to = 0 } }
        records[o] = m
    end
    byButton[b] = m
    m.at, m.w, m.h, m.lean, m.edge, m.live, m.hot = at, w, h, lean, edge, live, hot
    m.k, m.unit = h / S.height, Geometry.Px(b, 1)
    m.lit, m.dim = lit.color, lit.alpha
    if hot or calls(m) or not still(m.press) or not still(m.call) or m.snap then wake(m) end
end

-- The share the pointer lights the housing of pieces o by.
function Motion.Heat(o, heat)
    local m = records[o]
    if not (m and o.moves) or byButton[m.b] ~= m then return end
    m.heat = heat
    drawPointer(m)
end

-- Takes it all off the housing of pieces o.
function Motion.Away(o)
    local m = records[o]
    if not m then return end
    away(m)
    m.heat, m.snap, m.clock, m.down, m.was = 0, nil, 0, nil, nil
    m.press.at, m.press.to, m.call.at, m.call.to = 0, 0, 0, 0
    if byButton[m.b] == m then byButton[m.b] = nil end
end

-- Button b began or ended calling for its click.
function Motion.Called(b)
    local m = byButton[b]
    if m then wake(m) end
end

-- Read only: what moves on button b now { heat, press, call, snap, parts }, or nil.
function Motion.Of(b) return byButton[b] end

-- == A close button's X ==
--
-- PenUltimate UI's close X (Render.Cross) stands in for the X Daylight UI puts on a button: on a tag in the corner of the window it closes, or, for
-- the small one in a list or a field, bare in its place. The colors and opacity Daylight UI goes on giving its own say whether the pointer
-- is on the button and whether it is pressed, so no script of PenUltimate UI's sits on one of the game's.

local crosses = setmetatable({}, WEAK)              -- Daylight UI's X -> its record
local within = setmetatable({}, WEAK)               -- a frame -> the records of the Xs in it

local function plain(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if issecretvalue and issecretvalue(v) or type(v) ~= "number" then return false end
    end
    return true
end

-- Whether a color given to the X is the pointer's: any but rest, the one it was made in. A hidden class's accent cannot be read, and only
-- the pointer gives it.
local function litBy(rest, r, g, b)
    if not plain(r, g, b) then return true end
    return math.abs(r - rest[1]) + math.abs(g - rest[2]) + math.abs(b - rest[3]) > 0.004
end

-- The box PenUltimate UI draws on frame f and its border's px, or nil.
local function boxOf(f)
    local box, edge = ns.Windows.Kit.Corner(f)
    if not box then box, edge = ns.Shells.Corner(f) end
    if not box then box, edge = ns.Tooltips.Corner(f) end
    return box, edge
end

-- The distances from the top right corner of region r to the middle of x, in x's units, or nil while a place is unknown or secret.
local function cornerGap(x, r)
    local cx, cy = x:GetCenter()
    local right, top, k, kr = r:GetRight(), r:GetTop(), x:GetEffectiveScale(), r:GetEffectiveScale()
    if not plain(cx, cy, right, top, k, kr) or k <= 0 then return nil end
    return right * kr / k - cx, top * kr / k - cy
end

-- The window whose corner X m stands in: its box and border px, or nil. The button may hang on another frame than it sits in, as a clicked
-- item's does on its card.
local function cornerOf(m)
    local size, S = m.x:GetWidth(), Style.CLOSE
    if not plain(size) or size < S.plain.from then return nil end
    local _, hung = m.b:GetPoint(1)
    local list = { type(hung) == "table" and hung or nil }
    for _, f in ipairs(Daylight.Shells.Chain(m.b:GetParent())) do list[#list + 1] = f end
    for _, f in ipairs(list) do
        if not Daylight.Controls.Forbidden(f) then
            local box, edge = boxOf(f)
            if box then
                local dx, dy = cornerGap(m.x, box)
                if not dx or dx <= S.near and dy <= S.near then return box, edge end
            end
        end
    end
end

-- Has the button take the pointer over its whole tag, W by H px, and no further.
local function reach(m, W, H)
    local b, unit = m.b, Geometry.Px(m.b, 1)
    local dx, dy = cornerGap(b, m.box)
    local w, h = b:GetSize()
    if not dx or not plain(w, h) then return end
    local far = m.edge * unit
    Daylight.Buttons.Reach(b, w / 2 + dx - far - W * unit, w / 2 - dx, h / 2 - dy, h / 2 + dy - far - H * unit)
end

-- Draws X m and gives its size in px.
local function drawCross(m)
    local size, S = m.x:GetWidth(), Style.CLOSE
    if not plain(size) then return end
    m.o = m.o or Render.Cross(m.b, "OVERLAY", 1)
    local unit = Geometry.Px(m.b, 1)
    local function px(n) return math.max(1, math.floor(n / unit + 0.5)) end
    local W, H, line = px(S.high * S.wide), px(S.high), px(S.line / ns.Layout.PxPerUnit())
    if not m.box then W, H = px(size * S.plain.wide), px(size * S.plain.wide) end
    Render.CrossPaint(m.o, W, H, line, m.heat.at, m.press.at, not m.box)
    return W, H
end

-- Puts the X where it belongs now: its tag in its window's corner, or bare over Daylight UI's.
local function placeCross(m)
    m.box, m.edge = cornerOf(m)
    local W, H = drawCross(m)
    if not W then return end
    local at, far = m.o.cell.box, m.box and m.edge * Geometry.Px(m.b, 1)
    at:ClearAllPoints()
    if not m.box then
        at:SetPoint("CENTER", m.x, "CENTER")
        return
    end
    at:SetPoint("TOPRIGHT", m.box, "TOPRIGHT", -far, -far)
    reach(m, W, H)
end

local function stepCross(m, dt)
    if not m.on then return false end
    if not m.b:IsVisible() then m.heat.at, m.press.at = m.heat.to, m.press.to end
    move(m.heat, dt)
    move(m.press, dt)
    drawCross(m)
    return not still(m.heat) or not still(m.press)
end

-- Draws the close X of record m while its button takes the look, else gives Daylight UI's back.
local function dressCross(m)
    local on = m.asks() == true
    if on then
        placeCross(m)
        on = m.o ~= nil
    end
    if m.on == on then return end
    m.on = on
    m.x:SetShown(not on)
    if not on then
        if m.o then Render.CrossAway(m.o) end
        Daylight.Buttons.Reach(m.b)
        m.box = nil
    end
end

local due = {}                                      -- the Xs to put in place on the next frame

local function settle()
    local now = due
    due = {}
    for m in pairs(now) do guard(dressCross, m) end
end

-- PenUltimate UI drew or took off its box on frame f: the Xs in it follow.
function Motion.Boxed(f)
    if not within[f] then return end
    for m in pairs(within[f]) do
        if not next(due) then C_Timer.After(0, settle) end
        due[m] = true
    end
end

-- Notes the frames X m sits in.
local function note(m)
    for _, f in ipairs(Daylight.Shells.Chain(m.b:GetParent())) do
        within[f] = within[f] or setmetatable({}, WEAK)
        within[f][m] = true
    end
end

local function aim(m, key, to)
    if m.on and Motion.On() and ns.Passage.Moves() then
        toward(m, key, to, Daylight.Speed("FAST"))
        return wake(m)
    end
    m[key].at, m[key].to = to, to
    if m.on then drawCross(m) end
end

-- Puts PenUltimate UI's close X over x, Daylight UI's on button b, from here on while asks() holds.
function Motion.Cross(b, x, asks)
    local rest = { x:GetVertexColor() }
    if crosses[x] or not plain(unpack(rest, 1, 3)) then return end
    local m = { b = b, x = x, step = stepCross, asks = asks, on = false, heat = { at = 0, to = 0 }, press = { at = 0, to = 0 } }
    crosses[x] = m
    hooksecurefunc(x, "SetVertexColor", function(_, r, g, bl) guard(aim, m, "heat", litBy(rest, r, g, bl) and 1 or 0) end)
    hooksecurefunc(x, "SetAlpha", function(_, a) guard(aim, m, "press", plain(a) and a < 1 and 1 or 0) end)
    guard(dressCross, m)

    -- Its maker can put the button in a window after.
    C_Timer.After(0, function()
        guard(note, m)
        guard(dressCross, m)
    end)
end

-- Asks every close button again whether it takes the look, and draws those that do.
function Motion.Crosses()
    for _, m in pairs(crosses) do guard(dressCross, m) end
end

-- Read only: PenUltimate UI's close X over Daylight UI's x { on, heat, press, o, box: the window whose corner its tag is in }, or nil.
function Motion.CrossOf(x) return crosses[x] end
