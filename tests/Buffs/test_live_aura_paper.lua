local L = require("live_aura_world")

-- As test_live_aura_style.lua, for icons in the Paper tags look (AuraPaper.lua, laid by GroupHeader.lua).

for _, kind in ipairs({ "party", "player", "target" }) do L.styles(kind, "paper", "Paper tags") end
