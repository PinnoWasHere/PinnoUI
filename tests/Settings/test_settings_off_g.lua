local S = require("settings_off")

for _, id in ipairs({ "general", "profiles", "life", "questtracker", "questjournal", "character", "bags", "npc", "auction" }) do
    S.walk(id, 3)
end
