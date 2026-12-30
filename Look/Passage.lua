-- How a frame comes and goes: nothing of the comic look appears or disappears in one step.
--
-- A unit frame that comes and goes (a part of the unit factory): the game shows and hides its secure button, in a fight too,
-- and no addon can slow that. So everything drawn on the button stands in a plain veil. The veil fades in once the button
-- shows. When the button hides, the veil stands on the screen in its place, fades out and goes back.
--
-- Any other frame of PinnoUI's: Passage.Frame(frame, on) fades it, and hides it at the end.
--
-- What lights under the pointer: Passage.Light(key, on, paint) eases its share of light.
--
-- All follow Daylight UI's motion setting. The fades are the client's own animations over the alpha each frame has.

local _, ns = ...
if not ns.ready then return end

local Daylight, Render = ns.Daylight, ns.Render

local Passage = {}
ns.Passage = Passage

-- Below this a frame is already out of sight, and its going is not shown.
local UNSEEN = 0.02

local function plain(v, fallback)
    if issecretvalue and issecretvalue(v) then return fallback end
    return v
end

-- How long a fade takes, in seconds.
function Passage.Seconds() return Daylight.Speed("NORMAL") end

-- Whether anything is shown moving.
function Passage.Moves() return Daylight.MotionOn() and Passage.Seconds() > 0 end
local moves = Passage.Moves

local fades = setmetatable({}, { __mode = "k" })
local function finish(f)
    local done = f.done
    f.done, f.to = nil, nil
    if done then done() end
end

-- The alpha region shows now, mid-fade too, and its own, which the fade stands over.
local function alphas(region)
    local f = fades[region]
    if not (f and f.to) then
        local own = plain(region:GetAlpha(), 1)
        return own, own
    end
    local left = 1 - math.max(0, math.min(1, (GetTime() - f.since) / f.lasts))
    local k = f.from < f.to and 1 - left * left or (1 - left) * (1 - left)
    return f.from + (f.to - f.from) * k, f.own
end

-- Fades region from one alpha to another over lasts s (NORMAL), wait s from now, then runs done once. The client ends no animation on a
-- region it stopped drawing (its parent hid), so a timer stands behind it.
local function fade(region, from, to, done, lasts, wait)
    lasts, wait = lasts or Passage.Seconds(), wait or 0
    local f = fades[region]
    if not f then
        f = { group = region:CreateAnimationGroup() }
        f.alpha = f.group:CreateAnimation("Alpha")
        f.group:SetScript("OnFinished", function() finish(f) end)
        fades[region] = f
    end
    local _, own = alphas(region)
    local run = (f.run or 0) + 1
    f.done = nil
    f.group:Stop()
    f.done, f.run, f.own, f.from, f.to, f.since, f.lasts = done, run, own, from, to, GetTime() + wait, lasts
    f.alpha:SetFromAlpha(from)
    f.alpha:SetToAlpha(to)
    f.alpha:SetSmoothing(from < to and "OUT" or "IN")
    f.alpha:SetStartDelay(wait)
    f.alpha:SetDuration(lasts)
    f.group:Play()
    C_Timer.After(wait + lasts + 0.1, function() if f.run == run and f.to then finish(f) end end)
end

local function still(region)
    local f = fades[region]
    if not f then return end
    f.done, f.to = nil, nil
    f.group:Stop()
end

-- == Any plain frame ==

local going = setmetatable({}, { __mode = "k" })

-- Whether frame is shown and not on its way out.
function Passage.Shown(frame) return frame:IsShown() and not going[frame] end

-- Shows frame (or a texture or text) or hides it, faded both ways. gone runs once it is hidden. lasts: the fade's seconds, else NORMAL.
-- wait: how long a whole frame stands before it fades out.
function Passage.Frame(frame, on, gone, lasts, wait)
    on = on == true
    if on == Passage.Shown(frame) then
        if gone and not on and not going[frame] then gone() end
        return
    end
    if not (on or frame:IsVisible()) or not moves() then
        going[frame] = nil
        still(frame)
        frame:SetShown(on)
        if gone and not on then gone() end
        return
    end
    local at, own = alphas(frame)
    if on then
        local back = going[frame]
        going[frame] = nil
        frame:Show()
        if not frame:IsVisible() then return still(frame) end
        return fade(frame, back and at or 0, own, nil, lasts)
    end
    going[frame] = true
    fade(frame, at, 0, function()
        going[frame] = nil
        frame:Hide()
        if gone then gone() end
    end, lasts, at == own and wait or nil)
end

-- Fades in a frame that is shown already: one that was drawn out of sight first.
function Passage.In(frame, lasts)
    if going[frame] or not moves() then return end
    fade(frame, 0, select(2, alphas(frame)), nil, lasts)
end

-- Ends frame's fade where it is: one on its way out is hidden, any other stands whole.
function Passage.End(frame)
    still(frame)
    if not going[frame] then return end
    going[frame] = nil
    frame:Hide()
end

local sizes = setmetatable({}, { __mode = "k" })

