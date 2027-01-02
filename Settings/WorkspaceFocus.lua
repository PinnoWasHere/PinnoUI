-- The focus's page (docs/tasks/p2-secondary.yaml): its switch, size, scale and place, and every
-- layer it draws, each with its color, opacity and size: the body, its name rail, the texts, the
-- power lane and the cast lane. The rows are the secondary frames' (WorkspaceSecondary.lua) and
-- the cast bar's own (WorkspacePlayerTiming.Build) on Player.Focus. Opening the page writes
-- nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Player, WS = ns.Workspace, ns.Player, ns.WorkspaceSecondary
local inst = Player.Focus

local P = WS.Binder(inst)
local B = P.B

-- Reset position waits for a fight's end and rests while the mover is locked (or its lock cannot be read).
local function fixed() return P.missing() or InCombatLockdown() or WS.Locked(inst) end

local SWITCH = { "focus.enabled", "PenUltimate UI focus",
    "PenUltimate UI's focus in place of Daylight UI's. Off gives Daylight UI's back as it was." }

local general = B.rows(WS.General(P, SWITCH[1], SWITCH[2], SWITCH[3],
    { { WS.ResetPosition(P, fixed) } }))

local text = {}
for _, part in ipairs({ WS.PercentRows(P), WS.NameRows(P, "Name inside the body (with the rail off)") }) do
    for _, row in ipairs(part) do text[#text + 1] = row end
end

local timing = ns.WorkspacePlayerTiming.Build(ns.WorkspacePlayer.Facade(inst))

-- The player's threat on the focus: the stroke round the body, red on aggro, gold near pulling.
local threat = B.rows({
    "Threat",
    { B.check("Show threat", "showThreat"), P.swatch("Aggro color", "aggro.color"),
        P.swatch("Close to pulling color", "aggro.warn") },
    { P.opacity("Threat opacity (%)", "aggro.alpha"), P.ref("Threat thickness (px)", "aggro.size", 0, 8, 0.25),
        P.ref("Threat offset (px)", "aggro.offset", 0, 10, 0.25) },
})

-- The preview: 042-A's focus, Frostweaver the Mage, with mana, the sample cast and the player
-- holding aggro on it.
local draw, preview = WS.Preview(P, WS.Fixture({ UnitName = "Frostweaver", UnitLastName = "Hale",
    UnitClass = function() return "Mage", "MAGE" end, UnitIsPlayer = true, UnitReaction = 5, UnitPower = 6100,
    UnitPowerMax = 10000, UnitThreatSituation = 3, UnitDetailedThreatSituation = function() return true, 3, 100, 100, 5000 end,
    icons = ns.WorkspaceIcons.Sample({ marker = 4, leader = true, pvp = true, faction = "Alliance" }) }),
    { class = true, type = "player" })

-- Not raised: several of its sliders cost too many Lua instructions a redraw at the larger
-- scale (owner, 2026-12-31; the build thread's slider budgets, Threat opacity and Cast bar
-- sliders over their limit). Focus stays at native size until that cost is brought back down.

local parts = WS.Parts("focus", preview, ns.WorkspaceIcons.Places("focus", {
    rail = { page = "focus", section = "rail", row = "Name rail" },
    cast = { page = "focus", section = "cast", row = "Cast bar" },
}))

Workspace.AddModule({
    id = "focus", label = "Focus",
    enabled = SWITCH[1], switch = WS.Switch(P, SWITCH[1], SWITCH[2], SWITCH[3]),
    subtitle = "PenUltimate UI's focus in place of Daylight UI's",
    preview = { class = true, type = "player", states = true, instance = preview, parts = parts },
    tabs = {
        { id = "general", label = "General", rows = general, specimen = draw },
        { id = "body", label = "Health", rows = B.rows(WS.Body(P)), specimen = draw, actions = B.actions("health") },
        { id = "predict", label = "Predictions", rows = B.rows(WS.PredictionRows(P)), specimen = draw },
        { id = "rail", label = "Rail", rows = B.rows(WS.RailRows(P)), specimen = draw, actions = B.actions("rail") },
        { id = "text", label = "Text", rows = B.rows(text), specimen = draw, actions = B.actions("text") },
        { id = "power", label = "Power", rows = B.rows(WS.PowerRows(P)), specimen = draw, actions = B.actions("power") },
        { id = "threat", label = "Threat", rows = threat, specimen = draw },
        { id = "cast", label = "Cast bar", rows = timing.cast, specimen = draw, actions = timing.actions(ns.WorkspacePlayer.ONLY.v2) },
        { id = "icons", label = "Icons", rows = B.rows(ns.WorkspaceIcons.Rows("focus")), specimen = draw,
            preview = { class = true, states = true, instance = preview, parts = parts, lineup = "icons" } },
    },
})
