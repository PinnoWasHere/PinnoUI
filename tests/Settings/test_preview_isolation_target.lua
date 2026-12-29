local M = require("unit_isolation")

-- The Target preview touches nothing live (unit_isolation.lua).

M.page({ "target", "General", M.unit(), M.animated("daybreak") })
M.page({ "target", "Combo points", M.unit() })
