local M = require("preview_isolation")

-- The Tooltips preview touches nothing live in any of Daylight UI's three looks (preview_isolation.lua).

for _, page in ipairs({
    { "tooltips", "Style and place", function() return require("tooltips_parity").load("rich") end, "rich" },
    { "tooltips", "Style and place", function() return require("tooltips_parity").load("simple") end, "simple" },
    { "tooltips", "Style and place", function() return require("tooltips_parity").load("verysimple") end, "very simple" },
}) do M.page(page) end
