-- The enemy nameplates' page (docs/tasks/p2-plates.yaml): the switch, and every layer PenUltimate UI
-- draws on a plate with its color, opacity and size, in two sets: the targeted plate's and every
-- other plate's (owner, 2026-12-16). A choice at the top of each tab picks the set the page
-- edits; a change to one set never moves the other. Each control is PenUltimate UI's own setting
-- (plates.<set>.<key>), saved through the public me.Set, with its reset mark. Opening the page
-- writes nothing. Friendly plates are never drawn by PenUltimate UI, so nothing here reaches them.
-- The white glow round a targeted plate is Daylight UI's own target highlight (its Target
-- highlight "Glow", fixed size and opacity); the General tab presents its rows. PenUltimate UI's
-- adjustable glow is the target set's bloom.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Plates = ns.Workspace, ns.Controls, ns.Daylight, ns.Plates
local Links, Layout = ns.Links, ns.Layout

local function missing() return ns.mod == nil end
local function changed() Workspace.Refresh() end

-- The set the page edits: "target" or "other". Page state, never saved.
local editing = "target"
function Plates.Editing() return editing end

-- A set's settings as the page reads them: its own values, else the seed, else the defaults
-- (Plates.Opt). The view is the set's own table. A set with none yet gets an empty table kept
-- here; the first write puts that same table into the settings (attach), so a slider's preview
-- and its restore work on the one table the setting lives in, and opening the page saves nothing.
local spare, placed = {}, setmetatable({}, { __mode = "k" })
local function view(set)
    local db = ns.mod and ns.mod.db.plates
    local t = db and rawget(db, set)
    if type(t) ~= "table" then
        t = spare[set]
        if not t or (placed[t] and placed[t] ~= db) then
            t = {}
            spare[set] = t
        end
    end
    if not getmetatable(t) then
        setmetatable(t, { __index = function(_, key) return Plates.Opt(key, set) end })
    end
    return t
end

-- The defaults of the set edited.
local DEFAULTS = setmetatable({}, { __index = function(_, key) return Plates.Default(key, editing) end })

local function linkId() return "plates." .. editing end

-- Whether the set edited marks key to follow Global appearance.
local function marked(key)
    local marks = rawget(view(editing), Links.FOLLOW_KEY)
    return type(marks) == "table" and rawget(marks, key) == true
end

-- Whether a value of key saved before the sets would show through a set that holds none.
local function shared(key)
    local db = ns.mod and ns.mod.db.plates
    local v = db and rawget(db, key)
    return v ~= nil and not Layout.Alike(v, Plates.Defaults()[key])
end

-- A linked key given back its default takes it over a value saved before the sets; without one, or marked to follow,
-- it holds nothing, so it reads the global value. A control shows a color as the plate draws it.
local B = Workspace.Binder({ store = function() return view(editing) end, missing = missing, changed = changed,
    defaults = DEFAULTS, link = linkId, read = function(key) return Plates.Opt(key, editing) end,
    set = function(key, v)
        if v == nil and Links.Of(linkId(), key) and not marked(key) and shared(key) then v = Layout.Default({}, DEFAULTS, key) end
        local db = ns.mod and ns.mod.db.plates
        if db and type(rawget(db, editing)) ~= "table" then
            local t = view(editing)
            rawset(db, editing, t)
            placed[t] = db
        end
        Daylight.SetOwn("plates." .. editing .. "." .. key, v)
    end,
    redraw = function() Plates.Repaint() end,

    -- The set's own table, attached by the first write, goes again while it holds nothing.
    track = function()
        local db, set = ns.mod and ns.mod.db.plates, editing
        local had = db and type(rawget(db, set)) == "table"
        return function()
            if had or not db or ns.mod.db.plates ~= db then return end
            local t = rawget(db, set)
            if type(t) == "table" and next(t) == nil then rawset(db, set, nil) end
        end
    end })

