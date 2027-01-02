local stub = require("stub")
local W = require("target_world")
local PW = require("party_world")
local drawn = require("drawn")
local scan = require("secret_scan")
require("former_look").Use()

-- Review round 4 (docs/tasks/p3-portraits-review4.md) and the owner's D12 ruling that status
-- icons on a portrait scale with it: the icons' sizes, a delayed model, a whole settings table,
-- an interrupted mask install and re-add, the master switch, the level's place, an interrupted
-- apply, a secret settings table and a malformed color.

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

-- The masks texture t wears, by mask, their count and whether one is worn twice.
local function masksOf(t)
    local seen, n, twice = {}, 0, false
    for i = 1, t:GetNumMaskTextures() do
        local mk = t:GetMaskTexture(i)
        if seen[mk] then twice = true end
        seen[mk] = true
        n = n + 1
    end
    return seen, n, twice
end

local function wearsBoth(h, t, what)
    local seen, n, twice = masksOf(t)
    T.truthy(seen[h.chassis], what .. ": the chassis mask")
    T.truthy(seen[h.tails[1]], what .. ": the tail mask")
    T.eq(n, 2, what .. ": two masks")
    T.falsy(twice, what .. ": none twice")
end

-- A region's width in px, measured on screen against frame f's own width.
local function widthPx(r, f)
    local o, fo = drawn.own(r), drawn.own(f.frame)
    if not (o and fo) then return 0 end
    return (o.r - o.l) / (fo.r - fo.l) * f.frame:GetWidth() * f.px.k
end

local function overlap(a, b)
    local x = math.min(a.r, b.r) - math.max(a.l, b.l)
    local y = math.min(a.t, b.t) - math.max(a.b, b.b)
    return x > 1e-6 and y > 1e-6
end

-- Icons: each icon's side on a portrait is its share of the half side (Daylight UI's UF.STATUS on
-- its ring, UnitFrames.lua UF.LayoutStatus). Home again, it takes the player's Icon size.

local SHARE = { leader = 0.52, rest = 0.48, pvp = 0.66, combat = 0.48 }

