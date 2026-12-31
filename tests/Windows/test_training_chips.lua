local stub = require("stub")
local R = require("reach")
local BW = require("bookworld")
local L = require("parts_lists")

-- The Training page's chips in the comic look: wider than Daylight UI's, and laid in their row again by it.

local function spell(id, name, level, cost, status)
    return { id = id, name = name, subText = "Rank 1", level = level, cost = cost, baseCost = cost, status = status,
        icon = 135808, quest = false, isItem = false }
end

local function load()
    local list = { spell(101, "Rend", 10, 600, "available"), spell(103, "Heroic Strike", 16, 1800, "nextLevel"),
        spell(104, "Cleave", 20, 2000, "notLevel") }
    local world = BW.world({})
    local _, ns = R.load(function()
        world()
        DaylightUIDB = { profileData = { ["DPS/Tank"] = { modules = { Book = { enabled = true } } } } }
        _G.WT_API = { version = 1, IsReady = function() return true end, GetSpells = function() return list end,
            GetSource = function() return { kind = "trainer", cost = 0 } end, RegisterCallback = function() end }
    end)
    L.ns = ns
    R.set(ns, "enabled", true)
    return ns
end

T.test("training chips: they stand beside each other at the look's width, and the page rests after", function()
    local ns = load()
    BW.Open(BW.SPELLBOOK)
    L.frame(30)
    local Training, f = stub.book.Training, stub.book.Window.frame
    local laid, soon = 0, Training.Soon
    Training.Soon = function(...) laid = laid + 1 return soon(...) end
    for _, b in ipairs(f.tabs) do if b.id == "training" then b:Click() end end
    L.frame(30)
    T.eq(laid, 1, "laid again once")
    local x
    for _, c in ipairs(f.pages.training.chips) do
        if c:IsShown() then
            local at = select(4, c:GetPoint(1))
            if x then T.near(at, x, 1e-6, "beside the one before it") end
            x = at + c:GetWidth() + DaylightUI.Widgets.CHIP_GAP
        end
    end
    T.truthy(x, "fixture: chips")
    L.frame(30)
    T.eq(laid, 1, "and not again")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)
