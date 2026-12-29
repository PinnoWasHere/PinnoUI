local stub = require("stub")

-- The material's orientation at run time (docs/tasks/p1-material-orient.yaml): the angle's side
-- and the fill's origin set apart at each paint, a second cut with its own size and lean, and
-- the gradient's direction and the underline's ends as settable values.

-- == Construct: two ends, each its own cut and lean ==

local ns
local function NS()
    if not ns then
        local _
        _, ns = stub.LoadPlugin({ module = true })
    end
    return ns
end

local function corners(poly)
    local out = {}
    for _, p in ipairs(poly) do out[#out + 1] = p[1] .. "," .. p[2] end
    return table.concat(out, " ")
end

T.test("orient: the cast strip's two-cut polygons, Player and Target", function()
    local C = NS().Construct
    T.eq(corners(C.Chassis(198, 14, 5, false, { tail = { cut = 4 } })), "5,0 198,0 194,14 0,14",
        "Player: 5 px on the top left, 4 px on the bottom right")
    T.eq(corners(C.Chassis(198, 14, 5, true, { tail = { cut = 4 } })), "0,0 193,0 198,14 4,14",
        "Target: 5 px on the top right, 4 px on the bottom left")
    T.eq(corners(C.Chassis(198, 14, 5, false, { tail = { cut = 4, lean = "top" } })), "5,0 194,0 198,14 0,14",
        "a tail leaning to the top")
    T.eq(corners(C.Chassis(198, 14, 5, false, { lean = "bottom" })), "0,0 198,0 198,14 5,14",
        "the angle on the bottom corner")
    T.eq(corners(C.Chassis(198, 14, 5, false, { tail = { cut = 0 } })), corners(C.Chassis(198, 14, 5)),
        "a tail of 0 is a square end")
end)

T.test("orient: a two-cut border covers the length of the line it is centered on times its size", function()
    local C = NS().Construct
    for _, case in ipairs({ { 198, 14, 5, false, { tail = { cut = 4 } } }, { 198, 14, 5, true, { tail = { cut = 4 } } },
        { 120, 30, 10, false, { lean = "bottom", tail = { cut = 8, lean = "top" } } } }) do
        local W, H, cut, mirror, shape = unpack(case)
        for _, size in ipairs({ 1.25, 1.5, 3 }) do
            local poly = require("ring_scan").center(C, W, H, cut, size, mirror, shape)
            local perim = 0
            for i = 1, #poly do
                local p, q = poly[i], poly[i % #poly + 1]
                perim = perim + math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
            end
            local area = 0
            for _, r in ipairs(C.BorderRing(W, H, cut, size, mirror, shape)) do area = area + r.w * r.h * r.a end
            T.near(area, perim * size, 1e-6, corners(poly) .. " at " .. size)
        end
    end
end)

T.test("orient: the identity stroke's ends follow the chassis, or are inset as set", function()
    local C = NS().Construct
    local function ends(W, H, cut, o)
        o.host, o.identity = "m", { kind = "underline", weight = 1.5, alpha = 0.78, inset = 2.5, span = o.span }
        local lo, hi = math.huge, -math.huge
        for _, it in ipairs(C.MaterialStrokes(W, H, cut, o)) do
            if it.key:find("underline") then lo, hi = math.min(lo, it.x), math.max(hi, it.x + it.w) end
        end
        return lo .. "," .. hi
    end
    T.eq(ends(198, 14, 5, { shape = { tail = { cut = 4 } } }), "5,194", "Player cast: between the two cuts")
    T.eq(ends(198, 14, 5, { mirror = true, shape = { tail = { cut = 4 } } }), "5,193",
        "Target cast, mirrored: inset by the angle at both ends by default")
    T.eq(ends(198, 14, 5, { mirror = true, span = "chassis", shape = { tail = { cut = 4 } } }), "4,193",
        "Target cast, chassis: between the two cuts")
    T.eq(ends(70, 24, 8, { span = "inset" }), "8,62", "unmirrored, inset as set")
    T.eq(ends(70, 24, 8, { mirror = true, span = "chassis" }), "0,62", "mirrored, the chassis's ends as set")
end)

-- The standard normal's cumulative share (Abramowitz and Stegun 7.1.26).
local function phi(z)
    local t = 1 / (1 + 0.3275911 * math.abs(z) / math.sqrt(2))
    local e = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t
        * math.exp(-z * z / 2)
    return z >= 0 and 0.5 + e / 2 or 0.5 - e / 2
end

-- The bivariate standard normal's share below h and k at correlation rho (Plackett's reduction).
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

local function soft(t)
    t = math.max(0, math.min(1, t))
    return phi(-(2 * t - 1) * 3)
end

-- The value the pieces draw at x, y, with the count of pieces holding it.
local function drawn(pieces, x, y)
    local v, n = 0, 0
    for _, p in ipairs(pieces) do
        if x > p.x and x < p.x + p.w and y > p.y and y < p.y + p.h then
            n = n + 1
            local s, t = (x - p.x) / p.w, (y - p.y) / p.h
            local c = p.coords
            local u = (c[1] * (1 - t) + c[3] * t) * (1 - s) + (c[5] * (1 - t) + c[7] * t) * s
            local w = (c[2] * (1 - t) + c[4] * t) * (1 - s) + (c[6] * (1 - t) + c[8] * t) * s
            local function z(q) return -(2 * math.max(0, math.min(1, q)) - 1) * 3 end
            if p.kind == "fill" then v = 1 elseif p.kind == "edge" then v = soft(u) else v = phi2(z(u), z(w), p.wedge / 10) end
        end
    end
    return v, n
end

-- The blur of convex quad poly (clockwise from the top left, top and bottom flat) moved ox, oy
-- at x, y: the integral over its rows of each row's blurred span.
local function blurred(poly, s, ox, oy, x, y)
    local top, bottom = poly[1][2] + oy, poly[3][2] + oy
    local tall, total, steps = bottom - top, 0, 600
    local db = tall / steps
    for i = 0, steps - 1 do
        local b = top + (i + 0.5) * db
        local f = (b - top) / tall
        local xl = poly[1][1] + (poly[4][1] - poly[1][1]) * f + ox
        local xr = poly[2][1] + (poly[3][1] - poly[2][1]) * f + ox
        local g = math.exp(-((y - b) / s) ^ 2 / 2) / (s * math.sqrt(2 * math.pi))
        total = total + g * (phi((xr - x) / s) - phi((xl - x) / s)) * db
    end
    return total
end

local function inside(poly, x, y)
    for i = 1, #poly do
        local p, q = poly[i], poly[i % #poly + 1]
        if (q[1] - p[1]) * (y - p[2]) - (q[2] - p[2]) * (x - p[1]) < 0 then return false end
    end
    return true
end

T.test("orient: a two-cut soft outline is the chassis's blur, outside the chassis, one piece per point", function()
    local C = NS().Construct
    local worst = 0
    for _, case in ipairs({
        { 120, 30, 10, false, { tail = { cut = 10 } }, 4, 0, 0, 0 },
        { 120, 30, 10, true, { tail = { cut = 10 } }, 4, 3, 2, 2 },
        { 120, 30, 10, false, { lean = "bottom", tail = { cut = 10, lean = "top" } }, 5, 0, 3, 3 },
        { 198, 14, 4.6, false, { tail = { cut = 4.6 } }, 3, 0, 2, 1 },
        { 198, 14, 4.6, true, { tail = { cut = 4.6 } }, 3, 0, 0, 1 },

        -- The cast's own cuts sit between the wedge images' steps of 0.1 (rho 0.34 and 0.27).

        { 198, 14, 5, false, { tail = { cut = 4 } }, 3, 0, 2, 1, 0.03 },
        { 198, 14, 5, true, { tail = { cut = 4 } }, 3, 0, 0, 1, 0.03 },
    }) do
        local W, H, cut, mirror, shape, sd, ox, oy, spread, tol = unpack(case)
        tol = tol or 0.006
        local s = C.BlurSigma(sd)
        local pieces = assert(C.SoftOutline(W, H, cut, s, ox, oy, spread, mirror, shape), "pieces")
        local body = C.Chassis(W, H, cut, mirror, shape)
        local grown = spread > 0 and C.Offset(body, spread) or body
        local lc, _, rc = C.Ends(cut, mirror, shape)
        local R = 3 * s
        local what = ("%s sigma %g moved %g, %g grown %g"):format(corners(body), sd, ox, oy, spread)
        for y = -R - 6, H + R + 6, 1.37 do
            for x = -R - 6, W + R + 6, 1.53 do
                local v, n = drawn(pieces, x, y)
                T.truthy(n <= 1, what .. (": %d pieces overlap at %.2f, %.2f"):format(n, x, y))
                local inBox = x > 0 and x < W and y > 0 and y < H
                if inBox and x >= 2 * lc and x <= W - 2 * rc then
                    T.eq(n, 0, what .. (": no piece inside the chassis past the masks at %.2f, %.2f"):format(x, y))
                end
                if not (inBox and inside(body, x, y)) then
                    local want = blurred(grown, s, ox, oy, x, y)
                    worst = math.max(worst, math.abs(v - want))
                    if math.abs(v - want) > tol then
                        error(("%s: %.2f, %.2f draws %.4f, the blur is %.4f"):format(what, x, y, v, want), 0)
                    end
                end
            end
        end
    end
    T.truthy(worst > 0, "compared")
end)

-- == Render: the material flipped at paint time ==

local function load()
    local _
    _, ns = stub.LoadPlugin({ module = true, before = function() stub.SetScreen(5120, 1440, 0.64) end })
    local bar = CreateFrame("StatusBar", nil, UIParent)
    bar:SetSize(368 / 1.2, 30 / 1.2)
    bar:SetFrameLevel(10)
    return ns, bar
end

local function point(region, i)
    local p, rel, rp, x, y = region:GetPoint(i)
    return { p = p, rel = rel, rp = rp, x = x, y = y }
end

local function chassis(m)
    return { m.well, m.fill, m.lo, m.hi, m.ghost, m.glow[1], m.glow[2], m.glow[3], m.grain }
end

-- Every chassis texture and soft piece wears n masks.
local function maskCounts(m, n, what)
    for i, t in ipairs(chassis(m)) do T.eq(t:GetNumMaskTextures(), n, what .. ": chassis texture " .. i) end
    for _, layer in ipairs({ m.bloom, m.shadow }) do
        for i = 1, #layer.pool do T.eq(layer.pool[i]:GetNumMaskTextures(), n, what .. ": soft piece " .. i) end
    end
end

local function sideOf(mk) return point(mk, 1).p == "TOPRIGHT" and "right" or "left" end

T.test("orient: the angle's side flips at paint time, both ways, the fill left alone", function()
    local N, bar = load()
    local S = N.Media.SHAPES
    local m = N.Render.Material(bar)
    N.Render.MaterialPaint(m, {})
    maskCounts(m, 1, "built")
    N.Render.MaterialPaint(m, { side = "right" })
    for _, mk in ipairs(m.masks) do
        T.eq(sideOf(mk), "right", "the masks on the right end")
        T.eq(point(mk, 2).p, "BOTTOMRIGHT")
        T.eq(mk:GetTexture(), S.slantMirror[32], "the top-right image")
    end
    T.eq(sideOf(m.underMask), "right", "the outside mask follows")
    T.eq(m.underMask:GetTexture(), S.slantOutMirror[32])
    T.falsy(bar:GetReverseFill(), "the fill still grows from the left")
    T.eq(point(m.past, 1).p .. ">" .. point(m.past, 1).rp, "TOPLEFT>TOPRIGHT", "the clip still past the fill's right edge")
    T.eq(#m.masks, 3, "no mask made")
    maskCounts(m, 1, "side right")
    local C = N.Construct
    T.eq(m.bloom.used, #C.SoftOutline(368, 30, 10, C.BlurSigma(5), 0, 0, 3, true), "the bloom turned over")
    local border = 0
    for key in pairs(m.view.jk) do if key:find("^mat:border") then border = border + 1 end end
    T.eq(border, #C.BorderRing(368, 30, 10, 1.5, true), "the border turned over")
    N.Render.MaterialPaint(m, { side = "left" })
    for _, mk in ipairs(m.masks) do
        T.eq(sideOf(mk), "left", "back on the left")
        T.eq(mk:GetTexture(), S.slant[32], "the top-left image")
    end
    T.eq(m.underMask:GetTexture(), S.slantOut[32])
    maskCounts(m, 1, "side left again")
    T.eq(m.bloom.used, #C.SoftOutline(368, 30, 10, C.BlurSigma(5), 0, 0, 3), "the bloom back")
end)

T.test("orient: the fill's origin flips at paint time, both ways, the angle left alone", function()
    local N, bar = load()
    local m = N.Render.Material(bar)
    N.Render.MaterialPaint(m, { mode = "both" })
    N.Render.MaterialPaint(m, { mode = "both", fillFrom = "right" })
    T.eq(bar:GetReverseFill(), true, "the bar fills from the right")
    T.eq(m.split:GetReverseFill() and m.ghostBar:GetReverseFill(), true, "so do its helpers")
    T.eq(point(m.split, 1).p, "TOPRIGHT", "the Both helper from the right end")
    T.near(m.split:GetWidth(), bar:GetWidth() * 0.32, 1e-9, "the middle stop at 68% from the fill's left")
    local tl, br = point(m.past, 1), point(m.past, 2)
    T.eq(tl.p .. ">" .. tl.rp .. "," .. br.p .. ">" .. br.rp, "TOPRIGHT>TOPLEFT,BOTTOMLEFT>BOTTOMLEFT",
        "the clip from the fill's left edge to the bar's left end")
    T.eq(point(m.lo, 2).rp, "BOTTOMLEFT", "the low piece ends on the helper's free edge")
    T.eq(point(m.glow[1], 1).p .. ">" .. point(m.glow[1], 1).rp, "TOPRIGHT>TOPLEFT", "the vibrancy reaches left")
    T.eq((m.glow[2]:GetTexCoord()), 1, "its image turned over")
    T.rgb({ m.glow[2]:GetVertexColor() }, N.Style.R1.both[1], "in the leading edge's color")
    for _, mk in ipairs(m.masks) do T.eq(sideOf(mk), "left", "the angle stays on the left") end
    maskCounts(m, 1, "fill right")
    N.Render.MaterialPaint(m, { mode = "both", fillFrom = "left" })
    T.eq(bar:GetReverseFill(), false, "back from the left")
    T.eq(m.split:GetReverseFill() or m.ghostBar:GetReverseFill(), false, "the helpers too")
    T.eq(point(m.split, 1).p, "TOPLEFT")
    T.near(m.split:GetWidth(), bar:GetWidth() * 0.68, 1e-9)
    tl = point(m.past, 1)
    T.eq(tl.p .. ">" .. tl.rp, "TOPLEFT>TOPRIGHT", "the clip past the fill's right edge")
    T.eq(point(m.glow[1], 1).p, "TOPLEFT", "the vibrancy reaches right")
    T.eq(point(m.past, 1).rel, m.fill, "anchored to the fill, never to a width")
    maskCounts(m, 1, "fill left again")
end)

T.test("orient: opts.mirror is the starting value of both; a paint can undo either", function()
    local N, a = load()
    local b = CreateFrame("StatusBar", nil, UIParent)
    b:SetSize(368 / 1.2, 30 / 1.2)
    local built = N.Render.Material(a, { id = "built", mirror = true })
    local painted = N.Render.Material(b, { id = "painted" })
    N.Render.MaterialPaint(built, {})
    N.Render.MaterialPaint(painted, { side = "right", fillFrom = "right" })
    for i = 1, 3 do
        T.eq(sideOf(built.masks[i]) .. built.masks[i]:GetTexture(), sideOf(painted.masks[i]) .. painted.masks[i]:GetTexture(),
            "mask " .. i)
    end
    T.eq(tostring(a:GetReverseFill()), tostring(b:GetReverseFill()), "the fill's origin")
    T.eq(point(built.past, 1).p, point(painted.past, 1).p, "the clip")
    T.eq(built.bloom.used, painted.bloom.used, "the bloom")
    T.deq({ built.fill:GetVertexColor() }, { painted.fill:GetVertexColor() })
    N.Render.MaterialPaint(built, { side = "left" })
    T.eq(sideOf(built.masks[1]), "left", "the built mirror's angle moved")
    T.eq(a:GetReverseFill(), true, "its fill still from the right")
end)

T.test("orient: a second cut makes one tail mask a frame, kept and moved, never stacked", function()
    local N, bar = load()
    local S = N.Media.SHAPES
    bar:SetSize(198 / 1.2, 14 / 1.2)
    local m = N.Render.Material(bar)
    N.Render.MaterialPaint(m, { cut = 5, border = { size = 1.25 } })
    T.isnil(m.tails, "no second cut, no tail masks")
    N.Render.MaterialPaint(m, { cut = 5, tail = { cut = 4 }, border = { size = 1.25 } })
    T.eq(#m.tails, 3, "one tail mask for each frame")
    maskCounts(m, 2, "two cuts")
    for _, mk in ipairs(m.tails) do
        T.eq(sideOf(mk), "right", "the tail on the right end")
        T.eq(mk:GetTexture(), S.slantBR[16], "cutting the bottom right corner")
        T.near(mk:GetWidth(), N.Geometry.Px(bar, 8), 1e-9, "twice its 4 px cut wide")
    end
    T.eq(m.tailUnder:GetTexture(), S.slantOutBR[16], "the outside of the tail")
    for _, mk in ipairs(m.masks) do T.eq(mk:GetTexture(), S.slant[16], "the angle still the top left") end
    local C = N.Construct
    local shape = { tail = { cut = 4 } }
    T.eq(m.bloom.used, #C.SoftOutline(198, 14, 5, C.BlurSigma(5), 0, 0, 3, false, shape), "the two-cut bloom")
    local border = 0
    for key in pairs(m.view.jk) do if key:find("^mat:border") then border = border + 1 end end
    T.eq(border, #C.BorderRing(198, 14, 5, 1.25, false, shape), "the two-cut border")

    -- The Target's strip: the same masks moved to the other ends.

    N.Render.MaterialPaint(m, { cut = 5, side = "right", tail = { cut = 4 }, border = { size = 1.25 } })
    for _, mk in ipairs(m.tails) do
        T.eq(sideOf(mk), "left", "the tail on the left end")
        T.eq(mk:GetTexture(), S.slantBL[16], "cutting the bottom left corner")
    end
    for _, mk in ipairs(m.masks) do T.eq(mk:GetTexture(), S.slantMirror[16], "the angle on the top right") end
    T.eq(sideOf(m.tailUnder), "left")
    maskCounts(m, 2, "flipped")
    T.eq(m.bloom.used, #C.SoftOutline(198, 14, 5, C.BlurSigma(5), 0, 0, 3, true, shape), "the Target's bloom")
    N.Render.MaterialPaint(m, { cut = 5, side = "right", tail = { cut = 4, lean = "top" } })
    T.eq(m.tails[1]:GetTexture(), S.slant[16], "a tail leaning to the top")
    N.Render.MaterialPaint(m, { cut = 5, side = "right", lean = "bottom", tail = { cut = 4 } })
    T.eq(m.masks[1]:GetTexture(), S.slantBR[16], "the angle on the bottom corner")
    N.Render.MaterialPaint(m, { cut = 5 })
    for _, mk in ipairs(m.tails) do T.eq(mk:GetTexture(), N.Media.WHITE, "no second cut: the tail masks solid") end
    T.eq(m.tailUnder:GetTexture(), N.Media.WHITE)
    maskCounts(m, 2, "kept, not made again")
    N.Render.GlowMasked = false
    N.Render.MaterialPaint(m, { cut = 5 })
    for i = 1, 3 do T.eq(m.glow[i]:GetNumMaskTextures(), 0, "the test switch takes both masks off glow " .. i) end
    N.Render.GlowMasked = true
    N.Render.MaterialPaint(m, { cut = 5 })
    for i = 1, 3 do T.eq(m.glow[i]:GetNumMaskTextures(), 2, "and puts both back on glow " .. i) end
    N.Render.MaterialAway(m)
    for _, mk in ipairs(m.tails) do T.eq(mk:GetTexture(), N.Media.WHITE, "Away: the tail masks solid") end
end)

T.test("orient: the gradient's direction is its own value", function()
    local N, bar = load()
    local M, R = N.Style.M028, N.Style.R1
    local druid = M.classes.DRUID
    local m = N.Render.Material(bar)
    N.Render.MaterialPaint(m, { gradientFrom = "right" })
    local g = m.fill.__gradient
    T.rgb({ g[2].r, g[2].g, g[2].b }, druid[2], "the end at the left")
    T.rgb({ g[3].r, g[3].g, g[3].b }, druid[1], "the start at the right")
    T.rgb({ m.glow[2]:GetVertexColor() }, druid[1], "the leading edge at the right is the start")
    N.Render.MaterialPaint(m, { gradientFrom = "right", fillFrom = "right" })
    T.rgb({ m.glow[2]:GetVertexColor() }, druid[2], "filled from the right, the leading edge is the left's")
    N.Render.MaterialPaint(m, { mode = "both", gradientFrom = "right" })
    local lo, hi = m.lo.__gradient, m.hi.__gradient
    T.rgb({ lo[2].r, lo[2].g, lo[2].b }, druid[1], "Both turned over: the class start at the left")
    T.rgb({ hi[3].r, hi[3].g, hi[3].b }, R.both[1], "stop 0 at the right")
    T.near(m.split:GetWidth(), bar:GetWidth() * 0.32, 1e-9, "the middle stop at 32% from the fill's left")
    T.rgb({ m.glow[2]:GetVertexColor() }, R.both[1], "the vibrancy in the right end's color")
end)

T.test("orient: flips with secret health reach only the setters", function()
    local N, bar = load()
    local m = N.Render.Material(bar)
    local hp, max = stub.Secret(1500), stub.Secret(3200)
    N.Render.MaterialPaint(m, { mode = "both" })
    N.Render.MaterialValue(m, 0, max, hp)
    N.Render.MaterialGhost(m, hp)
    for _, v in ipairs({ { side = "right" }, { fillFrom = "right" }, { side = "right", fillFrom = "right", tail = { cut = 4 } },
        { fillFrom = "left" } }) do
        v.mode = "both"
        T.noerror(function() N.Render.MaterialPaint(m, v) end, "a flip after a secret value")
    end
    T.eq(bar:GetValue(), hp, "the bar holds the value as given")
end)

-- == Corrections from the independent review of 8ccadca ==

-- Every texture a two-cut material masks: the chassis textures with the frame each wears its
-- masks from, then each soft piece in the pools.
local function twoCut(N)
    local bar = CreateFrame("StatusBar", nil, UIParent)
    bar:SetSize(198 / 1.2, 14 / 1.2)
    bar:SetFrameLevel(10)
    local m = N.Render.Material(bar)
    return m, bar
end

local STRIP = { cut = 5, tail = { cut = 4 }, border = { size = 1.25 } }

local function frameOf(m)
    return { [m.well] = 1, [m.fill] = 1, [m.lo] = 1, [m.hi] = 1, [m.ghost] = 2, [m.glow[1]] = 2, [m.glow[2]] = 2,
        [m.glow[3]] = 2, [m.grain] = 3 }
end

-- Each chassis texture wears its frame's angle mask then its tail mask (the glow none when the
-- switch is off); each soft piece in use wears the outside mask then the tail's.
local function wornAll(m, what)
    local glowOff = not m.glowMasked
    for t, j in pairs(frameOf(m)) do
        local glow = t == m.glow[1] or t == m.glow[2] or t == m.glow[3]
        if glow and glowOff then
            T.eq(t:GetNumMaskTextures(), 0, what .. ": an unmasked glow quad wears none")
        else
            T.eq(t:GetNumMaskTextures(), 2, what .. ": a chassis texture of frame " .. j .. " wears two masks")
            T.eq(t:GetMaskTexture(1), m.masks[j], what .. ": its angle mask")
            T.eq(t:GetMaskTexture(2), m.tails[j], what .. ": its tail mask")
        end
    end
    for _, layer in ipairs({ m.bloom, m.shadow }) do
        for i = 1, layer.used do
            local t = layer.pool[i]
            T.eq(t:GetNumMaskTextures(), 2, what .. ": soft piece " .. i .. " wears two masks")
            T.eq(t:GetMaskTexture(1), m.underMask, what .. ": the outside mask")
            T.eq(t:GetMaskTexture(2), m.tailUnder, what .. ": the tail's outside mask")
        end
    end
end

local function bareAll(m, what)
    for t in pairs(frameOf(m)) do T.eq(t:GetNumMaskTextures(), 0, what .. ": a released chassis texture wears none") end
    for _, layer in ipairs({ m.bloom, m.shadow }) do
        for i = 1, #layer.pool do T.eq(layer.pool[i]:GetNumMaskTextures(), 0, what .. ": released soft piece " .. i) end
    end
end

T.test("orient: a two-cut release takes every mask off, the tails' too; each repaint puts each back once", function()
    local N = load()
    local m = twoCut(N)
    N.Render.MaterialPaint(m, STRIP)
    wornAll(m, "painted")
    local tails, under = { m.tails[1], m.tails[2], m.tails[3] }, m.tailUnder
    for round = 1, 3 do
        N.Render.MaterialAway(m)
        bareAll(m, "round " .. round .. " away")
        N.Render.MaterialPaint(m, STRIP)
        wornAll(m, "round " .. round .. " painted")
        for i = 1, 3 do T.eq(m.tails[i], tails[i], "round " .. round .. ": tail mask " .. i .. " kept, not made again") end
        T.eq(m.tailUnder, under, "round " .. round .. ": the tail's outside mask kept")
    end
end)

T.test("orient: the glow switch across releases and reuse keeps a two-cut glow's masks exact", function()
    local N = load()
    local m = twoCut(N)

    -- The tail made while the glow is unmasked: the glow wears neither, and takes both back.

    N.Render.GlowMasked = false
    N.Render.MaterialPaint(m, STRIP)
    wornAll(m, "tails made unmasked")
    N.Render.MaterialAway(m)
    bareAll(m, "away unmasked")
    N.Render.GlowMasked = true
    N.Render.MaterialPaint(m, STRIP)
    wornAll(m, "switched on after a release")
    N.Render.GlowMasked = false
    N.Render.MaterialPaint(m, STRIP)
    wornAll(m, "switched off while painted")
    N.Render.MaterialAway(m)
    bareAll(m, "away after switching off")
    N.Render.MaterialPaint(m, STRIP)
    wornAll(m, "reused unmasked")
    N.Render.GlowMasked = true
    N.Render.MaterialPaint(m, STRIP)
    wornAll(m, "switched on again")
    N.Render.MaterialAway(m)
    bareAll(m, "away masked")
end)

T.test("orient: a new effective scale with the same px size and values repaints both cuts and the soft outlines", function()
    local N = load()
    local G, C = N.Geometry, N.Construct
    local m, bar = twoCut(N)
    local r = { w = 198, h = 14, cut = 5, tail = { cut = 4 }, border = { size = 1.25 } }
    N.Render.MaterialPaint(m, r)
    bar:SetScale(1.25)
    bar:SetSize(198 / 1.5, 14 / 1.5)
    local w, h = G.SizePx(bar)
    T.near(w, 198, 1e-9, "the same 198 px wide")
    T.near(h, 14, 1e-9, "and 14 px tall")
    N.Render.MaterialPaint(m, r)
    for i = 1, 3 do
        T.near(m.masks[i]:GetWidth(), G.Px(bar, 10), 1e-9, "angle mask " .. i .. " 10 physical px")
        T.near(m.tails[i]:GetWidth(), G.Px(bar, 8), 1e-9, "tail mask " .. i .. " 8 physical px")
    end
    T.near(m.underMask:GetWidth(), G.Px(bar, 10), 1e-9, "the outside mask")
    T.near(m.tailUnder:GetWidth(), G.Px(bar, 8), 1e-9, "the tail's outside mask")
    local shape = { tail = { cut = 4 } }
    local bloom = C.SoftOutline(198, 14, 5, C.BlurSigma(5), 0, 0, 3, false, shape)
    local p = point(m.bloom.pool[1], 1)
    T.near(p.x, G.Px(bar, bloom[1].x), 1e-9, "the bloom placed at the new scale")
    T.near(point(m.bloom.pool[1], 2).x - p.x, G.Px(bar, bloom[1].w), 1e-9, "and sized at it")
    local sp = m.shadow.pool[1]
    T.truthy(sp and point(sp, 1).rel == bar, "the shadow on the bar")
    local shadow = C.SoftOutline(198, 14, 5, C.BlurSigma(N.Style.M028.shadow.sigma), 0,
        N.Style.M028.shadow.y, N.Style.M028.shadow.spread, false, shape)
    T.near(point(sp, 2).x - point(sp, 1).x, G.Px(bar, shadow[1].w), 1e-9, "the shadow sized at the new scale")
end)

-- The flash's textures as drawn: each key's anchor offset and size.
local function flashDrawn(m)
    local out = {}
    for key, t in pairs(m.flash.view.jk) do
        if t:IsShown() then
            local p = point(t, 1)
            out[#out + 1] = ("%s %.4f %.4f %.4f %.4f"):format(key:gsub("^[^:]*:", ""), p.x or 0, p.y or 0, t:GetWidth(),
                t:GetHeight())
        end
    end
    table.sort(out)
    return table.concat(out, "|")
end

T.test("orient: a side, lean or tail flip during a flash draws the flash on the new outline", function()
    local N, bar = load()
    stub.timeAnimations, stub.timeTimers = true, true
    local m = N.Render.Material(bar, { id = "live" })
    local twin = CreateFrame("StatusBar", nil, UIParent)
    twin:SetSize(368 / 1.2, 30 / 1.2)
    local fresh = N.Render.Material(twin, { id = "twin" })
    local o = { color = { 1, 0, 0 }, size = 2, time = 0.4 }
    N.Render.MaterialPaint(m, {})
    N.Render.MaterialFlash(m, "hit", o)
    stub.Advance(0.1)
    for _, v in ipairs({ { side = "right" }, { side = "right", lean = "bottom" }, { tail = { cut = 6 } },
        { side = "right", tail = { cut = 6, lean = "top" } } }) do
        N.Render.MaterialPaint(m, v)
        N.Render.MaterialPaint(fresh, v)
        N.Render.MaterialFlash(fresh, "hit", o)
        T.eq(flashDrawn(m), flashDrawn(fresh), "the running flash matches a fresh one on the new outline")
        T.truthy(m.flash.fade:IsPlaying(), "the fade runs on")
        T.eq(m.flash.kind, "hit")
    end
    N.Render.MaterialPaint(m, { w = 0, h = 30 })
    T.falsy(m.flash.kind or m.flash.view.layer:IsShown() or m.flash.fade:IsPlaying(), "no area: the flash ends")
    stub.timeAnimations, stub.timeTimers = nil, nil
end)

T.test("orient: a gradient from the right on a fill from the right, Both at an uneven stop", function()
    local N, bar = load()
    local M, R = N.Style.M028, N.Style.R1
    local druid = M.classes.DRUID
    local m = N.Render.Material(bar)
    N.Render.MaterialPaint(m, { mode = "both", gradientFrom = "right", fillFrom = "right", bothAt = 0.3 })
    T.eq(bar:GetReverseFill(), true, "the bar fills from the right")
    T.eq(point(m.split, 1).p, "TOPRIGHT", "the Both helper from the right end")
    T.near(m.split:GetWidth(), bar:GetWidth() * 0.3, 1e-9, "the middle stop 30% from the right end")
    local lo, hi = m.lo.__gradient, m.hi.__gradient
    T.rgb({ lo[2].r, lo[2].g, lo[2].b }, druid[1], "the class start at the left")
    T.rgb({ lo[3].r, lo[3].g, lo[3].b }, R.both[2], "the middle stop")
    T.rgb({ hi[2].r, hi[2].g, hi[2].b }, R.both[2])
    T.rgb({ hi[3].r, hi[3].g, hi[3].b }, R.both[1], "stop 0 at the right")
    T.eq(point(m.lo, 2).rp, "BOTTOMLEFT", "the low piece ends on the helper's free edge")
    T.rgb({ m.glow[2]:GetVertexColor() }, druid[1], "the vibrancy at the leading left edge takes the class start")
    N.Render.MaterialPaint(m, { mode = "both", gradientFrom = "right", fillFrom = "left", bothAt = 0.3 })
    T.near(m.split:GetWidth(), bar:GetWidth() * 0.7, 1e-9, "from the left, the same stop 70% along")
    T.rgb({ m.glow[2]:GetVertexColor() }, R.both[1], "the leading right edge takes stop 0")
end)
