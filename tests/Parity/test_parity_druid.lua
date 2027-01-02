local L = require("druid_parity")

-- The Druid bars page's preview is the stack a druid sees in each form (D17; druid_parity.lua): every control of every section.
-- test_parity_druid2.lua has the layouts and the player frames.

local PLACE = { "Druid bars [XY]$", "the sample has no place on the screen" }
local THEIRS = "Daylight UI's look, shown only while PenUltimate UI's is off"

for _, tab in ipairs({ "What shows", "Layout", "Look", "Text" }) do
    T.test("parity: druid bars, every control, " .. tab, function()
        local w = L.load()
        w:whole("druidbars", tab, { PLACE, { "Show the druid form bars$", "off, no row is live" },
            { "Druid form bars width$", "swept detached" }, { "Form icon size$", "swept in its layout" },
            { "grow upward$", "swept detached" }, { "right to left$", "swept detached" },
            { "^Look / Druid ", THEIRS }, { "^Border and shadow / ", THEIRS } })
        w:clean(tab)
    end)
end
