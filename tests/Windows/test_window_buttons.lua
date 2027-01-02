local stub = require("stub")
local R = require("reach")
local W = require("tooltip_world")
require("former_look").Use()

-- PenUltimate UI's button on every button Daylight UI draws (PenUltimateUI/Windows/WindowButtons.lua, D19 part 2; docs/tasks/global-controls.yaml), on Daylight
-- UI's real Widgets.Button, API.Button and Skins Kit in a fake game.

-- The windows on, and the look for older buttons run to its end.
local function turnOn(ns)
    R.set(ns, "enabled", true)
    while not ns.WindowButtons.Searched() do stub.RunTimers() end
    stub.RunTimers()
end

local function load(on)
    local DUI, ns = stub.LoadPlugin({ module = true, skins = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
    end })
    stub.RunTimers()
    if on ~= false then turnOn(ns) end
    return DUI, ns, DUI.Skins.Kit()
end

local function frame(name, parent)
    local f = CreateFrame("Frame", name, parent or UIParent)
    f:SetSize(400, 300)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    return f
end

local function place(b)
    b:SetSize(120, 24)
    b:SetPoint("CENTER", b:GetParent(), "CENTER", 0, 0)
    return b
end

local function button(DUI, parent) return place(DUI.Widgets.Button(parent or UIParent, "Accept")) end

-- A button of the game's, as a template makes one.
local function game(parent)
    local b = place(CreateFrame("Button", nil, parent or UIParent))
    b:SetText("Accept")
    return b
end

local function edgeAlpha(ns, b, side) return R.vc(ns.WindowButtons.Housing(b).edges[side or "top"])[4] end

-- Button b (its state in s) wears the look: Daylight UI's pieces hidden, PenUltimate UI's background and edge at their settings.
local function wears(ns, b, pieces, what)
    T.truthy(ns.WindowButtons.On(b), what .. ": on")
    for i, t in ipairs(pieces) do T.falsy(t:IsShown(), what .. ": Daylight UI's piece " .. i .. " hidden") end
    local o = ns.WindowButtons.Housing(b)
    T.truthy(o.well:IsShown() and o.edges.left:IsShown(), what .. ": PenUltimate UI's shows")
    R.near(R.vc(o.well), ns.Style.Hex("161819"), what .. ": the background")
    T.near(R.vc(o.well)[4], 0.85, 1e-6, what .. ": its opacity")
    R.near(R.vc(o.edges.left), R.classColor(ns), what .. ": the border")
    T.near(edgeAlpha(ns, b, "left"), 0.45, 1e-6, what .. ": its opacity")
    return o
end

local function look(s) return { s.outline, s.band, s.fill, s.lit } end
local function lite(s) return { s.edges[1], s.edges[2], s.edges[3], s.edges[4], s.bg } end

