local L = require("live_aura_world")

-- As test_live_aura_style.lua, for the Target's icons.

for _, quiet in ipairs({ true, false }) do L.styles("target", quiet, quiet and "the Quiet look on" or "the Quiet look off") end
