local M = require("preview_isolation")

-- The Enemy nameplates previews touch nothing live (preview_isolation.lua), with points on the plate.
-- test_preview_isolation_plates_body.lua and _combo have the other pages.

M.page({ "plates", "General", function() return require("plates_parity").load({ class = "ROGUE", module = true, points = true }) end })
