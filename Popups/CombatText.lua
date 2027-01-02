-- The combat text: your hits beside your target's nameplate, and what you take and are healed scrolling around your character, in one of three
-- looks (Study 090). A critical hit has a place of its own there, and stays until its time is over or the next one comes (Study 101).
--
-- The game reports each hit on a unit it shows (UNIT_COMBAT). It says what happened and whether it was critical. The amount is hidden from
-- addons, so it goes whole to the game's own number formatting and to the text, and nothing here measures a line that holds one. Tags hang on
-- the text's own edges instead, and bursts on a copy's (PowBurst.lua).
--
-- The report does not say who hit. So in a group or an instance the game's own numbers, which are only yours, show on enemies in place of
-- these (hand).
--
-- A view draws lines on any frame, so the settings' preview is the same code (WorkspaceCombatTextPreview.lua). Its one timer runs only while
-- a line is up. Lines and their parts are used again.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Media, Layout, Passage = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Media, ns.Layout, ns.Passage
local DC, S, ART, Pow = Daylight.CombatText, Style.COMBAT_TEXT, Media.COMIC.slam, ns.Pow
local M, SLAM, ARC = S.move, S.slam, S.arc

local Text = {}
ns.CombatText = Text

local DEFAULTS = Style.CombatTextDefaults()

-- A combattext setting, plain, or its default. One of a list that is no longer in it is the default too.
local LISTS = {}
for _, key in ipairs({ "looks", "foes", "beside", "crits", "words", "numbers" }) do
    local has = {}
    for _, one in ipairs(S[key]) do has[one[1]] = true end
    LISTS[key == "looks" and "look" or key] = has
end
local function get(key)
    local v = Style.BannerPlain(ns.Get("combattext." .. key), DEFAULTS[key])
    return LISTS[key] and not LISTS[key][v] and DEFAULTS[key] or v
end
Text.Get = get

-- What a critical hit is in look (Style.COMBAT_TEXT.own), nil for a slam. Where a burst's letters cannot write the language it has strokes.
function Text.Own(look)
    if get("crits") ~= "pow" then return nil end
    local own = S.drawn[look].own
    return own == "pow" and not Pow.Speaks() and "strokes" or own
end

-- Whether a ready ability's name is a beating burst.
function Text.PowWords() return get("words") == "pow" and Pow.Speaks() end

-- The look the numbers are drawn in.
function Text.Look() return get("look") end

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

local function span(t, from, to) return math.max(0, math.min(1, (t - from) / (to - from))) end
local function out(q) return 1 - (1 - q) * (1 - q) end

-- How much faster than drawn a line comes and goes, by Daylight UI's speed.
local function pace() return M.normal / Passage.Seconds() end

-- The font the player picked for Daylight UI's combat text, or the comic letters while they picked none. A beating burst has letters of its own.
function Text.Face()
    local pick = Daylight.Setting("general", "damage.sctFont")
    return type(pick) == "string" and pick ~= "auto" and pick or S.face
end

-- How wide a number whose words are hidden is taken to be, as a share of its height: more in a font that runs wider than the comic letters.
local fits, ruler = {}, nil
function Text.Fits()
    local face = Text.Face()
    if face == S.face then return S.fits end
    local file = Media.FontFile(face)
    if fits[file] then return fits[file] end
    ruler = ruler or Render.Text(CreateFrame("Frame", nil, UIParent))
    local wide = {}
    for i, one in ipairs({ file, Media.FontFile(S.face) }) do
        Render.FontFace(ruler, one, 40, "")
        ruler:SetText("1,234,567,890")
        wide[i] = ruler:GetStringWidth()
    end
    ruler:SetText("")
    if wide[1] <= 0 or wide[2] <= 0 then return S.fits end
    fits[file] = S.fits * math.max(1, wide[1] / wide[2])
    return fits[file]
end

-- == How a line looks ==

local function color(key) return get(key .. "Color") end

-- The key of the color a hit of school has, or nil for a plain one. school: the bits of the game's report.
local function schoolOf(school)
    if not get("schools") or secret(school) or type(school) ~= "number" then return nil end
    for _, one in ipairs(S.schools) do
        if _G.bit.band(school, one[1]) ~= 0 then return one[2] end
    end
end

local function face(line, kind, px, c)
    local look = S.drawn[line.look]
    local outline = (kind == "plain" or line.crit and look.heavy) and "" or look.outline
    Render.Font(line.text, Text.Face(), px, { outline = kind == "turned" and Render.TURNED or outline })
    Render.TextColor(line.text, c)
end

-- Hangs region r on the line's text, past px wide of each side and high px tall.
local function hang(line, r, past, high)
    local u = line.unit
    r:ClearAllPoints()
    r:SetPoint("LEFT", line.text, "LEFT", -past * u, 0)
    r:SetPoint("RIGHT", line.text, "RIGHT", past * u, 0)
    r:SetHeight(high * u)
    r:Show()
end

local LOOKS = {}
local INKS = { hit = "Hit", heal = "Heal", hurt = "Hurt", miss = "MissText" }

function LOOKS.ink(line)
    local c = color(line.crit and line.kind == "hit" and "Crit" or line.school or INKS[line.kind])
    face(line, "outlined", line.z, c)
