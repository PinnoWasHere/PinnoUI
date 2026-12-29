local stub = require("stub")

-- Shared pure primitives in Construct.lua, Style.lua and Geometry.lua against the draft
-- contracts' worked values. tests/data/porcelain_vectors.lua holds the design package's
-- Porcelain timing and XP vectors; never edit it by hand.

local ns
local function NS()
    if not ns then
        local _
        _, ns = stub.LoadPlugin({ module = true })
    end
    return ns
end

local function vectors()
    return dofile(stub.PLUGIN_DIR .. "tests/data/porcelain_vectors.lua")
end

local function rect(r) return r and ("%d,%d,%d,%d"):format(r.x, r.y, r.w, r.h) or "nil" end

-- == Cubic bezier (settings contract 4.5 and 5) ==

T.test("primitives: the bezier solver agrees with EaseInOut and the contract's eased progress", function()
    local C = NS().Construct
    local f = C.Bezier(0.42, 0, 0.58, 1)

    -- EaseInOut stops at an x error of 1e-6, so its y may sit 2e-6 off near the middle.

    for i = 0, 200 do
        local t = i / 200
        T.near(f(t), C.EaseInOut(t), 1e-5, "EaseInOut at " .. t)
    end
    for ms, p in pairs({ [100] = 0.081660, [200] = 0.331884, [240] = 0.465552, [250] = 0.5, [300] = 0.668116,
                         [400] = 0.918340 }) do
        T.near(f(ms / 500), p, 1e-6, "p at " .. ms .. " ms")
    end
    T.near(f(244.198 / 500), 0.48, 1e-5, "the union point at 244.198 ms")
end)

T.test("primitives: the bezier solver holds every contract curve's ends and shape", function()
    local C = NS().Construct
    for _, c in ipairs({ { 0.2, 0.85, 0.25, 1 }, { 0.34, 1.35, 0.64, 1 }, { 0.25, 0.1, 0.25, 1 }, { 0.16, 1, 0.3, 1 } }) do
        local f = C.Bezier(c[1], c[2], c[3], c[4])
        local tag = table.concat(c, ",")
        T.near(f(0), 0, 1e-9, tag .. " starts at 0")
        T.near(f(1), 1, 1e-9, tag .. " ends at 1")
        T.eq(f(-1), f(0), tag .. " clamps time below 0")
        T.eq(f(2), f(1), tag .. " clamps time above 1")
    end
    T.near(C.Bezier(0.25, 0.1, 0.25, 1)(0.5), 0.8024, 1e-4, "CSS ease at half time")

    -- The dropdown travel overshoots to 1.0408 of the travel at 64.8% of the time.

    local f, peak, at = C.Bezier(0.34, 1.35, 0.64, 1), 0, 0
    for i = 0, 10000 do
        local v = f(i / 10000)
        if v > peak then peak, at = v, i / 10000 end
    end
    T.near(peak, 1.0408, 1e-4, "overshoot peak")
    T.near(at, 0.648, 1e-3, "peak time")
    local prev = -1
    local g = C.Bezier(0.16, 1, 0.3, 1)
    for i = 0, 100 do
        local v = g(i / 100)
        T.truthy(v >= prev, "a curve with y inside 0..1 never moves back")
        prev = v
    end
end)

-- == Byte blend and Porcelain timing (timing-power contract 4.3) ==

T.test("primitives: byte blend rounds half up and clamps after each blend", function()
    local Style = NS().Style
    T.eq(Style.BytesHex(Style.Blend({ 9, 10, 11 }, { 188, 167, 236 }, 0.30)), "#3F394F", "blue 78.5 rounds up")
    T.eq(Style.BytesHex(Style.Blend({ 0, 0, 0 }, { 255, 255, 255 }, 1.2)), "#FFFFFF", "clamped high")
    T.eq(Style.BytesHex(Style.Blend({ 10, 10, 10 }, { 0, 0, 0 }, 2)), "#000000", "clamped low")
    T.eq(Style.BytesHex(Style.Bytes("#c79c6e")), "#C79C6E")
    T.eq(Style.BytesHex(Style.Bytes("C79C6E")), "#C79C6E")
    local m = Style.Mix({ 0.1, 0.2, 0.3 }, { 0.9, 0.8, 0.7 }, 0.5)
    T.near(m[1], 0.5, 1e-9, "Mix is unchanged")
end)

