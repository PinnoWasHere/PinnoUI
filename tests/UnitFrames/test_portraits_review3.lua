local stub = require("stub")
local W = require("target_world")
local scan = require("secret_scan")
require("former_look").Use()

-- Review round 3 (docs/tasks/p3-portraits-review3.md) findings that survive D12: a sub-px bevel
-- at a small scale (9), a late chassis mask that fails (10), a mask removal that fails part way
-- (11), a status placement that fails as the portrait hides (12) and the apply path's switch read
-- (14).

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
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

-- The masks texture t wears, each once.
local function masksOf(t)
    local out, seen, twice = {}, {}, false
    for i = 1, t:GetNumMaskTextures() do
        local mk = t:GetMaskTexture(i)
        if seen[mk] then twice = true end
        seen[mk] = true
        out[#out + 1] = mk
    end
    return seen, #out, twice
end

-- Whether t wears exactly the housing's chassis and tail masks, each once.
local function wearsBoth(h, t, what)
    local seen, n, twice = masksOf(t)
    T.truthy(seen[h.chassis], what .. ": the chassis mask")
    T.truthy(seen[h.tails[1]], what .. ": the tail mask")
    T.eq(n, 2, what .. ": two masks")
    T.falsy(twice, what .. ": none twice")
end

-- 9. At a scale under the reference, a sub-px bevel's corner mask is the stroke's cut: 2b by b.

T.test("portraits review3 9: a half px bevel at 0.75 scale lays a 0.75 by 0.375 px mask", function()
    local _, ns = load({ set = function(p) p.cut = 0.5 end, before = function() stub.SetScreen(5120, 1440, 0.48) end })
    local f = ns.Player.Production.Frame()
    local h = partOf(ns.Player.Production).Box().housing
    local k = f.px.k / REF
    near(k, 0.75, "three quarters of the reference")
    near(h.chassis:GetWidth() * f.px.k, 0.75, "2b wide")
    near(h.chassis:GetHeight() * f.px.k, 0.375, "b tall")
    near(h.tails[1]:GetWidth() * f.px.k, 0.75, "the tail's too")
    near(h.tails[1]:GetHeight() * f.px.k, 0.375)
end)

-- 10. A chassis mask made after a paint that fails to lay leaves the paint undone, so the next
-- refresh lays every mask, and no texture misses one.

-- Wraps box's masks so the nth one made raises (or returns false) on its first slant image.
local function failNth(box, nth, mode)
    local real, made = box.CreateMaskTexture, 0
    local state = { armed = true }
    box.CreateMaskTexture = function(self, ...)
        local mk = real(self, ...)
        made = made + 1
        if made == nth then
            local set = mk.SetTexture
            mk.SetTexture = function(m, path, ...)
                if state.armed and path ~= nil and not tostring(path):find("WHITE", 1, true) then
                    state.armed = false
                    if mode == "raise" then error("injected late slant failure") end
                    return false
                end
                return set(m, path, ...)
            end
        end
        return mk
    end
    return state
end

T.test("portraits review3 10: a late chassis slant that raises after the tail leaves no art short a mask", function()
    local _, ns = load({ portraits = false, set = function(p) p.housingAlpha = 0 end })
    local part = partOf(ns.Player.Production)
    local box = part.Box()

    -- With no well the tail's mask is made first and the chassis's with the art, after the paint.

    local state = failNth(box, 2, "raise")
    ns.Daylight.SetOwn("portraits.enabled", true)
    local h = box.housing
    T.falsy(state.armed, "the late slant failed")
    T.truthy(table.concat(stub.errors, "\n"):find("injected late slant failure", 1, true), "reported")
    stub.errors = {}
    for i = 1, 3 do
        stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
        T.truthy(box:IsShown() and h.art:IsShown(), "refresh " .. i .. ": the art shows")
        wearsBoth(h, h.art, "refresh " .. i)
        T.truthy(h.chassis:GetTexture() ~= ns.Media.WHITE, "refresh " .. i .. ": the chassis's slant")
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits review3 10: a late chassis slant refused while the housing returns never blocks the art", function()
    local _, ns = load({ target = W.mob(), set = function(p)
        p.fallback, p.housingAlpha, p.edgeSource = "empty", 0, "graphite"
    end })
    local inst = ns.Player.Target
    W.retarget(stub.units.target)
    local box = partOf(inst).Box()
    local h = box.housing
    T.truthy(box:IsShown(), "the empty housing")
    T.isnil(h.chassis, "no chassis mask yet")

    -- The well comes back with the chassis's mask, whose late slant is refused once.

    failNth(box, 2, "false")
    ns.Daylight.SetOwn("portraits.housingAlpha", 0.85)
    T.truthy(h.well and h.chassis, "the well and its mask")
    T.isnil(h.unlaid, "the paint that followed laid every mask")
    W.retarget(W.ally({ class = "SHAMAN" }))
    T.truthy(h.art and h.art:IsShown(), "the Shaman's art")
    T.eq(h.art:GetTexture(), ns.Media.PortraitIcon("CelInk", "SHAMAN", 32))
    wearsBoth(h, h.art, "the art")
    wearsBoth(h, h.well, "the well")
    for _ = 1, 3 do stub.FireEvent("UNIT_PORTRAIT_UPDATE", "target") end
    T.truthy(h.art:IsShown(), "still drawn")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- 11. A mask removal that raises part way leaves the next paint to put each mask back once.

T.test("portraits review3 11: a removal that raises part way never leaves the next portrait short a mask", function()
    local _, ns = load({ target = W.ally({ class = "PRIEST" }), set = function(p) p.fallback = "hide" end })
    local inst = ns.Player.Target
    W.retarget(stub.units.target)
    local box = partOf(inst).Box()
    local h = box.housing
    wearsBoth(h, h.art, "the Priest's art")
    wearsBoth(h, h.well, "the well")

    -- Every removal of the art's tail raises until the Priest returns, so no later hide puts
    -- the masks right first.

    local raised, remove = 0, h.art.RemoveMaskTexture
    h.art.RemoveMaskTexture = function(self, mk)
        if mk == h.tails[1] then
            raised = raised + 1
            error("injected removal failure")
        end
        return remove(self, mk)
    end
    local ok, err = pcall(W.retarget, W.mob())
    T.truthy(ok, tostring(err))
    T.truthy(raised > 0, "the removal raised")
    stub.errors = {}
    h.art.RemoveMaskTexture = nil
    W.retarget(W.ally({ class = "PRIEST" }))
    T.truthy(box:IsShown() and h.art:IsShown(), "the Priest again")
    wearsBoth(h, h.art, "the art")
    wearsBoth(h, h.well, "the well")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- 12. A status placement that raises as the portrait hides is placed again by the next refresh.

T.test("portraits review3 12: a failed move home is placed again by the next refresh", function()
    local mob = W.mob()
    mob.pvp = true
    local _, ns = load({ target = mob })
    local inst = ns.Player.Target
    W.retarget(stub.units.target)
    local f = inst.Frame()
    local s = f.status
    local box = partOf(inst).Box()
    T.truthy(box:IsShown(), "the creature's face")
    T.eq(select(2, s.icons.pvp:GetPoint(1)), box, "the flag on the portrait")

    -- The portrait hides by a setting, so no target change places the icons after it.

    local once, clear = true, s.icons.pvp.ClearAllPoints
    s.icons.pvp.ClearAllPoints = function(self)
        if once then
            once = false
            error("injected placing failure")
        end
        return clear(self)
    end
    ns.Daylight.SetOwn("portraits.fallback", "hide")
    T.falsy(once, "the placement raised")
    T.falsy(box:IsShown(), "the portrait hid")
    stub.errors = {}
    s.icons.pvp.ClearAllPoints = nil
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "target")
    T.eq(select(2, s.icons.pvp:GetPoint(1)), f.frame, "the flag home")
    local home = { s.icons.pvp:GetPoint(1) }
    ns.Daylight.SetOwn("portraits.target", false)
    local bare = { s.icons.pvp:GetPoint(1) }
    near(home[4], bare[4], "at its own x")
    near(home[5], bare[5], "at its own y")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- 14. The apply path tests PenUltimate UI's Party switch for a secret before it compares.

T.test("portraits review3 14: the apply path never compares a secret switch", function()
    local bad = scan.raw("portraits", "UnitFrames/Portrait.lua", "local function apply()", { "Get()" })
    T.eq(table.concat(bad, "\n"), "", "apply")
    local _, ns = load()
    ns.mod.db.party.enabled = stub.Secret(true)
    local ok, err = pcall(ns.Portrait.Apply)
    T.truthy(ok, tostring(err))
    T.eq(table.concat(stub.errors, "\n"), "")
end)
