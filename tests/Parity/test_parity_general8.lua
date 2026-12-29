local M = require("general_parity")

-- A class picked on the Player page against a live player of it, in each accent, border and glow (general_parity.lua).

for _, quiet in ipairs({ true, false }) do
    local look = quiet and "" or ", Daylight UI's icons"
    M.test("a picked class in each accent, border and glow, player" .. look, function() return M.picked("player", "WARRIOR", { quiet = quiet }) end)
    M.test("a class picked after them, player" .. look, function() return M.picked("player", "WARRIOR", { quiet = quiet, late = 2 }) end)
end
