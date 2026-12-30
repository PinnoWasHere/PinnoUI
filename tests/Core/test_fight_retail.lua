local stub = require("stub")
local Both = require("both_games")

-- A change to what draws in a fight runs this (COVERS in tools/affected.py).

Both.test("a fight and a boss raise no error", function()
    stub.EnterCombat(); stub.RunTimers()
    stub.SetRestriction("Encounter", true); stub.RunTimers()
    stub.SetRestriction("Encounter", false); stub.RunTimers()
    stub.LeaveCombat(); stub.RunTimers()
    Both.clean("a fight and a boss")
end)
