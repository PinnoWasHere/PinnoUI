-- The first-time setup's window (Study 093): a cover, four short questions with an answer already picked, and a last page. What an answer
-- changes is Answers.lua's; what the pages are built from is Board.lua's.
--
-- It opens once by itself, a second after a login that is new to PenUltimate UI, and from /puui setup. Nothing is saved before Finish. "See it on my
-- screen" folds the window into a strip with two tabs that switch the real screen between now and the picks. A fight puts window and strip
-- aside and they come back after it, so no answer is ever put on the screen in a fight.
--
-- A page is made when it first shows. Pages slide over the paper; at rest nothing here runs.

local _, ns = ...
if not ns.ready then return end

local Render, Style, Media, Geometry, Sheet = ns.Render, ns.Style, ns.Media, ns.Geometry, ns.Sheet
local Daylight, Passage, Pow, Answers, Pictures, B = ns.Daylight, ns.Passage, ns.Pow, ns.Answers, ns.SetupPictures, ns.SetupBoard
local C, P = Style.COMIC, Style.SHEET

local Setup = {}
ns.Setup = Setup

local LOGIN_DELAY = 1                   -- seconds after a login, as Daylight UI's own guide waits
local X, W, H = 13, 1106, 595           -- a page: its place on the paper, and its size
local LEAN = 46                         -- the slant between the cover's two halves

local win                               -- the window: { frame, pages, page, steps, ... }
local strip                             -- the strip over the real screen, or nil
local chip                              -- "Setup comes back after the fight"
local aside                             -- what a fight put away: "window", "strip" or "login"

-- == Pages ==

local PAGES = {}

