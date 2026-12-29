local stub = require("stub")
local L = require("rail_layered")
local Face = require("rail_face")
local drawn = require("drawn")
require("former_look").Use()

-- The rails' offsets (docs/tasks/rail-layered.yaml): the Player's rail and the Target's name
-- and rank rails each move in x and y by the player's offsets, in logical units, default 0. An
-- offset moves its rail and nothing else; wherever the rail goes, the body's border is whole and
-- in front of it, and the rail's outline is whole. Offsets are never corrected; the Target's two
-- rails overlap where the offsets take them (D14).

local function moved(ns, f, rail, before)
    local now = Face.rect(ns, f, rail)
    local u = Face.unit(ns, f)
    return (now.l - before.l) / u, (now.t - before.t) / u
end

local function px(f, v) return math.floor(v * f.px.k + 0.5) end

-- Each offset alone, from 0: its rail's face moves by the offset in px, everything else on the
-- frame draws as before, and the border and outline stay whole.
local CASES = {
    { "rail.x", 14 }, { "rail.x", -23 }, { "rail.y", 9 }, { "rail.y", -6 }, { "rail.x", -300 }, { "rail.y", 40 },
}

for _, scale in ipairs(L.SCALES) do
    T.test(("rail offsets: the Player's rail moves by its offsets and nothing else moves, at UI scale %s"):format(scale), function()
        local bad = {}
        for _, c in ipairs(CASES) do
            local ns, P, f = L.player("defaults", scale)
            local face, rest = Face.rect(ns, f, f.rail), L.rest(f)
            T.truthy(P.Set(c[1], c[2]), c[1] .. " stored")
            local dx, dy = moved(ns, f, f.rail, face)
            local want = px(f, c[2])
            local what = ("%s = %s at %s"):format(c[1], c[2], scale)
            local got = c[1] == "rail.x" and dx or dy
            local other = c[1] == "rail.x" and dy or dx
            if math.abs(got - want) > 1e-6 or math.abs(other) > 1e-6 then
                bad[#bad + 1] = ("%s: the face moved %.3f, %.3f px, want %d"):format(what, dx, dy, want)
            end
            if L.rest(f) ~= rest then bad[#bad + 1] = what .. ": something besides the rail moved" end
            for _, x in ipairs(L.wholeBorder(ns, f, what)) do bad[#bad + 1] = x end
            for _, x in ipairs(L.wholeRail(ns, f, f.rail, what)) do bad[#bad + 1] = x end
            for _, x in ipairs(L.wholeTag(ns, f, f.rail, what)) do bad[#bad + 1] = x end
            if #stub.errors > 0 then bad[#bad + 1] = what .. ": " .. table.concat(stub.errors, "; ") end
        end
        T.eq(table.concat(bad, "\n"), "")
    end)
end

-- Moved past the body's end the rail draws whole.
T.test("rail offsets: a rail moved off the body's span draws its whole outline", function()
    local ns, P, f = L.player("defaults", 0.64)
    P.Set("rail.x", -400)
    local face, body = Face.rect(ns, f, f.rail), L.rect(f.health)
    T.truthy(face.r < body.l, "the rail off the body's left end")
    T.eq(table.concat(L.wholeRail(ns, f, f.rail, "off the body"), "\n"), "")
    T.eq(table.concat(L.wholeTag(ns, f, f.rail, "off the body"), "\n"), "")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- Moved down over the body, the rail stays in front of it and under its texts, whole.
T.test("rail offsets: a rail moved down over the body stays in front of it, under its texts", function()
    local ns, P, f = L.player("defaults", 0.64)
    P.Set("rail.y", -12)
    local body = L.rect(f.health)
    local face = Face.rect(ns, f, f.rail)
    T.truthy(face.b < body.t - 1e-6, "the face reaches below the top line")
    T.eq(table.concat(L.wholeRail(ns, f, f.rail, "moved down"), "\n"), "")
    T.eq(table.concat(L.wholeTag(ns, f, f.rail, "moved down"), "\n"), "")
    T.eq(table.concat(L.levels(f, f.rail, "moved down"), "\n"), "")
    T.eq(table.concat(L.wholeBorder(ns, f, "moved down"), "\n"), "")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- The Target's three offsets, the same way.
local TCASES = { { "rail.x", -11 }, { "rail.y", 7 }, { "rank.x", -9 }, { "rank.y", 12 }, { "rank.y", -5 } }

for _, scale in ipairs(L.SCALES) do
    T.test(("rail offsets: the Target's name and rank rails move by their offsets and nothing else moves, at UI scale %s"):format(scale), function()
        local bad = {}
        for _, c in ipairs(TCASES) do
            local ns, inst, f = L.target("rareelite", scale)
            local rail = c[1]:find("^rank") and f.rankRail or f.rail
            local still = rail == f.rail and f.rankRail or f.rail
            local face, other, rest = Face.rect(ns, f, rail), Face.rect(ns, f, still), L.rest(f)
            T.truthy(inst.Set(c[1], c[2]), c[1] .. " stored")
            local dx, dy = moved(ns, f, rail, face)
            local want = px(f, c[2])
            local what = ("%s = %s at %s"):format(c[1], c[2], scale)
            local got, across = c[1]:find("x$") and dx or dy, c[1]:find("x$") and dy or dx
            if math.abs(got - want) > 1e-6 or math.abs(across) > 1e-6 then
                bad[#bad + 1] = ("%s: the face moved %.3f, %.3f px, want %d"):format(what, dx, dy, want)
            end
            local ox, oy = moved(ns, f, still, other)
            if math.abs(ox) + math.abs(oy) > 1e-6 then bad[#bad + 1] = what .. ": the other rail moved" end
            if L.rest(f) ~= rest then bad[#bad + 1] = what .. ": something besides the rail moved" end
            for _, x in ipairs(L.wholeBorder(ns, f, what)) do bad[#bad + 1] = x end
            for _, it in ipairs({ f.rail, f.rankRail }) do
                for _, x in ipairs(L.wholeRail(ns, f, it, what)) do bad[#bad + 1] = x end
                for _, x in ipairs(L.wholeTag(ns, f, it, what)) do bad[#bad + 1] = x end
            end
            if #stub.errors > 0 then bad[#bad + 1] = what .. ": " .. table.concat(stub.errors, "; ") end
        end
        T.eq(table.concat(bad, "\n"), "")
    end)
end

T.test("rail offsets: the Target's name rail moves by its offset into the rank rail and overlaps it", function()
    local ns, inst, f = L.target("rareelite", 0.64)
    local u = Face.unit(ns, f)
    local a0 = Face.rect(ns, f, f.rail)
    inst.Set("rail.x", 100)
    local a, b = Face.rect(ns, f, f.rail), Face.rect(ns, f, f.rankRail)
    T.near((a.l - a0.l) / u, px(f, 100), 1e-6, "the name rail's offset stands as set")
    T.truthy(a.r > b.l, "over the rank rail")
    inst.Set("rank.x", -60)
    T.near((Face.rect(ns, f, f.rail).l - a0.l) / u, px(f, 100), 1e-6, "the rank rail moving into it moves nothing else")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == The controls ==

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

local function find(ns, page, label)
    ns.Workspace.Open(page)
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(4)
    win = ns.Workspace.Window()
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and labelOf(c) == label then return c end
        end
    end
end

T.test("rail offsets: each offset control on the Player's and the Target's Appearance pages moves its drawn rail", function()
    local bad = {}
    local ns, P, f = L.player("defaults", 0.64)
    for _, it in ipairs({ { "Rail X", 10, "x" }, { "Rail Y", -4, "y" } }) do
        local c = find(ns, "player", it[1])
        if not c then
            bad[#bad + 1] = "player: no control " .. it[1]
        else
            local face = Face.rect(ns, f, f.rail)
            ns.Controls.Set(c, it[2])
            local dx, dy = moved(ns, f, f.rail, face)
            local got = it[3] == "x" and dx or dy
            if math.abs(got - px(f, it[2])) > 1e-6 then bad[#bad + 1] = ("player %s: moved %.3f px"):format(it[1], got) end
            c.o.reset.run()
            local back = Face.rect(ns, f, f.rail)
            if math.abs(back.l - face.l) + math.abs(back.t - face.t) > 1e-6 then bad[#bad + 1] = "player " .. it[1] .. ": not back on reset" end
        end
    end
    ns.Workspace.Close()
    local tns, inst, tf = L.target("rareelite", 0.64)
    for _, it in ipairs({ { "Name rail X", -7, "x", tf.rail }, { "Name rail Y", 6, "y", tf.rail },
        { "Rank rail X", -5, "x", tf.rankRail }, { "Rank rail Y", 8, "y", tf.rankRail } }) do
        local c = find(tns, "target", it[1])
        if not c then
            bad[#bad + 1] = "target: no control " .. it[1]
        else
            local face = Face.rect(tns, tf, it[4])
            tns.Controls.Set(c, it[2])
            local dx, dy = moved(tns, tf, it[4], face)
            local got = it[3] == "x" and dx or dy
            if math.abs(got - px(tf, it[2])) > 1e-6 then bad[#bad + 1] = ("target %s: moved %.3f px"):format(it[1], got) end
            c.o.reset.run()
        end
    end
    tns.Workspace.Close()
    T.eq(table.concat(bad, "\n"), "")
    T.eq(table.concat(stub.errors, "\n"), "")
end)
