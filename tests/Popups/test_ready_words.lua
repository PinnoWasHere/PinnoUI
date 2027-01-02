local stub = require("stub")
local PW = require("plates_world")

-- When the name of a ready ability comes and goes (ReadyWords.lua): Riposte, Overpower and the like. Worked by hand here: what the game says
-- of each ability, its cooldown and its report.

local world                         -- spell id -> { can, short, active, gcd }

local function load(class, known)
    world = {}
    local DUI, ns = PW.load({ on = false, module = true, class = class, before = function()
        stub.spells = stub.spells or {}
        for id, name in pairs(known) do
            stub.spells[id] = { name = name }
            world[id] = {}
        end
    end })
    _G.IsPlayerSpell = function(id) return world[id] ~= nil end
    C_Spell.GetSpellName = function(id) return known[id] end
    C_Spell.IsSpellUsable = function(id)
        local w = world[id] or {}
        return w.can == true and not w.short, w.can == true and w.short == true
    end
    C_Spell.GetSpellCooldown = function(id)
        local w = world[id] or {}
        return { startTime = stub.Secret(1), duration = stub.Secret(6), isActive = w.active == true, isOnGCD = w.gcd == true }
    end
    _G.C_CombatText = _G.C_CombatText or {}
    ns.Passage.Seconds = function() return 0.2 end
    stub.FireEvent("SPELLS_CHANGED")
    stub.RunTimers()
    return DUI, ns, DUI.CombatText.Stage()
end

local function pass(stage, s)
    for _ = 1, math.floor(s / 0.1 + 0.5) do
        stub.Advance(0.1)
        if stage.root:GetScript("OnUpdate") then stub.RunOnUpdate(stage.root, 0.1) end
        stub.RunTimersOnce()
    end
end

local function up(stage)
    local out = {}
    for _, line in ipairs(stage.streams.notes.live) do if line.life - line.t > 0.41 then out[#out + 1] = line.fs:GetText() end end
    return table.concat(out, " ")
end

local function set(id, w)
    world[id] = w
    stub.FireEvent("SPELL_UPDATE_USABLE")
end
local function cast(id, w)
    world[id] = w or world[id]
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id)
    stub.FireEvent("SPELL_UPDATE_COOLDOWN")
end
local function report(words)
    C_CombatText.GetCurrentEventInfo = function() return stub.Secret(words) end
    stub.FireEvent("COMBAT_TEXT_UPDATE", "SPELL_ACTIVE")
end
local function clean() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local CASES = os.getenv("PENULTIMATEUI_GAME") == "retail" and { { "PALADIN", 24275, "Hammer of Wrath" }, { "HUNTER", 53351, "Kill Shot" } }
    or { { "ROGUE", 14251, "Riposte" }, { "WARRIOR", 7384, "Overpower" }, { "WARRIOR", 6572, "Revenge" }, { "WARRIOR", 34428, "Victory Rush" },
        { "HUNTER", 1495, "Mongoose Bite" }, { "HUNTER", 19306, "Counterattack" }, { "PALADIN", 24275, "Hammer of Wrath" } }

