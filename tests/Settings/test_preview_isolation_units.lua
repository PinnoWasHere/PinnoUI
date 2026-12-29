local M = require("unit_isolation")

-- The Player preview touches nothing live (unit_isolation.lua).

M.page({ "player", "Swing timer", M.unit(), M.animated("comet") })
M.page({ "player", "Cast bar", M.unit({ class = "HUNTER" }), M.animated("slosh") })
