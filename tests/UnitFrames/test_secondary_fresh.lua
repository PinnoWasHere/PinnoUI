local F = require("secondary_fresh")

T.test("secondary fresh: each pick on the focus's body, text and power pages draws whole at once", function()
    T.truthy(F.sweep("focus", { General = true, Predictions = true, Text = true, Power = true, Threat = true }) > 90)
end)
