local D = require("lag_drag")

-- The live sweep (D15): the target, every other slider of tabs 1 to 4 from the second.

D.live({ { "target", { [1] = true, [2] = true, [3] = true, [4] = true }, " (tabs 1 to 4)", part = { 2, 2 } } })
