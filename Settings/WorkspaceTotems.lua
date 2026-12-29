-- The Totems page (docs/tasks/totems-preview.yaml). Timers and Fade hold every setting Daylight UI has for its totem timers, edited
-- in place (Workspace.Consumed), with X and Y through its own mover. Look holds the layers PinnoUI draws round them, each with
-- its color, opacity and size (Daylight.SetOwn). Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style = ns.Workspace, ns.Controls, ns.Daylight, ns.Style
local S = Style.TOTEMS

local function changed() Workspace.Refresh() end

local function sameValue(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for i = 1, math.max(#a, #b) do if a[i] ~= b[i] then return false end end
    return true
end

-- One totems setting: get, set, and its reset mark back to the shipped default.
local function own(key)
    local path = "totems." .. key
    local function set(v) Daylight.SetOwn(path, v); changed() end
    local function default()
        local v = ns.DEFAULTS.totems[key]
        if type(v) == "table" then return { v[1], v[2], v[3] } end
        return v
    end
    return function() return ns.Get(path) end, set, {
        isDefault = function() return sameValue(ns.Get(path), default()) end,
        run = function() set(default()) end,
    }, Workspace.OwnKeep(path, changed)
end

local DT = Daylight.Totems

local function unavailable() return not DT.Available() end

local function reason() return "Daylight UI's Action Bars module must be on." end

-- Why no timer can show, or nil.
local function why()
    if unavailable() then return reason() end
    return not DT.On() and "Daylight UI's totem timers are off." or nil
end

local function switch(parent)
    local get, set, reset = own("enabled")
    return Controls.Check(parent, { label = "PinnoUI totem timers",
        desc = "Daylight UI's totem timers in a dark graphite housing, each with a strip and a faint glow in its "
            .. "element's color. Their order and times stay the game's, and a right click still destroys a totem. "
            .. "Off gives Daylight UI's look back.",
        get = function() return get() == true end, set = function(v) set(v == true) end,
        disabled = unavailable, reason = reason, reset = reset })
end

local function check(label, key, desc)
    return function(parent)
        local get, set, reset = own(key)
        return Controls.Check(parent, { label = label, desc = desc,
            get = function() return get() ~= false end, set = function(v) set(v == true) end, reset = reset })
    end
end

local function swatch(label, key, fallback, off)
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Swatch(parent, { label = label,
            get = function() local c = get() or fallback; return { c[1], c[2], c[3] } end,
            set = function(v) set({ v[1], v[2], v[3] }) end,
            disabled = off, keep = keep, reset = reset })
    end
end

local function percent(label, key, off)
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, min = 0, max = 100, step = 1, unit = "%", disabled = off,
            get = function() return (get() or 0) * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset })
    end
end

-- A size in physical px.
local function amount(label, key, lo, hi, off)
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, min = lo, max = hi, step = 1, unit = "px", disabled = off,
            get = function() return get() or lo end, set = set, keep = keep, reset = reset })
    end
end

local function noPigment() return not ns.Switch("totems.pigment", true) end

-- == Daylight UI's settings ==

local function theirs(key, label, kind, o)
    o = o or {}
    o.label, o.kind, o.reason = label, kind or "slider", o.reason or why
    return Workspace.Consumed("ActionBars", key, o)
end

local function whyTime()
    return why() or Daylight.Setting("ActionBars", "totemTimersShowTime") == false and "Show time left is off." or nil
end

local timersX, timersY, resetPosition = Workspace.MoverRows(DT.MOVER, { name = "Timers", why = why,
    desc = "The timers' center from the screen's center, as /pui unlock's X and Y. Never moved, they stand above Daylight UI's player frame. Pieces "
        .. "grouped with them follow once the number is entered or the slider let go." })

