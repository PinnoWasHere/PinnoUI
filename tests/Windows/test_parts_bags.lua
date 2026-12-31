local stub = require("stub")
local R = require("reach")
local BW = require("bagworld")
local L = require("parts_lists")
require("former_look").Use()

-- The Bags, Bank and bank-and-alts windows' parts (docs/tasks/p3-parts-bags.yaml): slots, category
-- rules, list rows, the capacity bar, search, filters, tools, buttons, tabs and the strip of bags, in
-- all three views, given back exactly. test_parts_bags_fight holds the fights and the costs.

local VIEWS = { "grid", "categories", "list" }

local function load(on, view)
    local DUI, ns = R.load(BW.world(), { bags = true })
    L.ns = ns
    DaylightUI:Set("Bags", "view", view or "grid")
    DaylightUI:Set("Bags", "bank.view", view or "grid")
    stub.RunTimers()
    if on then R.set(ns, "enabled", true) end
    return DUI, ns
end

local function openBags()
    BW.OpenBags()
    L.frame(30)
    return DaylightUIBag
end

local function button(f, bag, slot)
    for _, s in ipairs(f.set.Slots()) do
        if s.bag == bag and s.button:GetID() == slot then return s.button end
    end
end

local function wears(ns, b, rgb, what)
    local rec = ns.Windows.BagSlot(b)
    T.truthy(rec, what .. ": dressed")
    T.eq(rec.shell:IsShown(), false, what .. ": Daylight UI's ring and backing hidden")
    L.paints(rec.well, ns.Style.GRAPHITE, 0.85, what .. ": housing")
    for _, k in ipairs({ "top", "bottom", "left", "right" }) do L.paints(rec.edges[k], rgb, 1, what .. ": edge " .. k) end
    local _, rel, _, _, y = rec.edges.top:GetPoint(2)
    T.eq(rel, b, what .. ": inside the slot's own rim")
    T.near(-y, L.px(b, 2), 1e-6, what .. ": 2 px")
    T.eq(rec.well:GetParent(), b, what .. ": the slot's own texture")
end

T.test("parts bags: the bags' layers and their shipped values", function()
    local _, ns = load()
    local d = ns.Style.WindowDefaults()
    T.near(d.slotWellAlpha, 0.85, 1e-9)
    T.near(d.groupRuleAlpha, 0.40, 1e-9)
    T.eq(d.sectionSize, 1)
    T.eq(d.litSource, "class")
end)

T.test("parts bags: every slot of the bags and the bank wears the housing and its quality edge, in each view", function()
    for _, view in ipairs(VIEWS) do
        local _, ns = load(true, view)
        local f = openBags()
        BW.OpenBank()
        L.frame(30)
        wears(ns, button(f, 0, 1), { 0.1 * 3, 0.5, 0.9 }, view .. ": a rare item")
        wears(ns, button(f, 0, 2), stub.bags.Items.POOR, view .. ": a poor one keeps Daylight UI's gray")
        wears(ns, button(f, 0, 3), ns.Style.GRAPHITE, view .. ": an empty slot, the same well")
        wears(ns, button(DaylightUIBank, 6, 1), { 0.1 * 2, 0.5, 0.9 }, view .. ": a bank slot")
        T.eq(ns.Windows.Pending(), 0, view)
        R.noErrors()
    end
end)

-- A copy of table t, its own tables copied too down to depth.
local function copy(t, depth)
    local out = {}
    for k, v in pairs(t) do
        if type(v) == "table" and depth > 0 and getmetatable(v) == nil then out[k] = copy(v, depth - 1) else out[k] = v end
    end
    return out
end

