local G = require("group_parity")

T.test("parity: a held Party slider and its release draw the same, Power to Dispel", function()
    T.eq(G.held(G.load({ before = function(w) w:key("showPlayer", true) end }),
        { "Power", "Cast", "Prediction", "Auras", "Dispel" }), "")
end)
