local Scan = require("ring_scan")
local stub = require("stub")

-- Construction accents: Study 003 and 004-H geometry against the continuity package's
-- reference SVGs, the 004-F B reveal, and gradients through Render.Execute.

local ns
local function NS()
    if not ns then
        local _
        _, ns = stub.LoadPlugin({ module = true })
    end
    return ns
end

local function R(l, t, r, b) return { l = l, t = t, r = r, b = b } end

-- Items as "x,y,w,h" strings, for set comparison.
local function rects(list)
    local out = {}
    for _, it in ipairs(list) do out[("%d,%d,%d,%d"):format(it.x, it.y, it.w, it.h)] = it end
    return out
end

local function overlaps(it, B)
    return it.x < B.r and it.x + it.w > B.l and it.y < B.b and it.y + it.h > B.t
end

-- 003-pure.svg: health x30 y14 w280 h32, power y50 h8, cast y64 h4, L 65.
local S003 = { health = R(30, 14, 310, 46), power = R(30, 50, 310, 58), cast = R(30, 64, 310, 68) }

-- 004H-balanced-cadence.svg, one member at the origin: health 240x15, power y18 h3.
local M004 = { health = R(0, 0, 240, 15), power = R(0, 18, 240, 21) }

T.test("construct: 003 stack matches the reference paths", function()
    local C = NS().Construct
    local got = rects(C.Stack("h", S003, { length = 65 }))
    for _, want in ipairs({
        "29,13,1,18",   -- near leg, top to mid-health
        "30,13,65,1",   -- near foot along the top
        "310,31,1,28",  -- far leg, mid-health to the power's foot
        "245,58,65,1",  -- far foot back along the power's foot
        "29,46,39,1",   -- quiet: health foot
        "29,63,39,1",   -- quiet: cast head, near
        "252,63,59,1",  -- quiet: cast head, far
    }) do
        T.truthy(got[want], "has " .. want)
    end
end)

T.test("construct: 004-H member matches the reference paths", function()
    local C = NS().Construct
    local list = C.Member("m", M004, { length = 45, secondary = 0.82 })
    local got = rects(list)
    T.eq(got["-1,9,1,13"].alpha, 1, "primary leg, full")
    T.eq(got["0,21,45,1"].alpha, 1, "primary foot under the power")
    T.eq(got["240,-1,1,8"].alpha, 0.82, "secondary upper leg")
    T.eq(got["204,-1,36,1"].alpha, 0.82, "secondary top run")
    T.truthy(math.abs(got["240,9,1,5"].alpha - 0.656) < 1e-9, "segmented side at 80% of secondary")
    T.eq(got["240,18,1,4"].alpha, 0.82, "secondary lower leg")
    T.eq(got["204,21,36,1"].alpha, 0.82, "secondary lower run")
end)

