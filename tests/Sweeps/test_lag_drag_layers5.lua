local D = require("lag_drag")

-- The boss frames are on retail alone, and Daylight UI's arena frames stay there.

D.layers({ os.getenv("PENULTIMATEUI_GAME") == "retail" and "boss" or "arena" })
