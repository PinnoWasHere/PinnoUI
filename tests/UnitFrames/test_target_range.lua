local stub = require("stub")
local W = require("target_world")
local Dr = require("drawn")
local mob, ally, load, retarget = W.mob, W.ally, W.load, W.retarget
local originalRange, originalName = C_Spell.IsSpellInRange, C_Spell.GetSpellName

-- C_Spell and the fake spellbook survive the runner's global reset.
-- Give each case its own ranks and restore the queries even on failure.
local function rangeTest(name, run)
    T.test(name, function()
        local attack = UnitCanAttack
        local spells, known, asked = stub.spells, stub.knownSpells, stub.asked
        stub.spells, stub.knownSpells = {}, {}
        local ok, err = xpcall(run, debug.traceback)
        stub.spells, stub.knownSpells, stub.asked = spells, known, asked
        C_Spell.IsSpellInRange, C_Spell.GetSpellName = originalRange, originalName
        _G.UnitCanAttack = attack
        if not ok then error(err, 0) end
    end)
end

-- The Target's out-of-range fade as the owner met it in game (p1-target.yaml corrections,
-- 2026-12-14): a Shaman whose range card holds Flame Shock rank 3 (8053), picked from the
-- spellbook before ranks 5 and 6 (10447, 10448) were learned, and the fade on Daylight UI's
-- defaults (on, opacity .45).

local RANKS = { [8050] = 1, [8052] = 2, [8053] = 3, [8054] = 4, [10447] = 5, [10448] = 6 }

-- The client's check as the probe target-range records it: a rank the spellbook no longer
-- shows gives no answer by id, and the name answers through the rank the player knows.
local function shaman(DUI)
    stub.spells = stub.spells or {}
    for id in pairs(RANKS) do stub.spells[id] = { name = "Flame Shock", desc = "" } end
    for _, id in ipairs({ 8050, 8052, 8053, 10447, 10448 }) do stub.knownSpells[id] = true end
    C_Spell.GetSpellName = function(id) local s = stub.spells[id]; return s and s.name end
    C_Spell.IsSpellInRange = function(spell, u)
        local x = stub.units[u]
        if not x then return nil end
        if type(spell) == "number" and spell ~= 10448 then return nil end
        if type(spell) == "string" and spell ~= "Flame Shock" then return nil end
        if x.reaction and x.reaction > 4 then return nil end
        return x.spellRange
    end
    DUI:Set("UnitFrames", "range.spell", "8053")
end

local function near(a, b) return math.abs(a - b) < 1e-6 end

rangeTest("target range: a picked spell of an older rank still dims an enemy out of reach", function()
    local DUI, ns = load({ target = mob({ spellRange = false }) })
    local inst = ns.Player.Target
    local f = inst.Frame()
    shaman(DUI)
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.range.read, "read", "the ticker read the range")
    T.truthy(near(f.frame:GetAlpha(), 0.45), "out of reach at Daylight UI's .45: " .. tostring(f.frame:GetAlpha()))
    stub.units.target.spellRange = true
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.frame:GetAlpha(), 1, "in reach")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

rangeTest("target range: a friend outside the group with a harmful spell picked stays as it is", function()
    local DUI, ns = load({ target = ally() })
    local f = ns.Player.Target.Frame()
    shaman(DUI)
    stub.units.target.spellRange = false
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.range.read, "none", "the spell cannot be cast on them")
    T.eq(f.frame:GetAlpha(), 1)
end)

-- == A friendly target, asked with a helpful spell ==

-- The client as the probe target-range recorded it for a friendly NPC: a harmful spell and
-- the group-only checks give no answer, and a helpful spell answers by name for a friend in or
-- out of reach (x.friendRange). A spell the player has not learned answers nil.

local HELPFUL = { [331] = "Healing Wave", [2050] = "Lesser Heal", [635] = "Holy Light", [5185] = "Healing Touch",
    [1459] = "Arcane Intellect" }

