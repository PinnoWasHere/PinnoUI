-- The Target page's Combo points tab (docs/tasks/p2-combo.yaml): the switch, the pips' width, height,
-- spacing and place, then each layer PenUltimate UI draws with its color, opacity and size. The same for the
-- row under a nameplate, which the Enemy nameplates page shows (plateRows). PenUltimate UI's controls go through Daylight.SetOwn with a
-- reset mark. The pips' size, spacing and place and the fill's colors are Daylight UI's own
-- settings, shown here as its rows; the side, stretch and full color stay on its page. Opening the
-- tab writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style = ns.Workspace, ns.Controls, ns.Daylight, ns.Style
local S = Style.COMBO

local function changed() Workspace.Refresh() end

-- One combo setting: get, set, and its reset mark back to the shipped default.
local function own(key)
    local path = "combo." .. key
    local function set(v) Daylight.SetOwn(path, v); changed() end
    local function get() return ns.Get(path) end
    return get, set, Workspace.OwnReset(ns.DEFAULTS.combo[key], get, set), Workspace.OwnKeep(path, changed)
end

local function unavailable() return not Daylight.Combo.Available() end

local function reason()
    local _, why = Daylight.Combo.Available()
    return why or ""
end

local function switch(parent)
    local get, set, reset = own("enabled")
    return Controls.Check(parent, { label = "PenUltimate UI combo points",
        desc = "Daylight UI's combo points on PenUltimate UI's Target frame, in PenUltimate UI's look: dark pips that "
            .. "fill with the combo color as they light. On from the start. Their size, place and colors are Daylight UI's combo "
            .. "point settings (Unit frames, Combo Points & Range), shown on this tab. "
            .. "Changes wait for the end of a fight. Off, this frame has no combo points.",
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

local function percent(label, key, off, lo, desc)
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, desc = desc, min = lo or 0, max = 100, step = 1, unit = "%", disabled = off,
            get = function() return (get() or 0) * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset })
    end
end

local function amount(label, key, lo, hi, step, off, desc)
    return function(parent)
        local get, set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, desc = desc, min = lo, max = hi, step = step or 1,
            disabled = off, get = function() return get() or lo end, set = set, keep = keep, reset = reset })
    end
end

local function dropdown(label, key, choices, desc, off)
    return function(parent)
        local get, set, reset = own(key)
        return Controls.Dropdown(parent, { label = label, desc = desc, choices = choices, get = get, set = set,
            disabled = off, reset = reset })
    end
end

-- One of Daylight UI's combo settings, the same row its own page shows (Workspace.Consumed): the
-- pips' size, which is the housing's, and the fill's colors, which are the track's. Each is
-- marked as Daylight UI's, with a line on what else it changes.
local SIZE_REACH = "Daylight UI's setting: it stays when PenUltimate UI's combo points are off."
local COLOR_REACH = "Daylight UI's setting: it also colors the combo points on the personal display "
    .. "and on your target's nameplate, and stays when PenUltimate UI's combo points are off."

local function native(path, label, kind, desc, scope, range)
    return Workspace.Consumed(scope or "UnitFrames", path, { label = label, kind = kind or "slider", range = range,
        mark = " (Daylight UI)", desc = desc })
end

-- The points' own size, which Daylight UI's rows call a pip's.
local function size(path, name)
    return Workspace.Consumed("UnitFrames", path, { name = name, kind = "slider", mark = " (Daylight UI)", desc = SIZE_REACH })
end

-- The nameplate rows' names are short, so they stand whole beside their sliders.
local function named(name, scope, path, kind, desc, bars)
    return Workspace.Consumed(scope, path, { name = name, kind = kind, bars = bars, desc = desc })
end

local function texture(path, scope, desc)
    return Workspace.Consumed(scope, path, { label = "Combo point texture", kind = "dropdown", bars = true,
        mark = " (Daylight UI)", desc = desc })
end

-- Up / down stops where the row meets the frame's own room (Daylight.Combo.Limits).
local function rowRange(lo, hi)
    if ns.Combo.State() ~= "on" then return lo, hi end
    local function now(key) return (Daylight.SettingInfo("UnitFrames", "combo." .. key) or {}).value end
    return Daylight.Combo.Limits(now("anchor"), now("side"), lo, hi)
end

local PLATE_REACH = "Daylight UI's nameplate setting: it stays when PenUltimate UI's nameplates are off."

local GLOW = function() return { { "pigment", "Combo point color (Daylight UI)" }, { "custom", "Custom" } } end

-- The hatch's other settings show once its opacity is over 0.
local function hatched(key, make)
    return Workspace.ShownWhen(function() return Workspace.Over0(ns.Get("combo." .. key)) end, make)
end

local function noHatch() return not ns.Switch("combo.hatch", true) end
local function pigmentGlow() return ns.Get("combo.glowSource") ~= "custom" end

local P = Style.COMBO_PLATE
local K = ns.Combo.PLATE_KEYS
local function plateNoHatch() return not ns.Switch("combo." .. K.hatch, true) end
local function platePigmentGlow() return ns.Get("combo." .. K.glowSource) ~= "custom" end

-- The nameplate rows, in the Target's order: the
-- Daylight UI's switch for the row; its width, height, spacing and place; then the fill, housing, edge,
-- shadow and stroke. Daylight UI's own settings drive what it has (whether the row shows, the pips'
-- height and spacing, the fill's colors); PenUltimate UI's plate* settings the rest.

-- Retail's row is your class's resource, whose colors are Daylight UI's own on its Class resources page.