local timers = {

    -- The card's title carries the reason beside the switch that causes it.

    function()
        if unavailable() then return "What shows (" .. reason() .. ")" end
        return DT.On() and "What shows" or "What shows (Daylight UI's totem timers are off, so no totem shows one.)"
    end,
    { theirs("totemTimers", "Show totem timers", "toggle", { reason = function() return unavailable() and reason() or nil end }),
      theirs("totemTimersElements", "Color by element", "toggle") },
    { theirs("totemTimersSwipe", "Show the sweep", "toggle"), theirs("totemTimersShowTime", "Show time left", "toggle") },
    "Size and place",
    { theirs("totemTimersSize", "Size"), theirs("totemTimersGap", "Spacing") },
    { timersX, timersY, resetPosition },
    "Time left",
    { theirs("totemTimersTimePos", "Time left position", "dropdown", { reason = whyTime }),
      theirs("totemTimersTimeSize", "Time left text size", nil, { reason = whyTime }) },
    { theirs("media.font", "Button font", "dropdown", { fonts = true, reason = reason,
        desc = "Daylight UI has one font for the totem timers and every text on its action bars and Cooldown Manager." }) },
}

local FADE = "totemTimersFade."
-- In place of the rows, which Daylight UI hides while the timers fade with a group.
local function openFade(parent)
    return Controls.Action(parent, { label = "Open Daylight UI's Fade page", hidden = function() return DT.FadeGroup() == nil end,
        run = function() ns.WorkspaceNative.Open("fade") end })
end

local fade = {
    function()
        local g = DT.FadeGroup()
        return g and "Fade (The timers fade with the group " .. g .. ", which is set on Daylight UI's Fade page.)" or "Fade"
    end,
    { openFade },
    { theirs(FADE .. "opacity", "Opacity"), theirs(FADE .. "mode", "Visible", "dropdown"), theirs(FADE .. "alpha", "Faded opacity") },
    { theirs(FADE .. "mouseover", "Show on mouseover", "toggle"), theirs(FADE .. "target", "Show with a target", "toggle"),
      theirs(FADE .. "targetEnemy", "Only enemies", "toggle") },
    { theirs(FADE .. "delay", "Delay") },
}

-- == PinnoUI's layers ==

local look = {
    "Housing edge (over Daylight UI's element edge)",
    { swatch("Edge color", "edgeColor", S.edge), percent("Edge opacity (%)", "edgeAlpha"),
      amount("Edge size (px)", "edgeSize", 0, 6) },
    "Element strip (under the icon)",
    { check("Element strip", "pigment", "A strip under each icon in its element's colors. With Daylight UI's "
        .. "Color by element off, the strip takes the edge color and the glow goes."),
      percent("Strip opacity (%)", "pigmentAlpha", noPigment), amount("Strip height (px)", "pigmentSize", 1, 8, noPigment) },
}
for _, e in ipairs(S.elements) do
    look[#look + 1] = { swatch(e.label .. " color", e.key, e.lo), swatch(e.label .. " end color", e.key .. "End", e.hi) }
end
for _, row in ipairs({
    "Element glow (round the housing, in the element's color)",
    { percent("Glow opacity (%)", "glowAlpha"), amount("Glow size (px)", "glowSize", 0, 6) },
    { swatch("Fire glow color", "fireGlow", S.elements[1].lo), swatch("Earth glow color", "earthGlow", S.elements[2].lo) },
    { swatch("Water glow color", "waterGlow", S.elements[3].lo), swatch("Air glow color", "airGlow", S.elements[4].lo) },
    "Shadow",
    { swatch("Shadow color", "shadowColor", S.shadow), percent("Shadow opacity (%)", "shadowAlpha") },
    { amount("Shadow spread (px)", "shadowSpread", 0, 8), amount("Shadow drop (px)", "shadowDrop", 0, 8) },
}) do look[#look + 1] = row end

local rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end,
    changed = changed, set = function() end, defaults = {} }).rows

local tabs = {}
for i, t in ipairs({ { "timers", "Timers", timers }, { "look", "Look", look }, { "fade", "Fade", fade } }) do
    tabs[i] = { id = t[1], label = t[2], rows = rows(t[3]), specimen = ns.WorkspaceTotemsPreview.Draw }
end

Workspace.AddModule({
    id = "totems", label = "Totems",
    enabled = "totems.enabled", switch = switch,
    subtitle = "Daylight UI's totem timers above the player frame",
    off = function()
        if unavailable() then return "totemsNone" end
        return not DT.On() and "totemsOff" or nil
    end,
    tabs = tabs, preview = { note = "totems", parts = ns.WorkspaceTotemsPreview.PARTS },
})
