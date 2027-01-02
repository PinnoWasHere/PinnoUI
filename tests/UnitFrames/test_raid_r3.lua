-- Raid R3 (docs/tasks/raid-r3.yaml): the test size, the page's size pick, per-size settings,
-- the split of a saved single set, copy and reset.
local stub = require("stub")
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

T.test("raid R3: /dui test shows Raid 20 by default, whatever Daylight UI's own raid pages last showed", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    local uf = DaylightUI:GetModule("UnitFrames").ns
    uf.Raid.editing, uf.Raid.revealedSize = 40, 40
    test(DUI, true)
    T.eq(count(R), 20, "Daylight UI's Raid 40 page does not pick PenUltimate UI's size")
    test(DUI, false)
    uf.Raid.editing, uf.Raid.revealedSize = nil, nil
    T.isnil(ns.Daylight.RaidTestSize, "no internal read of Daylight UI's raid size")
    W.Clean()
end)

T.test("raid R3: a bad saved size fails safe to Raid 20", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    for _, bad in ipairs({ 15, "40", 0 / 0, stub.Secret(40) }) do
        ns.mod.db.raid.size = bad
        T.eq(R.Editing(), 20, tostring(bad))
    end
    T.falsy(R.SetEditing(30))
    T.falsy(R.SetEditing(stub.Secret(10)))
    T.eq(ns.Get("raid.enabled"), true)
    W.Clean()
end)

T.test("raid R3: the page's size applies to the samples at once while /dui test runs", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    R.Set("width", 60, 10)
    R.Set("width", 140, 40)
    local live = R.Layout().w
    test(DUI, true)
    T.eq(count(R), 20)
    local w20 = R.SampleLayout().w
    T.truthy(R.SetEditing(40))
    stub.RunTickers()
    T.eq(count(R), 40, "forty without restarting the test")
    T.truthy(R.SampleLayout().w > w20, "Raid 40's width")
    T.truthy(R.SetEditing(10))
    stub.RunTickers()
    T.eq(count(R), 10, "ten: two groups")
    T.truthy(R.SampleLayout().w < w20, "Raid 10's width")
    T.eq(R.Layout().w, live, "the live raid of ten kept Raid 10's grid throughout")
    T.truthy(R.Sample(10).Frame().frame:IsShown())
    T.isnil(R.Sample(11))
    -- Unticking the part hands the raid back to its own size's settings.
    DUI.SetTestPartShown("plugin.PenUltimateUI.raid", false)
    stub.RunTickers()
    T.isnil(R.Sample(1))
    DUI.SetTestPartShown("plugin.PenUltimateUI.raid", true)
    stub.RunTickers()
    T.eq(count(R), 10)
    test(DUI, false)
    T.isnil(R.Sample(1))
    W.Clean()
end)

T.test("raid R3: the live raid takes its size's settings; a size change in combat waits for the fight's end", function()
    local _, ns = W.Load({ raid = 40 })
    local R = ns.Raid
    R.Set("width", 60, 10)
    R.Set("width", 100, 20)
    R.Set("width", 140, 40)
    R.Set("groups", 4, 20)
    roster(5)
    local w10 = R.Layout().w
    T.eq(R.Layout().groups, 8)
    roster(15)
    local w20 = R.Layout().w
    T.truthy(w20 > w10, "Raid 20 is wider")
    T.eq(R.Layout().groups, 4, "Raid 20's groups shown")
    roster(30)
    local w40 = R.Layout().w
    T.truthy(w40 > w20, "Raid 40 is wider")
    T.eq(R.Settings().width, 140, "the set in use")
    stub.EnterCombat()
    roster(8)
    T.eq(R.Layout().w, w40, "no protected change in combat")
    T.truthy(R.Pending())
    stub.LeaveCombat()
    T.eq(R.Layout().w, w10, "Raid 10 after the fight")
    T.falsy(R.Pending())
    stub.groupSize = nil
    W.Clean()
end)

T.test("raid R3: a saved single set becomes Raid 40 and seeds Raid 10 and 20 once", function()
    local _, ns = W.Load({ raid = 10, on = false })
    local R, L = ns.Raid, ns.Layout
    R.Settings(10)
    R.Settings(40)
    T.isnil(L.Peek("raid10"), "defaults write nothing")
    T.isnil(ns.mod.db.raidSizes)
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.raid = { width = 120, sortBy = "name", ["rim.color"] = { 0.2, 0.3, 0.4 } }
    for _, n in ipairs({ 10, 20, 40 }) do
        local s = R.Settings(n)
        T.eq(s.width, 120, "width " .. n)
        T.eq(s.sortBy, "name", "sort " .. n)
        T.eq(s["rim.color"][2], 0.3, "rim " .. n)
    end
    T.isnil(ns.mod.db.raidSizes, "reading writes nothing")
    T.isnil(L.Peek("raid10"))
    R.Set("height", 30, 20)
    T.eq(ns.mod.db.raidSizes, 1, "the first write splits")
    T.eq(R.Settings(10).width, 120)
    T.eq(R.Settings(20).height, 30)
    T.eq(R.Settings(40).height, R.DEFAULTS.height)
    T.truthy(L.Peek("raid10") ~= L.Peek("raid20"))
    T.truthy(L.Peek("raid10")["rim.color"] ~= L.Peek("raid")["rim.color"], "copies, not shared tables")
    R.Set("width", 90, 40)
    T.eq(R.Settings(10).width, 120, "later edits stay with their size")
    T.eq(R.Settings(40).width, 90)
    W.Clean()
end)

