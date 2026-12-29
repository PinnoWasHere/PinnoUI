local stub = require("stub")
local W = require("target_world")
require("former_look").Use()

-- The portrait's silhouette (docs/tasks/p3-portraits-review1.md findings 1 and 4, lower item 5):
-- 058-C-R2.html portraitTile's bevel is two corner cuts of b = min(5, s / 4), a six-vertex
-- outline, and the mirror swaps which corners are cut. The stroke and the masks both follow it.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

-- 058-C-R2.html line 83: the bevel path for side s, unmirrored and mirrored.
local function studyPath(s, mirror)
    local b = math.min(5, s / 4)
    if mirror then return { { 0, 0 }, { s - b, 0 }, { s, b }, { s, s }, { b, s }, { 0, s - b } } end
    return { { b, 0 }, { s, 0 }, { s, s - b }, { s - b, s }, { 0, s }, { 0, b } }
end

-- Whether polygon a is polygon b, the same vertices in the same turn from any start.
local function samePolygon(a, b, tol)
    if #a ~= #b then return false end
    for start = 1, #b do
        local ok = true
        for i = 1, #a do
            local p, q = a[i], b[(start + i - 2) % #b + 1]
            if math.abs(p[1] - q[1]) > (tol or 1e-9) or math.abs(p[2] - q[2]) > (tol or 1e-9) then ok = false; break end
        end
        if ok then return true end
    end
    return false
end

local function show(pts)
    local out = {}
    for _, p in ipairs(pts) do out[#out + 1] = "(" .. p[1] .. "," .. p[2] .. ")" end
    return table.concat(out, " ")
end

-- The share of pixel (x, y) the ring covers.
local function covered(ring, x, y)
    local a = 0
    for _, r in ipairs(ring) do
        if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then a = a + r.a end
    end
    return a
end

local function load(o)
    o = o or {}
    local DUI, ns = W.load({ target = o.target == nil and W.ally() or o.target or nil })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    if o.set then o.set(ns.mod.db.portraits) end
    ns.mod.db.portraits.enabled = true
    ns.Portrait.Apply()
    return DUI, ns
end

local function boxOf(inst)
    for _, p in ipairs(inst.Parts() or {}) do
        if p.Box then return p.Box(), p end
    end
end

T.test("portrait shape: the chassis is 058-C-R2's six-vertex bevel, both ways round", function()
    local _, ns = load({ portraits = false })
    local C = ns.Construct
    for _, s in ipairs({ 32, 24, 12 }) do
        local b = math.min(5, s / 4)
        local shape = { tail = { cut = b }, corner = true }
        local plain = C.Chassis(s, s, b, false, shape)
        T.truthy(samePolygon(plain, studyPath(s, false)), s .. " px: " .. show(plain))
        local mirrored = C.Chassis(s, s, b, true, shape)
        T.truthy(samePolygon(mirrored, studyPath(s, true)), s .. " px mirrored: " .. show(mirrored))
    end
    -- Without corner the same values slant across the whole end, as a bar's angle does.
    T.eq(#C.Chassis(32, 32, 5, false, { tail = { cut = 5 } }), 4)
end)

T.test("portrait shape: the drawn stroke and the masks follow the corner cuts", function()
    local _, ns = load()
    local C, S = ns.Construct, ns.Media.SHAPES
    local cases = { { inst = ns.Player.Production, mirror = false }, { inst = ns.Player.Target, mirror = true } }
    for _, case in ipairs(cases) do
        local f = case.inst.Frame()
        local box = boxOf(case.inst)
        local h = box.housing
        local k = f.px.k / REF
        local s = math.floor(32 * k + 0.5)
        local b = 5 * k
        T.eq(h.mirror, case.mirror, "mirrored on the left only")
        T.truthy(h.shape and h.shape.corner, "a corner shape")

        -- The outline the stroke is drawn on.

        local outline = C.Chassis(h.lastW, h.lastH, h.last.cut * k, h.mirror, h.shape)
        local want = case.mirror and { { 0, 0 }, { s - b, 0 }, { s, b }, { s, s }, { b, s }, { 0, s - b } }
            or { { b, 0 }, { s, 0 }, { s, s - b }, { s - b, s }, { 0, s }, { 0, b } }
        T.truthy(samePolygon(outline, want, 1e-9), "six vertices: " .. show(outline))

        -- The stroke's pixels: a cut corner is empty, a whole corner and a whole side are drawn.

        local ring = C.BorderRing(h.lastW, h.lastH, h.last.cut * k, 1.5 * k, h.mirror, h.shape)
        local cutTop = case.mirror and s - 1 or 0
        local wholeTop = case.mirror and 0 or s - 1
        near(covered(ring, cutTop, 0), 0, "the cut top corner holds no stroke")
        T.truthy(covered(ring, wholeTop, 0) > 0.5, "the whole top corner is stroked")
        local side = case.mirror and s - 1 or 0
        T.truthy(covered(ring, side, math.floor(s / 2)) > 0.4, "the side at mid height is straight and stroked")
        near(covered(ring, case.mirror and s - 3 or 2, math.floor(s / 2)), 0, "nothing slants across the side")

        -- Each mask sits on its corner alone: 2b wide, b tall, white past its rect.

        local px = f.px.k
        local top, low = case.mirror and "TOPRIGHT" or "TOPLEFT", case.mirror and "BOTTOMLEFT" or "BOTTOMRIGHT"
        local n = C.SlantSize(2 * b)
        local topImage = case.mirror and S.slantMirror[n] or S.slant[n]
        local lowImage = case.mirror and S.slantBL[n] or S.slantBR[n]
        local masks = { { mk = h.chassis, point = top, image = topImage }, { mk = h.tails[1], point = low, image = lowImage } }
        for _, m in ipairs(masks) do
            T.eq(select(1, m.mk:GetPoint(1)), m.point, "the mask on its corner")
            T.eq(m.mk:GetNumPoints(), 1, "one point: the mask does not stretch down the side")
            near(m.mk:GetWidth() * px, 2 * b, "2b wide", 1e-6)
            near(m.mk:GetHeight() * px, b, "b tall", 1e-6)
            T.eq(m.mk:GetTexture(), m.image, "the corner's slant")
            T.eq(m.mk.__wrap, "CLAMPTOWHITE", "white past its rect")
        end
        local worn = 0
        for i = 1, h.art:GetNumMaskTextures() do
            local m = h.art:GetMaskTexture(i)
            if m == h.chassis or m == h.tails[1] then worn = worn + 1 end
        end
        T.eq(worn, 2, "the art wears both")
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portrait shape: the bevel is min(cut, size / 4); square draws no cut", function()
    local _, ns = load({ set = function(p) p.playerSize = 12 end })
    local h = boxOf(ns.Player.Production).housing
    T.eq(h.last.cut, 3, "b = s / 4 at 12 px")
    ns.Daylight.SetOwn("portraits.shape", "square")
    T.eq(h.last.cut, 0)
    local f = ns.Player.Production.Frame()
    local s = math.floor(12 * f.px.k / REF + 0.5)
    T.eq(#ns.Construct.Chassis(s, s, 0, h.mirror, h.shape), 4, "a square")
end)

T.test("portrait shape: a housing saved at zero opacity still lays the art's corner masks", function()
    local _, ns = load({ set = function(p) p.housingAlpha = 0 end })
    local f = ns.Player.Production.Frame()
    local box, part = boxOf(ns.Player.Production)
    local h = box.housing
    T.isnil(h.well, "no well at zero")
    T.truthy(h.art and h.art:IsShown(), "the art draws")
    local b = 5 * f.px.k / REF
    local function laid()
        T.truthy(h.chassis:GetTexture() ~= ns.Media.WHITE, "the corner's slant, not a solid mask")
        near(h.chassis:GetWidth() * f.px.k, 2 * b, "laid 2b wide", 1e-6)
        near(h.chassis:GetHeight() * f.px.k, b, "laid b tall", 1e-6)
    end
    laid()
    part.Refresh()
    laid()
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portrait shape: HousingAny finds the tail's outside mask", function()
    local _, ns = load({ portraits = false })
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(40, 40)
    local h = ns.Render.Housing(frame, { id = "test:tail" })
    ns.Render.HousingPaint(h, { w = 40, h = 40, cut = 5, tail = { cut = 5 }, well = { alpha = 1 },
        border = { color = { 1, 1, 1 }, size = 1 }, glow = { alpha = 1, sigma = 3 } })
    T.truthy(h.tailUnder, "the tail's outside mask")
    T.truthy(ns.Render.HousingAny(h, function(r) return r == h.tailUnder end), "found")
end)
