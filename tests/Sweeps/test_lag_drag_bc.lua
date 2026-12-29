local D = require("lag_drag")
local T = rawget(_G, "T")

T.test("lag drag: the details window's sliders on its own look, held still and dragged, write once per change in budget",
    D.details)
