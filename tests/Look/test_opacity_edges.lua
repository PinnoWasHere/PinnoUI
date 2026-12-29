local stub = require("stub")

-- Thin lines where housings touch: at every size and scale no line is lost, none is doubled and each keeps its thickness and
-- its full opacity (docs/tasks/opacity-full.yaml). Shapes come from the code that lays each pair out.

local SCALES = { 1, 1.2, 0.64, 0.5333, 0.875, 1.40625 }
local SIZES = {}
for q = 1, 12 do SIZES[q] = q / 4 end

local function NS()
    local _, ns = stub.LoadPlugin({ module = true })
    return ns
end

-- What strokes cover on each row of column x (or each column of row y): rects from Construct moved dx, dy, at opacity 1.
local function rowsOf(into, ring, x, dy)
    for _, r in ipairs(ring) do
        if r.x <= x and x < r.x + r.w then
            for y = r.y, r.y + r.h - 1 do into[y + dy] = math.max(into[y + dy] or 0, r.a) end
        end
    end
    return into
end

local function columnsOf(into, ring, y, dx)
    for _, r in ipairs(ring) do
        if r.y <= y and y < r.y + r.h then
            for x = r.x, r.x + r.w - 1 do into[x + dx] = math.max(into[x + dx] or 0, r.a) end
        end
    end
    return into
end

-- Around edge at in rows: one line as thick as the thicker of two, its strongest row whole from 1 px on.
local function oneLine(rows, at, thick, what)
    local top, sum = 0, 0
    for y, a in pairs(rows) do
        if math.abs(y + 0.5 - at) <= thick + 1.5 then top, sum = math.max(top, a), sum + a end
    end
    if math.abs(top - math.min(1, thick)) > 1e-6 or math.abs(sum - thick) > 1e-6 then
        error(("%s: strongest row %.3f, %.3f px in all, set %.3f px"):format(what, top, sum, thick), 0)
    end
end

-- Every pair of sizes (the second the same, one step off, or 1.25) at every scale.
local function pairsOf(fn)
    for _, k in ipairs(SCALES) do
        for i, a in ipairs(SIZES) do
            for _, b in ipairs({ a, SIZES[i % 12 + 1], 1.25 }) do fn(k, a * k, b * k, ("%s and %s px at %s"):format(a, b, k)) end
        end
    end
end

T.test("edges: a rail flush on its body shares one line with it, and a tab strip with its window", function()
    local C = NS().Construct
    pairsOf(function(k, a, b, what)
        local cut = 9 * k
        local rail = C.BorderRing(80, 16, 5 * k, a, true)
        oneLine(rowsOf(rowsOf({}, rail, 40, -16), C.BorderRing(220, 26, cut, b), 40, 0), 0, math.max(a, b), "rail and body, " .. what)
        local g = C.RailWindow({ tab = 18 * k, gap = 0, pad = 6 * k, window = { x = 0, y = 0, w = 252, h = 128 } })
        oneLine(rowsOf(rowsOf({}, C.BorderRing(g.rail.w, g.rail.h, 0, a), 100, g.rail.y), C.BorderRing(g.body.w, g.body.h, 0, b), 100, g.body.y),
            g.body.y, math.max(a, b), "tab and window, " .. what)
    end)
end)

T.test("edges: the health body, the power strip and the cast bar share one line where no gap is set", function()
    local ns = NS()
    local C, P = ns.Construct, ns.Player
    pairsOf(function(k, a, b, what)
        for _, arrangement in ipairs({ "row", "stack" }) do
            local st = setmetatable({ arrangement = arrangement, gap = 0, ["cast.gap"] = 0, showPower = true, powerAt = "below", ["cast.on"] = true,
                ["cast.at"] = "below", ["cast.from"] = "frame" }, { __index = P.DEFAULTS })
            local g = P.Geometry(st, k * 1.2)
            local W = g.PW or g.W
            local at = arrangement .. ", " .. what
            oneLine(rowsOf(rowsOf({}, C.BorderRing(g.W, g.H, 10 * k, a), g.W - 20, 0), C.BorderRing(W, g.P, 5 * k, b), W - 20, g.y2), g.y2, math.max(a, b),
                "body and power, " .. at)
            local over = g.row and g.H or g.y2 + g.P
            oneLine(rowsOf(rowsOf({}, C.BorderRing(W, over, 5 * k, a), 30, 0), C.BorderRing(W, 14, 5 * k, b), 30, over), over, math.max(a, b),
                "over the cast bar, " .. at)
        end
    end)
end)

T.test("edges: boxes side by side share one column", function()
    local C = NS().Construct
    pairsOf(function(k, a, b, what)
        oneLine(columnsOf(columnsOf({}, C.BorderRing(25, 11, 0, a), 5, 0), C.BorderRing(60, 11, 5 * k, b, true), 5, 25), 25, math.max(a, b), "level and rail, " .. what)
    end)
end)

