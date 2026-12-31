-- The Windows page (D42): one switch for the ordinary windows and one for each big one (Style.WINDOW.switches), one opacity for them all,
-- and a switch for each other addon. Their colors, borders and shadow are Global appearance's. The quest tracker is always in sight, so it
-- keeps its own rows (Style.WINDOW.tracker) in a tab with a preview of its own (WorkspaceWindowPreview.lua). Its font and text sizes are
-- Daylight UI's Quests settings (Workspace.Consumed). Every other control is one of PinnoUI's own windows
-- settings through Daylight.SetOwn, with its reset mark. Opening the page writes nothing.

local _, ns = ...
if not ns.ready then return end

local Workspace, Controls, Daylight, Style, WP = ns.Workspace, ns.Controls, ns.Daylight, ns.Style, ns.WindowPreview
local Compat, Theirs = ns.Compat, ns.WorkspaceTheirs

-- The controls of each layer (its settings' common stem) or switch, by group, weak: a setting
-- changed redraws its own group alone, since no other control on the page reads it, and the preview.
local groups = {}

local function track(group, c)
    local t = groups[group]
    if not t then
        t = setmetatable({}, { __mode = "k" })
        groups[group] = t
    end
    t[c] = true

    -- A color picker outlives the window. A control redraws only while the window is open; opening lays it again.

    local refresh = c.Refresh
    function c:Refresh(...)
        if Workspace.IsOpen() then return refresh(self, ...) end
    end
    return c
end

local function changed(group)
    for c in pairs(groups[group] or {}) do c:Refresh() end
    Workspace.Preview()
end

local B = Workspace.ModuleBinder("windows", function() changed("body") end, ns.Windows.Migrate)

local function sameValue(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for i = 1, math.max(#a, #b) do if a[i] ~= b[i] then return false end end
    return true
end

-- One windows setting: get, set, its reset mark back to the shipped default, its undo, and the source tag of one
-- Global appearance has. Both read
-- through Style.WindowPlain, which never hands on a secret, so the mark compares plain values only.
-- A set redraws the controls of group (default: the key's own).
local function own(key, group)
    local path = "windows." .. key
    local function set(v)
        ns.Windows.Migrate()
        Daylight.SetOwn(path, v)
        changed(group or key)
    end
    local function default()
        local v = ns.DEFAULTS.windows[key]
        if type(v) == "table" then return { v[1], v[2], v[3] } end
        return v
    end
    local function get() return Style.WindowPlain(key, ns.Get(path), default()) end
    if ns.Links.Of("windows", key) then
        local _, put, reset, keep, source = B.key(key)
        return get, put, reset, keep, source
    end
    return get, set, {
        isDefault = function() return sameValue(get(), default()) end,
        run = function() set(default()) end,
    }, Workspace.OwnKeep(path, function() changed(group or key) end)
end

local function switch(parent)
    local get, set, reset = own("enabled")
    return track("enabled", Controls.Check(parent, { label = "PinnoUI windows",
        disabled = function() return Compat.Why("windows") ~= nil end, reason = function() return Compat.Why("windows") end,
        desc = "Daylight UI's windows in PinnoUI's comic look: the background, border, tabs, rows, buttons, "
            .. "fields, item edges and bars. The world map takes the background, border, inner shadow and top line. "
            .. "Items, clicks, dragging and tooltips stay Daylight UI's. While on, these settings replace Daylight "
            .. "UI's window and journal opacity for each window switched on below. Off gives Daylight UI's look back.",
        get = get, set = function(v) set(v == true) end,
        reset = reset }))
end

-- What each switch turns on, for its tooltip, and the parts it turns nothing on without. Any other window keeps its background and border.
local REACHES = {
    other = "Vendors, NPC dialogue, quest details, mail, auction house, trading, loot, group finder, inspect, achievements, menus and pop-ups.",
    character = "The character window.",
    bags = "Your bags, the bank, and the bank and bags of your other characters.",
    book = "The spellbook and the talents.",
    craft = "The professions windows.",
    guild = "The guild window and the friends window.",
    map = "The world map and the quest journal.",
    tracker = "The quest tracker, and the card of a quest beside it. Its own settings are on Quest tracker.",
}
local WHOLE = { tracker = { "quests" }, map = { "map" }, other = { "boxes", "controls" } }
local NONE = {}

-- A switch of Style.WINDOW.switches: off gives its windows Daylight UI's look back.
local function windowSwitch(id, label)
    return function(parent)
        local key = Style.WindowSwitch(id)
        local get, set, reset = own(key)
        local function rests() return Compat.Why(unpack(WHOLE[id] or NONE)) end
        return track(key, Controls.Check(parent, { label = label,
            desc = function() return REACHES[id] .. " Off gives Daylight UI's look back." .. Compat.But(id) end,
            disabled = function() return rests() ~= nil end, reason = rests,
            get = get, set = function(v) set(v == true) end,
            reset = reset }))
    end
end

-- What each layer of the quest tracker draws, for its tooltip.
local DESC = {
    trackerQuests = "Behind the heading Quests in the quest tracker, and its line. At 0 a heading is plain words in your class color.",
    trackerCampaign = "Behind the heading of your campaign quests, and its line.",
    trackerWorld = "Behind the heading of world quests, and its line.",
    trackerBonus = "Behind the heading of bonus objectives, and its line.",
    trackerOther = "Behind every other heading, such as Achievements, and its line.",
    trackerRule = "A heading's line. Its color is the heading's badge's.",
    trackerMark = "The game's own symbol beside each quest. Under the pointer it makes room for the mark you click to pick a quest.",
    trackerPlate = "Behind the quest you track, while its mark is the plate.",
    trackerPoint = "The color along the plate and its dots, or the pointer. It is the heading's badge's color. With the plate at 0 too, the "
        .. "quest you track has Daylight UI's ring.",
    trackerZone = "Behind the name of each zone in the quest tracker. At 0 the name is plain gray words.",
    trackerTag = "The tags beside a quest's title in the tracker and in the NPC window.",
}

-- A layer's color and opacity as one control: a square that opens the color picker, then the opacity. The reset mark puts both back.
local function paint(l)
    local key = l[1]
    return function(parent)
        local alpha, setAlpha, resetAlpha, keepAlpha = own(key .. "Alpha", key)
        local color, setColor, resetColor, keepColor = own(key .. "Color", key)
        local tint = {
            get = function()
                local c = color()
                return { c[1], c[2], c[3] }
            end,
            set = function(v) setColor({ v[1], v[2], v[3] }) end,
            keep = keepColor,
        }
        return track(key, Controls.Slider(parent, { label = l[2] .. " (%)", min = 0, max = 100, step = 1, desc = DESC[key], tint = tint,
            get = function() return alpha() * 100 end, set = function(v) setAlpha(v / 100) end, keep = keepAlpha,
            reset = {
                isDefault = function() return resetAlpha.isDefault() and resetColor.isDefault() end,
                run = function()
                    resetAlpha.run()
                    resetColor.run()
                end,
            } }))
    end
end

local function percent(l)
    return function(parent)
        local get, set, reset, keep = own(l[1] .. "Alpha", l[1])
        return track(l[1], Controls.Slider(parent, { label = l[2] .. " opacity (%)", min = 0, max = 100, step = 1,
            desc = DESC[l[1]] or "The quest tracker's and its detail card's alone. Its color is the shared look's.",
            get = function() return get() * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset }))
    end
end

local function size(l)
    return function(parent)
        local get, set, reset, keep = own(l[1] .. "Size", l[1])
        return track(l[1], Controls.Slider(parent, { label = l[2] .. " size (px)", min = 0,
            max = l[5], step = l.step or 1, get = get, set = set, keep = keep, reset = reset }))
    end
end

local function add(list, maker)
    local row = list[#list]
    if type(row) ~= "table" or #row == 3 then
        row = {}
        list[#list + 1] = row
    end
    row[#row + 1] = maker
end

local function opacity(parent)
    local get, set, reset, keep, source = own("bodyAlpha", "body")
    return track("body", Controls.Slider(parent, { label = "Window opacity (%)", min = 0, max = 100, step = 1, source = source,
        desc = "The background of every window. The quest tracker has its own.",
        get = function() return get() * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset }))
end

local function shared(parent)
    return Controls.Action(parent, { label = "Colors, borders and shadow", text = "Global appearance",
        desc = "Every window takes them from Global appearance, Panels and Colors.",
        run = function() Workspace.Reveal({ page = "general", section = "panels" }) end })
end

local everyday = Style.WINDOW.switches[1]
local general = { "Windows", { windowSwitch(everyday[1], everyday[2]) }, { note = REACHES.other }, "Big windows" }
for i = 2, #Style.WINDOW.switches do add(general, windowSwitch(Style.WINDOW.switches[i][1], Style.WINDOW.switches[i][2])) end
general[#general + 1] = "Look"
general[#general + 1] = { opacity, shared }

-- The tracker's text is Daylight UI's own setting, for the quest details card and progress lines too.
local function text(path, label, kind)
    return Workspace.Consumed("Quests", path, { label = label, kind = kind, fonts = path == "media.font", bars = path == "media.progress",
        reason = function() return not Daylight.SettingInfo("Quests", path) and "Daylight UI's quests are off." or nil end })
end

local tracker = { "Text",
    { text("media.font", "Quest tracker font", "dropdown"), text("sizes.header", "Section header text size", "slider") },
    { text("sizes.title", "Quest title text size", "slider"), text("sizes.objective", "Objective text size", "slider") },
    { text("sizes.zone", "Zone name text size", "slider"), text("media.progress", "Bar texture", "dropdown") },
    "Quest tracker" }
add(tracker, function(parent)
    local get, set, reset, keep = own("trackerTracked")
    return track("trackerTracked", Controls.Dropdown(parent, { label = "Tracked quest", choices = function() return Style.WINDOW.tracked end,
        desc = "How the quest you track stands out in the list: a plate behind it, or a pointer beside it.",
        get = get, set = set, keep = keep, reset = reset }))
end)
add(tracker, function(parent)
    local get, set, reset = own("trackerTight")
    return track("trackerTight", Controls.Check(parent, { label = "Tighter list",
        desc = "Smaller headings and zone tags, and less room between the lines, so more quests fit.",
        get = get, set = function(v) set(v == true) end, reset = reset }))
end)
for _, l in ipairs(Style.WINDOW.tracker) do
    add(tracker, l[7] and paint(l) or percent(l))
    if l[5] then add(tracker, size(l)) end
end
add(tracker, function(parent)
    local get, set, reset = own("trackerLevels")
    return track("trackerLevels", Controls.Check(parent, { label = "Quest titles by level",
        desc = "A quest's title in the color of its level, as the game's own tracker has it. Off, titles are white, and green once ready.",
        get = get, set = function(v) set(v == true) end, reset = reset }))
end)

local function rows(list)
    return Workspace.Binder({ store = function() return {} end, missing = function() return false end,
        changed = changed, set = function() end, defaults = {} }).rows(list)
end

local NOTE = { note = "A sample. Words, icons and places stay Daylight UI's." }

Workspace.AddModule({
    id = "windows", label = "Windows",
    enabled = "windows.enabled", switch = switch,
    subtitle = "Every window in the comic look",
    tabs = {
        { id = "general", label = "Windows", rows = Theirs.Rows(rows(general), { { "Skins.skins", "Other addons" } }), specimen = WP.Window,
            specimenHeight = WP.WindowPx, actions = B.actions(), preview = { note = "window" } },
        { id = "tracker", label = "Quest tracker", rows = rows(tracker), specimen = WP.Tracker,
            specimenHeight = WP.TrackerPx, preview = NOTE },
        -- What the windows do. Their look is the shared one (Theirs.Left).
        { id = "options", label = "Window options", rows = Theirs.Rows(nil, { { "windows", Theirs.REST },
            { "Skins.skins", "World map", "Alerts and timers", Theirs.REST } }), specimen = WP.Window, specimenHeight = WP.WindowPx,
            preview = { note = "unseen" } },
    },
})
