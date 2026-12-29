local M = require("unit_isolation")

-- The Party and Portraits previews touch nothing live (unit_isolation.lua).

local function icons(w)
    w:key("buff.count", 3)
    w:key("debuff.count", 2)
end

M.page({ "party", "General", M.group(), icons })
M.page({ "portraits", "General", M.unit() })
M.page({ "portraits", "Player", M.unit() })
