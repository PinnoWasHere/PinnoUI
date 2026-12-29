local M = require("preview_isolation")

-- The Minimap preview touches nothing live (preview_isolation.lua).

M.page({ "minimap", "General", function() return require("minimap_parity").load() end })
