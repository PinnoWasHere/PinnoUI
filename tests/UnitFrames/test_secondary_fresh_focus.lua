local F = require("secondary_fresh")

T.test("secondary fresh: each pick on the focus's health, rail and cast pages draws whole at once", function()
    T.truthy(F.sweep("focus", { Health = true, Rail = true, ["Cast bar"] = true }) > 90)
end)
