-- The player's name in what others say in the chat: on a small gold tag in dark letters. Daylight UI finds the name, or one of the
-- player's alert words, colors it and lays its band behind the line (DaylightUI_Chat/Extras.lua, alert; Box.lua, Box.Glows). The tag
-- goes over that word, on frames of PinnoUI's own in the lines' clip, and the line is never written to.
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
    t.cell = Render.Cell(t, "ARTWORK", 0)
    t.words = Render.Text(t, nil, Style.COMIC.ink)
    t.words:SetPoint("CENTER", t.cell.box, "CENTER")

    -- The game fades a line with no call to say so, and each redraw puts another line in its place, so a tag comes and goes with its line.

    t:SetScript("OnUpdate", follow)
    return t
end

-- Sets the words in the heavy title face where they fit the place, else in the line's own. False when neither is as wide as the place.
local function write(fs, words, line, wide)
    local file, size = line:GetFont()
    for _, face in ipairs({ ns.Media.FontFile(Style.TYPE.title.font), file }) do
        Render.FontFace(fs, face, size, "", true)
        Render.TextColor(fs, Style.Letters(Style.COMIC.gold))
        fs:SetText(words)
        if math.abs(fs:GetStringWidth() - wide) <= Style.CHAT_NAME.slack * size then return true end
    end
    return false
end

-- Lays tag t over mark m of a line. False when the game does not say where the word is.
local function lay(t, line, m)
    local areas = line.CalculateScreenAreaFromCharacterSpan and line:CalculateScreenAreaFromCharacterSpan(m.from, m.to)
    local at = type(areas) == "table" and #areas == 1 and areas[1]
    if not at or secret(at.left) or secret(at.bottom) or secret(at.width) or secret(at.height) then return false end
    if not write(t.words, m.words, line, at.width) then return false end

    local N = Style.CHAT_NAME
    local px = Geometry.Px(t, 1)
    local h = math.floor(at.height / px + 0.5)
    local lean = m.left and m.right and h * N.lean or 0
    local left, right = m.left and h * N.left + lean / 2 or 0, m.right and h * N.right + lean / 2 or 0
    local w = at.width / px + left + right
    t.cell.box:ClearAllPoints()
    t.cell.box:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", at.left - left * px, at.bottom)
    t.cell.box:SetSize(w * px, h * px)
    t.words:SetPoint("CENTER", t.cell.box, "CENTER", (left - right) / 2 * px, 0)
    Render.CellPaint(t.cell, w, h, lean, "plate", { color = Style.COMIC.gold, alpha = 1 }, { color = Style.COMIC.ink, alpha = 1, size = N.line })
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
    local used, known = 0, nil
    for _, line in ipairs(ns.ChatPanel.Settings()["name.tag"] and f.visibleLines or {}) do
        local info = line.messageInfo
        local extra = type(info) == "table" and info.extraData
        local text = type(extra) == "table" and extra[1] == "alert" and line:IsShown() and line:GetText()
        if type(text) == "string" and not secret(text) then
            known = known or Daylight.Chat.AlertWords()
            for _, m in ipairs(ChatName.Marks(text, known)) do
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