-- Every difference between two copies, both ways, as "path" lines.
local function differences(a, b, path, out)
    for k, v in pairs(a) do
        local w = b[k]
        local at = path .. "." .. tostring(k)
        if type(v) == "table" and type(w) == "table" and not rawequal(v, w) and getmetatable(v) == nil then
            differences(v, w, at, out)
        elseif not rawequal(v, w) then
            out[#out + 1] = at
        end
    end
    for k in pairs(b) do if a[k] == nil then out[#out + 1] = path .. "." .. tostring(k) .. " added" end end
    return out
end

-- A slot as it is: its attributes, every field of it, its scripts and anchors (fields of the fake
-- game's), and its art.
local function read(b)
    return { slot = copy(b, 2), icon = copy(b.icon, 2), count = copy(b.Count, 2), parent = b:GetParent(), level = b:GetFrameLevel() }
end

T.test("parts bags: a slot keeps its art, count, marks, scripts, place, fields and attributes", function()
    for _, view in ipairs(VIEWS) do
        local _, ns = load(false, view)
        local f = openBags()
        button(f, 0, 1):SetAttribute("type", "item")
        local before = {}
        for _, s in ipairs(f.set.Slots()) do before[s.button] = read(s.button) end
        T.eq(before[button(f, 0, 1)].slot.__attrs.type, "item", "fixture: attributes are read")
        local function same(what)
            for b, was in pairs(before) do
                T.eq(table.concat(differences(was, read(b), "slot", {}), ", "), "", view .. ", " .. what)
            end
        end
        R.set(ns, "enabled", true)
        same("dressed")
        R.set(ns, "raritySize", 4)
        same("a setting changed")
        R.set(ns, "enabled", false)
        same("given back")
    end
end)

T.test("parts bags: that snapshot sees a value overwritten, a field added or gone, and an attribute", function()
    load(false)
    local b = button(openBags(), 0, 1)
    b:SetAttribute("type", "item")
    local was = read(b)
    local function changed(fn)
        fn()
        return table.concat(differences(was, read(b), "slot", {}), ", ")
    end
    T.eq(changed(function() b:SetAttribute("type", "macro") end), "slot.slot.__attrs.type")
    b:SetAttribute("type", "item")
    T.eq(changed(function() b.dluiMine = 1 end), "slot.slot.dluiMine added")
    b.dluiMine = nil
    b.dluiMine = 1
    was = read(b)
    T.eq(changed(function() b.dluiMine = 2 end), "slot.slot.dluiMine")
    T.eq(changed(function() b.dluiMine = nil end), "slot.slot.dluiMine")
    b.dluiMine = 1
    T.eq(changed(function() end), "")
end)

T.test("parts bags: the lines between sections go with Daylight UI's own as the view changes", function()
    local _, ns = load(true, "grid")
    local f = openBags()
    local shown = 0
    local function check(what)
        shown = 0
        for i, l in ipairs(f.lines) do
            local o, h = ns.Windows.Overlay(l), ns.Windows.Kit.held[l]
            T.truthy(o and h, what .. ": line " .. i .. " held")
            T.eq(o:IsShown(), h.want, what .. ": line " .. i .. " as Daylight UI's")
            if h.want then shown = shown + 1 end
        end
    end
    T.truthy(#(f.lines or {}) > 0, "fixture: two sections")
    check("grid")
    T.truthy(shown > 0, "fixture: a line in the grid")
    for _, view in ipairs({ "categories", "grid", "list", "grid" }) do
        DaylightUI:Set("Bags", "view", view)
        L.frame(30)
        check(view)
        T.eq(shown > 0, view == "grid", view .. ": lines only in the grid")
        R.set(ns, "sectionAlpha", 0.7)
        check(view .. ", a layer changed")
    end
    R.noErrors()
end)

T.test("parts bags: each edge is measured again at every scale of the bags, the strip's too", function()
    local _, ns = load(false)
    local f = openBags()
    DaylightUI:Set("Bags", "showSlots", true)
    L.frame(30)
    R.set(ns, "enabled", true)
    local b, s = button(f, 0, 1), stub.bags.Slots.strip.slots[1]
    for _, scale in ipairs({ 1.3, 0.8, 1.1 }) do
        local was = f:GetEffectiveScale()
        DaylightUI:Set("Bags", "scale", scale)
        L.frame(30)
        T.truthy(math.abs(f:GetEffectiveScale() - was) > 0.01, "fixture: the scale changed")
        wears(ns, b, { 0.1 * 3, 0.5, 0.9 }, "a slot at " .. scale)
        wears(ns, s, stub.bags.Items.COMMON, "a bag of the strip at " .. scale)
    end
    R.noErrors()
end)

T.test("parts bags: the edge follows Daylight UI's cues in the class color: hover, a lit bag, and back", function()
    local _, ns = load(true)
    local f = openBags()
    local b = button(f, 0, 1)
    local edge = ns.Windows.BagSlot(b).edges.top
    local rare, accent = R.vc(edge), R.classColor(ns)
    b:GetScript("OnEnter")(b)
    L.frame(30)
    R.near(R.vc(edge), accent, "hovered")
    b:GetScript("OnLeave")(b)
    L.frame(30)
    R.near(R.vc(edge), rare, "left")
    stub.bags.Slots.Light(f.set.Slots(), 0)
    R.near(R.vc(edge), accent, "its bag hovered in the strip")
    R.near(R.vc(ns.Windows.BagSlot(button(f, 0, 3)).edges.top), accent, "an empty slot of it too")
    stub.bags.Slots.Light(f.set.Slots(), nil)
    R.near(R.vc(edge), rare, "unlit")
    BW.state.items[0][1].quality = 4
    stub.bags.Window.FillAll(f)
    R.near(R.vc(edge), { 0.4, 0.5, 0.9 }, "another item's quality")
    BW.state.items[0][1] = nil
    stub.bags.Window.FillAll(f)
    R.near(R.vc(edge), ns.Style.GRAPHITE, "emptied")
    R.noErrors()
end)

T.test("parts bags: a category's rule is its own color at 40%, 1 px; a folded one's is the layer's", function()
    local _, ns = load(true, "categories")
    local f = openBags()
    local n, seen = stub.bags, 0
    for _, h in ipairs(f.headings) do
        if h:IsShown() then
            local r, g, b = n.Categories.Color(h.key)
            T.eq(h.rule:IsShown(), false, h.key .. ": Daylight UI's rule hidden")
            local o = ns.Windows.Overlay(h.rule)
            L.paints(o, r and { r, g, b } or ns.Style.Accent(), 0.40, h.key)
            T.near(o:GetHeight(), L.px(h, 1), 1e-6, h.key .. ": 1 px")
            seen = seen + 1
        end
    end
    T.truthy(seen >= 2, "fixture: two groups")
    local h
    for _, x in ipairs(f.headings) do if x:IsShown() and n.Categories.Color(x.key) then h = x break end end
    local key = h.key
    h:GetScript("OnClick")(h, "LeftButton")
    L.frame(30)
    for _, x in ipairs(f.headings) do if x.key == key then h = x end end
    T.eq(h.folded, true, "fixture: folded")
    L.paints(ns.Windows.Overlay(h.rule), ns.Style.Hex("777980"), 0.40, "folded")
    h:GetScript("OnEnter")(h)
    L.paints(ns.Windows.Overlay(h.rule), ns.Style.Hex("777980"), 0.40, "folded, hovered")
    R.set(ns, "sectionSize", 3)
    T.near(ns.Windows.Overlay(h.rule):GetHeight(), L.px(h, 3), 1e-6, "3 px")
    R.set(ns, "groupRuleAlpha", 0)
    for _, x in ipairs(f.headings) do T.eq(ns.Windows.Overlay(x.rule):IsShown(), false, "none at 0") end
    R.noErrors()
end)

T.test("parts bags: list rows take the hover wash and keep their words; the column rule is the section's", function()
    local _, ns = load(true, "list")
    local f = openBags()
    local b = button(f, 0, 1)
    T.truthy(b.dluiRow and b.dluiRow:IsShown(), "fixture: a row")
    local name, ink = b.dluiRow.name:GetText(), { b.dluiRow.name:GetTextColor() }
    L.hovers(ns, b, b.dluiRow.hi, "a row")
    T.eq(b.dluiRow.name:GetText(), name)
    T.deq({ b.dluiRow.name:GetTextColor() }, ink)
    L.paints(ns.Windows.Overlay(f.listHead.rule), R.classColor(ns), 0.40, "column rule")
    R.noErrors()
end)

T.test("parts bags: the capacity bar keeps its height, takes the class pair, and still warns", function()
    local _, ns = load()
    local f = openBags()
    local h = f.freeBar:GetHeight()
    R.set(ns, "enabled", true)
    T.near(f.freeBar:GetHeight(), h, 1e-9, "its own height")
    T.eq(f.freeBar.track:IsShown(), false, "Daylight UI's track hidden")
    L.paints(ns.Windows.StandIn(f.freeBar.track), ns.Style.Hex("777980"), 0.30, "track")
    local pair = ns.Style.WindowValues(function() end, (select(2, UnitClass("player")))).fill.pair
    local g = f.freeBar.fill.__gradient
    T.near(g[2].r, pair[2][1], 1e-6, "from the class pair's end")
    T.near(g[3].r, pair[1][1], 1e-6, "to its start")
    for bag, size in pairs(BW.state.sizes) do
        if bag <= 5 then
            for s = 1, size do BW.state.items[bag][s] = BW.state.items[bag][s] or { iconFileID = 1, stackCount = 1, quality = 1,
                hyperlink = "|Hitem:1|h", itemID = 1 } end
        end
    end
    stub.bags.Window.UpdateFooter(f)
    local full = { f.freeBar.fill.__gradient[2].r, f.freeBar.fill.__gradient[2].g }
    T.truthy(full[1] > full[2], "full: red")
    R.set(ns, "bagsOn", false)
    T.near(f.freeBar.fill.__gradient[2].r, full[1], 1e-6, "Daylight UI's own warning")
    T.near(f.freeBar.fill.__gradient[2].g, full[2], 1e-6, "Daylight UI's own warning")
    R.noErrors()
end)

T.test("parts bags: search, filter words, tools and footer buttons", function()
    local _, ns = load(true)
    local f = openBags()
    L.search(ns, f.search, "search")
    f.search:SetFocus()
    f.search:SetText("quest")
    L.frame(30)
    T.truthy(f.match, "it still searches")
    local picked
    for _, c in ipairs(f.chips) do if c.picked then picked = c end end
    L.tab(ns, picked, "the picked filter")
    f.search:SetText("")
    L.button(ns, f.sellJunk, "Sell junk")
    L.button(ns, f.move, "the move button")

    local b = f.sort
    T.isnil(L.housing(b), "a tool stays bare")
    local rest = R.vc(b.icon)
    b:GetScript("OnEnter")(b)
    L.frame(30)
    R.near(R.vc(b.icon), R.classColor(ns), "a tool under the pointer")
    R.set(ns, "litSource", "custom")
    R.set(ns, "litColor", { 0.2, 0.9, 0.3 })
    R.near(R.vc(b.icon), { 0.2, 0.9, 0.3 }, "in a color of its own")
    b:GetScript("OnLeave")(b)
    L.frame(30)
    R.near(R.vc(b.icon), rest, "left")
    b:Click()
    stub.RunTimers()
    T.eq(BW.Calls("SortBags"), 1, "it still sorts")
    R.noErrors()
end)

T.test("parts bags: the bank's tabs take the 3 px line and still switch; its gold and buy buttons", function()
    local _, ns = load(true)
    BW.OpenBank()
    L.frame(30)
    local f = DaylightUIBank
    L.tab(ns, f.bankTabs[1], "Character")
    f.bankTabs[2]:GetScript("OnClick")(f.bankTabs[2])
    L.frame(30)
    L.tab(ns, f.bankTabs[2], "Account")
    T.eq(stub.bags.Bank.bankType, 2, "the account's bank shows")
    wears(ns, button(f, 12, 2), { 0.4, 0.5, 0.9 }, "a slot of it")
    L.button(ns, f.deposit, "Deposit")
    L.button(ns, f.withdraw, "Withdraw")
    T.truthy(L.housing(f.buyTab), "Buy tab")
    R.noErrors()
end)

T.test("parts bags: the strip of bags over the window wears the body and the slots' look", function()
    local _, ns = load(true)
    local f = openBags()
    DaylightUI:Set("Bags", "showSlots", true)
    L.frame(30)
    local strip = stub.bags.Slots.strip
    T.truthy(strip:IsShown(), "fixture: the strip")
    T.truthy(ns.Windows.Body(strip):IsShown(), "body")
    wears(ns, strip.slots[1], stub.bags.Items.COMMON, "a bag slot")
    R.set(ns, "bagsOn", false)
    T.eq(ns.Windows.Body(strip):IsShown(), false, "given back")
    T.eq(DaylightUI.Style.GetShell(strip):IsShown(), true)
    T.truthy(f)
    R.noErrors()
end)

T.test("parts bags: a setting reaches the open bags at once and closed ones before they open", function()
    local _, ns = load(true)
    local f = openBags()
    local rec = ns.Windows.BagSlot(button(f, 0, 1))
    R.set(ns, "slotWellAlpha", 0.3)
    T.near(R.vc(rec.well)[4], 0.3, 1e-6, "housing")
    R.set(ns, "raritySize", 4)
    T.near(-select(5, rec.edges.top:GetPoint(2)), L.px(rec.well:GetParent(), 4), 1e-6, "edge 4 px")
    R.set(ns, "rarityAlpha", 0)
    T.eq(rec.edges.top:IsShown(), false, "no edge at 0")
    CloseAllBags()
    L.frame(30)
    T.eq(f:IsShown(), false, "fixture: closed")
    R.set(ns, "slotWellAlpha", 0.6)
    L.frame(3)
    T.near(R.vc(rec.well)[4], 0.6, 1e-6, "dressed while closed")
    R.noErrors()
end)

T.test("parts bags: each window goes back exactly, in each view", function()
    for _, view in ipairs(VIEWS) do
        local _, ns = load(false, view)
        DaylightUI:Set("Bags", "showSlots", true)
        openBags()
        BW.OpenBank()
        L.gives(ns, "bags", DaylightUIBag, view .. " bags")
        L.gives(ns, "bank", DaylightUIBank, view .. " bank")
    end
end)

T.test("parts bags: the viewer's saved slots, tabs and give-back", function()
    local _, ns = load(true)
    BW.OpenBank()
    L.frame(30)
    BankFrame:Hide()
    stub.FireEvent("BANKFRAME_CLOSED")
    L.frame(30)
    stub.bags.Viewer.Open()
    L.frame(60)
    local f = DaylightUIBagViewer
    T.truthy(#f.set.Slots() > 0, "fixture: the bank was saved")
    local picked
    for _, t in ipairs(f.viewTabs) do if t.picked then picked = t end end
    L.tab(ns, picked, "the Bank tab")
    wears(ns, f.set.Slots()[1].button, { 0.1 * 2, 0.5, 0.9 }, "a saved item")
    R.set(ns, "enabled", false)
    L.gives(ns, "viewer", f, "viewer")
end)
