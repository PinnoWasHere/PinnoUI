-- PenUltimate UI's pet (Study 042-A C Quiet Chromatic; docs/tasks/p2-secondary.yaml): the unit factory
-- on unit "pet", standing in for Daylight UI's pet frame while its switch is on. It draws the
-- 148 x 24 square body in a graphite edge with the fill's hatch, the name and the percent inside
-- it (ns.Secondary), the power lane under it, and a hunter pet's happiness beside it. No cast
-- bar (Daylight UI's pet has none), auras or status icons.
--
-- UNIT_PET for the player swaps the unit; the game's unit watch hides the frame with no pet. Its
-- spot is its own mover, first where Daylight UI's pet frame stands.

local _, ns = ...
if not ns.ready then return end

local Player, Secondary, Style, Render, Geometry = ns.Player, ns.Secondary, ns.Style, ns.Render, ns.Geometry
local REF, HP = Player.REF, Style.PET_HAPPINESS

local function secret(v) return issecretvalue and issecretvalue(v) end

-- 042-A's Pet fixture: 148 x 24 reference px, power, no cast.
local SIZE = { w = 148, h = 24 }

-- == Happiness ==
--
-- Daylight UI's pet frame shows a hunter pet's mood (Happiness.lua; created on its pet frame at
-- Units.lua:1382), so a stand-in would lose it. The pet draws its own cue: a cut-out face in the
-- mood's color, gap px left of the body's left end and centered on it, with the game's mood and damage line on hover. Only a hunter pet
-- has a mood; any other pet shows none.

local A = "appearance"
local SHARE = { lo = 0, hi = 1 }
local OFFSET = { lo = -200, hi = 200 }
local PROPS = {
    { A, "happiness", "happiness.on", true, "switch" },
    { A, "happiness", "happiness.size", HP.size, { lo = 4, hi = 40 } },
    { A, "happiness", "happiness.gap", HP.gap, { lo = 0, hi = 40 } },
    { A, "happiness", "happiness.x", 0, OFFSET },
    { A, "happiness", "happiness.y", 0, OFFSET },
    { A, "happiness", "happiness.alpha", 1, SHARE },
}
for i, mood in ipairs(HP.MOODS) do
    PROPS[#PROPS + 1] = { A, "happiness", "happiness." .. mood, HP.colors[i], "color" }
end
for _, p in ipairs(Secondary.PROPS) do PROPS[#PROPS + 1] = p end

local Happiness = {}
ns.PetHappiness = Happiness

-- The pet's mood (1 unhappy, 2 content, 3 happy) and its damage percent, or nil when there is no
-- hunter pet or an answer is hidden (as Daylight UI's Happiness.Read: HasPetUI's second answer,
-- then C_PetInfo.GetPetHappiness).
function Happiness.Read(fx)
    if fx then return fx.happiness, fx.damage end
    local hasUI, info = rawget(_G, "HasPetUI"), rawget(_G, "C_PetInfo")
    if type(hasUI) ~= "function" or type(info) ~= "table" or type(info.GetPetHappiness) ~= "function" then return nil end
    local _, hunter = hasUI()
    if secret(hunter) or hunter ~= true then return nil end
    local mood, damage = info.GetPetHappiness()
    if secret(mood) or type(mood) ~= "number" or not HP.MOODS[mood] then return nil end
    if secret(damage) or type(damage) ~= "number" then damage = nil end
    return mood, damage
end

-- The game's mood line and damage line for mood, on the cue's tooltip. Its mood names are the
-- game's (GlobalStrings PET_HAPPINESS1 to 3).
local function tooltip(self)
    local mood, damage = Happiness.Read(self.fixture)
    local tip = rawget(_G, "GameTooltip")
    if secret(mood) or not mood or type(tip) ~= "table" then return end
    tip:SetOwner(self, "ANCHOR_RIGHT")
    local title = rawget(_G, "PET_HAPPINESS1")
    if mood == 2 then
        title = rawget(_G, "PET_HAPPINESS2")
    elseif mood == 3 then
        title = rawget(_G, "PET_HAPPINESS3")
    end
    local c = HP.colors[mood]
    tip:AddLine(type(title) == "string" and title or HP.MOODS[mood], c[1], c[2], c[3])
    local line = rawget(_G, "PET_DAMAGE_PERCENTAGE")
    if not secret(damage) and type(damage) == "number" and type(line) == "string" then
        local w = Style.TINT_WHITE
        tip:AddLine(line:format(damage), w[1], w[2], w[3])
    end
    tip:Show()
end

-- The cue as a part of instance I (Player.New's D.parts): made with the frame, placed with its
-- layout, read again on a new pet and on UNIT_HAPPINESS, let go with the frame.
function Happiness.New(I, o)
    local P = {}
    local cue, events

    local function build()
        if cue then return true end
        local f = I.Frame()
        if not (f and f.frame) then return false end
        cue = CreateFrame("Frame", nil, f.frame)
        cue:SetFrameLevel(f.text.layer:GetFrameLevel())

        cue:SetScript("OnEnter", tooltip)
        cue:SetScript("OnLeave", function()
            local tip = rawget(_G, "GameTooltip")
            if type(tip) == "table" then tip:Hide() end
        end)

        -- Hover only: clicks pass to the secure pet button under it. Set after the scripts, which turn clicks on.

        cue:SetMouseMotionEnabled(true)
        cue:SetMouseClickEnabled(false)
        cue.fixture = o.fixture
        cue.faces = {}
        for i in ipairs(HP.MOODS) do
            cue.faces[i] = Render.TintedIcon(cue)
            cue.faces[i]:SetAllPoints(cue)
        end
        cue:Hide()
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", function() P.Refresh() end)
        return true
    end

    -- Paints the mood now, or hides the cue with none or the setting off.
    function P.Refresh()
        if not cue then return end
        local f, st = I.Frame(), I.Store()
        local mood = st["happiness.on"] ~= false and Happiness.Read(o.fixture) or nil
        if not (mood and f and f.px) then return ns.Passage.Frame(cue, false) end
        local k = f.px.k / REF
        local size = math.max(1, math.floor(st["happiness.size"] * k + 0.5))

        -- One mood's face fades into another's.

        for i, face in ipairs(cue.faces) do
            local key = HP.MOODS[i]
            Render.TintedIconPaint(face, key, size, st["happiness." .. key], st["happiness.alpha"])
            ns.Passage.Frame(face, i == mood)
        end
        ns.Passage.Frame(cue, true)
    end

    -- Beside the body's left end: gap px out, centered on the body, moved by x and y.
    function P.Layout()
        if not build() then return end
        local f, st = I.Frame(), I.Store()
        if not f.px then return end
        local k = f.px.k / REF
        local size = math.max(1, math.floor(st["happiness.size"] * k + 0.5))
        local dx = math.floor((st["happiness.x"] - st["happiness.gap"]) * k + 0.5)
        local dy = math.floor(st["happiness.y"] * k + 0.5)
        cue:SetSize(Geometry.Px(f.frame, size), Geometry.Px(f.frame, size))
        cue:ClearAllPoints()
        cue:SetPoint("RIGHT", f.health, "LEFT", Geometry.Px(f.frame, dx), Geometry.Px(f.frame, dy))
        P.Refresh()
    end

    function P.Start()
        if not build() then return end

        -- A client without the event refuses to register it; the cue then reads on a new pet only.

        if not o.fixture and events then ns.Daylight.RegisterOptional(events, "UNIT_HAPPINESS") end
        P.Layout()
    end

    function P.Swap() P.Refresh() end

    function P.Stop()
        if events then events:UnregisterAllEvents() end
        if cue then cue:Hide() end
    end

    function P.Cue() return cue end
    return P
end

-- Daylight UI's pet shows its mood by default; its own choices win while PenUltimate UI's store holds
-- none (Secondary.Follow).
local defaults = Secondary.Defaults("C", SIZE.w, SIZE.h, { power = true })
defaults["happiness.on"] = true
local computed, follows = Secondary.Follow("pet", defaults, { ["happiness.on"] = "happiness" })

-- The pet is friendly: its pair is its reaction's, as Daylight UI colors it (UF.UnitColor).
Player.UNITS.pet = Player.Describe({
    name = "pet", unit = "pet", player = false, key = "pet", label = "PenUltimate UI pet",
    frameName = "PenUltimateUIPetFrame", powerName = "PenUltimateUIPetPowerBar", powerLabel = "PenUltimate UI pet power bar",
    piece = "pet", enabled = "pet.enabled", noun = "pet", swapOn = { UNIT_PET = "player" },
    watch = true, mirror = false, ownAmount = true, textV2 = Secondary.TEXT,
    daylightMover = "unitframes.pet", material = Secondary.Material, parts = { Happiness },
    fill = Secondary.FillFrom("pet", "right"), follows = follows, healthText = true, ownMover = true,
    draws = { cast = false, swing = false, cost = false, regen = false, druidMana = false, resting = false,
        combat = false, pvpTimer = false },
    unitEvents = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
        "UNIT_NAME_UPDATE", "UNIT_FLAGS", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED",
        "UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "UNIT_FACTION" },
    events = { "PLAYER_ENTERING_WORLD", "LOADING_SCREEN_DISABLED" },
    props = PROPS,
    defaults = defaults,
    computed = computed,
})

-- The production pet. It ships off; pet.enabled turns it on (Options.lua).
Player.Pet = Player.New({ unit = "pet", key = "pet", standIn = true, mover = true, secure = true, spot = true,
    fade = true })
