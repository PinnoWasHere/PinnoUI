local M = require("general_parity")

-- A class picked after a change of General's style, against a live player of it (general_parity.lua).

M.test("a class picked after them, party", function() return M.picked("party", "WARRIOR", { quiet = true, late = 1 }) end)
M.test("a class picked after them, party, Daylight UI's icons", function() return M.picked("party", "WARRIOR", { quiet = false, late = 1 }) end)
