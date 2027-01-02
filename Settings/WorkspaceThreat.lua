-- The threat window's pages in the workspace, grouped by player intent as the meter's (settings
-- contract 7.11): Windows, Layout, Content, Appearance, Visibility. Placed by the owner's threat
-- sitting (docs/specs/threat-parity.md): layout, look and fade are PenUltimate UI's; when it slides
-- out, the pull line, its color and the name style are Daylight UI's settings, bound here. The
-- specimen is the real window on Daylight UI's threat sample. A control that has no effect in the
-- chosen look or placement is off, with its reason.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Threat, Panel, Style, Layout, Media, Daylight =
    ns.Workspace, ns.Controls, ns.Threat, ns.Panel, ns.Style, ns.Layout, ns.Media, ns.Daylight

local WT = {}
ns.WorkspaceThreat = WT

-- The specimen's rows: Daylight UI's threat sample (name, class, scaled %).
-- Three, yours first with your name and class (fourth field: yours), your number in the accent as the window draws it.
-- The fifth field marks the tank's row.
WT.FIXTURE = {
    { "Pinno", "SHAMAN", 100, true }, { "Kaladin", "WARRIOR", 84, nil, true }, { "Shallan", "MAGE", 70 },
}

-- Controls rest only while the settings cannot be stored. A window that is off still takes them (D15
-- Q4), and the first edit makes the store.
local st = Threat.Settings
local function missing() return Workspace.CannotStore(Threat.KEY) end
local function changed() Workspace.Refresh() end

local B = Workspace.Binder({ store = st, edit = Threat.Edit, raw = Threat.Saved, missing = missing, changed = changed, set = Threat.Set, redraw = Threat.Redraw,
    defaults = Threat.DEFAULTS, link = Threat.KEY })
local slider, stepper, dropdown, action, check, fadeSlider, fadeCheck, rows =
    B.slider, B.stepper, B.dropdown, B.action, B.check, B.fadeSlider, B.fadeCheck, B.rows

-- A control bound to one of Daylight UI's threat settings (one source of truth), with its
-- reset mark (public me.ResetSetting).
local function daylight(make, label, key, extra)
    return function(parent)
        local o = { label = label, disabled = function() return not Daylight.Available("threat") end,
            get = function() return Daylight.Threat.Setting(key) end,
            set = function(v) Daylight.Threat.Set(key, v); changed() end,
            reset = Workspace.DaylightReset("InfoPanel", "threat." .. key) }
        for k, v in pairs(extra or {}) do o[k] = v end
        return Controls[make](parent, o)
    end
end

local AUTO = function()
    return { { "group", "In a group or with a pet" }, { "tank", "When I'm the tank" }, { "off", "Every fight in a group" } }
end
local BARS = function() return { { "class", "Class color" }, { "level", "Threat standing" } } end
local FADES = function()
    return { { "never", "Never" }, { "ooc", "Out of combat" }, { "combat", "In combat" }, { "always", "Always" } }
end

local function moverKey() return Layout.MoverKey(Threat.KEY) end

-- A control made by make, live only while on() holds; while it does not, why says so.
local function when(make, on, why)
    return function(parent)
        local c = make(parent)
        c.o.disabled = function() return missing() or not on() end
        c.o.reason = function() if not missing() and not on() then return why end end
        return c
    end
end

local shownWhen, shownRows, joined = ns.WorkspaceMeter.ShownWhen, ns.WorkspaceMeter.ShownRows, ns.WorkspaceMeter.Joined

-- A color setting with its reset.
local function color(label, key)
    local get, set = B.bind(key)
    return function(parent)
        return Controls.Swatch(parent, { label = label, get = get, set = function(v) set({ v[1], v[2], v[3] }) end,
            keep = B.keep(key), hold = B.hold(key), source = B.source(key),
            disabled = missing, reset = B.reset(key) })
    end
end

local function opacity(label, key) return slider(label, key, 0, 100, 5, 100) end

-- When a setting has an effect, and why it has none otherwise. What the other window style draws is
-- not shown.
local function outlined() return st().windowStyle == "rail" end
local function panel() return not outlined() end
local function chromatic() return st().rowStyle == "chromatic" end
local function docked() return Threat.DOCKS[st().dock] == true end
local function free() return not docked() or Threat.Placement(st()).mode == "free" end
local function beside() return st().dock == "left" or st().dock == "right" end
local function tabbed() return docked() and st()["tab.on"] ~= false end
local CHROMATIC = "Full gradient rows draw this. Pick it under Row style."
local DOCKED = "A docked window uses this. Placement is Free window."
local FREE = "A free window uses this. A docked one takes its scale, and below its width too, from the meter window."
local BESIDE = "A window docked left or right uses this. Docked below, it takes the meter's width."
local TABBED = "The edge tab uses this. Turn on Edge tab, on a docked window."

