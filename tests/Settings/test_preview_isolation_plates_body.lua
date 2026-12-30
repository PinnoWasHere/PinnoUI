local M = require("preview_isolation")

-- The Body preview of the Enemy nameplates touches nothing live (preview_isolation.lua), on a class with points in one form.

M.page({ "plates", "Body", function() return require("plates_parity").load({ class = "DRUID", module = true, points = true }) end })
