local stub = require("stub")
local R = require("reach")
local W = require("tooltip_world")
local NW = require("npcworld")
require("former_look").Use()

-- The line round a hovered button and a main action's lights in the hover edge's color (Daylight.Buttons.Ink, D21;
-- docs/tasks/button-highlights.yaml), on Daylight UI's real Widgets and Skins Kit in a fake game.

local CUSTOM = { 0.2, 0.4, 0.6 }
local SIDES = { "top", "right", "left", "bottom" }

local function load(skins)
    local DUI, ns = stub.LoadPlugin({ module = true, skins = skins, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
    end })
    stub.RunTimers()
    return DUI, ns
end

local function turnOn(ns)
    R.set(ns, "enabled", true)
    while not ns.WindowButtons.Searched() do stub.RunTimers() end
    stub.RunTimers()
end

local function place(b)
    b:SetSize(120, 24)
    b:SetPoint("CENTER", b:GetParent(), "CENTER", 0, 0)
    return b
end

local function button(DUI, main)
    local b = place(DUI.Widgets.Button(UIParent, "Accept"))
    if main then DUI.Win.Parts.Tone(b, "main") end
    return b
end

local function run(DUI, n, dt)
    local driver = DUI.Motion.Driver()
    for _ = 1, driver and n or 0 do stub.RunOnUpdate(driver, dt) end
end

local function colorOf(t)
    local g = t.__gradient
    if not g then return R.vc(t), R.vc(t) end
    return { g[2].r, g[2].g, g[2].b }, { g[3].r, g[3].g, g[3].b }
end

local function same(a, b)
    for i = 1, 3 do if math.abs(a[i] - b[i]) > 1e-6 then return false end end
    return true
end

-- The shown strips and lights of trace tr are all in color (want true) or none is.
local function traced(tr, color, want, what)
    local n = 0
    for _, k in ipairs(SIDES) do
        if tr[k]:IsShown() then
            n = n + 1
            local from, to = colorOf(tr[k])
            T.eq(same(from, color) and same(to, color), want, what .. ": the " .. k .. " strip")
        end
    end
    T.truthy(n > 0, what .. ": a strip shows")
    for i, g in ipairs(tr.gleams) do
        if g:IsShown() then T.eq(same(R.vc(g), color), want, what .. ": light " .. i) end
    end
end

