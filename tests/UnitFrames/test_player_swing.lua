local stub = require("stub")

-- The player's swing timer (PenUltimateUI/UnitFrames/PlayerSwing.lua, docs/tasks/player-timing.md T2) on the real
-- pinned Daylight UI: the stand-in follows the player module switch; main hand and off hand side
-- by side, (W - 4) / 2 each, ranged on its own full-width row below (owner 2026-12-11); the
-- client's PLAYER_SWING clocks with the plain fallback for a secret duration; grace and the late
-- wait; the cast hold; range, queued attacks and the Auto Shot cue; the detached group's one
-- signature and a hand on its own; no field texture on a reversed lane; adoption once; nothing
-- runs at rest; opt-out gives Daylight UI's swing timer back.

-- These tests hold the Porcelain body as built before V2 became the default (owner,
-- 2026-12-12), so each selects architecture = "porcelain" (o.bare: none).
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = o.class or "WARRIOR", isPlayer = true, health = 620,
            maxHealth = 1000, pct = 62, power = 50, maxPower = 100, powerType = 1, powerToken = "RAGE",
            guid = "Player-1-0000TEST", level = 60 } })
        stub.SetScreen(5120, 1440, o.scale or 0.64)
        if o.speeds then stub.swing.speeds = o.speeds end
        if o.before then o.before() end
    end })
    if not o.bare then ns.Player.Set("architecture", "porcelain") end
    if o.on ~= false then
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
    end
    return DUI, ns
end

local function setting(DUI, path) return DUI.API.GetSetting("UnitFrames", path) end
local function swing(ns) return ns.Player.Production.swing end
local function lane(ns, key) return swing(ns).lanes[key] end
local function swing_(t, dur) stub.FireEvent("PLAYER_SWING", dur, Enum.PlayerSwingType[t]) end

-- A rect of a lane's frame relative to the swing holder: x, y from its first point, w, h px.
local function at(ns, key)
    local l = lane(ns, key)
    local _, _, _, x, y = l.b.frame:GetPoint(1)
    return x, y, l.W, l.H
end

local function runLane(ns, key, dt)
    local d = lane(ns, key).driver
    if d.__scripts.OnUpdate then stub.RunOnUpdate(d, dt) end
end

-- == Stand-in ==

T.test("timing swing: the player module's switch takes the swing timer and gives it back", function()
    local DUI, ns = load()
    T.truthy(DUI.APIReport.StoodIn("swing"))
    T.eq(setting(DUI, "swing.enabled"), false)
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    T.falsy(DUI.APIReport.StoodIn("swing"))
    T.eq(setting(DUI, "swing.enabled"), true, "Daylight UI's swing timer returns")
end)

T.test("timing swing: a swing timer the player had off in Daylight UI stays off", function()
    local DUI, ns = load({ on = false })
    DUI:Set("UnitFrames", "swing.enabled", false)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.falsy(DUI.APIReport.StoodIn("swing"))
    swing_("MainHand", 2.6)
    T.falsy(lane(ns, "main").start, "nothing runs")
end)

-- == Layout (timing-power 4.1, 5.3; owner 2026-12-11) ==

T.test("timing swing: hidden at rest; a main-hand swing shows one full-width lane under the power bar", function()
    local _, ns = load()
    local S = swing(ns)
    T.truthy(S.Taken(), "taken")
    T.falsy(lane(ns, "main").b.frame:IsShown(), "hidden at rest")
    swing_("MainHand", 2.6)
    local x, _, w, h = at(ns, "main")
    T.eq(x, 0)
    T.eq(w, 348, "one weapon: the full width")
    T.eq(h, 12)
    local _, host, _, _, y = S.lanes.main.b.frame:GetParent():GetPoint(1)
    T.eq(host, ns.Player.Frame().frame, "the group hangs from the frame")
    T.near(-y, ns.Geometry.Px(host, 58), 1e-6, "power bottom 56 + gap 2")
end)

T.test("timing swing: the sample paints only the lanes laid out (the off hand switched off)", function()
    local _, ns = load()
    local S = swing(ns)
    T.truthy(ns.Player.Set("swing.off", false))
    T.isnil(S.lanes.off.b.W, "the off hand was never laid out")
    local ok, err = pcall(S.Sample, true)
    T.truthy(ok, tostring(err))
    T.truthy(S.lanes.main.b.W, "the main hand painted")
end)

