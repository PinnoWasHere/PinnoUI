-- The Druid bars page (docs/tasks/druid-bars-finish.yaml): PenUltimate UI's switch in the header, Daylight UI's own
-- settings for its druid form bars edited in place (Workspace.Consumed), and each layer PenUltimate UI draws on them,
-- with its color, opacity and size. X and Y are the detached stack's own mover in Daylight UI. Opening the page
-- writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style = ns.Workspace, ns.Controls, ns.Daylight, ns.Style
local S, DB, DP = Style.DRUID, Daylight.DruidBars, ns.WorkspaceDruidPreview

local function changed() Workspace.Refresh() end

local B = Workspace.ModuleBinder("druidBars", changed, ns.Druid.Migrate)

-- One druidBars setting: get, set, its reset mark back to the shipped default, its undo, and the source tag of one
-- Global appearance has.
local function own(key)
    if ns.Links.Of("druidBars", key) then return B.key(key) end
    local path = "druidBars." .. key
    local function set(v)
        ns.Druid.Migrate()
        Daylight.SetOwn(path, v)
        changed()
    end
    local function get() return ns.Get(path) end
    return get, set, Workspace.OwnReset(ns.DEFAULTS.druidBars[key], get, set), Workspace.OwnKeep(path, changed)
end

local function unavailable() return not DB.Available() end

local function reason() return "Daylight UI's Unit frames module must be on." end

local function switch(parent)
    local get, set, reset = own("enabled")
    return Controls.Check(parent, { label = "PenUltimate UI druid bars",
        desc = "Daylight UI's druid form bars in PenUltimate UI's look: one leaning border round the bars that stand together, each "
            .. "bar in its resource's colors with printed dots. Off gives Daylight UI's look back.",
        get = function() return get() == true end, set = function(v) set(v == true) end,
        disabled = unavailable, reason = reason, reset = reset })
end

-- A layer's color, size and place wait for its opacity, as they change nothing without it.
local function layered(key, make)
    local on = (key:match("^%l+") or "") .. "Alpha"
    if ns.DEFAULTS.druidBars[on] == nil then return make end
    return Workspace.ShownWhen(function() return Workspace.Over0(ns.Get("druidBars." .. on)) end, make)
end

local function swatch(label, key, fallback, off)
    return layered(key, function(parent)
        local get, set, reset, keep, source = own(key)
        return Controls.Swatch(parent, { label = label, source = source,
            get = function() local c = get() or fallback; return { c[1], c[2], c[3] } end,
            set = function(v) set({ v[1], v[2], v[3] }) end,
            disabled = off, keep = keep, reset = reset })
    end)
end

local function percent(label, key, desc)
    return function(parent)
        local get, set, reset, keep, source = own(key)
        return Controls.Slider(parent, { label = label, desc = desc, min = 0, max = 100, step = 1, unit = "%", source = source,
            get = function() return (get() or 0) * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset })
    end
end

-- A slider in physical px.
local function amount(label, key, lo, hi, step, desc)
    return layered(key, function(parent)
        local get, set, reset, keep, source = own(key)
        return Controls.Slider(parent, { label = label, desc = desc, min = lo, max = hi, step = step or 1, unit = "px", source = source,
            get = function() return get() or lo end, set = set, keep = keep, reset = reset })
    end)
end

local function dropdown(label, key, choices, desc)
    return function(parent)
        local get, set, reset = own(key)
        return Controls.Dropdown(parent, { label = label, desc = desc, choices = choices, get = get, set = set,
            reset = reset })
    end
end

local function notCustom() return ns.Get("druidBars.edgeSource") ~= "custom" end

local EDGE = function() return { { "resource", "Resource start color" }, { "class", "Class color" }, { "custom", "Custom" } } end

local function pairRows(name, key)
    local p = S.pairs[key]
    return { swatch(name .. " start color", key .. "Start", p[1]), swatch(name .. " end color", key .. "End", p[2]) }
end

-- == Daylight UI's settings ==

local function whyOff()
    if unavailable() then return reason() end
    return not DB.On() and "Daylight UI's druid form bars are off." or nil
end

local function theirs(key, label, kind, o)
    o = o or {}
    return Workspace.Consumed("UnitFrames", "druid." .. key, { label = label, kind = kind, desc = o.desc, fonts = o.fonts,
        reason = function() return whyOff() or o.reason end })
end

local LOOSE = "Only for bars detached from the player frame."

-- == Place ==

-- A detached stack moves out of a fight, while it is not locked in unlock mode.
local function whyFixed()
    local off = whyOff()
    if off then return off end
    if select(2, DB.Placing()) then return LOOSE end
    return nil
end

local barsX, barsY, resetPosition = Workspace.MoverRows(DB.MOVER, { name = "Druid bars", why = whyFixed,
    desc = "The bars' center from the screen's center, as /puui unlock's X and Y." })

-- == The page ==

