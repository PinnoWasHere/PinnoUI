local U = require("unit_parity")
local P = require("parity")

-- The preview column's class input: each class picked on another class's page, against a live player of it (D17).

T.test("parity: a picked class draws what a player of that class sees", function()
    for class, d in pairs(U.picked()) do T.eq(#d, 0, class .. ":\n" .. P.Text(d, 12)) end
end)

T.test("parity: a picked class draws that class's accent", function()
    for _, accent in ipairs({ "classGradient", "class", "gradient" }) do
        for class, d in pairs(U.picked(accent)) do T.eq(#d, 0, accent .. ", " .. class .. ":\n" .. P.Text(d, 12)) end
    end
end)
