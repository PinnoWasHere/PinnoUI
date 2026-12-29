local G = require("rail_grid")
require("former_look").Use()

-- The rule over the offset grid (rail_grid.lua) for the Target's rank rail at UI scale 0.5333.

T.test("rail grid: the Target's rank rail at UI scale 0.5333, every offset and look: whole, the body in front", function()
    T.eq(table.concat(G.target("rank.", 0.5333), "\n"), "")
end)
