-- The meter's pages in the workspace, grouped by player intent (settings contract 7.11):
-- Windows, Layout, Content, Appearance, Visibility, and the details window's. Every control is a PinnoUI setting the
-- owner placed or a sizing, scale, construction or opacity option of the production standard;
-- each applies at once to the selected window and to the live specimen, the real meter renderer
-- on fixture rows.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Meter, Panel, Style, Layout, Media, Daylight, Construct, Geometry =
    ns.Workspace, ns.Controls, ns.Meter, ns.Panel, ns.Style, ns.Layout, ns.Media, ns.Daylight, ns.Construct, ns.Geometry

local WM = {}
ns.WorkspaceMeter = WM

WM.selected = "main"

-- Fixture rows for the specimen: three, yours (a plain isMine) first, so the Personal Readout
-- shows an amount and a share. No gameplay data, no calls into the backend.
WM.FIXTURE = {
    { rank = 1, name = "Pinno", class = "DRUID", amount = 1420000, perSecond = 2350, isMine = true },
    { rank = 2, name = "Kael", class = "MAGE", amount = 1164000, perSecond = 1930 },
    { rank = 3, name = "Mira", class = "PALADIN", amount = 966000, perSecond = 1600 },
}

-- The sample's fight: its label, and the seconds its rows' totals and rates give.
WM.FIGHT = { label = "CURRENT", seconds = 604 }

local function st() return Meter.Settings(WM.selected) end

-- Whether Daylight UI has the selected window. The main one always counts.
local function listed()
    if WM.selected == "main" or Meter.Instance(WM.selected) then return true end
    for _, w in ipairs(Daylight.Meter.Windows()) do if w.id == WM.selected then return true end end
    return false
end

-- Controls rest only while the settings cannot be stored. Meters that are off still take them (D15
-- Q4), and the first edit makes the store.
local function missing() return Workspace.CannotStore(Meter.Key(WM.selected)) or not listed() end

local function changed()
    Workspace.Refresh()
end

-- The page helpers, bound to the selected window's settings.
local B = Workspace.Binder({
    store = st, edit = function() return Meter.Edit(WM.selected) end, raw = function() return Meter.Saved(WM.selected) end,
    missing = missing, changed = changed, defaults = Meter.DEFAULTS, link = "meter",
    set = function(key, v) return Meter.Set(WM.selected, key, v) end,
    redraw = function() Meter.Redraw(WM.selected) end,
})
local bind, slider, check, dropdown, stepper, action, fadeBind, fadeSlider, fadeCheck, rows =
    B.bind, B.slider, B.check, B.dropdown, B.stepper, B.action, B.fadeBind, B.fadeSlider, B.fadeCheck, B.rows

-- == Choices ==

