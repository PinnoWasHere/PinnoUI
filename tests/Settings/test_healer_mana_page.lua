local stub = require("stub")

-- The Healer mana page (Settings/WorkspaceHealerMana.lua) on retail: one switch for Daylight UI's list and PenUltimate UI's, and
-- its settings on the live list and in the saved profile.

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, game = "retail", before = function() stub.SetScreen(2560, 1440, 0.64) end })
    ns.mod.db.healerMana.enabled = false
    ns.HealerMana.Apply()
    ns.mod.db.instances.healermana = nil
    stub.RunTimers()
    ns.Workspace.Open("healermana")
    return DUI, ns
end

local function theirs(ns) return ns.Daylight.Setting("UnitFrames", "healerMana.enabled") == true end

local function control(ns, section, label)
    for i, name in ipairs(ns.Workspace.TabLabels("healermana")) do
        if name == section then ns.Workspace.SelectTab(i) end
    end
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and c.o and c.o.label == label then return c.o end
        end
    end
    error("no control " .. label)
end

T.test("healer mana page: its one switch shows PenUltimate UI's list or Daylight UI's, never both and never neither", function()
    for _, was in ipairs({ true, false }) do
        local _, ns = load()
        ns.Daylight.SetSetting("UnitFrames", "healerMana.enabled", was)
        stub.RunTimers()
        local switch = ns.Workspace.Window().switch.o
        switch.set(true)
        stub.RunTimers()
        T.truthy(ns.HealerMana.StoodIn() and not theirs(ns), "on: PenUltimate UI's alone")
        switch.set(false)
        stub.RunTimers()
        T.falsy(ns.HealerMana.StoodIn())
        T.eq(theirs(ns), was, "off: Daylight UI's as the player had it")
        T.eq(table.concat(stub.errors, "\n"), "")
    end
end)

T.test("healer mana page: opening it saves nothing, and a change reaches the live list and the profile", function()
    local _, ns = load()
    for i = 1, #ns.Workspace.TabLabels("healermana") do ns.Workspace.SelectTab(i) end
    T.isnil(ns.HealerMana.Saved(), "opening every section")
    ns.Workspace.Window().switch.o.set(true)
    stub.RunTimers()
    control(ns, "General", "Bar width (px)").set(260)
    control(ns, "Colors", "Low mana at (%)").set(50)
    stub.RunTimers()
    T.near(ns.Geometry.SizePx(_G.PenUltimateUIHealerMana), 260, 1)
    T.eq(ns.HealerMana.Saved().width, 260)
    T.eq(ns.HealerMana.Settings().low, 50)
    local width = control(ns, "General", "Bar width (px)")
    width.reset.run()
    T.eq(ns.HealerMana.Settings().width, ns.HealerMana.DEFAULTS.width, "its reset")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("healer mana page: a list that is off can be placed", function()
    local _, ns = load()
    local host = _G.PenUltimateUIHealerMana
    host.__center = { 100, 100 }                    -- the fake client lays no frame out
    local x = control(ns, "General", "List X")
    T.falsy(x.disabled(), x.reason())
    x.set(120)
    local at, _, _, left = host:GetPoint()
    T.eq(at, "CENTER")
    T.near(left * host:GetEffectiveScale() / UIParent:GetEffectiveScale(), 120, 1)
end)

T.test("healer mana: PenUltimate UI off gives Daylight UI's list back, and on takes it again", function()
    local DUI, ns = load()
    ns.Workspace.Window().switch.o.set(true)
    stub.RunTimers()
    DUI:Set("PenUltimateUI", "enabled", false)
    T.truthy(theirs(ns) and not ns.HealerMana.StoodIn(), "off: Daylight UI's alone")
    DUI:Set("PenUltimateUI", "enabled", true)
    T.truthy(ns.HealerMana.StoodIn() and not theirs(ns), "on: PenUltimate UI's alone")
end)