-- PenUltimate UI's meter windows the window can dock to: Daylight UI's meter windows.
local function meterChoices()
    local out = {}
    for _, w in ipairs(Daylight.Meter.Windows()) do
        if w.kind == "meter" then out[#out + 1] = { w.id, w.name or w.id } end
    end
    if #out == 0 then out[1] = { "main", "Main" } end
    return out
end
local function manyMeters() return docked() and #meterChoices() > 1 end

local PLACEMENT = function()
    return { { "free", "Free window" }, { "left", "Docked left" }, { "right", "Docked right" }, { "below", "Docked below" } }
end
local PIGMENTS = function() return { { "class", "Class color" }, { "graphite", "Graphite" }, { "custom", "Custom" } } end

-- The module's switch, in the header and on its first page. Daylight UI's own switch for threat
-- goes with PenUltimate UI's, from this click alone (Daylight.SyncNativeSwitch; see
-- WorkspaceSecondary.lua's WS.Switch for the full reasoning).
local function switch(parent)
    return Controls.Check(parent, { label = "PenUltimate UI threat",
        get = function() return ns.IsOn("threat.enabled") end,
        set = function(v)
            v = v == true
            if v then Daylight.SyncNativeSwitch("threat", true) end
            Daylight.SetOwn("threat.enabled", v)
            if not v then Daylight.SyncNativeSwitch("threat", false) end
            changed()
        end,
        reset = Workspace.DaylightReset("PenUltimateUI", "threat.enabled") })
end

local window = rows({
    "Window",
    {
        function(parent)
            return Controls.Check(parent, { label = "Window shown", disabled = missing,
                get = function() return st().shown ~= false end,
                set = function(v) Threat.SetShown(v); changed() end,
                reset = { isDefault = function() return missing() or st().shown ~= false end,
                    run = function() Threat.SetShown(true); changed() end } })
        end,
    },
})

local layout = rows({
    "Size and scale",
    {
        when(slider("Width", "w", Threat.MIN_W, Threat.MAX_W), free, FREE),
        stepper("Rows", "rows", Threat.MIN_ROWS, Threat.MAX_ROWS),
        when(function(parent)
            return Controls.Slider(parent, { label = "Scale %", min = 50, max = 200, step = 5, disabled = missing,
                get = function() return Daylight.Mover.PieceScale(moverKey()) * 100 end,
                set = function(v) Daylight.Mover.SetPieceScale(moverKey(), v / 100); changed() end,
                keep = Workspace.ScaleKeep(moverKey, changed),
                reset = { isDefault = function() return math.abs(Daylight.Mover.PieceScale(moverKey()) - 1) < 1e-6 end,
                    run = function() Threat.ResetPart("scale"); changed() end } })
        end, free, FREE),
    },
    "Window",
    { dropdown("Window style", "windowStyle", ns.WorkspaceMeter.WINDOW_STYLES) },
    -- The dock (Study 038 A): free, or sliding out of a meter window's side or bottom.
    "Dock",
    {
        dropdown("Placement", "dock", PLACEMENT),
        when(dropdown("Dock to", "dockTo", meterChoices), manyMeters,
            "Pick a meter window to dock to. It needs more than one meter window and a docked placement."),
        when(slider("Docked width", "dockW", Threat.MIN_DOCK_W, Threat.MAX_DOCK_W), beside, BESIDE),
    },
    {
        when(slider("Slide time (ms)", "slideTime", 0, 1000, 10, 1000), docked, DOCKED),
        when(check("Edge tab", "tab.on"), docked, DOCKED),
        when(color("Tab color", "tab.color"), tabbed, TABBED),
    },
    { when(opacity("Tab opacity", "tab.alpha"), tabbed, TABBED) },
    "Header",
    { slider("Header height", "header", 12, 48), stepper("Padding", "pad", 0, 32) },
    "Rows",
    { dropdown("Row style", "rowStyle", ns.WorkspaceMeter.METER_ROW_STYLES) },
    { slider("Row height", "rowHeight", 8, 60), slider("Row spacing", "rowGap", 0, 12), slider("Track height", "trackHeight", 1, 20) },
    "Reset",
    {
        action("Reset position", function() Threat.ResetPart("position") end),
        action("Reset size", function() Threat.ResetPart("size") end),
        action("Reset scale", function() Threat.ResetPart("scale") end),
    },
})

local content = rows({
    "Rows",
    {
        Workspace.Consumed("InfoPanel", "threat.pullLine", { label = "Pull line", kind = "toggle" }),
        function(parent)
            return Controls.Dropdown(parent, { label = "Name style", choices = Daylight.Threat.NameStyles,
                get = Daylight.Threat.NameStyle, set = function(v) Daylight.Threat.SetNameStyle(v); changed() end,
                disabled = function() return #Daylight.Threat.NameStyles() == 0 end })
        end,
    },
})

-- Fonts offer PenUltimate UI's General font first; the name colors are Daylight UI's own (1.9ah).
local FONTS = function() return Media.FontChoices() end
local NUMBER_FONTS = function() return Media.FontChoices("numbers") end
local HEADING_FONTS = function() return Media.FontChoices("heading") end

local appearance = rows(joined({
    "Fonts",
    { dropdown("Row font", "font", FONTS), dropdown("Numbers font", "numberFont", NUMBER_FONTS),
        dropdown("Text outline", "outline", function() return Style.OUTLINES end) },
    { slider("Row text size", "textSize", 8, 32), slider("Value text size", "valueSize", 8, 32), check("Text shadow", "shadow") },
    { Workspace.Consumed("InfoPanel", "threat.nameColorBy", { label = "Name color", kind = "dropdown" }),
        Workspace.Consumed("InfoPanel", "threat.nameColor", { label = "Custom name color", kind = "color" }) },
    { dropdown("Header font", "titleFont", HEADING_FONTS), slider("Header text size", "titleSize", 8, 32),
        dropdown("Header capitals", "titleCase", function() return Style.CASES end) },
    "Colors",
    {
        dropdown("Bar color", "barColor", BARS),
        Workspace.Consumed("InfoPanel", "threat.pullColor", { label = "Pull line color", kind = "color" }),
    },
    "Header texts",
    { Workspace.Untagged(color("Title color", "title.color"), outlined), opacity("Title opacity", "title.alpha") },
    "Header line",
}, shownRows(outlined, {
    { check("Header line", "headRule.on"), color("Header line color", "headRule.color"),
        opacity("Header line opacity", "headRule.alpha") },
    { stepper("Header line size", "headRule.size", 0, 8) },
}), {
    "Textures",
    { dropdown("Bar texture", "material", Media.BarChoices) },
    -- Full Chromatic rows, as the meter's: the well under each row, the fill and the row text.
    "Row fill",
    {
        when(check("Row background", "well.on"), chromatic, CHROMATIC),
        when(color("Row background color", "well.color"), function() return chromatic() and st()["well.on"] ~= false end,
            "Full gradient rows with Row background on draw this."),
        when(opacity("Row background opacity", "well.alpha"), chromatic, CHROMATIC),
    },
    { check("Row fill", "fill.on"), when(opacity("Fill opacity", "fill.alpha"), chromatic, CHROMATIC),
        opacity("Row text opacity", "rowText.alpha") },
    { slider("Edge strength", "edge", 0, 100, 5, 100) },
    -- The outlined body, the meter's: each layer on, color, opacity and size.
    "Outlined window",
}, shownRows(outlined, {
    { check("Body", "body.on"), color("Body color", "body.color"), opacity("Body opacity", "body.alpha") },
    { check("Border", "border.on"), B.seal("Border color", "border.source", PIGMENTS),
        when(color("Custom border color", "border.color"), function() return st()["border.source"] == "custom" end,
            "The border uses this while Border color is Custom.") },
    { opacity("Border opacity", "border.alpha"), slider("Border size", "border.size", 0, 8, 0.25) },
    { check("Shadow", "shadow.on"), color("Shadow color", "shadow.color"), opacity("Shadow opacity", "shadow.alpha") },
    { stepper("Shadow softness", "shadow.softness", 0, 20) },
}), {
    "Accents",
}, shownRows(panel, {
    { slider("Main corner width", "reach", 0, 100, 1, 100), slider("Other corner width", "secondaryReach", 0, 100, 1, 100) },
    { slider("Main corner height", "primaryV", 0, 60), slider("Other corner height", "secondaryV", 0, 60) },
    { slider("Main corner thickness", "cornerWeight", 1, 8), slider("Other corner thickness", "cornerWeight2", 1, 8) },
}), {
    "Opacity",
    {
        slider("Overall", "overall", 0, 100, 5, 100),
        shownWhen(panel, slider("Background", "background", 0, 100, 5, 100)),
        shownWhen(function() return panel() or not chromatic() end, slider("Inner lines", "support", 0, 100, 5, 100)),
    },
    { shownWhen(panel, slider("Accents", "architecture", 0, 100, 5, 100)) },
}))

local visibility = rows({
    "Show",
    { daylight("Dropdown", "Slide out", "auto", { choices = AUTO }) },
    "Fade",
    {
        function(parent)
            local get, set = B.fadeBind("mode")
            return Controls.Dropdown(parent, { label = "Fade", choices = FADES, get = get, set = set, disabled = missing })
        end,
        fadeSlider("Opacity %", "opacity", 0, 100, 5, 100),
        fadeSlider("Faded opacity %", "alpha", 0, 100, 5, 100),
    },
    { fadeCheck("Show on mouseover", "mouseover"), fadeCheck("Show with a target", "target"),
      fadeCheck("Only enemies", "targetEnemy", "target") },
    { fadeSlider("Delay (s)", "delay", 0, 10, 0.5) },
})

-- == Specimen ==

local specimen

-- The specimen's options at width pw and height ph (px) and local scale s: the window's own
-- (Threat.SizesFor) in the strip's size, and its outlined body's layout.
local function specimenOptions(S, s, pw, ph)
    local o, g = Threat.SizesFor(S, s)
    o.w, o.h = pw, ph
    return o, g
end

-- The strip height (px) that shows every fixture row under the header, on the panel or the
-- outlined body.
local function specimenHeight(s)
    local o, g = specimenOptions(st(), s, 1, 1)
    local need = Workspace.SpecimenNeed(o, #WT.FIXTURE, s)
    if g then need = need - ns.Construct.PanelTop(o.preset, o) + g.contentTop end
    return need
end
WT.SpecimenHeight = specimenHeight

-- A threat window of sample rows in frame parent, named title.
function WT.NewSample(parent, title)
    local p = Panel.New({ parent = parent, title = title, noDrag = true, sample = true, w = 200, h = 80 })
    p.frame:EnableMouse(false)
    return p
end

-- Draws sample specimen as the threat window with settings S would look, w x h px at local scale s, with rows as WT.FIXTURE has them.
-- Returns its size in px.
function WT.DrawSample(specimen, S, s, w, h, rows)
    local o, g = specimenOptions(S, s, w, h)
    Threat.Shell(specimen, S, s, o, g)
    local fit = math.min(#rows, Panel.RowsThatFit(specimen) + 1)
    local ink = Panel.RowTextAlpha(specimen)
    for i = 1, fit do
        local r = rows[i]
        local tc, vc = ns.Meter.TextColors("threat", r[2])
        local c, stops = Threat.RowColors(S, r[2], r[3], false)
        Panel.SetRow(specimen, i, r[3], 100 * 1.3, r[1], ("%d%%"):format(r[3]), c, stops, tc, vc)
        if r[4] then ns.Render.TextColor(specimen.rows[i].value, Style.PANEL.accent, ink) end
    end
    Panel.HideRowsFrom(specimen, fit)

    -- The pull line and the tank mark, drawn by the live window's builder from the same settings:
    -- the line at the pull's share of the bars (Daylight UI's pull line setting), the mark on the
    -- tank's row.
    if not specimen.marks then
        specimen.marks = ns.Render.NewView(specimen.content, { id = "pull", level = specimen.content:GetFrameLevel() + 5 })
    end
    local so = specimen.o
    local tank
    for i = 1, fit do if rows[i][5] then tank = i; break end end
    local x
    if fit > 0 and Daylight.Threat.Setting("pullLine") ~= false then
        local cw = specimen.w - 2 * so.pad
        x = math.min(cw - Threat.PULL_PX, math.floor(cw * (100 / (100 * 1.3)) + 0.5))
    end
    Threat.DrawMarks(specimen.marks, so, x, fit * (so.rowHeight + so.rowGap) - so.rowGap, tank)
    specimen.frame:Show()
    return o.w, o.h
end

local function drawSpecimen(frame, w, h, s)
    local S = st()
    specimen = specimen or WT.NewSample(frame, "Torol Sadeas")
    local me = ns.WorkspacePreview.Me()
    WT.FIXTURE[1][1], WT.FIXTURE[1][2] = me.name, me.token
    -- The window's stored width, shown smaller when it would not fit the world (D15); its
    -- height follows the world's.
    local pw, ph = WT.DrawSample(specimen, S, s, Layout.Px(S.w, s), h - Layout.Px(16, s), WT.FIXTURE)
    ns.WorkspacePreview.Place(specimen.frame, frame, pw, ph, "x")
end
WT.DrawSpecimen = drawSpecimen
function WT.Specimen() return specimen end

Workspace.AddModule({
    id = "threat", label = "Threat", subtitle = "PenUltimate UI's threat window on Daylight UI's threat list",
    enabled = "threat.enabled", switch = switch, preview = { note = "native", parts = ns.WorkspaceMeter.Parts("threat", WT.Specimen) },
    tabs = {
        { id = "windows", label = "Windows", rows = window, specimen = drawSpecimen, specimenHeight = specimenHeight },
        { id = "layout", label = "Layout", rows = layout, specimen = drawSpecimen, specimenHeight = specimenHeight },
        { id = "content", label = "Content", rows = content, specimen = drawSpecimen, specimenHeight = specimenHeight },
        { id = "appearance", label = "Appearance", rows = appearance, specimen = drawSpecimen, specimenHeight = specimenHeight, actions = B.actions() },
        { id = "visibility", label = "Visibility", rows = visibility, specimen = drawSpecimen, specimenHeight = specimenHeight },
    },
})