local plainReset = B.reset
function B.reset(key)
    local r = plainReset(key)
    if not Links.Of(linkId(), key) then return r end
    return {
        isDefault = function()
            return r.isDefault() or not Layout.Touched(view(editing), key) and (marked(key) or not shared(key))
        end,
        run = function()
            if missing() then return end
            B.write(key, nil)
            changed()
        end,
    }
end

-- What each setting of a plate's layer waits for, by the start of its key: the setting that draws the layer, and that one's value when a switch or a
-- choice. One that would change nothing takes no row.
local NEEDS = { { "^tone[SCP]", "toneAlpha" }, { "^fadeWidth$", "fadeAlpha" }, { "^shine[CSY]", "shineAlpha" }, { "^slant[CS]", "slantAlpha" },
    { "^hatch.", "hatch", true }, { "^hatchColor$", "hatchAlpha" }, { "^ghost.", "ghost", true }, { "^ghost[CDS]", "ghostAlpha" },
    { "^keyline[CS]", "keylineAlpha" }, { "^bloom[SC]", "bloomAlpha" }, { "^shadow[SC]", "shadowAlpha" }, { "^rail.", "rail", true },
    { "^railLength$", "railWidth", "length" }, { "^railWellColor$", "railWellAlpha" }, { "^railEdgeSize$", "railEdgeAlpha" },
    { "^levelWellColor$", "levelWellAlpha" }, { "^crest.", "crest", true }, { "^crestWellColor$", "crestWellAlpha" } }

local function draws(key)
    local s = view(editing)
    for _, n in ipairs(NEEDS) do
        if key:find(n[1]) then
            local v = s[n[2]]
            if n[3] == nil and not Workspace.Over0(v) or n[3] ~= nil and v ~= n[3] then return false end
        end
    end
    return true
end
local function waiting(key, make) return Workspace.ShownWhen(function() return draws(key) end, make) end
for _, kind in ipairs({ "slider", "dropdown" }) do
    local build = B[kind]
    B[kind] = function(label, key, ...) return waiting(key, build(label, key, ...)) end
end

local SETS = { { "target", "Targeted plate" }, { "other", "Other plates" } }

local function chooser(parent)
    return Controls.Dropdown(parent, { label = "Settings for", choices = function() return SETS end,
        get = function() return editing end,
        set = function(v)
            editing = v == "target" and "target" or "other"
            changed()
        end })
end

local function switch(parent)
    local function on() return ns.IsOn("plates.enabled") end
    local function set(v)
        Daylight.SetOwn("plates.enabled", v == true)
        changed()
    end
    return Controls.Check(parent, { label = "PenUltimate UI enemy nameplates", get = on, set = set,
        desc = "PenUltimate UI's look on hostile units' plates. Friendly plates stay Daylight UI's. Off gives every plate back as Daylight UI draws it.",
        disabled = function() return not Daylight.Plates.Available() end,
        reason = function() return "Daylight UI's nameplates are off, or this version does not offer what PenUltimate UI needs." end,
        reset = { isDefault = function() return not on() end, run = function() set(false) end } })
end

-- source: the key that picks the color; a custom one rests while it names another.
local function swatch(label, key, source)
    local get, set = B.bind(key)
    local function off() return missing() or (source ~= nil and view(editing)[source] ~= "custom") end
    return waiting(key, function(parent)
        return Controls.Swatch(parent, { label = label, get = get, set = function(v) set({ v[1], v[2], v[3] }) end,
            keep = B.keep(key), hold = B.hold(key), source = B.source(key),
            disabled = off, reset = B.reset(key) })
    end)
end

local function pct(label, key, desc) return B.slider(label, key, 0, 100, 1, 100, desc) end

-- Daylight UI's guild line over the rail. Its color and size stay Daylight UI's own settings.
local function showGuild(parent)
    local get, set = B.bind("showGuild")
    return Controls.Check(parent, { label = "Show guild", get = get, set = set, disabled = missing,
        reset = B.reset("showGuild"),
        desc = "A player's <guild>, or an NPC's title, whole over the rail, from its left end. Its color and size are Daylight UI's Guild names settings." })
end

