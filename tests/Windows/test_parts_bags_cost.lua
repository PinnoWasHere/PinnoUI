local stub = require("stub")
local R = require("reach")
local BW = require("bagworld")
local L = require("parts_lists")
require("former_look").Use()

-- What 200 slots of the bags cost (docs/tasks/p3-parts-bags.yaml).

local function item(q, id) return { iconFileID = id, stackCount = 1, quality = q, hyperlink = "|Hitem:" .. id .. "|h", itemID = id } end

-- Lua instructions with the JIT off, 200 slots of the bags, 150 of them filled.
-- Turning on is every window there: 50 hooks, each a search by Daylight UI of its modules (API.lua ours).
-- Turning on measured 9079700 and 9107700 on 2026-12-29 with the talents and the other window changes since: it differs from run to run. Plus 2 percent.
-- On Daylight UI 3.4 an opening measured 6335000 (7447500 with PenUltimate UI off, 6326700 on 3.1) and turning on 9839300. Plus 2 percent.
-- Turning on ranged from 9758700 to 10114000 in 16 runs on retail on 2026-12-30, versions 8 and 9 alike. The most, plus 2 percent.
local OPEN_BUDGET, FILL_BUDGET, DRESS_BUDGET, STEP_BUDGET = 6462000, 1440000, 10317000, 376000

T.test("parts bags: 200 slots open, refresh and follow a slider within their budgets", function()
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