T.test("timing swing: dual wield puts main and off hand side by side, (W - 4) / 2 each", function()
    local _, ns = load({ speeds = { 2.6, 1.8, 0 } })
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    local mx, my, mw = at(ns, "main")
    local ox, oy, ow = at(ns, "off")
    T.eq(mw, 172)
    T.eq(ow, 172)
    T.eq(mx, 0)
    T.near(ox, ns.Geometry.Px(lane(ns, "off").b.frame, 176), 1e-6, "4 px apart")
    T.eq(my, oy, "one row")
end)

T.test("timing swing: ranged takes a full-width row below the melee lanes, and collapses when idle", function()
    local _, ns = load({ speeds = { 2.6, 0, 3.0 } })
    swing_("MainHand", 2.6)
    swing_("Ranged", 3.0)
    local _, my = at(ns, "main")
    local _, ry, rw = at(ns, "ranged")
    T.eq(rw, 348)
    T.truthy(ry < my, "below the melee row")
    -- The melee swing lands and its grace ends: the ranged row moves up.
    stub.Advance(3)
    runLane(ns, "main", 0.01)
    stub.Advance(1)
    runLane(ns, "main", 0.01)
    local _, ry2 = at(ns, "ranged")
    T.eq(ry2, 0, "the idle melee row collapsed")
end)

T.test("timing swing: the swing group hangs under the cast while one is up", function()
    local _, ns = load()
    local Ca = ns.Player.Production.cast
    swing_("MainHand", 2.6)
    local function top()
        local _, _, _, _, y = swing(ns).lanes.main.b.frame:GetParent():GetPoint(1)
        return y
    end
    local rest = top()
    stub.units.player.cast = { name = "Slam", duration = stub.Duration(1.5), spellID = 1464 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 1464)
    for _ = 1, 40 do
        local frames = { Ca.holder:GetChildren() }
        frames[#frames + 1] = Ca.revealer
        for _, c in ipairs(frames) do
            if c.__scripts and c.__scripts.OnUpdate and c:IsVisible() then stub.RunOnUpdate(c, 0.02) end
        end
    end
    T.truthy(top() < rest, "moved down under the cast")
    T.near(-top(), ns.Geometry.Px(ns.Player.Frame().frame, 84), 1e-6, "82 + gap 2")
end)

-- == Clocks ==

T.test("timing swing: PLAYER_SWING runs the lane, the time counts, then it empties and goes", function()
    local _, ns = load()
    swing_("MainHand", 2.0)
    local l = lane(ns, "main")
    T.truthy(l.start)
    T.truthy(l.b.acc.tracer:IsShown(), "tracer and head while the hand's swing runs")
    stub.Advance(1)
    runLane(ns, "main", 0.06)
    T.near(stub.Plain(l.b.bar:GetValue()), 0.5, 1e-6)
    stub.Advance(1.1)
    runLane(ns, "main", 0.01)
    T.truthy(l.graceUntil, "landed: the grace")
    T.falsy(l.b.acc.tracer:IsShown(), "no accent between swings")
    stub.Advance(0.2)
    runLane(ns, "main", 0.01)
    T.isnil(l.driver.__scripts.OnUpdate, "nothing runs at rest")
    T.falsy(l.b.frame:IsShown(), "hidden while inactive (ledger 1.9ax item 7)")
end)

T.test("timing swing: a secret duration falls back to the hand's speed, else the last length", function()
    local _, ns = load()
    swing_("MainHand", 2.0)
    stub.FireEvent("PLAYER_SWING", stub.Secret(2.6), Enum.PlayerSwingType.MainHand)
    local l = lane(ns, "main")
    T.eq(l.dur, 2.6, "the hand's plain speed")
    stub.swing.speeds = { stub.Secret(2.6), 0, 0 }
    stub.FireEvent("PLAYER_SWING", stub.Secret(2.6), Enum.PlayerSwingType.MainHand)
    T.eq(l.dur, 2.6, "the last length seen")
    local stats = swing(ns).state.stats
    T.eq(stats.secret, 2)
    T.eq(stats.rereport, 2, "each re-report mid-swing restarts it (a parry's haste)")
end)

T.test("timing swing: a late swing waits full while the attack is on, a cast lets it go", function()
    local _, ns = load()
    stub.units.player.combat = true
    stub.FireEvent("PLAYER_ENTER_COMBAT")
    swing_("MainHand", 1.0)
    local l = lane(ns, "main")
    stub.Advance(1.2)
    runLane(ns, "main", 0.01)
    T.truthy(l.waiting, "waits full")
    T.isnil(l.driver.__scripts.OnUpdate, "nothing runs while it waits")
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 1464)
    T.truthy(l.graceUntil, "a cast lets it go")
    stub.units.player.combat = false
end)

