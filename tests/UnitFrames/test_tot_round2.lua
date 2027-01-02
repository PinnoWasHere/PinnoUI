local stub = require("stub")
local TW = require("target_world")
local W = require("tot_world")
local ally = W.ally

-- Codex's second review of the target of target (docs/tasks/p1-tot.yaml corrections.round2): a
-- Daylight UI that rejects a function default for the mover. API.md documents only the table.

local REF = 1.2
local KEY = "plugin.PenUltimateUI.targettarget"
local TARGET = "plugin.PenUltimateUI.target"

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

-- The Target on at Daylight UI's master scale, then the target of target on with
-- me.RegisterMover refusing what reject(default) names.
local function load(master, reject)
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", level = 60,
            guid = "Player-1-0000TEST" }, target = TW.mob(), targettarget = ally() })
        stub.SetScreen(5120, 1440, 0.64)
    end, after = function(DUI) DUI.DB.General().scale = master end })
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    local real = ns.me.RegisterMover
    ns.me.RegisterMover = function(frame, key, label, default, ...)
        if key == "targettarget" and reject(default) then return false end
        return real(frame, key, label, default, ...)
    end
    ns.mod.db.targettarget.enabled = true
    ns.Player.TargetTarget.Apply()
    return DUI, ns
end

local function functions(default) return type(default) == "function" end
local function every() return true end

-- A frame's top left as drawn, in UIParent units.
local function topLeft(frame)
    local _, _, _, x, y = frame:GetPoint(1)
    local r = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return x * r - frame:GetWidth() * r / 2, y * r + frame:GetHeight() * r / 2
end

-- Where the frame is drawn from the Target's top left, in reference px.
local function drawnOffset(ns, master)
    local tx, ty, tw, th = ns.TargetTarget.HostSpot()
    local l, t = topLeft(ns.Player.TargetTarget.Frame().frame)
    return (l - (tx - tw / 2)) * REF / master, ((ty + th / 2) - t) * REF / master
end

T.test("tot round 2: a rejected function default still gives a mover, and Reset draws where it reports", function()
    for _, master in ipairs({ 1, 1.25 }) do
        local DUI, ns = load(master, functions)
        local TT, inst = ns.TargetTarget, ns.Player.TargetTarget
        T.truthy(inst.StoodIn(), master .. ": stood in")

        -- First use: the dock, drawn as reported.

        local x, y = TT.Offset()
        near(x, 380, master .. ": X at first use")
        near(y, 3, master .. ": Y at first use")
        local dx, dy = drawnOffset(ns, master)
        near(dx, x, master .. ": X drawn at first use")
        near(dy, y, master .. ": Y drawn at first use")

        -- Codex's case: moved, the Target moved to (100, -200), Reset position.

        local moved = TT.SetOffset(400, -12)
        DUI.DB.Positions()[TARGET] = { 100, -200 }
        local reset = inst.ResetPart("position")
        x, y = TT.Offset()
        near(x, 380, master .. ": X reported after reset")
        near(y, 3, master .. ": Y reported after reset")
        dx, dy = drawnOffset(ns, master)
        near(dx, x, master .. ": X drawn after reset")
        near(dy, y, master .. ": Y drawn after reset")
        T.truthy(moved and reset, master .. ": moved and reset")
        local e = DUI.Movers.Get(KEY)
        T.truthy(e and type(e.default) == "table", master .. ": registered with a table default")
    end
end)

T.test("tot round 2: with no mover at all the stand-in is given back", function()
    local DUI, ns = load(1, every)
    local inst = ns.Player.TargetTarget
    T.falsy(inst.StoodIn(), "nothing held")
    T.eq(DUI.API.GetSetting("UnitFrames", "targettarget.enabled"), true, "Daylight UI's target of target is back")
    T.falsy(inst.Frame().frame:IsShown(), "PenUltimate UI's frame hidden")
    T.truthy(tostring(inst.Why()):find("mover", 1, true), "the reason names the mover: " .. tostring(inst.Why()))
    T.isnil(DUI.Movers.Get(KEY), "no mover")

    -- A later Apply does not take it either.

    inst.Apply()
    T.falsy(inst.StoodIn(), "nothing held after a second Apply")
end)
