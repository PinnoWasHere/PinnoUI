local stub = require("stub")

-- The threat window's placement rule as a function (Construct.DockPlace): the review's cases
-- (temp/reviews/p1-threat-window-round1.md) and sweeps over positions, sizes and scales checked
-- against the rule as stated: a docked window and its tab lie inside the screen and overlap no
-- other meter window; the chosen side first, then the other side, below only when chosen and
-- only while the meter keeps one row; else free.

local _, ns = stub.LoadPlugin({ module = true })
local C = ns.Construct
local Px = ns.Layout.Px

local SCREEN = { l = 0, r = 2000, t = 1000, b = 0 }

-- A query at local scale s for a window of 200 px beside the meter and h px tall.
local function query(dock, m, o)
    o = o or {}
    local s = o.s or 1
    return { dock = dock, w = o.w or Px(200, s), h = o.h or Px(154, s), gap = Px(4, s), screen = o.screen or SCREEN,
        tabW = Px(10, s), tabH = Px(22, s), tabTop = Px(7, s), others = o.others or {},
        meter = m and { rect = m, h = o.mh or (m.t - m.b), keep = o.keep or 60 } or nil }
end

local function rect(l, r, t, b) return { l = l, r = r, t = t, b = b } end

T.test("threat place: no meter window, or a free setting: free", function()
    T.eq(C.DockPlace(query("left", nil)).mode, "free", "no meter")
    T.eq(C.DockPlace(query("free", rect(600, 900, 900, 500))).mode, "free", "free by choice")
    T.eq(C.DockPlace(query("nonsense", rect(600, 900, 900, 500))).mode, "free", "an unknown setting")
end)

T.test("threat place: 100 px above the screen's bottom a 154 px window never docks beside (review 1)", function()
    local m = rect(600, 900, 100, 0)
    T.eq(C.DockPlace(query("left", m)).mode, "free", "left would leave 54 px off the screen")
    T.eq(C.DockPlace(query("right", m)).mode, "free")
    T.eq(C.DockPlace(query("left", m, { h = 100 })).mode, "left", "a window that fits docks")
    T.eq(C.DockPlace(query("left", m, { h = 101 })).mode, "free", "one px more does not")
end)

T.test("threat place: exactly 200 px of room leaves no room for the 10 px tab (review 1)", function()
    local m = rect(200, 500, 900, 500)
    local r = C.DockPlace(query("left", m, { screen = rect(0, 700, 1000, 0) }))
    T.eq(r.mode, "free", "200 px each side: neither side holds window and tab")
    r = C.DockPlace(query("left", m))
    T.eq(r.mode, "right", "200 px on the left: the right")
    r = C.DockPlace(query("left", rect(210, 510, 900, 500)))
    T.eq(r.mode, "left", "210 px: window and tab fit")
    T.eq(r.tab.l, 0, "the tab's outer edge on the screen's edge")
    T.eq(r.rect.r, 210, "the window against the meter")
end)

T.test("threat place: a second meter window immediately left of the main one (review 1)", function()
    local m, other = rect(600, 900, 900, 500), rect(300, 600, 900, 500)
    local r = C.DockPlace(query("left", m, { others = { other } }))
    T.eq(r.mode, "right", "never over the other meter")
    T.eq(r.rect.l, 900)
    r = C.DockPlace(query("left", m, { others = { other, rect(900, 1200, 900, 500) } }))
    T.eq(r.mode, "free", "meters on both sides: free")
    T.eq(C.DockPlace(query("left", m, { others = { rect(100, 390, 900, 500) } })).mode, "left", "the tab just clear of it")
    T.eq(C.DockPlace(query("left", m, { others = { rect(100, 391, 900, 500) } })).mode, "right", "the tab alone over it")
end)

T.test("threat place: a meter at scale 1.25 measures window and tab at that scale (review 1)", function()
    local s = 1.25
    local need = Px(200, s) + Px(10, s)
    T.eq(need, 263, "250 + 13")
    T.eq(C.DockPlace(query("left", rect(need, need + 300, 900, 500), { s = s, screen = rect(0, need + 300, 1000, 0) })).mode,
        "left", "exactly window and tab")
    T.eq(C.DockPlace(query("left", rect(need - 1, need + 299, 900, 500), { s = s, screen = rect(0, need + 299, 1000, 0) })).mode,
        "free", "one px short")
    local r = C.DockPlace(query("right", rect(600, 900, 900, 500), { s = s }))
    T.eq(r.tab.r - r.tab.l .. "x" .. r.tab.t - r.tab.b, "13x28", "the tab at the meter's scale")
    T.eq(r.tab.t, 900 - Px(7, s), "its inset at that scale")
end)

