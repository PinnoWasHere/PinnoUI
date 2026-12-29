local stub = require("stub")
local R = require("reach")
local BW = require("bagworld")
local L = require("parts_lists")
require("former_look").Use()

local Rec = require("bag_recorder")

-- The bags in a fight, and what 200 slots cost (docs/tasks/p3-parts-bags.yaml). In a fight PinnoUI may
-- only color, fade, show and hide its own textures on a slot: bag_recorder.lua names every other call.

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
    T.eq(table.concat(Rec.Bad(calls), "\n"), "", "PinnoUI on a slot in a fight")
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

test("the recorder names each call on a slot, a piece of one, and through a wrapper", function()
    local _, ns = load("list")
    R.set(ns, "enabled", true)
    BW.OpenBags()
    L.frame(30)
    local b, K = slotAt(0, 1), ns.Windows.Kit
    local rec = ns.Windows.BagSlot(b)
    local function seen(fn)
        Rec.Start()
        stub.combat = true
        local ok, err = pcall(fn)
        stub.combat = false
        local bad = table.concat(Rec.Bad(Rec.Stop()), "\n")
        T.truthy(ok, tostring(err))
        return bad
    end
    T.truthy(seen(function() ns.Render.Solid(b, "ARTWORK") end):find("slot:CreateTexture by Render.lua", 1, true), "a texture made")
    T.truthy(seen(function() K.LayStrips(rec.edges, b, 9) end):find("own:SetPoint by Windows.lua", 1, true), "a place")
    T.truthy(seen(function() K.Try(b.dluiRow.hi.Hide, b.dluiRow.hi) end):find("piece:Hide by Daylight.lua", 1, true),
        "a piece two frames deep, through its hooks")
    T.truthy(seen(function() K.Try(stub.bags.Items.Ring, stub.bags.Items.Parts(b), { 1, 0, 0 }) end)
        :find("through another's code", 1, true), "a painter of Daylight UI's called by PinnoUI")
    T.truthy(seen(function() K.Try(b.Cooldown.GetCountdownFontString, b.Cooldown) end)
        :find("piece:GetCountdownFontString", 1, true), "a method stored on a piece")
    b.dluiRow.Mine = function() end
    T.truthy(seen(function() K.Try(b.dluiRow.Mine, b.dluiRow) end):find("piece:Mine", 1, true), "one stored later")
    T.truthy(seen(function() K.Try(CreateFrame, "Frame", nil, b.dluiRow) end):find("piece:CreateFrame", 1, true), "a frame made")
    T.truthy(seen(function()
        local made = CreateFrame("ItemButton", nil, stub.bags.Bags.holders[0], "ContainerFrameItemButtonTemplate")
        K.Try(made.SetAlpha, made, 0.5)
    end):find("slot:SetAlpha", 1, true), "a slot made since")
    T.eq(seen(function()
        stub.bags.Items.Ring(stub.bags.Items.Parts(b), { 1, 0, 0 })
        rec.well:SetAlpha(1)
    end), "", "Daylight UI's own calls and PinnoUI's colors pass")
end)

test("loot, hover, a lit bag, a rule's hover, a scroll and a lock only color what is there", function()
    for _, view in ipairs(VIEWS) do
        for _, open in ipairs({ false, true }) do
            local what = view .. (open and ", plain slots" or "")
            local _, ns = load(view, open)
            R.set(ns, "enabled", true)
            DaylightUI:Set("Bags", "showSlots", true)
            BW.OpenBags()
            BW.OpenBank()
            L.frame(30)
            local f = DaylightUIBag
            local b = slotAt(0, 3)
            local rec = ns.Windows.BagSlot(b)
            fight(function()
                BW.state.items[0][3] = item(4, 333)
                BW.state.items[0][1] = nil
                stub.FireEvent("BAG_UPDATE", 0)
                stub.FireEvent("BAG_UPDATE_DELAYED")
                L.frame(10)
                R.near(R.vc(rec.edges.top), { 0.4, 0.5, 0.9 }, what .. ": loot in a fight takes its color")
                R.near(R.vc(ns.Windows.BagSlot(slotAt(0, 1)).edges.top), ns.Style.GRAPHITE, what .. ": an emptied slot too")
                enter(b)
                L.frame(30)
                R.near(R.vc(rec.edges.top), R.classColor(ns), what .. ": hover")
                leave(b)
                L.frame(30)
                for _, s in ipairs(f.set.Slots()) do
                    enter(s.button)
                    L.frame(2)
                    leave(s.button)
                end
                L.frame(30)
                local strip = stub.bags.Slots.strip
                enter(strip.slots[1])
                L.frame(5)
                leave(strip.slots[1])
                for _, h in ipairs(f.headings or {}) do
                    if h:IsShown() then
                        enter(h)
                        leave(h)
                    end
                end
                stub.FireEvent("ITEM_LOCK_CHANGED", 0, 2)
                L.frame(5)
            end)
            T.eq(ns.Windows.Pending(), 0, what .. ": nothing owed")
            dressed(ns, slotAt(0, 3), what .. ": after the fight")
        end
    end
end)

