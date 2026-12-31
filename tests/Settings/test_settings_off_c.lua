local S = require("settings_off")

T.test("settings while off: every page is walked", function()
    local ns = S.world("xp.enabled", true)
    for _, id in ipairs(ns.Workspace.Listed()) do T.truthy(S.PAGES[id] ~= nil, id .. " has its walk (settings_off.lua PAGES)") end
end)

for _, id in ipairs({ "databar", "datatexts", "loot", "flight", "healermana", "portraits", "totems", "druidbars", "plates", "buffs", "minimap", "tooltips",
    "banners", "windows" }) do
    S.walk(id, 3)
end
S.walk("afk", 2)
