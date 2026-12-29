local U = require("unit_parity")

-- The Player page's cast bar on its own with a class picked that is not the player's (D17): every control, and the settings
-- of Daylight UI's own they read, against a live player of that class.

T.test("parity: a picked class, PRIEST, Cast bar, castAlone", function()
    local w = U.pickedSweep({ class = "PRIEST", tab = "Cast bar", setup = U.SETUPS.castAlone, rested = true, daylight = true })
    T.truthy(w.count > 12, "it swept something")
    U.clean(w, "PRIEST, Cast bar, castAlone")
end)