test("a list row shows Daylight UI's own hover in the layer's color in a fight, and PinnoUI's before and after", function()
    for _, open in ipairs({ false, true }) do
        local _, ns = load("list", open)
        R.set(ns, "enabled", true)
        BW.OpenBags()
        L.frame(30)
        local b, under = slotAt(0, 1), slotAt(0, 4)
        local hi, held = watchFill(b.dluiRow.hi), watchFill(under.dluiRow.hi)
        L.hovers(ns, b, hi, "before")
        enter(under)
        L.frame(30)
        fight(function()
            T.eq(held:IsShown(), true, "the row under the pointer: Daylight UI's wash as the fight starts")
            T.near(held:GetAlpha(), held.lightTop, 1e-6, "at its own strength")
            tinted(held, R.classColor(ns), 0.12, "the row under the pointer")
            T.eq(ns.Windows.StandIn(held):IsShown(), false, "PinnoUI's gone")
            leave(under)
            L.frame(30)
            T.eq(held:IsShown(), false, "left")
            enter(b)
            L.frame(30)
            T.eq(hi:IsShown(), true, "Daylight UI's own wash in the fight")
            T.near(hi:GetAlpha(), 1, 1e-6, "eased whole")
            tinted(hi, R.classColor(ns), 0.12, "a row hovered in the fight")
            T.eq(ns.Windows.StandIn(hi):IsShown(), false, "no wash of PinnoUI's")
        end)
        T.eq(hi:IsShown(), false, "taken again as the fight ends, the pointer still there")
        plainFill(hi, "after the fight")
        plainFill(held, "after the fight, the other row")
        L.paints(ns.Windows.StandIn(hi), R.classColor(ns), 0.12, "PinnoUI's wash")
        leave(b)
        L.frame(30)
        L.hovers(ns, under, held, "after")
        T.eq(ns.Windows.Pending(), 0)
    end
end)

test("a row's fill in a fight follows the layer, and goes back when the look goes off", function()
    for _, open in ipairs({ false, true }) do
        local _, ns = load("list", open)
        R.set(ns, "enabled", true)
        BW.OpenBags()
        L.frame(30)
        local b = slotAt(0, 1)
        local hi = watchFill(b.dluiRow.hi)
        R.set(ns, "hoverAlpha", 0)
        fight(function()
            enter(b)
            L.frame(30)
            tinted(hi, R.classColor(ns), 0, "opacity 0")
            leave(b)
            L.frame(30)
        end)
        plainFill(hi, "after the first fight")
        R.set(ns, "hoverAlpha", 0.5)
        fight(function()
            tinted(hi, R.classColor(ns), 0.5, "opacity 50%")
            ns.Daylight.SetOwn("windows.bagsOn", false)
            L.frame(5)
        end)
        L.frame(30)
        plainFill(hi, "Bags turned off in the fight")
        T.eq(ns.Windows.Pending(), 0, "nothing owed")

        -- A window that is off keeps Daylight UI's fill in a fight.

        fight(function()
            enter(b)
            L.frame(30)
            plainFill(hi, "off, in a fight")
            leave(b)
            L.frame(30)
        end)
        T.eq(ns.Windows.Pending(), 0, "nothing owed after it")
    end
end)