local function lights(host)
    local out = {}
    for _, pool in ipairs({ host.glowDots, host.glowStrips }) do
        for _, t in ipairs(pool) do if t:IsShown() then out[#out + 1] = t end end
    end
    return out
end

local function glows(host, color, want, what)
    local list = lights(host)
    T.truthy(#list > 0, what .. ": lights show")
    for i, t in ipairs(list) do
        local from, to = colorOf(t)
        T.eq(same(from, color) and same(to, color), want, what .. ": light " .. i)
    end
end

-- The shown lights' places, sizes and opacity: all but their color.
local function shapeOf(host)
    local out = {}
    for _, t in ipairs(lights(host)) do
        local _, _, _, x, y = t:GetPoint(1)
        local g = t.__gradient
        out[#out + 1] = table.concat({ x, y, t:GetWidth(), t:GetHeight(), t:GetAlpha(), g and g[2].a or 1, g and g[3].a or 1 }, " ")
    end
    return table.concat(out, "\n")
end

local function step(b, dt) stub.RunOnUpdate(b.glowDriver, dt) end

T.test("highlights: a hovered button's line runs in the class color at every step, with a gradient accent and a plain one", function()
    for _, accent in ipairs({ "classGradient", "gradient", "blue" }) do
        local DUI, ns = load()
        DUI:Set("general", "accent", accent)
        turnOn(ns)
        local b, class = button(DUI), R.classColor(ns)
        b:GetScript("OnEnter")(b)
        for i = 1, 40 do
            run(DUI, 1, 0.02)
            traced(b.trace, class, true, accent .. ", step " .. i)
            T.eq(b.trace.top.__gradient ~= nil, DUI.Style.AccentPair() ~= nil, accent .. ": a strip drawn as a gradient takes the color as one")
        end
        T.eq(b.trace.p, 1, accent .. ": all round")
        b:GetScript("OnLeave")(b)
        run(DUI, 1, 0.02)
        traced(b.trace, class, true, accent .. ", drawing back")
        run(DUI, 40, 0.02)
        T.falsy(b.trace.top:IsShown(), accent .. ": gone at rest")
        b.SetActive(true)
        run(DUI, 40, 0.02)
        traced(b.trace, class, true, accent .. ", kept lit")
        DUI.NotifyStyleChanged()
        stub.RunTimers()
        traced(b.trace, class, true, accent .. ", after a style change")
        R.noErrors()
    end
end)

T.test("highlights: with motion off the line is in the class color at once", function()
    local DUI, ns = load(true)
    local Kit = DUI.Skins.Kit()
    turnOn(ns)
    DUI:Set("general", "motion", false)
    local b, page = button(DUI), place(CreateFrame("Button", nil, UIParent))
    Kit.PageButton(page, "left")
    b:GetScript("OnEnter")(b)
    page:GetScript("OnEnter")(page)
    traced(b.trace, R.classColor(ns), true, "Daylight UI's")
    traced(Kit.TraceOf(page), R.classColor(ns), true, "a page button of the game's")
    R.noErrors()
end)

T.test("highlights: a main action's lights are in the class color in every style, and nothing but their color differs", function()
    for _, style in ipairs({ "circle", "comet", "breathe", "twinkle", "shine" }) do
        local seen = {}
        for _, on in ipairs({ false, true }) do
            local DUI, ns = load()
            DUI:Set("general", "buttonGlow", style)
            if on then turnOn(ns) end
            local b, list = button(DUI, true), {}
            for i = 1, 60 do
                step(b, 1 / 60)
                if on and #lights(b) > 0 then glows(b, R.classColor(ns), true, style .. ", step " .. i) end
                list[i] = shapeOf(b)
            end
            seen[#seen + 1] = table.concat(list, "\n\n")
            R.noErrors()
        end
        T.eq(seen[1], seen[2], style .. ": places, sizes and opacity are Daylight UI's")
    end
end)

T.test("highlights: Daylight UI's none and motion off light nothing", function()
    local DUI, ns = load()
    turnOn(ns)
    DUI:Set("general", "buttonGlow", "none")
    T.falsy(button(DUI, true).glowDriver, "none")
    DUI:Set("general", "buttonGlow", "circle")
    local b = button(DUI, true)
    DUI:Set("general", "motion", false)
    DUI.NotifyStyleChanged()
    stub.RunTimers()
    T.falsy(b.glowDriver:IsShown(), "motion off")
    R.noErrors()
end)

T.test("highlights: the Windows page's hover edge color rules both, at once, whatever its opacity", function()
    local DUI, ns = load()
    turnOn(ns)
    local b, main = button(DUI), button(DUI, true)
    b.SetActive(true)
    run(DUI, 40, 0.02)
    R.set(ns, "litColor", CUSTOM)
    R.set(ns, "litSource", "custom")
    traced(b.trace, CUSTOM, true, "the line")
    glows(main, CUSTOM, true, "the lights")
    local alpha = select(4, b.trace.top:GetVertexColor())
    R.set(ns, "litAlpha", 0.1)
    traced(b.trace, CUSTOM, true, "at 10%")
    T.eq(select(4, b.trace.top:GetVertexColor()), alpha, "at the strength Daylight UI gives it")
    R.noErrors()
end)

T.test("highlights: off gives Daylight UI's colors back at once in a fight, mid-way too, and on takes them again", function()
    for _, path in ipairs({ "windows.otherOn", "windows.enabled", "enabled" }) do
        local DUI, ns = load()
        ns.Player.OwnClass = function() end      -- the accent stays Daylight UI's own gradient
        ns.Daylight.HoldAccent(false)
        DUI:Set("general", "accent", "gradient")
        turnOn(ns)
        local b, main, class = button(DUI), button(DUI, true), R.classColor(ns)
        b:GetScript("OnEnter")(b)
        run(DUI, 3, 0.02)
        traced(b.trace, class, true, path .. ": on")
        stub.EnterCombat()
        ns.Daylight.SetOwn(path, false)
        local lo, hi = DUI.Style.AccentPair()
        traced(b.trace, class, false, path .. ": off")
        T.truthy(same(colorOf(b.trace.top), lo), path .. ": the accent")
        T.truthy(main.glowColors[1] == lo and main.glowColors[2] == hi, path .. ": the lights' two colors are the accent's")
        glows(main, class, false, path .. ": the lights")
        run(DUI, 1, 0.02)
        traced(b.trace, class, false, path .. ": the next step")
        for _, g in ipairs(b.trace.gleams) do R.near(R.vc(g), DUI.Widgets.BUTTON.gleam.color, path .. ": the running lights") end
        stub.LeaveCombat()
        stub.RunTimers()
        ns.Daylight.SetOwn(path, true)
        stub.RunTimers()
        traced(b.trace, class, true, path .. ": on again")
        glows(main, class, true, path .. ": the lights on again")
        R.noErrors()
    end
end)

T.test("highlights: a footer button of the 14 windows too, with Everything else off, and at once in a fight", function()
    local DUI, ns = R.load(NW.world({}))
    R.set(ns, "otherOn", false)
    R.set(ns, "enabled", true)
    NW.Merchant()
    for _ = 1, 30 do stub.RunTimers() end
    local b, class = DaylightUINpc.pages.shop.foot.buttons[1], R.classColor(ns)
    T.truthy(ns.Windows.Kit.HasButton(b), "Windows.lua draws it")
    b:SetSize(120, 24)
    b.SetOff(false)
    b.SetGlow(true)
    b.SetActive(true)
    run(DUI, 40, 0.02)
    traced(b.trace, class, true, "the line")
    glows(b, class, true, "the lights")
    for _, path in ipairs({ "windows.npcOn", "windows.enabled" }) do
        stub.EnterCombat()
        ns.Daylight.SetOwn(path, false)
        traced(b.trace, class, false, path .. " off in a fight")
        glows(b, class, false, path .. " off in a fight, the lights")
        b.Hover(true)
        traced(b.trace, class, false, path .. ", hovered after it")
        stub.LeaveCombat()
        for _ = 1, 5 do stub.RunTimers() end
        traced(b.trace, class, false, path .. ", after the fight")
        ns.Daylight.SetOwn(path, true)
        for _ = 1, 30 do stub.RunTimers() end
        traced(b.trace, class, true, path .. " on again")
    end
    stub.EnterCombat()
    ns.Daylight.SetOwn("enabled", false)
    traced(b.trace, class, false, "PinnoUI off in a fight")
    glows(b, class, false, "PinnoUI off in a fight, the lights")
    R.noErrors()
end)

T.test("highlights: Daylight UI's settings and setup keep its accent, and so does a line on no button", function()
    local DUI, ns = load()
    turnOn(ns)
    local class = R.classColor(ns)
    for _, name in ipairs({ "DaylightUIOptions", "DaylightUIInstaller" }) do
        local b = button(DUI, true)
        b:SetParent(_G[name] or CreateFrame("Frame", name, UIParent))
        stub.RunTimers()
        b.SetActive(true)
        run(DUI, 40, 0.02)
        traced(b.trace, class, false, name)
        glows(b, class, false, name .. ": the lights")
    end
    local tr = DUI.Widgets.Trace(place(CreateFrame("Frame", nil, UIParent)), 0, 2)
    tr.Draw(1)
    traced(tr, class, false, "a bare line")
    R.noErrors()
end)

T.test("highlights: a glow run round a button takes the color, and one with its caller's own color keeps it", function()
    local DUI, ns = load()
    local early = button(DUI)
    turnOn(ns)
    local GREEN = { 0.1, 0.9, 0.2 }
    local host, given, bare = {}, {}, {}
    DUI.Widgets.GlowAround(host, true, { frame = early, parent = early })
    run(DUI, 40, 0.02)
    glows(host, R.classColor(ns), true, "the ready check's kind")
    local other = button(DUI)
    DUI.Widgets.GlowAround(given, true, { frame = other, parent = other, lo = GREEN })
    run(DUI, 40, 0.02)
    glows(given, GREEN, true, "a caller's own color")
    local icon = place(CreateFrame("Frame", nil, UIParent))
    DUI.Widgets.GlowAround(bare, true, { frame = icon, parent = icon })
    run(DUI, 40, 0.02)
    glows(bare, R.classColor(ns), false, "round an icon")
    R.set(ns, "otherOn", false)
    glows(host, R.classColor(ns), false, "given back")
    glows(given, GREEN, true, "and the caller's stays")
    R.noErrors()
end)

-- A vendor's window with its footer button b lit and glowing, and a button of Daylight UI's own beside it, in the same state.
local function bothKinds(otherOn)
    local DUI, ns = R.load(NW.world({}))
    R.set(ns, "otherOn", otherOn)
    if otherOn then turnOn(ns) else R.set(ns, "enabled", true) end
    NW.Merchant()
    for _ = 1, 30 do stub.RunTimers() end
    local foot, own = DaylightUINpc.pages.shop.foot.buttons[1], button(DUI, true)
    T.truthy(ns.Windows.Kit.HasButton(foot), "Windows.lua draws the vendor's")
    foot:SetSize(120, 24)
    foot.SetOff(false)
    foot.SetGlow(true)
    for _, b in ipairs({ foot, own }) do b.SetActive(true) end
    run(DUI, 40, 0.02)
    return DUI, ns, foot, own
end

T.test("highlights: a color picked or reset in a fight reaches both kinds of button at once, and stays as they are drawn again", function()
    local DUI, ns, foot, own = bothKinds(true)
    local class = R.classColor(ns)
    local function all(color, what)
        for name, b in pairs({ ["the vendor's"] = foot, ["Daylight UI's own"] = own }) do
            traced(b.trace, color, true, name .. " line, " .. what)
            glows(b, color, true, name .. " lights, " .. what)
        end
    end
    all(class, "before")
    stub.EnterCombat()
    ns.Daylight.SetOwn("windows.litColor", CUSTOM)
    ns.Daylight.SetOwn("windows.litSource", "custom")
    all(CUSTOM, "picked")
    for _, b in ipairs({ foot, own }) do
        b.Hover(true)
        b.Paint()
    end
    all(CUSTOM, "drawn again")
    ns.Daylight.SetOwn("windows.litSource", "class")
    all(class, "reset")
    stub.LeaveCombat()
    for _ = 1, 5 do stub.RunTimers() end
    all(class, "after the fight")
    R.noErrors()
end)

T.test("highlights: off while the line runs in keeps the lights on its ends, in Daylight UI's color", function()
    local DUI, ns = load()
    turnOn(ns)
    local b = button(DUI)
    b:GetScript("OnEnter")(b)
    run(DUI, 3, 0.02)
    local tr = b.trace
    T.truthy(tr.p > 0 and tr.p < 1 and tr.gleams[1]:IsShown(), "mid-way")
    local alpha = tr.gleams[1]:GetAlpha()
    stub.EnterCombat()
    ns.Daylight.SetOwn("windows.otherOn", false)
    for i, g in ipairs(tr.gleams) do
        T.truthy(g:IsShown(), "light " .. i .. " still shows")
        T.near(g:GetAlpha(), alpha, 1e-6, "light " .. i .. " as bright")
        R.near(R.vc(g), DUI.Widgets.BUTTON.gleam.color, "light " .. i)
    end
    R.noErrors()
end)

T.test("highlights: lights already running round a button when the look goes on for the first time take its color", function()
    local DUI, ns = load()
    local b, host = button(DUI), {}
    DUI.Widgets.GlowAround(host, true, { frame = b, parent = b })
    run(DUI, 40, 0.02)
    glows(host, R.classColor(ns), false, "off")
    turnOn(ns)
    glows(host, R.classColor(ns), true, "on")
    R.set(ns, "enabled", false)
    glows(host, R.classColor(ns), false, "off again")
    R.noErrors()
end)

T.test("highlights: a settings page Daylight UI builds off the screen in controller mode keeps its look, boxes too", function()
    local DUI, ns = load()
    turnOn(ns)
    DUI.Pad.On = function() return true end
    local page = CreateFrame("Frame", nil, DUI.OptionsPanel.PageHome())
    local b = place(DUI.Widgets.Button(page, "Install"))
    b.SetActive(true)
    b.SetGlow(true)
    local card = CreateFrame("Frame", nil, page)
    card:SetSize(200, 80)
    local shell = DUI.Style.Shell(card, {})
    local function theirs(what)
        T.falsy(ns.Shells.On(shell), what .. ": no box")
        T.falsy(ns.WindowButtons.On(b), what .. ": no housing")
        traced(b.trace, R.classColor(ns), false, what)
        glows(b, R.classColor(ns), false, what .. ": the lights")
    end
    run(DUI, 40, 0.02)
    theirs("as it is made")
    stub.RunTimers()
    theirs("a frame later")
    page:SetParent(_G.DaylightUIOptions or CreateFrame("Frame", "DaylightUIOptions", UIParent))
    stub.RunTimers()
    theirs("in the window")
    R.noErrors()
end)

T.test("highlights: in a fight only a switch or the color itself has the footer buttons asked again", function()
    local _, ns, foot = bothKinds(false)
    local asked, chain = 0, ns.Daylight.Shells.Chain
    ns.Daylight.Shells.Chain = function(f)
        if f == foot then asked = asked + 1 end
        return chain(f)
    end
    stub.EnterCombat()
    for _, e in ipairs({ { "windows.bodyAlpha", 0.5 }, { "windows.litAlpha", 0.5 }, { "player.scale", 1.1 }, { "player.enabled", true } }) do
        ns.Daylight.SetOwn(e[1], e[2])
        T.eq(asked, 0, e[1])
    end
    ns.Daylight.SetOwn("windows.npcOn", false)
    T.truthy(asked > 0, "the window's switch")
    R.noErrors()
end)

T.test("highlights: what they cost", function()
    local function measure(on)
        local DUI, ns = load()
        DUI:Set("general", "accent", "gradient")
        if on then turnOn(ns) end
        local b, main = button(DUI), button(DUI, true)
        local hover = W.cost(function()
            b.Hover(true)
            run(DUI, 60, 1 / 60)
            b.Hover(false)
            run(DUI, 60, 1 / 60)
        end)
        local calls = 0
        for _, k in ipairs(SIDES) do
            for _, set in ipairs({ "SetVertexColor", "SetGradient" }) do hooksecurefunc(b.trace[k], set, function() calls = calls + 1 end) end
        end
        b.Hover(true)
        run(DUI, 60, 1 / 60)
        local second = W.cost(function() for _ = 1, 60 do step(main, 1 / 60) end end)
        R.noErrors()
        return hover, second, calls
    end
    local off, on = { measure(false) }, { measure(true) }
    print(("    one hover, in and out: %d Lua instructions without the look, %d with it. Colors set on the line as it runs in: %d and %d"):format(
        off[1], on[1], off[3], on[3]))
    print(("    a second of glow at 60 frames: %d and %d"):format(off[2], on[2]))
    T.near(on[2], off[2], off[2] * 0.01, "a glow costs nothing more")
end)
