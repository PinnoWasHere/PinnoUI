-- /puui unlock with PenUltimate UI switched off and its words in chat (docs/tasks/lane-look-unlock.yaml, D33).
local stub = require("stub")
local W = require("unlock_world")
local MINE = W.MINE

local function pui(words) SlashCmdList.PENULTIMATEUI(words) end
local function dui(words) SlashCmdList.DAYLIGHTUI(words) end

T.test("unlock: a module switched off, or PenUltimate UI off, gives Daylight UI's handles back at once", function()
    local DUI, ns = W.Load()
    dui("unlock")
    T.falsy(W.Shown(DUI, "unitframes.pet"))
    ns.Daylight.SetOwn("pet.enabled", false)
    W.Run()
    T.truthy(W.Shown(DUI, "unitframes.pet"), "Daylight UI's pet")
    ns.Daylight.SetOwn("enabled", false)
    W.Run()
    for _, key in ipairs({ "unitframes.player", "unitframes.raid", "unitframes.party", "unitframes.arena", "chat", "infopanel",
        "infopanel.meter", "actionbars.main", "welcome" }) do
        T.truthy(W.Shown(DUI, key), key)
    end
    W.Done(DUI)
end)

T.test("unlock: /puui opens the settings, and words it does not know list the commands and open nothing", function()
    local DUI, ns = W.Load()
    for _, words in ipairs({ "help", ";lakjshdfkjh", "unlok", "test riad" }) do
        local help = W.Printed(ns, function() pui(words) end)
        for _, word in ipairs({ "unlock", "lock", "test", "back" }) do T.truthy(help:find("/puui " .. word, 1, true), words .. ": " .. word) end
        T.falsy(ns.Workspace.IsOpen(), words .. " opens nothing")
    end
    for _, words in ipairs({ "", "  " }) do
        pui(words)
        T.truthy(ns.Workspace.IsOpen())
        ns.Workspace.Close()
    end
    W.Done(DUI)
end)

T.test("unlock: a /puui unlock refused in a fight leaves nothing behind", function()
    local DUI = W.Load()
    stub.EnterCombat()
    pui("unlock")
    T.falsy(DUI.Movers.unlocked, "not in a fight")
    stub.LeaveCombat()
    dui("unlock")
    T.truthy(W.Shown(DUI, "welcome"), "/dui unlock shows every frame")
    T.truthy(W.Shown(DUI, MINE .. "player"))
    W.Done(DUI)
end)
