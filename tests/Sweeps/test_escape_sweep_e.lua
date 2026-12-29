local sweep = require("escape_sweep")

sweep("chat", 50)
sweep("chat", 50, nil, nil, "the header band look", function(ns) ns.ChatPanel.Set("look", "tonal") end)
sweep("xp", 40)
sweep("plates", 70)
sweep("minimap", 24)
sweep("buffs", 13)