-- How hard the preview's mob is for the player: page state, never saved.
local function hardness(parent)
    local PP = ns.WorkspacePlatePreview
    return Controls.Dropdown(parent, { label = "Enemy in the preview", choices = function() return PP.HARD end, get = PP.Hard,
        set = function(v)
            PP.SetHard(v)
            changed()
        end,
        desc = "Shows the level's color for each difficulty. It changes the preview alone." })
end

-- The set's Threat look as the page reads it: "off", "fill" or "all".
local function look()
    local v = view(editing).threatLook
    return Plates.LOOKS[v] and v or "off"
end

-- A plate takes no threat look before Daylight UI's threat colors are on.
local function calm() return ns.Daylight.Setting("Nameplates", "threat") ~= true end

-- The threat fill's opacity, shown while the Threat look fills the face.
local function threatOpacity(parent)
    local get, set = B.bind("threatAlpha", 100)
    return Controls.Slider(parent, { label = "Threat fill opacity (%)", min = 0, max = 100, step = 1, get = get,
        set = set, keep = B.keep("threatAlpha"), disabled = missing, reset = B.reset("threatAlpha"),
        hidden = function() return calm() or look() == "off" end })
end

-- The face gradient's two ends. While the set's face follows the unit ("Class or reaction") the
-- swatches show the pair of the preview's mobs, which are hostile; a pick switches the set to
-- Custom gradient, seeded with that pair, then changes the end picked.
local FACE_ENDS = { faceLight = 1, faceDark = 2 }
local FACE_TIP = "The health bar is a gradient from its light end at the left to its dark end at the right."

local function previewPair()
    local pair = ns.Style.COMIC.reactions.HOSTILE
    return { unpack(pair[1], 1, 3) }, { unpack(pair[2], 1, 3) }
end

local function faceEnd(label, key)
    local getKey, setKey = B.bind(key)
    local _, setLight = B.bind("faceLight")
    local _, setDark = B.bind("faceDark")
    local _, setSource = B.bind("faceSource")
    local function custom() return view(editing).faceSource == "custom" end
    local function flat() return view(editing).faceSource == "solid" end
    local function get()
        if custom() then return getKey() end
        return (select(flat() and 1 or FACE_ENDS[key], previewPair()))
    end
    local function set(v)
        if not custom() then
            local light, dark = previewPair()
            if flat() then
                light = key == "faceLight" and { v[1], v[2], v[3] } or light
                dark = light
            end
            setLight(light)
            setDark(dark)
            setSource("custom")
        end
        setKey({ v[1], v[2], v[3] })
    end
    local keep = B.gesture(function() return { { "faceLight" }, { "faceDark" }, { "faceSource" } } end)
    return function(parent)
        return Controls.Swatch(parent, { label = label, get = get, set = set, keep = keep, disabled = missing, reset = B.reset(key),
            desc = function()
                if custom() then return FACE_TIP end
                return FACE_TIP .. " It follows the unit's class or reaction now; picking a color switches it to Custom gradient, starting from this pair."
            end })
    end
end

-- The heading over Threat look: what Daylight UI's threat colors do to the set's plates in a
-- group.
local LOOK_TITLES = {
    off = "In a group: the plates look as they do solo (Threat look is Off)",
    fill = "In a group: Daylight UI's threat color fills the health bar, from its light end",
    all = "In a group: Daylight UI's threat color fills the health bar, with its threat border and glow",
}
local function threatTitle() return LOOK_TITLES[look()] end

local BODIES = { { "C", "Full bar" }, { "D", "Low track until targeted" } }
local EDGES = { { "custom", "Custom color" }, { "pair", "Class or reaction" } }
local TONES = { { "auto", "By the bar's color" }, { "custom", "Custom color" } }
local LEVEL_ON = { { "box", "The box" }, { "text", "The number" } }
local BLOOMS = { { "edge", "Edge color" }, { "custom", "Custom color" } }
local WIDTHS = { { "fit", "Fit name" }, { "full", "Full width" }, { "length", "Length" } }
local GHOSTS = { { "drain", "Drain" }, { "fade", "Fade" } }
local FACES = { { "solid", "Class or reaction, flat" }, { "pair", "Class or reaction, gradient" }, { "custom", "Custom gradient" } }
local LOOKS = { { "off", "Off" }, { "fill", "Fill only" }, { "all", "Fill and Daylight UI's border and glow" } }
local LEVELS = { { "daylight", "Daylight UI's level color" }, { "difficulty", "By difficulty" }, { "custom", "Custom color" } }
local QUESTS = { { "daylight", "Daylight UI's quest color" }, { "pair", "Class or reaction" }, { "custom", "Custom color" } }

