local stub = require("stub")
local R = require("reach")
local W = require("tooltip_world")
require("former_look").Use()

-- The review's findings on the look for every box (docs/tasks/global-shell.yaml, fix1), one test each. A switch is written as the Windows page
-- writes it (R.set), so Daylight UI holds PenUltimate UI's own setting callback until a fight ends.

local function load(opts, before)
    local o = { module = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        if before then before() end
    end }
    for k, v in pairs(opts or {}) do o[k] = v end
    local DUI, ns = stub.LoadPlugin(o)
    stub.RunTimers()
    return DUI, ns
end

local function box(DUI, opts, parent, w, h)
    local f = CreateFrame("Frame", nil, parent or UIParent)
    f:SetSize(w or 200, h or 100)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    return f, DUI.Style.Shell(f, opts or {})
end

local function edge(ns, s) return R.vc(ns.Shells.Box(s).top) end

local function window(DUI, name)
    local win = DUI.Win.New({ name = name or "DaylightUISomeWindow", w = 300, h = 200 })
    DUI.Win.Lines(win, 40)
    DUI.Win.Repaint(win)
    win:Show()
    return win
end

local OFF = { otherOn = "windows.otherOn", windows = "windows.enabled", PenUltimateUI = "enabled" }

T.test("shells fix1, 1: each switch that turns the look off gives every box back at once in a fight", function()
    for name, path in pairs(OFF) do
        local DUI, ns = load()
        R.set(ns, "enabled", true)
        local f, s = box(DUI)
        T.truthy(ns.Shells.On(s), name .. ": dressed")
        f.IsProtected = function() return true, true end
        stub.EnterCombat()
        T.truthy(ns.Daylight.SetOwn(path, false), name .. ": written")
        T.falsy(ns.Shells.On(s), name .. ": given back before anything else runs")
        T.truthy(s.border.TOP:IsShown() and s.bg:IsShown(), name .. ": Daylight UI's pieces show")
        stub.LeaveCombat()
        stub.RunTimers()
        T.falsy(ns.Shells.On(s), name .. ": and after the fight")
        R.noErrors()
    end
end)

T.test("shells: a box whose pieces retail hides the state of is dressed and given back like any other", function()
    local DUI, ns = load()
    local f, s = box(DUI)
    local before = R.snap(f)
    local function hide(t)
        local real = t.IsShown
        t.IsShown = function(self) return stub.Secret(real(self)) end
        return function() t.IsShown = nil end
    end
    local back = { hide(s.bg), hide(s.lit), hide(s.border.TOP), hide(s.fillet.TOPLEFT) }
    R.set(ns, "enabled", true)
    T.truthy(ns.Shells.On(s), "dressed")
    for _, undo in ipairs(back) do undo() end
    T.falsy(s.bg:IsShown() or s.border.TOP:IsShown(), "Daylight UI's pieces are out of sight")
    R.set(ns, "enabled", false)
    T.falsy(ns.Shells.On(s), "given back")
    R.sameSnap(before, R.snap(f), "as Daylight UI drew it")
    R.noErrors()
end)

