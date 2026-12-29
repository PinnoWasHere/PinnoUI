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

-- Every OnUpdate of PinnoUI's own two drivers, n steps.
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

T.test("button motion: a main action calls with the slash, or the pop lines once picked, and rests under the pointer", function()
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
    T.falsy(s.ring or s.tick11, "no pop lines")
    T.near(high.bright, 1, 1e-6, "at full strength")
    T.eq(next(ns.ButtonMotion.Of(other).parts), nil, "any other button does not call")

    ns.Links.SetGlobal("panel.buttonGlow", "pop")
    ns.Links.Changed("panel.buttonGlow")
    stub.RunTimers()
    b.Paint()
    s = seen(200)
    T.truthy(s.ring and s.tick11 and s.tick23, "pop lines")
    T.falsy(s.bright, "no slash")

    b:GetScript("OnEnter")(b)
    run(1)
    T.truthy(m.call.at > 0 and m.call.at < 1, "eases away")
    run(30)
    T.eq(m.call.at, 0, "rests")
    s = seen(120)
    T.falsy(s.ring or s.tick11, "nothing under the pointer")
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

T.test("button motion: a close button's X eases to its color and back", function()
    local DUI = load()
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(200, 100)
    host:SetPoint("CENTER")
    local b = DUI.Widgets.Close(host, function() end)
    b:SetPoint("CENTER")
    local rest = { b.icon:GetVertexColor() }
    b:GetScript("OnEnter")(b)
    T.near(b.icon:GetVertexColor(), rest[1], 1e-6, "not in one step")
    local mid
    run(1)
    mid = { b.icon:GetVertexColor() }
    run(30)
    local hot, accent = { b.icon:GetVertexColor() }, { DUI.Style.Accent() }
    for i = 1, 3 do T.near(hot[i], accent[i], 1e-6, "the accent") end
    T.truthy(math.abs(mid[1] - hot[1]) + math.abs(mid[2] - hot[2]) + math.abs(mid[3] - hot[3]) > 0.01, "on its way first")
    b:GetScript("OnLeave")(b)
    run(30)
    for i = 1, 3 do T.near((select(i, b.icon:GetVertexColor())), rest[i], 1e-6, "back") end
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
