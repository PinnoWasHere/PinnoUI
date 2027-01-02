-- Raid R3, owner's report of 2026-12-16 (docs/tasks/raid-r3.yaml corrections.round4): with
-- PenUltimate UI's Enabled off, as the owner's saved profile has it, /dui test shows Daylight UI's own
-- raid, which PenUltimate UI's size pick never reaches. The Raid page says so; with Enabled on, the
-- pick shows at once and survives a new test.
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

-- Daylight UI's own raid samples on screen.
local function daylights()
    local n = 0
    for _, b in ipairs(DaylightUI:GetModule("UnitFrames").ns.Raid.group.preview or {}) do
        if b:IsShown() then n = n + 1 end
    end
    return n
end

local function contains(text, part, what)
    if type(text) ~= "string" or not text:find(part, 1, true) then
        error((what or "contains") .. ": expected \"" .. part .. "\" in " .. tostring(text), 2)
    end
end

local function sizePick(ns)
    ns.Workspace.Open("raid")
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.o.label == "Raid size" then return c end
        end
    end
end

local function pick(c, n)
    c.o.set(n)
    stub.RunTimers()
    stub.RunTickers()
end

T.test("raid R3 round 4: Enabled off, /dui test shows Daylight UI's raid and the Raid page says why", function()
    local DUI, ns = W.Load({ party = true })
    local R = ns.Raid
    T.truthy(ns.Daylight.SetOwn("enabled", false))
    stub.RunTimers()
    T.eq(ns.Get("raid.enabled"), true, "the raid's own switch stays on, as saved")
    local c = sizePick(ns)
    test(DUI, true)
    T.eq(count(R), 0, "no PenUltimate UI samples while PenUltimate UI is off")
    T.truthy(daylights() > 0, "Daylight UI's own raid samples show instead")
    contains(R.Why(), "PenUltimate UI is turned off", "the raid's reason names PenUltimate UI's Enabled")
    local subtitle = ns.Workspace.Window().subtitle:GetText()
    contains(subtitle, "PenUltimate UI is turned off", "the Raid page says why its size pick does not show")
    contains(c.o.desc(), "PenUltimate UI is turned off", "the size pick's tip says why")
    pick(c, 40)
    T.eq(count(R), 0, "a pick cannot show PenUltimate UI samples while it is off")

    -- Enabled on while the test runs: the picked size at once, and Daylight UI's raid steps aside.
    T.truthy(ns.Daylight.SetOwn("enabled", true))
    stub.RunTimers()
    stub.RunTickers()
    T.eq(count(R), 40, "Raid 40, picked while off")
    T.eq(daylights(), 0, "Daylight UI's samples hide")
    T.isnil(R.Why())
    T.falsy(ns.Workspace.Window().subtitle:GetText():find("turned off", 1, true), "the page's note goes")
    pick(c, 10)
    T.eq(count(R), 10)
    pick(c, 20)
    T.eq(count(R), 20)
    pick(c, 40)
    T.eq(count(R), 40)

    -- A new test shows the picked size.
    test(DUI, false)
    T.eq(count(R), 0)
    test(DUI, true)
    T.eq(count(R), 40, "re-entering /dui test")
    test(DUI, false)
    ns.Workspace.Close()
    W.Clean()
end)

T.test("raid R3 round 4: Enabled switched off from Daylight UI's options refreshes an open Raid page", function()
    local DUI, ns = W.Load({ party = true })
    local c = sizePick(ns)
    test(DUI, true)
    T.eq(count(ns.Raid), 20)
    T.falsy(ns.Workspace.Window().subtitle:GetText():find("turned off", 1, true))
    T.truthy(ns.Daylight.SetOwn("enabled", false))
    stub.RunTimers()
    stub.RunTickers()
    contains(ns.Workspace.Window().subtitle:GetText(), "PenUltimate UI is turned off")
    T.eq(count(ns.Raid), 0)
    T.truthy(c)
    test(DUI, false)
    ns.Workspace.Close()
    W.Clean()
end)

-- A closed window draws nothing (Workspace.lua refreshNow), so the page says how things are as it opens again.
T.test("raid R3 round 4: Enabled switched off while Settings is closed shows on the Raid page opened again", function()
    local DUI, ns = W.Load({ raid = 10 })
    ns.Workspace.Open("raid")
    stub.RunTimers()
    local win = ns.Workspace.Window()
    T.falsy(win.subtitle:GetText():find("is not showing", 1, true), "fixture: the raid is up")
    ns.Workspace.Close()
    ns.Daylight.SetOwn("enabled", false)
    stub.RunTimers()
    ns.Workspace.Open("raid")
    stub.RunTimers()
    contains(win.subtitle:GetText(), "is not showing", "opened again, off")
    ns.Workspace.Close()
    ns.Daylight.SetOwn("enabled", true)
    stub.RunTimers()
    ns.Workspace.Open("raid")
    stub.RunTimers()
    T.falsy(win.subtitle:GetText():find("is not showing", 1, true), "and on again")
end)
