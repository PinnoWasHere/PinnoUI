local stub = require("stub")
local R = require("reach")
local NW = require("npcworld")
require("former_look").Use()

-- The NPC window's vendor and trainer pages (docs/tasks/p3-parts-shop.yaml): shop tiles, the buy
-- glow, the Shop and Buy back tabs, the trainer's sections, lines, pick and skill bar, and both
-- footers, behind the NPC window's switch.

local function frame(n)
    for _ = 1, n or 1 do
        stub.RunTimers()
        DaylightUI.Win.Followers.Tick()
        local d = DaylightUI.Win.Feel.Driver()
        if d then stub.RunOnUpdate(d, 1 / 30) end
        local m = DaylightUI.Motion.Driver()
        if m then stub.RunOnUpdate(m, 1 / 30) end
    end
end

local function load(on)
    local DUI, ns = R.load(NW.world({}))
    if on then R.set(ns, "enabled", true) end
    return DUI, ns
end

local function vendor(spec)
    NW.Merchant(spec)
    frame(30)
    return DaylightUINpc.pages.shop
end

local function trainer(spec)
    NW.Trainer(spec)
    frame(30)
    return DaylightUINpc.pages.train
end

local TAILOR = { rank = 118, maxRank = 150 }
local function tailor() return trainer({ services = NW.Recipes(), rank = TAILOR.rank, maxRank = TAILOR.maxRank }) end

