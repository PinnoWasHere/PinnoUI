local stub = require("stub")
local W = require("profiles_world")

-- What Daylight UI writes and copies while PenUltimate UI holds its switches (docs/tasks/lane-final-holds.yaml): its tour,
-- and a copy or an export of the profile in use.

local PIECES = { ["meter:main"] = { "InfoPanel", "meter" }, threat = { "InfoPanel", "threat" }, xpbar = { "InfoPanel", "xp" } }
for _, unit in ipairs({ "player", "target", "targettarget", "focus", "focustarget", "pet", "arena", "party", "raid", "playerCastbar", "targetCastbar", "swing" }) do
    PIECES[unit] = { "UnitFrames", unit }
end

local function settle()
    for _ = 1, 6 do stub.RunTimers() end
    stub.RunDrivers()
end

-- Every piece on in Daylight UI and held, as after a player's second login.
local function world()
    local DUI, ns = W.fresh()
    DUI, ns = W.reload(DUI)
    settle()
    return DUI, ns
end

local function held(ns)
    local out = {}
    for what in pairs(PIECES) do if ns.Daylight.Holds(what) then out[#out + 1] = what end end
    table.sort(out)
    return table.concat(out, " ")
end

local function meterShown(ns)
    local p = ns.Meter.Panel("main")
    return p ~= nil and p.frame:IsShown()
end

local function arrow(DUI) return DUI:GetModule("InfoPanel").ns.Panel.arrow:IsShown() end

T.test("tour: skipped at any stop, everything PenUltimate UI holds is still held, now and after a reload", function()
    local DUI, ns = world()
    local before = held(ns)
    T.truthy(before:find("meter:main", 1, true) and before:find("threat", 1, true) and before:find("player", 1, true), before)
    for stop = 1, #DUI.Tour.List() do
        T.truthy(DUI.Tour.Start())
        settle()
        T.eq(DUI.Tour.StepId(), "meter")
        T.truthy(meterShown(ns), "the meter is there to look at")
        T.eq(DUI.Tour.List()[1].part(), ns.Meter.Panel("main").frame, "PenUltimate UI's window is lit")
        for _ = 2, stop do
            DUI.Tour.Next()
            settle()
        end
        DUI.Tour.Skip()
        settle()
        T.eq(held(ns), before, "stop " .. stop)
        T.truthy(meterShown(ns), "stop " .. stop)
    end
    local _, again = W.reload(DUI)
    settle()
    T.eq(held(again), before)
    T.truthy(meterShown(again))
end)

T.test("tour: a meter the player had folded slides out for its stop and is folded after it", function()
    local DUI, ns = W.fresh()
    ns.Daylight.SetOwn("meter.enabled", false)
    DUI:Set("InfoPanel", "meter.enabled", false)
    ns.Daylight.SetOwn("meter.enabled", true)
    settle()
    T.falsy(meterShown(ns))
    T.truthy(arrow(DUI), "the tab that slides it out")
    DUI.Tour.Start()
    settle()
    T.truthy(meterShown(ns), "out for the look")
    DUI.Tour.Skip()
    settle()
    T.falsy(meterShown(ns), "folded again")
    T.falsy(ns.Daylight.Holds("meter:main"))
    T.eq(DUI:Get("InfoPanel", "meter.enabled"), false, "the player's own choice")
    T.truthy(arrow(DUI), "the tab is back")
    DUI:Set("InfoPanel", "meter.enabled", true)
    settle()
    T.truthy(meterShown(ns), "and switches it on")
end)

T.test("holds: the player taking the meter back has Daylight UI's fold tab too", function()
    local DUI, ns = world()
    T.falsy(arrow(DUI))
    DUI:Set("InfoPanel", "meter.enabled", true)
    settle()
    T.falsy(meterShown(ns))
    T.truthy(arrow(DUI))
end)

T.test("holds: a copy and an export of the profile in use have the player's own switches", function()
    local DUI, ns = world()
    local before = held(ns)
    local live = W.text(DUI.DB.Active())
    local name = DUI.Profiles.Create("Copy")
    local export = DUI.Profiles.Snapshot()
    T.eq(W.text(DUI.DB.Active()), live, "the profile in use is as it was")
    T.eq(held(ns), before)
    local copy = DUI.DB.Root().profileData[name].modules
    for what, at in pairs(PIECES) do
        T.eq(copy[at[1]][at[2]].enabled, true, what .. " in the copy")
        local t = export.modules[at[1]] and export.modules[at[1]][at[2]]
        T.truthy(t == nil or t.enabled ~= false, what .. " in the export")
    end
    DUI.Profiles.Choose(DUI.Profiles.CurrentSlot(), name)
    local DUI2, again = W.reload(DUI)
    settle()
    T.eq(DUI2.DB.ActiveName(), name)
    T.eq(held(again), before, "PenUltimate UI draws the same pieces on the copy")
end)
