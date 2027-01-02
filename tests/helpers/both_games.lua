local stub = require("stub")

-- PenUltimate UI with all of Daylight UI, logged in on each game, for the tests that play the same steps on both (test_load_retail,
-- test_fight_retail, test_settings_retail).

local Both = {}

local ALL = { module = true, actionbars = true, buffs = true, skins = true, nameplates = true, tooltip = true, qol = true,
    auctionhouse = true, chat = true, infopanel = true, quests = true, procs = true }

function Both.clean(where)
    T.eq(table.concat(stub.errors, "\n"), "", where)
end

-- retail: the class to play there, nil for Forever.
local function login(retail)
    local opts = { game = not retail and "forever" or nil, retail = retail }
    if retail then opts.before = function() require("retailworld").Resources() end end
    for k, v in pairs(ALL) do opts[k] = v end
    local _, ns = stub.LoadPlugin(opts)
    T.eq(ns.Daylight.Retail() and true or false, retail ~= nil, "the game")
    T.truthy(ns.ready, "PenUltimate UI runs")
    stub.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    stub.RunTimers()
    Both.clean("login")
    return ns
end

-- A test of steps(ns) after a login on Forever, and on retail as one class both games have and one only retail has.
function Both.test(what, steps)
    T.test("both games, Forever: " .. what, function() steps(login()) end)
    for _, class in ipairs({ "WARRIOR", "DEATHKNIGHT" }) do
        T.test("both games, a retail " .. class .. ": " .. what, function() steps(login(class)) end)
    end
end

return Both
