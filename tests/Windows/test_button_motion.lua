local stub = require("stub")
local R = require("reach")

-- How a button of the windows moves in the comic look (ButtonMotion.lua), on Daylight UI's real Widgets and Skins Kit in a fake game.

local DT = 1 / 60

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, skins = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
    end })
    stub.RunTimers()
    ns.Passage.Seconds = function() return 0.2 end      -- 0 in the fake game
    R.set(ns, "enabled", true)
    while not ns.WindowButtons.Searched() do stub.RunTimers() end
    stub.RunTimers()
    return DUI, ns, DUI.Skins.Kit()
end

local function place(b, w)
    b:SetSize(w or 150, 32)
    b:SetPoint("CENTER", b:GetParent(), "CENTER", 0, 0)
    return b
end

local function button(DUI, main, w)
    local b = place(DUI.Widgets.Button(UIParent, "Accept"), w)
    if main then DUI.Win.Parts.Tone(b, "main") end
    stub.RunTimers()
    b.Paint()
    return b
end

-- Every OnUpdate of PenUltimate UI's own two drivers, n steps.
local function run(n, each)
    for i = 1, n do
        local f = EnumerateFrames()
        local due = {}
        while f do
            if f.GetScript and f:GetScript("OnUpdate") and f:IsVisible() then due[#due + 1] = f end
            f = EnumerateFrames(f)
        end
        for _, u in ipairs(due) do
            if u:IsVisible() and u:GetScript("OnUpdate") then stub.RunOnUpdate(u, DT) end
        end
        if each then each(i) end
    end
end

local function shown(m, key)
    local t = m.parts[key]
    if not t then return false end
    if t.quads then return t.on == true end
    return t:IsShown()
end

local function alpha(m, key)
    local t = m.parts[key]
    if not shown(m, key) then return 0 end
    if t.quads then t = t.quads[1] end
    return (select(4, t:GetVertexColor()))
end

local function lit(host)
    for _, pool in ipairs({ host.glowDots, host.glowStrips }) do
        for _, t in ipairs(pool) do if t:IsShown() then return true end end
    end
    return false
end

T.test("button motion: the pointer grows the dots and the shadow in, and both go again, with no line of Daylight UI's", function()
    local DUI, ns = load()
    local b = button(DUI)
    local m = ns.ButtonMotion.Of(b)
    T.truthy(m.lean > 0, "it leans")
    T.falsy(shown(m, "dots") or shown(m, "below"), "nothing at rest")
    b:GetScript("OnEnter")(b)
    local last = 0
    run(40, function(i)
        T.truthy(m.heat >= last and m.heat - last < 0.5, "step " .. i .. " eases")
        last = m.heat
        for _, k in ipairs({ "top", "right", "bottom", "left" }) do T.eq(b.trace[k]:GetAlpha(), 0, "Daylight UI's line stays out") end
    end)
    T.eq(m.heat, 1, "lit")
    T.truthy(shown(m, "dots") and shown(m, "right") and shown(m, "below"), "dots and shadow")
    b:GetScript("OnLeave")(b)
    run(1)
    T.truthy(m.heat > 0, "they do not go in one step")
    run(40)
    T.falsy(shown(m, "dots") or shown(m, "right") or shown(m, "below"), "gone")
    R.noErrors()
end)

T.test("button motion: a press darkens and takes the shadow, letting go snaps an outline off, dragging off does not", function()
    local DUI, ns = load()
    local b = button(DUI)
    local m = ns.ButtonMotion.Of(b)
    b:GetScript("OnEnter")(b)
    run(40)
    b:SetButtonState("PUSHED")
    run(1)
    T.truthy(m.press.at > 0 and m.press.at < 1, "eases down")
    run(20)
    T.near(alpha(m, "shade"), 0.85, 1e-6, "dark")
    T.falsy(shown(m, "below"), "the shadow closed")
    b:SetButtonState("NORMAL")
    local seen, most = 0, 0
    run(30, function()
        if shown(m, "snap") then seen, most = seen + 1, math.max(most, alpha(m, "snap")) end
    end)
    T.truthy(seen > 10 and most > 0.4, "an outline for " .. seen .. " steps")
    T.falsy(shown(m, "snap") or shown(m, "shade"), "all gone")
    T.truthy(shown(m, "below"), "the shadow is back")
    b:SetButtonState("PUSHED")
    run(20)
    b:GetScript("OnLeave")(b)
    b:SetButtonState("NORMAL")
    run(30, function() T.falsy(shown(m, "snap"), "dragged off: no outline") end)
    R.noErrors()
end)

T.test("button motion: a main action calls with the slash, and rests under the pointer", function()
    local DUI, ns = load()
    local b, other = button(DUI, true), button(DUI)
    local m = ns.ButtonMotion.Of(b)
    local function seen(n)
        local out, high = {}, {}
        run(n, function()
            for key in pairs(m.parts) do
                if shown(m, key) then out[key] = true end
                local a = alpha(m, key)
                high[key] = math.max(high[key] or 0, a)
            end
            T.falsy(lit(b), "Daylight UI's lights stay out")
        end)
        return out, high
    end
    local s, high = seen(200)
    T.truthy(s.bright and s.thin and s.trail, "slash")
    T.near(high.bright, 1, 1e-6, "at full strength")
    T.eq(next(ns.ButtonMotion.Of(other).parts), nil, "any other button does not call")

    b:GetScript("OnEnter")(b)
    run(1)
    T.truthy(m.call.at > 0 and m.call.at < 1, "eases away")
    run(30)
    T.eq(m.call.at, 0, "rests")
    s = seen(120)
    T.falsy(s.bright or s.thin, "nothing under the pointer")
    b:GetScript("OnLeave")(b)
    run(60)
    T.eq(m.call.at, 1, "and comes back")
    b.SetOff(true)
    run(40)
    T.eq(m.call.at, 0, "turned off, it stops")
    R.noErrors()
end)

T.test("button motion: Daylight UI's none and motion off call for nothing, and its switch off gives its own back", function()
    local DUI, ns = load()
    local b = button(DUI, true)
    run(10)
    DUI:Set("general", "motion", false)
    DUI.NotifyStyleChanged()
    b.Paint()
    run(120)
    local m = ns.ButtonMotion.Of(b)
    T.falsy(shown(m, "bright"), "motion off")
    b:GetScript("OnEnter")(b)
    run(1)
    T.eq(m.heat, 1, "the pointer lights it at once")
    b:GetScript("OnLeave")(b)
    DUI:Set("general", "motion", true)
    DUI:Set("general", "buttonGlow", "none")
    local none = button(DUI, true)
    run(120)
    T.falsy(ns.Daylight.Buttons.Calls(none), "none")

    DUI:Set("general", "buttonGlow", "circle")
    b.RefreshGlow()
    run(5)
    T.falsy(lit(b), "Daylight UI's lights stay out")
    ns.Links.SetGlobal("panel.buttonMotion", false)
    ns.Links.Changed("panel.buttonMotion")
    stub.RunTimers()
    run(5)
    T.truthy(lit(b), "back once the comic animations are off")
    for _, key in ipairs({ "bright", "dots", "below" }) do T.falsy(shown(m, key), key .. " is gone") end
    ns.Links.SetGlobal("panel.buttonMotion", nil)
    ns.Links.Changed("panel.buttonMotion")
    stub.RunTimers()
    run(5)
    T.falsy(lit(b), "and out again")
    R.set(ns, "otherOn", false)
    run(5)
    T.truthy(lit(b), "a button given back glows as Daylight UI's")
    R.noErrors()
end)

T.test("button motion: a small square button of the Skins' has the shadow and the press, no dots, and no pale wash", function()
    local _, ns, Kit = load()
    local b = place(CreateFrame("Button", nil, UIParent), 32)
    Kit.PageButton(b, "left")
    stub.RunTimers()
    local m = ns.ButtonMotion.Of(b)
    T.truthy(m and m.lean == 0, "square")
    b:GetScript("OnEnter")(b)
    run(40)
    T.truthy(shown(m, "below") and not shown(m, "dots"), "shadow alone")
    local washes = 0
    for _, t in ipairs({ b:GetRegions() }) do
        if t.GetDrawLayer and t:GetDrawLayer() == "HIGHLIGHT" and t ~= b:GetHighlightTexture() then
            washes = washes + 1
            T.eq(t:GetAlpha(), 0, "the wash stays out")
        end
    end
    T.truthy(washes > 0, "it has one")
    b:SetButtonState("PUSHED")
    run(20)
    T.truthy(shown(m, "shade"), "pressed")
    R.noErrors()
end)

T.test("button motion: the lights round a game button's frame are the slash too", function()
    local DUI, ns = load()
    local b, host = button(DUI), CreateFrame("Frame", nil, UIParent)
    DUI.Widgets.GlowAround(host, true, { style = "circle", frame = b })
    T.truthy(ns.Daylight.Buttons.Calls(b), "it calls")
    run(60)
    T.falsy(lit(host), "Daylight UI's lights stay out")
    T.truthy(ns.ButtonMotion.Of(b).call.at > 0, "the slash runs")
    DUI.Widgets.GlowAround(host, false)
    run(60)
    T.eq(ns.ButtonMotion.Of(b).call.at, 0, "and ends")
    R.noErrors()
end)

-- PenUltimate UI's X over x, Daylight UI's: its record, its tag's color and the contrast of the X on it.
local function cross(ns, x)
    local m = ns.ButtonMotion.CrossOf(x)
    local tag, ink = { m.o.cell.fill:GetVertexColor() }, { m.o.strokes[1]:GetVertexColor() }
    return m, tag, ns.Style.Contrast(tag, ink)
end

local function onTag(m) return m.on and m.box ~= nil and m.o.cell.fill:IsShown() and m.o.strokes[1]:IsShown() end

-- A window of Daylight UI's 300 by 200, its close button and the X's record.
local function closing(DUI, ns)
    local f = DUI.Win.New({ name = "ReportWindow", title = "Report", w = 300, h = 200, compact = true })
    f:Show()
    stub.RunTimers()
    stub.RunTimers()
    return f, f.close, ns.ButtonMotion.CrossOf(f.close.icon)
end

T.test("button motion: a window's close button is a tag in its corner, gold under the pointer, its X smaller pressed", function()
    local DUI, ns = load()
    local f, b, m = closing(DUI, ns)
    T.truthy(onTag(m), "on a tag")
    T.falsy(b.icon:IsShown(), "Daylight UI's own is out of sight")
    local point, at, to, x, y = m.o.cell.box:GetPoint(1)
    T.eq(point .. ">" .. to, "TOPRIGHT>TOPRIGHT")
    T.eq(at, m.box)
    T.truthy(m.edge > 0, "inside the border")
    T.near(x, -ns.Geometry.Px(b, m.edge), 1e-6)
    T.near(y, x, 1e-6)
    T.eq(m.box:GetParent(), f, "the window's")
    local _, tag, reads = cross(ns, b.icon)
    T.rgb(tag, ns.Style.SHEET.plate, "at rest")
    T.truthy(reads >= ns.Style.TEXT_READS, "its X reads")
    b:GetScript("OnEnter")(b)
    T.eq(m.heat.at, 0, "not in one step")
    run(1)
    T.truthy(m.heat.at > 0 and m.heat.at < 1, "on its way first")
    run(30)
    _, tag, reads = cross(ns, b.icon)
    T.rgb(tag, ns.Style.COMIC.gold, "gold")
    T.truthy(reads >= ns.Style.TEXT_READS, "its X reads")
    b:GetScript("OnMouseDown")(b)
    run(30)
    T.eq(m.press.at, 1, "pressed")
    b:GetScript("OnMouseUp")(b)
    b:GetScript("OnLeave")(b)
    run(30)
    T.eq(m.press.at + m.heat.at, 0, "back")
    R.noErrors()
end)

-- Stands button b and the X x on it with their middle right and down units in from the top right corner of box, which is at 1000, 800.
local function standing(box, b, x, right, down)
    box.GetRight, box.GetTop = function() return 1000 end, function() return 800 end
    for _, r in ipairs({ b, x }) do r.GetCenter = function() return 1000 - right, 800 - down end end
end

T.test("button motion: a windows setting draws the Xs again only when it changes their window's border", function()
    local DUI, ns = load()
    closing(DUI, ns)
    local drawn, crosses = 0, ns.ButtonMotion.Crosses
    ns.ButtonMotion.Crosses = function() drawn = drawn + 1 return crosses() end
    for _, key in ipairs({ "trackerBodyAlpha", "bodyColor", "sectionSize" }) do
        T.truthy(ns.Style.WindowReach(key), key .. " is a layer's")
        ns.WindowButtons.Apply("windows." .. key)
        T.eq(drawn, 0, key)
    end
    ns.WindowButtons.Apply("windows.borderSize")
    T.eq(drawn, 1, "the border")
    ns.WindowButtons.Apply("windows.characterOn")
    T.eq(drawn, 2, "a switch")
    ns.WindowButtons.Apply()
    T.eq(drawn, 3, "any")
    R.noErrors()
end)

T.test("button motion: the whole tag takes the pointer, and nothing past it", function()
    local DUI, ns = load()
    local _, b, m = closing(DUI, ns)
    standing(m.box, b, b.icon, 21, 27)
    ns.ButtonMotion.Crosses()
    local left, right, top, bottom = unpack(b.__hitRect)
    local tag, edge, half = m.o.cell.box, ns.Geometry.Px(b, m.edge), b:GetWidth() / 2
    T.near(979 - half + left, 1000 - edge - tag:GetWidth(), 0.01, "from its left end")
    T.near(979 + half - right, 1000, 0.01, "to the window's side")
    T.near(773 + half - top, 800, 0.01, "from the window's top")
    T.near(773 - half + bottom, 800 - edge - tag:GetHeight(), 0.01, "to its foot")
end)

T.test("button motion: an X far from its window's corner stands bare in its place", function()
    local DUI, ns = load()
    local _, b, m = closing(DUI, ns)
    standing(m.box, b, b.icon, 140, 90)
    ns.ButtonMotion.Crosses()
    T.falsy(m.box or m.o.cell.fill:IsShown(), "no tag")
    T.truthy(m.o.strokes[1]:IsShown(), "the X alone")
end)

T.test("button motion: a protected close button takes its new reach after the fight", function()
    local DUI, ns = load()
    local b = CreateFrame("Button", nil, UIParent)
    b.IsProtected = function() return true end
    b:SetHitRectInsets(0, 0, 0, 0)
    stub.combat = true
    ns.Daylight.Buttons.Reach(b, 1, 2, 3, 4)
    T.eq(b.__hitRect[1], 0, "not in the fight")
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.eq(b.__hitRect[1], 1, "then it does")
end)

T.test("button motion: the small X of a field stands bare in its place", function()
    local DUI, ns = load()
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(300, 24)
    host:SetPoint("CENTER")
    local b = DUI.Widgets.Close(host, function() end, 18, 10)
    b:SetPoint("RIGHT", host, "RIGHT", -4, 0)
    stub.RunTimers()
    local m = ns.ButtonMotion.CrossOf(b.icon)
    T.truthy(m.on and m.o.strokes[1]:IsShown(), "PenUltimate UI's X")
    T.falsy(m.box or m.o.cell.fill:IsShown(), "no tag")
    T.eq(select(2, m.o.cell.box:GetPoint(1)), b.icon, "where it was")
    T.rgb({ m.o.strokes[1]:GetVertexColor() }, ns.Style.COMIC.text)
    b:GetScript("OnEnter")(b)
    run(30)
    T.rgb({ m.o.strokes[1]:GetVertexColor() }, ns.Style.COMIC.gold, "gold under the pointer")
    R.noErrors()
end)

T.test("button motion: a close button of the game's wears the same tag, and Daylight UI's comes back with the look off", function()
    local DUI, ns, Kit = load()
    local f = CreateFrame("Frame", "SomeGameFrame", UIParent)
    f:SetSize(300, 200)
    f:SetPoint("CENTER")
    local b = CreateFrame("Button", nil, f)
    b:SetSize(32, 32)
    b:SetPoint("TOPRIGHT")
    b:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
    Kit.Close(b)
    stub.RunTimers()
    local x = DUI.Widgets.DressClose(b)
    local m = cross(ns, x)
    T.falsy(m.box, "no box of PenUltimate UI's yet: no tag")
    DUI.Style.Shell(f, { window = true })
    stub.RunTimers()
    stub.RunTimers()
    T.truthy(onTag(m) and not x:IsShown(), "on a tag once the window has its box")
    b:GetScript("OnEnter")(b)
    run(30)
    T.eq(m.heat.at, 1, "lit")
    R.set(ns, "otherOn", false)
    stub.RunTimers()
    T.truthy(x:IsShown(), "Daylight UI's again")
    T.falsy(m.o.cell.fill:IsShown() or m.o.strokes[1]:IsShown(), "PenUltimate UI's is gone")
    T.eq(b.__hitRect[1], -DUI.Widgets.CLOSE_REACH_LEFT, "and its reach is back")
    R.set(ns, "otherOn", true)
    stub.RunTimers()
    stub.RunTimers()
    T.truthy(onTag(m) and not x:IsShown(), "and back")
    R.noErrors()
end)

T.test("button motion: the driver sleeps once nothing moves", function()
    local DUI, ns = load()
    local b = button(DUI, true)
    run(30)
    b:Hide()
    run(2)
    local m = ns.ButtonMotion.Of(b)
    local clock = m.clock
    run(10)
    T.eq(m.clock, clock, "a hidden button's call waits")
    b:Show()
    run(60)
    T.truthy(m.clock > 0, "and goes on as it shows")
    R.noErrors()
end)