T.test("primitives: Porcelain timing reproduces all 56 vectors", function()
    local Style, V = NS().Style, vectors()
    T.eq(#V.timing, 56, "56 vectors")
    local bad = {}
    for i, v in ipairs(V.timing) do
        local S = Style.Bytes(v.hue)
        local preset = ({ Dark = "dark", ["Quiet Class"] = "quiet" })[v.preset]
        T.truthy(preset, "known preset " .. v.preset)
        local stops, mapped, base = Style.PorcelainStops(S, v.method, preset, v.depth)
        local function check(got, want, what)
            if Style.BytesHex(got) ~= want:upper() then
                bad[#bad + 1] = ("%d %s %s %s %s: %s, want %s"):format(i, v.source, v.method, v.preset, what,
                    Style.BytesHex(got), want)
            end
        end
        check(base, v.base, "base")
        for k = 1, 3 do
            check(mapped[k], v.mapped[k], "mapped " .. k)
            check(stops[k], v.stops[k], "stop " .. k)
        end
        T.eq(select(1, Style.PorcelainStops(S, v.method, preset))[3][1], stops[3][1], "preset depth default")
    end
    T.eq(table.concat(bad, "\n"), "", "every vector")
end)

T.test("primitives: Porcelain Mage fixed points", function()
    local Style = NS().Style
    local mage = Style.Bytes("69ccf0")
    local function hexes(list)
        local out = {}
        for i, c in ipairs(list) do out[i] = Style.BytesHex(c) end
        return table.concat(out, " ")
    end
    T.eq(hexes(Style.PorcelainStops(mage, "C", "dark", 35)), "#2F393B #26353A #192125")
    T.eq(hexes(Style.PorcelainStops(mage, "C", "quiet", 45)), "#3F555C #334D57 #21333B")
end)

-- == XP color and geometry (xp contract 4.1, 4.2, 4.5, 9) ==

-- The contract's adoption colors, the inputs behind the xp vector.
local EARNED, RESTED, BANKED = "BCA7EC", "638FB4", "C3A16C"

-- The XP tokens the contract fixes, checked against the contract's own numbers. Behavior tests
-- read Style.XP, so a retuned value fails here and the contract records it.
T.test("primitives: XP tokens hold the contract's approved values", function()
    local XP = NS().Style.XP
    T.eq(XP.track, "090A0B", "track (xp.md 4.1)")
    T.eq(XP.border, "424448", "border color (xp.md 4.1)")
    T.eq(XP.borderAlpha, 0.7, "border alpha (xp.md 4.1)")
    T.eq(XP.tagInset, 6, "tag inset in reference px (xp.md 4.4)")
end)

T.test("primitives: XP colors reproduce the xp vector", function()
    local Style, X = NS().Style, vectors().xp
    local c = Style.XPColors(Style.Bytes(EARNED), Style.Bytes(RESTED), Style.Bytes(BANKED))
    for i = 1, 3 do T.eq(Style.BytesHex(c.stops[i]), X.stops[i]:upper(), "stop " .. i) end
    T.eq(Style.BytesHex(c.rested), X.restedColor:upper(), "rested")
    T.eq(Style.BytesHex(c.banked), X.bankedColor:upper(), "banked over rested")
    T.eq(Style.BytesHex(c.edge), X.paleEdge:upper(), "pale edge")
    T.eq(Style.BytesHex(c.edge), X.head:upper(), "head")
    T.eq(Style.BytesHex(c.trace), X.trace:upper(), "trace over the bottom stop")
    local split = Style.XPColors(Style.Bytes(EARNED), Style.Bytes(RESTED), Style.Bytes(BANKED), 100, "split")
    T.eq(Style.BytesHex(split.banked), "#957B54", "Separate Lanes banked over the track")
    local dim = Style.XPColors(Style.Bytes(EARNED), Style.Bytes(RESTED), Style.Bytes(BANKED), 20)
    T.eq(Style.BytesHex(dim.stops[1]), Style.BytesHex(Style.Blend(Style.Bytes("090A0B"), Style.Bytes(EARNED), 0.06)),
        "intensity scales the stop factor")
end)

-- Fill strength above the curated look (ledger 1.9aq item 2): the 30:23:12 relationship kept,
-- each stop's factor clamped to 1.
T.test("primitives: XP colors at 300, over a chosen track, and clamped above 333", function()
    local Style = NS().Style
    local track, earned = Style.Bytes("090A0B"), Style.Bytes(EARNED)
    local c = Style.XPColors(earned, Style.Bytes(RESTED), Style.Bytes(BANKED), 300)
    for i, pct in ipairs({ 90, 69, 36 }) do
        local f = Style.XP.stops[i] * 3
        T.near(f, pct / 100, 1e-12, "stop " .. i .. " at " .. pct .. "% of the earned color")
        T.eq(Style.BytesHex(c.stops[i]), Style.BytesHex(Style.Blend(track, earned, f)), "stop " .. i .. " at 300")
    end
    local hundred = Style.XPColors(earned, Style.Bytes(RESTED), Style.Bytes(BANKED), 100)
    T.eq(Style.BytesHex(hundred.stops[1]), "#3F394F", "100 draws as before")
    T.eq(Style.BytesHex(hundred.track), "#090A0B", "the curated track by default")

    -- A track color moves the blend base of the stops and of both lanes.

    local base = Style.Bytes("203040")
    local over = Style.XPColors(earned, Style.Bytes(RESTED), Style.Bytes(BANKED), 100, nil, base)
    T.eq(Style.BytesHex(over.track), "#203040", "the chosen track")
    T.eq(Style.BytesHex(over.stops[1]), Style.BytesHex(Style.Blend(base, earned, 0.30)), "the top stop over it")
    local rested = Style.Blend(base, Style.Bytes(RESTED), 0.32)
    T.eq(Style.BytesHex(over.rested), Style.BytesHex(rested), "rested over it")
    T.eq(Style.BytesHex(over.banked), Style.BytesHex(Style.Blend(rested, Style.Bytes(BANKED), 0.75)), "banked over rested")
    local split = Style.XPColors(earned, Style.Bytes(RESTED), Style.Bytes(BANKED), 100, "split", base)
    T.eq(Style.BytesHex(split.banked), Style.BytesHex(Style.Blend(base, Style.Bytes(BANKED), 0.75)), "split banked over it")
    local ctx = Style.XPContext(over)
    T.eq(Style.ToHex(ctx.colors.xpTrack), "#203040", "the context draws the track in it")

    -- Past 333 the top stop's factor would pass 1: it stops at the earned color.

    local hot = Style.XPColors(earned, Style.Bytes(RESTED), Style.Bytes(BANKED), 400)
    T.eq(Style.BytesHex(hot.stops[1]), Style.BytesHex(earned), "top clamped to the earned color")
    T.eq(Style.BytesHex(hot.stops[2]), Style.BytesHex(Style.Blend(track, earned, Style.XP.stops[2] * 4)), "middle 0.23 x 4")
    T.eq(Style.BytesHex(hot.stops[3]), Style.BytesHex(Style.Blend(track, earned, Style.XP.stops[3] * 4)), "bottom 0.12 x 4")
end)

T.test("primitives: XP geometry reproduces the xp vector and the 280 x 18 fixture", function()
    local C, X = NS().Construct, vectors().xp
    local s = { e = X.earned, r = X.rested, q = X.banked, max = X.maximum, known = true }
    local g = C.XPGeometry(X.width, X.height, s)
    T.eq(g.x, X.earnedWidth, "earned")
    T.eq(g.rested.w, X.restedWidth, "rested")
    T.eq(g.banked.w, X.bankedWidth, "banked")
    T.eq(g.banked.y, X.questY, "quest lane y")
    T.eq(g.banked.h, X.questHeight, "quest lane height")
    T.eq(g.rested.x, 225, "rested starts at the earned end")
    T.eq(g.banked.x, 225, "banked starts at the earned end")
    T.eq(rect(g.head), "224,1,1,20", "head")
    T.eq(rect(g.trace), "0,21,225,1", "trace")
    T.eq(C.XPGeometry(336, 22, s, "split").rested.h, 12, "Separate Lanes rested height")
    local small = C.XPGeometry(280, 18, s)
    T.eq(small.x .. " " .. small.rested.w .. " " .. small.banked.w .. " " .. small.banked.y .. " " .. small.banked.h,
        "188 92 42 10 8", "at 0.5333")
end)

T.test("primitives: XP geometry at earned 0, full, overflow and unknown", function()
    local C = NS().Construct
    local zero = C.XPGeometry(336, 22, { e = 0, r = 3000, q = 1000, max = 10000, known = true })
    T.eq(zero.x, 0)
    T.eq(zero.rested.x .. " " .. zero.rested.w, "0 101", "extensions from x 0")
    T.isnil(zero.trace, "no trace at 0")
    T.isnil(zero.head, "no head at 0")
    local full = C.XPGeometry(336, 22, { e = 10000, r = 3000, q = 1000, max = 10000, known = true })
    T.eq(full.x, 336)
    T.eq(full.rested.w + full.banked.w, 0, "no room left")
    T.eq(full.head.x, 335, "head at W - 1")
    local over = C.XPGeometry(336, 22, { e = 9000, r = 6000, q = 5000, max = 10000, known = true })
    T.eq(over.rested.w, 34, "rested clips to the room left")
    T.eq(over.banked.w, 34, "banked clips on its own, never r + q")
    local unknown = C.XPGeometry(336, 22, { e = 6700, r = 6000, q = 1500, max = 10000, known = false })
    T.eq(unknown.banked.w, 0, "unknown hides banked")
    T.eq(unknown.rested.w, 111, "rested stays")
end)

-- == XP draw list (xp contract 4.1, 4.2, 4.5, 6, 9; U-E2) ==

-- The section 9 fixture drawn: items by key, and an item's color as "#RRGGBB" through the list's
-- color context, as Render.Execute resolves it. The colors take intensity and o.lanes, as the
-- bar passes them.
local function xpList(s, W, H, o, intensity)
    local N = NS()
    local c = N.Style.XPColors(N.Style.Bytes(EARNED), N.Style.Bytes(RESTED), N.Style.Bytes(BANKED), intensity,
        o and o.lanes)
    local list = N.Construct.XPDrawList(W or 336, H or 22, s, N.Style.XPContext(c), o)
    local by = {}
    for _, it in ipairs(list) do by[it.key] = it end
    local function hex(name)
        local r, g, b = N.Style.JunctionColor({ tint = { a = name } }, list)
        return N.Style.ToHex({ r, g, b })
    end
    return by, hex, list
end

local FIXTURE = { e = 6700, r = 6000, q = 1500, max = 10000, known = false }

T.test("primitives: XP draw list draws the section 9 fixture's rects, colors and alphas", function()
    local by, hex = xpList(FIXTURE)
    local function item(key, want, color, alpha)
        local it = by[key]
        T.truthy(it, key .. " drawn")
        if not it then return end
        T.eq(rect(it), want, key .. " rect")
        if color then T.eq(hex(it.tint.a), color, key .. " color") end
        T.eq(it.alpha, alpha, key .. " alpha")
    end
    item("xp:track", "0,0,336,22", "#090A0B", 1)
    item("xp:rested", "225,0,111,22", "#263541", 1)
    item("xp:earnedTop", "0,0,225,7", nil, 1)
    item("xp:earnedBottom", "0,7,225,15", nil, 1)
    item("xp:borderTop", "0,0,336,1", "#424448", 0.7)
    item("xp:borderBottom", "0,21,336,1", "#424448", 0.7)
    item("xp:borderLeft", "0,1,1,20", "#424448", 0.7)
    item("xp:borderRight", "335,1,1,20", "#424448", 0.7)
    item("xp:trace", "0,21,225,1", "#D3C6F3", 0.8)
    item("xp:head", "224,1,1,20", "#D3C6F3", 1)
    T.isnil(by["xp:banked"], "the banked lane is not drawn while banked is unknown")

    -- Two vertical gradients split at round(0.32 x 22) = 7. SetGradient's first color is the
    -- bottom: top piece middle (bottom) to top stop, bottom piece bottom to middle stop.

    local top, bottom = by["xp:earnedTop"].grad, by["xp:earnedBottom"].grad
    T.eq(top[1] .. " " .. hex(top.from) .. " " .. hex(top.to), "VERTICAL #322E3F #3F394F", "upper fill")
    T.eq(bottom[1] .. " " .. hex(bottom.from) .. " " .. hex(bottom.to), "VERTICAL #1E1D26 #322E3F", "lower fill")
end)

T.test("primitives: XP draw list paints in the section 6 order by layer and sublevel", function()
    local by = xpList(FIXTURE)
    local rank = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }
    local function at(key) return rank[by[key].layer] * 100 + by[key].sub end
    local order = { "xp:track", "xp:rested", "xp:earnedTop", "xp:borderTop", "xp:trace", "xp:head" }
    for i = 2, #order do
        T.truthy(at(order[i - 1]) < at(order[i]), order[i - 1] .. " under " .. order[i])
    end
    T.eq(at("xp:earnedTop"), at("xp:earnedBottom"), "both fill pieces on one level")
    for _, side in ipairs({ "Bottom", "Left", "Right" }) do
        T.eq(at("xp:border" .. side), at("xp:borderTop"), "the whole ring on one level")
    end
end)

