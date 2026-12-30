local stub = require("stub")
local W = require("player_world")

-- How status icons come and go (Moves.Icon, Study 085): they pop when the game's word on them changes, and only fade for a setting or
-- another unit.

local function world(o)
    stub.timeAnimations = true
    local DUI, ns = W.load(o)
    DUI:Set("general", "motion", true)
    stub.RunTimers()
    local s = ns.Player.Frame().status
    for i, key in ipairs({ "leader", "rest", "pvp", "combat" }) do s.icons[key].__center = { 100 + 40 * i, 300 } end
    return ns, s, DUI
end

local function ended(ns) return #ns.Ending.Playing() end

T.test("status icons: the combat mark pops in with a fight and ends with it", function()
    local ns, s = world()
    stub.EnterCombat()
    T.truthy(s.icons.combat:IsShown(), "it shows")
    T.eq(ended(ns), 0)
    stub.LeaveCombat()
    T.eq(ended(ns), 1, "the shared ending plays")
    T.falsy(s.icons.combat:IsShown(), "in its place, at once")
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("status icons: a setting fades one", function()
    local ns, s = world({ unit = { leader = true } })
    T.truthy(s.icons.leader:IsShown())
    T.truthy(ns.Player.Set("showLeader", false))
    T.eq(ended(ns), 0, "no ending")
    T.falsy(ns.Passage.Shown(s.icons.leader), "on its way out")
end)

T.test("status icons: motion off changes them at once", function()
    local ns, s, DUI = world()
    DUI:Set("general", "motion", false)
    stub.EnterCombat()
    stub.LeaveCombat()
    T.eq(ended(ns), 0)
    T.falsy(s.icons.combat:IsShown())
end)
