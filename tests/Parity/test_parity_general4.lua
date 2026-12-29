local M = require("general_parity")

-- The Player and Daylight UI's General settings (general_parity.lua).

M.test("every General setting, player", function() return M.sweep("player", { base = M.EDGED }) end)
M.test("every General setting, player, Daylight UI's icons", function() return M.sweep("player", { quiet = false, base = M.LIT }) end)
M.test("General settings between redraws, player", function() return M.moments("player", { quiet = false, base = M.LIT }) end)
