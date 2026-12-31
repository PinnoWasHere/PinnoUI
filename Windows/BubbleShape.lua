-- The shapes of a speech bubble (Bubble.lua), as pure geometry: each is one closed run of points round the body and its tail, in px from the
-- tail's tip, over the speaker's head, x right and y down, clockwise. They are uneven as a hand draws them, and the same words always get the
-- same shape. Nothing here reads or draws anything.

local _, ns = ...
if not ns.ready then return end

local Shape = {}
ns.BubbleShape = Shape

local floor, max, min, abs, sqrt, sin, cos, pi = math.floor, math.max, math.min, math.abs, math.sqrt, math.sin, math.cos, math.pi

-- For words 22 px high. x and y: the room beside and over the words. gap: from the tip to the body's bottom. aside: how far the body stands
-- to one side of the speaker, and share: at most this much of its half width. tail: how wide the tail starts.
-- power: how square the body is, several: with more than one line.
local FORMS = {
    balloon = { x = 22, y = 13, gap = 32, aside = 31, share = 0.34, tail = 27, power = 2.35, several = 2.5 },
    whisper = { x = 20, y = 11, gap = 25, aside = 31, share = 0.34, tail = 24, power = 2.35, several = 2.5 },
    burst = { x = 27, y = 12, gap = 36, aside = 17, share = 0.12, power = 2.2 },
    parchment = { x = 24, y = 14, gap = 32, aside = 31, share = 0.34, tail = 27, power = 3.2 },
    box = { x = 18, y = 9, gap = 26 },
    panel = { x = 19, y = 10, gap = 28, aside = 24, share = 0.3, tail = 25 },
}

local function away(p, q) return sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2) end

-- Numbers from 0 to 1, always the same run for the same words.
local function dice(words)
    local seed = 7
    for i = 1, #words do seed = (seed * 31 + words:byte(i)) % 2147483647 end
    return function()
        seed = (seed * 16807 + 11) % 2147483647
        return seed / 2147483647
    end
end

-- == Bodies ==

-- n points of the rounded box of half size a by b round x, y. power 2 is an ellipse; the higher, the squarer. swell: how uneven, as a share.
local function round(x, y, a, b, power, n, swell, roll)
    local out = {}
    local f, g, h = roll() * 2 * pi, roll() * 2 * pi, roll() * 2 * pi
    local function part(v) return (v < 0 and -1 or 1) * abs(v) ^ (2 / power) end
    for i = 0, n - 1 do
        local q = i / n * 2 * pi
        local u = 1 + swell * (sin(2 * q + f) + 0.6 * sin(3 * q + g) + 0.35 * sin(5 * q + h))
        out[i + 1] = { x + a * u * part(cos(q)), y + b * u * part(sin(q)) }
    end
    return out
end

-- The half width and height of the smallest body of power that has room for the lines, high px each, with padX and padY round them.
local function holding(widths, high, power, padX, padY)
    local n, wide = #widths, 0
    for _, w in ipairs(widths) do wide = max(wide, w) end
    local a, b = wide / 2 + padX, n * high / 2 + padY
    local function holds(k)
        if a * k < wide / 2 + padX * 0.55 or b * k < n * high / 2 + padY * 0.4 then return false end
        for i, w in ipairs(widths) do
            local y = (abs(i - (n + 1) / 2) + 0.4) * high
            if ((w / 2 + padX * 0.45) / a / k) ^ power + (y / b / k) ^ power > 1 then return false end
        end
        return true
    end
    local k = 0.6
    while k < 3 and not holds(k) do k = k + 0.01 end
    return a * k, b * k
end

