-- Raid R3 round 1 (docs/tasks/raid-r3.yaml corrections.round1): the preview never touches the
-- live headers, page gestures keep the size they began on, reading writes nothing, invalid
-- sizes refuse, and a raid crossing ten or twenty stays inside the roster budget.
local stub = require("stub")
local H = require("pu_harness")
local P = require("party_world")
local W = require("raid_world")

local function test(DUI, on)
    DUI.SetTestMode(on)
    stub.RunTimers()
    stub.RunTickers()
end

local function count(R)
    local n = 0
    while R.Sample(n + 1) do n = n + 1 end
    return n
end

local function roster(n)
    stub.groupSize = n
    stub.FireEvent("GROUP_ROSTER_UPDATE")
end

-- The Raid page's rows, by tab: label or key -> control.
local function page(ns)
    ns.Workspace.Open("raid")
    local win, out = ns.Workspace.Window(), {}
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        local tab = {}
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c then tab[c.o.key or c.o.label or c.text and c.text:GetText() or c.kind] = c end
            end
        end
        out[b.text:GetText()] = tab
    end
    ns.Workspace.SelectTab(1)
    return out
end

T.test("raid R3 round 1: previewing Raid 10 leaves forty players' live headers on Raid 40, in combat too", function()
    local DUI, ns = W.Load({ raid = 40 })
    local R = ns.Raid
    roster(40)
    R.Set("groups", 2, 10)
    T.eq(R.Layout().groups, 8)
    test(DUI, true)
    T.truthy(R.SetEditing(10))
    stub.RunTickers()
    T.eq(count(R), 10, "ten samples")
    T.eq(R.Layout().groups, 8, "the live grid keeps Raid 40's groups")
    stub.EnterCombat()
    test(DUI, false)
    local listed = 0
    for gi = 1, R.GROUPS do
        if R.Header(gi):GetAttribute("showRaid") then listed = listed + 1 end
    end
    T.eq(listed, 8, "eight live headers list members in the fight")
    stub.LeaveCombat()
    stub.groupSize = nil
    W.Clean()
end)

T.test("raid R3 round 1: reticking the part on another size keeps the samples from the first tick", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    test(DUI, true)
    T.eq(count(R), 20)
    DUI.SetTestPartShown("plugin.PenUltimateUI.raid", false)
    stub.RunTickers()
    T.eq(count(R), 0)
    T.truthy(R.SetEditing(40))
    DUI.SetTestPartShown("plugin.PenUltimateUI.raid", true)
    for tick = 1, 3 do
        stub.RunTickers()
        T.eq(count(R), 40, "after ticker callback " .. tick)
    end
    test(DUI, false)
    W.Clean()
end)

T.test("raid R3 round 1: a reset armed on one size never resets another", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    R.Set("width", 150, 40)
    R.Set("width", 90, 10)
    local g = page(ns).General
    g["Raid size"].o.set(10)
    g["Reset this size"].o.run()
    g["Raid size"].o.set(40)
    g["Reset this size"].o.run()
    T.eq(R.Settings(40).width, 150, "a click on Raid 40 after arming Raid 10 only arms")
    T.eq(R.Settings(10).width, 90)
    g["Reset this size"].o.run()
    T.eq(R.Settings(40).width, R.DEFAULTS.width, "Raid 40's own second click resets it")
    T.eq(R.Settings(10).width, 90)
    ns.Workspace.Close()
    W.Clean()
end)

T.test("raid R3 round 1: a field left after a size switch keeps its first size", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    R.Set("width", 150, 40)
    local g = page(ns).General
    g["Raid size"].o.set(10)
    local field = g.width.field
    field:SetFocus()
    T.truthy(field:HasFocus(), "the width field holds the keyboard")
    field:SetText("101")
    field:GetScript("OnTextChanged")(field, true)
    g["Raid size"].o.set(40)
    field:ClearFocus()
    T.eq(R.Settings(10).width, 101, "Raid 10 takes the typed width")
    T.eq(R.Settings(40).width, 150, "Raid 40 keeps its own")
    ns.Workspace.Close()
    W.Clean()
end)