T.test("edges: a line inside a border is whole and clear of it", function()
    local C = NS().Construct
    pairsOf(function(k, border, size, what)
        local W, H = 200, math.floor(30 * k + 0.5)
        local rim = C.BorderRing(W, H, 0, border)
        local function clear(rows, thick, name)
            local all = rowsOf({}, rim, 100, 0)
            local top, sum = 0, 0
            for y, a in pairs(rows) do
                top, sum = math.max(top, a), sum + a
                if (all[y] or 0) + a > 1 + 1e-6 then error(("%s, %s: row %d is the border's"):format(name, what, y), 0) end
            end
            if math.abs(top - math.min(1, thick)) > 1e-6 or math.abs(sum - thick) > 1e-6 then
                error(("%s, %s: strongest row %.3f, %.3f px in all, set %.3f px"):format(name, what, top, sum, thick), 0)
            end
        end
        clear(rowsOf({}, C.RailUnderline(0, W, H, { size = size, inset = 3, clear = 0, border = border }), 100, 0), size, "underline")
        for _, inset in ipairs({ 0, 2.5 }) do
            for _, kind in ipairs({ "underline", "spine" }) do
                local line = {}
                for _, it in ipairs(C.MaterialStrokes(W, H, 0, { host = "m", border = { size = border, alpha = 1 },
                    identity = { kind = kind, weight = size, alpha = 1, inset = inset * k } })) do
                    if it.tint.a == "matIdentity" then line[#line + 1] = { x = it.x, y = it.y, w = it.w, h = it.h, a = it.alpha } end
                end
                clear(rowsOf({}, line, 100, 0), size, kind .. " " .. inset .. " in")
            end
        end
    end)
end)

T.test("edges: an identity line keeps its thickness with the border off", function()
    local C = NS().Construct
    for _, weight in ipairs({ 1, 2.5, 6, 8 }) do
        local sum = 0
        for _, it in ipairs(C.MaterialStrokes(368, 30, 10, { host = "m", identity = { kind = "underline", weight = weight, alpha = 1, inset = 2.5 } })) do
            if it.x <= 100 and 100 < it.x + it.w then sum = sum + it.h * it.alpha end
        end
        T.near(sum, weight, 1e-9, weight .. " px")
    end
end)

T.test("edges: the power strip's lit edge is whole and clear of the rim, on or off", function()
    local ns = NS()
    for _, k in ipairs(SCALES) do
        for _, size in ipairs(SIZES) do
            for _, rim in ipairs({ 0, 1, 1.15, 2 }) do
                local o = ns.Player.PowerInset({ powerPiece = { ["inset.on"] = false, ["innerGlow.on"] = false, ["litEdge.on"] = true, ["litEdge.alpha"] = 1,
                    ["litEdge.size"] = size, ["litEdge.source"] = "end" } },
                    { h = 12, w = 100, scale = k, from = { 1, 1, 1 }, to = { 1, 1, 1 }, border = { size = rim, alpha = 1 } })
                local rows = rowsOf({}, ns.Construct.BorderRing(100, 12, 0, rim * k), 50, 0)
                if rim == 0 then rows = {} end
                local top, sum = 0, 0
                local what = ("%s px at %s under a %s px rim"):format(size, k, rim)
                for _, r in ipairs(o.lit.rows) do
                    for y = r.y, r.y + r.h - 1 do
                        top, sum = math.max(top, r.a), sum + r.a
                        T.truthy((rows[y] or 0) + r.a <= 1 + 1e-6, what .. ": row " .. ("%d"):format(y) .. " is the rim's")
                    end
                end
                T.near(sum, size * k, 1e-6, what .. ": its thickness")
                T.near(top, math.min(1, size * k), 1e-6, what .. ": its strongest row")
            end
        end
    end
end)

T.test("edges: the power bridge's light stands on the rim, not under it", function()
    local C = NS().Construct
    for _, rim in ipairs({ 0, 1, 1.25, 2, 3 }) do
        local rows = rim > 0 and rowsOf({}, C.BorderRing(100, 12, 0, rim), 50, 0) or {}
        local sum = 0
        for _, it in ipairs(C.PowerBridge(100, 0, { host = "p", prefix = "p:", size = 3, alpha = 1, lightSize = 1, lightAlpha = 1,
            border = { size = rim, alpha = 1 } })) do
            if it.tint.a == "powerBridgeLight" then
                for y = it.y, it.y + it.h - 1 do
                    sum = sum + it.alpha
                    T.truthy((rows[y] or 0) + it.alpha <= 1 + 1e-6, rim .. " px rim: row " .. y .. " is the rim's")
                end
            end
        end
        T.near(sum, 1, 1e-6, rim .. " px rim: the light whole")
    end
end)
