-- The Data bar page's Settings Preview (docs/tasks/databar-page.yaml): Daylight UI's data bar at the player's settings with sample texts
-- (Daylight.DataBar.DrawSample), in the look the live bar has (Shells.PaintSample), with PenUltimate UI's line (DataBar.PaintSample). Exact by D17:
-- tests/Parity/test_parity_databar.lua.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, WPv = ns.Daylight, ns.Geometry, ns.WorkspacePreview

local DP = {}
ns.WorkspaceDataBarPreview = DP

-- The bar has the screen's scale: Daylight UI scales it by no setting.
local stage = WPv.NewStage({}, true)
local bar = {}

-- What the preview is made of: { body, line, own, tab, zones }.
function DP.Bar() return bar end

-- The bar's texts can come from other addons, and its line keeps on the screen, so each layout of the live bar draws the open preview again.
WPv.WhileOpen(function() ns.DataBar.OnDraw(function() WPv.LookChanged(stage) end) end, function() ns.DataBar.OnDraw(nil) end)

-- The dividers between strip z's texts, high the bar's height.
local function divide(z, high)
    for i, t in ipairs(z.seps) do
        t:SetShown(i < z.count)
        if i < z.count then
            t:ClearAllPoints()
            t:SetPoint("CENTER", z, "LEFT", z.slots[i].ends, 0)
            t:SetSize(Geometry.Px(z, 1), math.max(1, math.floor(high * 0.55 + 0.5)))
        end
    end
end

local function lay()
    local token = WPv.OwnClass()
    local s, shell = Daylight.DataBar.DrawSample(bar, stage.frame, token, ns.DataBarLook.Picked() and ns.DataBarLook.TextColor() or nil)
    if not s then return false end
    ns.DataBarLook.Sample(bar, s, token, shell)
    for _, z in ipairs(bar.zones) do
        for i, slot in ipairs(z.slots) do slot:SetShown(i <= z.count) end
        if z.count > 0 then ns.Minimap.SpreadSample(z.slots, z.count, z, z.least, z.wide, s.high) end
        divide(z, s.high)
    end
    ns.DataBarLook.Dressed(bar)
    Daylight.Privately(stage.frame, token, function() ns.DataBar.PaintSample(bar, s, ns.Shells.PaintSample(shell, bar.line, bar.tab.fill)) end)
    local px = Geometry.Px(bar.body, 1)
    return math.floor(s.wide / px + 0.5), math.floor(s.high / px + 0.5)
end

-- What a click on each part opens (WorkspaceReveal.lua). ZONES: the cards of the three strips of texts, in their order.
local ZONES = { "Left side", "Middle", "Right side" }
local part = ns.WorkspaceReveal.Part

local function slots(i, region)
    return function(add)
        local z = bar.zones and bar.zones[i]
        for k = 1, z and z.count or 0 do region(add, z.slots[k]) end
    end
end

DP.PARTS = {
    part("databar", "comic", "Strip", function(add)
        add(bar.body)
        add(bar.tab)
    end),
    part("databar", "line", "Line", function(add) add(bar.line) end),
}
for i, card in ipairs(ZONES) do
    DP.PARTS[#DP.PARTS + 1] = part("databar", "slots", card, slots(i, function(add, slot) add(slot) end))
    DP.PARTS[#DP.PARTS + 1] = part("databar", "comic", "Icons", slots(i, function(add, slot) add(slot.icon) end))
end

function DP.Draw(frame)
    if Daylight.DataBar.Available() then stage.Draw(frame, lay) end
end