local function threatLook(parent)
    local c = B.dropdown("Threat look", "threatLook", function() return LOOKS end)(parent)
    local off = c.o.disabled
    c.o.disabled = function() return calm() or off ~= nil and off() end
    c.o.reason = function() return calm() and "Turn on Threat colors first (Threat tab)." or nil end
    return c
end

-- Daylight UI's own target highlight rows (public API.SettingInfo, me.SetSetting): their labels,
-- choices and disabled states are Daylight UI's, and they save into its Nameplates settings.

local function highlight(path, label, kind)
    return Workspace.Consumed("Nameplates", path, { label = label, kind = kind })
end

-- Daylight UI's own plate sizes. They save into its Nameplates settings, and a change of size on a new
-- target eases (Plates.lua onLaid).
local function size(path, name, desc)
    return Workspace.Consumed("Nameplates", path, { name = name, kind = path == "targetScale" and "toggle" or "slider",
        desc = desc .. " Daylight UI's setting." })
end

local comboRows = ns.WorkspaceCombo.plateRows()

-- Your target's plate is always whole, so the low track is the other plates' alone.
local function others() return editing == "other" end
local function lowTrack() return others() and view("other").body == "D" end
local shown = Workspace.ShownWhen

local general = B.rows({
    "Settings for",
    { chooser },
    "Look",
    { shown(others, B.dropdown("Body", "body", function() return BODIES end)), B.check("Daylight UI's target outline", "targetOutline") },
    "Target highlight",
    { highlight("targetStyle", "Target highlight", "dropdown"),
      highlight("targetAccent", "Target highlight in accent color", "toggle") },
    { highlight("targetGlow", "Glow color", "color"), highlight("targetOutline", "Outline color", "color"),
      highlight("targetLight", "Outline light", "dropdown") },
})

-- The one card of sizes. The bars' width and height, for every plate, are on the card after it.
local sizes = B.rows({
    "Size",
    { size("scale", "All plates", "The size of every enemy plate. The sizes below are on top of it."),
      size("targetScale", "Size the target apart", "Your target's plate and the others each have a size of their own while you have a target.") },
    { size("target.scale", "Targeted plate", "The size of your target's plate. Set it and Other plates alike to have them the same size."),
      size("target.width", "Targeted width", "How wide your target's health bar is, as a share of the health bar width."),
      size("target.height", "Targeted height", "How tall your target's health bar is, as a share of the health bar height.") },
    { size("others.scale", "Other plates", "The size of every other plate while you have a target.") },
})

-- The nameplate combo row's switch and look on a tab of their own, so they are there with
-- PenUltimate UI's Target off (WorkspaceCombo.plateRows).

local combo = B.rows(comboRows)

