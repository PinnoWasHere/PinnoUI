local stub = require("stub")
local W = require("target_world")
local mob, load, retarget = W.mob, W.load, W.retarget

-- The combat edge (CombatEdge.lua): the health bar's red print glides out when the unit's fight begins and back in when
-- it ends, and nothing about it appears at once.

local function edge(I)
    for _, p in ipairs(I.Parts()) do if p.Out then return p end end
end

-- How far the drawn print stands from the bar, x and y in the frame's units, and whether it draws.
local function drawn(I)
    local m = I.Frame().health.material
    local p = m.ink.plate
    local _, _, _, x, y = p.box:GetPoint(1)
    return x, y, p.quads[1]:IsShown() and true or false
end

-- One frame of dt seconds for what moves on instance I's frame.
local function tick(I, dt)
    local function run(f)
        if f.__scripts and f.__scripts.OnUpdate then stub.RunOnUpdate(f, dt) end
        for _, child in ipairs({ f:GetChildren() }) do run(child) end
    end
    run(I.Frame().frame)
end

-- Whether each frame of dt moves the edge by no more than its pace, up to the goal.
local function glides(I, goal, time)
    local P, dt, frames = edge(I), 0.02, 0
    while P.Out() ~= goal and frames < 200 do
        local was = P.Out()
        tick(I, dt)
        T.truthy(math.abs(P.Out() - was) <= dt / time + 1e-6, "no jump: " .. was .. " to " .. P.Out())
        frames = frames + 1
    end
    T.eq(P.Out(), goal)
    T.truthy(frames >= math.floor(time / dt), "it took its time: " .. frames .. " frames")
end

T.test("combat edge: the player's glides out with the fight and back in after it", function()
    local _, ns = load({ target = mob() })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local I = ns.Player.Production
    local _, _, shown = drawn(I)
    T.falsy(shown, "none at rest")
    ns.Player.Fighting(true)
    T.eq(edge(I).Out(), 0, "nothing at once")
    glides(I, 1, 0.22)
    local x, y
    x, y, shown = drawn(I)
    T.truthy(shown and x > 0 and y < 0, "out to the right and down")
    ns.Player.Fighting(false)
    T.eq(edge(I).Out(), 1, "nor away at once")
    glides(I, 0, 0.22)
    _, _, shown = drawn(I)
    T.falsy(shown)
end)

T.test("combat edge: the target's follows the target's own fight", function()
    local unit = mob()
    local _, ns = load({ target = unit })
    local I = ns.Player.Target
    ns.Player.Fighting(true)
    tick(I, 1)
    T.eq(edge(I).Out(), 0, "the player's fight is not the target's")
    local was = UnitAffectingCombat
    UnitAffectingCombat = function(u) return u == "target" end
    stub.FireEvent("UNIT_FLAGS", "target")
    glides(I, 1, 0.22)
    UnitAffectingCombat = was
end)

T.test("combat edge: always out, never out, and its own time", function()
    local _, ns = load({ target = mob() })
    local I = ns.Player.Target
    ns.Player.Target.Set("plate.time", 0.5)
    ns.Player.Target.Set("plate.when", "always")
    glides(I, 1, 0.5)
    ns.Player.Target.Set("plate.when", "never")
    glides(I, 0, 0.5)
end)
