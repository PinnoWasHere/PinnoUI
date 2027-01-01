-- The beating burst: words or a number on a jagged comic burst, which lands, beats once a second for as long as it stays, and snaps shut (Study
-- 101). One builder for every place that has one.
--
--     local p = Pow.New(frame)                 one on a frame of its own, which it sizes and moves about its middle
--     Pow.Show(p, { words = "Boom!", z = 46, text = Style.POW.letters, fill = Style.POW.blue, wide = true, lasts = 3, gone = fn })
--     Pow.Leave(p)                             has it snap shut before its time
--
-- Text of another's, such as a line of combat text, takes the parts below on its own (Popups/CombatText.lua, Popups/ShortMessages.lua). It may be
-- hidden from addons, so nothing here reads or measures it. The uneven letters are in fonts of their own (the private tools/pow_fonts.py), and the
-- burst hangs on a copy of the text that no one sees, as much wider as the burst grows with its words.

local _, ns = ...
if not ns.ready then return end

local Style, Render, Media, Passage = ns.Style, ns.Render, ns.Media, ns.Passage
local S, ART = Style.POW, Media.COMIC.pow

local Pow = {}
ns.Pow = Pow

-- Whether its letters can write the client's language.
function Pow.Speaks() return Render.Speaks("Bangers400") end

-- A burst whose letters are on frame front and whose picture is on frame back, else on front. fs is the text it goes round, else one of its own.
function Pow.New(front, back, fs)
    if not fs then
        fs = Render.Text(front)
        fs:SetWordWrap(false)
        fs:SetPoint("CENTER")
    end
    return { front = front, back = back or front, fs = fs, copies = {}, art = {}, moves = {} }
end

-- Its copies of the text: { key, layer, sublevel, font }.
local COPIES = { { "span", "BACKGROUND", 0, "face" }, { "ink", "ARTWORK", 0, "ink" }, { "shine", "OVERLAY", 1, "shine" } }

-- The client turns letters by whole pixels, in small steps, unless it draws them from their outlines.
local FLAGS = "SLUG"

local function letters(p, key) return key == "span" and p.fs or p.copies[key] end

-- Whether p was last painted this way. Notes the way when it was not.
local function painted(p, z, text, fill, wide, dots)
    local was, d = p.was, dots or fill
    if was and was[1] == z and was[2] == text[1] and was[3] == text[2] and was[4] == text[3] and was[5] == fill[1] and was[6] == fill[2]
        and was[7] == fill[3] and was[8] == wide and was[9] == (dots ~= nil) and was[10] == d[1] and was[11] == d[2] and was[12] == d[3] then
        return true
    end
    p.was = { z, text[1], text[2], text[3], fill[1], fill[2], fill[3], wide, dots ~= nil, d[1], d[2], d[3] }
    return false
end

-- Dresses its copies of the text and its picture, as Pow.Paint says.
local function dress(p, z, text, fill, wide, dots)
    for _, c in ipairs(COPIES) do
        local t, span = p.copies[c[1]], c[1] == "span"
        if not t then
            t = Render.Text(p.front, nil, nil, c[2])
            t:SetDrawLayer(c[2], c[3])
            t:SetWordWrap(false)
            t:SetShadowOffset(0, 0)
            t:SetPoint("CENTER", p.fs, "CENTER")
            t:SetRotation(span and 0 or S.tilt)
            t:SetAlpha(span and 0 or 1)
            p.copies[c[1]] = t
        end
        Render.FontFace(t, Media.POW[c[4]], span and z * S.box or z, FLAGS)
    end
    Render.TextColor(letters(p, "ink"), Style.COMIC.ink)
    Render.TextColor(letters(p, "shine"), Style.Mix(text, Style.COMIC.white, S.shine))

    local sheet, span = type(wide) == "table" and wide or wide and ART.wide or ART.near, p.copies.span
    local half, high = sheet.half or S.half, sheet.high or S.high
    local colors = { Style.COMIC.white, fill, dots or Style.Shade(fill, S.dots) }
    for i = 1, 3 do
        local t = p.art[i]
        if not t then
            t = Render.Unsnapped(Render.Solid(p.back, "BACKGROUND", i))
            p.art[i] = t
        end
        if p.sheet ~= sheet then
            t:SetTexture(sheet.file)
            local col, row = (i - 1) % sheet.cols, math.floor((i - 1) / sheet.cols)
            t:SetTexCoord(col / sheet.cols, (col + 1) / sheet.cols, row / sheet.rows, (row + 1) / sheet.rows)
        end
        t:ClearAllPoints()
        t:SetPoint("LEFT", span, "LEFT", -half * S.box * z, 0)
        t:SetPoint("RIGHT", span, "RIGHT", half * S.box * z, 0)
        t:SetHeight(2 * high * S.box * z)
        Render.Paint(t, colors[i])
    end
    p.sheet = sheet
end

-- Dresses p for letters z units high in color text, on a burst in color fill. wide: it is drawn for words, or a sheet of another shape
-- (Media.COMIC.pow). dots: their color, else a darker fill.
function Pow.Paint(p, z, text, fill, wide, dots)
    p.on = true
    Render.FontFace(p.fs, Media.POW.face, z, FLAGS)
    p.fs:SetShadowOffset(0, 0)
    p.fs:SetRotation(S.tilt)
    Render.TextColor(p.fs, text)
    if not painted(p, z, text, fill, wide, dots) then dress(p, z, text, fill, wide, dots) end
    for _, t in pairs(p.copies) do t:Show() end
    for _, t in ipairs(p.art) do t:Show() end