T.test("shells fix1, 2: off in a fight gives header lines, the data bar's line and a picked shell style back at once, with no layout", function()
    local DUI, ns = load({ infopanel = true }, require("panelworld").world)
    DUI:Set("general", "accent", "gradient")
    ns.me.AddShellStyle("plain", { label = "Plain", hide = { "border", "band" }, layout = function() end })
    DUI:Set("general", "shellStyle", "PenUltimateUI:plain")
    stub.RunTimers()
    local win = window(DUI)
    local _, s = box(DUI)
    local bar = DUI:GetModule("InfoPanel").ns.DataBar.body
    local before = { R.snap(win), R.snap(s:GetParent()), R.snap(bar) }
    T.truthy(s.styleLayer:IsShown() and not s.border.TOP:IsShown(), "the style draws")
    R.set(ns, "enabled", true)
    R.set(ns, "topLineAlpha", 1)
    R.near(R.vc(win.rule), R.classColor(ns), "the rule is PenUltimate UI's")
    R.near(R.vc(win.topLine), R.classColor(ns), "the top line is PenUltimate UI's")

    -- Daylight UI writes a line meanwhile: that is what comes back.
    win.rule:SetVertexColor(1, 1, 1, 0.3)
    stub.EnterCombat()
    local laid, real = 0, DUI.Style.LayoutShell
    DUI.Style.LayoutShell = function(...) laid = laid + 1 return real(...) end
    ns.Daylight.SetOwn("windows.otherOn", false)
    DUI.Style.LayoutShell = real
    T.eq(laid, 0, "no layout in the fight")
    T.near(R.vc(win.rule)[4], 0.3, 1e-6, "the rule as Daylight UI last wrote it")
    win.rule:SetVertexColor(1, 1, 1, 0.06)
    for i, f in ipairs({ win, s:GetParent(), bar }) do R.sameSnap(before[i], R.snap(f), "given back " .. i) end
    stub.LeaveCombat()
    stub.RunTimers()
    R.noErrors()
end)

T.test("shells fix1, 3: a cut corner taken away while dressed stays away after the look goes off", function()
    local DUI, ns = load()
    local f, s = box(DUI)
    DUI.Style.CutShell(f, 10)
    R.set(ns, "enabled", true)
    T.truthy(ns.Shells.Box(s).ends.corner:IsShown(), "dressed with its cut")
    DUI.Style.CutShell(f, 0)
    T.falsy(ns.Shells.Box(s).ends.corner:IsShown(), "no cut now")
    R.set(ns, "otherOn", false)
    T.falsy(s.cutEdge.outline:IsShown() or s.cutEdge.band:IsShown(), "no diagonal comes back")
    R.set(ns, "otherOn", true)
    DUI.Style.CutShell(f, 10)
    R.set(ns, "otherOn", false)
    T.truthy(s.cutEdge.outline:IsShown(), "a cut set while dressed does")
    R.noErrors()
end)

T.test("shells fix1, 4: a signal is known by the call that set it, not by its color", function()
    local DUI, ns = load({ skins = true })
    DUI:Set("general", "accent", "custom")
    DUI:Set("general", "accentColor", { 1, 1, 1 })
    stub.RunTimers()
    R.set(ns, "enabled", true)
    local S = DUI.Style
    local _, s = box(DUI)
    local white = { S.Accent() }
    S.SetShellColors(s, { white[1], white[2], white[3] })
    R.near(edge(ns, s), white, "a common item stays white under a white accent")
    S.LightShell(s)
    R.near(edge(ns, s), R.classColor(ns), "the same white from a hover is the accent")
    S.SetShellColors(s, { white[1], white[2], white[3] })
    R.near(edge(ns, s), white, "and a common item's again")
    S.SetShellColors(s, { 0.28, 0.28, 0.3 })
    R.near(edge(ns, s), { 0.28, 0.28, 0.3 }, "a dark gray whisper keeps its color")
    S.SetShellColors(s, S.BAND_LIT)
    R.near(edge(ns, s), R.classColor(ns), "Daylight UI's own table for a plain hairline is a resting border")

    -- A pair with a meaning keeps both its ends.
    local lo, hi = { 1, 0.4, 0.1 }, { 0.2, 0.4, 1 }
    S.SetShellColors(s, lo, nil, { lo, hi })
    R.near(R.vc(ns.Shells.Box(s).left), lo, "the pair's left end")
    R.near(R.vc(ns.Shells.Box(s).right), hi, "the pair's right end")
    R.noErrors()
end)

