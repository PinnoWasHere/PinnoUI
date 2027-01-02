local stub = require("stub")
local L = require("rail_layered")
local drawn = require("drawn")
local TW = require("tot_world")
local SW = require("secondary_world")
local CW = require("carriers_world")
require("former_look").Use()

-- The secondary frames' name rail on the body (owner, 2026-12-16: "ToT and Focus have
-- rail clipping as well"; D10's "it should just be layered"). It is a name tag from where the
-- body's top line starts, past the bevel, as the Player's and the Target's (D32), lifted and out
-- past that by Construct.TAG, and the body draws its own border whole over it.

local function tot(scale)
    local _, ns = TW.load({ tot = TW.ally({ class = "DRUID", name = "Pinno" }),
        before = function() stub.SetScreen(5120, 1440, scale) end })
    return ns, ns.Player.TargetTarget
end

local function focus(scale)
    local _, ns = SW.load({ on = "focus", focus = SW.mob({ name = "Pinno" }),
        before = function() stub.SetScreen(5120, 1440, scale) end })
    return ns, ns.Player.Focus
end

local function carrier(scale)
    local _, ns = CW.load({ units = 1, before = function() stub.SetScreen(5120, 1440, scale) end })
    return ns, ns.Player.Arena
end

local FRAMES = { { "target of target", tot }, { "focus", focus }, { "PvP frame", carrier } }
if os.getenv("PENULTIMATEUI_GAME") == "retail" then FRAMES[3] = nil end            -- Daylight UI's arena frames stay on retail

-- Each case: the body's and the rail's border sizes.
local CASES = { { 1.5, 1.25 }, { 3, 1.25 }, { 1.5, 1.5 }, { 3, 3 } }

-- The px a tag h px high stands over the body's top line and out past its end.
local function tagAt(ns, h)
    local TAG = ns.Construct.TAG
    return math.floor(TAG.lift * h + 0.5), math.floor(TAG.out * h + 0.5)
end

-- Faults where the rail meets the body's bevel on f: the rail stands out from the column the
-- body's top line starts at by its share of its height, and lifted over that line by its own.
local function join(ns, f, what)
    local out = {}
    local body = L.pieces(ns, f, f.health.material.view, "^mat:border")
    local mid = math.floor(f.px.W / 2)
    local rows = {}
    for y = -6, 6 do if L.at(body, mid, y) then rows[#rows + 1] = y end end
    if #rows == 0 then return { what .. ": no top line" } end
    local lift, over = tagAt(ns, f.railBox.geo.h)
    local x0 = math.floor(f.railBox.l) + over
    local cut = f.material.cut * f.material.scale
    if cut < 2 then return { what .. ": no bevel" } end
    if math.abs(x0 - cut) > 0.5 then out[#out + 1] = ("%s: the rail starts at %d, the body's top line at %.2f"):format(what, x0, cut) end
    for _, y in ipairs(rows) do
        if not L.at(body, x0, y) then out[#out + 1] = ("%s: a gap under the rail's corner at px %d, %d"):format(what, x0, y) end
    end
    local b, d = L.body(ns, f), drawn.rect(f.rail.frame)
    local left, bottom = (d.l - b.rect.l) / b.u, (d.b - b.rect.t) / b.u
    if math.abs(left - f.railBox.l) > 1e-6 then out[#out + 1] = ("%s: drawn from %.3f, its box from %d"):format(what, left, f.railBox.l) end
    if math.abs(bottom - lift) > 1e-6 then out[#out + 1] = ("%s: drawn %.3f px over the top line, its lift %d"):format(what, bottom, lift) end
    return out
end

T.test("secondary rail layered: the rail stands from where the body's top line starts, whole and on the body", function()
    local bad = {}
    for _, fr in ipairs(FRAMES) do
        for _, scale in ipairs(L.SCALES) do
            for _, c in ipairs(CASES) do
                local ns, inst = fr[2](scale)
                inst.Set("border.size", c[1])
                inst.Set("rail.border.size", c[2])
                local f = inst.Frame()
                local what = ("%s at %s, border %s, rail border %s"):format(fr[1], scale, c[1], c[2])
                for _, s in ipairs(join(ns, f, what)) do bad[#bad + 1] = s end
                for _, s in ipairs(L.wholeBorder(ns, f, what)) do bad[#bad + 1] = s end
                for _, s in ipairs(L.wholeRail(ns, f, f.rail, what)) do bad[#bad + 1] = s end
                for _, s in ipairs(L.wholeTag(ns, f, f.rail, what)) do bad[#bad + 1] = s end
                for _, s in ipairs(L.levels(f, f.rail, what)) do bad[#bad + 1] = s end
            end
        end
    end
    T.eq(table.concat(bad, "\n"), "")
end)

T.test("secondary rail layered: the rail's border size leaves its place over the body's top line", function()
    for _, fr in ipairs(FRAMES) do
        for _, size in ipairs({ 1.25, 3, 8 }) do
            local ns, inst = fr[2](0.64)
            inst.Set("rail.border.size", size)
            local f = inst.Frame()
            local b = L.body(ns, f)
            local d = drawn.rect(f.rail.frame)
            local bottom = (b.rect.t - d.b) / b.u
            local what = ("%s, rail border %s"):format(fr[1], size)
            T.near(-bottom, tagAt(ns, f.railBox.geo.h), 1e-6, what .. ": its lift")
            T.eq(table.concat(L.wholeTag(ns, f, f.rail, what), "\n"), "")
        end
    end
end)

T.test("secondary rail layered: a narrower bevel moves the rail's start with it, and no bevel puts it at the body's end", function()
    for _, fr in ipairs(FRAMES) do
        local ns, inst = fr[2](1)
        inst.Set("health.cut", 4)
        T.eq(table.concat(join(ns, inst.Frame(), fr[1]), "\n"), "")
        inst.Set("health.cut", 0)
        local f = inst.Frame()
        T.eq(f.railBox.l, -select(2, tagAt(ns, f.railBox.geo.h)), fr[1])
    end
end)

T.test("secondary rail layered: the offsets move the rail alone and keep it whole", function()
    for _, fr in ipairs(FRAMES) do
        local ns, inst = fr[2](0.64)
        local f = inst.Frame()
        local b = L.body(ns, f)
        local at0 = drawn.rect(f.rail.frame)
        local rest = L.rest(f)
        inst.Set("rail.x", 10)
        inst.Set("rail.y", 6)
        local k = f.px.k
        local at = drawn.rect(f.rail.frame)
        local dx, dy = (at.l - at0.l) / b.u, (at.t - at0.t) / b.u
        T.truthy(math.abs(dx - math.floor(10 * k + 0.5)) < 1e-6, fr[1] .. ": moved right " .. dx)
        T.truthy(math.abs(dy - math.floor(6 * k + 0.5)) < 1e-6, fr[1] .. ": moved up " .. dy)
        T.eq(L.rest(f), rest, fr[1] .. ": nothing else moved")
        T.eq(table.concat(L.wholeRail(ns, f, f.rail, fr[1]), "\n"), "")
        T.eq(table.concat(L.wholeTag(ns, f, f.rail, fr[1]), "\n"), "")
        T.eq(table.concat(L.levels(f, f.rail, fr[1]), "\n"), "")
    end
end)

T.test("secondary rail layered: the pet (042-A C) has no rail", function()
    local _, ns = SW.load({ on = "pet", pet = SW.beast() })
    local f = ns.Player.Pet.Frame()
    T.falsy(f.rail.frame:IsShown(), "no rail on the pet")
    T.isnil(f.railBox, "no rail box")
end)
