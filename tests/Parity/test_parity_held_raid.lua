local G = require("group_parity")

T.test("parity: a held Raid slider and its release draw the same", function()
    T.eq(G.held(G.load({ raid = true }), { "General", "Health", "Edges", "Text", "States", "Power", "Prediction", "Auras", "Dispel" }), "")
end)