T.test("shells fix1, 5: PrettyTooltip's panels and Equipped tabs keep both school colors and their own body", function()
    local PW = require("prettyworld")
    local DUI, ns = load({ skins = true })
    R.set(ns, "enabled", true)
    local panel = PW.NewPanel()
    PW.Render(panel, { 1, 0.4, 0.1 }, { 0.2, 0.4, 1 }, { tag = true })
    stub.skins.PrettySkin.Dress(panel, { key = "prettytooltip" })
    stub.RunTimers()
    for what, f in pairs({ panel = panel, tab = panel.equipped }) do
        local s = DUI.Style.GetShell(f)
        T.eq(ns.Shells.Why(s) and ns.Shells.Why(s).id, "pretty", what .. " is left out")
        T.falsy(ns.Shells.On(s) or ns.Shells.Box(s), what .. " was never dressed")
        T.truthy(s.bg:IsShown(), what .. " keeps its body")
        R.near(R.vc(s.border.LEFT), { 1, 0.4, 0.1 }, what .. "'s first school")
        R.near(R.vc(s.border.RIGHT), { 0.2, 0.4, 1 }, what .. "'s second school")
    end
    R.noErrors()
end)

T.test("shells fix1, 6: the Equipment sets window takes its box and its lines together, the Character window neither", function()
    local CW = require("charworld")
    local DUI, ns = load(nil, CW.world({}))
    R.set(ns, "enabled", true)
    R.set(ns, "topLineAlpha", 1)
    for _, on in ipairs({ true, false }) do
        R.set(ns, "characterOn", on)
        local char = DUI:GetModule("Character").ns
        local sets = char.Sets.Build()
        sets:Show()
        DUI.Win.Repaint(sets)
        DUI.Win.Repaint(char.window)
        stub.RunTimers()
        local s = DUI.Style.GetShell(sets)
        T.truthy(ns.Shells.On(s), "its box, Character " .. tostring(on))
        R.near(R.vc(sets.topLine), R.classColor(ns), "its top line")
        T.falsy(ns.Shells.On(DUI.Style.GetShell(char.window)), "the Character window is Windows.lua's")
        if not on then T.truthy(math.abs(R.vc(char.window.topLine)[4] - 0.7) < 1e-6, "its line is Daylight UI's with its switch off") end
    end
    R.noErrors()
end)

T.test("shells fix1, 7: a box moved to another parent is told anew, and a bar's background is no button", function()
    local DUI, ns = load({ infopanel = true, actionbars = true }, require("panelworld").world)
    R.set(ns, "enabled", true)

    -- PenUltimate UI's minimap on, its experience bar off: Daylight UI's bar is on the screen, docked or not.
    ns.Daylight.SetOwn("xp.enabled", false)
    ns.Daylight.SetOwn("minimap.enabled", true)
    stub.RunTimers()
    local P = DUI:GetModule("InfoPanel").ns.Panel
    local xp = DUI.Style.GetShell(P.xp)
    for _, v in ipairs({ true, false, true }) do
        DUI:Set("InfoPanel", "xp.detached", v)
        stub.RunTimers()
        T.truthy(ns.Shells.On(xp), "the experience bar, detached " .. tostring(v))
    end

    -- A frame moved, then laid out.
    local own = CreateFrame("Frame", "PenUltimateUISomeSample", UIParent)
    local f, s = box(DUI)
    T.truthy(ns.Shells.On(s), "on the screen: dressed")
    f:SetParent(own)
    DUI.Style.LayoutShell(s)
    T.falsy(ns.Shells.On(s), "inside PenUltimate UI's own frame: left out")
    f:SetParent(UIParent)
    DUI.Style.LayoutShell(s)
    T.truthy(ns.Shells.On(s), "back on the screen: dressed again")

    DUI:Set("ActionBars", "look.back", true)
    stub.RunTimers()
    local panel
    for _, p in pairs(ns.Daylight.ActionBars.Panels()) do panel = panel or p end
    local ps = DUI.Style.GetShell(panel)
    T.truthy(ns.Shells.On(ps), "a bar's background, PenUltimate UI's Action bars off")
    ns.Daylight.SetOwn("actionbars.enabled", true)
    stub.RunTimers()
    T.eq(ns.Shells.Why(ps) and ns.Shells.Why(ps).id, "panels", "held by the Action bars page")
    T.falsy(ns.Shells.On(ps), "and given back")
    T.eq(ns.Shells.Why(DUI.Style.GetShell(_G.DaylightUIBar1Button1)).id, "actions", "a button is a button")
    R.noErrors()
end)

