local stub = require("stub")
-- The damage meter in the comic look: its sizes, its title on the tag, and rows that ease in and out.
local W = require("meter_world")
local load = W.load

local ROWS = {}
for i = 1, 4 do ROWS[i] = { name = "Player" .. i, class = "MAGE", amount = 100 - i, perSec = 1, rank = i } end

T.test("comic meter: its rows are tall enough for the dots, its title is dark on the tag with no outline", function()
    stub.measure = stub.PixelMeasure()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    T.eq(inst.store.rowHeight .. "/" .. inst.store.textSize .. "/" .. inst.store.titleSize, "26/16/19")
    T.eq(ns.Meter.DEFAULTS.w .. "x" .. ns.Meter.DEFAULTS.h, ns.Geometry.ScreenPx(400) .. "x" .. ns.Geometry.ScreenPx(275), "the screen's share")
    local p = inst.p
    T.truthy(p.tag.cell.fill:IsShown(), "the tag")
    T.eq((select(3, p.title:GetFont())), "", "the title")
    T.truthy((select(3, p.rows[1].name:GetFont())):find("OUTLINE"), "the rows keep theirs")
end)

T.test("comic meter: a row fades out before it hides, and one that comes back in time stays", function()
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    stub.RunTimers()
    local r = ns.Meter.Instance("main").p.rows[2]
    T.truthy(r.bar:IsShown())
    fx.rows = { ROWS[1] }
    ns.Meter.Refresh()
    T.truthy(r.bar:IsShown() and r.leaving, "on its way out")
    fx.rows = ROWS
    ns.Meter.Refresh()
    stub.RunTimers()
    T.truthy(r.bar:IsShown() and not r.leaving, "back before it went")
    fx.rows = { ROWS[1] }
    ns.Meter.Refresh()
    stub.RunTimers()
    T.falsy(r.bar:IsShown(), "gone")
end)

T.test("comic title tag: it grows with its text, then the text is set smaller at the window's edge, and whole again", function()
    stub.measure = stub.PixelMeasure()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    local p = ns.Meter.Instance("main").p
    local function size() return (select(2, p.title:GetFont())) end
    local whole = size()
    ns.Panel.SetTitle(p, "Hit")
    stub.RunTimers()
    local short = p.tag.to
    ns.Panel.SetTitle(p, "Hillsbrad Footman")
    stub.RunTimers()
    T.truthy(p.tag.to > short, "wider for a longer name: " .. short .. " to " .. p.tag.to)
    T.eq(size(), whole, "at its own size while it fits")
    ns.Panel.SetTitle(p, ("Hillsbrad Footman "):rep(3))
    stub.RunTimers()
    T.truthy(size() < whole, "smaller when it would pass the window")
    T.truthy(p.tag.to <= p.w - 2 * p.edge, "inside the window: " .. p.tag.to .. " of " .. p.w)
    ns.Panel.SetTitle(p, "Hit")
    stub.RunTimers()
    T.eq(size(), whole, "its own size again")
end)

T.test("comic title tag: the fill stops under the middle of its line, so no color shows past it", function()
    local ns = load({ rows = ROWS })
    local q = ns.Construct.Grow({ { 100, 0 }, { 90, 30 }, { 0, 34 }, { 0, 0 }, open = 3 }, -2)
    T.truthy(q[1][1] < 100 and q[2][2] < 30 and q[3][2] < 34, "in from the sides with a line")
    T.eq(q[4][1] .. "," .. q[4][2], "0,0", "flush on the sides without one")
end)

T.test("comic meter: its title bar lies under the fight's name and the close button", function()
    local ns = load({ rows = ROWS })
    ns.Links.SetGlobal("bar.source", "custom")
    ns.Palette.Sync()
    ns.Meter.Apply()
    local p = ns.Meter.Instance("main").p
    local strip = p.titleStrip
    T.truthy(strip and strip:IsShown(), "a title bar")
    for _, b in ipairs({ p.fightButton, p.close, p.ink }) do
        T.truthy(strip:GetParent():GetFrameLevel() < b:GetFrameLevel(), "under it")
    end
end)
