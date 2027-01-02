local stub = require("stub")
local L = require("plates_parity")

-- The Enemy nameplates page's preview and live plates, the states that change the drawing two at a time
-- (D17; plates_parity.lua).

local function page(tab, label, v)
    return { label .. " = " .. tostring(v), function(w) w:put("plates", tab, label, v) end }
end
local function daylight(key, v)
    return { key .. " = " .. tostring(v), function(w)
        w.DUI:Set("Nameplates", key, v)
        w:tick(1)
    end }
end

for _, set in ipairs({ "other", "target" }) do
    T.test("parity: nameplates, states two at a time, " .. set .. " plates", function()
        local w = L.load({ class = "ROGUE", points = true, module = true })
        w:open("plates", "Body")
        w:edit(set)
        w.DUI:Set("Nameplates", "threat", true)     -- the Threat look waits for it
        w:pairsOf("threat look by Daylight UI's threat", { page("Body", "Threat look", "off"), page("Body", "Threat look", "fill"),
            page("Body", "Threat look", "all") }, { daylight("threat", false), daylight("threat", true), daylight("threatBorder", true),
            daylight("threatGlow", true), daylight("threatPulse", false), daylight("threatSize", true) })
        w:pairsOf("quest color by quest bar", { page("Body", "Quest mob color", "daylight"), page("Body", "Quest mob color", "pair"),
            page("Body", "Quest mob color", "custom") }, { daylight("questBar", false), daylight("questBar", true),
            daylight("quest", false), daylight("quest", true) })
        if set == "other" then      -- your target's plate is always whole
            w:pairsOf("body by fill side", { page("General", "Body", "C"), page("General", "Body", "D") },
                { daylight("reverseFill", true), daylight("reverseFill", false) })
        end
        w:pairsOf("guild line by rail width", { page("Rail", "Show guild", true), page("Rail", "Show guild", false) },
            { page("Rail", "Rail width", "full"), page("Rail", "Rail width", "length"), page("Rail", "Rail width", "fit") })
        w:pairsOf("rail by the plate's size", { page("Rail", "Crest", false), page("Rail", "Crest", true) },
            { daylight("scale", 0.7), daylight("scale", 1.6), daylight("scale", 1), daylight("height", 24), daylight("width", 90) })
        w:pairsOf("rail by the points' side", { page("Rail", "Name rail", true), page("Rail", "Name rail", false) },
            { daylight("comboPosition", "above"), daylight("comboPosition", "below"), daylight("comboPoints", false) })
        w:pairsOf("outline by its light", { page("General", "Daylight UI's target outline", true) },
            { daylight("targetStyle", "outline"), daylight("targetLight", "comet"), daylight("targetLight", "none"),
                daylight("targetAccent", false), daylight("targetStyle", "none"), daylight("targetStyle", "arrows") })
        w:pairsOf("outline by what Daylight UI would tell of the mob", { page("General", "Daylight UI's target outline", true) },
            { daylight("threatPct", true), daylight("threatPctColor", "accent"), daylight("mobTarget", true), daylight("pvpIcon", true),
                daylight("factionIcon", true), daylight("role", true), daylight("execute", true), daylight("executePct", 90) })
        w:clean(set)
    end)
end

T.test("parity: nameplates, settings opened on a look already set, in a window of another scale", function()
    local w = L.load()
    w.DUI:Set("Nameplates", "scale", 1.3)
    w.DUI:Set("Nameplates", "threat", true)
    w.ns.Daylight.SetOwn("plates.other.threatLook", "all")
    w.ns.Daylight.SetOwn("plates.other.body", "C")
    w:tick(2)
    for _, k in ipairs({ 1, 0.8, 1.25 }) do
        for _, tab in ipairs({ "General", "Body", "Rail" }) do
            w:open("plates", tab)
            w:windowAt(k)
            w:check(tab .. " in a window at " .. k)
        end
    end
    w:clean("opened late")
end)

T.test("parity: nameplates, while a slider is held", function()
    for _, set in ipairs({ "other", "target" }) do
        local w = L.load()
        local held = 0
        for _, tab in ipairs({ "Body", "Rail" }) do
            w:open("plates", tab)
            w:edit(set)
            local Dragging = w.ns.Controls.Dragging
            for _, e in ipairs(w:controls()) do
                local o = e.c.o
                if type(o.min) == "number" and type(o.max) == "number" and type(o.get()) == "number" then
                    w.ns.Controls.Dragging = function() return e.c end
                    for _, share in ipairs({ 0.8, 0.3 }) do
                        o.set(math.floor((o.min + (o.max - o.min) * share) * 100 + 0.5) / 100)
                        held = held + 1
                        w:check(("%s, %s held at %s"):format(set, e.label, share))
                    end
                    w.ns.Controls.Dragging = Dragging
                end
            end
        end
        T.truthy(held > 20, "sliders held: " .. held)
        w:clean(set)
    end
end)

-- A plate has the screen's scale times its own settings' (Nameplates Plate.lua:857), so General's sizes neither side.

T.test("parity: nameplates, Daylight UI's General scale", function()
    for _, tab in ipairs({ "Body", "Rail" }) do
        local w = L.load()
        w:open("plates", tab)
        w:edit("other")
        w:generalScale("plates", tab, function(o) return o.plates.elite:GetEffectiveScale() end, { fixed = true })
    end
end)
