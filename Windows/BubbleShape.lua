-- The shapes of a speech bubble (Bubble.lua), as pure geometry: each is one closed run of points round the body and its tail, in px from the
-- tail's tip, over the speaker's head, x right and y down, clockwise. Nothing here reads or draws anything.

local _, ns = ...
if not ns.ready then return end

local Shape = {}
ns.BubbleShape = Shape

local floor, max, min, abs, sqrt, sin, cos, pi = math.floor, math.max, math.min, math.abs, math.sqrt, math.sin, math.cos, math.pi

-- For words 22 px high. x: the room beside the words, one and more: over and under one line and several. gap: from the tip to the body's
-- bottom. tail: how wide the tail starts, and root how far down the body, as a share of its half height.
-- power: how square the body is (round), squarer: with several lines.
local FORMS = {
    balloon = { x = 20, one = 13, more = 15, gap = 26, tail = 22, root = 0.7, power = 2.8, squarer = 3.4 },
    burst = { x = 32, one = 18, more = 20, gap = 38, tail = 26, root = 0.6, power = 2.3 },
    parchment = { x = 22, one = 15, more = 17, gap = 28, tail = 22, root = 0.7, power = 9 },
    box = { x = 18, one = 9, more = 9, gap = 26 },
    panel = { x = 17, one = 9, more = 9, gap = 20 },
}

local function away(p, q) return sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2) end

-- == Bodies ==

-- n points of the rounded box of half size a by b round 0, y. power 2 is an ellipse; the higher, the squarer.
local function round(y, a, b, power, n)
    local out = {}
    local function part(v) return (v < 0 and -1 or 1) * abs(v) ^ (2 / power) end
    for i = 0, n - 1 do
        local q = i / n * 2 * pi
        out[i + 1] = { a * part(cos(q)), y + b * part(sin(q)) }
    end
    return out
end

-- power, or the next squarer one that holds words filling x of the box's width and y of its height: many lines reach into its corners.
local function holding(power, x, y)
    while x ^ power + y ^ power > 1 and power < 40 do power = power * 1.1 end
    return power
end

