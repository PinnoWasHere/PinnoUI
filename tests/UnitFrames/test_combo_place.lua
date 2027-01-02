local stub = require("stub")
local W = require("target_world")
local U = require("unit_parity")
require("former_look").Use()

-- The combo row's place and level on PenUltimate UI's frames (docs/tasks/bug-combo-under-power.yaml): where
-- the player put it on every target and on none, and over the power bar where they meet.

-- The settings the fault was reported with: a row lifted 16 toward the frame.
local OFFSETS = { size = 24, height = 6, x = -8, y = 16 }

local TARGETS = {
    { name = "Mana", powerType = 0, powerToken = "MANA", mana = 100, maxMana = 100 },
    { name = "Energy", powerType = 3, powerToken = "ENERGY" },
    { name = "Rage", powerType = 1, powerToken = "RAGE" },
    { name = "Powerless", powerType = 0, powerToken = "MANA", mana = 0, maxMana = 0, power = 0, maxPower = 0 },
    { name = "Boss", classification = "worldboss", level = -1 },
    { name = "Elite", classification = "elite" },
}

local function mob(o)
    local m = W.mob({ name = o.name, guid = "Creature-0-1-1-1-1-0000" .. o.name })
    for k, v in pairs(o) do m[k] = v end
    return m
end

-- PenUltimate UI at login with the row on. o.target: the unit targeted then, or none. o.combo: Daylight UI's
-- combo settings over OFFSETS. o.castOff: Daylight UI's target cast bar is off. o.own: PenUltimate UI's modules
-- turned on. o.client: a frame takes its children to its level (U.client). o.saved: a reload on these saved settings.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Stabby", class = "ROGUE", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, power = 60, maxPower = 100, powerType = 3, powerToken = "ENERGY", level = 60,
            guid = "Player-1-0000TEST" }, target = o.target })
        stub.SetScreen(5120, 1440, 0.64)
        if o.client then U.client() end
        if o.saved then _G.DaylightUIDB = o.saved end
    end })
    if not o.saved then
        for k, v in pairs(OFFSETS) do DUI:Set("UnitFrames", "combo." .. k, v) end
        for k, v in pairs(o.combo or {}) do DUI:Set("UnitFrames", "combo." .. k, v) end
        if o.castOff then DUI:Set("UnitFrames", "targetCastbar.enabled", false) end
        for _, m in ipairs(o.own or { "player", "target", "combo" }) do ns.Daylight.SetOwn(m .. ".enabled", true) end
    end
    for _ = 1, 3 do stub.RunTimers() end
    return DUI, ns
end

local function rowOf(DUI) return DUI:GetModule("UnitFrames").ns.combo end

-- A row's first anchor as text: its point, the frame's point and both offsets.
local function anchorOf(row)
    local p, _, rp, x, y = row:GetPoint(1)
    return ("%s %s %.2f %.2f"):format(p, rp, x, y)
end

local function placeOf(DUI) return anchorOf(rowOf(DUI)) end

local function target(unit)
    W.retarget(unit)
    stub.RunTimers()
end

-- A whole layout of the Target, as a scale or style change makes.
local function relay(ns)
    ns.Player.Target.Layout()
    stub.RunTimers()
end

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

-- The row stays at want through every target, each laid out before and after none.
local function walk(DUI, ns, want, what)
    for _, unit in ipairs(TARGETS) do
        target(mob(unit))
        T.eq(placeOf(DUI), want, what .. ": " .. unit.name)
        relay(ns)
        T.eq(placeOf(DUI), want, what .. ": " .. unit.name .. ", laid out")
        target(nil)
        relay(ns)
        T.eq(placeOf(DUI), want, what .. ": no target after " .. unit.name)
    end
end

T.test("combo place: a login or reload with no target puts the row where one with a target does", function()
    local DUI = load({ target = mob(TARGETS[1]) })
    local want = placeOf(DUI)
    DUI = load()
    T.eq(placeOf(DUI), want, "login with no target")
    target(mob(TARGETS[1]))
    T.eq(placeOf(DUI), want, "and once one is targeted")
    DUI.DB.OnLogout()
    DUI = load({ saved = _G.DaylightUIDB })
    T.eq(placeOf(DUI), want, "a reload with no target")
    local cfg = DUI:GetModule("UnitFrames").db.combo
    for k, v in pairs(OFFSETS) do T.eq(cfg[k], v, "the player's " .. k .. " is as saved") end
    noErrors()
end)

