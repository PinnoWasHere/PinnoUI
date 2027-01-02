-- When the name of an ability that is ready comes and goes, such as Riposte after a parry (ShortMessages.lua draws it).
--
-- The game reports such an ability each time it becomes usable, also while its cooldown still runs, and hides from addons which one it was.
-- So PenUltimate UI asks the game about the abilities of your class itself. A word comes once its ability can really be used. It leaves as the
-- ability is used or can no longer be, else after the time messages have. It uses Daylight UI's own lines, so their settings hold.
-- An ability not listed here keeps the game's report.

local _, ns = ...
if not ns.ready then return end

local Daylight, Messages = ns.Daylight, ns.ShortMessages
local DC = Daylight.CombatText

local Ready = {}
ns.ReadyWords = Ready

-- The abilities of each class: every rank, lowest first, and the cooldown in s for when the game does not tell. The last known rank counts.
local FOREVER = {
    WARRIOR = { { cd = 5, 7384, 7887, 11584, 11585 }, { cd = 5, 6572, 6574, 7379, 11600, 11601, 25288 }, { cd = 0, 5308, 20658, 20660, 20661, 20662 },
        { cd = 30, 34428, 402927 } },
    ROGUE = { { cd = 6, 14251 } },
    HUNTER = { { cd = 5, 1495, 14269, 14270, 14271 }, { cd = 5, 19306, 20909, 20910 } },
    PALADIN = { { cd = 6, 24275, 24274, 24239 } },
}
local RETAIL = {
    WARRIOR = { { cd = 0, 5308, 163201, 281000 }, { cd = 0, 34428 } },
    HUNTER = { { cd = 10, 53351 } },
    PALADIN = { { cd = 7.5, 24275 } },
}

local GRACE = 0.3                   -- s an ability may read as not usable before its word goes: a change of stance, a late event
local SETTLE = 1.5                  -- s after a cast in which the game may not show the cooldown yet
local SAME = 0.5                    -- s between the game's report and the ability reading as usable

local list, byId = {}, {}
local seen, seenAt                  -- the frame of the game's last report that was let through, and when
local events = CreateFrame("Frame")
local check

local function plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function known(id)
    return (IsPlayerSpell and plain(IsPlayerSpell(id)) == true)
        or (C_SpellBook and C_SpellBook.IsSpellKnown and plain(C_SpellBook.IsSpellKnown(id)) == true)
end

-- An ability's state stays with it as spells change.
local function learn()
    wipe(list)
    wipe(byId)
    for _, a in ipairs((Daylight.Retail() and RETAIL or FOREVER)[ns.Player.OwnClass()] or {}) do
        a.id = nil
        for _, id in ipairs(a) do
            byId[id] = a
            if known(id) then a.id = id end
        end
        if a.id then list[#list + 1] = a end
    end
end

-- Whether a can be used but for its power and cooldown, or nil when the game does not say.
local function usable(a)
    local can, short = C_Spell.IsSpellUsable(a.id)
    can, short = plain(can), plain(short)
    if can == nil then return nil end
    return can == true or short == true
end

-- Whether a's own cooldown runs. The one every ability shares does not count.
local function cooling(a, now)
    if a.cast and now - a.cast < math.min(SETTLE, a.cd) then return true end
    local info = C_Spell.GetSpellCooldown(a.id)
    local active = type(info) == "table" and plain(info.isActive)
    if type(active) ~= "boolean" then return a.cast ~= nil and now - a.cast < a.cd end
    return active and plain(info.isOnGCD) ~= true
end

local function say(a, now)
    if seen and now - seenAt < SAME then DC.Drop(seen) end
    seen = nil
    a.words = plain(C_Spell.GetSpellName(a.id))
    a.line = a.words and DC.SayReady(a.words)
end

local function leave(a)
    if a.line then Messages.Leave(a.line, a.words) end
    a.line = nil
end

local waits
local function later(s)
    if waits then return end
    waits = true
    C_Timer.After(s, function()
        waits = nil
        if events.on then check() end
    end)
end

function check()
    local now = GetTime()
    for _, a in ipairs(list) do
        local can = usable(a)
        if can ~= nil then
            a.can = can
            local cools = can and cooling(a, now)
            if can and not cools then
                a.since = nil
                if not a.up then
                    a.up = true
                    say(a, now)
                end
            elseif a.up then

                -- A cooldown that began means it was used. Else it may be back in a moment.

                a.since = a.since or now
                if cools or now - a.since >= GRACE then
                    a.up, a.since = false, nil
                    leave(a)
                else
                    later(GRACE)
                end
            end

            -- The game has no event for the end of a cooldown.

            if cools then later(0.2) end
        end
    end
end

-- Whether the game's own report of a ready ability, on frame key, is left out: one of the list is up or cools down.
function Ready.Drops(key)
    if not events.on or #list == 0 then return false end
    check()
    local now = GetTime()
    for _, a in ipairs(list) do
        if a.can or a.cast and now - a.cast < a.cd then return true end
    end
    seen, seenAt = key, now
    return false
end

local function used(id)
    local a = plain(id) and byId[id]
    if not a then return end
    a.cast = GetTime()
    leave(a)

    -- One with no cooldown stays usable, and its word waits until it was not.

    if a.cd > 0 then a.up, a.since = false, nil end
end

events:SetScript("OnEvent", function(_, event, _, _, id)
    if event == "SPELLS_CHANGED" then learn() end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then used(id) end
    check()
end)

function Ready.Apply(on)
    if on == (events.on == true) then return end
    events.on = on
    events:UnregisterAllEvents()
    for _, a in ipairs(list) do
        leave(a)
        a.up = false
    end
    if not on then return end
    learn()
    for _, e in ipairs({ "SPELLS_CHANGED", "SPELL_UPDATE_USABLE", "SPELL_UPDATE_COOLDOWN", "PLAYER_TARGET_CHANGED" }) do events:RegisterEvent(e) end
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    check()
end
