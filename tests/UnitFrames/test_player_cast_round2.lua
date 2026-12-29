local stub = require("stub")

-- The cast bar's Ivory Pulse corrections from review round two (docs/tasks/p1-cast.yaml): a
-- material put away gives back only the fill it hid itself, so health and the power strip show
-- what main (a0eca4d) shows; an instant cast during the completed hold shows as it would with
-- no hold.

local function player(o)
    o = o or {}
    return { name = "Pinno", class = o.class or "DRUID", isPlayer = true, health = o.health or 620,
        maxHealth = 1000, pct = 62, mana = o.mana or 300, maxMana = 500, powerType = 0, powerToken = "MANA",
        dead = o.dead, guid = "Player-1-0000TEST", level = 60 }
end

local function load(o)
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o) })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns
end

-- == 1. A material put away ==

local function shown(t)
    if not t then return "-" end
    return t:IsShown() and "1" or "0"
end

-- Health: its fill, fillHidden, underlay, overlay, the material's Both pieces and first glow
-- quad. The power strip: its fill, fillHidden, stops and the material's Both pieces.
local function snap(ns)
    local f = ns.Player.Frame()
    local h, p = f.health, f.power
    local m, pm = h.material, p.material
    local hp, pp = h.onFill or {}, p.onFill or {}
    return table.concat({ "H", shown(h:GetStatusBarTexture()), h.fillHidden == true and "1" or "0", shown(hp.under),
        shown(hp.over), m and shown(m.lo) or "-", m and shown(m.hi) or "-", m and shown(m.glow[1]) or "-",
        "P", shown(p:GetStatusBarTexture()), p.fillHidden == true and "1" or "0", shown(pp.stopsTop),
        shown(pp.stopsLow), pm and shown(pm.lo) or "-", pm and shown(pm.hi) or "-" }, " ")
end

