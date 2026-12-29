-- The Tooltips page (docs/tasks/p3-tooltips.yaml): the switch, then the border's color (Class color
-- or Custom), opacity (0 to 100) and size, the windows' border tokens under the same names and
-- ranges. Every control is one of PinnoUI's own tooltips settings through Daylight.SetOwn, with
-- its reset mark. Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style = ns.Workspace, ns.Controls, ns.Daylight, ns.Style

local function changed() Workspace.Refresh() end

local function sameValue(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for i = 1, math.max(#a, #b) do if a[i] ~= b[i] then return false end end
    return true
end

local B = Workspace.ModuleBinder("tooltips", changed, ns.Tooltips.Migrate)

-- One tooltips setting: get, set, its reset mark back to the shipped default, its undo, and the source tag of one
-- Global appearance has. Both read
-- through Style.WindowPlain, which never hands on a secret, so the mark compares plain values only.
local function own(key)
    local path = "tooltips." .. key
    local function default()
        local v = ns.DEFAULTS.tooltips[key]
        if type(v) == "table" then return { v[1], v[2], v[3] } end
        return v
    end
    local function get() return Style.WindowPlain(key, ns.Get(path), default()) end
    if ns.Links.Of("tooltips", key) then
        local _, put, reset, keep, source = B.key(key)
        return get, put, reset, keep, source
    end
    local function set(v)
        ns.Tooltips.Migrate()
        Daylight.SetOwn(path, v)
        changed()
    end
    return get, set, {
        isDefault = function() return sameValue(get(), default()) end,
        run = function() set(default()) end,
    }, Workspace.OwnKeep(path, changed)
end

local function switch(parent)
    local get, set, reset = own("enabled")
    local function why() return ns.Compat.Why("tooltips") end
    return Controls.Check(parent, { label = "PinnoUI tooltip border", disabled = function() return why() ~= nil end, reason = why,
        desc = "Daylight UI's tooltips take the thin border PinnoUI's windows wear: the Rich cards, Simple "
            .. "and Very simple tooltips, compare tooltips and the fight's pill. Only the border changes, "
            .. "and the background reaches out to it; the corners, shadow, text, rows, bars and light stay "
            .. "Daylight UI's. Needs PinnoUI windows on. Off gives Daylight UI's border back.",
        get = get, set = function(v) set(v == true) end, reset = reset })
end

local SOURCES = function() return { { "class", "Class color" }, { "custom", "Custom" } } end

local function source(parent)
    local get, set, reset, _, tag = own("borderSource")
    return Controls.Dropdown(parent, { label = "Border color", choices = SOURCES, get = get, source = tag,
        set = set, reset = reset })
end

local function swatch(parent)
    local get, set, reset, keep, tag = own("borderColor")
    local isSource = own("borderSource")
    return Controls.Swatch(parent, { label = "Border custom color", source = tag,
        get = function() local c = get(); return { c[1], c[2], c[3] } end,
        set = function(v) set({ v[1], v[2], v[3] }) end,
        disabled = function() return isSource() ~= "custom" end, keep = keep, reset = reset })
end

local function percent(parent)
    local get, set, reset, keep, tag = own("borderAlpha")
    return Controls.Slider(parent, { label = "Border opacity (%)", source = tag, min = 0, max = 100, step = 1,
        get = function() return get() * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset })
end

local function size(parent)
    local get, set, reset, keep, tag = own("borderSize")
    local border = Style.WindowLayer("border")
    return Controls.Slider(parent, { label = "Border size (px)", source = tag, min = 0, max = border[5], step = border.step,
        get = get, set = set, keep = keep, reset = reset })
end

local list = { "Border", { source, swatch }, { percent, size } }

local rows = Workspace.Binder({ store = function() return {} end, missing = function() return false end,
    changed = changed, set = function() end, defaults = {} }).rows(list)

local Theirs, CARDS = ns.WorkspaceTheirs, "Tooltip.tooltip"
local function section(id, label, own, cards, actions)
    return { id = id, label = label, rows = Theirs.Rows(own, cards), specimen = ns.WorkspaceTooltipPreview.Draw,
        specimenHeight = ns.WorkspaceTooltipPreview.Height, actions = actions }
end

Workspace.AddModule({
    id = "tooltips", label = "Tooltips",
    enabled = "tooltips.enabled", switch = switch,
    subtitle = "The windows' border on Daylight UI's tooltips",
    tabs = { section("general", "General", rows, { { CARDS, "Borders and background" } }, B.actions()),
        section("style", "Style and place", nil, { { CARDS, "Style", "Placement", "Size", "Look", "Hiding" } }),
        section("shows", "What cards show", nil, { { CARDS, "Card pieces", "Card header", "Player and creature lines", "Item and spell lines",
            "Health bar", "Other addons", Theirs.REST,
            notes = { ["Card pieces"] = "What each Rich card shows." } } }) },
    preview = { note = "tooltip" },
    needs = { "windows.enabled", "windows" },
})
