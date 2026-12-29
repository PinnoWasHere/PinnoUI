local G = require("group_parity")

-- Sizes and switches the comic look ships off, so their opacities have something to fade. opacity_groups.lua opens its
-- world with G.load, which has them while this file's test runs.
local LIT = { ["name.shadow"] = true, ["percent.shadow"] = true, ["keyline.size"] = 1.25 }

local test, load = T.test, G.load
T.test = function(name, fn)
    test(name, function()
        G.load = function(o)
            local before = o.before
            o.before = function(w)
                before(w)
                for k, v in pairs(LIT) do w:key(k, v) end
            end
            return load(o)
        end
        local ok, why = pcall(fn)
        G.load = load
        if not ok then error(why, 0) end
    end)
end
require("opacity_groups")("raid")
T.test = test
