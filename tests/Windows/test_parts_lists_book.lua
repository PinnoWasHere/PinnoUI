local stub = require("stub")
local R = require("reach")
local BW = require("bookworld")
local LW = require("lfgworld")
local MW = require("mailworld")
local L = require("parts_lists")
require("former_look").Use()

-- The Spellbook window's parts (docs/tasks/p3-parts-lists.yaml): spells, training and talents, and
-- the windows outside 043 to 051 that share Daylight UI's kit and stay its own.

local function sp(id, name, level, cost, status)
    return { id = id, name = name, subText = "Rank 1", level = level, cost = cost, baseCost = cost, status = status,
        icon = 135808, quest = false, isItem = false }
end

-- What's Training's list, as Daylight UI's own test_book_training.lua fakes it.
local function training()
    local list = { sp(101, "Rend", 10, 600, "available"), sp(102, "Thunder Clap", 6, 100, "available"),
        sp(103, "Heroic Strike", 16, 1800, "nextLevel"), sp(104, "Cleave", 20, 2000, "notLevel") }
    return { version = 1, IsReady = function() return true end, GetSpells = function() return list end,
        GetSource = function() return { kind = "trainer", cost = 0 } end, RegisterCallback = function() end }
end

local function load(on, spec)
    local world = BW.world(spec or {})
    local DUI, ns = R.load(function()
        world()
        DaylightUIDB = { profileData = { ["DPS/Tank"] = { modules = { Book = { enabled = true } } } } }
        _G.WT_API = training()
    end)
    L.ns = ns
    if on then R.set(ns, "enabled", true) end
    return DUI, ns
end

local function page(id)
    BW.Open(id == "talents" and BW.TALENTS or BW.SPELLBOOK)
    L.frame(30)
    local f = stub.book.Window.frame
    if id == "training" then
        for _, b in ipairs(f.tabs) do if b.id == "training" then b:Click() end end
        L.frame(30)
    end
    return f.pages[id], f
end

