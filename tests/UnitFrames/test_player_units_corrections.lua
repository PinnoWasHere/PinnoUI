local stub = require("stub")
local W = require("player_world")
local secretUses = require("secret_uses")
local S = require("secret_scan")
local load = W.load

-- The unit factory's corrections of review round one (docs/tasks/p1-unit-factory.yaml): every
-- unit read a target reaches tests for a secret first, the instance shows and hides whole with
-- its unit and reads its unit's own cast, a swap ends the old unit's flash, a stopped instance
-- leaves the shared dispatchers, and a unit's description owns its nested tables.

-- == Source ==

-- Each function a target instance reaches that reads a unit value is in secret_scan.lua's
-- "units" group, scanned with the calls whose results are game values (SOURCES).

local function withSources(names)
    local all = {}
    for _, n in ipairs(names) do all[#all + 1] = n end
    for _, n in ipairs(S.SOURCES) do all[#all + 1] = n end
    return all
end

T.test("unit corrections: every unit read a target reaches tests for a secret before any truth test or arithmetic", function()
    T.eq(table.concat(S.run("units"), "\n"), "", "every maybe-secret unit value tested first or handed on whole")
end)

T.test("unit corrections: the scan reports the forms that truth-test a secret read (negative controls)", function()
    local function problems(src, names)
        return secretUses(src, withSources(names or { "v", "token", "m", "h" }))
    end
    local UNSAFE = {

        -- The read wrappers and the class text as reviewed in round one (Player.lua 1810, 3220 at 3e435f5).

        "    local function UnitHealth(u) return game(\"UnitHealth\", u) or 0 end",
        "    local function UnitPowerMax(u, kind) return game(\"UnitPowerMax\", u, kind) or 1 end",
        "local c = (token and not secret(token)) and Style.ClassTextColor(token) or Style.Ink(\"VALUE\")",
        "if not game(\"UnitExists\", U) then return end",
        "local v = game(\"UnitPower\", U)\nif v > 0 then bar:Show() end",
        "local m = game(\"UnitHealthMax\", U)\nif plain(m) or m > 0 then f.max = m end",
        "local h = game(\"UnitHealth\", U)\nlocal pct = h / 2",
    }
    local SAFE = {
        "local token = x\nlocal c = (not secret(token) and token) and Style.ClassTextColor(token) or Style.Ink(\"VALUE\")",
        "local m = game(\"UnitHealthMax\", U)\nif plain(m) and m > 0 then f.max = m end",
        "local m = game(\"UnitHealthMax\", U)\nif not plain(m) then return end\nf.half = m / 2",
        "local v = game(\"UnitPower\", U)\nbar:SetValue(v)",
    }
    local missed, wrong = {}, {}
    for _, src in ipairs(UNSAFE) do
        if #problems(src) == 0 then missed[#missed + 1] = (src:gsub("\n", " / ")) end
    end
    for _, src in ipairs(SAFE) do
        local bad = problems(src)
        if #bad > 0 then wrong[#wrong + 1] = (src:gsub("\n", " / ")) .. " -> " .. table.concat(bad, "; ") end
    end
    T.eq(table.concat(missed, "\n"), "", "unsafe forms the scan missed")
    T.eq(table.concat(wrong, "\n"), "", "safe forms the scan reported")
end)

T.test("unit corrections: the scan reports a truth-tested spell cost or cast spell (negative controls)", function()
    local function problems(src)
        return secretUses(src, withSources({ "spell", "cost", "kind" }))
    end

    -- I.Cost and onCost as they stood on main at 66b19f5.

    T.truthy(#problems("local cost = (not secret(kind)) and Player.SpellCost(spellID, kind) or nil") > 0)
    T.truthy(#problems("I.Cost(c.spell or I.Queued())") > 0)
    T.truthy(#problems("I.Cost(f.cost.spell or I.Queued())") > 0)
    T.eq(table.concat(problems("if secret(kind) then return end\nlocal cost = Player.SpellCost(spellID, kind)\n"
        .. "if type(cost) == \"nil\" then return end\nbar:SetValue(cost)"), "; "), "", "the fixed form")
end)

-- == Behavior ==

local function npc(o)
    o = o or {}
    return { name = o.name or "Kobold Miner", class = "WARRIOR", isPlayer = o.isPlayer or false, health = o.health or 40,
        maxHealth = o.maxHealth or 100, pct = o.pct or 40, power = o.power or 10, maxPower = o.maxPower or 100,
        powerType = 1, powerToken = "RAGE", level = o.level or 12, guid = o.guid or "Creature-0-1-1-1-1-0000TEST",
        classHidden = o.classHidden }
end

local function targetOf(ns, o)
    o = o or {}
    local s = o.store or {}
    local inst = ns.Player.New({ unit = "target", key = o.key or "target.test", store = function() return s end,
        auras = o.auras, description = o.description })
    inst.Start(UIParent)
    return inst, inst.Frame(), s
end

T.test("unit corrections: secret power, maximum power and class reach their setters whole on a target", function()
    local _, ns = load({ before = function()
        stub.units.target = npc({ isPlayer = true, classHidden = true, power = stub.Secret(10), maxPower = stub.Secret(100),
            health = stub.Secret(40), maxHealth = stub.Secret(100), pct = stub.Secret(40) })
    end })
    local inst, f = targetOf(ns)
    for _, kv in ipairs({ { "architecture", "porcelain" }, { "showPowerText", true }, { "t1.show", true },
        { "t1.kind", "class" }, { "t2.show", true }, { "t2.kind", "power" } }) do
        T.truthy(inst.Set(kv[1], kv[2]), kv[1])
    end
    for _, e in ipairs({ "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_HEALTH", "UNIT_MAXHEALTH" }) do
        local ok, err = pcall(stub.FireEvent, e, "target")
        T.truthy(ok, e .. ": " .. tostring(err))
    end
    T.truthy(pcall(stub.FireEvent, "PLAYER_TARGET_CHANGED"))
    T.truthy(issecretvalue(f.power:GetValue()), "the secret power goes whole to the bar")
    T.eq(stub.Plain(f.power:GetValue()), 10)
    T.truthy(f.extra[1]:IsShown(), "the class text shows")
    T.eq(table.concat(stub.errors, "\n"), "", "nothing compared, measured or joined")
    inst.Stop()
end)

T.test("unit corrections: a new target ends the old target's flash, so its heal flashes", function()
    local _, ns = load({ before = function() stub.units.target = npc() end })
    local inst, f = targetOf(ns)
    T.eq(f.arch, "v2", "the V2 body flashes")
    local m = f.health.material
    stub.FireEvent("UNIT_COMBAT", "target", "WOUND", "", 1, 1)
    T.eq(m.flash.kind, "hit", "the old target's hit flashes")
    stub.units.target = npc({ name = "Murloc", guid = "Creature-0-1-1-1-2-0000TEST" })
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    T.isnil(m.flash.kind, "the hit ends with its unit")
    T.falsy(m.flash.view.layer:IsShown())
    stub.FireEvent("UNIT_COMBAT", "target", "HEAL", "", 1, 1)
    T.eq(m.flash.kind, "heal", "the new target's heal flashes")
    T.eq(table.concat(stub.errors, "\n"), "")
    inst.Stop()
end)

T.test("unit corrections: a new target ends the old target's ghost hold", function()
    local _, ns = load({ before = function() stub.units.target = npc({ health = 90, pct = 90 }) end })
    local inst, f = targetOf(ns)
    stub.units.target.health, stub.units.target.pct = 30, 30
    stub.FireEvent("UNIT_HEALTH", "target")
    local g = f.health.ghost
    T.truthy(g and g.holding, "the old target's hit holds the ghost")
    stub.units.target = npc({ name = "Murloc", health = 70, pct = 70, guid = "Creature-0-1-1-1-2-0000TEST" })
    stub.FireEvent("PLAYER_TARGET_CHANGED")
    T.falsy(g.holding, "the hold ends")
    T.eq(stub.Plain(g.to), 70, "the ghost stands at the new target's health")
    inst.Stop()
end)

T.test("unit corrections: a stopped instance leaves the shared regeneration dispatcher", function()
    local _, ns = load({ before = function() stub.units.target = npc() end })
    local inst = targetOf(ns)
    local ran = 0
    local fighting, began, ended = inst.Fighting, inst.RegenBegan, inst.RegenEnded
    inst.Fighting = function() ran = ran + 1 return fighting() end
    inst.RegenBegan = function() ran = ran + 1 return began() end
    inst.RegenEnded = function() ran = ran + 1 return ended() end
    stub.FireEvent("PLAYER_REGEN_DISABLED")
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.eq(ran, 4, "a running instance hears both")
    inst.Stop()
    ran = 0
    stub.FireEvent("PLAYER_REGEN_DISABLED")
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    ns.Player.Fighting(true)
    ns.Player.Fighting(false)
    T.eq(ran, 0, "nothing runs for a stopped instance")
    inst.Start(UIParent)
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.eq(ran, 2, "started again, it hears them again")
    inst.Stop()
end)

T.test("unit corrections: the production instance waiting on a fight still resumes at its end", function()
    local _, ns = load({ on = false })
    local P = ns.Player
    ns.mod.db.player.enabled = true
    stub.combat = true
    P.Apply()
    T.truthy((P.Pending()), "the Apply waits for the fight")
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.falsy((P.Pending()), "it ran at the fight's end")
    T.truthy(P.Frame() and P.Frame().frame:IsShown(), "the frame shows")
end)

-- == Descriptions own their tables ==

T.test("unit corrections: editing a target's nested default or setting descriptor never reaches the player's", function()
    local _, ns = load()
    local P = ns.Player
    local D = P.UNITS.target
    local t = P.Tables(D)
    local nested
    for key, v in pairs(t.defaults) do
        if type(v) == "table" and type(P.DEFAULTS[key]) == "table" then
            nested = key
            break
        end
    end
    T.truthy(nested, "a nested default exists")
    T.truthy(t.defaults[nested] ~= P.DEFAULTS[nested], "the target's nested default is its own table")
    for k in pairs(t.defaults[nested]) do t.defaults[nested][k] = "edited" end
    t.defaults[nested].added = "edited"
    T.isnil(P.DEFAULTS[nested].added, "nothing added to the player's")
    for k, v in pairs(P.DEFAULTS[nested]) do T.truthy(v ~= "edited", "the player's " .. nested .. "." .. tostring(k)) end
    local w = t.settings.w
    T.truthy(w ~= P.SETTINGS.w, "the target's descriptor is its own table")
    w.hi = 1
    T.eq(P.SETTINGS.w.hi, 1600, "the player's width range stays")
    T.truthy(P.Set("w", 400), "the player's width still takes its own range")
end)
