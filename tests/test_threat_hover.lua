local stub = require("stub")
local W = require("threat_world")

-- The docked threat window's edge tab under a real pointer path (docs/tasks/bug-threat-tab.yaml):
-- it shows from anywhere on the meter, the threat window or itself, takes the click, and goes
-- when the pointer has left all of them.

local real, fight, settle = W.real, W.fight, W.settle

local function shows(inst, on, what)
    T.eq(inst.near == true, on, what .. (on and ": the tab shows" or ": the tab is gone"))
    T.eq(inst.tab:IsMouseEnabled(), on, what .. (on and ": and takes a click" or ": and takes none"))
end

local function away(P, inst)
    P.move(-900, 900)
    shows(inst, false, "the pointer elsewhere")
end

local function sweep(side)
    local _, ns, inst = real()
    ns.Threat.Set("dock", side)
    settle(inst)
    local P, mp = W.pointer(ns, inst), ns.Meter.Panel("main")
    local header, row = ns.Panel.Header(mp) / 2, ns.Panel.Header(mp) + 30

    local function meter(state)
        for name, y in pairs({ header = header, rows = row }) do
            away(P, inst)
            P.move(mp.w / 2, y)
            shows(inst, true, side .. ", " .. state .. ", over the meter's " .. name)
        end
    end

    -- In: from the rows to the tab, a click, and it slides out.
    meter("in")
    P.move(P.tab())
    shows(inst, true, side .. ", in, on the tab")
    P.click()
    settle(inst)
    T.eq(inst.slide.p, 1, side .. ": the click slides it out")

    -- Out: from the meter over the threat window to the tab, a click, and it slides in.
    meter("out")
    local l, t, w, h = P.rect(inst.p.frame)
    away(P, inst)
    P.move(l + w / 2, t + h / 2)
    shows(inst, true, side .. ", out, over the threat window")
    P.move(P.tab())
    shows(inst, true, side .. ", out, on the tab")
    P.click()
    settle(inst)
    T.eq(inst.slide.p, 0, side .. ": the click slides it in")
    away(P, inst)
    P.move(l + w / 2, side == "below" and mp.h + 60 or t + h / 2)
    shows(inst, false, side .. ", in, where the window was")
end

for _, side in ipairs({ "left", "right", "below" }) do
    T.test("threat hover: docked " .. side .. ", the tab opens and closes it from anywhere on the windows", function() sweep(side) end)
end

T.test("threat hover: a pointer left where the tab was keeps it all through a slow slide", function()
    for _, side in ipairs({ "left", "right" }) do
        local _, ns, inst = real()
        ns.Threat.Set("dock", side)
        ns.Threat.Set("slideTime", 1)
        settle(inst)
        local P, mp = W.pointer(ns, inst), ns.Meter.Panel("main")
        local _, y = P.tab()
        P.move(side == "left" and -7 or mp.w + 7, y)
        P.click()
        local steps, lost = 0, 0
        while inst.driver:IsShown() do
            W.step(inst, 0.05)
            P.wait(0.1)
            steps = steps + 1
            if not inst.near then lost = lost + 1 end
        end
        T.eq(steps > 10, true, side .. ": the slide was watched")
        T.eq(lost, 0, side .. ": the tab stays through the slide")
    end
end)

T.test("threat hover: the gap beside the tab counts as the tab", function()
    local _, ns, inst = real()
    local P = W.pointer(ns, inst)
    local l, t, w = P.rect(inst.tab)
    P.move(l + w / 2, t - 2)
    shows(inst, true, "2 px above the tab")
    P.move(l + w / 2, t - 12)
    shows(inst, false, "12 px above it")
end)

T.test("threat hover: in a fight the tab still shows from the rows and puts the window away", function()
    local _, ns, inst = real()
    fight(true)
    settle(inst)
    T.eq(inst.slide.p, 1, "out in a grouped fight")
    local P, mp = W.pointer(ns, inst), ns.Meter.Panel("main")
    P.move(mp.w / 2, ns.Panel.Header(mp) + 30)
    shows(inst, true, "over the rows")
    P.move(P.tab())
    P.click()
    settle(inst)
    T.eq(inst.slide.p, 0, "in by the click")
    fight(false)
end)

T.test("threat hover: a place the game keeps secret counts as away, without an error", function()
    local _, ns, inst = real()
    local P = W.pointer(ns, inst)
    local hidden = stub.Secret(true)
    for _, f in ipairs({ ns.Meter.Panel("main").frame, inst.tab }) do f.IsMouseOver = function() return hidden end end
    P.wait(0.1)
    shows(inst, false, "secret")
end)
