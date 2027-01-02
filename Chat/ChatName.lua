-- The player's name in what others say in the chat: on a small gold tag in dark letters. Daylight UI finds the name, or one of the
-- player's alert words, colors it and lays its band behind the line (DaylightUI_Chat/Extras.lua, alert; Box.lua, Box.Glows). The tag
-- goes over that word, on frames of PenUltimate UI's own in the lines' clip, and the line is never written to.
-- PenUltimate UI's own lines (Say.lua) have a tag on their name in the color of their kind, with a white line round it.
-- The game says where the word stands (CalculateScreenAreaFromCharacterSpan, which its own text selection uses). A word that stands on
-- two rows, or whose place cannot be read, keeps Daylight UI's look.

local _, ns = ...
if not ns.ready then return end

local Render, Style, Geometry, Daylight = ns.Render, ns.Style, ns.Geometry, ns.Daylight

local ChatName = {}
ns.ChatName = ChatName

local function secret(v)
    local isSecret = rawget(_G, "issecretvalue")
    return type(isSecret) == "function" and isSecret(v) == true
end

-- == Where the words are ==

local function blank(s) return ("\1"):rep(#s) end

-- The marked words in a line's text: { from, to, words, left, right } each. from and to are bytes of text, to one past the last. words is
-- what the tag says: the word with the punctuation that touches it. left, right: whether that side has a space or the end of the line.
-- known: the words Daylight UI looks for, in lower case, as keys.
function ChatName.Marks(text, known)
    local seen, out = text:gsub("|H.-|h.-|h", blank):gsub("|[TA].-|[ta]", blank), {}
    for from, word, to in seen:gmatch("|c%x%x%x%x%x%x%x%x()([^|]+)|r()") do
        if known[word:lower()] then
            local before = seen:sub(1, from - 11):match("[!-/:-@%[-`{}~]*$")
            local after = seen:match("^[!-{}~]*", to)
            local start = from - 10 - #before
            local prev, next = seen:sub(start - 1, start - 1), seen:sub(to + #after, to + #after)
            out[#out + 1] = { from = before == "" and from or start, to = after == "" and to - 2 or to + #after,
                words = before .. word .. after, left = start == 1 or prev == " ", right = next == "" or next == " " }
        end
    end
    return out
end

-- The name at the start of a line of PenUltimate UI's own, as a mark, with the color it is written in. Only an addon can put a color in a line, so
-- no player can write one.
local function ours(text)
    local from, hex, words, to = text:match("()|c%x%x(%x%x%x%x%x%x)(PenUltimate UI[%a ]*):()|r")
    if not from then return nil end
    return { from = from + 10, to = to, words = words, color = Style.ParseHex(hex) }
end

-- == The tags ==

local tags = setmetatable({}, { __mode = "k" })     -- lines frame -> its tags
local hook

local function follow(t)
    local a = t.line:IsShown() and t.line:GetAlpha() or 0
    if not secret(a) then t:SetAlpha(a) end
end

local function newTag(clip)
    local t = CreateFrame("Frame", nil, clip)
    t:SetAllPoints(clip)
    t.edge = Render.Cell(t, "BORDER", 0)
    t.cell = Render.Cell(t, "ARTWORK", 0)
    t.words = Render.Text(t, nil, Style.COMIC.ink)
    t.words:SetPoint("CENTER", t.cell.box, "CENTER")

    -- The game fades a line with no call to say so, and each redraw puts another line in its place, so a tag comes and goes with its line.

    t:SetScript("OnUpdate", follow)
    return t
end

-- Sets mark m's words in the heavy title face where they fit the place, else in the line's own. False when neither is as wide as the place.
-- A name of PenUltimate UI's own may be narrower: its colon is under the tag too.
local function write(fs, m, line, wide)
    local file, size = line:GetFont()
    for _, face in ipairs({ ns.Media.FontFile(ns.Media.NAME), file }) do
        Render.Face(fs, face, size, "", true)
        Render.TextColor(fs, Style.Letters(m.color or Style.COMIC.gold))
        fs:SetText(m.words)
        local over, slack = fs:GetStringWidth() - wide, Style.CHAT_NAME.slack * size
        if over <= slack and (m.color or over >= -slack) then return true end
    end
    return false
end

-- A name of PenUltimate UI's own: how far its tag reaches past the place at left and right, and its lean, for a tag h px high. The tag stays inside
-- the line, which starts room px before the place.
local function reach(h, room)
    local S = Style.SAY
    local left = math.max(0, math.min(h * S.lean + S.pad, room - S.edge))
    local lean = math.min(h * S.lean, left)
    return left, lean / 2 + S.pad, lean
end

-- Lays tag t over mark m of a line. False when the game does not say where the word is.
local function lay(t, line, m)
    local areas = line.CalculateScreenAreaFromCharacterSpan and line:CalculateScreenAreaFromCharacterSpan(m.from, m.to)
    local at = type(areas) == "table" and #areas == 1 and areas[1]
    if not at or secret(at.left) or secret(at.bottom) or secret(at.width) or secret(at.height) then return false end
    if not write(t.words, m, line, at.width) then return false end

    local N = Style.CHAT_NAME
    local px = Geometry.Px(t, 1)
    local h, up = math.floor(at.height / px + 0.5), 0
    local lean = m.left and m.right and h * N.lean or 0
    local left, right = m.left and h * N.left + lean / 2 or 0, m.right and h * N.right + lean / 2 or 0
    if m.color then
        up = Style.SAY.edge
        h = h - 2 * up
        left, right, lean = reach(h, at.left / px)
    end
    local w = at.width / px + left + right
    t.cell.box:ClearAllPoints()
    t.cell.box:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", at.left - left * px, at.bottom + up * px)
    t.cell.box:SetSize(w * px, h * px)
    t.words:SetPoint("CENTER", t.cell.box, "CENTER", m.color and 0 or (left - right) / 2 * px, 0)
    Render.CellPaint(t.cell, w, h, lean, "plate", { color = m.color or Style.COMIC.gold, alpha = 1 }, { color = Style.COMIC.ink, alpha = 1, size = N.line })
    if m.color then
        local e, white = Style.SAY.edge, { color = Style.COMIC.white, alpha = 1, size = Style.SAY.edge }
        t.edge.box:ClearAllPoints()
        t.edge.box:SetPoint("TOPLEFT", t.cell.box, "TOPLEFT", -e * px, e * px)
        t.edge.box:SetSize((w + 2 * e) * px, (h + 2 * e) * px)
        Render.CellPaint(t.edge, w + 2 * e, h + 2 * e, lean, "plate", white, white)
    else
        Render.CellAway(t.edge)
    end
    t.line = line
    follow(t)
    return true
end

local function clear(set, from)
    for i = from, #set do set[i]:Hide() end
end

-- Lays the tags of lines frame f again: after each of its redraws and scrolls.
function ChatName.Draw(f)
    local clip = type(f) == "table" and f.FontStringContainer
    if not (clip and f.visibleLines) then return end
    local set = tags[f] or {}
    tags[f] = set
    local used, known, named = 0, nil, ns.ChatPanel.Settings()["name.tag"]
    for _, line in ipairs(f.visibleLines) do
        local info = line.messageInfo
        local extra = type(info) == "table" and info.extraData
        local text = line:IsShown() and line:GetText()
        if type(text) == "string" and not secret(text) then
            local own = ours(text)
            local marks = own and { own } or {}
            if not own and named and type(extra) == "table" and extra[1] == "alert" then
                known = known or Daylight.Chat.AlertWords()
                marks = ChatName.Marks(text, known)
            end
            for _, m in ipairs(marks) do
                local t = set[used + 1] or newTag(clip)
                set[used + 1] = t
                if lay(t, line, m) then
                    used = used + 1
                    t:Show()
                end
            end
        end
    end
    clear(set, used + 1)
end

-- Lays both panels' tags again, for a changed setting.
function ChatName.Refresh()
    if not Daylight.Alive(hook) then return end
    for _, f in ipairs(Daylight.Chat.LineFrames()) do ChatName.Draw(f) end
end

-- Only the chat's executor calls these. A refused hook leaves Daylight UI's look.
function ChatName.Start()
    if Daylight.Alive(hook) then return end
    hook = Daylight.Chat.OnLines(ChatName.Draw)
    ChatName.Refresh()
end

function ChatName.Stop()
    if Daylight.Alive(hook) then Daylight.Unhook(hook) end
    hook = nil
    for _, set in pairs(tags) do clear(set, 1) end
end

-- The tags of lines frame f that show. Read only.
function ChatName.Tags(f)
    local out = {}
    for _, t in ipairs(tags[f] or {}) do if t:IsShown() then out[#out + 1] = t end end
    return out
end
