-- The Totems page (docs/tasks/totems-preview.yaml). Timers and Fade hold every setting Daylight UI has for its totem timers, edited
-- in place (Workspace.Consumed), with X and Y through its own mover. Look holds the two looks and the layers PenUltimate UI draws, each with
-- its color, opacity and size (Daylight.SetOwn). Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style = ns.Workspace, ns.Controls, ns.Daylight, ns.Style
local S, PAPER = Style.TOTEMS, Style.AURA.paper

local function changed() Workspace.Refresh() end

-- One totems setting: get, set, and its reset mark back to the shipped default.
local function own(key)
    local path = "totems." .. key
    local function set(v) Daylight.SetOwn(path, v); changed() end
    local function get() return ns.Get(path) end
    return get, set, Workspace.OwnReset(ns.DEFAULTS.totems[key], get, set), Workspace.OwnKeep(path, changed)
end

local DT = Daylight.Totems

-- Retail's timers are any summon's, and Daylight UI gives them no element there.
local ELEMENTS = not Daylight.Retail()

local function unavailable() return not DT.Available() end

local function reason() return "Daylight UI's Action Bars module must be on." end

-- Why no timer can show, or nil.
local function why()
    if unavailable() then return reason() end
    return not DT.On() and "Daylight UI's totem timers are off." or nil
end

local function switch(parent)
    local get, set, reset = own("enabled")
    return Controls.Check(parent, { label = "PenUltimate UI totem timers",
        desc = "Daylight UI's totem timers in PenUltimate UI's look" .. (ELEMENTS and ", each in its element's color" or "") .. ". Their order and times stay the "
            .. "game's, and a right click still destroys a totem. "
            .. "Off gives Daylight UI's look back.",
        get = function() return get() == true end, set = function(v) set(v == true) end,
        disabled = unavailable, reason = reason, reset = reset })
end

local function check(label, key, desc, off)
    return function(parent)
        local get, set, reset = own(key)
        return Controls.Check(parent, { label = label, desc = desc,
            get = function() return get() ~= false end, set = function(v) set(v == true) end, disabled = off, reset = reset })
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

-- A size in physical px, or in unit with k of them to the setting's 1.
local function amount(label, key, lo, hi, off, step, unit, k)
    k = k or 1
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, min = lo, max = hi, step = step or 1, unit = unit or "px", disabled = off,
            get = function() return (get() or lo / k) * k end, set = function(v) set(v / k) end, keep = keep, reset = reset })
    end
end

-- A size in shares of the icon's width.
local function share(label, key, lo, hi, step, off) return amount(label, key, lo, hi, off, step, "%", 100) end

local function dropdown(label, key, choices, desc)
    return function(parent)
        local get, set, reset = own(key)
        return Controls.Dropdown(parent, { label = label, desc = desc, choices = choices, get = get, set = set, reset = reset })
    end
end

local LOOKS = function() return { { "paper", "Paper tags" }, { "graphite", "Graphite housing" } } end

local function paper() return ns.Get("totems.look") == "paper" end
local function notPaper() return not paper() end
local function noInk() return notPaper() or Daylight.Setting("ActionBars", "totemTimersSwipe") == false end
local function noPigment() return paper() or not ns.Switch("totems.pigment", true) end

-- == Daylight UI's settings ==

local function theirs(key, label, kind, o)
    o = o or {}
    o.label, o.kind, o.reason = label, kind or "slider", o.reason or why
    return Workspace.Consumed("ActionBars", key, o)
end

local function whyTime()
    return why() or Daylight.Setting("ActionBars", "totemTimersShowTime") == false and "Show time left is off."
        or ns.ModuleOn("totems") and paper() and "Paper tags put the time on the tag and size it with the timer." or nil
end

local timersX, timersY, resetPosition = Workspace.MoverRows(DT.MOVER, { name = "Timers", why = why,
    desc = "The timers' center from the screen's center, as /puui unlock's X and Y. Never moved, they stand above Daylight UI's player frame. Pieces "
        .. "grouped with them follow once the number is entered or the slider let go." })