-- The point d px along the closed run pts, and at: the px up to each of its points.
local function along(pts, at, d)
    d = d % at[#at]
    local lo, hi = 1, #pts
    while lo < hi do
        local mid = floor((lo + hi + 1) / 2)
        if at[mid] <= d then lo = mid else hi = mid - 1 end
    end
    local p, q = pts[lo], pts[lo % #pts + 1]
    local t = (d - at[lo]) / max(at[lo + 1] - at[lo], 1e-6)
    return { p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t }
end

local function lengths(pts)
    local at = { 0 }
    for i, p in ipairs(pts) do at[i + 1] = at[i] + away(p, pts[i % #pts + 1]) end
    return at
end

-- How long each spike is next to the longest, over and over.
local SPIKES = { 1, 0.55, 0.85, 0.5, 1.15, 0.65, 0.8 }

-- A star of uneven spikes with hollow sides. The one that starts nearest the straight way to the speaker reaches down to them, so it
-- crosses no other.
local function burst(x, y, a, b, k, power, roll)
    local edge = round(x, y, a, b, power, 120, 0, roll)
    local at = lengths(edge)
    local n = max(11, floor(at[#at] / (41 * k) + 0.5))
    local step, first, cuts = at[#at] / n, floor(roll() * 7), {}
    for i = 1, n do cuts[i] = (i - 1 + (roll() - 0.5) * 0.5) * step end
    local tips, near, least = {}, 1, math.huge
    for i, d in ipairs(cuts) do
        local p = along(edge, at, (d + (cuts[i + 1] or cuts[1] + at[#at])) / 2)

        -- Between the edge's own way out and the way from the middle, so the spikes fan out.

        local gx, gy, mx, my = (p[1] - x) / a / a, (p[2] - y) / b / b, p[1] - x, p[2] - y
        local g, m = sqrt(gx * gx + gy * gy), sqrt(mx * mx + my * my)
        local ux, uy = gx / g * 0.62 + mx / m * 0.38, gy / g * 0.62 + my / m * 0.38
        local far = 28 * k * SPIKES[(i + first) % 7 + 1] * (0.85 + 0.3 * roll()) * (1 + 0.28 * abs(ux))
        tips[i] = { p[1] + ux * far, p[2] + uy * far }
        local off = away(p, { x * (1 + b / y), y + b }) + (p[2] < y and 1e6 or 0)
        if off < least then near, least = i, off end
    end
    tips[near] = { 0, 0 }
    local out = {}
    for i, d in ipairs(cuts) do
        local v, w, tip = along(edge, at, d), along(edge, at, cuts[i + 1] or cuts[1]), tips[i]
        local mx, my = (v[1] + w[1]) / 2, (v[2] + w[2]) / 2
        local function side(p, q)
            local hx, hy = (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
            hx, hy = hx + (mx - hx) * 0.32, hy + (my - hy) * 0.32
            for j = 0, 2 do
                local t = j / 3
                out[#out + 1] = { (1 - t) ^ 2 * p[1] + 2 * t * (1 - t) * hx + t * t * q[1], (1 - t) ^ 2 * p[2] + 2 * t * (1 - t) * hy + t * t * q[2] }
            end
        end
        side(v, tip)
        side(tip, w)
    end
    return out
end

-- A sheet with a torn edge.
local function parchment(x, y, a, b, k, power, roll)
    local edge, out = round(x, y, a, b, power, 120, 0.012, roll), {}
    local at = lengths(edge)
    local d, way = 0, 1
    while d < at[#at] - 7 * k do
        local p, far = along(edge, at, d), way * (1.2 + 3.2 * roll()) * k
        out[#out + 1] = { p[1] + (p[1] - x) / a * far, p[2] + (p[2] - y) / b * far }
        d = d + (8 + 17 * roll()) * k
        way = roll() < 0.75 and -way or way
    end
    return out
end

-- == The tail ==

-- pts with its sides cut into parts no longer than step px.
local function dense(pts, step)
    local out = {}
    for i, p in ipairs(pts) do
        local q = pts[i % #pts + 1]
        local n = max(1, floor(away(p, q) / step + 0.5))
        for j = 0, n - 1 do out[#out + 1] = { p[1] + (q[1] - p[1]) * j / n, p[2] + (q[2] - p[2]) * j / n } end
    end
    return out
end

-- Adds the curve from a to d, pulled to b and c, to out: n points, without a and with d.
local function curve(out, a, b, c, d, n)
    for i = 1, n do
        local t, u = i / n, 1 - i / n
        local p = {}
        for j = 1, 2 do p[j] = u * u * u * a[j] + 3 * u * u * t * b[j] + 3 * u * t * t * c[j] + t * t * t * d[j] end
        out[#out + 1] = p
    end
end

-- Body round height y with a tail w px wide that grows out of its foot at x0 and swings to the speaker.
local function tailed(body, y, x0, w, k)
    local pts = dense(body, 3 * k)
    local from, to
    for i, p in ipairs(pts) do
        if p[2] > y then
            if not from and p[1] <= x0 + w / 2 then from = i end
            if p[1] >= x0 - w / 2 then to = i end
        end
    end
    if not from or not to or to <= from then return body end
    local a, b = pts[from], pts[to]
    local long, swing = -max(a[2], b[2]), -x0
    local out = {}

    -- The body's own points up to the tail, not the dense ones.

    local at, start = 1, {}
    for _, p in ipairs(body) do
        while at < #pts and away(pts[at], p) > 1e-6 do at = at + 1 end
        start[#start + 1] = at
    end
    for i, p in ipairs(body) do if start[i] < from then out[#out + 1] = p end end
    out[#out + 1] = a
    curve(out, a, { a[1] - w * 0.3, a[2] + long * 0.22 }, { w * 0.12 - swing * 0.62 + 2 * k, -long * 0.4 }, { 0, 0 }, 9)
    curve(out, { 0, 0 }, { -w * 0.06 - swing * 0.95 - 2 * k, -long * 0.42 }, { b[1] + w * 0.2, b[2] + long * 0.3 }, b, 9)
    for i, p in ipairs(body) do if start[i] > to then out[#out + 1] = p end end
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
            local cut = min(1.2 * k, la / 3, lb / 3)
            out[#out + 1] = { p[1] - x0 * cut, p[2] - y0 * cut }
            out[#out + 1] = { p[1] + x1 * cut, p[2] + y1 * cut }
        else
            out[#out + 1] = p
        end
    end
    return out
end

-- pts again as an even number of sides step px long: each is a dash or the gap after one. The first lies over the tip, so it ends blunt.
local function dashed(pts, step)
    local first = 1
    for i, p in ipairs(pts) do if p[2] > pts[first][2] then first = i end end
    local run = {}
    for i = 0, #pts - 1 do run[i + 1] = pts[(first + i - 1) % #pts + 1] end
    local at = lengths(run)
    local n = 2 * max(6, floor(at[#at] / step / 2 + 0.5))
    local out = {}
    for i = 0, n - 1 do out[i + 1] = along(run, at, (i - 0.5) / n * at[#at]) end
    return out
end

-- A box of half size a by b round x, y with uneven corners, its sides leaning lean px in to the bottom left and the top right, and bowed a
-- little: 12 points clockwise from the top left.
local function box(x, y, a, b, lean, k, roll)
    local corners, out = {}, {}
    for i, c in ipairs({ { lean - a, -b }, { a, -b }, { a - lean, b }, { -a, b } }) do
        corners[i] = { x + c[1] + (roll() - 0.5) * 5 * k, y + c[2] + (roll() - 0.5) * 4 * k }
    end
    for i, p in ipairs(corners) do
        local q = corners[i % 4 + 1]
        local dx, dy = (q[1] - p[1]) / away(p, q), (q[2] - p[2]) / away(p, q)
        local bow = (0.6 + 1.2 * roll()) * k
        out[#out + 1] = p
        for _, t in ipairs({ 0.33, 0.67 }) do out[#out + 1] = { p[1] + (q[1] - p[1]) * t + dy * bow, p[2] + (q[2] - p[2]) * t - dx * bow } end
    end
    return out, corners
end

-- == A whole bubble ==

-- The bubble of form round lines of these widths, high px each. words: what it says. k: their size to 22 px. Returns { pts, x and mid (the
-- middle of the body and the words), left and top (the body's edges), half (its half width), corners (a box's or a panel's) }.
function Shape.Of(form, widths, high, words, k)
    local F, roll = FORMS[form], dice(words .. form)
    local side = roll() < 0.5 and -1 or 1
    local a, b
    if F.power then
        a, b = holding(widths, high, #widths > 1 and F.several or F.power, F.x * k, F.y * k)
    else
        a = 0
        for _, w in ipairs(widths) do a = max(a, w / 2 + F.x * k) end
        b = #widths * high / 2 + F.y * k
    end
    local x, y = side * min((F.aside or 0) * k, a * (F.share or 0)), -F.gap * k - b
    local o = { x = x, mid = y, left = x - a, top = y - b, half = a }
    local body
    if form == "burst" then
        body = burst(x, y, a, b, k, F.power, roll)
    elseif form == "box" then
        body, o.corners = box(x, y, a, b, 0, k, roll)
    elseif form == "panel" then
        local lean = min(16 * k, 0.6 * b)
        a = a + lean
        o.left, o.half = x - a, a
        body, o.corners = box(x, y, a, b, lean, k, roll)
    elseif form == "parchment" then
        body = parchment(x, y, a, b, k, F.power, roll)
    else
        body = round(x, y, a, b, #widths > 1 and F.several or F.power, 48, 0.013, roll)
    end
    if F.tail then body = tailed(body, y, x * 0.58, min(F.tail * k, 0.66 * a), k) end
    o.pts = form == "whisper" and dashed(body, 5 * k) or eased(body, k)
    return o
end
