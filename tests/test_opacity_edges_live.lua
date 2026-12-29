local stub = require("stub")
local L = require("line_rows")
local R = require("rail_profiles")
local SW = require("secondary_world")

-- The lines of frames that touch, as the frames draw them (docs/tasks/opacity-full.yaml): one line at full strength on a shared
-- edge, and a line inside a border clear of it. test_opacity_edges.lua sweeps the shapes.

stub.AlphaRule = true
local SCALES = { 1, 0.64, 0.5333 }

-- One line of thick px around row at.
local function one(rows, at, thick, what)
    at = math.floor(at + 0.5)
    local top, sum = L.line(rows, at - 5, at + 4)
    T.near(top, math.min(1, thick), 0.003, what .. ": its strongest row")
    T.near(sum, thick, 0.003, what .. ": all its rows")
end

-- Every printed layer at none, and a power look with none: such a body draws its border as plain strokes, and an ink outline otherwise.
local PLAIN = { ["power.look"] = "E", ["castDots.on"] = false, ["castBurst.on"] = false }
for _, layer in ipairs({ "tone", "fade", "shine", "slant", "keyline", "plate" }) do
    PLAIN[layer .. ".alpha"], PLAIN["power." .. layer .. ".alpha"] = 0, 0
end
local function plain(P)
    for key, v in pairs(PLAIN) do if P.Settings()[key] ~= nil then T.truthy(P.Set(key, v) ~= false, key) end end
end

-- The rows an ink outline's level line covers at column x, nearest row at: its middle and its thickness, in px. An ink
-- line's texture reaches half a soft row past each side.
local function inkLine(ink, x, at)
    local best, middle, thick
    for _, t in ipairs(ink.quads) do
        if t:IsShown() then
            local l, r, y0, y1 = L.edges(t)
            local o, k = t.__vertexOffsets, select(2, GetPhysicalScreenSize()) / 768 * t:GetEffectiveScale()
            local top0, top1 = y0 - o[1][2] * k, y0 - o[3][2] * k
            local low0, low1 = y1 - o[2][2] * k, y1 - o[4][2] * k
            if math.abs(top0 - top1) < 0.01 and math.abs(low0 - low1) < 0.01 and l <= x and x < r then
                local m = (top0 + low0) / 2
                if not best or math.abs(m - at) < best then
                    best, middle, thick = math.abs(m - at), m, (low0 - top0) * t.wide / (t.wide + 2)
                end
            end
        end
    end
    return middle, thick
end

