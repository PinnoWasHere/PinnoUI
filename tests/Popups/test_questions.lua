local stub = require("stub")
local Q = require("quests_world")
local R = require("reach")

-- The question box and the game's own popups grow out of the button that asked (PinnoUI/Popups/Questions.lua, Study 085), only while the
-- other windows wear PinnoUI's look and motion is on.

local function world(motion)
    stub.timeAnimations = true
    local DUI, ns = Q.load()
    DUI:Set("general", "motion", motion ~= false)
    Q.set(ns, "enabled", true)
    stub.RunTimers()
    return DUI, ns
end

-- The move of f that plays now, or nil.
local function moving(f)
    for _, g in ipairs({ f:GetAnimationGroups() }) do
        if g.grow and g:IsPlaying() then return g end
    end
end

local function ask(DUI)
    local b = CreateFrame("Button", nil, UIParent)
    b:SetSize(100, 24)
    b.__center = { 200, 150 }
    b:Show()
    -- The fake game lays nothing out: the box is made once, so its middle can be said.
    DUI.Widgets.Ask({ text = "First", yes = "Yes", no = "No" })
    DaylightUIAsk.__center = { 500, 300 }
    DUI.Widgets.Answer(false)
    Q.settle()
    local from
    for _, g in ipairs({ DaylightUIAsk:GetAnimationGroups() }) do
        if g.grow then g.grow.SetOrigin = function(_, _, x, y) from = { x, y } end end
    end
    local foci, clicked = GetMouseFoci, GetMouseButtonClicked
    GetMouseFoci = function() return { b } end
    GetMouseButtonClicked = function() return "LeftButton" end
    DUI.Widgets.Ask({ text = "Delete the profile?", yes = "Delete", no = "Keep" })
    GetMouseFoci, GetMouseButtonClicked = foci, clicked
    return DaylightUIAsk, from
end

T.test("questions: the box grows out of its button and goes back", function()
    local DUI, ns = world()
    local box, from = ask(DUI)
    local g = moving(box)
    T.truthy(g, "it grows")
    T.truthy(from[1] < 0 and from[2] < 0, "from the button, down and to the left")
    T.near(g.grow:GetScaleFrom(), ns.Style.MOVES.grow.from, 1e-6)
    DUI.Widgets.Answer(false)
    g = moving(box)
    T.truthy(g and g.grow:GetScaleTo() < 1, "it shrinks")
    R.noErrors()
end)

T.test("questions: motion off, or Daylight UI's own look, leaves the box alone", function()
    local DUI = world(false)
    T.falsy(moving(ask(DUI)), "motion off")
    local DUI2, ns2 = world()
    Q.set(ns2, "otherOn", false)
    T.falsy(moving(ask(DUI2)), "the other windows' look off")
    R.noErrors()
end)
