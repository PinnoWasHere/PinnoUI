local stub = require("stub")

-- The junction pipeline: Resolve, Relate, Degrade, the four styles, Compose and
-- Render.Execute. Cases S1-S10 and N1-N21 are the test baseline of
-- docs/specs/junction-architecture.md. Rects are { l, t, r, b } in whole pixels, y down.

local ns
local function NS()
    if not ns then
        local _
        _, ns = stub.LoadPlugin({ module = true })
    end
    return ns
end

local STYLES = { "continuation", "seam", "negative", "standalone" }

local function R(l, t, r, b) return { l = l, t = t, r = r, b = b } end

local function C(id, role, rect, extra)
    local c = { id = id, role = role, rect = rect, reserve = 3 }
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

-- F1: the player's health, power and cast stacked, gap 4 between each.
local function F1()
    return {
        C("player.health", "health", R(0, 0, 200, 24)),
        C("player.power", "power", R(0, 28, 200, 36)),
        C("player.cast", "cast", R(0, 40, 200, 52)),
    }
end

local function run(components, opts)
    opts = opts or {}
    local p = { components = components, config = opts.config, space = opts.space, style = opts.style, art = opts.art,
                collective = opts.collective }
    return NS().Compose.Run(p, opts.prev)
end

local function contactOf(res, a, b)
    for _, c in ipairs(res.related.contacts) do
        if (c.a == a and c.b == b) or (c.a == b and c.b == a) then return c end
    end
end

local function rejectionOf(res, a, b)
    for _, r in ipairs(res.related.rejections) do
        if (r.a == a and r.b == b) or (r.a == b and r.b == a) then return r end
    end
end

local function itemRect(it) return R(it.x, it.y, it.x + it.w, it.y + it.h) end

local function hit(a, b) return a.l < b.r and b.l < a.r and a.t < b.b and b.t < a.b end

local function opaque(it) return (it.alpha or 1) >= 1 and (it.blend == nil or it.blend == "BLEND") end