T.test("shells fix1, 8: a stand-in given back in Daylight UI dresses Daylight UI's own window", function()
    for what, at in pairs({ threat = { "threat.enabled", "DaylightUIThreatMeter" }, ["meter:main"] = { "meter.enabled", "DaylightUIDamageMeter" } }) do
        local DUI, ns = load({ infopanel = true }, require("panelworld").world)
        R.set(ns, "enabled", true)
        if what == "meter:main" then
            DUI:Set("InfoPanel", "meter.detached", true)
            DUI:Set("InfoPanel", "meter.enabled", true)
        end
        for _, v in ipairs({ false, true }) do
            ns.Daylight.SetOwn((what == "threat" and "threat" or "meter") .. ".enabled", v)
            stub.RunTimers()
        end
        local s = DUI.Style.GetShell(_G[at[2]])
        T.truthy(ns.Daylight.Holds(what), what .. " held")
        T.truthy(ns.Shells.Why(s) and not ns.Shells.On(s), what .. " left out while held")
        DUI:Set("InfoPanel", at[1], true)
        stub.RunTimers()
        T.falsy(ns.Daylight.Holds(what), what .. " given back")
        T.eq(ns.Shells.Why(s), nil, what .. ": no longer left out")
        T.truthy(ns.Shells.On(s) or (not s:IsVisible() and s.dirty), what .. ": dressed, now or as it shows")
        if what == "meter:main" then T.truthy(s:IsVisible(), "Daylight UI's own meter window is on the screen") end
        R.noErrors()
    end
end)

T.test("shells fix1, 9: a box made before it has a size takes its inner shadow when it gets one, soon or late", function()
    local DUI, ns = load()
    R.set(ns, "enabled", true)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetWidth(300)
    local s = DUI.Style.Shell(f, { window = true })
    f:SetHeight(180)
    stub.RunTimers()
    T.truthy(ns.Shells.Box(s).shade.top:IsShown(), "sized in the same frame")

    local late = CreateFrame("Frame", nil, UIParent)
    late:SetWidth(300)
    local t = DUI.Style.Shell(late, { window = true })
    stub.RunTimers()
    stub.RunTimers()
    local b = ns.Shells.Box(t)
    T.falsy(b.shade.top and b.shade.top:IsShown(), "no size yet")
    late:SetHeight(180)
    t:GetScript("OnSizeChanged")(t, 300, 180)
    T.truthy(b.shade.top:IsShown(), "sized frames later")
    late:SetHeight(20)
    t:GetScript("OnSizeChanged")(t, 300, 20)
    T.falsy(b.shade.top:IsShown(), "too low for it now")

    -- Made in a fight, its size is watched from the fight's end.
    stub.EnterCombat()
    local g = CreateFrame("Frame", nil, UIParent)
    g:SetWidth(300)
    local u = DUI.Style.Shell(g, { window = true })
    stub.RunTimers()
    T.eq(u:GetScript("OnSizeChanged"), nil, "no script set in a fight")
    g:SetHeight(180)
    stub.LeaveCombat()
    stub.RunTimers()
    T.truthy(ns.Shells.Box(u).shade.top:IsShown(), "drawn at the fight's end")
    R.noErrors()
end)

