local stub = require("stub")
local W = require("target_world")

-- The target of target's test world (docs/tasks/p1-tot.yaml): the Target's world with a unit
-- on "targettarget". o.on turns targettarget.enabled on and applies it (default on); o.target
-- turns the Target on too; o.tot is the target's target (nil: none); o.rail turns the name rail on,
-- which ships off.

local function load(o)
    o = o or {}
    local DUI, ns = W.load({ on = o.target == true, target = o.mob or W.mob(), before = function()
        stub.units.targettarget = o.tot
        if o.before then o.before() end
    end })
    if o.rail then ns.Layout.Store("targettarget")["rail.on"] = true end
    if o.on ~= false then
        ns.mod.db.targettarget.enabled = true
        ns.Player.TargetTarget.Apply()
    end
    return DUI, ns
end

-- The target's target is someone else now: the game's UNIT_TARGET on "target" and its unit watch.
local function retarget(unit)
    stub.units.targettarget = unit
    stub.FireEvent("UNIT_TARGET", "target")
    stub.UnitWatch()
end

-- Runs the poll's driver for n reads.
local function poll(ns, n)
    local f = ns.Player.TargetTarget.Frame()
    for _ = 1, n or 1 do stub.RunOnUpdate(f.pollDriver, 0.1) end
end

return { load = load, retarget = retarget, poll = poll, mob = W.mob, ally = W.ally, setting = W.setting }