local function itemsWith(list, pattern)
    local out = {}
    for _, it in ipairs(list) do
        if it.key:find(pattern) then out[#out + 1] = it end
    end
    return out
end

-- Every item clear of every body (inset items may sit on their own host), every
-- exclusion, and every other opaque item.
local function checkInvariants(res, comps, exclude, what)
    local bodies = {}
    for _, c in ipairs(comps) do
        if c.rect and c.visible ~= false then bodies[#bodies + 1] = c end
    end
    for i, it in ipairs(res.list) do
        local r = itemRect(it)
        T.truthy(it.w > 0 and it.h > 0, what .. ": item has size " .. it.key)
        for _, c in ipairs(bodies) do
            if not (it.role == "inset" and it.host == c.id) then
                T.falsy(hit(r, c.rect), what .. ": " .. it.key .. " overlaps body " .. c.id)
            end
        end
        for _, e in ipairs(exclude or {}) do
            T.falsy(hit(r, e), what .. ": " .. it.key .. " overlaps exclusion " .. tostring(e.kind))
        end
        if opaque(it) then
            for j = i + 1, #res.list do
                local o = res.list[j]
                if opaque(o) then
                    T.falsy(hit(r, itemRect(o)), what .. ": opaque " .. it.key .. " overlaps " .. o.key)
                end
            end
        end
    end
end

local function keysOf(list)
    local out = {}
    for _, it in ipairs(list) do out[#out + 1] = it.key end
    table.sort(out)
    return table.concat(out, "\n")
end

-- == Rect and interval helpers ==

T.test("junction: rect helpers overlap half-open and cut along the long axis", function()
    local J = NS().Junction
    T.truthy(J.Overlaps(R(0, 0, 10, 10), R(9, 9, 20, 20)), "one pixel shared")
    T.falsy(J.Overlaps(R(0, 0, 10, 10), R(10, 0, 20, 10)), "touching edges do not overlap")
    local pieces = J.CutRect(R(0, 0, 100, 2), { { R(20, -5, 30, 5), R(90, 1, 120, 9) } })
    T.eq(#pieces, 2, "two pieces left")
    T.deq(pieces[1], R(0, 0, 20, 2))
    T.deq(pieces[2], R(30, 0, 90, 2))
    local tall = J.CutRect(R(0, 0, 2, 50), { { R(-1, 10, 1, 12) } })
    T.deq(tall, { R(0, 0, 2, 10), R(0, 12, 2, 50) }, "a tall rect cuts along y")
    T.deq(J.Subtract({ { 0, 10 } }, 3, 5), { { 0, 3 }, { 5, 10 } })
    T.truthy(J.Readable(R(0, 0, 1, 1)))
    T.falsy(J.Readable(R(0, 0, 0 / 0, 1)), "NaN")
    T.falsy(J.Readable(nil), "nil")
    T.falsy(J.Readable(R(5, 0, 5, 1)), "no width")
end)

-- == Test baseline (Sundown restated) ==

T.test("S1: attached at gap 4, health owns, one boundary treatment on the span", function()
    local comps = { F1()[1], F1()[2] }
    for _, style in ipairs(STYLES) do
        local res = run(comps, { style = style })
        local c = contactOf(res, "player.health", "player.power")
        T.truthy(c, style .. ": a contact")
        T.eq(c.class, "attached", style)
        T.eq(c.owner, "player.health", style .. ": owner by rank")
        T.eq(c.yielder, "player.power", style)
        for _, it in ipairs(itemsWith(res.list, "^player%.health|player%.power:")) do
            T.eq(it.host, "player.health", style .. ": shared art on the owner " .. it.key)
        end
        -- Nothing from either component's own edge treatment sits in the gap over the span.
        local gap = R(0, 24, 200, 28)
        for _, it in ipairs(res.list) do
            if not it.key:find("|", 1, true) and style ~= "standalone" then
                T.falsy(hit(itemRect(it), gap), style .. ": exterior art in the shared gap " .. it.key)
            end
        end
    end
    local seam = run(comps, { style = "seam" })
    T.eq(#itemsWith(seam.list, ":seam:"), 1, "Seam: one border on the span")
end)

T.test("S2: gap equal to the reserve sum is still attached; Seam draws one border", function()
    local comps = { C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(0, 30, 200, 38)) }
    local res = run(comps, { style = "seam" })
    local c = contactOf(res, "player.health", "player.power")
    T.eq(c.gap, 6)
    T.eq(c.class, "attached")
    local seams = itemsWith(res.list, ":seam:")
    T.eq(#seams, 1, "one border by default")
    T.eq(seams[1].w, 200, "across the span")
    T.truthy(seams[1].y >= 24 and seams[1].y + seams[1].h <= 30, "inside the gap")
    local two = run(comps, { style = "seam", art = { borders = 2 } })
    T.eq(#itemsWith(two.list, ":seam:"), 2, "the Lab's double border")
end)

T.test("S3: with fill off no item covers the gap beyond its bridging runs; no fill or housing", function()
    local comps = { F1()[1], F1()[2] }
    local gap = R(0, 24, 200, 28)
    for _, style in ipairs(STYLES) do
        local res = run(comps, { style = style })
        local area = 0
        for _, it in ipairs(res.list) do
            T.falsy(it.role == "fill" or it.role == "housing", style .. ": " .. it.key)
            local r = itemRect(it)
            if hit(r, gap) then
                area = area + (math.min(r.r, gap.r) - math.max(r.l, gap.l)) * (math.min(r.b, gap.b) - math.max(r.t, gap.t))
            end
        end
        -- Standalone draws each face's own treatment; the bound is for the junction styles.
        if style ~= "standalone" then
            T.truthy(area <= 200, style .. ": at most one 1 px run across the gap, got " .. area .. " px")
        end
    end
end)

T.test("S4: apart past both rings is gapped at gap 7; Negative Space draws, others standalone", function()
    local comps = { C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(0, 31, 200, 39)) }
    local res = run(comps, { style = "continuation" })
    local cand
    for _, c in ipairs(res.model.candidates) do
        if c.a == "player.health" and c.b == "player.power" then cand = c end
    end
    T.truthy(cand, "the candidate is recorded")
    T.eq(cand.gap, 7)
    T.eq(contactOf(res, "player.health", "player.power").class, "gapped")
    for _, style in ipairs({ "continuation", "seam" }) do
        local r = run(comps, { style = style })
        T.eq(#itemsWith(r.list, "|"), 0, style .. ": no shared art")
        T.truthy(#itemsWith(r.list, "^player%.health:bottom:") > 0, style .. ": health's bottom draws standalone")
        T.truthy(#itemsWith(r.list, "^player%.power:top:") > 0, style .. ": power's top draws standalone")
    end
    local neg = run(comps, { style = "negative" })
    T.truthy(#itemsWith(neg.list, "^player%.health|player%.power:y:accent:") >= 2, "Negative: complementary accents")
    T.eq(#itemsWith(neg.list, "^player%.health:bottom:"), 0, "Negative: no standalone art on the faces")
end)

T.test("S5: reserve never ranks; health owns whatever the reserves", function()
    local comps = { C("player.health", "health", R(0, 0, 200, 24), { reserve = 1 }),
                    C("player.power", "power", R(0, 28, 200, 36), { reserve = 6 }) }
    T.eq(contactOf(run(comps), "player.health", "player.power").owner, "player.health")
end)

T.test("S6: an opted-out facing edge passes ownership; both out gives standalone", function()
    local comps = { C("player.health", "health", R(0, 0, 200, 24), { edges = { bottom = false } }),
                    C("player.power", "power", R(0, 28, 200, 36)) }
    local res = run(comps)
    local c = contactOf(res, "player.health", "player.power")
    T.eq(c.owner, "player.power", "ownership passed")
    comps[2].edges = { top = false }
    res = run(comps)
    T.isnil(contactOf(res, "player.health", "player.power"), "no contact")
    T.eq(rejectionOf(res, "player.health", "player.power").reason, "opted-out")
end)

T.test("S7: the same rects in any order give an identical draw list and keys", function()
    local excl = { { l = 20, t = -3, r = 60, b = 0, kind = "aura" }, { l = 150, t = 52, r = 170, b = 56, kind = "text" } }
    local a = F1()
    local b = { a[3], a[1], a[2] }
    for _, style in ipairs(STYLES) do
        local r1 = run(copy(a), { style = style, space = { exclude = copy(excl) } })
        local r2 = run(copy(b), { style = style, space = { exclude = { copy(excl[2]), copy(excl[1]) } } })
        T.deq(r2.list, r1.list, style)
        T.eq(keysOf(r2.list), keysOf(r1.list), style .. ": keys")
    end
end)

T.test("S8: at every gap 0-6 no item overlaps a body; with fill on one fill rect covers the gap once", function()
    for gap = 0, 6 do
        local comps = { C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(0, 24 + gap, 200, 32 + gap)) }
        for _, style in ipairs(STYLES) do
            local res = run(comps, { style = style })
            checkInvariants(res, comps, nil, style .. " gap " .. gap)
        end
        for _, style in ipairs({ "continuation", "seam" }) do
            local res = run(comps, { style = style, art = { fill = true } })
            local fills = {}
            for _, it in ipairs(res.list) do
                if it.role == "fill" then fills[#fills + 1] = it end
            end
            if gap == 0 then
                T.eq(#fills, 0, style .. ": nothing to fill at gap 0")
            else
                T.eq(#fills, 1, style .. ": one fill rect at gap " .. gap)
                T.deq(itemRect(fills[1]), R(0, 24, 200, 24 + gap), style .. ": exactly the gap")
            end
        end
    end
end)

T.test("S9: Execute takes the open fields (crop, piece, mirror, region, anim) without failing", function()
    local N = NS()
    local holder = CreateFrame("Frame", nil, UIParent)
    local v = N.Render.NewView(holder, { id = "h" })
    local list = { { key = "h:top:line:1", host = "h", x = 0, y = 0, w = 10, h = 1, role = "line", layer = "ARTWORK",
                     sub = 2, level = 0, crop = { 0, 1 }, mirror = "h", region = "stretch", anim = {}, texcoord = { 0, 1, 0, 1 } } }
    T.noerror(function() N.Render.Execute(v, list, { x = 0, y = 0 }) end)
    T.truthy(v.jk["h:top:line:1"]:IsShown())
end)

T.test("S10: no rect of any role overlaps a body or an exclusion rect", function()
    local comps = F1()
    local excl = { { l = 0, t = -3, r = 80, b = 0, kind = "aura" }, { l = 120, t = 24, r = 140, b = 28, kind = "indicator" },
                   { l = -3, t = 30, r = 0, b = 50, kind = "text" } }
    for _, style in ipairs(STYLES) do
        for _, inset in ipairs({ false, true }) do
            for _, fill in ipairs({ false, true }) do
                local res = run(comps, { style = style, space = { exclude = excl }, art = { inset = inset, fill = fill } })
                checkInvariants(res, comps, excl, style .. (inset and " inset" or "") .. (fill and " fill" or ""))
            end
        end
    end
end)

-- == New cases ==

T.test("N1: a side-by-side pair gives S1 transposed", function()
    local comps = { C("player.health", "health", R(0, 0, 100, 24)), C("player.power", "power", R(104, 0, 112, 24)) }
    local res = run(comps, { style = "seam" })
    local c = contactOf(res, "player.health", "player.power")
    T.eq(c.axis, "x")
    T.eq(c.class, "attached")
    T.eq(c.owner, "player.health")
    local seams = itemsWith(res.list, "^player%.health|player%.power:x:seam:")
    T.eq(#seams, 1)
    T.eq(seams[1].h, 24, "along the shared y span")
    T.eq(seams[1].w, 1)
end)

T.test("N2: offset span ends give one L and one T node", function()
    local comps = { C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(20, 28, 200, 36)) }
    local res = run(comps)
    local c = contactOf(res, "player.health", "player.power")
    local kinds = {}
    for _, n in ipairs(c.nodes) do kinds[#kinds + 1] = n.kind .. n.step end
    T.eq(table.concat(kinds, ","), "T20,L0")
    T.eq(c.nodes[1].turn, "concave")
    T.eq(c.nodes[1].long, "player.health", "health runs on past the step")
    T.eq(c.nodes[2].turn, "convex")
end)

T.test("N3: a concave corner turns inward and touches no body", function()
    local comps = { C("player.health", "health", R(10, 0, 190, 24)), C("player.cast", "cast", R(0, 28, 200, 40)) }
    for _, style in ipairs(STYLES) do
        local res = run(comps, { style = style })
        checkInvariants(res, comps, nil, style)
        local tops = {}
        for _, s in ipairs(res.related.segments) do
            if s.comp == "player.cast" and s.side == "top" and s.class == "exterior" then tops[#tops + 1] = s.u0 .. "-" .. s.u1 end
        end
        T.eq(table.concat(tops, ","), "0-10,190-200", style .. ": exterior runs beside the step")
        T.truthy(#itemsWith(res.list, "^player%.cast:top:") >= 2, style .. ": art on both exterior runs")
    end
end)

T.test("N4: compression keeps every body clear, and shrinking never lowers the level", function()
    for _, size in ipairs({ { 300, 3 }, { 60, 30 }, { 20, 20 } }) do
        local w, h = size[1], size[2]
        local comps = {
            C("player.health", "health", R(0, 0, w, h)),
            C("player.power", "power", R(0, h + 1, w, 2 * h + 1)),
            C("player.cast", "cast", R(0, 2 * h + 2, w, 3 * h + 2)),
        }
        for _, style in ipairs(STYLES) do
            local res = run(comps, { style = style })
            checkInvariants(res, comps, nil, style .. " " .. w .. "x" .. h)
            for key, level in pairs(res.levels) do
                T.truthy(level >= 0 and level <= 7, key)
            end
        end
    end
    -- Smaller fixtures never reach a lower (richer) level on the same edge.
    local function topLevel(w, h)
        local res = run({ C("player.health", "health", R(0, 0, w, h)) }, { style = "standalone" })
        return res.levels["player.health:top:0"]
    end
    T.truthy(topLevel(20, 20) >= topLevel(60, 30), "20x20 is no richer than 60x30")
    T.truthy(topLevel(300, 3) >= topLevel(300, 30), "a 3 px bar is no richer than a 30 px one")
end)

T.test("N4: Degrade is monotonic: shrinking any measure never lowers the level", function()
    local N = NS()
    local params = N.Compose.Defaults().art
    params.ladder = N.Recipes.Junction.ladder
    local seed = 12345
    local function rnd(n)
        seed = (seed * 1103515245 + 12345) % 2147483648
        return seed % n
    end
    local function level(len, short, depth, run_)
        return (N.Junction.Degrade({ u0 = 0, u1 = len }, { rect = R(0, 0, short, short) }, { depth = depth, run = run_ }, params))
    end
    for _ = 1, 500 do
        local g = { rnd(80), 1 + rnd(40), rnd(6), rnd(80) }
        local base = level(g[1], g[2], g[3], g[4])
        for i = 1, 4 do
            local s = { g[1], g[2], g[3], g[4] }
            s[i] = math.max(i == 2 and 1 or 0, s[i] - 1 - rnd(5))
            local shrunk = level(s[1], s[2], s[3], s[4])
            T.truthy(shrunk >= base, ("shrinking measure %d of %d,%d,%d,%d lowered %d to %d"):format(i, g[1], g[2], g[3], g[4], base, shrunk))
        end
    end
    T.eq(level(0, 1, 0, 0), 7, "nothing to draw on is level 7")
    T.eq(level(200, 24, 3, 200), 0, "room for everything is level 0")
end)

T.test("N4: the ladder's rows never rise down the list", function()
    local ladder = NS().Recipes.Junction.ladder
    T.eq(#ladder, 7, "levels 0 to 6; 7 always holds")
    for k = 2, #ladder do
        for _, m in ipairs({ "len", "short", "depth", "run" }) do
            T.truthy(ladder[k][m] <= ladder[k - 1][m], "row " .. k .. " " .. m)
        end
    end
end)

T.test("N5: a hidden member drops out; the neighbor's facing edge turns full exterior", function()
    local comps = { C("player.health", "health", R(0, 0, 200, 24)), C("player.cast", "cast", R(0, 28, 200, 40), { visible = false }) }
    for _, style in ipairs(STYLES) do
        local res = run(comps, { style = style })
        local bottoms = {}
        for _, s in ipairs(res.related.segments) do
            if s.comp == "player.health" and s.side == "bottom" then bottoms[#bottoms + 1] = s.class .. " " .. s.u0 .. "-" .. s.u1 end
        end
        T.eq(table.concat(bottoms, ","), "exterior 0-200", style)
        for _, it in ipairs(res.list) do
            T.falsy(it.key:find("cast", 1, true), style .. ": a key names the hidden cast: " .. it.key)
        end
    end
end)

T.test("N6: regrouping combo points changes relations only, never the inputs", function()
    local comps = {
        C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(0, 28, 200, 36)),
        C("combo", "accessory", R(0, 40, 200, 46)),
        C("target.health", "health", R(300, 0, 500, 24)), C("target.power", "power", R(300, 28, 500, 36)),
    }
    local p1 = { components = comps, config = { groups = { combo = "player" } } }
    local before = copy(p1)
    local r1 = NS().Compose.Run(p1)
    T.deq(p1, before, "Run leaves its inputs alone")
    T.truthy(contactOf(r1, "player.power", "combo"), "combo joins the player stack")
    local p2 = { components = comps, config = { groups = { combo = "target" } } }
    local r2 = NS().Compose.Run(p2)
    T.deq(p1.components, before.components, "the components are untouched")
    T.deq(r2.model, r1.model, "geometry is the same")
    T.isnil(contactOf(r2, "player.power", "combo"), "combo left the player group")
    T.eq(rejectionOf(r2, "player.power", "combo").reason, "group")
end)

T.test("N7: overlap, short pieces and a nil rect each give standalone", function()
    local res = run({ C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(0, 20, 200, 30)) })
    T.eq(rejectionOf(res, "player.health", "player.power").reason, "overlap")
    res = run({ C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(197, 28, 300, 36)) })
    T.eq(rejectionOf(res, "player.health", "player.power").reason, "short-span")
    res = run({ C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", nil, { frame = R(0, 28, 200, 36) }) })
    T.isnil(contactOf(res, "player.health", "player.power"))
    T.eq(rejectionOf(res, "player.health", "player.power").reason, "unreadable")
end)

T.test("N8: Relate's output is identical in every style", function()
    local comps = F1()
    local first
    for _, style in ipairs(STYLES) do
        local res = run(copy(comps), { style = style, art = { fill = true } })
        if first then
            T.deq(res.related, first.related, style)
            T.deq(res.model, first.model, style)
        else
            first = res
        end
    end
end)

local function party(n, hidden, opts)
    opts = opts or {}
    local comps, tiles = {}, {}
    for i = 1, n do
        local id = (opts.prefix or "party") .. i
        local top = (i - 1) * 54
        tiles[#tiles + 1] = { id = id, rect = R(0, top, 120, top + 50), visible = i ~= hidden,
                              members = { id .. ".health", id .. ".power", id .. ".cast" } }
        comps[#comps + 1] = C(id .. ".health", "health", R(0, top, 120, top + 30), { group = id, visible = i ~= hidden })
        comps[#comps + 1] = C(id .. ".power", "power", R(0, top + 31, 120, top + 37), { group = id, visible = i ~= hidden })
        comps[#comps + 1] = C(id .. ".cast", "cast", R(0, top + 38, 120, top + 50), { group = id, visible = i ~= hidden })
    end
    return comps, { id = opts.prefix or "party", tiles = tiles, spacing = 4 }
end

T.test("N9: the collective wraps the visible tiles; slot 3 hidden leaves no orphan", function()
    local comps, coll = party(5, 3)
    local res = run(comps, { collective = coll })
    for _, it in ipairs(res.list) do
        T.falsy(it.key:find("party3", 1, true), "a key names the hidden slot: " .. it.key)
    end
    T.truthy(#itemsWith(res.list, "^party2:bottom:") > 0, "party2's bottom is exterior")
    T.truthy(#itemsWith(res.list, "^party4:top:") > 0, "party4's top is exterior")
    for _, it in ipairs(itemsWith(res.list, "^party%d:")) do T.eq(it.host, "party", "collective art on the collective host") end
    T.truthy(contactOf(res.collective, "party1", "party2"), "tiles 1 and 2 relate at the group spacing")
    checkInvariants(res, comps, nil, "party")
end)

T.test("N9: 40 tiles compose within the time bound", function()
    local comps, coll = party(40, nil, { prefix = "raid" })
    local t0 = os.clock()
    local res = run(comps, { collective = coll })
    local dt = os.clock() - t0
    T.truthy(#res.list > 0, "art drawn")
    T.truthy(dt < 0.5, ("40 tiles took %.3f s"):format(dt))
end)

T.test("N10: opaque rects are disjoint in every style", function()
    local fixtures = {
        F1(),
        { C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(20, 28, 180, 36)), C("player.cast", "cast", R(-10, 36, 210, 48)) },
        { C("player.health", "health", R(0, 0, 100, 24)), C("player.power", "power", R(102, 4, 110, 20)), C("player.cast", "cast", R(0, 26, 110, 30)) },
    }
    for i, comps in ipairs(fixtures) do
        for _, style in ipairs(STYLES) do
            for _, borders in ipairs({ 1, 2 }) do
                local res = run(comps, { style = style, art = { borders = borders, thickness = 2, inset = true } })
                checkInvariants(res, comps, nil, "fixture " .. i .. " " .. style)
            end
        end
    end
end)

T.test("N11: a health, power, cast stack has exactly two contacts", function()
    local res = run(F1())
    T.eq(#res.related.contacts, 2)
    T.truthy(contactOf(res, "player.health", "player.power"))
    T.truthy(contactOf(res, "player.power", "player.cast"))
end)

T.test("N12: no contact through a body: health-cast is obstructed by power", function()
    local res = run(F1())
    T.isnil(contactOf(res, "player.health", "player.cast"))
    T.eq(rejectionOf(res, "player.health", "player.cast").reason, "obstructed")
end)

T.test("N12: a body outside the group still obstructs", function()
    local comps = F1()
    comps[2].group = false
    local res = run(comps, { config = { groups = { ["player.power"] = false } } })
    T.eq(rejectionOf(res, "player.health", "player.cast").reason, "obstructed")
end)

T.test("N13: partial obstruction keeps the side pieces at least minSpan long", function()
    local comps = {
        C("player.health", "health", R(0, 0, 200, 20)),
        C("player.power", "power", R(50, 21, 150, 27)),
        C("player.cast", "cast", R(0, 28, 200, 40)),
    }
    local res = run(comps)
    local c = contactOf(res, "player.health", "player.cast")
    T.truthy(c, "health-cast kept beside the narrow power bar")
    T.deq(c.pieces, { { 0, 50 }, { 150, 200 } })
    T.eq(c.class, "gapped")
    comps[2].rect = R(2, 21, 198, 27)
    res = run(comps)
    T.isnil(contactOf(res, "player.health", "player.cast"), "pieces under minSpan drop")
    T.eq(rejectionOf(res, "player.health", "player.cast").reason, "short-span")
end)

T.test("N14: two stacks side by side: two contacts each and one across", function()
    local comps = {
        C("player.health", "health", R(0, 0, 200, 20)), C("player.power", "power", R(0, 21, 200, 27)),
        C("player.cast", "cast", R(0, 28, 200, 40)),
        C("target.health", "health", R(204, 28, 404, 48)), C("target.power", "power", R(204, 49, 404, 55)),
        C("target.cast", "cast", R(204, 56, 404, 68)),
    }
    local groups = {}
    for _, c in ipairs(comps) do groups[c.id] = "combat" end
    local res = run(comps, { config = { groups = groups } })
    T.eq(#res.related.contacts, 5)
    T.truthy(contactOf(res, "player.health", "player.power"))
    T.truthy(contactOf(res, "player.power", "player.cast"))
    T.truthy(contactOf(res, "target.health", "target.power"))
    T.truthy(contactOf(res, "target.power", "target.cast"))
    local across = contactOf(res, "player.cast", "target.health")
    T.truthy(across, "the facing pair")
    T.eq(across.axis, "x")
    T.eq(across.owner, "target.health", "health outranks cast")
end)

T.test("N15: aligned L corners survive any cornerClear; a near-miss T gives standalone", function()
    local aligned = { C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(0, 28, 200, 36)) }
    T.truthy(contactOf(run(aligned, { config = { cornerClear = 50 } }), "player.health", "player.power"))
    local near = { C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(2, 28, 200, 36)) }
    local res = run(near)
    T.eq(rejectionOf(res, "player.health", "player.power").reason, "corner")
    T.truthy(contactOf(run(near, { config = { cornerClear = 0 } }), "player.health", "player.power"), "0 turns it off")
    local clear = { C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(3, 28, 200, 36)) }
    T.truthy(contactOf(run(clear), "player.health", "player.power"), "a clear T")
end)

-- A view per component, each drawing what the list hosts on it.
local function views(ids)
    local N = NS()
    local out = {}
    for _, id in ipairs(ids) do
        local holder = CreateFrame("Frame", nil, UIParent)
        holder:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
        holder:SetSize(10, 10)
        out[id] = N.Render.NewView(holder, { id = id })
    end
    return out
end

local function execute(vs, list)
    for _, v in pairs(vs) do NS().Render.Execute(v, list, { x = 0, y = 0 }) end
end

T.test("N16: an ownership flip moves the shared key to the new host in one flush", function()
    local comps = { F1()[1], F1()[2] }
    local vs = views({ "player.health", "player.power" })
    local r1 = run(comps, { style = "seam" })
    execute(vs, r1.list)
    local key = itemsWith(r1.list, ":seam:")[1].key
    T.eq(key, "player.health|player.power:y:seam:1", "the key names the pair, not the owner")
    local old = vs["player.health"].jk[key]
    T.truthy(old and old:IsShown(), "drawn on health")
    local r2 = run(comps, { style = "seam", config = { rank = { "power", "health", "cast", "accessory" } } })
    T.eq(contactOf(r2, "player.health", "player.power").owner, "player.power")
    T.eq(itemsWith(r2.list, ":seam:")[1].key, key, "the same key")
    execute(vs, r2.list)
    T.isnil(vs["player.health"].jk[key], "the old host dropped it")
    T.falsy(old:IsShown(), "and hid its texture")
    T.truthy(vs["player.power"].jk[key]:IsShown(), "the new host shows it")
    local pooled = false
    for _, t in ipairs(vs["player.health"].pool) do if t == old then pooled = true end end
    T.truthy(pooled, "the old texture went back to its host's pool")
end)

T.test("N17: an art-only change reruns neither Resolve nor Relate", function()
    local N = NS()
    local J = N.Junction
    local calls = { resolve = 0, relate = 0 }
    local resolve, relate = J.Resolve, J.Relate
    J.Resolve = function(...) calls.resolve = calls.resolve + 1 return resolve(...) end
    J.Relate = function(...) calls.relate = calls.relate + 1 return relate(...) end
    local ok, problem = pcall(function()
        local p = { components = F1(), style = "continuation" }
        local r1 = N.Compose.Run(p)
        T.eq(calls.resolve, 1); T.eq(calls.relate, 1)
        local r2 = N.Compose.Restyle(r1, { style = "seam", art = { fill = true, color = "oklch" }, space = { exclude = { R(0, -3, 50, 0) } } })
        T.eq(calls.resolve, 1, "Restyle: no Resolve"); T.eq(calls.relate, 1, "Restyle: no Relate")
        T.truthy(#itemsWith(r2.list, ":seam:") > 0, "the new style drew")
        T.deq(r2.related, r1.related)
        T.falsy(r2.stats.ran.resolve); T.falsy(r2.stats.ran.relate); T.truthy(r2.stats.ran.style)
        -- Run with the last result skips the stages whose inputs did not change.
        local r3 = N.Compose.Run({ components = F1(), style = "negative", art = { thickness = 2 } }, r2)
        T.eq(calls.resolve, 1, "Run, art only: no Resolve"); T.eq(calls.relate, 1, "Run, art only: no Relate")
        local r4 = N.Compose.Run({ components = F1(), config = { minSpan = 8 } }, r3)
        T.eq(calls.resolve, 1, "a relation change: no Resolve"); T.eq(calls.relate, 2, "but Relate reruns")
        T.truthy(r4.stats.ran.relate)
        local moved = F1()
        moved[3].rect = R(0, 41, 200, 53)
        N.Compose.Run({ components = moved, config = { minSpan = 8 } }, r4)
        T.eq(calls.resolve, 2, "a geometry change reruns Resolve"); T.eq(calls.relate, 3)
    end)
    J.Resolve, J.Relate = resolve, relate
    assert(ok, problem)
end)

T.test("N18: an exclusion over a segment makes art avoid it, degrade or suppress", function()
    local comps = { C("player.health", "health", R(0, 0, 200, 24)) }
    local open = run(comps, { style = "standalone" })
    local aura = { l = -10, t = -10, r = 190, b = 0, kind = "aura" }
    local res = run(comps, { style = "standalone", space = { exclude = { aura } } })
    checkInvariants(res, comps, { aura }, "aura")
    T.truthy(res.levels["player.health:top:0"] > open.levels["player.health:top:0"], "a 10 px free run degrades the edge")
    local all = { l = -10, t = -10, r = 210, b = 0, kind = "aura" }
    res = run(comps, { style = "standalone", space = { exclude = { all } } })
    T.eq(#itemsWith(res.list, "^player%.health:top:"), 0, "a covered edge draws nothing")
    T.eq(res.levels["player.health:top:0"], 7)
    res = run(comps, { style = "standalone", space = { avail = { ["player.health"] = { t = 0 } } } })
    T.eq(#itemsWith(res.list, "^player%.health:top:"), 0, "no free allowance on top draws nothing there")
    T.truthy(#itemsWith(res.list, "^player%.health:bottom:") > 0, "the other edges still draw")
end)

T.test("N19: with the collective on, member outlines stay off the envelope and never meet its art", function()
    local comps, coll = party(3)
    local res = run(comps, { collective = coll })
    local quiet = 0
    for _, s in ipairs(res.related.segments) do
        if s.comp == "party1.health" and s.side == "top" then T.eq(s.class, "quiet") quiet = quiet + 1 end
    end
    T.eq(quiet, 1, "the member's top edge on the envelope is quiet")
    T.eq(#itemsWith(res.list, "^party1%.health:top:"), 0)
    T.eq(#itemsWith(res.list, "^party1%.health:left:"), 0, "left lies on the envelope too")
    checkInvariants(res, comps, nil, "collective and members")
    coll.quietMembers = false
    res = run(comps, { collective = coll })
    for _, s in ipairs(res.related.segments) do
        if s.comp == "party1.health" and s.side == "top" then T.eq(s.class, "exterior", "quietMembers off") end
    end
    checkInvariants(res, comps, nil, "both outlines")
end)

T.test("N20: a nil bar rect falls back to the frame rect; a nil frame rect draws nothing", function()
    local comps = { C("player.health", "health", nil, { frame = R(0, 0, 200, 24) }), C("player.power", "power", R(0, 28, 200, 36)) }
    local res = run(comps)
    local h = res.model.byId["player.health"]
    T.eq(h.ref, "frame")
    T.deq(h.rect, R(0, 0, 200, 24))
    T.truthy(#itemsWith(res.list, "^player%.health:") > 0, "health draws standalone from its frame")
    T.isnil(contactOf(res, "player.health", "player.power"))
    comps[1].frame = nil
    res = run(comps)
    T.isnil(res.model.byId["player.health"], "no safe reference: omitted")
    T.eq(#itemsWith(res.list, "player%.health"), 0, "and draws nothing")
    T.eq(res.omitted[1].id, "player.health")
    T.eq(res.omitted[1].reason, "unreadable")
    comps[1].frame = R(0, 0, 0 / 0, 24)
    T.isnil(run(comps).model.byId["player.health"], "a NaN edge is not readable")
end)

T.test("N21: owner color mode with colorFrom set to the yielder colors from the yielder", function()
    local N = NS()
    stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true } })
    local comps = { F1()[1], F1()[2] }
    local res = run(comps, { style = "seam", art = { color = "owner", colorFrom = "yielder" } })
    T.eq(contactOf(res, "player.health", "player.power").owner, "player.health", "ownership unchanged")
    local seam = itemsWith(res.list, ":seam:")[1]
    T.eq(seam.host, "player.health")
    T.eq(seam.tint.a, "player.power", "tinted from the yielder")
    local r, g, b = N.Style.JunctionColor(seam, res.list)
    local pr, pg, pb = N.Style.Color("accent")
    T.near(r, pr, 1e-9); T.near(g, pg, 1e-9); T.near(b, pb, 1e-9)
    local own = run(comps, { style = "seam", art = { color = "owner" } })
    local seam2 = itemsWith(own.list, ":seam:")[1]
    T.eq(seam2.tint.a, "player.health")
    local cr, cg, cb = N.Style.JunctionColor(seam2, own.list)
    local hr, hg, hb = N.Style.Color("class")
    T.near(cr, hr, 1e-9); T.near(cg, hg, 1e-9); T.near(cb, hb, 1e-9)
end)

-- == Touching (gap 0) ==

-- F1 with every gap closed: the owner's normal layout.
local function F1touching()
    return {
        C("player.health", "health", R(0, 0, 200, 24)),
        C("player.power", "power", R(0, 24, 200, 32)),
        C("player.cast", "cast", R(0, 32, 200, 44)),
    }
end

-- The roles of the items covering pixel x, y, sorted.
local function at(list, x, y)
    local out = {}
    for _, it in ipairs(list) do
        if x >= it.x and x < it.x + it.w and y >= it.y and y < it.y + it.h then out[#out + 1] = it.role end
    end
    table.sort(out)
    return table.concat(out, ",")
end

local function shape(list)
    local out = {}
    for _, it in ipairs(list) do out[#out + 1] = ("%d,%d,%d,%d,%s"):format(it.x, it.y, it.w, it.h, it.role) end
    table.sort(out)
    return table.concat(out, ";")
end

T.test("gap 0: the four styles draw pairwise different lists on the touching F1 stack, none over a body", function()
    local comps = F1touching()
    local seen = {}
    for _, style in ipairs(STYLES) do
        local res = run(comps, { style = style })
        checkInvariants(res, comps, nil, style .. " touching")
        local s = shape(res.list)
        for other, o in pairs(seen) do T.truthy(s ~= o, style .. " draws the same as " .. other) end
        seen[style] = s
    end
    -- Side by side, and with a step, the invariants hold too.
    local side = { C("player.health", "health", R(0, 0, 100, 24)), C("player.power", "power", R(100, 0, 140, 24)) }
    local step = { C("player.health", "health", R(0, 0, 200, 24)), C("player.power", "power", R(0, 24, 200, 32)),
                   C("player.cast", "cast", R(0, 32, 120, 44)) }
    for _, style in ipairs(STYLES) do
        for _, borders in ipairs({ 1, 2 }) do
            for _, color in ipairs({ "neutral", "oklch" }) do
                local art = { borders = borders, color = color, thickness = 2, inset = true }
                checkInvariants(run(side, { style = style, art = art }), side, nil, style .. " side by side")
                checkInvariants(run(step, { style = style, art = art }), step, nil, style .. " step")
            end
        end
    end
end)

T.test("gap 0: Continuation passes, Seam ticks, Standalone notches, Negative alternates", function()
    local comps = F1touching()
    -- The left side line is x = -1; the health|power junction is between rows 23 and 24.
    local cont = run(comps, { style = "continuation" }).list
    T.eq(at(cont, -1, 23), "line", "Continuation: health's side line runs to the junction")
    T.eq(at(cont, -1, 24), "line", "and power's goes on from it")
    T.eq(at(cont, -2, 23), "", "no cap at the junction")
    T.eq(#itemsWith(cont, "|"), 0, "no shared marks")
    local seam = run(comps, { style = "seam" }).list
    T.eq(#itemsWith(seam, ":seam:"), 4, "Seam: one tick at each end of both junctions")
    T.eq(at(seam, -3, 23), "seam", "the tick crosses the whole side reserve")
    T.eq(at(seam, -1, 24), "line", "the outline continues past it")
    T.eq(#itemsWith(run(comps, { style = "seam", art = { borders = 2 } }).list, ":seam:"), 8, "double: two ticks")
    local alone = run(comps, { style = "standalone" }).list
    T.eq(at(alone, -1, 23) .. "|" .. at(alone, -1, 24), "|", "Standalone: both runs stop short of the junction")
    T.eq(at(alone, -1, 22), "accent", "and health keeps its corner cap")
    local neg = run(comps, { style = "negative" }).list
    T.eq(at(neg, -1, 23), "", "Negative: health articulated at the span start")
    T.eq(at(neg, -1, 24), "line", "power passes there")
    T.eq(at(neg, 200, 23), "line", "health passes at the span end")
    T.eq(at(neg, 200, 24), "", "power articulated there")
end)

T.test("gap 0: OKLCH blends the side runs across the junction; owner mode does not", function()
    local N = NS()
    stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true } })
    local comps = F1touching()
    local function blended(list)
        local n = 0
        for _, it in ipairs(list) do
            if it.tint and it.tint.a ~= it.tint.b then n = n + 1 end
        end
        return n
    end
    local ok = run(comps, { style = "continuation", art = { color = "oklch" } })
    local owner = run(comps, { style = "continuation", art = { color = "owner" } })
    T.truthy(blended(ok.list) > 0, "OKLCH pieces carry the pair")
    T.eq(blended(owner.list), 0, "owner mode keeps each run its own color")
    checkInvariants(ok, comps, nil, "oklch touching")
    -- Just above the junction the blend is near the midpoint; deep in the run it is health's own.
    local near, far
    for _, it in ipairs(ok.list) do
        if it.key:find("^player%.health:left:line") then
            if it.y + it.h == 24 then near = it end
            if it.tint.a == it.tint.b then far = it end
        end
    end
    T.truthy(near and far, "blend piece and plain run")
    local mid = N.Style.MixOk({ N.Style.Color("class") }, { N.Style.Color("accent") }, 0.5)
    local nr, ng, nb = N.Style.JunctionColor(near, ok.list)
    T.truthy(math.abs(nr - mid[1]) + math.abs(ng - mid[2]) + math.abs(nb - mid[3]) < 0.2, "near the junction: near the blend")
    T.rgb({ N.Style.JunctionColor(far, ok.list) }, { N.Style.Color("class") }, "far from it: health's own color")
    T.truthy(shape(ok.list) ~= shape(owner.list), "the draw lists differ")
end)

-- == Color modes ==

T.test("look: neutral is the baseline; OKLCH blends the pair across the junction", function()
    local N = NS()
    stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true } })
    local comps = { F1()[1], F1()[2] }
    local neutral = run(comps, { style = "seam" })
    local item = itemsWith(neutral.list, ":seam:")[1]
    local n = N.Style.JUNCTION_NEUTRAL
    local r, g, b = N.Style.JunctionColor(item, neutral.list)
    T.rgb({ r, g, b }, n, "neutral")
    local line = itemsWith(neutral.list, "^player%.power:bottom:")[1]
    T.rgb({ N.Style.JunctionColor(line, neutral.list) }, n, "exterior neutral")
    local ok = run(comps, { style = "seam", art = { color = "oklch" } })
    local seam = itemsWith(ok.list, ":seam:")[1]
    local want = N.Style.MixOk({ N.Style.Color("class") }, { N.Style.Color("accent") }, seam.tint.t)
    T.rgb({ N.Style.JunctionColor(seam, ok.list) }, want, "oklch blend")
end)

-- == Render.Execute ==

T.test("render: Execute pools textures, skips an unchanged place and sweeps leftovers", function()
    local N = NS()
    local vs = views({ "player.health", "player.power" })
    local res = run(F1(), { style = "continuation" })
    local list = { mode = res.list.mode, roles = res.list.roles }
    for _, it in ipairs(res.list) do
        if it.host == "player.health" then list[#list + 1] = it end
    end
    local v = vs["player.health"]
    N.Render.Execute(v, list, { x = 0, y = 0 })
    local n = 0
    for _, t in pairs(v.jk) do
        n = n + 1
        T.truthy(t:IsShown())
    end
    T.eq(n, #list, "one texture per item")
    local points = 0
    for _, t in pairs(v.jk) do
        local set = t.SetPoint
        t.SetPoint = function(...) points = points + 1 return set(...) end
    end
    N.Render.Execute(v, list, { x = 0, y = 0 })
    T.eq(points, 0, "the same rects skip SetPoint")
    N.Render.Execute(v, list, { x = 5, y = 0 })
    T.eq(points, 2 * #list, "a moved origin places every texture again")
    local gone = list[#list]
    local t = v.jk[gone.key]
    list[#list] = nil
    N.Render.Execute(v, list, { x = 5, y = 0 })
    T.falsy(t:IsShown(), "a key the list dropped is hidden")
    T.isnil(v.jk[gone.key])
    T.eq(v.pool[#v.pool], t, "and pooled")
    list[#list + 1] = gone
    N.Render.Execute(v, list, { x = 5, y = 0 })
    T.eq(v.jk[gone.key], t, "a returning key reuses the pooled texture")
    T.truthy(t:IsShown())
    N.Render.HideView(v)
    T.falsy(t:IsShown(), "HideView hides junction art too")
end)

T.test("render: Execute colors through Style and sets alpha and blend", function()
    local N = NS()
    local holder = CreateFrame("Frame", nil, UIParent)
    local v = N.Render.NewView(holder, { id = "h" })
    local list = { mode = "neutral", { key = "h:top:echo:1", host = "h", x = 0, y = 0, w = 10, h = 1, role = "echo",
                   layer = "ARTWORK", sub = 1, level = 0, alpha = 0.5, blend = "ADD", tint = { a = "h", b = "h" } } }
    N.Render.Execute(v, list, nil)
    local t = v.jk["h:top:echo:1"]
    local r, g, b = t:GetVertexColor()
    T.rgb({ r, g, b }, N.Style.JUNCTION_NEUTRAL, "the neutral role color")
    T.near(t:GetAlpha(), 0.5, 1e-9, "alpha")
    T.eq(t.__blend, "ADD", "blend")
end)

-- In the client a fade of a frame round a texture ends with the texture at the fade's alpha, so one at alpha 0 stands there white.
T.test("render: Execute shows no texture at alpha 0, and eases one through 0 on the same texture", function()
    local N = NS()
    local function item(alpha) return { key = "a", host = "h", x = 0, y = 0, w = 10, h = 4, layer = "ARTWORK", sub = 1, alpha = alpha, tint = {} } end
    local function shown(v)
        local out = {}
        for _, t in pairs(v.jk) do if t:IsShown() then out[#out + 1] = t end end
        return out
    end
    for _, pins in ipairs({ {}, { pinW = 20, pinAt = 5 }, { pinH = 20, pinAtY = 2 } }) do
        local v = N.Render.NewView(CreateFrame("Frame", nil, UIParent), { id = "h" })
        local function draw(alpha)
            local list = { item(alpha), pinW = pins.pinW, pinAt = pins.pinAt, pinH = pins.pinH, pinAtY = pins.pinAtY }
            N.Render.Execute(v, list)
            N.Render.Bands(v, list)
            return shown(v)
        end
        T.eq(#draw(0), 0, "nothing stands at alpha 0")
        local first = draw(0.1)
        T.eq(#first, 1, "it eases in")
        T.near(first[1]:GetAlpha(), 0.1, 1e-9, "from its first step, not whole")
        T.near(draw(1)[1]:GetAlpha(), 1, 1e-9)
        T.near(draw(0.1)[1]:GetAlpha(), 0.1, 1e-9, "and out, to its last step")
        T.eq(#draw(0), 0, "gone at 0")
        T.eq(#v.pool, 0, "its texture is kept")
        local back = draw(0.1)
        T.eq(back[1], first[1], "the same texture comes back")
        T.near(back[1]:GetAlpha(), 0.1, 1e-9, "at its first step again")
    end
end)

T.test("render: the view layer rises above the host's health bar", function()
    local N = NS()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameLevel(1)
    local holder = CreateFrame("Frame", nil, frame)
    holder:SetFrameLevel(21)
    local health = CreateFrame("StatusBar", nil, frame)
    health:SetFrameLevel(39)
    local v = N.Render.NewView(holder, { id = "player.health", above = health })
    T.eq(v.layer:GetFrameLevel(), 40, "one above the health bar (39)")
    local mock = N.Render.NewView(CreateFrame("Frame", nil, UIParent), { level = 7 })
    T.eq(mock.layer:GetFrameLevel(), 7, "a Lab mock takes a plain level")
    health:SetFrameLevel(45)
    N.Render.Raise(v, health)
    T.eq(v.layer:GetFrameLevel(), 46, "Raise follows the bar")
end)

T.test("compose: Measure rounds each edge of a readable region, y down, and keeps a frame fallback", function()
    local N = NS()
    local DUI = N.DUI
    local function fake(l, r, t, b)
        local f = { l = l, r = r, t = t, b = b }
        function f:GetLeft() return self.l end
        function f:GetRight() return self.r end
        function f:GetTop() return self.t end
        function f:GetBottom() return self.b end
        function f:GetEffectiveScale() return 1 end
        function f:IsVisible() return true end
        return f
    end
    local u = DUI.Pixel.Unit(fake(0, 1, 1, 0))
    local bar = fake(10.4 * u, 110.6 * u, 500.2 * u, 476 * u)
    local secret = fake(0, 10, 10, 0)
    function secret:GetLeft() return nil end
    local frame = fake(0, 120 * u, 510 * u, 470 * u)
    local comps = N.Compose.Measure({
        { id = "player.health", role = "health", region = bar },
        { id = "player.power", role = "power", region = secret, frame = frame },
    })
    T.deq(comps[1].rect, R(10, -500, 111, -476))
    T.isnil(comps[2].rect, "a secret edge is no rect")
    T.deq(comps[2].frame, R(0, -510, 120, -470))
    T.eq(comps[1].visible, true)
end)

T.test("compose: Canon is the same for the same table in any key order", function()
    local Compose = NS().Compose
    T.eq(Compose.Canon({ b = 1, a = { 2, 3 }, c = "x" }), Compose.Canon({ c = "x", a = { 2, 3 }, b = 1 }))
    T.truthy(Compose.Canon({ a = 1 }) ~= Compose.Canon({ a = 2 }))
end)

T.test("compose: unknown style names are refused, never swapped for another style", function()
    T.errors(function() run(F1(), { style = "rainbow" }) end)
end)