T.test("primitives: XP draw list at earned 0, full, with the edge off and on a thin bar", function()
    local zero = xpList({ e = 0, r = 3000, q = 0, max = 10000, known = false })
    T.isnil(zero["xp:trace"], "no trace at x 0")
    T.isnil(zero["xp:head"], "no head at x 0")
    T.isnil(zero["xp:earnedTop"], "no fill at x 0")
    T.eq(rect(zero["xp:rested"]), "0,0,101,22", "rested from x 0")
    T.truthy(zero["xp:borderTop"] and zero["xp:track"], "track and border stay")
    local full = xpList({ e = 10000, r = 3000, q = 0, max = 10000, known = false })
    T.eq(rect(full["xp:head"]), "335,1,1,20", "head clamped at W - 1")
    T.eq(rect(full["xp:trace"]), "0,21,336,1", "trace across")
    T.isnil(full["xp:rested"], "no room for rested")
    local off = xpList(FIXTURE, nil, nil, { edge = false })
    T.isnil(off["xp:trace"], "edge off: no trace")
    T.isnil(off["xp:head"], "edge off: no head")
    local small = xpList(FIXTURE, 280, 18)
    T.eq(rect(small["xp:earnedTop"]) .. " " .. rect(small["xp:earnedBottom"]), "0,0,188,6 0,6,188,12",
        "the split row is round(0.32 x 18) = 6")
end)

