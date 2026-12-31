local stub = require("stub")

-- Goes through every page and section of the settings window.
local M = {}

-- Calls each(win, id, label, tab) with every section of every listed page open and drawn.
function M.sweep(ns, each)
    local WS = ns.Workspace
    WS.StepAhead = function() return false end
    for _, id in ipairs(WS.Listed()) do
        WS.Open(id)
        for i, label in ipairs(WS.TabLabels(id)) do
            WS.SelectTab(i)
            stub.RunTimers()
            each(WS.Window(), id, label, WS.Window().pageTab)
        end
    end
end

-- The controls of the open section.
function M.controls(win)
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do if c then out[#out + 1] = c end end
    end
    return out
end

return M
