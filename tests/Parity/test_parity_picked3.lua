local U = require("unit_parity")

-- The Player page's cast bar with a class picked that is not the player's (D17): the first half of its
-- controls, against a live player of that class. The rest is test_parity_picked6.lua.

T.test("parity: a picked class, WARRIOR, Cast bar, first half", function()
    local w = U.pickedSweep({ class = "WARRIOR", tab = "Cast bar", part = { 1, 2 } })
    T.truthy(w.count > 12, "it swept something")
    U.clean(w, "WARRIOR, Cast bar, first half")
end)
