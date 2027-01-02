local stub = require("stub")
local R = require("reach")
local L = require("parts_lists")

-- The insides of the windows the audit of 2026-12-24 named (docs/tasks/windows-insides.yaml), as Daylight UI opens them in its own fake
-- games: mail, the group finder, Legacy, inspect, the auction house and the meter's breakdown.

local function on(ns)
    L.ns = ns
    stub.RunTimers()
    R.set(ns, "enabled", true)
end

local function sections(ns, stack, what)
    local list = L.sections(stack)
    T.truthy(#list > 0, "fixture: " .. what .. " has headings")
    for _, p in ipairs(list) do L.section(ns, p, what) end
end

local function lineOf(ns, line, what)
    T.eq(line:IsShown(), false, what .. ": Daylight UI's hidden")
    local t = ns.Windows.Overlay(line) or ns.Windows.StandIn(line)
    T.truthy(t and t:IsShown(), what .. ": PenUltimate UI's")
end

local function barOf(ns, b, own, what)
    T.eq(b.track:IsShown(), false, what .. ": Daylight UI's track hidden")
    T.truthy(ns.Windows.StandIn(b.track):IsShown(), what .. ": PenUltimate UI's")
    local g, pair = b.fill.__gradient, ns.Windows.Values().fill.pair
    local same = math.abs(g[2].r - pair[2][1]) + math.abs(g[2].g - pair[2][2]) + math.abs(g[2].b - pair[2][3]) < 1e-6
    T.eq(same, own, what .. ": the class pair")
end

local function clean(ns)
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end

T.test("insides, mail: the letters, a letter's attachments and the ledger", function()
    local MW = require("mailworld")
    local _, ns = R.load(MW.world({ letters = {
        { sender = "Brannoc Ironhide", subject = "Ore", money = 15000, items = { { name = "Copper Ore", itemID = 2770, count = 5, quality = 1 } } },
        { sender = "Thaxton Ashby", subject = "Hello" } } }))
    on(ns)
    MW.Open()
    L.frame(30)
    local mail = stub.mail
    local page = mail.Inbox
    local first = L.lines(page.list.stack)[1]
    first:GetScript("OnClick")(first, "LeftButton")
    L.frame(30)
    local picked
    for _, l in ipairs(L.lines(page.list.stack)) do if l.lineSpec.picked then picked = l end end
    L.picked(ns, picked, "the open letter")
    lineOf(ns, page.list.foot.frame.line, "the list's footer")
    lineOf(ns, page.letter.foot.frame.line, "the letter's footer")
    local tiles = L.pieces(page.letter.stack, ns.Windows.Kit.IsTile)
    T.truthy(#tiles > 0, "fixture: an attachment")
    for _, b in ipairs(tiles) do T.eq(b.bg:IsShown(), false, "an attachment's housing") end
    mail.Window.ShowTab("ledger")
    L.frame(30)
    local ledger = mail.LedgerPage.page
    sections(ns, ledger.right.stack, "the ledger")
    barOf(ns, ledger.inRows[1].bar, false, "gold in")
    barOf(ns, ledger.outRows[1].bar, false, "gold out")
    clean(ns)
end)

T.test("insides, group finder: the list's headings, the picked group and its card", function()
    local LW = require("lfgworld")
    local _, ns = R.load(LW.world({}))
    on(ns)
    LW.Toggle(1)
    L.frame(20)
    local lfg = stub.lfg
    stub.Key(function() lfg.Window.ShowTab("find", true) end)
    L.frame(40)
    local page = lfg.Browse.page
    sections(ns, page.stack, "the groups")
    local row = L.pieces(page.stack, function(p) return p.pickEdge ~= nil end)[1]
    T.truthy(row, "fixture: a group")
    L.hovers(ns, row, row.hi, "a group")
    row:GetScript("OnClick")(row, "LeftButton")
    L.frame(40)
    L.picked(ns, row, "the open group")
    T.eq(page.detail.frame.fill:IsShown(), false, "its card's ground")
    lineOf(ns, page.detail.frame.rule, "its card's line")
    stub.Key(function() lfg.Window.ShowTab("list", true) end)
    L.frame(30)
    local form = lfg.Listing.page
    lineOf(ns, form.saved.fill, "the listing form's ground")
    local shown = 0
    for _, t in ipairs(form.rules) do if ns.Windows.StandIn(t):IsShown() then shown = shown + 1 end end
    T.truthy(shown > 0, "its lines")
    clean(ns)
end)

T.test("insides, Legacy: trees, challenges and their bars", function()
    local LW = require("legacyworld")
    local DUI, ns = R.load(LW.world({}))
    on(ns)
    LW.Toggle()
    L.frame(20)
    local legacy = stub.legacy
    legacy.Window.ShowTab("trees")
    L.frame(20)
    local trees = legacy.Trees.page
    local picked
    for _, l in ipairs(L.lines(trees.list)) do if l.lineSpec.picked then picked = l end end
    L.picked(ns, picked, "the open tree")
    lineOf(ns, trees.foot.frame.line, "the footer")
    lineOf(ns, trees.box.glow, "the tree's heading")
    for _, b in ipairs(trees.box.tiles) do if b:IsShown() then lineOf(ns, b.well, "a talent's well") end end
    lineOf(ns, trees.side.rule, "the divider")
    legacy.Window.ShowTab("progress")
    L.frame(20)
    local card = legacy.Progress.page.cards[1]
    lineOf(ns, card.bg, "a reward's ground")
    T.eq(card.edge:IsShown(), true, "its icon's edge tells whether it is earned")
    legacy.Window.ShowTab("challenges")
    L.frame(20)
    barOf(ns, legacy.Challenges.page.sumBar, true, "points from challenges")
    local row = L.pieces(legacy.Challenges.page.list, function(p) return p.ch ~= nil end)[1]
    DUI.Win.Parts.Light(row.hi, true)
    L.frame(20)
    T.eq(row.hi:IsShown(), false, "a challenge's hover")
    T.truthy(ns.Windows.StandIn(row.hi):IsShown(), "is PenUltimate UI's")
    clean(ns)
end)

T.test("insides, inspect: gear slots and the stats beside", function()
    local CW, IW = require("charworld"), require("inspectworld")
    local _, ns = R.load(IW.world({ stats = true, gear = { target = {
        [1] = CW.item("Nightslayer Cover", { quality = 4, level = 71, stats = { ITEM_MOD_AGILITY_SHORT = 20 } }) } } }))
    on(ns)
    IW.Inspect("target")
    L.frame(40)
    local inspect = stub.inspect
    sections(ns, inspect.StatsPanel.side.panel.stack, "their stats")
    local h
    for _, p in pairs(inspect.Window.frame.pages) do if p.slots then h = p.slots.Head end end
    T.eq(h.edge.frame:IsShown(), false, "Daylight UI's edge hidden")
    local o = ns.Windows.Outline(h)
    T.truthy(o and o.top:IsShown(), "PenUltimate UI's")
    R.near(R.vc(o.top), ns.Style.QUALITY[4], "in the item's quality")

    -- The Character window's switch reaches its own slots alone.

    R.set(ns, "characterOn", false)
    L.frame(5)
    T.eq(o.top:IsShown(), true, "with the Character window's switch off")
    clean(ns)
end)

T.test("insides, auction house: the left list, the results' line and a bar", function()
    local AHW = require("ahworld")
    local real = stub.Load
    stub.Load = function(o)
        stub.Load, o.module = real, true
        return stub.LoadPlugin(o)
    end
    local ok, _, A = pcall(AHW.Load, { auctions = { { itemID = 2589, count = 20, buyout = 400, name = "Linen Cloth", quality = 2 } } },
        { before = function() stub.addonMeta.DaylightUI = { Version = "3.4" } end })
    stub.Load = real
    T.truthy(ok, tostring(_))
    local ns = stub.plugin or _G.PenUltimateUI
    on(ns)
    AHW.Open()
    AHW.Settle()
    AHW.Advance(1)
    stub.RunTimers()
    sections(ns, A.BuyPage.Left.pane.stack, "the left list")
    lineOf(ns, A.BuyPage.page.table.head.rule, "the results' line")
    lineOf(ns, A.BuyPage.page.foot.frame.line, "the footer")
    T.eq(ns.Windows.Pending(), 0)
    for _, e in ipairs(stub.errors) do T.falsy(tostring(e):find("PenUltimateUI/%u"), tostring(e)) end
end)

T.test("insides, meter breakdown: columns, rows, bars and footer; a class's bar keeps its color", function()
    local C = require("controls_world")
    local DUI, ns = C.load(true, nil, nil, true)
    L.ns = ns
    local BW = stub.infopanel.BreakdownWindow
    local f = BW.Build()
    f:Show()
    BW.tables.spells:SetRows({ { kind = "line", name = "Fireball", amount = 10, share = 50, ratio = 1 } })
    BW.tables.targets:SetRows({ { kind = "line", name = "Mira", amount = 10, share = 50, ratio = 1, class = "PRIEST" } })
    BW.side:SetRows({})
    L.frame(5)
    lineOf(ns, BW.tables.spells.head.rule, "the columns' line")
    lineOf(ns, BW.side.head.rule, "the players' line")
    barOf(ns, BW.tables.spells:Row(1).bar, true, "a spell")
    barOf(ns, BW.tables.targets:Row(1).bar, false, "a priest")
    local feet = 0
    for _, p in pairs(f.pages) do
        for _, c in ipairs({ p:GetChildren() }) do
            if rawget(c, "padFooter") then
                feet = feet + 1
                lineOf(ns, c.line, "a footer")
            end
        end
    end
    T.eq(feet, 3, "fixture: three footers")
    clean(ns)
end)
