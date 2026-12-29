local M = require("opacity_units")

M.test("target", { "Cast bar" }, { known = M.join(M.FADED, M.CHANNEL, M.PORCELAIN_CAST, M.SIGNATURE) })
M.test("target", { "Combo points" }, { known = { { "^Combo points / Plate ", "a nameplate's; measured on the nameplates' page" } } })