local function friendly(class, learned)
    stub.units.player.class = class
    stub.spells = stub.spells or {}
    for id, name in pairs(HELPFUL) do stub.spells[id] = { name = name, desc = "" } end
    stub.spells[8053] = { name = "Flame Shock", desc = "" }
    for _, id in ipairs(learned or {}) do stub.knownSpells[id] = true end
    stub.asked = {}
    C_Spell.GetSpellName = function(id) local s = stub.spells[id]; return s and s.name end
    C_Spell.IsSpellInRange = function(spell, u)
        local x = stub.units[u]
        local name = type(spell) == "number" and (stub.spells[spell] or {}).name or spell
        stub.asked[#stub.asked + 1] = tostring(spell)
        if not x then return nil end
        local id
        for k, v in pairs(HELPFUL) do if v == name and stub.knownSpells[k] then id = k end end
        if not id then return nil end
        return x.friendRange
    end
end

local function npc(o)
    local u = ally(o)
    u.isPlayer = false
    u.friendRange = o and o.friendRange
    return u
end

rangeTest("target range: a friendly target in and out of reach is read with the class's helpful spell", function()
    local DUI, ns = load({ target = npc({ friendRange = true }) })
    local f = ns.Player.Target.Frame()
    friendly("SHAMAN", { 331, 8053 })
    DUI:Set("UnitFrames", "range.spell", "8053")
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.range.read, "read", "the helpful spell answered")
    T.eq(f.frame:GetAlpha(), 1, "in reach")
    stub.units.target.friendRange = false
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.truthy(near(f.frame:GetAlpha(), 0.45), "out of reach dims: " .. tostring(f.frame:GetAlpha()))
    T.eq(ns.Player.Target.Settings().rangeFriend, "auto")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

rangeTest("target range: an enemy keeps the hostile spell, a friend never asks it", function()
    local DUI, ns = load({ target = mob({ spellRange = false }) })
    local f = ns.Player.Target.Frame()
    shaman(DUI)
    stub.knownSpells[331] = true
    stub.spells[331] = { name = "Healing Wave", desc = "" }
    local asked, ask = {}, C_Spell.IsSpellInRange
    C_Spell.IsSpellInRange = function(spell, u) asked[#asked + 1] = tostring(spell); return ask(spell, u) end
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.range.read, "read")
    for _, a in ipairs(asked) do T.truthy(a ~= "Healing Wave" and a ~= "331", "enemy asked " .. a) end
end)

rangeTest("target range: a class with no friendly spell leaves a friend as it is", function()
    local DUI, ns = load({ target = npc({ friendRange = false }) })
    local f = ns.Player.Target.Frame()
    friendly("WARRIOR", { 331 })
    DUI:Set("UnitFrames", "range.spell", "8053")
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.range.read, "none")
    T.eq(f.frame:GetAlpha(), 1)
    for _, a in ipairs(stub.asked) do T.truthy(a == "8053" or a == "Flame Shock", "a friendly spell was asked: " .. a) end
end)

rangeTest("target range: a helpful spell the player has not learned gives no fade", function()
    local DUI, ns = load({ target = npc({ friendRange = false }) })
    local f = ns.Player.Target.Frame()
    friendly("PRIEST", {})
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.range.read, "none")
    T.eq(f.frame:GetAlpha(), 1)
    friendly("PRIEST", { 2050 })
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.range.read, "read", "learned: the spell answers")
end)

rangeTest("target range: a secret answer from the helpful spell goes whole to the alpha", function()
    local DUI, ns = load({ target = npc({ friendRange = stub.Secret(false) }) })
    local f = ns.Player.Target.Frame()
    friendly("PALADIN", { 635 })
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.range.read, "read")
    T.truthy(issecretvalue(f.range.v), "kept secret, not compared")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

rangeTest("target range: a secret UnitCanAttack is no answer and the hostile path stays", function()
    local DUI, ns = load({ target = npc({ friendRange = false }) })
    local f = ns.Player.Target.Frame()
    friendly("SHAMAN", { 331, 8053 })
    DUI:Set("UnitFrames", "range.spell", "8053")
    _G.UnitCanAttack = function() return stub.Secret(false) end
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.range.read, "none", "hostile path, harm spell gives no answer for a friend")
end)

