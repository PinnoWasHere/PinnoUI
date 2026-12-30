-- How the crowd control alert (Banners.lua) lands and leaves (Study 085). It slams in and shakes. One that runs out goes flat as it fades.
-- One broken early is cut in two by a slash, and only then: where the client hides how long the effect has left, it goes flat.
--
-- It leaves on Daylight UI's fading copy. The two halves are copies of the card, each under a mask with a slanted side. The client clips
-- words along a straight line only, so theirs is the middle of that side.

local _, ns = ...
if not ns.ready then return end

local Geometry, Media, Moves, Passage, Render, Style = ns.Geometry, ns.Media, ns.Moves, ns.Passage, ns.Render, ns.Style
local DB = ns.Daylight.Banners
local M = Style.MOVES.alert
local EARLY = 0.25      -- s left that make an end an early one: the game hears of one a little after it

local Alert = {}
ns.AlertMoves = Alert

-- == Landing ==

local landing = setmetatable({}, { __mode = "k" })     -- alert -> its group

local function landGroup(f)
    local g = f:CreateAnimationGroup()
    g.jump, g.move, g.grow, g.fade = g:CreateAnimation("Translation"), g:CreateAnimation("Translation"), g:CreateAnimation("Scale"), g:CreateAnimation("Alpha")
    g.jump:SetDuration(0)
    g.jump:SetOrder(1)
    for _, a in ipairs({ g.move, g.grow, g.fade }) do a:SetOrder(2) end
    g.grow:SetOrigin("CENTER", 0, 0)
    g.grow:SetScaleFrom(M.from, M.from)
    g.grow:SetScaleTo(1, 1)
    g.grow:SetSmoothing("IN")
    g.move:SetSmoothing("IN")
    g.fade:SetFromAlpha(0)
    g.fade:SetToAlpha(1)
    g.shake = {}
    for i = 1, 4 do
        g.shake[i] = g:CreateAnimation("Translation")
        g.shake[i]:SetOrder(2 + i)
    end
    return g
end

-- An effect landed on part p. One that lands while the alert shows already starts nothing.
function Alert.Land(p)
    local a = p.alert
    if a.landed then return end
    a.landed = true
    if not Passage.Moves() then return end
    local f = p.frame
    local g = landing[f] or landGroup(f)
    landing[f] = g
    g:Stop()
    local far, jolt, t = Moves.Px(f, M.left), Moves.Px(f, M.shake), Moves.Seconds(M.land)
    g.jump:SetOffset(-far, 0)
    g.move:SetOffset(far, 0)
    g.move:SetDuration(t)
    g.grow:SetDuration(t)
    g.fade:SetDuration(t / 2)
    for i, x in ipairs({ jolt, -2 * jolt, 1.5 * jolt, -0.5 * jolt }) do
        g.shake[i]:SetOffset(x, -x / 2)
        g.shake[i]:SetDuration(Moves.Seconds(M.jolt) / 4)
    end
    g:Play()
end

-- == Running out ==

local thinning = setmetatable({}, { __mode = "k" })

local function flatten(f)
    local g = thinning[f]
    if not g then
        g = f:CreateAnimationGroup()
        g.thin, g.fade = g:CreateAnimation("Scale"), g:CreateAnimation("Alpha")
        g.thin:SetOrigin("CENTER", 0, 0)
        g.thin:SetScaleFrom(1, 1)
        g.thin:SetScaleTo(M.thin[1], M.thin[2])
        g.thin:SetSmoothing("IN")
        g.fade:SetFromAlpha(1)
        g.fade:SetToAlpha(0)
        g.fade:SetSmoothing("IN")
        g:SetScript("OnFinished", function() DB.EndCopy(f) end)
        thinning[f] = g
    end
    g:Stop()
    g.thin:SetDuration(Moves.Seconds(M.out))
    g.fade:SetDuration(Moves.Seconds(M.out))
    g:Play()
end

-- == Broken early ==

local cut       -- { frame, halves = { left, right }, slash }

local function eachTexture(f, fn)
    for _, r in ipairs({ f:GetRegions() }) do if r:IsObjectType("Texture") then fn(r) end end
    for _, c in ipairs({ f:GetChildren() }) do eachTexture(c, fn) end
end

-- One half: a copy of the alert whose words stand in a frame that clips them.
local function makeHalf(host, side)
    local p = DB.Sample("cc", host)[1]
    local h = { p = p, side = side, clip = CreateFrame("Frame", nil, p.frame), masked = {} }
    h.clip:SetClipsChildren(true)
    h.words = p.texts.Name:GetParent()
    h.words:SetParent(h.clip)
    h.mask = Render.SlantMask(p.frame, side > 0)
    return h
end

local function make()
    local f = CreateFrame("Frame", nil, UIParent)
    f:EnableMouse(false)
    f:SetSize(1, 1)
    f:Hide()
    local over = CreateFrame("Frame", nil, f)
    over:SetAllPoints(f)
    cut = { frame = f, halves = { makeHalf(f, -1), makeHalf(f, 1) }, over = over, slash = Render.Unsnapped(Render.Solid(over, "OVERLAY")) }
    cut.slash:SetTexture(Media.COMIC.shatter.file)
    cut.slash:SetTexCoord(unpack(Media.COMIC.shatter.slash))
