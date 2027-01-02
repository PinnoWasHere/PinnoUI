local stub = require("stub")
local W = require("banner_world")

-- A burst and the heavy line round big lettering (PenUltimateUI/Look/Burst.lua), on the banners that have them and in their settings' preview.

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function global(ns, key, v)
    T.truthy(ns.Links.SetGlobal("burst." .. key, v), key)
    ns.Links.Changed("burst." .. key)
end

local function far(t)
    local _, _, _, x, y = t:GetPoint(1)
    return math.sqrt(x * x + y * y)
end

T.test("burst: the pull timer's number has a line a tenth of its size, and the banner off takes it away", function()
    local w = W.load()
    w:show("pull")
    local fs = w:part("pull").texts.Number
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
    w:set("pullOn", false)
    T.falsy(w.ns.Burst.LineOf(fs))
    T.falsy(line[1]:IsShown())
    noErrors()
end)

-- The client draws every text of a layer at that layer's top, whatever its sublevel.
local DEEP = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local function under(line, fs, what)
    T.eq(#line, 12, what)
    for _, t in ipairs(line) do T.truthy(DEEP[t:GetDrawLayer()] < DEEP[fs:GetDrawLayer()], what .. ": the line is a layer under the letters") end
end

T.test("burst: the line is a layer under its letters, in whatever layer those are", function()
    local w = W.load()
    local host = CreateFrame("Frame", nil, UIParent)
    for layer in pairs(DEEP) do
        local fs = w.ns.Render.Text(host, nil, nil, layer)
        fs:SetText("12:34")
        w.ns.Burst.Letters(fs, 40, 0.1, function(t) w.ns.Render.Font(t, w.ns.Media.DISPLAY, 40, { outline = "", shadow = false }) end)
        under(w.ns.Burst.LineOf(fs), fs, layer)
    end
    w:show("pull")
    local number = w:part("pull").texts.Number
    under(w.ns.Burst.LineOf(number), number, "the pull timer")
    noErrors()
end)

-- Every text with a heavy line among the frames there are: its line is a layer under it and in the same frame, says the same and shows
-- with it. How many there are.
local function everyLine(ns, what)
    local n, f = 0, EnumerateFrames()
    while f do
        for _, fs in ipairs({ f:GetRegions() }) do
            local line = fs:GetObjectType() == "FontString" and ns.Burst.LineOf(fs)
            if line then
                n = n + 1
                under(line, fs, what)
                for _, t in ipairs(line) do
                    T.eq(t:GetParent(), f, what .. ": in the letters' frame")
                    T.eq(t:GetText(), fs:GetText(), what .. ": the same words")
                    T.eq(t:IsShown(), fs:IsShown(), what .. ": shown with them")
                end
            end
        end
        f = EnumerateFrames(f)
    end
    return n
end

T.test("burst: everything with extra bold letters has its line under them: the pull timer and a return to life", function()
    for _, id in ipairs({ "pull", "death" }) do
        local w = W.load()
        w:show(id)
        T.truthy(everyLine(w.ns, id) > 0, id)
        if id == "death" then
            w:part("death").texts.Name:SetText("Another word")
            everyLine(w.ns, "death, its words changed")
        end
        noErrors()
    end
end)

T.test("burst: the settings' None outline leaves big lettering without a line", function()
    local w = W.load()
    w:set("outline", "")
    w:show("pull")
    T.falsy(w.ns.Burst.LineOf(w:part("pull").texts.Number))
    noErrors()
end)

T.test("burst: its settings reach a banner on the screen", function()
    local w = W.load()
    w:show("pull")
    local p = w:part("pull")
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
