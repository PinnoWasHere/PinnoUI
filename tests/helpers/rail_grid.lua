-- The offset grid for the layered rails (docs/tasks/rail-layered.yaml), shared by the
-- test_rail_layered_grid_*.lua files: each rail moved over a grid of x and y offsets that
-- crosses every edge of the body and its bevel, at rail border sizes 1.5, 3 and 8, the glow off
-- (size 0) and on (size 3), softness 0, and the defaults' glow. At each place the rail is whole
-- (rail_layered.wholeRail) and under the body's bars (rail_layered.levels), and the body's
-- border is whole. require("rail_grid") returns the runner.

local stub = require("stub")
local L = require("rail_layered")

local M = {}

-- Logical offsets, x right and y up. The x run crosses the Target's bevel near the rank rail and
-- the body's right end near the Player's rail; the y run takes a rail from over the body's top,
-- through it and below it.
M.X = { -100, -64, -24, -10, -6, -1, 0, 1, 2, 6, 10, 24, 64, 100 }
M.Y = { -100, -65, -40, -26, -18, -10, -2, -1, 0, 1, 2, 18, 40, 100 }

-- The Player's rail moved past the body's left end, across its bevel.
M.PLAYER_X = { -300, -260, -250, -240, -230 }

-- The rail's looks: border size, glow size and softness (nil keeps the defaults').
M.LOOKS = { { 1.5 }, { 1.5, 0, 0 }, { 3, 0, 0 }, { 8, 0, 0 }, { 1.5, 3, 0 }, { 3, 3, 0 }, { 8, 3, 0 } }

local function look(set, l)
    set("rail.border.size", l[1])
    if l[2] then
        set("rail.glow.size", l[2])
        set("rail.glow.softness", l[3])
    end
end

local function add(bad, list) for _, x in ipairs(list) do bad[#bad + 1] = x end end

-- The faults over the grid for the Player at UI scale.
function M.player(scale)
    local bad = {}
    for _, l in ipairs(M.LOOKS) do
        local ns, P, f = L.player("defaults", scale)
        look(P.Set, l)
        local function at(x, y)
            P.Set("rail.x", x)
            P.Set("rail.y", y)
            local what = ("player at %s, border %s, glow %s/%s, x %d y %d"):format(scale, l[1], tostring(l[2]), tostring(l[3]), x, y)
            add(bad, L.wholeRail(ns, f, f.rail, what))
            add(bad, L.levels(f, f.rail, what))
        end
        for _, x in ipairs(M.X) do for _, y in ipairs(M.Y) do at(x, y) end end
        for _, x in ipairs(M.PLAYER_X) do for _, y in ipairs({ 0, -10, -26 }) do at(x, y) end end
        add(bad, L.wholeBorder(ns, f, "player at " .. scale))
        if #stub.errors > 0 then bad[#bad + 1] = table.concat(stub.errors, "; ") end
    end
    return bad
end

-- The faults over the grid for the Target's rail moved by prefix ("rail." or "rank.") on a Rare
-- Elite at UI scale: the moved rail read at each place, and the name rail too where the rank
-- rail's move made it give way to keep the gap.
function M.target(prefix, scale)
    local bad = {}
    for _, l in ipairs(M.LOOKS) do
        local ns, inst, f = L.target("rareelite", scale)
        look(inst.Set, l)
        local still = f.railBox.l
        for _, x in ipairs(M.X) do
            for _, y in ipairs(M.Y) do
                inst.Set(prefix .. "x", x)
                inst.Set(prefix .. "y", y)
                local what = ("%s at %s, border %s, glow %s/%s, x %d y %d"):format(prefix, scale, l[1], tostring(l[2]),
                    tostring(l[3]), x, y)
                add(bad, L.levels(f, prefix == "rail." and f.rail or f.rankRail, what))
                if prefix == "rail." then
                    add(bad, L.wholeRail(ns, f, f.rail, what .. ", name rail"))
                else
                    add(bad, L.wholeRail(ns, f, f.rankRail, what .. ", rank rail"))
                    if f.railBox.l ~= still then add(bad, L.wholeRail(ns, f, f.rail, what .. ", name rail given way")) end
                end
            end
        end

        -- The name rail moving leaves the rank rail where it stands.

        if prefix == "rail." then add(bad, L.wholeRail(ns, f, f.rankRail, prefix .. " at " .. scale .. ", rank rail")) end
        add(bad, L.wholeBorder(ns, f, prefix .. " at " .. scale))
        if #stub.errors > 0 then bad[#bad + 1] = table.concat(stub.errors, "; ") end
    end
    return bad
end

return M
