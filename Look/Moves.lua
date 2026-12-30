-- The comic look's short moves (Study 085). Style.MOVES holds their seconds and sizes.
--
-- A window grows out of the button that opened it and shrinks back into it, with lines popping round the button: Moves.From, Moves.Frame
-- and Moves.In, or Moves.Grow alone for a frame that Daylight UI or the game shows and fades. A card leaves to the side (Moves.Out), a plate
-- pops in front of a burst (Moves.Burst), a strip rises from its foot (Moves.Rise), and a status icon or the envelope of new mail pops up
-- (Moves.Icon, Moves.Mail) and goes with the shared ending (Moves.Gone).
--
-- The client's own animations run every move, so nothing here runs each frame, and nothing at all runs at rest. Their pieces are made
-- once and used again. All follow Daylight UI's motion setting.

local _, ns = ...
if not ns.ready then return end

local Geometry, Media, Passage, Render, Style = ns.Geometry, ns.Media, ns.Passage, ns.Render, ns.Style
local M = Style.MOVES
local LINES = 1440

local Moves = {}
ns.Moves = Moves

-- s seconds of the drawing at the player's speed.
local function secs(s) return s * Passage.Seconds() / M.normal end
Moves.Seconds = secs

-- n px at 1440 lines in frame's units.
function Moves.Px(frame, n) return n * 768 / LINES / frame:GetEffectiveScale() end

-- Region r's middle and size in px at 1440 lines from the screen's bottom left: { x, y, w, h }, or nil.
local function spot(r)
    local x, y = r:GetCenter()
    local w, h = r:GetSize()
    if not (Geometry.Readable(x) and Geometry.Readable(y) and Geometry.Readable(w) and Geometry.Readable(h)) then return nil end
    local k = r:GetEffectiveScale() * LINES / 768
    return { x = x * k, y = y * k, w = w * k, h = h * k }
end

-- == Lines round a button ==

local lines

local function makeLines()
    local f = CreateFrame("Frame", nil, UIParent)
    f:EnableMouse(false)
    f:SetSize(1, 1)
    f:Hide()
    lines = { frame = f, strokes = {} }
    for i = 1, 6 do lines.strokes[i] = { ink = Render.Unsnapped(Render.Solid(f, "ARTWORK")), gold = Render.Unsnapped(Render.Solid(f, "OVERLAY")) } end
    local g = f:CreateAnimationGroup()
    g.fly, g.fade = g:CreateAnimation("Scale"), g:CreateAnimation("Alpha")
    g.fly:SetOrigin("CENTER", 0, 0)
    g.fly:SetScaleFrom(M.lines.tight, M.lines.tight)
    g.fly:SetScaleTo(1, 1)
    g.fly:SetSmoothing("OUT")
    g.fade:SetFromAlpha(1)
    g.fade:SetToAlpha(0)
    g:SetScript("OnFinished", function() f:Hide() end)
    lines.group = g
end

-- Pops the lines round button b, at spot at.
local function pop(b, at)
    if not lines then makeLines() end
    local f, g, L = lines.frame, lines.group, M.lines
    g:Stop()
    f:SetScale(768 / LINES / UIParent:GetEffectiveScale())
    f:SetFrameStrata(b:GetFrameStrata())
    f:SetFrameLevel(math.min(9000, b:GetFrameLevel() + 20))
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", at.x, at.y)
    local n = 0
    for side = -1, 1 do
        for up = -1, 1, 2 do
            n = n + 1
            local s, lean = lines.strokes[n], side * L.side
            local x, y, long = side * at.w / 2 * L.spread, up * at.h / 2, math.sqrt(lean * lean + 1)
            local function on(d) return { x + lean * d, y + up * d } end
            local ends = L.ink / long
            Render.Stroke(s.ink, f, on(L.near - ends), on(L.far + ends), L.wide + 2 * L.ink, L.wide + 2 * L.ink, 1)
            Render.Stroke(s.gold, f, on(L.near), on(L.far), L.wide, L.wide, 1)
            Render.Paint(s.ink, Style.COMIC.ink, 1)
            Render.Paint(s.gold, Style.COMIC.gold, 1)
        end
    end
    g.fly:SetDuration(secs(L.fly))
    g.fade:SetStartDelay(secs(L.stay))
    g.fade:SetDuration(secs(L.fade))
    f:Show()
    g:Play()
