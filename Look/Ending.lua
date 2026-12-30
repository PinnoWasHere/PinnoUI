-- How a thing that runs out goes: Quick pop, Burst or Deflate (Study 084; Global appearance, Endings). One style, one speed and one size
-- hold for everything that ends this way.
--
-- What ended is gone already: the game hides its own timer in one step. So the caller says how it looked last, as flat pieces, and the
-- ending plays on a frame of its own over that place. Nothing waits for it and nothing is asked of the game, so it plays in a fight too.
--
-- The pieces: a list from back to front, each { pts (its corners in px from the thing's middle, y down: top left, bottom left, top right,
-- bottom right), color and alpha, or icon (the game's picture) }. A picture of our own is an icon with crop, its left, right, top and bottom
-- share of the file, in color. words, its text if it has one: { text (it may be secret), font, x and y (its middle), size (px), color }.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Media, Passage, Render, Style = ns.Daylight, ns.Geometry, ns.Media, ns.Passage, ns.Render, ns.Style
local E, ART = Style.COMIC.ending, Media.COMIC.ending

local Ending = {}
ns.Ending = Ending

local function clamp(v) return math.max(0, math.min(1, v)) end
local function span(t, a, b) return clamp((t - a) / (b - a)) end
local function out(t) return 1 - (1 - clamp(t)) ^ 2 end
local function into(t) return clamp(t) ^ 2 end

local function global(key) return ns.Links.Global("ending." .. key) end

-- Seconds of the styles' own time that pass in one second.
local function pace()
    local normal = Daylight.Speed("NORMAL")
    return normal > 0 and global("speed") * E.normal / normal or 0
end

-- How long an ending takes now, in seconds: 0 while Daylight UI's motion is off.
function Ending.Seconds()
    local k = pace()
    return Passage.Moves() and k > 0 and E.lasts[global("style")] / k or 0
end

-- == A picture of flat pieces ==

local function newPicture(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:EnableMouse(false)
    f:SetSize(1, 1)
    f:Hide()
    return { frame = f, pieces = {}, bits = {} }
end

-- Text w on p, moved and turned with its pieces.
local function write(p, w, alpha, scale, turn, x, y)
    if not w or alpha <= 0 then
        if p.words then p.words:Hide() end
        return
    end
    if not p.words then p.words = Render.Text(p.frame) end
    local t = p.words
    if t.of ~= w then
        t.of = w
        Render.FontFace(t, w.font, w.size * p.unit)
        t:SetText(w.text)
        Render.TextColor(t, w.color)
    end
    t:SetAlpha(alpha)
    t:SetTextScale(math.max(0.05, scale))
    t:SetRotation(-turn)
    t:ClearAllPoints()
    t:SetPoint("CENTER", p.frame, "TOPLEFT", x * p.unit, -y * p.unit)
    t:Show()
end

-- Gives p's textures the pictures of parts, once.
local function dress(p, parts)
    p.dressed = parts
    for i, part in ipairs(parts) do
        local t = p.pieces[i]
        if not t then
            t = Render.Unsnapped(Render.Solid(p.frame, "ARTWORK", i - 8))
            t.corners = { {}, {}, {}, {} }
            p.pieces[i] = t
        end
        if part.color and not part.crop then
            t:SetTexture(Media.WHITE)
        else        -- the icon, whose value may be secret
            local c = part.crop or Render.ICON_CROP
            t:SetTexCoord(c[1], c[2], c[3], c[4])
            t:SetTexture(part.icon)
        end
        t:Show()
    end
    for i = #parts + 1, #p.pieces do p.pieces[i]:Hide() end
end

-- Draws parts on p, sx and sy times their size and turned by turn (radians, clockwise) about their middle, that moved x and y px.
local function paint(p, parts, alpha, sx, sy, turn, x, y)
    if p.dressed ~= parts then dress(p, parts) end
    sx, sy, turn, x, y = sx or 1, sy or 1, turn or 0, x or 0, y or 0
    if alpha > 0 then
        local cos, sin = math.cos(turn), math.sin(turn)
        for i, part in ipairs(parts) do
            local t = p.pieces[i]
            for j, q in ipairs(part.pts) do
                local px, py, at = q[1] * sx, q[2] * sy, t.corners[j]
                at[1], at[2] = x + px * cos - py * sin, y + px * sin + py * cos
            end
            Render.Quad(t, p.frame, t.corners, p.unit)
            Render.Paint(t, part.color or Style.COMIC.white, (part.alpha or 1) * alpha)
        end
        local w = parts.words
        if w then return write(p, w, alpha, sy, turn, x + w.x * sx * cos - w.y * sy * sin, y + w.x * sx * sin + w.y * sy * cos) end
    elseif not p.away then
        for _, t in ipairs(p.pieces) do t:Hide() end
    end
    p.away = alpha <= 0
    write(p, nil)
end

-- A standing picture on parent, for a preview: { frame, Draw(parts) }. Its frame's top left corner is the middle.
function Ending.Picture(parent)
    local p = newPicture(parent)
    function p.Draw(parts)
        p.unit = Geometry.Px(p.frame, 1)
        paint(p, parts, 1)
    end
    return p
end

-- == What flies off it ==

-- Drawing cell of the sheet as p's nth bit: its middle x and y px from p's, long and wide px from there to its sides, turned by turn.
local function bit(p, n, cell, x, y, long, wide, turn, color, alpha)
    local t = p.bits[n]
    if alpha <= 0 then
        if t then t:Hide() end
        return
    end
    if not t then
        t = Render.Unsnapped(Render.Solid(p.frame, "OVERLAY", math.min(n, 7)))
        t:SetTexture(ART.file)
        t.corners = { {}, {}, {}, {} }
        p.bits[n] = t
    end
    if t.cell ~= cell then
        t.cell = cell
        local col, row = (cell - 1) % ART.cols, math.floor((cell - 1) / ART.cols)
        t:SetTexCoord(col / ART.cols, (col + 1) / ART.cols, row / ART.rows, (row + 1) / ART.rows)
    end
    local cos, sin = math.cos(turn), math.sin(turn)
    for i, at in ipairs(t.corners) do
        local a, b = i > 2 and long or -long, i % 2 == 0 and wide or -wide
        at[1], at[2] = x + cos * a - sin * b, y + sin * a + cos * b
    end
    Render.Quad(t, p.frame, t.corners, p.unit)
    Render.Paint(t, color, alpha)
    t:Show()
end

-- == The three styles ==
--
-- Each draws picture p at t s of its own time (E.lasts). W: the thing's width in px. z: the size setting.

local STYLES = {}

-- An outline snaps off it and eight dots fly.
function STYLES.quick(p, t, W, z)
    local k = 1 + 0.1 * z * out(t / 0.06) - 0.5 * into(span(t, 0.06, 0.13))
    paint(p, p.parts, 1 - span(t, 0.08, 0.13), k, k)
    if t < 0.06 then return end
    local g, away = out((t - 0.06) / 0.16), span(t, 0.13, 0.24)
    local alpha, half = 1 - into(away), W * z * (0.42 + 0.3 * g) * ART.box
    bit(p, 1, ART.rings[math.min(#ART.rings, 1 + math.floor(away * #ART.rings))], 0, 0, half, half, 0, p.color, alpha)
    for n = 1, 8 do
        local a, far = math.pi * (n - 1) / 4 + 0.3, W * z * (0.5 + 0.42 * g)
        local r = W * z * ((n % 2 == 0 and E.dot.big or E.dot.small) * (1 - 0.6 * away) + E.dot.ink) * ART.box
        bit(p, 1 + n, ART.dot, math.cos(a) * far, math.sin(a) * far, r, r, 0, p.color, alpha)
    end
end

-- It swells, bursts and throws shards.
function STYLES.burst(p, t, W, z)
    local k = 1 + 0.2 * z * out(t / 0.1)
    paint(p, p.parts, 1 - span(t, 0.1, 0.14), k, k)
    if t < 0.09 then return end
    local g, away = out((t - 0.09) / 0.08), span(t, 0.2, 0.34)
    local half, alpha = W * z * (0.42 + 0.4 * g) * (1 - 0.35 * into(away)) * ART.box, 1 - into(away)
    bit(p, 1, ART.burst, 0, 0, half, half, 0.12 * g, p.color, alpha)
    bit(p, 2, ART.heart, 0, 0, half * 0.56, half * 0.56, 0.12 * g, E.heart, alpha)
    local q = out((t - 0.12) / 0.22)
    for n, s in ipairs(E.shards) do
        local far, long = W * z * (0.5 + (s.far - 0.5) * q), W * z * s.long / 2 * (1 - 0.55 * q) * ART.box
        bit(p, 2 + n, ART.shard, math.cos(s.turn) * far, math.sin(s.turn) * far, long, long, s.turn, s.dark and Style.COMIC.ink or p.color,
            t > 0.12 and 1 - span(t, 0.24, 0.34) or 0)
    end
end

-- It lets its air out and tips over.
function STYLES.deflate(p, t, W, z)
    local q = span(t, 0.07, 0.36)
    local puff, sway, gone = 0.06 * z * out(t / 0.07) * (1 - q), 0.07 * math.sin(q * math.pi * 3) * (1 - q), into(q)
    paint(p, p.parts, 1 - into(span(t, 0.2, 0.36)), 1 + puff + sway - 0.42 * gone, 1 + puff - sway - 0.62 * gone, E.tip * gone,
        W * E.fall.x * gone, W * E.fall.y * gone)
    local g = span(t, 0.1, 0.34)
    for n, a in ipairs(E.air) do
        local from, to = W * z * (0.56 + 0.3 * g), W * z * (0.72 + 0.42 * g)
        local mid = (from + to) / 2
        bit(p, n, ART.stroke, math.cos(a) * mid, math.sin(a) * mid, (to - from) / 2 * ART.box, W * z * E.airWide * ART.box, a, p.color,
            g > 0 and 1 - into(g) or 0)
    end
end

-- What ends while E.most play already only fades.
function STYLES.fade(p, t) paint(p, p.parts, 1 - into(t / E.lasts.fade)) end

-- == The driver ==
--
-- It runs only while something ends. A picture and its textures go back to be used again.

local free, playing = {}, {}
local driver = CreateFrame("Frame")
driver:Hide()

local function rest(p)
    for _, t in pairs(p.pieces) do t:Hide() end
    for _, t in pairs(p.bits) do t:Hide() end
    p.frame:Hide()
    p.parts, p.dressed, p.away = nil, nil, nil
    free[#free + 1] = p
end

local function step(p, dt)
    p.t = p.t + dt * p.pace
    if p.t < p.lasts and Passage.Moves() then
        STYLES[p.style](p, p.t, p.W, p.size)
        return true
    end
end

driver:SetScript("OnUpdate", function(self, dt)
    for i = #playing, 1, -1 do
        local p = playing[i]
        local ok, more = Daylight.Run(step, p, dt)
        if not (ok and more) then
            table.remove(playing, i)
            rest(p)
        end
    end
    if #playing == 0 then self:Hide() end
end)

-- Ends the thing whose last look is parts. o: { x, y (its middle, in host's units from host's bottom left), width (px), color, alpha (its
-- own), strata, level }. How long that takes, in s.
function Ending.Play(host, parts, o)
    if Ending.Seconds() <= 0 then return 0 end
    local p = table.remove(free) or newPicture(host)
    local f = p.frame
    f:SetParent(host)
    f:SetFrameStrata(o.strata or host:GetFrameStrata())
    f:SetFrameLevel(o.level or host:GetFrameLevel() + 1)
    f:SetAlpha(o.alpha or 1)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", host, "BOTTOMLEFT", o.x, o.y)
    p.parts, p.W, p.color, p.t = parts, o.width, o.color, 0
    p.style, p.pace, p.size, p.unit = #playing < E.most and global("style") or "fade", pace(), global("size"), Geometry.Px(f, 1)
    p.lasts = E.lasts[p.style]
    STYLES[p.style](p, 0, p.W, p.size)
    f:Show()
    playing[#playing + 1] = p
    driver:Show()
    return p.lasts / p.pace
end

-- Read only: the endings playing now.
function Ending.Playing() return playing end
