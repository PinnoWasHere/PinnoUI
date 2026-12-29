local U = require("unit_parity")

-- The Player page's cast bar with a class picked that is not the player's (D17): the second half of its
-- controls, and the settings of Daylight UI's own they read, against a live player of that class.

T.test("parity: a picked class, WARRIOR, Cast bar, second half", function()
    local w = U.pickedSweep({ class = "WARRIOR", tab = "Cast bar", part = { 2, 2 }, daylight = true })
    T.truthy(w.count > 12, "it swept something")
    U.clean(w, "WARRIOR, Cast bar, second half")
end)