for _, c in ipairs(CASES) do
    local class, id, name = c[1], c[2], c[3]

    T.test("ready words: " .. name .. " used leaves with its movement, and stays away while it cools down", function()
        local _, _, stage = load(class, { [id] = name })
        set(id, { can = true })
        T.eq(up(stage), name)
        pass(stage, 0.5)
        local line = stage.streams.notes.live[1]
        cast(id, { can = true, active = true })
        T.eq(up(stage), "", "on its way out")
        T.truthy(line.frame:IsShown(), "not gone at once")
        pass(stage, 0.5)
        T.falsy(line.frame:IsShown(), "gone")
        for _ = 1, 8 do
            report(name)
            stub.FireEvent("SPELL_UPDATE_USABLE")
            T.eq(#stage.streams.notes.live, 0, "the game's report while it cools down")
            pass(stage, 0.5)
        end
        world[id] = { can = true }
        pass(stage, 0.3)
        T.eq(up(stage), name, "back once it can be used again")
        clean()
    end)

    T.test("ready words: " .. name .. " not used leaves after a few seconds and does not come back by itself", function()
        local _, _, stage = load(class, { [id] = name })
        set(id, { can = true })
        pass(stage, 3)
        T.eq(#stage.streams.notes.live, 0)
        set(id, { can = true, short = true })
        report(name)
        pass(stage, 0.5)
        T.eq(#stage.streams.notes.live, 0)
        set(id, {})
        pass(stage, 0.5)
        set(id, { can = true })
        T.eq(up(stage), name, "the next time")
        clean()
    end)
end

if #CASES > 0 then
    local class, id, name = CASES[1][1], CASES[1][2], CASES[1][3]

    T.test("ready words: one that can no longer be used leaves, but not for a moment's no", function()
        local _, _, stage = load(class, { [id] = name })
        set(id, { can = true })
        set(id, {})
        T.eq(up(stage), name)
        set(id, { can = true })
        pass(stage, 0.5)
        T.eq(up(stage), name)
        set(id, {})
        pass(stage, 0.4)
        T.eq(up(stage), "")
        clean()
    end)

    T.test("ready words: the cooldown every ability shares does not hold one back", function()
        local _, _, stage = load(class, { [id] = name })
        set(id, { can = true, active = true, gcd = true })
        T.eq(up(stage), name)
        clean()
    end)

    T.test("ready words: the game's report and PenUltimate UI's word are one line, whichever comes first", function()
        local _, _, stage = load(class, { [id] = name })
        report(name)
        T.eq(#stage.streams.notes.live, 1, "the report")
        set(id, { can = true })
        T.eq(#stage.streams.notes.live, 1, "then the word")
        report(name)
        T.eq(#stage.streams.notes.live, 1, "and a report after it")
        clean()
    end)

    T.test("ready words: an ability not on the list keeps the game's report", function()
        local _, _, stage = load(class, { [id] = name })
        report("Something else")
        T.eq(#stage.streams.notes.live, 1)
        clean()
    end)

    T.test("ready words: with the messages off, or procs off, none comes", function()
        local DUI, ns, stage = load(class, { [id] = name })
        DUI:Set("general", "sct.kinds.proc.on", false)
        set(id, { can = true })
        T.eq(#stage.streams.notes.live, 0)
        set(id, {})
        pass(stage, 0.5)
        DUI:Set("general", "sct.kinds.proc.on", true)
        ns.Daylight.SetOwn("combattext.notes", false)
        set(id, { can = true })
        T.eq(#stage.streams.notes.live, 0)
        report(name)
        T.eq(#stage.streams.notes.live, 1, "Daylight UI's own way")
        clean()
    end)

    T.test("ready words: an answer the game hides changes nothing", function()
        local _, _, stage = load(class, { [id] = name })
        set(id, { can = true })
        C_Spell.IsSpellUsable = function() return stub.Secret(false), stub.Secret(false) end
        stub.FireEvent("SPELL_UPDATE_USABLE")
        pass(stage, 0.5)
        T.eq(up(stage), name)
        clean()
    end)
end

T.test("ready words: one with no cooldown leaves as it is used, and waits until it could not be used", function()
    local _, _, stage = load("WARRIOR", { [5308] = "Execute" })
    set(5308, { can = true })
    T.eq(up(stage), "Execute")
    pass(stage, 0.3)
    cast(5308)
    pass(stage, 1)
    T.eq(#stage.streams.notes.live, 0)
    set(5308, {})
    pass(stage, 0.5)
    set(5308, { can = true })
    T.eq(up(stage), "Execute", "the next enemy")
    clean()
end)

T.test("ready words: a class without such abilities keeps the game's report", function()
    local _, _, stage = load("SHAMAN", {})
    report("Maelstrom Weapon")
    T.eq(#stage.streams.notes.live, 1)
    clean()
end)
