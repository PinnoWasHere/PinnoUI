local stub = require("stub")
local R = require("reach")
local BW = require("bagworld")
local L = require("parts_lists")
require("former_look").Use()

local Rec = require("bag_recorder")

-- What the bag fight tests share (Windows/test_parts_bags_fight.lua and test_parts_bags_fight_more.lua): the world, a whole recorded
-- fight, and what a slot and a row must show.

local VIEWS = { "grid", "categories", "list" }
local SIDES = { "top", "bottom", "left", "right" }

-- The world with its slots protected, or (open) plain, as Daylight UI also allows for (Window.lua
-- 1353-1365): it lays plain ones out in a fight too.
local function load(view, open, version)
    Rec.Remove()
    Rec.Install()
    local world = BW.world(open)
    local DUI, ns = R.load(function()
        world()
        Rec.World()
    end, { bags = true, version = version })
    L.ns = ns
    DaylightUI:Set("Bags", "view", view or "categories")
    DaylightUI:Set("Bags", "bank.view", view or "categories")
    DaylightUI:Set("Bags", "viewer.view", view or "categories")
    stub.RunTimers()
    return DUI, ns
end

local function test(name, fn)
    T.test("parts bags fight: " .. name, function()
        local ok, err = pcall(fn)
        Rec.Remove()
        if not ok then error(err, 0) end
    end)
end

-- A whole fight, recorded from before its first event to after its last one and the frames that follow.
local function fight(during)
    stub.secure = true
    Rec.Start()
    local ok, err = pcall(function()
        stub.EnterCombat()
        stub.RunTimers()
        during()
        stub.LeaveCombat()
        L.frame(5)
    end)
    local calls = Rec.Stop()
    stub.secure = false
    T.truthy(ok, tostring(err))
    T.eq(table.concat(Rec.Bad(calls), "\n"), "", "PenUltimate UI on a slot in a fight")
    T.eq(stub.lockErrors, 0, "nothing blocked: " .. tostring(next(stub.lockSites)))
    R.noErrors()
    return calls
end

local function slotAt(bag, slot)
    for _, s in ipairs(DaylightUIBag.set.Slots()) do
        if s.bag == bag and s.button:GetID() == slot then return s.button end
    end
end

local function item(q, id) return { iconFileID = id, stackCount = 1, quality = q, hyperlink = "|Hitem:" .. id .. "|h", itemID = id } end

local function dressed(ns, b, what)
    local rec = ns.Windows.BagSlot(b)
    T.truthy(rec and rec.well:IsShown(), what .. ": housing")
    T.eq(rec.shell:IsShown(), false, what .. ": Daylight UI's ring hidden")
    return rec
end

local function edgesAt(rec, b, px, what)
    T.near(-select(5, rec.edges.top:GetPoint(2)), L.px(b, px), 1e-6, what)
end

-- Notes what a list row's wash is filled with from now on: { file } or { r, g, b, a }.
local fills = setmetatable({}, { __mode = "k" })

local function watchFill(hi)
    fills[hi] = { hi:GetTexture() }
    hooksecurefunc(hi, "SetTexture", function(_, file) fills[hi] = { file } end)
    hooksecurefunc(hi, "SetColorTexture", function(_, ...) fills[hi] = { ... } end)
    return hi
end

local function tinted(hi, rgb, a, what)
    T.eq(#fills[hi], 4, what .. ": a color")
    R.near(fills[hi], rgb, what)
    T.near(fills[hi][4], a, 1e-6, what .. ": opacity")
end

local WHITE = "Interface\\Buttons\\WHITE8X8"

local function plainFill(hi, what)
    T.eq(#fills[hi], 1, what .. ": a file")
    T.eq(fills[hi][1], WHITE, what .. ": Daylight UI's")
    T.eq(table.concat(R.vc(hi), " "), "1 1 1 1", what .. ": its vertex color")
end

local function enter(b) b:GetScript("OnEnter")(b) end
local function leave(b) b:GetScript("OnLeave")(b) end

return { VIEWS = VIEWS, SIDES = SIDES, load = load, test = test, fight = fight, slotAt = slotAt, item = item, dressed = dressed, edgesAt = edgesAt, watchFill = watchFill, tinted = tinted, plainFill = plainFill, enter = enter, leave = leave }