local body = B.rows({
    { chooser },
    "Background",
    { swatch("Background color", "wellColor"), pct("Background opacity (%)", "wellAlpha", "At 0% the plate has Daylight UI's own background.") },
    "Health bar",
    { pct("Health bar opacity (%)", "faceAlpha", "At 0% the plate has Daylight UI's own health color."), shown(lowTrack, pct("Track height (%)", "track")),
      B.dropdown("Bar texture", "faceTexture", ns.Media.BarChoices) },
    { B.dropdown("Health bar color", "faceSource", function() return FACES end),
      faceEnd("Health bar gradient: light end", "faceLight"), faceEnd("Health bar gradient: dark end", "faceDark") },
    { B.slider("End slant (px)", "bodyCut", 0, 24, 0.5) },
    "Printed dots",
    { B.dropdown("Dots color", "toneSource", function() return TONES end), swatch("Custom dots color", "toneCustom", "toneSource") },
    { pct("Dots opacity (%)", "toneAlpha"), B.slider("Dots spacing (px)", "tonePitch", 2, 12, 0.5) },
    { pct("Lost health dots opacity (%)", "fadeAlpha"), B.slider("Lost health dots width (px)", "fadeWidth", 0, 200, 1) },
    "Shine and end line",
    { swatch("Shine color", "shineColor"), pct("Shine opacity (%)", "shineAlpha"), B.slider("Shine size (px)", "shineSize", 0, 8, 0.5) },
    { B.slider("Shine distance from the top (px)", "shineY", 0, 12, 0.5) },
    { swatch("End line color", "slantColor"), pct("End line opacity (%)", "slantAlpha"), B.slider("End line size (px)", "slantSize", 0, 8, 0.25) },
    "Diagonal lines",
    { B.check("Diagonal lines", "hatch"), swatch("Diagonal line color", "hatchColor"), pct("Diagonal line opacity (%)", "hatchAlpha") },
    threatTitle,
    { threatLook, threatOpacity },
    "Quest mobs",
    { B.dropdown("Quest mob color", "questSource", function() return QUESTS end), swatch("Custom quest color", "questColor", "questSource"),
      pct("Quest color opacity (%)", "questAlpha") },
    "Ghost",
    { B.check("Ghost", "ghost"), swatch("Ghost color", "ghostColor"), pct("Ghost opacity (%)", "ghostAlpha") },
    { B.slider("Ghost wait (s)", "ghostDelay", 0, 3, 0.05), B.dropdown("Ghost goes by", "ghostStyle", function() return GHOSTS end) },
    "Edge",
    { B.dropdown("Edge color", "edgeSource", function() return EDGES end), swatch("Custom edge color", "edgeCustom", "edgeSource") },
    { B.slider("Edge size (px)", "edgeSize", 0, 6, 0.25), pct("Edge opacity (%)", "edgeAlpha") },
    { swatch("Outer line color", "keylineColor"), pct("Outer line opacity (%)", "keylineAlpha"),
      B.slider("Outer line size (px)", "keylineSize", 0, 6, 0.25) },
    "Bloom and shadow",
    { B.dropdown("Bloom color", "bloomSource", function() return BLOOMS end), swatch("Custom bloom color", "bloomColor", "bloomSource") },
    { pct("Bloom opacity (%)", "bloomAlpha"), B.slider("Bloom size (px)", "bloomSize", 0, 12, 0.5),
      B.slider("Bloom spread (px)", "bloomSpread", 0, 12, 0.5) },
    { swatch("Shadow color", "shadowColor"), pct("Shadow opacity (%)", "shadowAlpha"),
      B.slider("Shadow size (px)", "shadowSize", 0, 12, 0.5) },
})

local rail = B.rows({
    { chooser },
    "Name rail",
    { B.check("Name rail", "rail"), B.slider("Rail height (px)", "railHeight", 8, 40, 1),
      B.slider("Rail bevel (px)", "railCut", 0, 16, 1) },
    { B.dropdown("Rail width", "railWidth", function() return WIDTHS end), B.slider("Rail length (px)", "railLength", 20, 400, 1) },
    { B.slider("Rail overhang left (px)", "railOverhangLeft", 0, 80, 1),
      B.slider("Rail overhang right (px)", "railOverhangRight", 0, 80, 1) },
    { B.slider("Rail X (px)", "railX", -100, 100, 1), B.slider("Rail Y (px)", "railY", -100, 100, 1) },
    { swatch("Rail background color", "railWellColor"), pct("Rail background opacity (%)", "railWellAlpha") },
    { B.slider("Rail edge size (px)", "railEdgeSize", 0, 6, 0.25), pct("Rail edge opacity (%)", "railEdgeAlpha") },
    "Name",
    { swatch("Name color", "nameColor"), pct("Name opacity (%)", "nameAlpha"),
      B.slider("Name size (px)", "nameSize", 6, 32, 0.5) },
    { showGuild },
    "Level box",
    { B.slider("Level box width (px)", "levelWidth", 12, 60, 1), swatch("Level box background color", "levelWellColor"),
      pct("Level box background opacity (%)", "levelWellAlpha") },
    { B.dropdown("Level color shows on", "levelOn", function() return LEVEL_ON end), swatch("Level number color", "levelInk") },
    { B.dropdown("Level color", "levelSource", function() return LEVELS end), swatch("Custom level color", "levelColor", "levelSource") },
    { pct("Level opacity (%)", "levelAlpha"), B.slider("Level size (px)", "levelSize", 6, 32, 0.5) },
    { hardness },
    "Crest",
    { B.check("Crest", "crest"), B.slider("Crest size (px)", "crestSize", 6, 40, 1), pct("Crest opacity (%)", "crestAlpha", "The crest and its box. At 0% the plate has Daylight UI's own mark.") },
    { swatch("Crest box color", "crestWellColor"), pct("Crest box opacity (%)", "crestWellAlpha") },
})

