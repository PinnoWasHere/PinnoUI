-- The Data bar page (D22, docs/tasks/databar-page.yaml). Every setting Daylight UI has for its data bar is here and edited in place
-- (Workspace.Consumed), its switch in the header. PinnoUI's own are the bar's look with every part the comic looks draw (DataBarLook.lua), and
-- for the look "Daylight UI's" the line's form, thickness, color, opacity and bent ends. X and Y are the
-- bar's own mover in Daylight UI. "Data bar border" is a windows setting (Shells.lua). Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style = ns.Workspace, ns.Controls, ns.Daylight, ns.Style
local DD, get = Daylight.DataBar, ns.DataBar.Get

local function changed() Workspace.Refresh() end

local function unfit() return ns.Compat.Why("databar") end

local function why()
    if unfit() then return unfit() end
    if not DD.Available() then return "Daylight UI's info panel is off." end
    return not DD.On() and "The data bar is off." or nil
end

-- == Daylight UI's settings ==

local function theirs(key, label, kind, desc)
    return Workspace.Consumed("InfoPanel", "databar." .. key, { label = label, kind = kind or "slider", reason = why, desc = desc })
end

local function comic() return ns.DataBarLook.Picked() ~= nil end

-- One the comic looks draw nothing of.
local function plain(key, label, kind, desc)
    return Workspace.Consumed("InfoPanel", "databar." .. key, { label = label, kind = kind or "slider", desc = desc,
        disabled = function() return DD.Available() and comic() end,
        reason = function() return why() or "For the look Daylight UI's." end })
end

-- == PinnoUI's own ==

local function own(key)
    local path, default = "databar." .. key, ns.DEFAULTS.databar[key]
    local function set(v)
        Daylight.SetOwn(path, v)
        changed()
    end
    local function isDefault()
        local v = get(key)
        if type(v) ~= "table" then return v == default end
        return v[1] == default[1] and v[2] == default[2] and v[3] == default[3]
    end
    return set, { isDefault = isDefault, run = function() set(type(default) == "table" and { unpack(default) } or default) end },
        Workspace.OwnKeep(path, changed)
end

local function held() return unfit() ~= nil or DD.LineClaimed() or comic() end
local function straight() return held() or get("lineForm") ~= "slanted" end
local function whyLine()
    return unfit() or DD.LineClaimed() and "Another addon draws this line." or comic() and "For the look Daylight UI's: the comic looks have no line along the top." or nil
end
local function whyStraight() return whyLine() or "For the slanted line." end

-- Daylight UI's own switch, so it works on a version of Daylight UI whose claims are not read too.

local accent = Workspace.Consumed("InfoPanel", "databar.line", { label = "Data bar accent line", kind = "toggle",
    disabled = function() return DD.Available() and held() end, reason = function() return why() or whyLine() end, desc = "The line along the top of the bar, in either form." })

local function form(parent)
    local set, reset = own("lineForm")
    return Controls.Dropdown(parent, { label = "Data bar line form", choices = function() return Style.DATABAR.forms end, disabled = held, reason = whyLine,
        desc = "Slanted is the line of the text banners: its left end bends down along the bar's end and its right end rises past the bar. Daylight UI's "
            .. "runs straight along the top. Either shows with the Windows page off too.",
        get = function() return get("lineForm") end, set = set, reset = reset })
end

local function thickness(parent)
    local set, reset, keep = own("lineSize")
    return Controls.Slider(parent, { label = "Data bar line thickness", min = 0, max = 12, step = 1, unit = "px", disabled = held, reason = whyLine,
        get = function() return get("lineSize") end, set = set, keep = keep, reset = reset })
end

local SOURCES = { { "auto", "Automatic" }, { "class", "Class color" }, { "custom", "One color" } }

local function source(parent)
    local set, reset = own("lineSource")
    return Controls.Dropdown(parent, { label = "Data bar line color", choices = function() return SOURCES end, disabled = held, reason = whyLine,
        desc = "Automatic gives Daylight UI's line the windows' border color, or Daylight UI's accent while Everything else on the Windows page is off, "
            .. "and the slanted line your class color.",
        get = function() return get("lineSource") end, set = set, reset = reset })
end

local function custom(parent)
    local set, reset, keep = own("lineColor")
    return Controls.Swatch(parent, { label = "Custom data bar line color", disabled = function() return held() or get("lineSource") ~= "custom" end,
        get = function() return { unpack(get("lineColor")) } end, set = function(v) set({ v[1], v[2], v[3] }) end, keep = keep, reset = reset })
end

local function opacity(parent)
    local set, reset, keep = own("lineAlpha")
    return Controls.Slider(parent, { label = "Data bar line opacity", min = 0, max = 100, step = 1, unit = "%", disabled = held, reason = whyLine,
        get = function() return math.floor(ns.DataBar.Alpha() * 100 + 0.5) end, set = function(v) set(v / 100) end, keep = keep, reset = reset })
end

