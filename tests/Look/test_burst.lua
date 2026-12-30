local stub = require("stub")
local W = require("banner_world")

-- A burst and the heavy line round big lettering (PinnoUI/Look/Burst.lua), on the banners that have them and in their settings' preview.

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function global(ns, key, v)
    T.truthy(ns.Links.SetGlobal("burst." .. key, v), key)
    ns.Links.Changed("burst." .. key)
end

local function far(t)
    local _, _, _, x, y = t:GetPoint(1)
    return math.sqrt(x * x + y * y)
end

T.test("burst: the level's number has a line a tenth of its size, and the banner off takes it away", function()
    local w = W.load()
    w:show("level")
    local fs = w:part("level").texts.Number
    local line = w.ns.Burst.LineOf(fs)
    T.truthy(line, "a heavy line")
    local _, size, flags = fs:GetFont()
    T.eq(flags, "", "in place of the client's outline")
    T.near(far(line[1]), size * 0.1, 0.1)
    T.eq(line[1]:GetText(), fs:GetText())
    fs:SetText("42")
    T.eq(line[5]:GetText(), "42", "its words follow")
    fs:SetAlpha(0.5)
    T.near(line[5]:GetAlpha(), 0.5, 0.001, "so does its opacity")
    w:set("levelOn", false)
    T.falsy(w.ns.Burst.LineOf(fs))
    T.falsy(line[1]:IsShown())
    noErrors()
end)

T.test("burst: the settings' None outline leaves big lettering without a line", function()
    local w = W.load()
    w:set("outline", "")
    w:show("level")
    T.falsy(w.ns.Burst.LineOf(w:part("level").texts.Number))
    noErrors()
end)

T.test("burst: its settings reach a banner on the screen", function()
    local w = W.load()
    w:show("level")
    local p = w:part("level")
    local fs, burst = p.texts.Number, p.shapes.Burst.burst
    local was = far(w.ns.Burst.LineOf(fs)[1])
    global(w.ns, "textSize", 2)
    T.near(far(w.ns.Burst.LineOf(fs)[1]), 2 * was, 0.01)
    global(w.ns, "textColor", { 1, 0, 0 })
    T.rgb({ w.ns.Burst.LineOf(fs)[1]:GetTextColor() }, { 1, 0, 0 })
    T.truthy(burst.ink.on and burst.white.on)
    global(w.ns, "lineSize", 0)
    T.falsy(burst.ink.on, "a size of 0 takes the line away")
    global(w.ns, "edgeOpacity", 0)
    T.falsy(burst.white.on)
    global(w.ns, "textSize", 0)
    T.falsy(w.ns.Burst.LineOf(fs))
    noErrors()
end)

T.test("burst: the settings page draws a sample", function()
    local w = W.load()
    w.ns.Workspace.Open()
    T.truthy(w.ns.Workspace.Reveal({ page = "general", section = "bursts" }))
    stub.RunTimers()
    local seen
    w.ns.WorkspaceBurstPreview.Number(function(fs) seen = fs end)
    T.eq(seen:GetText(), "31")
    T.truthy(w.ns.Burst.LineOf(seen))
    noErrors()
end)
