-- PenUltimate UI's focus (Study 042-A B Compact Engraved; docs/tasks/p2-secondary.yaml): the unit
-- factory on unit "focus", standing in for Daylight UI's focus frame while its switch is on. It
-- draws the 210 x 30 body unmirrored with the fill's hatch, the name on a rail over the body's
-- left end and the percent inside its right end (ns.Secondary), then the power lane and the
-- cast lane under it, as Daylight UI's focus shows power and an attached cast bar. The level and the
-- raid marker, leader crown and PvP flag (FrameIcons.lua) stand on the rail. No auras or portrait.
--
-- PLAYER_FOCUS_CHANGED swaps the unit; the game's unit watch hides the frame with no focus. Its
-- spot is its own mover, first where Daylight UI's focus frame stands.
--
-- Daylight UI has no stand-in for the focus's cast bar alone (API.STAND_INS 3.0). Its attached
-- bar is part of the focus frame and leaves with it; this cast bar draws while the frame holds
-- the focus and Daylight UI's bar sits inside it (castPiece false, castLeaves). A bar Daylight UI
-- places elsewhere stays Daylight UI's.
--
-- Its fill grows from Daylight UI's own end for the focus; its texts, power, predictions and
-- threat follow Daylight UI's focus settings until the player sets them here (Secondary.Follow).
-- Its threat is the player's on the focus, drawn as a stroke round the body.

local _, ns = ...
if not ns.ready then return end

local Player, Secondary, Daylight = ns.Player, ns.Secondary, ns.Daylight

-- 042-A's Focus fixture: 210 x 30 reference px, power and cast.
local SIZE = { w = 210, h = 30 }

local PROPS = {}
for _, p in ipairs(Secondary.PROPS) do PROPS[#PROPS + 1] = p end
for _, p in ipairs(Secondary.AGGRO_PROPS) do PROPS[#PROPS + 1] = p end

-- Daylight UI's focus shows its threat by default; its own choices win while PenUltimate UI's store
-- holds none (Secondary.Follow).
local defaults = Secondary.Defaults("B", SIZE.w, SIZE.h, { power = true, cast = true })
defaults.showThreat = true
local computed, follows = Secondary.Follow("focus", defaults, { showThreat = "showThreat", ["rail.level.on"] = "showLevel",
    levelColor = "levelColor", levelCustom = "levelCustom" }, {
    ["castSpell.show"] = "focusCastbar.spell.show", ["castTime.show"] = "focusCastbar.time.show",
    ["castTime.format"] = "focusCastbar.time.format" })
Secondary.RailName(computed, defaults)

local RAIL = Secondary.RailLevel("focus", defaults, computed, follows)

-- Daylight UI's focus cast bar leaves with the focus frame only while it is on and sits inside
-- the frame (focus-cast-placement). Any other place keeps Daylight UI's bar on screen.
local function castLeaves()
    return Daylight.Setting("UnitFrames", "focusCastbar.enabled") == true and Daylight.FocusCastAt() == "power"
end

Player.UNITS.focus = Player.Describe({
    name = "focus", unit = "focus", player = false, key = "focus", label = "PenUltimate UI focus",
    frameName = "PenUltimateUIFocusFrame", powerName = "PenUltimateUIFocusPowerBar", powerLabel = "PenUltimate UI focus power bar",
    piece = "focus", enabled = "focus.enabled", noun = "focus", swap = "PLAYER_FOCUS_CHANGED",
    watch = true, mirror = false, ownAmount = true, range = true, textV2 = Secondary.TEXT,
    daylightMover = "unitframes.focus", railLayout = RAIL, material = Secondary.Material,
    fill = Secondary.FillFrom("focus", "right"), follows = follows, healthText = true, ownMover = true,
    aggro = Secondary.Aggro, threat = "mob",
    castPiece = false, castLeaves = castLeaves, castWatch = { "focusCastbar.", "focus." }, castClock = true,
    castName = "PenUltimateUIFocusCastBar", castMover = "focus.cast",
    castLabel = "PenUltimate UI focus cast bar", castTest = "Focus cast bar",
    draws = { swing = false, cost = false, regen = false, druidMana = false, resting = false, combat = false,
        pvpTimer = false },
    unitEvents = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
        "UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED",
        "UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "UNIT_FACTION", "UNIT_LEVEL" },
    events = { "PLAYER_ENTERING_WORLD", "PLAYER_FOCUS_CHANGED", "LOADING_SCREEN_DISABLED",
        "UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE", "PLAYER_REGEN_ENABLED" },
    props = PROPS,
    defaults = defaults,
    computed = computed,
})

-- The production focus. It ships off; focus.enabled turns it on (Options.lua).
Player.Focus = Player.New({ unit = "focus", key = "focus", standIn = true, mover = true, secure = true, spot = true,
    fade = true })