local function reach(parent)
    local set, reset, keep = own("lineSlant")
    return Controls.Slider(parent, { label = "Slanted end length", min = 0, max = 40, step = 1, disabled = straight, reason = whyStraight,
        desc = "How far the left end reaches down and the right end up. The bar's height takes the left end to its bottom edge. An end stops at the "
            .. "screen's edge.",
        get = function() return get("lineSlant") end, set = set, keep = keep, reset = reset })
end

-- == The comic looks ==

local function whyLook() return unfit() or DD.LineClaimed() and "Another addon draws on this bar." or nil end
local function noLook() return whyLook() ~= nil end

-- The comic look the player chose, or nil. PinnoUI switched off changes no choice, so its parts can be set then too.
local function chosen()
    local look = get("look")
    return look ~= "daylight" and not DD.LineClaimed() and look or nil
end

-- Rests unless needs(look) holds, look the chosen comic one.
local function rests(needs)
    return function()
        local look = chosen()
        return not look or needs ~= nil and not needs(look)
    end
end
local function whyComic(needs, reason)
    return function() return whyLook() or not chosen() and "For the comic looks." or needs and reason or nil end
end
local function striped(look) return look ~= "lettering" end
local STRIPED = "Lettering only has no strip."

local function look(parent)
    local set, reset = own("look")
    return Controls.Dropdown(parent, { label = "Data bar look", choices = function() return Style.DATABAR.looks end, disabled = noLook, reason = whyLook,
        desc = "Leaning strip: a dark strip with leaning ends. Page foot: a straight strip that runs off the bottom of the screen, with the experience "
            .. "bar in its comic look as its top edge. Lettering only: outlined texts and icons with no strip. Daylight UI's: the bar as Daylight UI "
            .. "draws it, with the line and border of this page.",
        get = function() return get("look") end, set = set, reset = reset })
end

local function amount(key, label, lo, hi, unit, needs, reason, desc)
    local k = unit == "%" and 100 or 1
    return function(parent)
        local set, reset, keep = own(key)
        return Controls.Slider(parent, { label = label, min = lo, max = hi, step = 1, unit = unit, disabled = rests(needs), reason = whyComic(needs, reason),
            desc = desc, get = function() return math.floor(get(key) * k + 0.5) end, set = function(v) set(v / k) end, keep = keep, reset = reset })
    end
end

local function color(key, label, needs, reason)
    return function(parent)
        local set, reset, keep = own(key)
        return Controls.Swatch(parent, { label = label, disabled = rests(needs), reason = whyComic(needs, reason),
            get = function() return { unpack(get(key)) } end, set = function(v) set({ v[1], v[2], v[3] }) end, keep = keep, reset = reset })
    end
end

local function pick(key, label, choices, desc)
    return function(parent)
        local set, reset = own(key)
        return Controls.Dropdown(parent, { label = label, choices = function() return choices end, disabled = rests(), reason = whyComic(), desc = desc,
            get = function() return get(key) end, set = set, reset = reset })
    end
end

local parts = {
    "Strip",
    { amount("lean", "Data bar lean", 0, 100, "%", function(l) return l == "leaning" end, "For the leaning strip.",
        "How far the strip's ends and the plate under the pointer lean, as a share of the bar's height."),
        color("stripColor", "Data bar strip color", striped, STRIPED), amount("stripAlpha", "Data bar strip opacity", 0, 100, "%", striped, STRIPED) },
    "Lines",
    { color("inkColor", "Data bar inner line color"), amount("inkSize", "Data bar inner line size", 0, 12, "px", striped, STRIPED) },
    { color("rimColor", "Data bar outer line color", striped, STRIPED), amount("rimSize", "Data bar outer line size", 0, 8, "px", striped, STRIPED) },
    "Shadow",
    { color("dropColor", "Data bar strip shadow color", striped, STRIPED), amount("dropAlpha", "Data bar strip shadow opacity", 0, 100, "%", striped, STRIPED),
        amount("dropSize", "Data bar strip shadow offset", 0, 20, "px", striped, STRIPED) },
    "Under the pointer",
    { color("plateColor", "Pointed-at plate color", striped, STRIPED), amount("plateAlpha", "Pointed-at plate opacity", 0, 100, "%", striped, STRIPED) },
    "Icons",
    { pick("iconSource", "Data bar icon color", { { "class", "Class color" }, { "custom", "One color" } }, "The icons and the line under the pointed-at text."),
        color("iconColor", "Custom data bar icon color", function() return get("iconSource") == "custom" end, "For the icon color One color.") },
    "Text",
    { pick("textFace", "Data bar letters", { { "comic", "Comic" }, { "daylight", "Daylight UI's font" } }),
        pick("textSource", "Data bar numbers", { { "comic", "One color" }, { "daylight", "Daylight UI's text color" } }),
        color("textColor", "Data bar number color", function() return get("textSource") == "comic" end, "For the numbers in One color.") },
}

-- == Place ==

local barX, barY, resetPosition = Workspace.MoverRows(DD.MOVER, { name = "Data bar", why = why, moved = ns.DataBar.Apply,
    desc = "The bar's center from the screen's center, as /pui unlock's X and Y. Pieces grouped with the bar there follow once the number is "
        .. "entered or the slider let go. A bar that was moved leaves no room for itself under chat and the action bars." })

-- == The border ==