-- The debuffs' look and the cast bar's, one for both sets, so their settings stand beside Daylight UI's (plates.aura<Name>, plates.cast<Name>).
local flat = Workspace.Binder({ store = function() return ns.mod and ns.mod.db.plates or Plates.Defaults() end, missing = missing,
    changed = changed, defaults = Plates.Defaults(), set = function(key, v) Daylight.SetOwn("plates." .. key, v) end,
    redraw = function()
        ns.PlateAuras.Apply()
        Plates.Repaint()
    end })

local AURA_LOOKS = { { "paper", "Paper tags" }, { "daylight", "Daylight UI" } }

local function notPaper() return missing() or ns.Get("plates.auraLook") ~= "paper" end

local function flatColor(label, key, off)
    local get, set = flat.bind(key)
    return function(parent)
        return Controls.Swatch(parent, { label = label, get = get, set = function(v) set({ v[1], v[2], v[3] }) end,
            keep = flat.keep(key), hold = flat.hold(key), disabled = off, reset = flat.reset(key) })
    end
end

local function flatAmount(label, key, lo, hi, step, unit, off)
    local k = unit == "ms" and 1 or 100
    local get, set = flat.bind(key, k)
    return function(parent)
        return Controls.Slider(parent, { label = label, min = lo, max = hi, step = step, unit = unit or "%", get = get, set = set,
            keep = flat.keep(key), disabled = off, reset = flat.reset(key) })
    end
end

local function auraColor(label, key) return flatColor(label, key, notPaper) end
local function auraAmount(label, key, lo, hi, step, unit) return flatAmount(label, key, lo, hi, step, unit, notPaper) end

local debuffs = flat.rows({
    "Buffs, debuffs and crowd control (on every enemy plate)",
    { flat.check("Crowd control beside your debuffs", "ccBeside") },
    { flat.dropdown("Icon look", "auraLook", function() return AURA_LOOKS end),
      auraAmount("Drop in time (ms)", "auraEase", 0, 600, 10, "ms") },
    { auraAmount("Tag height (% of the icon)", "auraTag", 20, 100, 1), auraAmount("Tag opacity (%)", "auraAlpha", 0, 100, 5),
      auraColor("Tag text color", "auraText") },
    { auraColor("Icon outline color", "auraInk"), auraAmount("Icon outline (% of the icon)", "auraLine", 0, 15, 0.5),
      auraAmount("Icon rim (% of the icon)", "auraRim", 0, 20, 0.5) },
    { auraColor("Buff paper color", "auraColor"), auraColor("Color without a type", "auraNone") },
    { auraColor("Stack plate color", "auraCountColor"),
      auraAmount("Stack plate (% of the icon)", "auraCount", 0, 100, 1) },
    { auraColor("Time shade color", "auraDrain"), auraAmount("Time shade opacity (%)", "auraDrainAlpha", 0, 100, 5) },
})