T.test("raid R3 round 1: a color picker cancelled after a size switch keeps its first size", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    local picked
    ns.DUI.Widgets.OpenColorPicker = function(_, onChange) picked = onChange end
    local tabs = page(ns)
    tabs.General["Raid size"].o.set(10)
    R.Set("rim.source", "custom", 10)
    R.Set("rim.color", { 0.1, 0.2, 0.3 }, 10)
    R.Set("rim.color", { 0.7, 0.8, 0.9 }, 40)
    local swatch = tabs.Edges["rim.color"]
    swatch.hit:GetScript("OnClick")(swatch.hit)
    T.truthy(picked, "the picker opened")
    tabs.General["Raid size"].o.set(40)
    picked({ 0.1, 0.2, 0.3 })
    T.eq(R.Settings(40)["rim.color"][1], 0.7, "a cancel restores Raid 10's color on Raid 10 only")
    T.eq(R.Settings(10)["rim.color"][1], 0.1)
    ns.Workspace.Close()
    W.Clean()
end)

T.test("raid R3 round 1: opening the Raid page on a legacy profile writes nothing", function()
    local _, ns = W.Load({ raid = 10, on = false })
    local R, L = ns.Raid, ns.Layout
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.raid = { width = 120 }
    page(ns)
    T.eq(R.Settings(10).width, 120, "Raid 10 reads the saved set")
    T.isnil(ns.mod.db.raidSizes, "no split mark")
    T.isnil(L.Peek("raid10"), "no Raid 10 store")
    T.isnil(L.Peek("raid20"), "no Raid 20 store")
    ns.Workspace.Close()
    T.truthy(R.SetEditing(40))
    T.isnil(L.Peek("raid10"), "a size pick moves no settings")
    W.Clean()
end)

T.test("raid R3 round 1: an explicit invalid or secret size refuses", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    for _, bad in ipairs({ 15, "10", 0 / 0, stub.Secret(10), false }) do
        T.falsy(R.Set("width", 156, bad), "Set " .. tostring(bad))
        T.isnil(R.Settings(bad), "Settings " .. tostring(bad))
    end
    T.eq(R.Settings(10).width, R.DEFAULTS.width, "Raid 10 untouched")
    T.eq(R.Settings().width, R.DEFAULTS.width)
    W.Clean()
end)

-- Lines of the plugin's own files that fn runs (test_raid_r1_lag's measure).
local function counted(fn)
    local compiler = rawget(_G, "jit")
    if compiler then
        compiler.off()
        compiler.flush()
    end
    local lines, ours = 0, {}
    debug.sethook(function()
        local src = debug.getinfo(2, "S").source
        local mine = ours[src]
        if mine == nil then
            mine = H.IsPluginFile(src) == true
            ours[src] = mine
        end
        if mine then lines = lines + 1 end
    end, "l")
    fn()
    debug.sethook()
    if compiler then compiler.on() end
    return lines
end

local function join(n)
    local u = "raid" .. n
    stub.units[u] = P.Member("Raider" .. n, "MAGE", 90)
    stub.raidOrder[n] = { unit = u, group = math.floor((n - 1) / 5) + 1 }
    roster(n)
end

local function leave(n)
    stub.units["raid" .. n] = nil
    stub.raidOrder[n] = nil
    roster(n - 1)
end

-- The roster budget of test_raid_r1_lag.
local ROSTER = 340000

for _, n in ipairs({ 11, 21 }) do
    T.test("raid R3 round 1: member " .. n .. " joining crosses a raid size inside the roster budget", function()
        local _, ns = W.Load({ raid = n - 1 })
        roster(n - 1)
        stub.RunTimers()
        local on = counted(function() join(n) end)
        leave(n)
        ns.Daylight.SetOwn("raid.enabled", false)
        local off = counted(function() join(n) end)
        leave(n)
        local cost = on - off
        print(("raid R3 round 1: member %d joins for %d plugin lines (budget %d)"):format(n, cost, ROSTER))
        T.truthy(cost > 0, "the measure sees the raid's work")
        T.truthy(cost <= ROSTER, ("member %d: %d over %d"):format(n, cost, ROSTER))
        stub.groupSize = nil
        W.Clean()
    end)
end
