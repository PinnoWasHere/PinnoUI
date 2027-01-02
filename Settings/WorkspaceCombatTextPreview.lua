-- The combat text page's Settings Preview: your hits beside a training dummy's nameplate, and what you take around your own character. The live
-- code (CombatText.lua) writes made-up numbers over and over on frames of its own. The live text is not touched. It plays only while it shows,
-- and a changed setting redraws what is up at once.
--
-- Each stream has a lane as wide as its numbers get, and the picture is as large as the lanes need. So no number covers another or is cut off
-- at any size, and the window shows the whole of it smaller.
--
-- Every tab has the same dummy and character: with PenUltimate UI's numbers, with the messages Daylight UI still says, or with the game's own numbers.
-- While the pointer is over a card of the page, the place its settings change has a line round it.

local _, ns = ...
if not ns.ready then return end

local Geometry, WPv, Text, Render, Messages, Style = ns.Geometry, ns.WorkspacePreview, ns.CombatText, ns.Render, ns.ShortMessages, ns.Style
local Media, Passage, Daylight, Shell = ns.Media, ns.Passage, ns.Daylight, ns.Shell
local S = Style.COMBAT_TEXT

local CP = {}
ns.WorkspaceCombatTextPreview = CP

-- Px at the drawn size: out from your character to the middle of a stream beside it at 100%, before it bows, figure your character's height and
-- body the half of its width that numbers keep off, dummy the training dummy's height, note a short message's room, gap the least room.
local AT = { out = 40, figure = 150, body = 74, dummy = 130, note = 44, gap = 8 }

CP.HIGH = 360                       -- the height the preview asks the window for, px at scale 1

-- The training dummies' creature ids, Forever's first, then retail's, then those both games have. The first one the game has a model of within
-- TRY s stands there.
local DUMMIES, TRY = { 218019, 153285, 4952, 2673 }, 1.5

local LINE = 4                      -- the line round a place, px at the drawn size

-- The short messages, one after the other over your head: { how, words }, size px high, gap s apart.
local NOTES = { size = 27, gap = 0.3, { "note", "Overpower" }, { "warn", "Low Health" } }

-- The messages come every s seconds, letters long at most. A warning stays up for as long as it holds, so it has a turn of its own, low s long.
local SAID = { every = 0.7, letters = 16, low = 2.2 }

local WHITE = Style.COMIC.white
local HITS = { WOUND = true, HEAL = true }
local POW = Style.POW

-- == What the pointer is on ==

-- A card's title -> the places its settings change.
local MARKS = {}
function CP.Marks(title, ...) MARKS[title] = { ... } end

-- The places of the card under the pointer, or nil.
local function pointed()
    local win = ns.Workspace.Window()
    if not (win and win.page and win.scroll:IsMouseOver()) then return nil end
    for _, row in ipairs(win.page.rows) do
        local c = row.section
        if c and c.frame:IsVisible() and c.frame:IsMouseOver() then return MARKS[c.heading:GetText() or ""] end
    end
end

-- == The models ==

-- A model under the numbers, unseen until the game has loaded it. ask(model) names whose it is. standIn: what shows until then.
local function newModel(parent, ask, standIn)
    local m = CreateFrame("PlayerModel", nil, parent)
    m:EnableMouse(false)
    m:SetAlpha(0)
    m:SetScript("OnModelLoaded", function()
        if m.loaded then return end
        m.loaded = true
        Daylight.Fade(m, 1, "NORMAL")
        if standIn then Daylight.Fade(standIn, 0, "NORMAL") end
    end)

    -- The game drops a hidden frame's model.

    m:SetScript("OnShow", ask)
    ask(m)
    return m
end

local function askYou(m) m:SetUnit("player") end

-- Another dummy's turn once the game had TRY s for this one.
local function askDummy(m)
    m.turn = m.turn or 1
    m:SetCreature(DUMMIES[m.turn])
end
local function await(m, dt)
    if m.loaded or not DUMMIES[m.turn + 1] then return end
    m.waited = (m.waited or 0) + dt
    if m.waited < TRY then return end
    m.turn, m.waited = m.turn + 1, 0
    askDummy(m)
