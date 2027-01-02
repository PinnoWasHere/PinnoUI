local stub = require("stub")
local W = require("target_world")
local drawn = require("drawn")
local scan = require("secret_scan")
require("former_look").Use()

-- Review round 2 (docs/tasks/p3-portraits-review2.md): the secret check before a comparison
-- (1), a small bevel under a thick edge (2), guarded cleanup (5), a refused first mask (6), the
-- master switch in a fight (7), the Target preview's creature (8) and a bevel under 1 px (11).

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

local function load(o)
    o = o or {}
    local DUI, ns = W.load({ target = o.target == nil and W.ally() or o.target or nil, before = o.before })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    if o.set then o.set(ns.mod.db.portraits) end
    if o.portraits ~= false then
        ns.mod.db.portraits.enabled = true
        ns.Portrait.Apply()
    end
    return DUI, ns
end

local function partOf(inst)
    for _, p in ipairs(inst.Parts() or {}) do
        if p.Box then return p end
    end
end

-- The share of pixel (x, y) the ring covers.
local function covered(ring, x, y)
    local a = 0
    for _, r in ipairs(ring) do
        if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then a = a + r.a end
    end
    return a
end

-- 1. A secret is tested before any comparison: the shared scanner finds no read of the saved
-- value it cannot prove plain.

T.test("portraits review2 1: Portrait.Get and the snapshot test for a secret before comparing", function()
    for _, header in ipairs({ "function Portrait.Get(key)", "function Portrait.Take()" }) do
        local bad = scan.raw("portraits", "UnitFrames/Portrait.lua", header, { "Get()" })
        T.eq(table.concat(bad, "\n"), "", header)
    end
end)

-- 2. The inner outline drops a bevel the stroke uses up, so the ring keeps its middle empty.

