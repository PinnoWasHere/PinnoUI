local stub = require("stub")
local HW = require("headworld")
require("former_look").Use()

-- Retail's talking head in PinnoUI's look (HeadLook.lua), on Daylight UI's own over the game's code.

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function settle(DUI)
    local d = DUI.Motion.Driver()
    for _ = 1, 40 do if d and d:GetScript("OnUpdate") then stub.RunOnUpdate(d, 0.05) end end
end

local function load()
    local g
    local DUI, ns = stub.LoadPlugin({ game = "retail", module = true, skins = true, qol = true, before = function()
        require("retailworld").Player({ class = "SHAMAN" })
        g = HW.Install()
    end })
    stub.RunTimers()
    for _, key in ipairs({ "enabled", "banners.enabled", "windows.enabled" }) do ns.Daylight.SetOwn(key, true) end
    stub.RunTimers()
    noErrors()
    return DUI, ns, stub.skins.TalkingHead, g
end

local function say(DUI, l)
    HW.Say({ name = l.name or "Thrall", text = l.text or "The elements are restless, champion.", line = l.line or 0, lines = l.lines or 2, new = l.new,
        duration = l.duration })
    settle(DUI)
    noErrors()
end

T.test("talking head: PinnoUI's bar, tag and voice line stand in for Daylight UI's, which keep their work", function()
    local DUI, ns, Head = load()
    say(DUI, { new = true })
    local f, Look = Head.frame, ns.HeadLook
    local o = Look.Of(f)
    T.truthy(Look.On() and o and o.on)
    T.eq(o.words:GetText(), "Thrall")
    T.truthy(o.tag:IsVisible() and o.voice:IsVisible() and o.ground:IsVisible())
    T.eq(f.bar:GetAlpha(), 0)
    T.eq(f.shade:GetAlpha(), 0)
    for _, host in ipairs({ f.panel, f.tab }) do T.eq(DUI.Style.GetShell(host):GetAlpha(), 0) end
    for _, r in ipairs({ f.name, f.count, f.glow, f.pips[1].full }) do T.falsy(r:IsVisible()) end
    T.near(o.voice:GetHeight(), ns.Style.HEAD.line, 1)
    T.eq(f.headY, DUI.Pixel.Snap(f, Head.BOTTOM) + DUI.Pixel.Px(f.panel, DUI.Style.BorderPx(f.panel)) + DUI.Pixel.Snap(f, Head.LINE) - Head.LINE, "the head stands on the bar's foot")
end)