T.test("combo place: the row keeps its place on every target and on none, above and below, on both frames", function()
    for _, at in ipairs({ "target", "player" }) do
        for _, side in ipairs({ "below", "above" }) do
            local DUI, ns = load({ target = mob(TARGETS[1]), combo = { anchor = at, side = side } })
            T.eq(rowOf(DUI).at, at, "fixture: on the " .. at)
            walk(DUI, ns, placeOf(DUI), at .. " " .. side)
            noErrors()
        end
    end
end)

T.test("combo place: an offset saved for Daylight UI's frame never pulls the row onto the frame or its cast bar", function()
    for _, place in ipairs({ "target", "player" }) do
        for _, castOff in ipairs({ false, true }) do
            for side, onto in pairs({ below = 16, above = -16 }) do
                local what = place .. " " .. side .. (castOff and ", no cast bar" or "")
                local function y(offset)
                    local DUI, ns = load({ target = mob(TARGETS[1]), castOff = castOff, combo = { anchor = place, side = side, y = offset } })
                    local at = select(5, rowOf(DUI):GetPoint(1))
                    noErrors()
                    return at, select(side == "above" and 1 or 2, ns.Daylight.Combo.Room(place))
                end
                local at, room = y(0)
                local pulled, pulledRoom = y(onto)
                T.near(pulled, at, 1e-6, what .. ": held at its own place")
                T.near(pulledRoom, room, 1e-6, what .. ": the auras keep clear of it there")
                T.near(y(-onto), at - onto, 1e-6, what .. ": away from the frame it moves as set")
            end
        end
    end
end)

T.test("combo place: under the attached cast bar the row is clear of it, drawn or not", function()
    local DUI, ns = load({ target = mob(TARGETS[1]) })
    local _, foot = ns.Player.Target.Room()
    T.truthy(foot > 0, "fixture: a cast bar under the frame")
    local row, frame = rowOf(DUI), ns.Player.Target.Frame().frame
    local k = frame:GetEffectiveScale() / row:GetEffectiveScale()
    T.truthy(select(5, row:GetPoint(1)) <= -foot * k, "its top is under the cast bar's foot")
    noErrors()
end)

T.test("combo place: a raised rail moves the row the same at every rank", function()
    local DUI, ns = load({ target = mob(TARGETS[1]), combo = { side = "above" } })
    local low = placeOf(DUI)
    ns.Player.Target.Set("rail.y", 20)
    stub.RunTimers()
    local want = placeOf(DUI)
    T.truthy(want ~= low, "fixture: the raised rail moves the row")
    walk(DUI, ns, want, "rail raised")
    noErrors()
end)

T.test("combo place: under a power bar on its own that holds the cast bar, the row stays put", function()
    local DUI, ns = load({ target = mob(TARGETS[1]) })
    ns.Player.Target.Set("cast.from", "power")
    ns.Player.Target.Set("powerAt", "free")
    stub.RunTimers()
    walk(DUI, ns, placeOf(DUI), "free power bar")
    noErrors()
end)

T.test("combo place: a fight and a look at the settings leave the row where it is", function()
    local DUI, ns = load()
    local want = placeOf(DUI)
    stub.EnterCombat()
    target(mob(TARGETS[1]))
    T.eq(placeOf(DUI), want, "a target in a fight")
    stub.LeaveCombat()
    relay(ns)
    T.eq(placeOf(DUI), want, "after the fight")
    target(nil)
    ns.Workspace.Open("target")
    stub.RunTimers()
    T.eq(placeOf(DUI), want, "the settings open")
    ns.Workspace.Close()
    target(mob(TARGETS[2]))
    T.eq(placeOf(DUI), want, "and closed")
    noErrors()
end)

-- The highest level of the power bar and what is drawn on it, on instance frame f.
local function powerTop(f)
    local top = math.max(f.power:GetFrameLevel(), f.text.layer:GetFrameLevel(), f.cost.holder:GetFrameLevel())
    if f.powerLayer then top = math.max(top, f.powerLayer:GetFrameLevel()) end
    return top
end

