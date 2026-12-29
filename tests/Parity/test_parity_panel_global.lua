local stub = require("stub")
local P = require("parity")
local W = require("profiles_world")
local U = require("unit_parity")

-- Global appearance's panel preview against the live meter window and the live experience bar, piece by piece
-- (D17): the ground, border and shadow of each, with nothing set and with every global value off its default.

local function live()
    local DUI, ns = W.fresh()
    U.measured(ns)
    for name, v in pairs({ UnitXP = 6700, UnitXPMax = 10000, UnitLevel = 46, GetMaxPlayerLevel = 60, GetXPExhaustion = 6000 }) do
        _G[name] = function() return v end
    end
    for _, k in ipairs({ "w", "h" }) do ns.Meter.Set("main", k, ns.Meter.DEFAULTS[k]) end
    for _, k in ipairs({ "w", "h" }) do ns.XPBar.Set(k, ns.XPBar.DEFAULTS[k]) end
    ns.XPBar.Draw()

    -- The fake game never ends the login fade, and has no finished quest.

    ns.XPBar.Bar().frame:SetAlpha(1)
    ns.WorkspaceXP.FIXTURE.q = 0
    return DUI, ns
end

local function open(ns)
    ns.Workspace.Open("general")
    for i = 1, #T.sections(ns.Workspace.Window()) do
        ns.Workspace.SelectTab(i)
        if ns.Workspace.Window().pageTab.id == "panels" then return end
    end
    error("no Panels tab")
end

local function same(ns, what, a, b)
    local d = P.Diff({ frames = { a }, unit = P.Screen(), alpha = { [a] = 1 } },
        { frames = { b }, unit = P.Screen(ns.Workspace.Window().specimen), alpha = { [b] = 1 } }, 0.6)
    T.eq(#d, 0, what .. ": " .. P.Text(d, 6))
    T.truthy(#P.Pieces({ frames = { b } }) > 4, what .. " has pieces")
end

local function compare(ns, what)

    -- The preview makes room for the texts beside the bar a frame after it is drawn.

    stub.RunTimers()
    local PP = ns.WorkspacePanelPreview
    same(ns, what .. ", the meter", ns.Meter.Panel("main").body, PP.Meter().body)
    same(ns, what .. ", the experience bar", ns.XPBar.Bar().frame, PP.XP().frame)
end

T.test("panel preview parity: the meter's window and the experience bar are the live ones, at the defaults and with every global set", function()
    local _, ns = live()
    open(ns)
    compare(ns, "defaults")
    local function each(does)
        for _, sec in ipairs(ns.Links.GLOBAL_TABS.panels) do
            for _, g in ipairs(sec.keys) do does(g, ns.Links.GLOBAL[g].spec) end
        end
        ns.Workspace.Layout()
    end
    local function set(g, v)
        T.truthy(ns.Links.SetGlobal(g, v), g)
        ns.Links.Changed(g)
    end
    each(function(g, spec)
        if spec == "switch" then return end
        set(g, spec == "color" and { 0.2, 0.9, 0.4 } or spec.lo and spec.lo + (spec.hi - spec.lo) * 0.25 or spec[#spec])
    end)
    compare(ns, "every global set")
    each(function(g, spec) if spec == "switch" then set(g, not ns.Links.Global(g)) end end)
    compare(ns, "and every switch the other way")
    local size = ns.Links.GLOBAL["panel.borderSize"]
    T.truthy(size.spec.hi * 0.25 ~= size.default, "fixture: not the default size")
    T.near(ns.Style.WindowRailValues(ns.Meter.Instance("main").store, "MAGE").border.size, size.spec.hi * 0.25, 1e-9, "fixture: the live one follows")
    ns.Workspace.Close()
end)
