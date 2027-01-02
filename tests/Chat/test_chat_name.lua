local stub = require("stub")
local C = require("chat_art_world")

-- The player's name in what others say in the chat stands on a gold tag (PenUltimateUI/Chat/ChatName.lua). Daylight UI's own chat finds the
-- name. The fake line answers where a span of its text is as the game does: from its bottom left, each letter 7 units wide, the color codes and links in no width.

local LETTER, HIGH = 7, 14
local PLAYER = "|Hplayer:Rynn|h|cffc69b6dRynn|r|h: "

local function plain(s) return (s:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function world()
    local DUI, ns, CH = C.World()
    for _ = 1, 4 do stub.RunTimers() end
    local f = CH.Box.main.frame
    f.FontStringContainer = CreateFrame("Frame", nil, f)
    local line = f.FontStringContainer:CreateFontString(nil, "BACKGROUND")
    line:SetFont("Fonts\\FRIZQT__.TTF", HIGH, "OUTLINE")
    line:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 40)
    line.rows = 1
    function line:CalculateScreenAreaFromCharacterSpan(from, to)
        local text, out = self:GetText(), {}
        for i = 1, self.rows do
            out[i] = { left = #plain(text:sub(1, from - 1)) * LETTER, bottom = 0, width = #plain(text:sub(from, to - 1)) * LETTER, height = HIGH }
        end
        return out
    end
    f.visibleLines = { line }
    local fx = { line = line, frame = f }
    function fx.say(words)
        local text, hit = CH.Extras.Decorate(PLAYER .. words, "say", "Rynn", "Player-1-2")
        line:SetText(text)
        line.messageInfo = { extraData = { hit and "alert" or nil } }
        fx.redraw()
    end
    function fx.redraw() CH.Box.Glows(f) end
    function fx.tags() return ns.ChatName.Tags(f) end
    return ns, fx, CH, DUI
end

-- The letters of a tag measure as the line's do.
local function measured(ns)
    local face = ns.Render.Face
    ns.Render.Face = function(fs, ...)
        face(fs, ...)
        fs.GetStringWidth = function(self) return #self:GetText() * LETTER end
    end
end

local function me() return (UnitName("player")) end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

T.test("chat name: a name said stands on a gold tag in dark letters, right over the word", function()
    local ns, fx = world()
    measured(ns)
    fx.say("nobody here")
    T.eq(#fx.tags(), 0, "a line without it")
    fx.say("shang and " .. me())
    T.eq(#fx.tags(), 1, "a line with it")
    local t = fx.tags()[1]
    T.eq(t.words:GetText(), me())
    local r, g, b = t.words:GetTextColor()
    local ink, gold = ns.Style.Letters(ns.Style.COMIC.gold), ns.Style.COMIC.gold
    T.eq(("%.2f %.2f %.2f"):format(r, g, b), ("%.2f %.2f %.2f"):format(ink[1], ink[2], ink[3]), "dark letters")
    r, g, b = t.cell.fill:GetVertexColor()
    T.eq(("%.2f %.2f %.2f"):format(r, g, b), ("%.2f %.2f %.2f"):format(gold[1], gold[2], gold[3]), "on gold")
    local _, on, _, x = t.cell.box:GetPoint(1)
    local start = #"Rynn: shang and " * LETTER
    T.eq(on, fx.line)
    T.truthy(x <= start and x > start - LETTER, "it starts in the space before the word")
    local right = x + t.cell.box:GetWidth()
    T.truthy(right >= start + #me() * LETTER and right < start + (#me() + 1) * LETTER, "and ends within a letter after it")
    noErrors()
end)

T.test("chat name: what touches the name is on the tag with it, and a name in a link is left alone", function()
    local ns, fx = world()
    measured(ns)
    local known = { pinno = true }
    local function marks(s) return ns.ChatName.Marks(s, known) end
    local m = marks("hi |cff0070ddPinno|r, go")[1]
    T.eq(m.words, "Pinno,")
    T.truthy(m.left and m.right, "a space on both sides")
    T.eq(plain(("hi |cff0070ddPinno|r, go"):sub(m.from, m.to - 1)), "Pinno,")
    m = marks("(|cff0070ddpinno|r's) go")[1]
    T.eq(m.words, "(pinno's)")
    T.eq(plain(("(|cff0070ddpinno|r's) go"):sub(m.from, m.to - 1)), "(pinno's)")
    m = marks("|cff0070ddpinno|r")[1]
    T.eq(("|cff0070ddpinno|r"):sub(m.from, m.to - 1), "pinno", "the word alone")
    T.eq(#marks("|Hplayer:x|h|cff0070ddpinno|r|h: hi"), 0, "a sender")
    T.eq(#marks("|cff0070ddtank|r wanted"), 0, "another colored word")
    T.eq(#marks("|cff0070ddpinno|r and |cff0070ddpinno|r"), 2)
    m = marks("|Hitem:1|h[Cap]|h|cff0070ddpinno|r\228\189\160")[1]
    T.falsy(m.left or m.right, "no room between letters that touch")
    fx.say("(" .. me() .. "!)")
    T.eq(fx.tags()[1].words:GetText(), "(" .. me() .. "!)")
    noErrors()
end)

T.test("chat name: a word on two rows, one the game gives no place for or a wrong one, and a secret line keep Daylight UI's look", function()
    local ns, fx = world()
    measured(ns)
    fx.line.rows = 2
    fx.say("hey " .. me())
    T.eq(#fx.tags(), 0, "two rows")
    fx.line.rows = 1
    fx.redraw()
    T.eq(#fx.tags(), 1, "one row again")
    local ask = fx.line.CalculateScreenAreaFromCharacterSpan
    fx.line.CalculateScreenAreaFromCharacterSpan = function() end
    fx.redraw()
    T.eq(#fx.tags(), 0, "no place")
    fx.line.CalculateScreenAreaFromCharacterSpan = function() return { { left = 0, bottom = 0, width = 200, height = HIGH } } end
    fx.redraw()
    T.eq(#fx.tags(), 0, "a place that is not the word's size")
    fx.line.CalculateScreenAreaFromCharacterSpan = ask
    local was = _G.issecretvalue
    local text = fx.line:GetText()
    _G.issecretvalue = function(v) return v == text or was ~= nil and was(v) end
    fx.redraw()
    _G.issecretvalue = was
    T.eq(#fx.tags(), 0, "a secret line")
    noErrors()
end)

T.test("chat name: a tag fades with its line, goes with the setting and with PenUltimate UI's chat, and comes back", function()
    local ns, fx = world()
    measured(ns)
    fx.say("hey " .. me())
    local t = fx.tags()[1]
    fx.line:SetAlpha(0.4)
    t:GetScript("OnUpdate")(t)
    T.near(t:GetAlpha(), 0.4, 0.001, "with the line")
    fx.line:SetAlpha(1)
    ns.ChatPanel.Set("name.tag", false)
    T.eq(#fx.tags(), 0, "the setting off")
    ns.ChatPanel.Set("name.tag", true)
    T.eq(#fx.tags(), 1, "and on")
    ns.Daylight.SetOwn("chat.enabled", false)
    for _ = 1, 4 do stub.RunTimers() end
    T.eq(#fx.tags(), 0, "the chat off")
    fx.redraw()
    T.eq(#fx.tags(), 0, "and Daylight UI's redraw brings none")
    ns.Daylight.SetOwn("chat.enabled", true)
    for _ = 1, 4 do stub.RunTimers() end
    fx.redraw()
    T.eq(#fx.tags(), 1, "the chat on")
    noErrors()
end)

T.test("chat name: a name on a tag has the game's letters for other alphabets", function()
    local ns, fx = world()
    _G.CreateFontFamily = function(_, m) return { members = m } end
    measured(ns)
    fx.say("shang and " .. me())
    local by = {}
    for _, m in ipairs(fx.tags()[1].words:GetFontObject().members) do by[m.alphabet] = m.file end
    _G.CreateFontFamily = nil
    T.eq(by.russian, ns.Media.ALPHABET_FONTS.russian)
    T.eq(by.korean, ns.Media.ALPHABET_FONTS.korean)
    noErrors()
end)