local function run(o, steps)
    local _, ns = load(o)
    ns.Player.Set("glow.strength", 75)      -- the fill's edge glow, off as shipped
    local seq = { "start=" .. snap(ns) }
    for _, s in ipairs(steps) do
        ns.Player.Set(s[1], s[2])
        seq[#seq + 1] = s[1] .. "=" .. tostring(s[2]) .. ":" .. snap(ns)
    end
    return seq
end

-- field.depth is a paint-only key: I.Colors without I.Health.

local D, D2 = { "field.depth", 40 }, { "field.depth", 60 }
local SWAP = { { "architecture", "porcelain" }, D, { "architecture", "v2" }, D2, { "architecture", "porcelain" }, D2 }
local BOTH = { { "health.mode", "both" }, { "architecture", "porcelain" }, D, { "architecture", "v2" }, D2 }

-- Main's output for each case, recorded on a0eca4d with this file's snap.

local DEAD = "H 0 1 0 0 0 0 0"
local LIVE_V2, LIVE_PORC = "H 1 0 0 0 0 0 1", "H 1 0 1 0 0 0 0"
local P_V2, P_STOPS, P_EMPTY = "P 1 0 0 0 0 0", "P 1 0 1 1 0 0", "P 1 0 - - 0 0"

local CASES = {
    { "dead", { dead = true, health = 0 }, SWAP, {
        DEAD .. " " .. P_EMPTY, DEAD .. " " .. P_STOPS, DEAD .. " " .. P_STOPS, DEAD .. " " .. P_V2, DEAD .. " " .. P_V2,
        DEAD .. " " .. P_STOPS, DEAD .. " " .. P_STOPS } },
    { "alive", {}, SWAP, {
        LIVE_V2 .. " " .. P_EMPTY, LIVE_PORC .. " " .. P_STOPS, LIVE_PORC .. " " .. P_STOPS, LIVE_V2 .. " " .. P_V2,
        LIVE_V2 .. " " .. P_V2, LIVE_PORC .. " " .. P_STOPS, LIVE_PORC .. " " .. P_STOPS } },
    { "alive at zero", { health = 0 }, SWAP, {
        LIVE_V2 .. " " .. P_EMPTY, LIVE_PORC .. " " .. P_STOPS, LIVE_PORC .. " " .. P_STOPS, LIVE_V2 .. " " .. P_V2,
        LIVE_V2 .. " " .. P_V2, LIVE_PORC .. " " .. P_STOPS, LIVE_PORC .. " " .. P_STOPS } },
    { "both", {}, BOTH, {
        LIVE_V2 .. " " .. P_EMPTY, "H 1 0 0 0 1 1 1 " .. P_EMPTY, LIVE_PORC .. " " .. P_STOPS, LIVE_PORC .. " " .. P_STOPS,
        "H 1 0 0 0 1 1 1 " .. P_V2, "H 1 0 0 0 1 1 1 " .. P_V2 } },
    { "dead in both", { dead = true, health = 0 }, BOTH, {
        DEAD .. " " .. P_EMPTY, DEAD .. " " .. P_EMPTY, DEAD .. " " .. P_STOPS, DEAD .. " " .. P_STOPS,
        DEAD .. " " .. P_V2, DEAD .. " " .. P_V2 } },
    { "power looks", {}, { { "power.look", "A" }, D, { "power.look", "porcelain" }, D, { "power.look", "B" }, D2,
        { "power.look", "D" }, { "architecture", "porcelain" }, D, { "power.look", "E" }, D2, { "architecture", "v2" }, D }, {
        LIVE_V2 .. " " .. P_EMPTY, LIVE_V2 .. " " .. P_EMPTY, LIVE_V2 .. " " .. P_EMPTY, LIVE_V2 .. " " .. P_STOPS,
        LIVE_V2 .. " " .. P_STOPS, LIVE_V2 .. " " .. P_V2, LIVE_V2 .. " " .. P_V2, LIVE_V2 .. " " .. P_V2,
        LIVE_PORC .. " " .. P_V2, LIVE_PORC .. " " .. P_V2, LIVE_PORC .. " " .. P_V2, LIVE_PORC .. " " .. P_V2,
        LIVE_V2 .. " " .. P_V2, LIVE_V2 .. " " .. P_V2 } },
    { "power at zero", { mana = 0 }, { { "power.look", "porcelain" }, D, { "power.look", "E" }, D2,
        { "architecture", "porcelain" }, D, { "architecture", "v2" }, D2 }, {
        LIVE_V2 .. " " .. P_EMPTY, LIVE_V2 .. " " .. P_STOPS, LIVE_V2 .. " " .. P_STOPS, LIVE_V2 .. " " .. P_V2,
        LIVE_V2 .. " " .. P_V2, LIVE_PORC .. " " .. P_V2, LIVE_PORC .. " " .. P_V2, LIVE_V2 .. " " .. P_V2,
        LIVE_V2 .. " " .. P_V2 } },
    { "power at zero opacity", {}, { { "power.alpha", 0 }, D, { "power.look", "porcelain" }, D, { "power.look", "E" }, D2 }, {
        LIVE_V2 .. " " .. P_EMPTY, LIVE_V2 .. " P 0 1 - - 0 0", LIVE_V2 .. " P 0 1 - - 0 0", LIVE_V2 .. " " .. P_STOPS,
        LIVE_V2 .. " " .. P_STOPS, LIVE_V2 .. " P 0 1 0 0 0 0", LIVE_V2 .. " P 0 1 0 0 0 0" } },
}

T.test("cast round two: health and the power strip show what main shows across a material put away and a paint-only redraw", function()
    for _, case in ipairs(CASES) do
        local name, o, steps, want = case[1], case[2], case[3], case[4]
        local seq = run(o, steps)
        T.eq(#seq, #want, name .. ": steps")
        for i, got in ipairs(seq) do
            T.eq(got:match(":?(H .*)$"), want[i], name .. ": " .. got:match("^[^:]*"))
        end
    end
end)

T.test("cast round two: a consumer's hidden fill stays hidden when the material goes", function()
    local _, ns = load({})
    local f = ns.Player.Frame()
    local m, bar = f.health.material, f.health
    ns.Render.FillShown(bar, false)
    ns.Render.MaterialAway(m)
    T.truthy(bar.fillHidden, "still hidden")
    T.falsy(bar:GetStatusBarTexture():IsShown(), "the fill texture still hidden")
end)

-- == 2. An instant cast during the completed hold ==

local GCD_ON = true

local function spells()
    local saved = { C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration, C_Spell.IsAutoRepeatSpell,
        C_Spell.GetSpellName }
    local names = { [116] = "Frostbolt", [1953] = "Blink" }
    C_Spell.GetSpellCooldown = function() return { isActive = GCD_ON, isEnabled = true } end
    C_Spell.GetSpellCooldownDuration = function() return stub.Duration(1.5) end
    C_Spell.IsAutoRepeatSpell = function() return false end
    C_Spell.GetSpellName = function(id) return names[id] end
    return function()
        C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration, C_Spell.IsAutoRepeatSpell,
            C_Spell.GetSpellName = saved[1], saved[2], saved[3], saved[4]
    end
end

local function settle(Ca)
    for _ = 1, 40 do
        local frames = { Ca.holder:GetChildren() }
        if Ca.revealer then frames[#frames + 1] = Ca.revealer end
        for _, child in ipairs(frames) do
            if child.__scripts and child.__scripts.OnUpdate and child:IsVisible() then stub.RunOnUpdate(child, 0.02) end
        end
    end
end

-- A displayed Frostbolt that succeeds, its STOP, then an instant (Blink, 1953) with its GCD.
-- completed: the completed look on or off. toggle: the spell label turned off and on while the
-- instant shows. Returns the bar's state after the instant and after every timer has run.
local function instantAfter(completed, toggle)
    local _, ns = load({ class = "MAGE" })
    local restore = spells()
    local P = ns.Player
    P.Set("cast.instant", true)
    P.Set("castCompleted.on", completed)
    local Ca = ns.Player.Production.cast
    stub.units.player.cast = { name = "Frostbolt", texture = 135846, duration = stub.Duration(1.5), spellID = 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 116)
    settle(Ca)
    T.truthy(Ca.holder:IsShown(), "the cast shows")
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 116)
    T.eq(Ca.state.holding == true, completed, "the completed hold only with the look on")
    stub.units.player.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_STOP", "player", "Cast-1", 116)
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 1953)
    local function look()
        local s = Ca.state
        return table.concat({ tostring(s.instant ~= nil), tostring(s.instant and s.instant.spell),
            tostring(s.holding == true), tostring(s.active == true), tostring(s.light ~= nil),
            tostring(Ca.holder:IsShown()), tostring(stub.Text(Ca.bar.label)) }, " ")
    end
    if toggle then
        P.Set("castSpell.show", false)
        local l = Ca.bar.label
        T.truthy(not l:IsShown() or stub.Text(l) == "", "the label off")
        P.Set("castSpell.show", true)
    end
    local now = look()
    stub.RunTimers()
    local later = look()
    restore()
    return now, later
end

T.test("cast round two: an instant during the completed hold shows as it does with no hold, and outlives the hold", function()
    local bareNow, bareLater = instantAfter(false)
    T.truthy(bareNow:match("^true 1953 false true"), "with no hold the instant shows: " .. bareNow)
    local now, later = instantAfter(true)
    T.eq(now, bareNow, "the instant ends the completed hold and shows")
    T.eq(later, bareLater, "the hold's timer leaves the instant alone")
    T.truthy(later:match("^true 1953 false true"), "the instant still showing: " .. later)
end)

T.test("cast round two: the spell label turned off and on during an instant shows the instant's name", function()
    for _, completed in ipairs({ false, true }) do
        local now, later = instantAfter(completed, true)
        T.eq(now, "true 1953 false true true true Blink", "completed " .. tostring(completed) .. ", label back on")
        T.eq(later, "true 1953 false true true true Blink", "completed " .. tostring(completed) .. ", after the timers")
    end
end)

T.test("cast round two: the interrupt hold still keeps an instant out", function()
    local _, ns = load({ class = "MAGE" })
    local restore = spells()
    ns.Player.Set("cast.instant", true)
    local Ca = ns.Player.Production.cast
    stub.units.player.cast = { name = "Frostbolt", texture = 135846, duration = stub.Duration(1.5), spellID = 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 116)
    settle(Ca)
    stub.units.player.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 116)
    T.eq(Ca.state.outcome, "interrupted")
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 1953)
    T.truthy(Ca.state.holding, "the interrupt hold stands")
    T.isnil(Ca.state.instant, "no instant over an interruption")
    restore()
end)

T.test("cast round two: the sample keeps its own name when the spell label comes back during a live cast", function()
    local _, ns = load({ class = "MAGE" })
    local restore = spells()
    local P = ns.Player
    local Ca = P.Production.cast
    stub.units.player.cast = { name = "Fireball", texture = 135812, duration = stub.Duration(3), spellID = 133 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 133)
    settle(Ca)
    T.eq(stub.Text(Ca.bar.label), "Fireball", "the live cast")
    Ca.Sample(true)
    local sample = stub.Text(Ca.bar.label)
    P.Set("castSpell.show", false)
    P.Set("castSpell.show", true)
    T.eq(stub.Text(Ca.bar.label), sample, "the sample's name")
    restore()
end)