T.test("threat place: below reserves room inside the meter while it keeps one row; else free (review 5)", function()
    local m = rect(600, 900, 900, 500)
    local r = C.DockPlace(query("below", m, { keep = 60 }))
    T.eq(r.mode, "below")
    T.eq(r.reserve, 154 + 4, "the window and the gap")
    T.eq(r.rect.b .. "/" .. r.rect.t, "500/654", "inside the meter's bottom")
    T.eq(r.rect.l .. "/" .. r.rect.r, "600/900", "at the meter's width")
    T.eq(r.tab.t .. "/" .. r.tab.b, "500/490", "the tab under the meter's edge")
    T.eq(C.DockPlace(query("below", m, { keep = 400 - 158 })).mode, "below", "exactly one row kept")
    T.eq(C.DockPlace(query("below", m, { keep = 400 - 157 })).mode, "free", "the meter would lose its last row")
    T.eq(C.DockPlace(query("below", rect(600, 900, 400, 5))).mode, "free", "the tab off the screen's bottom")
    T.eq(C.DockPlace(query("below", m, { others = { rect(600, 900, 500, 300) } })).mode, "free", "the tab over a meter")
    T.eq(C.DockPlace(query("left", rect(0, 300, 900, 500), { others = {} , screen = rect(0, 300, 1000, 0) })).mode, "free",
        "beside never falls to below")
end)

T.test("threat place: a rect the client will not give is taken on trust; below still needs the meter's row", function()
    local q = query("left", nil)
    q.meter = { h = 400, keep = 60 }
    T.eq(C.DockPlace(q).mode, "left")
    q.dock = "below"
    T.eq(C.DockPlace(q).mode, "below")
    q.meter.keep = 300
    T.eq(C.DockPlace(q).mode, "free")
end)

-- == Sweeps ==

local function overlaps(a, b) return a.l < b.r - 0.5 and b.l < a.r - 0.5 and a.b < b.t - 0.5 and b.b < a.t - 0.5 end
local function inside(a, s) return a.l >= s.l - 0.5 and a.r <= s.r + 0.5 and a.b >= s.b - 0.5 and a.t <= s.t + 0.5 end

-- Whether a docked side is allowed for query q, by the rule as written (independent of the code).
local function allowed(q, side)
    local m, w, h = q.meter.rect, q.w, q.h
    local win, tab
    if side == "left" then
        win = rect(m.l - w, m.l, m.t, m.t - h)
        tab = rect(win.l - q.tabW, win.l, m.t - q.tabTop, m.t - q.tabTop - q.tabH)
    elseif side == "right" then
        win = rect(m.r, m.r + w, m.t, m.t - h)
        tab = rect(win.r, win.r + q.tabW, m.t - q.tabTop, m.t - q.tabTop - q.tabH)
    else
        if q.meter.h - q.meter.keep < h + q.gap - 0.5 then return false end
        win = rect(m.l, m.r, m.b + h, m.b)
        tab = rect(m.l + q.tabTop, m.l + q.tabTop + q.tabH, m.b, m.b - q.tabW)
    end
    for _, r in ipairs({ win, tab }) do
        if not inside(r, q.screen) then return false end
        for _, o in ipairs(q.others) do if overlaps(r, o) then return false end end
    end
    return true
end

local TRY = { left = { "left", "right" }, right = { "right", "left" }, below = { "below" } }

T.test("threat place: sweeps over positions, sizes, scales and neighbors keep the rule", function()
    local n, docked, free = 0, 0, 0
    for _, s in ipairs({ 1, 1.25, 0.75, 2 }) do
        for _, dock in ipairs({ "left", "right", "below" }) do
            for x = -40, 2000, 97 do
                for y = 0, 1000, 83 do
                    for _, size in ipairs({ { 300, 400 }, { 180, 120 } }) do
                        for _, h in ipairs({ 90, 154, 300 }) do
                            local m = rect(x, x + size[1], y + size[2], y)
                            local others = {}
                            if x % 2 == 0 then others[1] = rect(x - 150, x - 5, y + 100, y - 50) end
                            if y % 3 == 0 then others[#others + 1] = rect(x + size[1] + 120, x + size[1] + 300, y + 50, y) end
                            local q = query(dock, m, { s = s, h = Px(h, s), others = others, keep = Px(70, s) })
                            local r = C.DockPlace(q)
                            n = n + 1
                            local want = "free"
                            for _, side in ipairs(TRY[dock]) do
                                if allowed(q, side) then want = side break end
                            end
                            if r.mode ~= want then
                                error(("sweep: %s at %d,%d size %dx%d h %d scale %s: got %s, want %s"):format(dock, x, y,
                                    size[1], size[2], h, s, r.mode, want))
                            end
                            if r.mode == "free" then free = free + 1
                            else
                                docked = docked + 1
                                for _, part in ipairs({ r.rect, r.tab }) do
                                    T.truthy(inside(part, SCREEN), "inside the screen")
                                    for _, o in ipairs(others) do T.falsy(overlaps(part, o), "clear of other meters") end
                                end
                                if r.mode == "below" then T.eq(r.reserve, q.h + q.gap) end
                            end
                        end
                    end
                end
            end
        end
    end
    T.truthy(docked > 100 and free > 100, ("both outcomes swept: %d docked, %d free of %d"):format(docked, free, n))
end)
