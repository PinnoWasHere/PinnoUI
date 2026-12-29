local S = require("settings_off")

for _, id in ipairs({ "targettarget", "focus", "focustarget", "pet", "arena", "party", "raid" }) do S.walk(id, 60) end
