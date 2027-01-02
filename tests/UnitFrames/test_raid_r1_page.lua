local stub = require("stub")
local W = require("raid_world")

-- R3: the rows that edit no setting key. Each tab but General opens on the size pick.
local UNKEYED = { ["PenUltimate UI raid"] = true, ["Raid size"] = true, ["Copy from"] = true, action = true,
    ["Target outline"] = true, ["Target outline color"] = true, ["Custom target outline color"] = true }

-- Whether label on tab is Daylight UI's own setting: its raid switch, the lists of spells, and all of Pets.
local function theirs(tab, label)
    return tab == "Pets" or label == "Use raid frames in a party" or tab == "Auras" and label:find(" list$") ~= nil
end

local function visit(ns, fn)
    ns.Workspace.Open("raid")
    local win = ns.Workspace.Window()
    local tabs = 0
    if win.switch then fn(win.switch, "header") end
    for _, b in ipairs(T.sections(win)) do
        tabs = tabs + 1
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c then fn(c, b.text:GetText()) end
            end
        end
    end
    ns.Workspace.Close()
    return tabs
end

T.test("raid R1 page: every setting has one editable control with a reset; Daylight UI's rows are the ones named", function()
    local _, ns = W.Load({ on = false })
    local seen, R = {}, ns.Raid
    local tabs = visit(ns, function(c, tab)
        local key = c.o.key
        if tab == "Icons" then return T.falsy(key, "the Icons section holds Daylight UI's settings alone") end
        if not key then
            T.truthy(UNKEYED[c.o.label or c.kind] or theirs(tab, tostring(c.o.label)), tab .. ": " .. tostring(c.o.label or c.kind))
            return
        end
        T.falsy(seen[key], "duplicate control " .. key)
        seen[key] = true
        local spec = R.SETTINGS[key]
        T.truthy(spec, key)
        T.truthy(c.o.reset and c.o.reset.isDefault(), key)
        local v = c.o.get()
        if spec == "switch" then
            c.o.set(not v)
        elseif spec == "color" then
            c.o.set({ 0.1, 0.2, 0.35 })
        elseif spec == "list" then
            c.o.set("AsapCondensed700")
        elseif spec.lo then
            c.o.set(v == c.o.min and c.o.max or c.o.min)
        else
            c.o.set(spec[1] == v and spec[2] or spec[1])
        end
        T.falsy(c.o.reset.isDefault(), "changed " .. key)
        c.o.reset.run()
        T.truthy(c.o.reset.isDefault(), "reset " .. key)
    end)
    T.eq(tabs, 11, "R2 adds States, Prediction, Auras and Dispel, D28 Icons, then Daylight UI's Pets")
    for _, p in ipairs(ns.Style.RAID_PROPS) do T.truthy(seen[p[1]], "no control for " .. p[1]) end
    T.isnil(ns.Raid.Header(), "editing preferences does not take the raid")
    T.eq(ns.Daylight.Setting("UnitFrames", "raid.enabled"), true)
    W.Clean()
end)

T.test("raid R1 page: the switch turns the raid on and off, opening tabs is passive, bounds hold", function()
    local DUI, ns = W.Load({ on = false })
    local R = ns.Raid
    visit(ns, function() end)
    T.isnil(ns.Layout.Peek("raid"))
    T.falsy(R.Set("power.look", "A"))
    T.falsy(R.Set("width", 0 / 0))
    T.falsy(R.Set("rim.color", { 1, 1, 2 }))
    T.falsy(R.Set("width", stub.Secret(80)))
    T.falsy(R.Set("sortBy", stub.Secret("name")))
    T.isnil(ns.Layout.Peek("raid"), "rejected edits leave no data")
    T.truthy(R.Set("width", 900))
    T.eq(R.Settings().width, 160)
    T.isnil(ns.Layout.Peek("party"))
    visit(ns, function(c)
        if c.o.label == "PenUltimate UI raid" then c.o.set(true) end
    end)
    T.eq(ns.Get("raid.enabled"), true)
    T.truthy(R.StoodIn(), R.Why())
    T.truthy(DUI.APIReport.StoodIn("raid"))
    visit(ns, function(c)
        if c.o.label == "PenUltimate UI raid" then c.o.reset.run() end
    end)
    T.eq(ns.Get("raid.enabled"), false)
    T.falsy(DUI.APIReport.StoodIn("raid"))
    W.Clean()
end)
