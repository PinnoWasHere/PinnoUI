local sweep = require("escape_sweep")

sweep("general", 12)
sweep("actionbars", 3)
sweep("meters", 70)
sweep("meters", 20, 4, 4, "the personal readout", function(ns) ns.Meter.Set("main", "headerStyle", "readout") end)
sweep("threat", 45)