end

-- == A window and its button ==

local grown = setmetatable({}, { __mode = "k" })    -- frame -> { button, at (where the button stood), group, and the move that plays }

-- games: frame is the game's own, so it gets no script: one there would run among the game's.
local function record(frame, games)
    local r = grown[frame]
    if r then return r end
    r = {}
    grown[frame] = r
    local g = frame:CreateAnimationGroup()
    for _, leg in ipairs({ "grow", "swell", "settle", "hold" }) do g[leg] = g:CreateAnimation("Scale") end
    g.swell:SetOrigin("CENTER", 0, 0)
    g.settle:SetOrigin("CENTER", 0, 0)
    g.swell:SetScaleFrom(1, 1)
    g.settle:SetScaleFrom(1, 1)
    g.hold:SetScaleFrom(1, 1)
    g.hold:SetScaleTo(1, 1)
    g.hold:SetOrder(2)
    g:SetScript("OnFinished", function() r.lasts = nil end)
    r.group = g
    if not games then
        frame:HookScript("OnHide", function()
            g:Stop()
            r.lasts = nil
        end)
    end
    return r
end

-- The button whose click runs now, or nil: a key or a typed command opened the window.
function Moves.Pressed()
    if (GetMouseButtonClicked() or "") == "" then return nil end
    local b = GetMouseFoci()[1]
    return b and not b:IsForbidden() and b:IsObjectType("Button") and b or nil
end

-- The next Moves.Frame, In or Grow brings frame out of button b (nil: out of its own middle). games: frame is the game's own, which
-- comes afresh each time.
function Moves.From(frame, b, games)
    local r = record(frame, games)
    if games then r.lasts = nil end
    r.button, r.at = b, b and spot(b)
end

-- The share of its size r's frame shows now.
local function share(r)
    if not r.lasts then return 1 end
    local t = math.min(1, (GetTime() - r.since) / r.lasts)
    return r.from + (r.to - r.from) * (r.to > r.from and 1 - (1 - t) ^ 2 or t * t)
end

-- Grows frame, shown already, out of its button, or shrinks it into it over lasts s and holds it so until it hides. One caught on its way
-- goes on from where it is. A button that is gone by then leaves the frame its own middle.
function Moves.Grow(frame, on, lasts)
    if not Passage.Moves() then return end
    local r, G = record(frame), M.grow
    local g, b, me = r.group, r.button, spot(frame)
    local still = b and b:IsVisible()
    local at = on and r.at or still and spot(b) or nil
    local caught = r.lasts ~= nil
    local from = caught and share(r) or on and G.from or 1
    g:Stop()
    r.from, r.to, r.since, r.lasts = from, on and 1 or G.from, GetTime(), lasts or secs(on and G.come or G.go)
    local k = frame:GetEffectiveScale() * LINES / 768
    g.grow:SetOrigin("CENTER", at and me and (at.x - me.x) / k or 0, at and me and (at.y - me.y) / k or 0)
    g.grow:SetScaleFrom(from, from)
    g.grow:SetScaleTo(r.to, r.to)
    g.grow:SetSmoothing(on and "OUT" or "IN")
    g.grow:SetDuration(r.lasts)
    local over = on and 1 + G.over or 1
    g.swell:SetScaleTo(over, over)
    g.swell:SetSmoothing("OUT")
    g.swell:SetDuration(r.lasts * G.swell)
    g.settle:SetScaleTo(1 / over, 1 / over)
    g.settle:SetSmoothing("IN_OUT")
    g.settle:SetStartDelay(r.lasts * G.swell)
    g.settle:SetDuration(r.lasts * (1 - G.swell))
    g.hold:SetDuration(on and 0 or 1)
    g:Play()
    if on and still and at and not caught then pop(b, at) end
