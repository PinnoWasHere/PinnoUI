local U = require("unit_parity")

-- The Player page's swing timer on its own with a class picked that is not the player's (D17): every control, and the settings
-- of Daylight UI's own they read, against a live player of that class.

T.test("parity: a picked class, WARRIOR, Swing timer, lanes", function()
    local w = U.pickedSweep({ class = "WARRIOR", tab = "Swing timer", setup = U.SETUPS.lanes, rested = true, daylight = true })
    T.truthy(w.count > 12, "it swept something")
    U.clean(w, "WARRIOR, Swing timer, lanes")
end)

T.test("parity: a picked class, DRUID, Swing timer, hands", function()
    local w = U.pickedSweep({ class = "DRUID", tab = "Swing timer", setup = U.SETUPS.hands, rested = true, daylight = true })
    T.truthy(w.count > 12, "it swept something")
    U.clean(w, "DRUID, Swing timer, hands")
end)