-- == XP draw list: the banked lane (xp contract 4.2, 4.3, 6, 9) ==

local KNOWN = { e = 6700, r = 6000, q = 1500, max = 10000, known = true }

T.test("primitives: XP draw list draws the known banked lane on the section 9 fixture", function()
    local by, hex = xpList(KNOWN)
    local it = by["xp:banked"]
    T.truthy(it, "the banked lane is drawn while banked is known")
    if not it then return end
    T.eq(rect(it), "225,12,50,10", "from the earned end, quest lane y 12, height 10, width 50")
    T.eq(hex(it.tint.a), "#9C8661", "the banked material in overlap")
    T.eq(it.alpha, 1, "opaque")
    T.eq(rect(by["xp:rested"]), "225,0,111,22", "rested unchanged under it")
    T.eq(by["xp:earnedTop"].w, 225, "banked never reads as earned")
end)

T.test("primitives: XP draw list paints banked after rested and before the earned fill", function()
    local by = xpList(KNOWN)
    local rank = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }
    local function at(key) return by[key] and rank[by[key].layer] * 100 + by[key].sub or -1 end
    T.truthy(at("xp:rested") < at("xp:banked"), "rested under banked")
    T.truthy(at("xp:banked") < at("xp:earnedTop"), "banked under the earned fill")
end)

T.test("primitives: XP draw list runs banked past rested's end in the same overlap material", function()
    local by, hex = xpList({ e = 6700, r = 1000, q = 3000, max = 10000, known = true })
    T.eq(rect(by["xp:rested"]), "225,0,34,22", "rested round(336 x 0.1) = 34")
    local it = by["xp:banked"]
    T.truthy(it, "banked drawn")
    if not it then return end
    T.eq(rect(it), "225,12,101,10", "banked round(336 x 0.3) = 101, past rested's end")
    T.eq(hex(it.tint.a), "#9C8661", "the overlap material over the track too")
end)

-- == XP draw list: Separate Lanes and intensity (xp contract 4.1, 4.2, 9) ==

T.test("primitives: XP draw list in Separate Lanes draws rested 12 high and banked in #957B54", function()
    local by, hex = xpList(KNOWN, nil, nil, { lanes = "split" })
    T.eq(rect(by["xp:rested"]), "225,0,111,12", "rested round(0.53 x 22) = 12")
    T.eq(hex(by["xp:rested"].tint.a), "#263541", "the rested material is the same")
    T.eq(rect(by["xp:banked"]), "225,12,50,10", "the quest lane as in overlap")
    T.eq(hex(by["xp:banked"].tint.a), "#957B54", "mix(track, banked, 0.75)")
end)

T.test("primitives: XP draw list at intensity 50 draws the half-strength stops", function()
    local by, hex = xpList(FIXTURE, nil, nil, nil, 50)
    local top, bottom = by["xp:earnedTop"].grad, by["xp:earnedBottom"].grad

    -- Track (9,10,11) toward earned (188,167,236) at f x 0.5: 0.15, 0.115 and 0.06, half up.

    T.eq(hex(top.to) .. " " .. hex(top.from) .. " " .. hex(bottom.from), "#24222D #1E1C25 #141319", "top, middle, bottom")
    T.eq(hex(bottom.to), hex(top.from), "the middle stop joins the two pieces")
    T.eq(hex(by["xp:rested"].tint.a), "#263541", "intensity leaves rested alone")
end)

T.test("primitives: XP draw list draws no banked item when unknown or zero wide", function()
    T.isnil(xpList(FIXTURE)["xp:banked"], "unknown")
    T.isnil(xpList({ e = 6700, r = 6000, q = 0, max = 10000, known = true })["xp:banked"], "a known zero")
    T.isnil(xpList({ e = 10000, r = 0, q = 1500, max = 10000, known = true })["xp:banked"], "full: no room")
end)

-- == XP motion (xp contract 4.6), one test per trigger row ==

