local M = require("preview_isolation")

-- The Text banners' previews touch nothing live (preview_isolation.lua).

for _, tab in ipairs({ "Level up", "Zone title", "Quest progress", "Pull timer", "Reputation", "Death", "Flight landing" }) do
    M.page({ "banners", tab, function() return require("banners_parity").load() end })
end
