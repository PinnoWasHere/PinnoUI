local stub = require("stub")
local L = require("totems_parity")

-- The Totems page's preview is the live timers as Daylight UI and PenUltimate UI dress them (D17; totems_parity.lua).

-- What each look draws on a timer: Paper tags covers Daylight UI's own shade and time.
local DRAWN = {
    paper = { "icon.Texture", "back", "house.art", "house.time", "house.paper.rim", "house.paper.fill", "house.paper.dots" },
    graphite = { "icon.Texture", "back", "shade", "time", "house.pigment", "house.edge.top", "house.glow.top", "house.shadow.bottom" },
}

for look, drawn in pairs(DRAWN) do T.test("parity: totems, the four timers at the shipped settings, " .. look, function()
    local w = L.load({ look = look })
    w:open("totems", "Timers")
    w:check("as shipped")
    w:told(L.KNOWN)

    -- Every piece is there on both sides, so nothing is equal by being absent.

    local seen = {}
    for _, p in ipairs(require("parity").Pieces(w.sides[1])) do
        local i, part = p.name:match("^timer%[(%d)%]%.([%a.]+)")
        if i then seen[i] = seen[i] or {}; seen[i][part] = true end
    end
    for _, i in ipairs({ "1", "2", "3", "4" }) do
        for _, part in ipairs(drawn) do
            T.truthy(seen[i] and seen[i][part], "timer " .. i .. " draws " .. part)
        end
    end
    w:clean("as shipped")
end) end

for _, c in ipairs({ { "Timers" }, { "Look" }, { "Look", "graphite" }, { "Animation" }, { "Fade" } }) do
    local tab, look = c[1], c[2]
    T.test("parity: totems, every control, " .. tab .. (look and ", " .. look or ""), function()
        local w = L.load({ look = look })
        w:whole("totems", tab, { { "Timers [XY]$", "the sample has no place on the screen" },
            { "Show totem timers$", "off, the preview is dimmed and draws what on would (test_totems_page)" } }, function(self)
            for _, e in ipairs(self:controls()) do
                T.truthy(e.label:find("^Open") or not (e.c.o.hidden and e.c.o.hidden()), "whatever bar is picked in Daylight UI's window, there is " .. e.label)
            end
            if tab == "Fade" then
                self:put("totems", tab, "Visible", "ooc")
                self:put("totems", tab, "Show with a target", true)
            end
        end)
        w:clean(tab)
    end)
end

T.test("parity: totems, size, spacing, the time and Daylight UI's own look together", function()
    local w = L.load()
    local function theirs(scope, key, v)
        return { key .. " = " .. tostring(v), function(o) o.DUI:Set(scope, key, v) end }
    end
    w:open("totems", "Timers")
    w:pairsOf("sizes", {
        theirs("ActionBars", "totemTimersSize", 50), theirs("ActionBars", "totemTimersSize", 200), theirs("ActionBars", "totemTimersSize", 115),
    }, {
        theirs("ActionBars", "totemTimersGap", 0), theirs("ActionBars", "totemTimersGap", 20), theirs("ActionBars", "totemTimersTimePos", "bottom"),
        theirs("ActionBars", "totemTimersTimeSize", 20), theirs("ActionBars", "totemTimersElements", false), theirs("ActionBars", "totemTimersSwipe", false),
        theirs("general", "borderColor", "class"), theirs("general", "softness", 0.8), theirs("general", "brightness", 0.6), theirs("general", "textOutline", "THICKOUTLINE"),
        theirs("general", "borderPx", 3), theirs("general", "cornerPx", 6), theirs("ActionBars", "media.font", "general"),
        theirs("ActionBars", "totemTimersElements", true), theirs("ActionBars", "totemTimersTimePos", "middle"),
    })
    w:clean("sizes")
end)

T.test("parity: totems, the opacity of a fade group on Daylight UI's Fade page", function()
    local w = L.load()
    w:open("totems", "Fade")
    w.DUI:Set("general", "fadeGroups", { { id = 1, name = "Bars", members = { ["ActionBars:totemTimersFade"] = true },
        fade = { mode = "ooc", alpha = 0, delay = 0, mouseover = false, opacity = 0.4 } } })
    stub.RunTimers()
    w:check("in a group at 40%")
    T.near(w.ns.WorkspaceTotemsPreview.Row().holder:GetAlpha(), 0.4, 1e-6, "the group's opacity")
    w:clean("a fade group")
end)

T.test("parity: totems, General's scale does not size the timers, and other screens round as the live ones", function()
    L.load():generalScale("totems", "Timers", function() return _G.TotemFrame:GetEffectiveScale() end, { fixed = true })
    for _, scale in ipairs({ 0.5333, 0.8, 1 }) do
        local w = L.load({ scale = scale })
        w:open("totems", "Look")
        for _, size in ipairs({ 55, 100, 145 }) do
            w.DUI:Set("ActionBars", "totemTimersSize", size)
            stub.RunTimers()
            w:check(size .. "% at UI scale " .. scale)
        end
        w:clean("UI scale " .. scale)
    end
end)