-- Points about step px apart along the closed run pts, a multiple of times in all, and the px between two.
local function even(pts, step, times)
    local at = { 0 }
    for i, p in ipairs(pts) do at[i + 1] = at[i] + away(p, pts[i % #pts + 1]) end
    local long = at[#at]
    local n = times * max(6, floor(long / step / times + 0.5))
    local out, i = {}, 1
    for k = 0, n - 1 do
        local d = k / n * long
        while at[i + 1] < d do i = i + 1 end
        local p, q = pts[i], pts[i % #pts + 1]
        local t = (d - at[i]) / max(at[i + 1] - at[i], 1e-6)
        out[k + 1] = { p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t }
    end
    return out, long / n
end

-- The same number from 0 to 1 for the same i, so a bubble keeps its spikes.
local function chance(i)
    local v = sin(i * 127.1 + 3.7) * 43758.5453
    return v - floor(v)
end

-- An ellipse with every second point pushed out by a length of its own.
local function burst(y, a, b, k, power)
    local pts = even(round(y, a, b, power, 120), 15 * k, 4)
    for i = 1, #pts, 2 do
        local p = pts[i]
        local far = (13 + 11 * chance(i + 3)) * k
        local dx, dy = p[1] / a / a, (p[2] - y) / b / b
        local long = sqrt(dx * dx + dy * dy)
        pts[i] = { p[1] + dx / long * far * 1.2, p[2] + dy / long * far }
    end
    return pts
end

-- A nearly square sheet whose edge waves a little.
local function parchment(y, a, b, k, power)
    local pts, step = even(round(y, a, b, power, 120), 8 * k, 1)
    for i, p in ipairs(pts) do
        local d = (i - 1) * step / k
        local wave = (2.1 * sin(d * 0.11 + 1) + 1.2 * sin(d * 0.254)) * k
        pts[i] = { p[1] + (p[1] < 0 and -1 or 1) * wave * 0.7, p[2] + (p[2] < y and -1 or 1) * wave }
    end
    return pts
end

-- == The tail ==

-- Where the line p to q crosses r to s, as a share of the first, or nil.
local function cross(p, q, r, s)
    local ax, ay, bx, by = q[1] - p[1], q[2] - p[2], s[1] - r[1], s[2] - r[2]
    local d = ax * by - ay * bx
    if abs(d) < 1e-9 then return nil end
    local t = ((r[1] - p[1]) * by - (r[2] - p[2]) * bx) / d
    local u = ((r[1] - p[1]) * ay - (r[2] - p[2]) * ax) / d
    if t >= 0 and t <= 1 and u >= 0 and u <= 1 then return t end
end

-- The last place where side, a run of points down to the tip, leaves body: its point, the body's edge there and the side's.
local function leaves(body, side)
    for i = #side - 1, 1, -1 do
        local a, b = side[i], side[i + 1]
        for e, p in ipairs(body) do
            local t = cross(a, b, p, body[e % #body + 1])
            if t then return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t }, e, i end
        end
    end
end

-- Both sides of a tail from y top to the tip, w px wide where it starts and bending to the tip: right side, left side.
local function tail(top, w)
    local right, left = {}, {}
    for i = 0, 8 do
        local rest = 1 - i / 8
        local mid, half = -0.55 * w * rest ^ 1.6, w / 2 * rest ^ 0.85
        right[i + 1], left[i + 1] = { mid + half, top * rest }, { mid - half, top * rest }
    end
    return right, left
end

-- Body with a tail grown out of its bottom.
local function joined(body, top, w)
    local right, left = tail(top, w)
    local p, from, i = leaves(body, right)
    local q, to, j = leaves(body, left)
    if not (p and q) or to < from then return body end
    local out = {}
    for e = 1, from do out[#out + 1] = body[e] end
    out[#out + 1] = p
    for n = i + 1, #right do out[#out + 1] = right[n] end
    for n = #left - 1, j + 1, -1 do out[#out + 1] = left[n] end
    out[#out + 1] = q
    for e = to + 1, #body do out[#out + 1] = body[e] end
    return out
end

-- pts without points nearer than half a px to the one before, and with each corner sharper than a right angle cut by a px or two, so the
-- line round it does not run out into a needle.
local function eased(pts, k)
    local run = {}
    for _, p in ipairs(pts) do if not run[1] or away(p, run[#run]) > 0.5 then run[#run + 1] = p end end
    if away(run[1], run[#run]) <= 0.5 then run[#run] = nil end
    local out = {}
    for i, p in ipairs(run) do
        local a, b = run[(i - 2) % #run + 1], run[i % #run + 1]
        local la, lb = away(a, p), away(p, b)
        local x0, y0, x1, y1 = (p[1] - a[1]) / la, (p[2] - a[2]) / la, (b[1] - p[1]) / lb, (b[2] - p[2]) / lb
        if x0 * y1 - y0 * x1 > 0 and x0 * x1 + y0 * y1 < 0 then
            local cut = min(1.5 * k, la / 3, lb / 3)
            out[#out + 1] = { p[1] - x0 * cut, p[2] - y0 * cut }
            out[#out + 1] = { p[1] + x1 * cut, p[2] + y1 * cut }
        else
            out[#out + 1] = p
        end
    end
    return out
end

-- pts with the corners numbered in which rounded, r px of each side.
local function rounded(pts, which, r)
    local out = {}
    for i, p in ipairs(pts) do
        if which[i] then
            local a, b = pts[(i - 2) % #pts + 1], pts[i % #pts + 1]
            local s, e = min(r / away(a, p), 0.5), min(r / away(p, b), 0.5)
            for n = 0, 3 do
                local t = n / 3
                local from, to = (1 - t) ^ 2 * s, t ^ 2 * e
                out[#out + 1] = { p[1] + (a[1] - p[1]) * from + (b[1] - p[1]) * to, p[2] + (a[2] - p[2]) * from + (b[2] - p[2]) * to }
            end
        else
            out[#out + 1] = p
        end
    end
    return out
end

-- The panel's four corners in its points: the others are its tail's.
local CORNERS = { true, true, true, [7] = true }

-- == A whole bubble ==

-- The bubble of form round words w by h px. one: they are a single line. k: their size to 22 px. Returns { pts, mid (the middle of the body
-- and the words, y), left and top (the body's edges), lean (a panel's, in px) }.
function Shape.Of(form, w, h, one, k)
    local F = FORMS[form]
    local a, b = w / 2 + F.x * k, h / 2 + (one and F.one or F.more) * k
    local y = -F.gap * k - b
    local o = { mid = y, left = -a, top = y - b }
    if form == "box" then
        o.pts = { { -a, y - b }, { a, y - b }, { a, y + b }, { -a, y + b } }
    elseif form == "panel" then
        local lean = min(16 * k, 0.6 * b)
        a = a + lean
        o.lean, o.left = lean, -a
        o.pts = rounded({ { lean - a, y - b }, { a, y - b }, { a - lean, y + b }, { 11 * k, y + b }, { 0, 0 }, { -13 * k, y + b }, { -a, y + b } },
            CORNERS, 5 * k)
    else
        local body
        local power = holding(not one and F.squarer or F.power, w / 2 / a, h / 2 / b)
        if form == "burst" then
            body = burst(y, a, b, k, power)
        elseif form == "parchment" then
            body = parchment(y, a, b, k, power)
        else
            body = round(y, a, b, power, 48)
        end
        o.pts = eased(joined(body, y + b * F.root, min(F.tail * k, 0.75 * a)), k)
    end
    return o
end