local function cells(p)
    local out = {}
    for _, row in ipairs(p.stack.pieces) do
        for _, b in ipairs(row.cells or {}) do if b:IsShown() then out[#out + 1] = b end end
    end
    return out
end

T.test("parts book: the spells page's headings, icon housings, hover, search, chips and tab", function()
    local _, ns = load(true)
    local p, f = page("spells")
    T.truthy(#L.sections(p.stack) >= 1, "fixture: headings")
    for _, s in ipairs(L.sections(p.stack)) do L.section(ns, s, "heading") end
    local list = cells(p)
    T.truthy(#list >= 3, "fixture: spells")
    for _, b in ipairs(list) do
        T.eq(DaylightUI.Style.GetShell(b.well):IsShown(), false, "Daylight UI's icon shell hidden")
        L.paints(ns.Windows.IconHousing(b), ns.Style.GRAPHITE, 0.85, "icon housing")
        T.near(select(5, ns.Windows.IconHousing(b):GetPoint(1)), L.px(b.well, 2), 1e-6, "2 px round the icon")
    end
    L.hovers(ns, list[1], list[1].hover, "a spell")
    T.truthy(#p.chips >= 1, "fixture: chips")
    T.truthy(ns.Windows.Chip(p.chips[1]).edges.top:IsShown(), "a chip's border")
    T.falsy(ns.Windows.Chip(p.chips[1]).seal.top:IsShown(), "a shortcut has no box")
    for _, b in ipairs(f.tabs) do if b.picked then L.tab(ns, b, "the open page") end end
    L.search(ns, p.search, "search")
    local n = #list
    p.search:SetText("rend")
    L.frame(2)
    T.truthy(#cells(p) < n, "it filters")
    p.search:SetText("")
    L.frame(2)
    T.eq(#cells(p), n, "cleared")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts book: a spell still drags to a bar", function()
    load(true)
    local b = cells(page("spells"))[1]
    local before = #BW.Calls("PickupSpellBookItem")
    b:GetScript("OnDragStart")(b)
    T.eq(#BW.Calls("PickupSpellBookItem"), before + 1)
    R.noErrors()
end)

T.test("parts book: training's sections, rows, chips and search", function()
    local _, ns = load(true)
    local p = page("training")
    T.truthy(#L.sections(p.stack) >= 2, "fixture: sections")
    for _, s in ipairs(L.sections(p.stack)) do L.section(ns, s, "section") end
    local l = L.line(p.stack, "Rend")
    L.hovers(ns, l, l.hi, "a spell to learn")
    T.truthy(#p.chips >= 2, "fixture: chips")
    for _, c in ipairs(p.chips) do
        if c:IsShown() then
            T.eq(c.base:IsShown(), false, "Daylight UI's pill hidden")
            T.truthy(ns.Windows.Chip(c).edges.top:IsShown() and not ns.Windows.Chip(c).seal.top:IsShown(), "a border, and no box")
        end
    end
    T.truthy(ns.Windows.Field(p.search):IsShown(), "the search housing")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- Daylight UI's own shapes on a tile have no picture, and what tells a talent's state is on its panel.
T.test("parts book: talents on leaning panels, their links and their trees' headings", function()
    local _, ns = load(true, { dual = true })
    local p = page("talents")
    local Trees, C = ns.Windows.Kit.Trees, ns.Style.COMIC
    local Book = stub.book.Talents
    local seen, open = {}, 0
    for _, box in ipairs(p.trees) do
        for _, b in ipairs(box.tiles) do
            if b:IsShown() then
                local o, state = Trees.Tile(b), Book.StateOf(b.node)
                seen[state] = true
                for _, t in ipairs({ b.ring, b.tip, b.well, b.badge.bg, unpack(b.arc) }) do T.isnil(t:GetTexture(), "no ring of Daylight UI's") end
                T.eq(o.line:IsShown(), state ~= "locked", state .. ": the frame's line")
                T.eq(o.dots:IsShown(), state == "locked", state .. ": the dots")
                T.eq(o.under:IsShown(), state == "part", state .. ": the accent behind")
                if state == "max" and not Book.Staged(b.node) then R.near(R.vc(o.line), C.gold, "gold when full") end
                if state == "part" then R.near(R.vc(o.line), C.white, "white with some points") end
                T.eq(b.badge:IsShown(), b.node.bought == nil or b.node.max ~= 1 or b.node.bought > 0, state .. ": its rank")
            end
        end
        for _, a in ipairs(box.links) do
            local o = Trees.Link(a)
            T.truthy(o[1].fill:IsShown(), "a link")
            if a.line then T.falsy(a.head:IsShown(), "a straight link has no arrowhead") else T.isnil(a.head:GetTexture(), "with no arrowhead") end
            R.near(R.vc(o[1].fill), a.from.rank < a.from.max and ns.Style.TALENT.link.off or a.to.rank > 0 and C.gold or C.paper, "in its talents' color")
            open = open + 1
        end
        T.eq(box.glow:IsShown(), false, "Daylight UI's accent glow hidden")
        T.truthy(Trees.Of(box).band:IsShown(), "a heading band")
        T.eq(Trees.Of(box).dots:IsShown(), box.tree.spent > 0, "dots in a tree with points")
    end
    T.truthy(seen.locked and seen.avail, "fixture: locked and open talents")
    T.truthy(open > 0, "fixture: links")
    T.eq(p.actions.frame.line:IsShown(), false, "the strip's own rule stays hidden")
    T.isnil(ns.Windows.Overlay(p.actions.frame.line), "and takes none")
    for i, b in ipairs(p.actions.buttons) do if b:IsShown() then L.button(ns, b, "footer button " .. i) end end
    L.button(ns, p.builds, "Builds")
    for _, b in ipairs(p.sets) do if b.picked then L.tab(ns, b, "the talent set") end end
    R.noErrors()
end)

T.test("parts book: a talent's panel follows its points, eased, and a search dims by Daylight UI's own rule", function()
    local _, ns = load(true, { tree = { ranks = {}, left = 5 } })
    local p = page("talents")
    local Trees, C = ns.Windows.Kit.Trees, ns.Style.COMIC
    for _, box in ipairs(p.trees) do
        for _, b in ipairs(box.tiles) do
            if b:IsShown() and b.node.max > 1 and stub.book.Spend.CanBuy(b.node, stub.book.Talents.data) then
                local o = Trees.Tile(b)
                T.falsy(o.under:IsShown(), "open to you")
                b:GetScript("OnClick")(b, "LeftButton")
                L.frame(60)
                T.truthy(o.under:IsShown(), "the accent behind it with a point")
                R.near(R.vc(o.plate.fill), ns.Style.TALENT.staged, "green until it is applied")
                b:GetScript("OnClick")(b, "RightButton")
                L.frame(60)
                T.falsy(o.under:IsShown(), "and away with the point")
                p.search:SetText("zzzz")
                L.frame(5)
                T.truthy(b:GetAlpha() < 1, "dimmed")
                R.noErrors()
                return
            end
        end
    end
    error("fixture: a talent of more than one rank to buy")
end)

T.test("parts book: a talent's panel lies on whole px wherever the window comes to rest", function()
    local _, ns = load(true, {})
    local p = page("talents")
    local G, Trees, box = ns.Geometry, ns.Windows.Kit.Trees, p.trees[1]
    local window = stub.book.Window.frame
    local watch = Trees.Of(box).watch
    for _, by in ipairs({ 0.3, 7.45, -2.8 }) do
        window:ClearAllPoints()
        window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 200 + by, -100 - by)
        for _ = 1, 2 do stub.RunOnUpdate(watch, 1 / 60) end
        for _, b in ipairs(box.tiles) do
            if b:IsShown() then
                for _, edge in ipairs({ G.ScreenRect(Trees.Tile(b).box) }) do T.near(edge, math.floor(edge + 0.5), 1e-3, by .. " px off") end
            end
        end
    end
    R.noErrors()
end)

T.test("parts book: the last point plays a burst under the links and the talents, once, and a full talent rests with none", function()
    local _, ns = load(true, { tree = { ranks = {}, left = 5 } })
    ns.Passage.Seconds = function() return 0.2 end      -- 0 in the fake game
    local p = page("talents")
    local Trees, Book = ns.Windows.Kit.Trees, stub.book.Talents
    local tile
    for _, box in ipairs(p.trees) do
        for _, b in ipairs(box.tiles) do
            if b:IsShown() and stub.book.Spend.CanBuy(b.node, Book.data) and b.node.max <= 5 then tile = tile or b end
        end
    end
    local pop, seen, most = Trees.Tile(tile).pop, 0, 0
    T.eq(pop:GetParent(), tile:GetParent(), "on the trees' ground, under every talent")
    T.eq(pop:GetDrawLayer(), "BACKGROUND", "and under the links")
    local function watch(n)
        seen, most = 0, 0
        for _ = 1, n do
            L.frame(1)
            local f = EnumerateFrames()
            local due = {}
            while f do
                if f:GetScript("OnUpdate") and f:IsVisible() then due[#due + 1] = f end
                f = EnumerateFrames(f)
            end
            for _, g in ipairs(due) do if g:GetScript("OnUpdate") then stub.RunOnUpdate(g, 1 / 30) end end
            if pop:IsShown() then seen, most = seen + 1, math.max(most, pop:GetWidth()) end
        end
    end
    for _ = 1, tile.node.max - 1 do
        tile:GetScript("OnClick")(tile, "LeftButton")
        watch(20)
        T.eq(seen, 0, "none before the last point")
    end
    tile:GetScript("OnClick")(tile, "LeftButton")
    watch(30)
    T.eq(tile.node.rank, tile.node.max, "fixture: full")
    T.truthy(seen >= 6 and seen <= 15, "under half a second: " .. seen .. " frames")
    T.truthy(most > tile.side, "out past the panel")
    T.falsy(pop:IsShown(), "gone at rest")
    tile:GetScript("OnClick")(tile, "RightButton")
    watch(20)
    T.eq(seen, 0, "none as the point comes back")
    Book.Sweep(tile, 0, 1)
    watch(20)
    T.eq(seen, 0, "none for points no click put in")
    R.noErrors()
end)

T.test("parts book: a Spellbook opened straight on Talents has its action buttons dressed", function()
    local _, ns = load(true, { dual = true })
    T.falsy(stub.book.Window.frame and stub.book.Window.frame:IsShown(), "fixture: closed")
    local p = page("talents")
    local n = 0
    for i, b in ipairs(p.actions.buttons) do
        if b:IsShown() then
            n = n + 1
            L.button(ns, b, "action button " .. i)
        end
    end
    T.truthy(n >= 2, "fixture: Apply and Undo")
    T.isnil(ns.Windows.Overlay(p.actions.frame.line), "the strip's own rule takes none")
    R.noErrors()
end)

T.test("parts book: a talent click still buys and refunds a rank", function()
    load(true, { tree = { ranks = {}, left = 5 } })
    local p = page("talents")
    local bought
    for _, box in ipairs(p.trees) do
        for _, b in ipairs(box.tiles) do
            if not bought and b:IsShown() and stub.book.Spend.CanBuy(b.node, stub.book.Talents.data) then
                local was = b.node.rank
                b:GetScript("OnClick")(b, "LeftButton")
                L.frame(5)
                T.eq(b.node.rank, was + 1, "a rank bought")
                b:GetScript("OnClick")(b, "RightButton")
                L.frame(5)
                T.eq(b.node.rank, was, "and taken back")
                bought = true
            end
        end
    end
    T.truthy(bought, "fixture: a talent to buy")
    R.noErrors()
end)

T.test("parts book: a page hidden during a change takes the look when its tab is clicked", function()
    local _, ns = load(true)
    local spells, f = page("spells")
    local b = cells(spells)[1]
    for _, t in ipairs(f.tabs) do if t.id == "talents" then t:Click() end end
    L.frame(30)
    T.eq(f.current, "talents", "fixture")
    R.set(ns, "slotWellAlpha", 0.5)
    T.near(R.vc(ns.Windows.IconHousing(b))[4], 0.85, 1e-6, "not while hidden")
    for _, t in ipairs(f.tabs) do if t.id == "spells" then t:Click() end end
    L.frame(30)
    T.near(R.vc(ns.Windows.IconHousing(b))[4], 0.5, 1e-6, "50% once shown")
    R.set(ns, "slotWellAlpha", 0)
    local talents = page("talents")
    T.truthy(ns.Windows.Kit.Trees.Tile(talents.trees[1].tiles[1]).ink.on, "the talents page has its panels")
    R.noErrors()
end)

for _, id in ipairs({ "spells", "training", "talents" }) do
    T.test("parts book: the " .. id .. " page goes back as found", function()
        local _, ns = load()
        local _, f = page(id)
        L.gives(ns, "book", f, id)
    end)
end

-- == Windows outside 043 to 051 ==

T.test("parts book: a group finder pick, hover and tab line wear the look", function()
    local DUI, ns = R.load(LW.world())
    R.set(ns, "enabled", true)
    LW.Toggle(1)
    L.frame(20)
    local f = stub.lfg.Window.frame
    stub.Key(function() stub.lfg.Window.ShowTab("find", true) end)
    L.frame(20)
    T.isnil(ns.Windows.Scope(f), "fixture: no window of ours")
    for _, b in ipairs(f.tabs) do T.near(b.lineRest:GetHeight(), L.px(b, 3), 1e-6, "a tab line's height") end
    local s = DUI.Win.Parts.Stack(f.pages[f.current], {})
    s:Begin()
    local l = s:Line({ text = "A group", id = "g", picked = false })
    s:End()
    DUI.Win.Parts.PickLine(l, true)
    L.picked(ns, l, "the pick")
    L.hovers(ns, l, l.hi, "its hover")
    R.noErrors()
end)

T.test("parts book: a mailbox tab takes the line, and rests as Daylight UI has it", function()
    local _, ns = R.load(MW.world({ letters = { { sender = "Thaxton Ashby", subject = "Hello" } } }))
    R.set(ns, "enabled", true)
    MW.Open()
    L.frame(30)
    local f = stub.mail.Window.frame
    T.truthy(f.tabs and #f.tabs > 0, "fixture: mail tabs")
    for _, b in ipairs(f.tabs) do
        T.near(b.lineRest:GetHeight(), L.px(b, 3), 1e-6, "a tab line's height")
        if b.picked then T.eq(b.line:GetNumPoints(), 1, "its line at rest") end
    end
    R.noErrors()
end)

-- With the JIT off, a refill of 120 spells costs 971000 Lua instructions, dressed 945500 (measured
-- 2026-12-21): the dressing adds about 48000, and the stub lays out less with the icon shells hidden.
local FILL_BUDGET = 1040000

T.test("parts book: 120 spells refill within the budget", function()
    local function measure(on)
        local book = BW.WarriorBook()
        for i = 1, 111 do
            table.insert(book.lines[2].items, { name = "Spell " .. i, sub = "Rank 1", spellID = 50000 + i, icon = 21 })
        end
        load(on, { book = book })
        local p = page("spells")
        local n = L.count(function() stub.book.Spells.Fill(p, true) end)
        R.noErrors()
        return n, #cells(p)
    end
    local b = measure(true)
    local a, shown = measure(false)
    print(("    a refill of %d spells: %d off, %d dressed"):format(shown, a, b))
    T.truthy(b <= FILL_BUDGET, "within " .. FILL_BUDGET .. ": " .. b)
end)
