local M = require("general_parity")

-- A class picked on the Party page against a live player of it, in each accent, border and glow (general_parity.lua).

M.test("a picked class in each accent, border and glow, party", function() return M.picked("party", "WARRIOR", { quiet = true }) end)
M.test("a picked class in each accent, border and glow, party, Daylight UI's icons", function() return M.picked("party", "WARRIOR", { quiet = false }) end)
