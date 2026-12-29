local stub = require("stub")
local W = require("target_world")
local mob, load = W.mob, W.load

-- How frames come and go (Passage.lua): the target's fades in with its button, and its picture fades out after the game hid it.

local function veil(I)
    for _, p in ipairs(I.Parts()) do if p.Leaving then return p.Veil(), p end end
end

local function pass(seconds)
    stub.Advance(seconds)
    stub.RunTimers()
end

local function target()
    stub.timeAnimations = true
    local _, ns = load({ target = mob() })
    local I = ns.Player.Target
    I.Frame().frame:Hide()
    pass(1)
    return I, ns
end

T.test("passage: what the target's button draws fades in with it", function()
    local I = target()
    local f = I.Frame()
    local v = veil(I)
    f.frame:Show()
    T.truthy(f.health:IsVisible())
    T.truthy(stub.AnimatedAlpha(v) < 0.1, "nothing at once: " .. stub.AnimatedAlpha(v))
    pass(1)
    T.eq(stub.AnimatedAlpha(v), 1)
    stub.timeAnimations = nil
end)

T.test("passage: a hidden button's picture stays, fades out and goes back, each layer on its level", function()
    local I = target()
    local f = I.Frame()
    f.frame:Show()
    pass(1)
    local v, P = veil(I)
    local level, rail = f.health:GetFrameLevel(), f.rail and f.rail.frame and f.rail.frame:GetFrameLevel()
    f.frame:Hide()
    T.truthy(f.health:IsVisible() and P.Leaving(), "still seen after the game hid the button")
    T.eq(f.health:GetFrameLevel(), level)
    pass(1)
    T.falsy(f.health:IsVisible() or P.Leaving())
    T.eq(v:GetParent(), f.frame)
    f.frame:Show()
    T.truthy(f.health:IsVisible())
    T.eq(f.health:GetFrameLevel(), level)
    if rail then T.eq(f.rail.frame:GetFrameLevel(), rail) end
    stub.timeAnimations = nil
end)

T.test("passage: a target back before the old one is gone takes the frame over", function()
    local I = target()
    local f = I.Frame()
    f.frame:Show()
    pass(1)
    f.frame:Hide()
    f.frame:Show()
    local v, P = veil(I)
    T.falsy(P.Leaving())
    T.eq(v:GetParent(), f.frame)
    pass(1)
    T.truthy(f.health:IsVisible())
    stub.timeAnimations = nil
end)

T.test("passage: a plain frame fades both ways and is hidden only at the end", function()
    local _, ns = target()
    local Passage = ns.Passage
    local f = CreateFrame("Frame", nil, UIParent)
    f:Hide()
    Passage.Frame(f, true)
    T.truthy(f:IsShown() and stub.AnimatedAlpha(f) < 0.1)
    pass(1)
    Passage.Frame(f, false)
    T.truthy(f:IsShown(), "still fading")
    T.falsy(Passage.Shown(f), "and counted as gone")
    Passage.Frame(f, true)
    pass(1)
    T.truthy(f:IsShown(), "called back in time")
    Passage.Frame(f, false)
    pass(1)
    T.falsy(f:IsShown())
    stub.timeAnimations = nil
end)
