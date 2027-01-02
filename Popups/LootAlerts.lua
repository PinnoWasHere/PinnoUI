-- The game's "You received" alerts, an item's or money's, in the shared look: Daylight UI draws their box, and the words stand here beside the
-- icon's border, both lines from one side and about its middle. The game places them for art of its own, whose frame Daylight UI takes away.
-- With the other windows' look off (windows.otherOn) they stand where the game had them.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Shells = ns.Daylight, ns.Geometry, ns.Shells

-- From the icon to the words, whose border takes 3 of it; between the lines; the most a name may take, as in the game.
local GAP, BETWEEN, TALL = 15, 4, 33

local rest = setmetatable({}, { __mode = "k" })     -- text -> its height, side and points in the game's own place

local function keep(fs)
    if rest[fs] then return end
    local r = { height = fs:GetHeight(), side = fs:GetJustifyV() }
    for i = 1, fs:GetNumPoints() do r[i] = { fs:GetPoint(i) } end
    rest[fs] = r
end

local function putBack(fs)
    local r = rest[fs]
    if not r then return end
    rest[fs] = nil
    fs:ClearAllPoints()
    for _, p in ipairs(r) do fs:SetPoint(unpack(p, 1, 5)) end
    fs:SetHeight(r.height)
    fs:SetJustifyV(r.side)
end

-- Whether the box Daylight UI put on alert f wears PenUltimate UI's look.
local function ours(f)
    for _, c in ipairs({ f:GetChildren() }) do
        local s = Daylight.Shells.Of(c)
        if s and Shells.On(s) then return true end
    end
    return false
end

local function high(fs, most)
    local h = fs:GetStringHeight()
    return Geometry.Readable(h) and h > 0 and math.min(h, most) or most
end

local function place(fs, icon, y, h)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", icon, "RIGHT", GAP, y)
    fs:SetHeight(h)
    fs:SetJustifyV("TOP")
end

-- Alert f, just shown: icon, its picture, and the two lines beside it.
local function lay(f, icon, label, name)
    if not (icon and label and name) then return end
    if not ours(f) then
        putBack(label)
        putBack(name)
        return
    end
    keep(label)
    keep(name)
    icon:SetAlpha(1)
    local h1, h2 = high(label, TALL / 2), high(name, TALL)
    local top = (h1 + BETWEEN + h2) / 2
    place(label, icon, top, h1)
    place(name, icon, top - h1 - BETWEEN, h2)
end

ns.me.On("Login", function()
    if type(rawget(_G, "AlertFrame_ShowNewAlert")) ~= "function" then return end
    hooksecurefunc("AlertFrame_ShowNewAlert", function(f)
        if type(f) ~= "table" or f.queue == nil then return end
        local item, money = f.queue == rawget(_G, "LootAlertSystem"), f.queue == rawget(_G, "MoneyWonAlertSystem")
        if not (item or money) then return end

        -- Daylight UI dresses a new alert in this same call. The alert is still clear on its first frame.
        C_Timer.After(0, function()
            Daylight.Run(lay, f, item and f.lootItem and f.lootItem.Icon or f.Icon, f.Label, item and f.ItemName or f.Amount)
        end)
    end)
end)