-- The row stands over top, each pip over the row, its fill over the pip and the lights over every fill.
local function over(row, top, what)
    T.truthy(row:GetFrameLevel() > top, what .. ": row " .. row:GetFrameLevel() .. ", power bar " .. top)
    for i, pip in ipairs(row.pips) do
        T.truthy(pip:GetFrameLevel() > row:GetFrameLevel(), what .. ": pip " .. i)
        T.truthy(pip.bar:GetFrameLevel() > pip:GetFrameLevel(), what .. ": the fill of pip " .. i)
        if row.lights then T.truthy(row.lights:GetFrameLevel() > pip.full:GetFrameLevel(), what .. ": the lights") end
    end
end

T.test("combo level: the row draws over the power bar, attached or on its own, and more layouts raise it no further", function()
    for _, at in ipairs({ "target", "player", "free" }) do
        local DUI, ns = load({ target = mob(TARGETS[1]), combo = { anchor = at } })
        local I = at == "player" and ns.Player.Production or ns.Player.Target
        local row = rowOf(DUI)
        T.eq(row.at, at, "fixture")
        over(row, powerTop(I.Frame()), at)
        I.Set("powerAt", "free")
        stub.RunTimers()
        over(row, powerTop(I.Frame()), at .. ", power bar on its own")
        local was = row.pips[1].bar:GetFrameLevel()
        for _ = 1, 3 do ns.Daylight.Combo.Relayout() end
        T.eq(row.pips[1].bar:GetFrameLevel(), was, at .. ": three more layouts")
        noErrors()
    end
end)

-- The preview's sample row on the open Target page.
local function previewRow(ns)
    for _, c in ipairs(ns.WorkspacePlayer.Target.Preview().opts.beside) do if c.pips then return c end end
end

T.test("combo level: the preview's row draws over its power bar, at the live row's place", function()
    local DUI, ns = load({ target = mob(TARGETS[1]) })
    ns.Workspace.Open("target")
    stub.RunTimers()
    local p = ns.WorkspacePlayer.Target.Preview()
    local row = previewRow(ns)
    T.truthy(row and row:IsShown(), "fixture: the preview has a row")
    over(row, powerTop(p.Frame()), "preview")
    T.eq(anchorOf(row), placeOf(DUI))
    ns.Workspace.Close()
    noErrors()
end)

-- == Given back and handed over ==

T.test("combo place: the cast bar given back to Daylight UI gives its room back, and the row stays there", function()
    local DUI, ns = load()
    local held = placeOf(DUI)
    DUI:Set("UnitFrames", "targetCastbar.enabled", true)
    stub.RunTimers()
    local want = placeOf(DUI)
    T.truthy(want ~= held, "fixture: the room goes at once")
    walk(DUI, ns, want, "cast bar given back")
    T.eq(select(2, ns.Player.Target.Room()), 0, "no room under the frame")
    ns.Workspace.Open("target")
    stub.RunTimers()
    T.eq(anchorOf(previewRow(ns)), want, "the preview's row")
    ns.Workspace.Close()
    noErrors()
end)

T.test("combo place: with Daylight UI's cast bar off, the preview's row is where the live one is", function()
    local DUI, ns = load({ castOff = true, target = mob(TARGETS[1]) })
    local want = placeOf(DUI)
    for _, on in ipairs({ true, false }) do
        ns.Daylight.SetOwn("target.enabled", on)
        stub.RunTimers()
        ns.Workspace.Open("target")
        stub.RunTimers()
        T.eq(anchorOf(previewRow(ns)), want, "the Target " .. (on and "on" or "off"))
        ns.Workspace.Close()
    end
    noErrors()
end)

