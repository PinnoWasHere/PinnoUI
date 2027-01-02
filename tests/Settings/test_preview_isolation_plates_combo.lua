local M = require("preview_isolation")

-- The points preview of the Enemy nameplates touches nothing live (preview_isolation.lua), on a class without combo points.
-- Retail names the section after the class's own points.

local TAB = os.getenv("PENULTIMATEUI_GAME") == "retail" and "Arcane Charges" or "Combo points"
M.page({ "plates", TAB, function() return require("plates_parity").load({ class = "MAGE", module = true, points = true }) end })
