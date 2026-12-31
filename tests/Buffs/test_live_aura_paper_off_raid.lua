local L = require("live_aura_world")

-- As test_live_aura_paper_off.lua, for the raid's icons.

for _, off in ipairs({ { "auraLook.on", false }, { "auraLook.style", "quiet" } }) do L.leaves("raid", off) end
