local D = require("lag_drag")

-- The live sweep (D15): the player, every other slider from the first.

D.live({ { "player", part = { 1, 2 } } })
