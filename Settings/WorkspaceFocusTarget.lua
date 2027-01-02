-- The focus target's page (docs/tasks/lane-look-focustarget.yaml): the target of target's (WorkspaceTargetTarget.lua) on
-- Player.FocusTarget, its place read from the focus.

local _, ns = ...
if not ns.ready then return end

-- Shallan the Mage, whom the preview's focus is casting on.
local page = ns.WorkspaceTargetTarget.Page(ns.FocusTarget, { id = "focustarget", noun = "focus target", host = "focus",
    fixture = { UnitName = "Shallan", UnitLastName = "Davar", UnitClass = function() return "Mage", "MAGE" end,
        UnitIsPlayer = true, UnitReaction = 5, UnitPower = 7000, UnitPowerMax = 10000 } })

ns.Workspace.AddModule({
    id = "focustarget", label = "Focus target",
    enabled = "focustarget.enabled", switch = page.switch,
    subtitle = "PenUltimate UI's focus target in place of Daylight UI's",
    preview = page.preview, tabs = page.tabs,
})