local timers = {

    -- The card's title carries the reason beside the switch that causes it.

    function()
        if unavailable() then return "What shows (" .. reason() .. ")" end
        return DT.On() and "What shows" or "What shows (Daylight UI's totem timers are off, so no totem shows one.)"
    end,
    { theirs("totemTimers", "Show totem timers", "toggle", { reason = function() return unavailable() and reason() or nil end }),
      ELEMENTS and theirs("totemTimersElements", "Color by element", "toggle") or nil },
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
    return Controls.Action(parent, { label = "Open Global appearance, Fading", hidden = function() return DT.FadeGroup() == nil end,
        run = function() Workspace.Reveal({ page = "general", section = "fading" }) end })
end

local fade = {
    function()
        local g = DT.FadeGroup()
        return g and "Fade (The timers fade with the group " .. g .. ", which is set on Global appearance, Fading.)" or "Fade"
    end,
    { openFade },
    { theirs(FADE .. "opacity", "Opacity"), theirs(FADE .. "mode", "Visible", "dropdown"), theirs(FADE .. "alpha", "Faded opacity") },
    { theirs(FADE .. "mouseover", "Show on mouseover", "toggle"), theirs(FADE .. "target", "Show with a target", "toggle"),
      theirs(FADE .. "targetEnemy", "Only enemies", "toggle") },
    { theirs(FADE .. "delay", "Delay") },
}

-- == PenUltimate UI's layers ==

local function openEndings(parent)
    return Controls.Action(parent, { label = "When a totem runs out", text = "Choose the ending",
        desc = "How a timer goes when its totem does, with its speed and size.",
        run = function() Workspace.Reveal({ page = "general", section = "endings" }) end })
end

local function play(parent)
    local function still() return not ns.Passage.Moves() end
    return Controls.Action(parent, { label = "See both in the preview", text = "Play", disabled = still,
        reason = function() return "Motion is off on Global appearance, Scale and motion." end,
        desc = "The first totem above runs out, then a new one drops in.", run = function() ns.WorkspaceTotemsPreview.Play() end })
end

local animation = {
    "Animation",
    { amount("Drop in time (ms)", "paperEase", 0, 600, nil, 10, "ms"), openEndings },
    { play },
}

local look = {
    "Look",
    { dropdown("Totem icon look", "look", LOOKS, "Paper tags: a square icon in ink with its time on a tag under it, as the buffs have"
        .. (ELEMENTS and ", tag and rim in the element's color. Graphite housing: a dark edge with a strip and a faint glow in the element's color."
            or ". Graphite housing: a dark edge with a strip.")) },
    "Paper tags",
    { share("Tag height (% of the icon)", "paperTag", 20, 100, 1, notPaper), percent("Tag opacity (%)", "paperAlpha", notPaper),
      swatch("Tag text color", "paperText", PAPER.text, notPaper) },
    { swatch("Icon ink color", "paperInk", PAPER.ink, notPaper), share("Icon ink (% of the icon)", "paperLine", 0, 15, 0.5, notPaper),
      share(ELEMENTS and "Element rim (% of the icon)" or "Rim (% of the icon)", "paperRim", 0, 20, 0.5, notPaper) },
    { swatch("Closing ink color", "paperDrain", PAPER.drain, noInk), percent("Closing ink opacity (%)", "paperDrainAlpha", noInk) },
    ELEMENTS and "Element colors (the tag and rim, or the housing's strip, which runs to the end color)" or "Color",
    { swatch(ELEMENTS and "Color without an element" or "Tag and rim color", "paperColor", PAPER.color, notPaper) },
}
for _, e in ipairs(ELEMENTS and S.elements or {}) do
    look[#look + 1] = { swatch(e.label .. " color", e.key, e.lo), swatch(e.label .. " end color", e.key .. "End", e.hi, paper) }
end
local function add(rows) for _, row in ipairs(rows) do look[#look + 1] = row end end
add({
    "Housing edge (over Daylight UI's" .. (ELEMENTS and " element" or "") .. " edge)",
    { swatch("Edge color", "edgeColor", S.edge, paper), percent("Edge opacity (%)", "edgeAlpha", paper),
      amount("Edge size (px)", "edgeSize", 0, 6, paper) },
    (ELEMENTS and "Element strip" or "Strip") .. " (under the icon)",
    { check(ELEMENTS and "Element strip" or "Strip", "pigment", ELEMENTS and "A strip under each icon in its element's colors. "
        .. "With Daylight UI's Color by element off, the strip takes the edge color and the glow goes."
        or "A strip under each icon in the edge color.", paper),
      percent("Strip opacity (%)", "pigmentAlpha", noPigment), amount("Strip height (px)", "pigmentSize", 1, 8, noPigment) },
})
if ELEMENTS then add({
    "Element glow (round the housing, in the element's color)",
    { percent("Glow opacity (%)", "glowAlpha", paper), amount("Glow size (px)", "glowSize", 0, 6, paper) },
    { swatch("Fire glow color", "fireGlow", S.elements[1].lo, paper), swatch("Earth glow color", "earthGlow", S.elements[2].lo, paper) },
    { swatch("Water glow color", "waterGlow", S.elements[3].lo, paper), swatch("Air glow color", "airGlow", S.elements[4].lo, paper) },
}) end
add({
    "Shadow",
    { swatch("Shadow color", "shadowColor", S.shadow, paper), percent("Shadow opacity (%)", "shadowAlpha", paper) },
    { amount("Shadow spread (px)", "shadowSpread", 0, 8, paper), amount("Shadow drop (px)", "shadowDrop", 0, 8, paper) },
})

local rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end,
    changed = changed, set = function() end, defaults = {} }).rows

local tabs = {}
for i, t in ipairs({ { "timers", "Timers", timers }, { "look", "Look", look }, { "animation", "Animation", animation }, { "fade", "Fade", fade } }) do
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
