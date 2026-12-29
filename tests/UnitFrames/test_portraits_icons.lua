local stub = require("stub")
local W = require("target_world")
local PW = require("party_world")
local drawn = require("drawn")
require("former_look").Use()

-- Portraits follow Daylight UI's model (docs/DECISIONS.md D12). While a portrait shows, the
-- unit's status icons and level ride on it at the spots Daylight UI's take on its ring
-- (DaylightUI_UnitFrames/UnitFrames.lua UF.LayoutStatus): the crown on top, the Zzz out and up,
-- the PvP flag out and down with its countdown under it, the combat mark in the Zzz's place, the
-- level at the foot. Hidden or off, they go back to their own place. No setting resizes or moves
-- a portrait but its own.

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

-- Where region's middle stands from box's middle, in shares of the box's half side (x right,
-- y up), and its width in px of the box's own px.
local function spot(box, region, sizePx)
    local b, r = drawn.own(box), drawn.own(region)
    local R = (b.r - b.l) / 2
    local cx, cy = (b.l + b.r) / 2, (b.t + b.b) / 2
    return ((r.l + r.r) / 2 - cx) / R, ((r.t + r.b) / 2 - cy) / R, (r.r - r.l) / (b.r - b.l) * sizePx
end

-- The px of the portrait's side for inst at size reference px.
local function sidePx(inst, size)
    return math.floor(size * inst.Frame().px.k / REF + 0.5)
end

