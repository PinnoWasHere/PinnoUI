local stub = require("stub")
local R = require("reach")
local BW = require("bookworld")
local L = require("parts_lists")

-- The words of Daylight UI's windows, written in a fight and dressed after it.

local function book()
    local world = BW.world({})
    local DUI, ns = R.load(function()
        world()
        DaylightUIDB = { profileData = { ["DPS/Tank"] = { modules = { Book = { enabled = true } } } } }
    end)
    L.ns = ns
    R.set(ns, "enabled", true)
    BW.Open(BW.SPELLBOOK)
    L.frame(30)
    return ns, stub.book.Window.frame, DUI
end

local function face(fs) return (fs:GetFont()) end

local function fightEnds()
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    L.frame(5)
end

T.test("window text: a nameplate's text forbidden after the fight it was made in stops no other text", function()
    local ns, f, DUI = book()
    local windowFont = ns.Media.WindowFile("body")
    stub.combat = true
    local plates, words = {}, {}
    for i = 1, 12 do
        plates[i] = DUI.Style.Text(CreateFrame("Frame", nil, UIParent), 12)
        words[i] = DUI.Style.Text(f, 12)
    end
    T.truthy(face(words[1]) ~= windowFont, "fixture: a text made in a fight waits for its end")
    for _, fs in ipairs(plates) do rawset(fs, "__forbidden", true) end
    fightEnds()
    R.noErrors()
    for i, fs in ipairs(words) do T.eq(face(fs), windowFont, "the window's text " .. i) end
end)

T.test("window text: a text in a frame the client keeps from addons is in no window", function()
    local ns, _, DUI = book()
    local plate = CreateFrame("Frame", nil, UIParent)
    stub.combat = true
    local fs = DUI.Style.Text(CreateFrame("Frame", nil, plate), 12)
    rawset(plate, "__forbidden", true)
    local own = face(fs)
    fightEnds()
    R.noErrors()
    T.eq(face(fs), own, "Daylight UI's font stays")
    T.eq(ns.Windows.Scope(plate), nil, "nor is the frame itself in one")
    R.noErrors()
end)

T.test("window text: a page of the game's leaves a part the client keeps from addons, and clears the rest", function()
    local ns = book()
    local f = CreateFrame("Frame", nil, UIParent)
    local kept, a, b = f:CreateTexture(), f:CreateTexture(), f:CreateTexture()
    rawset(kept, "__forbidden", true)
    local page = ns.GamePage.New()
    page.Blank(kept)
    page.Fade(kept)
    page.Clear(f)
    T.eq(a:GetAlpha() + b:GetAlpha(), 0, "the rest is out of sight")
    page.Back()
    T.eq(a:GetAlpha() + b:GetAlpha(), 2, "and back")
    R.noErrors()
end)
