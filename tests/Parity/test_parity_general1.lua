local M = require("general_parity")

-- The Party and Daylight UI's General settings (general_parity.lua), the icons in the Quiet look.

M.test("every General setting, party, lit", function() return M.sweep("party", { base = M.LIT }) end)
M.test("every General setting, party, edged", function() return M.sweep("party", { base = M.EDGED }) end)
