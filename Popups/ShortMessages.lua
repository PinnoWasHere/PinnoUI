-- The short messages of Daylight UI's combat text, such as a spell that is ready or low health, in PenUltimate UI's comic letters (Study 096, C).
--
-- Daylight UI still decides what is said, where, how large and for how long. This gives each line it draws the letters and the color, and
-- has it pop up and swell away. The name of an ability that is ready stands on a beating burst (PowBurst.lua). The words may be hidden from
-- addons, so nothing here reads or measures them.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Media, Passage, Text, Pow = ns.Daylight, ns.Style, ns.Render, ns.Media, ns.Passage, ns.CombatText, ns.Pow
local DC, S = Daylight.CombatText, Style.COMBAT_TEXT
local M = S.note

local Messages = {}
ns.ShortMessages = Messages

-- Daylight UI's kinds of message -> how PenUltimate UI colors them, own for the color it has. One not named here, such as mana gained, keeps its color
-- and has no movement: it may come many times a second.
local KINDS = { proc = "note", other = "note", buff = "note", combat = "note", rep = "note", honor = "note", shield = "own", low = "warn", debuff = "warn" }

-- The color of a message, "note" or "warn".
function Messages.Color(how)
    if how == "warn" then return Text.Get("WarnColor") end
    return Text.Get("noteSource") == "custom" and Text.Get("NoteColor") or Style.Accent()
end

-- Text fs in the comic letters, or the font the player picked, size units high. Daylight UI gives its texts a plain font, which no family replaces, so this is one too. In a
-- language the letters cannot draw, fs keeps the font it has.
function Messages.Letters(fs, size)
    local face = Text.Face()
    if not Render.Speaks(face) then return end
    Render.FontFace(fs, Media.FontFile(face), size, S.drawn.ink.outline)
    fs:SetShadowOffset(0, 0)
end

-- The share of its size a line shows t s after it came, when it lasts lasts s. speed: how much faster than drawn it moves.
local function share(t, lasts, speed)
    local come, go = M.come / speed, M.go / speed
    if t < come then
        local q = t / come
        if q < M.turn then return M.from + (M.over - M.from) * (1 - (1 - q / M.turn) ^ 2) end
        return M.over + (1 - M.over) * (q - M.turn) / (1 - M.turn)
    end
    local q = 1 - (lasts - t) / go
    if q <= 0 then return 1 end
    if q < M.turn then return 1 + (M.swell - 1) * q / M.turn end
    return M.swell + (M.to - M.swell) * (q - M.turn) / (1 - M.turn)
end
Messages.Share = share

local function move(frame, lasts)
    if select(2, Passage.Share(frame)) then return end
    local speed = S.move.normal / Passage.Seconds()
    Passage.Whole(frame, lasts, function(q) return share(q * lasts, lasts, speed), 0 end, 0, 0, M.stays)
end

-- == On a beating burst ==

local bursts = {}                   -- a text -> its burst (PowBurst.lua)

-- Puts text fs of frame, letters size units high, on a burst that stays lasts s. back: what the picture is on.
function Messages.Burst(frame, back, fs, size, lasts)
    local p = bursts[fs] or Pow.New(frame, back, fs)
    bursts[fs] = p
    Pow.Paint(p, size * S.pow.word, Text.Get("CritColor"), Text.Get("WordBurstColor"), true)
    Pow.Say(p, "%s", fs:GetText())
    Pow.Play(p, frame, lasts)
end

local function off(fs)
    local p = bursts[fs]
    if not (p and p.on) then return end
    p.turn = nil
    Pow.Still(p.moves)
    Pow.Off(p)
end
Messages.NoBurst = off

-- Has line, which says words, swell away now. Daylight UI gives its lines out again, so one that says something else by now is left alone.
function Messages.Leave(line, words)
    local says = line.fs:GetText()
    if not line.frame:IsShown() or (issecretvalue and issecretvalue(says)) or says ~= words then return end
    if not Passage.Moves() then return DC.EndLine(line, 0) end
    local lasts, speed = Daylight.Speed("SLOW"), S.move.normal / Passage.Seconds()
    if line.life - line.t <= lasts then return end
    local p = bursts[line.fs]
    if p and p.on then
        p.turn = nil
        DC.EndLine(line, Pow.Leaves())
        return Pow.Go(p.moves, line.frame)
    end
    DC.EndLine(line, lasts)
    Passage.Settle(line.frame)
    local whole = M.come / speed + lasts
    Passage.Whole(line.frame, lasts, function(q) return share(M.come / speed + q * lasts, whole, speed), 0 end, 0, 0, M.stays)
end

-- Has line text fs of frame key, size units high, stand on a burst for lasts s.
local function onBurst(key, fs, size, lasts)
    DC.Room(key, fs, 2 * Style.POW.high * S.pow.word * size)
    Passage.Settle(key)
    Messages.Burst(key, key, fs, size, lasts)
end

local dressed = {}                  -- the texts in PenUltimate UI's letters -> what puts Daylight UI's back: { stream, critical }

-- What a warning says of itself when it was drawn before PenUltimate UI asked to paint.
local WARNING = { kind = "low", stream = "notes", warning = true }

-- A line just made has no info: it says nothing yet. A warning is its own text.
local function paint(key, parts, info)
    info = info or key == parts.text and WARNING
    if not info then return end
    if info.kind == "proc" and not DC.Saying() and DC.Live(key) and ns.ReadyWords.Drops(key) then
        DC.Drop(key)
        return
    end
    local fs, how = parts.text, KINDS[info.kind]
    local size, lasts = DC.Line(info.stream, info.crit)
    if not (fs and size) then return end
    local was = dressed[fs] or {}
    was[1], was[2] = info.stream, info.crit
    dressed[fs] = was
    local pow = info.kind == "proc" and Text.PowWords()
    if not pow then
        off(fs)
        Messages.Letters(fs, size)
    end
    for _, name in ipairs({ "tick", "rule", "flare" }) do
        if parts[name] then parts[name]:Hide() end
    end
    if pow then
        onBurst(key, fs, size, lasts)
        return
    end
    if not how then return end
    if how ~= "own" then Render.TextColor(fs, Messages.Color(how)) end

    -- A warning stays up for as long as it holds, and its opacity is the game's to say. It has no frame of its own to move.

    if not info.warning and key:IsShown() and Passage.Moves() then move(key, lasts) end
end

local handle

DC.OnCast(function(line, stream)
    if not (handle and Text.PowWords()) then return end
    local size, lasts = DC.Line(stream, false)
    if size then onBurst(line.frame, line.fs, size, lasts) end
end)

-- Whether PenUltimate UI draws them.
function Messages.On() return ns.ModuleOn("combattext") and Text.Get("notes") end

function Messages.Apply()
    local on = Messages.On()
    if handle then
        DC.Off(handle)
        handle = nil
        for fs in pairs(bursts) do off(fs) end
        for fs, was in pairs(dressed) do DC.TheirLetters(fs, was[1], was[2]) end
        wipe(dressed)
    end
    if on then handle = DC.Paint(paint) end
    ns.ReadyWords.Apply(on)
end

-- The settings a message is drawn with. The others are the numbers' own.
local READS = { enabled = true, notes = true, words = true, noteSource = true, NoteColor = true, WarnColor = true, CritColor = true,
    WordBurstColor = true }

Daylight.Windows.OnSetting(function(scope, path)
    if scope == "PenUltimateUI" and type(path) == "string" and (path == "enabled" or READS[path:match("^combattext%.(%w+)")]) then Messages.Apply() end
end)
ns.me.On("Login", Messages.Apply)
