local stub = require("stub")
local C = require("chat_art_world")

-- PenUltimate UI's own lines in the chat (PenUltimateUI/Chat/Say.lua) and the tag on their name (ChatName.lua). The fake line answers where a span of
-- its text is as the game does: from its bottom left, each letter 7 units wide, the color codes in no width.

local LETTER, HIGH = 7, 14

local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function rgb(r, g, b) return ("%.2f %.2f %.2f"):format(r, g, b) end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function world(o)
    local DUI, ns, CH = C.World(o)
    for _ = 1, 4 do stub.RunTimers() end
    local fx = {}
    _G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, ...) fx.text, fx.r, fx.g, fx.b = ... end }
    local face = ns.Render.FontFace
    ns.Render.FontFace = function(fs, ...)
        face(fs, ...)
        fs.GetStringWidth = function(self) return #self:GetText() * LETTER end
    end
    local f = CH.Box.main.frame
    f.FontStringContainer = CreateFrame("Frame", nil, f)
    local line = f.FontStringContainer:CreateFontString(nil, "BACKGROUND")
    line:SetFont("Fonts\\FRIZQT__.TTF", HIGH, "OUTLINE")
    line:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 40)
    function line:CalculateScreenAreaFromCharacterSpan(from, to)
        local text = self:GetText()
        return { { left = #plain(text:sub(1, from - 1)) * LETTER, bottom = 0, width = #plain(text:sub(from, to - 1)) * LETTER, height = HIGH } }
    end
    f.visibleLines = { line }

    -- Shows text on the line as the chat does, and gives the tags on it.

    function fx.show(text)
        line:SetText(text)
        line.messageInfo = { extraData = {} }
        CH.Box.Glows(f)
        return ns.ChatName.Tags(f)
    end
    fx.line = line
    return ns, fx
end

T.test("say: a line has PenUltimate UI's name on a tag in the color of its kind, over the name and its colon", function()
    local ns, fx = world()
    local kinds = ns.Style.SAY.kinds
    for _, kind in ipairs({ "note", "warn", "good", "bad", "taint" }) do
        ns.Say("Some words.", kind)
        T.eq(plain(fx.text), "  PenUltimate UI:   Some words.", kind .. ": plain words to copy, with the name in one piece")
        local tags = fx.show(fx.text)
        T.eq(#tags, 1, kind)
        local t = tags[1]
        T.eq(t.words:GetText(), "PenUltimate UI")
        T.eq(rgb(t.cell.fill:GetVertexColor()), rgb(unpack(kinds[kind].color)), kind)
        T.truthy(t.edge.fill:IsShown(), "a white line round it")
        local _, on, _, x = t.cell.box:GetPoint(1)
        T.eq(on, fx.line)
        T.truthy(x < 2 * LETTER and x > 0, "it starts in the space before the name")
        T.truthy(x + t.cell.box:GetWidth() >= #"  PenUltimateUI:" * LETTER, "it covers the colon")
        T.truthy(x + t.cell.box:GetWidth() < #"  PenUltimate UI:   " * LETTER, "and not the words")
    end
    noErrors()
end)

T.test("say: the tag is there after the time, with another name on it, and with the player's own tag off", function()
    local ns, fx = world()
    ns.ChatPanel.Set("name.tag", false)
    ns.Say("Some words.", nil, "PenUltimate UI Dev")
    local tags = fx.show("15:27 " .. fx.text)
    T.eq(#tags, 1)
    T.eq(tags[1].words:GetText(), "PenUltimate UI Dev")
    T.eq(#fx.show("[G] Mira: PenUltimate UI: hello"), 0, "a player who writes the name")
    noErrors()
end)

T.test("say: a tag used again on the player's name has no white line", function()
    local ns, fx = world()
    ns.Say("Some words.")
    T.eq(#fx.show(fx.text), 1)
    local me = UnitName("player")
    fx.line:SetText("hey |cff0070dd" .. me .. "|r")
    fx.line.messageInfo = { extraData = { "alert" } }
    stub.chatModule.Box.Glows(stub.chatModule.Box.main.frame)
    local t = ns.ChatName.Tags(stub.chatModule.Box.main.frame)[1]
    T.eq(t.words:GetText(), me)
    T.falsy(t.edge.fill:IsShown())
    noErrors()
end)

T.test("say: with no room before the name the tag stands upright inside the line", function()
    local ns, fx = world()
    ns.Say("Some words.")
    local t = fx.show((fx.text:gsub("^ +", "")))[1]
    local _, _, _, x = t.cell.box:GetPoint(1)
    T.eq(x, 0)
    noErrors()
end)

T.test("say: a secret line gets no tag", function()
    local ns, fx = world()
    ns.Say("Some words.")
    local was, text = _G.issecretvalue, fx.text
    _G.issecretvalue = function(v) return v == text or was ~= nil and was(v) end
    T.eq(#fx.show(text), 0)
    _G.issecretvalue = was
    noErrors()
end)

T.test("say: with PenUltimate UI's chat off the name is in color and a word says the kind", function()
    local ns, fx = world({ on = false })
    local words = { note = "", warn = "Heads up! ", good = "Done! ", bad = "Error! ", taint = "Taint! " }
    for kind, word in pairs(words) do
        ns.Say("Some words.", kind)
        T.eq(plain(fx.text), "PenUltimate UI: " .. word .. "Some words.", kind)
    end
    T.truthy(fx.text:find("^|cffff5a4cP|r"), "red at its start")
    noErrors()
end)

T.test("say: what can be typed is gold, and the words are the comic paper color", function()
    local ns, fx = world()
    local gold = ns.Style.ToHex(ns.Style.COMIC.gold):sub(2):lower()
    ns.Say("Type `/puui setup` to come back, then /reload.")
    T.truthy(fx.text:find("Type |cff" .. gold .. "/puui setup|r to come back, then |cff" .. gold .. "/reload|r.", 1, true), fx.text)
    T.eq(rgb(fx.r, fx.g, fx.b), rgb(unpack(ns.Style.SAY.text)))
    noErrors()
end)