-- == Cues ==

T.test("timing swing: out of reach the lane dims and its time turns red", function()
    local _, ns = load()
    swing_("MainHand", 2.6)
    stub.FireEvent("PLAYER_SWING_RANGE_UPDATE", Enum.PlayerSwingType.MainHand, false, true)
    T.truthy(lane(ns, "main").outOfRange)
end)

T.test("timing swing: a queued Heroic Strike recolors the melee lanes and names itself", function()
    local _, ns = load()
    swing_("MainHand", 2.6)
    stub.swing.current["Heroic Strike"] = true
    stub.FireEvent("ACTIONBAR_UPDATE_STATE")
    local l = lane(ns, "main")
    T.truthy(l.b.override ~= nil, "the queued color overrides the source hue")
    T.eq(stub.Text(l.b.label), "Heroic Strike")
    stub.swing.current["Heroic Strike"] = nil
    stub.FireEvent("ACTIONBAR_UPDATE_STATE")
    T.isnil(lane(ns, "main").b.override)
end)

T.test("timing swing: a hunter's Auto Shot cue draws the wind-up line on the ranged lane", function()
    local _, ns = load({ class = "HUNTER", speeds = { 2.6, 0, 3.0 } })
    ns.Player.Set("swing.stopCue", true)
    swing_("Ranged", 3.0)
    local l = lane(ns, "ranged")
    T.truthy(l.line:IsShown(), "the wind-up line")
    T.truthy(l.block and l.block > 0)
end)

-- == Detached (5.1; ledger 1.9bq, 1.9br) ==

T.test("timing swing: a detached group draws one signature and no tracer or head", function()
    local _, ns = load({ speeds = { 2.6, 1.8, 0 } })
    ns.Player.Set("swing.attach", false)
    swing_("MainHand", 2.6)
    local S = swing(ns)
    local n = 0
    for _, it in ipairs(S.state.groupList) do if it.key and it.key:find("signature") then n = n + 1 end end
    T.truthy(n >= 1, "the group's one signature")
    T.falsy(lane(ns, "main").b.signature, "no signature per lane in the group")
    T.falsy(lane(ns, "main").b.acc.tracer:IsShown(), "no tracer on a detached lane")
end)

T.test("timing swing: a hand on its own has its own pod and signature", function()
    local _, ns = load()
    ns.Player.Set("swingMain.detach", true)
    swing_("MainHand", 2.6)
    local l = lane(ns, "main")
    T.truthy(l.pod and l.pod:IsShown(), "its own piece")
    T.truthy(l.b.signature, "its own signature")
end)

T.test("timing swing: a reversed detached lane never wears a field texture", function()
    local _, ns = load()
    ns.Player.Set("swing.attach", false)
    ns.Player.Set("swingFill.texture", "Porcelain")
    ns.Player.Set("swing.reverse", true)
    swing_("MainHand", 2.6)
    local l = lane(ns, "main")
    T.truthy(l.b.bar.reversed)
    T.eq(l.b.fillFile, ns.Media.WHITE)
end)

-- == Adoption, settings ==

T.test("timing swing: first adoption takes Daylight UI's customized rows once", function()
    local DUI, ns = load({ on = false })
    DUI:Set("UnitFrames", "swing.attach", false)
    DUI:Set("UnitFrames", "swing.visibility", "always")
    DUI:Set("UnitFrames", "swing.bars.off.detach", true)
    local s = {}
    ns.PlayerTiming.Adopt(s)
    T.eq(s["swing.attach"], false)
    T.eq(s["swing.visibility"], "always")
    T.eq(s["swingOff.detach"], true)
    T.truthy(s.swingAdopted)
end)

T.test("timing swing: visibility always shows the lane at rest; the player's choice (ledger 1.9au, 1.9bl)", function()
    local _, ns = load()
    ns.Player.Set("swing.visibility", "always")
    T.truthy(lane(ns, "main").b.frame:IsShown())
end)

