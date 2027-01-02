-- PenUltimate UI's focus target (docs/DECISIONS.md D34; docs/tasks/lane-look-focustarget.yaml): who the focus is targeting, in place
-- of Daylight UI's Focus Target while its switch is on. It is the target of target's frame (TT.Frame) on unit "focustarget",
-- polled as that is, at Daylight UI's own settings for this frame until the player picks here.
--
-- The focus picking a new target (UNIT_TARGET on "focus") or the player picking a new focus (PLAYER_FOCUS_CHANGED) swaps the
-- unit. Its first spot is where the player put Daylight UI's, else beside the focus: PenUltimate UI's while that stands in, else
-- Daylight UI's.

local _, ns = ...
if not ns.ready then return end

local Player, Daylight = ns.Player, ns.Daylight

-- From the focus's right end and top, as the target of target stands from the Target's (380 - 348 and 3). Reference px.
local GAP, DOWN = 32, 3

ns.FocusTarget = ns.TargetTarget.Frame({
    key = "focustarget", host = function() return Player.Focus end,
    at = function(w) return { x = w + GAP, y = DOWN } end,
    elsewhere = function()
        if not Player.Focus.StoodIn() then return Daylight.FocusSpot() end
    end,

    -- A store that has had its first spot goes beside the focus on a reset.

    first = function(s)
        if not s.inherited then return Daylight.Mover.Saved("unitframes.focustarget") end
    end,
    describe = {
        label = "PenUltimate UI focus target", frameName = "PenUltimateUIFocusTargetFrame",
        powerName = "PenUltimateUIFocusTargetPowerBar", powerLabel = "PenUltimate UI focus target power bar",
        noun = "focus target", swap = "PLAYER_FOCUS_CHANGED", swapOn = { UNIT_TARGET = "focus" },
        caption = "FOCUS TARGET", fill = ns.Secondary.FillFrom("focustarget", "right"),
        events = { "PLAYER_ENTERING_WORLD", "PLAYER_FOCUS_CHANGED", "LOADING_SCREEN_DISABLED" },
    },
})
Player.FocusTarget = ns.FocusTarget.inst
