local stub = require("stub")

-- Construct.BorderRing's upright rectangle (docs/tasks/p3-window-reach-review1.md finding 3)
-- against the general ring scan (Construct.Ring over Construct.Offset). The fast path promises
-- the scan's pixel coverage up to floating-point error; the square housings below also give the
-- scan's rects in its order.

local scan = require("ring_scan").scan

local function same(a, b, what)
    T.eq(#a, #b, what .. ": rect count")
    for i = 1, math.min(#a, #b) do
        local p, q = a[i], b[i]
        T.eq(p.x, q.x, what .. " #" .. i .. " x")
        T.eq(p.y, q.y, what .. " #" .. i .. " y")
        T.eq(p.w, q.w, what .. " #" .. i .. " w")
        T.eq(p.h, q.h, what .. " #" .. i .. " h")
        T.near(p.a, q.a, 1e-9, what .. " #" .. i .. " a")
    end
end

T.test("construct: an upright rectangle's border ring is the ring scan's, rect for rect", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local C = ns.Construct
    local n = 0
    for _, W in ipairs({ 1, 2, 7, 40.5, 333, 701.25 }) do
        for _, H in ipairs({ 1, 3, 26, 480.75 }) do
            for _, size in ipairs({ 0.5, 1, 1.5, 2, 3, 4, 7.3 }) do
                for _, offset in ipairs({ 0, 0.5, -0.5, 1, -2, 0.25 }) do
                    for _, shape in ipairs({ false, { inset = 0.5 }, { lean = "bottom" } }) do
                        for _, mirror in ipairs({ false, true }) do
                            local s = shape or nil
                            local what = ("%s x %s size %s offset %s %s%s"):format(W, H, size, offset,
                                s and (s.inset and "inset" or "lean") or "plain", mirror and " mirror" or "")
                            same(C.BorderRing(W, H, 0, size, mirror, s, offset),
                                scan(C, W, H, 0, size, mirror, s, offset), what)
                            n = n + 1
                        end
                    end
                end
            end
        end
    end
    T.truthy(n > 1000, "cases run")
end)

T.test("construct: an angled or cornered chassis still takes the ring scan", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local C = ns.Construct
    same(C.BorderRing(120, 30, 8, 1), scan(C, 120, 30, 8, 1), "angle")
    same(C.BorderRing(64, 64, 6, 2, false, { corner = true }), scan(C, 64, 64, 6, 2, false, { corner = true }), "corner")
    same(C.BorderRing(90, 20, 5, 1.5, true, { tail = { cut = 4 } }), scan(C, 90, 20, 5, 1.5, true, { tail = { cut = 4 } }),
        "tail")
end)

-- Each pixel's summed share over a ring's rects, keyed "x:y".
local function coverage(ring)
    local px = {}
    for _, r in ipairs(ring) do
        for x = r.x, r.x + r.w - 1 do
            for y = r.y, r.y + r.h - 1 do
                local key = x .. ":" .. y
                px[key] = (px[key] or 0) + r.a
            end
        end
    end
    return px
end

-- The largest share difference between two rings' pixels.
local function worst(a, b)
    local pa, pb, d = coverage(a), coverage(b), 0
    for key, v in pairs(pa) do d = math.max(d, math.abs(v - (pb[key] or 0))) end
    for key, v in pairs(pb) do d = math.max(d, math.abs(v - (pa[key] or 0))) end
    return d
end

-- Construct.BorderRing with Construct.Offset counted: whether it took the ring scan, which offsets
-- the chassis (the fast path never does).
local function ringOf(C, ...)
    local offset, scanned = C.Offset, false
    C.Offset = function(...)
        scanned = true
        return offset(...)
    end
    local ok, out = pcall(C.BorderRing, ...)
    C.Offset = offset
    if not ok then error(out, 0) end
    return out, scanned
end

-- docs/tasks/p3-window-reach-review2.md finding 2: four vertices that each sit on the bounding
-- box are not yet a rectangle. A repeated vertex, a zero side or a slanted edge takes the scan.

T.test("construct: a collapsed or slanted four-vertex chassis takes the ring scan", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local C = ns.Construct
    local chassis = C.Chassis
    local cases = {
        { "collapsed bevel (review 2)", { { 0, 0 }, { 0, 0 }, { 5.5, 11 }, { 0, 11 } } },
        { "repeated corner", { { 0, 0 }, { 4, 0 }, { 4, 6 }, { 4, 6 } } },
        { "zero width", { { 2, 0 }, { 2, 0 }, { 2, 6 }, { 2, 6 } } },
        { "zero height", { { 0, 3 }, { 5, 3 }, { 5, 3 }, { 0, 3 } } },
        { "crossed corners", { { 0, 0 }, { 5, 0 }, { 0, 6 }, { 5, 6 } } },
        { "collapsed diagonal", { { 0, 0 }, { 5, 6 }, { 5, 6 }, { 0, 0 } } },
    }
    for i, c in ipairs(cases) do
        C.Chassis = function() return c[2] end
        local ring, scanned = ringOf(C, 100 + i, 11, 0, 1.25)
        local want = scan(C, 100 + i, 11, 0, 1.25)
        C.Chassis = chassis
        T.truthy(scanned, c[1] .. ": the ring scan")
        same(ring, want, c[1])
    end

    -- The rail chassis that gives the collapsed bevel, as the nameplate asks for it.

    local ring, scanned = ringOf(C, 6, 11, 5.5, 1.25, true, { inset = 0.5 })
    T.truthy(scanned, "the nameplate rail's collapsed bevel: the ring scan")
    same(ring, scan(C, 6, 11, 5.5, 1.25, true, { inset = 0.5 }), "the nameplate rail's collapsed bevel")

    -- A true upright rectangle still takes the fast path.

    local _, square = ringOf(C, 30, 11, 0, 1.25)
    T.falsy(square, "an upright rectangle skips the scan")
end)

-- Every border the fast path lays covers each pixel as the scan does, over rail-sized chassis
-- that pass through the collapsed bevel and its neighbours.

T.test("construct: the border ring matches the ring scan's coverage across rail shapes", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local C = ns.Construct
    local widths = {}
    for w = 1, 80 do widths[#widths + 1] = w end
    for _, w in ipairs({ 0.25, 0.5, 1.5, 5.5, 6.25, 6.5, 7.75, 10.5, 29.5, 30.5, 41.25, 79.5 }) do
        widths[#widths + 1] = w
    end
    local n, fast, d = 0, 0, 0
    for _, W in ipairs(widths) do
        for _, H in ipairs({ 5, 10, 11 }) do
            for _, cut in ipairs({ 0, 5.5, 6.5 }) do
                for _, size in ipairs({ 1, 1.25, 3 }) do
                    for _, shape in ipairs({ false, { inset = 0.5 } }) do
                        for _, mirror in ipairs({ false, true }) do
                            local s = shape or nil
                            local ring, scanned = ringOf(C, W, H, cut, size, mirror, s)
                            local diff = worst(ring, scan(C, W, H, cut, size, mirror, s))
                            if diff > 1e-9 then
                                T.truthy(false, ("%s x %s cut %s size %s%s%s: pixel share off by %g"):format(W, H,
                                    cut, size, s and " inset" or "", mirror and " mirror" or "", diff))
                            end
                            d = math.max(d, diff)
                            n = n + 1
                            if not scanned then fast = fast + 1 end
                        end
                    end
                end
            end
        end
    end
    T.truthy(n > 9000, ("cases run: %d, largest share difference %g"):format(n, d))
    T.truthy(fast > 1000 and fast < n, ("fast path taken in %d of %d"):format(fast, n))
end)

T.test("construct: a window-sized rectangle's ring costs the same at any size", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local C = ns.Construct
    local function cost(W, H)
        local jitOn = jit and jit.status()
        if jit then
            jit.off()
            jit.flush()
        end
        local ticks = 0
        debug.sethook(function() ticks = ticks + 1 end, "", 100)
        local ok, err = pcall(C.BorderRing, W, H, 0, 3)
        debug.sethook()
        if jit and jitOn then jit.on() end
        if not ok then error(err, 0) end
        return ticks * 100
    end
    local small, large = cost(64, 48), cost(1100, 820)
    T.truthy(large <= 20000, ("a 1100 by 820 px ring in %d Lua instructions, at most 20000"):format(large))
    T.truthy(large <= small + 2000, ("no growth with the size: %d small, %d large"):format(small, large))
end)
