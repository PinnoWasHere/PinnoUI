local stub = require("stub")
local Both = require("both_games")

-- A change to the settings runs this (COVERS in tools/affected.py).

Both.test("the settings window opens without an error", function(ns)
    ns.Workspace.Toggle()
    stub.RunTimers()
    Both.clean("the settings window")
end)
