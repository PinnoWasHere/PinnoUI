local stub = require("stub")
local H = require("pu_harness")
local TW = require("target_world")
local RW = require("raid_world")
local MW = require("meter_world")

-- Review round 6 (docs/tasks/p3-portraits-review6.md): a Raid store that cannot be read refuses
-- every write, a level look that cannot be read never strands the status group, an unavailable
-- store never writes into shared defaults, the raid hook test keeps an outer hook, and a put
-- away portrait places the status group home whenever that placement is unfinished.

local function errors()
    local text = table.concat(stub.errors, "\n")
    stub.errors = {}
    return text
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do
        if not same(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

-- == Finding 1: Raid store ==

-- Store key id of ns made secret while run() runs, put back after.
local function secretWhile(ns, id, run)
    local all = ns.mod.db.instances
    local own = all[id]
    all[id] = stub.Secret(own or {})
    local ok, a = pcall(run)
    all[id] = own
    return ok, a
end

T.test("portraits review6 1: Layout.Peek tells an unavailable store from a missing one", function()
    local _, ns = RW.Load({ raid = 10, on = false })
    local L, db = ns.Layout, ns.mod.db
    db.instances = db.instances or {}
    local s, gone = L.Peek("raid10")
    T.isnil(s, "missing")
    T.isnil(gone, "missing is not unavailable")
    db.instances.raid10 = { width = 90 }
    s, gone = L.Peek("raid10")
    T.eq(s.width, 90, "saved")
    T.isnil(gone, "saved is available")
    local own = db.instances.raid10
    db.instances.raid10 = stub.Secret(own)
    s, gone = L.Peek("raid10")
    db.instances.raid10 = own
    T.isnil(s, "a secret instance store reads nil")
    T.eq(gone, true, "a secret instance store is unavailable")
    local all = db.instances
    db.instances = stub.Secret(all)
    s, gone = L.Peek("raid10")
    db.instances = all
    T.isnil(s)
    T.eq(gone, true, "a secret container is unavailable")
    RW.Clean()
end)

T.test("portraits review6 1: an unsplit profile's Reset refuses while the settings container is secret", function()
    local _, ns = RW.Load({ raid = 10, on = false })
    local R, db = ns.Raid, ns.mod.db
    db.instances = db.instances or {}
    db.instances.raid = { width = 111 }
    T.isnil(db.raidSizes, "unsplit")
    local all = db.instances
    db.instances = stub.Secret(all)
    local ok, done = pcall(R.Reset, 20)
    local okCopy, copied = pcall(R.Copy, 40, 20)
    local okSet, set = pcall(R.Set, "width", 80, 10)
    db.instances = all
    T.truthy(ok, tostring(done))
    T.eq(done, false, "Reset refuses")
    T.truthy(okCopy and copied == false, "Copy refuses")
    T.truthy(okSet and set == false, "Set refuses")
    T.isnil(db.raidSizes, "the profile stays unsplit")
    for _, n in ipairs({ 10, 20, 40 }) do T.eq(R.Settings(n).width, 111, "Raid " .. n .. " keeps 111") end
    T.isnil(rawget(all, "raid10"), "nothing seeded")
    T.eq(errors(), "")
    RW.Clean()
end)

T.test("portraits review6 1: a secret Raid store refuses Reset, Copy and Set, before the split and after", function()
    local _, ns = RW.Load({ raid = 10, on = false })
    local R, db = ns.Raid, ns.mod.db
    db.instances = db.instances or {}

    -- Split: Raid 20's own store secret.

    db.raidSizes = 1
    db.instances.raid20 = { width = 125 }
    db.instances.raid10 = { width = 95 }
    local ok, done = secretWhile(ns, "raid20", function() return R.Reset(20) end)
    T.truthy(ok and done == false, "Reset of a secret store refuses")
    T.eq(R.Settings(20).width, 125, "Raid 20 keeps 125")

    -- Copy from a secret source leaves the destination alone.

    db.instances.raid20 = { width = 95 }
    db.instances.raid10 = { width = 60 }
    ok, done = secretWhile(ns, "raid10", function() return R.Copy(10, 20) end)
    T.truthy(ok and done == false, "Copy from a secret store refuses")
    T.eq(R.Settings(20).width, 95, "Raid 20 keeps 95")
    ok, done = secretWhile(ns, "raid20", function() return R.Copy(10, 20) end)
    T.truthy(ok and done == false, "Copy onto a secret store refuses")
    ok, done = secretWhile(ns, "raid20", function() return R.Set("width", 70, 20) end)
    T.truthy(ok and done == false, "Set on a secret store refuses")
    T.eq(R.Settings(20).width, 95, "Raid 20 still 95")

    -- Unsplit: a secret Raid 40 store blocks the split for every size.

    db.raidSizes = nil
    db.instances.raid10, db.instances.raid20 = nil, nil
    db.instances.raid = { width = 111 }
    ok, done = secretWhile(ns, "raid", function() return R.Reset(10) end)
    T.truthy(ok and done == false, "Reset refuses while Raid 40 cannot be read")
    T.isnil(db.raidSizes, "still unsplit")
    T.isnil(db.instances.raid10, "nothing seeded")

    -- Readable again, the same calls work.

    T.truthy(R.Copy(40, 20), "Copy works once readable")
    T.eq(db.raidSizes, 1, "split")
    T.eq(R.Settings(10).width, 111, "Raid 10 seeded")
    T.truthy(R.Reset(20), "Reset works once readable")
    T.eq(R.Settings(20).width, R.DEFAULTS.width, "Raid 20 at its default")
    T.eq(errors(), "")
    RW.Clean()
end)

-- == Finding 2: level font ==

local function loadPlayer(o)
    o = o or {}
    local DUI, ns = TW.load({ target = TW.ally(), before = o.before })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.mod.db.portraits.enabled, ns.mod.db.portraits.player = true, true
    if o.set then o.set(ns.mod.db.portraits) end
    ns.Portrait.Apply()
    return DUI, ns
end

local function partOf(inst)
    for _, p in ipairs(inst.Parts() or {}) do
        if p.Box then return p end
    end
end

T.test("portraits review6 2: Player.TextShadow reads a secret or invalid look as plain", function()
    local _, ns = loadPlayer()
    local TS, S = ns.Player.TextShadow, ns.Style.UNIT_TEXT_SHADOW
    local function look(st)
        local ok, v = pcall(TS, st, "level")
        T.truthy(ok, tostring(v))
        return v
    end
    T.eq(look({ ["level.shadow"] = stub.Secret(true) }), false, "a secret switch: off")
    T.eq(look({ ["level.shadow"] = true, ["level.shadowColor"] = stub.Secret({ 0, 0, 0 }) }), true, "a secret color")
    T.eq(look({ ["level.shadow"] = true, ["level.shadowColor"] = { stub.Secret(0), 0, 0 } }), true, "a secret channel")
    T.eq(look({ ["level.shadow"] = true, ["level.shadowColor"] = { 0 / 0, 0, 0 } }), true, "a NaN channel")
    T.eq(look({ ["level.shadow"] = true, ["level.shadowColor"] = { 2, 0, 0 } }), true, "a channel past 1")
    T.eq(look({ ["level.shadow"] = true, ["level.shadowColor"] = { "x", 0, 0 } }), true, "a channel of another kind")
    local c = { 0.1, 0.2, 0.3 }
    local v = look({ ["level.shadow"] = true, ["level.shadowColor"] = c, ["level.shadowAlpha"] = stub.Secret(0.5),
        ["level.shadowX"] = 0 / 0, ["level.shadowY"] = math.huge })
    T.eq(v.alpha, S.alpha, "a secret alpha: default")
    T.eq(v.x, S.x, "a NaN x: default")
    T.eq(v.y, S.y, "an infinite y: default")
    T.eq(v.color, c, "a plain color kept")
    v = look({ ["level.shadow"] = true, ["level.shadowColor"] = c, ["level.shadowAlpha"] = 3, ["level.shadowX"] = 2 })
    T.eq(v.alpha, S.alpha, "an alpha past 1: default")
    T.eq(v.x, 2, "a plain x kept")
end)

for _, rail in ipairs({ false, true }) do
    T.test("portraits review6 2: a secret level shadow color, a resize and going home (rail " .. tostring(rail) .. ")", function()
        local _, ns = loadPlayer({ before = function() stub.units.player.leader = true end })
        local inst = ns.Player.Production
        local f = inst.Frame()
        local s = f.status
        T.truthy(inst.Set("rail.on", rail))
        T.truthy(inst.Set("showLevel", true))
        local st = inst.Store()
        st["level.shadow"] = true
        st["level.shadowColor"] = stub.Secret({ 0, 0, 0 })
        st["level.outline"] = stub.Secret("OUTLINE")
        ns.Daylight.SetOwn("portraits.playerSize", 64)
        local box = partOf(inst).Box()
        T.eq(select(2, s.icons.leader:GetPoint(1)), box, "the crown on the 64 px portrait")
        T.truthy(f.level:GetNumPoints() > 0, "the level anchored")
        ns.Daylight.SetOwn("portraits.player", false)
        T.eq(select(2, s.icons.leader:GetPoint(1)), f.frame, "the crown home")
        T.truthy(f.level:GetNumPoints() > 0, "the level anchored home")
        T.truthy(select(2, f.level:GetPoint(1)) ~= box, "the level off the portrait")
        T.truthy(inst.StatusWhole(), "whole")
        T.eq(errors(), "", "no error")
    end)
end

T.test("portraits review6 2: a level font that raises still moves the icons home, and the next refresh places it", function()
    local _, ns = loadPlayer({ before = function() stub.units.player.leader = true end })
    local inst = ns.Player.Production
    local f = inst.Frame()
    local s = f.status
    T.truthy(inst.Set("rail.on", false))
    T.truthy(inst.Set("showLevel", true))
    local box = partOf(inst).Box()
    T.eq(select(2, s.icons.leader:GetPoint(1)), box, "on the portrait")
    local real, left = ns.Render.Font, 2        -- as the portrait goes, and as the eye art comes back for it
    ns.Render.Font = function(fs, ...)
        if left > 0 and fs == f.level then
            left = left - 1
            error("injected level font failure")
        end
        return real(fs, ...)
    end
    ns.Daylight.SetOwn("portraits.player", false)
    ns.Render.Font = real
    T.eq(left, 0, "the font raised")
    T.truthy(errors():find("injected level font failure", 1, true), "reported")
    T.eq(select(2, s.icons.leader:GetPoint(1)), f.frame, "the crown home all the same")
    T.truthy(f.level:GetNumPoints() > 0 and select(2, f.level:GetPoint(1)) ~= box, "the level anchored home")
    T.falsy(inst.StatusWhole(), "unfinished")
    stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
    T.truthy(inst.StatusWhole(), "whole after the next refresh")
    T.eq(errors(), "")
end)

-- == Finding 9: a put away portrait places home again ==

local function injectPvp(skull, how)
    if how == "SetPoint" then
        local real = skull.SetPoint
        skull.SetPoint = function() error("injected pvp SetPoint failure") end
        return function() skull.SetPoint = real end
    end
    local real = skull.SetTexture
    skull.SetTexture = function(self, ...)
        skull.SetTexture = real
        return false
    end
    return function() skull.SetTexture = real end
end

for _, how in ipairs({ "SetPoint", "SetTexture" }) do
    for _, start in ipairs({ "off from the start", "off, then resized" }) do
        T.test("portraits review6 9: " .. start .. ", a PvP " .. how .. " failure is repaired by the next refresh", function()
            local _, ns = loadPlayer({ before = function() stub.units.player.pvp = true end, set = function(p)
                if start == "off from the start" then p.player = false end
            end })
            local inst = ns.Player.Production
            local f = inst.Frame()
            local skull = f.status.icons.pvp
            T.truthy(partOf(inst), "the portrait part")
            if start ~= "off from the start" then ns.Daylight.SetOwn("portraits.player", false) end
            if start == "off, then resized" then ns.Daylight.SetOwn("portraits.playerSize", 50) end
            local undo = injectPvp(skull, how)
            pcall(stub.FireEvent, "PLAYER_FLAGS_CHANGED", "player")
            undo()
            errors()
            stub.FireEvent("UNIT_PORTRAIT_UPDATE", "player")
            T.truthy(skull:GetNumPoints() > 0, "anchored")
            T.eq(select(2, skull:GetPoint(1)), f.frame, "home")
            T.truthy(skull:IsShown(), "shown")
            T.truthy(inst.StatusWhole(), "whole")
            T.eq(errors(), "")
        end)
    end
end

-- == Finding 4: shared defaults ==

T.test("portraits review6 4: a secret Workspace store never changes Workspace.DEFAULTS", function()
    local _, ns = stub.LoadPlugin({ module = true, infopanel = true })
    local WS = ns.Workspace
    local before = copy(WS.DEFAULTS)
    local all = ns.mod.db.instances
    local own = all[WS.KEY]
    all[WS.KEY] = stub.Secret(own or {})
    local ok, err = pcall(function()
        WS.Open("general")
        WS.GripDown("LeftButton")
        local g = WS.Window().grab
        g.x, g.y = g.x - 300 * g.unit, g.y + 150 * g.unit
        WS.GripStop()
    end)
    all[WS.KEY] = own
    T.truthy(ok, tostring(err))
    T.truthy(same(WS.DEFAULTS, before), "the defaults unchanged")
    WS.Close()
    errors()
end)

T.test("portraits review6 4: a secret experience bar store never changes XPBar.DEFAULTS", function()
    local _, ns = stub.LoadPlugin({ module = true, infopanel = true })
    local XP = ns.XPBar
    local bar = XP.Bar()
    T.truthy(bar and bar.grip, "the bar and its grip")
    local before = copy(XP.DEFAULTS)
    local all = ns.mod.db.instances
    local own = all[XP.KEY]
    all[XP.KEY] = stub.Secret(own or {})
    local ok, err = pcall(function()
        bar.frame:SetSize(590, 18)
        bar.grip:GetScript("OnMouseUp")(bar.grip)
        T.eq(XP.Set("w", 500), false, "Set refuses")
    end)
    all[XP.KEY] = own
    T.truthy(ok, tostring(err))
    T.truthy(same(XP.DEFAULTS, before), "the defaults unchanged")
    errors()
end)

T.test("portraits review6 4: opening details with a secret store never changes Details.DEFAULTS", function()
    local ns, fx = MW.load({ rows = MW.ROWS })
    MW.withDetailsData(fx)
    ns.Meter.Apply()
    local D = ns.MeterDetails
    local before = copy(D.DEFAULTS)
    local all = ns.mod.db.instances
    local own = all[D.KEY]
    all[D.KEY] = stub.Secret(own or {})
    local ok, err = pcall(function()
        MW.clickRow(ns, 2)
        D.Set("w", 900)
    end)
    all[D.KEY] = own
    T.truthy(ok, tostring(err))
    T.truthy(same(D.DEFAULTS, before), "the defaults unchanged")
    errors()
end)

-- == Finding 7: the raid hook test keeps an outer hook ==

T.test("portraits review6 7: the raid range-count test keeps an outer count hook", function()
    if not jit then return end
    local real, found = _G.T, nil
    _G.T = setmetatable({ test = function(name, fn)
        if name:find("puts back the JIT", 1, true) then found = fn end
    end }, { __index = real })
    local ok, err = pcall(dofile, H.ROOT .. "tests/UnitFrames/test_raid_r2_round1.lua")
    _G.T = real
    T.truthy(ok, tostring(err))
    T.truthy(found, "the raid hook test found")
    local jitOn = jit.status()
    local outer = function() end
    debug.sethook(outer, "", 100000)
    local ran, e = pcall(found)
    local hook, mask, count = debug.gethook()
    debug.sethook()
    if jitOn then jit.on() else jit.off() end
    T.truthy(ran, tostring(e))
    T.eq(hook, outer, "the outer hook back")
    T.eq(mask, "", "its mask")
    T.eq(count, 100000, "its count")
end)