end

-- Shows window frame out of its button, or hides it into it. lay runs once it shows and before it moves, for one placed then.
function Moves.Frame(frame, on, lay)
    local G, turns = M.grow, on ~= Passage.Shown(frame)
    if on then
        Passage.Frame(frame, true, nil, secs(G.seen))
        if lay then lay() end
    else
        Passage.Frame(frame, false, nil, secs(G.gone), secs(G.stay))
    end
    if turns and frame:IsVisible() then Moves.Grow(frame, on) end
end

-- Brings in a window that is shown already, drawn out of sight until now.
function Moves.In(frame)
    Passage.In(frame, secs(M.grow.seen))
    Moves.Grow(frame, true)
end

-- == A card that leaves ==

local leaving = setmetatable({}, { __mode = "k" })    -- frame -> its group

-- Slides frame dx to the side over lasts s and holds it there, while whoever owns it fades and hides it. lasts nil: back at its place.
function Moves.Out(frame, dx, lasts)
    local g = leaving[frame]
    if g then g:Stop() end
    if not lasts or not Passage.Moves() then return end
    if not g then
        g = frame:CreateAnimationGroup()
        g.slide = g:CreateAnimation("Translation")
        g.slide:SetSmoothing("IN")
        g.slide:SetEndDelay(1)
        leaving[frame] = g
    end
    g.slide:SetOffset(dx, 0)
    g.slide:SetDuration(lasts)
    g:Play()
end

-- == What pops up ==

local SEEN = 0.4                                      -- the share of its way in which it fades in
local popping = setmetatable({}, { __mode = "k" })    -- region -> its group

-- Swells region, shown already, from S.from of its size to a little past it and back, in S.come s, about its middle or its point at. It
-- starts S.rise px lower, if S has it.
function Moves.Pop(region, S, at)
    if not Passage.Moves() then return end
    local g = popping[region]
    if not g then
        g = region:CreateAnimationGroup()
        g.drop, g.rise = g:CreateAnimation("Translation"), g:CreateAnimation("Translation")
        g.grow, g.settle = g:CreateAnimation("Scale"), g:CreateAnimation("Scale")
        g.drop:SetDuration(0)
        g.drop:SetOrder(1)
        for _, a in ipairs({ g.rise, g.grow, g.settle }) do a:SetOrder(2) end
        g.rise:SetSmoothing("OUT")
        g.grow:SetSmoothing("OUT")
        g.settle:SetSmoothing("IN_OUT")
        g.settle:SetScaleFrom(1, 1)
        popping[region] = g
    end
    g:Stop()
    at = at or "CENTER"
    local t, over, low = secs(S.come), 1 + S.over, S.rise and Moves.Px(region, S.rise) or 0
    g.drop:SetOffset(0, -low)
    g.rise:SetOffset(0, low)
    g.rise:SetDuration(t)
    g.grow:SetOrigin(at, 0, 0)
    g.grow:SetScaleFrom(S.from, S.from)
    g.grow:SetScaleTo(over, over)
    g.grow:SetDuration(t * 0.6)
    g.settle:SetOrigin(at, 0, 0)
    g.settle:SetScaleTo(1 / over, 1 / over)
    g.settle:SetStartDelay(t * 0.6)
    g.settle:SetDuration(t * 0.4)
    g:Play()
end

local shaking = setmetatable({}, { __mode = "k" })    -- texture -> its group

