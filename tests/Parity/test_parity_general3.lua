local M = require("general_parity")

-- Settings of Daylight UI's General with what else draws the Party's icons again (general_parity.lua).

M.test("General settings between redraws, party", function() return M.moments("party", { base = M.EDGED }) end)
M.test("General settings between redraws, party, Daylight UI's icons", function() return M.moments("party", { quiet = false, base = M.EDGED }) end)