local function border(parent)
    local path, default = "windows.dataBarBorder", ns.DEFAULTS.windows.dataBarBorder
    local function read() return ns.Switch(path, default) end
    local function set(v)
        ns.Windows.Migrate()
        Daylight.SetOwn(path, v == true)
        changed()
    end
    return Controls.Check(parent, { label = "Data bar border",
        desc = "The windows' border all round the bar and along its angled ends, in the color, opacity and size the Windows page gives it.",
        disabled = function() return comic() or not (ns.ModuleOn("windows") and ns.Switch("windows.otherOn", true)) end,
        reason = function() return comic() and "For the look Daylight UI's." or "Turn on the Windows page and its Everything else first." end,
        get = read, set = set, reset = { isDefault = function() return read() == default end, run = function() set(default) end } })
end

-- == The page ==

local function slot(side, i) return theirs(side .. i, "Data bar " .. side .. " slot " .. i, "dropdown") end

local bar = {
    "Look",
    { look },
    "Size and place",
    { theirs("widthPct", "Data bar width", nil, "The bar's length, as a part of the screen's width. 100 is the whole screen."), theirs("height", "Data bar height") },
    { barX, barY, resetPosition },
    "Text",
    { theirs("textSize", "Data bar text size"), theirs("numberColor", "Data bar text color", "dropdown"), theirs("numberCustom", "Custom data bar text color", "color") },
    { theirs("icons", "Data bar icons", "toggle"), theirs("labels", "Data bar labels", "toggle") },
    "Ends",
    { plain("angled", "Data bar left end", "dropdown"), plain("angledRight", "Data bar right end", "dropdown"), plain("cut", "Data bar slant angle") },
}

local line = {
    "Line",
    { accent, form, thickness },
    { source, custom, opacity },
    { reach },
    "Border",
    { border },
}

local slots = {
    "Middle",
    { theirs("center", "Data bar middle slot", "dropdown") },
    "Left side, from the bar's end to the middle",
    { slot("left", 1), slot("left", 2) }, { slot("left", 3), slot("left", 4) },
    "Right side, from the middle to the bar's end",
    { slot("right", 1), slot("right", 2) }, { slot("right", 3), slot("right", 4) },
}

local LOOK = "frameStyle."
local box = {
    "Daylight UI's box (seen in the look Daylight UI's, while Everything else on the Windows page is off)",
    { plain(LOOK .. "global", "Use Daylight UI global style", "toggle"), plain(LOOK .. "heavyBorder", "Heavy border", "toggle"),
        plain(LOOK .. "gradientBorder", "Accent gradient border", "toggle") },
    { plain(LOOK .. "borderPx", "Border thickness"), plain(LOOK .. "cornerPx", "Corner rounding"), plain(LOOK .. "borderAlpha", "Border opacity") },
    { plain(LOOK .. "borderColor", "Border color", "dropdown"), plain(LOOK .. "borderCustom", "Custom border color", "color") },
    { plain(LOOK .. "shadowPx", "Shadow size"), plain(LOOK .. "shadowAlpha", "Shadow opacity") },
    { plain(LOOK .. "shadowColor", "Shadow color", "dropdown"), plain(LOOK .. "shadowCustom", "Custom shadow color", "color") },
    { plain(LOOK .. "glowPart", "Border glow", "dropdown"), plain(LOOK .. "glowColor", "Glow color", "dropdown") },
    { plain(LOOK .. "glowCustom", "Custom glow color", "color"), plain(LOOK .. "glowCustom2", "Second glow color", "color") },
    { plain(LOOK .. "glowPx", "Glow size"), plain(LOOK .. "glowAlpha", "Glow strength") },
    { plain(LOOK .. "windowAlpha", "Background opacity"), plain(LOOK .. "windowTint", "Background color", "dropdown"),
        plain(LOOK .. "windowTintColor", "Custom background color", "color") },
}

local fade = {
    "Fade",
    { theirs("fade.mode", "Visible", "dropdown"), theirs("fade.opacity", "Opacity"), theirs("fade.alpha", "Faded opacity") },
    { theirs("fade.mouseover", "Show on mouseover", "toggle"), theirs("fade.target", "Show with a target", "toggle"),
        theirs("fade.targetEnemy", "Only enemies", "toggle") },
    { theirs("fade.delay", "Delay") },
}

local rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end, changed = changed, set = function() end,
    defaults = {} }).rows
local tabs = {}
for i, t in ipairs({ { "bar", "Bar", bar }, { "comic", "Comic look", parts }, { "line", "Line and border", line }, { "slots", "Slots", slots }, { "box", "Box", box }, { "fade", "Fade", fade } }) do
    tabs[i] = { id = t[1], label = t[2], rows = rows(t[3]), specimen = ns.WorkspaceDataBarPreview.Draw }
end

Workspace.AddModule({
    id = "databar", label = "Data bar", subtitle = "Daylight UI's bar of texts, and the line along its top",
    switch = theirs("enabled", "Show the data bar", "toggle"),
    off = function() return DD.Available() and not DD.On() and "databarOff" or nil end,
    tabs = tabs, preview = { note = "databar" },
})
