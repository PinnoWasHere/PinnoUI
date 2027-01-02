-- The AFK screen page (docs/tasks/afk-screen.yaml): its switch draws Daylight UI's AFK screen as a comic page. Whether the screen shows at all
-- is Daylight UI's own setting (Workspace.Consumed). Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight = ns.Workspace, ns.Controls, ns.Daylight
local DA = Daylight.Afk

local function changed() Workspace.Refresh() end
local function why() return ns.Compat.Why("afk") end

local function switch(parent)
    local path, default = "afk.enabled", ns.DEFAULTS.afk.enabled
    local function get() return ns.IsOn(path) end
    local function set(v)
        Daylight.SetOwn(path, v)
        changed()
    end
    return Controls.Check(parent, { label = "PenUltimate UI AFK screen", disabled = function() return why() ~= nil end, reason = why,
        desc = "Daylight UI's AFK screen as a comic page, with your class's figure behind your name. When it shows, what it says and what ends it "
            .. "stay Daylight UI's. Off gives Daylight UI's look back at once.",
        get = get, set = function(v) set(v == true) end,
        reset = { isDefault = function() return get() == default end, run = function() set(default) end } })
end

local function try(parent)
    return Controls.Action(parent, { label = "Show it now", run = DA.Try, disabled = function() return not DA.Available() or InCombatLockdown() end,
        reason = function() return InCombatLockdown() and "It never shows in a fight." or why() or "That module of Daylight UI's is off." end,
        desc = "Shows the AFK screen until you press a key." })
end

local shows = Workspace.Consumed("QoL", "afkScreen", { label = "Show an AFK screen", kind = "toggle",
    reason = function() return not Daylight.SettingInfo("QoL", "afkScreen") and "That module of Daylight UI's is off." or nil end })

local rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end, changed = changed, set = function() end,
    defaults = {} }).rows

Workspace.AddModule({
    id = "afk", label = "AFK screen", subtitle = "Daylight UI's AFK screen as a comic page",
    enabled = "afk.enabled", switch = switch,
    tabs = { { id = "screen", label = "Screen", rows = rows({ "Screen", { shows, try } }), specimen = ns.WorkspaceAfkPreview.Draw } },
    preview = { note = "afk", parts = ns.WorkspaceAfkPreview.PARTS },
})
