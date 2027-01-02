local W = require("profiles_world")

-- PenUltimateUI/Settings/Profiles.lua: a look moves nothing. The rounds are in profiles_frames.lua.

-- A cast ships in one color, which one texture draws; three colors take a texture for each half. A look may bring either, so
-- the round starts from three.
local function threeColors(ns)
    local all = ns.mod.db.instances
    for _, id in ipairs({ "player", "target", "party" }) do
        all[id] = all[id] or {}
        for i = 1, 3 do all[id]["castNormal.color" .. i] = { 0.2 * i, 0.5, 0.9 } end
    end
end

local test, fresh = T.test, W.fresh
T.test = function(name, fn)
    test(name, function()
        W.fresh = function(...)
            local DUI, ns = fresh(...)
            threeColors(ns)
            return DUI, ns
        end
        local ok, why = pcall(fn)
        W.fresh = fresh
        if not ok then error(why, 0) end
    end)
end
require("profiles_frames").round(3, false, true)
T.test = test