T.test("raid R3: a new profile's first edit marks it split, so Raid 40's values never seed later", function()
    local _, ns = W.Load({ raid = 10, on = false })
    local R = ns.Raid
    R.Set("width", 150, 40)
    T.eq(ns.mod.db.raidSizes, 1)
    T.eq(R.Settings(40).width, 150)
    T.eq(R.Settings(10).width, R.DEFAULTS.width)
    T.isnil(ns.Layout.Peek("raid10"))
    W.Clean()
end)

T.test("raid R3: copy from another size and reset a size", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    R.Set("width", 150, 40)
    R.Set("name.size", 12, 40)
    R.Set("height", 30, 10)
    T.truthy(R.Copy(40, 10))
    local s = R.Settings(10)
    T.eq(s.width, 150)
    T.eq(s["name.size"], 12)
    T.eq(s.height, R.DEFAULTS.height, "a default on the source is a default on the copy")
    T.eq(R.Settings(20).width, R.DEFAULTS.width, "Raid 20 untouched")
    T.falsy(R.Copy(10, 10))
    T.falsy(R.Copy(15, 10))
    T.truthy(R.Reset(10))
    T.eq(R.Settings(10).width, R.DEFAULTS.width)
    T.eq(R.Settings(40).width, 150, "Raid 40 keeps its own")
    W.Clean()
end)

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
    return out, win
end

T.test("raid R3: the page edits the picked size; copy and a confirmed reset work from it", function()
    local DUI, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    local tabs = page(ns)
    for name, tab in pairs(tabs) do T.truthy(tab["Raid size"], "size pick on " .. name) end
    local g = tabs.General
    T.eq(g["Raid size"].o.get(), 20)
    g["Raid size"].o.set(40)
    T.eq(ns.Get("raid.size"), 40)
    g.width.o.set(150)
    T.eq(R.Settings(40).width, 150)
    T.eq(R.Settings(20).width, R.DEFAULTS.width)
    local choices = {}
    for _, ch in ipairs(g["Copy from"].o.choices()) do choices[#choices + 1] = ch[1] end
    T.eq(table.concat(choices, " "), "10 20")
    g["Raid size"].o.set(10)
    g["Copy from"].o.set(40)
    T.eq(R.Settings(10).width, 150, "copied from Raid 40")
    local reset = g["Reset this size"]
    reset.o.run()
    T.eq(R.Settings(10).width, 150, "the first click only arms")
    reset.o.run()
    T.eq(R.Settings(10).width, R.DEFAULTS.width, "reset")
    T.eq(R.Settings(40).width, 150)
    reset.o.run()
    stub.RunTimers()
    reset.o.run()
    T.eq(R.Settings(10).width, R.DEFAULTS.width)
    g["Raid size"].o.reset.run()
    T.eq(R.Editing(), 20)
    ns.Workspace.Close()
    T.eq(DUI.APIReport.StoodIn("raid") and true, true)
    W.Clean()
end)

T.test("raid power height: each size sets its bar on the Power tab, and the live tiles follow at once", function()
    for _, size in ipairs({ 10, 20, 40 }) do
        local _, ns = W.Load({ raid = size })
        roster(size)
        local R = ns.Raid
        local default = R.DEFAULTS.stripHeight
        local tabs = page(ns)
        T.isnil(tabs.General.stripHeight, "one control, on the Power tab")
        local power = tabs.Power
        power["Raid size"].o.set(size)
        T.eq(power.stripHeight.o.get(), default, "starts at the default")
        local f = R.Tile(1).Frame()
        local was, whole = f.pg.P, f.px.frameH
        power.stripHeight.o.set(10)
        f = R.Tile(1).Frame()
        T.truthy(f.pg.P > was, ("Raid %d: the bar was %s, is %s"):format(size, was, f.pg.P))
        T.eq(f.px.frameH, whole, "the tile keeps its height")
        for _, other in ipairs({ 10, 20, 40 }) do
            T.eq(R.Settings(other).stripHeight, other == size and 10 or default, "Raid " .. other)
        end
        power.stripHeight.o.reset.run()
        T.eq(R.Tile(1).Frame().pg.P, was, "reset")
        ns.Workspace.Close()
        W.Clean()
    end
end)
