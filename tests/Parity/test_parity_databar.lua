local L = require("databar_parity")

-- The Data bar page's preview is Daylight UI's live bar as PenUltimate UI dresses it (D17; databar_parity.lua): every control of every section, both
-- line forms with and without the border, and the lengths.

local PLACE = { "Data bar [XY]$", "the sample has no place on the screen" }

for _, tab in ipairs({ "Bar", "Look", "Slots" }) do
    T.test("parity: data bar, every control, " .. tab, function()
        local w = L.load()
        w:whole("databar", tab, { PLACE, { "^Box / ", "off the page while PenUltimate UI draws the box; swept below" } }, function(self)
            if tab == "Look" then self:put("databar", tab, "Data bar line form", "slanted") end
        end)
        w:told(L.KNOWN)
        w:clean(tab)
    end)
end

T.test("parity: data bar, Daylight UI's box, every control", function()
    local w = L.load({ windows = false })
    w.DUI:Set("InfoPanel", "databar.frameStyle.global", false)
    w:whole("databar", "Look", { { "Data bar border$", "gray with Windows off; swept above" }, { "Custom glow color$", "swept below" }, { "Second glow color$", "swept below" },
        { "Accent gradient border$", "gray: Daylight UI's accent is the class color, one color" } })
    for _, c in ipairs({ "custom", "custom2" }) do
        w:put("databar", "Look", "Border glow", "soft")
        w:put("databar", "Look", "Glow color", c)
        w:put("databar", "Look", c == "custom" and "Custom glow color" or "Second glow color", { 0.9, 0.3, 0.1 })
        w:check("glow " .. c)
    end
    w:clean("Box")
end)

T.test("parity: data bar, the line's colors and opacity with the windows on and off", function()
    for _, windows in ipairs({ true, false }) do
        local w = L.load({ windows = windows })
        local function put(label, v)
            w:put("databar", "Look", label, v)
            w:check(label .. " " .. tostring(v))
        end
        put("Data bar line opacity", 30)
        put("Data bar line color", "class")
        put("Data bar line color", "custom")
        put("Data bar line form", "slanted")
        w:clean("windows " .. tostring(windows))
    end
end)

T.test("parity: data bar, both line forms, the border, the ends and the lengths together", function()
    local w = L.load()
    local function put(tab, label, v)
        return { label .. " = " .. tostring(v), function(o) o:put("databar", tab, label, v) end }
    end
    local LINE = "Look"
    w:pairsOf("forms", {
        put(LINE, "Data bar line form", "slanted"), put(LINE, "Data bar border", true), put("Bar", "Data bar width", 100), put("Bar", "Data bar width", 30),
        put(LINE, "Data bar line form", "daylight"),
    }, {
        put("Bar", "Data bar left end", "slash"), put("Bar", "Data bar right end", "backslash"), put("Bar", "Data bar left end", "straight"),
        put("Bar", "Data bar right end", "straight"), put("Bar", "Data bar left end", "backslash"), put("Bar", "Data bar right end", "slash"),
    })
    w:clean("forms")
end)
