local M = require("preview_isolation")

-- The Combo points preview of the Enemy nameplates touches nothing live (preview_isolation.lua), on a class without points.

M.page({ "plates", "Combo points", function() return require("plates_parity").load({ class = "MAGE", module = true, points = true }) end })
