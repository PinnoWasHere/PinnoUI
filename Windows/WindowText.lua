-- The words in Daylight UI's windows (Study 071): the Window font in place of Daylight UI's own, with no outline or shadow, in every
-- window built to its drawing (Style.WINDOW.drawn). Daylight UI writes a text's font again at each change of its own, so each is heard
-- (Daylight.Windows.OnFace) and dressed after it. A text's role sets its face and size (Style.WINDOW_TEXT); one with none is "body" at
-- the size Daylight UI gives it. Colors are the windows' own files'.

local _, ns = ...
if not ns.ready then return end

local Style, Media, DW, Windows = ns.Style, ns.Media, ns.Daylight.Windows, ns.Windows
local K = Windows.Kit
local Forbidden = ns.Daylight.Controls.Forbidden

local Text = {}
ns.WindowText = Text

local WEAK = { __mode = "k" }
local home = setmetatable({}, WEAK)                 -- text -> its window's id, or false in none of these
local within = setmetatable({}, WEAK)               -- a text's frame -> the same: its other texts are in that window too
local late = setmetatable({}, WEAK)                 -- text first written in a fight -> true: its parents are asked after it
local role = setmetatable({}, WEAK)                 -- text -> its role

local function wanted(id) return K.On() and K.Wanted(id) and K.Checked() end

-- The windows built to their drawing: DRAWN has a frame's global name -> the window's id until that frame is made, made the frame -> its id
-- from then on. Every text of Daylight UI's asks once, a raid's too. Daylight UI makes a window at its first opening and its texts after it,
-- so before that no text is in one, and a login's texts climb nothing.
local DRAWN, made = {}, {}
for name, id in pairs(Style.WINDOW.hosts) do
    if Style.WINDOW.drawn[id] then DRAWN[name] = id end
end

local function anyMade()
    for name, id in pairs(DRAWN) do
        local f = _G[name]
        if type(f) == "table" then made[f], DRAWN[name] = id, nil end
    end
    return next(made) ~= nil
end

local DEPTH = 16
local function climb(fs)
    if type(fs.GetParent) ~= "function" then return false end      -- a font object, which Daylight UI writes the same way
    if not anyMade() then return false end
    local p = fs:GetParent()
    for _ = 1, DEPTH do
        if type(p) ~= "table" or Forbidden(p) then break end
        if made[p] or within[p] then return made[p] or within[p] end
        p = p:GetParent()
    end
    return false
end

-- A nameplate's text can be written in a fight and be forbidden after it: the client forbids all that is on a plate it gives a unit it keeps
-- from addons. Such a text is in no window.
local function homeOf(fs)
    if home[fs] == nil then
        if Forbidden(fs) then
            home[fs] = false
            return false
        end
        if InCombatLockdown() then
            late[fs] = true
            K.Owe()
            return false
        end
        local at = type(fs.GetParent) == "function" and fs:GetParent() or nil
        local id = at and within[at]
        if id == nil then
            local ok, found = DW.Guard(climb, fs)
            id = ok and found or false
            if at then within[at] = id end
        end
        home[fs] = id
    end
    return home[fs]
end

local files, filesAt = {}, nil                      -- a role's spec -> its font file, read once a frame

local function fileOf(t)
    local now = GetTime()
    if filesAt ~= now then
        wipe(files)
        filesAt = now
    end
    local file = files[t]
    if not file then
        file = t.font and Media.FontFile(t.font) or Media.WindowFile(t.face)
        files[t] = file
    end
    return file
end

DW.OnFace(function(fs)
    local id = homeOf(fs)
    if not (id and wanted(id)) then return end
    local t = Style.WINDOW_TEXT[role[fs] or "body"]
    DW.TextFace(fs, fileOf(t), t.size)
end)

-- Gives text fs a role. True when it is a new one, so its place may need another look.
function Text.Role(fs, name)
    if type(fs) ~= "table" or role[fs] == name then return false end
    role[fs] = name
    if home[fs] then DW.OwnFace(fs) end
    return true
end

-- Gives each text of list its role (text -> name). True when one is new.
function Text.Roles(list)
    local fresh = false
    for fs, name in pairs(list) do fresh = Text.Role(fs, name) or fresh end
    return fresh
end

local function owed(fs)
    if homeOf(fs) then DW.OwnFace(fs) end
end

local was = {}                                      -- window id -> the font file its words had at the last Sync, or false

-- Every text of a window that went on or off, or whose font changed, written again.
function Text.Sync()
    filesAt = nil
    if next(late) and not InCombatLockdown() then
        local list = late
        late = setmetatable({}, WEAK)
        for fs in pairs(list) do DW.Guard(owed, fs) end
    end
    local moved
    local file = K.On() and K.Checked() and Media.WindowFile("body") or false
    for id in pairs(Style.WINDOW.drawn) do
        local now = file and K.Wanted(id) and file or false
        if now ~= (was[id] or false) then
            moved = moved or {}
            was[id], moved[id] = now, true
        end
    end
    if not moved then return end
    for fs, id in pairs(home) do
        if moved[id] then DW.OwnFace(fs) end
    end
end
