local stub = require("stub")
local R = require("reach")
local PW = require("craftworld")
local NW = require("npcworld")
local L = require("parts_lists")
require("former_look").Use()

-- The Professions window's parts (docs/tasks/p3-parts-lists.yaml): tabs, skill bar, search, chips,
-- headings, rows, the pick, the recipe's tiles, the footer, the abilities row and the docked pane.

local function load(on, spec)
    local DUI, ns = R.load(PW.world(spec or {}))
    L.ns = ns
    if on then R.set(ns, "enabled", true) end
    return DUI, ns
end

local function open()
    PW.Open(197)
    L.frame(30)
    return stub.craft.Window.frame.pages.recipes, stub.craft
end

T.test("parts lists: the shared parts' layers and their shipped values", function()
    local _, ns = load()
    local d = ns.DEFAULTS.windows
    T.near(d.hoverAlpha, 0.12, 1e-9)
    T.eq(d.hoverSource, "class")
    T.near(d.buttonAlpha, 0.85, 1e-9)
    T.near(d.buttonEdgeAlpha, 0.45, 1e-9)
    T.near(d.tileAlpha, 0.10, 1e-9)
    T.eq(d.raritySize, 2)
    T.eq(d.searchFocusSource, "class")
    T.near(d.slotWellAlpha, 0.85, 1e-9)
end)

