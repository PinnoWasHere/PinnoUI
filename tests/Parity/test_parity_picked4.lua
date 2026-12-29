local U = require("unit_parity")

-- The Player page's Auto Shot stop cue with a class picked that is not the player's (D17): every control, and the settings
-- of Daylight UI's own they read, against a live player of that class.

T.test("parity: a picked class, HUNTER, Swing timer, the stop cue", function()
    local w = U.pickedSweep({ class = "HUNTER", tab = "Swing timer", setup = U.SETUPS.cue })
    T.truthy(w.count > 2, "it swept something")
    U.clean(w, "HUNTER, Swing timer, the stop cue")
end)
