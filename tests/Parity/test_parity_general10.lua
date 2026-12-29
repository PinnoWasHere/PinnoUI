local M = require("general_parity")

-- A class picked after a change of General's style, against a live player of it (general_parity.lua).

M.test("a class picked after them, raid, Daylight UI's icons", function() return M.picked("raid", "ROGUE", { quiet = false, late = 3 }) end)
M.test("a class picked after them, Portraits, Party", function() return M.picked("party", "WARRIOR", { quiet = false, late = 2, portraits = "Party" }) end)
M.test("a class picked after them, Portraits, Player", function() return M.picked("player", "WARRIOR", { quiet = false, late = 0, portraits = "Player" }) end)