-- Eases frame from x and y times its size to its own, about its center or its point at. The frame has its new size already.
function Passage.Size(frame, x, y, at)
    local g = sizes[frame]
    if g then g:Stop() end
    if not moves() or not frame:IsVisible() then return end
    if not g then
        g = frame:CreateAnimationGroup()
        g.grow = g:CreateAnimation("Scale")
        g.grow:SetScaleTo(1, 1)
        g.grow:SetSmoothing("OUT")
        sizes[frame] = g
    end
    g.grow:SetOrigin(at or "CENTER", 0, 0)
    g.grow:SetScaleFrom(x, y)
    g.grow:SetDuration(Passage.Seconds())
    g:Play()
end

-- == What lights under the pointer ==
--
-- One driver moves every light, and runs only while one moves.

local lights = setmetatable({}, { __mode = "k" })    -- key -> its share of light, 0 to 1
local moving = {}                                    -- key -> { from, to, t, paint }
local driver = CreateFrame("Frame")
driver:Hide()

local function lit(key, share, paint)
    lights[key] = share
    if not Daylight.Run(paint, key, share) then moving[key] = nil end
end

driver:SetScript("OnUpdate", function(self, dt)
    local now = {}
    for key in pairs(moving) do now[#now + 1] = key end
    for _, key in ipairs(now) do
        local m = moving[key]
        if m then
            m.t = m.t + dt
            local lasts = Daylight.Speed(m.speed)
            local k = moves() and lasts > 0 and math.min(1, m.t / lasts) or 1
            if k >= 1 then moving[key] = nil end
            lit(key, k >= 1 and m.to or m.from + (m.to - m.from) * (1 - (1 - k) * (1 - k)), m.paint)
        end
    end
    if not next(moving) then self:Hide() end
end)

-- Lights key or lets it go dark over Daylight UI's FAST. paint(key, share) draws each step, share 0 at rest to 1 lit.
-- now: in one step. speed: another of Daylight UI's.
function Passage.Light(key, on, paint, now, speed)
    local to, m = on and 1 or 0, moving[key]
    local share = lights[key] or 0
    if not m and share == to then return end
    if m and m.to == to and not now then
        m.paint = paint
        return
    end
    if now or not moves() then
        moving[key] = nil
        return lit(key, to, paint)
    end
    moving[key] = { from = share, to = to, t = 0, paint = paint, speed = speed or "FAST" }
    driver:Show()
end

function Passage.Lit(key) return lights[key] or 0 end

-- Drops key's light with nothing drawn: what it lit is gone.
function Passage.Forget(key) lights[key], moving[key] = nil, nil end

-- == A unit's frame ==

-- The share of its opacity frame's holders leave it. A hidden frame's effective alpha is 0, so each is asked for its own.
function Passage.Held(frame)
    local a, p = 1, frame:GetParent()
    while p do
        a, p = a * plain(p:GetAlpha(), 1), p:GetParent()
    end
    return a
end

function Passage.New(I)
    local P = {}
    local veil, button, stage
    local away = false

    -- Moves everything the button draws into the veil, each on its own level. A protected child is the game's to show and hide.
    local function gather()
        veil:SetFrameLevel(button:GetFrameLevel())
        for _, r in ipairs({ button:GetRegions() }) do r:SetParent(veil) end
        for _, c in ipairs({ button:GetChildren() }) do
            if c ~= veil and not c:IsProtected() then
                local own = c:GetFrameLevel()
                c:SetParent(veil)
                c:SetFrameLevel(own)
            end
        end
    end

    -- Puts the veil on parent. A new parent moves the levels, so each frame gets its own back.
    local function stand(parent, scale)
        local kids, levels = { veil:GetChildren() }, {}
        for i, c in ipairs(kids) do levels[i] = c:GetFrameLevel() end
        veil:SetParent(parent)
        veil:SetScale(scale)
        veil:SetFrameStrata(button:GetFrameStrata())
        veil:SetFrameLevel(button:GetFrameLevel())
        for i, c in ipairs(kids) do c:SetFrameLevel(levels[i]) end
    end

    local function home()
        if not away then return end
        away = false
        still(veil)
        stand(button, 1)
    end

    local function come()
        home()
        gather()
        if not moves() then return end
        Render.Whole(veil, true)
        fade(veil, 0, 1, function() Render.Whole(veil, false) end)
    end

    local function go()
        -- Still shown: only what holds it was hidden (the whole interface, a scene).
        if away or button:IsShown() or not UIParent:IsVisible() or not moves() then return end
        -- The button's own opacity goes to the stage as it is, a secret one (range) too.
        local own, from = button:GetAlpha(), Passage.Held(button)
        if from <= UNSEEN or plain(own, 1) <= UNSEEN then return end
        gather()
        away = true
        stage:SetAlpha(own)
        stand(stage, button:GetEffectiveScale() / UIParent:GetEffectiveScale())
        Render.Whole(veil, true)
        fade(veil, from, 0, function()
            Render.Whole(veil, false)
            home()
        end)
    end

    function P.Start()
        local f = I.Frame()
        if button or not (f and f.frame) then return end
        button = f.frame
        veil = CreateFrame("Frame", nil, button)
        veil:SetAllPoints(button)
        veil:EnableMouse(false)
        veil.stands = button
        stage = CreateFrame("Frame", nil, UIParent)
        gather()
        button:HookScript("OnShow", come)
        button:HookScript("OnHide", go)
    end

    -- Whether the frame is on its way out. It keeps the last picture of its unit until then.
    function P.Leaving() return away end

    function P.Veil() return veil end
    return P
end