T.test("construct: no stroke covers a body, and mirroring keeps the count", function()
    local C = NS().Construct
    local cast = { health = R(0, 0, 244, 30), power = R(0, 34, 244, 39), cast = R(0, 43, 244, 52) }
    for _, side in ipairs({ "left", "right" }) do
        for _, a in ipairs({ 0, 0.5, 1 }) do
            local list = C.Member("m", cast, { primary = side }, a)

            -- Mid-reveal the cast shows only down to the foot.

            local seen = { health = cast.health, power = cast.power,
                           cast = R(0, 43, 244, 43 + C.CastVisible(cast, a)) }
            for _, it in ipairs(list) do
                for _, B in pairs(seen) do T.falsy(overlaps(it, B), side .. " stroke clears bodies") end
            end
        end
        for _, it in ipairs(C.Stack("s", S003, { primary = side })) do
            for _, B in pairs(S003) do T.falsy(overlaps(it, B), side .. " stack stroke clears bodies") end
        end
    end
    T.eq(#C.Member("m", M004, { primary = "left" }), #C.Member("m", M004, { primary = "right" }))
end)

T.test("construct: the reveal moves the foot and uncovers the cast with it", function()
    local C = NS().Construct
    local F = { health = R(0, 0, 244, 30), power = R(0, 34, 244, 39), cast = R(0, 43, 244, 52) }
    T.eq(C.Foot(F, 0), 39, "rest under the power")
    T.eq(C.Foot(F, 1), 52, "full under the cast")
    T.eq(C.CastVisible(F, 0), 0)
    T.eq(C.CastVisible(F, 1), 9)
    T.eq(C.CastVisible(F, 0.5), C.Foot(F, 0.5) - 43, "the cast shows down to the foot")
    local prev = -1
    for i = 0, 10 do
        local f = C.Foot(F, i / 10)
        T.truthy(f >= prev, "the foot never moves back while opening")
        prev = f
    end
    T.eq(C.Foot(M004, 1), 21, "no cast: the foot stays under the power")
end)

T.test("construct: every weight pair keeps strokes apart, clear of bodies and joined at corners", function()
    local C = NS().Construct
    local stack = { health = R(20, 14, 368, 62), power = R(20, 64, 368, 70), cast = R(20, 78, 368, 86) }
    local member = { health = R(0, 0, 300, 40), power = R(0, 42, 300, 48), cast = R(0, 56, 300, 72) }
    for _, pair in ipairs({ { 1, 1 }, { 2, 1 }, { 2, 2 }, { 3, 2 }, { 3, 3 }, { 4, 2 }, { 4, 3 }, { 5, 3 } }) do
        local a = { weight = pair[1], weight2 = pair[2], length = 56 }
        for _, case in ipairs({ { C.Stack("s", stack, a), stack }, { C.Member("m", member, a, 0), member },
                                 { C.Member("m", member, a, 1), member } }) do
            local list, bodies = case[1], case[2]
            local tag = pair[1] .. "/" .. pair[2]
            for i, it in ipairs(list) do
                T.eq(it.x % 1 + it.y % 1 + it.w % 1 + it.h % 1, 0, tag .. " whole pixels")
                local A = R(it.x, it.y, it.x + it.w, it.y + it.h)
                for j = i + 1, #list do T.falsy(overlaps(list[j], A), tag .. " strokes never overlap") end
            end
            for _, B in pairs({ bodies.health, bodies.power }) do
                for _, it in ipairs(list) do T.falsy(overlaps(it, B), tag .. " clear of bodies") end
            end
        end

        -- The primary corner: the leg's columns and the foot's rows meet edge to edge.

        local list = C.Member("m", member, a, 0)
        local leg, foot
        for _, it in ipairs(list) do
            if it.alpha == 1 and it.w == pair[1] and it.x == -pair[1] then leg = it end
            if it.alpha == 1 and it.h == pair[1] and it.x == 0 and it.y == 48 then foot = it end
        end
        T.truthy(leg and foot, pair[1] .. " primary leg and foot found")
        T.eq(leg.x + leg.w, foot.x, "the foot starts where the leg ends")
        T.eq(leg.y + leg.h, foot.y + foot.h, "the leg covers the corner square")
        T.eq(foot.w, 56, "length unchanged by weight")
    end
end)

-- Two rects share an edge or overlap.
local function touches(A, B)
    return A.l <= B.r and B.l <= A.r and A.t <= B.b and B.t <= A.b
        and not ((A.l == B.r or B.l == A.r) and (A.t == B.b or B.t == A.b))
end

T.test("construct: 2/2 strokes are exterior and flush: every piece connects to a body edge", function()
    local C = NS().Construct
    local stack = { health = R(20, 14, 368, 62), power = R(20, 64, 368, 70), cast = R(20, 78, 368, 86) }
    local member = { health = R(0, 0, 300, 40), power = R(0, 42, 300, 48), cast = R(0, 56, 300, 72) }
    local cases = {
        { "player", C.Stack("p", stack, { weight = 2, weight2 = 2, length = 81 }), stack, 1 },
        { "target", C.Stack("t", stack, { weight = 2, weight2 = 2, length = 81, primary = "right" }), stack, 1 },
        { "party", C.Member("m", member, { weight = 2, weight2 = 2, length = 56 }, 0), member, 0 },
        { "party, cast open", C.Member("m", member, { weight = 2, weight2 = 2, length = 56 }, 1), member, 1 },
        { "party, mirrored", C.Member("m", member, { weight = 2, weight2 = 2, length = 56, primary = "right" }, 0), member, 0 },
    }
    for _, case in ipairs(cases) do
        local name, list, B = case[1], case[2], case[3]
        local bodies = { B.health, B.power }
        if case[4] == 1 then bodies[#bodies + 1] = B.cast end
        local rects = {}
        for i, it in ipairs(list) do rects[i] = R(it.x, it.y, it.x + it.w, it.y + it.h) end

        -- No stroke inside a body: thickness grows outward.

        for i, it in ipairs(list) do
            for _, b in ipairs(bodies) do T.falsy(overlaps(it, b), name .. " stroke " .. i .. " outside the bodies") end
        end

        -- Flush: each L (a leg and its run) touches a body edge; a run touches its leg.

        for i, A in ipairs(rects) do
            local ok = false
            for _, b in ipairs(bodies) do if touches(A, b) then ok = true end end
            for j, Bx in ipairs(rects) do if j ~= i and touches(A, Bx) then ok = true end end
            T.truthy(ok, name .. " stroke " .. i .. " is not floating")
        end
        local legs = 0
        for _, A in ipairs(rects) do
            for _, b in ipairs(bodies) do
                if (A.r == b.l or A.l == b.r) and A.t < b.b and b.t < A.b then legs = legs + 1 break end
            end
        end
        T.truthy(legs >= 2, name .. " has legs flush on a side edge")
    end
end)

T.test("construct: supporting strokes sit under the health, clear of the power, or not at all", function()
    local C = NS().Construct
    for _, gap in ipairs({ 2, 3, 4 }) do
        local m = { health = R(0, 0, 300, 38), power = R(0, 38 + gap, 300, 44 + gap) }
        for _, sw in ipairs({ 1, 2 }) do
            for _, side in ipairs({ "left", "right" }) do
                local base = #C.Member("m", m, { weight = 2, weight2 = 2, primary = side }, 0)
                local list = C.Member("m", m, { weight = 2, weight2 = 2, primary = side,
                                                support = { weight = sw, alpha = 0.6 } }, 0)
                local fits = sw <= gap - 1
                T.eq(#list, base + (fits and 1 or 0), ("gap %d, %d px: drawn only when it fits"):format(gap, sw))
                if fits then
                    local it = list[#list]
                    T.eq(it.y, 38, "flush under the health")
                    T.eq(it.h, sw)
                    T.truthy(it.y + it.h <= m.power.t - 1, "a pixel clear of the power")
                    T.eq(it.alpha, 0.6)
                    T.eq(side == "left" and it.x or it.x + it.w, side == "left" and 0 or 300, "starts at the primary edge")
                end
            end
        end
    end
end)

-- 007-C D1, D1-geometry.json: health 70 x 24, power y 26 h 3 (gap 2), 2/1 weight.
T.test("construct: 007 D1 Aligned Continuation matches the handoff's pixel paths", function()
    local C = NS().Construct
    local D = { health = R(0, 0, 70, 24), power = R(0, 26, 70, 29) }
    local list = C.Aligned("r", D, { weight = 2, weight2 = 1, secondary = 0.8, support = { weight = 1, alpha = 0.8 } })
    local got = rects(list)
    T.eq(#list, 5, "two corners of two pieces and one supporting line")
    T.eq(got["-2,-2,2,12"].alpha, 1, "primary leg: M-1 10 V-1, 2 px, rows -2..9")
    T.eq(got["0,-2,42,2"].alpha, 1, "primary run: H42 from the health's left edge, L = round(70 x 0.6)")
    T.eq(got["-1,19,1,11"].alpha, 0.8, "secondary leg: M-0.5 19 V29.5, rows 19..29")
    T.eq(got["0,29,42,1"].alpha, 0.8, "secondary run under the power")
    T.eq(got["0,24,25,1"].alpha, 0.8, "supporting line M0 24.5 H25, round(42 x 0.6)")
    for _, it in ipairs(list) do
        for _, B in pairs(D) do T.falsy(overlaps(it, B), "exterior: " .. it.key) end
    end
    local bare = C.Aligned("r", { health = D.health }, { weight = 2, weight2 = 1 })
    T.eq(rects(bare)["-1,14,1,11"] ~= nil, true, "no power: the secondary rises from the health's foot")
end)

T.test("construct: 007-G shell anchoring: corners outside the shell, supporting line on the bars", function()
    local C = NS().Construct
    local O = R(0, 0, 152, 70)
    local D = { health = R(3, 3, 149, 59), power = R(3, 61, 149, 67), outer = O }
    local list = C.Aligned("r", D, { weight = 2, weight2 = 1, secondary = 0.8, support = { weight = 1, alpha = 0.8 } })
    local got = rects(list)
    T.truthy(got["-2,-2,2,24"], "primary leg flush left of the shell, V = round(56 x 0.4) = 22 rows down")
    T.truthy(got["0,-2,88,2"], "primary run above the shell, L = round(146 x 0.6) = 88")
    T.truthy(got["-1,48,1,23"], "secondary leg rises V from the shell's foot")
    T.truthy(got["0,70,88,1"], "secondary run under the shell")
    T.truthy(got["3,59,53,1"], "supporting line on the health/power boundary")
    for _, it in ipairs(list) do
        if it.y ~= 59 then T.falsy(overlaps(it, O), "corner pieces never enter the shell: " .. it.key) end
        T.falsy(overlaps(it, D.health) or overlaps(it, D.power), "nothing on the bars")
    end
    local bare = C.Aligned("r", { health = R(3, 3, 149, 67), outer = O }, { weight = 2, weight2 = 1 })
    T.eq(#bare, 4, "no power: no supporting line")
end)

-- 008 F1-geometry.json: each surface's three SVG centerline paths as whole-pixel rects.
T.test("construct: 008 Integrated Cadence matches F1 for action, aura, bag and utility", function()
    local C = NS().Construct
    local cases = {
        { 36, 0.65, { "-2,13,2,25", "0,36,23,2", "13,-1,23,1", "36,-1,1,21", "36,26,1,11", "26,36,10,1" } },
        { 20, 0.45, { "-2,11,2,11", "0,20,9,2", "11,-1,9,1", "20,-1,1,12", "20,15,1,6", "16,20,4,1" } },
        { 24, 0.50, { "-2,12,2,14", "0,24,12,2", "12,-1,12,1", "24,-1,1,14", "24,17,1,8", "19,24,5,1" } },
    }
    for _, case in ipairs(cases) do
        local n = case[1]
        local list = C.Micro("i", R(0, 0, n, n), { reach = case[2] })
        local got = rects(list)
        T.eq(#list, 6, n .. " px: three paths of two pieces")
        for _, want in ipairs(case[3]) do T.truthy(got[want], n .. " px has " .. want) end
        for a2, it in ipairs(list) do
            T.falsy(overlaps(it, R(0, 0, n, n)), n .. " px: exterior, icon art untouched")
            for b2 = a2 + 1, #list do
                local o = list[b2]
                T.falsy(overlaps(it, R(o.x, o.y, o.x + o.w, o.y + o.h)), n .. " px: pieces apart")
            end
        end
    end
end)

T.test("construct: 008 motion spans and alphas follow Motion-spec", function()
    local C = NS().Construct
    local p = C.MicroPaths(36, 0.65)[1]
    local px = 0
    for _, r in ipairs(C.MicroSpan(p, 0, 1)) do px = px + (r.w > r.h and r.w or r.h) end
    T.eq(px, 25 + 23, "the whole primary is its leg then its run")
    local first = C.MicroSpan(p, 0, 0.25)
    T.eq(first[1].x, -2, "a quarter starts at the leg's top")
    T.eq(first[1].y, 13)
    local foot = C.MicroSpan(C.MicroPaths(36, 0.65)[3], 0.9, 1)
    T.eq(foot[1].x, 26, "the foot's run travels right to left, so its end is at the left")
    local s0, s1 = C.Traveling(0, 1000, 0, 0)
    T.eq(s0, -0.25); T.eq(s1, 0)
    T.isnil(C.Traveling(500, 1000, 0, 0), "past the first third the primary is dark")
    T.truthy(C.Traveling(500, 1000, 0, 1), "and the secondary lights")
    T.truthy(C.Additive(0, 1000, 0, 0, 1) < 1e-9, "dark at the pulse's start")
    T.truthy(math.abs(C.Additive(500, 1000, 0, 0, 1) - 1) < 1e-9, "full at the middle of the pulse")
    T.eq(C.Unfolding(0, 180, 0), 0)
    T.eq(C.Unfolding(180, 180, 2), 1, "complete restores the whole path")
end)

T.test("construct: Step reverses from where it is and never overshoots", function()
    local C = NS().Construct
    local a = C.Step(0, 1, 90, 180)
    T.eq(a, 0.5)
    a = C.Step(a, 0, 45, 180)
    T.eq(a, 0.25, "reverses from the current amount")
    T.eq(C.Step(0.9, 1, 1000, 180), 1)
    T.eq(C.Step(0.3, 1, 16, 0), 1, "motion off resolves at once")
    T.eq(C.Ease(0), 0)
    T.eq(C.Ease(1), 1)
    T.eq(C.Ease(0.5), 0.5)
end)

T.test("construct: concentration brightens the corner end only", function()
    local C = NS().Construct
    local list = C.Member("m", M004, { concentration = 1 })
    local got = rects(list)
    local foot = got["0,21,45,1"]
    T.eq(foot.grad[1], "HORIZONTAL")
    T.eq(foot.grad[2], 1, "corner end full")
    T.truthy(math.abs(foot.grad[3] - (1 - C.FALL)) < 1e-9, "far end dimmer")
    local top = got["204,-1,36,1"]
    T.eq(top.grad[3], 1, "a run leaving its corner leftward has the bright end at max")
    for _, it in ipairs(C.Member("m", M004, { concentration = 0 })) do
        T.eq(it.grad, nil, "pure: no gradient")
    end
end)

T.test("construct: Render.Execute draws a gradient item", function()
    local P = NS()
    local host = CreateFrame("Frame", nil, UIParent)
    local v = P.Render.NewView(host, { id = "m" })
    local list = P.Construct.Member("m", M004, { concentration = 1 })
    list.mode = "neutral"
    P.Render.Execute(v, list, { x = 0, y = 0 })
    local shown = 0
    for _, t in pairs(v.jk) do
        if t:IsShown() then shown = shown + 1 end
    end
    T.eq(shown, #list, "every item has a shown texture")
end)

-- == Study 009 (Reference-renderer.js in docs/evidence/study-009) ==

T.test("construct: panel layers follow Integrated Chromatic Separation", function()
    local C = NS().Construct
    -- The header is resolved from its contents: 11 + 2 x (3.5 + 3) = 24 (was a fixed 18).
    T.eq(C.PanelTop(), 34, "24 + 2 ledge + 2 hairline + 6, no gaps")
    T.eq(C.PanelTop("suspended", { corners = "exterior" }), 30, "a retired preset keeps its gaps (Lab history, exterior)")
    local back = C.Panel(0, 0, 286, 135, {})
    local got = {}
    for _, it in ipairs(back) do got[it.tint.a] = it end
    T.eq(got.body.h, 135)
    T.eq(got.header.h, 24)
    T.eq(got.ledge.y, 24)
    T.eq(got.ledge.h, 2)
    T.eq(got.gap.y, 26)
    T.eq(got.gap.h, 2)
    T.eq(got.accent.y, 26, "hairline right under the ledge")
    T.eq(got.accent.h, 2)
    T.near(got.accent.alpha, 0.8, 1e-9)
    T.near(got.body.alpha, 0.8, 1e-9)
end)

T.test("construct: header rules: curated by default, a set height clamped to its contents, fixed for chat", function()
    local C = NS().Construct
    T.eq(C.HeaderFloor(nil, {}), 15, "11 + 2 x 2")
    T.eq(C.HeaderNeed(nil, {}), 24, "11 + 2 x (3.5 + 3): the curated header keeps room for a 3 px corner")
    T.eq(C.HeaderNeed(nil, { weights = { primary = 4 } }), 26, "a heavier corner grows it: 11 + 2 x (3.5 + 4)")
    T.eq(C.HeaderNeed(nil, { weights = { primary = 1 } }), 24, "a lighter one keeps it")
    T.eq(C.HeaderHeight(nil, { header = 18 }), 24, "untouched: grown to the curated header")
    T.eq(C.HeaderHeight(nil, { header = 18, headerRule = "auto" }), 24)
    T.eq(C.HeaderHeight(nil, { header = 20, headerRule = "set" }), 20, "a set height above the floor applies exactly")
    T.eq(C.HeaderHeight(nil, { header = 12, headerRule = "set" }), 15, "below the floor: the floor")
    T.eq(C.HeaderHeight(nil, { header = 12, headerRule = "set", titleSize = 8, closeSize = 10 }), 14, "the close glyph counts")
    T.eq(C.HeaderHeight(nil, { header = 12, headerRule = "set", weights = { primary = 5 } }), 21, "the corner's weight counts")
    T.eq(C.HeaderHeight(nil, { header = 12, headerRule = "set", corners = "exterior" }), 12, "exterior corners take no header room")
    T.eq(C.HeaderHeight(nil, { header = 0, headerRule = "fixed" }), 0, "chat's fixed header unchanged")
    T.eq(C.PanelTop(nil, { header = 20, headerRule = "set" }), 20 + 2 + 2 + 6, "rows start under the set header")
end)

T.test("construct: panel corners sit inside, 2/2 px, primary at 40%, secondary at 48% of it, legs 19 and 13", function()
    local C = NS().Construct
    local B = R(0, 0, 286, 135)
    local _, inner = C.Panel(0, 0, 286, 135, { primary = "left" })
    local i = rects(inner)
    T.eq(#inner, 4, "two corners, a leg and a foot each")
    T.truthy(i["0,0,2,19"], "primary leg inside the left edge, 2 px, 19 px visible")
    T.truthy(i["2,0,112,2"], "primary foot inside the top: 2 + 112 = 114, 40% of 286")
    T.truthy(i["284,122,2,13"], "secondary leg inside the right edge, 2 px, 13 px visible")
    T.truthy(i["231,133,53,2"], "secondary foot inside the bottom: 53 + 2 = 55, 48% of the primary")
    for _, it in ipairs(inner) do
        T.truthy(it.x >= 0 and it.y >= 0 and it.x + it.w <= 286 and it.y + it.h <= 135, "every stroke inside the window")
    end
    local hd = C.HeaderHeight(nil, {})
    T.truthy(19 <= hd + 2 + 2, "the primary leg ends inside the header band, ledge and hairline: they meet it under the leg")

    -- A weight the player sets keeps the reach and the visible legs.
    local _, heavy = C.Panel(0, 0, 286, 135, { primary = "left", weights = { primary = 3, secondary = 2 } })
    local h = rects(heavy)
    T.truthy(h["0,0,3,19"] and h["3,0,111,3"], "3 px primary: same 19 px leg and 114 px run")
    T.truthy(h["284,122,2,13"] and h["231,133,53,2"], "2 px secondary as before")

    -- The 4/3 exterior construction.
    local E = { corners = "exterior", weights = { primary = 4, secondary = 3 } }
    local _, strokes = C.Panel(0, 0, 286, 135, { primary = "left", corners = E.corners, weights = E.weights })
    local s = rects(strokes)
    T.truthy(s["-4,-4,4,19"], "primary leg left of the panel, 15 px down")
    T.truthy(s["0,-4,114,4"], "primary foot above the top, 40% of 286")
    T.truthy(s["286,125,3,13"], "secondary leg right of the panel, 10 px up")
    T.truthy(s["231,135,55,3"], "secondary foot under the bottom, 48% of the primary")
    for _, it in ipairs(strokes) do T.falsy(overlaps(it, B), "no stroke enters the panel") end
    local _, mirrored = C.Panel(0, 0, 286, 135, { primary = "right", secondary2 = "left", corners = E.corners,
        weights = E.weights })
    local m = rects(mirrored)
    T.truthy(m["286,-4,4,19"] and m["172,-4,114,4"], "primary at the top right")
    T.truthy(m["-3,125,3,13"] and m["0,135,55,3"], "secondary at the bottom left")
end)

T.test("construct: Continuous Edge is two disjoint spans, 100% to the fill then 22%", function()
    local C = NS().Construct
    local e = C.MeterEdge(6, 29, 274, 0.5)
    T.eq(#e, 2)
    T.eq(e[1].w + e[2].w, 274)
    T.eq(e[2].x, e[1].x + e[1].w, "no gap, no overlap")
    T.eq(e[1].alpha, 1)
    T.near(e[2].alpha, 0.22, 1e-9)
    T.eq(#C.MeterEdge(6, 29, 274, 1), 1, "full: no remainder")
    local z = C.MeterEdge(6, 29, 274, 0)
    T.eq(#z, 1)
    T.near(z[1].alpha, 0.22, 1e-9)
    T.near(C.MeterEdge(6, 29, 274, 0.5, 0.5)[1].alpha, 0.5, 1e-9, "emphasis multiplies both")
end)

T.test("construct: Elastic stretches to the union by 48% and lands exactly, never overshooting", function()
    local C = NS().Construct
    T.near(C.EaseInOut(0.5), 0.5, 1e-6)
    T.eq(C.EaseInOut(0), 0)
    T.near(C.EaseInOut(1), 1, 1e-9)
    local from, to = { 0, 40 }, { 100, 160 }
    local l, r = C.Elastic(0, from, to)
    T.near(l, 0, 1e-9)
    T.near(r, 40, 1e-9)
    l, r = C.Elastic(500, from, to)
    T.eq(l, 100)
    T.eq(r, 160)
    local widest = 0
    for ms = 0, 500, 5 do
        l, r = C.Elastic(ms, from, to)
        T.truthy(l >= -1e-9 and r <= 160 + 1e-9 and l <= r, "inside the union at " .. ms)
        widest = math.max(widest, r - l)
    end
    T.truthy(widest > 150, "full expansion reaches the union")
    l, r = C.Elastic(250, to, from)
    T.truthy(l < 5 and r > 155, "reverse: near the union at mid-time")
end)

T.test("construct: 009-O weights: none gives the production panel; candidate C reinforces it", function()
    local C = NS().Construct
    -- Study 009-O is exterior-corner history.
    local back, strokes = C.Panel(0, 0, 300, 120, { preset = "suspended", corners = "exterior" })
    local back2, strokes2 = C.Panel(0, 0, 300, 120, { preset = "suspended", weights = {}, corners = "exterior" })
    T.eq(#back, #back2)
    for i, it in ipairs(back) do T.eq(it.y .. "/" .. it.h, back2[i].y .. "/" .. back2[i].h, "layer " .. i) end
    T.eq(#strokes, #strokes2)
    T.eq(C.PanelTop(), 24 + 2 + 2 + 6, "production top: the responsive 24 px header")
    T.eq(C.PanelTop("suspended", { weights = { primary = 2, secondary = 1, hairline = 1, hairlineAlpha = 0.75, ledge = 2 },
        corners = "exterior" }), 18 + 2 + 1 + 1 + 1 + 6, "009 as built")

    -- C: 3/2 exterior, 2 px hairline, gaps doubled (Suspended 2/2/2).
    local w = { primary = 3, secondary = 2, hairline = 2, gaps = { suspended = { 2, 2 } } }
    local b, s = C.Panel(0, 0, 300, 120, { preset = "suspended", weights = w, corners = "exterior" })
    local hair = b[5]
    T.eq(hair.y, 18 + 2 + 2, "hairline under the ledge and a 2 px gap")
    T.eq(hair.h, 2, "2 px hairline")
    T.eq(b[4].h, 2 + 2 + 2, "the gap band holds upper, hairline, lower")
    local thick = {}
    for _, it in ipairs(s) do thick[math.min(it.w, it.h)] = true end
    T.truthy(thick[3] and thick[2], "3 px primary and 2 px secondary strokes")
    T.eq(C.PanelTop("suspended", { weights = w, corners = "exterior" }), 18 + 2 + 2 + 2 + 2 + 6, "rows start below it")

    -- Stacking off: the body starts below the separation.
    local b3 = C.Panel(0, 0, 300, 120, { preset = "suspended", weights = { stack = false }, corners = "exterior" })
    T.eq(b3[1].y, 18 + 2 + 1 + 2 + 1, "body below the separation")
end)

T.test("construct: secondary reach can be its own share of the width", function()
    local C = NS().Construct
    local _, s1 = C.Panel(0, 0, 300, 120, { reach = 0.4, secondaryReach = 0.3 })
    local _, s2 = C.Panel(0, 0, 300, 120, { reach = 0.8, secondaryReach = 0.3 })
    local function longestBottom(list)
        local best = 0
        for _, it in ipairs(list) do if it.y >= 110 and it.w > best then best = it.w end end
        return best
    end
    -- Interior: the foot and the 2 px corner square under the leg make the run.
    T.eq(longestBottom(s1) + 2, 90, "30% of 300")
    T.eq(longestBottom(s2) + 2, 90, "the primary's reach does not move it")
end)

T.test("construct: a stack at 4/3/2 with a 3 px gap: far corner 3 px, middle stroke 2 px, 1 px clear", function()
    local C = NS().Construct
    local H, P = R(0, 0, 348, 48), R(0, 51, 348, 57)
    local list = C.Stack("p", { health = H, power = P }, { weight = 4, farWeight = 3, length = 81,
        support = { weight = 2, alpha = 0.8 } })
    local s = rects(list)
    T.truthy(s["-4,-4,4,29"] and s["0,-4,81,4"], "primary leg 4 px, left, from the top to the middle")
    T.truthy(s["348,25,3,35"], "far leg 3 px, right, from the middle past the power's foot")
    T.truthy(s["267,57,81,3"], "far foot 3 px under the power")
    local mid = s["-1,48,49,2"]
    T.truthy(mid, "middle stroke 2 px under the health, 60% of the reach")
    T.near(mid.alpha, 0.8, 1e-9)
    T.eq(P.t - (mid.y + mid.h), 1, "1 px clear above the power")
    local full = rects(C.Stack("p", { health = H, power = P }, { weight = 4, farWeight = 3, length = 81,
        support = { weight = 2, alpha = 1, reach = 1 } }))
    T.truthy(full["-1,48,81,2"], "reach 100%: the middle stroke runs the primary's length")
end)

-- == 009-P window surface ==

T.test("009-P surface: the unlit base replaces the body; nothing is lit", function()
    local C, M = NS().Construct, NS().Media
    local flat = C.Panel(0, 0, 200, 120, {})
    T.isnil(flat[1].file, "no surface: the flat 009 body")
    local base = C.Panel(0, 0, 200, 120, { surface = {}, background = 0.8 })
    T.eq(#base, #flat, "the neutral base alone, in the body's place")
    T.eq(base[1].file, M.SURFACE.base.left)
    T.eq(base[1].alpha, 0.8, "the base keeps the background multiplier")
    local stray = C.Panel(0, 0, 200, 120, { surface = { illumination = 1 }, background = 1 })
    T.eq(#stray, #flat, "an illumination field draws no light")
    for _, it in ipairs(stray) do T.truthy(it.tint.a ~= "light", "no light item") end
    local right = C.Panel(0, 0, 200, 120, { primary = "right", surface = {} })
    T.eq(right[1].file, M.SURFACE.base.right, "mirrored with the junction")
end)

T.test("009-P surface: a tinted header gives the separation step as translucent white and black", function()
    local C, L = NS().Construct, NS().Style
    local tints = L.SeparationTints()
    T.eq(tints.header.tint, "tintWhite", "header lighter than the body")
    T.eq(tints.gap.tint, "tintBlack", "gap darker")
    local P = L.PANEL
    local body = (P.body[1] + P.body[2] + P.body[3]) / 3
    local sep = L.Separation()
    local want = (sep.ledge[1] + sep.ledge[2] + sep.ledge[3]) / 3
    T.eq(math.floor((body + (1 - body) * tints.ledge.alpha) * 1000 + 0.5), math.floor(want * 1000 + 0.5),
        "over the flat body the tint gives the approved ledge")
    local b = C.Panel(0, 0, 200, 120, { surface = { header = "tint" }, tints = tints, support = 1 })
    local seen = {}
    for _, it in ipairs(b) do seen[it.tint.a] = (seen[it.tint.a] or 0) + 1 end
    T.truthy(seen.tintWhite and seen.tintBlack, "tints in place of fills")
    T.isnil(seen.header, "no opaque header fill")
end)

-- == Study 027 V2 material math ==

-- Every pixel a list of Cover rects paints, by "x,y", with its coverage; a pixel painted twice
-- fails.
local function pixels(list)
    local out = {}
    for _, it in ipairs(list) do
        for y = it.y, it.y + it.h - 1 do
            for x = it.x, it.x + it.w - 1 do
                local k = x .. "," .. y
                assert(out[k] == nil, "pixel " .. k .. " painted twice")
                out[k] = it.a or it.alpha
            end
        end
    end
    return out
end

T.test("construct: stroke rows cover a band's share of each row", function()
    local C = NS().Construct
    T.deq(C.StrokeRows(0, 1.25), { { -1, 0.625 }, { 0, 0.625 } }, "1.25 px on an edge: two rows at 0.625")
    T.deq(C.StrokeRows(27.5, 1.5), { { 26, 0.25 }, { 27, 1 }, { 28, 0.25 } }, "1.5 px centered on 27.5")
    T.deq(C.StrokeRows(0, 2), { { -1, 1 }, { 0, 1 } }, "the 2 px hit border: two full rows")
    T.deq(C.StrokeRows(5, 0), {}, "no width, no rows")
end)

T.test("construct: Cover paints each pixel once with the union's share", function()
    local C = NS().Construct
    local h = 0.625
    local got = pixels(C.Cover({ { 0, -h, 10 + h, h }, { 10 - h, -h, 10 + h, 4 + h } }))
    T.eq(got["0,-1"], h, "top band, outer row")
    T.eq(got["5,0"], h, "top band, inner row")
    T.eq(got["10,2"], h, "right band, outer column")
    T.near(got["10,-1"], h * h, 1e-12, "the outer corner pixel: the miter's square, once")
    T.near(got["9,0"], h + h - h * h, 1e-12, "the inner corner pixel: both bands' union, once")
    T.isnil(got["11,0"], "nothing past the band")
    local runs = C.Cover({ { 0, 0, 300, 2 } })
    T.eq(#runs, 1, "a whole-pixel band is one rect")
    T.eq(runs[1].w .. "x" .. runs[1].h, "300x2", "its size")
end)

T.test("construct: the V2 strokes on a 368 x 30 chassis", function()
    local C, R = NS().Construct, NS().Style.R1
    local I = R.identity
    local ident = { kind = "underline", weight = I.weight, alpha = I.alpha, inset = I.inset }
    local list = C.MaterialStrokes(368, 30, 10, { host = "m", border = { size = 1.25, alpha = 1 }, identity = ident })
    local border, line = {}, {}
    for _, it in ipairs(list) do
        T.eq(it.host, "m", "host")
        local into = it.tint.a == "matBorder" and border or line
        for y = it.y, it.y + it.h - 1 do
            for x = it.x, it.x + it.w - 1 do into[x .. "," .. y] = it.alpha end
        end
    end
    T.near(border["200,-1"], 1, 1e-9, "the top border fills the row over the edge")
    T.near(border["200,0"], 0.25, 1e-9, "and the rest of its 1.25 px is under it")
    T.near(border["200,29"], 1, 1e-9, "the bottom border fills the row over its edge")
    T.near(border["200,30"], 0.25, 1e-9, "and the rest is under it")
    T.near(border["367,15"], 1, 1e-9, "the right border fills the column left of its edge")
    T.near(border["368,-1"], 0.25, 1e-9, "the outer corner pixel: a full row by a quarter column, once")
    T.truthy(border["4,15"] or border["5,15"], "the angle's side is part of the outline (at x 5 on row 15)")
    T.isnil(border["200,15"], "nothing inside the ring")
    T.near(line["100,26"], 0.25 * 0.78, 1e-9, "underline row 26")
    T.near(line["100,27"], 0.78, 1e-9, "underline row 27")
    T.near(line["100,28"], 0.25 * 0.78, 1e-9, "underline row 28")
    T.isnil(line["9,27"], "the underline starts at the angle")
    T.near(line["367,27"], 0.78, 1e-9, "and runs to the end")
    local square = C.MaterialStrokes(368, 30, 0, { host = "m", border = { size = 2, alpha = 1 } })
    local px = pixels(square)
    T.eq(px["-1,15"], 1, "square end: a left band")
    T.eq(px["0,-1"], 1, "the 2 px hit border's outer row")
    T.eq(px["0,0"], 1, "and inner row")
    T.eq(#C.MaterialStrokes(368, 30, 10, { host = "m", border = { size = 1.25, alpha = 0 } }), 0, "alpha 0 draws nothing")
    T.eq(#C.MaterialStrokes(368, 30, 10, { host = "m", identity = { kind = "corner", weight = 1.5, alpha = 0.78,
        inset = 2.5 } }), 0, "corner brackets are retired (D3): no stroke")
end)

-- Every pixel of an identity stroke inside the chassis W x H, as the frozen renderer clips it.
local function inside(list, W, H)
    for _, it in ipairs(list) do
        if it.tint.a == "matIdentity" and (it.y < 0 or it.y + it.h > H or it.x < 0 or it.x + it.w > W) then
            return false, ("%d,%d %dx%d"):format(it.x, it.y, it.w, it.h)
        end
    end
    return true
end

T.test("construct: the identity stroke stays inside the chassis at every weight and height", function()
    local C = NS().Construct
    for _, kind in ipairs({ "underline", "spine" }) do
        for _, H in ipairs({ 5, 8, 12, 30, 60 }) do
            for _, w in ipairs({ 0.25, 1.5, 4, 8 }) do
                local list = C.MaterialStrokes(368, H, 10, { host = "m", identity = { kind = kind, weight = w, alpha = 1,
                    inset = 2.5 } })
                local ok, where = inside(list, 368, H)
                T.truthy(ok, kind .. " " .. w .. " px at h " .. H .. ": " .. tostring(where))
                T.truthy(#list > 0, kind .. " draws at h " .. H)
            end
        end
    end
    local px = pixels(C.MaterialStrokes(368, 30, 10, { host = "m", identity = { kind = "underline", weight = 8,
        alpha = 1, inset = 2.5 } }))
    T.eq(px["100,29"], 1, "an 8 px underline fills down to the last row")
    T.isnil(px["100,30"], "and stops there")
    local border = pixels(C.MaterialStrokes(368, 30, 10, { host = "m", border = { size = 8, alpha = 1 } }))
    T.eq(border["100,33"], 1, "the border is centered on the edge and not clipped, as the source draws it")
end)

-- The share of pixel x, y inside the ring between convex outlines outer and inner, by 32 x 32
-- samples (an independent count of the exact areas).
local function sampled(C, outer, inner, x, y)
    local function inside(pts, px, py)
        local sign
        for i = 1, #pts do
            local p, q = pts[i], pts[i % #pts + 1]
            local c = (q[1] - p[1]) * (py - p[2]) - (q[2] - p[2]) * (px - p[1])
            if c ~= 0 then
                local s = c > 0
                if sign == nil then sign = s elseif s ~= sign then return false end
            end
        end
        return true
    end
    local n = 0
    for i = 0, 31 do
        for j = 0, 31 do
            local px, py = x + (i + 0.5) / 32, y + (j + 0.5) / 32
            if inside(outer, px, py) and not (inner and inside(inner, px, py)) then n = n + 1 end
        end
    end
    return n / 1024
end

T.test("construct: a border of any thickness from 1 px fills a whole pixel along its sides, and keeps its thickness", function()
    local C = NS().Construct
    for _, size in ipairs({ 0.25, 0.75, 1, 1.25, 1.5, 1.75, 2, 2.25, 3, 4.5 }) do
        for _, offset in ipairs({ 0, 1, 1.5, -0.75 }) do
            for _, cut in ipairs({ 0, 10 }) do
                local px = pixels(C.MaterialStrokes(368, 30, cut, { host = "m", border = { size = size, alpha = 1, offset = offset } }))
                local top, sum = 0, 0
                for y = -8, 8 do
                    local a = px["200," .. y] or 0
                    top, sum = math.max(top, a), sum + a
                end
                local what = ("%s px at %s, cut %s"):format(size, offset, cut)
                T.near(top, math.min(1, size), 1e-9, what .. ": its strongest row")
                T.near(sum, size, 1e-9, what .. ": all its rows")
            end
        end
    end
end)

T.test("construct: a line fills the pixel its center lies in, moved by the least, the one before it on a pixel edge", function()
    local C = NS().Construct
    for _, c in ipairs({ { 0, 1, -1, 0 }, { 0, 1.25, -1, 0.25 }, { 30, 1.5, 29, 30.5 }, { 14.75, 1.25, 14, 15.25 }, { 15.25, 1.25, 14.75, 16 },
        { 2.5, 1.5, 1.75, 3.25 }, { 0, 2, -1, 1 }, { 0, 0.5, -0.5, 0 }, { 0.1, 0.5, 0, 0.5 }, { 2.45, 0.5, 2.2, 2.7 }, { 3, 0, 3, 3 },
        -- In a room, lo to hi: whole inside it, on a pixel that is.
        { 0, 1, 0, 1, lo = 0, hi = 8 }, { 0, 1.5, 0, 1.5, lo = 0, hi = 8 }, { 17, 1, 15, 16, lo = 0, hi = 16.75 }, { 27.5, 8, 21, 29, lo = 0, hi = 29 },
        { 5, 8, 1, 9, lo = 2, hi = 6 } }) do
        local a, b = C.Settle(c[1], c[2], c.lo, c.hi)
        local what = ("%s px at %s%s"):format(c[2], c[1], c.lo and (" in %s to %s"):format(c.lo, c.hi) or "")
        T.near(a, c[3], 1e-9, what .. ": from")
        T.near(b, c[4], 1e-9, what .. ": to")
    end
end)

T.test("construct: the border is the source's mitered outline, each pixel once, at every size and height", function()
    local C = NS().Construct
    local W, cut = 60, 10
    for _, size in ipairs({ 0.25, 1.25, 2, 4, 8 }) do
        for H = 20, 60, 10 do
            local list = C.MaterialStrokes(W, H, cut, { host = "m", border = { size = size, alpha = 1 } })
            local got = pixels(list)
            local outer, inner = Scan.outlines(C, W, H, cut, size)
            local what = size .. " px at h " .. H

            -- The outer miter at the angle's sharp corner sits on the bisector, past (0, H).

            local dx, dy = cut, -H
            local len = math.sqrt(dx * dx + dy * dy)
            local _, bottom = Scan.span(H, size)
            T.near(outer[4][2], bottom, 1e-9, what .. ": the sharp corner is mitered down to the bottom stroke's lower side")
            T.near(outer[4][1], (H - bottom) * cut / H - size / 2 * len / H, 1e-9, what .. ": and out to the angle's stroke")
            local x0, y0, x1, y1 = math.floor(outer[4][1]) - 2, -math.ceil(size) - 2, W + math.ceil(size) + 2, H + math.ceil(size) + 2
            for y = y0, y1 do
                for x = x0, x1 do
                    local want = sampled(C, outer, inner, x, y)
                    local have = got[x .. "," .. y] or 0
                    if math.abs(have - want) > 0.04 then
                        error(("%s: pixel %d,%d has %.4f, the outline covers %.4f"):format(what, x, y, have, want), 0)
                    end
                end
            end
            T.truthy(len > 0)
        end
    end
end)

-- The standard normal's cumulative share (Abramowitz and Stegun 7.1.26, within 1.5e-7).
local function phi(z)
    local t = 1 / (1 + 0.3275911 * math.abs(z) / math.sqrt(2))
    local e = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t
        * math.exp(-z * z / 2)
    return z >= 0 and 0.5 + e / 2 or 0.5 - e / 2
end

-- The soft outline's images as the generator bakes them, read continuously: a side's share at
-- image coordinate t, clamped to the image.
local function soft(t)
    t = math.max(0, math.min(1, t))
    return phi(-(2 * t - 1) * 3)
end

-- The bivariate standard normal's share below h and k at correlation rho (Plackett's reduction,
-- as the generator bakes the wedges).
local function phi2(h, k, rho)
    local base, n, total = phi(h) * phi(k), 64, 0
    if rho == 0 then return base end
    for i = 0, n do
        local r = rho * i / n
        local w = (i == 0 or i == n) and 1 or (i % 2 == 1 and 4 or 2)
        total = total + w * math.exp(-(h * h - 2 * h * k * r + k * k) / (2 * (1 - r * r))) / math.sqrt(1 - r * r)
    end
    return base + total * rho / (3 * n) / (2 * math.pi)
end

-- The value the pieces draw at x, y: the image of the one piece holding the point (bilinear in
-- its coords), with the count of pieces holding it.
local function drawn(pieces, x, y)
    local v, n = 0, 0
    for _, p in ipairs(pieces) do
        if x > p.x and x < p.x + p.w and y > p.y and y < p.y + p.h then
            n = n + 1
            local s, t = (x - p.x) / p.w, (y - p.y) / p.h
            local c = p.coords
            local u = (c[1] * (1 - t) + c[3] * t) * (1 - s) + (c[5] * (1 - t) + c[7] * t) * s
            local w = (c[2] * (1 - t) + c[4] * t) * (1 - s) + (c[6] * (1 - t) + c[8] * t) * s
            local function z(t) return -(2 * math.max(0, math.min(1, t)) - 1) * 3 end
            if p.kind == "fill" then v = 1 elseif p.kind == "edge" then v = soft(u) else v = phi2(z(u), z(w), p.wedge / 10) end
        end
    end
    return v, n
end

-- The blurred chassis (cut px angle, W by H, moved ox, oy) at x, y, Gaussian sigma s: the
-- integral over its rows of each row's blurred span, 600 steps.
local function blurred(W, H, cut, s, ox, oy, x, y)
    local top, bottom, total, steps = oy, H + oy, 0, 600
    local db = H / steps
    for i = 0, steps - 1 do
        local b = top + (i + 0.5) * db
        local xl = ox + cut * (bottom - b) / H
        local g = math.exp(-((y - b) / s) ^ 2 / 2) / (s * math.sqrt(2 * math.pi))
        total = total + g * (phi((W + ox - x) / s) - phi((xl - x) / s)) * db
    end
    return total
end

T.test("construct: the soft outline is the chassis's blur, outside the chassis, one piece per point", function()
    local C = NS().Construct
    local W, H, cut = 120, 30, 10
    local worst = 0
    for _, case in ipairs({ { 4, 0, 0, 0 }, { 2, 0, 0, 0 }, { 4, 3, 5, 0 }, { 4, -6, -4, 0 }, { 5, 0, 3, 2 },
        { 5, 0, 0, 3 } }) do
        local sd, ox, oy, spread = case[1], case[2], case[3], case[4]
        local s = C.BlurSigma(sd)
        local pieces = assert(C.SoftOutline(W, H, cut, s, ox, oy, spread), "pieces")
        local R = 3 * s
        local what = ("sigma %g moved %g, %g grown %g"):format(sd, ox, oy, spread)

        -- The grown chassis: the sides moved out by spread, the angle's side included.

        local L = math.sqrt(cut * cut + H * H)
        local sx = spread * (cut + L) / H
        local gH = H + 2 * spread
        local gW, gCut = W + spread + sx, cut * gH / H
        for y = -R - 8, H + R + 8, 1.37 do
            for x = -R - 8, W + R + 8, 1.53 do
                local v, n = drawn(pieces, x, y)
                T.truthy(n <= 1, what .. (": %d pieces overlap at %.2f, %.2f"):format(n, x, y))
                local inBox = x > 0 and x < W and y > 0 and y < H
                local inChassis = inBox and x > cut * (H - y) / H
                if inBox and x >= 2 * cut then
                    T.eq(n, 0, what .. (": no piece inside the chassis past the mask at %.2f, %.2f"):format(x, y))
                end
                if not inChassis then
                    local want = blurred(gW, gH, gCut, s, ox - sx, oy - spread, x, y)
                    worst = math.max(worst, math.abs(v - want))
                    if math.abs(v - want) > 0.006 then
                        error(("%s: %.2f, %.2f draws %.4f, the blur is %.4f"):format(what, x, y, v, want), 0)
                    end
                end
            end
        end
    end
    T.truthy(worst > 0, "compared")
    T.isnil(C.SoftOutline(W, H, cut, 0, 0, 0), "sigma 0 is none")
    local wedges, seen = {}, {}
    for _, p in ipairs(C.SoftOutline(W, H, cut, C.BlurSigma(4), 0, 0, 3)) do
        if p.kind == "corner" and not seen[p.wedge] then
            seen[p.wedge] = true
            wedges[#wedges + 1] = p.wedge
        end
    end
    table.sort(wedges)
    T.eq(table.concat(wedges, ","), "-3,0,3", "the angle's corners at rho -0.32 and 0.32, the square ones at 0")
    T.eq(C.SoftWedge(0.99), 9, "the widest wedge drawn")
    T.eq(C.SoftWedge(-0.96), -9)
end)

T.test("construct: a mirrored soft outline is the outline turned over left to right", function()
    local C = NS().Construct
    local W, H, cut, s = 250, 28, 9, C.BlurSigma(5)
    local plain = C.SoftOutline(W, H, cut, s, -4, 3, 2)
    local turned = C.SoftOutline(W, H, cut, s, 4, 3, 2, true)
    T.eq(#turned, #plain, "as many pieces")
    for y = -20, H + 20, 1.7 do
        for x = -20, W + 20, 2.3 do
            local a = drawn(turned, x, y)
            local b = drawn(plain, W - x, y)
            T.near(a, b, 1e-9, ("%.1f, %.1f"):format(x, y))
        end
    end
end)

T.test("construct: square corners of the soft outline are the exact product of their sides", function()
    local C = NS().Construct
    local s = C.BlurSigma(4)
    local pieces = C.SoftOutline(200, 40, 0, s, 0, 0)
    for _, pt in ipairs({ { 203, -3 }, { -2.5, 44 }, { 205, 45 }, { -4, -1 }, { 100, -6 }, { 210, 20 } }) do
        local v = drawn(pieces, pt[1], pt[2])
        T.near(v, blurred(200, 40, 0, s, 0, 0, pt[1], pt[2]), 2e-3, pt[1] .. ", " .. pt[2])
    end
end)

T.test("construct: a blur is drawn with the spread of the browser's three boxes", function()
    local C = NS().Construct
    T.near(C.BlurSigma(4), math.sqrt((2 * 63 + 80) / 12), 1e-12, "4 px: boxes 8, 8 and 9, sigma 4.14")
    T.near(C.BlurSigma(3), math.sqrt((2 * 35 + 48) / 12), 1e-12, "3 px: boxes 6, 6 and 7")
    T.near(C.BlurSigma(5), math.sqrt(3 * 80 / 12), 1e-12, "5 px (Study 028): three boxes of 9, sigma 4.47")
    T.near(C.BlurSigma(0.5), 0.5, 1e-12, "under a 2 px box: sigma itself")
end)

T.test("construct: the chassis and its border mirrored", function()
    local C = NS().Construct
    local m = C.Chassis(70, 24, 8, true)
    T.eq(m[2][1] .. "," .. m[1][1], "62,0", "the angle at the top right")
    local plain, turned = C.BorderRing(70, 24, 8, 1.5), C.BorderRing(70, 24, 8, 1.5, true)
    local function area(ring, fx)
        local a = 0
        for _, r in ipairs(ring) do
            if fx(r.x + r.w / 2) then a = a + r.w * r.h * r.a end
        end
        return a
    end
    T.near(area(turned, function(x) return x > 35 end), area(plain, function(x) return x < 35 end), 1e-9,
        "the angle's half turned over")
    local list = C.MaterialStrokes(70, 24, 8, { host = "m", mirror = true,
        identity = { kind = "underline", weight = 1.5, alpha = 0.78, inset = 2.5 } })
    local lo, hi = math.huge, -math.huge
    for _, it in ipairs(list) do
        if it.key:find("underline") then lo, hi = math.min(lo, it.x), math.max(hi, it.x + it.w) end
    end
    T.eq(lo .. "," .. hi, "8,62", "the underline from cut px in to the angle, as the reference's mirrored probe")
end)

T.test("construct: glow quads from a strength, with no dead zone", function()
    local C = NS().Construct
    T.isnil(C.GlowQuads(0, 30, 5.6), "strength 0 is no glow")
    local box = 3 * math.sqrt(2 * math.pi) / 4
    T.near(C.GlowQuads(46, 30, 5.6, 0.8).w, 0.8 * C.GlowQuads(46, 30, 5.6).w, 1e-12, "the reach scales")
    local one = C.GlowQuads(1, 30, 5.6)
    T.truthy(one, "strength 1 draws")
    T.near(one.sigma, 0.056, 1e-12, "sigma at 1")
    T.near(one.w, 1.5 * 0.056 * box, 1e-12, "under two-pixel boxes the spread follows sigma")
    local g = C.GlowQuads(46, 30, 5.6)
    T.near(g.sigma, 2.576, 1e-12, "sigma 2.58 at the curated 46")
    T.near(g.box, math.sqrt(24), 1e-12, "the browser's 5 px boxes at 46")
    T.near(g.w, 1.5 * math.sqrt(24), 1e-12, "the glow reaches 1.5 boxes")
    T.near(g.quads[1].h, g.w, 1e-12, "caps as tall as the reach")
    T.eq(g.quads[1].v1, 1, "a full cap shows the whole falloff")
    T.near(g.quads[2].h, 30 - 2 * g.w, 1e-12, "the middle fills the rest")
    T.eq(g.quads[2].v0 .. "," .. g.quads[2].v1, "1,1", "the middle at full strength")
    T.near(g.quads[3].y, 30 - g.w, 1e-12, "the bottom cap")
    T.eq(g.quads[3].v0, 1, "the bottom cap is the top one turned over")
    local full = C.GlowQuads(100, 30, 5.6)
    T.near(full.box, math.sqrt(120), 1e-12, "11 px boxes at 100")
    T.eq(full.quads[1].h, 15, "caps that would meet split the height")
    T.eq(full.quads[2].h, 0, "no middle")
    T.near(full.quads[1].v1, 15 / (1.5 * math.sqrt(120)), 1e-12, "the caps show part of the falloff")
    T.truthy(C.GlowQuads(95, 30, 5.6).quads[2].h > 0, "caps meet only at the top of the range at h 30")
end)

T.test("construct: slant image sizes and flash times", function()
    local C = NS().Construct
    T.eq(C.SlantSize(20), 16, "20 px: 16")
    T.eq(C.SlantSize(30), 32, "30 px: 32")
    T.eq(C.SlantSize(45.3), 64, "45 px: 64")
    T.eq(C.SlantSize(500), 128, "the largest image past its reach")
    T.near(C.FlashTime(2.8, 0.05), 0.95 / 2.8, 1e-12, "hit")
    T.near(C.FlashTime(2.6, 0.05), 0.95 / 2.6, 1e-12, "heal")
    T.eq(C.FlashTime(0, 0.05), 0, "no decay, no flash")
end)

T.test("construct: the soft outline of a chassis with a 45 degree corner keeps round the chassis", function()
    local C = NS().Construct
    local W, H, sigma, spread, drop = 368, 22, 1, 1.5, 2
    local out = C.SoftOutline(W, H, 5, sigma, 0, drop, spread, true, { corner = true })
    local reach = C.SOFT_REACH * sigma + spread + drop + 1e-6
    T.truthy(#out > 0)
    for i, p in ipairs(out) do
        T.truthy(p.x >= -reach and p.y >= -reach and p.x + p.w <= W + reach and p.y + p.h <= H + reach, "piece " .. i .. " stays by it")
        T.truthy(p.x + p.w <= 1e-6 or p.x >= W - 1e-6 or p.y + p.h <= 1e-6 or p.y >= H - 1e-6, "piece " .. i .. " is outside it")
    end
end)

local function area(pts)
    local sum = 0
    for i, p in ipairs(pts) do
        local q = pts[i % #pts + 1]
        sum = sum + p[1] * q[2] - q[1] * p[2]
    end
    return sum / 2
end

T.test("construct: the parts of a filled shape cover it whole, once, however deep its notches", function()
    local ns = NS()
    local comb = { { 0, 0 }, { 10, 30 }, { 20, 0 }, { 30, 30 }, { 40, 0 }, { 50, 30 }, { 60, 0 }, { 60, 40 }, { 0, 40 } }
    local shapes = { comb }
    for i, form in ipairs({ "balloon", "whisper", "burst", "parchment", "box", "panel" }) do
        for k = 1, 3 do shapes[#shapes + 1] = ns.BubbleShape.Of(form, { 90 * k, 60 * k }, 24 * k, "words " .. i .. k, k).pts end
    end
    for i, pts in ipairs(shapes) do
        local sum = 0
        for _, q in ipairs(ns.Construct.Cuts(pts, 0)) do
            local a = area({ q[1], q[2], q[4], q[3] })
            T.truthy(a >= -1e-6, i .. ": a part the right way round")
            sum = sum + a
        end
        T.near(sum, area(pts), 1e-3, i .. ": its area")
    end
end)
