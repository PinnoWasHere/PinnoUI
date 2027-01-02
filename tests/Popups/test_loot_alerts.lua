local stub = require("stub")
local Q = require("quests_world")
local R = require("reach")

-- The game's "You received" alerts (PenUltimateUI/Popups/LootAlerts.lua): both lines start at one distance from the icon, about its middle.

local LOOT, MONEY = {}, {}

local function text(f, h, ...)
    local fs = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fs:SetPoint(...)
    fs:SetHeight(h)
    fs.SetJustifyV = function(self, side) self.side = side end
    fs.GetJustifyV = function(self) return self.side end
    fs:SetJustifyV("MIDDLE")
    fs.GetStringHeight = function(self) return self.lines or 12 end
    return fs
end

-- An alert as the game lays it (AlertFrameSystems.xml), with Daylight UI's box on it.
local function alert(DUI, queue)
    local f = CreateFrame("Button", nil, UIParent)
    f.queue = queue
    if queue == LOOT then
        f.lootItem = CreateFrame("Button", nil, f)
        f.lootItem.Icon = f.lootItem:CreateTexture()
        f.Label = text(f, 16, "TOPLEFT", f.lootItem.Icon, "TOPRIGHT", 7, 5)
        f.ItemName = text(f, 33, "TOPLEFT", f.lootItem, "TOPRIGHT", 10, -19)
    else
        f.Icon = f:CreateTexture()
        f.Icon:SetAlpha(0)          -- as Daylight UI leaves it
        f.IconBorder = f:CreateTexture()
        f.Label = text(f, 16, "TOPLEFT", f.IconBorder, "TOPRIGHT", 7, -1)
        f.Amount = text(f, 16, "BOTTOMLEFT", f.IconBorder, "BOTTOMRIGHT", 10, 7)
    end
    local box = CreateFrame("Frame", nil, f)
    DUI.API.Skin(box, { window = true })
    return f
end

local function world()
    _G.LootAlertSystem, _G.MoneyWonAlertSystem = LOOT, MONEY
    _G.AlertFrame_ShowNewAlert = function(f) f:Show() end
    local DUI, ns = Q.load()
    Q.set(ns, "enabled", true)
    stub.RunTimers()
    return DUI, ns
end

local function show(f)
    AlertFrame_ShowNewAlert(f)
    stub.RunTimers()
end

local function away()
    _G.LootAlertSystem, _G.MoneyWonAlertSystem, _G.AlertFrame_ShowNewAlert = nil, nil, nil
end

-- Both lines of an alert beside its icon: x from the icon, the space over the first and under the last, and the one between.
local function lines(icon, a, b)
    local p, on, side, x, y = a:GetPoint(1)
    local p2, on2, side2, x2, y2 = b:GetPoint(1)
    T.eq(p .. side .. p2 .. side2, "TOPLEFTRIGHTTOPLEFTRIGHT")
    T.truthy(on == icon and on2 == icon, "both beside the icon")
    return x, x2, y, -(y2 - b:GetHeight()), y - a:GetHeight() - y2
end

T.test("loot alerts: both lines start clear of the icon, in line and about its middle", function()
    local DUI = world()
    for _, queue in ipairs({ LOOT, MONEY }) do
        local f = alert(DUI, queue)
        local icon, name = queue == LOOT and f.lootItem.Icon or f.Icon, f.ItemName or f.Amount
        for _, tall in ipairs({ 13, 26 }) do
            name.lines = tall
            show(f)
            local x, x2, over, under, between = lines(icon, f.Label, name)
            T.truthy(x >= 13, "clear of the icon's border: " .. x)
            T.eq(x, x2, "one side")
            T.near(over, under, 1e-6, "about the icon's middle")
            T.truthy(between >= 2, "apart")
            T.eq(icon:GetAlpha(), 1, "its icon shows")
        end
    end
    away()
    R.noErrors()
end)

T.test("loot alerts: with the other windows' look off the words stand where the game puts them", function()
    local DUI, ns = world()
    local f = alert(DUI, LOOT)
    show(f)
    Q.set(ns, "otherOn", false)
    stub.RunTimers()
    show(f)
    local p, on, side, x, y = f.ItemName:GetPoint(1)
    T.truthy(p == "TOPLEFT" and on == f.lootItem and side == "TOPRIGHT" and x == 10 and y == -19)
    T.eq(f.ItemName:GetHeight(), 33)
    T.eq(f.ItemName:GetJustifyV(), "MIDDLE")
    away()
    R.noErrors()
end)