end
LOOKS.basic = LOOKS.ink

-- A leaning paper tag behind the letters.
function LOOKS.tags(line)
    local kind, d, k = line.kind, S.drawn.tags, line.k
    local add = line.crit and d.critTag or d.tag
    local high = Geometry.Even(line.z + add[2] * k)
    local lean = high * S.lines.lean
    local paper = line.school or kind == "heal" and "Heal" or kind == "hurt" and "HurtTag" or kind == "miss" and "MissTag" or line.crit and "Crit" or "HitTag"
    face(line, "plain", line.z, color(kind == "hurt" and not line.school and "HurtText" or kind == "miss" and "MissText" or "Ink"))
    local card = line.card
    if not card then
        card = Render.Placard(line.frame, "ARTWORK", 0)
        line.card = card
    end
    local past = add[1] * k + lean / 2
    line.pad = past
    hang(line, card.box, past, high)

    -- Its corners hang on the box's near sides, so any width far over the lean lays them right.

    Render.PlacardPaint(card, 8 * high, high, lean, lean, { color = color(paper), alpha = 1 }, S.lines)
end

local function onBurst(line, text, fill)
    line.pow = line.pow or Pow.New(line.frame, line.back, line.text)
    Pow.Paint(line.pow, line.z * line.unit, color(text), color(fill))
end

-- A miss on a dark burst that keeps still.
local function missed(line)
    line.pad = Style.POW.half * Style.POW.box * line.z
    onBurst(line, "MissText", "MissTag")
end

-- == A critical hit as its look has it ==

-- What is behind one: red for your hit and one on you, green for a heal.
local function behind(line) return line.kind == "heal" and "Heal" or line.kind == "hurt" and "HurtTag" or "PowBurst" end

-- A texture of a line's drawing, kept as its bits[key].
local function piece(line, kept, key, file, layer, sub)
    local t = kept[key]
    if not t then
        t = Render.Unsnapped(Render.Solid(line.frame, layer, sub))
        t:SetTexture(file)
        kept[key] = t
    end
    t:Show()
    return t
end

local OWN = {}

function OWN.pow(line) onBurst(line, "Crit", behind(line)) end

-- A torn tag in the critical hits' color, slapped over a red one, with a small word at its corner. Its two ends keep their shape, and what is
-- between them is as wide as the number.
function OWN.ripped(line)
    local A, d, z = Media.COMIC.ripped, S.own.ripped, line.z * line.unit
    face(line, "turned", line.z, color("Ink"))
    line.text:SetRotation(d.tilt)
    line.torn = line.torn or {}
    local ends, cut = (A.half - A.number) * z, (A.half - A.number) / (2 * A.half)
    for i, c in ipairs({ S.lines.inkColor, color(behind(line)), Style.COMIC.white, color("Crit") }) do
        local u, v = (i - 1) % A.cols / A.cols, math.floor((i - 1) / A.cols) / A.rows
        for part = 1, 3 do
            local t = piece(line, line.torn, i * 3 + part, A.file, "BACKGROUND", i)
            local from, to = part == 1 and 0 or part == 2 and cut or 1 - cut, part == 1 and cut or part == 2 and 1 - cut or 1
            t:SetTexCoord(u + from / A.cols, u + to / A.cols, v, v + 1 / A.rows)
            t:ClearAllPoints()
            if part < 3 then t:SetPoint("RIGHT", line.text, part == 1 and "LEFT" or "RIGHT") end
            if part > 1 then t:SetPoint("LEFT", line.text, part == 3 and "RIGHT" or "LEFT") end
            if part ~= 2 then t:SetWidth(ends) end
            t:SetHeight(2 * A.high * z)
            Render.Paint(t, c)
        end
    end
    local B, w = Media.COMIC.call, d.call
    local t = piece(line, line.torn, "call", B.file, "ARTWORK", 0)
    t:ClearAllPoints()
    t:SetPoint("CENTER", line.text, "RIGHT", w.x * z, w.y * z)
    t:SetSize(2 * B.half * z, 2 * B.high * z)
    Render.Paint(t, Style.COMIC.white)
    local fs = line.torn.words
    if not fs then
        fs = Render.Text(line.frame)
        fs:SetWordWrap(false)
        fs:SetPoint("CENTER", t)
        line.torn.words = fs
    end
    Render.Font(fs, Text.Face(), line.z * w.z, { outline = Render.TURNED })
    Render.TextColor(fs, Style.COMIC.white)
    fs:SetRotation(w.turn)
    fs:SetText(w.words)
    fs:Show()
end

-- Letters alone, with three strokes at each side in their color.
function OWN.strokes(line)
    local A, z = Media.COMIC.strokes, line.z * line.unit
    LOOKS.ink(line)
    line.strokes = line.strokes or {}
    for i, c in ipairs({ S.lines.inkColor, { line.text:GetTextColor() } }) do
        local u, far = (i - 1) / A.cols, i / A.cols
        for side = -1, 1, 2 do
            local t = piece(line, line.strokes, side * i, A.file, "BACKGROUND", i)
            t:SetTexCoord(side < 0 and far or u, side < 0 and u or far, 0, 1)
            t:ClearAllPoints()
            t:SetPoint(side < 0 and "RIGHT" or "LEFT", line.text, side < 0 and "LEFT" or "RIGHT", side * A.from * z, 0)
            t:SetSize(A.wide * z, 2 * A.high * z)
            Render.Paint(t, c)
        end
    end