rangeTest("target range: a picked friendly spell replaces the class's, and the choices show what is used", function()
    local DUI, ns = load({ target = npc({ friendRange = false }) })
    local f = ns.Player.Target.Frame()
    friendly("SHAMAN", { 331, 8004 })
    stub.spells[8004] = { name = "Lesser Healing Wave", desc = "" }
    local P = ns.Player
    local choices = P.FriendChoices(P.SpellKnown, P.SpellName, "SHAMAN", "auto")
    T.eq(choices[1][2], "Automatic (Healing Wave)")
    T.eq(#choices, 3)
    T.eq(choices[3][1], "8004")
    ns.Player.Target.Set("rangeFriend", "8004")
    T.eq(f.frame and ns.Player.Target.Settings().rangeFriend, "8004")
    T.eq(P.FriendChoices(P.SpellKnown, P.SpellName, "WARRIOR", "auto")[1][2], "Automatic (no spell for your class)")
end)

-- == One picture ==

-- Every region and frame the game draws, with its alpha as the client composes it. An aura
-- container passes no alpha to its icons and takes none from its parent (Daylight UI's
-- ownAlpha, UnitFrames.lua:6436-6447), so its own alpha is its icons' parent alpha.

local function each(root, fn)
    for _, r in ipairs({ root:GetRegions() }) do fn(r) end
    for _, c in ipairs({ root:GetChildren() }) do
        if c:GetObjectType() ~= "AnimationGroup" then           -- the fake game lists one, and it draws nothing
            fn(c)
            each(c, fn)
        end
    end
end

local function composed(r)
    local a = r:GetAlpha()
    local p = r:GetParent()
    if r:GetObjectType() == "AuraContainer" then return a end
    while p do
        a = a * p:GetAlpha()
        if p:GetObjectType() == "AuraContainer" then return a end
        p = p:GetParent()
    end
    return a
end

local function plainNum(v) return type(v) == "number" and not issecretvalue(v) and v or "?" end

local function picture(root)
    local out = {}
    each(root, function(r)
        if Dr.visible(r) then
            out[r] = { a = composed(r), w = plainNum(r:GetWidth()), h = plainNum(r:GetHeight()),
                points = r:GetNumPoints() }
        end
    end)
    return out
end

rangeTest("target range: out of reach the frame is its in-reach picture at Daylight UI's opacity, drawn whole", function()
    local DUI, ns = load({ target = mob({ spellRange = true }) })
    local inst = ns.Player.Target
    local f = inst.Frame()
    shaman(DUI)
    stub.RunOnUpdate(f.rangeDriver, 1)
    local near1 = picture(UIParent)
    stub.units.target.spellRange = false
    stub.RunOnUpdate(f.rangeDriver, 1)
    local far = picture(UIParent)
    local mine, bad = 0, {}
    local function under(r)
        local p = r
        while p do
            if p == f.frame or p == inst.cast.holder then return true end
            p = p:GetParent()
        end
        return false
    end
    for r, a in pairs(near1) do
        local b = far[r]
        if under(r) then
            mine = mine + 1
            if not b then
                bad[#bad + 1] = r:GetObjectType() .. " hidden out of reach"
            elseif not near(b.a, a.a * 0.45) then
                bad[#bad + 1] = ("%s alpha %.4f, want %.4f"):format(r:GetObjectType(), b.a, a.a * 0.45)
            elseif b.w ~= a.w or b.h ~= a.h or b.points ~= a.points then
                bad[#bad + 1] = r:GetObjectType() .. " changed shape"
            end
        elseif b and not near(b.a, a.a) then
            bad[#bad + 1] = r:GetObjectType() .. " outside the target changed alpha"
        end
    end
    for r in pairs(far) do
        if not near1[r] and under(r) then bad[#bad + 1] = r:GetObjectType() .. " shown only out of reach" end
    end
    T.truthy(mine > 50, "the target's pieces were read: " .. mine)
    T.eq(table.concat(bad, "\n"), "", "every piece at .45 of itself, nothing else changed")
    T.eq(f.frame.fadeWhole, true, "the frame draws to its own buffer, so overlaps fade as one picture")
end)

rangeTest("target range: the frame keeps its buffer while range fading is on, and leaves it with the switch, in a fight only after it", function()
    local DUI, ns = load({ target = mob({ spellRange = false }) })
    local f = ns.Player.Target.Frame()
    shaman(DUI)
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.frame.fadeWhole, true)
    stub.combat = true
    retarget(ally())
    stub.RunOnUpdate(f.rangeDriver, 1)
    T.eq(f.range.read, "none")
    T.eq(f.frame.fadeWhole, true, "it stays one picture, so the next enemy can fade in a fight")
    DUI:Set("UnitFrames", "range.enabled", false)
    T.eq(f.frame.fadeWhole, true, "a protected frame keeps its buffer through the fight")
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    T.truthy(f.frame.fadeWhole ~= true, "off once the fight ends")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target range: later probes inherit the original spell queries", function()
    T.truthy(C_Spell.IsSpellInRange == originalRange, "range mock leaked")
    T.truthy(C_Spell.GetSpellName == originalName, "name mock leaked")
    load({ target = mob({ spellRange = false }) })
    T.isnil(C_Spell.IsSpellInRange(331, "target"), "learned spell leaked")
end)