local function snap(e, r, q, max, level, known, rep)
    return { e = e, r = r, q = q, max = max or 10000, level = level or 46, known = known ~= false, rep = rep or false }
end

local function motion(s, glide, on) return NS().Construct.XPMotion(s, glide or 1000, on) end

-- The eased value at fraction p of a glide.
local function eased(from, to, p) return from + (to - from) * (1 - (1 - p) ^ 3) end

T.test("XP motion: kill with rested glides e and r together on one clock", function()
    local m = motion(snap(4000, 6000, 0))
    T.truthy(m:Apply(snap(5000, 5000, 0), 0), "the driver runs")
    m:Frame(500)
    T.near(m.shown.e, eased(4000, 5000, 0.5), 1e-9, "e half way")
    T.near(m.shown.r, eased(6000, 5000, 0.5), 1e-9, "r half way on the same clock")
    T.falsy(m:Frame(1000), "both land and the driver stops")
    T.eq(m.shown.e, 5000)
    T.eq(m.shown.r, 5000)
end)

T.test("XP motion: rest gain and rest loss glide r alone", function()
    local m = motion(snap(4000, 1000, 0))
    m:Apply(snap(4000, 2000, 0), 0)
    T.isnil(m.tracks.e, "e unchanged, no track")
    m:Frame(250)
    T.near(m.shown.r, eased(1000, 2000, 0.25), 1e-9, "gain")
    m:Frame(1000)
    m:Apply(snap(4000, 500, 0), 2000)
    m:Frame(2500)
    T.near(m.shown.r, eased(2000, 500, 0.5), 1e-9, "loss")
end)

T.test("XP motion: quest complete applies known at once and grows q from 0", function()
    local m = motion(snap(4000, 0, 0, nil, nil, false))
    m:Apply(snap(4000, 0, 1500, nil, nil, true), 0)
    T.eq(m.shown.known, true, "known at once")
    T.eq(m.shown.q, 0, "q starts from 0")
    m:Frame(1000)
    T.eq(m.shown.q, 1500)
end)

T.test("XP motion: abandon glides q down", function()
    local m = motion(snap(4000, 0, 1500))
    m:Apply(snap(4000, 0, 500), 0)
    m:Frame(500)
    T.near(m.shown.q, eased(1500, 500, 0.5), 1e-9)
end)

T.test("XP motion: turn-in moves e up and q down on one clock", function()
    local m = motion(snap(4000, 0, 1500))
    m:Apply(snap(5500, 0, 0), 0)
    m:Frame(300)
    T.near(m.shown.e, eased(4000, 5500, 0.3), 1e-9, "e")
    T.near(m.shown.q, eased(1500, 0, 0.3), 1e-9, "q on the same clock")
    T.near(m.shown.e + m.shown.q, 5500, 1e-9, "the reward is counted once on every frame")
    m:Frame(1000)
    T.eq(m.shown.e .. " " .. m.shown.q, "5500 0")
end)

T.test("XP motion: a retarget restarts from the displayed value; an unchanged target keeps its clock", function()
    local m = motion(snap(0, 2000, 0))
    m:Apply(snap(5000, 1000, 0), 0)
    m:Frame(500)
    local shownE = m.shown.e
    m:Apply(snap(8000, 1000, 0), 500)
    T.eq(m.tracks.e.from, shownE, "e restarts from where it is drawn")
    T.eq(m.tracks.e.start, 500)
    T.eq(m.tracks.r.start, 0, "r's target did not change: its clock runs on")
end)

T.test("XP motion: rollover fills to the old requirement over 35%, then wraps and fills over 65%", function()
    local m = motion(snap(9000, 2000, 1000, 10000, 46))
    T.truthy(m:Apply(snap(500, 3000, 400, 11000, 47), 0))
    T.truthy(m.pending, "phase 1")
    T.eq(m.tracks.e.to, 10000, "e heads for the old requirement")
    T.eq(m.tracks.e.ms, 350, "35% of the glide")
    T.isnil(m.tracks.r, "rested keeps its displayed value")
    T.isnil(m.tracks.q, "banked keeps its displayed value")
    m:Frame(175)
    T.eq(m.shown.level, 46, "old level while filling")
    T.eq(m.shown.max, 10000, "old requirement while filling")
    T.truthy(m:Frame(350), "phase 1 ends and phase 2 runs")
    T.falsy(m.pending)
    T.eq(m.shown.level, 47, "new level at the wrap")
    T.eq(m.shown.max, 11000, "the real new requirement")
    T.eq(m.shown.e, 0, "e from 0")
    T.eq(m.shown.r, 3000, "rested takes its new value at once")
    T.eq(m.shown.q, 400, "banked takes its new value at once")
    T.eq(m.tracks.e.ms, 650, "65% of the glide")
    T.falsy(m:Frame(1000), "lands and stops")
    T.eq(m.shown.e, 500)
end)

T.test("XP motion: two or more levels snap, then fill", function()
    local m = motion(snap(9000, 2000, 0, 10000, 46))
    m:Apply(snap(700, 0, 0, 12000, 48), 0)
    T.falsy(m.pending, "no fill to the old requirement")
    T.eq(m.shown.level, 48)
    T.eq(m.shown.e, 0)
    T.eq(m.shown.r, 0, "the rest snaps")
    T.eq(m.tracks.e.ms, 1000, "the full glide")
    m:Frame(1000)
    T.eq(m.shown.e, 700)
end)

