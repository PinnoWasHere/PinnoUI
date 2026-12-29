local M = require("preview_isolation")

-- The Buffs and Action bars previews touch nothing live (preview_isolation.lua).

for _, page in ipairs({
    { "buffs", "General", function() return require("buffs_parity").load() end },
    { "actionbars", "Look", function() return require("bars_parity").load() end },
}) do M.page(page) end
