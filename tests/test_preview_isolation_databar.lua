local M = require("preview_isolation")

-- The Data bar's preview touches nothing live (preview_isolation.lua).

for _, tab in ipairs({ "Bar", "Line and border" }) do
    M.page({ "databar", tab, function() return require("databar_parity").load() end })
end
