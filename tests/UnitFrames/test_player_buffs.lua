local stub = require("stub")
local Client = require("aura_client")
local W = require("player_world")

-- Which buffs stand over the player frame: at most five, the soonest to end first, none without a timer.

local function buff(name, id, left) return { icon = name, spellId = id, id = id, left = left, dur = left, mine = true } end
local MOUNT, STANCE = buff("mount", 1, 0), buff("stance", 2, 0)
local PROC, FOOD, FORTITUDE = buff("proc", 3, 8), buff("food", 4, 900), buff("fortitude", 5, 3600)

local function world()
    local back
    local DUI, ns = W.load({ before = function() back = Client.Install() end })
    return DUI, ns, back
end

local function row(ns, auras)
    Client.Update({ player = { auras = auras, canAssist = true } })
    local out = {}
    for i, btn in ipairs(Client.Placed(ns.PlayerAuras.Set().buff)) do out[i] = rawget(btn, "__aura").icon end
    return table.concat(out, " ")
end

T.test("player buffs: a mount and a stance take no place, in a fight too", function()
    local _, ns, back = world()
    local all = { MOUNT, FORTITUDE, STANCE, FOOD, PROC }
    T.eq(row(ns, all), "proc food fortitude")
    stub.EnterCombat()
    T.eq(row(ns, all), "proc food fortitude", "the client filters in the fight")
    stub.LeaveCombat()
    back()
end)

T.test("player buffs: of more than five, the five that end soonest", function()
    local _, ns, back = world()
    local all = { MOUNT, FORTITUDE, FOOD, PROC, buff("renew", 6, 15), buff("shield", 7, 30), buff("sprint", 8, 12), buff("mark", 9, 1800) }
    T.eq(row(ns, all), "proc sprint renew shield food")
    stub.EnterCombat()
    T.eq(row(ns, all), "proc sprint renew shield food")
    stub.LeaveCombat()
    back()
end)

T.test("player buffs: every buff shows once the timer switch is off, and the Hidden list still holds", function()
    local DUI, ns, back = world()
    ns.Player.Set("auras.buffTimed", false)
    T.eq(row(ns, { MOUNT, PROC }), "mount proc")
    ns.Player.Set("auras.buffTimed", true)
    DUI:Set("UnitFrames", "auraLists.hidden.spells", "4")
    T.eq(row(ns, { MOUNT, FOOD, PROC }), "proc", "a spell hidden in Daylight UI")
    back()
end)

T.test("player buffs: the target's row keeps the buffs without a timer", function()
    local _, ns, back = world()
    T.eq(ns.Player.Tables(ns.Player.UNITS.target).defaults["auras.buffTimed"], false)
    back()
end)