-- The levels of a row, its pips, their bars and its lights, as text.
local function levelsOf(row)
    local out = { row:GetFrameLevel() }
    for _, pip in ipairs(row.pips) do
        for _, f in ipairs({ pip, pip.bar, pip.full }) do out[#out + 1] = f:GetFrameLevel() end
    end
    out[#out + 1] = row.lights:GetFrameLevel()
    return table.concat(out, " ")
end

T.test("combo level: giving the Target back leaves Daylight UI's row at its own levels", function()
    for _, at in ipairs({ "target", "player", "free" }) do
        local o = { target = mob(TARGETS[1]), combo = { anchor = at }, client = at == "free", own = {} }
        local plain = levelsOf(rowOf((load(o))))
        o.own = nil
        for _, module in ipairs({ "target", "combo" }) do
            local DUI, ns = load(o)
            ns.Daylight.SetOwn(module .. ".enabled", false)
            stub.RunTimers()
            T.eq(levelsOf(rowOf(DUI)), plain, at .. ", " .. module .. " off")
            noErrors()
        end
    end
end)

T.test("combo level: on Daylight UI's own Player frame the row keeps Daylight UI's levels, over its power bar", function()
    local set = { target = mob(TARGETS[1]), combo = { anchor = "player" } }
    set.own = {}
    local plain = levelsOf(rowOf((load(set))))
    set.own = { "target", "combo" }
    local DUI = load(set)
    DUI:Set("UnitFrames", "player.powerAt", "free")
    stub.RunTimers()
    local row, f = rowOf(DUI), DUI:GetModule("UnitFrames").ns.frames.player
    T.eq(row.at, "player", "fixture")
    T.eq(levelsOf(row), plain)
    T.truthy(row.pips[1].bar:GetFrameLevel() > f.power:GetFrameLevel(), "over its power bar")
    T.truthy(row.pips[1].bar:GetFrameLevel() > f.power:GetParent():GetFrameLevel(), "and its holder")
    noErrors()
end)

T.test("combo level: a row on its own follows the layer picked for it, a reset included, and is given back on it", function()
    local DUI, ns = load({ target = mob(TARGETS[1]), combo = { anchor = "free" }, own = {} })
    local u = DUI:GetModule("UnitFrames").ns
    local holder = u.combo.holder
    local function pick(layer)
        DUI:Set("UnitFrames", "target.parts.combo.layer", layer)
        stub.RunTimers()
    end
    pick("LOW")
    T.eq(holder:GetFrameStrata(), "LOW", "fixture: Daylight UI's own")
    u.Layers.Reset("target", "combo")
    stub.RunTimers()
    T.eq(holder:GetFrameStrata(), "MEDIUM", "fixture: its own reset reaches the holder")
    pick("LOW")
    ns.Daylight.SetOwn("target.enabled", true)
    ns.Daylight.SetOwn("combo.enabled", true)
    stub.RunTimers()
    T.eq(holder:GetFrameStrata(), "LOW", "taken with the layer picked")
    u.Layers.Reset("target", "combo")
    stub.RunTimers()
    T.eq(holder:GetFrameStrata(), "LOW", "reset: with PenUltimate UI's own target frame, under the map")
    pick("HIGH")
    T.eq(holder:GetFrameStrata(), "HIGH", "picked while PenUltimate UI has the row")
    ns.Daylight.SetOwn("target.enabled", false)
    stub.RunTimers()
    T.eq(holder:GetFrameStrata(), "HIGH", "given back")
    pick(nil)
    T.eq(holder:GetFrameStrata(), "MEDIUM", "and reset by Daylight UI")
    noErrors()
end)

-- == Only on a target you can attack (D25) ==

local MOB = { name = "Boar", reaction = 2 }
local FRIEND = { name = "Innkeeper", reaction = 5 }

-- Whether the row can be seen, its own opacity aside from its host's.
local function seen(DUI)
    local row = rowOf(DUI)
    return row:IsShown() and row:GetAlpha() > 0
end

-- Loads the row at at with unit targeted.
local function at(place, unit, own)
    return load({ target = unit and mob(unit), combo = { anchor = place }, own = own })
end

T.test("combo friendly: no points on a target you cannot attack, in and out of a fight, wherever the row is", function()
    for _, place in ipairs({ "target", "player", "free" }) do
        local DUI = at(place, FRIEND)
        T.falsy(seen(DUI), place .. ": a friend targeted at login")
        target(mob(MOB))
        T.truthy(seen(DUI), place .. ": a mob")
        stub.EnterCombat()
        target(mob(FRIEND))
        T.falsy(seen(DUI), place .. ": a friend in a fight")
        target(mob(MOB))
        T.truthy(seen(DUI), place .. ": a mob in a fight")
        stub.LeaveCombat()
        target(mob(FRIEND))
        target(nil)
        T.eq(rowOf(DUI):GetAlpha(), 1, place .. ": no target is as before")
        noErrors()
    end
end)

T.test("combo friendly: a duel, a flag and a mob turning on you show the points on the same target", function()
    for _, event in ipairs({ "UNIT_FACTION", "UNIT_FLAGS", "UNIT_TARGETABLE_CHANGED" }) do
        local DUI = at("target", FRIEND)
        stub.units.target.reaction = 2
        stub.FireEvent(event, "target")
        T.truthy(seen(DUI), event .. ": now an enemy")
        stub.units.target.reaction = 5
        stub.FireEvent(event, "target")
        T.falsy(seen(DUI), event .. ": a friend again")
        noErrors()
    end
    local DUI = at("target", FRIEND)
    stub.units.target.reaction = 2
    stub.FireEvent("UNIT_FACTION", "player")
    T.truthy(seen(DUI), "your own side changed")
end)

T.test("combo friendly: after a death the points come back when the client's answer does", function()
    for _, event in ipairs({ "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD" }) do
        local DUI = at("player", MOB)
        stub.units.target.attackable = false
        stub.FireEvent(event)
        T.falsy(seen(DUI), event .. ": read at once")
        stub.units.target.attackable = true
        stub.RunTimers()
        T.truthy(seen(DUI), event .. ": and again a moment later")
        noErrors()
    end
end)

T.test("combo friendly: a secret answer leaves the points as Daylight UI shows them", function()
    local was, exists = UnitCanAttack, UnitExists
    local DUI = at("target", FRIEND)
    _G.UnitCanAttack = function() return stub.Secret(false) end
    stub.FireEvent("UNIT_FACTION", "target")
    T.truthy(seen(DUI), "a secret side")
    _G.UnitCanAttack = was
    stub.FireEvent("UNIT_FACTION", "target")
    T.falsy(seen(DUI), "fixture: a plain one hides them")
    _G.UnitExists = function(u) if u == "target" then return stub.Secret(true) end return exists(u) end
    local ok, err = pcall(stub.FireEvent, "UNIT_TARGETABLE_CHANGED", "target")
    _G.UnitExists = exists
    T.truthy(ok, err)
    T.truthy(seen(DUI), "a secret target")
end)

T.test("combo friendly: test mode shows the points on a friend, and its end hides them", function()
    local DUI = at("target", FRIEND)
    DUI.SetTestMode(true)
    T.truthy(rowOf(DUI).test, "fixture: sample points")
    T.truthy(seen(DUI), "test mode")
    DUI.SetTestMode(false)
    stub.RunTimers()
    T.falsy(seen(DUI), "after it")
    noErrors()
end)

T.test("combo friendly: the settings preview shows the points with a friend targeted", function()
    local _, ns = at("target", FRIEND)
    ns.Workspace.Open("target")
    stub.RunTimers()
    local row = previewRow(ns)
    T.truthy(row and row:IsShown() and row:GetAlpha() == 1)
    ns.Workspace.Close()
    noErrors()
end)

T.test("combo friendly: with PenUltimate UI's look off the row is Daylight UI's own", function()
    for _, module in ipairs({ "target", "combo" }) do
        local DUI, ns = at("target", FRIEND)
        stub.EnterCombat()
        ns.Daylight.SetOwn(module .. ".enabled", false)
        stub.LeaveCombat()
        stub.RunTimers()
        T.eq(rowOf(DUI):GetAlpha(), 1, module .. " off, once the fight ends")
        target(mob(MOB))
        target(mob(FRIEND))
        T.eq(rowOf(DUI):GetAlpha(), 1, module .. " off, a friend targeted later")
        noErrors()
    end
    T.eq(rowOf((at("target", FRIEND, {}))):GetAlpha(), 1, "never on")
end)

-- The Target's aura rows' room and every point of theirs, as text.
local function auraPlaces(ns)
    local S = ns.PlayerAuras.For("target").Set()
    local out = { ("%.2f %.2f"):format(S.head or 0, S.below or 0) }
    for _, kind in ipairs({ "buff", "debuff" }) do
        for i = 1, S[kind]:GetNumPoints() do
            local p, _, rp, x, y = S[kind]:GetPoint(i)
            out[#out + 1] = ("%s %s %s %.2f %.2f"):format(kind, p, rp, x, y)
        end
    end
    return table.concat(out, "; ")
end

T.test("combo friendly: the row's place and the auras' room are the same with the points and without", function()
    for _, side in ipairs({ "below", "above" }) do
        local DUI, ns = load({ target = mob(MOB), combo = { side = side, y = 0 } })
        local place, auras = placeOf(DUI), auraPlaces(ns)
        local up, down = ns.Daylight.Combo.Room("target")
        T.truthy(up + down > 0, "fixture: the row takes room")
        target(mob(FRIEND))
        relay(ns)
        T.falsy(seen(DUI), "fixture: hidden")
        T.eq(placeOf(DUI), place, side .. ": the row")
        T.eq(auraPlaces(ns), auras, side .. ": the auras")
        noErrors()
    end
end)
