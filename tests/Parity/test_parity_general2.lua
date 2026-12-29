local M = require("general_parity")

-- The Party and Daylight UI's General settings (general_parity.lua), the icons in Daylight UI's look.

M.test("every General setting, party, Daylight UI's icons", function() return M.sweep("party", { quiet = false, base = M.PLAIN }) end)
M.test("every General setting, party, Daylight UI's icons, edged", function() return M.sweep("party", { quiet = false, base = M.EDGED }) end)