-- The cast bar's look, one for both sets. Its colors are the cast bars' of Global appearance.
local CAST_LOOKS = { { "comic", "Slanted" }, { "daylight", "Daylight UI" } }

local function notSlanted() return missing() or ns.Get("plates.castLook") ~= "comic" end

local function castColor(label, key) return flatColor(label, key, notSlanted) end
local function castAmount(label, key, hi) return flatAmount(label, key, 0, hi, 5, "%", notSlanted) end

local castBar = flat.rows({
    "Cast bar (on every enemy plate)",
    { flat.dropdown("Cast bar look", "castLook", function() return CAST_LOOKS end) },
    { castColor("Cast dots color", "castDotsColor"), castAmount("Cast dots opacity (%)", "castDots", 100) },
    { castColor("Burst color", "castBurstColor"), castAmount("Burst opacity (%)", "castBurst", 100),
      castAmount("Burst size (% of the bar)", "castBurstSize", 400) },
})

local draw = ns.WorkspacePlatePreview.Draw

-- Daylight UI's settings of the plates' other parts, under PenUltimate UI's sample (WorkspacePlatePreview TABS), or for friendly plates, which
-- have no look of PenUltimate UI's, Daylight UI's own. own: PenUltimate UI's rows before them.
-- note: the preview's (WorkspacePreview NOTE).
local Theirs = ns.WorkspaceTheirs
local function section(id, label, ...)
    local cards = { ... }
    local tab = { id = id, label = label, rows = Theirs.Rows(cards[1].own, cards), specimen = draw[id] }
    if tab.specimen then
        tab.preview = { note = cards[1].note or "plateWhole", parts = ns.WorkspacePlatePreview.PARTS }
    else
        local whole
        tab.specimen, tab.specimenHeight, whole = Theirs.Sample(cards[1][1], 240, 420)
        tab.preview = { note = "theirs", parts = { ns.WorkspaceReveal.Part("plates", id, nil, whole) } }
    end
    return tab
end

Workspace.AddModule({
    id = "plates", label = "Enemy nameplates",
    enabled = "plates.enabled", switch = switch,
    subtitle = "PenUltimate UI's look on hostile units' plates",
    preview = { note = "plate", parts = ns.WorkspacePlatePreview.PARTS },
    tabs = {
        { id = "general", label = "General", rows = general, specimen = draw.general },
        { id = "body", label = "Body", rows = body, specimen = draw.body },
        { id = "rail", label = "Rail", rows = rail, specimen = draw.rail, actions = B.actions("text") },
        { id = "combo", label = Daylight.Plates.PointsName(ns.WorkspacePreview.OwnClass()),
          rows = Theirs.Rows(combo, { { "Nameplates.target", "Combo points", "Class resources" } }), specimen = draw.combo, preview = { note = "platePoints", parts = ns.WorkspacePlatePreview.PARTS } },
        section("place", "Size and place", { "Nameplates.plates", Theirs.REST, own = sizes },
            { "Nameplates.target", "Sizing", "Target highlight", "Target arrows", "Other plates", "Out of range", "Not in the fight", "Your focus", Theirs.REST }),
        section("texts", "Texts and marks", { "Nameplates.bars", "Name", "Health text", "Level", "Guild names", "NPC jobs", "Enemy's target", "Quest mark", "DoT skull", "Raid marker",
            labels = { levelColor = "Daylight UI's level color", levelCustom = "Daylight UI's custom level color" } }),
        section("mobs", "Special mobs", { "Nameplates.bars", "Special mobs", "Execute range", "Execute icon", "Health bar", "Power bar", "Bar animation", Theirs.REST,
            labels = { questColor = "Daylight UI's quest color" }, note = "plateKinds" }),
        section("threat", "Threat", { "Nameplates.threat", Theirs.REST, note = "plateKinds" }),
        section("cast", "Cast bar", { "Nameplates.cast", Theirs.REST, own = castBar }),
        section("auras", "Auras", { "Nameplates.auras", Theirs.REST, own = debuffs }),
        section("friendly", "Friendly plates", { "Nameplates.friendly", Theirs.REST }),
    },
})