end

-- Takes the drawings of its own off a critical hit, and the burst off a miss.
local function bare(line)
    if line.pow then Pow.Off(line.pow) end
    local kept = line.own == "ripped" and line.torn or line.own == "strokes" and line.strokes
    if not kept then return end
    for _, t in pairs(kept) do t:Hide() end
    line.text:SetRotation(0)
end

-- == The burst a critical hit knocks out as it lands ==

-- Its three drawings, back to front: { cell, the color of a hit's, a heal's and a hit on you }. Ink is the tags' own line color.
local BURST = { { ART.ink }, { ART.fill, "CritBurst", "Heal", "HurtTag" }, { ART.heart, "CritHeart", "Heart", "Heart" } }

-- bursting: the line has one of the view's few bursts, which moves.
local function unburst(line)
    if not line.bursting then return end
    line.bursting = false
    line.view.bursts = line.view.bursts - 1
    for _, t in ipairs(line.bits) do t:Hide() end
end

-- How far its longest spikes reach from its middle in a look, for letters wide px wide and z px high.
local function reach(look, wide, z)
    local d = S.drawn[look].burst
    return 2 * (wide * d[1] + z * d[2])
end

-- Draws it t s after the line came, t by the drawing's pace.
local function burst(line, t)
    t = t - SLAM.lands
    if t < 0 then return end
    local g, away = out(span(t, 0, SLAM.opens)), span(t, SLAM.goes[1], SLAM.goes[2])
    if away >= 1 then return unburst(line) end
    local r = reach(line.look, line.wide, line.z) * (SLAM.from + (1 - SLAM.from) * g + SLAM.swell * away) * line.unit
    for i, b in ipairs(BURST) do
        local tx = line.bits[i]
        if not tx then
            tx = Render.Unsnapped(Render.Solid(line.back, "BACKGROUND", i))
            tx:SetTexture(ART.file)
            local col, row = (b[1] - 1) % ART.cols, math.floor((b[1] - 1) / ART.cols)
            tx:SetTexCoord(col / ART.cols, (col + 1) / ART.cols, row / ART.rows, (row + 1) / ART.rows)
            tx:SetPoint("CENTER", line.frame)
            line.bits[i] = tx
        end
        local key = b[line.kind == "heal" and 3 or line.kind == "hurt" and 4 or 2]
        tx:SetSize(2 * r * ART.wide, 2 * r * ART.high)
        Render.Paint(tx, key and color(key) or S.lines.inkColor, 1 - away)
        tx:Show()
    end
end

-- == The heavy line round a critical hit's letters ==
--
-- The client's own outlines are 1 or 2 px at any size. So copies of the text stand in a ring under it. They take its words as it does, hidden
-- ones too, so Burst.Letters, which reads them, is no use here.

local COPIES = 8

local function heavy(line, form, ...)
    local share = line.crit and line.own ~= "pow" and S.drawn[line.look].heavy
    if not share then return end
    local far = share * line.z * line.unit
    for i = 1, COPIES do
        local t = line.copies[i]
        if not t then
            t = Render.Text(line.frame, nil, nil, "ARTWORK")
            t:SetWordWrap(false)
            line.copies[i] = t
        end
        Render.Font(t, Text.Face(), line.z, { outline = "" })
        Render.TextColor(t, S.lines.inkColor)
        t:SetFormattedText(form, ...)
        local a = i * 2 * math.pi / COPIES
        t:ClearAllPoints()
        t:SetPoint("CENTER", line.text, "CENTER", math.cos(a) * far, math.sin(a) * far)
    end
end

-- == A view ==

local View = {}
View.__index = View

local LEVELS = 40                   -- the frame levels lines take in turn, so a newer one stands over the older, and a critical one over both

-- The seconds line has to beat in, none for one that keeps still once it is down.
local function beats(line)
    return function() return S.own[line.own].beats and line.lasts - line.t - Pow.Leaves() or 0 end
end

-- Slams line down: a slam drops in huge, hits, goes flat, springs back and settles, and a beating one beats on after it. The client's own
-- animation does it.
local function land(line)
    if line.own then return Pow.Land(line.moves, line.frame, beats(line)) end
    Pow.Sized(line.moves, line.frame, "slam", SLAM.steps, pace()):Play()
end

-- How far line shakes right and up t s after it came.
local function shaken(line, t)
    local x, y, lasts, speed = unpack(SLAM.shake)
    t = t - SLAM.lands
    if t <= 0 or t >= lasts then return 0, 0 end
    local a = math.sin(t * speed) * (1 - t / lasts) * line.k
    return x * a, y * a
end