T.test("portraits review2 2: a small bevel under a thick edge keeps the portrait's middle clear", function()
    local _, ns = load({ portraits = false })
    local C = ns.Construct
    local inner = C.Offset(C.Chassis(32, 32, 1, false, { corner = true, tail = { cut = 1 } }), -3)
    T.truthy(inner, "an inner outline")
    T.eq(#inner, 4, "the used-up bevels meet in square corners")
    local xs, ys = {}, {}
    for _, p in ipairs(inner) do xs[#xs + 1], ys[#ys + 1] = p[1], p[2] end
    table.sort(xs)
    table.sort(ys)
    near(xs[1], 3, "inner left")
    near(xs[4], 29, "inner right")
    near(ys[1], 3, "inner top")
    near(ys[4], 29, "inner bottom")
    local bad = {}
    for _, s in ipairs({ 12, 24, 32, 96 }) do
        for _, mirror in ipairs({ false, true }) do
            for cut = 0, 16 do
                local b = math.min(cut, s / 4)
                local shape = { corner = true, tail = { cut = b } }
                for e2 = 1, 12 do
                    local edge = e2 / 2
                    local ring = C.BorderRing(s, s, b, edge, mirror, shape)
                    local mid = math.floor(s / 2)
                    if covered(ring, mid, mid) > 1e-9 then
                        bad[#bad + 1] = ("%d px, bevel %g, edge %g%s"):format(s, b, edge, mirror and ", mirrored" or "")
                    end
                end
            end
        end
    end
    T.eq(#bad, 0, "the middle stays clear: " .. table.concat(bad, "; ", 1, math.min(#bad, 8)))
    -- The drawn portrait at a 1 px bevel and a 6 px edge.
    ns.mod.db.portraits.cut = 1
    ns.mod.db.portraits.edgeSize = 6
    ns.mod.db.portraits.enabled = true
    ns.Portrait.Apply()
    local h = partOf(ns.Player.Production).Box().housing
    local k = ns.Player.Production.Frame().px.k / REF
    local ring = C.BorderRing(h.lastW, h.lastH, h.last.cut * k, 6 * k, h.mirror, h.shape)
    local mid = math.floor(h.lastW / 2)
    near(covered(ring, mid, mid), 0, "the drawn edge leaves the art its middle")
end)

-- 5. Cleanup is guarded step by step, and the portrait counts as put away only when it is.

T.test("portraits review2 5: a refused Hide never escapes Refresh nor leaves the last class showing", function()
    local _, ns = load({ target = W.ally({ class = "PRIEST" }), set = function(p) p.fallback = "empty" end })
    local part = partOf(ns.Player.Target)
    local box = part.Box()
    local art = box.housing.art
    local priest = ns.Media.PortraitIcon("CelInk", "PRIEST", 32)
    T.eq(art:GetTexture(), priest)
    art.Hide = function() error("injected Hide refusal") end
    local ok, err = pcall(W.retarget, W.mob())
    T.truthy(ok, "the target change: " .. tostring(err))
    ok, err = pcall(part.Refresh)
    T.truthy(ok, "Refresh: " .. tostring(err))
    local seen = art:GetTexture() == priest and art:IsShown() and drawn.alpha(art) > 0
    T.falsy(seen, "the Priest's art is gone from the empty housing")
    T.truthy(table.concat(stub.errors, "\n"):find("injected Hide refusal", 1, true), "reported")
    stub.errors = {}
    art.Hide = nil
    W.retarget(W.ally({ class = "PRIEST" }))
    T.eq(art:GetTexture(), priest, "a class again draws its art")
    T.truthy(art:IsShown() and drawn.alpha(art) > 0, "seen again")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits review2 5: a hidden fallback whose box refused to hide hides on the next refresh", function()
    local _, ns = load({ target = W.ally({ class = "PRIEST" }), set = function(p) p.fallback = "hide" end })
    local part = partOf(ns.Player.Target)
    local box = part.Box()
    box.Hide = function() error("injected box refusal") end
    local ok, err = pcall(W.retarget, W.mob())
    T.truthy(ok, tostring(err))
    T.truthy(box:IsShown(), "the box could not hide")
    stub.errors = {}
    box.Hide = nil
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "target")
    T.falsy(box:IsShown(), "put away once the refusal ends")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- 6. A refused first mask image leaves the paint undone: the portrait hides, and a later refresh
-- lays the corner masks and shows it.

local function refusingMasks(box, mode)
    local real = box.CreateMaskTexture
    local state = { on = true }
    box.CreateMaskTexture = function(self, ...)
        local mk = real(self, ...)
        local set = mk.SetTexture
        mk.SetTexture = function(m, path, ...)
            if state.on and path ~= nil and not tostring(path):find("WHITE", 1, true) then
                if mode == "raise" then error("injected mask failure") end
                return false
            end
            return set(m, path, ...)
        end
        return mk
    end
    return state
end

for _, mode in ipairs({ "false", "raise" }) do
    T.test("portraits review2 6: a first corner mask refused (" .. mode .. ") is laid again by the next refresh", function()
        local _, ns = load({ portraits = false })
        local part = partOf(ns.Player.Production)
        local box = part.Box()
        T.truthy(box, "built while off")
        local state = refusingMasks(box, mode)
        ns.Daylight.SetOwn("portraits.enabled", true)
        local h = box.housing
        T.falsy(box:IsShown() and h.art and h.art:IsShown(), "no square art under a refused mask")
        stub.errors = {}
        state.on = false
        stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
        T.truthy(box:IsShown(), "shown once the mask is laid")
        T.truthy(h.chassis:GetTexture() ~= ns.Media.WHITE, "the corner's slant")
        T.truthy(h.tails[1]:GetTexture() ~= ns.Media.WHITE, "the tail's slant")
        T.truthy(h.art:IsShown(), "the art inside the cut")
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

-- 7. PenUltimate UI's switch joins the snapshot: turned off in a fight, the portrait waits with the
-- frames' layout.

T.test("portraits review2 7: the master switch in a fight waits for its end", function()
    local _, ns = load({ before = function() stub.units.player.pvp = true end })
    local box = partOf(ns.Player.Production).Box()
    T.truthy(box:IsShown())
    stub.EnterCombat()
    ns.Daylight.SetOwn("enabled", false)
    stub.FireEvent("PORTRAITS_UPDATED")
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
    T.truthy(box:IsShown(), "still drawn in the fight")
    stub.LeaveCombat()
    stub.RunTimers()
    T.falsy(box:IsShown(), "gone after the fight")
    ns.Daylight.SetOwn("enabled", true)
    T.truthy(box:IsShown(), "back with PenUltimate UI")
end)

-- 8. The Target preview shows the selection's Mage (058-C-R2 pTarget 6), its class pigment on
-- the edge, and never reads the live target.

T.test("portraits review2 8: the Target preview is a creature's, the study's Mage standing for the game's picture of it", function()
    local _, ns = load({ target = W.ally({ class = "PRIEST" }) })
    ns.Workspace.Open("target")
    local preview = ns.WorkspacePlayer.Target.Preview()
    T.truthy(preview, "the Target's preview")
    local p = partOf(preview)
    local h = p.Box().housing
    T.truthy(p.Box():IsShown(), "shown")
    T.eq(h.art:GetTexture(), ns.Media.PortraitIcon("CelInk", "MAGE", 32), "the Mage's art")
    T.isnil(h.art.__portraitUnit, "no live face")
    sameColor(h.last.border.color, preview.BodyPair(nil)()[1], "the edge in its reaction's color, as live")
    ns.Daylight.SetOwn("portraits.fallback", "empty")
    T.falsy(h.art:IsShown(), "no art with an empty frame picked, as live")
    ns.Workspace.Close()
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- 11. Under 1 px the corner mask keeps its 2 to 1 shape, so its slant stays at 45 degrees.

T.test("portraits review2 11: a half px bevel lays a 1 by 0.5 px mask", function()
    local _, ns = load({ set = function(p) p.cut = 0.5 end })
    local f = ns.Player.Production.Frame()
    local h = partOf(ns.Player.Production).Box().housing
    local k = f.px.k / REF
    near(k, 1, "reference scale")
    near(h.chassis:GetWidth() * f.px.k, 1, "1 px wide")
    near(h.chassis:GetHeight() * f.px.k, 0.5, "0.5 px tall")
    near(h.tails[1]:GetHeight() * f.px.k, 0.5, "the tail's too")
end)