end

-- == A preview ==

-- One on frame parent. what: "numbers", "messages" or "game". at(fn, ...) runs fn at the scale the preview is laid out at.
local Preview = {}
Preview.__index = Preview

function CP.New(parent, what, at)
    local p = setmetatable({ what = what or "numbers", at = at, now = 0, streams = {}, notes = {}, says = {}, spots = {}, areas = {}, rings = {} }, Preview)

    -- The plate and the figure stand under the numbers.

    local host = CreateFrame("Frame", nil, parent)
    host:SetPoint("TOPLEFT", parent, "TOPLEFT")
    p.host, p.ground = host, CreateFrame("Frame", nil, host)
    p.ground:SetAllPoints()
    p.enemy = CreateFrame("Frame", nil, p.ground)
    p.enemy:SetSize(1, 1)
    p.drawPlate, p.plate = ns.WorkspacePlatePreview.One(p.enemy, "dummy")
    p.you = CreateFrame("Frame", nil, p.ground)
    p.you:SetSize(1, 1)
    p.figure = Render.Figure(p.ground, p.you)
    p.body = newModel(p.ground, askYou, p.figure.frame)
    p.dummy = newModel(p.enemy, askDummy)
    local over = CreateFrame("Frame", nil, host)
    over:SetAllPoints()
    over:SetFrameLevel(host:GetFrameLevel() + 40)
    p.over = over
    if p.what == "numbers" then
        p.view = Text.New(over)
        for _, id in ipairs({ "hit", "hurt", "heal" }) do
            local f = CreateFrame("Frame", nil, over)
            f:SetSize(1, 1)
            p.streams[id] = id == "hit" and p.view:Hits(f, false) or p.view:Stream(id, f)
        end
        p.streams.foe = p.view:Hits(p.plate or p.enemy, p.plate ~= nil)
    elseif p.what == "messages" then
        p.sample = Daylight.CombatText.NewSample(over)
    else
        p.game, p.layGame = Daylight.CombatText.NewGameSample(over)
    end

    -- A message grows and shrinks about its spot, whose own scale stays.

    for i in ipairs(p.what ~= "game" and NOTES or {}) do
        local f = CreateFrame("Frame", nil, over)
        p.spots[i] = CreateFrame("Frame", nil, over)
        p.spots[i]:SetSize(1, 1)
        f:SetSize(1, 1)
        f:SetPoint("CENTER", p.spots[i])
        p.says[i], p.notes[i] = f, Render.Text(f)
        p.notes[i]:SetPoint("CENTER")
    end
    p.clock = CreateFrame("Frame", nil, over)
    p.clock:SetScript("OnUpdate", function(_, dt) p:Play(dt) end)
    return p
end

-- Gives place id its box, px at the drawn size, or none. Its line is drawn again when its size or color changes.
function Preview:Area(id, l, b, r, t)
    local f = self.areas[id]
    if not f then
        if not l then return end
        f = CreateFrame("Frame", nil, self.over)
        local ring = CreateFrame("Frame", nil, f)
        ring:SetAllPoints()
        ring:SetAlpha(0)
        self.areas[id], self.rings[id] = f, { frame = ring, view = Render.NewView(ring, { id = "mark", on = ring }) }
    end
    Passage.Frame(f, l ~= nil)
    if not l then return end
    local k, px = Geometry.ScreenPx(1000) / 1000, Geometry.Px(self.host, 1)
    local x, y, w, h = math.floor(l * k), math.floor(b * k), math.floor((r - l) * k), math.floor((t - b) * k)
    f:ClearAllPoints()
    f:SetPoint("BOTTOMLEFT", self.host, "BOTTOMLEFT", x * px, y * px)
    f:SetSize(w * px, h * px)
    local ring, line, accent = self.rings[id], math.max(1, math.floor(LINE * k + 0.5)), Style.Accent()
    local art = table.concat({ w, h, line, px, Style.ToHex(accent) }, ":")
    if ring.art == art then return end
    ring.art = art
    Render.Execute(ring.view, Shell.Reveal("mark", w, h, line, accent))