T.test("talking head: a mark for each line, lit up to the one spoken", function()
    local DUI, ns, Head = load()
    say(DUI, { new = true, lines = 3 })
    local o = ns.HeadLook.Of(Head.frame)
    local function lit()
        local n = 0
        for _, m in ipairs(o.marks) do if m.tex:IsShown() and ns.Passage.Lit(m) == 1 then n = n + 1 end end
        return n
    end
    T.eq(#o.marks, 3)
    T.eq(lit(), 1)
    say(DUI, { line = 1, lines = 3 })
    for _ = 1, 20 do stub.Advance(0.1); stub.RunTimers(); stub.RunDrivers() end
    T.eq(lit(), 2)
    say(DUI, { new = true, line = 0, lines = 12, name = "Jaina" })
    T.eq(o.count:GetText(), "1/12")
    T.eq(o.words:GetText(), "Jaina")
    for _, m in ipairs(o.marks) do T.falsy(m.tex:IsShown()) end
end)

T.test("talking head: order from the back, after the game moves its frame too", function()
    local DUI, ns, Head, g = load()
    say(DUI, { new = true })
    HW.Reparent()
    say(DUI, { line = 1 })
    local f, o = Head.frame, ns.HeadLook.Of(Head.frame)
    local list = { f.panel, g.MainFrame.Model, o.voice, o.front, o.tag }
    for i = 2, #list do T.truthy(stub.DrawnLevel(list[i]) > stub.DrawnLevel(list[i - 1]), i) end
end)

T.test("talking head: colors, sizes and opacity are the player's", function()
    local DUI, ns, Head = load()
    say(DUI, { new = true })
    local f, o = Head.frame, ns.HeadLook.Of(Head.frame)
    ns.Daylight.SetOwn("banners.headBarSource", "custom")
    ns.Daylight.SetOwn("banners.headBarColor", { 1, 0, 0 })
    ns.Daylight.SetOwn("banners.headTagColor", { 0, 1, 0 })
    ns.Daylight.SetOwn("banners.headCardAlpha", 0.5)
    ns.Daylight.SetOwn("banners.headWordsSize", 11)
    noErrors()
    T.eq((o.voice:GetStatusBarColor()), 1)
    T.eq(select(2, o.name.fill:GetVertexColor()), 1)
    T.near(select(4, o.card.fill:GetVertexColor()), 0.5, 1e-6)
    T.eq(f.size, 11)
    DUI:Set("Skins", "talkingHeadSize", "small")
    settle(DUI)
    noErrors()
    T.near(o.voice:GetHeight(), ns.Style.HEAD.small, 1)
end)

T.test("talking head: its size is set on the Text banners page", function()
    local DUI, ns = load()
    ns.Workspace.Open("banners")
    for i, label in ipairs(ns.Workspace.TabLabels("banners")) do
        if label == "Talking head" then ns.Workspace.SelectTab(i) end
    end
    local menu
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and c.o and c.o.label == "Talking head size" then menu = c end
        end
    end
    T.truthy(menu, "the menu is there")
    T.falsy(menu.o.disabled and menu.o.disabled(), "and can be used")
    menu.o.set("small")
    T.eq(DUI:Get("Skins", "talkingHeadSize"), "small")
    noErrors()
end)

T.test("talking head: off gives Daylight UI's back as it was, and on again takes it", function()
    local DUI, ns, Head = load()
    ns.Daylight.SetOwn("banners.headOn", false)
    say(DUI, { new = true })
    local f = Head.frame
    local function snap()
        local r, gr, b = f.text:GetTextColor()
        return table.concat({ f.bar:GetAlpha(), f.bar:GetHeight(), f.shade:GetAlpha(), f.headY, f.headH, f.size, tostring(f.name:IsVisible()), tostring(f.glow:GetParent()),
            DUI.Style.GetShell(f.panel):GetAlpha(), DUI.Style.GetShell(f.tab):GetAlpha(), r, gr, b, tostring((f.text:GetFont())) }, "|")
    end
    local was = snap()
    for _, key in ipairs({ "banners.headOn", "banners.enabled", "enabled" }) do
        ns.Daylight.SetOwn("banners.headOn", true)
        ns.Daylight.SetOwn(key, true)
        stub.RunTimers()
        T.truthy(ns.HeadLook.On(), key)
        T.truthy(snap() ~= was)
        ns.Daylight.SetOwn(key, false)
        stub.RunTimers()
        settle(DUI)
        T.falsy(ns.HeadLook.On(), key)
        T.eq(snap(), was, key)
        T.falsy(ns.HeadLook.Of(f).tag:IsShown())
        ns.Daylight.SetOwn(key, true)
    end
    noErrors()
end)

T.test("talking head: closed in the middle of a talk, the fading copy wears the look", function()
    local DUI, ns, Head, g = load()
    say(DUI, { new = true })
    g.MainFrame.CloseButton:GetScript("OnClick")(g.MainFrame.CloseButton)
    noErrors()
    local c = Head.ghost
    T.truthy(c and ns.HeadLook.Of(c) and ns.HeadLook.Of(c).on, "the copy")
    T.eq(ns.HeadLook.Of(c).words:GetText(), "Thrall")
end)

T.test("talking head: the settings' sample draws", function()
    local _, ns = load()
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(1, 1)
    local parts = ns.HeadLook.Sample("head", host)
    ns.HeadLook.PaintSample(parts[1])
    noErrors()
    T.near(ns.HeadLook.Of(parts[1]).voice:GetValue(), 0.6, 1e-6)
end)
