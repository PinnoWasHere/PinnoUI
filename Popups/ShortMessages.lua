-- The short messages of Daylight UI's combat text, such as a spell that is ready or low health, in PinnoUI's comic letters (Study 096, C).
--
-- Daylight UI still decides what is said, where, how large and for how long. This gives each line it draws the letters and the color, and
-- has it pop up and swell away. The words may be hidden from addons, so nothing here reads or measures them.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Media, Passage, Text = ns.Daylight, ns.Style, ns.Render, ns.Media, ns.Passage, ns.CombatText
local DC, S = Daylight.CombatText, Style.COMBAT_TEXT
local M = S.note

local Messages = {}
ns.ShortMessages = Messages

-- Daylight UI's kinds of message -> how PinnoUI colors them. One not named here, such as mana gained, keeps its color and has no movement:
-- it may come many times a second.
local KINDS = { proc = "note", other = "note", buff = "note", combat = "note", rep = "note", honor = "note", low = "warn", debuff = "warn" }

-- The color of a message, "note" or "warn".
function Messages.Color(how)
    if how == "warn" then return Text.Get("WarnColor") end
    return Text.Get("noteSource") == "custom" and Text.Get("NoteColor") or Style.Accent()
end

-- Text fs in the comic letters, size units high. Daylight UI gives its texts a plain font, which no family replaces, so this is one too. In a
-- language the letters cannot draw, fs keeps the font it has.
function Messages.Letters(fs, size)
    if not Render.Speaks(S.face) then return end
    Render.FontFace(fs, Media.FontFile(S.face), size, S.drawn.ink.outline)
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

local dressed = {}                  -- the texts in PinnoUI's letters -> what puts Daylight UI's back: { stream, critical }

-- What a warning says of itself when it was drawn before PinnoUI asked to paint.
local WARNING = { kind = "low", stream = "notes", warning = true }

-- A line just made has no info: it says nothing yet. A warning is its own text.
local function paint(key, parts, info)
    info = info or key == parts.text and WARNING
    if not info then return end
    local fs, how = parts.text, KINDS[info.kind]
    local size, lasts = DC.Line(info.stream, info.crit)
    if not (fs and size) then return end
    local was = dressed[fs] or {}
    was[1], was[2] = info.stream, info.crit
    dressed[fs] = was
    Messages.Letters(fs, size)
    if not how then return end
    Render.TextColor(fs, Messages.Color(how))
    for _, name in ipairs({ "tick", "rule", "flare" }) do
        if parts[name] then parts[name]:Hide() end
    end

    -- A warning stays up for as long as it holds, and its opacity is the game's to say. It has no frame of its own to move.

    if not info.warning and key:IsShown() and Passage.Moves() then move(key, lasts) end
end

local handle

function Messages.Apply()
    local on = ns.ModuleOn("combattext") and Text.Get("notes")
    if handle then
        DC.Off(handle)
        handle = nil
        for fs, was in pairs(dressed) do DC.TheirLetters(fs, was[1], was[2]) end
        wipe(dressed)
    end
    if on then handle = DC.Paint(paint) end
end

Daylight.Windows.OnSetting(function(scope, path)
    if scope == "PinnoUI" and type(path) == "string" and (path == "enabled" or path:find("^combattext%.")) then Messages.Apply() end
end)
ns.me.On("Login", Messages.Apply)