-- Shakes textures, one picture together, about their feet, wait s from now. turns: { seconds, radians } each, back at rest in the end.
local function shake(textures, turns, wait)
    if not Passage.Moves() then return end
    for _, t in ipairs(textures) do
        local g = shaking[t]
        if not g then
            g = t:CreateAnimationGroup()
            g.turns = {}
            for i, turn in ipairs(turns) do
                local a = g:CreateAnimation("Rotation")
                a:SetOrder(i)
                a:SetOrigin("BOTTOM", 0, 0)
                a:SetRadians(turn[2])
                a:SetSmoothing("IN_OUT")
                g.turns[i] = a
            end
            shaking[t] = g
        end
        g:Stop()
        for i, a in ipairs(g.turns) do a:SetDuration(secs(turns[i][1])) end
        g.turns[1]:SetStartDelay(wait)
        g:Play()
    end
end

-- Hides region, a frame or a texture, with the ending of Global appearance (Ending.lua) in color. textures: what it shows, from back to
-- front. Returns false, with nothing done, where it cannot play.
function Moves.Gone(region, textures, color)
    local Ending = ns.Ending
    if Ending.Seconds() <= 0 or not region:IsVisible() then return false end
    local x, y = region:GetCenter()
    local alpha = region:GetAlpha() * Passage.Held(region)
    if not (Geometry.Readable(x) and Geometry.Readable(y)) or alpha <= 0 then return false end
    local frame = region:IsObjectType("Frame") and region or region:GetParent()
    local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local px = k / Geometry.Px(UIParent, 1)
    local parts = {}
    for _, t in ipairs(textures) do
        local tx, ty = t:GetCenter()
        local w, h = t:GetWidth() / 2, t:GetHeight() / 2
        local r, g, b, a = t:GetVertexColor()
        local left, top, _, _, _, _, right, bottom = t:GetTexCoord()
        local l, u, e, d = (tx - x - w) * px, (y - ty - h) * px, (tx - x + w) * px, (y - ty + h) * px
        parts[#parts + 1] = { pts = { { l, u }, { l, d }, { e, u }, { e, d } }, icon = t:GetTexture(), crop = { left, right, top, bottom },
            color = { r, g, b }, alpha = t ~= region and a or 1 }
    end
    Ending.Play(UIParent, parts, { x = x * k, y = y * k, width = region:GetWidth() * px, color = color, alpha = alpha,
        strata = frame:GetFrameStrata(), level = frame:GetFrameLevel() + 1 })
    Passage.Frame(region, false)
    Passage.End(region)
    return true
end

-- Shows or hides status icon t of key (Style.STATUS.pop). It pops where turned: the game's word on it changed for the unit shown. A
-- setting, or another unit, only fades it.
function Moves.Icon(t, key, on, turned)
    on = on == true
    if on == Passage.Shown(t) then return end
    if not turned then return Passage.Frame(t, on) end
    if on then
        Passage.Frame(t, true, nil, secs(M.icon.come * SEEN))
        return Moves.Pop(t, M.icon)
    end
    if not Moves.Gone(t, { t }, Style.STATUS.pop[key]) then Passage.Frame(t, false) end
end

-- Shows frame, an envelope of new mail: it pops up off its foot and shakes once. textures: its picture.
function Moves.Mail(frame, textures)
    local S = M.mail
    Passage.Frame(frame, true, nil, secs(S.come * SEEN))
    Moves.Pop(frame, S, "BOTTOM")
    shake(textures, S.shake, secs(S.come))
end

-- == A burst behind a plate ==

local bursts = setmetatable({}, { __mode = "k" })     -- the frame a burst stands on -> it

