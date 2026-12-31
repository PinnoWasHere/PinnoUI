-- The line beside a window's name tag (Study 073, level line): its words on a dark leaning plate that runs on from under the tag.
--
-- - Span: the plate, as long as what stands on it. It grows out from under the tag and goes back there.
-- - Say: words on the plate of a game's window, which has no line of its own (GamePage.lua).
-- - Words: Daylight UI's second line in the title font on the plate, a class's name in its color. Daylight UI's own is hidden under it.
-- - Away: the plate and its words gone, for a title with no tag.
--
-- The Character window (WindowCharacter.lua) and the windows of Study 073 (WindowPage.lua) lay it with their header.

local _, ns = ...
if not ns.ready then return end

local Style, Render, Geometry, Passage = ns.Style, ns.Render, ns.Geometry, ns.Passage
local DW, K, secret = ns.Daylight.Windows, ns.Windows.Kit, ns.Windows.Secret
local C, REF = Style.COMIC, 1 / ns.Player.REF
local B = C.beside

local Line = {}
K.Beside = Line

local lines = setmetatable({}, { __mode = "k" })    -- window -> its plate: { cell, fs, ruler, words, at, wide }
local bare = setmetatable({}, { __mode = "k" })     -- window -> its header was laid with no line yet

function Line.Of(f) return lines[f] end

-- What the plate has past its words, both ends.
Line.Ends = (B.lead + B.room + B.high * B.lean) * REF

-- The middle of the plate, down from the window's top.
function Line.Mid(f) return K.Inside(f) + B.high / 2 * REF end

local function plateOf(f)
    local o = lines[f]
    if not o then
        o = { cell = Render.Cell(f, "BACKGROUND", 4), at = bare[f] and B.tuck * REF or nil }  -- under the tag's own
        lines[f] = o
    end
    return o
end

-- Lays window f's plate beside title t's tag for wide units of words; 0: back under the tag. Returns where the words start and where the
-- plate ends, from the window's left.
function Line.Span(f, t, wide)
    local from = K.Inside(f) + t.wide
    if wide <= 0 and not lines[f] then
        bare[f] = true
        return from, from
    end
    local o, px = plateOf(f), Geometry.Px(f, 1)
    local H, tuck = B.high * REF, B.tuck * REF
    local W = wide > 0 and tuck + (B.lead + B.room) * REF + wide + H * B.lean or tuck
    o.cell.box:ClearAllPoints()
    o.cell.box:SetPoint("TOPLEFT", t.cell.box, "TOPRIGHT", -tuck, 0)
    o.lay = function(w)
        o.at = w
        if w <= tuck then return Render.CellAway(o.cell) end
        o.cell.box:SetSize(w, H)
        Render.CellPaint(o.cell, w / px, B.high * REF / px, H * B.lean / px, "plate", { color = C.button.fill, alpha = t.alpha },
            { color = C.ink, alpha = t.alpha, size = B.line })
    end
    K.EaseWide(o, W, px)
    return from + B.lead * REF, from + W - tuck
end

-- Words s with no color codes, in the order and with the marks of the drawing: "Level 30 Rogue" where the spellbook has "Rogue · Level 30".
local function drawn(f, s)
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if K.idOf[f] == "book" then
        local class, level = s:match("^(.-) · (.+)$")
        if class then s = level .. " " .. class end
    end
    s = s:gsub(" · ", ", ")
    local name, token = UnitClass("player")
    if secret(name) or type(name) ~= "string" or name == "" then return s end
    local a, z = s:find(name, 1, true)
    if not a then return s end
    return s:sub(1, a - 1) .. Style.TextCode(Style.Readable(Style.ClassTextColor(token), { C.button.fill }), name) .. s:sub(z + 1)
end

local function face(o)
    local file, size = ns.Media.FontFile(Style.TYPE.title.font), DW.FontSize(B.size)
    local key = tostring(file) .. ":" .. size
    if o.faced == key then return end
    o.faced = key
    for _, fs in ipairs({ o.fs, o.ruler }) do Render.Face(fs, file, size) end
end

local function texts(f, o)
    if not o.fs then
        o.fs, o.ruler = Render.Text(f, nil, C.white, "ARTWORK"), Render.Text(f, nil, nil, "ARTWORK")
        o.fs:SetWordWrap(false)
        o.fs:SetJustifyH("LEFT")
        o.fs:Hide()
        o.ruler:Hide()
    end
    face(o)
end

local function write(o)
    o.fs:SetText(o.words)
    o.fs:SetWidth(o.room)
end

-- Once the old words have gone: the ones there are to say now, if any, fade in.
local function turn(o)
    if o.words == nil then return end
    write(o)
    Passage.Frame(o.fs, true)
end

-- New words fade in once the old ones have gone. fresh: they come with the header itself, in one step.
local function say(o, words, room, fresh)
    o.room = room
    if o.words == words then
        if Passage.Shown(o.fs) then o.fs:SetWidth(room) end
        return
    end
    o.words = words
    if fresh then
        write(o)
        return o.fs:Show()
    end
    Passage.Frame(o.fs, false, function() turn(o) end)
end

-- Words s on the plate beside title t's tag of the game's window f, or no plate for nil.
function Line.Say(f, t, s)
    if not s then
        Line.Hush(f)
        Line.Span(f, t, 0)
        return
    end
    local o = plateOf(f)
    texts(f, o)
    o.ruler:SetText(s)
    local long, fresh = math.ceil(o.ruler:GetUnboundedStringWidth()) + 1, o.at == nil
    Line.Span(f, t, long)
    o.fs:ClearAllPoints()
    o.fs:SetPoint("LEFT", o.cell.box, "LEFT", (B.tuck + B.lead) * REF, 0)
    say(o, s, long, fresh)
end

-- Daylight UI's second line of window f on the plate beside title t's tag, in up to room units. Returns where the plate ends, from the
-- window's left, or nil for words nobody may read.
function Line.Words(f, t, room)
    local s = f.sub:GetText()
    if secret(s) then return nil end
    K.Hide(f.sub, "public")
    if type(s) ~= "string" or s == "" then
        Line.Hush(f)
        return (select(2, Line.Span(f, t, 0)))
    end
    local o = plateOf(f)
    texts(f, o)
    local words = drawn(f, s)
    o.ruler:SetText(words)
    local long = o.ruler:GetUnboundedStringWidth()
    if not Geometry.Readable(long) then return nil end
    long = math.min(math.ceil(long) + 1, room - Line.Ends)
    if long < B.least * REF then
        Line.Hush(f)
        return (select(2, Line.Span(f, t, 0)))
    end
    local fresh = o.at == nil
    local x, stop = Line.Span(f, t, long)
    o.fs:ClearAllPoints()
    o.fs:SetPoint("LEFT", f, "TOPLEFT", x, -Line.Mid(f))
    say(o, words, long, fresh)
    return stop
end

-- The words of window f's line gone, faded.
function Line.Hush(f)
    local o = lines[f]
    if not (o and o.words) then return end
    o.words = nil
    Passage.Frame(o.fs, false, function() turn(o) end)
end

-- The whole line gone with its tag, and Daylight UI's own back.
function Line.Away(f)
    local o = lines[f]
    if type(f.sub) == "table" then K.GiveBack(f.sub, "shown") end
    bare[f] = nil
    if not o then return end
    Passage.Forget(o)
    o.at, o.wide, o.words = nil, nil, nil
    Render.CellAway(o.cell)
    if o.fs then
        Passage.End(o.fs)
        o.fs:Hide()
    end
end
