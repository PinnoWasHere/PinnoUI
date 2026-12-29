local G = require("group_parity")

T.test("parity: a held Party slider and its release draw the same, General to Rail", function()
    T.eq(G.held(G.load({ before = function(w) w:key("showPlayer", true) end }),
        { "General", "Health", "Edges", "States", "Rail" }), "")
end)