test("the look lost in a fight gives a row's fill back at its end", function()
    local DUI, ns = load("list")
    R.set(ns, "enabled", true)
    BW.OpenBags()
    L.frame(30)
    local hi = watchFill(slotAt(0, 1).dluiRow.hi)
    local was = DUI.API.minor
    fight(function()
        DUI.API.minor = 31
        ns.Windows.Apply()
        L.frame(5)
        T.eq(ns.Windows.State(), "off", "fixture: off")
        tinted(hi, R.classColor(ns), 0.12, "until the end")
    end)
    plainFill(hi, "given back")
    T.eq(ns.Windows.Pending(), 0)
    DUI.API.minor = was
end)

test("a row made in a fight keeps Daylight UI's fill until its end", function()
    local _, ns = load("grid", true)
    R.set(ns, "enabled", true)
    BW.OpenBags()
    L.frame(30)
    local b = slotAt(0, 1)
    T.isnil(b.dluiRow, "fixture: no row yet")
    local hi
    fight(function()
        DaylightUI:Set("Bags", "view", "list")
        stub.bags.Window.Relayout(DaylightUIBag)
        L.frame(30)
        T.truthy(b.dluiRow, "fixture: a row made in the fight")
        hi = watchFill(b.dluiRow.hi)
        enter(b)
        L.frame(30)
        T.eq(hi:IsShown(), true, "lit")
        plainFill(hi, "in the fight")
        leave(b)
        L.frame(30)
    end)
    plainFill(hi, "after it")
    L.hovers(ns, b, hi, "after")
    T.eq(ns.Windows.Pending(), 0)
end)

test("on a Daylight UI not tested on, the slots are Daylight UI's and nothing of PinnoUI's touches one in a fight", function()
    local _, ns = load("list", true, "3.5.0")
    R.set(ns, "enabled", true)
    BW.OpenBags()
    L.frame(30)
    local b = slotAt(0, 1)
    T.isnil(ns.Windows.BagSlot(b), "not dressed")
    fight(function()
        enter(b)
        L.frame(30)
        T.eq(b.dluiRow.hi:IsShown(), true, "Daylight UI's own hover")
        leave(b)
        L.frame(30)
    end)
end)

-- Daylight UI 3.0.5: the search box can be hidden with the filters in its place, and a heading's right-click at the bank moves its group.
test("a hidden search box and a group moved to the bank keep the slots' look, in and after a fight, and go back", function()
    for _, view in ipairs({ "categories", "list" }) do
        local DUI, ns = load(view, true)
        if DUI:Get("Bags", "groupMove") == nil then return end
        DaylightUI:Set("Bags", "groupMove", true)
        BW.OpenBank()
        BW.OpenBags()
        L.frame(30)
        local f, bank = DaylightUIBag, DaylightUIBank
        R.set(ns, "enabled", true)
        L.frame(30)
        local b = slotAt(0, 1)
        dressed(ns, b, view)

        bank.search:SetFocus()
        bank.search:SetText("a")
        L.frame(30)
        T.truthy(bank.moveShown, "fixture: the bank's move button")
        L.button(ns, bank.moveShown, view .. ": the bank's move button")
        bank.search:SetText("")
        bank.search:ClearFocus()
        L.frame(30)

        fight(function()
            DaylightUI:Set("Bags", "showSearch", false)
            stub.bags.Window.Relayout(f)
            L.frame(30)
            dressed(ns, b, view .. ": in the fight")
        end)
        L.frame(30)
        T.falsy(f.search:IsVisible(), "fixture: the box is hidden")
        dressed(ns, b, view .. ": after it")
        for _, c in ipairs(f.chips) do if c.picked then L.tab(ns, c, view .. ": the picked filter in the box's place") end end

        local heading
        for _, h in ipairs(f.headings or {}) do
            if h:IsShown() and #stub.bags.Move.GroupItems(f, h.key) > 0 then heading = heading or h end
        end
        local used = 0
        C_Container.UseContainerItem = function() used = used + 1 end
        if view == "categories" then
            T.truthy(heading, "fixture: a group with items")
            heading:GetScript("OnClick")(heading, "RightButton")
            L.frame(60)
            T.truthy(used > 0, "the group moves")
        end
        T.eq(ns.Windows.Pending(), 0, view)
        DaylightUI:Set("Bags", "showSearch", true)
        R.set(ns, "enabled", false)
        L.frame(30)
        T.isnil((next(ns.Windows.Kit.held)), view .. ": nothing held")
        R.noErrors()
    end
end)

