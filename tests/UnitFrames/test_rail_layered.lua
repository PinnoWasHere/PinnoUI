local stub = require("stub")
local L = require("rail_layered")
local Face = require("rail_face")
local drawn = require("drawn")
require("former_look").Use()

-- The rails stand on the body's top border (D36; docs/tasks/comic-look.yaml): each
-- rail a whole name tag on levels over the border, lifted over the body's top line and standing out
-- past its end (Construct.TAG). The body's border is whole and in front of every rail, the
-- rail's outline is whole, and the picture at the join does not change with health.

-- The px a tag stands over the body's top line and out past its end, its height h px.
local function tagAt(ns, h)
    local TAG = ns.Construct.TAG
    return math.floor(TAG.lift * h + 0.5), math.floor(TAG.out * h + 0.5)
end

-- How far off its lift over the body's top line rail stands, in px.
local function offLift(ns, f, rail)
    local face = Face.rect(ns, f, rail)
    return math.abs((face.b - L.rect(f.health).t) / Face.unit(ns, f) - tagAt(ns, rail.face.h))
end

local function join(bad, list) for _, x in ipairs(list) do bad[#bad + 1] = x end end

-- == The Player ==

for _, prof in ipairs({ "defaults", "owner", "owner, no rail background" }) do
    T.test(("rail layered: the Player on %s: the body's border whole, the rail whole and on it, at three scales and two border sizes")
        :format(prof), function()
        local bad = {}
        for _, scale in ipairs(L.SCALES) do
            for _, size in ipairs(L.SIZES) do
                local ns, P, f = L.player(prof, scale)
                P.Set("border.size", size)
                local what = ("%s at %s, border %s"):format(prof, scale, size)
                T.truthy(f.rail.frame:IsShown(), what .. ": the rail draws")
                join(bad, L.wholeBorder(ns, f, what))
                join(bad, L.wholeRail(ns, f, f.rail, what))
                join(bad, L.levels(f, f.rail, what))

                join(bad, L.wholeTag(ns, f, f.rail, what))
                if (prof ~= "owner, no rail background") ~= drawn.drawn(f.rail.tag.well) then bad[#bad + 1] = what .. ": its paper" end
                local off = offLift(ns, f, f.rail)
                if off > 1e-6 then bad[#bad + 1] = ("%s: %.3f px off its lift"):format(what, off) end
                if #stub.errors > 0 then bad[#bad + 1] = what .. ": " .. table.concat(stub.errors, "; ") end
            end
        end
        T.eq(table.concat(bad, "\n"), "")
    end)
end

-- Every rail border size the settings allow, at three scales: the outline grows outward and the
-- tag stays where it is.
T.test("rail layered: the rail keeps its place and its whole outline at every rail border size", function()
    local bad = {}
    for _, scale in ipairs(L.SCALES) do
        local ns, P, f = L.player("defaults", scale)
        for size = 0, 8, 0.25 do
            P.Set("rail.border.size", size)
            local what = ("scale %s, rail border %s"):format(scale, size)
            if f.railBox.border.size ~= size then bad[#bad + 1] = what .. ": painted at " .. f.railBox.border.size end
            if offLift(ns, f, f.rail) > 1e-6 then bad[#bad + 1] = what .. ": the tag moved" end
            join(bad, L.wholeTag(ns, f, f.rail, what))
        end
    end
    T.eq(table.concat(bad, "\n"), "")
end)

-- == The Target ==

for _, scale in ipairs(L.SCALES) do
    T.test(("rail layered: the Target at every rank at UI scale %s: the body's border whole, both rails whole and on it"):format(scale), function()
        local bad = {}
        for _, c in ipairs(L.RANKS) do
            local ns, inst, f = L.target(c, scale)
            for _, size in ipairs(L.SIZES) do
                inst.Set("border.size", size)
                local what = ("%s at %s, border %s"):format(c, scale, size)
                join(bad, L.wholeBorder(ns, f, what))
                for _, it in ipairs({ { f.rail, "name rail" }, { f.rankRail, "rank rail" } }) do
                    if it[1].frame:IsShown() then
                        join(bad, L.wholeRail(ns, f, it[1], what .. ", " .. it[2]))
                        join(bad, L.levels(f, it[1], what .. ", " .. it[2]))
                        join(bad, L.wholeTag(ns, f, it[1], what .. ", " .. it[2]))
                        if offLift(ns, f, it[1]) > 1e-6 then bad[#bad + 1] = what .. ", " .. it[2] .. ": off its lift" end
                    end
                end
                if (c == "normal") == f.rankRail.frame:IsShown() then bad[#bad + 1] = what .. ": the rank rail's presence" end
            end
            if #stub.errors > 0 then bad[#bad + 1] = c .. ": " .. table.concat(stub.errors, "; ") end
        end
        T.eq(table.concat(bad, "\n"), "")
    end)
end

-- The rank rail's lean is its own setting, and its end follows the body's bevel.
T.test("rail layered: the rank rail keeps its own lean and ends in from the body's bevel at every angle", function()
    local ns, inst, f = L.target("elite", 0.64)
    local k = f.px.k / 1.2
    for _, cut in ipairs({ 0, 10, 18, 25 }) do
        inst.Set("health.cut", cut)
        T.near(Face.cut(f.rankRail), inst.Store()["rail.cut"], 1e-9, "its own lean, the body's at " .. cut)
        local _, out = tagAt(ns, f.rankRail.face.h)
        T.eq(f.rankBox.r, f.px.W - math.floor(cut * k + 0.5) - out, "its end, the body's angle at " .. cut)
        T.eq(table.concat(L.wholeTag(ns, f, f.rankRail, "angle " .. cut), "\n"), "")
    end
end)

-- == The picture at the join does not change with health ==

local function health(unit, pct)
    local u = stub.units[unit]
    local max = u.maxHealth
    u.health, u.pct = math.floor(max * pct / 100 + 0.5), pct
    stub.FireEvent("UNIT_HEALTH", unit)
end

local TRANSLUCENT = { {}, { ["missing.alpha"] = 0.3 }, { ["health.alpha"] = 0.4 }, { ["missing.alpha"] = 0, ["health.alpha"] = 0 } }

local function sets(t)
    local parts = {}
    for k, v in pairs(t) do parts[#parts + 1] = k .. "=" .. tostring(v) end
    table.sort(parts)
    return #parts > 0 and table.concat(parts, " ") or "defaults"
end

T.test("rail layered: the Player's join draws the same at 100, 55 and 12 percent health, opaque and translucent", function()
    local bad = {}
    for _, set in ipairs(TRANSLUCENT) do
        for _, prof in ipairs({ "defaults", "owner, no rail background" }) do
            local ns, P, f = L.player(prof, 0.64)
            for key, v in pairs(set) do P.Set(key, v) end
            health("player", 100)
            local full = L.picture(f)
            for _, pct in ipairs({ 55, 12 }) do
                health("player", pct)
                if L.picture(f) ~= full then bad[#bad + 1] = ("%s, %s: the join at %d%% differs from full health"):format(prof, sets(set), pct) end
                for _, x in ipairs(L.wholeRail(ns, f, f.rail, ("%s, %s at %d%%"):format(prof, sets(set), pct))) do bad[#bad + 1] = x end
            end
        end
    end
    T.eq(table.concat(bad, "\n"), "")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("rail layered: the Target's join draws the same at 100, 55 and 12 percent health, opaque and translucent", function()
    local bad = {}
    for _, set in ipairs(TRANSLUCENT) do
        local ns, inst, f = L.target("rareelite", 0.64)
        for key, v in pairs(set) do inst.Set(key, v) end
        health("target", 100)
        local full = L.picture(f)
        for _, pct in ipairs({ 55, 12 }) do
            health("target", pct)
            if L.picture(f) ~= full then bad[#bad + 1] = ("%s: the join at %d%% differs from full health"):format(sets(set), pct) end
            for _, rail in ipairs({ f.rail, f.rankRail }) do
                for _, x in ipairs(L.wholeRail(ns, f, rail, ("%s at %d%%"):format(sets(set), pct))) do bad[#bad + 1] = x end
            end
        end
    end
    T.eq(table.concat(bad, "\n"), "")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- The rail fades with the body: both stand under the frame, so its fade and range dim reach both.
T.test("rail layered: the rails and the body share the frame, so a fade or a range dim reaches both alike", function()
    local ns, inst, f = L.target("elite", 0.64)
    for _, rail in ipairs({ f.rail, f.rankRail }) do T.eq(stub.Holder(rail.frame), f.frame, "the rail under the frame") end
    T.eq(stub.Holder(f.health), f.frame)
    f.frame:SetAlpha(0.45)
    local well = f.rail.tag.well
    T.near(drawn.alpha(well), 0.45 * well:GetAlpha(), 1e-9, "the rail's well at the frame's alpha")
    T.near(drawn.alpha(f.health.material.well), 0.45 * f.health.material.well:GetAlpha(), 1e-9, "the body's well too")
    T.eq(table.concat(L.wholeRail(ns, f, f.rail, "dimmed"), "\n"), "", "the rail whole at the frame's alpha while dimmed")
    f.frame:SetAlpha(1)
    local _ = inst
end)

-- == A fight ==

T.test("rail layered: in a fight with enforcement on, body, rail and offset changes touch nothing protected", function()
    local ns, P, f = L.player("defaults", 0.64)
    stub.secure = true
    stub.EnterCombat()
    for i, step in ipairs({
        function() P.Set("border.size", 3) end,
        function() P.Set("health.cut", 16) end,
        function() P.Set("rail.height", 25) end,
        function() P.Set("rail.border.size", 6) end,
        function() P.Set("rail.x", -20) end,
        function() P.Set("rail.y", 8) end,
        function() P.Set("w", 250) end,
    }) do
        local ok, err = pcall(step)
        T.truthy(ok, "step " .. i .. ": " .. tostring(err))
    end
    stub.LeaveCombat()
    stub.secure = false
    T.eq(table.concat(L.wholeBorder(ns, f, "after the fight"), "\n"), "")
    T.eq(table.concat(L.wholeRail(ns, f, f.rail, "after the fight"), "\n"), "")
    T.eq(table.concat(L.wholeTag(ns, f, f.rail, "after the fight"), "\n"), "")
    T.eq(table.concat(stub.errors, "\n"), "")
end)
