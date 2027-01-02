-- PenUltimate UI was called PinlineUI and then PinnoUI (docs/DECISIONS.md D37, D46), and Daylight UI saves a
-- plugin's settings and frame places under its name. This file brings what was saved under an old name to the
-- next one, in the order the names came, so settings from either end up here. It is first in the .toc: nothing
-- may read a setting before it.
--
-- Each profile is brought over once. What was saved under the old name stays there, so the old version still
-- finds it, and the old settings then say where they went (movedTo). A profile made from text or a backup of
-- an old name has settings without that mark, and Daylight UI hands it to Bring before it fills the defaults
-- (Former.lua).
--
-- While an addon of an old name still runs, it keeps the settings and this one stays off and asks to turn it off:
-- two at once would draw every frame twice, and what the old one saved later would be lost.

local _, ns = ...

local Renamed = {}
ns.Renamed = Renamed

local NAMES = { "PinlineUI", "PinnoUI", "PenUltimateUI" }

-- One change of name. starts: what a saved key or value that names the addon starts with (a mover, and a style or
-- panel), and what it starts with after the change.
local STEPS = {}
for i = 2, #NAMES do
    local old, new = NAMES[i - 1], NAMES[i]
    STEPS[i - 1] = { old = old, new = new,
        starts = { ["plugin." .. old .. "."] = "plugin." .. new .. ".", [old .. ":"] = new .. ":" } }
end

-- s under the new name, or nil when it does not name the addon.
local function renamed(s, step)
    if type(s) ~= "string" then return nil end
    for old, new in next, step.starts do
        if s:sub(1, #old) == old then return new .. s:sub(#old + 1) end
    end
    local folder, file = s:match("^(%a+\\AddOns\\)" .. step.old .. "(\\.+)$")   -- a file of ours
    if folder then return folder .. step.new .. file end
end

local function copy(v, step)
    if type(v) ~= "table" then return renamed(v, step) or v end
    local t = {}
    for k, x in next, v do t[renamed(k, step) or k] = copy(x, step) end
    return t
end

-- Whether t holds a key of the new name.
local function brought(t, step)
    for k in next, t do
        if type(k) == "string" then
            for _, new in next, step.starts do
                if k:sub(1, #new) == new then return true end
            end
        end
    end
    return false
end

-- Gives t and the tables in it the new names: a value is renamed, and a key is copied to its new name. A table
-- that already has a key of the new name keeps its own, unless old is true: then the old name's win.
local function rename(t, step, old)
    local keys, values = {}, {}
    local take = old or not brought(t, step)
    for k, v in next, t do
        local key = renamed(k, step)
        if key then
            if take then keys[key] = copy(v, step) end
        elseif type(v) == "table" then
            rename(v, step, old)
        else
            values[k] = renamed(v, step)
        end
    end
    for k, v in next, values do t[k] = v end
    for k, v in next, keys do t[k] = v end
end

local function bring(p, step, old)
    local mods = type(p.modules) == "table" and p.modules or {}
    local was = mods[step.old]
    if type(was) == "table" and was.movedTo == nil then
        local new = copy(was, step)
        was.replaced = mods[step.new]
        was.movedTo = step.new
        mods[step.new] = new
    end
    for _, t in next, { p.general, p.positions } do
        if type(t) == "table" then rename(t, step, old) end
    end
    for name, t in next, mods do
        if name ~= step.old and name ~= step.new and type(t) == "table" then rename(t, step, old) end
    end
end

-- p: one of Daylight UI's profiles. old: whether places of the old name replace those of the new one.
function Renamed.Bring(p, old)
    if type(p) ~= "table" then return end
    for _, step in ipairs(STEPS) do bring(p, step, old) end
end

local function bringAll(root, step)
    for _, p in next, type(root.profileData) == "table" and root.profileData or {} do
        local was = type(p) == "table" and type(p.modules) == "table" and p.modules[step.old]
        if type(was) == "table" and was.movedTo == nil then bring(p, step, true) end
    end

    -- The way back from the last switch of profiles (Profiles.lua), and what Daylight UI gives back at login.

    for _, c in next, type(root.characters) == "table" and root.characters or {} do
        if type(c) == "table" and type(c.pinlineProfile) == "table" then rename(c.pinlineProfile, step) end
    end
    if type(root.pluginHolds) == "table" then rename(root.pluginHolds, step) end

    -- The game reads the damage font once, before Daylight UI knows its pick, so Daylight UI has set the file it saved last.

    local font = renamed(root.damageFont, step)
    if font then
        if _G.DAMAGE_TEXT_FONT == root.damageFont then _G.DAMAGE_TEXT_FONT = font end
        root.damageFont = font
    end
end

-- Daylight UI's saved settings, every profile and character.
function Renamed.BringAll(root)
    if type(root) ~= "table" then return end
    for _, step in ipairs(STEPS) do bringAll(root, step) end
end

-- == An addon of an old name that still runs ==

-- The newest old name whose addon is turned on for this character, or nil.
local function running()
    for i = #NAMES - 1, 1, -1 do
        local name = NAMES[i]
        if C_AddOns.DoesAddOnExist(name) and C_AddOns.GetAddOnEnableState(name, UnitGUID("player")) > 0 then return name end
    end
end

-- The question waits for Daylight UI's setup guide, as its own reload questions do.
local function ask(DUI, name)
    local guide = DUI.Installer
    if guide and guide.HoldReload and guide.HoldReload(function() ask(DUI, name) end) then return end
    DUI.Widgets.Ask({
        key = "penultimateRenamed", title = "PenUltimate UI",
        text = ("%s is called PenUltimate UI now, and the old addon is still on. PenUltimate UI waits until it is off. "
            .. "Your settings and frame places come along."):format(name),
        yes = "Turn it off and reload", no = "Later", reload = true,
        onYes = function() for i = 1, #NAMES - 1 do C_AddOns.DisableAddOn(NAMES[i], UnitGUID("player")) end end,
    })
end

Renamed.waits = running()
local DUI = rawget(_G, "DaylightUI")
if not Renamed.waits then
    Renamed.BringAll(rawget(_G, "DaylightUIDB"))
elseif type(DUI) == "table" and DUI.RegisterEvent then
    DUI.RegisterEvent("PLAYER_LOGIN", function() C_Timer.After(3, function() ask(DUI, Renamed.waits) end) end)
end
