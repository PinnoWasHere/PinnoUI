local M = require("preview_isolation")

-- The Totems page's preview touches nothing live (preview_isolation.lua). Its three sections share one draw.

M.page({ "totems", "Look", function() return require("totems_parity").load() end })
