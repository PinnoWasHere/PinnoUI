local stub = require("stub")
local clip = require("chat_clip")
local R = require("reach")
local W = require("tooltip_world")
require("former_look").Use()

-- Daylight UI's Border glow round PenUltimate UI's border (docs/tasks/window-small-fixes.yaml): in that border's color, at Daylight UI's size and
-- strength, on windows, every other box and tooltips. Off there, nothing is made.

local HALO = "halo%-"

-- The textures of Daylight UI's light that show on frame f.
local function lights(f)
    local out = {}
    for _, t in ipairs({ f:GetRegions() }) do
        if t:GetObjectType() == "Texture" and t:IsVisible() and tostring(t:GetTexture()):find(HALO) then out[#out + 1] = t end
    end
    return out
end

-- The lights on f lie round region at, reach px past it, each in color c at alpha a.
local function lit(ns, f, at, reach, c, a, what)
    local list = lights(f)
    T.eq(#list, 8, what .. ": four sides and four corners")
    local l, r, t, b
    for _, x in ipairs(list) do
        local xl, xr, xt, xb = clip.Screen(x)
        l, r, t, b = math.min(l or xl, xl), math.max(r or xr, xr), math.max(t or xt, xt), math.min(b or xb, xb)
        R.near(R.vc(x), c, what .. ": the border's color")
        T.near(R.vc(x)[4], a, 1e-6, what .. ": the strength set")
    end
    local al, ar, at_, ab = clip.Screen(at)
    local px = ns.Geometry.Px(UIParent, 1) * UIParent:GetEffectiveScale()
    for i, d in ipairs({ al - l, r - ar, t - at_, ab - b }) do T.near(d / px, reach, 1e-3, what .. ": its reach, side " .. i) end
end

local function glow(DUI, style, px, a)
    DUI:Set("general", "glow", style)
    DUI:Set("general", "glowPx", px)
    DUI:Set("general", "glowAlpha", a)
    DUI:Set("general", "glowTight", 0)
    DUI.NotifyStyleChanged()
    stub.RunTimers()
end

local function world()
    local DUI, ns = R.load(function() stub.SetScreen(5120, 1440, 0.64) end)
    R.set(ns, "enabled", true)
    local win = DUI.Win.New({ name = "DaylightUISocial", w = 300, h = 200 })
    win:SetScale(1)
    win:ClearAllPoints()
    win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -300)
    win:Show()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(120, 80)
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -40)
    local s = DUI.Style.Shell(f, {})
    stub.RunTimers()
    return DUI, ns, win, s
end

T.test("border glow: off, a dressed window and box have none and none is made", function()
    local DUI, ns, win, s = world()
    local n, make = 0, DUI.ShellGlow.MakeRing
    DUI.ShellGlow.MakeRing = function(...) n = n + 1 return make(...) end
    R.set(ns, "borderAlpha", 0.5)
    DUI.Style.LayoutShell(s)
    T.eq(#lights(win) + #lights(s) + n, 0)
    R.noErrors()
end)

T.test("border glow: on, it lies round a window's and a box's border, and follows its color, size, strength and off", function()
    local DUI, ns, win, s = world()
    local b = ns.Windows.Body(win)
    glow(DUI, "soft", 8, 0.5)
    lit(ns, win, b, 8, R.classColor(ns), 0.5, "a window")
    lit(ns, s, s, 8, R.classColor(ns), 0.5, "another box")

    R.set(ns, "borderColor", { 0.2, 0.4, 0.6 })
    R.set(ns, "borderSource", "custom")
    glow(DUI, "soft", 14, 0.8)
    lit(ns, win, b, 14, { 0.2, 0.4, 0.6 }, 0.8, "a window, changed")
    lit(ns, s, s, 14, { 0.2, 0.4, 0.6 }, 0.8, "another box, changed")

    -- A color Daylight UI puts on one box is its glow's too.

    DUI.Style.SetShellColors(s, { 0.64, 0.21, 0.93 })
    lit(ns, s, s, 14, { 0.64, 0.21, 0.93 }, 0.8, "an epic's box")

    glow(DUI, "off", 14, 0.8)
    T.eq(#lights(win) + #lights(s), 0, "off again")
    glow(DUI, "soft", 14, 0.8)
    R.set(ns, "enabled", false)
    T.eq(#lights(win), 0, "PenUltimate UI's gone with its windows")
    R.noErrors()
end)

T.test("border glow: Neon adds its edge light, and a box inside a window has none", function()
    local DUI, _, win, s = world()
    local f = CreateFrame("Frame", nil, win)
    f:SetSize(60, 40)
    f:SetPoint("CENTER", win, "CENTER", 0, 0)
    local card = DUI.Style.Shell(f, {})
    glow(DUI, "neon", 16, 0.6)
    T.eq(#lights(s), 8, "fixture: the edge light at 0")
    DUI:Set("general", "glowTight", 0.6)
    DUI.NotifyStyleChanged()
    stub.RunTimers()
    T.eq(#lights(s), 16, "another box")
    T.eq(#lights(win), 16, "a window")
    T.eq(#lights(card), 0, "a card in it")
    R.noErrors()
end)

T.test("border glow: a tooltip's takes PenUltimate UI's border color, and Daylight UI's again with it off", function()
    local DUI, ns, TT = W.load("simple")
    glow(DUI, "soft", 8, 0.5)
    stub.units.mouseover = { name = "Jaina", class = "MAGE", isPlayer = true }
    local tip = W.fill(2, { "Jaina", "Level 60 Mage" }, function(t) t.__unit = "mouseover" end)
    W.update(tip)
    stub.RunTimers()
    local s = TT.Tooltip.Shell(tip)
    local own = R.vc(s.glow.wide.LEFT)
    ns.mod.db.tooltips.borderSource, ns.mod.db.tooltips.borderColor = "custom", { 0.2, 0.4, 0.6 }
    ns.mod.db.windows.enabled, ns.mod.db.tooltips.enabled = true, true
    ns.Windows.Apply()
    ns.Tooltips.Apply()
    stub.RunTimers()
    for _, t in pairs(s.glow.wide) do
        R.near(R.vc(t), { 0.2, 0.4, 0.6 }, "the border's color")
        T.near(R.vc(t)[4], 0.5, 1e-6, "Daylight UI's strength")
    end
    ns.mod.db.tooltips.enabled = false
    ns.Tooltips.Apply()
    stub.RunTimers()
    R.near(R.vc(s.glow.wide.LEFT), own, "given back")
    R.noErrors()
end)