T.test("shells fix1, 10: a box whose maker clears its background gets none, and a faded one keeps its share", function()
    local DUI, ns = load()
    R.set(ns, "enabled", true)
    local _, clear = box(DUI)
    clear.bg:SetAlpha(0)
    local _, faint = box(DUI, { bgAlpha = 0.5 })
    faint.bg:SetAlpha(0.6)
    stub.RunTimers()
    T.falsy(ns.Shells.Box(clear).back:IsShown(), "a drawer cell: the strip is its backdrop")
    T.truthy(ns.Shells.Box(clear).top:IsShown(), "with its border")
    T.near(R.vc(ns.Shells.Box(faint).back)[4], 0.3, 1e-6, "0.6 of its own 0.5")
    DUI.Style.LayoutShell(clear)
    T.falsy(ns.Shells.Box(clear).back:IsShown(), "after a layout too")
    R.noErrors()
end)

T.test("shells fix1, 11: a header line is as thick as set, and as thick as Daylight UI had it once off", function()
    local DUI, ns = load()
    local win = window(DUI)
    local top, rule = win.topLine:GetHeight(), win.rule:GetHeight()
    R.set(ns, "enabled", true)
    R.set(ns, "topLineSize", 4)
    R.set(ns, "sectionSize", 3)
    local px = function(n) return ns.Geometry.Px(win, n) end
    T.near(win.topLine:GetHeight(), px(4), 1e-6, "the top line")
    T.near(win.rule:GetHeight(), px(3), 1e-6, "the header rule")
    R.set(ns, "topLineSize", 1)
    T.near(win.topLine:GetHeight(), px(1), 1e-6, "thinner again")
    stub.EnterCombat()
    ns.Daylight.SetOwn("windows.otherOn", false)
    T.near(win.topLine:GetHeight(), top, 1e-6, "the top line back")
    T.near(win.rule:GetHeight(), rule, 1e-6, "the rule back")
    stub.LeaveCombat()
    stub.RunTimers()
    R.noErrors()
end)

T.test("shells fix1, 12: turning on draws each shown box once and leaves hidden ones, a module's switch draws none, a border color lays none", function()
    local DUI, ns = load()
    local shown, hidden = {}, {}
    for i = 1, 20 do shown[i] = select(2, box(DUI)) end
    for i = 1, 20 do
        local f, s = box(DUI)
        f:Hide()
        hidden[i] = s
    end
    local lays, edges = 0, 0
    local lay, paint = ns.Render.BoxLay, ns.Render.BoxEdge
    ns.Render.BoxLay = function(...) lays = lays + 1 return lay(...) end
    ns.Render.BoxEdge = function(...) edges = edges + 1 return paint(...) end
    local start = W.cost(function() R.set(ns, "enabled", true) end)
    T.eq(lays, ns.Shells.Dressed(), "each dressed box laid once")
    for i = 1, 20 do T.truthy(ns.Shells.On(shown[i]) and not ns.Shells.On(hidden[i]), "box " .. i) end
    lays, edges = 0, 0
    local module = W.cost(function()
        ns.Daylight.SetOwn("druidBars.enabled", true)
        stub.RunTimers()
    end)
    local bare = W.cost(function()
        ns.Shells.Stale("druidBars")
        stub.RunTimers()
    end)
    T.eq(lays + edges, 0, "another module's switch")
    R.set(ns, "characterOn", false)
    T.eq(lays + edges, 0, "a window's own switch")
    R.set(ns, "borderSource", "custom")
    R.set(ns, "borderColor", { 0.2, 0.9, 0.4 })
    T.eq(lays, 0, "a border color lays nothing")
    T.truthy(edges > 0, "and paints")
    R.set(ns, "borderSize", 3)
    T.truthy(lays > 0, "a border size does")
    local f = hidden[1]:GetParent()
    f:Show()
    hidden[1]:GetScript("OnShow")(hidden[1])
    T.truthy(ns.Shells.On(hidden[1]), "a hidden one is dressed as it shows")
    ns.Render.BoxLay, ns.Render.BoxEdge = lay, paint
    print(("    %d shells: turned on %d Lua instructions, a module's switch %d, of it the boxes %d"):format(#ns.Daylight.Shells.All(), start, module, bare))
    R.noErrors()
end)
