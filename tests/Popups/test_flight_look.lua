local stub = require("stub")
local W = require("banner_world")

-- The flight timer in the windows' look (FlightLook.lua), on Daylight UI's real timer.

local function load()
    local w = W.load()
    w.ns.Daylight.SetOwn("windows.enabled", true)
    stub.RunTimers()
    w.DUI.SetTestMode(true)
    w:settle()
    return w, _G.DaylightUIFlightTimer.f, w.ns.FlightLook
end

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

T.test("flight timer: the bar follows the flight, a tick at each stop, and none of Daylight UI's line in sight", function()
    local w, f, Look = load()
    local face = Look.Face()
    T.truthy(Look.On() and face)
    T.near(face.bar:GetValue(), f.bar:GetValue(), 1e-6)
    f.bar:SetValue(0.7)
    T.near(face.bar:GetValue(), 0.7, 1e-6)
    T.eq(f.bar:GetAlpha(), 0)
    for _, r in ipairs({ f.label, f.start, f.finish, f.spark, f.head, f.box.topLine, f.stops[1] }) do T.falsy(r:IsVisible()) end
    T.truthy(face.ticks[1] and face.ticks[1]:IsShown())
    w.DUI:Set("QoL", "flightStops", false)
    w:settle()
    T.falsy(face.ticks[1]:IsShown(), "stops off in Daylight UI")
    noErrors()
end)

T.test("flight timer: each piece turned off in Daylight UI gives its room back", function()
    local w, f, Look = load()
    local face, tall = Look.Face(), f:GetHeight()
    w.DUI:Set("QoL", "flightLine", false)
    T.falsy(face.bar:IsShown())
    T.truthy(f:GetHeight() < tall)
    T.eq(f:GetParent():GetHeight(), f:GetHeight(), "its handle too")
    w.DUI:Set("QoL", "flightLabel", false)
    T.falsy(face.tag:IsShown())
    T.eq(select(4, f.name:GetPoint(1)), 0, "the place takes the tag's room")
    noErrors()
end)

T.test("flight timer: its color and the title tags' are the player's", function()
    local w, _, Look = load()
    w:set("flightTimerColor", { 0.2, 0.5, 0.9 })
    local r, g, b = Look.Face().bar:GetStatusBarColor()
    T.near(r + g + b, 1.6, 1e-3)
    w.ns.Links.SetGlobal("panel.tagColor", { 1, 0, 0 })
    w.ns.Links.Changed("panel.tagColor")
    T.near(select(2, Look.Face().cell.fill:GetVertexColor()), 0, 1e-3)
    noErrors()
end)

T.test("flight timer: the time reads on the box in a dark class color", function()
    stub.units.player.class = "SHAMAN"
    local w, f = load()
    T.eq(f.time.tone, "pop", "the time takes Daylight UI's accent")
    local S = w.ns.Style
    T.truthy(S.Contrast(S.Accent(), S.COMIC.panel) < S.TEXT_READS, "the class color itself is too dark")
    T.truthy(S.Contrast({ f.time:GetTextColor() }, S.COMIC.panel) >= S.TEXT_READS)
    noErrors()
end)

