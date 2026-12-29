local stub = require("stub")
local D = require("lag_drag")

-- The live sweep (D15): party, every other slider from the second.

-- Another page's preview made ahead while the window idles is no change of the slider's.
local test, load = T.test, stub.LoadPlugin
T.test = function(name, fn)
    test(name, function()
        stub.LoadPlugin = function(...)
            local DUI, ns = load(...)
            ns.Workspace.StepAhead = function() return false end
            return DUI, ns
        end
        local ok, why = pcall(fn)
        stub.LoadPlugin = load
        if not ok then error(why, 0) end
    end)
end
D.live({ { "party", part = { 2, 2 } } })
T.test = test
