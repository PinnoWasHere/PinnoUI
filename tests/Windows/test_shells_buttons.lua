local stub = require("stub")
local R = require("reach")
require("former_look").Use()

-- A button's box takes the buttons' border size, and the window border's color and opacity (PenUltimateUI/Windows/Shells.lua; D24).

local function load()
    local DUI, ns = R.load(function() end)
    R.set(ns, "enabled", true)
    return DUI, ns
end

local function shell(DUI, kind, parent, name, opts)
    local f = CreateFrame(kind, name, parent or UIParent)
    f:SetSize(40, 40)
    f:SetPoint("CENTER", parent or UIParent, "CENTER", 0, 0)
    return f, DUI.Style.Shell(f, opts or {})
end

-- The px of shell s's top border, and how many of its whole rows lie past the shell's edge.
local function px(ns, s)
    local b = ns.Shells.Box(s)
    if not b.top:IsShown() then return 0, 0 end
    local one = ns.Geometry.Px(s, 1)
    local up, down = select(5, b.top:GetPoint(1)) / one, select(5, b.top:GetPoint(2)) / one
    local n = up - down
    for _, k in ipairs({ "topbefore", "topafter" }) do
        local t = b.soft[k]
        if t and t:IsShown() then n = n + R.vc(t)[4] / R.vc(b.top)[4] end
    end
    return math.floor(n * 100 + 0.5) / 100, math.floor(up + 0.5)
end

T.test("shells: a button, its check kind and a box laid on one take the buttons' border, a panel the window's", function()
    local DUI, ns = load()
    local _, button = shell(DUI, "Button")
    local _, check = shell(DUI, "CheckButton")
    local host = CreateFrame("Button", "SomeMicroButton", UIParent)
    host:SetSize(32, 40)
    local _, inside = shell(DUI, "Frame", host)
    local _, named = shell(DUI, "Frame", host, "SomePopoutCard")
    local _, headed = shell(DUI, "Button", nil, nil, { window = true })
    local _, panel = shell(DUI, "Frame")
    stub.Advance(0.1)
    for what, s in pairs({ button = button, check = check, inside = inside }) do
        local size, past = px(ns, s)
        T.eq(size, 1, what)
        T.eq(past, 0, what .. ": inside its edge")
    end
    for what, s in pairs({ named = named, headed = headed, panel = panel }) do
        local size, past = px(ns, s)
        T.eq(size, 1.25, what)
        T.eq(past, 1, what .. ": where the chat's lies")
    end
    local edge, window = ns.Shells.Box(button).top, ns.Shells.Box(panel).top
    R.near(R.vc(edge), R.vc(window), "the window border's color")

    R.set(ns, "borderColor", { 0.2, 0.9, 0.4 })
    R.set(ns, "borderSource", "custom")
    R.set(ns, "borderAlpha", 0.5)
    R.near(R.vc(edge), { 0.2, 0.9, 0.4 }, "a new color")
    T.near(R.vc(edge)[4], 0.5, 1e-6, "a new opacity")
    R.set(ns, "buttonEdgeAlpha", 0.1)
    R.set(ns, "buttonEdgeColor", { 1, 0, 0 })
    T.near(R.vc(edge)[4], 0.5, 1e-6, "not the button border's opacity")
    R.near(R.vc(edge), { 0.2, 0.9, 0.4 }, "nor its color")

    R.set(ns, "buttonEdgeSize", 3)
    T.eq((px(ns, button)), 3, "the button size, live")
    T.eq((px(ns, inside)), 3, "the box on a button, live")
    T.eq((px(ns, panel)), 1.25, "the panel keeps the window's")
    R.set(ns, "borderSize", 4)
    T.eq((px(ns, button)), 3, "not the window size")
    T.eq((px(ns, panel)), 4, "the panel follows it")
    R.set(ns, "buttonEdgeSize", 0)
    T.eq((px(ns, button)), 0, "no border at 0")
    R.set(ns, "buttonEdgeSize", 1)
    T.eq(px(ns, button), 1, "back")
    R.noErrors()
end)
