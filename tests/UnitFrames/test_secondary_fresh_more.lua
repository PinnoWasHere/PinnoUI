local F = require("secondary_fresh")

T.test("secondary fresh: each pick on the target of target's page draws whole at once", function()
    T.truthy(F.sweep("targettarget") > 90)
end)

T.test("secondary fresh: each pick on the pet's page draws whole at once", function()
    T.truthy(F.sweep("pet") > 90)
end)