T.test("XP motion: an event during phase 1 replaces the destination; phase 1 continues", function()
    local m = motion(snap(9000, 2000, 1000, 10000, 46))
    m:Apply(snap(500, 3000, 400, 11000, 47), 0)
    m:Frame(100)
    local e = m.shown.e
    T.truthy(m:Apply(snap(900, 2800, 400, 11000, 47), 100))
    T.eq(m.pending.next.e, 900, "new destination")
    T.eq(m.pending.ms, 1000, "the stored glide is kept")
    T.eq(m.tracks.e.start, 0, "phase 1's clock is not reset")
    T.truthy(m.shown.e >= e, "old-level progress is not reset")
    m:Frame(350)
    T.eq(m.shown.level, 47)
    m:Frame(1000)
    T.eq(m.shown.e, 900, "lands on the replaced destination")
end)

T.test("XP motion: an event during phase 2 retargets; a further level starts a new rollover", function()
    local m = motion(snap(9000, 0, 0, 10000, 46))
    m:Apply(snap(500, 0, 0, 11000, 47), 0)
    m:Frame(350)
    m:Frame(500)
    local e = m.shown.e
    m:Apply(snap(2000, 0, 0, 11000, 47), 500)
    T.falsy(m.pending)
    T.eq(m.tracks.e.from, e, "retarget from the displayed value")
    m:Frame(700)
    m:Apply(snap(100, 0, 0, 12000, 48), 700)
    T.truthy(m.pending, "a new rollover")
    T.eq(m.tracks.e.to, 11000, "fills to this level's requirement")
end)

T.test("XP motion: banked unknown hides at once, also during rollover phase 1", function()
    local m = motion(snap(4000, 0, 1500))
    m:Apply(snap(4000, 0, 0, nil, nil, false), 0)
    T.eq(m.shown.known, false, "hidden at once")
    local g = NS().Construct.XPGeometry(336, 22, m.shown)
    T.eq(g.banked.w, 0, "no banked lane drawn")
    local r = motion(snap(9000, 0, 1500, 10000, 46))
    r:Apply(snap(200, 0, 1500, 11000, 47), 0)
    r:Frame(100)
    r:Apply(snap(200, 0, 0, 11000, 47, false), 100)
    T.truthy(r.pending, "still in phase 1")
    T.eq(r.shown.known, false, "hidden at once in phase 1")
    T.eq(NS().Construct.XPGeometry(336, 22, r.shown).banked.w, 0)
end)

T.test("XP motion: banked unknown on the event that starts a rollover hides at once", function()
    local m = motion(snap(9000, 0, 1500, 10000, 46))
    m:Apply(snap(4000, 0, 3000, 10000, 46), 0)
    T.truthy(m.tracks.q, "a banked glide is running")
    m:Apply(snap(200, 0, 0, 11000, 47, false), 100)
    T.truthy(m.pending, "phase 1")
    T.eq(m.shown.known, false, "hidden on entry")
    T.eq(m.shown.q, 0, "no stale banked value")
    T.isnil(m.tracks.q, "no banked track")
    T.eq(NS().Construct.XPGeometry(336, 22, m.shown).banked.w, 0, "no banked lane drawn")
    m:Frame(200)
    T.eq(m.shown.q, 0, "stays zero through phase 1")
end)

T.test("XP motion: banked unknown during phase 1 clears the value and the track", function()
    local m = motion(snap(9000, 0, 1500, 10000, 46))
    m:Apply(snap(200, 0, 1500, 11000, 47), 0)
    m:Frame(100)
    m:Apply(snap(200, 0, 0, 11000, 47, false), 100)
    T.truthy(m.pending, "still in phase 1")
    T.eq(m.shown.known, false)
    T.eq(m.shown.q, 0, "displayed banked is zero")
    T.isnil(m.tracks.q, "no banked track")
end)

T.test("XP motion: banked known returning during phase 1 shows at once and lands at the wrap", function()
    local m = motion(snap(9000, 0, 0, 10000, 46, false))
    m:Apply(snap(200, 0, 0, 11000, 47, false), 0)
    m:Frame(100)
    m:Apply(snap(200, 0, 800, 11000, 47, true), 100)
    T.truthy(m.pending, "still in phase 1")
    T.eq(m.shown.known, true, "known at once")
    T.eq(m.shown.q, 0, "q grows from 0, never a stale value")
    m:Frame(350)
    T.falsy(m.pending, "wrapped")
    T.eq(m.shown.q, 800, "the new banked value at the wrap")
end)

T.test("XP motion: phase 2 uses the glide stored at the rollover, not a later one", function()
    local m = motion(snap(9000, 0, 0, 10000, 46), 1000)
    m:Apply(snap(500, 0, 0, 11000, 47), 0)
    T.eq(m.pending.ms, 1000, "glide stored on entry")
    m:Frame(100)
    T.truthy(m:SetMotion(true, 2000), "the glide changes mid phase 1")
    m:Apply(snap(600, 0, 0, 11000, 47), 150)
    T.eq(m.pending.ms, 1000, "a new event keeps the stored glide")
    T.eq(m.pending.next.e, 600, "and replaces the destination")
    m:Frame(350)
    T.falsy(m.pending)
    T.eq(m.tracks.e.ms, 650, "65% of the stored 1000 ms")
    m:Frame(1000)
    T.eq(m.shown.e, 600)
end)

T.test("XP motion: a reputation switch applies at once and clears the tracks", function()
    local m = motion(snap(4000, 0, 0))
    m:Apply(snap(5000, 0, 0), 0)
    T.falsy(m:Apply(snap(1200, 0, 0, 3000, 60, true, true), 100), "no driver")
    T.eq(next(m.tracks), nil, "tracks cleared")
    T.eq(m.shown.e, 1200)
    T.eq(m.shown.rep, true)
end)

T.test("XP motion: reputation gain at the cap glides within the standing", function()
    local m = motion(snap(1200, 0, 0, 3000, 60, true, true))
    T.truthy(m:Apply(snap(1800, 0, 0, 3000, 60, true, true), 0))
    m:Frame(500)
    T.near(m.shown.e, eased(1200, 1800, 0.5), 1e-9)
end)