-- A page's live pictures take their place once the client has laid them out; until then they are not seen.
local waiting, waiter = {}, CreateFrame("Frame")
waiter:Hide()
waiter:SetScript("OnUpdate", function(self)
    for i = #waiting, 1, -1 do
        local w = waiting[i]
        if w.pen.Fit(w.share) then
            w.pen.frame:SetAlpha(1)
            Passage.In(w.pen.frame)
            table.remove(waiting, i)
        end
    end
    if #waiting == 0 then self:Hide() end
end)
local function picture(host, name, o, share)
    local pen = Pictures.Draw(host, name, host.w, host.h, o)
    if pen.Fit then
        pen.frame:SetAlpha(0)
        waiting[#waiting + 1] = { pen = pen, share = share or 0.86 }
        waiter:Show()
    end
    return pen
end

local function rect(x, y, w, h) return { { x, y }, { x + w, y }, { x + w, y + h }, { x, y + h } } end

-- The slanted edge between a splash e px wide at its foot and what stands right of it, at height y.
local function edge(e, y) return e + LEAN - y / H * LEAN + 13 end
local function beside(e, y, foot) return { { edge(e, y), y }, { W, y }, { W, foot }, { edge(e, foot), foot } } end

local NUMBERS = { "One", "Two", "Three", "Four", "Five", "Six", "Seven" }
local KEEPS = { frames = "your frames", group = "your group frames", plates = "your nameplates", bars = "your action bars", buffs = "your buffs",
    chat = "your chat", map = "your map", windows = "your windows" }

-- The player's name, or a plain word where the game hides names.
local function hero()
    local name = UnitName("player")
    return not (issecretvalue and issecretvalue(name)) and name or "hero"
end

-- The cover's short list: what one click sets up.
local function quick()
    local n, of = Answers.Count()
    local out = { ns.Palette.Choices()[1][2], n == of and "All eight modules" or (NUMBERS[n] or "None") .. " of eight modules" }
    for _, e in ipairs(Answers.MODULES) do
        local who = not Answers.Has(e.id) and Answers.Theirs(e)
        if who and #out < 3 then out[#out + 1] = who .. " keeps " .. KEEPS[e.id] end
    end
    for _, more in ipairs({ "PenUltimate UI's own style", "Change anything later in /puui" }) do
        if #out < 3 then out[#out + 1] = more end
    end
    return out
end

PAGES.cover = {
    build = function(f)
        local e, m = W * 0.6, H * 0.47
        B.Splash(f, 0, 0, e + LEAN, H, LEAN, 0.31 * W / (e + LEAN), 0.62)
        local art = B.Frame(f, 60, 116, 566, 420)
        picture(art, "frames", { option = "eyes" }, 0.86)
        local over = B.Frame(f, 0, 0, W, H)
        over:SetFrameLevel(f:GetFrameLevel() + 60)
        B.Text(over, "Welcome,", 24, 65, { size = 44, face = "title", outline = "THICKOUTLINE" })
        B.Text(over, hero() .. "!", 22, 114, { size = 56, face = "title", outline = "THICKOUTLINE", color = C.gold })
        local note = "This is how PenUltimate UI looks. Nothing on your screen has changed yet."
        local size = B.Text(over, note, 0, 0, { size = 17 })
        local wide = B.Wide(size) + 34
        size:Hide()
        local tag = B.Plate(over, 0, H - 42, wide, 33, "", { color = C.paper, shape = "slip" })
        B.Text(tag, note, 14, 16.5, { size = 17, color = C.ink })

        B.Panel(f, beside(e, 0, m - 7), P.raised)
        B.Panel(f, beside(e, m + 7, H), P.side)
        local x = edge(e, 0) + 22
        local w = W - x - 22
        B.Text(over, "Use our setup", x, 37, { size = 27, face = "title", color = C.gold })
        B.Text(over, "Our look, with your frames where they are.", x - 4, 74)
        f.lines = {}
        for i = 1, 3 do
            f.lines[i] = { mark = B.Check(over, x - 12, 106 + (i - 1) * 29, 18, Style.GOOD), text = B.Text(over, "", x + 14, 115 + (i - 1) * 29) }
        end
        B.Button(f, x - 14, m - 62, w + 14, "Set it up for me", true, function()
            Answers.SetColor(ns.Palette.Choices()[1][1])
            Answers.Preset()
            Answers.SetPlaces("mine")
            Setup.Finish()
        end)
        B.Text(over, "Pick it yourself", x - 22, m + 40, { size = 23, face = "title" })
        B.Text(over, NUMBERS[#win.steps] .. " short questions, each with a pick already made.", x - 26, m + 74)
        for i, id in ipairs(win.steps) do
            local at = m + 116 + (i - 1) * 31
            B.Plate(over, x - 28 - i * 2, at, 32, 24, tostring(i), { color = C.paper, ink = C.ink, size = 15 })
            B.Text(over, PAGES[id].asks, x + 14 - i * 2, at + 12)
        end
        B.Button(f, x - 32, H - 54, w + 32, "Let me pick", false, function() Setup.Go(win.steps[1]) end)
    end,
    refresh = function(f)
        local says = quick()
        for i, l in ipairs(f.lines) do l.text:SetText(says[i]) end
    end,
    foot = function(f)
        B.Button(f, 14, 12, 120, "Not now", false, function() Setup.Close() end)
        B.Text(f, "Keeps everything as it is. Type /puui setup to come back.", 150, 28.5, { size = 17, color = P.muted })
    end,
}

-- The page before (dir -1) or after (1) question id, or nil.
local function stepBeside(id, dir) return win.steps[Setup.Step(id) + dir] or dir < 0 and win.cover and "cover" or nil end

-- The foot of a question. see: whether it can be looked at on the real screen.
local function questions(see)
    return function(f, id)
        if see then B.Button(f, 14, 12, 212, "See it on my screen", false, function() Setup.See() end) end
        B.Text(f, "Nothing is saved until the end.", see and 244 or 16, 28.5, { size = 17, color = P.muted })
        if stepBeside(id, -1) then B.Button(f, B.W - 276, 12, 108, "Back", false, function() Setup.Turn(-1) end) end
        local on = B.Button(f, B.W - 156, 12, 134, "Next", true, function() Setup.Turn(1) end)
        function f.Draw()
            local more = PAGES[id].more and PAGES[id].more(win.pages[id])
            on.Say((more or stepBeside(id, 1)) and "Next" or "Finish")
        end
    end
end

-- == Colors: the presets, each on a small window in its own colors ==

local COLORS = { full = "Class color bars on night blue.", headers = "Class color bars on dark gray.", night = "Night blue, quiet title bars.",
    dark = "Dark gray, quiet title bars." }

PAGES.colors = {
    label = "Colors", asks = "Which colors?",
    build = function(f)
        B.Panel(f, rect(0, 0, W, H), P.side)
        B.Title(f, "Pick your colors", "Your class color stays the same in all four.")
        local g = 20
        local cw, high = (W - 3 * g) / 2, (H - 58 - 2 * g) / 2
        f.cards = {}
        for i, c in ipairs(ns.Palette.Choices()) do
            local id = c[1]
            local function choose()
                Answers.SetColor(id)
                Setup.Refresh()
            end
            local card = B.Card(f, g + ((i - 1) % 2) * (cw + g), 60 + math.floor((i - 1) / 2) * (high + g), cw, high, choose)
            Pictures.Preset(card, cw, high, id, c[2], COLORS[id])
            local over = B.Frame(card, 0, 0, cw, high)
            over:SetFrameLevel(card:GetFrameLevel() + 20)
            local mark = B.Check(over, cw - 34, 13, 20, C.gold)
            local b = B.Button(over, cw - 164, high - 52, 140, "Pick", false, choose, 36)
            f.cards[i] = function()
                local on = Answers.Color() == id
                b.Say(on and "Picked" or "Pick")
                b.Main(on)
                mark.Alpha(on and 1 or 0)
                card.Set(on)
            end
        end
    end,
    refresh = function(f) for _, draw in ipairs(f.cards) do draw() end end,
    foot = questions(true),
}

PAGES.modules = {
    label = "Modules", asks = "Which modules?",
    build = function(f)
        B.Panel(f, rect(0, 0, W, H), P.side)
        B.Title(f, "Pick your modules", "Untick one to keep what you have now.")
        local g = 15
        local tw, th = (W - 5 * g) / 4, (H - 58 - 2 * g) / 2
        f.tiles = {}
        for i, e in ipairs(Answers.MODULES) do
            local tile = B.Tile(f, g + ((i - 1) % 4) * (tw + g), 58 + math.floor((i - 1) / 4) * (th + g), tw, th, "tick",
                { name = e.label, desc = e.desc, click = function()
                    Answers.SetModule(e.id, not Answers.Has(e.id))
                    Setup.Refresh()
                end })
            picture(tile.picture, e.id)
            f.tiles[e.id] = tile
        end
    end,
    refresh = function(f)
        for _, e in ipairs(Answers.MODULES) do
            local who = Answers.Theirs(e)
            f.tiles[e.id].Set(Answers.Has(e.id), who and who .. " draws these now" or nil)
        end
    end,
    foot = questions(true),
}

-- == Style: a topic at the left, its answers at the right ==

local LIST, ROW = 250, 66
local PANE = { x = LIST + 26, y = 58, w = W - LIST - 40, h = H - 70, g = 16 }

-- The topics with a row of their own. One that goes with another is on that one's pane.
local function topics()
    local out = {}
    for _, t in ipairs(Answers.STYLE) do if not t.with then out[#out + 1] = t end end
    return out
end

local function pick(topic, option)
    Answers.SetStyle(topic.id, option.id)
    win.pages.style.picked[topic.with or topic.id] = true
    Setup.Refresh()
end

-- The map's answers stand in one row as tall as the pane, under the quest list's own two. Each picture is drawn for the quest list picked, once.
local function mapPane(f, topic)
    local quests, wide = Answers.Topic("quests"), (PANE.w - 3 * PANE.g) / 4
    B.Text(f, quests.label, 0, 14, { size = 19, face = "title" })
    f.sizes = {}
    for i, option in ipairs(quests.options) do
        f.sizes[option.id] = B.Button(f, 104 + (i - 1) * 124, -2, 116, option.label, false, function() pick(quests, option) end, 31)
    end
    local ready = Daylight.Minimap.SampleAvailable()
    B.Text(f, ready and "Goes with any of these." or "The map and meter show once Daylight UI's info panel is on.", 366, 14,
        { size = 17, color = ready and P.muted or C.gold })
    for i, option in ipairs(topic.options) do
        f.tiles[option.id] = B.Tile(f, (i - 1) * (wide + PANE.g), 48, wide, PANE.h - 48, "pick",
            { name = option.label, desc = option.desc, click = function() pick(topic, option) end })
    end
    function f.Draw()
        local now = Answers.Style("quests") or "roomy"
        for id, b in pairs(f.sizes) do b.Main(Answers.Style("quests") == id) end
        for _, option in ipairs(topic.options) do
            local tile = f.tiles[option.id]
            tile.drawn = tile.drawn or {}
            if not tile.drawn[now] then
                local first = next(tile.drawn) == nil
                local pen = picture(tile.picture, "column", { option = option.id, tight = now == "compact" })
                tile.drawn[now] = pen
                if not first then pen.frame:Hide() end
            end
            for id, pen in pairs(tile.drawn) do Passage.Frame(pen.frame, id == now) end
        end
    end
end

-- Three answers or fewer stand as tall as the pane, under a line that says what is missing when something is.
local function tilesPane(f, topic)
    local n, top = #topic.options, 0
    if topic.id == "buttons" and not Daylight.ActionBars.SampleAvailable() then
        top = 34
        B.Text(f, "Your buttons wear these once Daylight UI's action bars are on.", 0, 12, { size = 17, color = C.gold })
    end
    local across, down = n == 4 and 2 or 3, n > 3 and 2 or 1
    local tw, th = (PANE.w - (across - 1) * PANE.g) / across, (PANE.h - top - (down - 1) * PANE.g) / down
    local name = topic.id == "face" and "frames" or topic.id
    for i, option in ipairs(topic.options) do
        local tile = B.Tile(f, ((i - 1) % across) * (tw + PANE.g), top + math.floor((i - 1) / across) * (th + PANE.g), tw, th, "pick",
            { name = option.label, desc = option.desc, click = function() pick(topic, option) end })
        picture(tile.picture, name, { option = option.id })
        f.tiles[option.id] = tile
    end
    if topic.id ~= "face" then return end
    local x, y = 2 * (tw + PANE.g) + 4, th + PANE.g
    B.Text(f, "Want more?", x, y + 26, { size = 21, face = "title", color = C.gold })
    B.Text(f, "Size, side, tint and every other setting wait in /puui.", x, y + 48, { size = 17, w = tw - 10 })
end

-- What a topic's row says: its pick, with that of the topic that goes with it when it is another than the preset's.
local function says(topic)
    local id = Answers.Style(topic.id)
    local text = id and Answers.Option(topic.id, id).label or "Your own"
    for _, t in ipairs(Answers.STYLE) do
        if t.with == topic.id and Answers.Changed(t.id) then
            local other = Answers.Style(t.id)
            text = text .. (other and ", " .. Answers.Option(t.id, other).label:lower() .. " quests" or "")
        end
    end
    return text
end

local function changed(topic)
    for _, t in ipairs(Answers.STYLE) do
        if (t == topic or t.with == topic.id) and Answers.Changed(t.id) then return true end
    end
    return false
end

-- A topic's row, the row-th. It opens once Next has come to it, and rests while its module is off. A check says that something was picked
-- there, or that Next went past it.
local function topicRow(f, topic, row)
    local b = B.Frame(f, 13, 59 + (row - 1) * ROW, LIST - 6, ROW - 12, "Button")
    local function solid(sub, out)
        local t = Render.Solid(b, "BACKGROUND", sub)
        B.At(t, b, -out, -out, LIST - 6 + 2 * out, ROW - 12 + 2 * out)
        return t
    end
    local rim, fill = solid(-2, 3), solid(-1, 0)
    local name = B.Text(b, topic.label, 14, 17, { size = 19, face = "title" })
    local word = B.Text(b, "", 14, 39, { size = 15 })
    local mark = B.Check(b, LIST - 32, 9, 16, Style.GOOD)
    b.mark = mark
    local key, open, done = {}, {}, {}
    local function paint()
        local on, lit, free = Passage.Lit(key), Passage.Lit(b), Passage.Lit(open)
        mark.Alpha(Passage.Lit(done))
        mark.Color(Style.Mix(Style.GOOD, Style.Letters(Style.Accent()), on))
        local letters, quiet = Style.Letters(Style.Accent()), changed(topic) and C.gold or P.muted
        Render.Paint(rim, C.ink, on)
        Render.Paint(fill, Style.Mix(Style.Mix(P.field, Style.Mix(P.raised, P.plate, lit), free), Style.Accent(), on), 1)
        Render.TextColor(name, Style.Mix(Style.Mix(P.muted, C.text, free), letters, on))
        Render.TextColor(word, Style.Mix(Style.Mix(P.muted, quiet, free), letters, on))
    end
    function b.Draw()
        local rests = Answers.Rests(topic)
        b.free = not rests and row <= f.reached
        word:SetText(rests or says(topic))
        Passage.Light(open, b.free, paint, b.told == nil)
        Passage.Light(key, f.topic == topic, paint, b.told == nil)
        Passage.Light(done, b.free and (f.picked[topic.id] == true or row < f.reached), paint, b.told == nil)
        b.told = true
        paint()
    end
    b:SetScript("OnEnter", function() Passage.Light(b, true, paint) end)
    b:SetScript("OnLeave", function() Passage.Light(b, false, paint) end)
    b:SetScript("OnClick", function()
        if not b.free then return end
        f.topic = topic
        Setup.Refresh()
    end)
    return b
end

-- The topic next to topic at in direction dir (1 or -1) that does not rest, or nil. at nil: the first one, or the last.
local function topicBeside(at, dir)
    local list = topics()
    local i = dir > 0 and 0 or #list + 1
    for n, t in ipairs(list) do if t == at then i = n end end
    repeat i = i + dir until not list[i] or not Answers.Rests(list[i])
    return list[i]
end

PAGES.style = {
    label = "Style", asks = "What style?",
    build = function(f)
        B.Panel(f, rect(0, 0, W, H), P.side)
        B.Title(f, "Make it yours", "Change what you like, or go on with these.")
        f.rows, f.panes, f.picked, f.reached = {}, {}, {}, 0
        for i, topic in ipairs(topics()) do f.rows[i] = topicRow(f, topic, i) end
        B.Button(f, 18, H - 50, LIST - 20, "Back to the preset", false, function()
            Answers.Preset()
            Setup.Refresh()
        end)
        f.none = B.Frame(f, PANE.x, PANE.y, PANE.w, 40)
        B.Text(f.none, "Nothing here to style. None of these modules is picked.", 0, 20)
        f.none:Hide()
    end,
    refresh = function(f)
        if f.topic and Answers.Rests(f.topic) then f.topic = nil end
        f.topic = f.topic or topicBeside(nil, 1)
        for i, topic in ipairs(topics()) do if f.topic == topic then f.reached = math.max(f.reached, i) end end
        for _, row in ipairs(f.rows) do row.Draw() end
        Passage.Frame(f.none, f.topic == nil)
        local topic = f.topic
        if topic and not f.panes[topic.id] then
            local pane = B.Frame(f, PANE.x, PANE.y, PANE.w, PANE.h)
            pane.tiles = {}
            f.panes[topic.id] = pane
            if topic.id == "map" then mapPane(pane, topic) else tilesPane(pane, topic) end
            pane:Hide()
        end
        for id, pane in pairs(f.panes) do
            local on = topic ~= nil and id == topic.id
            if on then
                for option, tile in pairs(pane.tiles) do tile.Set(Answers.Style(id) == option) end
                if pane.Draw then pane.Draw() end
            end
            Passage.Frame(pane, on)
        end
    end,
    -- Next and Back go through the topics before they leave the page. Coming from Places, the last topic is first.
    more = function(f) return topicBeside(f.topic, 1) ~= nil end,
    turn = function(f, dir)
        local to = topicBeside(f.topic, dir)
        f.topic = to or f.topic
        return to ~= nil
    end,
    enter = function(f, dir) f.topic = topicBeside(nil, dir) end,
    foot = questions(true),
}

-- == Places ==

-- Where a thing is: PenUltimate UI's own mover once it was moved, else the Daylight UI one its frame takes the place of.
local function mySpot(key, mine)
    local x, y
    if mine then x, y = Daylight.Mover.Saved(mine) end
    if not x then x, y = Daylight.Mover.Position(key) end
    if not x then x, y = Daylight.Mover.Default(key) end
    return x, y
end
local function packSpot(key, mine)
    local x, y
    if mine then x, y = Daylight.PackSpot(mine) end
    if not x then x, y = Daylight.PackSpot(key) end
    if not x then x, y = Daylight.Mover.Default(key) end
    return x, y
end

PAGES.places = {
    label = "Places", asks = "Where do they sit?",
    build = function(f)
        B.Panel(f, rect(0, 0, W, H), P.side)
        B.Title(f, "Pick your places", "Where should everything sit?")
        local g = 18
        local cw = (W - 3 * g) / 2
        local ih, high = cw * 9 / 16, H - 64 - g - 94
        local _, _, wide, tall = Daylight.PackSpot("")
        f.cards = {}
        for i, c in ipairs({
            { "mine", "Where I have them", "Your frames stay put. Only the look changes.", "No reload.", mySpot, UIParent:GetWidth(), UIParent:GetHeight() },
            { "ours", "PenUltimate UI's layout", "Your frames together in the middle, low and close to the fight.",
                "Saved as a new profile, so yours stays. Needs one reload.", packSpot, wide, tall } }) do
            local function choose()
                Answers.SetPlaces(c[1])
                Setup.Refresh()
            end
            local card = B.Card(f, g + (i - 1) * (cw + g), 64, cw, high, choose)
            for _, part in ipairs({ { Style.SETUP.tile, 0, ih }, { P.raised, ih + 3, high - ih - 3 } }) do
                local t = Render.Solid(card, "BACKGROUND", -2)
                B.At(t, card, 0, part[2], cw, part[3])
                Render.Paint(t, part[1], 1)
            end
            local screen = B.Frame(card, 0, 0, cw, ih)
            Pictures.Places(screen, screen.w, screen.h, c[5], c[6], c[7])
            B.Text(card, c[2], 18, ih + 33, { size = 25, face = "title" })
            B.Text(card, c[3], 18, ih + 68)
            B.Text(card, c[4], 18, ih + 96, { size = 17, color = P.muted })
            local b = B.Button(card, cw - 142, ih + 16, 124, "Pick", false, choose)
            f.cards[i] = function()
                local on = Answers.Places() == c[1]
                b.Say(on and "Picked" or "Pick")
                b.Main(on)
                card.Set(on)
            end
        end
        B.Plate(f, g + 4, H - 66, 96, 29, "/puui unlock", { color = C.paper, ink = C.ink })
        B.Text(f, "moves any frame later, whichever you pick.", g + 114, H - 51.5)
    end,
    refresh = function(f) for _, draw in ipairs(f.cards) do draw() end end,
    foot = questions(false),
}

-- == The last page ==

PAGES.done = {
    build = function(f)
        local e = W * 0.45
        B.Splash(f, 0, 0, e + LEAN, H, LEAN, 0.235 * W / (e + LEAN), 0.5)
        local pop, px = B.Frame(f, 0, 0, 2, 2), Geometry.Px(f, 1)
        local x, y = B.Px(W * 0.235) * px, B.Px(H / 2) * px
        pop:ClearAllPoints()
        pop:SetPoint("CENTER", f, "TOPLEFT", x, -y)
        f.pop = Pow.New(pop)

        B.Panel(f, beside(e, 0, H), P.raised)
        local x = edge(e, 0) + 16
        B.Text(f, "Your setup", x + 4, 35, { size = 26, face = "title", color = C.gold })
        f.lines = {}
        for i = 1, 4 do
            local y, l = 70 + (i - 1) * 52, x - 4 - (i - 1) * 4
            if i % 2 == 1 then
                local t = Render.Solid(f, "ARTWORK", 0)
                B.At(t, f, l, y, W - 26 - l, 46)
                Render.Paint(t, P.side, 1)
            end
            f.lines[i] = { B.Text(f, "", l + 14, y + 23, { color = P.muted }), B.Text(f, "", W - 40, y + 23, { to = "RIGHT" }) }
        end
        local z = 312
        B.Text(f, "Later on", x - 14, z, { size = 22, face = "title" })
        for i, l in ipairs({ { "/puui", "every setting" }, { "/puui setup", "this setup again" }, { "/puui unlock", "move your frames" } }) do
            local lx, y = x - 14 - i * 3, z + 28 + (i - 1) * 46
            B.Plate(f, lx, y, 112, 32, l[1], { color = C.paper, ink = C.ink, size = 18 })
            B.Text(f, l[2], lx + 128, y + 16)
        end
    end,
    refresh = function(f)
        for i, l in ipairs(Answers.Summary()) do
            f.lines[i][1]:SetText(l[1])
            f.lines[i][2]:SetText(l[2])
        end
    end,
    shown = function(f)
        Pow.Show(f.pop, { words = "All Set!", z = B.Px(76), text = C.white, fill = C.gold, wide = true, beats = 4 })
    end,
    foot = function(f)
        B.Button(f, 14, 12, 150, "Undo it all", false, function() Setup.Undo() end)
        B.Text(f, "Puts back what you had.", 182, 28.5, { size = 17, color = P.muted })
        B.Button(f, B.W - 320, 12, 152, "Open settings", false, function()
            Setup.Close()
            ns.Workspace.Open()
        end)
        B.Button(f, B.W - 156, 12, 134, "Play", true, function() Setup.Close() end)
    end,
}

-- == The window ==

-- A step's place in the row, or nil.
function Setup.Step(id)
    for i, step in ipairs(win.steps) do if step == id then return i end end
end

-- The row of steps in the head: the one shown in the class's color, those behind it with a check. One Next has not come to yet is dim and
-- takes no click.
local STEP = 116
local function steps(head)
    local out = {}
    local x = B.W - 62 - #win.steps * (STEP + 8)
    for i, id in ipairs(win.steps) do
        local b = B.Plate(head, x + (i - 1) * (STEP + 8), 16, STEP, 29, PAGES[id].label, { color = P.plate, kind = "Button" })
        local mark, key, open, done = B.Check(b, 11, 7, 14, Style.GOOD), {}, {}, {}
        b.mark = mark
        local function paint()
            local on, free = Passage.Lit(key), Passage.Lit(open)
            mark.Alpha(Passage.Lit(done))
            b.Tint(Style.Mix(Style.Mix(P.field, Style.Mix(P.plate, P.muted, 0.3 * Passage.Lit(b)), free), Style.Accent(), on),
                Style.Mix(Style.Mix(P.muted, C.text, free), Style.Letters(Style.Accent()), on))
        end
        b:SetScript("OnClick", function() if i <= win.reached then Setup.Go(id) end end)
        b:SetScript("OnEnter", function() Passage.Light(b, i <= win.reached, paint) end)
        b:SetScript("OnLeave", function() Passage.Light(b, false, paint) end)
        paint()
        out[i] = function(at)
            Passage.Light(open, i <= win.reached, paint)
            Passage.Light(key, at == i, paint)
            Passage.Light(done, at > i, paint)
            b.Shift(at > i and 7 or 0)
        end
    end
    return out
end

local function build(plan)
    local s = B.Measure()
    local f = CreateFrame("Frame", "PenUltimateUISetup", UIParent)
    f:Hide()
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f.w, f.h = B.Px(B.W), B.Px(B.H)
    f:SetSize(Geometry.Px(f, f.w), Geometry.Px(f, f.h))
    win = { frame = f, s = s, unit = Geometry.Px(f, 1), pages = {}, feet = {}, steps = plan.steps, reached = 0, cover = plan.cover }
    Sheet.BoxPaint(Sheet.Box(f), f.w, f.h, s)
    Sheet.PagePaint(Sheet.Page(f), f.w, f.h, s)

    -- The head and the foot lie over the paper, so a page slides under neither.

    win.paper = B.Frame(f, P.edge, P.head, B.W - 2 * P.edge, B.H - P.head - P.foot)
    win.paper:SetClipsChildren(true)
    local head = CreateFrame("Frame", nil, f)
    head:SetAllPoints(f)
    head:SetFrameLevel(f:GetFrameLevel() + 2)
    Sheet.HeadPaint(Sheet.Head(head, 80), f.w, f.h, s)
    Sheet.FootPaint(Sheet.Foot(head), f.w, f.h, s)
    local grip = B.Frame(f, 0, 0, B.W, P.head)
    grip:SetFrameLevel(head:GetFrameLevel() + 1)
    grip:EnableMouse(true)
    grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnDragStart", function() f:StartMoving() end)
    grip:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    win.row = CreateFrame("Frame", nil, grip)
    win.row:SetAllPoints(grip)
    win.row:Hide()
    win.marks = steps(win.row)
    local close = ns.Controls.Close(grip, { run = function() Setup.Close() end })
    close:Layout(f, B.Px(P.head), B.Px(P.edge), s)
    win.esc = Daylight.EscapeFor(function() Setup.Close() end)
    win.slide = CreateFrame("Frame", nil, f)
    win.slide:Hide()
end

local function place(page, x) B.At(page, win.paper, x, X, W, H) end

local function page(id)
    local f = win.pages[id]
    if f then return f end
    f = B.Frame(win.paper, X, X, W, H)
    f:Hide()
    win.pages[id] = f
    PAGES[id].build(f)
    local foot = B.Frame(win.frame, P.edge, B.H - P.foot, B.W - 2 * P.edge, P.foot)
    foot:SetFrameLevel(win.frame:GetFrameLevel() + 4)
    foot:Hide()
    PAGES[id].foot(foot, id)
    win.feet[id] = foot
    return f
end

-- Slides page to in from the right (dir 1) or the left (-1) as page from goes out on the other side.
local function slide(from, to, dir, done)
    local far, t = B.W, 0
    local function rest()
        win.slide:Hide()
        win.slide:SetScript("OnUpdate", nil)
        win.rest = nil
        if from then from:Hide() end
        place(to, X)
        done()
    end
    to:Show()
    if not (from and Passage.Moves()) then return rest() end
    win.rest = rest
    place(to, X + dir * far)
    win.slide:SetScript("OnUpdate", function(_, dt)
        t = t + dt
        local k = math.min(1, t / (1.4 * Passage.Seconds()))
        if k >= 1 then return rest() end
        local gone = (1 - (1 - k) ^ 3) * far * dir
        place(from, X - gone)
        place(to, X + dir * far - gone)
    end)
    win.slide:Show()
end

-- What an answer changed, on the page shown.
function Setup.Refresh()
    if not (win and win.page) then return end
    local f = win.pages[win.page]
    PAGES[win.page].refresh(f)
    local foot = win.feet[win.page]
    if foot.Draw then foot.Draw() end
end

local ORDER = { cover = 0, done = 9 }
local function rank(id) return ORDER[id] or Setup.Step(id) end

-- Goes to a page. dir: Next (1) or Back (-1) brought the player there.
function Setup.Go(id, dir)
    if win.page == id then return end
    if win.rest then win.rest() end
    local was = win.page
    local to = page(id)
    win.page = id
    local step = Setup.Step(id)
    win.reached = math.max(win.reached, step or 0)
    if dir and PAGES[id].enter then PAGES[id].enter(to, dir) end
    Setup.Refresh()
    if was then Passage.Frame(win.feet[was], false) end
    Passage.Frame(win.feet[id], true)
    Passage.Frame(win.row, step ~= nil)
    for _, mark in ipairs(win.marks) do mark(step or 0) end
    slide(was and win.pages[was], to, was and rank(was) > rank(id) and -1 or 1, function() if PAGES[id].shown then PAGES[id].shown(to) end end)
end

-- Next (dir 1) or Back (-1): through what the page has of its own first, then to the page beside it. Next past the last one finishes.
function Setup.Turn(dir)
    local at, f = PAGES[win.page], win.pages[win.page]
    if at.turn and at.turn(f, dir) then return Setup.Refresh() end
    local to = stepBeside(win.page, dir)
    if to then Setup.Go(to, dir) elseif dir > 0 then Setup.Finish() end
end

local function show(on)
    Passage.Frame(win.frame, on)
    Daylight.EscapeShown(win.esc, on)
end

function Setup.IsOpen() return win ~= nil and Passage.Shown(win.frame) end
function Setup.Window() return win end

-- A new window at page id, in the colors as they are now.
local function present(plan, id)
    if win then
        win.frame:Hide()
        if win.rest then win.rest() end
        win.frame:SetParent(nil)
    end
    build(plan)
    win.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    win.frame:Show()
    win.frame:Raise()
    Passage.In(win.frame)
    Daylight.EscapeShown(win.esc, true)
    Setup.Go(id)
end

-- Opens the setup at the page the profile is at: the cover, the first question after Daylight UI's own guide, or the last page once the
-- reload onto PenUltimate UI's places is behind. A fight puts it off.
function Setup.Open()
    if Daylight.StoodDown() or Setup.IsOpen() or strip and Passage.Shown(strip.frame) then return end
    if InCombatLockdown() then
        aside = aside or "login"
        return Setup.Chip()
    end
    ns.Workspace.Close()
    ns.Warm.Finish()
    local state = Answers.State()
    Answers.Begin()
    local plan = { cover = state ~= "pack", steps = { "colors", "modules", "style" } }
    if Answers.CanMove() then plan.steps[4] = "places" end
    present(plan, state == "arrived" and "done" or state == "pack" and "colors" or "cover")
    if state == "arrived" then Answers.Arrived() end
end

-- Closes it. Before Finish that is "not now": the screen stays as it was, and the setup does not come by itself again.
function Setup.Close()
    if not Setup.IsOpen() then return end
    local finished = win.page == "done"
    show(false)
    if finished then return end
    Answers.Leave()
    ns.Say("Nothing has changed. Type `/puui setup` to come back.")
end

-- Saves the answers. PenUltimate UI's own places come with the reload Daylight UI asks for, and the last page after it.
function Setup.Finish()
    if InCombatLockdown() then return end
    local was = ns.Palette.Chosen()
    if Answers.Finish() then return show(false) end
    if ns.Palette.Chosen() == was then return Setup.Go("done") end
    Daylight.EscapeShown(win.esc, false)
    present({ cover = win.cover, steps = win.steps }, "done")
end

function Setup.Undo()
    if InCombatLockdown() then return end
    show(false)
    Answers.Undo()
end

-- == On the real screen ==

local TAB = { now = { 240, 150, "Now" }, ours = { 398, 190, "With PenUltimate UI" } }
local BAR = { w = 1010, h = 70 }

local function buildStrip()
    local s = win.s
    local f = CreateFrame("Frame", "PenUltimateUISetupStrip", UIParent)
    f:Hide()
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f.w, f.h = B.Px(BAR.w), B.Px(BAR.h)
    f:SetSize(Geometry.Px(f, f.w), Geometry.Px(f, f.h))
    f:SetPoint("TOP", UIParent, "TOP", 0, -Geometry.Px(f, B.Px(16)))
    strip = { frame = f, tabs = {} }
    Sheet.BoxPaint(Sheet.Box(f), f.w, f.h, s)
    local e = P.edge
    B.Panel(f, { { e, e }, { 214, e }, { 192, BAR.h - e }, { e, BAR.h - e } }, P.logo.fill)
    local art = CreateFrame("Frame", nil, f)
    art:SetAllPoints(f)
    local logo = Render.Logo(art)
    Render.SizeLogo(logo, art, B.Px(60))
    logo:SetPoint("LEFT", f, "LEFT", Geometry.Px(f, B.Px(43)), 0)
    for id, t in pairs(TAB) do
        local b, key = B.Plate(f, t[1], 16, t[2], 38, t[3], { color = P.plate, size = 21, kind = "Button" }), {}
        local function paint()
            local on = Passage.Lit(key)
            b.Tint(Style.Mix(Style.Mix(P.plate, P.muted, 0.3 * Passage.Lit(b)), Style.Accent(), on), Style.Mix(C.text, Style.Letters(Style.Accent()), on))
        end
        b:SetScript("OnClick", function() Setup.Look(id == "ours") end)
        b:SetScript("OnEnter", function() Passage.Light(b, true, paint) end)
        b:SetScript("OnLeave", function() Passage.Light(b, false, paint) end)
        paint()
        strip.tabs[id] = function(on) Passage.Light(key, on, paint) end
    end
    B.Text(f, "Click to switch", 606, 35, { color = P.muted })
    B.Button(f, BAR.w - 196, 17, 176, "Back to setup", true, function() Setup.Back() end, 36)
    strip.esc = Daylight.EscapeFor(function() Setup.Back() end)
end

-- The real screen as it is now, or with the picks.
function Setup.Look(ours)
    if InCombatLockdown() then return end
    Answers.Show(ours)
    strip.tabs.now(not ours)
    strip.tabs.ours(ours)
end

local function showStrip(on)
    Passage.Frame(strip.frame, on)
    Daylight.EscapeShown(strip.esc, on)
end

function Setup.See()
    if InCombatLockdown() then return end
    if not strip then buildStrip() end
    show(false)
    showStrip(true)
    Setup.Look(true)
end

function Setup.Back()
    if InCombatLockdown() or not (strip and Passage.Shown(strip.frame)) then return end
    showStrip(false)
    Setup.Look(false)
    show(true)
    Setup.Refresh()
end

-- == A fight ==

local CHIP = "Setup comes back after the fight"

function Setup.Chip()
    if not chip then
        B.Measure()
        local size = B.Text(UIParent, CHIP, 0, 0, { size = 21, face = "title" })
        local w = B.Wide(size) + 60
        size:Hide()
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetFrameStrata("HIGH")
        f:Hide()
        f:SetSize(Geometry.Px(f, B.Px(w)), Geometry.Px(f, B.Px(44)))
        f:SetPoint("TOP", UIParent, "TOP", 0, -Geometry.Px(f, B.Px(24)))
        B.Plate(f, 0, 0, w, 44, CHIP, { color = P.raised, size = 21 })
        chip = f
    end
    Passage.Frame(chip, true)
end

local fight = CreateFrame("Frame")
fight:RegisterEvent("PLAYER_REGEN_DISABLED")
fight:RegisterEvent("PLAYER_REGEN_ENABLED")
fight:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        if Setup.IsOpen() then
            aside = "window"
            show(false)
        elseif strip and Passage.Shown(strip.frame) then
            aside = "strip"
            showStrip(false)
        else
            return
        end
        return Setup.Chip()
    end
    local was = aside
    if not was then return end
    aside = nil
    Passage.Frame(chip, false)
    if was == "window" then show(true) elseif was == "strip" then showStrip(true) else Setup.Open() end
end)

-- == By itself ==

-- After a login that is new to PenUltimate UI, once Daylight UI's own guide is closed.
local function due()
    local state = Answers.State()
    if not state or state == "done" or Setup.IsOpen() or Daylight.StoodDown() then return end
    if Daylight.GuideOpen() then return C_Timer.After(LOGIN_DELAY, due) end
    Setup.Open()
end

function Setup.Start()
    local state = Answers.State()
    if state and state ~= "done" then C_Timer.After(LOGIN_DELAY, due) end
end
