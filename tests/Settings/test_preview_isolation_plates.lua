local M = require("preview_isolation")

-- The Enemy nameplates previews touch nothing live (preview_isolation.lua), with points on the plate or on a
-- class without them.

for _, page in ipairs({
    { "plates", "General", function() return require("plates_parity").load({ class = "ROGUE", module = true, points = true }) end },
    { "plates", "Body", function() return require("plates_parity").load({ class = "DRUID", module = true, points = true }) end },
    { "plates", "Combo points", function() return require("plates_parity").load({ class = "MAGE", module = true, points = true }) end },
}) do M.page(page) end
