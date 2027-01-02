local sweep = require("escape_sweep")

-- The banners share one size and keep every color (D42). Retail adds its talking head and boss timeline.

sweep("banners", os.getenv("PENULTIMATEUI_GAME") == "retail" and 102 or 71)
