-- The Tooltips page: the switch, and Daylight UI's own rows for what a tooltip says and where it stands. A tooltip's border and background
-- are Global appearance's (D42). The switch is PenUltimate UI's own setting through Daylight.SetOwn. Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Theirs = ns.Workspace, ns.Controls, ns.WorkspaceTheirs

local function on() return ns.IsOn("tooltips.enabled") end

local function set(v)
    ns.Tooltips.Migrate()
    ns.Daylight.SetOwn("tooltips.enabled", v)
    Workspace.Refresh()
end

local function switch(parent)
    local default = ns.DEFAULTS.tooltips.enabled
    local function why() return ns.Compat.Why("tooltips") end
    return Controls.Check(parent, { label = "PenUltimate UI tooltip border", disabled = function() return why() ~= nil end, reason = why,
        desc = "Daylight UI's tooltips take the thin border PenUltimate UI's windows wear: the Rich cards, Simple "
            .. "and Very simple tooltips, compare tooltips and the fight's pill. Only the border changes, "
            .. "and the background reaches out to it; the corners, shadow, text, rows, bars and light stay "
            .. "Daylight UI's. Its color and size are set in Global appearance. Needs PenUltimate UI windows on. Off gives Daylight UI's border back.",
        get = on, set = function(v) set(v == true) end,
        reset = { isDefault = function() return on() == default end, run = function() set(default) end } })
end

local CARDS = "Tooltip.tooltip"
local function section(id, label, cards)
    return { id = id, label = label, rows = Theirs.Rows(nil, cards), specimen = ns.WorkspaceTooltipPreview.Draw,
        specimenHeight = ns.WorkspaceTooltipPreview.Height }
end

Workspace.AddModule({
    id = "tooltips", label = "Tooltips",
    enabled = "tooltips.enabled", switch = switch,
    subtitle = "The windows' border on Daylight UI's tooltips",
    tabs = { section("style", "Style and place", { { CARDS, "Style", "Placement", "Size", "Look", "Hiding" } }),
        section("shows", "What cards show", { { CARDS, "Card pieces", "Card header", "Player and creature lines", "Item and spell lines",
            "Health bar", "Other addons", Theirs.REST,
            notes = { ["Card pieces"] = "What each Rich card shows." } } }) },
    preview = { note = "tooltip", parts = ns.WorkspaceTooltipPreview.PARTS },
    needs = { "windows.enabled", "windows" },
})