end

-- Lights the lines round the places the pointer's card changes.
function Preview:Mark()
    local on = {}
    for _, id in ipairs(pointed() or {}) do on[id] = true end
    for id, r in pairs(self.rings) do
        local lit = on[id] == true
        if lit ~= (r.lit == true) then
            r.lit = lit
            Daylight.Fade(r.frame, lit and 1 or 0, "FAST")
        end
    end
end

-- Calls fn(stream, report, its age in s) for each report that came after from, up to now.
function Preview:Since(from, fn)
    local every = Text.EVERY
    for n = math.max(0, math.floor(from / every)), math.floor(self.now / every) do
        for _, e in ipairs(Text.SHOW) do
            local at, id = n * every + e[1], Text.Where(e)
            if id and at > from and at <= self.now then fn(self.streams[id], e, self.now - at) end
        end
    end
end

-- Shows the short message whose turn it is, as large as it is by now. The ready ability's is on its beating burst.
function Preview:Speak()
    local lasts = Text.EVERY / #NOTES
    local turn, t, stays = math.floor(self.now / lasts) % #NOTES + 1, self.now % lasts, lasts - NOTES.gap
    for i, f in ipairs(self.says) do
        local on, burst = i == turn and t < stays, i == 1 and Text.PowWords()
        Passage.Frame(f, on)
        if on and burst then
            f:SetScale(1)
            if self.spoken ~= turn then Messages.Burst(f, f, self.notes[i], self.letters, stays - t) end
        elseif on then
            f:SetScale(Passage.Moves() and Messages.Share(t, stays, 1) or 1)
        end
    end
    self.spoken = turn
end

-- The messages of Daylight UI's, one by one, and the warning once the others are gone.
function Preview:Tell(dt)
    self.left = self.left - dt
    local f = self.says[2]
    if self.turn == "low" then
        if self.left > 0 then return f:SetScale(Passage.Moves() and Messages.On() and Messages.Share(SAID.low - self.left, SAID.low, 1) or 1) end
        Passage.Frame(f, false)
        self.turn, self.left = nil, SAID.every
        return
    elseif self.turn == "clear" then
        if self.sample.Up("notes") > 0 then return end
        self.turn, self.left = "low", SAID.low
        return Passage.Frame(f, true)
    end
    if self.left > 0 then return end
    self.left = SAID.every
    if self.sample.Next() ~= false and Daylight.Setting("general", "sct.kinds.low.on") == true and Daylight.Setting("general", "sct.enabled") ~= false then
        self.turn = "clear"
    end
end

function Preview:Play(dt)
    self:Mark()
    await(self.dummy, dt)
    if self.what == "game" then return end
    if self.what == "messages" then return self.sample and self:Tell(dt) end
    local from = self.now
    self.now = from + dt
    self:Since(from, function(s, e) self.at(self.view.Play, self.view, s, e) end)
    self:Speak()
end