-- == The swing group's reveal (timing-power 4.7; ledger 1.9bs item 1) ==

-- Runs the client for n frames of dt: an OnUpdate runs only on a visible frame, as in the game.
local function frames(ns, n, dt)
    local S = swing(ns)
    local Ca = ns.Player.Production.cast
    for _ = 1, n or 40 do
        local list = { S.revealer, Ca.revealer }
        for _, l in pairs(S.lanes) do list[#list + 1] = l.driver end
        for _, f in ipairs(list) do
            if f.__scripts and f.__scripts.OnUpdate and f:IsVisible() then stub.RunOnUpdate(f, dt or 0.02) end
        end
    end
end

local function holder(ns) return swing(ns).lanes.main.b.frame:GetParent() end

T.test("timing swing: the attached group unfolds over PT.REVEAL_MS from a driver on UIParent", function()
    local _, ns = load()
    local S = swing(ns)
    T.eq(S.revealer:GetParent(), UIParent, "the driver is not under the hidden group")
    swing_("MainHand", 2.6)
    T.eq(S.state.reveal, 0, "starts folded")
    T.falsy(holder(ns):IsShown(), "nothing shows at 0")
    T.truthy(S.revealer:IsVisible() and S.revealer.__scripts.OnUpdate, "the driver runs while the group is hidden")
    frames(ns, 4, 0.02)
    T.truthy(S.state.reveal > 0 and S.state.reveal < 1, "part way")
    T.truthy(holder(ns):IsShown(), "the rows shown so far")
    T.truthy(holder(ns):GetHeight() < ns.Geometry.Px(holder(ns), 12), "clipped above the lane's foot")
    frames(ns, 10, 0.02)
    T.eq(S.state.reveal, 1, "unfolded")
    T.near(holder(ns):GetHeight(), ns.Geometry.Px(holder(ns), 12), 1e-6, "the whole lane")
    T.isnil(S.revealer.__scripts.OnUpdate, "the driver stops when it arrives")
end)

T.test("timing swing: a lane's grace completes, then the group folds back and nothing runs", function()
    local _, ns = load()
    local S = swing(ns)
    swing_("MainHand", 1.0)
    frames(ns, 12)
    local l = lane(ns, "main")
    stub.Advance(1.1)
    frames(ns, 1)
    T.truthy(l.graceUntil, "the grace")
    T.eq(S.state.target, 1, "open while the hand waits out its grace")
    stub.Advance(0.2)
    frames(ns, 1)
    T.isnil(l.graceUntil, "the grace completed")
    T.isnil(l.driver.__scripts.OnUpdate, "the lane's clock stopped")
    T.eq(S.state.target, 0, "the group closes")
    T.truthy(l.b.frame:IsShown(), "the lane stays drawn while it folds")
    frames(ns, 12)
    T.eq(S.state.reveal, 0, "folded")
    T.falsy(holder(ns):IsShown(), "hidden at rest")
    T.falsy(l.b.frame:IsShown())
    T.isnil(S.revealer.__scripts.OnUpdate, "no OnUpdate at rest")
    for _, x in pairs(S.lanes) do T.isnil(x.driver.__scripts.OnUpdate, "no lane runs at rest") end
end)

T.test("timing swing: a swing while it folds reverses the reveal from where it is", function()
    local _, ns = load()
    local S = swing(ns)
    swing_("MainHand", 1.0)
    frames(ns, 12)
    stub.Advance(1.3)
    frames(ns, 1)
    stub.Advance(0.1)
    frames(ns, 1)
    frames(ns, 3)
    local was = S.state.reveal
    T.truthy(was > 0 and was < 1, "part way folded")
    swing_("MainHand", 1.0)
    T.eq(S.state.reveal, was, "not restarted")
    T.eq(S.state.target, 1)
    frames(ns, 2)
    T.truthy(S.state.reveal > was, "unfolding again")
end)

T.test("timing swing: the reveal off, or Daylight UI's motion off, shows the group at once", function()
    local _, ns = load()
    local S = swing(ns)
    ns.Player.Set("swing.reveal", false)
    swing_("MainHand", 2.6)
    T.eq(S.state.reveal, 1)
    T.truthy(holder(ns):IsShown())
    T.isnil(S.revealer.__scripts.OnUpdate)
    local _, ns2 = load()
    ns2.API.MotionOn = function() return false end
    swing_("MainHand", 2.6)
    T.eq(swing(ns2).state.reveal, 1, "motion off")
    T.truthy(holder(ns2):IsShown())
end)

T.test("timing swing: a detached group and a hand on its own appear without the reveal", function()
    local _, ns = load({ speeds = { 2.6, 0, 3.0 } })
    local S = swing(ns)
    ns.Player.Set("swing.attach", false)
    ns.Player.Set("swingRanged.detach", true)
    swing_("MainHand", 2.6)
    swing_("Ranged", 3.0)
    T.eq(S.state.reveal, 1, "the detached group shows at once")
    T.truthy(holder(ns):IsShown())
    T.isnil(S.revealer.__scripts.OnUpdate)
    local pod = lane(ns, "ranged").pod
    T.truthy(pod and pod:IsShown(), "the hand on its own shows at once")
end)

T.test("timing swing: a cast starting while the group unfolds restarts neither reveal and resets no swing", function()
    local _, ns = load()
    local S, Ca = swing(ns), ns.Player.Production.cast
    swing_("MainHand", 2.6)
    frames(ns, 3)
    local l = lane(ns, "main")
    local start, dur, was = l.start, l.dur, S.state.reveal
    T.truthy(was > 0 and was < 1, "the group part way open")
    stub.units.player.cast = { name = "Slam", duration = stub.Duration(1.5), spellID = 1464 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 1464)
    T.eq(S.state.reveal, was, "the swing reveal goes on from where it was")
    T.eq(l.start, start, "the swing's clock kept")
    T.eq(l.dur, dur)
    T.truthy(Ca.state.reveal < 1 and Ca.state.target == 1, "the cast's own reveal starts")
    local last = S.state.reveal
    for _ = 1, 12 do
        frames(ns, 1)
        T.truthy(S.state.reveal >= last, "never back to the start")
        last = S.state.reveal
    end
    T.eq(S.state.reveal, 1)
    T.eq(Ca.state.reveal, 1)
    T.eq(l.start, start, "the swing's clock kept")
end)

T.test("timing swing: opt-out and PenUltimate UI's Enabled off stop the reveal's driver mid-way", function()
    for _, off in ipairs({ function(ns) ns.mod.db.player.enabled = false end, function(ns) ns.mod.db.enabled = false end }) do
        local _, ns = load()
        local S = swing(ns)
        swing_("MainHand", 2.6)
        frames(ns, 3)
        T.truthy(S.revealer.__scripts.OnUpdate, "mid-reveal")
        off(ns)
        ns.Player.Apply()
        T.isnil(S.revealer.__scripts.OnUpdate, "the reveal's driver stopped")
        T.falsy(holder(ns):IsShown())
    end
end)

-- == Bar animation and the hands' fill colors (ledger 1.9bs items 2 and 3) ==

local function same(a, b)
    for i = 1, 3 do if math.abs(a[i] - b[i]) > 1e-9 then return false end end
    return true
end

T.test("timing swing: each hand's fill color source changes only its lane, persists and resets", function()
    local _, ns = load({ speeds = { 2.6, 1.8, 0 } })
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    local main, off = lane(ns, "main").b, lane(ns, "off").b
    local offStops = off.colors.stops[1]
    T.truthy(same(main.colors.stops[1], offStops), "both on the class formula by default")
    T.truthy(ns.Player.Set("swingMain.fillSource", "custom"))
    T.truthy(ns.Player.Set("swingMain.fillCustom", { 1, 0, 0 }))
    T.falsy(same(main.colors.stops[1], off.colors.stops[1]), "the main hand takes its own color")
    T.truthy(same(off.colors.stops[1], offStops), "the off hand unchanged")
    local s = ns.Layout.Store("player")
    T.eq(rawget(s, "swingMain.fillSource"), "custom", "stored")
    T.eq(rawget(s, "swingMain.fillCustom")[1], 1)
    ns.Player.Reset("swingMain.fillSource")
    T.isnil(rawget(s, "swingMain.fillSource"), "reset: it follows the default again")
    T.truthy(same(main.colors.stops[1], offStops), "back on the class formula")
end)

T.test("timing swing: the bar animation adopts once and stays settable", function()
    local DUI, ns = load({ on = false })
    DUI:Set("UnitFrames", "playerCastbar.barFx.style", "flow")
    DUI:Set("UnitFrames", "swing.barFx.style", "flow")
    local s = {}
    ns.PlayerTiming.Adopt(s)
    T.eq(s["cast.motion"], "flow")
    T.eq(s["swing.motion"], "flow")
    T.truthy(s.motionAdopted)
    s["swing.motion"] = "none"
    DUI:Set("UnitFrames", "playerCastbar.barFx.style", "tide")
    ns.PlayerTiming.Adopt(s)
    T.eq(s["cast.motion"], "flow", "once")
    T.eq(s["swing.motion"], "none", "the player's choice stays")
    T.eq(setting(DUI, "swing.barFx.style"), "flow", "Daylight UI's value untouched")
end)

T.test("timing swing: a store that ran the bars' first adoption still adopts the animation and hand colors once", function()
    local DUI, ns = load({ on = false })
    DUI:Set("UnitFrames", "swing.barFx.style", "flow")
    DUI:Set("UnitFrames", "swing.fill", "plain")
    DUI:Set("UnitFrames", "swing.colors.off", { 0.2, 0.4, 0.6 })
    local s = { castAdopted = true, swingAdopted = true }
    ns.PlayerTiming.Adopt(s)
    T.eq(s["swing.motion"], "flow")
    T.eq(s["swingOff.fillSource"], "custom")
    T.truthy(same(s["swingOff.fillCustom"], { 0.2, 0.4, 0.6 }))
    T.isnil(rawget(s, "swingMain.fillSource"), "a hand on its default is not adopted")
    T.truthy(s.motionAdopted and s.handColorsAdopted)
    DUI:Set("UnitFrames", "swing.colors.main", { 0.9, 0.1, 0.1 })
    ns.PlayerTiming.Adopt(s)
    T.isnil(rawget(s, "swingMain.fillSource"), "once")
end)

T.test("timing swing: a hand color is not adopted under Daylight UI's fill pair or with its class color on", function()
    local DUI, ns = load({ on = false })
    DUI:Set("UnitFrames", "swing.colors.main", { 0.9, 0.1, 0.1 })
    local s = {}
    ns.PlayerTiming.Adopt(s)
    T.isnil(rawget(s, "swingMain.fillSource"), "fill pair (Daylight UI's default) hides the hand colors")
    T.truthy(s.handColorsAdopted)
    DUI:Set("UnitFrames", "swing.fill", "plain")
    DUI:Set("UnitFrames", "swing.classColor", true)
    local s2 = {}
    ns.PlayerTiming.Adopt(s2)
    T.isnil(rawget(s2, "swingMain.fillSource"), "the class color stands in for the hand colors")
end)

T.test("timing swing: a saved group fill migrates into all three hands before hand adoption", function()
    local DUI, ns = load({ on = false })
    DUI:Set("UnitFrames", "swing.fill", "plain")
    DUI:Set("UnitFrames", "swing.colors.main", { 0.9, 0.1, 0.1 })
    DUI:Set("UnitFrames", "swing.colors.ranged", { 0.1, 0.9, 0.1 })
    local s = { castAdopted = true, swingAdopted = true, ["swingFill.source"] = "custom", ["swingFill.custom"] = { 0.1, 0.2, 0.3 } }
    ns.PlayerTiming.Adopt(s)
    for _, p in ipairs({ "swingMain", "swingOff", "swingRanged" }) do
        T.eq(s[p .. ".fillSource"], "custom", p)
        T.truthy(same(s[p .. ".fillCustom"], { 0.1, 0.2, 0.3 }), p .. " keeps the migrated color")
    end
    T.isnil(rawget(s, "swingFill.source"), "the group keys are gone")
    T.isnil(rawget(s, "swingFill.custom"))
    T.truthy(s.handColorsAdopted)

    -- A saved source "custom" without a color showed the default custom color; a stored color
    -- under the class source showed nothing, so it migrates nothing.

    local s2 = { ["swingFill.source"] = "custom" }
    ns.PlayerSwing.MigrateFill(s2)
    T.truthy(same(s2["swingMain.fillCustom"], ns.Style.PLAYER.powerCustom))
    local s3 = { ["swingFill.custom"] = { 0.5, 0.5, 0.5 } }
    ns.PlayerSwing.MigrateFill(s3)
    T.isnil(rawget(s3, "swingMain.fillSource"))
    T.isnil(rawget(s3, "swingFill.custom"), "removed")
    local s4 = { ["swingFill.source"] = "custom", ["swingOff.fillCustom"] = { 0, 0, 1 } }
    ns.PlayerSwing.MigrateFill(s4)
    T.isnil(rawget(s4, "swingOff.fillSource"), "never over a hand's own value")
    T.eq(s4["swingOff.fillCustom"][3], 1)
end)

T.test("timing swing: the live store migrates a saved group fill as it is read", function()
    local _, ns = load()
    local s = ns.Layout.Store("player")
    s["swingFill.source"], s["swingFill.custom"] = "custom", { 0.1, 0.2, 0.3 }
    local st = ns.Player.Production.Store()
    T.eq(st["swingRanged.fillSource"], "custom")
    T.isnil(rawget(s, "swingFill.source"))
end)

T.test("timing swing: opt-out stops every lane, the range poll and the range checks", function()
    local DUI, ns = load({ speeds = { 2.6, 0, 3.0 } })
    ns.Player.Set("swing.rangeText", true)
    swing_("Ranged", 3.0)
    swing_("MainHand", 2.6)
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    for _, key in ipairs({ "main", "off", "ranged" }) do
        T.isnil(lane(ns, key).driver.__scripts.OnUpdate, key .. ": its clock stopped")
    end
    T.isnil(lane(ns, "ranged").ranger.__scripts.OnUpdate, "the range poll stopped")
    T.falsy(swing(ns).state.handles, "listeners released")
    T.eq(setting(DUI, "swing.enabled"), true, "Daylight UI's swing timer is back (and asks the client for reach itself)")
end)

-- Another plugin's one-shot SettingChanged callback switches Daylight UI's piece back on while
-- PenUltimate UI's stand-in is being taken (its first take yields).
local function backOnDuringTake(DUI, ns, scope, path)
    local other = ns.API.For("OtherPlugin")
    local h
    h = other.On("SettingChanged", function(s, p, v)
        if s == scope and p == path and v == false and h then
            ns.API.Off(h)
            h = nil
            DUI:Set(scope, path, true)
        end
    end)
end

T.test("swing: a swing timer yield during its first take is ended by turning the player frame off and on", function()
    local DUI, ns = load({ on = false })
    backOnDuringTake(DUI, ns, "UnitFrames", "swing.enabled")
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn(), "the frame is up")
    T.falsy(DUI.APIReport.StoodIn("swing"), "the swing timer yielded")
    T.eq(setting(DUI, "swing.enabled"), true, "Daylight UI's swing timer is on")
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.truthy(DUI.APIReport.StoodIn("swing"), "taken again after off and on")
    T.eq(setting(DUI, "swing.enabled"), false)
end)