local function rest(view, line)
    unburst(line)
    Pow.Still(line.moves)
    bare(line)
    line.frame:Hide()
    line.text:SetText("")

    -- A line that still hung on a nameplate could not be measured for its next text.

    line.frame:ClearAllPoints()
    line.text:ClearAllPoints()
    Render.PlacardAway(line.card)
    for _, t in ipairs(line.copies) do t:SetText("") end
    view.free[#view.free + 1] = line
end

local function newLine(view)
    local line = { view = view, frame = CreateFrame("Frame", nil, view.host), bits = {}, copies = {}, moves = {} }
    line.frame:EnableMouse(false)

    -- A burst stands on a frame of its own, so it is behind every line and hides none.

    line.back = CreateFrame("Frame", nil, line.frame)
    line.back:EnableMouse(false)
    line.back:SetAllPoints()
    line.text = Render.Text(line.frame)
    line.text:SetWordWrap(false)
    return line
end

-- How far right of its stream's middle, and how far over it, a line around the character stands that has come y px up, k times as large as
-- drawn. It bows out around the character, half its way under its middle and half over.
local function path(s, y, k)
    return s.side * ARC.bow * k * math.sin(math.pi * math.min(1, y / (ARC.high * k))), y - ARC.high * k / 2
end

-- How high the letters of a line of kind are, and how high a line, in px as drawn. side: it is around the character.
local function sizes(look, kind, crit, side)
    local d = S.drawn[look]
    local own = crit and S.own[Text.Own(look)]
    if own then
        local z = own.z * (side and own.beside or 1)
        return z, 2 * own.high * z
    end
    local at = crit and d.crit or kind == "miss" and (Pow.Speaks() and S.miss or d.miss) or d.hit
    return at[1], at[2]
end

-- How tall a line of kind stands in a look, px for letters z px high and wide px wide: a critical one as tall as its burst's color. Without
-- those, of letters as drawn. Then how far a burst's spikes reach to the side, and down.
local function tall(look, kind, crit, side, wide, z)
    local size, room = sizes(look, kind, crit, side)
    z, room = z or size * (crit and get("critSize") or 1), room / size
    room = room * z
    if not crit then return room, 0, 0 end
    local own = Text.Own(look)
    if own == "pow" then
        local far, down = Pow.Reach(z, wide or S.fits * z)
        return room, far, down
    elseif own then
        return room, (wide or Text.Fits() * z) / 2 + S.own[own].side * z, room / 2
    end
    local far = reach(look, wide or Text.Fits() * z, z)
    return math.max(room, SLAM.body * far), far, SLAM.flat * far
end
Text.Tall = tall

-- How wide a hit in a look is taken to be, with what it stands on, px as drawn.
function Text.Wide(look)
    local z = S.drawn[look].hit[1]
    return Text.Fits() * z + (look == "tags" and 2 * S.drawn.tags.tag[1] or 0)
end

-- The share of itself a line shows t s after it came, by how fast it goes.
local function shown(line, speed)
    return math.min(1, span(line.t * speed, 0, line.own and Style.POW.come or line.crit and SLAM.come or M.come), (line.lasts - line.t) * speed / M.fade)
end

local function drop(view, list, i) rest(view, table.remove(list, i)) end

-- Places and fades every line of stream s around the character, newest at its foot. Drops those whose time is over.
local function around(view, s, moves, speed)
    local foot, list = 0, s.lines           -- the least height the next older line has under it
    for i = #list, 1, -1 do
        local line = list[i]
        local t, later = line.t, list[i + M.most]
        local a, come, rise = 1, 1, 0
        if moves then
            come = out(span(t * speed, 0, M.push))
            rise = ARC.high * math.max(0, t - line.holds) / (line.lasts - line.holds) * line.k
            a = shown(line, speed)
            if later then a = math.min(a, 1 - later.t * speed / M.fade) end
        elseif later then
            a = 0
        end
        if t >= line.lasts or a <= 0 and t > 0 then
            drop(view, list, i)
        else
            local room = line.room
            if line.crit and (line.own or line.bursting) then
                local _, down
                room, _, down = tall(line.look, line.kind, true, true, line.wide, line.z)
                if foot == 0 then line.stands = down end        -- no spike goes under the stream's foot
            end

            -- One under it that goes first leaves it where it is.

            local y = math.max(line.y, (line.stands or room / 2) + rise, room / 2 + foot)
            local x, over = path(s, y, line.k)
            line.y, foot = y, y + room * (come - 0.5)
            if moves and line.crit and not line.own then
                local dx, dy = shaken(line, t * speed)
                x, over = x + dx, over + dy
            end
            line.frame:SetPoint("CENTER", s.frame, "CENTER", x * line.unit, over * line.unit)
            line.frame:SetAlpha(math.max(0, a) * view.alpha)
            if line.bursting and not line.own then burst(line, t * speed) end
        end
    end
end

-- Where share p of way w is, px as drawn from its start to the outside and up.
local function way(w, p) return w.out[1] * p + w.out[2] * p * p, w.up[1] * p + w.up[2] * p * p end
Text.Way = way

-- Places your hits in lane s beside a nameplate. Each goes its lane's way in its time. One that comes too near the next is pushed on, so none
-- covers another, and goes sooner.
local function beside(view, s, moves, speed)
    local list, w, after = s.lines, S.ways[s.lane.way], nil
    for i = #list, 1, -1 do
        local line = list[i]
        local t, k = line.t, line.k
        local p = moves and not w.still and t / line.lasts or 0
        if after then
            local far, ax, ay = after.p, way(w, after.p)
            local room, high = (line.wide + after.wide) / 2 / k, (line.room + after.room) / 2 / k
            repeat
                far = far + 0.02
                local x, y = way(w, far)
            until far >= 2 or math.abs(x - ax) >= room or math.abs(y - ay) >= high
            p = math.max(p, p + (far - p) * (moves and out(span(after.t * speed, 0, M.push)) or 1))
        end
        p = math.max(line.p or 0, p)
        line.p = p
        if t >= line.lasts or p >= 1 or i <= #list - M.most then
            drop(view, list, i)
        else
            local x, y = way(w, p)
            line.frame:SetPoint("CENTER", s.frame, "CENTER", s.lane.dir * x * k * line.unit, y * k * line.unit)
            line.frame:SetAlpha((moves and math.max(0, math.min(shown(line, speed), (1 - p) * line.lasts * speed / M.fade)) or 1) * view.alpha)
            after = line
        end
    end
end

-- A critical hit's own place: it stays there until its time is over or the next one knocks it out.
local function spot(view, s, moves, speed)
    local list = s.lines
    for i = #list, 1, -1 do
        local line = list[i]
        local goes = Style.POW.go[1][3] / speed
        if i < #list and not line.gone then
            line.gone, line.lasts = true, moves and math.min(line.lasts, line.t + goes) or 0
        end
        if line.t >= line.lasts then
            drop(view, list, i)
        else
            local q, x, y = 1 - (line.lasts - line.t) / goes, 0, 0
            if moves and q > 0 and not line.going then
                line.going = true
                Pow.Go(line.moves, line.frame)
            end
            if moves and not line.own then x, y = shaken(line, line.t * speed) end
            line.frame:SetPoint("CENTER", s.frame, "CENTER", x * line.unit, y * line.unit)
            q = math.max(0, q)
            line.frame:SetAlpha((moves and span(line.t * speed, 0, line.own and Style.POW.come or SLAM.come) * (1 - q * q) or 1) * view.alpha)
            if line.bursting and not line.own then burst(line, line.t * speed) end
        end
    end
end

local function lay(view, s)
    local moves = Passage.Moves()
    local how = s.side and around or s.lane.way and beside or spot
    how(view, s, moves, moves and pace() or 1)
end

local function step(view, dt)
    local any = false
    for i = #view.streams, 1, -1 do
        local s = view.streams[i]
        for _, line in ipairs(s.lines) do line.t = line.t + dt end
        lay(view, s)
        if #s.lines > 0 then
            any = true
        elseif s.once then
            table.remove(view.streams, i)
            s.once(s)
        end
    end
    return any
end

-- A view on frame host. bursts: the critical hits whose burst is up now.
function Text.New(host)
    local view = setmetatable({ host = host, streams = {}, free = {}, spare = {}, bursts = 0, said = 0, alpha = 1 }, View)
    view.clock = CreateFrame("Frame", nil, host)
    view.clock:Hide()
    view.clock:SetScript("OnUpdate", function(clock, dt)
        local ok, any = Daylight.Run(step, view, dt)
        if not (ok and any) then clock:Hide() end
    end)
    return view
end

-- A stream of lines around the character at the middle of frame, as Style.COMBAT_TEXT.streams.<id> says. scale: what its frame is scaled by.
function View:Stream(id, frame, scale)
    local s = { id = id, frame = frame, lines = {}, side = S.streams[id].side, scale = scale }
    self.streams[#self.streams + 1] = s
    return s
end

-- Your hits at one nameplate, or at one spot. Their lanes and the critical ones' place come and go with their lines. bar: what they stand beside,
-- the drawn nameplate, or the middle of a place of that size where whole is false. marked: whether a quest's count stands left of it.
function View:Hits(bar, whole, scale, marked)
    return { id = "foe", view = self, bar = bar, whole = whole, scale = scale, marked = marked, at = {}, turn = 0 }
end

local function emptied(s)
    if s.hits.at[s.key] == s then s.hits.at[s.key] = nil end
    s.view.spare[#s.view.spare + 1] = s.frame
end

-- The stream a line of hits goes to: the critical ones' place, or the lanes in turn.
local function streamOf(hits, crit)
    local place = S.places[get("beside")]
    if not crit then hits.turn = hits.turn % #place + 1 end
    local key = crit and "spot" or hits.turn
    local s = hits.at[key]
    if s then return s end
    local view, d = hits.view, place[key]
    local f = table.remove(view.spare) or CreateFrame("Frame", nil, view.host)
    local px, k = Geometry.Px(f, 1), Geometry.ScreenPx(1000) / 1000
    local side = d.from == "LEFT" and -1 or d.from == "RIGHT" and 1 or 0
    local x = d.out + (not hits.whole and side ~= 0 and S.places.half or 0) + (hits.marked and side < 0 and S.places.mark or 0)
    local up = d.up

    -- A larger burst stands higher, so its foot stays where it was.

    if crit then
        local z = sizes(Text.Look(), "hit", true)
        local _, _, now = tall(Text.Look(), "hit", true, false, nil, z * get("critSize") * get("size"))
        local _, _, was = tall(Text.Look(), "hit", true, false, nil, z)
        up = up + math.max(0, now - was)
    end
    f:SetSize(px, px)
    f:ClearAllPoints()
    f:SetPoint("CENTER", hits.bar, hits.whole and d.from or "CENTER", side * x * k * px, (up + get("over")) * k * px)
    s = { id = "foe", frame = f, lines = {}, lane = d, scale = hits.scale, once = emptied, hits = hits, key = key, view = view }
    hits.at[key], view.streams[#view.streams + 1] = s, s
    return s
end

-- A px of the study on this screen at the player's size.
local function share() return Geometry.ScreenPx(1000) / 1000 * get("size") end
Text.Share = share

-- Writes a line at the foot of stream s, or beside the nameplate of hits s. kind: "hit", "heal", "hurt" or "miss". crit: whether it was
-- critical. The rest goes to the text as
-- SetFormattedText takes it, hidden amounts too. word: the whole text when it is not hidden, for its width. school: the key of its color
-- when it is a hit of magic. A critical one keeps its own.
function View:Say(s, kind, crit, school, word, form, ...)
    if s.at then s = streamOf(s, crit) end
    local line = table.remove(self.free) or newLine(self)
    local f = line.frame
    line.kind, line.crit, line.look, line.t, line.y = kind, crit == true, self.look or Text.Look(), 0, 0
    line.stands, line.p, line.gone, line.going, line.pad, line.own = nil, nil, nil, nil, 0, line.crit and Text.Own(line.look) or nil
    line.school = not line.crit and school or nil
    line.k = share() * (s.scale and s.scale() or 1)
    line.unit = Geometry.Px(f, 1)
    f:SetSize(line.unit, line.unit)
    self.said = (self.said + 1) % LEVELS
    f:SetFrameLevel(self.host:GetFrameLevel() + 1 + self.said + (line.crit and LEVELS or 0))
    line.back:SetFrameLevel(self.host:GetFrameLevel())
    local z, room = sizes(line.look, kind, line.crit, s.side)
    local big = line.k * (line.crit and get("critSize") or 1)
    line.z, line.room = Geometry.Even(z * big), room * big
    line.holds = line.crit and Passage.Moves() and SLAM.holds or 0
    line.lasts = get(line.crit and "critTime" or "time")
    self.alpha = get("alpha")
    if line.own then
        OWN[line.own](line)
    elseif kind == "miss" and Pow.Speaks() then
        missed(line)
    else
        LOOKS[line.look](line)
    end
    line.text:SetFormattedText(form, ...)
    if line.pow and line.pow.on then Pow.Say(line.pow, form, ...) end
    heavy(line, form, ...)
    line.wide = (line.pow and line.pow.on and S.fits or Text.Fits()) * line.z
    if word then
        local w = line.text:GetStringWidth()
        if not secret(w) then line.wide = w / line.unit end
    end
    line.wide = line.wide + 2 * line.pad

    -- Beside a nameplate the words run away from it, so none reaches over it however long they are.

    local dir = s.lane and s.lane.dir or 0
    line.text:ClearAllPoints()
    line.text:SetPoint(dir > 0 and "LEFT" or dir < 0 and "RIGHT" or "CENTER", f, "CENTER", dir * line.pad * line.unit, 0)
    s.lines[#s.lines + 1] = line
    f:ClearAllPoints()
    f:Show()
    if Passage.Moves() and line.crit then
        if self.bursts < M.bursts then
            line.bursting, self.bursts = true, self.bursts + 1
        end
        land(line)
    end
    lay(self, s)
    if not self.still then self.clock:Show() end
    return line
end

-- Calls fn(stream) for stream s, or for each of hits s.
local function each(s, fn)
    if not s.at then return fn(s) end
    local now = {}
    for _, one in pairs(s.at) do now[#now + 1] = one end
    for _, one in ipairs(now) do fn(one) end
end

-- Takes every line of s away at once: what it hung on is gone, or its settings changed.
function View:Clear(s)
    each(s, function(one)
        for i = #one.lines, 1, -1 do drop(self, one.lines, i) end
        if one.once then
            for i, other in ipairs(self.streams) do
                if other == one then table.remove(self.streams, i) break end
            end
            one.once(one)
        end
    end)
end

-- Has every line of s fade out from now.
function View:Leave(s)
    local out = M.fade / pace()
    each(s, function(one)
        for _, line in ipairs(one.lines) do line.lasts = math.min(line.lasts, line.t + out) end
    end)
end

-- Has the lines of s stand as they are ages[i] s after they came (a picture of a look: its view has that look, and still, so it has no timer).
function View:Pose(s, ages)
    for i, line in ipairs(s.lines) do
        line.t = ages[i]
        Pow.Still(line.moves)
    end
    lay(self, s)
end

-- Goes on by dt s at once, as its timer would.
function View:Step(dt) step(self, dt) end

-- Has the lines that landed a while ago stand as they do after it (the settings' preview, which starts in the middle).
function View:Landed()
    for _, s in ipairs(self.streams) do
        for _, line in ipairs(s.lines) do
            if line.crit and line.t > 0.3 and not line.going then
                Pow.Still(line.moves)
                if line.own then Pow.Beat(line.moves, line.frame, beats(line)) end
            end
        end
    end
end

-- == What a report says ==

local AVOIDED = { MISS = true, DODGE = true, PARRY = true, BLOCK = true, RESIST = true, IMMUNE = true, EVADE = true, ABSORB = true, DEFLECT = true,
    REFLECT = true }
local PARTLY = { ABSORB = true, BLOCK = true, RESIST = true }

-- The game's word for what kept a hit off.
local function word(action)
    local w = _G["COMBAT_TEXT_" .. action] or _G[action]
    return type(w) == "string" and w ~= "" and w or action:sub(1, 1) .. action:sub(2):lower()
end

-- An amount as the game writes it, hidden where it came hidden.
local function written(amount)
    if get("numbers") == "short" then return AbbreviateNumbers(amount) end
    return BreakUpLargeNumbers(amount)
end

-- Writes one report into stream s, whose hits are kind ("hit" or "hurt").
local function report(view, s, kind, action, flag, amount, school)
    if secret(action) or type(action) ~= "string" then return end
    local how = not secret(flag) and flag or ""
    if AVOIDED[action] then
        if get("misses") then view:Say(s, "miss", false, nil, true, "%s", word(action)) end
        return
    end
    local heal = action == "HEAL"
    if not heal and action ~= "WOUND" or type(amount) == "nil" then return end
    if not secret(amount) and amount == 0 then
        if not heal and get("misses") then view:Say(s, "miss", false, nil, true, "%s", word(PARTLY[how] and how or "MISS")) end
        return
    end

    -- A hit partly kept off may be a hidden 0, so it says what kept it off too.

    local shown, magic = not secret(amount), not heal and schoolOf(school) or nil
    if not heal and PARTLY[how] and not shown then return view:Say(s, kind, false, magic, false, "%s %s", written(amount), word(how)) end
    local signs = Daylight.Setting("general", "sct.signs") ~= false
    local form = signs and (heal and "+%s" or kind == "hurt" and "-%s") or "%s"
    view:Say(s, heal and "heal" or kind, how == "CRITICAL", magic, shown, form, written(amount))
end

-- == The live text ==

local view, watcher
local yours = {}                    -- "hurt" and "heal" -> their stream around the character, "hit" -> your hits at the spot of their own
local plates = {}                   -- nameplate -> your hits beside it
local waits = {}                    -- what another addon shows in its place: foe, hurt and heal
local handed = false                -- whether the game's own numbers stand on enemies now

function Text.View() return view end
function Text.Yours(id) return yours[id] end

-- Whether the game's numbers have the enemies.
function Text.Handed() return handed end

-- What waits for Glowey's Essentials now: { foe, hurt, heal }.
function Text.Waits() return waits end

-- unit: "target" or a nameplate's own. The game raises an error for a unit named through another, such as "targettarget".
local function plateOf(unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if type(plate) ~= "table" or plate:IsForbidden() then return nil end
    return plate
end

-- Your hits beside plate, a nameplate of the game's. They hang on the bar Daylight UI drew there, whatever its size, or else on the plate.
local function over(plate)
    local hits = plates[plate]
    if hits then return hits end
    local bar, marked = Daylight.Plates.Bar(plate)
    hits = view:Hits(bar or plate, bar ~= nil, nil, marked)
    plates[plate] = hits
    return hits
end

-- The game takes the plate and gives it to the next enemy, and nothing hung on a plate can be measured. So its last numbers fade out now.
local function gone(unit)
    local plate = not secret(unit) and plateOf(unit)
    local hits = plate and plates[plate]
    if not hits then return end
    plates[plate] = nil
    view:Leave(hits)
end

local function heard(unit, action, flag, amount, school)
    if secret(unit) or type(unit) ~= "string" then return end
    if unit == "player" then
        local id = not secret(action) and action == "HEAL" and "heal" or "hurt"
        if get(id) and not waits[id] then report(view, yours[id], "hurt", action, flag, amount, school) end
        return
    end
    local where = get("foes")
    if handed or waits.foe or where == "off" then return end
    if secret(action) or action == "HEAL" then return end

    -- A hit on the target comes for its nameplate, and once more as the target. The second one counts only while it has no nameplate, and
    -- then stands at the spot.

    if unit ~= "target" and not unit:find("^nameplate%d+$") then return end
    local plate = plateOf(unit)
    if unit == "target" then
        if plate then return end
    elseif not plate or where ~= "all" and plateOf("target") ~= plate then
        return
    end
    local can = UnitCanAttack("player", unit)
    if not secret(can) and not can then return end
    report(view, plate and where ~= "spot" and over(plate) or yours.hit, "hit", action, flag, amount, school)
end

-- The game's numbers show on enemies in a group or an instance, and stay out of sight while these do. Its switches change out of a fight only,
-- so these go on until then.
--
-- Glowey's Essentials sets the same switches while its Nameplate Damage is on, and puts back what it found as that goes off. So they are left
-- to it meanwhile, and PenUltimate UI's turn comes a frame after its own.
local hand
local function settle()
    if InCombatLockdown() then return hand() end
    if DC.Essentials() then
        handed = false
        return
    end
    local want
    if ns.ModuleOn("combattext") and get("foes") ~= "off" then want = (IsInGroup() or IsInInstance()) and "1" or "0" end
    DC.Numbers(want)
    handed = want == "1"
end

function hand()
    Daylight.AfterCombat(function() C_Timer.After(0, function() Daylight.Run(settle) end) end, "combattext")
end

local EVENTS = { "UNIT_COMBAT", "NAME_PLATE_UNIT_REMOVED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT" }

local function onEvent(_, event, ...)
    if event == "UNIT_COMBAT" then
        heard(...)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        gone(...)
    elseif event == "PLAYER_LOGOUT" then
        DC.Numbers(nil)
    else
        hand()
    end
end

local function build()
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetAllPoints(UIParent)
    host:EnableMouse(false)
    view = Text.New(host)
    for id, label in pairs({ hit = "PenUltimate UI your hits", hurt = "PenUltimate UI damage you take", heal = "PenUltimate UI healing on you" }) do
        local key, f = "combattext." .. id, CreateFrame("Frame", nil, host)
        local px, k = Geometry.Px(f, 1), Geometry.ScreenPx(1000) / 1000
        f:SetSize(S.box[1] * k * px, S.box[2] * k * px)
        local home = S.streams[id].home
        f:SetPoint("CENTER", UIParent, "CENTER", home.x, home.y)
        Layout.Mover(f, key, label, home)
        local function scale() return Layout.MoverScale(key) end
        yours[id] = id == "hit" and view:Hits(f, false, scale) or view:Stream(id, f, scale)
    end
    watcher = CreateFrame("Frame")
    watcher:SetScript("OnEvent", onEvent)
end

function Text.Apply()
    local on = ns.ModuleOn("combattext")
    if on and not view then build() end
    if not view then return end
    local theirs = on and DC.Essentials()
    waits = { foe = theirs and true, hurt = theirs and theirs.hurt, heal = theirs and theirs.heal }
    for _, e in ipairs(EVENTS) do
        if on then watcher:RegisterEvent(e) else watcher:UnregisterEvent(e) end
    end
    for _, id in ipairs({ "hurt", "heal" }) do Layout.Active("combattext." .. id, on and get(id)) end
    Layout.Active("combattext.hit", on and get("foes") == "spot")
    DC.Hold(on)
    hand()
    if not on then Text.Clear() end
end

-- Takes every number away. The next ones come where the settings have them by then.
function Text.Clear()
    for _, s in ipairs({ unpack(view and view.streams or {}) }) do view:Clear(s) end
    wipe(plates)
end

-- == Trying it out ==

-- Made-up reports, every kind of line, in the order they come over EVERY s: { at, stream, action, amount, critical, school }.
local SHOW = { { 0, "foe", "WOUND", 412 }, { 0.3, "hurt", "WOUND", 298, false, 4 }, { 0.6, "heal", "HEAL", 240 }, { 0.8, "foe", "WOUND", 1386, true },
    { 1.1, "foe", "WOUND", 57, false, 16 }, { 1.5, "foe", "PARRY" }, { 1.9, "heal", "HEAL", 1918, true }, { 2.1, "foe", "WOUND", 388, false, 32 },
    { 2.6, "foe", "WOUND", 73 }, { 3, "hurt", "DODGE" }, { 3.4, "foe", "WOUND", 429, false, 8 }, { 3.7, "foe", "WOUND", 1204, true },
    { 4, "hurt", "WOUND", 1120, true }, { 4.3, "foe", "WOUND", 64 } }
Text.SHOW, Text.EVERY = SHOW, 5.2

-- The stream the player's settings send e to, one of those: "foe" beside a nameplate, "hit" at the spot, "hurt" or "heal" around the
-- character. Nil when
-- they leave it out.
function Text.Where(e)
    local id = e[2]
    if id ~= "foe" then return get(id) == true and id or nil end
    local where = get("foes")
    return where == "spot" and "hit" or where ~= "off" and "foe" or nil
end

-- Writes e into stream s as its report would be. Nothing for a miss while those are off.
function View:Play(s, e) report(self, s, e[2] == "foe" and "hit" or "hurt", e[3], e[5] and "CRITICAL" or "", e[4] or 0, e[6]) end

-- Plays them where the live text stands, with the text off too.
function Text.Try()
    if not view then
        build()
        Text.Apply()
    end
    for _, e in ipairs(SHOW) do
        C_Timer.After(e[1], function()
            local id = Text.Where(e)
            if not id then return end
            local plate = id == "foe" and plateOf("target")
            view:Play(yours[id] or plate and over(plate) or yours.hit, e)
        end)
    end
end

Daylight.Windows.OnSetting(function(scope, path)
    if scope == "PenUltimateUI" and type(path) == "string" and (path == "enabled" or path:find("^combattext%.")) then
        if path == "combattext.beside" or path == "combattext.over" then Text.Clear() end
        Text.Apply()
    end
end)
DC.OnEssentials(function() Text.Apply() end)
ns.me.On("Login", Text.Apply)
