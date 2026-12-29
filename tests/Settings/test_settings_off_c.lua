local S = require("settings_off")

T.test("settings while off: every page is walked", function()
    local ns = S.world("xp.enabled", true)
    for _, id in ipairs(ns.Workspace.Listed()) do T.truthy(S.PAGES[id] ~= nil, id .. " has its walk (settings_off.lua PAGES)") end
end)

for _, id in ipairs({ "general", "profiles", "databar", "datatexts", "loot", "flight", "portraits", "totems", "druidbars", "plates", "buffs", "minimap", "tooltips",
    "banners", "windows", "afk" }) do
    S.walk(id, 3)
end