local function pieces(stack, test)
    local out = {}
    for _, p in ipairs(stack.pieces) do if p:IsShown() and test(p) then out[#out + 1] = p end end
    return out
end
local function tiles(page) return pieces(page.stack, function(p) return p.bg ~= nil and p.well ~= nil end) end
local function lines(page) return pieces(page.stack, function(p) return p.pickEdge ~= nil end) end
local function sections(page) return pieces(page.stack, function(p) return p.isSection == true end) end
local function line(page, name)
    for _, l in ipairs(lines(page)) do if l.name:GetText() == name then return l end end
end

-- PinnoUI's shown textures on tile b at a layer and sublevel.
local function own(b, layer, sub)
    local out = {}
    for _, t in ipairs({ b:GetRegions() }) do
        if t:GetObjectType() == "Texture" and t ~= b.bg and t ~= b.pick and t:IsShown() then
            local l, s = t:GetDrawLayer()
            if l == layer and s == sub then out[#out + 1] = t end
        end
    end
    return out
end
local function well(b) return own(b, "BACKGROUND", 0)[1] end
local function border(b) return own(b, "BACKGROUND", 1) end
local function tint(b) return own(b, "BACKGROUND", 2)[1] end

local function housing(b)
    for _, c in ipairs({ b:GetChildren() }) do if rawget(c, "tint") then return c end end
end

local function px(r, n)
    local _, h = GetPhysicalScreenSize()
    return n * 768 / h / r:GetEffectiveScale()
end

local function paints(t, rgb, a, what)
    R.near(R.vc(t), rgb, what .. " color")
    T.near(R.vc(t)[4], a, 1e-6, what .. " opacity")
end

local function footer(ns, page, n, what)
    T.eq(page.foot.frame.line:IsShown(), false, what .. ": Daylight UI's footer line hidden")
    local rule = ns.Windows.Overlay(page.foot.frame.line)
    T.truthy(rule and rule:IsShown(), what .. ": the footer rule")
    paints(rule, R.classColor(ns), 0.30, what .. ": footer rule")
    T.near(rule:GetHeight(), px(page.foot.frame, 1), 1e-6, what .. ": footer rule 1 px")
    local shown = 0
    for _, b in ipairs(page.foot.buttons) do
        if b:IsShown() then
            shown = shown + 1
            local o = housing(b)
            T.truthy(o and o:IsShown(), what .. ": button housing")
            T.eq(b.outline:IsShown(), false, what .. ": Daylight UI's outline hidden")
            T.near(R.vc(o.well)[4], 0.85 * (b:IsEnabled() and 1 or 0.42), 1e-6,
                what .. ": button background 85%, an off button's at 42% of it")
        end
    end
    T.eq(shown, n, what .. ": buttons")
end

T.test("parts shop: the tab line, track and fill are layers of the NPC window, at the shared look's values", function()
    local _, ns = load()
    local d = ns.DEFAULTS.windows
    T.near(d.tabAlpha, 1, 1e-9); T.eq(d.tabSize, 3); T.eq(d.tabSource, "class")
    T.near(d.trackAlpha, 0.30, 1e-9); R.near(d.trackColor, ns.Style.Hex("777980"), "track #777980")
    T.near(d.fillAlpha, 1, 1e-9); T.eq(d.fillSource, "class")
    T.isnil(d.fillSize, "no height control: the bar keeps Daylight UI's height")
end)

-- == The vendor ==

T.test("parts shop: the vendor's tiles take the housing; prices, tints and quality rings stay Daylight UI's", function()
    local _, ns = load()
    local page = vendor({ junk = 2, repair = 160 })
    local before = {}
    local function read(b)
        return { name = b.name:GetText(), sub = b.sub:GetText(), subInk = { b.sub:GetTextColor() },
            nameInk = { b.name:GetTextColor() }, icon = R.vc(b.icon), ring = R.vc(b.edge),
            shown = b.edge:IsShown() }
    end
    for i, b in ipairs(tiles(page)) do before[i] = read(b) end
    T.eq(#before, 5, "fixture: five goods")
    R.set(ns, "enabled", true)
    for i, b in ipairs(tiles(page)) do
        T.eq(b.bg:IsShown(), false, "Daylight UI's tile background hidden")
        paints(well(b), ns.Style.Hex("77757a"), 0.10, "tile fill")
        T.eq(#border(b), 4, "a border of four strips")
        for _, e in ipairs(border(b)) do paints(e, R.classColor(ns), 0.18, "tile border") end
        T.isnil(tint(b), "no hover tint without the pointer")
        T.deq(read(b), before[i], "words, inks, tint and ring as Daylight UI drew them")
    end
    footer(ns, page, 3, "vendor")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts shop: a tile's hover tint follows the pointer, with Daylight UI's scripts alone on it", function()
    local _, ns = load()
    local b = tiles(vendor())[1]
    local enter, leave = b:GetScript("OnEnter"), b:GetScript("OnLeave")
    R.set(ns, "enabled", true)
    T.eq(b:GetScript("OnEnter"), enter)
    T.eq(b:GetScript("OnLeave"), leave)
    enter(b)
    T.truthy(tint(b), "the hover tint")
    paints(tint(b), R.classColor(ns), 0.12, "hover")
    leave(b)
    T.isnil(tint(b), "gone with the pointer")
    R.noErrors()
end)

T.test("parts shop: a buy sends one BuyMerchantItem and glows in the wash layer, twice in a row too", function()
    local _, ns = load(true)
    local b = tiles(vendor())[1]
    local accent = R.classColor(ns)
    b:GetScript("OnEnter")(b)
    b:GetScript("OnClick")(b, "LeftButton")
    T.deq(NW.Calls("BuyMerchantItem"), { { 1 } }, "one purchase")
    T.eq(b.pick:IsShown(), true, "Daylight UI's glow")
    paints(b.pick, accent, 0.21, "glow")
    T.truthy(well(b), "over the housing")
    T.eq(#own(b, "BORDER", 1), 0, "a glow has no selected edge")

    -- The pointer leaves, and a second buy paints the wash again while it shows.

    b:GetScript("OnLeave")(b)
    paints(b.pick, accent, 0.21, "glow with the pointer gone")
    b:GetScript("OnClick")(b, "LeftButton")
    T.eq(#NW.Calls("BuyMerchantItem"), 2, "a second purchase")
    paints(b.pick, accent, 0.21, "glow of the second buy")
    frame(30)
    T.eq(b.pick:IsShown(), false, "the glow is over")
    T.near(R.vc(b.pick)[4], 0.16, 1e-6, "its wash is Daylight UI's paint again")
    if GameTooltip then GameTooltip:Hide() end
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- Daylight UI 3.1 lights what a vendor has few of, behind the icon (Parts.PaintItemGlow).
T.test("parts shop: a limited item's light takes the class color, the layer's color and opacity, and goes back", function()
    local _, ns = load()
    if not DaylightUI.Win.Parts.PaintItemGlow then return end
    local page = vendor({ items = { { name = "Recipe: Smallfish", price = 10, available = 1 }, { name = "Jerky", price = 10 } } })
    local b, plain = tiles(page)[1], tiles(page)[2]
    T.truthy(b.glow:IsShown(), "fixture: Daylight UI's light")
    local before = R.snap(b)
    R.set(ns, "enabled", true)
    T.truthy(b.glow:IsShown(), "still lit")
    paints(b.glow, R.classColor(ns), 1, "light")
    T.falsy(plain.glow and plain.glow:IsShown(), "none on the other")
    R.set(ns, "litSource", "custom")
    R.set(ns, "litColor", { 0, 1, 0 })
    paints(b.glow, { 0, 1, 0 }, 1, "a picked color")
    R.set(ns, "litAlpha", 0.5)
    paints(b.glow, { 0, 0.5, 0 }, 1, "half")
    R.set(ns, "enabled", false)
    R.sameSnap(before, R.snap(b), "given back")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts shop: the picked tab wears a 3 px class line through hovers and the move to Buy back", function()
    local _, ns = load(true)
    local page = vendor({ buyback = { { name = "Linen Cloth", price = 5 } } })
    local accent = R.classColor(ns)
    local shop, back = page.tabShop, page.tabBack
    local function wears(b, what)
        T.eq(b.line:IsShown(), true, what .. ": the line shows")
        paints(b.line, accent, 1, what .. ": line")
        T.isnil(b.line.__gradient, what .. ": one color")
        T.near(b.lineRest:GetHeight(), px(b, 3), 1e-6, what .. ": 3 px")
    end
    wears(shop, "Shop")
    T.eq(back.line:IsShown(), false)
    shop:GetScript("OnEnter")(shop)
    wears(shop, "hovered")
    shop:GetScript("OnLeave")(shop)
    wears(shop, "left")
    back:GetScript("OnClick")(back)
    for i = 1, 8 do
        wears(back, "Buy back, frame " .. i)
        frame(1)
    end
    T.eq(shop.line:IsShown(), false, "off Shop")
    frame(30)
    wears(back, "at rest")
    T.eq(#tiles(page), 1, "fixture: the item sold")
    T.eq(tiles(page)[1].bg:IsShown(), false, "the buy back tile dressed")
    tiles(page)[1]:GetScript("OnClick")(tiles(page)[1], "LeftButton")
    T.deq(NW.Calls("BuybackItem"), { { 1 } }, "bought back once")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts shop: the last sale's line takes the hover wash", function()
    local _, ns = load(true)
    local page = vendor({ buyback = { { name = "Linen Cloth", price = 5 } } })
    local l = page.last.stack.pieces[1]
    T.truthy(l and l.hi, "fixture: the last sale")
    l:GetScript("OnEnter")(l)
    frame(30)
    T.eq(l.hi:IsShown(), false, "Daylight UI's wash held")
    local s = ns.Windows.StandIn(l.hi)
    T.truthy(s and s:IsShown(), "PinnoUI's wash")
    paints(s, R.classColor(ns), 0.12, "hover")
    if GameTooltip then GameTooltip:Hide() end
    R.noErrors()
end)

-- == The trainer ==

local function picked(ns, l, what)
    local accent = R.classColor(ns)
    T.eq(l.pick:IsShown(), true, what .. ": the wash")
    paints(l.pick, accent, 0.21, what .. ": wash")
    T.eq(l.pickEdge:IsShown(), true, what .. ": the edge")
    paints(l.pickEdge, accent, 1, what .. ": edge")
    T.isnil(l.pickEdge.__gradient, what .. ": edge in one color")
    T.near(l.pickEdge:GetWidth(), px(l, 3), 1e-6, what .. ": edge 3 px")
    local _, rel = l.pickEdge:GetPoint(1)
    T.eq(rel, l.pick, what .. ": the edge rides the wash")
end

T.test("parts shop: the trainer's sections, lines, pick and footer; a pick never learns", function()
    local _, ns = load(true)
    local page = trainer()
    T.eq(#sections(page), 3, "fixture: Learn now and two levels")
    for _, s in ipairs(sections(page)) do
        T.eq(s.line:IsShown(), false, "Daylight UI's section line hidden")
        paints(ns.Windows.Overlay(s.line), R.classColor(ns), 0.40, "section rule")
    end
    footer(ns, page, 3, "trainer")
    R.near(R.vc(housing(page.foot.buttons[1]).edges.top), ns.Style.WindowPigment(), "Train's top edge")
    local a, b = line(page, "Frostbolt"), line(page, "Evocation")
    picked(ns, a, "Frostbolt")
    b:GetScript("OnClick")(b, "LeftButton")
    picked(ns, b, "Evocation")
    T.eq(a.pick:IsShown(), false, "off Frostbolt")
    T.near(R.vc(a.pick)[4], 0.16, 1e-6, "whose wash is Daylight UI's again")
    T.near(a.pickEdge:GetWidth(), 2, 1e-6, "and its edge")
    frame(30)
    picked(ns, b, "Evocation at rest")
    T.eq(#NW.Calls("BuyTrainerService"), 0, "a pick learns nothing")
    page.foot.buttons[1]:GetScript("OnClick")(page.foot.buttons[1], "LeftButton")
    T.eq(#NW.Calls("BuyTrainerService"), 1, "Train learns one")
    T.eq(NW.Calls("BuyTrainerService")[1][2], "Evocation")
    frame(30)
    T.eq(ns.Windows.Pending(), 0)

    -- A line's hover.

    local l = line(page, "Blizzard")
    l:GetScript("OnEnter")(l)
    frame(30)
    paints(ns.Windows.StandIn(l.hi), R.classColor(ns), 0.12, "a line's hover")
    if GameTooltip then GameTooltip:Hide() end
    R.noErrors()
end)

T.test("parts shop: a profession trainer's skill bar takes the track and the class pair at Daylight UI's height", function()
    local DUI, ns = load()
    local page = tailor()
    local bar = page.skill.bar
    T.eq(page.skill:IsShown(), true, "fixture: a skill")
    local h = bar:GetHeight()
    T.eq(h, DUI.Widgets.BAR_H)
    R.set(ns, "enabled", true)
    T.eq(bar:GetHeight(), h, "the height kept")
    T.eq(bar.track:IsShown(), false, "Daylight UI's track hidden")
    local track = ns.Windows.StandIn(bar.track)
    T.truthy(track and track:IsShown(), "PinnoUI's track")
    paints(track, ns.Style.Hex("777980"), 0.30, "track")
    local class = select(2, UnitClass("player"))
    local pair = ns.Style.WindowValues(function() end, class).fill.pair
    local g = bar.fill.__gradient
    T.truthy(g, "a gradient fill")
    R.near({ g[2].r, g[2].g, g[2].b }, pair[2], "fill start")
    R.near({ g[3].r, g[3].g, g[3].b }, pair[1], "fill end")
    T.eq(bar:GetValue(), TAILOR.rank, "the rank")
    R.set(ns, "fillAlpha", 0)
    T.near(R.vc(bar.fill)[4] * (bar.fill.__gradient and bar.fill.__gradient[2].a or 1), 0, 1e-6, "fill at 0")
    R.set(ns, "trackAlpha", 0)
    T.falsy(track:IsShown(), "track at 0")
    R.noErrors()
end)

-- == Settings, give-back, scope ==

T.test("parts shop: the layers' settings reach the open page at once", function()
    local _, ns = load(true)
    local page = vendor()
    local tab, b = page.tabShop, tiles(page)[1]
    R.set(ns, "tabSize", 5)
    T.near(tab.lineRest:GetHeight(), px(tab, 5), 1e-6, "tab line 5 px")
    R.set(ns, "tabAlpha", 0)
    T.near(R.vc(tab.line)[4], 0, 1e-6, "tab line at 0")
    R.set(ns, "tabAlpha", 1)
    R.set(ns, "tabSource", "custom")
    R.set(ns, "tabColor", { 0, 1, 0 })
    R.near(R.vc(tab.line), { 0, 1, 0 }, "a custom tab line")
    R.set(ns, "tileAlpha", 1)
    T.near(R.vc(well(b))[4], 1, 1e-6, "tile fill at 100")
    R.set(ns, "tileEdgeAlpha", 0)
    T.eq(#border(b), 0, "tile border at 0")
    page = trainer()
    local l = line(page, "Frostbolt")
    R.set(ns, "washAlpha", 0)
    T.near(R.vc(l.pick)[4], 0, 1e-6, "wash at 0")
    R.set(ns, "washAlpha", 1)
    T.near(R.vc(l.pick)[4], 1, 1e-6, "wash at 100")
    R.set(ns, "washSize", 6)
    T.near(l.pickEdge:GetWidth(), px(l, 6), 1e-6, "edge 6 px")
    R.set(ns, "washSize", 0)
    T.near(R.vc(l.pickEdge)[4], 0, 1e-6, "edge at 0")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

local function gives(open, what)
    local _, ns = load()
    local page = open()
    frame(90)   -- the portrait's opening flare ends
    local f = DaylightUINpc
    local before = R.snapOf(ns, f)
    for _, key in ipairs({ "npcOn", "enabled" }) do
        R.set(ns, "enabled", true)
        R.set(ns, "npcOn", true)
        T.eq(page.foot.frame.line:IsShown(), false, "fixture: " .. what .. " dressed")
        R.set(ns, key, false)
        frame(30)
        R.sameSnap(before, R.snapOf(ns, f), what .. ", " .. key .. " off")
        T.eq(ns.Windows.Pending(), 0)
    end
    R.noErrors()
end

T.test("parts shop: the vendor goes back as found", function()
    gives(function() return vendor({ junk = 2, buyback = { { name = "Linen Cloth", price = 5 } } }) end, "vendor")
end)

T.test("parts shop: the trainer goes back as found", function() gives(tailor, "trainer") end)

T.test("parts shop: a switch off mid-glow gives the wash back, and a later buy is Daylight UI's", function()
    local _, ns = load(true)
    local b = tiles(vendor())[1]
    b:GetScript("OnClick")(b, "LeftButton")
    paints(b.pick, R.classColor(ns), 0.21, "fixture: the glow")
    R.set(ns, "npcOn", false)
    T.near(R.vc(b.pick)[4], 0.16, 1e-6, "Daylight UI's glow")
    frame(30)
    b:GetScript("OnClick")(b, "LeftButton")
    T.eq(b.pick:IsShown(), true)
    T.near(R.vc(b.pick)[4], 0.16, 1e-6, "Daylight UI's glow on the next buy")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts shop: a vendor or trainer Daylight UI no longer builds the same way stays its own; the rest dresses", function()
    local _, ns = load()
    local at = stub.npc.Shop
    local paint = at.PaintFooter
    at.PaintFooter = nil
    R.set(ns, "enabled", true)
    T.isnil(ns.Windows.QuestHooks().nshop, "no vendor hook")
    T.truthy(ns.Windows.QuestHooks().ntrain and ns.Windows.QuestHooks().npage, "the others are made")
    at.PaintFooter = paint
    local page = vendor()
    T.eq(tiles(page)[1].bg:IsShown(), true, "Daylight UI's tiles")
    T.eq(sections(trainer())[1].line:IsShown(), false, "the trainer is dressed")
    R.noErrors()
end)

T.test("parts shop: an Auction House window's tile, line and tabs wear the look as the vendor's do, behind Everything else", function()
    local DUI, ns = load(true)
    vendor()
    local f = DUI.Win.New({ name = "DaylightUIAuctionHouse", w = 600, h = 500 })
    DUI.Win.Tabs(f, { { id = "buy", text = "Buy" }, { id = "sell", text = "Sell" } }, function() end)
    DUI.Win.PickTab(f, "buy")
    f:Show()
    local P = DUI.Win.Parts
    local s = P.Stack(f, {})
    s:Begin()
    local tile = s:Items({ { name = "Linen Cloth", quality = 1 } })[1]
    local l = s:Line({ text = "Wool Cloth", id = "wool", picked = true })
    s:End()
    P.PaintPick(tile, true, true, true)
    DUI.Win.PickTab(f, "sell")
    frame(30)
    local v = ns.Windows.Values()
    T.eq(tile.bg:IsShown(), false, "its tile background")
    T.near(R.vc(tile.pick)[4], v.wash.alpha, 1e-6, "its tile wash")
    T.near(R.vc(l.pick)[4], v.wash.alpha, 1e-6, "its line wash")
    T.near(l.pickEdge:GetWidth(), ns.Geometry.Px(l, v.edge.size), 1e-6, "its line edge")
    R.set(ns, "npcOn", false)
    frame(5)
    T.eq(tile.bg:IsShown(), false, "the vendor's switch does not reach it")
    R.set(ns, "otherOn", false)
    frame(5)
    T.eq(tile.bg:IsShown(), true, "off: Daylight UI's tile")
    T.near(R.vc(l.pick)[4], 0.16, 1e-6, "off: its line wash")
    T.eq(l.pickEdge:GetWidth(), P.PICK_EDGE, "off: its line edge")
    R.set(ns, "otherOn", true)
    frame(5)
    for _, b in ipairs(f.tabs) do T.near(b.lineRest:GetHeight(), ns.Geometry.Px(b, 3), 1e-6, "its tab line is PinnoUI's") end
    R.noErrors()
end)

-- == Late and partial internals ==

T.test("parts shop: Daylight UI's NPC window switched on late in a session gets its pages dressed", function()
    local DUI, ns = R.load(NW.world({ before = function()
        DaylightUIDB = { profileData = { ["DPS/Tank"] = { modules = { NPC = { enabled = false } } } } }
    end }))
    T.isnil(_G.DaylightUINpc, "fixture: the NPC window not built")
    for _, key in ipairs({ "journalOn", "trackerOn", "cardOn", "detailsOn" }) do R.set(ns, key, false) end
    R.set(ns, "enabled", true)
    frame(40)   -- every timed look for the internals runs out
    T.isnil(ns.Windows.QuestHooks().nshop, "fixture: no vendor hook")
    DUI:Set("NPC", "enabled", true)
    frame(5)
    T.truthy(_G.DaylightUINpc, "fixture: the window built")
    T.truthy(ns.Windows.QuestHooks().nshop, "the vendor hook")
    T.eq(tiles(vendor())[1].bg:IsShown(), false, "the vendor dressed")
    T.eq(sections(trainer())[1].line:IsShown(), false, "the trainer dressed")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts shop: a missing talk footer costs the talk page only", function()
    local DUI, ns = load()
    stub.npc.Window.PaintFooter = nil
    R.set(ns, "enabled", true)
    local hooks = ns.Windows.QuestHooks()
    T.isnil(hooks.npage, "no talk hook")
    T.truthy(hooks.nshop and hooks.ntrain, "the vendor and trainer hooks")
    T.eq(tiles(vendor())[1].bg:IsShown(), false, "the vendor dressed")
    T.eq(sections(trainer())[1].line:IsShown(), false, "the trainer dressed")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts shop: a tile that cannot be selected makes no selection edge", function()
    local _, ns = load(true)
    for _, b in ipairs(tiles(vendor())) do
        local strips = 0
        for _, t in ipairs({ b:GetRegions() }) do
            if t:GetObjectType() == "Texture" and t ~= b.bg and t ~= b.pick and t ~= b.edge then
                local l, s = t:GetDrawLayer()
                if l == "BORDER" and s == 1 then strips = strips + 1 end
            end
        end
        T.eq(strips, 0, "no selection strips on a shop tile")
    end
    R.noErrors()
end)

-- == Cost ==

-- With the JIT off, Daylight UI's refill of 40 goods costs 222500 Lua instructions and its pick among
-- 100 trainer lines 993000; dressed, 331500 and 1098800 (measured 2026-12-21).
local REFILL_BUDGET, PICK_BUDGET = 365000, 1210000

T.test("parts shop: a large vendor's refill and a large trainer's pick dress within their budgets", function()
    local function count(fn)
        local n = 0
        if jit then jit.flush(); jit.off() end
        debug.sethook(function() n = n + 1 end, "", 100)
        fn()
        debug.sethook()
        if jit then jit.on() end
        return n * 100
    end
    local goods, spells = {}, {}
    for i = 1, 40 do goods[i] = { name = "Item " .. i, price = 5 } end
    for i = 1, 100 do spells[i] = { name = "Spell " .. i, kind = "available", level = 1, cost = 1 } end
    local function measure(on)
        local _, ns = load(on)
        vendor({ items = goods })
        local refill = count(function() stub.npc.Shop.Refresh() end)
        local page = trainer({ services = spells })
        local click = lines(page)[7]
        local pick = count(function() click:GetScript("OnClick")(click, "LeftButton") end)
        R.noErrors()
        return refill, pick
    end
    local r0, p0 = measure(false)
    local r1, p1 = measure(true)
    print(("    40 goods refill: %d off, %d dressed; a pick of 100 lines: %d off, %d dressed"):format(r0, r1, p0, p1))
    T.truthy(r1 <= REFILL_BUDGET, "a vendor refill within " .. REFILL_BUDGET .. ": " .. r1)
    T.truthy(p1 <= PICK_BUDGET, "a trainer pick within " .. PICK_BUDGET .. ": " .. p1)
end)
