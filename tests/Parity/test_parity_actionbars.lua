local L = require("bars_parity")

-- The Action bars tab's preview is what Daylight UI's live first bar draws in PenUltimate UI's look (D17;
-- bars_parity.lua): every control, Daylight UI's own bar settings with them, and a bar resized while the tab is open.

T.test("parity: action bars, every control", function()
    local w = L.load()
    w.DUI:Set("ActionBars", "look.back", true)
    w:whole("actionbars", "Look", { { "PenUltimate UI action bar border", "off is a test of its own" } })
    w:told(L.KNOWN)
    w:clean("Action bars")
end)

local function bar(path, v)
    return { path .. " = " .. tostring(v), function(w) w.DUI:Set("ActionBars", path, v) end }
end
local function page(label, v)
    return { label .. " = " .. tostring(v), function(w) w:put("actionbars", "Look", label, v) end }
end

local BAR = {
    bar("bars.main.size", 60), bar("bars.main.size", 150), bar("bars.main.size", 100), bar("bars.main.height", 60),
    bar("bars.main.height", 140), bar("bars.main.height", 100), bar("bars.main.pad", 10), bar("bars.main.rows", 3), bar("bars.main.icons", 5),
    bar("bars.main.vertical", true), bar("bars.main.vertical", false), bar("bars.main.icons", 12), bar("look.backPad", 12), bar("look.keybindSize", 14),
    bar("look.keybindPos", "topleft"), bar("look.keybind", false), bar("look.keybind", true), bar("look.macroNames", false), bar("look.countPos", "bottomleft"),
    bar("look.countSize", 15), bar("look.zoom", 0.3), bar("look.shape", "hexagon"), bar("look.shape", "square"), bar("look.cooldownAlpha", 0.3),
    bar("look.cdGray", true), bar("look.cdAlpha", 0.4), bar("look.edge", "class"), bar("look.edge", "accent"), bar("look.edge", "none"),
    bar("look.keybindX", 6), bar("look.macroNames", true), bar("look.macroY", 5), bar("look.keybindSize", 9), bar("look.shortKeys", true),
    bar("barLooks.main.borderColor", "class"), bar("barLooks.main.borderColor", "accent"), bar("barLooks.main.corners", "round"),
    bar("barLooks.main.border", 6), bar("barLooks.main.borderStyle", "daylight"), bar("barLooks.main.back", false), bar("barLooks.main.back", true),
}

T.test("parity: action bars, Daylight UI's bar settings one after another, with and without the panel border", function()
    local w = L.load()
    w.DUI:Set("ActionBars", "look.back", true)
    w:open("actionbars", "Look")
    w:pairsOf("bar 1", { page("PenUltimate UI panel border", true), page("PenUltimate UI panel border", false) }, BAR)
    w:clean("Action bars")
end)

T.test("parity: action bars, class pigments and scales", function()
    for _, class in ipairs({ "MAGE", "WARRIOR", "PRIEST" }) do
        local w = L.load({ class = class })
        w.DUI:Set("ActionBars", "look.back", true)
        w:open("actionbars", "Look")
        w:put("actionbars", "Look", "Border color", "class")
        w:put("actionbars", "Look", "PenUltimate UI panel border", true)
        w:put("actionbars", "Look", "Panel border color", "class")
        for _, k in ipairs({ 0.7, 1.3 }) do
            w:pieceScale("actionbars.main", k)
            for _, win in ipairs({ 1, 0.8 }) do
                w:windowAt(win)
                w:check(("%s, bar at %s, window at %s"):format(class, k, win))
            end
        end
        w:clean(class)
    end
end)

-- Off, the tab shows the look its switch would give: drawn in a world with it off, compared with one with it on.

T.test("parity: action bars, off draws what on would", function()
    local function pieces(on)
        local w = L.load({ on = on })
        w.DUI:Set("ActionBars", "look.back", true)
        w.DUI:Set("ActionBars", "barLooks.main.border", 5)
        w.ns.Daylight.SetOwn("actionbars.border", "class")
        w.ns.Daylight.SetOwn("actionbars.panelBorder", true)
        w.ns.Daylight.SetOwn("actionbars.panelAlpha", 0.4)
        w:open("actionbars", "Look")
        local bar = w.ns.WorkspaceBarPreview.Bar()
        T.eq(w.ns.ActionBars.State(), on and "held" or "off")
        
        -- The world of a tab that is off is dimmed as a whole.

        return require("parity").Pieces({ frames = { bar.holder }, alpha = { [bar.holder] = 1 }, names = { button = bar.buttons, panel = bar.panel } }), w
    end
    local on = pieces(true)
    local off, w = pieces(false)
    T.eq(require("parity").Text(require("parity").Match(on, off), 5), "")
    T.truthy(#off > 100, "it drew")
    T.truthy(w:note():find("Off:", 1, true), "the note says it is off: " .. w:note())
    T.eq(w.DUI:Get("ActionBars", "look.border"), 3, "nothing is held")
end)

T.test("parity: action bars, Daylight UI's General scale", function()
    local w = L.load()
    w.DUI:Set("ActionBars", "look.back", true)
    w:generalScale("actionbars", "Look", function(o) return o.AB.Bars.holders.main:GetEffectiveScale() end)
end)
