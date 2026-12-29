local M = require("preview_isolation")

-- The Druid bars page's preview touches nothing live (preview_isolation.lua).

for _, tab in ipairs({ "Layout", "Look" }) do
    M.page({ "druidbars", tab, function() return require("druid_parity").load() end })
end
