local stub = require("stub")
local W = require("player_world")

-- The spell cost shade with secret reads (docs/tasks/secret-reads-spell-cost.yaml). A secret
-- cost goes whole to the bar, a secret cast spell or power type hides the shade, and a plain
-- one draws as before. The fake secret cannot trap a truth test, so the source scan in
-- test_player_units_corrections.lua holds the and/or forms; these hold the drawing.

local SPELL, QUEUED = 133, 78

-- C_Spell answers for the costs: costs[id] is the list GetSpellPowerCost returns.
local function spells(costs, current)
    local was = _G.C_Spell
    local C = {}
    for k, v in pairs(was or {}) do C[k] = v end
    C.GetSpellPowerCost = function(id) return costs[id] end
    C.GetSpellName = function(id) return "Spell " .. tostring(id) end
    C.IsCurrentSpell = function(name) return current == name end
    _G.C_Spell = C
    return function() _G.C_Spell = was end
end

local function cast(e, guid, id) stub.FireEvent(e, "player", guid, id) end

local function bar(ns) return ns.Player.Frame().cost.bar end

T.test("cost secret: a plain cost draws over the power fill and its own end clears it", function()
    local _, ns = W.load({ unit = { power = 300, maxPower = 500 } })
    local undo = spells({ [SPELL] = { { type = 0, cost = 40 } } })
    cast("UNIT_SPELLCAST_START", "Cast-1", SPELL)
    local b = bar(ns)
    T.truthy(b:IsShown(), "the shade shows")
    T.eq(b:GetValue(), 40)
    T.eq(select(2, b:GetMinMaxValues()), 500, "over the mana maximum")
    cast("UNIT_SPELLCAST_STOP", "Cast-1", SPELL)
    T.falsy(b:IsShown(), "the cast's end hides it")
    T.eq(table.concat(stub.errors, "\n"), "")
    undo()
end)

T.test("cost secret: a secret cost goes whole to the bar and nothing raises", function()
    local _, ns = W.load()
    local undo = spells({ [SPELL] = { { type = 0, cost = stub.Secret(40) } } })
    local ok, err = pcall(cast, "UNIT_SPELLCAST_START", "Cast-1", SPELL)
    T.truthy(ok, tostring(err))
    local b = bar(ns)
    T.truthy(b:IsShown(), "the shade shows")
    T.truthy(issecretvalue(b:GetValue()), "the secret reaches the setter whole")
    T.eq(stub.Plain(b:GetValue()), 40)
    ok, err = pcall(cast, "UNIT_SPELLCAST_SUCCEEDED", "Cast-1", SPELL)
    T.truthy(ok, tostring(err))
    T.falsy(b:IsShown())
    T.truthy(pcall(ns.Player.Set, "costPreview", false))
    T.truthy(pcall(ns.Player.Set, "costPreview", true))
    T.eq(table.concat(stub.errors, "\n"), "")
    undo()
end)

T.test("cost secret: a secret cast spell hides the shade until its own end, then the queued attack shows", function()
    local _, ns = W.load({ unit = { class = "WARRIOR", powerType = 1, powerToken = "RAGE", power = 50, maxPower = 100 } })
    local undo = spells({ [SPELL] = { { type = 1, cost = 30 } }, [QUEUED] = { { type = 1, cost = 15 } } },
        "Spell " .. QUEUED)
    local b = bar(ns)
    stub.FireEvent("ACTIONBAR_UPDATE_STATE")
    T.truthy(b:IsShown(), "between casts the queued attack shows")
    T.eq(b:GetValue(), 15)
    local ok, err = pcall(cast, "UNIT_SPELLCAST_START", "Cast-2", stub.Secret(SPELL))
    T.truthy(ok, tostring(err))
    T.falsy(b:IsShown(), "a secret cast spell has no cost to show")
    T.truthy(issecretvalue(ns.Player.Frame().cost.spell), "the cast is held, whole")
    stub.FireEvent("ACTIONBAR_UPDATE_STATE")
    T.falsy(b:IsShown(), "the held cast still stands before the queued attack")
    cast("UNIT_SPELLCAST_STOP", "Cast-2", stub.Secret(SPELL))
    T.truthy(b:IsShown(), "its end gives the queued attack back")
    T.eq(b:GetValue(), 15)
    T.eq(table.concat(stub.errors, "\n"), "")
    undo()
end)

T.test("cost secret: a secret power type hides the shade", function()
    local _, ns = W.load()
    local undo = spells({ [SPELL] = { { type = 0, cost = 40 } } })
    local was = _G.UnitPowerType
    _G.UnitPowerType = function() return stub.Secret(0), stub.Secret("MANA") end
    local ok, err = pcall(cast, "UNIT_SPELLCAST_START", "Cast-1", SPELL)
    _G.UnitPowerType = was
    T.truthy(ok, tostring(err))
    T.falsy(bar(ns):IsShown())
    undo()
end)

T.test("cost secret: Player.SpellCost reads only plain entries and returns the cost whole", function()
    local _, ns = W.load()
    local P = ns.Player
    local undo = spells({ [1] = { { type = 0, cost = 40 } }, [2] = stub.Secret({ { type = 0, cost = 40 } }),
        [3] = { stub.Secret({ type = 0, cost = 40 }), { type = 0, cost = 25 } },
        [4] = { { type = stub.Secret(0), cost = 40 } }, [5] = { { type = 0, cost = stub.Secret(40) } },
        [6] = { { type = 0, cost = 40, requiredAuraID = 99, hasRequiredAura = false } } })
    T.eq(P.SpellCost(1, 0), 40, "a plain cost")
    T.isnil(P.SpellCost(1, 1), "another power type")
    T.isnil(P.SpellCost(1, stub.Secret(0)), "a secret power type")
    T.isnil(P.SpellCost(stub.Secret(1), 0), "a secret spell")
    T.isnil(P.SpellCost(2, 0), "a secret cost list")
    T.eq(P.SpellCost(3, 0), 25, "a secret entry is passed over")
    T.isnil(P.SpellCost(4, 0), "a secret entry type")
    T.eq(stub.Plain(P.SpellCost(5, 0)), 40, "a secret cost comes back whole")
    T.truthy(issecretvalue(P.SpellCost(5, 0)))
    T.isnil(P.SpellCost(6, 0), "an aura the player lacks")
    undo()
end)
