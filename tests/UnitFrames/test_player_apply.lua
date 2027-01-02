local stub = require("stub")

-- PenUltimate UI's player frame (PenUltimateUI/UnitFrames/Player.lua), split from test_player.lua: the live frame's
-- bindings, start-up failures, and switches during Apply (player-apply-hardening).

local function player(o)
    o = o or {}
    return { name = o.name or "Pinno", class = o.class or "MAGE", isPlayer = true, health = o.health or 620,
        maxHealth = o.maxHealth or 1000, pct = o.pct or 62, mana = o.mana or 300, maxMana = o.maxMana or 500,
        power = o.power, maxPower = o.maxPower, powerType = o.powerType or 0, powerToken = o.powerToken or "MANA",
        dead = o.dead, ghost = o.ghost, feign = o.feign, offline = o.offline, guid = "Player-1-0000TEST",
        leader = o.leader, pvp = o.pvp, level = o.level or 60 }
end

-- PenUltimate UI on Daylight UI's unit frames after login, at 5120 x 1440 and UI scale 0.64. o.on
-- turns the player module on (the Developer Studio's switch) and applies it.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, 0.64)
        if o.before then o.before() end
    end })
    if o.on ~= false then
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
    end
    return DUI, ns
end

local function setting(DUI, path) return DUI.API.GetSetting("UnitFrames", path) end

local function shown(ns)
    local f = ns.Player.Frame()
    return f ~= nil and f.frame:IsShown()
end

-- == The live frame needs its bindings (A4; visual report F2) ==

-- The live frame is nowhere: hidden, nothing held, Daylight UI's frame the player's again.
local function givenBack(DUI, ns, what)
    T.falsy(shown(ns), what .. ": PenUltimate UI's frame is not shown")
    T.falsy(ns.Player.StoodIn(), what .. ": no stand-in held")
    T.falsy(DUI.APIReport.StoodIn("player"), what .. ": Daylight UI records none")
    T.eq(setting(DUI, "player.enabled"), true, what .. ": Daylight UI's frame is the player's")
    local f = ns.Player.Frame()
    T.truthy(f == nil or f.clickCast == nil, what .. ": no binding handle")
end

for _, how in ipairs({ "refused", "missing" }) do
    T.test("player A4: click casting " .. how .. ": no frame shown, nothing held, and a retry works", function()
        local DUI, ns = load({ on = false })
        local real, attempts = ns.me.ClickCast, 0
        if how == "refused" then
            ns.me.ClickCast = function() attempts = attempts + 1 return false end
        else
            ns.me.ClickCast = nil
        end
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
        givenBack(DUI, ns, how)
        if how == "refused" then T.eq(attempts, 1, "one attempt") end
        T.truthy(tostring(ns.Player.Why()):find("click casting", 1, true), "it says why: " .. tostring(ns.Player.Why()))
        T.falsy(ns.Player.Pending(), "nothing left waiting")

        -- The same call again, still refused: still clean, no second hold.
        ns.Player.Apply()
        givenBack(DUI, ns, how .. " again")

        -- Daylight UI answers: the frame comes up whole.
        ns.me.ClickCast = real
        ns.Player.Apply()
        T.truthy(ns.Player.StoodIn() and shown(ns), "taken on the retry")
        T.truthy(ns.Player.Frame().clickCast, "with its bindings")
        T.eq(setting(DUI, "player.enabled"), false)
        T.isnil(ns.Player.Why(), "no reason while it shows")
    end)
end