T.test("portrait icons: the crown, Zzz, PvP flag, countdown, combat mark and level ride on the player's portrait", function()
    local _, ns = load({ before = function()
        stub.units.player.pvp, stub.units.player.leader = true, true
        stub.resting = true
    end })
    local P, inst = ns.Player, ns.Player.Production
    T.truthy(P.Set("rail.on", false))
    T.truthy(P.Set("showLevel", true))
    stub.pvpTimer = 137000
    stub.FireEvent("PVP_TIMER_UPDATE")
    local f = inst.Frame()
    local s = f.status
    local box = partOf(inst).Box()
    T.truthy(box:IsShown(), "the portrait shows")
    local size = sidePx(inst, 32)
    local tol = 1 / (size / 2)

    -- Each icon hangs from the portrait at its share of the half side (Daylight UI's UF.STATUS).

    for _, key in ipairs({ "leader", "rest", "pvp" }) do
        local t = s.icons[key]
        T.truthy(t:IsShown(), key .. " shows")
        T.eq(select(2, t:GetPoint(1)), box, key .. " rides on the portrait")
        local _, _, w = spot(box, t, size)
        local share = ns.Style.STATUS.portrait.size[key]
        near(w, math.max(1, math.floor(size / 2 * share + 0.5)), key .. " sized from the portrait", 1e-6)
    end
    local x, y = spot(box, s.icons.leader, size)
    near(x, 0, "the crown centered", tol)
    near(y, 0.98, "the crown on top", tol)
    x, y = spot(box, s.icons.rest, size)
    near(x, 0.82, "the Zzz out (right)", tol)
    near(y, 0.82, "the Zzz up", tol)
    x, y = spot(box, s.icons.pvp, size)
    near(x, 0.82, "the flag out", tol)
    near(y, -0.82, "the flag down", tol)
    local p1, rel, p2 = s.countdown:GetPoint(1)
    T.truthy(s.countdown:IsShown(), "the countdown counts")
    T.eq(p1 .. ">" .. p2, "TOP>BOTTOM", "the countdown under the flag")
    T.eq(rel, s.icons.pvp)

    -- The level at the portrait's foot.

    T.truthy(f.level:IsShown(), "the level text")
    local lp, lrel, lp2, lx, ly = f.level:GetPoint(1)
    T.eq(lrel, box, "the level rides on the portrait")
    T.eq(lp .. ">" .. lp2, "CENTER>CENTER")
    near(lx, 0, "centered")
    near(ly, -ns.Geometry.Px(box, math.floor(size / 2 * 0.9 + 0.5)), "at the foot")

    -- In a fight the combat mark takes the Zzz's place.

    stub.EnterCombat()
    T.truthy(s.icons.combat:IsShown(), "the combat mark")
    T.falsy(s.icons.rest:IsShown(), "the Zzz gives way")
    x, y = spot(box, s.icons.combat, size)
    near(x, 0.82, "in the Zzz's place", tol)
    near(y, 0.82, "in the Zzz's place", tol)
    stub.LeaveCombat()
    T.truthy(s.icons.rest:IsShown(), "the Zzz back after the fight")
    T.falsy(s.icons.combat:IsShown())

    -- The COMBAT text runs outward from the Zzz's place.

    T.truthy(P.Set("combatStyle", "text"))
    stub.EnterCombat()
    T.truthy(s.combatBar:IsShown() and s.combatText:IsShown(), "the COMBAT text")
    T.eq(select(2, s.combatBar:GetPoint(1)), box, "its bar on the portrait")
    local tp1, trel, tp2 = s.combatText:GetPoint(1)
    T.eq(tp1 .. ">" .. tp2, "LEFT>RIGHT", "the text right of its bar, outward")
    T.eq(trel, s.combatBar)
    stub.LeaveCombat()
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portrait icons: the target's ride on its left portrait, out to the left", function()
    local _, ns = load({ target = W.ally({ class = "PRIEST" }), before = function()
        stub.units.target.pvp, stub.units.target.leader = true, true
    end })
    W.retarget(stub.units.target)
    local inst = ns.Player.Target
    local s, box = inst.Frame().status, partOf(inst).Box()
    local size = sidePx(inst, 32)
    local tol = 1 / (size / 2)
    T.eq(select(2, s.icons.pvp:GetPoint(1)), box, "the flag on the portrait")
    local x, y = spot(box, s.icons.pvp, size)
    near(x, -0.82, "the flag out (left)", tol)
    near(y, -0.82, "the flag down", tol)
    x, y = spot(box, s.icons.leader, size)
    near(x, 0, "the crown centered", tol)
    near(y, 0.98, "the crown on top", tol)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- The points of every status piece and the level, to compare places.
local function points(f)
    local out = {}
    local s = f.status
    local all = { level = f.level, countdown = s.countdown }
    for key, t in pairs(s.icons) do all["icon." .. key] = t end
    for name, r in pairs(all) do
        if r:IsShown() then
            local p = {}
            for i = 1, r:GetNumPoints() do
                local a, rel, b, x, y = r:GetPoint(i)
                p[#p + 1] = table.concat({ a, tostring(rel), b, ("%.6f"):format(x), ("%.6f"):format(y) }, " ")
            end
            out[name] = table.concat(p, " | ")
        end
    end
    return out
end

T.test("portrait icons: hidden or off, the icons and the level go back to their own place", function()
    local _, ns = load({ portraits = false, before = function()
        stub.units.player.pvp, stub.units.player.leader = true, true
        stub.resting = true
    end })
    local P, inst = ns.Player, ns.Player.Production
    T.truthy(P.Set("rail.on", false))
    T.truthy(P.Set("showLevel", true))
    stub.pvpTimer = 137000
    stub.FireEvent("PVP_TIMER_UPDATE")
    local f = inst.Frame()
    local home = points(f)
    T.truthy(home["icon.pvp"] and home.level and home.countdown, "the pieces show at home")
    ns.Daylight.SetOwn("portraits.enabled", true)
    local box = partOf(inst).Box()
    T.eq(select(2, f.status.icons.pvp:GetPoint(1)), box, "on the portrait")
    T.eq(select(2, f.level:GetPoint(1)), box, "the level too")
    for _, path in ipairs({ "portraits.player", "portraits.enabled" }) do
        ns.Daylight.SetOwn(path, false)
        local now = points(f)
        for name, at in pairs(home) do T.eq(now[name], at, path .. " off: " .. name .. " home") end
        ns.Daylight.SetOwn(path, true)
        T.eq(select(2, f.status.icons.pvp:GetPoint(1)), box, path .. " on: back on the portrait")
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portrait icons: a target with no portrait keeps its icons at home", function()
    local _, ns = load({ target = W.mob(), set = function(p) p.fallback = "hide" end })
    stub.units.target.pvp = true
    W.retarget(stub.units.target)
    local inst = ns.Player.Target
    local f = inst.Frame()
    T.falsy(partOf(inst).Box():IsShown(), "no portrait for a creature with no face")
    T.eq(select(2, f.status.icons.pvp:GetPoint(1)), f.frame, "the flag at home")
    W.retarget(W.ally({ class = "MAGE" }))
    stub.units.target.pvp = true
    W.retarget(stub.units.target)
    T.truthy(partOf(inst).Box():IsShown(), "a Mage's portrait")
    T.eq(select(2, f.status.icons.pvp:GetPoint(1)), partOf(inst).Box(), "the flag rides on it")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- Nothing resizes or moves a portrait but its own settings: not the other frame's portrait or
-- status, not the icons, not a neighbor's rows.

local function placeOf(part)
    local box = part.Box()
    local a, rel, b, x, y = box:GetPoint(1)
    return table.concat({ a, tostring(rel), b, ("%.6f"):format(x), ("%.6f"):format(y),
        ("%.6f"):format(box:GetWidth()), ("%.6f"):format(box:GetHeight()) }, " ")
end

T.test("portrait icons: no setting but the portrait's own resizes or moves it", function()
    local _, ns = load({ target = W.ally(), before = function()
        stub.units.player.pvp, stub.units.target.pvp = true, true
    end, set = function(p) p.playerSize, p.targetSize = 64, 64 end })
    W.retarget(stub.units.target)
    local player, target = ns.Player.Production, ns.Player.Target
    local pp, tp = partOf(player), partOf(target)
    T.truthy(pp.Box():IsShown() and tp.Box():IsShown(), "both shown")
    near(pp.Box():GetWidth() * player.Frame().px.k, sidePx(player, 64), "the player's at 64")
    near(tp.Box():GetWidth() * target.Frame().px.k, sidePx(target, 64), "the target's at 64")
    local before = { placeOf(pp), placeOf(tp) }
    local changes = {
        function() return target.Set("iconSize", 64) end,
        function() return player.Set("iconSize", 40) end,
        function() return target.Set("rightX", -30) end,
        function() return player.Set("showPvP", false) end,
        function() ns.Daylight.SetOwn("portraits.targetGap", 0) return true end,
    }
    for i, change in ipairs(changes) do
        T.truthy(change(), "change " .. i)
        stub.RunTimers()
        T.eq(placeOf(pp), before[1], "change " .. i .. ": the player's portrait as it was")
        if i < #changes then T.eq(placeOf(tp), before[2], "change " .. i .. ": the target's as it was") end
    end

    -- Its own size and offsets move it, at once.

    ns.Daylight.SetOwn("portraits.playerSize", 80)
    near(pp.Box():GetWidth() * player.Frame().px.k, sidePx(player, 80), "its own size")
    ns.Daylight.SetOwn("portraits.playerY", 10)
    local y0 = select(5, pp.Box():GetPoint(1))
    ns.Daylight.SetOwn("portraits.playerY", 30)
    near((select(5, pp.Box():GetPoint(1)) - y0) * player.Frame().px.k, math.floor(30 * player.Frame().px.k / REF + 0.5)
        - math.floor(10 * player.Frame().px.k / REF + 0.5), "its own Y", 1e-6)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("portrait icons: a Party portrait keeps its size and Y with rows on the name over it", function()
    local _, ns = PW.Load()
    ns.Daylight.SetOwn("portraits.enabled", true)
    ns.Daylight.SetOwn("portraits.partySide", "right")
    ns.Daylight.SetOwn("portraits.partyAlign", "top")
    ns.Daylight.SetOwn("portraits.partySize", 55)
    local tile = ns.Party.Tile(1)
    local part = partOf(tile)
    local k = tile.Frame().px.k
    local function top() return select(5, part.Box():GetPoint(1)) * k end
    local free = top()
    ns.Party.Set("buff.anchor", "name")
    ns.Party.Set("debuff.anchor", "name")
    near(top(), free, "rows on the name leave its height", 1e-6)
    near(part.Box():GetHeight() * k, math.floor(55 * k / REF + 0.5), "and its size", 1e-6)
    ns.Daylight.SetOwn("portraits.partyY", 60)
    near(top() - free, math.floor(60 * k / REF + 0.5), "Y moves it all the way", 1e-6)
    PW.Clean()
end)
