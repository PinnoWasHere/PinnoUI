local stub = require("stub")
local HW = require("hover_world")
local R = require("reach")

-- What the pointer over the bag slots costs PenUltimate UI, Bags and Tooltips on, 200 slots of which 150 are
-- filled (docs/tasks/bags-hover-lag.yaml): one slot entered, eased, left and eased back, and a sweep over
-- 20 slots in 10 frames of 1/60 s with its eases run out. Lua instructions in PenUltimate UI's own files with
-- the JIT off, and its calls on the client's widgets. Budgets are the measure plus a fifth.
--
-- Measured 2026-12-21, before and after:
--   Shelf and grid  a slot 260194 to 41140, a sweep 394602 to 129343, calls 1999 to 1059
--   List            a slot 267729 to 47455, a sweep 466693 to 194364, calls 2370 to 1430
-- Daylight UI's own share of the sweep is 829000 to 855000 instructions, and 15600 to 16000 calls.
-- Measured 2026-12-28 with the comic tooltip (TipLook.lua: a header band, its title and tags, drawn on each fill):
--   Shelf and grid  a sweep 190448, calls 1979
--   List            a sweep 247202, calls 2381
-- Measured 2026-12-31 with what the game hides of a name in a raid asked on each fill (TipLook.lua), budgets the measure plus 2%:
--   Shelf and grid  a sweep 234598
--   List            a sweep 297432

local BUDGET = {
    categories = { slot = 49400, sweep = 239300, calls = 2370 },
    grid = { slot = 49400, sweep = 239300, calls = 2370 },
    list = { slot = 57000, sweep = 303400, calls = 2860 },
}

for _, view in ipairs({ "categories", "grid", "list" }) do
    T.test("bags hover: a slot crossed and a sweep over 20 stay in budget, " .. view, function()
        local budget = BUDGET[view]
        HW.load(view, { bags = true, tooltips = true })
        T.truthy(HW.ns.Windows.BagSlot(HW.slots[1].button), "fixture: the slots dressed")
        T.eq(HW.ns.Tooltips.State(), "on", "fixture: the tooltips dressed")
        HW.sweep(20, 10)
        local slot = HW.cost(function() HW.cross(HW.slots[60]) end)
        local sweep = HW.cost(function() HW.sweep(20, 10, nil, 30) end)
        local calls = HW.calls(function() HW.sweep(20, 10, nil, 30) end)
        print(("    %s: a slot %d (Daylight UI %d); a sweep %d (%d), widget calls %d (%d)"):format(view, slot.ours,
            slot.daylight, sweep.ours, sweep.daylight, calls.ours.all, calls.daylight.all))
        T.truthy(slot.ours <= budget.slot, "a slot within " .. budget.slot .. ": " .. slot.ours)
        T.truthy(sweep.ours <= budget.sweep, "a sweep within " .. budget.sweep .. ": " .. sweep.ours)
        T.truthy(calls.ours.all <= budget.calls, "calls within " .. budget.calls .. ": " .. calls.ours.all)
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    end)
end

-- The edge's color is written on each step that changes it and no other: Daylight UI's own mix.
T.test("bags hover: the edge eases every frame to the highlight and back, and nothing else is drawn again", function()
    local ns, slots = HW.load("grid", { bags = true })
    local b = slots[3].button
    local rec = ns.Windows.BagSlot(b)
    local function red() return (rec.edges.top:GetVertexColor()) end
    local rest = red()
    local shows, wells = 0, 0
    hooksecurefunc(rec.edges.top, "Show", function() shows = shows + 1 end)
    hooksecurefunc(rec.well, "SetVertexColor", function() wells = wells + 1 end)
    HW.enter(slots[3], true)
    local steps, last = 0, red()
    for _ = 1, HW.EASED do
        HW.frame()
        if red() ~= last then steps, last = steps + 1, red() end
    end
    T.truthy(steps >= 6, "a new color each frame of the ease: " .. steps)
    T.truthy(math.abs(red() - rest) > 0.01, "lit")
    HW.leave(slots[3], true)
    for _ = 1, HW.EASED do HW.frame() end
    T.near(red(), rest, 1e-6, "back")
    T.eq(shows, 0, "not shown again")
    T.eq(wells, 0, "the housing not painted again")
end)

-- A list row's wash is shown and hidden only as it comes and goes, and its shape is read when Daylight UI shows
-- or hides its own, not at each step.
for _, opacity in ipairs({ 0.12, 0 }) do
    T.test("bags hover: a list row's wash repeats nothing through its ease, at opacity " .. opacity, function()
        local ns, slots = HW.load("list", { bags = true })
        R.set(ns, "hoverAlpha", opacity)
        for _ = 1, HW.EASED do HW.frame() end
        local hi = slots[3].button.dluiRow.hi
        local wash = ns.Windows.StandIn(hi)
        HW.cross(slots[3], true)
        local n, on, drawn = { Show = 0, Hide = 0, GetTexture = 0 }, false, 0
        local function count(t, name) hooksecurefunc(t, name, function() if on then n[name] = n[name] + 1 end end) end
        count(wash, "Show")
        count(wash, "Hide")
        count(hi, "GetTexture")
        hooksecurefunc(wash, "SetVertexColor", function() if on then drawn = drawn + 1 end end)
        local lit = opacity > 0
        local function eased(move, shown)
            on = true
            move(slots[3], true)
            for _ = 1, HW.EASED do HW.frame() end
            on = false
            T.eq(wash:IsShown(), shown, "the wash after it")
        end
        eased(HW.enter, lit)
        T.truthy(n.Show <= 1, "shown at most once coming: " .. n.Show)
        T.truthy(n.Hide <= 1, "hidden at most once coming: " .. n.Hide)
        T.eq(n.GetTexture, 1, "its shape read once coming")
        if lit then T.truthy(drawn >= 6, "a new share each frame: " .. drawn) else T.eq(drawn, 0, "nothing drawn") end
        n.Show, n.Hide, n.GetTexture = 0, 0, 0
        eased(HW.leave, false)
        T.truthy(n.Show <= 1, "shown at most once going: " .. n.Show)
        T.truthy(n.Hide <= 1, "hidden at most once going: " .. n.Hide)
        T.eq(n.GetTexture, 2, "its shape read as Daylight UI shows its wash and as it hides it, going")
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    end)
end
