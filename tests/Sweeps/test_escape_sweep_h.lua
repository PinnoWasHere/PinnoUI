local sweep = require("escape_sweep")

local RETAIL = os.getenv("PENULTIMATEUI_GAME") == "retail"

sweep("portraits", 24)
sweep("totems", 23)

-- Size, place, card width and the health bar's gradient: a tooltip's border and background are Global appearance's (D42).

sweep("tooltips", 15)

-- The windows' one opacity, the quest tracker's own and each window's size (D42). Retail's tracker has more headings.

sweep("windows", RETAIL and 39 or 32)