test("a layout after PinnoUI heard the fight start takes no wash back", function()
    local _, ns = load("list", true)
    R.set(ns, "enabled", true)
    BW.OpenBags()
    L.frame(30)
    local b = slotAt(0, 1)

    -- The lockdown comes on after PLAYER_REGEN_DISABLED, and another addon's handler lays the bags out in it.

    _G.InCombatLockdown = function() return stub.combat and not stub.enteringCombat end
    local late = CreateFrame("Frame")
    late:RegisterEvent("PLAYER_REGEN_DISABLED")
    late:SetScript("OnEvent", function() stub.bags.Window.Relayout(DaylightUIBag) end)
    fight(function()
        enter(b)
        L.frame(30)
        T.eq(b.dluiRow.hi:IsShown(), true, "Daylight UI's own hover")
        leave(b)
        L.frame(30)
    end)
    _G.InCombatLockdown = function() return stub.combat end
    late:UnregisterAllEvents()
    L.hovers(ns, b, b.dluiRow.hi, "after")
end)

test("bags first opened during a fight wear the look, in each view", function()
    for _, view in ipairs(VIEWS) do
        for _, open in ipairs({ false, true }) do
            local what = view .. (open and ", plain slots" or "")
            local _, ns = load(view, open)

            -- Turned on with the bags closed, and a fight at once: no timer dressed them.

            DaylightUI:Set("Bags", "showSlots", true)
            T.truthy(ns.Daylight.SetOwn("windows.enabled", true))
            T.eq(DaylightUIBag:IsShown(), false, "fixture: closed")
            local bound
            DaylightUIBag:HookScript("OnShow", function(self) bound = not pcall(self.SetHeight, self, self:GetHeight()) end)
            fight(function()
                BW.OpenBagsInFight()
                L.frame(30)
                T.truthy(DaylightUIBag:IsShown(), "fixture: open")
                T.eq(bound, not open, "fixture: the lockdown binds what opening runs")
                local b = slotAt(0, 1)
                R.near(R.vc(dressed(ns, b, what).edges.top), { 0.1 * 3, 0.5, 0.9 }, what .. ": in its item's color")
                if view == "list" then
                    enter(b)
                    L.frame(30)
                    T.eq(b.dluiRow.hi:IsShown(), true, what .. ": Daylight UI's own hover")
                    leave(b)
                    L.frame(30)
                end
            end)
            T.eq(ns.Windows.Pending(), 0, what)
        end
    end
end)

test("a slot made in a fight waits for its end, and wears Daylight UI's look until then", function()
    local _, ns = load("grid")
    R.set(ns, "enabled", true)
    BW.OpenBags()
    L.frame(30)
    local holder, made = stub.bags.Bags.holders[0], nil
    fight(function()
        made = CreateFrame("ItemButton", nil, holder, "ContainerFrameItemButtonTemplate")
        made:SetID(1)
        stub.bags.Items.Dress(made)
        stub.bags.Items.Fill(made)
        L.frame(5)
        T.isnil(ns.Windows.BagSlot(made), "left alone")
        T.truthy(DaylightUI.Style.GetShell(made):IsShown(), "Daylight UI's ring")
        stub.bags.Bags.twins[0] = { made }
    end)
    dressed(ns, made, "as the fight ends")
end)

test("a setting changed in a fight lands at its end", function()
    local _, ns = load("grid")
    R.set(ns, "enabled", true)
    BW.OpenBags()
    L.frame(30)
    local b = slotAt(0, 1)
    local rec = ns.Windows.BagSlot(b)
    fight(function()
        ns.Daylight.SetOwn("windows.raritySize", 4)
        ns.Daylight.SetOwn("windows.slotWellAlpha", 0.4)
        L.frame(5)
    end)
    edgesAt(rec, b, 4, "4 px")
    T.near(R.vc(rec.well)[4], 0.4, 1e-6, "40%")
end)