end

-- Has its copies say what form and the rest do, as SetFormattedText takes them.
function Pow.Say(p, form, ...)
    for _, t in pairs(p.copies) do t:SetFormattedText(form, ...) end
end

-- Takes it off the text, which keeps its font until it is given another.
function Pow.Off(p)
    if not p.on then return end
    p.on = false
    p.fs:SetRotation(0)
    for _, t in pairs(p.copies) do
        t:SetText("")
        t:Hide()
    end
    for _, t in ipairs(p.art) do t:Hide() end
end

-- How far it reaches from the text's middle to a side and up or down, for letters z high and words wide.
function Pow.Reach(z, wide) return S.box * (wide / 2 + S.half * z), S.box * S.high * z end

-- == How it moves ==
--
-- The client's own animations do it, so it costs no work of ours while it is up. One frame has one set of them.

-- An animation of frame's size through steps { from, to, seconds, smoothing }, speed times as fast, kept as moves[key].
local function sized(moves, frame, key, steps, speed)
    local g = moves[key]
    if not g then
        g = frame:CreateAnimationGroup()
        for i, st in ipairs(steps) do
            local a = g:CreateAnimation("Scale")
            a:SetOrder(i)
            a:SetScaleFrom(st[1], st[1])
            a:SetScaleTo(st[2], st[2])
            a:SetSmoothing(st[4])
            g[i] = a
        end
        moves[key] = g
    end
    for i, st in ipairs(steps) do g[i]:SetDuration(st[3] / speed) end
    return g
end
Pow.Sized = sized

function Pow.Still(moves)
    for _, g in pairs(moves) do g:Stop() end
end

local beating = setmetatable({}, { __mode = "k" })      -- the beats that were started

local function busy()
    local n = 0
    for g in pairs(beating) do if g:IsPlaying() then n = n + 1 end end
    return n
end

-- Starts its beat on frame, for as long as left() leaves it a whole beat more. No more than a few beat at once.
function Pow.Beat(moves, frame, left)
    local g, whole = sized(moves, frame, "beat", S.beat, 1), 0
    for _, st in ipairs(S.beat) do whole = whole + st[3] end
    if left() < whole or busy() >= S.most then return end
    beating[g] = true
    g:SetLooping("REPEAT")
    g:SetScript("OnLoop", function() if left() < whole then g:Stop() end end)
    g:Play()
end

-- Has frame land, and beat after it. left(): the seconds until it goes.
function Pow.Land(moves, frame, left)
    Pow.Still(moves)
    local g = sized(moves, frame, "land", S.steps, Pow.Pace())
    g:SetScript("OnFinished", function() Pow.Beat(moves, frame, left) end)
    g:Play()
end

-- Has frame snap shut.
function Pow.Go(moves, frame)
    Pow.Still(moves)
    sized(moves, frame, "go", S.go, Pow.Pace()):Play()
end

-- How much faster than drawn it lands and goes, by Daylight UI's speed, and the seconds it goes in.
function Pow.Pace() return S.normal / Passage.Seconds() end
function Pow.Leaves() return S.go[1][3] / Pow.Pace() end

-- Has p, whose text says its words and which goes in lasts s, land, beat and snap shut on frame. lasts nil: it stays. beats:
-- the seconds it beats for, else as long as it stays.
function Pow.Play(p, frame, lasts, beats)
    local turn = {}
    p.turn = turn
    if not Passage.Moves() then return Pow.Still(p.moves) end
    local ends = lasts and GetTime() + lasts - Pow.Leaves() or math.huge
    local rests = beats and math.min(ends, GetTime() + beats) or ends
    Pow.Land(p.moves, frame, function() return rests - GetTime() end)
    if not lasts then return end
    C_Timer.After(math.max(0, lasts - Pow.Leaves()), function()
        if p.on and p.turn == turn and frame:IsShown() then Pow.Go(p.moves, frame) end
    end)
end

-- == One on a frame of its own ==

local function away(p, turn, s)
    C_Timer.After(s, function()
        if p.turn ~= turn then return end
        p.turn = nil
        p.front:Hide()
        Pow.Still(p.moves)
        Pow.Off(p)
        if p.gone then p.gone() end
    end)
end

-- Draws o (Pow.Show) on p with no movement. One that moves goes on moving.
function Pow.Rest(p, o)
    local z = o.z * ns.Geometry.Px(p.front, 1)
    Pow.Paint(p, z, o.text or S.letters, o.fill or S.red, o.wide, o.dots)
    p.fs:SetText(o.words)
    Pow.Say(p, "%s", o.words)
    local x, y = Pow.Reach(z, p.fs:GetStringWidth())
    p.front:SetSize(2 * x, 2 * y)
    p.front:SetAlpha(1)
    p.front:Show()
end

-- Shows o.words on p, letters o.z px high in color o.text on a burst in color o.fill, for o.lasts s or until Pow.Leave. wide: for words, not a number. beats: Pow.Play's.
-- gone() runs once it is away.
function Pow.Show(p, o)
    Pow.Rest(p, o)
    p.gone = o.gone
    Pow.Play(p, p.front, o.lasts, o.beats)
    if o.lasts then away(p, p.turn, o.lasts) end
end

-- Has it snap shut now.
function Pow.Leave(p)
    if not p.turn then return end
    local turn = {}
    p.turn = turn
    if not Passage.Moves() then return away(p, turn, 0) end
    Pow.Go(p.moves, p.front)
    away(p, turn, Pow.Leaves())
end
