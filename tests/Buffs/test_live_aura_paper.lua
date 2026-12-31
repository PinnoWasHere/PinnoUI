local L = require("live_aura_world")

-- As test_live_aura_style.lua, for icons in the Paper tags look (AuraPaper.lua, laid by GroupHeader.lua).

for _, kind in ipairs({ "party", "player", "target" }) do L.styles(kind, "paper", "Paper tags") end

-- Paper tags hides Daylight UI's border and leaves it as it was, so the look after it has the border drawn again.

for _, kind in ipairs({ "party", "raid" }) do
    for _, off in ipairs({ { "auraLook.on", false }, { "auraLook.style", "quiet" } }) do L.leaves(kind, off) end
end
