local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates, first look fix pass (Codex review of 910d760, temp/reviews/p2-plates-look1.md):
-- B1 the ghost never calls a refused region, B2 a ghost timer acts only for its own wait or fade
-- and a fade ends with its plate, B3 a health tick allocates nothing, B4 Rail Y keeps the rail
-- under the aura rows, C1 the custom quest color follows Daylight UI's quest read, C3 Daylight
-- UI's own target highlight rows on the page.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors(what) T.eq(table.concat(stub.errors, "\n"), "", what) end

local function near(a, b, what, tol)
    T.truthy(type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (tol or 1e-4),
        (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function setIn(ns, set, key, v)
    ns.mod.db.plates[set] = ns.mod.db.plates[set] or {}
    ns.mod.db.plates[set][key] = v
    ns.Plates.Repaint()
end

-- The ghost's game timers, held here instead of the stub's queue so a test fires each one by
-- hand. A C_Timer.After from Plates.lua is held too, as a timer nothing can cancel, so these
-- tests read the same on a ghost built on After.
local function heldTimers()
    local list = {}
    C_Timer.NewTimer = function(d, fn)
        local h = { d = d }
        function h:Cancel() self.cancelled = true end
        list[#list + 1] = { fn = fn, h = h }
        return h
    end
    local after = C_Timer.After
    C_Timer.After = function(d, fn)
        local info = debug.getinfo(2, "S")
        if info and info.source:find("Plates%.lua$") then
            list[#list + 1] = { fn = fn, h = { d = d } }
            return
        end
        return after(d, fn)
    end
    function list.fire(i)
        local t = list[i]
        if t.h.cancelled then return false end
        t.h.cancelled = true
        t.fn(t.h)
        return true
    end
    return list
end

local function value(s) return stub.Plain(s.ghostBar:GetValue()) end

-- Calls PenUltimate UI made on a region the client refuses (the stub's "bad self" count).
local function locked(f)
    local before = stub.lockErrors
    f()
    return stub.lockErrors - before
end

-- After a refusal: the plate removed, reused for a friendly player, then the plates off. The
-- skin leaves the plate each time and nothing refused is called.
local function recovers(ns, s, p, what)
    W.hide("nameplate1")
    T.falsy(s.on, what .. ": undone on removal")
    T.falsy(s.tex.ghost:IsShown(), what .. ": no ghost after removal")
    local q = W.show("nameplate1", W.friendPlayer())
    T.eq(q, p, what .. ": the frame reused")
    T.falsy(s.on, what .. ": a friendly player stays native")
    T.falsy(s.root:IsShown() or s.tex.ghost:IsShown(), what .. ": nothing of PenUltimate UI's")
    W.hide("nameplate1")
    W.show("nameplate1", W.mob("Boar", { health = 60, maxHealth = 100 }))
    T.truthy(s.on, what .. ": a new enemy draws again")
    W.switch(ns, false)
    T.falsy(s.on, what .. ": switched off")
    T.falsy(s.tex.ghost:IsShown(), what .. ": no ghost when off")
end

-- == B1: refusals on the health path and the timers ==

T.test("look1 fix B1: a helper refused between paint and UNIT_HEALTH is never called", function()
    local _, ns = W.load()
    local timers = heldTimers()
    local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
    local s = skin(ns, p)
    W.forbid(s.ghostBar)
    stub.units.nameplate1.health = 40
    local n = locked(function()
        stub.FireEvent("UNIT_HEALTH", "nameplate1")
        stub.FireEvent("UNIT_HEALTH", "nameplate1")
    end)
    T.eq(n, 0, "no call on the refused helper")
    T.truthy(s.refused, "the lifecycle refused")
    T.eq(#timers, 0, "no wait started")
    W.allow(s.ghostBar)
    noErrors()
    recovers(ns, s, p, "helper at UNIT_HEALTH")
    noErrors()
end)

T.test("look1 fix B1: a helper refused between hold and drain is never called", function()
    local _, ns = W.load()
    local timers = heldTimers()
    local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
    local s = skin(ns, p)
    stub.units.nameplate1.health = 40
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    T.truthy(s.ghost.holding, "holding")
    T.eq(#timers, 1, "one wait")
    W.forbid(s.ghostBar)
    local n = locked(function() timers.fire(1) end)
    T.eq(n, 0, "the wait's end calls nothing refused")
    T.truthy(s.refused, "the lifecycle refused")
    W.allow(s.ghostBar)
    noErrors()
    recovers(ns, s, p, "helper at the drain")
    noErrors()
end)

T.test("look1 fix B1: a ghost texture refused during a fade is never called, then cleaned up", function()
    local _, ns = W.load()
    local timers = heldTimers()
    local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
    local s = skin(ns, p)
    setIn(ns, "other", "ghostStyle", "fade")
    stub.units.nameplate1.health = 40
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    timers.fire(1)
    T.truthy(s.ghost.fading, "fading")
    T.eq(#timers, 2, "the fade's timer")
    W.forbid(s.tex.ghost)
    local n = locked(function() timers.fire(2) end)
    T.eq(n, 0, "the fade's end calls nothing refused")
    T.truthy(s.refused)
    n = locked(function() W.hide("nameplate1") end)
    T.eq(n, 0, "removal skips the refused texture")
    T.truthy(s.dirty, "and owes it")
    W.allow(s.tex.ghost)
    noErrors()
    W.show("nameplate1", W.friendPlayer())
    T.falsy(s.tex.ghost:IsShown(), "the next route hides it once it answers")
    T.falsy(s.dirty)
    W.hide("nameplate1")
    W.show("nameplate1", W.mob("Boar", { health = 60, maxHealth = 100 }))
    T.truthy(s.on, "a new enemy draws again")
    W.switch(ns, false)
    T.falsy(s.tex.ghost:IsShown(), "off")
    noErrors()
end)

-- == B2: a timer acts only for its own wait or fade ==

T.test("look1 fix B2: an old enemy's wait never drains the next enemy's ghost on the reused plate", function()
    local _, ns = W.load()
    local timers = heldTimers()
    local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
    local s = skin(ns, p)
    stub.units.nameplate1.health = 40
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    T.truthy(s.ghost.holding, "the first enemy holds")
    W.hide("nameplate1")
    T.truthy(timers[1].h.cancelled, "removal cancels its wait")
    local q = W.show("nameplate1", W.mob("Sow", { health = 70, maxHealth = 100 }))
    T.eq(q, p, "the same frame")
    T.eq(value(s), 70)
    stub.units.nameplate1.health = 25
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    T.truthy(s.ghost.holding, "the second enemy holds")
    T.falsy(timers.fire(1), "the first enemy's wait never runs")
    T.truthy(s.ghost.holding, "the second keeps its wait")
    T.eq(value(s), 70)
    T.truthy(timers.fire(#timers), "its own wait runs")
    T.eq(value(s), 25, "and drains it")
    noErrors()
end)

T.test("look1 fix B2: an old fade's end never ends the next fade", function()
    local _, ns = W.load()
    local timers = heldTimers()
    local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
    local s = skin(ns, p)
    setIn(ns, "other", "ghostStyle", "fade")
    stub.units.nameplate1.health = 40
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    timers.fire(1)
    local oldFade = #timers
    W.hide("nameplate1")
    T.truthy(timers[oldFade].h.cancelled, "removal cancels the fade's timer")
    W.show("nameplate1", W.mob("Sow", { health = 70, maxHealth = 100 }))
    stub.units.nameplate1.health = 30
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    timers.fire(#timers)
    T.truthy(s.ghost.fading, "the second enemy fades")
    T.falsy(timers.fire(oldFade), "the old fade's end never runs")
    T.truthy(s.ghost.fading, "the second fade goes on")
    T.eq(value(s), 70)
    timers.fire(#timers)
    T.falsy(s.ghost.fading)
    T.eq(value(s), 30)
    noErrors()
end)

-- Daylight UI's motion driver and PenUltimate UI's ghost ease stepped dt seconds, n times.
local function step(DUI, ns, dt, n)
    for _ = 1, n or 1 do
        local d = DUI.Motion.Driver()
        if d then stub.RunOnUpdate(d, dt) end
        local g = ns.Plates.GhostDriver and ns.Plates.GhostDriver()
        if g then stub.RunOnUpdate(g, dt) end
    end
end

local function ghostAlpha(s) return select(4, s.tex.ghost:GetVertexColor()) end

T.test("look1 fix B2: removal stops a running fade; the next ghost shows at its set opacity", function()
    stub.AlphaRule = true
    local DUI, ns = W.load()
    local timers = heldTimers()
    local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
    local s = skin(ns, p)
    setIn(ns, "other", "ghostStyle", "fade")
    setIn(ns, "other", "ghostAlpha", 0.25)
    near(ghostAlpha(s), 0.25, "the set opacity")
    stub.units.nameplate1.health = 40
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    timers.fire(1)
    step(DUI, ns, 0.05, 2)
    T.truthy(ghostAlpha(s) < 0.25, "fading")
    W.hide("nameplate1")
    setIn(ns, "other", "ghostStyle", "drain")
    W.show("nameplate1", W.mob("Sow", { health = 70, maxHealth = 100 }))
    stub.units.nameplate1.health = 30
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    T.truthy(s.ghost.holding, "a new hold")
    step(DUI, ns, 0.1, 20)
    near(ghostAlpha(s), 0.25, "the old ease no longer moves the new ghost")
    T.truthy(s.tex.ghost:IsShown())
    stub.AlphaRule = nil
    noErrors()
end)

T.test("look1 fix B2: a finished fade gives the ghost back its set opacity", function()
    stub.AlphaRule = true
    local DUI, ns = W.load()
    local timers = heldTimers()
    local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
    local s = skin(ns, p)
    setIn(ns, "other", "ghostStyle", "fade")
    setIn(ns, "other", "ghostAlpha", 0.25)
    stub.units.nameplate1.health = 40
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    timers.fire(1)
    step(DUI, ns, 0.1, 20)
    timers.fire(#timers)
    near(ghostAlpha(s), 0.25, "back at 0.25 after the fade, not 1")
    stub.units.nameplate1.health = 20
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    T.truthy(s.ghost.holding)
    near(ghostAlpha(s), 0.25, "the next hold at its set opacity")
    stub.AlphaRule = nil
    noErrors()
end)

T.test("look1 fix B2: the ghost, the plates or PenUltimate UI switched off cancels pending work", function()
    for _, how in ipairs({ "ghost", "plates", "puui" }) do
        local _, ns = W.load()
        local timers = heldTimers()
        local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
        local s = skin(ns, p)
        stub.units.nameplate1.health = 40
        stub.FireEvent("UNIT_HEALTH", "nameplate1")
        T.truthy(s.ghost.holding, how)
        if how == "ghost" then
            setIn(ns, "other", "ghost", false)
        elseif how == "plates" then
            W.switch(ns, false)
        else
            ns.mod.db.enabled = false
            ns.Plates.Apply()
        end
        T.truthy(timers[1].h.cancelled, how .. ": the wait cancelled")
        T.falsy(s.ghost.holding, how)
        T.falsy(s.tex.ghost:IsShown(), how .. ": no ghost")
        noErrors(how)
    end
end)

-- == Ghost lifecycle: a refusal during a running fade (Codex review of ba75809, temp/reviews/
-- p2-plates-look1b.md B1 and B2) ==

-- An enemy at 80 dropped to 40 with Fade at opacity 0.25, its wait run and its fade one step in.
local function fadeUnder(DUI, ns)
    local timers = heldTimers()
    local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
    local s = skin(ns, p)
    setIn(ns, "other", "ghostStyle", "fade")
    setIn(ns, "other", "ghostAlpha", 0.25)
    stub.units.nameplate1.health = 40
    stub.FireEvent("UNIT_HEALTH", "nameplate1")
    timers.fire(1)
    step(DUI, ns, 0.05)
    T.truthy(s.ghost.fading, "fading")
    T.truthy(ghostAlpha(s) < 0.25 and ghostAlpha(s) > 0, "part way down")
    return p, s, timers
end

T.test("ghost lifecycle B1: a texture refused mid-fade gets no call from the running ease", function()
    stub.AlphaRule = true
    local DUI, ns = W.load()
    local p, s = fadeUnder(DUI, ns)
    W.forbid(s.tex.ghost)
    local n = locked(function()
        stub.units.nameplate1.health = 39
        stub.FireEvent("UNIT_HEALTH", "nameplate1")
    end)
    T.eq(n, 0, "the health handler finds the refusal")
    T.truthy(s.refused, "the lifecycle refused")
    T.falsy(s.ghost.fading, "the fade ended")
    n = locked(function() step(DUI, ns, 0.05, 4) end)
    T.eq(n, 0, "four ease steps call nothing refused")
    n = locked(function() step(DUI, ns, 0.1, 20) end)
    T.eq(n, 0, "nor the rest of its time")
    W.allow(s.tex.ghost)
    noErrors()
    recovers(ns, s, p, "texture refused mid-fade")
    stub.AlphaRule = nil
    noErrors()
end)

T.test("ghost lifecycle B2: a fade left by a refusal never moves the next enemy's ghost", function()
    for _, order in ipairs({ "access back, then removed", "removed, then access back" }) do
        stub.AlphaRule = true
        local DUI, ns = W.load()
        local p, s = fadeUnder(DUI, ns)
        local n = locked(function()
            W.forbid(s.tex.ghost)
            stub.units.nameplate1.health = 39
            stub.FireEvent("UNIT_HEALTH", "nameplate1")
            if order == "access back, then removed" then
                W.allow(s.tex.ghost)
                W.hide("nameplate1")
            else
                W.hide("nameplate1")
                W.allow(s.tex.ghost)
            end
        end)
        T.eq(n, 0, order .. ": nothing refused called")
        setIn(ns, "other", "ghostStyle", "drain")
        local q = W.show("nameplate1", W.mob("Sow", { health = 70, maxHealth = 100 }))
        T.eq(q, p, order .. ": the frame reused")
        T.truthy(s.on and not s.refused, order .. ": the new enemy draws")
        near(ghostAlpha(s), 0.25, order .. ": at its set opacity")
        stub.units.nameplate1.health = 25
        stub.FireEvent("UNIT_HEALTH", "nameplate1")
        T.truthy(s.ghost.holding, order .. ": a new hold")
        for i = 1, 8 do
            step(DUI, ns, 0.05)
            near(ghostAlpha(s), 0.25, order .. ": step " .. i .. " leaves the new ghost alone")
        end
        T.truthy(s.ghost.holding, order .. ": still holding")
        T.eq(value(s), 70, order .. ": the helper keeps the new enemy's health")
        T.truthy(s.tex.ghost:IsShown(), order .. ": the ghost shows")
        stub.AlphaRule = nil
        noErrors(order)
    end
end)

T.test("ghost lifecycle B2: a plate refused mid-fade gets no ghost drawing, its completion included", function()
    for _, how in ipairs({ "repaint", "UNIT_FACTION" }) do
        stub.AlphaRule = true
        local DUI, ns = W.load()
        local p, s, timers = fadeUnder(DUI, ns)
        W.forbid(p.cast)
        if how == "repaint" then
            ns.Plates.Repaint()
        else
            stub.FireEvent("UNIT_FACTION", "nameplate1")
        end
        stub.RunTimers()
        T.truthy(s.refused, how .. ": the skin refused")
        local a = ghostAlpha(s)
        step(DUI, ns, 0.05, 20)
        T.eq(ghostAlpha(s), a, how .. ": the ease stops with the refusal")
        timers.fire(#timers)
        T.eq(value(s), 80, how .. ": the completion sets no helper value")
        T.eq(ghostAlpha(s), a, how .. ": nor an opacity")
        W.allow(p.cast)
        W.hide("nameplate1")
        W.show("nameplate1", W.mob("Sow", { health = 70, maxHealth = 100 }))
        T.truthy(s.on and not s.refused, how .. ": a new enemy draws")
        near(ghostAlpha(s), 0.25, how .. ": the new ghost at its set opacity")
        stub.AlphaRule = nil
        noErrors(how)
    end
end)

T.test("ghost lifecycle B2: switched off while a refused plate's cleanup waits, the fade draws nothing", function()
    for _, how in ipairs({ "plates", "puui" }) do
        stub.AlphaRule = true
        local DUI, ns = W.load()
        local p, s, timers = fadeUnder(DUI, ns)

        -- Daylight UI's test refuses the plate (as for a refused cast bar), so the switch's
        -- cleanup waits; nothing is forbidden, so Daylight UI's own code runs as usual.

        local M = stub.nameplates.Manager
        local usable = M.Usable
        M.Usable = function(frame, ...)
            if frame == p then return false end
            return usable(frame, ...)
        end
        if how == "plates" then
            ns.mod.db.plates.enabled = false
        else
            ns.mod.db.enabled = false
        end
        ns.Plates.Apply()
        T.truthy(s.refused, how .. ": refused, its cleanup waiting")
        local a = ghostAlpha(s)
        local n = locked(function()
            step(DUI, ns, 0.05, 20)
            timers.fire(#timers)
        end)
        T.eq(n, 0, how .. ": nothing refused called")
        T.eq(ghostAlpha(s), a, how .. ": the ease and its completion draw nothing")
        T.eq(value(s), 80, how .. ": no helper value")
        T.falsy(s.ghost.fading or s.ghost.holding, how .. ": nothing pending")
        M.Usable = usable
        if how == "plates" then
            W.switch(ns, true)
        else
            ns.mod.db.enabled = true
            ns.Plates.Apply()
            stub.RunTimers()
        end
        W.hide("nameplate1")
        W.show("nameplate1", W.mob("Sow", { health = 70, maxHealth = 100 }))
        T.truthy(s.on and not s.refused, how .. ": a new enemy draws")
        near(ghostAlpha(s), 0.25, how .. ": at its set opacity")
        stub.units.nameplate1.health = 25
        stub.FireEvent("UNIT_HEALTH", "nameplate1")
        step(DUI, ns, 0.05, 10)
        near(ghostAlpha(s), 0.25, how .. ": no stale ease on the new hold")
        stub.AlphaRule = nil
        noErrors(how)
    end
end)

-- == B3: a health tick allocates nothing ==

T.test("look1 fix B3: a steady health tick allocates nothing, inherited or saved ghost settings", function()
    for _, saved in ipairs({ false, true }) do
        local _, ns = W.load()
        heldTimers()
        local p = W.show("nameplate1", W.mob("Boar", { health = 80, maxHealth = 100 }))
        local s = skin(ns, p)
        if saved then setIn(ns, "other", "ghost", true) end
        T.eq(rawget(ns.mod.db.plates.other or {}, "ghost"), saved and true or nil)

        -- Stable answers: one secret health and one maximum, made once.

        local hp, max = stub.Secret(40), 100
        local uh, uhm = _G.UnitHealth, _G.UnitHealthMax
        _G.UnitHealth = function() return hp end
        _G.UnitHealthMax = function() return max end
        local onHealth = ns.Plates.OnHealth
        for _ = 1, 100 do onHealth(p) end
        T.truthy(s.ghost.holding, "holding, so no new wait")
        jit.off()
        collectgarbage("collect")
        collectgarbage("stop")
        local before = collectgarbage("count")
        for _ = 1, 10000 do onHealth(p) end
        local kib = collectgarbage("count") - before
        collectgarbage("restart")
        jit.on()
        _G.UnitHealth, _G.UnitHealthMax = uh, uhm
        print(string.format("    plates: 10000 health ticks allocated %.2f KiB (%s)", kib,
            saved and "saved" or "inherited"))
        T.truthy(kib < 1, "no allocation per tick (" .. kib .. " KiB)")
        noErrors()
    end
end)

-- == B4: Rail Y and the aura rows ==

local LONG = "Greater Duskbat of the Long Shadowed Vale"

local function holderTop(p)
    local _, _, _, _, y1 = p.health:GetPoint(1)
    return -y1
end

-- D14: Rail Y moves the rail by its set amount, into the debuff row when set so; the rail's
-- height and the name's size stay as set.
T.test("look1 fix B4: Rail Y up moves the rail by its amount and keeps its height and name size", function()
    local h0, base0
    for _, y in ipairs({ 0, 2, 5, 10, 20, 40 }) do
        local _, ns = W.load()
        local p = W.show("nameplate1", W.mob(LONG, { level = -1 }))
        local s = skin(ns, p)
        setIn(ns, "other", "railY", y)
        local what = "Rail Y " .. y
        T.truthy(s.on, what .. ": the body draws")
        T.truthy(s.rail:IsShown(), what .. ": the rail shows (" .. tostring(s.railWhy) .. ")")
        local T0 = holderTop(p)
        local _, rel, _, _, ry = s.rail:GetPoint(1)
        T.eq(rel, p.health, what)
        local top = ry + s.rail:GetHeight() - T0
        near(s.railTop - T0, top, what .. ": the recorded top is the drawn one", 1e-6)
        local h = s.railTop - s.railBase
        h0, base0 = h0 or h, base0 or s.railBase
        near(h, h0, what .. ": the rail's height is unchanged", 1e-6)
        near(s.railBase - base0, math.floor(y * s.k + 0.5) * s.u, what .. ": moved by its amount", 1e-6)
        near(s.fontPx[s.nameText], ns.Plates.Opt("nameSize") * s.k, what .. ": the name at its set size", 1e-6)
        T.eq(p.name:GetAlpha(), 0, what .. ": the rail stands in for the name")
        noErrors(what)
    end
end)

-- == C1: the custom quest color follows Daylight UI's quest read ==

local function questTooltip(unitName)
    _G.C_TooltipInfo = { GetUnit = function(u)
        if u ~= "nameplate1" then return nil end
        return { lines = {
            { type = Enum.TooltipDataLineType.QuestTitle, leftText = "Spider Hunt" },
            { type = Enum.TooltipDataLineType.QuestObjective, leftText = "Spiders slain: 3/10" },
        } }
    end }
    local _ = unitName
end

T.test("look1 fix C1: the set's quest color reaches a quest mob with Daylight UI's quest bar color off", function()
    local DUI, ns = W.load()
    questTooltip()
    T.falsy(DUI:Get("Nameplates", "questBar"), "Daylight UI's quest bar color off, its default")
    local p = W.show("nameplate1", W.mob("Vicious Night Web Spider"))
    local s = skin(ns, p)
    T.truthy(p.questUnit, "Daylight UI reads a quest mob")
    T.isnil(p.kind, "and does not tint it")
    setIn(ns, "other", "questSource", "custom")
    setIn(ns, "other", "questColor", { 0.2, 0.9, 0.4 })
    setIn(ns, "other", "questAlpha", 0.5)
    local g = s.tex.face.__gradient
    near(g[2].r, 0.2, "the set's quest color")
    near(g[2].g, 0.9)
    near(g[2].a, 0.5, "at its opacity")

    -- The quest color beats the set's custom face colors.

    setIn(ns, "other", "faceSource", "custom")
    setIn(ns, "other", "faceLight", { 1, 0.3, 0.2 })
    g = s.tex.face.__gradient
    near(g[2].r, 0.2, "the quest color over the custom face")
    near(g[2].g, 0.9)

    -- The objective done: Daylight UI reads it again, and the plate follows.

    _G.C_TooltipInfo = { GetUnit = function() return nil end }
    DUI:GetModule("Nameplates").ns.Plate.UpdateQuest(p)
    T.falsy(p.questUnit)
    g = s.tex.face.__gradient
    near(g[2].r, 1, "no longer a quest mob: the custom face")
    near(g[2].g, 0.3)
    noErrors()
end)

T.test("look1 fix C1: Daylight UI's own quest tint needs its quest bar color; the pair ignores quests", function()
    local DUI, ns = W.load()
    questTooltip()
    DUI:Set("Nameplates", "questBar", true)
    local pink = { 1, 0.42, 0.74 }
    DUI:Set("Nameplates", "questColor", pink)
    stub.RunTimers()
    local p = W.show("nameplate1", W.mob("Vicious Night Web Spider"))
    local s = skin(ns, p)
    T.eq(p.kind, "quest", "Daylight UI tints it")
    local g = s.tex.face.__gradient
    near(g[2].r, pink[1], "Daylight UI's quest tint")
    near(g[2].g, pink[2])
    setIn(ns, "other", "questSource", "pair")
    g = s.tex.face.__gradient
    near(g[2].r, ns.Style.M028.reactions.HOSTILE[1][1], "the unit's pair")
    noErrors()
end)

-- == C3: Daylight UI's target highlight on the page ==

T.test("look1 fix C3: the General tab presents Daylight UI's target highlight rows, saved as Daylight UI's own", function()
    local DUI, ns = W.load()
    W.show("nameplate1", W.mob())
    W.target("nameplate1")
    ns.Workspace.Open("plates")
    local function control(label)
        for _, row in ipairs(ns.Workspace.Window().page.rows or {}) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.o and c.o.label == label then return c end
            end
        end
    end
    local style = control("Target highlight")
    T.truthy(style, "Daylight UI's Target highlight row")
    T.truthy(control("Glow color"), "its glow color")
    T.truthy(control("Outline color"), "its outline color")
    style.o.set("glow")
    T.eq(DUI:Get("Nameplates", "targetStyle"), "glow", "saved into Daylight UI's own setting")
    T.isnil(rawget(ns.mod.db.plates, "targetStyle"), "no PenUltimate UI key for it")
    T.falsy(control("Outline color").o.disabled() == false and DUI:Get("Nameplates", "targetStyle") ~= "outline",
        "Daylight UI's disabled state kept")
    ns.Workspace.Close()
    noErrors()
end)
