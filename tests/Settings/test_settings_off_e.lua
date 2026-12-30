local S = require("settings_off")

for _, id in ipairs({ "allunits", "cooldowns", "personal", "procs", "combattext" }) do S.walk(id, 3) end