end

-- Makes half h show what live showed.
local function dressHalf(h, live)
    local p, from = h.p, live.alert
    p.alert.whole, p.alert.quiet = from.whole, from.quiet
    for key, fs in pairs(p.texts) do
        fs:SetText(live.texts[key]:GetText())
        fs:SetShown(live.texts[key]:IsShown())
    end
    ns.Banners.PaintSample(p)
    p.alert.icon:SetTexture(from.icon:GetTexture())
    if from.timer then p.alert.fill:SetTimerDuration(unpack(from.timer, 1, from.timer.n)) end
    local s, C = p.shapes.Card, M.cut
    local W, H = s.frame:GetSize()
    local x = W * C.at
    h.H, h.x, h.W = H, x, W
    h.mask:ClearAllPoints()
    h.mask:SetPoint("CENTER", s.frame, "LEFT", x, 0)
    h.mask:SetSize(H * C.lean * 3, H * 3)
    eachTexture(p.frame, function(t)
        if not h.masked[t] then
            h.masked[t] = true
            t:AddMaskTexture(h.mask)
        end
    end)
    h.clip:ClearAllPoints()
    local at = h.side < 0 and "RIGHT" or "LEFT"
    h.clip:SetPoint(at, s.frame, "LEFT", x, 0)
    h.clip:SetSize(W, H * 3)
    h.clip:SetFrameLevel(p.frame:GetFrameLevel() + 2)
    h.words:SetFrameLevel(p.frame:GetFrameLevel() + 3)
end

local function clamp(v) return math.max(0, math.min(1, v)) end
local function out(k) return 1 - (1 - k) ^ 2 end

local corners = { {}, {}, {}, {} }

-- The slash t s after the break, from the card's bottom left to its top right.
local function drawSlash(t)
    local C, h = M.cut, cut.halves[1]
    local k, gone = out(clamp(t / C.slash)), clamp((t - C.slash * 0.75) / C.fade)
    cut.slash:SetShown(k > 0 and gone < 1)
    if not cut.slash:IsShown() then return end
    local W, H = h.W, h.H
    local dx, dy = W + 2 * C.ends * H, -(H + 2 * C.rise * H)
    local x, y, long = -C.ends * H, H + C.rise * H, math.sqrt(dx * dx + dy * dy)
    local from, to, wide = gone * gone * 0.9, k, C.thick * H * (1 - 0.6 * gone)
    local nx, ny = dy / long * wide, -dx / long * wide
    for i, at in ipairs(corners) do
        local share, side = i > 2 and to or from, i % 2 == 1 and 1 or -1
        at[1], at[2] = x + dx * share + nx * side, y + dy * share + ny * side
    end
    Render.Quad(cut.slash, h.p.shapes.Card.frame, corners, 1)
end

local function drawHalves(t)
    local C = M.cut
    local k = clamp((t - C.slash) / C.apart)
    for _, h in ipairs(cut.halves) do
        local s, H = h.side, h.H
        h.p.frame:ClearAllPoints()
        h.p.frame:SetPoint("CENTER", cut.frame, "CENTER", s * C.side * H * out(k), -(s * C.up * out(k) + C.fall * k * k) * H)
        h.p.frame:SetAlpha(1 - clamp((k - 0.35) / 0.65))
    end
end

local function play(live, ghost)
    if not cut then make() end
    local f = cut.frame
    f:SetScale(live.frame:GetEffectiveScale() / UIParent:GetEffectiveScale())
    f:SetFrameStrata(ghost:GetFrameStrata())
    f:SetFrameLevel(ghost:GetFrameLevel())
    f:ClearAllPoints()
    f:SetPoint("CENTER", ghost, "CENTER")
    f:Show()
    for _, h in ipairs(cut.halves) do dressHalf(h, live) end
    cut.over:SetFrameLevel(cut.halves[2].words:GetFrameLevel() + 5)
    Render.Paint(cut.slash, Style.COMIC.white, 1)
    local t, speed = 0, 1 / Moves.Seconds(1)
    local function step(_, dt)
        t = t + dt * speed
        drawSlash(t)
        drawHalves(t)
        if t >= M.cut.slash + M.cut.apart then
            f:SetScript("OnUpdate", nil)
            f:Hide()
        end
    end
    step(f, 0)
    f:SetScript("OnUpdate", step)
end

-- The live alert went, and Daylight UI's fading copy, part p, stands in its place.
function Alert.Leave(p, live)
    if not Passage.Moves() then return end
    local ends = live and live.alert.ends
    if ends and ends - GetTime() > EARLY and not UnitIsDeadOrGhost("player") then
        play(live, p.frame)
        return DB.EndCopy(p.frame)
    end
    flatten(p.frame)
end

-- Read only: whether the two halves show.
function Alert.Broken() return cut ~= nil and cut.frame:IsShown() end