-- A timer on its own mover fades both ways, its lanes on the screen until it is gone (nothing pops).
local function fadesOut(key, value, box, hand, id)
    stub.timeAnimations = true
    local _, ns = load({ speeds = { 2.6, 0, 3.0 } })
    ns.Player.Set(key, value)
    stub.Advance(1)
    stub.RunTimers()
    swing_(hand, 2.6)
    local f, l = box(ns), lane(ns, id)
    T.truthy(f:IsShown() and stub.AnimatedAlpha(f) < 0.1, "nothing at once")
    stub.Advance(1)
    stub.RunTimers()
    T.eq(stub.AnimatedAlpha(f), 1)
    stub.Advance(3)
    frames(ns, 1)
    stub.Advance(0.2)
    frames(ns, 2)
    T.truthy(f:IsShown() and l.b.frame:IsShown(), "still seen as it goes")
    stub.Advance(1)
    stub.RunTimers()
    T.falsy(f:IsShown() or l.b.frame:IsShown(), "gone at the end")
    stub.timeAnimations = nil
end

T.test("timing swing: a detached group fades in and out", function()
    fadesOut("swing.attach", false, function(ns) return holder(ns) end, "MainHand", "main")
end)

T.test("timing swing: a hand on its own fades in and out", function()
    fadesOut("swingMain.detach", true, function(ns) return lane(ns, "main").pod end, "MainHand", "main")
end)