local function join(...)
    local out = {}
    for _, list in ipairs({ ... }) do for _, t in ipairs(list) do out[#out + 1] = t end end
    return out
end

T.test("edges live: the player's body, power strip and cast bar with no gap", function()
    for _, scale in ipairs(SCALES) do
        for _, size in ipairs({ 1, 1.25, 1.5, 2 }) do
            local ns, P, f = R.load({ scale = scale })
            for key, v in pairs({ gap = 0, ["cast.gap"] = 0, ["border.size"] = size, ["border.alpha"] = 1, ["power.border.size"] = size,
                ["power.border.alpha"] = 1, ["castRim.size"] = size, ["castRim.alpha"] = 1, ["identity.kind"] = "none", ["power.litEdge.on"] = false }) do
                T.truthy(P.Set(key, v) ~= false, key)
            end
            plain(P)
            stub.units.player.cast = { name = "Frostbolt", texture = 135846, duration = stub.Duration(1.5), spellID = 116 }
            stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 116)
            stub.RunTimers()
            local body = L.of(f.health.material.view, "border")
            local power = L.of(f.power.material.view, "border")
            local cast = L.of(P.Production.cast.bar.mat.view, "border")
            local k = f.material.scale
            local pl, pr, pt = L.edges(f.power)
            local cl, cr, ct = L.edges(P.Production.cast.bar.frame)
            local what = ("%s px at %s"):format(size, scale)
            one(L.rows(join(body, power), math.floor((pl + pr) / 2)), pt, size * k, "body and power, " .. what)
            one(L.rows(join(body, cast), math.floor((cl + cr) / 2)), ct, size * k, "body and cast, " .. what)
        end
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("edges live: the ink outlines of the player's body, power strip and cast bar lie on each other with no gap", function()
    for _, scale in ipairs(SCALES) do
        local _, P, f = R.load({ scale = scale })
        local size = P.Settings()["border.size"]
        for key, v in pairs({ gap = 0, ["cast.gap"] = 0, ["power.border.size"] = size, ["castRim.size"] = size }) do T.truthy(P.Set(key, v) ~= false, key) end
        stub.units.player.cast = { name = "Frostbolt", texture = 135846, duration = stub.Duration(1.5), spellID = 116 }
        stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 116)
        stub.RunTimers()
        for name, bar in pairs({ power = f.power, cast = P.Production.cast.bar.frame }) do
            local l, r, top = L.edges(bar)
            local x = math.floor((l + r) / 2)
            local m = name == "power" and f.power.material or P.Production.cast.bar.mat
            local under, thick = inkLine(f.health.material.ink.border, x, top)
            local over, other = inkLine(m.ink.border, x, top)
            local what = ("%s at %s"):format(name, scale)

            -- The outside of each outline lies on a whole px, so either line reaches up to 1 px past its size, and its middle half of that.

            T.near(over, under, 1, what .. ": the lines share the edge")
            for _, line in ipairs({ thick, other }) do
                local past = line - size * f.material.scale
                T.truthy(past > -0.01 and past < 1, what .. ": a line of its thickness, " .. line)
            end
            T.truthy(math.abs(over - under) < (thick + other) / 2, what .. ": no gap between them")
        end
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- The rail's bottom stroke lies on its foot, under the body's face, which covers it from the body's top edge down.
T.test("edges live: the focus's rail and its body", function()
    for _, scale in ipairs(SCALES) do
        local _, ns = SW.load({ on = "focus", focus = SW.mob({ name = "Pinno" }), before = function() stub.SetScreen(5120, 1440, scale) end })
        local F = ns.Player.Focus
        local f = F.Frame()
        plain(F)
        for _, size in ipairs({ false, 1, 1.25, 1.5, 2 }) do
            if size then for _, key in ipairs({ "border.size", "rail.border.size" }) do F.Set(key, size) end end
            for _, key in ipairs({ "border.alpha", "rail.border.alpha" }) do F.Set(key, 1) end
            local k = f.material.scale
            local thick = f.material.border.size * k
            T.eq(F.Store()["missing.alpha"], 1, "the body's face is opaque")
            local rl, rr, rt, rb = L.edges(f.rail.frame)
            local x, _, _, top = math.floor((rl + rr) / 2), L.edges(f.health)
            local rows = L.rows(L.of(f.health.material.view, "border"), x)
            for y, a in pairs(L.rows(L.of(f.rail.housing.view, "border"), x)) do
                if y >= rt + 4 and y < math.floor(top + 0.5) then rows[y] = math.max(rows[y] or 0, a) end
            end
            one(rows, top, thick, ("%s px at %s"):format(tostring(size or "shipped"), scale))
        end
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("edges live: a chat window's tabs with no gap, and the picked tab's underline", function()
    local _, ns = stub.LoadPlugin({ module = true, before = function() stub.SetScreen(5120, 1440, 0.64) end })
    ns.Links.SetGlobal("panel.tag", false)      -- a title tag stands in for the underline
    for _, k in ipairs({ 1, 1.2, 0.875 }) do
        for _, size in ipairs({ 1, 1.25, 1.5, 2 }) do
            local w = ns.Panel.RailWindow(UIParent, { labels = { "General", "Guild" }, motionOn = function() return false end })
            local v = ns.Style.WindowRailValues({ ["border.size"] = size, ["border.alpha"] = 1, ["underline.size"] = size, ["underline.alpha"] = 1,
                ["underline.clear"] = 0 }, "MAGE", { tab = 18 })
            v.gap, v.tab = 0, 18
            v.border.size, v.border.alpha, v.underline.size, v.underline.alpha, v.underline.clear = size, 1, size, 1, 0
            ns.Panel.RailPaint(w, { values = v, scale = k, window = { x = 10, y = 20, w = 252, h = 128 } })
            local l, r, _, b = L.edges(w.rail)
            local x = math.floor(l + (r - l) / 4)
            local border = L.rows(join(L.of(w.railHousing.view, "border"), L.of(w.bodyHousing.view, "border")), x)
            local what = ("%s px at %s"):format(size, k)
            one(border, b, size * k, "rail and window, " .. what)
            local line = L.rows(L.of(w.tabs.top, "^line"), x)
            local top, sum = L.line(line, -1e9, 1e9)
            T.near(top, math.min(1, size * k), 0.003, what .. ": the underline's strongest row")
            T.near(sum, size * k, 0.003, what .. ": its thickness")
            for y, a in pairs(line) do T.truthy(a + (border[y] or 0) <= 1.003, what .. ": row " .. y .. " is the border's") end
        end
    end
end)
