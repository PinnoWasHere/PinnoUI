-- How a button of the windows moves (Global appearance, Button animations): under the pointer dots sweep over it and a flat shadow grows
-- below it, pressed it darkens and the shadow closes, let go an outline snaps off it, and a main action calls for its click with a slash of
-- light over its face or with lines popping off its edge.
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

local function global(key) return ns.Links.Global("panel." .. key) end

-- Whether the buttons move this way, and not Daylight UI's.
function Motion.On() return global("buttonMotion") end

-- The windows' hover tint and edge in the color a button that moves this way lights in.
function Motion.Hover(tint, edge)
    local color = global("buttonHoverColor")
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
    local a = m.look.shadowAlpha
    if by <= 0.05 or a <= 0 then
        hide(m, "right")
        return hide(m, "below")
    end
    local w, h, l = m.w, m.h, m.lean
    local slip = l * by / h
    local right, below = texture(m, "right", -8), texture(m, "below", -8)
    Render.Quad(right, m.at, { { w - slip, by }, { w - l, h }, { w + by, by }, { w - l + by, h + by } }, m.unit)
    Render.Quad(below, m.at, { { by + slip, h }, { by, h + by }, { w - l, h }, { w - l + by, h + by } }, m.unit)
    for _, t in ipairs({ right, below }) do
        Render.Paint(t, m.look.shadow, a)
        t:Show()
    end
end

-- The settings record m is drawn with, read once it first moves after it was laid out: a button at rest needs none.
local function read(m)
    if m.look then return end
    local color = global("buttonGlowColor")
    m.look = { kind = global("buttonGlow"), color = color, pale = Style.Mix(color, Style.COMIC.white, S.pale), alpha = global("buttonGlowOpacity"),
        size = global("buttonGlowSize"), speed = global("buttonGlowSpeed"), dots = global("buttonDots") * m.dim, dim = m.dim,
        shadow = global("buttonShadowColor"), shadowAlpha = global("buttonShadowOpacity"), shadowSize = global("buttonShadowSize"),
        press = global("buttonPressColor"), pressAlpha = global("buttonPress") }
end

local function drawPointer(m)
    local heat, press = m.heat, m.press.at
    local moved = heat > 0 or press > 0
    if not (moved or m.drawn) then return end
    m.drawn = moved
    read(m)
    local face = m.w - m.lean
    shadow(m, m.look.shadowSize * (m.lean > 0 and 1 or S.square) * m.k * heat * (1 - press))
    band(m, "shade", -5, nil, 0, face, m.edge, m.h - m.edge, m.look.press, m.look.pressAlpha * press)
    local a = m.lean > 0 and m.look.dots * math.min(1, heat * 2) * (1 - S.dots.press * press) or 0
    dots(m, "dots", ART.hover, (S.dots.from + (m.w / m.k + S.dots.past) * heat) * m.k, m.lit, a)
end

local function drawSnap(m)
    local v = m.snap and m.snap / S.snap.time
    if not v or v >= 1 then
        m.snap = nil
        return outline(m, "snap", 0, 0, m.lit, 0)
    end
    local q = out(v)
    outline(m, "snap", S.snap.from + S.snap.reach * q, S.snap.wide * (1 - q) + S.snap.least, m.lit, m.look.dim * clamp(v / S.snap.rise) * (1 - v))
end

-- == A main action's call ==

local CALLS = {}

-- A pale band and a thin one cross the face along its slant, dots fading out behind.
CALLS.slash = function(m, a)
    local C, z = S.slash, m.look.size
    local u = (m.clock - C.wait) % C.every / C.time
    if a <= 0 or u < 0 or u >= 1 then
        for _, key in ipairs({ "trail", "bright", "thin" }) do hide(m, key) end
        return
    end
    local at = C.from + (m.w / m.k - C.from + C.past * z) * (1 - (1 - u) ^ C.slow)
    dots(m, "trail", ART.trail, (at - C.trail * z) * m.k, m.look.color, a * C.dots)
    for _, key in ipairs({ "bright", "thin" }) do
        local d = C[key]
        band(m, key, -3, ART.band, (at + d.x * z) * m.k, (at + (d.x + d.wide) * z) * m.k, m.edge, m.h - m.edge, key == "thin" and m.look.color or m.look.pale, a)
    end