T.test("player A4: a refusal after a fight is unwound out of combat, and disable stays clean", function()
    local DUI, ns = load({ on = false })
    local real = ns.me.ClickCast
    ns.me.ClickCast = function() return false end
    ns.mod.db.player.enabled = true
    stub.EnterCombat()
    ns.Player.Apply()
    T.truthy(ns.Player.Pending(), "the change waits for the fight's end")
    T.truthy(tostring(ns.Player.Why()):find("fight", 1, true), tostring(ns.Player.Why()))
    T.eq(setting(DUI, "player.enabled"), true, "nothing is taken in a fight")
    stub.LeaveCombat()
    givenBack(DUI, ns, "after the fight")
    T.falsy(ns.Player.Pending())

    -- Off while refused, then on with Daylight UI answering.
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    givenBack(DUI, ns, "disabled")
    ns.me.ClickCast = real
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn() and shown(ns), "on again")
end)

T.test("player A4: Apply called from inside its own start-up does not run twice", function()
    local DUI, ns = load({ on = false })
    local real, depth, deepest = ns.me.ClickCast, 0, 0
    ns.me.ClickCast = function(...)
        depth = depth + 1
        deepest = math.max(deepest, depth)
        ns.Player.Apply()
        depth = depth - 1
        return real(...)
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.eq(deepest, 1, "the inner call did not start a second registration")
    T.truthy(ns.Player.StoodIn() and shown(ns), "the frame is up once")
    T.truthy(ns.Player.Frame().clickCast)
    T.eq(#stub.errors, 0)
end)

T.test("player A4: the reason names what is off", function()
    local DUI, ns = load({ on = false })
    T.truthy(tostring(ns.Player.Why()):find("player frame is off", 1, true), tostring(ns.Player.Why()))
    ns.mod.db.player.enabled = true
    ns.mod.db.enabled = false
    ns.Player.Apply()
    T.truthy(tostring(ns.Player.Why()):find("Enabled", 1, true), "PenUltimate UI's own switch: " .. tostring(ns.Player.Why()))
    ns.mod.db.enabled = true
    DUI:Set("UnitFrames", "player.enabled", false)
    ns.Player.Apply()
    T.truthy(tostring(ns.Player.Why()):find("Daylight UI", 1, true), tostring(ns.Player.Why()))
    T.eq(setting(DUI, "player.enabled"), false, "as the player left it")
end)

-- == Apply under changed state, start-up errors and leftover watchers (player-apply-hardening) ==

T.test("player hardening: after stop, the detached bar's own fade registers no power events again", function()
    local _, ns = load({ on = false, unit = { mana = 0, maxMana = 500, power = 0, maxPower = 500 } })
    local defs = {}
    ns.me.RegisterFade = function(def) defs[def.key] = def; return true end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local P, f = ns.Player, ns.Player.Frame()
    local power = defs[P.POWER_MOVER]
    T.truthy(P.Set("powerAt", "free"))
    T.truthy(P.Set("powerOwnFade", true))
    T.truthy(P.SetFade("powerFade", "empty", true))
    T.truthy(P.SetFade("powerFade", "full", true))
    power.cap()
    T.truthy(f.endsWatch:IsEventRegistered("UNIT_POWER_FREQUENT"), "watched while it runs")

    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    T.falsy(f.endsWatch:IsEventRegistered("UNIT_POWER_FREQUENT"), "let go at stop")
    T.isnil(power.cap(), "the next fade update caps nothing")
    T.falsy(f.endsWatch:IsEventRegistered("UNIT_POWER_FREQUENT"), "UNIT_POWER_FREQUENT stays off")
    T.falsy(f.endsWatch:IsEventRegistered("UNIT_DISPLAYPOWER"), "UNIT_DISPLAYPOWER stays off")

    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    power.cap()
    T.truthy(f.endsWatch:IsEventRegistered("UNIT_POWER_FREQUENT"), "watched again once it runs again")
end)

T.test("player hardening: player.enabled switched off from a callback inside Apply is applied when it ends", function()
    local DUI, ns = load({ on = false })
    local real, inner = ns.me.ClickCast, 0
    ns.me.ClickCast = function(...)
        inner = inner + 1
        ns.mod.db.player.enabled = false
        ns.Player.Apply()
        return real(...)
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.eq(inner, 1, "the callback ran once")
    givenBack(DUI, ns, "switched off mid-Apply")
    T.truthy(tostring(ns.Player.Why()):find("player frame is off", 1, true), tostring(ns.Player.Why()))
    T.eq(#stub.errors, 0)
end)

T.test("player hardening: Daylight UI's frame taken back from a callback inside Apply is applied when it ends", function()
    local DUI, ns = load({ on = false })
    local real = ns.me.ClickCast
    ns.me.ClickCast = function(...)
        DUI:Set("UnitFrames", "player.enabled", true)
        return real(...)
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.falsy(shown(ns), "PenUltimate UI's frame is not shown")
    T.falsy(ns.Player.StoodIn(), "no stand-in held")
    T.falsy(DUI.APIReport.StoodIn("player"), "Daylight UI records none")
    T.eq(setting(DUI, "player.enabled"), true, "Daylight UI's frame is the player's")
    T.isnil(ns.Player.Frame().clickCast, "no binding handle")
    T.truthy(tostring(ns.Player.Why()):find("switched Daylight UI's player frame back on", 1, true), tostring(ns.Player.Why()))
    T.eq(#stub.errors, 0)
end)

T.test("player hardening: a callback that asks for Apply on every pass gets a bounded number of passes", function()
    local _, ns = load({ on = false })
    local passes = 0
    local realTake = ns.Daylight.Take
    ns.Daylight.Take = function(what, ...)
        if what == "player" then
            passes = passes + 1
            ns.Player.Apply()
        end
        return realTake(what, ...)
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.Daylight.Take = realTake
    T.eq(passes, 3, "the first pass and two more")
    T.truthy(ns.Player.StoodIn() and shown(ns), "the last pass's state stands")

    -- The guard is clear: the next call runs once.
    passes = 0
    ns.Daylight.Take = function(what, ...)
        if what == "player" then passes = passes + 1 end
        return realTake(what, ...)
    end
    ns.Player.Apply()
    ns.Daylight.Take = realTake
    T.eq(passes, 1)
end)

T.test("player hardening: an error in start-up after the bindings leaves nothing held, and Why says so", function()
    local DUI, ns = load({ on = false })
    local realAuras = ns.PlayerAuras.Apply
    ns.PlayerAuras.Apply = function() error("injected start-up failure") end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.PlayerAuras.Apply = realAuras
    givenBack(DUI, ns, "start-up raised")
    T.truthy(tostring(ns.Player.Why()):find("raised an error", 1, true), tostring(ns.Player.Why()))
    T.eq(#stub.errors, 1, "reported once")
    T.truthy(tostring(stub.errors[1]):find("injected start-up failure", 1, true), tostring(stub.errors[1]))

    -- The next Apply starts clean.
    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn() and shown(ns), "up on the retry")
    T.truthy(ns.Player.Frame().clickCast)
    T.isnil(ns.Player.Why())
end)

T.test("player hardening: without Daylight UI's SafeReturn, Run reports an error and the Apply guard resets", function()
    local DUI, ns = load({ on = false })
    local safe = DUI.SafeReturn
    DUI.SafeReturn = nil
    local ok, a, b = ns.Daylight.Run(function(x) return x, "two" end, "one")
    T.eq(ok, true)
    T.eq(a, "one")
    T.eq(b, "two")
    local raised, ranOk = pcall(ns.Daylight.Run, function() error("injected run failure") end)
    T.truthy(raised, "Run does not raise")
    T.eq(ranOk, false)
    T.eq(#stub.errors, 1, "the game's error handler has it")

    local realTake = ns.Daylight.Take
    ns.Daylight.Take = function() error("injected apply failure") end
    ns.mod.db.player.enabled = true
    raised = pcall(ns.Player.Apply)
    ns.Daylight.Take = realTake
    DUI.SafeReturn = safe
    T.truthy(raised, "Apply does not raise")
    T.eq(#stub.errors, 2)
    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn() and shown(ns), "the next Apply runs")
end)

T.test("player hardening: Why tells an override that keeps Daylight UI's switch on from a frame that is off", function()
    local DUI, ns = load({ on = false })
    local h = ns.API.For("OtherPlugin").Override("UnitFrames", "player.enabled", true)
    T.truthy(h, "another plugin holds Daylight UI's switch on")
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.API.Off(h)
    T.falsy(ns.Player.StoodIn())
    T.eq(setting(DUI, "player.enabled"), true)
    local held = tostring(ns.Player.Why())
    T.truthy(held:find("OtherPlugin keeps Daylight UI's player frame switched on", 1, true), held)

    DUI:Set("UnitFrames", "player.enabled", false)
    ns.Player.Apply()
    local off = tostring(ns.Player.Why())
    T.truthy(off:find("Daylight UI's player frame is off", 1, true), off)
    T.truthy(held ~= off, "the two read differently")
end)

-- == Start-up failures and switches during Apply (player-apply-hardening, Codex round one) ==

-- t[k] raises on its nth call, then puts the real one back.
local function failOn(t, k, nth)
    local real, n = t[k], 0
    t[k] = function(...)
        n = n + 1
        if n == (nth or 1) then
            t[k] = real
            error("injected failure in " .. k .. " #" .. n)
        end
        return real(...)
    end
    return function() if t[k] ~= real then t[k] = real end end
end

-- Every Daylight UI handle made from here on, and whether it was released.
local function recordHandles(ns)
    local live, on, off = {}, ns.me.On, ns.API.Off
    ns.me.On = function(...)
        local h = on(...)
        if h ~= nil then live[h] = select(1, ...) end
        return h
    end
    ns.API.Off = function(h, ...)
        live[h] = nil
        return off(h, ...)
    end
    return function()
        local left = {}
        for _, e in pairs(live) do left[#left + 1] = tostring(e) end
        table.sort(left)
        return table.concat(left, ",")
    end
end

local function eventsOf(frame)
    local n = 0
    for _ in pairs(frame.__events or {}) do n = n + 1 end
    return n
end

-- Nothing of the live frame is left: hidden, no stand-in of the three, no binding, no events.
local function nothingHeld(DUI, ns, what)
    givenBack(DUI, ns, what)
    T.falsy(DUI.APIReport.StoodIn("playerCastbar"), what .. ": no cast bar stand-in")
    T.falsy(DUI.APIReport.StoodIn("swing"), what .. ": no swing stand-in")
    local f = ns.Player.Frame()
    if f then T.eq(eventsOf(f.events), 0, what .. ": no frame events") end
    if f and f.combat then
        T.eq(eventsOf(f.combat), 0, what .. ": no combat watch")
        T.isnil(f.combatWatch, what .. ": no combat handle")
    end
end

T.test("player hardening: a swing lane that fails to build leaves nothing registered, and disable stays clean", function()
    local DUI, ns = load({ on = false })
    local left = recordHandles(ns)
    local _, watchers = ns.Layout.Listening()
    failOn(ns.PlayerTiming, "NewBar", 2)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    nothingHeld(DUI, ns, "a swing lane raised")
    T.eq(left(), "", "every listener released")
    T.eq(select(2, ns.Layout.Listening()), watchers, "no layout watcher left")
    T.truthy(tostring(ns.Player.Why()):find("raised an error", 1, true), tostring(ns.Player.Why()))

    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn() and shown(ns) and ns.Player.Frame().clickCast, "a clean retry")
    T.truthy(DUI.APIReport.StoodIn("playerCastbar"), "the cast bar too")
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    nothingHeld(DUI, ns, "disabled")
    T.eq(left(), "", "every listener released after disable")
    T.eq(select(2, ns.Layout.Listening()), watchers)
end)

T.test("player hardening: Daylight UI's frame switched back on and then an error keeps the player's frame and the reason", function()
    local DUI, ns = load({ on = false })
    local real = ns.PlayerAuras.Apply
    ns.PlayerAuras.Apply = function()
        ns.PlayerAuras.Apply = real
        DUI:Set("UnitFrames", "player.enabled", true)
        error("injected failure after the switch")
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.PlayerAuras.Apply = real
    nothingHeld(DUI, ns, "switched back on, then raised")
    T.truthy(tostring(ns.Player.Why()):find("raised an error", 1, true), tostring(ns.Player.Why()))

    ns.Player.Apply()
    givenBack(DUI, ns, "the next Apply")
    T.truthy(tostring(ns.Player.Why()):find("switched Daylight UI's player frame back on", 1, true), tostring(ns.Player.Why()))
end)

T.test("player hardening: a listener that fails to register leaves the first one released", function()
    local DUI, ns = load({ on = false })
    local left = recordHandles(ns)
    local on, styled, fired = ns.me.On, false, 0
    ns.me.On = function(event, fn, ...)
        if event == "StyleChanged" and not styled then
            styled = true
            return on(event, function(...) fired = fired + 1 return fn(...) end, ...)
        end
        if event == "SettingChanged" and styled then
            ns.me.On = on
            error("injected failure in the second listener")
        end
        return on(event, fn, ...)
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.me.On = on
    nothingHeld(DUI, ns, "second listener raised")
    T.eq(left(), "", "the first listener released")
    DUI.Fire("StyleChanged")
    T.eq(fired, 0, "the first listener no longer runs")
    ns.Player.Apply()
    T.truthy(shown(ns), "a clean retry")
end)

-- Another plugin's SettingChanged callback switches Daylight UI's frame back on while PenUltimate UI's
-- stand-in is being taken, then asks for Apply (Codex round two): the take yields for good.
for _, how in ipairs({ "player", "plugin" }) do
    T.test("player hardening: Daylight UI's frame switched back on during the take is a yield (" .. how .. ")", function()
        local DUI, ns = load({ on = false })
        local other = ns.API.For("OtherPlugin")
        local h
        h = other.On("SettingChanged", function(scope, path, value)
            if scope == "UnitFrames" and path == "player.enabled" and value == false and h then
                ns.API.Off(h)
                h = nil
                if how == "plugin" then
                    other.SetSetting("UnitFrames", "player.enabled", true)
                else
                    DUI:Set("UnitFrames", "player.enabled", true)
                end
                ns.Player.Apply()
            end
        end)
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
        givenBack(DUI, ns, "switched on during the take")
        T.isnil((ns.Daylight.SettingInfo("UnitFrames", "player.enabled") or {}).heldBy, "no plugin holds it")
        local why = tostring(ns.Player.Why())

        -- A change made during the stand-in carries its "hold" source, so nobody is named.

        local want = "something switched Daylight UI's player frame back on"
        T.truthy(why:find(want, 1, true), why)
        T.falsy(why:find("keeps", 1, true), "no override named: " .. why)

        ns.Player.Apply()
        givenBack(DUI, ns, "a later Apply")
        T.truthy(tostring(ns.Player.Why()):find(want, 1, true), tostring(ns.Player.Why()))
    end)
end

T.test("player hardening: a switch back on during a take PenUltimate UI started through me.Set names nobody", function()
    local DUI, ns = load({ on = false })
    local other = ns.API.For("OtherPlugin")
    local h
    h = other.On("SettingChanged", function(scope, path, value)
        if scope == "UnitFrames" and path == "player.enabled" and value == false and h then
            ns.API.Off(h)
            h = nil
            other.SetSetting("UnitFrames", "player.enabled", true)
        end
    end)
    T.truthy(ns.Daylight.SetOwn("player.enabled", true), "saved as the Studio does")
    ns.Player.Apply()
    givenBack(DUI, ns, "switched on during the take")
    local why = tostring(ns.Player.Why())
    T.falsy(why:find("PenUltimateUI", 1, true), "PenUltimate UI is never who switched it back: " .. why)
    T.truthy(why:find("something switched Daylight UI's player frame back on", 1, true), why)
end)

T.test("player hardening: Why names who switched a held frame back on when Daylight UI says", function()
    for _, who in ipairs({ "player", "plugin" }) do
        local DUI, ns = load()
        T.truthy(ns.Player.StoodIn(), who .. ": held")
        if who == "player" then
            DUI.WithSource("player", DUI.Set, DUI, "UnitFrames", "player.enabled", true)
        else
            T.truthy(ns.API.For("OtherPlugin").SetSetting("UnitFrames", "player.enabled", true), "saved")
        end
        givenBack(DUI, ns, who)
        local want = who == "player" and "the player turned Daylight UI's player frame back on"
            or "OtherPlugin switched Daylight UI's player frame back on"
        T.truthy(tostring(ns.Player.Why()):find(want, 1, true), who .. ": " .. tostring(ns.Player.Why()))
        ns.Player.Apply()
        givenBack(DUI, ns, who .. ", a later Apply")
        T.truthy(tostring(ns.Player.Why()):find(want, 1, true), who .. ": " .. tostring(ns.Player.Why()))
    end
end)

T.test("player hardening: a fade registration that fails is made whole on the retry", function()
    local DUI, ns = load({ on = false })
    local defs = {}
    ns.me.RegisterFade = function(def) defs[def.key] = def; return true end
    failOn(ns.me, "RegisterFade", 1)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    nothingHeld(DUI, ns, "the first fade raised")
    ns.Player.Apply()
    T.truthy(shown(ns), "up on the retry")
    T.truthy(defs.player, "the frame's fade")
    T.truthy(defs[ns.Player.POWER_MOVER], "the power bar's fade")
end)

T.test("player hardening: without SafeReturn, an error handler that raises does not strand the Apply guard", function()
    local DUI, ns = load({ on = false })
    local safe, handler = DUI.SafeReturn, _G.geterrorhandler
    DUI.SafeReturn = nil
    _G.geterrorhandler = function() return function() error("the handler raised too") end end
    local raised, ok = pcall(ns.Daylight.Run, function() error("injected") end)
    local realTake = ns.Daylight.Take
    ns.Daylight.Take = function() error("injected apply failure") end
    ns.mod.db.player.enabled = true
    local applied = pcall(ns.Player.Apply)
    ns.Daylight.Take = realTake
    DUI.SafeReturn, _G.geterrorhandler = safe, handler
    T.truthy(raised, "Run does not raise")
    T.eq(ok, false)
    T.truthy(applied, "Apply does not raise")
    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn() and shown(ns), "the next Apply runs")
end)

-- What a player sees of the live frame once it is up: Daylight UI's mover placement lays it out,
-- and the mover's scale reaches the frame that shows.
local function playerSees(DUI, ns, what)
    local P = ns.Player.Production
    local key = ns.Layout.MoverKey(ns.Player.KEY)
    local layout, n = P.Layout, 0
    P.Layout = function(...) n = n + 1 return layout(...) end
    DUI.Fire("MoverApplied", key)
    P.Layout = layout
    T.truthy(n >= 1, what .. ": a mover placement lays the frame out (" .. n .. ")")
    ns.Daylight.Mover.SetPieceScale(key, 1.4)
    local f = ns.Player.Frame().frame
    T.truthy(f:IsShown() and math.abs(f:GetScale() - DUI.Movers.Scale(key)) < 1e-6 and f:GetScale() > 1.2,
        what .. ": the mover's scale reaches the frame that shows (" .. f:GetScale() .. ")")
    T.eq(rawget(_G, "PenUltimateUIPlayerFrame"), f, what .. ": the button's global name is the frame that shows")
    ns.Daylight.Mover.SetPieceScale(key, 1)
end

T.test("player hardening: a layout listener that fails unwinds start-up, and the retry is laid out", function()
    local DUI, ns = load({ on = false })
    DUI:Set("PenUltimateUI", "xp.enabled", false)
    DUI:Set("PenUltimateUI", "healerMana.enabled", false)
    ns.Daylight.SetOwn("focustarget.enabled", false)
    if ns.Player.Boss then ns.Daylight.SetOwn("boss.enabled", false) end
    T.falsy(ns.Layout.Listening(), "nothing listens before the frame")
    local left = recordHandles(ns)
    local on = ns.me.On
    ns.me.On = function(event, ...)
        if event == "FramePlaced" then error("injected FramePlaced failure") end
        return on(event, ...)
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.me.On = on
    nothingHeld(DUI, ns, "FramePlaced refused")
    T.eq(left(), "", "every listener released")
    T.falsy(ns.Layout.Listening(), "no layout watcher left")
    T.truthy(tostring(ns.Player.Why()):find("raised an error", 1, true), tostring(ns.Player.Why()))

    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn() and shown(ns), "up on the retry")
    playerSees(DUI, ns, "the retry")
end)

T.test("player hardening: a grip that fails to build leaves the mover on the frame that shows", function()
    local DUI, ns = load({ on = false })
    failOn(ns.Layout, "Grip", 1)
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    nothingHeld(DUI, ns, "the grip raised")
    ns.Player.Apply()
    T.truthy(ns.Player.StoodIn() and shown(ns), "up on the retry")
    T.truthy(ns.Player.Frame().grip, "with its grip")
    playerSees(DUI, ns, "the retry")
end)

-- Each step of the live frame's start-up and each builder it calls, failing in turn.
local FAILS = {
    { "Render.Bar", function(ns) return ns.Render, "Bar" end, 1 },
    { "Layout.Mover", function(ns) return ns.Layout, "Mover" end, 1 },
    { "Layout.Grip", function(ns) return ns.Layout, "Grip" end, 1 },
    { "Daylight.ClickCast", function(ns) return ns.Daylight, "ClickCast" end, 1 },
    { "Player.WatchCombat", function(ns) return ns.Player, "WatchCombat" end, 1 },
    { "Layout.Watch", function(ns) return ns.Layout, "Watch" end, 1 },
    { "Layout.Watch", function(ns) return ns.Layout, "Watch" end, 2 },
    { "Layout.Active", function(ns) return ns.Layout, "Active" end, 1 },
    { "Player.Layout", function(ns) return ns.Player.Production, "Layout" end, 1 },
    { "PlayerAuras.Apply", function(ns) return ns.PlayerAuras, "Apply" end, 1 },
    { "PlayerTiming.New", function(ns) return ns.PlayerTiming, "New" end, 1 },
    { "PlayerSwing.New", function(ns) return ns.PlayerSwing, "New" end, 1 },
    { "Daylight.Take", function(ns) return ns.Daylight, "Take" end, 1 },
    { "Daylight.Take", function(ns) return ns.Daylight, "Take" end, 2 },
    { "Daylight.Take", function(ns) return ns.Daylight, "Take" end, 3 },
}
for n = 1, 3 do
    FAILS[#FAILS + 1] = { "PlayerTiming.NewBar", function(ns) return ns.PlayerTiming, "NewBar" end, n }
    FAILS[#FAILS + 1] = { "Render.NewView", function(ns) return ns.Render, "NewView" end, n }
end
for n = 1, 4 do FAILS[#FAILS + 1] = { "me.RegisterFade", function(ns) return ns.me, "RegisterFade" end, n } end
for n = 1, 12 do FAILS[#FAILS + 1] = { "me.On", function(ns) return ns.me, "On" end, n } end

-- The two sweeps below run in test_player_apply_steps.lua, which loads this file with a T whose
-- tests do not run, so neither file passes the runner's CPU budget. Each takes the runner's T.
local function registerSteps(T)
    T.test("player hardening: each start-up step failing in turn leaves nothing held, and a clean retry works", function()
        for _, c in ipairs(FAILS) do
            local what = c[1] .. " #" .. c[3]
            local DUI, ns = load({ on = false })
            local left = recordHandles(ns)
            local _, watchers = ns.Layout.Listening()
            local t, k = c[2](ns)
            local restore = failOn(t, k, c[3])
            ns.mod.db.player.enabled = true
            ns.Player.Apply()
            restore()
            if shown(ns) then

                -- The failure was absorbed below the frame: it is up whole.

                T.truthy(ns.Player.StoodIn() and ns.Player.Frame().clickCast, what .. ": up whole")
                T.isnil(ns.Player.Why(), what)
                playerSees(DUI, ns, what)
            else
                nothingHeld(DUI, ns, what)
                T.eq(left(), "", what .. ": every listener released")
                T.eq(select(2, ns.Layout.Listening()), watchers, what .. ": no layout watcher left")
                T.truthy(ns.Player.Why(), what .. ": a reason")
                ns.Player.Apply()
                T.truthy(ns.Player.StoodIn() and shown(ns) and ns.Player.Frame().clickCast, what .. ": a clean retry")
                T.truthy(DUI.APIReport.StoodIn("playerCastbar"), what .. ": the cast bar on the retry")
                T.isnil(ns.Player.Why(), what .. ": no reason on the retry")
                playerSees(DUI, ns, what .. ", the retry")
            end
            ns.mod.db.player.enabled = false
            ns.Player.Apply()
            nothingHeld(DUI, ns, what .. " then disabled")
            T.eq(left(), "", what .. ": every listener released after disable")
            T.eq(select(2, ns.Layout.Listening()), watchers, what .. ": no layout watcher left after disable")
        end
    end)

    -- Each point inside Apply where Daylight UI's frame can be switched back on, with and without an
    -- error after it.
    local SWITCHES = {
        -- Daylight.ClickCast runs me.ClickCast under Daylight UI's guard: its error is a refusal.
        { "me.ClickCast", function(ns) return ns.me, "ClickCast" end, guarded = true },
        { "Layout.Watch", function(ns) return ns.Layout, "Watch" end },
        { "Player.Layout", function(ns) return ns.Player.Production, "Layout" end },
        { "me.RegisterFade", function(ns) return ns.me, "RegisterFade" end },
        { "PlayerAuras.Apply", function(ns) return ns.PlayerAuras, "Apply" end },
        { "PlayerTiming.New", function(ns) return ns.PlayerTiming, "New" end },
    }

    T.test("player hardening: Daylight UI's frame switched back on anywhere in Apply stays the player's", function()
        for _, c in ipairs(SWITCHES) do
            for _, raise in ipairs({ false, true }) do
                local what = c[1] .. (raise and " then raised" or "")
                local DUI, ns = load({ on = false })
                local t, k = c[2](ns)
                local real = t[k]
                t[k] = function(...)
                    t[k] = real
                    DUI:Set("UnitFrames", "player.enabled", true)
                    if raise then error("injected after the switch") end
                    return real(...)
                end
                ns.mod.db.player.enabled = true
                ns.Player.Apply()
                t[k] = real
                nothingHeld(DUI, ns, what)
                local want = (raise and not c.guarded) and "raised an error" or "switched Daylight UI's player frame back on"
                T.truthy(tostring(ns.Player.Why()):find(want, 1, true), what .. ": " .. tostring(ns.Player.Why()))
                ns.Player.Apply()
                givenBack(DUI, ns, what .. ", the next Apply")
                T.truthy(tostring(ns.Player.Why()):find("switched Daylight UI's player frame back on", 1, true),
                    what .. ": " .. tostring(ns.Player.Why()))
            end
        end
    end)
end

return { registerSteps = registerSteps }