-- The bank-and-alts window on another saved list, as its picker shows one (Viewer.Show).
local function show(list)
    stub.bags.Saved.Show(list)
    stub.bags.Window.Relayout(DaylightUIBagViewer)
    stub.bags.Window.FillAll(DaylightUIBagViewer)
end

test("the saved bank laid out again in a fight has its older slots brought in line at its end", function()
    for _, view in ipairs(VIEWS) do
        local _, ns = load(view)
        R.set(ns, "enabled", true)
        for s = 1, 8 do BW.state.items[6][s] = item(s % 5, 600 + s) end
        BW.OpenBank()
        L.frame(30)
        BankFrame:Hide()
        stub.FireEvent("BANKFRAME_CLOSED")
        L.frame(30)
        stub.bags.Viewer.Open()
        L.frame(60)
        local f, large = DaylightUIBagViewer, stub.bags.Saved.view
        local count, last = #f.set.Slots(), f.set.Slots()[8].button
        local rec = ns.Windows.BagSlot(last)
        T.truthy(count >= 8 and rec, "fixture: a large bank, dressed")

        -- The larger bank's last buttons rest while the edge changes.

        show({ setmetatable({ size = 3 }, { __index = large[1] }) })
        L.frame(30)
        T.eq(#f.set.Slots(), 3, "fixture: a smaller one")
        R.set(ns, "raritySize", 4)
        L.frame(5)
        edgesAt(rec, last, 2, "fixture: a resting slot keeps its old edge")
        fight(function()
            show(large)
            L.frame(30)
            T.eq(#f.set.Slots(), count, "fixture: the large one again")
            T.truthy(ns.Windows.Pending() > 0, view .. ": owed")
        end)
        dressed(ns, last, view)
        edgesAt(rec, last, 4, view .. ": 4 px on a reused slot")
        T.eq(ns.Windows.Pending(), 0, view)
    end
end)

-- A large saved list seen with the windows off leaves its last rows with no slot (docs/tasks/bags-pooled-row-hover.yaml).
test("a row the viewer keeps with no slot of its own hovers in the layer's color in a fight", function()
    for _, look in ipairs({ { 0.12 }, { 0 }, { 0.3, { 0.1, 0.8, 0.2 } } }) do
        local what = "opacity " .. look[1]
        local _, ns = load("list")
        for s = 1, 8 do BW.state.items[6][s] = item(s % 5, 600 + s) end
        BW.OpenBank()
        L.frame(30)
        BankFrame:Hide()
        stub.FireEvent("BANKFRAME_CLOSED")
        L.frame(30)
        stub.bags.Viewer.Open()
        L.frame(60)
        local f, large = DaylightUIBagViewer, stub.bags.Saved.view
        local last = f.set.Slots()[8].button
        local hi = watchFill(last.dluiRow.hi)
        show({ setmetatable({ size = 3 }, { __index = large[1] }) })
        L.frame(30)
        R.set(ns, "hoverAlpha", look[1])
        if look[2] then
            R.set(ns, "hoverSource", "custom")
            R.set(ns, "hoverColor", look[2])
        end
        R.set(ns, "enabled", true)
        L.frame(30)
        fight(function()
            show(large)
            L.frame(30)
            T.eq(f.set.Slots()[8].button, last, "fixture: the same button")
            tinted(hi, look[2] or R.classColor(ns), look[1], what)
        end)
        plainFill(hi, what .. ": after the fight")
        L.frame(30)
        fight(function()
            tinted(hi, look[2] or R.classColor(ns), look[1], what .. ": the next fight")
            ns.Daylight.SetOwn("windows.viewerOn", false)
            L.frame(5)
        end)
        L.frame(30)
        plainFill(hi, what .. ": the viewer's switch off")
        T.eq(ns.Windows.Pending(), 0, what)
        R.set(ns, "enabled", false)
        L.frame(5)
        plainFill(hi, what .. ": the windows off")
    end
end)

test("the look lost in a fight leaves each slot whole, and goes back at its end", function()
    for _, view in ipairs({ "grid", "list" }) do
        local DUI, ns = load(view)
        R.set(ns, "enabled", true)
        BW.OpenBags()
        L.frame(30)
        local b = slotAt(0, 1)
        local rec = ns.Windows.BagSlot(b)
        local was = DUI.API.minor
        fight(function()
            DUI.API.minor = 31
            stub.bags.Window.FillAll(DaylightUIBag)
            ns.Windows.Apply()
            L.frame(5)
            T.eq(ns.Windows.State(), "off", "fixture: off")
            T.eq(rec.shell:IsShown() or rec.well:IsShown(), true, view .. ": a slot never loses both looks")
        end)
        T.eq(rec.shell:IsShown(), true, view .. ": Daylight UI's ring")
        T.eq(rec.well:IsShown(), false, view .. ": no housing")
        for _, k in ipairs(SIDES) do T.eq(rec.edges[k]:IsShown(), false, view .. ": no edge") end
        T.eq(ns.Windows.Pending(), 0, view)
        DUI.API.minor = was
    end
end)

-- Lua instructions with the JIT off, 200 slots of the bags, 150 of them filled.
-- Turning on is every window there: 50 hooks, each a search by Daylight UI of its modules (API.lua ours).
-- Turning on measured 9079700 and 9107700 on 2026-12-29 with the talents and the other window changes since: it differs from run to run. Plus 2 percent.
-- On Daylight UI 3.4 an opening measured 6335000 (7447500 with PinnoUI off, 6326700 on 3.1) and turning on 9839300. Plus 2 percent.
local OPEN_BUDGET, FILL_BUDGET, DRESS_BUDGET, STEP_BUDGET = 6462000, 1440000, 10036000, 376000

T.test("parts bags fight: 200 slots open, refresh and follow a slider within their budgets", function()
    local function measure(on)
        local _, ns = R.load(BW.world(), { bags = true })
        L.ns = ns
        DaylightUI:Set("Bags", "view", "grid")
        DaylightUI:Set("Bags", "bank.view", "grid")
        stub.RunTimers()
        for bag, size in pairs({ [0] = 40, 40, 40, 40, 40 }) do
            BW.state.sizes[bag], BW.state.items[bag] = size, {}
            for s = 1, 30 do BW.state.items[bag][s] = item(s % 5, bag * 100 + s) end
        end
        stub.bags.Window.Changed(DaylightUIBag)
        stub.RunTimers()
        ns.WindowButtons.SEARCH = 0     -- the look for older buttons is measured by itself (test_window_buttons_fix1)
        local dress = L.count(function() R.set(ns, "enabled", on) end)

        -- The closed windows are dressed a page a frame, in no set order: all of them before the opening.

        dress = dress + L.count(function() L.frame(3) end)
        T.eq(#DaylightUIBag.set.Slots() >= 200, true, "fixture: 200 slots")
        stub.bags.Window.MarkDirty(DaylightUIBag)
        local open = L.count(BW.OpenBags)
        local fill = L.count(function() stub.bags.Window.FillAll(DaylightUIBag) end)
        local drag = L.count(function() ns.Daylight.SetOwn("windows.slotWellAlpha", 0.5) end)
        R.noErrors()
        return open, fill, dress, drag
    end
    local o0, f0 = measure(false)
    local o1, f1, d1, s1 = measure(true)
    print(("    200 slots: open %d off, %d dressed; refresh %d off, %d dressed; turned on %d; a slider step %d"):format(o0, o1, f0, f1, d1, s1))
    T.truthy(o1 <= OPEN_BUDGET, "an opening within " .. OPEN_BUDGET .. ": " .. o1)
    T.truthy(f1 <= FILL_BUDGET, "a refresh within " .. FILL_BUDGET .. ": " .. f1)
    T.truthy(d1 <= DRESS_BUDGET, "turning on within " .. DRESS_BUDGET .. ": " .. d1)
    T.truthy(s1 <= STEP_BUDGET, "a slider step within " .. STEP_BUDGET .. ": " .. s1)
end)
