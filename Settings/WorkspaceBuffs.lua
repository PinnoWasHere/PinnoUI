-- The Buffs page (docs/tasks/p2-buffs.yaml): the switch, then each layer PinnoUI draws on
-- Daylight UI's standalone buff and debuff bars, with its color, opacity and size. Every control
-- is one of PinnoUI's own buffs settings through Daylight.SetOwn, with its reset mark. Opening
-- the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style, Media = ns.Workspace, ns.Controls, ns.Daylight, ns.Style, ns.Media
local S, PAPER = Style.BUFFS, Style.AURA.paper

local function changed() Workspace.Refresh() end

local function sameValue(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for i = 1, math.max(#a, #b) do if a[i] ~= b[i] then return false end end
    return true
end

-- One buffs setting: get, set, and its reset mark back to the shipped default.
local function own(key)
    local path = "buffs." .. key
    local function set(v) Daylight.SetOwn(path, v); changed() end
    local function default()
        local v = ns.DEFAULTS.buffs[key]
        if type(v) == "table" then return { v[1], v[2], v[3] } end
        return v
    end
    return function() return ns.Get(path) end, set, {
        isDefault = function() return sameValue(ns.Get(path), default()) end,
        run = function() set(default()) end,
    }, Workspace.OwnKeep(path, changed)
end

local function unavailable() return not Daylight.Buffs.Available() end

local function reason() return "Daylight UI's Buffs module must be on." end

local function switch(parent)
    local get, set, reset = own("enabled")
    return Controls.Check(parent, { label = "PinnoUI buff bars",
        desc = "Daylight UI's buff and debuff bars beside the minimap in PinnoUI's look: a drop shadow, the clock "
            .. "sweep and PinnoUI's numbers. Their layout, sizes, categories, filters and timers stay Daylight UI's. "
            .. "Changes wait for the end of a fight. Off gives Daylight UI's look back.",
        get = function() return get() == true end, set = function(v) set(v == true) end,
        disabled = unavailable, reason = reason, reset = reset })
end

local function check(label, key, desc, off)
    return function(parent)
        local get, set, reset = own(key)
        return Controls.Check(parent, { label = label, desc = desc,
            get = function() return get() ~= false end, set = function(v) set(v == true) end,
            disabled = off, reset = reset })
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
        return Controls.Slider(parent, { label = label, min = 0, max = 100, step = 5, unit = "%", disabled = off,
            get = function() return (get() or 0) * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset })
    end
end

-- A slider in the setting's own units (physical px for the drop, logical units for text). share: it is a share, shown in percent.
local function amount(label, key, lo, hi, step, off, share)
    return function(parent)
        local get, set, reset, keep = own(key)
        local k = share and 100 or 1
        return Controls.Slider(parent, { label = label, min = lo, max = hi, step = step or 1, unit = share and "%" or "px", disabled = off,
            get = function() return (get() or lo / k) * k end, set = function(v) set(v / k) end, keep = keep, reset = reset })
    end
end

local function dropdown(label, key, choices, desc, off)
    return function(parent)
        local get, set, reset = own(key)
        return Controls.Dropdown(parent, { label = label, desc = desc, choices = choices, get = get, set = set,
            disabled = off, reset = reset })
    end
end

local function paper() return ns.Get("buffs.look") == "paper" end
local function notPaper() return not paper() end
local function notCustom() return paper() or ns.Get("buffs.edgeSource") ~= "custom" end
local function noSwipe() return paper() or not ns.Switch("buffs.swipe", true) end

local LOOKS = function() return { { "paper", "Paper tags" }, { "daylight", "Daylight UI" } } end

local EDGE = function() return { { "category", "Category (Daylight UI)" }, { "custom", "Custom" } } end

local OUTLINES = function() return { { "", "None" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } } end

local function fonts()
    local out = { { Style.TYPE.numbers.font, "General numbers font" }, { Media.GENERAL, "General font" } }
    for _, k in ipairs(Media.FONT_ORDER) do out[#out + 1] = { k, Media.FONT_NAMES[k] or k } end
    return out
end

local rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end,
    changed = changed, set = function() end, defaults = {} }).rows({
    "Look",
    { dropdown("Look", "look", LOOKS, "Paper tags: a square icon in ink with its time on a tag under it, as on the unit frames. "
        .. "Daylight UI: its own icons with the edge, shadow, sweep and text below.") },
    "Paper tags",
    { swatch("Tag color", "paperColor", PAPER.color, notPaper), percent("Tag opacity (%)", "paperAlpha", notPaper),
      amount("Tag height (% of the icon)", "paperTag", 20, 100, 1, notPaper, true) },
    { swatch("Tag text color", "paperText", PAPER.text, notPaper), swatch("Icon ink color", "paperInk", PAPER.ink, notPaper),
      amount("Icon ink (% of the icon)", "paperLine", 0, 15, 0.5, notPaper, true) },
    { amount("Debuff rim (% of the icon)", "paperRim", 0, 20, 0.5, notPaper, true),
      swatch("Stack plate color", "paperCountColor", PAPER.countColor, notPaper),
      amount("Stack plate (% of the icon)", "paperCount", 0, 100, 1, notPaper, true) },
    { swatch("Closing ink color", "paperDrain", PAPER.drain, notPaper), percent("Closing ink opacity (%)", "paperDrainAlpha", notPaper) },
    "Edge (its thickness and corners are Daylight UI's Buffs settings)",
    { dropdown("Edge color", "edgeSource", EDGE,
        "Category: each buff's category color from Daylight UI. Custom: one color on every buff. "
            .. "A debuff's edge always keeps its dispel type's color.", paper),
      swatch("Edge custom color", "edgeColor", Style.COMIC.ink, notCustom),
      percent("Edge opacity (%)", "edgeAlpha", notCustom) },
    "Shadow",
    { swatch("Shadow color", "shadowColor", S.shadow, paper), percent("Shadow opacity (%)", "shadowAlpha", paper) },
    { amount("Shadow spread (px)", "shadowSpread", 0, 8, 1, paper), amount("Shadow drop (px)", "shadowDrop", 0, 8, 1, paper) },
    "Clock sweep",
    { check("Clock sweep", "swipe", "Shades the time that has passed over the icon.", paper),
      swatch("Sweep color", "swipeColor", S.swipe, noSwipe), percent("Sweep opacity (%)", "swipeAlpha", noSwipe) },
    "Icon",
    { percent("Inner shade opacity (%)", "shadeAlpha", paper) },
    "Text (the timer keeps Daylight UI's color, warming as it runs out)",
    { dropdown("Text font", "font", fonts, nil, paper), dropdown("Text outline", "outline", OUTLINES, nil, paper) },
    { amount("Timer size", "timeSize", 4, 20, 0.5, paper), amount("Stacks size", "stacksSize", 4, 20, 0.5, paper) },
    { swatch("Stacks color", "stacksColor", S.stacks, paper), percent("Stacks opacity (%)", "stacksAlpha", paper) },
})

local Theirs = ns.WorkspaceTheirs
local function section(id, label, own, ...)
    return { id = id, label = label, rows = Theirs.Rows(own, { ... }), specimen = ns.WorkspaceBuffsPreview.Draw }
end

Workspace.AddModule({
    id = "buffs", label = "Buffs",
    enabled = "buffs.enabled", switch = switch,
    subtitle = "Daylight UI's buff and debuff bars beside the minimap",
    tabs = { section("general", "General", rows),
        section("buffbar", "Buff bar", nil, { "Buffs.buffs", "Bar", "Filter", "Text", Theirs.REST }),
        section("debuffbar", "Debuff bar", nil, { "Buffs.debuffs", Theirs.REST }),
        section("missing", "Missing buffs", nil, { "Buffs.buffs", "Missing buffs", "Missing buffs look", "Raid buffs", "Self buffs", "Consumables",
            "Combine into one icon" }),
        section("categories", "Categories", nil, { "Buffs.categories", Theirs.REST }) },
    preview = { note = "buffs" },
})
