-- PenUltimate UI's own lines in the player's chat, the developer addon's too: all of them come through ns.Say. The name is written in the kind's
-- color and ChatName lays its tag over it. Where the chat has no tags (Daylight UI's chat off or on its Classic style), the name runs from
-- red to gold and a word says the kind.

local _, ns = ...
if not ns.ready then return end

local Style = ns.Style

-- name in letters that go from color a to color b.
local function run(name, a, b)
    local n = 0
    return (name:gsub(".", function(ch)
        n = n + 1
        return ch == " " and ch or Style.TextCode(Style.Mix(a, b, (n - 1) / (#name - 1)), ch)
    end))
end

-- What the player can type stands in the text between backticks, and /reload anywhere: both in gold.
local function commands(text)
    local gold = Style.TextCode(Style.COMIC.gold, "%1")
    return (text:gsub("`(/[^`]+)`", gold):gsub("(/reload)%f[%W]", gold))
end

local function tagged() return ns.ChatPanel.Want(ns.ChatPanel.Facts()).state == "taken" end

-- Says text in the chat. kind: a key of Style.SAY.kinds, nil for a plain line. who: the name on the tag, "PenUltimateUI" when nil.
function ns.Say(text, kind, who)
    local chat, S = rawget(_G, "DEFAULT_CHAT_FRAME"), Style.SAY
    if not chat then return end
    local k, body, c = S.kinds[kind or "note"], commands(text), S.text
    who = who or "PenUltimate UI"
    if tagged() then

        -- The spaces are the room the tag's leaning ends take.

        body = "  " .. Style.TextCode(k.color, who .. ":") .. "   " .. body
    else
        body = run(who, S.from, S.to) .. ": " .. (k.word and Style.TextCode(k.color, k.word) .. " " or "") .. body
    end
    chat:AddMessage(body, c[1], c[2], c[3])
end