local function windowChoices()
    local out = {}
    for _, w in ipairs(Daylight.Meter.Windows()) do
        if w.kind == "meter" then out[#out + 1] = { w.id, w.name or w.id } end
    end
    if #out == 0 then out[1] = { "main", "Main" } end
    return out
end

-- Where your total and share show (meter contract 4.2; Study 038 A's strip under the rows).
WM.HEADER_STYLES = function()
    return { { "totals", "Totals under the rows" }, { "readout", "Personal readout" }, { "band", "Standard band" } }
end

-- The row styles (meter contract 4.3), shared with the threat window's page.
WM.ROW_STYLES = function() return { { "thin", "Thin track" }, { "full", "Full row" } } end

-- The meter's own row styles: Full Chromatic (Study 038 A) first.
WM.METER_ROW_STYLES = function()
    return { { "chromatic", "Full gradient" }, { "thin", "Thin track" }, { "full", "Full row" } }
end

-- The window's construction: the outlined body (stored as "rail") or the 009 panel.
WM.WINDOW_STYLES = function() return { { "rail", "Outlined window" }, { "panel", "Panel" } } end

-- A perimeter pigment: the class pair's start, Graphite or a custom color.
local PIGMENTS = function() return { { "class", "Class color" }, { "graphite", "Graphite" }, { "custom", "Custom" } } end
local BAR_COLORS = function() return { { "class", "Class color" }, { "custom", "Custom" }, { "gradient", "Gradient" } } end
local NUMBERS = function() return { { "short", "Short (12.3K)" }, { "full", "Full (12,345)" } } end
local THROUGH = function() return { { "off", "Off" }, { "combat", "In combat" }, { "always", "Always" } } end
local FADES = function()
    return { { "never", "Never" }, { "ooc", "Out of combat" }, { "combat", "In combat" }, { "always", "Always" } }
end

local function moverKey() return Layout.MoverKey("meter." .. WM.selected) end

-- == Pages ==

-- The module's switch, in the header and on its first page. Daylight UI's own switch for the
-- main meter window goes with PinnoUI's, from this click alone (Daylight.SyncNativeSwitch; see
-- WorkspaceSecondary.lua's WS.Switch for the full reasoning). Another window the player adds
-- gets its own native switch when it is made (Meter.lua), not here.
local function switch(parent)
    return Controls.Check(parent, { label = "PinnoUI meter",
        get = function() return ns.IsOn("meter.enabled") end,
        set = function(v)
            v = v == true
            if v then Daylight.SyncNativeSwitch("meter:main", true) end
            Daylight.SetOwn("meter.enabled", v)
            if not v then Daylight.SyncNativeSwitch("meter:main", false) end
            changed()
        end,
        reset = Workspace.DaylightReset("PinnoUI", "meter.enabled") })
end

-- The name of the window picked() gives, for the player's own windows. off() rests it.
local function nameField(picked, off)
    return function(parent)
        return Controls.Field(parent, { label = "Window name",
            disabled = function() return off() or WM.BUILTIN[picked()] == true end,
            get = function() return WM.WindowName(picked()) end,
            set = function(v) Daylight.Meter.RenameWindow(picked(), v); changed() end })
    end
end

-- Takes that window away, then runs gone(id). It asks first: Daylight UI removes the window and its settings for good.
local function removeButton(picked, off, gone)
    return function(parent)
        local c
        c = Controls.Action(parent, { label = "Remove window", alignBelowLabel = true,
            disabled = function() return off() or WM.BUILTIN[picked()] == true end,
            run = function()
                Controls.Ask(c, "Remove this window", function()
                    local id = picked()
                    if Daylight.Meter.RemoveWindow(id) then gone(id) end
                    changed()
                end)
            end })
        return c
    end
end

local windows = rows({
    "Window",
    {
        function(parent)
            return Controls.Dropdown(parent, { label = "Window", choices = windowChoices,
                get = function() return WM.selected end,
                set = function(v) WM.selected = v; Workspace.Refresh() end })
        end,
        function(parent)
            return Controls.Check(parent, { label = "Window shown", disabled = missing,
                get = function() return st().shown ~= false end,
                set = function(v) Meter.SetShown(WM.selected, v); changed() end,
                reset = { isDefault = function() return missing() or st().shown ~= false end,
                    run = function() Meter.SetShown(WM.selected, true); changed() end } })
        end,
    },
    {
        B.primaryAction("Show every window", function() Meter.ShowAll() end),
        nameField(function() return WM.selected end, missing),
    },
    "Add and arrange",
    {
        function(parent)
            return Controls.Dropdown(parent, { label = "New window", choices = Daylight.Meter.Presets,
                get = WM.NewKind, set = function(v) WM.newKind = v; changed() end,
                disabled = function() return #Daylight.Meter.Presets() == 0 end })
        end,
        function(parent)
            return Controls.Action(parent, { label = "Add window", alignBelowLabel = true, primary = true,
                disabled = function() return not WM.NewKind() or not WM.CanAdd() end,
                run = function()
                    local id = Daylight.Meter.AddWindow(WM.NewKind())
                    if id then WM.selected = id end
                    changed()
                end })
        end,
    },
    {
        action("Move up", function() Daylight.Meter.MoveWindow(WM.selected, -1) end),
        action("Move down", function() Daylight.Meter.MoveWindow(WM.selected, 1) end),
        removeButton(function() return WM.selected end, missing, function(id)
            Meter.Removed(id)
            WM.selected = "main"
        end),
    },
})

-- Windows Daylight UI keeps for good: they switch off but never go.
WM.BUILTIN = { main = true, threat = true }

-- The kind of window Add window makes: the player's pick, else Daylight UI's first.
function WM.NewKind()
    if WM.newKind then return WM.newKind end
    local first = Daylight.Meter.Presets()[1]
    return first and first[1]
end

-- A window's name as Daylight UI shows it (its own, its preset's or its mode's).
function WM.WindowName(id)
    for _, w in ipairs(Daylight.Meter.Windows()) do
        if w.id == id then return w.name or id end
    end
    return ""
end

-- Whether the player may make another window (Daylight UI's limit of its own windows).
function WM.CanAdd()
    local own = 0
    for _, w in ipairs(Daylight.Meter.Windows()) do if not WM.BUILTIN[w.id] then own = own + 1 end end
    return own < Daylight.Meter.MaxWindows()
end

local layout = rows({
    "Size and scale",
    {
        slider("Width", "w", Meter.MIN_W, Meter.MAX_W),
        slider("Height", "h", 40, Meter.MAX_H),
        function(parent)
            return Controls.Slider(parent, { label = "Scale %", min = 50, max = 200, step = 5, disabled = missing,
                get = function() return Daylight.Mover.PieceScale(moverKey()) * 100 end,
                set = function(v) Daylight.Mover.SetPieceScale(moverKey(), v / 100); changed() end,
                keep = Workspace.ScaleKeep(moverKey, changed),
                reset = { isDefault = function() return math.abs(Daylight.Mover.PieceScale(moverKey()) - 1) < 1e-6 end,
                    run = function() Meter.ResetPart(WM.selected, "scale"); changed() end } })
        end,
    },
    "Window",
    { dropdown("Window style", "windowStyle", WM.WINDOW_STYLES) },
    "Header",
    { slider("Header height", "header", 12, 48), stepper("Padding", "pad", 0, 32) },
    "Rows",
    { dropdown("Row style", "rowStyle", WM.METER_ROW_STYLES) },
    {
        slider("Row height", "rowHeight", 8, 60),
        slider("Row spacing", "rowGap", 0, 12),
        slider("Track height", "trackHeight", 1, 20),
    },
    "Reset",
    {
        action("Reset position", function() Meter.ResetPart(WM.selected, "position") end),
        action("Reset size", function() Meter.ResetPart(WM.selected, "size") end),
        action("Reset scale", function() Meter.ResetPart(WM.selected, "scale") end),
    },
})

-- A Daylight UI setting of the selected window.
local function windowSetting(key) return function() return Daylight.Meter.Path(WM.selected) .. "." .. key end end

local content = rows({
    "Header",
    { dropdown("Header style", "headerStyle", WM.HEADER_STYLES), check("Fight clock", "clock.on") },
    "Rows",
    { dropdown("Numbers", "numbers", NUMBERS), check("Rank numbers", "rank"), check("Total", "showTotal") },
    { check("Per second", "showRate"), check("Share", "showShare"), check("Always show me", "showMe") },
    "Class icons",
    { note = "The pictures are PinnoUI's class portraits. Their Art style is under Unit frames, Portraits." },
    { Workspace.Consumed("InfoPanel", windowSetting("icons"), { label = "Bar icons", kind = "dropdown" }) },
    { slider("Icon size", "icon.size", 30, 150, 5, 100, "Its share of the row's height."), slider("Icon gap", "icon.gap", 0, 20),
        slider("Icon opacity", "icon.alpha", 0, 100, 5, 100) },
})

-- A control made by make, shown only while on() holds: one that would change nothing takes no row.
local function shownWhen(on, make)
    return function(parent)
        local c = make(parent)
        local hidden = c.o.hidden
        c.o.hidden = function() return not on() or hidden ~= nil and hidden() end
        return c
    end
end

-- Every row of a page's rows, shown only while on() holds. A card with no row left is not drawn.
local function shownRows(on, list)
    local out = {}
    for i, row in ipairs(list) do
        out[i] = {}
        for k, make in ipairs(row) do out[i][k] = shownWhen(on, make) end
    end
    return out
end

-- Lists of page rows, one after another.
local function joined(...)
    local out = {}
    for _, list in ipairs({ ... }) do
        for _, row in ipairs(list) do out[#out + 1] = row end
    end
    return out
end

WM.ShownWhen, WM.ShownRows, WM.Joined = shownWhen, shownRows, joined

-- The look rows of binder b, shared by the meter windows and the details window.
local function lookRows(b, defaults)
    local S, L = b.store, {}

    -- A color setting with its reset; on (optional) tells while it is used. words: more for the search to find it by.
    local function swatch(label, key, on, words)
        return function(parent)
            return Controls.Swatch(parent, { label = label, words = words,
                get = function() return S()[key] end,
                set = function(v)
                    if b.missing() then return end
                    b.write(key, { v[1], v[2], v[3] })
                    changed()
                end,
                keep = b.keep(key), hold = b.hold(key), source = b.source(key),
                disabled = function() return b.missing() or (on ~= nil and not on()) end, reset = b.reset(key) })
        end
    end

    -- needs (optional) names the switch that must be on.
    function L.color(label, key, needs, words)
        return swatch(label, key, needs and function() return S()[needs] ~= false end, words)
    end

    -- A custom color, used while setting source is "custom".
    function L.custom(label, key, source)
        return swatch(label, key, function() return S()[source] == "custom" end)
    end

    function L.opacity(label, key) return b.slider(label, key, 0, 100, 5, 100) end

    -- The gradient's count and each of its colors reset one at a time to the default gradient; the
    -- rest of the gradient stays.
    local function setStops(count, colors)
        b.write("barStops", { count = count, colors = colors })
        changed()
    end
    local function defaultStops() return Layout.Default(S(), defaults, "barStops") end
    local function gradientOff() return b.missing() or S().barColor ~= "gradient" end

    -- The gradient's colors: a count (2-5, as Daylight UI's bar gradients) and one swatch per
    -- color; swatches past the count are hidden in their slots.
    local function stopCount(parent)
        return Controls.Stepper(parent, { label = "Gradient colors", min = 2, max = 5, step = 1, keep = b.keep("barStops"),
            disabled = gradientOff,
            get = function() return S().barStops.count end,
            set = function(v)
                if b.missing() then return end
                setStops(v, S().barStops.colors)
            end,
            reset = { isDefault = function() return b.missing() or S().barStops.count == defaultStops().count end,
                run = function()
                    if b.missing() then return end
                    setStops(defaultStops().count, S().barStops.colors)
                end } })
    end

    local function stopSwatch(i)
        local function put(v)
            local g, colors = S().barStops, {}
            for k, col in ipairs(g.colors) do colors[k] = col end
            colors[i] = { v[1], v[2], v[3] }
            setStops(g.count, colors)
        end
        return function(parent)
            return Controls.Swatch(parent, { label = "Color " .. i, keep = b.keep("barStops"),
                get = function() return S().barStops.colors[i] end,
                set = function(v) if not b.missing() then put(v) end end,
                disabled = gradientOff,
                hidden = function() return i > (S().barStops.count or 2) end,
                reset = { isDefault = function()
                    if b.missing() then return true end
                    local d = defaultStops().colors[i]
                    return not d or Layout.Same(S().barStops.colors[i], d)
                end, run = function()
                    local d = defaultStops().colors[i]
                    if not b.missing() and d then put(d) end
                end } })
        end
    end

    L.bars = {
        { b.dropdown("Bar color", "barColor", BAR_COLORS), L.custom("Custom bar color", "barCustom", "barColor"), stopCount },
        { stopSwatch(1), stopSwatch(2), stopSwatch(3) },
        { stopSwatch(4), stopSwatch(5) },
    }
    L.fill = {
        { b.check("Row well", "well.on"), L.color("Row well color", "well.color", "well.on"), L.opacity("Row well opacity", "well.alpha") },
        { b.check("Row fill", "fill.on"), L.opacity("Fill opacity", "fill.alpha"), L.opacity("Row text opacity", "rowText.alpha") },
        { L.opacity("Edge emphasis", "edge") },
    }

    -- The outlined body: each layer on, color, opacity and size.
    L.body = {
        { b.check("Body", "body.on"), L.color("Body color", "body.color", "body.on"), L.opacity("Body opacity", "body.alpha") },
        { b.check("Border", "border.on"), b.seal("Border color", "border.source", PIGMENTS),
            L.custom("Custom border color", "border.color", "border.source") },
        { L.opacity("Border opacity", "border.alpha"), b.slider("Border size", "border.size", 0, 8, 0.25) },
        { b.check("Shadow", "shadow.on"), L.color("Shadow color", "shadow.color", "shadow.on"), L.opacity("Shadow opacity", "shadow.alpha") },
        { b.stepper("Shadow softness", "shadow.softness", 0, 20) },
    }

    -- A line's switch, color, opacity and size. step: the opacity's, in percent.
    function L.line(label, key, step)
        return {
            { b.check(label, key .. ".on"), L.color(label .. " color", key .. ".color", key .. ".on",
                "line break rule divider separator"),
                b.slider(label .. " opacity", key .. ".alpha", 0, 100, step or 5, 100) },
            { b.stepper(label .. " size", key .. ".size", 0, 8) },
        }
    end
    L.headLine = L.line("Header line", "headRule")

    -- The Panel window style's corner lines and its flat body.
    L.accents = {
        { b.slider("Primary reach", "reach", 0, 100, 1, 100), b.slider("Secondary reach", "secondaryReach", 0, 100, 1, 100) },
        { b.slider("Primary corner length", "primaryV", 0, 60), b.slider("Secondary corner length", "secondaryV", 0, 60) },
        { b.slider("Primary corner weight", "cornerWeight", 1, 8), b.slider("Secondary corner weight", "cornerWeight2", 1, 8) },
    }

    -- The sliders of the Opacity card that not every look reads. read: whether a part of its own reads
    -- Accents.
    function L.opacities(read)
        local function lines() return L.panel() or read ~= nil and read() end
        local function tracks() return L.panel() or S().rowStyle ~= "chromatic" end
        return {
            { L.opacity("Overall", "overall"), shownWhen(L.panel, L.opacity("Background", "background")),
                shownWhen(tracks, L.opacity("Supporting", "support")) },
            { shownWhen(lines, L.opacity("Accents", "architecture")) },
        }
    end

    function L.outlined() return S().windowStyle == "rail" end
    function L.panel() return S().windowStyle ~= "rail" end
    return L
end

-- One of your total's four text sizes (part: Meter.TOTAL_SIZES), bound to the placement the
-- window shows: the readout's key or the strip's. A gesture keeps the key it started on. Off
-- while the header style shows neither.
local function totalSize(label, part, lo, hi)
    local binds = {}
    local function key() return (Meter.TOTAL_SIZES[st().headerStyle] or Meter.TOTAL_SIZES.readout)[part] end
    for style, keys in pairs(Meter.TOTAL_SIZES) do
        local get, set = bind(keys[part])
        binds[style] = { get = get, set = set, keep = B.keep(keys[part]), reset = B.reset(keys[part]) }
    end
    local function cur() return binds[st().headerStyle] or binds.readout end
    return function(parent)
        return Controls.Slider(parent, { label = label, min = lo, max = hi, step = 1,
            get = function() return cur().get() end,
            set = function(v) cur().set(v) end,
            keep = function() return cur().keep() end, source = B.Linked(Meter.TOTAL_SIZES.totals[part]) and B.source(key, true) or nil,
            disabled = function() return missing() or binds[st().headerStyle] == nil end,
            reset = { isDefault = function() return cur().reset.isDefault() end, run = function() cur().reset.run() end } })
    end
end

local FONTS = function() return Media.FontChoices() end
local NUMBER_FONTS = function() return Media.FontChoices("numbers") end
local HEADING_FONTS = function() return Media.FontChoices("heading") end

local ML = lookRows(B, Meter.DEFAULTS)
local color, opacity = ML.color, ML.opacity

local function readout() return st().headerStyle == "readout" end
local function strip() return st().headerStyle == "totals" end

local appearance = rows(joined({
    -- Settings contract 7.11.3 (ledger 1.9af, 1.9ah): the rows' text as one familiar set, then
    -- PinnoUI's own header and Personal Readout texts. No per-element settings. Fonts offer
    -- PinnoUI's General font first; the name colors are Daylight UI's own settings.
    "Fonts",
    { dropdown("Row font", "font", FONTS), dropdown("Numbers font", "numberFont", NUMBER_FONTS),
        dropdown("Text outline", "outline", function() return Style.OUTLINES end) },
    { slider("Row text size", "textSize", 8, 32), slider("Value text size", "valueSize", 8, 32), check("Text shadow", "shadow") },
    { Workspace.Consumed("InfoPanel", windowSetting("classText"), { label = "Class-colored names and numbers", kind = "toggle" }),
        Workspace.Consumed("InfoPanel", windowSetting("nameColorBy"), { label = "Name color", kind = "dropdown" }),
        Workspace.Consumed("InfoPanel", windowSetting("nameColor"), { label = "Custom name color", kind = "color" }) },
    { shownWhen(function() return not Meter.NameStyle(WM.selected).classText end, color("Value text color", "value.color")) },
    { dropdown("Header font", "titleFont", HEADING_FONTS), slider("Header text size", "titleSize", 8, 32),
        dropdown("Header capitals", "titleCase", function() return Style.CASES end) },
    { totalSize("Total label size", "label", 6, 24), totalSize("Total size", "total", 8, 64) },
    { totalSize("Share label size", "shareLabel", 6, 24), totalSize("Share size", "share", 8, 64) },
    "Colors",
}, ML.bars, {
    "Header texts",
    { Workspace.Untagged(color("Title color", "title.color"), ML.outlined), opacity("Title opacity", "title.alpha") },
    { color("Current / Overall color", "fight.color", nil, "fight label segment name"),
        opacity("Current / Overall opacity", "fight.alpha") },
    { color("Fight clock color", "clock.color", "clock.on", "combat time timer"), opacity("Fight clock opacity", "clock.alpha") },
    "Header line",
}, shownRows(ML.outlined, ML.headLine), {
    "Your total",
}, shownRows(readout, {
    { color("Your total label color", "readoutLabel.color"), opacity("Your total label opacity", "readoutLabel.alpha") },
    { color("Your total value color", "readoutTotal.color"), opacity("Your total value opacity", "readoutTotal.alpha") },
}), {
    "Group share",
}, shownRows(readout, {
    { color("Group share label color", "readoutShareLabel.color"),
        opacity("Group share label opacity", "readoutShareLabel.alpha") },
    { color("Group share value color", "readoutShare.color"), opacity("Group share value opacity", "readoutShare.alpha") },
}), {
    "Line under the totals",
}, shownRows(readout, ML.line("Line under totals", "readoutLine", 1)), {
    "Your total and Group share",
}, shownRows(strip, {
    { check("Totals labels", "totalsLabel.on"), color("Totals label color", "totalsLabel.color", "totalsLabel.on"),
        opacity("Totals label opacity", "totalsLabel.alpha") },
    { check("Totals values", "totalsValue.on"), color("Totals value color", "totalsValue.color", "totalsValue.on"),
        opacity("Totals value opacity", "totalsValue.alpha") },
}), {
    "Line over the totals",
}, shownRows(strip, ML.line("Line over totals", "totalsRule")), {
    "Textures",
    { dropdown("Bar texture", "material", Media.BarChoices) },
    -- Full Chromatic rows (Study 038 A): the well under each row and the fill's opacity.
    "Row fill",
}, ML.fill, {
    "Outlined window",
}, shownRows(ML.outlined, ML.body), {
    "Accents",
}, shownRows(ML.panel, ML.accents), {
    "Opacity",

    -- The personal readout's line reads Accents in either window style.
}, ML.opacities(readout)))

-- == The details window's page (M14, D23) ==
--
-- One details window serves every meter window. Its controls read the saved value, the selected
-- meter window's or the default, without making a store; a write makes it.

local MD = ns.MeterDetails
local function detailSettings() return MD.Settings(st()) end
local DB = Workspace.Binder({
    store = detailSettings, missing = function() return false end, changed = changed, defaults = MD.DEFAULTS,
    set = MD.Set, stored = function() return Layout.Peek(MD.KEY) end, redraw = MD.Redraw, track = MD.Track,
})
local DL = lookRows(DB, MD.DEFAULTS)
local function ownLook()
    local s = Layout.Peek(MD.KEY)
    return s ~= nil and s.look == "own"
end
local function own(list) return shownRows(ownLook, list) end
local function both(a, b) return function() return a() and b() end end

local function detailsSize(label, key)
    local r = MD.RANGES[key]
    return DB.slider(label, key, r[1], r[2])
end

local LOOKS = function() return { { "meter", "Same as the meter" }, { "own", "Its own" } } end
local SPELL_BARS = function() return { { "spell", "A color for each spell" }, { "bar", "Bar color" } } end
local NAMES = function() return { { "class", "Class color" }, { "custom", "Custom" } } end

local details = rows(joined({
    "Look",
    { note = "The window a click on a meter row opens: spells, targets, death, and Report. Same as the meter is the look of the meter you click; this page and its sample show it for the one picked under Windows." },
    { DB.dropdown("Details look", "look", LOOKS) },
}, own({
    { DB.dropdown("Window style", "windowStyle", WM.WINDOW_STYLES) },
}), {
    "Size",
    { detailsSize("Details width", "w"), detailsSize("Details height", "h"), detailsSize("Player list width", "side") },
    { detailsSize("Details header height", "title"), detailsSize("Details name size", "nameSize"),
        detailsSize("Details footer height", "footer") },
    { detailsSize("Details tab height", "tabs"), detailsSize("Details tab width", "tabW"),
        detailsSize("Details section gap", "gap") },
    "Fonts",
}, own({
    { DB.dropdown("Row font", "font", FONTS), DB.dropdown("Numbers font", "numberFont", NUMBER_FONTS),
        DB.dropdown("Text outline", "outline", function() return Style.OUTLINES end) },
    { DB.slider("Row text size", "textSize", 8, 32), DB.slider("Value text size", "valueSize", 8, 32),
        DB.check("Text shadow", "shadow") },
    { DB.dropdown("Header font", "titleFont", HEADING_FONTS), DB.slider("Label text size", "labels.size", 8, 32),
        DB.dropdown("Header capitals", "titleCase", function() return Style.CASES end) },
}), {
    "Colors",
}, own(joined({
    { DB.dropdown("Spell bars", "spellBars", SPELL_BARS) },
}, DL.bars, {
    { DL.color("Row text color", "text.color") },
    { Workspace.Untagged(DB.dropdown("Player name color", "name.source", NAMES), DL.outlined),
        Workspace.Untagged(DL.custom("Custom player name color", "name.color", "name.source"), DL.outlined),
        DL.opacity("Player name opacity", "name.alpha") },
    { DL.color("Label color", "labels.color"), DL.opacity("Label opacity", "labels.alpha") },
    { DB.dropdown("Open tab and mark color", "accent.source", NAMES),
        DL.custom("Custom tab and mark color", "accent.color", "accent.source"), DL.opacity("Tab and mark opacity", "accent.alpha") },
})), {
    "Rows",
}, own(joined({
    { DB.dropdown("Bar texture", "material", Media.BarChoices) },
    { DB.slider("Row height", "rowHeight", 8, 60), DB.slider("Row spacing", "rowGap", 0, 12) },
}, DL.fill)), {
    "Outlined window",
}, shownRows(both(ownLook, DL.outlined), DL.body), {
    "Header line",
}, shownRows(both(ownLook, DL.outlined), DL.headLine), {
    "Accents",
}, shownRows(both(ownLook, DL.panel), DL.accents), {
    "Opacity",
}, own(DL.opacities()), {
    "Reset",
    { DB.action("Reset details window sizes", MD.ResetSizes) },
}, own({ { DB.action("Reset details window look", MD.ResetLook) } })))

local visibility = rows({
    "Show",
    { check("Only in a group", "inGroup"), check("Only in combat", "inCombat"), check("Only in an instance", "inInstance") },
    "Fade",
    {
        function(parent)
            local get, set = fadeBind("mode")
            return Controls.Dropdown(parent, { label = "Fade", choices = FADES, get = get, set = set, disabled = missing })
        end,
        fadeSlider("Opacity %", "opacity", 0, 100, 5, 100),
        fadeSlider("Faded opacity %", "alpha", 0, 100, 5, 100),
    },
    { fadeCheck("Wake on mouseover", "mouseover"), fadeCheck("Wake with a target", "target"),
      fadeCheck("Enemies only", "targetEnemy", "target") },
    { fadeSlider("Fade delay (s)", "delay", 0, 30, 0.5) },
    "Interaction",
    { dropdown("Click-through", "clickThrough", THROUGH), check("Wheel scrolls rows", "wheel") },
})

-- == Specimen: the real meter renderer on fixture rows ==

local specimen

-- The specimen panel's options at width pw and height ph (px) and local scale s: the window's
-- own (Meter.SizesFor) in the strip's size.
local function specimenOptions(S, s, pw, ph, id)
    local o = Meter.IconLook(Meter.SizesFor(S, s), S, s, id)
    o.w, o.h = pw, ph
    o.lead = Meter.ReadoutLead(S, s)
    return o
end

-- The strip height (px) that shows every fixture row under the header, the readout and the
-- totals strip, on the panel or the outlined body.
local function specimenHeight(s)
    local S = st()
    local o = specimenOptions(S, s, 1, 1, WM.selected)
    local need = Workspace.SpecimenNeed(o, #WM.FIXTURE, s) + Meter.TotalsFoot(S, s, o.pad)
    local g = Meter.BodyFrame(S, s)
    if g then need = need - Construct.PanelTop(o.preset, o) + g.contentTop end
    return need
end
WM.SpecimenHeight = specimenHeight

-- A meter window of the fixture's rows in frame parent.
function WM.NewSample(parent)
    local p = Panel.New({ parent = parent, title = "Damage Done", noDrag = true, sample = true, w = 200, h = 80 })
    local function still() end
    Meter.HeaderParts(p, still, still)
    for _, f in ipairs({ p.frame, p.fightButton, p.close }) do f:EnableMouse(false) end
    return p
end

-- Draws sample p as meter window id with settings S would look, w x h px at local scale s. Returns its size in px.
function WM.DrawSample(p, S, s, w, h, id)
    local o = specimenOptions(S, s, w, h, id)
    o.closeSize = p.closeCtl:GlyphPx(s)
    Meter.LayoutHeader(p, S, s, Meter.Shell(p, S, s, o))
    Meter.FillHeader(p, S, WM.FIGHT.label, WM.FIGHT.seconds)
    for _, part in ipairs({ p.title, p.fightButton, p.close }) do part:SetAlpha(S.overall) end
    -- Whole rows and one more, cut by the specimen's edge, as the meter shows.
    local fit = math.min(#WM.FIXTURE, Panel.RowsThatFit(p) + 1)
    local top = WM.FIXTURE[1].amount
    local total = 0
    for _, r in ipairs(WM.FIXTURE) do total = total + r.amount end
    for i = 1, fit do
        local row = WM.FIXTURE[i]
        local c, stops, tc, vc = Meter.RowColors(S, row.class, id)
        Panel.SetRow(p, i, row.amount, top, nil, nil, c, stops, tc, vc or S["value.color"])
        local r = p.rows[i]
        Meter.RowIcon(p, i, row.class)
        Meter.NameText(r.name, S, row.rank, row.name)
        r.value:SetFormattedText(Meter.ValueText(S, row, "damage", total))
    end
    Panel.HideRowsFrom(p, fit)
    Meter.DrawReadout(p, S, WM.FIXTURE)
    Meter.DrawTotals(p, S, WM.FIXTURE)
    p.frame:Show()
    return o.w, o.h
end

local function drawSpecimen(frame, w, h, s)
    local S = st()
    specimen = specimen or WM.NewSample(frame)
    -- The meter's stored width, shown smaller when it would not fit the world (D15); its height
    -- follows the world's.
    local pw, ph = WM.DrawSample(specimen, S, s, Layout.Px(S.w, s), h - Layout.Px(16, s), WM.selected)
    ns.WorkspacePreview.Place(specimen.frame, frame, pw, ph, "x")
end
WM.DrawSpecimen = drawSpecimen
function WM.Specimen() return specimen end

-- A place to click over line key of Render view v on sample p, px higher and lower than the line. Nil while the line is
-- not drawn.
local LINE_REACH = 3
local function lineSpot(p, v, key)
    local line = v and v.jk[key]
    if not (line and line:IsShown()) then return nil end
    p.spots = p.spots or {}
    local spot = p.spots[line] or CreateFrame("Frame", nil, p.ink)
    p.spots[line] = spot
    local out = Geometry.Px(p.frame, LINE_REACH)
    spot:SetPoint("TOPLEFT", line, "TOPLEFT", 0, out)
    spot:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 0, -out)
    return spot
end

-- What a click on each part of a meter's sample opens (WorkspaceReveal.lua). view(): its panel. id: the page.
function WM.Parts(id, view)
    local function part(row, region)
        return { to = { page = id, section = "appearance", row = row }, at = function(add)
            if view() then add(region(view())) end
        end }
    end
    local parts = {
        part("Title color", function(p) return p.title end),
        part("Header line", function(p) return lineSpot(p, p.ruleView, "rule") end),
        { to = { page = id, section = "layout", row = "Rows" }, at = function(add)
            for _, r in ipairs(view() and view().rows or {}) do add(r.bar) end
        end },
    }
    if id ~= "meters" then return parts end
    for _, one in ipairs({
        part("Current / Overall color", function(p) return p.fightButton.text end),
        part("Fight clock color", function(p) return p.fightButton.clock end),
        part("Your total label color", function(p) return p.readout and p.readout.caption end),
        part("Your total value color", function(p) return p.readout and p.readout.amount end),
        part("Group share label color", function(p) return p.readout and p.readout.shareCaption end),
        part("Group share value color", function(p) return p.readout and p.readout.share end),
        part("Line under the totals", function(p) return p.readout and lineSpot(p, p.readout.view, "separator") end),
        part("Totals label color", function(p) return p.totals and p.totals.label end),
        part("Totals label color", function(p) return p.totals and p.totals.shareLabel end),
        part("Totals value color", function(p) return p.totals and p.totals.amount end),
        part("Totals value color", function(p) return p.totals and p.totals.share end),
        part("Line over the totals", function(p) return p.totals and lineSpot(p, p.totals.view, "rule") end),
    }) do parts[#parts + 1] = one end
    parts[#parts + 1] = { to = { page = id, section = "content", row = "Class icons" }, at = function(add)
        for _, r in ipairs(view() and view().rows or {}) do add(r.badge) end
    end }
    return parts
end

-- == The details window's preview: the live window's view on sample lists ==

WM.DETAILS = {
    info = { name = "Pinno", class = "DRUID", mode = "damage", fight = "Elder Mottled Boar" },
    spells = {
        { name = "Lightning Bolt", icon = Media.BAR_SAMPLE[4], amount = 639000, rate = 1057, overkill = 1200 },
        { name = "Fireball", icon = Media.BAR_SAMPLE[1], amount = 426000, rate = 705, overkill = 0 },
        { name = "Frostbolt", icon = Media.BAR_SAMPLE[2], amount = 227200, rate = 376, overkill = 0 },
        { name = "Melee", amount = 127800, rate = 212, overkill = 0 },
    },
    targets = { { name = "Elder Mottled Boar", amount = 823600 }, { name = "Kael", class = "MAGE", amount = 397600 },
        { name = "Scorpid Worker", amount = 198800 } },
    death = {
        { ago = 6.2, spell = "Fireball", icon = Media.BAR_SAMPLE[1], source = "Burning Blade", amount = 210, hp = 0.71 },
        { ago = 4.4, spell = "Renew", icon = Media.BAR_SAMPLE[10], source = "Mira", amount = 90, hp = 0.8, heal = true },
        { ago = 2.1, spell = "Fireball", icon = Media.BAR_SAMPLE[1], source = "Burning Blade", amount = 380, hp = 0.42 },
        { ago = 0.9, spell = "Melee", source = "Boar", amount = 240, hp = 0.18 },
        { ago = 0, spell = "Fireball", icon = Media.BAR_SAMPLE[1], source = "Burning Blade", amount = 260, hp = 0, killing = true, overkill = 80 },
    },
}

local detailView

-- The preview's height: the shipped window's, drawn smaller where the column is narrower than it. Fixed, so the
-- preview does not jump as a slider that sizes the window is let go.
local function detailsHeight(s)
    local S, WPv = MD.DEFAULTS, ns.WorkspacePreview
    local room = Workspace.WorldW() - 2 * Layout.Px(WPv.COLUMN.inset, s)
    local w, h = Layout.Px(S.w, s), Layout.Px(S.h, s)
    return WPv.Tall(math.ceil(h * math.min(1, room / w)), 0, s)
end

local function drawDetails(frame, _, _, s)
    local v, D = detailView, WM.DETAILS
    if not v then
        local function still() end
        v = MD.NewView(frame, { noDrag = true, sample = true, again = function() Workspace.Preview() end, pick = still, report = still, close = still })
        v.p.frame:EnableMouse(false)
        for _, b in ipairs({ v.closeCtl.frame, v.report.hit, v.close.hit }) do b:EnableMouse(false) end
        detailView = v
    end
    MD.LayoutView(v, detailSettings(), s)
    MD.FillView(v, { id = WM.selected, st = st(), rows = function() return WM.FIXTURE end,
        spells = function() return D.spells, Daylight.Meter.SpellColors(D.spells) end,
        targets = function() return D.targets end, death = function() return D.death end }, 1, D.info)
    ns.WorkspacePreview.Place(v.p.frame, frame, v.p.w, v.p.h)
    v.p.frame:Show()
end
WM.DrawDetails = drawDetails
function WM.DetailView() return detailView end

local Theirs, METERS = ns.WorkspaceTheirs, "InfoPanel.meter"

-- The windows Daylight UI draws: which of them the rows under it are for, and what the player does with it.
local function picked(page)
    local parent = page.child
    local function none() return Daylight.Meter.Picked() == nil end
    local function choices()
        local out = {}
        for i, w in ipairs(Daylight.Meter.Left()) do out[i] = { w.id, w.name or w.id } end
        return out
    end
    local function whileOne(c)
        c.o.hidden = none
        return c
    end
    local function move(label, by)
        return Controls.Action(parent, { label = label, alignBelowLabel = true,
            disabled = function() return none() or WM.BUILTIN[Daylight.Meter.Picked()] == true end,
            run = function() Daylight.Meter.MoveWindow(Daylight.Meter.Picked(), by); changed() end })
    end
    local controls = {
        whileOne(Controls.Dropdown(parent, { label = "Settings for", choices = choices, get = Daylight.Meter.Picked,
            set = function(id) Daylight.Meter.Pick(id); changed() end })),
        whileOne(nameField(Daylight.Meter.Picked, none)(parent)),
    }
    for _, p in ipairs(Daylight.Meter.Presets(true)) do
        controls[#controls + 1] = Controls.Action(parent, { label = "New window", text = p[2], primary = true,
            disabled = function() return not WM.CanAdd() end,
            run = function()
                local id = Daylight.Meter.AddWindow(p[1])
                if id then Daylight.Meter.Pick(id) end
                changed()
            end })
    end
    controls[#controls + 1] = whileOne(move("Move up", -1))
    controls[#controls + 1] = whileOne(move("Move down", 1))
    controls[#controls + 1] = whileOne(removeButton(Daylight.Meter.Picked, none, function() end)(parent))
    return { { section = Controls.Section(parent, { title = "Windows" }) }, { controls = controls } }
end

Workspace.AddModule({
    id = "meters", label = "Damage meters", subtitle = "PinnoUI meter windows on Daylight UI's data",
    enabled = "meter.enabled", switch = switch, preview = { note = "native", parts = WM.Parts("meters", WM.Specimen) },
    tabs = {
        { id = "windows", label = "Windows", rows = Theirs.Rows(windows, { { METERS, "All meters" } }), specimen = drawSpecimen, specimenHeight = specimenHeight },
        { id = "layout", label = "Layout", rows = layout, specimen = drawSpecimen, specimenHeight = specimenHeight },
        { id = "content", label = "Content", rows = content, specimen = drawSpecimen, specimenHeight = specimenHeight },
        { id = "appearance", label = "Appearance", rows = appearance, specimen = drawSpecimen, specimenHeight = specimenHeight, actions = B.actions() },
        { id = "visibility", label = "Visibility", rows = visibility, specimen = drawSpecimen, specimenHeight = specimenHeight },
        { id = "details", label = "Details window", words = "report breakdown spells targets death", rows = details,
            specimen = drawDetails, specimenHeight = detailsHeight, preview = { note = "details" } },
        { id = "more", label = "Summary and threat windows", rows = Theirs.Rows(picked, {
            { METERS, "Your windows", "When it shows", "Bars", "Window", "Damage meter fade", "Threat meter fade", Theirs.REST,
                shown = function() return Daylight.Meter.Picked() ~= nil end, without = { ["Settings for"] = true, ["Your windows"] = true, ["New window"] = true } } }),
            specimen = drawSpecimen, specimenHeight = specimenHeight, preview = { note = "theirMeters" } },
    },
})
