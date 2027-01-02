-- The pet's page (docs/tasks/p2-secondary.yaml): its switch, size, scale and place, and every
-- layer it draws, each with its color, opacity and size: the body, the texts, the power lane
-- and the happiness cue. The rows are the secondary frames' (WorkspaceSecondary.lua) on
-- Player.Pet. Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Player, WS = ns.Workspace, ns.Player, ns.WorkspaceSecondary
local inst = Player.Pet

local P = WS.Binder(inst)
local B = P.B

-- Reset position waits for a fight's end and rests while the mover is locked (or its lock cannot be read).
local function fixed() return P.missing() or InCombatLockdown() or WS.Locked(inst) end

local SWITCH = { "pet.enabled", "PenUltimate UI pet",
    "PenUltimate UI's pet in place of Daylight UI's. Off gives Daylight UI's back as it was." }

local general = B.rows(WS.General(P, SWITCH[1], SWITCH[2], SWITCH[3],
    { { WS.ResetPosition(P, fixed) } }))

local text = {}
for _, part in ipairs({ WS.PercentRows(P), WS.NameRows(P) }) do
    for _, row in ipairs(part) do text[#text + 1] = row end
end

-- A hunter pet's mood beside the body: its face's size and place, a color per mood and its opacity.
local happiness = B.rows({
    "Happiness",
    { B.check("Show happiness", "happiness.on"), P.ref("Happiness size (px)", "happiness.size", 4, 40, 0.5),
        P.ref("Happiness gap (px)", "happiness.gap", 0, 40, 0.5) },
    { P.ref("Happiness X", "happiness.x", -200, 200, 1), P.ref("Happiness Y", "happiness.y", -200, 200, 1) },
    "Mood colors",
    { P.swatch("Unhappy color", "happiness.unhappy"), P.swatch("Content color", "happiness.content"),
        P.swatch("Happy color", "happiness.happy") },
    { P.opacity("Happiness opacity (%)", "happiness.alpha") },
})

-- The preview: 042-A's pet, Duskfang, a happy hunter pet with focus. A pet has no class to pick.
local draw, preview = WS.Preview(P, WS.Fixture({ UnitName = "Duskfang", UnitIsPlayer = false, UnitReaction = 5,
    UnitPowerType = function() return 2, "FOCUS" end, UnitPower = 45, UnitPowerMax = 100, happiness = 3, damage = 125 }))
Workspace.RaisePreviewCeil(draw)

Workspace.AddModule({
    id = "pet", label = "Pet",
    enabled = SWITCH[1], switch = WS.Switch(P, SWITCH[1], SWITCH[2], SWITCH[3]),
    subtitle = "PenUltimate UI's pet in place of Daylight UI's",
    preview = { states = true, instance = preview,
        parts = WS.Parts("pet", preview), desc = "A fixture pet, never your own." },
    tabs = {
        { id = "general", label = "General", rows = general, specimen = draw },
        { id = "body", label = "Health", rows = B.rows(WS.Body(P)), specimen = draw, actions = B.actions("health") },
        { id = "predict", label = "Predictions", rows = B.rows(WS.PredictionRows(P)), specimen = draw },
        { id = "text", label = "Text", rows = B.rows(text), specimen = draw, actions = B.actions("text") },
        { id = "power", label = "Power", rows = B.rows(WS.PowerRows(P)), specimen = draw, actions = B.actions("power") },
        { id = "happiness", label = "Happiness", rows = happiness, specimen = draw },
    },
})
