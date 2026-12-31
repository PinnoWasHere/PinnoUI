local stub = require("stub")
local W = require("tooltip_world")
local M = require("tooltips_thin")
local KINDS, on, hover, at, sameLook, modelled, noErrors = M.KINDS, M.on, M.hover, M.at, M.sameLook, M.modelled, M.noErrors

-- The thin tooltip border on Simple and Very simple, and what only some shells have. The card and the fight pill are in
-- test_tooltips_thin_card.lua.

M.kinds({ "simple", "verysimple" })

T.test("tooltips thin: a compare tab is open along its tooltip's top; the tooltip's ring runs under it", function()
    local DUI, ns, TT = W.load("simple")
    local shop = ShoppingTooltip1
    local tab, box = TT.Tooltip.HeaderShell(shop), TT.Tooltip.Shell(shop)
    T.truthy(tab and box, "fixture: the Equipped tab and its tooltip")
    at(shop, 180, 90)
    local h = shop.CompareHeader
    h:ClearAllPoints()
    h:SetPoint("BOTTOMLEFT", shop, "TOPLEFT", 0, 0)
    function h:GetWidth() return 70 end
    function h:GetHeight() return 18 end
    shop:Show()
    h:Show()
    local native = W.look(shop)
    on(ns)
    sameLook(native, W.look(shop), "the tab's 3 px underlap and every other piece")
    local o = W.own(tab)
    T.truthy(o.tab, "laid as a tab")
    T.falsy(o.ring.BOTTOM:IsShown(), "no bottom ring")
    T.falsy(o.skirt.BOTTOM:IsShown(), "no bottom skirt")
    T.falsy(o.rim.BOTTOMLEFT:IsShown() or o.rim.BOTTOMRIGHT:IsShown(), "no bottom corners")
    T.near(select(5, o.ring.LEFT:GetPoint(2)) - ns.Geometry.Px(tab, 1), o.T, 1e-9, "its sides stop at the tooltip's top, from a ring 1 px past its own bottom")
    T.truthy(W.own(box).ring.TOP:IsShown(), "the tooltip's top ring")
    modelled(tab, "the tab", true)
    modelled(box, "its tooltip")
    noErrors()
end)

T.test("tooltips thin: Neon's halos keep their place and strength in the ring's color, and its core line is clear", function()
    local DUI, ns, TT = W.load("simple")
    DUI:Set("general", "glow", "neon")
    DUI:Set("general", "glowCore", 1)
    stub.RunTimers()
    local tip = hover()
    local s = TT.Tooltip.Shell(tip)
    T.truthy(s.glow and s.glow.core, "fixture: Neon's core line")
    at(tip, 180, 90)
    local function lights()
        local out = {}
        for name, set in pairs({ wide = s.glow.wide, tight = s.glow.tight, core = s.glow.core }) do
            for key, t in pairs(set) do
                local c = { t:GetVertexColor() }
                local at = {}
                for i = 1, t:GetNumPoints() do at[i] = table.concat({ select(1, t:GetPoint(i)), select(4, t:GetPoint(i)), select(5, t:GetPoint(i)) }, ",") end
                out[name .. key] = { look = tostring(t:IsShown()) .. table.concat(at, ";") .. tostring(t:GetTexture()), c = c, core = name == "core" }
            end
        end
        return out
    end
    local native = lights()
    on(ns)
    local border = ns.Tooltips.Border().color
    for key, l in pairs(lights()) do
        T.eq(l.look, native[key].look, key .. ": shown, place, art")
        T.near(l.c[4], l.core and 0 or native[key].c[4], 1e-6, key .. ": opacity")
        for i = 1, l.core and 0 or 3 do T.near(l.c[i], border[i], 1e-6, key .. ": the ring's color") end
    end
    modelled(s, "Simple under Neon")
    noErrors()
end)

T.test("tooltips thin: a card's cut changed with no paint after it moves the ring's cut", function()
    local DUI, ns, TT = W.load()
    on(ns)
    local tip = hover()
    local p = TT.RichPanel.Get(tip)
    local s = p.shell
    at(p, 180, 90)
    local was = DUI.Style.GetCut(p)
    T.truthy(was > 0, "fixture: cut")
    DUI.Style.CutShell(p, 0)
    T.eq(W.own(s).cutAt, 0, "followed")
    T.falsy(W.own(s).line:IsShown(), "no cut line")
    modelled(s, "no cut")
    DUI.Style.CutShell(p, was + 4)
    T.eq(W.own(s).cutAt, was + 4)
    modelled(s, "a larger cut")
    noErrors()
end)

T.test("tooltips thin: by default a square shell's border is the chat's, pixel for pixel, at any scale and quarter size", function()
    local B = require("border_rows")
    local DUI, ns, TT = W.load("verysimple")
    DUI:Set("Tooltip", "frameStyle.global", false)
    DUI:Set("Tooltip", "frameStyle.cornerPx", 0)
    stub.RunTimers()
    local s, frame = KINDS.verysimple(DUI, ns, TT)
    on(ns, ns.DEFAULTS.tooltips.borderSize)
    local function look(size, what)
        local one = ns.Geometry.Px(s, 1)
        at(frame, 90 * one, 40 * one)
        ns.mod.db.tooltips.borderSize = size
        ns.Tooltips.Apply()
        T.eq(s.geo.R, 0, "fixture: square")
        local ring = W.ownPieces(s)
        B.same(ns, B.pixels(ns, ring, s), 90, 40, size, what .. ", " .. size .. " px")
    end
    look(ns.Style.WINDOW_RAIL.border.size, "the default")
    for quarter = 4, 16 do look(quarter / 4, "Very simple") end
    frame:SetScale(0.6)
    look(1.25, "at another scale")
    noErrors()
end)
