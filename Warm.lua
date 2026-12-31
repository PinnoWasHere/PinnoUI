-- Loads the settings window's art and fonts before Settings first opens. The client reads a file
-- when a region first names it and draws the region without it until then; a new font measures
-- 0 px. After login each file is loaded once, a few ms of work a frame and never in a fight, and
-- kept for the session by a 1 px region no screen shows. Settings opened sooner loads the rest at
-- once; in a fight it loads nothing early, since a stall there is worse than late art.

local _, ns = ...
if not ns.ready then return end

local Media, Render, Daylight = ns.Media, ns.Render, ns.Daylight

local Warm = {}
ns.Warm = Warm

Warm.BUDGET = 2       -- ms of loading a frame
Warm.ALPHA = 0.004    -- drawn, so the client loads it, and under one step of an 8 bit channel
Warm.SAMPLE = "Ag0"

-- files: art still to load. fonts: font keys still to load. held: { file or font = its region }.
local state = { held = {}, ms = 0, steps = 0 }
local host

-- The portraits the previews show, in the chosen collection: the player's class and the fixtures'
-- (WorkspacePlayer.FIXTURE, WorkspaceGroupPreview), and every class's smaller ones for the group frames and the meters' rows. The Portraits page
-- shows them while they are off.
local function secret(v) return issecretvalue and issecretvalue(v) == true end

local function portraits(out)
    local P = ns.Portrait
    if not P then return end
    local _, own = UnitClass("player")
    local collection = P.Get("collection")
    if issecretvalue and issecretvalue(own) then own = nil end
    local seen = {}
    for _, token in ipairs({ "SHAMAN", "PALADIN", "WARRIOR", "ROGUE", "MAGE", own }) do
        local file = Media.Portrait(collection, token)
        if file and not seen[file] then seen[file], out[#out + 1] = true, file end
    end
    for _, token in ipairs(Media.PORTRAIT_CLASSES) do
        for _, px in ipairs(Media.PORTRAIT_ICONS) do out[#out + 1] = Media.PortraitIcon(collection, token, px) end
    end
end

-- The eyes the previews open on: the player's class's, the sample target's and the boss's, and the sheet for hidden types. The AFK screen's shows the class's figure.
local function eyes(out)
    out[#out + 1] = Media.EYES .. "HUMANOID.tga"
    out[#out + 1] = Media.EyeFile("HIDDEN")
    if ns.Boss then out[#out + 1] = Media.EYES .. "BOSS.tga" end
    local _, own = UnitClass("player")
    if type(own) ~= "string" or secret(own) then return end
    if ns.Style.EYES.art[own] then out[#out + 1] = Media.EYES .. own .. ".tga" end
    if ns.Style.M028.classes[own] then out[#out + 1] = Media.FIGURES .. own .. ".tga" end
end

local function begin()
    if host then return end
    host = CreateFrame("Frame", nil, UIParent)
    host:SetPoint("BOTTOMLEFT")
    host:SetSize(1, 1)
    host:SetAlpha(Warm.ALPHA)
    state.files = Media.SettingsFiles()
    portraits(state.files)
    eyes(state.files)
    state.files[#state.files + 1] = Daylight.UnitIcons.MarkerFile()
    state.files[#state.files + 1] = Daylight.Combo.File()
    state.fonts = { Media.GENERAL, Media.GENERAL_NUMBERS, Media.HeadingKey() }
    for _, key in ipairs(Media.FONT_ORDER) do state.fonts[#state.fonts + 1] = key end
end

-- Loads the next file: fonts first, then art. False when none is left.
local function loadOne()
    local key = table.remove(state.fonts, 1)
    if key then
        local file = Media.FontFile(key)
        if not state.held[file] then
            local fs = Render.Text(host, "GameFontHighlightSmall")
            state.held[file] = fs
            fs:SetPoint("BOTTOMLEFT")
            Render.Font(fs, key, 14)
            fs:SetText(Warm.SAMPLE)
        end
        return true
    end
    local file = table.remove(state.files)
    if not file then return false end
    if not state.held[file] then state.held[file] = Render.Preload(host, file) end
    return true
end

-- Loads files for budget ms, or all of them without one. True once none is left.
local function load(budget)
    if state.done then return true end
    begin()
    local t0 = debugprofilestop()
    local more
    repeat more = loadOne() until not more or budget and debugprofilestop() - t0 >= budget
    state.ms, state.steps = state.ms + debugprofilestop() - t0, state.steps + 1
    state.done = not more
    return state.done
end

local driver = CreateFrame("Frame")
Warm.driver = driver

local function run()
    if state.done then return end
    driver:SetScript("OnUpdate", function(self)
        if InCombatLockdown() then
            self:SetScript("OnUpdate", nil)
            return Daylight.AfterCombat(run, "warm")
        end
        if load(Warm.BUDGET) then self:SetScript("OnUpdate", nil) end
    end)
end

-- Loads what is left now, for a window about to open. Nothing in a fight.
function Warm.Finish()
    if state.done or InCombatLockdown() then return end
    load()
    driver:SetScript("OnUpdate", nil)
end

-- What has been loaded (the Studio's settings-timing probe): each file's region, whether all are
-- loaded, and the ms and steps it took.
function Warm.State() return state end

driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_ENTERING_WORLD")
    run()
end)
