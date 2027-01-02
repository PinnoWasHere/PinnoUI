local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local QW = require("questworld")

-- The world map for its review tests: laid out as the game lays it, with Daylight UI's Skins and
-- Quests and PenUltimateUI, and the checks they share.

local M = {}

-- The quest world with the map laid out as the game lays it (Blizzard_WorldMap.xml, as Daylight
-- UI's test_skins mapWithTop builds it), Daylight UI's Skins and Quests, and PenUltimate UI.
function M.load(opts)
    opts = opts or {}
    local world = QW.world({ quests = Q.QUESTS, zone = "Elwynn Forest", map = true })
    local DUI, ns = stub.LoadPlugin({ module = true, quests = opts.quests ~= false, skins = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        world()
        local f = WorldMapFrame
        f.QuestLog = QuestMapFrame
        local border = CreateFrame("Frame", nil, f)
        f.BorderFrame = border
        border.CloseButton = CreateFrame("Button", nil, border)
        border.TitleContainer = CreateFrame("Frame", nil, border)
        border.TitleContainer.TitleText = border.TitleContainer:CreateFontString()
        border.MaximizeMinimizeFrame = CreateFrame("Frame", nil, border)
        border.MaximizeMinimizeFrame.MinimizeButton = CreateFrame("Button", nil, border.MaximizeMinimizeFrame)
        border.MaximizeMinimizeFrame.MaximizeButton = CreateFrame("Button", nil, border.MaximizeMinimizeFrame)
        f.SidePanelToggle = CreateFrame("Frame", nil, f)
        f.SidePanelToggle.OpenButton = CreateFrame("Button", nil, f.SidePanelToggle)
        f.SidePanelToggle.CloseButton = CreateFrame("Button", nil, f.SidePanelToggle)
        _G.WorldMapConstants = { NAVBAR_X_OFFSET = -50 }
        f.minimizedWidth, f.minimizedHeight, f.questLogWidth = 702, 534, 333
        f:SetSize(702 + 333, 534)
        local spacer = CreateFrame("Frame", nil, f)
        f.TitleCanvasSpacerFrame = spacer
        spacer:SetPoint("TOPLEFT", f, "TOPLEFT", 2, 0)
        spacer:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -3 - 333, -67)
        f.ScrollContainer:SetPoint("TOPLEFT", spacer, "BOTTOMLEFT", 0, 0)
        f.NavBar = CreateFrame("Frame", nil, f)
        f.NavBar:SetPoint("TOPLEFT", spacer, "TOPLEFT", 64, -25)
        f.NavBar:SetPoint("BOTTOMRIGHT", spacer, "BOTTOMRIGHT", -50, 9)
        f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -60)
        _G.UpdateUIPanelPositions = function() end
        QuestMapFrame:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -30)
    end })
    stub.RunTimers()
    return DUI, ns, stub.quests
end

function M.open(qns)
    if qns then return Q.open(qns) end
    QW.ShowLog(true)
    Q.settle()
end

function M.shellOf(DUI) return DUI.Style.GetShell(WorldMapFrame) end
function M.topLine() return stub.skins.Kit.TopLineOf(WorldMapFrame) end
function M.skins() return DaylightUI:GetModule("Skins").db end

-- The map wearing the shared look; hole: the quest log's area left free.
function M.dressedAs(DUI, ns, what, hole)
    T.eq(M.shellOf(DUI):IsShown(), false, what .. ": Daylight UI's shell hidden")
    local b = ns.Windows.Body(WorldMapFrame)
    T.truthy(b and b:IsShown(), what .. ": PenUltimate UI's body")
    local v = Q.values(ns, nil)
    local well = b.housing.well and R.vc(b.housing.well) or { 0, 0, 0, 0 }
    if hole then
        T.near(well[4], 0, 1e-6, what .. ": the well left out round the hole")
        T.truthy(b.back.main:IsShown(), what .. ": the background round the hole")
    else
        T.near(well[4], v.body.alpha, 1e-6, what .. ": the well whole")
        T.falsy(b.back and b.back.main:IsShown(), what .. ": no hole pieces")
    end
    T.near(R.vc(M.topLine())[4], v.topLine.alpha, 1e-6, what .. ": the top line at the shared look's opacity")
    return b
end

function M.native(DUI, ns, what)
    T.eq(M.shellOf(DUI):IsShown(), true, what .. ": Daylight UI's shell")
    local b = ns.Windows.Body(WorldMapFrame)
    T.truthy(b == nil or not b:IsShown(), what .. ": no PenUltimate UI body")
end

-- The body's housing painted at the map's size now.
function M.fits(ns, what)
    local b = ns.Windows.Body(WorldMapFrame)
    local w, h = ns.Geometry.SizePx(WorldMapFrame)
    T.near(b.housing.lastW, w, 1e-6, what .. ": the body's width")
    T.near(b.housing.lastH, h, 1e-6, what .. ": the body's height")
end

-- Counts the map body's paints (Render.HousingPaint on its housing).
function M.countPaints(ns)
    local c = { n = 0 }
    local orig = ns.Render.HousingPaint
    ns.Render.HousingPaint = function(h, ...)
        local b = ns.Windows.Body(WorldMapFrame)
        if b and h == b.housing then c.n = c.n + 1 end
        return orig(h, ...)
    end
    return c
end

-- Counts the timers PenUltimate UI's Windows.lua asks for.
function M.countTimers()
    local c = { n = 0 }
    local after = C_Timer.After
    C_Timer.After = function(d, fn)
        local info = debug.getinfo(fn, "S")
        if info and info.source:find("Windows/Windows.lua", 1, true) then c.n = c.n + 1 end
        return after(d, fn)
    end
    c.stop = function() C_Timer.After = after end
    return c
end

-- Each PenUltimate UI script on a frame inside the map (Daylight UI's test_mapopen rule), every script
-- the fake game lists (stub.INSIDE_SCRIPTS).
function M.oursInside()
    local out = {}
    for _, s in ipairs(stub.AddonScriptsInside(WorldMapFrame)) do
        if s:find("PenUltimateUI", 1, true) then out[#out + 1] = s end
    end
    return out
end

function M.pad(on)
    if on then
        _G.GamepadMode = { FrameControlsManager = { FrameShown = function() end, FrameHidden = function() end } }
        _G.InputUtil = { IsGamepadUIEnabled = function() return true end }
    else
        _G.GamepadMode, _G.InputUtil = nil, nil
    end
end

-- Journal f of the quest module qns stands where controller mode puts it: inside the map up to
-- Daylight UI 3.4, beside it from 3.5, where Journal.Inside is gone.
function M.padSpot(qns, f)
    if qns.Journal.Inside then
        T.eq(f:GetParent(), QuestMapFrame, "fixture: the journal inside the map")
    else
        T.truthy(f:GetParent() ~= QuestMapFrame, "fixture: the journal beside the map")
    end
end

return M
