local D = require("lag_drag")

-- The live sweep (D15): the target, tabs 5 on.

local rest = {}
for t = 5, 32 do rest[t] = true end
D.live({ { "target", rest, " (tabs 5 on)" } })