local shows = {
    function() return DB.On() and "Daylight UI's bars" or "Daylight UI's bars (off: no druid bar shows until you turn them on here)" end,
    { theirs("enabled", "Show the druid form bars", "toggle") },
    "Which bars",
    { theirs("showMana", "Mana bar in a form", "toggle"), theirs("showRage", "Bear Form rage bar", "toggle"),
      theirs("showEnergy", "Cat Form energy bar", "toggle") },
    { theirs("showFormBar", "Current form's bar", "toggle"), theirs("furor", "Furor rank", "dropdown") },
}

local layout = {
    "Layout",
    { theirs("layout", "Druid form bars layout", "dropdown"), theirs("attach", "Detach the druid form bars", "toggle") },
    { theirs("growUp", "Druid form bars grow upward", "toggle", { reason = LOOSE }),
      theirs("reverseFill", "Druid form bars fill right to left", "toggle", { reason = LOOSE }) },
    "Size",
    { theirs("width", "Druid form bars width", "slider", { reason = "Under the player frame the bars are as wide as it is." }),
      theirs("height", "Druid form bars height"), theirs("spacing", "Druid form bars spacing") },
    { theirs("iconSize", "Form icon size") },
    "Place of detached bars",
    { barsX, barsY, resetPosition },
}

local look = {
    "Background",
    { swatch("Background color", "wellColor", S.well), percent("Background opacity (%)", "wellAlpha"),
      percent("Lean (%)", "lean", "How far the ends lean, across over down. 0 is upright.") },
    "Edge",
    { dropdown("Edge color", "edgeSource", EDGE, "Resource start color: the start color of the top bar inside the edge. "
          .. "Class color or Custom: one color on every bar."),
      swatch("Edge custom color", "edgeColor", Style.COMIC.ink, notCustom), percent("Edge opacity (%)", "edgeAlpha") },
    { amount("Edge thickness (px)", "edgeSize", 0, 8, 0.25) },
    "White line",
    { swatch("Line color", "lineColor", S.line), percent("Line opacity (%)", "lineAlpha"), amount("Line thickness (px)", "lineSize", 0, 4, 0.25) },
    "Fill (each row in its resource's colors, from the fill's start to its end)",
    { percent("Fill opacity (%)", "fillAlpha"), dropdown("Bar texture", "fillTexture", ns.Media.BarChoices),
      theirs("faintAlpha", "Druid form bars faint part opacity", "slider") },
    pairRows("Mana", "mana"),
    pairRows("Rage", "rage"),
    pairRows("Energy", "energy"),
    "Printed dots",
    { swatch("Dot color", "toneColor", S.tone), percent("Dot opacity (%)", "toneAlpha"), amount("Dot spacing (px)", "tonePitch", 2, 12, 0.5) },
    "Engraved texture",
    { swatch("Texture color", "hatchColor", S.hatch), percent("Texture opacity (%)", "hatchAlpha") },
    "Glow",
    { percent("Glow opacity (%)", "glowAlpha"), amount("Glow spread (px)", "glowSpread", 0, 6, 0.5),
      amount("Glow softness", "glowSoft", 0, 6, 0.5) },
    "Shadow",
    { swatch("Shadow color", "shadowColor", S.shadow), percent("Shadow opacity (%)", "shadowAlpha"),
      amount("Shadow drop (px)", "shadowDrop", 0, 8, 0.5) },
    { amount("Shadow spread (px)", "shadowSpread", 0, 6, 0.5), amount("Shadow softness", "shadowSoft", 0, 6, 0.5) },
}

local text = {
    "Numbers",
    { theirs("showText", "Druid form bars numbers", "toggle"), theirs("textFormat", "Druid form bars number format", "dropdown") },
    "Names",
    { theirs("showLabel", "Form names on the druid form bars", "toggle") },
    "Size and font",
    { theirs("textSize", "Druid form bars text size"), theirs("media.font", "Druid form bars font", "dropdown", { fonts = true }) },
}

local rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end,
    changed = changed, set = function() end, defaults = {} }).rows
-- The look Daylight UI gives the bars, while PenUltimate UI's is off.
local THEIRS = { { "UnitFrames.druidbars", "Look", "Border and shadow", shown = function() return not Workspace.ModuleOn("druidbars") end } }

local tabs = {}
for i, t in ipairs({ { "shows", "What shows", shows }, { "layout", "Layout", layout }, { "look", "Look", look }, { "text", "Text", text } }) do
    tabs[i] = { id = t[1], label = t[2], rows = ns.WorkspaceTheirs.Rows(rows(t[3]), t[1] == "look" and THEIRS or {}), specimen = DP.Draw, actions = t[1] == "look" and B.actions() or nil }
end

Workspace.AddModule({
    id = "druidbars", label = "Druid bars", subtitle = "The rage, energy and mana of the forms you are not in",
    enabled = "druidBars.enabled", switch = switch,
    available = function() return not Daylight.Retail() end,   -- Daylight UI has no druid form bars there
    off = function() return DB.Available() and not DB.On() and "druidOff" or nil end,
    tabs = tabs, preview = { note = DP.NOTE, parts = DP.PARTS },
})
