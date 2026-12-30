local stub = require("stub")
local L = require("rail_layered")
local Face = require("rail_face")
local drawn = require("drawn")

-- The layered rails' review cases (docs/tasks/rail-layered.yaml, corrections rounds one and
-- two), each held to the rule of D10 (rail_layered.wholeRail): a rail is one whole housing behind
-- the body at any health, opacity and offset, and the body draws in front of it.

-- Both rules for rail on f: the layers' (rail_layered.wholeRail) and its tag's outline.
local function whole(ns, f, rail, what)
    local out = L.wholeRail(ns, f, rail, what)
    for _, x in ipairs(L.wholeTag(ns, f, rail, what)) do out[#out + 1] = x end
    return out
end

local function add(bad, list) for _, x in ipairs(list) do bad[#bad + 1] = x end end

local function health(unit, pct)
    local u = stub.units[unit]
    u.health, u.pct = math.floor(u.maxHealth * pct / 100 + 0.5), pct
    stub.FireEvent("UNIT_HEALTH", unit)
end

-- A rail partly over the body stands behind it, whole, at every health and in the range dim.

T.test("rail review: the owner's rail moved 1 right at 0.64 stands whole on the body at 100, 55, 12 and 0 percent", function()
    local bad = {}
    local ns, P, f = L.player("owner", 0.64)
    P.Set("rail.x", 1)
    for _, pct in ipairs({ 100, 55, 12, 0 }) do
        health("player", pct)
        local what = ("owner, rail.x 1, %d%%"):format(pct)
        add(bad, whole(ns, f, f.rail, what))
        add(bad, L.levels(f, f.rail, what))
    end
    T.eq(table.concat(bad, "\n"), "")
end)

T.test("rail review: the Target's rail at x -1 and 10 stands whole on the dimmed body", function()
    local bad = {}
    for _, x in ipairs({ -1, 10 }) do
        local ns, inst, f = L.target("rareelite", 0.64)
        inst.Set("rail.x", x)
        f.frame:SetAlpha(0.45)
        local what = ("rail.x %d, range dim"):format(x)
        add(bad, whole(ns, f, f.rail, what))
        add(bad, L.levels(f, f.rail, what))
    end
    T.eq(table.concat(bad, "\n"), "")
end)

-- An outline the body does not cover draws whole.

T.test("rail review: the owner's rail moved wholly below the body draws its whole outline", function()
    local ns, P, f = L.player("owner", 0.64)
    P.Set("rail.y", -65)
    local face, body = Face.rect(ns, f, f.rail), L.rect(f.health)
    T.truthy(face.t < body.b, "the rail below the body")
    T.eq(table.concat(whole(ns, f, f.rail, "owner, rail.y -65"), "\n"), "")
end)

-- The outline whole whatever the border and glow.

T.test("rail review: the outline whole at rail border 3 with the glow off, and at 8 with glow 3", function()
    local bad = {}
    for _, l in ipairs({ { 3, 0, 0 }, { 8, 3, 0 } }) do
        for _, off in ipairs({ { 0, 0 }, { 1, 0 }, { 0, -65 }, { -24, -18 } }) do
            local ns, P, f = L.player("owner", 0.64)
            P.Set("rail.border.size", l[1])
            P.Set("rail.glow.size", l[2])
            P.Set("rail.glow.softness", l[3])
            P.Set("rail.x", off[1])
            P.Set("rail.y", off[2])
            add(bad, whole(ns, f, f.rail, ("border %s glow %s softness %s at %d, %d"):format(l[1], l[2], l[3], off[1], off[2])))
        end
    end
    T.eq(table.concat(bad, "\n"), "")
end)

-- Every health level and opacity at offsets over, across and off the body: the rule holds, and
-- the rail draws the same at every health.

local OFFSETS = { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 6, 0 }, { 10, 0 }, { 0, -12 }, { 0, -65 }, { 100, 18 }, { -24, -18 }, { 64, -40 } }
local OPACITY = { {}, { ["missing.alpha"] = 0.3 }, { ["health.alpha"] = 0.4 }, { ["missing.alpha"] = 0, ["health.alpha"] = 0 },
    { dim = 0.45 } }

local function sweep(make, unit, xk, yk)
    local bad = {}
    for oi, o in ipairs(OPACITY) do
        local ns, set, f = make()
        for key, v in pairs(o) do if key ~= "dim" then set(key, v) end end
        if o.dim then f.frame:SetAlpha(o.dim) end
        for _, off in ipairs(OFFSETS) do
            set(xk, off[1])
            set(yk, off[2])
            health(unit, 100)
            local full = L.picture(f)
            for _, pct in ipairs({ 100, 55, 12, 0 }) do
                health(unit, pct)
                local what = ("%s opacity %d, %d, %d at %d%%"):format(unit, oi, off[1], off[2], pct)
                add(bad, whole(ns, f, f.rail, what))
                local now = L.picture(f)
                if now:gsub("border[^\n]*", "") ~= full:gsub("border[^\n]*", "") then bad[#bad + 1] = what .. ": the rail draws otherwise than at full health" end
            end
        end
    end
    return bad
end

T.test("rail review: the Player's rail at every health and opacity, over, across and off the body", function()
    local bad = sweep(function()
        local ns, P, f = L.player("owner", 0.64)
        return ns, P.Set, f
    end, "player", "rail.x", "rail.y")
    T.eq(table.concat(bad, "\n"), "")
end)

T.test("rail review: the Target's rail at every health and opacity, over, across and off the body", function()
    local bad = sweep(function()
        local ns, inst, f = L.target("rareelite", 0.64)
        return ns, inst.Set, f
    end, "target", "rail.x", "rail.y")
    T.eq(table.concat(bad, "\n"), "")
end)
