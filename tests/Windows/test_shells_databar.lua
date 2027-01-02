local stub = require("stub")
local R = require("reach")
local A = require("angled")
require("former_look").Use()

-- The data bar's full border (windows.dataBarBorder, PenUltimateUI/Windows/Shells.lua; docs/tasks/databar-border.yaml), on Daylight UI's
-- real data bar in a fake game.

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        require("panelworld").world()
    end })
    stub.RunTimers()
    DUI:Set("InfoPanel", "databar.enabled", true)
    stub.RunTimers()
    ns.Daylight.SetOwn("databar.look", "daylight")
    R.set(ns, "enabled", true)
    local Bar = DUI:GetModule("InfoPanel").ns.DataBar
    local s = DUI.Style.GetShell(Bar.body)
    T.truthy(s:IsVisible() and ns.Shells.On(s), "the bar is up and wears the look")
    return DUI, ns, s, Bar
end

-- Which of the box's edges and end lines show.
local function drawn(ns, s)
    local b, out = ns.Shells.Box(s), {}
    local function add(t, name) if t and t:IsShown() then out[#out + 1] = name end end
    add(b.top, "top")
    add(b.bottom, "bottom")
    add(b.left, "left")
    add(b.ends.left, "left slant")
    add(b.right, "right")
    add(b.ends.right, "right slant")
    return table.concat(out, ", ")
end

local FULL = "top, bottom, left slant, right slant"

T.test("data bar border: off by default, so the bar has no edge", function()
    local _, ns, s = load()
    T.eq(ns.DEFAULTS.windows.dataBarBorder, false)
    T.eq(drawn(ns, s), "")
    R.noErrors()
end)

T.test("data bar border: on, all round and along the angled ends in the shared color, size and opacity", function()
    local _, ns, s, Bar = load()
    local body, tab = R.snap(Bar.body, { [s] = true }), Bar.tab:IsShown()
    R.set(ns, "dataBarBorder", true)
    T.eq(drawn(ns, s), FULL)
    local b = ns.Shells.Box(s)
    for _, t in ipairs({ b.top, b.bottom, b.ends.left, b.ends.right }) do
        R.near(R.vc(t), R.classColor(ns), "the class color")
        T.near(R.vc(t)[4], 1, 1e-6)
    end
    R.sameSnap(body, R.snap(Bar.body, { [s] = true }), "the accent line and the middle tab")
    T.eq(Bar.tab:IsShown(), tab)

    s:SetSize(Bar.frame:GetSize())     -- the fake game gives a frame on another's corners none
    R.set(ns, "borderColor", { 0.2, 0.4, 0.6 })
    R.set(ns, "borderSource", "custom")
    R.set(ns, "borderAlpha", 0.5)
    R.set(ns, "borderSize", 3)
    R.near(R.vc(b.ends.left), { 0.2, 0.4, 0.6 }, "a picked color")
    T.near(R.vc(b.bottom)[4], 0.5, 1e-6, "its opacity")
    T.near(A.Read(b.ends.left).thick, ns.Geometry.Px(s, 3), 1e-6, "its size, along the slant")
    R.set(ns, "borderSize", 0)
    T.eq(drawn(ns, s), "", "no size, no border")
    R.noErrors()
end)

T.test("data bar border: straight ends take side edges, and Daylight UI's layouts keep the border", function()
    local DUI, ns, s = load()
    R.set(ns, "dataBarBorder", true)
    DUI:Set("InfoPanel", "databar.angled", false)
    stub.RunTimers()
    T.eq(drawn(ns, s), "top, bottom, left, right slant")
    DUI.Style.LayoutShell(s)
    DUI.Style.PaintShellColors(s)
    T.eq(drawn(ns, s), "top, bottom, left, right slant")
    T.near(R.vc(ns.Shells.Box(s).left)[4], 1, 1e-6)
    R.noErrors()
end)

T.test("data bar border: off, on, and the windows or Windows off, each at once in a fight", function()
    for _, path in ipairs({ "windows.dataBarBorder", "windows.otherOn", "windows.enabled", "enabled" }) do
        local _, ns, s = load()
        R.set(ns, "dataBarBorder", true)
        stub.EnterCombat()
        T.truthy(ns.Daylight.SetOwn(path, false), path)
        if path == "windows.dataBarBorder" then
            T.truthy(ns.Shells.On(s), "the rest of the look stays")
            T.eq(drawn(ns, s), "", "gone at once")
            T.truthy(ns.Daylight.SetOwn(path, true))
            T.eq(drawn(ns, s), FULL, "back at once")
        else
            T.falsy(ns.Shells.On(s), path)
            T.truthy(s.bg:IsShown(), path .. ": Daylight UI's box")
            local b = ns.Shells.Box(s)
            T.falsy(b.top:IsShown() or b.bottom:IsShown() or b.ends.left:IsShown() or b.ends.right:IsShown(), path .. ": no border")
        end
        stub.LeaveCombat()
        stub.RunTimers()
        R.noErrors()
    end
end)

T.test("data bar border: no other box takes it, and a hidden bar has it as it shows", function()
    local DUI, ns, s = load()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(200, 40)
    local other = DUI.Style.Shell(f, { noBorder = true })
    stub.RunTimers()
    DUI:Set("InfoPanel", "databar.enabled", false)
    stub.RunTimers()
    R.set(ns, "dataBarBorder", true)
    DUI:Set("InfoPanel", "databar.enabled", true)
    stub.RunTimers()
    T.eq(drawn(ns, s), FULL)
    DUI.Style.LayoutShell(other)
    T.truthy(ns.Shells.On(other))
    T.eq(drawn(ns, other), "", "another box Daylight UI gives no border")
    R.noErrors()
end)

T.test("data bar border: its switch dresses no window again", function()
    local _, ns = load()
    local values, resolved = ns.Style.WindowValues, 0
    ns.Style.WindowValues = function(...) resolved = resolved + 1 return values(...) end
    R.set(ns, "dataBarBorder", true)
    ns.Style.WindowValues = values
    T.eq(resolved, 0, "the windows' look is not read again")
    R.noErrors()
end)

T.test("data bar border: search finds it by data bar and by border", function()
    local _, ns = stub.LoadPlugin({ module = true })
    ns.Daylight.SetOwn("databar.look", "daylight")
    ns.Workspace.Open("general")
    local S = ns.Workspace.Window().search
    local function found(text)
        S.edit:SetFocus()
        S.edit:SetText(text)
        for _ = 1, 2000 do
            local run = S.driver:GetScript("OnUpdate")
            if not run then break end
            run(S.driver, 1 / 60)
        end
        for _, row in ipairs(S.results) do if row.label == "Data bar border" then return true end end
    end
    T.truthy(found("data bar"), "data bar")
    T.truthy(found("border"), "border")
    R.noErrors()
end)
