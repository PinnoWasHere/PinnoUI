local L = require("live_aura_world")

-- Paper tags hides Daylight UI's border and leaves it as it was, so the look after it has the border drawn again.

for _, off in ipairs({ { "auraLook.on", false }, { "auraLook.style", "quiet" } }) do L.leaves("party", off) end
