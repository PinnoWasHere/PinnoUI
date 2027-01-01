local stub = require("stub")
local H = require("pu_harness")
local W = require("player_world")
local load = W.load

-- The frame factory takes a unit (docs/tasks/p1-unit-factory.yaml): Player.New(o) draws o.unit
-- by its description, so a second unit is an instance and not a copy. The player's frame is
-- unchanged; its own tests hold that.

local function read(file)
    local f = assert(io.open(H.ROOT .. file, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

-- The code of file from the line starting header to the next line starting "end", comments cut.
local function body(file, header)
    local out, on = {}, false
    for line in io.lines(H.ROOT .. file) do
        if not on and line:sub(1, #header) == header then on = true end
        if on then
            out[#out + 1] = (line:gsub("%-%-.*$", ""))
            if line:match("^end") then break end
        end
    end
    return table.concat(out, "\n")
end

-- A non-player target: an NPC whose answers the player's frame must not read as a player's.
local function npc(o)
    o = o or {}
    return { name = o.name or "Kobold Miner", class = "WARRIOR", isPlayer = false, offline = true,
        health = o.health or 40, maxHealth = o.maxHealth or 100, pct = o.pct or 40, power = 10, maxPower = 100,
        powerType = 1, powerToken = "RAGE", level = o.level or 12, guid = o.guid or "Creature-0-1-1-1-1-0000TEST" }
end

local function targetOf(ns, o)
    o = o or {}
    local s = o.store or {}
    local inst = ns.Player.New({ unit = "target", key = o.key or (not o.description and "target.test" or nil), store = function() return s end,
        auras = o.auras, fixture = o.fixture, description = o.description })
    inst.Start(UIParent)
    return inst, inst.Frame(), s
end

-- == The description ==

T.test("units: the player frame draws unit player by the player's description and the module's tables", function()
    local _, ns = load()
    local P = ns.Player
    T.eq(P.Production.unit, "player")
    T.eq(P.Production.description, P.SELF)
    T.eq(P.UNITS.player, P.SELF)
    local t = P.Tables(P.SELF)
    T.eq(t.defaults, P.DEFAULTS, "the player's defaults are the module's")
    T.eq(t.settings, P.SETTINGS)
    T.eq(t.kind, P.KIND)
    T.eq(t.follow, P.FOLLOW)
    T.eq(P.Frame().frame:GetAttribute("unit"), "player")
    T.eq(P.Frame().combat.__unitEvents.UNIT_COMBAT[1], "player", "the flash watches the player")
end)

T.test("units: a described unit has its own defaults, property list and store; the player's stay", function()
    local _, ns = load()
    local P = ns.Player
    local D = P.Describe({ unit = "target", player = false, key = "units.test", defaults = { w = 200 },
        props = { { "content", "content", "test.extra", 3, { lo = 0, hi = 9 } } } })
    T.eq(D.powerMover, "units.test.power", "its own power mover")
    local inst, _, s = targetOf(ns, { description = D })
    T.eq(inst.key, "units.test", "its own store key")
    T.eq(inst.Store().w, 200, "a stated default wins over the base's computed one")
    T.eq(inst.Store()["test.extra"], 3, "its own property")
    T.truthy(P.Store().w ~= 200, "the player's width follows its own")
    T.isnil(P.DEFAULTS["test.extra"], "nothing added to the player's defaults")
    T.isnil(P.SETTINGS["test.extra"])
    T.truthy(inst.Set("test.extra", 5))
    T.eq(rawget(s, "test.extra"), 5)
    T.falsy(P.Set("test.extra", 5), "the player frame has no such key")
    T.truthy(inst.Reset("test.extra"))
    T.isnil(rawget(s, "test.extra"), "a followed key back to its default")
    T.isnil(rawget(ns.Layout.Peek("player"), "test.extra"), "nothing in the production store")
    local keys = table.concat(P.Part("content", D), ",")
    T.truthy(keys:find("test.extra", 1, true), "its own reset part holds its key")
    T.falsy(table.concat(P.Part("content"), ","):find("test.extra", 1, true), "the player's does not")
    inst.Stop()
end)

-- == A unit that is not a player ==

T.test("units: a non-player target draws without error; offline, ghost and class are a player's", function()
    local _, ns = load({ before = function() stub.units.target = npc() end })
    local inst, f = targetOf(ns, { auras = true })
    T.falsy(inst.IsPlayer())
    T.isnil(inst.State(), "an NPC is never offline")
    T.isnil(inst.ClassToken(), "an NPC draws no class")
    T.truthy(inst.Set("showClassLabel", true))
    T.falsy(f.text.classLabel:IsShown(), "no class label")
    T.eq(f.frame:GetAttribute("unit"), nil, "a plain frame, no unit button")
    T.eq(f.combat.__unitEvents.UNIT_COMBAT[1], "target", "the flash watches the target")
    stub.units.target.dead = true
    stub.FireEvent("UNIT_HEALTH", "target")
    T.eq(inst.State(), "dead", "any unit can be dead")
    T.eq(table.concat(stub.errors, "\n"), "")
    inst.Stop()
end)

T.test("units: a target whose name, level, class, health and power are secret compares none of them", function()
    local _, ns = load({ before = function()
        stub.units.target = npc({ name = stub.Secret("Hidden"), level = stub.Secret(12), health = stub.Secret(40),
            maxHealth = stub.Secret(100), pct = stub.Secret(40) })
        stub.units.target.isPlayer, stub.units.target.classHidden = true, true
    end })
    local inst, f = targetOf(ns, { auras = true })
    for _, k in ipairs({ "showLevel", "showClassLabel" }) do T.truthy(inst.Set(k, true), k) end
    for _, e in ipairs({ "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT",
        "UNIT_DISPLAYPOWER", "UNIT_FACTION", "UNIT_FLAGS" }) do
        local ok, err = pcall(stub.FireEvent, e, "target")
        T.truthy(ok, e .. ": " .. tostring(err))
    end
    T.truthy(pcall(stub.FireEvent, "PLAYER_TARGET_CHANGED"))
    T.truthy(inst.Set("w", 300), "a layout with the secrets standing")
    inst.Refresh()
    T.truthy(issecretvalue(f.text.name.__text), "the name goes whole to its text")
    T.isnil(inst.ClassToken(), "a secret class is no class")
    T.eq(table.concat(stub.errors, "\n"), "", "nothing compared, measured or joined")
    inst.Stop()
end)

-- == The player's own parts ==

T.test("units: the target draws no swing, cost, regeneration, druid mana, resting, combat or PvP countdown", function()
    local _, ns = load({ before = function()
        stub.units.target = { name = "Ally", class = "DRUID", isPlayer = true, health = 500, maxHealth = 1000, pct = 50,
            power = 50, maxPower = 100, mana = 300, maxMana = 500, powerType = 3, powerToken = "ENERGY", level = 60,
            pvp = true, guid = "Player-1-0000ALLY" }
    end })
    local fixture = { IsResting = true, combat = true, UnitIsPVP = true, IsPVPTimerRunning = true, GetPVPTimer = 90000 }
    local inst, f = targetOf(ns, { fixture = fixture })
    T.eq(inst.ClassToken(), "DRUID", "a player target has its class")
    T.eq(#inst.Parts(), 6, "the cast bar, the portrait, the eyes, the combat edge, the raid marker and the signals only")
    T.eq(#ns.Player.Production.Parts(), DaylightUI.IS_RETAIL and 4 or 5, "the player keeps its cast bar, swing timer (Forever only), portrait, eyes and combat edge")
    T.falsy(inst.ShowsMana(), "no nested druid mana")
    T.falsy(inst.RegenOn())
    inst.Cost(133)
    T.falsy(f.cost.bar:IsShown(), "no cost preview")
    inst.Status()
    T.falsy(f.status.shown.rest, "no resting icon")
    T.falsy(f.status.shown.combat, "no combat cue")
    T.truthy(f.status.shown.pvp, "the PvP flag shows")
    T.falsy(f.status.pvpOn, "with no countdown")
    T.falsy(f.events:IsEventRegistered("PLAYER_UPDATE_RESTING"))
    T.falsy(f.events:IsEventRegistered("PLAYER_DEAD"))
    T.truthy(f.events:IsEventRegistered("PLAYER_TARGET_CHANGED"))
    T.eq(f.events.__unitEvents.UNIT_HEALTH[1], "target")
    T.eq(inst.Why(), "the player frame is off", "no Apply ran")
    inst.Apply()
    T.eq(inst.Why(), "this unit stands in for no Daylight UI frame")
    T.falsy(inst.StoodIn())
    T.eq(table.concat(stub.errors, "\n"), "")
    inst.Stop()
end)

-- == The unit changes ==

T.test("units: a new target swaps the unit; the ghost ends its wait and the frame reads the new one", function()
    local _, ns = load({ before = function() stub.units.target = npc({ health = 90, pct = 90 }) end })
    local inst, f = targetOf(ns)
    stub.units.target.health, stub.units.target.pct = 30, 30
    stub.FireEvent("UNIT_HEALTH", "target")
    stub.units.target = npc({ name = "Murloc", health = 70, pct = 70, guid = "Creature-0-1-1-1-2-0000TEST" })
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    T.eq(stub.Text(f.text.name), "Murloc", "the new name")
    local g = f.health.ghost
    if g then
        T.falsy(g.holding, "the old target's wait ended")
        T.eq(stub.Plain(g.to), 70, "the ghost took the new value at once")
    end
    T.eq(table.concat(stub.errors, "\n"), "")
    inst.Stop()
end)

-- == Aura rows ==

T.test("units: aura rows attach to an instance; the player frame's are the module's own", function()
    local _, ns = load({ before = function() stub.units.target = npc() end })
    local PA = ns.PlayerAuras
    T.eq(PA.For(ns.Player.KEY, "player"), PA, "the player frame's set is the module")
    local inst = targetOf(ns, { auras = true, key = "target.auras" })
    local A = PA.For("target.auras", "target")
    T.truthy(A ~= PA)
    T.eq(PA.For("target.auras", "target"), A, "one set per instance")
    local S = A.Set()
    T.eq(S.unit, "target")
    T.truthy(S ~= PA.Set(), "not the player's")
    T.truthy(S.debuff or S.buff, "its rows are made")
    T.eq(PA.Set().unit, "player")
    inst.Stop()
end)

-- == Where the code lives ==

T.test("units: the class pair's fallback lives in Style beside MaterialPair", function()
    local _, ns = load()
    local pair = ns.Style.ClassPair("NOT_A_CLASS")()
    T.eq(pair[1], pair[2], "the class color at both ends")
    T.truthy(ns.Style.ClassPair("DRUID")() ~= nil)
    T.falsy(read("UnitFrames/Player.lua"):find('MaterialPair("class"', 1, true), "no class resolver in Player.lua")
end)

T.test("units: the frame and its cast bar read the instance's unit, never a module-level player unit", function()
    local src = body("UnitFrames/Player.lua", "function Player.New(o)")
    local uses = 0
    for _ in src:gmatch("Player%.UNIT%f[^%w_]") do uses = uses + 1 end
    T.eq(uses, 1, "Player.UNIT only as the default of o.unit")
    T.falsy(src:find('game%("[%w_]+", "player"'), "no game read on the player's unit")
    T.falsy(src:find('Daylight%.%a+%("player"'), "no Daylight UI piece named in the frame's code")
    local cast = body("UnitFrames/PlayerTiming.lua", "function PT.New(I, o)"):gsub('game%("UnitCanAttack", "player", U%)', "")     -- whether the player can interrupt it
    T.falsy(cast:find('game%("[%w_]+", "player"'), "the cast bar reads its instance's unit")
    T.falsy(cast:find('RegisterUnitEvent%(e, "player"%)'))
end)
