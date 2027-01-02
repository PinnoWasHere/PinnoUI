local stub = require("stub")

-- The player's cast bar (PenUltimateUI/UnitFrames/PlayerTiming.lua, docs/tasks/player-timing.md T1) on the real
-- pinned Daylight UI: the stand-in follows the player module switch; the attached bar's
-- rectangles at 0.64 and 0.5333 (timing-power 4.1, 4.2); the client's timer drives the fill and
-- every piece on it; secret values reach only setters; the reveal, the interrupt hold, the
-- non-interruptible cue, channel ticks; the free bar's signature, no tracer and head, and no
-- field texture on a reversed fill; adoption once; resets; nothing runs at rest; opt-out gives
-- Daylight UI's bar back.

local function player(o)
    o = o or {}
    return { name = "Pinno", class = o.class or "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62,
        mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60,
        cast = o.cast, channel = o.channel }
end

-- These tests hold the Porcelain body as built before V2 became the default (owner,
-- 2026-12-12), so each selects architecture = "porcelain" (o.bare: none).
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, o.scale or 0.64)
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

local function cast(ns) return ns.Player.Production.cast end

-- Runs the reveal to its end, as the client does: an OnUpdate runs only on a visible frame.
local function settle(ns)
    local Ca = cast(ns)
    for _ = 1, 40 do
        local frames = { Ca.holder:GetChildren() }
        if Ca.revealer then frames[#frames + 1] = Ca.revealer end
        for _, child in ipairs(frames) do
            if child.__scripts and child.__scripts.OnUpdate and child:IsVisible() then stub.RunOnUpdate(child, 0.02) end
        end
    end
end

local function startCast(ns, o)
    o = o or {}
    stub.units.player.cast = { name = o.name or "Frostbolt", texture = 135846, notInterruptible = o.ni,
        duration = o.duration or stub.Duration(1.5), spellID = o.spell or 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", o.spell or 116)
    settle(ns)
end

local function stopCast(ns)
    stub.units.player.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_STOP", "player", "Cast-1", 116)
    settle(ns)
end

-- == Stand-in ==

T.test("timing cast: ships off with the player module; nothing is taken", function()
    local DUI, ns = load({ on = false })
    T.falsy(DUI.APIReport.StoodIn("playerCastbar"))
    T.eq(setting(DUI, "playerCastbar.enabled"), true)
end)

T.test("timing cast: the player module's switch takes the cast bar and gives it back", function()
    local DUI, ns = load()
    T.truthy(DUI.APIReport.StoodIn("playerCastbar"), "PenUltimate UI stands in for the cast bar")
    T.eq(setting(DUI, "playerCastbar.enabled"), false, "Daylight UI's cast bar is off")
    T.truthy(cast(ns).Taken())
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    T.falsy(DUI.APIReport.StoodIn("playerCastbar"), "given back")
    T.eq(setting(DUI, "playerCastbar.enabled"), true, "Daylight UI's bar returns")
end)

T.test("timing cast: PenUltimate UI's Enabled off gives the cast bar back", function()
    local DUI, ns = load()
    ns.mod.db.enabled = false
    ns.Player.Apply()
    T.eq(setting(DUI, "playerCastbar.enabled"), true)
end)

T.test("timing cast: a cast bar the player had off in Daylight UI stays off and nothing is held", function()
    local DUI, ns = load({ on = false })
    DUI:Set("UnitFrames", "playerCastbar.enabled", false)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.falsy(DUI.APIReport.StoodIn("playerCastbar"))
    T.falsy(cast(ns).Taken())
    startCast(ns)
    T.falsy(cast(ns).holder:IsShown(), "nothing drawn")
end)

-- == Geometry (timing-power 4.1, 4.2) ==

T.test("timing cast: attached at 0.64 the bar is 348 x 24, 2 px under the power bar", function()
    local _, ns = load()
    local Ca = cast(ns)
    local P = Ca.state.at
    T.eq(P.top, 58, "health 40 + gap 2 + power 14 + gap 2")
    T.eq(P.H, 24)
    T.eq(Ca.bar.W, 348)
    T.eq(Ca.bar.H, 24)
    T.eq(Ca.bar.acc.n, 2, "tracer and head 2 physical px")
end)

T.test("timing cast: attached at 0.5333 the bar is 290 x 20", function()
    local _, ns = load({ scale = 0.5333 })
    local Ca = cast(ns)
    T.eq(Ca.bar.W, 290)
    T.eq(Ca.bar.H, 20)
end)

T.test("timing cast: the 4.2 rectangles at 38% (the construction rule the anchored pieces follow)", function()
    local _, ns = load()
    local s = ns.Construct.TimingShell(348, 24, 0.38)
    T.eq(s.headX, 132)
    T.truthy(s.tracer.x == 0 and s.tracer.y == 22 and s.tracer.w == 132 and s.tracer.h == 2, "tracer (0, 22, 132, 2)")
    T.truthy(s.head.x == 130 and s.head.y == 1 and s.head.w == 2 and s.head.h == 22, "head (130, 1, 2, 22)")
    local t = ns.Construct.TimingShell(290, 20, 0.38)
    T.truthy(t.headX == 110 and t.tracer.y == 18 and t.head.x == 108 and t.head.h == 18, "0.5333")
end)

T.test("timing cast: a hidden power bar puts the cast 2 px under the health", function()
    local _, ns = load()
    ns.Player.Set("showPower", false)
    T.eq(cast(ns).state.at.top, 42)
end)

-- == Casting ==

T.test("timing cast: a cast drives the fill from the client's duration, label and time, accents on", function()
    local _, ns = load()
    startCast(ns)
    local Ca = cast(ns)
    local b = Ca.bar
    T.truthy(Ca.holder:IsShown(), "revealed")
    T.eq(b.bar.__timer[3], Enum.StatusBarTimerDirection.ElapsedTime)
    T.eq(stub.Text(b.label), "Frostbolt")
    T.truthy(b.acc.tracer:IsShown() and b.acc.head:IsShown(), "tracer and head on an attached running cast")
end)

T.test("timing cast: a channel drains", function()
    local _, ns = load()
    stub.units.player.channel = { name = "Arcane Missiles", duration = stub.Duration(3), spellID = 5143 }
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-2", 5143)
    T.eq(cast(ns).bar.bar.__timer[3], Enum.StatusBarTimerDirection.RemainingTime)
end)

T.test("timing: parts on their own keep Daylight UI's General scale when their mover is scaled", function()
    local DUI, ns = load()
    local P = ns.Player
    P.Set("cast.at", "free")
    P.Set("swing.attach", false)
    DUI:Set("general", "scale", 0.5)
    stub.RunTimers()
    local I = P.Production
    local parts = { [ns.PlayerTiming.MOVER] = I.cast.holder, [ns.PlayerSwing.MOVER] = I.swing.holder }
    for key, holder in pairs(parts) do
        T.near(holder:GetScale(), 0.5, 1e-9, key .. " at General's scale")
        T.truthy(ns.Daylight.Mover.SetPieceScale(ns.Layout.MoverKey(key), 1.05))
        stub.RunTimers()
        T.near(holder:GetScale(), 0.525, 1e-9, key .. " at General's scale times its own")
    end
    P.Set("swing.attach", true)
    for _, h in ipairs(ns.PlayerSwing.HANDS) do P.Set(h.prefix .. ".detach", true) end
    for _, h in ipairs(ns.PlayerSwing.HANDS) do
        local pod = I.swing.lanes[h.key].pod
        if pod then
            T.truthy(ns.Daylight.Mover.SetPieceScale(ns.Layout.MoverKey(h.mover), 1.05))
            stub.RunTimers()
            T.near(pod:GetScale(), 0.525, 1e-9, h.mover)
        end
    end
end)

T.test("timing: a cast's reveal makes no watcher function a frame once the swing timer has had its mover", function()
    local _, ns = load()
    ns.Player.Set("swing.attach", false)
    stub.RunTimers()
    ns.Player.Set("swing.attach", true)
    local given, Watch = {}, ns.Layout.WatchScale
    ns.Layout.WatchScale = function(w, key, on, fn)
        if key == ns.PlayerSwing.MOVER then given[fn] = true end
        return Watch(w, key, on, fn)
    end
    startCast(ns)
    stopCast(ns)
    ns.Layout.WatchScale = Watch
    local n = 0
    for _ in pairs(given) do n = n + 1 end
    T.eq(n, 1, "the same function each frame")
end)

T.test("timing cast: the reveal unfolds over PT.REVEAL_MS and folds back, then nothing runs", function()
    local _, ns = load()
    local Ca = cast(ns)
    stub.units.player.cast = { name = "Frostbolt", duration = stub.Duration(1.5), spellID = 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 116)
    T.truthy(Ca.state.reveal < 1, "starts folded")
    settle(ns)
    T.eq(Ca.state.reveal, 1, "unfolded")
    stopCast(ns)
    T.eq(Ca.state.reveal, 0, "folded")
    T.falsy(Ca.holder:IsShown(), "hidden at rest")
    for _, child in ipairs({ Ca.holder:GetChildren() }) do
        T.isnil(child.__scripts and child.__scripts.OnUpdate, "no OnUpdate at rest")
    end
    for _, child in ipairs({ Ca.bar.frame:GetChildren() }) do
        T.isnil(child.__scripts and child.__scripts.OnUpdate, "no OnUpdate at rest")
    end
end)

T.test("timing cast: the swing timer follows the cast's foot", function()
    local _, ns = load()
    local S = ns.Player.Production.swing
    T.truthy(S, "the swing part exists")
    T.eq(cast(ns).Foot(), 56, "no cast up: the foot is the power bar's bottom")
    startCast(ns)
    local y = cast(ns).Foot()
    T.eq(y, 82, "the cast's bottom (58 + 24)")
end)

T.test("timing cast: a secret duration and non-interruptible flag reach only setters", function()
    local _, ns = load()
    startCast(ns, { duration = stub.Secret and { GetRemainingDuration = function() return stub.Secret(1.2) end,
        GetTotalDuration = function() return stub.Secret(2) end }, ni = stub.Secret(true) })
    local b = cast(ns).bar
    local flag = b.bar.onFill and b.bar.onFill.flag
    T.truthy(flag, "the cue's texture over the fill")
    T.truthy(flag.__alphaSecret ~= nil or flag:IsShown(), "the client decides its alpha from the flag")
    cast(ns).state.duration = { GetRemainingDuration = function() return stub.Secret(1.2) end }
    T.truthy(pcall(function() for _, c in ipairs({ b.frame:GetChildren() }) do
        if c.__scripts and c.__scripts.OnUpdate then stub.RunOnUpdate(c, 0.06) end
    end end), "the time text takes a secret through its setter")
end)

-- The client's secret boolean keeps its real type ("boolean"), so a guard that tests type()
-- first takes it for a plain flag. Here every true reads secret while the bar paints: the flag
-- must reach only the FromBoolean setter and never pick the locked color by comparison.
T.test("timing cast: a secret non-interruptible flag of type boolean reaches only the FromBoolean setter", function()
    local _, ns = load()
    startCast(ns, { ni = true })
    local Ca = cast(ns)
    local b = Ca.bar
    local real = _G.issecretvalue
    _G.issecretvalue = function(v) return v == true or real(v) end
    local ok, err = pcall(Ca.Paint)
    _G.issecretvalue = real
    T.truthy(ok, tostring(err))
    local flag = b.bar.onFill and b.bar.onFill.flag
    T.truthy(flag and flag.__alphaFromBoolean ~= nil, "the cue's alpha came from SetAlphaFromBoolean")
    T.truthy(flag.__alphaFromBoolean[1] == true, "with the flag itself")
    T.isnil(b.override, "no locked color picked by comparing the flag")
end)

T.test("timing cast: a plain non-interruptible cast takes the locked color as its source", function()
    local _, ns = load()
    startCast(ns, { ni = true })
    local b = cast(ns).bar
    T.truthy(b.override ~= nil, "a state color overrides the source hue")
end)

T.test("timing cast: an interrupt holds the bar full in the interrupted color for 0.6 s, accents hidden", function()
    local _, ns = load()
    startCast(ns)
    local Ca = cast(ns)
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 116)
    T.truthy(Ca.state.holding, "held")
    T.eq(stub.Plain(Ca.bar.bar:GetValue()), 1)
    T.falsy(Ca.bar.acc.tracer:IsShown(), "progression motion suppressed in the hold")
    stub.units.player.cast = nil
    stub.RunTimers()
    T.falsy(Ca.state.holding)
end)

T.test("timing cast: channel ticks draw only with Daylight UI's casts.channelTicks on", function()
    local DUI, ns = load()
    local function shown()
        local n = 0
        for _, t in ipairs(cast(ns).state.ticks) do if t:IsShown() then n = n + 1 end end
        return n
    end
    stub.units.player.channel = { name = "Drain Life", duration = stub.Duration(5), spellID = 11700 }
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-2", 11700)
    T.eq(shown(), 0)
    DUI:Set("UnitFrames", "casts.channelTicks", true)
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-2", 11700)
    T.eq(shown(), 4)
end)

T.test("timing cast: a setting change mid-cast never restarts it", function()
    local _, ns = load()
    startCast(ns)
    local b = cast(ns).bar
    local timer = b.bar.__timer
    ns.Player.Set("castFill.alpha", 0.5)
    ns.Player.Set("cast.height", 30 / 1.2)
    ns.Player.Set("castAccent.strength", 50)
    T.truthy(b.bar.__timer == timer, "the same client timer")
end)

-- == Free bar (ledger 1.9bq, 1.9br) ==

T.test("timing cast: a free bar draws its signature and no tracer or head", function()
    local _, ns = load()
    ns.Player.Set("cast.at", "free")
    startCast(ns)
    local b = cast(ns).bar
    T.falsy(b.acc.tracer:IsShown(), "no tracer on a detached bar")
    local sig
    for _, it in ipairs(b.list) do if it.key:find("signature1$") then sig = it end end
    T.truthy(sig and sig.w == 139 and sig.h == 2, "run (0, 0, 139, 2)")
end)

T.test("timing cast: a reversed free bar never wears a field texture (ledger 1.9bj, 1.9br)", function()
    local _, ns = load()
    ns.Player.Set("cast.at", "free")
    ns.Player.Set("castFill.texture", "Porcelain")
    ns.Player.Set("cast.reverse", true)
    local b = cast(ns).bar
    T.truthy(b.bar.reversed, "reversed")
    T.eq(b.fillFile, ns.Media.WHITE, "no field texture on a reversed fill")

    -- Ledger 1.9bj's run-time check over the timing bars: no reverse-filled bar, or piece on its
    -- fill, wears a material field.

    local fields = {}
    for _, key in ipairs(ns.Media.MATERIALS) do
        local file = ns.Media.BarFile(key)
        if file ~= ns.Media.WHITE then fields[file] = key end
    end
    local reversed = 0
    local function walk(frame)
        if frame.GetReverseFill and frame:GetReverseFill() then
            reversed = reversed + 1
            T.falsy(fields[frame:GetStatusBarTexture():GetTexture()], "a reversed bar wears a field")
            for _, piece in pairs(frame.onFill or {}) do T.falsy(fields[piece:GetTexture()], "a piece on its fill wears a field") end
        end
        for _, child in ipairs({ frame:GetChildren() }) do walk(child) end
    end
    walk(cast(ns).holder)
    T.truthy(reversed >= 1, "the reversed cast bar was checked")
    ns.Player.Set("cast.reverse", false)
    T.truthy(fields[b.fillFile], "the chosen field returns on a Standard fill")
end)

-- == Adoption, resets, isolation ==

T.test("timing A3: cast and swing adopt every customized fade row, false and zero included, once", function()
    local DUI, ns = load({ on = false })
    for _, path in ipairs({ "playerCastbar", "swing" }) do
        DUI:Set("UnitFrames", path .. ".fade.mode", "always")
        DUI:Set("UnitFrames", path .. ".fade.alpha", 0.25)
        DUI:Set("UnitFrames", path .. ".fade.delay", 0)
        DUI:Set("UnitFrames", path .. ".fade.mouseover", false)
    end
    T.truthy(ns.PlayerTiming.FadeDefaults().delay ~= 0, "the zero below is not PenUltimate UI's default")
    local function raw(v, seen)
        if type(v) ~= "table" then return v end
        seen = seen or {}
        if seen[v] then return "seen" end
        seen[v] = true
        local out = {}
        for k, x in next, v do out[tostring(k)] = raw(x, seen) end
        return out
    end
    local daylight = raw(DUI:GetModule("UnitFrames").db)
    local s = {}
    ns.PlayerTiming.Adopt(s)
    T.deq(raw(DUI:GetModule("UnitFrames").db), daylight, "Daylight UI's settings are not written")
    for _, area in ipairs({ "castFade", "swingFade" }) do
        local f = s[area]
        T.truthy(type(f) == "table", area .. " adopted")
        T.eq(f.mode, "always", area .. ": mode")
        T.eq(f.alpha, 0.25, area .. ": alpha")
        T.eq(f.delay, 0, area .. ": a customized zero is adopted as zero")
        T.eq(f.mouseover, false, area .. ": a switch that is off stays off")
    end
    DUI:Set("UnitFrames", "playerCastbar.fade.alpha", 0.9)
    ns.PlayerTiming.Adopt(s)
    T.eq(s.castFade.alpha, 0.25, "a second read changes nothing")
    T.eq(setting(DUI, "playerCastbar.fade.alpha"), 0.9, "Daylight UI's value untouched")

    -- A field the store already holds stays; its siblings are still adopted.
    local held = { castFade = { mode = "combat" } }
    ns.PlayerTiming.Adopt(held)
    T.eq(held.castFade.mode, "combat")
    T.eq(held.castFade.delay, 0)
    T.eq(held.castFade.mouseover, false)
end)

T.test("timing cast: first adoption takes Daylight UI's customized rows once, never over a set value", function()
    local DUI, ns = load({ on = false })
    DUI:Set("UnitFrames", "playerCastbar.at", "free")
    DUI:Set("UnitFrames", "playerCastbar.height", 20)
    DUI:Set("UnitFrames", "playerCastbar.spell.pos", "center")
    DUI:Set("UnitFrames", "casts.locked", { 0.2, 0.3, 0.4 })
    local s = {}
    ns.PlayerTiming.Adopt(s)
    T.eq(s["cast.at"], "free")
    T.eq(s["cast.height"], 20)
    T.eq(s["castSpell.align"], "CENTER")
    T.truthy(s["cast.lockedColor"] and s["cast.lockedColor"][1] == 0.2 and s["cast.lockedColor"][3] == 0.4,
        "the locked color adopted from casts.locked")
    T.isnil(rawget(s, "cast.interruptedColor"), "casts.interrupted at its default is not adopted")
    T.truthy(s.castAdopted)
    DUI:Set("UnitFrames", "playerCastbar.height", 30)
    ns.PlayerTiming.Adopt(s)
    T.eq(s["cast.height"], 20, "once")
    T.eq(setting(DUI, "playerCastbar.height"), 30, "Daylight UI's value untouched")
end)

T.test("timing cast: a Daylight UI bar above or between the frames is adopted below (T3)", function()
    local DUI, ns = load({ on = false })
    DUI:Set("UnitFrames", "playerCastbar.at", "middle")
    local s = {}
    ns.PlayerTiming.Adopt(s)
    T.isnil(rawget(s, "cast.at"), "below, the default")
end)

T.test("timing cast: Reset to Preset and the element resets touch only PenUltimate UI's keys", function()
    local DUI, ns = load()
    ns.Player.Set("castFill.alpha", 0.4)
    ns.Player.Set("cast.height", 30)
    ns.Player.ResetPart("appearance")
    local st = ns.Player.Settings()
    T.near(st["castFill.alpha"], 0.9, 1e-9)
    T.eq(st["cast.height"], 30, "size keeps through Reset to Preset")
    ns.Player.ResetPart("size")
    T.near(ns.Player.Settings()["cast.height"], 20, 1e-9)
    T.eq(setting(DUI, "playerCastbar.height"), 27, "Daylight UI's value untouched")
end)

T.test("timing cast: Quiet Class fills the cast at the Quiet base and depth", function()
    local _, ns = load()
    ns.Player.Set("preset", "quiet")
    local st = ns.Player.Settings()
    T.eq(st["castFill.base"], "quiet")
    T.eq(st["castFill.depth"], 45)
end)

T.test("timing cast: the Settings Preview's cast bar is its own instance on the sample", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local prev = ns.WorkspacePlayer.Preview()
    T.truthy(prev and prev.cast, "the preview has its own cast bar")
    T.truthy(prev.cast ~= cast(ns), "not the production bar")
    T.truthy(prev.cast.state.test, "drawn from the sample")
    ns.Workspace.Close()
end)

-- == Opt-out ==

T.test("timing cast: opt-out stops every timer and listener and gives the bar back", function()
    local DUI, ns = load()
    startCast(ns)
    local Ca = cast(ns)
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    T.falsy(Ca.holder:IsShown())
    for _, f in ipairs({ Ca.holder, Ca.bar.frame }) do
        for _, child in ipairs({ f:GetChildren() }) do
            T.isnil(child.__scripts and child.__scripts.OnUpdate, "every OnUpdate stopped")
        end
    end
    T.isnil(Ca.state.handles, "listeners released")
    T.eq(setting(DUI, "playerCastbar.enabled"), true)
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

T.test("timing: a cast bar yield during its first take is ended by turning the player frame off and on", function()
    local DUI, ns = load({ on = false })
    backOnDuringTake(DUI, ns, "UnitFrames", "playerCastbar.enabled")
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn(), "the frame is up")
    T.falsy(DUI.APIReport.StoodIn("playerCastbar"), "the cast bar yielded")
    T.eq(setting(DUI, "playerCastbar.enabled"), true, "Daylight UI's cast bar is on")
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.truthy(DUI.APIReport.StoodIn("playerCastbar"), "taken again after off and on")
    T.eq(setting(DUI, "playerCastbar.enabled"), false)
end)
