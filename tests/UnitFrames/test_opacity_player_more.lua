local M = require("opacity_units")

M.test("player", { "Swing timer" }, { keys = { ["swingSeam.size"] = 1 }, known = M.join(M.FADED, { { "^Swing timer / Signature on its own / ", "rests here; measured below" } }) })
M.test("player", { "Swing timer" }, { words = "lanes", keys = { ["swing.look"] = "lanes", ["swing.attach"] = false },
    only = "^Signature on its own / " })
M.test("player", { "Visibility" }, { keys = { powerAt = "free", powerOwnFade = true }, known = {
    { " / Opacity$", "the whole frame's", all = true }, { "Power bar opacity$", "the whole bar's", all = true },
    { "[fF]aded opacity$", "how far the whole part fades out; Daylight UI's fade takes it as it is" } } })
M.test("player", { "Appearance" }, { words = "porcelain", keys = { architecture = "porcelain" }, only = "^Colors / ", known = M.OVERSHIELD })
M.test("player", { "Appearance" }, { words = "porcelain", keys = { architecture = "porcelain" }, only = "^Accents / " })
