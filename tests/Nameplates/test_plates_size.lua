local stub = require("stub")
local W = require("plates_world")

-- The target's plate and the others each have a size on PenUltimate UI's own page, and a plate whose size a
-- new target changes eases to it (owner ask, 2026-12-28).

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function grow(p)
    for _, g in ipairs({ p:GetAnimationGroups() }) do
        for _, a in ipairs({ g:GetAnimations() }) do
            if a:GetObjectType() == "Scale" then return g, a end
        end
    end
end

-- The stub never ends a group by itself.
local function settle(...)
    for _, p in ipairs({ ... }) do
        local g = grow(p)
        T.truthy(g, "fixture: it eased before")
        g:Stop()
    end
end

local function two(DUI)
    local a, b = W.show("nameplate1", W.mob("First")), W.show("nameplate2", W.mob("Second"))
    DUI:Set("general", "motion", true)
    DUI:Set("Nameplates", "others.scale", 0.85)
    DUI:Set("Nameplates", "target.scale", 1.3)
    W.target("nameplate1")
    stub.Advance(1)
    stub.RunTimers()
    return a, b
end

T.test("size: a new target's plate and the old one's ease between the two sizes", function()
    stub.timeAnimations = true
    local DUI, ns = W.load()
    local a, b = two(DUI)
    stub.units.target = stub.units.nameplate2
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    local ga, aa = grow(a)
    local gb, ab = grow(b)
    T.truthy(ga and ga:IsPlaying() and gb and gb:IsPlaying(), "both ease")
    T.truthy(math.abs(aa.__scaleFrom[1] - 1.3 / 0.85) < 1e-6, "the old target from its large size: " .. aa.__scaleFrom[1])
    T.truthy(math.abs(ab.__scaleFrom[1] - 0.85 / 1.3) < 1e-6, "the new one from its small size: " .. ab.__scaleFrom[1])
    T.eq(ab:GetDuration(), ns.Passage.Seconds())
    stub.timeAnimations = nil
    noErrors()
end)

T.test("size: alike sizes never move on a new target", function()
    stub.timeAnimations = true
    local DUI = W.load()
    local a, b = two(DUI)
    DUI:Set("Nameplates", "target.scale", 0.85)
    stub.Advance(1)
    stub.RunTimers()
    settle(a, b)
    stub.units.target = stub.units.nameplate2
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    for _, p in ipairs({ a, b }) do
        local g = grow(p)
        T.falsy(g and g:IsPlaying())
    end
    stub.timeAnimations = nil
    noErrors()
end)

T.test("size: a plate handed to another unit takes its size at once", function()
    stub.timeAnimations = true
    local DUI = W.load()
    local a = two(DUI)
    settle(a)
    stub.FireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    local p = W.show("nameplate1", W.mob("Third"))
    T.eq(p, a, "fixture: the same frame again")
    local g = grow(p)
    T.falsy(g and g:IsPlaying())
    stub.timeAnimations = nil
    noErrors()
end)
