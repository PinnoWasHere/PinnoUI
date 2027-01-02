-- The Healer mana page (docs/tasks/healer-mana-settings-coverage.md): the list's switch, who it shows, its size and place, every
-- layer it draws, its text and its fade. The preview is the list's own drawing (HealerMana.lua) on its three samples. Opening the
-- page saves nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Layout, Geometry, Media, HM =
    ns.Workspace, ns.Controls, ns.Daylight, ns.Layout, ns.Geometry, ns.Media, ns.HealerMana

local WH = {}
ns.WorkspaceHealerMana = WH

local MOVER = Layout.MoverKey(HM.KEY)
local st = HM.Settings
local function missing() return Workspace.CannotStore(HM.KEY) end
local function changed() Workspace.Refresh() end

local B = Workspace.Binder({ store = st, edit = HM.Edit, raw = HM.Saved, missing = missing, changed = changed, set = HM.Set,
    redraw = HM.Update, defaults = HM.DEFAULTS, link = HM.KEY })
local slider, dropdown, check = B.slider, B.dropdown, B.check
local function percent(label, key) return slider(label, key, 0, 100, 1, 100) end

-- A color's row. It rests while the setting source names another color, with why.
local function color(label, key, source, why)
    local get, set = B.bind(key)
    local function other() return source ~= nil and st()[source] ~= "custom" end
    return function(parent)
        return Controls.Swatch(parent, { label = label, get = get, set = function(v) set({ v[1], v[2], v[3] }) end,
            keep = B.keep(key), hold = B.hold(key), reset = B.reset(key),
            disabled = function() return missing() or other() end,
            reason = function() if not missing() and other() then return why end end })
    end
end

local function scale(parent)
    return Controls.Slider(parent, { label = "Scale %", min = 50, max = 200, step = 5, disabled = missing,
        get = function() return Daylight.Mover.PieceScale(MOVER) * 100 end,
        set = function(v) Daylight.Mover.SetPieceScale(MOVER, v / 100); HM.Update(); changed() end,
        keep = Workspace.ScaleKeep(function() return MOVER end, function() HM.Update(); changed() end),
        reset = { isDefault = function() return math.abs(Daylight.Mover.PieceScale(MOVER) - 1) < 1e-6 end,
            run = function() Daylight.Mover.SetPieceScale(MOVER, 1); HM.Update(); changed() end } })
end

local x, y, resetPosition = Workspace.MoverRows(MOVER, { name = "List", why = function() end,
    desc = "The list's center from the screen's center, as /puui unlock's X and Y. It keeps its place as healers come and go: "
        .. "the box there holds three." })

local GROUPS = function() return { { "both", "Parties and raids" }, { "party", "Parties" }, { "raid", "Raids" } } end
local BARS = function() return { { "class", "Class color" }, { "custom", "Custom color" } } end
local INKS = function() return { { "auto", "Automatic" }, { "custom", "Custom color" } } end
local FADES = function()
    return { { "never", "Never" }, { "ooc", "Out of combat" }, { "combat", "In combat" }, { "always", "Always" } }
end

local general = B.rows({
    "What shows",
    { dropdown("Show in", "showIn", GROUPS), check("Only in combat", "onlyCombat") },
    "Size",
    { slider("Bar width (px)", "width", 80, 400), slider("Bar height (px)", "height", 8, 40), slider("Spacing (px)", "spacing", 0, 30) },
    { scale, check("Grow up", "growUp") },
    "Place",
    { x, y, resetPosition },
})

local colors = B.rows({
    "Bar",
    { dropdown("Bar color", "barColor", BARS), color("Custom bar color", "barCustom", "barColor", "The bars use this while Bar color is Custom color."),
        percent("Bar opacity", "barAlpha") },
    { color("Track color", "trackColor"), percent("Track opacity", "trackAlpha") },
    "Low mana",
    { slider("Low mana at (%)", "low", 0, 90, 5, nil, "A healer at or under this much mana gets the low mana color. 0 never does."),
        color("Low mana color", "lowColor"), percent("Low mana opacity", "lowAlpha") },
})

local text = B.rows({
    "Name and percent",
    { dropdown("Text font", "font", function() return Media.FontChoices() end), slider("Text size (px)", "textSize", 6, 24) },
    { dropdown("Text color", "textColor", INKS), color("Custom text color", "textCustom", "textColor",
        "The text uses this while Text color is Custom color. Automatic is black or white, whichever reads on the bar."),
        percent("Text opacity", "textAlpha") },
})

local fade = B.rows({
    "Fade",
    {
        function(parent)
            local get, set = B.fadeBind("mode")
            return Controls.Dropdown(parent, { label = "Fade", choices = FADES, get = get, set = set, disabled = missing,
                reset = B.fadeReset("mode") })
        end,
        B.fadeSlider("Opacity %", "opacity", 0, 100, 5, 100),
        B.fadeSlider("Faded opacity %", "alpha", 0, 100, 5, 100),
    },
    { B.fadeCheck("Show on mouseover", "mouseover"), B.fadeCheck("Show with a target", "target"),
        B.fadeCheck("Only enemies", "targetEnemy", "target") },
    { B.fadeSlider("Delay (s)", "delay", 0, 10, 0.5) },
})

-- == The preview ==

local stage = ns.WorkspacePreview.NewStage({ HM.KEY })
local sample

local function lay()
    HM.Prepare()                                    -- its live box too, so a list that is off can be placed
    sample = sample or HM.NewSample(stage.frame)
    HM.DrawSample(sample)
    return Geometry.SizePx(sample.host)
end

local function drawSample(frame) stage.Draw(frame, lay) end
function WH.Sample() return sample end

-- What a click on each part opens (WorkspaceReveal.lua).
local function part(section, card, region)
    return { to = { page = "healermana", section = section, row = card }, at = function(add)
        for _, r in ipairs(sample and sample.list.rows or {}) do region(add, r) end
    end }
end
local parts = {
    part("colors", "Bar", function(add, r) add(r.bar) end),
    part("text", "Name and percent", function(add, r) add(r.name); add(r.value) end),
}

local tabs = {}
for i, t in ipairs({
    { "general", "General", general },
    { "colors", "Colors", colors }, { "text", "Text", text }, { "fade", "Fade", fade },
}) do
    tabs[i] = { id = t[1], label = t[2], rows = t[3], specimen = drawSample }
end

Workspace.AddModule({
    id = "healermana", label = "Healer mana",
    enabled = "healerMana.enabled",
    switch = Workspace.ModuleSwitch("healerMana.enabled", "PenUltimate UI healer mana",
        "A mana bar for each healer in your group, in place of Daylight UI's list. Off gives Daylight UI's back as you had it.", HM.KEY),
    subtitle = "The mana of your group's healers",
    preview = { note = "healermana", parts = parts }, tabs = tabs,
})