local function plateRows()
    local retail = Daylight.Retail()
    local fill = { named("Texture", "Nameplates", "media.combo", "dropdown", PLATE_REACH, true) }
    if not retail then
        table.insert(fill, 1, named("Colors", "UnitFrames", "combo.colorMode", "dropdown", COLOR_REACH))
        table.insert(fill, 2, named("Color", "UnitFrames", "combo.color", "color", COLOR_REACH))
    end
    return {
        { named(Daylight.Plates.PointsRow(ns.WorkspacePreview.OwnClass()), "Nameplates", "comboPoints", "toggle",
            retail and "Your class's points (combo points, Holy Power, chi and the rest) under your target's nameplate. Daylight UI's setting."
                or "Your combo points under your target's nameplate, for rogues and druids in cat form. Daylight UI's setting.") },
        { percent("Row width (%)", "plateWidth", nil, 30, "100% is as wide as the bottom border of the health bar, on every plate size."),
          named("Height", "Nameplates", "comboHeight", "slider", PLATE_REACH), named("Spacing", "Nameplates", "comboGap", "slider", PLATE_REACH) },
        { amount("Plate X (px)", "plateX", -50, 50, 1, nil, "Moves the row left or right from the middle of the health bar."),
          amount("Plate Y (px)", "plateY", -50, 50, 1, nil,
            "Moves the row up or down from its place at the health bar. The cast bar stays where Daylight UI puts it.") },
        "Plate fill",
        fill,
        { percent("Plate fill height (% of the point)", K.track, nil, 10), percent("Plate fill opacity (%)", K.trackAlpha) },
        { percent("Plate diagonal line opacity (%)", K.hatchAlpha, nil, nil, "Faint diagonal lines over the lit fill. 0 draws none."),
          hatched(K.hatchAlpha, check("Plate diagonal lines", K.hatch)),
          hatched(K.hatchAlpha, swatch("Plate diagonal line color", K.hatchColor, P.hatch, plateNoHatch)) },
        { hatched(K.hatchAlpha, amount("Plate diagonal line spacing (px)", K.hatchPitch, 3, 16, 1, plateNoHatch)) },
        "Plate backing",
        { swatch("Plate backing color", K.housingColor, P.housing), percent("Plate backing opacity (%)", K.housingAlpha) },
        "Plate edge",
        { swatch("Plate edge color", K.edgeColor, P.edge), percent("Plate edge opacity (%)", K.edgeAlpha),
          amount("Plate edge size (px)", K.edgeSize, 0, 3) },
        "Plate shadow",
        { swatch("Plate shadow color", K.shadowColor, P.shadow), percent("Plate shadow opacity (%)", K.shadowAlpha) },
        { amount("Plate shadow spread (px)", K.shadowSpread, 0, 4), amount("Plate shadow drop (px)", K.shadowDrop, 0, 4) },
        "Plate lit stroke",
        { dropdown("Plate stroke color", K.glowSource, GLOW,
            "Combo point color: each pip's own color from Daylight UI, its full color included. Custom: one color."),
          swatch("Plate stroke custom color", K.glowColor, P.pigment, platePigmentGlow) },
        { percent("Plate stroke opacity (%)", K.glowAlpha), amount("Plate stroke size (px)", K.glowSize, 0, 3) },
    }
end

-- The Target's rows: the switch; the pips' width, height, spacing and place (Daylight UI's own
-- settings); then the fill, housing, edge, shadow and stroke. No
-- number is drawn on the pips (owner, 2026-12-18).

local spec = {
    { switch },
    "Size and place",
    { size("combo.size", "Combo point width"), size("combo.height", "Combo point height"),
      native("combo.gap", "Combo point spacing", nil, SIZE_REACH) },
    { native("combo.x", "Combo points left / right", nil, SIZE_REACH),
      native("combo.y", "Combo points up / down", nil, "Moves the row away from the frame. It stops where the row meets the frame or its "
          .. "cast bar. " .. SIZE_REACH, nil, rowRange) },
    "Fill",
    { native("combo.colorMode", "Combo point colors", "dropdown", COLOR_REACH),
      native("combo.color", "Combo point color", "color", COLOR_REACH), texture("combo.media.bar", "UnitFrames", SIZE_REACH) },
    { percent("Fill height (% of the point)", "track", nil, 10), percent("Fill opacity (%)", "trackAlpha") },
    { percent("Diagonal line opacity (%)", "hatchAlpha", nil, nil, "Faint diagonal lines over the lit fill. 0 draws none."),
      hatched("hatchAlpha", check("Diagonal lines", "hatch")), hatched("hatchAlpha", swatch("Diagonal line color", "hatchColor", S.hatch, noHatch)) },
    { hatched("hatchAlpha", amount("Diagonal line spacing (px)", "hatchPitch", 3, 16, 1, noHatch)) },
    "Backing",
    { swatch("Backing color", "housingColor", S.housing), percent("Backing opacity (%)", "housingAlpha") },
    "Edge",
    { swatch("Edge color", "edgeColor", S.edge), percent("Edge opacity (%)", "edgeAlpha"),
      amount("Edge size (px)", "edgeSize", 0, 4) },
    "Shadow",
    { swatch("Shadow color", "shadowColor", S.shadow), percent("Shadow opacity (%)", "shadowAlpha") },
    { amount("Shadow spread (px)", "shadowSpread", 0, 8), amount("Shadow drop (px)", "shadowDrop", 0, 8) },
    "Lit stroke",
    { dropdown("Stroke color", "glowSource", GLOW,
        "Combo point color: each pip's own color from Daylight UI, its full color included. Custom: one color."),
      swatch("Stroke custom color", "glowColor", S.pigment, pigmentGlow) },
    { percent("Stroke opacity (%)", "glowAlpha"), amount("Stroke size (px)", "glowSize", 0, 4) },
}

local rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end,
    changed = changed, set = function() end, defaults = {} }).rows(spec)

ns.WorkspaceCombo = { rows = rows, plateRows = plateRows }
