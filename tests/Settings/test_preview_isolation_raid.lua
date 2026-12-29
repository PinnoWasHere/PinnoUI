local M = require("unit_isolation")

-- The Raid preview touches nothing live (unit_isolation.lua).

local function icons(w)
    w:key("buff.count", 3)
    w:key("debuff.count", 2)
end

M.page({ "raid", "General", M.group({ raid = true }), icons })
