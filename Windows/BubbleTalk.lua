-- Who said a speech bubble's words, and how: the game's bubble tells neither. The lines the chat hears are kept for a moment by their words
-- (Daylight UI does the same for the speaker's class, Chat Bubbles.lua 266-292). A line that was not heard is told by the color the game gives
-- it. In a chat lockdown the client keeps the words to itself, and such a line is never read.

local _, ns = ...
if not ns.ready then return end

local Talk = {}
ns.BubbleTalk = Talk

local KINDS = {
    CHAT_MSG_SAY = "say", CHAT_MSG_YELL = "yell", CHAT_MSG_EMOTE = "emote",
    CHAT_MSG_PARTY = "party", CHAT_MSG_PARTY_LEADER = "party", CHAT_MSG_RAID = "party", CHAT_MSG_RAID_LEADER = "party",
    CHAT_MSG_INSTANCE_CHAT = "party", CHAT_MSG_INSTANCE_CHAT_LEADER = "party",
    CHAT_MSG_MONSTER_SAY = "npc", CHAT_MSG_MONSTER_YELL = "yell", CHAT_MSG_MONSTER_EMOTE = "emote",
    CHAT_MSG_MONSTER_PARTY = "npc", CHAT_MSG_MONSTER_WHISPER = "whisper",
}

-- The game's name of each kind of chat's color, in the order they are asked: two kinds may share one.
local COLORS = { { "SAY", "say" }, { "YELL", "yell" }, { "MONSTER_SAY", "npc" }, { "MONSTER_YELL", "yell" }, { "PARTY", "party" },
    { "PARTY_LEADER", "party" }, { "EMOTE", "emote" }, { "MONSTER_EMOTE", "emote" }, { "RAID", "party" }, { "RAID_LEADER", "party" },
    { "INSTANCE_CHAT", "party" }, { "INSTANCE_CHAT_LEADER", "party" } }

-- How many lines are kept, and the seconds in which two count as said at once.
local KEPT, AT_ONCE = 20, 1
local heard, order = {}, {}

local function plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return type(v) == "string" and v ~= "" and v or nil
end

-- One line of the chat: text, said by name, with the guid of a player or a creature.
function Talk.Heard(event, text, name, guid)
    text, name, guid = plain(text), plain(name), plain(guid)
    if not text then return end
    local class
    if not event:find("MONSTER", 1, true) then
        name = name and plain(Ambiguate(name, "short"))
        class = guid and plain((select(2, GetPlayerInfoByGUID(guid))))
    end
    local said, before = { kind = KINDS[event], name = name, class = class, at = GetTime() }, heard[text]

    -- Two said the same at once, and no bubble says whose it is.

    if before and not before.shown and before.name ~= name and said.at - before.at < AT_ONCE then
        said.name, said.class = nil, nil
        if before.kind ~= said.kind then said.kind = nil end
    end
    if not before then
        order[#order + 1] = text
        if #order > KEPT then heard[table.remove(order, 1)] = nil end
    end
    heard[text] = said
end

-- The kind of a line in color r, g, b, or "say".
local function byColor(r, g, b)
    if not (r and g and b) then return "say" end
    for _, row in ipairs(COLORS) do
        local c = ChatTypeInfo and ChatTypeInfo[row[1]]
        if c and math.abs(c.r - r) + math.abs(c.g - g) + math.abs(c.b - b) < 0.02 then return row[2] end
    end
    return "say"
end

-- What is known of the bubble that shows text in the game's color r, g, b: { kind, name, class }.
function Talk.Of(text, r, g, b)
    local said = heard[text] or {}
    said.shown = true
    return { kind = said.kind or byColor(r, g, b), name = said.name, class = said.class }
end

local ears = CreateFrame("Frame")
ears:SetScript("OnEvent", function(_, event, text, name, ...) Talk.Heard(event, text, name, (select(10, ...))) end)

-- Listens to the chat while on.
function Talk.Listen(on)
    ears:UnregisterAllEvents()
    if not on then return end
    for event in pairs(KINDS) do ears:RegisterEvent(event) end
end
