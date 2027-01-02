local stub = require("stub")
local Q = require("quests_world")
local R = require("reach")

-- The question box and the game's own popups grow out of the button that asked and go back as one piece (PenUltimateUI/Popups/Questions.lua and
-- Passage.Whole, Study 085), only while the other windows wear PenUltimate UI's look and motion is on.

local function world(motion, before)
    stub.timeAnimations = true
    local DUI, ns = Q.load({ before = before })
    DUI:Set("general", "motion", motion ~= false)
    Q.set(ns, "enabled", true)
    stub.RunTimers()
    return DUI, ns
end

-- s seconds pass, with everything that runs each frame.
local function step(s)
    stub.Advance(s)
    local running = {}
    for _, f in ipairs(stub.frames) do if f:GetScript("OnUpdate") and f:IsVisible() then running[#running + 1] = f end end
    for _, f in ipairs(running) do stub.RunOnUpdate(f, s) end
end

-- The same, and every timer ends: the fake game's wait for nothing.
local function pass(s)
    stub.RunTimers()
    step(s)
end

local function moving(ns, f) return select(2, ns.Passage.Share(f)) end

-- Runs fn as the click of a button in the bottom left.
local function click(fn)
    local b = CreateFrame("Button", nil, UIParent)
    b:SetSize(100, 24)
    b.__center = { 200, 150 }
    b:Show()
    local foci, clicked = GetMouseFoci, GetMouseButtonClicked
    GetMouseFoci = function() return { b } end
    GetMouseButtonClicked = function() return "LeftButton" end
    fn()
    GetMouseFoci, GetMouseButtonClicked = foci, clicked
    return b
end

local HIGH = 120        -- how far over the middle Daylight UI puts its box

local function ask(DUI)
    -- The fake game lays nothing out: the box is made once, so its middle can be said.
    DUI.Widgets.Ask({ text = "First", yes = "Yes", no = "No" })
    DaylightUIAsk.__center = { 500, 300 }
    DUI.Widgets.Answer(false)
    for _ = 1, 20 do pass(0.05) end
    click(function() DUI.Widgets.Ask({ text = "Delete the profile?", yes = "Delete", no = "Keep" }) end)
    return DaylightUIAsk
end

-- Every frame, texture and text under f.
local function everything(f, out)
    out = out or {}
    out[#out + 1] = f
    for _, r in ipairs({ f:GetRegions() }) do out[#out + 1] = r end
    for _, c in ipairs({ f:GetChildren() }) do everything(c, out) end
    return out
end

-- Nothing under f grows by an animation of the client's, which would stretch each piece by itself, and all of it shows at f's own share.
local function onePiece(ns, f, base, what)
    local share = ns.Passage.Share(f)
    T.near(f:GetScale(), base * share, 1e-6, what .. ": the frame's own scale")
    for _, r in ipairs(everything(f)) do
        for _, g in ipairs({ r:GetAnimationGroups() }) do
            for _, a in ipairs(g:IsPlaying() and { g:GetAnimations() } or {}) do
                T.falsy(a:GetObjectType() == "Scale", what .. ": a piece stretched by itself")
            end
        end
        T.falsy(r ~= f and r.IsIgnoringParentScale and r:IsIgnoringParentScale(), what .. ": a piece that does not follow")
    end
    return share
end

T.test("questions: the box grows out of its button as one piece and goes back", function()
    local DUI, ns = world()
    local box = ask(DUI)
    T.truthy(moving(ns, box), "it grows")
    local _, _, _, x, y = box:GetPoint(1)
    T.truthy(x < 0 and y < HIGH, "from the button, down and to the left")
    local px, shares = ns.Geometry.Px(box, 1), {}
    for _ = 1, 40 do
        if not moving(ns, box) then break end
        shares[#shares + 1] = onePiece(ns, box, 1, "growing")
        T.near(ns.Geometry.Px(box, 1), px, 1e-9, "a border drawn on the way has its size at rest")
        pass(0.02)
    end
    T.near(shares[1], ns.Style.MOVES.grow.from, 1e-6)
    T.truthy(#shares > 5 and shares[4] > shares[2], "in steps")
    T.eq(box:GetScale(), 1, "whole at the end")
    T.near(select(4, box:GetPoint(1)), 0, 1e-6, "in its place")
    T.near(select(5, box:GetPoint(1)), HIGH, 1e-6)

    DUI.Widgets.Answer(false)
    pass(0.1)
    T.truthy(onePiece(ns, box, 1, "shrinking") < 1, "it shrinks")
    for _ = 1, 20 do pass(0.05) end
    T.falsy(box:IsShown())
    T.eq(box:GetScale(), 1, "whole for the next time")
    T.near(select(4, box:GetPoint(1)), 0, 1e-6)
    R.noErrors()
end)

T.test("questions: motion off, Daylight UI's own look or a window motion of the player's leaves the box alone", function()
    local DUI, ns = world(false)
    T.falsy(moving(ns, ask(DUI)), "motion off")
    DUI, ns = world()
    Q.set(ns, "otherOn", false)
    T.falsy(moving(ns, ask(DUI)), "the other windows' look off")
    DUI, ns = world()
    DUI.Motion.AddWindowMotion("test", { label = "Test", open = function(m, t) m:Alpha(t) end, owner = "test" })
    DUI:Set("general", "windowMotion", "test")
    T.falsy(moving(ns, ask(DUI)), "a motion of the player's")
    R.noErrors()
end)

-- A popup as the game builds one, with Daylight UI's box round it.
local function popup(DUI)
    local f = CreateFrame("Frame", "StaticPopup1", UIParent)
    f:SetSize(420, 80)
    f:SetPoint("TOP", UIParent, "TOP", 0, -135)
    f.GetRect = function() return 300, 500, 420, 80 end
    f.__center = { 510, 540 }
    local function inside(r, x, y, w, h)
        r.GetRect = function() return 300 + x, 500 + y, w, h end
        return r
    end
    f.Text = inside(f:CreateFontString(nil, "ARTWORK", "GameFontHighlight"), 100, 45, 220, 16)
    f.Text:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
    f.AlertIcon = inside(f:CreateTexture(nil, "ARTWORK"), 20, 20, 36, 36)
    f.AlertIcon:SetTexture("alert")
    f.ButtonContainer = CreateFrame("Frame", nil, f)
    for i, words in ipairs({ "Yes", "No" }) do
        local b = inside(CreateFrame("Button", nil, f.ButtonContainer), 60 + 130 * i, 12, 120, 22)
        b:SetText(words)
        f.ButtonContainer["Button" .. i] = b
    end
    DUI.API.Skin(f, { window = true })
    f:Hide()
    return f
end

T.test("questions: a popup of the game's grows as one piece, and all it showed goes back together", function()
    local f
    local DUI, ns = world(true, function()
        _G.StaticPopup_Show = function() f:Show() return f end
        _G.StaticPopup_FindVisible = function() return f and f:IsShown() and f or nil end
    end)
    f = popup(DUI)
    stub.RunTimers()
    f.Text:SetText("Do you want to destroy Fish Oil?")
    click(function() _G.StaticPopup_Show("DELETE_ITEM") end)
    T.truthy(moving(ns, f), "it grows")
    for _ = 1, 4 do
        onePiece(ns, f, 1, "growing")
        pass(0.03)
    end
    for _ = 1, 20 do pass(0.05) end
    T.eq(f:GetScale(), 1)
    T.near(select(5, f:GetPoint(1)), -135, 1e-6, "where the game put it")

    f:Hide()
    local before = { UIParent:GetChildren() }
    DUI.Motion.Ghost(f, function() end)
    local copy
    for _, c in ipairs({ UIParent:GetChildren() }) do if c:IsShown() and moving(ns, c) then copy = c end end
    T.truthy(copy, "a copy goes in its place")
    T.eq(#{ UIParent:GetChildren() }, #before, "and Daylight UI's empty box does not come")
    local said = {}
    for _, r in ipairs(everything(copy)) do
        if (r:GetObjectType() == "FontString" or r:GetObjectType() == "Button") and r:IsVisible() and r:GetText() then said[r:GetText()] = true end
        if r:GetObjectType() == "Texture" and r:GetTexture() == "alert" then said.icon = r:IsVisible() end
    end
    T.truthy(said["Do you want to destroy Fish Oil?"] and said.Yes and said.No and said.icon, "with its words, buttons and icon")
    step(0.05)
    T.truthy(onePiece(ns, copy, 1, "closing") < 1, "it shrinks")
    for _ = 1, 20 do pass(0.05) end
    T.falsy(copy:IsShown())
    _G.StaticPopup_Show, _G.StaticPopup_FindVisible, _G.StaticPopup1 = nil, nil, nil
    R.noErrors()
end)