-- How high the lines of stream id around you stand over its foot at most, px at the drawn size.
local function stack(id)
    local look, size, every = Text.Look(), Text.Get("size"), Text.EVERY
    local _, _, down = Text.Tall(look, "hurt", true, true)
    local mine, most = {}, 0
    for _, e in ipairs(Text.SHOW) do
        if Text.Where(e) == id then
            local crit = e[5] == true
            mine[#mine + 1] = { at = e[1], high = (Text.Tall(look, HITS[e[3]] and "hurt" or "miss", crit, true)), lasts = Text.Get(crit and "critTime" or "time") }
        end
    end
    for i, line in ipairs(mine) do
        local high = 0

        -- The line and those before it that are still up as it comes.

        for back = 0, S.move.most - 1 do
            local j = i - back - 1
            local o = mine[j % #mine + 1]
            if line.at - o.at - math.floor(j / #mine) * every > o.lasts then break end
            high = high + o.high
        end
        most = math.max(most, high)
    end
    if most == 0 then return 0 end
    return math.max(most + down, S.arc.high + 2 * down) * size
end

-- What your hits take up beside a nameplate, half px from its middle to its side: how far they reach from that middle to the left, right, down
-- and up, px at the drawn size.
local function reach(half)
    local look, size, over, place = Text.Look(), Text.Get("size"), Text.Get("over"), S.places[Text.Get("beside")]
    local l, r, b, t = 0, 0, 0, 0
    local function take(x, y, left, right, high)
        l, r, b, t = math.min(l, x - left), math.max(r, x + right), math.min(b, y - high), math.max(t, y + high)
    end
    local function start(d) return (d.from == "LEFT" and -1 or d.from == "RIGHT" and 1 or 0) * (d.out + (d.from ~= "CENTER" and half or 0)) end
    local high, wide = Text.Tall(look, "hit") * size / 2, Text.Wide(look) * size
    for _, d in ipairs(place) do
        for share = 0, 1, 0.1 do
            local x, y = Text.Way(S.ways[d.way], share)
            take(start(d) + d.dir * x * size, d.up + over + y * size, d.dir < 0 and wide or 0, d.dir > 0 and wide or 0, high)
        end
    end
    local _, far, down = Text.Tall(look, "hit", true)
    take(start(place.spot), place.spot.up + over + math.max(0, down * size - down / Text.Get("critSize")), far * size, far * size, down * size)
    return -l + AT.gap, r + AT.gap, -b + AT.gap, t + AT.gap
end

-- Has the picture w by h, with your character's middle x from its left and the dummy's at plate, nil for none, its nameplate's middle up high. All
-- px at the drawn size.
-- Answers its size in px, and place(frame, x, y), which puts a frame's middle there.
function Preview:Ground(w, h, x, plate, up)
    local host, k = self.host, Geometry.ScreenPx(1000) / 1000
    local px = Geometry.Px(host, 1)
    local wide, high = math.ceil(w * k), math.ceil(h * k)
    host:SetSize(wide * px, high * px)
    local function place(f, atX, atY, point)
        f:ClearAllPoints()
        f:SetPoint(point or "CENTER", host, "BOTTOMLEFT", atX * k * px, atY * k * px)
    end
    if plate then place(self.enemy, plate, up) end
    if self.plate then
        self.plate:ClearAllPoints()
        self.plate:SetPoint("CENTER", self.enemy)
    end
    if plate then
        place(self.dummy, plate, 0, "BOTTOM")
        self.dummy:SetSize(AT.dummy * k * px, AT.dummy * k * px)
    end
    Passage.Frame(self.enemy, plate ~= nil)

    place(self.body, x, 0, "BOTTOM")
    self.body:SetSize(AT.figure * k * px, AT.figure * k * px)
    place(self.you, x, 0, "TOPLEFT")
    local tall = AT.figure * k
    local broad = tall * Style.EYES.figure.aspect
    Render.FigurePaint(self.figure, Media.FIGURES .. (WPv.OwnClass() or "SHAMAN") .. ".tga", broad, tall, { x = -broad / 2, y = 0, color = WHITE, alpha = 1 })
    return wide, high, place
end

-- Half the nameplate's width with its room, half its height, and how high its middle is over the dummy, px at the drawn size.
function Preview:Plate()
    local w, h
    if self.drawPlate then w, h = self.drawPlate() end
    local k = Geometry.ScreenPx(1000) / 1000
    return (w or 0) / k / 2 + AT.gap, (h or 0) / k / 2, AT.dummy + AT.gap + (h or 0) / k / 2
end

function Preview:LayNumbers()
    local k, px = Geometry.ScreenPx(1000) / 1000, Geometry.Px(self.host, 1)
    local size, streams = Text.Get("size"), self.streams
    local where, notes = Text.Where({ 0, "foe" }), Text.Get("notes")
    local plateHalf, plateHigh, over = self:Plate()
    local foe = where == "foe" or where == nil

    -- Your place: damage, you, healing, and a short message over them.

    local _, far = Text.Tall(Text.Look(), "hurt", true, true)
    far = math.max(far * size, Text.Wide(Text.Look()) * size / 2) + AT.gap
    local side = math.max(AT.body + AT.out * size, AT.body / 2 + far)
    local half, noted = side + S.arc.bow * size + far, AT.note
    local top = AT.figure
    for _, id in ipairs({ "hurt", "heal" }) do
        local tall = stack(id)
        if tall > 0 then top = math.max(top, AT.gap + tall) end
    end
    local broad = 0
    if notes and Text.PowWords() then
        local z = NOTES.size * S.pow.word
        broad = POW.box * (#NOTES[1][2] * 0.25 + POW.half) * z + AT.gap
        noted = 2 * POW.box * POW.high * z + AT.gap
    end

    -- Your hits: beside the nameplate at the left, or at a spot of their own over you.

    local l, r, b, t = 0, 0, 0, 0
    if where then l, r, b, t = reach(where == "foe" and plateHalf - AT.gap or S.places.half) end
    local plate, up, x = nil, nil, half
    if foe then
        l, r, b, t = math.max(l, plateHalf), math.max(r, plateHalf), math.max(b, plateHigh + AT.gap), math.max(t, plateHigh + AT.gap)
        plate, up = l, math.max(b, over)
        x = l + r + math.max(half, notes and broad or 0)
    else
        x = math.max(half, l, broad)
    end
    local w = x + math.max(half, notes and broad or 0, foe and 0 or r)
    local spot = top + b
    local h = foe and top or top + b + t
    local note = h + noted / 2
    if notes then h = h + noted end
    if foe then h = math.max(h, up + t) end
    local wide, tall, place = self:Ground(w, h, x, plate, up)
    self:Area("foe", foe and 0 or nil, 0, l + r - AT.gap / 2, foe and up + t or 0)
    self:Area("you", foe and l + r + AT.gap / 2 or 0, 0, w, top)

    local arc = S.arc.high * size
    place(streams.hit.bar, x, spot)
    for id, dir in pairs({ hurt = -1, heal = 1 }) do
        streams[id].frame:SetSize(px, px)
        place(streams[id].frame, x + dir * side, AT.gap + arc / 2)
    end
    for _, s in pairs(streams) do self.view:Clear(s) end

    -- What would be up now, as it is set now.

    local most = math.max(Text.Get("time"), Text.Get("critTime"))
    self.now = math.max(self.now, most)
    local age = most
    self:Since(self.now - most, function(s, e, ago)
        self.view:Step(age - ago)
        age = ago
        self.view:Play(s, e)
    end)
    self.view:Step(age)
    self.view:Landed()

    self.letters, self.spoken = NOTES.size * k * px, nil
    for i, d in ipairs(NOTES) do
        local fs = self.notes[i]
        place(self.spots[i], x, note)
        if i == 1 and not Text.PowWords() then Messages.NoBurst(fs) end
        fs:SetText(d[2])
        if i ~= 1 or not Text.PowWords() then
            Messages.Letters(fs, self.letters)
            Render.TextColor(fs, Messages.Color(d[1]))
        end
        Passage.Frame(fs, notes)
    end
    self:Speak()
    return wide, tall
end

-- A place of the messages has room for its longest one and the whole way it goes, all in units there.
function Preview:LayMessages()
    local k, px = Geometry.ScreenPx(1000) / 1000, Geometry.Px(self.host, 1)
    local CT, u = Daylight.CombatText, 1 / (k * px)
    local reach = {}
    for id in pairs(self.sample and self.sample.anchors or {}) do
        if CT.Says(id) then
            local l, r, d, t = CT.Reach(id, SAID.letters, SAID.every, Passage.Moves(), id == "notes" and Messages.On() and Text.PowWords() and
                { high = 2 * POW.box * POW.high * S.pow.word, side = POW.box * POW.half * S.pow.word, wide = POW.box * S.pow.word })
            reach[id] = { l = l * u + AT.gap, r = r * u + AT.gap, d = d * u + AT.gap, t = t * u + AT.gap }
        end
    end
    local over, beside, hits = reach.notes, reach.heals, reach.hits

    local half, high, up = self:Plate()
    local x = 2 * half + math.max(AT.body + (hits and hits.l + hits.r or 0), over and over.l or 0)
    local right = math.max(x + AT.body + (beside and beside.l + beside.r or 0), over and x + over.r or 0)
    local floor, head = AT.figure / 3, AT.figure + AT.gap
    local top = math.max(head + (over and over.d + over.t or 0), up + high + AT.gap)
    for _, at in ipairs({ beside or false, hits or false }) do
        if at then top = math.max(top, math.max(at.d, floor) + at.t) end
    end
    local w, h, place = self:Ground(right, top, x, half, up)

    -- One over you and one beside you share no room: the side's go up beside your head at most.

    for id, at in pairs(reach) do
        local ax = id == "notes" and x or id == "heals" and x + AT.body + at.l or x - AT.body - at.r
        local ay = id == "notes" and head + at.d or math.max(at.d, floor)
        place(self.sample.anchors[id], ax, ay)
        self:Area(id, ax - at.l, ay - at.d, ax + at.r, ay + at.t)
    end
    for _, id in ipairs({ "notes", "heals", "hits" }) do if not reach[id] then self:Area(id) end end

    -- What is up was drawn as it was set before.

    self.turn, self.left = nil, SAID.every
    local fs = self.notes[2]
    Passage.Frame(self.says[2], false)
    if over then
        place(self.spots[2], x, head + over.d)
        if Messages.On() then
            Messages.Letters(fs, (CT.Line("notes")))
            Render.TextColor(fs, Messages.Color("warn"))
        else
            CT.TheirLetters(fs, "notes")
            Render.TextColor(fs, Daylight.Setting("general", "sct.kinds.low.color") or Messages.Color("warn"))
        end
        fs:SetText(NOTES[2][2])
    end
    if self.sample then
        self.sample.Clear()
        self.sample.Next()
    end
    return w, h
end

function Preview:LayGame()
    local k, px = Geometry.ScreenPx(1000) / 1000, Geometry.Px(self.host, 1)
    local half, tall, middle = self:Plate()
    local side, up, foot = 0, 0, 0
    if self.game then side, up, foot = self.layGame() end
    local u = 1 / (k * px)
    local lane = math.max(half, side * u + AT.gap)
    local w, h, place = self:Ground(2 * lane + 2 * AT.body, math.max(AT.figure, middle + tall + up * u) + AT.gap, 2 * lane + AT.body, lane, middle)
    if self.game then place(self.game, lane, middle + tall - foot * u, "BOTTOM") end
    return w, h
end

-- Lays it out as the player has it set. Its size in px.
function Preview:Lay()
    if self.what == "messages" then return self:LayMessages() end
    if self.what == "game" then return self:LayGame() end
    return self:LayNumbers()
end

-- == One a kind of tab ==

local made = {}

-- What the numbers' preview is drawn with, or that of another what; nil before its first draw.
function CP.Shown(what) return made[what or "numbers"] end
function CP.View() return made.numbers and made.numbers.view end
function CP.Notes() return made.numbers.notes end

-- The preview's height in px at scale s, for the window (Workspace.lua, specimenHeight).
function CP.Px(s) return ns.Layout.Px(CP.HIGH, s) end

CP.Draw = {}
for _, what in ipairs({ "numbers", "messages", "game" }) do
    local stage = WPv.NewStage({}, true)            -- the text has no scale of its own
    local function lay()
        made[what] = made[what] or CP.New(stage.frame, what, stage.At)
        return made[what]:Lay()
    end
    CP.Draw[what] = function(frame) stage.Draw(frame, lay) end
end

-- Place id of what's preview, for a click on it (WorkspaceReveal.lua).
function CP.Part(what, id, to)
    return { to = to, at = function(add) add(made[what] and made[what].areas[id]) end }
end
