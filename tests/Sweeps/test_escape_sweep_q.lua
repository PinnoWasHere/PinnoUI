local sweep = require("escape_sweep")

-- The pages whose module is off since the login, with nothing of it saved (DECISIONS D28).
sweep("xp", 40, nil, nil, "its bar off", nil, "xp.enabled")
sweep("threat", 45, nil, nil, "its window off", nil, "threat.enabled")
sweep("chat", 50, nil, nil, "it off", nil, "chat.enabled")
sweep("meters", 70, nil, nil, "they off", nil, "meter.enabled")