T.test("portraits review4 icons: the status icons scale with the portrait at 24, 32 and 64 px", function()
    local _, ns = load({ before = function()
        stub.units.player.pvp, stub.units.player.leader = true, true
        stub.resting = true
    end })
    local inst = ns.Player.Production
    local f = inst.Frame()
    local s, k = f.status, f.px.k
    local seen = {}
    for _, size in ipairs({ 24, 32, 64 }) do
        ns.Daylight.SetOwn("portraits.playerSize", size)
        local side = math.floor(size * k / REF + 0.5)
        local row = { size .. " px:" }
        for _, key in ipairs({ "leader", "rest", "pvp" }) do
            local want = math.max(1, math.floor(side / 2 * SHARE[key] + 0.5))
            local t = s.icons[key]
            T.truthy(t:IsShown(), size .. " " .. key .. " shows")
            near(widthPx(t, f), want, size .. " " .. key, 1e-6)
            row[#row + 1] = key .. " " .. want
        end
        stub.EnterCombat()
        local want = math.max(1, math.floor(side / 2 * SHARE.combat + 0.5))
        near(widthPx(s.icons.combat, f), want, size .. " combat at the Zzz's size", 1e-6)
        row[#row + 1] = "combat " .. want
        stub.LeaveCombat()
        seen[#seen + 1] = table.concat(row, " ")
    end
    if os.getenv("PORTRAIT_ICON_SIZES") then
        io.stderr:write("icon px at k/REF " .. ("%.3f"):format(k / REF) .. ": " .. table.concat(seen, "; ") .. "\n")
    end

    -- Icon size multiplies them on the portrait too, 20 being 1.0 (owner, 2026-12-17; review 5).

    ns.Daylight.SetOwn("portraits.playerSize", 32)
    T.truthy(inst.Set("iconSize", 40))
    local side = math.floor(32 * k / REF + 0.5)
    near(widthPx(s.icons.leader, f), math.max(1, math.floor(side / 2 * SHARE.leader * 2 + 0.5)),
        "Icon size 40 doubles the portrait's crown", 1e-6)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits review4 icons: at 32 px the crown clears the Zzz and the combat swords, both sides", function()
    local _, ns = load({ target = W.ally({ class = "PRIEST" }), before = function()
        stub.units.player.leader, stub.resting = true, true
    end })
    stub.units.target.leader = true
    W.retarget(stub.units.target)
    local s = ns.Player.Production.Frame().status
    local crown = drawn.own(s.icons.leader)
    T.truthy(crown and s.icons.rest:IsShown(), "the crown and the Zzz show")
    T.falsy(overlap(crown, drawn.own(s.icons.rest)), "the crown clears the Zzz")
    stub.EnterCombat()
    T.truthy(s.icons.combat:IsShown(), "the swords show")
    T.falsy(overlap(crown, drawn.own(s.icons.combat)), "the crown clears the swords")
    stub.LeaveCombat()

    -- The target's mirrored spots: its crown against its own Zzz's place.

    local ts = ns.Player.Target.Frame().status
    T.truthy(ts.icons.leader:IsShown(), "the target's crown")
    local tbox = partOf(ns.Player.Target).Box()
    T.eq(select(2, ts.icons.leader:GetPoint(1)), tbox, "on the target's portrait")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits review4 icons: hidden or off, the icons go back to the player's Icon size", function()
    local _, ns = load({ before = function()
        stub.units.player.pvp, stub.units.player.leader = true, true
        stub.resting = true
    end })
    local inst = ns.Player.Production
    local f = inst.Frame()
    local s, k = f.status, f.px.k
    local home = math.floor(20 * k / REF + 0.5)
    T.truthy(widthPx(s.icons.leader, f) < home, "smaller on the 32 px portrait")
    for _, path in ipairs({ "portraits.player", "portraits.enabled" }) do
        ns.Daylight.SetOwn(path, false)
        for _, key in ipairs({ "leader", "rest", "pvp" }) do
            T.eq(select(2, s.icons[key]:GetPoint(1)), f.frame, path .. " off: " .. key .. " home")
            near(widthPx(s.icons[key], f), home, path .. " off: " .. key .. " at Icon size", 1e-6)
        end
        ns.Daylight.SetOwn(path, true)
    end

    -- A creature whose portrait does not draw keeps the target's own Icon size.

    ns.Daylight.SetOwn("portraits.fallback", "hide")
    local mob = W.mob()
    mob.pvp = true
    W.retarget(mob)
    local ts = ns.Player.Target.Frame().status
    T.truthy(ts.icons.pvp:IsShown(), "the creature's flag")
    near(widthPx(ts.icons.pvp, ns.Player.Target.Frame()), home, "the creature's flag at Icon size", 1e-6)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- 1. A model that arrives late (UNIT_MODEL_CHANGED alone) draws the face again, as Daylight UI
-- redraws on it (UnitFrames.lua:6806). Another unit's model change draws nothing.

T.test("portraits review4 1: a delayed model draws the creature's face on UNIT_MODEL_CHANGED", function()
    local real = _G.SetPortraitTexture
    local ready, calls = false, 0
    _G.SetPortraitTexture = function(tex, unit, square)
        calls = calls + 1
        real(tex, unit, square)
        if not ready then tex.__portraitWho = nil end
    end
    local ok, err = pcall(function()
        local _, ns = load({ target = W.mob() })
        W.retarget(stub.units.target)
        local h = partOf(ns.Player.Target).Box().housing
        T.truthy(h.art and h.art:IsShown(), "the face's texture shows")
        T.isnil(h.art.__portraitWho, "blank while the model loads")
        ready = true
        local before = calls
        stub.FireEvent("UNIT_MODEL_CHANGED", "nameplate3")
        T.eq(calls, before, "another unit's model draws nothing")
        stub.FireEvent("UNIT_MODEL_CHANGED", "target")
        T.eq(h.art.__portraitWho, UnitGUID("target"), "the face once the model is ready")
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
    _G.SetPortraitTexture = real
    T.truthy(ok, tostring(err))
end)

-- 2. Replacing the whole portraits table takes the snapshot again.

T.test("portraits review4 2: a whole settings table replaced reaches the portraits", function()
    local _, ns = load()
    local inst = ns.Player.Production
    local box = partOf(inst).Box()
    local k = inst.Frame().px.k
    T.truthy(box:IsShown(), "shown")
    local function replacement(over)
        local t = {}
        for key, v in pairs(ns.DEFAULTS.portraits) do
            t[key] = type(v) == "table" and { v[1], v[2], v[3] } or v
        end
        for key, v in pairs(over) do t[key] = v end
        return t
    end
    T.truthy(ns.Daylight.SetOwn("portraits", replacement({ enabled = true, playerSize = 49 })), "accepted")
    near(box:GetWidth() * k, math.floor(49 * k / REF + 0.5), "49 px", 1e-6)
    T.truthy(ns.Daylight.SetOwn("portraits", replacement({ enabled = false, playerSize = 49 })), "accepted")
    T.falsy(box:IsShown(), "off")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- 3. An art mask that raises as it first goes on leaves no pair out, and the portrait never
-- shows short a mask.

-- Makes the next texture at layer on host raise once from its first AddMaskTexture.
local function raiseOnFirstMask(host, layer)
    local make, state = host.CreateTexture, { armed = true, raised = false }
    host.CreateTexture = function(self, name, at, ...)
        local t = make(self, name, at, ...)
        if at == layer and state.armed then
            state.armed = false
            local add = t.AddMaskTexture
            t.AddMaskTexture = function(tex, mk)
                if not state.raised then
                    state.raised = true
                    error("injected first mask failure")
                end
                return add(tex, mk)
            end
        end
        return t
    end
    return state
end

-- Whether the portrait shows only with every mask on: shown art wears both.
local function neverShort(ns, h, box, what)
    if box:IsShown() and h.art and h.art:IsShown() then
        wearsBoth(h, h.art, what .. ": the shown art")
        if h.well then wearsBoth(h, h.well, what .. ": the well") end
        T.truthy(ns.Render.HousingWhole(h), what .. ": whole")
    end
end

T.test("portraits review4 3: an art mask that raises on its first install is put on by the next refresh", function()
    local _, ns = load({ portraits = false })
    local box = partOf(ns.Player.Production).Box()
    local state = raiseOnFirstMask(box, "ARTWORK")
    ns.Daylight.SetOwn("portraits.enabled", true)
    local h = box.housing
    T.truthy(state.raised, "the install raised")
    T.truthy(table.concat(stub.errors, "\n"):find("injected first mask failure", 1, true), "reported")
    stub.errors = {}
    neverShort(ns, h, box, "after the failure")
    for i = 1, 3 do
        stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
        T.truthy(box:IsShown() and h.art:IsShown(), "refresh " .. i .. ": the art shows")
        wearsBoth(h, h.art, "refresh " .. i .. ": the art")
        wearsBoth(h, h.well, "refresh " .. i .. ": the well")
        T.truthy(ns.Render.HousingWhole(h), "refresh " .. i .. ": whole")
    end
    ns.Daylight.SetOwn("portraits.enabled", false)
    ns.Daylight.SetOwn("portraits.enabled", true)
    wearsBoth(h, h.art, "off and on: the art")
    wearsBoth(h, h.well, "off and on: the well")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- 4. A mask re-add that raises as the portrait comes back leaves the paint undone: it never
-- shows short a mask, and the next refresh paints it whole.

T.test("portraits review4 4: a failed mask re-add never commits the paint", function()
    local _, ns = load()
    local box = partOf(ns.Player.Production).Box()
    local h = box.housing
    wearsBoth(h, h.art, "drawn")
    ns.Daylight.SetOwn("portraits.enabled", false)
    T.eq(h.art:GetNumMaskTextures(), 0, "masks off while put away")
    local raised, add = false, h.art.AddMaskTexture
    h.art.AddMaskTexture = function(t, mk)
        if not raised then
            raised = true
            error("injected re-add failure")
        end
        return add(t, mk)
    end
    ns.Daylight.SetOwn("portraits.enabled", true)
    T.truthy(raised, "the re-add raised")
    stub.errors = {}
    neverShort(ns, h, box, "after the failed re-add")
    if box:IsShown() then T.isnil(h.last, "the paint not kept") end
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
    T.truthy(box:IsShown() and h.art:IsShown(), "drawn again")
    wearsBoth(h, h.art, "the art")
    wearsBoth(h, h.well, "the well")
    T.truthy(ns.Render.HousingWhole(h), "whole")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- 5. The master switch is never compared, in the group header's apply or anywhere a switch is
-- read; a secret one with Party active raises nothing.

T.test("portraits review4 5: no product file compares a switch it reads; reads go through ns.IsOn", function()
    local bad = scan.raw("portraits", "UnitFrames/GroupHeader.lua", "    local function apply()", { "Get()" })
    T.eq(table.concat(bad, "\n"), "", "GroupHeader apply")
    bad = scan.raw("portraits", "PenUltimateUI.lua", "function ns.IsOn(", { "Get()" })
    T.eq(table.concat(bad, "\n"), "", "ns.IsOn")
    local found = {}
    for _, file in ipairs(scan.productFiles()) do
        for i, line in ipairs(scan.file(file).lines) do
            local code = line:gsub("%-%-.*$", "")
            if code:find("ns%.Get%b()%s*[~=]=%s*true") or code:find("ns%.Get%(%s*\"enabled\"%s*%)") then
                found[#found + 1] = file .. ":" .. i .. ": " .. line
            end
        end
    end
    T.eq(table.concat(found, "\n"), "", "switch reads compared")
end)

T.test("portraits review4 5: a secret master switch with Party active raises nothing", function()
    local _, ns = PW.Load()
    ns.Daylight.SetOwn("portraits.enabled", true)
    ns.mod.db.enabled = stub.Secret(true)
    local ok, err = pcall(ns.Portrait.Apply)
    T.truthy(ok, tostring(err))
    T.falsy(ns.IsOn("enabled"), "a secret switch reads as off")
    ns.mod.db.enabled = true
    T.eq(table.concat(stub.errors, "\n"), "")
    PW.Clean()
end)

-- 6. The floating level's place is kept only once anchored, so a failed move home is made
-- again by the next refresh.

T.test("portraits review4 6: a level move home that raises is placed by the next refresh", function()
    local _, ns = load()
    local P, inst = ns.Player, ns.Player.Production
    T.truthy(P.Set("rail.on", false))
    T.truthy(P.Set("showLevel", true))
    local f = inst.Frame()
    local box = partOf(inst).Box()
    T.eq(select(2, f.level:GetPoint(1)), box, "the level on the portrait")
    local once, set = true, f.level.SetPoint
    f.level.SetPoint = function(self, ...)
        if once then
            once = false
            error("injected level SetPoint failure")
        end
        return set(self, ...)
    end
    ns.Daylight.SetOwn("portraits.player", false)
    T.falsy(once, "the move raised")
    stub.errors = {}
    f.level.SetPoint = nil
    for i = 1, 3 do
        stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
        T.truthy(f.level:GetNumPoints() > 0, "refresh " .. i .. ": anchored")
    end
    T.eq(select(2, f.level:GetPoint(1)), f.text.layer, "home")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- 7. An apply step that raises is reported, the other steps still run, and the portrait whose
-- layout failed lays itself out on its next refresh.

T.test("portraits review4 7: a layout that raises in apply is laid out again by the next refresh", function()
    local _, ns = load()
    local inst = ns.Player.Production
    local f = inst.Frame()
    local box = partOf(inst).Box()
    local once, set = true, box.SetPoint
    box.SetPoint = function(self, ...)
        if once then
            once = false
            error("injected portrait SetPoint failure")
        end
        return set(self, ...)
    end
    ns.Daylight.SetOwn("portraits.playerSize", 60)
    T.falsy(once, "the layout raised")
    stub.errors = {}
    box.SetPoint = nil
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
    T.eq(box:GetNumPoints(), 1, "anchored again")
    T.eq(select(2, box:GetPoint(1)), f.health, "beside the body")
    near(box:GetWidth() * f.px.k, math.floor(60 * f.px.k / REF + 0.5), "at the new size", 1e-6)
    T.truthy(box:IsShown(), "drawn")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portraits review4 7: a Party portrait layout that raises keeps the set pitch and anchors the portrait", function()
    local _, ns = PW.Load()
    ns.Daylight.SetOwn("portraits.enabled", true)
    local header = ns.Party.Header()
    local tile = ns.Party.Tile(1)
    local px = tile.Frame().px.k
    local function pitch()
        local b = header:GetAttribute("child1")
        return (b:GetHeight() - header:GetAttribute("yOffset")) * px
    end
    local base = pitch()
    local box = partOf(tile).Box()
    local once, set = true, box.SetPoint
    box.SetPoint = function(self, ...)
        if once then
            once = false
            error("injected party SetPoint failure")
        end
        return set(self, ...)
    end
    ns.Daylight.SetOwn("portraits.partySize", 96)
    T.falsy(once, "the layout raised")
    stub.errors = {}
    box.SetPoint = nil
    near(pitch(), base, "the pitch keeps the set spacing (D14)", 1e-6)
    T.eq(box:GetNumPoints(), 1, "the member's portrait anchored")
    T.eq(table.concat(stub.errors, "\n"), "")
    PW.Clean()
end)

-- 8. A secret settings table is never indexed.

T.test("portraits review4 8: a secret portraits table reads as the defaults and opens the page", function()
    local _, ns = load()
    local saved = ns.mod.db.portraits
    ns.mod.db.portraits = stub.Secret(saved)
    local ok, err = pcall(function()
        T.eq(ns.Portrait.Get("enabled"), false, "the default")
        T.eq(ns.Portrait.Get("playerSize"), ns.DEFAULTS.portraits.playerSize, "the default size")
        ns.Portrait.Take()
        ns.Portrait.Apply()
        ns.Workspace.Open("portraits")
        ns.Workspace.Refresh()
        ns.Workspace.Close()
    end)
    ns.mod.db.portraits = saved
    T.truthy(ok, tostring(err))
    T.isnil(ns.Get("portraits.enabled.x"), "a plain leaf is no table")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- 9. A color is three finite numbers from 0 to 1.

T.test("portraits review4 9: a NaN, infinite or secret color never reaches the art", function()
    local _, ns = load()
    local h = partOf(ns.Player.Production).Box().housing
    local nan, inf = 0 / 0, math.huge
    for _, c in ipairs({ { nan, 0.3, 0.2 }, { 0.3, inf, 0.2 }, { 0.3, 0.2, -inf }, { 1.5, 0, 0 } }) do
        T.isnil(ns.Player.Allowed("color", c), "refused")
        ns.Daylight.SetOwn("portraits.playerTint", c)
        local r, g, b = h.art:GetVertexColor()
        for i, v in ipairs({ r, g, b }) do
            T.truthy(v == v and v >= 0 and v <= 1, "channel " .. i .. " finite: " .. tostring(v))
            near(v, 1, "white, the default", 1e-6)
        end
    end
    T.isnil(ns.Player.Allowed("color", stub.Secret({ 0.1, 0.2, 0.3 })), "a secret table refused")
    T.eq(table.concat(stub.errors, "\n"), "")
end)