T.test("buttons: Daylight UI's, a plugin's and the game's wear the look, made before or after, and nothing is added but textures", function()
    local DUI, ns, Kit = load(false)
    local early, native, page = button(DUI), game(), game()
    Kit.Button(native)
    Kit.PageButton(page, "left")
    local kids, points = #{ early:GetChildren() }, early:GetNumPoints()
    T.falsy(ns.WindowButtons.On(early), "the windows off: Daylight UI's look")
    turnOn(ns)
    wears(ns, early, look(early), "made before")
    wears(ns, native, look(Kit.ButtonOf(native)), "the game's, made before")
    wears(ns, page, lite(Kit.ShellOf(page)), "a page button, made before")
    T.eq(#{ early:GetChildren() }, kids, "no frame of PenUltimate UI's on it")
    T.eq(early:GetNumPoints(), points, "it is not moved")

    local late = button(DUI)
    wears(ns, late, look(late), "made after, with no frame between")
    local plugin = place(ns.API.Button(UIParent, "Mine"))
    wears(ns, plugin, look(plugin), "a plugin's, through API.Button")
    local popup, quiet = frame(), nil
    quiet = game(popup)
    Kit.Button(quiet, popup)
    wears(ns, quiet, look(Kit.ButtonOf(quiet)), "a confirm box's")
    local art = game()
    art.Icon = art:CreateTexture()
    art.Icon:SetAllPoints(art)
    Kit.IconButton(art)
    local holder = Kit.ShellOf(art).host
    wears(ns, holder, lite(Kit.ShellOf(art)), "an icon button, on the frame round its icon")
    stub.RunTimers()
    R.noErrors()
end)

T.test("buttons: fields, tabs, rows and boxes of the Kit's are no button", function()
    local _, ns, Kit = load()
    local n = ns.WindowButtons.Dressed()
    for _, kind in ipairs({ "input", "tab", "row", "outline", "bar" }) do Kit.Shell(game(), kind) end
    Kit.Shell(frame(), "control")
    stub.RunTimers()
    T.eq(ns.WindowButtons.Dressed(), n, "none is dressed")
    R.noErrors()
end)

T.test("buttons: off, primary, hover and pressed follow Daylight UI's own", function()
    local DUI, ns, Kit = load()
    local b = button(DUI)
    b.main = true
    b.Paint()
    T.near(edgeAlpha(ns, b), 1, 1e-6, "the primary action's top edge")
    T.near(edgeAlpha(ns, b, "left"), 0.45, 1e-6, "its sides are the button border")
    b:GetScript("OnEnter")(b)
    T.near(edgeAlpha(ns, b, "left"), 1, 1e-6, "the hover edge")
    T.truthy(ns.WindowButtons.Housing(b).tint:IsShown(), "the hover tint")
    b:GetScript("OnMouseDown")(b)
    b:GetScript("OnMouseUp")(b)
    T.falsy(b.lit:IsShown(), "Daylight UI's lit line stays hidden after a press")
    b:Hide()
    b:Show()
    T.falsy(ns.WindowButtons.Housing(b).tint:IsShown(), "hidden under the pointer, it comes back at rest")
    b.SetOff(true)
    T.near(edgeAlpha(ns, b, "left"), 0.45 * 0.42, 1e-6, "off is dim")
    b.SetOff(false)
    T.near(edgeAlpha(ns, b, "left"), 0.45, 1e-6, "on again")

    local page = game()
    Kit.PageButton(page, "left")
    page:GetScript("OnEnter")(page)
    T.near(edgeAlpha(ns, page, "left"), 1, 1e-6, "a page button's hover edge")
    page:GetScript("OnLeave")(page)
    T.near(edgeAlpha(ns, page, "left"), 0.45, 1e-6, "and at rest")
    page:Disable()
    T.near(edgeAlpha(ns, page, "left"), 0.45 * 0.42, 1e-6, "off is dim")
    page:Enable()
    T.near(edgeAlpha(ns, page, "left"), 0.45, 1e-6, "on again")

    local popup = frame()
    local arrow = game(popup)
    Kit.PageButton(arrow, "left", popup)
    arrow:GetScript("OnEnter")(arrow)
    T.near(edgeAlpha(ns, arrow, "left"), 1, 1e-6, "one with no trace takes its hover from its border")
    arrow:GetScript("OnLeave")(arrow)
    T.near(edgeAlpha(ns, arrow, "left"), 0.45, 1e-6, "and its rest")
    R.noErrors()
end)

T.test("buttons: a style change of Daylight UI's does not bring its background back", function()
    local DUI, ns, Kit = load()
    local page = game()
    Kit.PageButton(page, "left")
    DUI.NotifyStyleChanged()
    stub.RunTimers()
    wears(ns, page, lite(Kit.ShellOf(page)), "after it")
    R.noErrors()
end)

T.test("buttons: each switch gives every button back at once in a fight, as Daylight UI has it now", function()
    for name, path in pairs({ otherOn = "windows.otherOn", windows = "windows.enabled", PenUltimateUI = "enabled" }) do
        local DUI, ns, Kit = load(false)
        local b, page, held = button(DUI), game(), button(DUI)
        Kit.PageButton(page, "left")
        local before = { R.snap(b), R.snap(page) }
        turnOn(ns)
        T.truthy(ns.WindowButtons.On(b) and ns.WindowButtons.On(page), name .. ": dressed")
        held.IsProtected = function() return true, true end
        held:GetScript("OnMouseDown")(held)
        stub.EnterCombat()
        T.truthy(ns.Daylight.SetOwn(path, false), name .. ": written")
        T.falsy(ns.WindowButtons.On(b) or ns.WindowButtons.On(page) or ns.WindowButtons.On(held), name .. ": given back before anything else runs")
        R.sameSnap(before[1], R.snap(b), name .. ": Daylight UI's")
        R.sameSnap(before[2], R.snap(page), name .. ": the page button")
        T.truthy(held.fill:IsShown() and not held.lit:IsShown(), name .. ": one held down has no lit line")
        held:GetScript("OnMouseUp")(held)
        T.truthy(held.lit:IsShown(), name .. ": until it is let go")
        b:GetScript("OnEnter")(b)
        T.falsy(ns.WindowButtons.Housing(b).well:IsShown(), name .. ": a hover draws nothing of PenUltimate UI's")
        b:GetScript("OnLeave")(b)
        stub.LeaveCombat()
        stub.RunTimers()
        T.falsy(ns.WindowButtons.On(b), name .. ": and after the fight")
        R.noErrors()
    end
end)

T.test("buttons: a lost version check gives them back", function()
    local DUI, ns = load()
    local b = button(DUI)
    local v = DUI.API.minor
    DUI.API.minor = 31
    b.Paint()
    T.falsy(ns.WindowButtons.On(b), "off")
    T.truthy(b.outline:IsShown() and b.band:IsShown() and b.fill:IsShown() and b.lit:IsShown(), "Daylight UI's pieces show")
    DUI.API.minor = v
    R.noErrors()
end)

T.test("buttons: Daylight UI's settings and setup keep theirs, PenUltimate UI's frames too, and a window's own switch rules its buttons", function()
    local DUI, ns = load()
    local why = ns.WindowButtons.Why
    for name, id in pairs({ DaylightUIOptions = "options", DaylightUIInstaller = "options", PenUltimateUISomething = "own" }) do
        local b = button(DUI, _G[name] or frame(name))
        T.falsy(ns.WindowButtons.On(b), name .. ": not dressed")
        T.eq(why(b).id, id, name .. ": the row")
        T.truthy(b.outline:IsShown(), name .. ": as Daylight UI draws it")
    end
    local b = button(DUI, frame("DaylightUISocial"))
    T.truthy(ns.WindowButtons.On(b), "in one of the 14 windows")
    stub.EnterCombat()
    ns.Daylight.SetOwn("windows.guildOn", false)
    T.falsy(ns.WindowButtons.On(b), "its window's switch off, at once")
    T.eq(why(b).id, "window", "the row")
    stub.LeaveCombat()
    stub.RunTimers()
    ns.Daylight.SetOwn("windows.guildOn", true)
    stub.RunTimers()
    T.truthy(ns.WindowButtons.On(b), "and on")

    -- Made on its own and put in a window after.
    local late = button(DUI)
    late:SetParent(DaylightUIOptions or _G.DaylightUIOptions)
    stub.RunTimers()
    T.falsy(ns.WindowButtons.On(late), "moved into Daylight UI's settings by its maker")
    R.noErrors()
end)

T.test("buttons: a vendor's footer button made while the look is on is Windows.lua's alone, and goes back as Daylight UI drew it", function()
    local NW = require("npcworld")
    local DUI, ns = R.load(NW.world({}))
    R.set(ns, "enabled", true)
    NW.Merchant()
    for _ = 1, 30 do stub.RunTimers() end
    local b = DaylightUINpc.pages.shop.foot.buttons[1]
    T.truthy(ns.Windows.Kit.HasButton(b), "Windows.lua draws it")
    T.eq(ns.WindowButtons.Why(b).id, "drawn", "the row")
    T.falsy(ns.WindowButtons.On(b) or ns.WindowButtons.Housing(b).well:IsShown(), "no second housing on it")

    -- One that wore the look for a while first.
    local late = button(DUI, DaylightUINpc)
    stub.RunTimers()
    T.truthy(ns.WindowButtons.On(late), "in the window, and no footer button")
    ns.Windows.Kit.Button(late, "nshop")
    T.falsy(ns.WindowButtons.On(late) or ns.WindowButtons.Housing(late).well:IsShown(), "taken over: no second housing")
    R.set(ns, "otherOn", false)
    for _, f in ipairs({ b, late }) do
        for i, t in ipairs(look(f)) do T.truthy(t:IsShown(), "Daylight UI's piece " .. i .. " is back") end
    end
    R.noErrors()
end)

T.test("buttons: a setting redraws the shown ones at once and the hidden ones after, a setting they do not draw none", function()
    local DUI, ns = load()
    local b, hidden = button(DUI), button(DUI)
    hidden:Hide()
    stub.RunTimers()
    ns.Daylight.SetOwn("windows.buttonEdgeAlpha", 0.9)
    T.near(edgeAlpha(ns, b, "left"), 0.9, 1e-6, "the shown one at once")
    T.near(edgeAlpha(ns, hidden, "left"), 0.45, 1e-6, "the hidden one waits")
    stub.RunTimers()
    T.near(edgeAlpha(ns, hidden, "left"), 0.9, 1e-6, "and follows")
    local drawn, real = 0, ns.Windows.Kit.DrawButton
    ns.Windows.Kit.DrawButton = function(...) drawn = drawn + 1 return real(...) end
    R.set(ns, "bodyAlpha", 0.5)
    T.eq(drawn, 0, "the background of a window draws no button")
    ns.Windows.Kit.DrawButton = real
    R.noErrors()
end)

T.test("buttons: one the Skins dress wears the look when their module starts after it", function()
    local DUI, ns, Kit = load(false)
    local mod = DUI:GetModule("Skins")
    mod.enabled = false
    turnOn(ns)
    mod.enabled = true
    local page, b = game(), game()
    Kit.PageButton(page, "left")
    Kit.Button(b)
    T.truthy(ns.WindowButtons.On(page) and ns.WindowButtons.On(b), "both")
    R.noErrors()
end)

T.test("buttons: what they cost", function()
    local DUI, ns, Kit = load(false)
    for _ = 1, 100 do button(DUI) end
    for _ = 1, 50 do Kit.PageButton(game(), "left") end
    local frames, f = 0, EnumerateFrames()
    while f do frames, f = frames + 1, EnumerateFrames(f) end
    local function each(n, fn) return (W.cost(function() for _ = 1, n do fn() end end)) end
    local b = button(DUI)
    local function make() button(DUI) end
    local function hover() b.Hover(true) b.Hover(false) end
    local off = { each(100, make), each(100, hover) }
    ns.Shells.Apply = function() end
    ns.Windows.Apply()
    R.set(ns, "otherOn", false)
    R.set(ns, "enabled", true)
    local start = W.cost(function()
        R.set(ns, "otherOn", true)
        while not ns.WindowButtons.Searched() do stub.RunTimers() end
        for _ = 1, 3 do stub.RunTimers() end
    end)
    T.truthy(ns.WindowButtons.On(b), "dressed")
    local on = { each(100, make), each(100, hover) }
    stub.RunTimers()
    local step = W.cost(function() R.set(ns, "buttonEdgeAlpha", 0.6) end)
    print(("    turned on over 351 buttons among %d frames: %d Lua instructions. One step of a button's slider, 451 buttons: %d"):format(frames, start, step))
    print(("    100 made: %d Lua instructions without the look, %d with it. 100 hovers: %d and %d"):format(off[1], on[1], off[2], on[2]))
    R.noErrors()
end)