T.test("XP motion: motion off sets values at once and stops a running glide", function()
    local m = motion(snap(4000, 0, 0), 1000, false)
    T.falsy(m:Apply(snap(5000, 0, 0), 0), "off: no driver")
    T.eq(m.shown.e, 5000)
    local g = motion(snap(4000, 0, 0), 0)
    T.falsy(g:Apply(snap(6000, 0, 0), 0), "glide 0: no driver")
    T.eq(g.shown.e, 6000)
    local run = motion(snap(9000, 0, 0, 10000, 46))
    run:Apply(snap(500, 0, 0, 11000, 47), 0)
    run:Frame(100)
    T.falsy(run:SetMotion(false), "a running rollover stops")
    T.eq(run.shown.level, 47)
    T.eq(run.shown.e, 500, "the latest snapshot")
    T.falsy(run.pending)
end)

-- == Authored snap, endpoint snapping, pixel lengths (unit and timing contracts 3) ==

T.test("primitives: authored content, endpoint snapping and logical lengths", function()
    local G = NS().Geometry
    T.near(G.PxPerUnit(0.64, 1440), 1.2, 1e-12)
    T.near(G.PxPerUnit(0.5333, 1440), 0.9999375, 1e-12)
    T.eq(G.Authored(13, 0.64, 1440), 13, "factor 1.0 at 0.64")
    T.eq(G.Authored(13, 0.5333, 1440), 11, "13 x 0.8333")
    T.eq(G.Authored(17, 0.5333, 1440), 14)
    T.eq(G.Authored(11, 0.5333, 1440), 9, "the XP tag size")
    T.near(G.Logical(2, 0.64, 1440), 1.6667, 1e-4, "2 px at 0.64")
    T.near(G.Logical(2, 0.5333, 1440), 2.0001, 1e-4, "2 px at 0.5333")
    T.eq(G.Snap(2.5), 3)
    T.eq(G.Snap(-0.5), 0)

    -- Settings contract 4.5.4 at 0.5333: the 22.5-unit entry lands on 22 or 23 px by position.

    local k = 0.5333333333333333
    local a0, a1, al = G.SnapSpan(56.6667, 79.1667, k, 1440)
    T.eq(a0 .. " " .. a1 .. " " .. al, "57 79 22")
    local b0, b1, bl = G.SnapSpan(129.1667, 151.6667, k, 1440)
    T.eq(b0 .. " " .. b1 .. " " .. bl, "129 152 23")
    local _, mid = G.SnapSpan(0, 10.4, 0.64, 1440)
    local nextStart = G.SnapSpan(10.4, 20, 0.64, 1440)
    T.eq(mid, nextStart, "adjacent spans share their snapped endpoint")
end)

-- == Signature, tracer and head (unit 4.4, timing-power 4.2 and 4.4) ==

