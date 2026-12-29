local stub = require("stub")

-- The Player's swing timer after a reload (docs/tasks/bug-swing-show.yaml): the frame starts
-- from a saved V2 store at the schema before 11, the login events arrive in their order, and
-- the first swing shows the joined housing sized under the row, with no settings write.

local function frames(n, dt)
    for _ = 1, n do
        stub.Advance(dt)
        local list = {}
        for _, f in ipairs(stub.frames) do
            local sc = rawget(f, "__scripts")
            if sc and sc.OnUpdate and f:IsVisible() then list[#list + 1] = f end
        end
        for _, f in ipairs(list) do
            local sc = rawget(f, "__scripts")
            if sc.OnUpdate and f:IsVisible() then stub.RunOnUpdate(f, dt) end
        end
        stub.RunTimersOnce()
    end
end

-- The owner's swing keys of 2026-12-20, saved before Layout schema 11.
local function saved()
    return { schema = 10, architecture = "v2", swingAdopted = true, handColorsAdopted = true,
        ["swing.visibility"] = "swinging", ["swing.cut"] = 4, ["swingMain.thickness"] = 5,
        ["swingOff.thickness"] = 5, ["swingRanged.thickness"] = 5, ["swingLabel.size"] = 9,
        ["swingTime.size"] = 9, ["swingLabel.shadow"] = true, ["swingTime.shadow"] = true }
end

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "WARRIOR", isPlayer = true, health = 620,
            maxHealth = 1000, pct = 62, power = 50, maxPower = 100, powerType = 1, powerToken = "RAGE",
            guid = "Player-1-0000TEST", level = 60 } })
        stub.SetScreen(5120, 1440, 0.64)
        stub.swing.speeds = { 2.6, 0, 0 }
        stub.secure = true
    end })
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.player = saved()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns
end

T.test("swing login: the first swing after a reload shows the housing sized, with no settings write", function()
    local _, ns = load()
    local S = ns.Player.Production.swing
    local I = ns.Player.Production
    T.truthy(S.Taken(), "taken at start")
    stub.FireEvent("PLAYER_ENTERING_WORLD", true, false)
    stub.FireEvent("WEAPON_SLOT_CHANGED")
    stub.FireEvent("UNIT_ATTACK_SPEED", "player")
    frames(60, 0.05)
    T.falsy(S.holder:IsShown(), "hidden at rest (swinging only)")
    local version = I.Version and I.Version()
    stub.EnterCombat()
    stub.FireEvent("PLAYER_ENTER_COMBAT")
    stub.FireEvent("PLAYER_SWING", 2.6, Enum.PlayerSwingType.MainHand)
    frames(30, 0.02)
    T.truthy(S.holder:IsVisible(), "the group shows")
    T.truthy(S.holder:GetHeight() > 1, "the group opened to its rows")
    T.truthy(S.holder:GetWidth() > 1, "the group has its width")
    local o = S.houses and S.houses.melee
    T.truthy(o and o.on and o.frame:IsVisible(), "the housing shows")
    local lane = S.lanes.main
    T.truthy(lane.b.frame:IsVisible(), "the main hand shows")
    T.truthy(lane.joined, "drawn in the joined housing")
    T.truthy(lane.b.frame:GetWidth() > 1 and lane.b.frame:GetHeight() > 1, "the main hand is sized")
    if version then T.eq(I.Version(), version, "no settings write") end
end)