T.test("parts lists: the recipe list's headings, rows, hover and pick; a pick crafts nothing", function()
    local _, ns = load(true)
    local page, n = open()
    local stack = page.list.stack
    T.eq(#L.sections(stack), 2, "fixture: two headings")
    for _, s in ipairs(L.sections(stack)) do L.section(ns, s, "heading") end
    local first = stack and n.List.lines[n.Window.Picked()]
    L.picked(ns, first, "the first recipe")
    local other = L.line(stack, "Bolt of Linen Cloth")
    other:GetScript("OnClick")(other, "LeftButton")
    L.picked(ns, other, "the picked recipe")
    T.eq(first.pick:IsShown(), false, "off the first")
    T.near(R.vc(first.pick)[4], 0.16, 1e-6, "whose wash is Daylight UI's again")
    T.near(first.pickEdge:GetWidth(), 2, 1e-6, "and its edge")
    L.frame(30)
    L.picked(ns, other, "at rest")
    T.eq(#PW.Calls("CraftRecipe"), 0)
    L.hovers(ns, first, first.hi, "a row")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts lists: a row's difficulty, count and icon frame stay Daylight UI's", function()
    local _, ns = load()
    local page = open()
    local function read()
        local out = {}
        for i, l in ipairs(L.lines(page.list.stack)) do
            out[i] = { l.name:GetText(), { l.name:GetTextColor() }, l.value:GetText(), { l.value:GetTextColor() }, R.vc(l.edge) }
        end
        return out
    end
    local before = read()
    R.set(ns, "enabled", true)
    T.deq(read(), before)
end)

T.test("parts lists: the search box takes the housing and the sweep, and still filters and clears", function()
    local _, ns = load(true)
    local page = open()
    local e = page.list.search
    L.search(ns, e, "search")
    e:SetText("linen")
    L.frame(2)
    T.eq(#L.lines(page.list.stack), 2, "Bolt of Linen Cloth and Brown Linen Shirt")
    for _, s in ipairs(L.sections(page.list.stack)) do L.section(ns, s, "heading, filtered") end
    e.clear:GetScript("OnClick")(e.clear)
    L.frame(2)
    T.eq(#L.lines(page.list.stack), 4, "cleared")
    R.noErrors()
end)

T.test("parts lists: a chip wears the seal, filters, and keeps its size", function()
    local _, ns = load()
    local page = open()
    local b = page.list.mats
    local w, h = b:GetSize()
    R.set(ns, "enabled", true)
    local o = ns.Windows.Chip(b)
    for _, k in ipairs({ "base", "bg", "edge", "lit" }) do T.eq(b[k]:IsShown(), false, "Daylight UI's " .. k .. " hidden") end
    T.near(b:GetWidth(), w, 1e-9)
    T.near(b:GetHeight(), h, 1e-9)
    T.truthy(o.seal.top:IsShown(), "the seal's outline")
    T.falsy(o.core:IsShown(), "empty while off")
    b:Click()
    L.frame(30)
    T.eq(stub.craft.List.chipOn.mats, true, "filtering")
    L.paints(o.core, R.classColor(ns), 1, "the seal's core")
    R.near(R.vc(o.edges.top), R.classColor(ns), "border")
    R.near({ b.text:GetTextColor() }, ns.Style.PANEL.text, "the light ink")
    b:Click()
    L.frame(30)
    T.falsy(o.core:IsShown(), "empty again")
    R.near(R.vc(o.edges.top), ns.Style.FUSE.edge, "border at rest")
    R.noErrors()
end)

T.test("parts lists: a chip border at 0 stays hidden at rest, hovered and picked; at 40 it stays 40", function()
    local _, ns = load(true)
    local page = open()
    local b = page.list.mats
    local o = ns.Windows.Chip(b)
    for _, a in ipairs({ 0, 0.4 }) do
        R.set(ns, "searchEdgeAlpha", a)
        local function check(what)
            for _, k in ipairs({ "top", "bottom", "left", "right" }) do
                local t = o.edges[k]
                T.eq(t:IsShown(), a > 0, a .. ", " .. what .. ": " .. k)
                if a > 0 then T.near(R.vc(t)[4], a, 1e-6, a .. ", " .. what .. ": opacity") end
            end
        end
        check("at rest")
        b:GetScript("OnEnter")(b)
        L.frame(30)
        T.truthy(b.glow > 0.9, "fixture: hovered")
        check("hovered")
        b:Click()
        L.frame(30)
        T.truthy(b.fill > 0.9, "fixture: picked")
        check("picked")
        b:GetScript("OnLeave")(b)
        L.frame(30)
        check("picked, left")
        b:Click()
        L.frame(30)
    end
    R.noErrors()
end)

T.test("parts lists: a search, quantity or button border at 0 stays hidden under the pointer", function()
    local _, ns = load(true)
    local page, n = open()
    for _, key in ipairs({ "fieldEdgeAlpha", "buttonEdgeAlpha", "litAlpha",
        "buttonPrimaryAlpha" }) do
        R.set(ns, key, 0)
    end
    local e, num, b = page.list.search, n.Make.box.num, n.Make.foot.buttons[2]
    for _, box in ipairs({ e, num }) do
        box.IsMouseOver = function() return true end
        box.Paint()
        T.eq(ns.Windows.Field(box).hot, true, "fixture: hovered")
    end
    b.IsMouseOver = function() return true end
    b:GetScript("OnEnter")(b)
    for _, k in ipairs({ "top", "bottom", "left", "right" }) do
        T.falsy(ns.Windows.Field(e).edges[k]:IsShown(), "search " .. k)
        T.falsy(ns.Windows.Field(num).edges[k]:IsShown(), "quantity " .. k)
        T.falsy(L.housing(b).edges[k]:IsShown(), "button " .. k)
    end
    R.noErrors()
end)

T.test("parts lists: a search sweep stopped midway finishes once the box is dressed again", function()
    for _, key in ipairs({ "enabled", "craftOn" }) do
        for _, to in ipairs({ true, false }) do
            local _, ns = load(true)
            local page = open()
            local e = page.list.search
            local o = ns.Windows.Field(e)
            local what = key .. (to and ", opening" or ", closing")
            local step = L.stepper()
            e:SetFocus()
            if not o.m.on then e:GetScript("OnEditFocusGained")(e) end
            if not to then
                for _ = 1, 20 do step(0.03) end
                e:ClearFocus()
                if o.m.on then e:GetScript("OnEditFocusLost")(e) end
            end
            step(0.1)
            local k = o.m.k
            T.truthy(k > 0 and k < 1, what .. ": fixture, midway")
            R.set(ns, key, false)
            step(0.1)
            T.eq(o.m.k, k, what .. ": stopped")
            R.set(ns, key, true)
            L.frame(2)
            T.eq(o.m.on, to, what .. ": fixture, the focus did not change")
            for _ = 1, 20 do step(0.03) end
            T.eq(o.m.k, to and 1 or 0, what .. ": finished")
            T.isnil(o.m.dur, what .. ": at rest")
            R.noErrors()
        end
    end
end)

T.test("parts lists: the recipe page's rule, material tiles and 2 px rarity rings", function()
    local _, ns = load(true)
    local page, n = open()
    local s = L.sections(page.recipe.stack)
    T.truthy(#s >= 1, "fixture: Materials")
    L.section(ns, s[1], "Materials")
    T.truthy(#page.recipe.tiles >= 1, "fixture: a tile")
    for _, b in ipairs(page.recipe.tiles) do
        T.eq(b.bg:IsShown(), false, "Daylight UI's tile background hidden")
        T.eq(b.edge:IsShown(), false, "its ring hidden")
        local ring
        for _, t in ipairs({ b:GetRegions() }) do
            local layer, sub = t:GetDrawLayer()
            if t:GetObjectType() == "Texture" and t:IsShown() and layer == "OVERLAY" and sub == 1 then ring = ring or t end
        end
        T.truthy(ring, "PinnoUI's ring")
        R.near(R.vc(ring), { DaylightUI.Win.Parts.QualityColor(b.spec.quality) }, "in the item's quality color")
        T.near(ring:GetPoint(1) and select(5, ring:GetPoint(1)), L.px(b, 2), 1e-6, "2 px")
    end
    T.truthy(n)
    R.noErrors()
end)

T.test("parts lists: the footer's rule, buttons and quantity; Create makes the amount typed", function()
    local _, ns = load(true)
    local page, n = open()
    n.Window.Select(102)
    L.frame(5)
    local M = n.Make
    T.eq(M.foot.frame.line:IsShown(), false)
    L.paints(ns.Windows.Overlay(M.foot.frame.line), R.classColor(ns), 0.30, "footer rule")
    for i = 1, 2 do L.button(ns, M.foot.buttons[i], "footer button " .. i) end
    R.near(R.vc(L.housing(M.foot.buttons[1]).edges.top), ns.Style.WindowPigment(), "Create's top edge")
    L.button(ns, M.box.less, "less")
    L.button(ns, M.box.more, "more")
    local num = M.box.num
    local o = ns.Windows.Field(num)
    T.eq(num.bg:IsShown(), false, "the box's own background hidden")
    L.paints(o.edges.left, ns.Style.COMIC.ink, 1, "the quantity box's border")
    L.search(ns, num, "the quantity")
    M.box.more:Click()
    T.eq(num:GetText(), "2", "+ steps")
    M.foot.buttons[1]:Click()
    T.deq(PW.Calls("CraftRecipe"), { { 102, 2 } }, "one order, for the amount")
    T.truthy(page)

    -- The progress row Create swaps in.

    T.eq(M.row:IsShown(), true, "fixture: crafting")
    L.button(ns, M.row.stop, "Stop")
    T.eq(M.row.bar.track:IsShown(), false, "its bar's track")
    R.noErrors()
end)

T.test("parts lists: the skill bar takes the track and class pair at Daylight UI's height", function()
    local DUI, ns = load(true)
    open()
    local bar = stub.craft.Window.frame.skill
    T.eq(bar:GetHeight(), DUI.Widgets.BAR_H)
    T.eq(bar.track:IsShown(), false)
    L.paints(ns.Windows.StandIn(bar.track), ns.Style.Hex("777980"), 0.30, "track")
    local pair = ns.Style.WindowValues(function() end, (select(2, UnitClass("player")))).fill.pair
    local g = bar.fill.__gradient
    R.near({ g[2].r, g[2].g, g[2].b }, pair[2], "fill start")
    R.near({ g[3].r, g[3].g, g[3].b }, pair[1], "fill end")
    T.eq(bar:GetValue(), 148)
end)

T.test("parts lists: the profession tabs' line; a click opens the other profession once", function()
    local _, ns = load(true)
    open()
    local f = stub.craft.Window.frame
    local now, other
    for _, b in ipairs(f.tabs) do if b.picked then now = b else other = other or b end end
    L.tab(ns, now, "the open one")
    now:GetScript("OnEnter")(now)
    L.tab(ns, now, "hovered")
    now:GetScript("OnLeave")(now)
    stub.Advance(1)
    other:Click()
    T.eq(#PW.Calls("OpenTradeSkill"), 1)
    L.frame(30)
    for _, b in ipairs(f.tabs) do if b.picked then now = b end end
    L.tab(ns, now, "after the switch")
    R.noErrors()
end)

-- Real rectangles on f's tabs: each rest sits at the bottom of the window's header, as high as it is.
local function lay(f)
    f.GetTop = function() return 500 end
    f.GetLeft = function() return 0 end
    for i, b in ipairs(f.tabs) do
        local r = b.lineRest
        r.GetBottom = function() return 460 end
        r.GetTop = function(self) return 460 + self:GetHeight() end
        r.GetLeft = function() return i * 100 end
        r.GetRight = function() return i * 100 + 60 end
    end
end

T.test("parts lists: a tab line resized, or given back, travels at the height it has now", function()
    local DUI, ns = load(true)
    open()
    local f = stub.craft.Window.frame
    lay(f)
    local M = DUI.Motion
    local a, b = f.tabs[1], f.tabs[2]
    DUI.Win.PickTab(f, a.id)
    L.frame(30)
    local function travels(to, what)

        -- A direct pick, as the vendor's tabs make it: Win.PickTab would note the old spot itself.

        local from = a.picked and a or b
        from.Pick(false)
        to.Pick(true, true)
        local top, bottom, left = M.Stretching(to.line)
        T.truthy(top, what .. ": fixture, the line travels")
        T.truthy(math.abs(left) > 1, what .. ": from the other tab")
        T.near(top, 0, 1e-6, what .. ": its top")
        T.near(bottom, 0, 1e-6, what .. ": its bottom")
        L.frame(30)
    end
    travels(b, "as dressed")
    R.set(ns, "tabSize", 6)
    T.near(b.lineRest:GetHeight(), L.px(b, 6), 1e-6, "fixture: 6 px")
    travels(a, "resized")
    R.set(ns, "craftOn", false)
    T.near(a.lineRest:GetHeight(), 2, 1e-6, "fixture: Daylight UI's height back")
    travels(b, "given back")
    R.noErrors()
end)

T.test("parts lists: the abilities row's rule and icon housings; an ability still drags", function()
    local _, ns = load(true)
    open()
    local row = stub.craft.Spells.row
    T.eq(row.line:IsShown(), false)
    L.paints(ns.Windows.Overlay(row.line), R.classColor(ns), 0.30, "rule")
    local n = 0
    for _, b in ipairs(row.icons) do
        if b:IsShown() then
            n = n + 1
            T.eq(DaylightUI.Style.GetShell(b.well):IsShown(), false, "Daylight UI's icon shell hidden")
            L.paints(ns.Windows.IconHousing(b), ns.Style.GRAPHITE, 0.85, "housing")
        end
    end
    T.truthy(n > 0, "fixture: abilities")
    row.icons[1]:GetScript("OnDragStart")(row.icons[1])
    R.noErrors()
end)

T.test("parts lists: a docked pane takes the window body; what it holds is left alone", function()
    local _, ns = load(true)
    open()
    local W = stub.craft.Window
    local pane = W.Pane("Glowey's Recipes", 200)
    pane.GetHeight = function() return 560 end
    W.DockPanes()
    local inside = pane:CreateTexture(nil, "ARTWORK")
    inside:SetVertexColor(1, 0, 0, 1)
    L.frame(2)
    T.eq(DaylightUI.Style.GetShell(pane):IsShown(), false, "Daylight UI's shell hidden")
    local b = ns.Windows.Body(pane)
    T.truthy(b and b:IsShown(), "PinnoUI's body")
    T.near(R.vc(b.housing.well)[4], 0.75, 1e-6)
    T.deq(R.vc(inside), { 1, 0, 0, 1 })
    T.eq(pane:GetWidth(), 200)
    R.set(ns, "bodyAlpha", 0.5)
    T.near(R.vc(b.housing.well)[4], 0.5, 1e-6, "its opacity follows the shared background")
    R.set(ns, "craftOn", false)
    T.eq(DaylightUI.Style.GetShell(pane):IsShown(), true, "given back")
    T.falsy(b:IsShown())
    R.noErrors()
end)

T.test("parts lists: someone's linked recipes take the same parts", function()
    local _, ns = load(true)
    PW.state.linked, PW.state.linkedName, PW.state.linkedSkill = true, "Barry", 81
    PW.Open(197)
    L.frame(30)
    local page = stub.craft.View.page
    T.truthy(page and page:IsVisible(), "fixture: the linked window")
    L.section(ns, L.sections(page.stack)[1], "heading")
    T.truthy(ns.Windows.Field(page.search):IsShown())
    T.eq(page.bar.track:IsShown(), false)
    local l = L.lines(page.stack)[1]
    L.hovers(ns, l, l.hi, "a linked row")
    R.noErrors()
end)

T.test("parts lists: every setting reaches the open window at once", function()
    local _, ns = load(true)
    local page, n = open()
    local row = n.List.lines[n.Window.Picked()]
    R.set(ns, "washAlpha", 1)
    T.near(R.vc(row.pick)[4], 1, 1e-6, "wash at 100")
    R.set(ns, "washAlpha", 0)
    T.near(R.vc(row.pick)[4], 0, 1e-6, "wash at 0")
    R.set(ns, "washSize", 6)
    T.near(row.pickEdge:GetWidth(), L.px(row, 6), 1e-6, "edge 6 px")
    R.set(ns, "sectionAlpha", 0)
    T.falsy(ns.Windows.Overlay(L.sections(page.list.stack)[1].line):IsShown(), "section rule at 0")
    local o = L.housing(n.Make.foot.buttons[1])
    R.set(ns, "buttonAlpha", 1)
    T.near(R.vc(o.well)[4], 1, 1e-6, "button at 100")
    R.set(ns, "buttonAlpha", 0)
    T.falsy(o.well:IsShown(), "button at 0")
    local c = ns.Windows.Chip(page.list.skill)
    R.set(ns, "searchFocusAlpha", 0)
    T.falsy(c.seal.top:IsShown(), "seal at 0")
    T.near(select(4, page.list.skill.text:GetPoint(1)), 0, 1e-6, "and the word back in the middle")
    R.set(ns, "fieldEdgeAlpha", 0)
    T.falsy(ns.Windows.Field(n.Make.box.num).edges.top:IsShown(), "the quantity box's border at 0")
    R.set(ns, "slotWellAlpha", 0.5)
    local b = n.Spells.row.icons[1]
    T.near(R.vc(ns.Windows.IconHousing(b))[4], 0.5, 1e-6, "icon housing at 50")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts lists: the Professions window goes back as found", function()
    local _, ns = load()
    local page = open()
    page.list.mats:Click()
    L.frame(30)
    page.list.mats:Click()
    L.gives(ns, "craft", stub.craft.Window.frame, "Professions")
end)

T.test("parts lists: a page whose function is gone stays Daylight UI's, and is taken up once it is back", function()
    local _, ns = load()
    local page = open()
    local at = stub.craft.Recipe
    local fill = at.Fill
    at.Fill = nil
    R.set(ns, "enabled", true)
    T.isnil(ns.Windows.ListHooks().crecipe)
    T.eq(page.recipe.tiles[1].bg:IsShown(), true, "Daylight UI's tiles")
    L.section(ns, L.sections(page.list.stack)[1], "heading")
    at.Fill = fill
    DaylightUI.Win.Repaint(stub.craft.Window.frame)
    L.frame(2)
    T.truthy(ns.Windows.ListHooks().crecipe)
    T.eq(page.recipe.tiles[1].bg:IsShown(), false, "dressed")
    R.noErrors()
end)

T.test("parts lists: the vendor's search takes the same field in the NPC window's layers", function()
    local _, ns = R.load(NW.world({}))
    L.ns = ns
    R.set(ns, "enabled", true)
    NW.Merchant({ junk = 2 })
    L.frame(30)
    local page = DaylightUINpc.pages.shop
    L.search(ns, page.search, "the shelf's search")
    R.set(ns, "searchAlpha", 0)
    T.falsy(ns.Windows.Field(page.search).well:IsShown(), "its housing at 0")
    page.tabBack:GetScript("OnClick")(page.tabBack)
    L.frame(30)
    T.eq(page.search:IsShown(), false, "Buy back has no search")
    R.set(ns, "npcOn", false)
    T.eq(page.search.bg:IsShown(), true, "given back")
    T.falsy(ns.Windows.Field(page.search):IsShown())
    R.noErrors()
end)

-- With the JIT off, Daylight UI's own work and the dressed work on 400 recipes (measured 2026-12-21):
-- a list drawn whole 4316100 and 4425300, a pick 194500 and 228800. A pick with the typing box of Study 071: 254500 (2026-12-28).
local RENDER_BUDGET, PICK_BUDGET = 4870000, 260000

T.test("parts lists: 400 recipes draw and pick within their budgets", function()
    local recipes, bags = {}, { [2589] = 5 }
    for i = 1, 400 do
        recipes[i] = { id = 1000 + i, name = "Recipe " .. i, cat = i % 2 == 0 and 10 or 11, difficulty = i % 4,
            mats = { { 2589, 1 } }, out = 2996, quality = 1 }
    end
    local function measure(on)
        load(on, { bags = bags, profs = { { name = "Tailoring", skillLine = 197, icon = 136249, spellID = 3908, rank = 148,
            max = 225, recipes = recipes } } })
        local page, n = open()
        T.eq(#L.lines(page.list.stack), 400, "fixture: 400 rows")
        local draw = L.count(function() n.List.Render(page.list, true) end)
        local click = L.line(page.list.stack, "Recipe 7")
        local pick = L.count(function() click:GetScript("OnClick")(click, "LeftButton") end)
        R.noErrors()
        return draw, pick
    end
    local d0, p0 = measure(false)
    local d1, p1 = measure(true)
    print(("    400 recipes: a draw %d off, %d dressed; a pick %d off, %d dressed"):format(d0, d1, p0, p1))
    T.truthy(d1 <= RENDER_BUDGET, "a draw within " .. RENDER_BUDGET .. ": " .. d1)
    T.truthy(p1 <= PICK_BUDGET, "a pick within " .. PICK_BUDGET .. ": " .. p1)
end)
