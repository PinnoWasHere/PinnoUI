-- PinnoUI was called PinlineUI (docs/DECISIONS.md, "The addon is called PinnoUI"), and Daylight UI saves a
-- plugin's settings and frame places under its name. This file brings what was saved under the old name to the
-- new one. It is first in the .toc: nothing may read a setting before it.
--
-- Each profile is brought over once. What was saved under the old name stays there, so the old version still
-- finds it, and the old settings then say where they went (movedTo). A profile made from text or a backup of
-- the old name has settings without that mark, and Daylight UI hands it to Bring before it fills the defaults
-- (Former.lua).

local _, ns = ...

local Renamed = {}
ns.Renamed = Renamed

local OLD, NEW = "PinlineUI", "PinnoUI"

-- What a saved key or value that names the addon starts with: a mover, and a style or panel.
local STARTS = { ["plugin." .. OLD .. "."] = "plugin." .. NEW .. ".", [OLD .. ":"] = NEW .. ":" }

-- s under the new name, or nil when it does not name the addon.
local function renamed(s)
    if type(s) ~= "string" then return nil end
    for old, new in next, STARTS do
        if s:sub(1, #old) == old then return new .. s:sub(#old + 1) end
    end
    local folder, file = s:match("^(%a+\\AddOns\\)" .. OLD .. "(\\.+)$")   -- a file of ours
    if folder then return folder .. NEW .. file end
end

local function copy(v)
    if type(v) ~= "table" then return renamed(v) or v end
    local t = {}
    for k, x in next, v do t[renamed(k) or k] = copy(x) end
    return t
end

-- Whether t holds a key of the new name.
local function brought(t)
    for k in next, t do
        if type(k) == "string" then
            for _, new in next, STARTS do
                if k:sub(1, #new) == new then return true end
            end
        end
    end
    return false
end

-- Gives t and the tables in it the new names: a value is renamed, and a key is copied to its new name. A table
-- that already has a key of the new name keeps its own, unless old is true: then the old name's win.
local function rename(t, old)
    local keys, values = {}, {}
    local take = old or not brought(t)
    for k, v in next, t do
        local key = renamed(k)
        if key then
            if take then keys[key] = copy(v) end
        elseif type(v) == "table" then
            rename(v, old)
        else
            values[k] = renamed(v)
        end
    end
    for k, v in next, values do t[k] = v end
    for k, v in next, keys do t[k] = v end
end

-- p: one of Daylight UI's profiles. old: whether places of the old name replace those of the new one.
function Renamed.Bring(p, old)
    if type(p) ~= "table" then return end
    local mods = type(p.modules) == "table" and p.modules or {}
    local was = mods[OLD]
    if type(was) == "table" and was.movedTo == nil then
        local new = copy(was)
        was.replaced = mods[NEW]
        was.movedTo = NEW
        mods[NEW] = new
    end
    for _, t in next, { p.general, p.positions } do
        if type(t) == "table" then rename(t, old) end
    end
    for name, t in next, mods do
        if name ~= OLD and name ~= NEW and type(t) == "table" then rename(t, old) end
    end
end

-- Daylight UI's saved settings, every profile and character.
function Renamed.BringAll(root)
    if type(root) ~= "table" then return end
    for _, p in next, type(root.profileData) == "table" and root.profileData or {} do
        local was = type(p) == "table" and type(p.modules) == "table" and p.modules[OLD]
        if type(was) == "table" and was.movedTo == nil then Renamed.Bring(p, true) end
    end

    -- The way back from the last switch of profiles (Profiles.lua), and what Daylight UI gives back at login.

    for _, c in next, type(root.characters) == "table" and root.characters or {} do
        if type(c) == "table" and type(c.pinlineProfile) == "table" then rename(c.pinlineProfile) end
    end
    if type(root.pluginHolds) == "table" then rename(root.pluginHolds) end

    -- The game reads the damage font once, before Daylight UI knows its pick, so Daylight UI has set the file it saved last.

    local font = renamed(root.damageFont)
    if font then
        if _G.DAMAGE_TEXT_FONT == root.damageFont then _G.DAMAGE_TEXT_FONT = font end
        root.damageFont = font
    end
end

Renamed.BringAll(rawget(_G, "DaylightUIDB"))
