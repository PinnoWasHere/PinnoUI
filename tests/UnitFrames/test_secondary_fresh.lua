local F = require("secondary_fresh")

T.test("secondary fresh: each pick on the focus's body, text and power pages draws whole at once", function()
    local n = F.sweep("focus", { General = true, Predictions = true, Text = true, Power = true, Threat = true })
    T.truthy(n > 90, n .. " picks")
end)
