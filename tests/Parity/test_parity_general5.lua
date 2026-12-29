local M = require("general_parity")

-- The Target and Daylight UI's General settings (general_parity.lua).

M.test("every General setting, target", function() return M.sweep("target", { base = M.EDGED }) end)
M.test("every General setting, target, Daylight UI's icons", function() return M.sweep("target", { quiet = false, base = M.LIT }) end)
M.test("General settings between redraws, target", function() return M.moments("target", { quiet = false, base = M.LIT }) end)
