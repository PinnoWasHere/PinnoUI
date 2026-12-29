local M = require("general_parity")

-- The Raid and Daylight UI's General settings (general_parity.lua), the icons in Daylight UI's look.

M.test("every General setting, raid, Daylight UI's icons", function() return M.sweep("raid", { quiet = false, base = M.EDGED }) end)