T.test("flight timer: off gives Daylight UI's back as it was", function()
    local w, f, Look = load()
    w.ns.Daylight.SetOwn("windows.enabled", false)
    w:settle()
    local function snap()
        local out = { f:GetHeight(), f.bar:GetHeight(), f.bar:GetAlpha(), (select(2, f.name:GetFont())) }
        for _, r in ipairs({ f.label, f.start, f.finish, f.head, f.stops[1], f.name, f.time }) do
            out[#out + 1] = tostring(r:GetParent()) .. tostring(r:IsShown())
        end
        for _, fs in ipairs({ f.name, f.from, f.time }) do
            local cr, cg, cb = fs:GetTextColor()
            local _, _, _, x, y = fs:GetPoint(1)
            out[#out + 1] = ("%.3f %.3f %.3f %.2f %.2f %s"):format(cr, cg, cb, x, y, tostring((fs:GetFont())))
        end
        return table.concat(out, "|")
    end
    local was = snap()
    w.ns.Daylight.SetOwn("windows.enabled", true)
    w:settle()
    T.truthy(Look.On())
    T.truthy(snap() ~= was)
    for _, key in ipairs({ "windows.otherOn", "windows.enabled", "enabled" }) do
        w.ns.Daylight.SetOwn(key, false)
        w:settle()
        T.falsy(Look.On(), key)
        T.eq(snap(), was, key)
        w.ns.Daylight.SetOwn(key, true)
        w:settle()
    end
    noErrors()
end)

T.test("flight timer: its page is there where Daylight UI times flights, which retail does since 3.5.2", function()
    local w = load()
    local ns, Q = w.ns, w.DUI:GetModule("QoL").ns
    local function listed()
        for _, id in ipairs(ns.Workspace.Listed()) do if id == "flight" then return true end end
        return false
    end
    T.truthy(listed())
    for i = #Q.features, 1, -1 do if Q.features[i] == Q.Flight then table.remove(Q.features, i) end end
    T.eq(listed(), not w.DUI.IS_RETAIL, "an older Daylight UI on retail has none")
end)

T.test("flight timer: its settings preview follows the page, and leaves the live timer alone", function()
    local w, live = load()
    local ns = w.ns
    w.DUI:SetTestMode(false)
    w:settle()
    local f = ns.FlightLook.Sample(CreateFrame("Frame", nil, UIParent))
    local function lay() return ns.FlightLook.PaintSample(f) end
    local wide, tall = lay()
    local face = ns.FlightLook.Face(f)
    T.truthy(face.tag:IsShown() and face.bar:IsShown() and face.ticks[1]:IsShown())
    T.eq(f.name:GetText(), "Stormwind")
    local function set(key, v) w.DUI:Set("QoL", key, v); return lay() end
    T.eq(set("flightWidth", 400) - wide, 400 - (wide - 36), "as wide as the timer")
    set("flightNameSize", 30)
    T.eq(select(2, f.name:GetFont()), 30)
    set("flightStops", false)
    T.falsy(face.ticks[1]:IsShown(), "stops")
    set("flightLabel", false)
    T.falsy(face.tag:IsShown(), "Flying to")
    set("flightFrom", false)
    T.falsy(f.from:IsShown(), "where from")
    set("flightTime", false)
    T.falsy(f.time:IsShown(), "time left")
    set("flightLine", false)
    T.falsy(face.bar:IsShown(), "line")
    T.truthy(select(2, lay()) < tall, "what is off gives its room back")
    T.truthy(live ~= f and ns.FlightLook.Face() ~= face)
    noErrors()
end)

T.test("flight timer: the settings page shows the timer", function()
    local w = load()
    w.ns.Workspace.Open("flight")
    w:settle()
    local seen
    local function walk(f)
        for _, c in ipairs({ f:GetChildren() }) do
            if c.name and c.from and c.stops and c.bar and not (c.label and c.leave) then seen = c end
            walk(c)
        end
    end
    walk(UIParent)
    T.truthy(seen and seen:IsVisible(), "a sample timer")
    T.truthy(w.ns.FlightLook.Face(seen).bar:IsVisible())
    noErrors()
end)

T.test("flight timer: the loot and flight pages draw their samples with PenUltimate UI's windows off", function()
    local w = load()
    w.ns.Daylight.SetOwn("windows.enabled", false)
    w:settle()
    for _, id in ipairs({ "flight", "loot" }) do
        w.ns.Workspace.Open(id)
        for i = 1, #w.ns.Workspace.TabLabels(id) do
            w.ns.Workspace.SelectTab(i)
            w:settle()
        end
    end
    noErrors()
end)
