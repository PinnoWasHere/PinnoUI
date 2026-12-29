-- The player frame's start-up sweeps: each step failing in turn, and Daylight UI's frame switched
-- back on at each point of Apply (test_player_apply.lua, split to keep each file under the
-- runner's CPU budget).

local H = require("pu_harness")

local quiet = setmetatable({ T = setmetatable({ test = function() end }, { __index = rawget(_G, "T") }) },
    { __index = _G })
local A = assert(H.loadTestFile((H.ROOT or "") .. "tests/UnitFrames/test_player_apply.lua", quiet))()
A.registerSteps(T)