local function makeBurst(host)
    local f = CreateFrame("Frame", nil, host)
    f:EnableMouse(false)
    f:Hide()
    local b = { frame = f, dots = {}, fill = Render.Solid(f, "ARTWORK", 0), line = Render.Solid(f, "ARTWORK", 1) }
    b.fill:SetTexture(Media.COMIC.star.fill)
    b.line:SetTexture(Media.COMIC.star.line)
    b.fill:SetAllPoints(f)
    b.line:SetAllPoints(f)
    Render.Paint(b.fill, Style.COMIC.gold, 1)
    for i = 1, M.burst.dots.n do
        local d = { ink = Render.Unsnapped(Render.Solid(f, "ARTWORK", 2)), gold = Render.Unsnapped(Render.Solid(f, "ARTWORK", 3)) }
        d.ink:SetTexture(Media.DISC[32])
        d.gold:SetTexture(Media.DISC[32])
        d.gold:SetPoint("CENTER", d.ink)
        Render.Paint(d.ink, Style.COMIC.ink, 1)
        Render.Paint(d.gold, Style.COMIC.gold, 1)
        b.dots[i] = d
    end
    local g = f:CreateAnimationGroup()
    g.grow, g.fade = g:CreateAnimation("Scale"), g:CreateAnimation("Alpha")
    g.grow:SetOrigin("CENTER", 0, 0)
    g.grow:SetScaleFrom(M.burst.tight, M.burst.tight)
    g.grow:SetScaleTo(1, 1)
    g.grow:SetSmoothing("OUT")
    g.fade:SetFromAlpha(1)
    g.fade:SetToAlpha(0)
    g.fade:SetSmoothing("IN")
    g:SetScript("OnFinished", function() f:Hide() end)
    b.group = g
    return b
end

-- Pops plate, a frame that shows, with a star and dots behind it, W by H units. host: the frame they stand on, level: its frame level.
function Moves.Burst(host, level, plate, at, W, H)
    if not Passage.Moves() then return end
    local b, B = bursts[host], M.burst
    if not b then
        b = makeBurst(host)
        bursts[host] = b
    end
    local f, g, D = b.frame, b.group, B.dots
    g:Stop()
    f:SetFrameLevel(level)
    f:ClearAllPoints()
    f:SetPoint("CENTER", at, "CENTER")
    f:SetSize(W * B.wide, H * B.high)
    for i, d in ipairs(b.dots) do
        local a, r = 2 * math.pi * i / D.n + 0.2, i % 2 == 0 and D.big or D.small
        d.ink:SetPoint("CENTER", f, "CENTER", math.cos(a) * W * D.wide, math.sin(a) * H * D.high)
        d.ink:SetSize(2 * (r + D.ink), 2 * (r + D.ink))
        d.gold:SetSize(2 * r, 2 * r)
    end
    g.grow:SetDuration(secs(B.grow))
    g.fade:SetStartDelay(secs(B.stay))
    g.fade:SetDuration(secs(B.fade))
    f:Show()
    g:Play()
    Passage.In(plate, secs(B.pop.come * SEEN))
    Moves.Pop(plate, B.pop)
end

-- == A strip at a card's foot ==

local rising = setmetatable({}, { __mode = "k" })     -- strip -> its group and its line's

-- Texture strip, H units high, rises from its own foot, and texture line on its top with it.
function Moves.Rise(strip, line, H)
    if not Passage.Moves() then return end
    local r = rising[strip]
    if not r then
        r = { strip = strip:CreateAnimationGroup(), line = line:CreateAnimationGroup() }
        r.grow = r.strip:CreateAnimation("Scale")
        r.grow:SetOrigin("BOTTOM", 0, 0)
        r.grow:SetScaleFrom(1, 0.01)
        r.grow:SetScaleTo(1, 1)
        r.grow:SetSmoothing("OUT")
        r.jump, r.move = r.line:CreateAnimation("Translation"), r.line:CreateAnimation("Translation")
        r.jump:SetDuration(0)
        r.jump:SetOrder(1)
        r.move:SetOrder(2)
        r.move:SetSmoothing("OUT")
        rising[strip] = r
    end
    r.strip:Stop()
    r.line:Stop()
    r.grow:SetDuration(secs(M.strip))
    r.jump:SetOffset(0, -H)
    r.move:SetOffset(0, H)
    r.move:SetDuration(secs(M.strip))
    r.strip:Play()
    r.line:Play()
end
