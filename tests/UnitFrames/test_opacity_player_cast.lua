local M = require("opacity_units")

M.test("player", { "Cast bar" }, { known = M.join(M.FADED, M.CHANNEL, M.PORCELAIN_CAST, M.SIGNATURE) })
M.test("player", { "Cast bar" }, { words = "porcelain", keys = { ["cast.look"] = "porcelain" }, known = M.join(M.FADED, M.CHANNEL, M.SIGNATURE) })