T.test("primitives: unit signature rectangles at 0.64 and 0.5333", function()
    local C = NS().Construct
    local rows = {
        { 348, 40, 0.64, false, "0,0,139,2", "0,0,2,13" },
        { 348, 40, 0.64, true, "209,0,139,2", "346,0,2,13" },
        { 300, 32, 0.64, false, "0,0,120,2", "0,0,2,11" },
        { 70, 21, 0.64, false, "0,0,28,2", "0,0,2,7" },
        { 290, 33, 0.5333, false, "0,0,116,2", "0,0,2,11" },
        { 290, 33, 0.5333, true, "174,0,116,2", "288,0,2,11" },
        { 250, 27, 0.5333, false, "0,0,100,2", "0,0,2,9" },
        { 58, 17, 0.5333, false, "0,0,23,2", "0,0,2,6" },
    }
    for _, r in ipairs(rows) do
        local run, leg, paint = C.UnitSignature(r[1], r[2], r[3], 1440, r[4])
        local tag = ("%dx%d at %s%s"):format(r[1], r[2], r[3], r[4] and " mirrored" or "")
        T.eq(rect(run), r[5], tag .. " run")
        T.eq(rect(leg), r[6], tag .. " leg")
        T.eq(#paint, 2, tag .. " paints two pieces")
        T.eq(paint[2].y, 2, tag .. " the leg's paint starts below the shared corner")
        T.eq(paint[1].w * paint[1].h + paint[2].w * paint[2].h, run.w * run.h + leg.w * leg.h - 4,
            tag .. " the corner square once")
    end
end)

T.test("primitives: timing signature, tracer and head rectangles", function()
    local C = NS().Construct
    local function sig(W, Href, scale)
        local run, leg = C.TimingSignature(W, Href, scale, 1440)
        return rect(run) .. " " .. rect(leg)
    end
    T.eq(sig(348, 24, 0.64), "0,0,139,2 0,0,2,8", "detached cast")
    T.eq(sig(172, 12, 0.64), "0,0,69,2 0,0,2,4", "swing lane")
    T.eq(sig(348, 12, 0.64), "0,0,139,2 0,0,2,4", "single swing")
    T.eq(select(2, C.TimingSignature(290, 24, 0.5333, 1440)).h, 6, "detached cast leg at 0.5333 (G governs)")
    local function shell(W, H, p)
        local s = C.TimingShell(W, H, p)
        return s.headX .. " " .. rect(s.tracer) .. " " .. rect(s.head)
    end
    T.eq(shell(348, 24, 0.38), "132 0,22,132,2 130,1,2,22", "cast at 38%")
    T.eq(shell(172, 12, 0.18), "31 0,10,31,2 29,1,2,10", "main hand at 18%")
    T.eq(shell(172, 12, 0.5), "86 0,10,86,2 84,1,2,10", "off hand at 50%")
    T.eq(shell(290, 20, 0.38), "110 0,18,110,2 108,1,2,18", "cast at 0.5333")
    local zero = C.TimingShell(348, 24, 0)
    T.isnil(zero.tracer, "nothing at progress 0")
    T.isnil(zero.head)
    T.eq(rect(C.TimingShell(348, 24, 1).head), "346,1,2,22", "the head inside the bar at 1")
    T.eq(rect(C.TimingShell(348, 24, 1.5).fill), "0,0,348,24", "progress clamps")
    local rev = C.TimingShell(348, 24, 0.38, 2, true)
    T.eq(rect(rev.fill) .. " " .. rect(rev.tracer) .. " " .. rect(rev.head),
        "216,0,132,24 216,22,132,2 216,1,2,22", "reversed reflects x' = W - x - w")
    T.eq(rect(C.TimingShell(348, 24, 1 / 348, 2).head), "0,1,1,22", "a head narrower than n")
end)

-- == Elastic on whole pixels (settings contract 4.5.4) ==

local function elastic(rows, from, to)
    local C = NS().Construct
    for _, r in ipairs(rows) do
        local top, bottom = C.ElasticSnap(r[1], from, to)
        T.eq(top .. " " .. bottom .. " " .. (bottom - top), r[2] .. " " .. r[3] .. " " .. r[4], "at " .. r[1] .. " ms")
        T.truthy(top >= math.min(from[1], to[1]) and bottom <= math.max(from[2], to[2]), "inside the union")
    end
end

T.test("primitives: Elastic example 1, move down", function()
    elastic({ { 0, 68, 95, 27 }, { 100, 68, 110, 42 }, { 200, 68, 155, 87 }, { 240, 68, 179, 111 },
              { 250, 71, 182, 111 }, { 300, 99, 182, 83 }, { 400, 141, 182, 41 }, { 500, 155, 182, 27 } },
        { 68, 95 }, { 155, 182 })
end)

T.test("primitives: Elastic example 2, move up", function()
    elastic({ { 0, 155, 182, 27 }, { 100, 130, 182, 52 }, { 200, 55, 182, 127 }, { 240, 14, 182, 168 },
              { 250, 10, 176, 166 }, { 300, 10, 130, 120 }, { 400, 10, 60, 50 }, { 500, 10, 37, 27 } },
        { 155, 182 }, { 10, 37 })
end)

T.test("primitives: Elastic example 3, retarget from the displayed span", function()
    local C = NS().Construct
    local top, bottom = C.ElasticSnap(200, { 68, 95 }, { 155, 182 })
    T.eq(top .. " " .. bottom, "68 155", "the span drawn at 200 ms")
    elastic({ { 0, 68, 155, 87 }, { 100, 63, 155, 92 }, { 200, 48, 155, 107 }, { 250, 39, 152, 113 },
              { 300, 39, 123, 84 }, { 400, 39, 80, 41 }, { 500, 39, 66, 27 } },
        { top, bottom }, { 39, 66 })
end)

T.test("primitives: Elastic scale check at 0.5333 and the bracket's top run", function()
    local C, G = NS().Construct, NS().Geometry
    local k = G.PxPerUnit(0.5333333333333333, 1440)
    local from = { G.Snap(56.6667 * k), G.Snap(79.1667 * k) }
    local to = { G.Snap(129.1667 * k), G.Snap(151.6667 * k) }
    T.eq(table.concat(from, " ") .. " " .. table.concat(to, " "), "57 79 129 152", "snapped rest spans")
    local top, bottom = C.ElasticSnap(240, from, to)
    T.eq(top .. " " .. bottom, "57 150", "the 240 ms frame between snapped spans")
    T.eq(C.BracketRun(7, 115), 48, "48 at the reference")
    T.eq(C.BracketRun(G.Snap(7 / 1.2), 115 / 1.2), 40, "40 at 0.5333")
end)

-- == Porcelain field (unit 4.2, meter 4.3) ==

T.test("primitives: the Porcelain health field's reference values", function()
    local Style = NS().Style
    local c = Style.PorcelainSource(22)
    T.eq(c, 40, "brightness 22 gives #282828")
    for _, r in ipairs({ { 255, 0, 17, 20.25 }, { 255, 31, 21, 21.65 }, { 255, 63, 16, 19.9 }, { 0, 31, 20, 21.3 },
                         { 511, 31, 20, 21.3 } }) do
        local ch = Style.PorcelainChannel(c, Style.PorcelainTone(r[1] / 511, r[2] / 63, "fill"), 55)
        T.eq(ch, r[3], ("channel at (%d, %d)"):format(r[1], r[2]))
        T.near(22 + (ch - 22) * 0.35, r[4], 1e-9, "composited at 0.35 over #161616")
    end
end)

T.test("primitives: the Porcelain meter field's fill and track values", function()
    local Style = NS().Style
    local mage, track = Style.Bytes("69CCF0"), 0x4A
    for _, r in ipairs({ { 0.5, 0, 0.7849, "45 88 104", 0.46, 5 }, { 0.5, 0.5, 0.9636, "56 108 127", 0.76, 8 },
                         { 0.5, 1, 0.7349, "42 82 97", 0.64, 7 }, { 0, 0.5, 0.9228, "53 104 122", 0.64, 7 } }) do
        local tag = ("(%s, %s)"):format(r[1], r[2])
        local tf, tb = Style.PorcelainTone(r[1], r[2], "fill"), Style.PorcelainTone(r[1], r[2], "back")
        T.near(tf, r[3], 5e-5, tag .. " fill tone")
        T.near(tb, r[5], 5e-5, tag .. " back tone")
        local fill = {}
        for j = 1, 3 do fill[j] = Style.PorcelainChannel(mage[j], tf, 55) end
        T.eq(table.concat(fill, " "), r[4], tag .. " Mage fill")
        T.eq(Style.PorcelainChannel(track, tb, 15), r[6], tag .. " track")
    end
end)