end

-- An outline pops off the edge, and three ticks out of the top right corner and the bottom left one.
CALLS.pop = function(m, a)
    local C, z = S.pop, m.look.size
    local u = m.clock % C.every / C.every
    local v = clamp(u / C.ring)
    outline(m, "ring", C.from + C.reach * z * out(v), C.wide * z * (1 - out(v)) + S.snap.least, m.look.color, a * (1 - v) ^ 0.8 * clamp(u / C.rise))
    local far, long = out(u / C.tick), math.sin(math.pi * clamp(u / C.grow))
    for i, corner in ipairs({ { m.w, 0, -math.pi / 4 }, { 0, m.h, math.pi * 3 / 4 } }) do
        for j, d in ipairs(C.ticks) do
            local key = "tick" .. i .. j
            if a <= 0 or long <= 0.02 then
                hide(m, key)
            else
                local t = texture(m, key, -2, ART.tick)
                local cos, sin = math.cos(corner[3] + d.turn), math.sin(corner[3] + d.turn)
                local from = (C.off + C.fly * far) * z * m.k
                local to, half = from + d.long * long * z * m.k, C.half * long * z * m.k
                local function spot(along, side) return { corner[1] + cos * along - sin * side, corner[2] + sin * along + cos * side } end
                Render.Quad(t, m.at, { spot(from, -half), spot(from, half), spot(to, -half), spot(to, half) }, m.unit)
                local cell = ART.tick
                t:SetTexCoord(cell[1], cell[2], cell[3], cell[4])
                Render.Paint(t, m.look.color, a)
                t:Show()
            end
        end
    end
end

local function drawCall(m)
    for kind, draw in pairs(CALLS) do draw(m, kind == m.look.kind and m.look.alpha * m.call.at or 0) end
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
    read(m)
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
    m.clock = (m.call.at > 0 or calling) and m.clock + dt * m.look.speed or 0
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
    m.look, m.lit, m.dim = nil, lit.color, lit.alpha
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
-- Daylight UI paints it in one step. Each color and opacity it gives is taken as where to go, and the X eases there.

local crosses = setmetatable({}, WEAK)              -- texture -> its record: { from, now, to } as { r, g, b, alpha }, asks
local busy = false

local function put(t, c)
    busy = true
    Render.Paint(t, c)
    t:SetAlpha(c[4])
    busy = false
end

local function plain(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if issecretvalue and issecretvalue(v) or type(v) ~= "number" then return false end
    end
    return true
end

local function stepCross(x, dt)
    x.t = x.t + dt
    local lasts = Daylight.Speed("FAST")
    local p = lasts > 0 and x.cross:IsVisible() and out(x.t / lasts) or 1
    for i = 1, 4 do x.now[i] = x.from[i] + (x.to[i] - x.from[i]) * p end
    put(x.cross, x.now)
    return p < 1
end

local function glide(t, x, r, g, b, a)
    x.from, x.to, x.t = { unpack(x.now) }, { r, g, b, a }, 0
    if not (Motion.On() and x.asks() and ns.Passage.Moves() and t:IsVisible()) then
        x.now = { r, g, b, a }
        return put(t, x.now)
    end
    put(t, x.now)
    active[x] = true
    driver:Show()
end

-- Eases texture t from here on while asks() holds.
function Motion.Ease(t, asks)
    if crosses[t] then return end
    local r, g, b = t:GetVertexColor()
    local a = t:GetAlpha()
    if not plain(r, g, b, a) then return end
    local x = { cross = t, step = stepCross, now = { r, g, b, a }, to = { r, g, b, a }, asks = asks }
    crosses[t] = x
    hooksecurefunc(t, "SetVertexColor", function(_, r2, g2, b2)
        if not busy and plain(r2, g2, b2) then glide(t, x, r2, g2, b2, x.to[4]) end
    end)
    hooksecurefunc(t, "SetAlpha", function(_, a2)
        if not busy and plain(a2) then glide(t, x, x.to[1], x.to[2], x.to[3], a2) end
    end)
end
