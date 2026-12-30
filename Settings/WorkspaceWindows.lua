-- The Windows page (D18, docs/tasks/windows-one-look.yaml): the switch, one switch per window
-- (Style.WINDOW.windows), and one shared look, a row per layer of Style.WINDOW.layers with its color and
-- opacity as one control, then the few sizes. The quest tracker's own rows (Style.WINDOW.tracker) have a tab with a
-- preview of their own (WorkspaceWindowPreview.lua). The tracker's font and text sizes are Daylight UI's Quests
-- settings (Workspace.Consumed). Every other control is one of PinnoUI's own windows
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

-- The rows Global appearance has a setting for draw again as one: an edit of a border's color can store its source.
local LINKED = { "body", "border", "keyline", "drop" }
local function linkedChanged()
    for _, group in ipairs(LINKED) do
        for c in pairs(groups[group] or {}) do c:Refresh() end
    end
    Workspace.Preview()
end
local B = Workspace.ModuleBinder("windows", linkedChanged, ns.Windows.Migrate)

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
        desc = "Daylight UI's windows in PinnoUI's Chromatic look: the background, border, tabs, rows, buttons, "
            .. "fields, item edges and bars. The world map takes the background, border, inner shadow and top line. "
            .. "Items, clicks, dragging and tooltips stay Daylight UI's. While on, these settings replace Daylight "
            .. "UI's window and journal opacity for each window switched on below. Off gives Daylight UI's look back.",
        get = get, set = function(v) set(v == true) end,
        reset = reset }))
end

-- The parts without which a window's switch turns nothing on. Any other window keeps its background and border.
local QUESTS = { "quests" }
local WHOLE = { journal = QUESTS, tracker = QUESTS, details = QUESTS, card = QUESTS, map = { "map" }, other = { "boxes", "controls" } }
local NONE = {}

-- A window's own switch: off gives that window Daylight UI's look back.
local function windowSwitch(id, label)
    return function(parent)
        local key = Style.WindowSwitch(id)
        local get, set, reset = own(key)
        local whose = Style.WindowKind(id) == "window" and ("Daylight UI's " .. label .. " window")
            or ("the game's " .. label .. ", as Daylight UI dresses it")
        local desc = "PinnoUI's look on " .. whose .. ". Off gives it Daylight UI's look back."
        if id == "other" then
            desc = "The look above on every other box, button, field, tab, list and bar Daylight UI draws: its other windows, the micro "
                .. "menu, the data bar, loot and roll cards, boss timers, the game's windows and addons it dresses, and its plugins. A border "
                .. "that shows an item's quality or a warning keeps its color. Off gives Daylight UI's look back."
        end
        local function rests() return Compat.Why(unpack(WHOLE[id] or NONE)) end
        return track(key, Controls.Check(parent, { label = label, desc = function() return desc .. Compat.But(id) end,
            disabled = function() return rests() ~= nil end, reason = rests,
            get = get, set = function(v) set(v == true) end,
            reset = reset }))
    end
end

-- What each layer's color and opacity draw, for its tooltip.
local DESC = {
    body = "The background of every window.",
    border = "The edge round every window.",
    keyline = "The thin line round the outside of every window's border.",
    drop = "The flat shadow to the right of and below every window.",
    shadow = "The dark fade along the inside of a window's edge.",
    header = "A tint behind a window's title.",
    topLine = "A line along the top of a window.",
    rule = "The line under a window's title.",
    tab = "The line under the tab you picked, on a tab with an icon too.",
    section = "The lines under headings and beside side panes.",
    side = "Side panes, cards and boxes inside a window, and every other row of the Character window's stats.",
    strip = "The Character window's strips behind its title and its foot, and its stat boxes.",
    stripHead = "Behind the heading of each stat box in the Character window.",
    stroke = "The Character window's lines between its parts, and the edge of its stat boxes.",
    stage = "The printed dots in the corner beside your character.",
    footer = "The line over a window's buttons.",
    button = "Every button in a window.",
    buttonEdge = "The edge of a button, and of a tab with an icon.",
    buttonPrimary = "The top edge of a window's main action, such as Create or Accept.",
    search = "The background of a search or typing box.",
    fieldEdge = "The edge of a search or typing box.",
    fieldOver = "The background of a search or typing box under the pointer.",
    fieldOverLine = "The line inside a search or typing box under the pointer.",
    fieldOn = "The background of the box you type in.",
    searchEdge = "The edge of filter chips, the line under a slider's number or a dropdown, and a slider's dashes.",
    searchFocus = "The line inside the box you type in, the edge of a picked filter chip, and the mark of one that is on.",
    searchWash = "The wash behind the words of a picked filter chip. Its color is the typing line's.",
    chip = "Filter chips and the quest journal's tags.",
    slider = "A slider's line up to its value, and its handle. The size draws the whole slider larger or smaller.",
    sliderGlow = "The light round a slider's handle.",
    sliderCore = "The dot inside a slider's handle.",
    sliderHot = "A slider's handle while you drag it. The light round it takes this color.",
    sliderHotGlow = "The light round a slider's handle while you drag it. Its color is the handle's.",
    switch = "A switch or check box that is on, and the edge of one under the pointer.",
    switchOff = "The edge of a switch or check box that is off, and the mark of a list row that is not picked.",
    dropdown = "The background of a dropdown.",
    mark = "A dropdown's arrow, and the bar and mark of the picked row in an open list.",
    list = "The background of an open list or menu.",
    listHover = "The row under the pointer in an open list or menu.",
    controlText = "The number beside a slider and the words of an open list. A row that is not picked has them quieter.",
    scroll = "A scrollbar's handle. The size is the bar's width.",
    scrollTrack = "The line a scrollbar's handle runs on.",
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
    tile = "The background of reward, material and vendor items.",
    tileEdge = "The edge of those items.",
    rarity = "The edge round an item in its quality's color. The color here is an empty slot's outside the Character window.",
    quietText = "In the Character window, the name of an empty gear slot and the words No enchant.",
    emptySlot = "An empty gear slot in the Character window. At a lower opacity its picture shows through.",
    slotWell = "Behind bag slots, spell icons and talents.",
    hover = "The row, item or button under the pointer.",
    lit = "The edge of a button or bag slot and the line of a dropdown or number under the pointer, and the bags' icons.",
    wash = "The row or item you picked.",
    groupRule = "The line under a bag category, in the category's own color. The color here is a folded one's.",
    track = "The empty part of a progress bar.",
    fill = "The filled part of a progress bar.",
}

-- What a size draws, where its label does not say.
local SIZE_DESC = {
    buttonEdge = "The edge of the buttons, fields and item tiles in a window, and of the other buttons the look is on: "
        .. "the micro menu, pet, stance and bag buttons and other icon buttons, whose color and opacity are the Window border's.",
}
local FOLLOWS = " Its color follows your class until you pick one."

-- A layer's color and opacity as one control: a square that opens the color picker, then the opacity. An
-- accent layer's color is the class pigment until one is picked; the reset mark puts both back.
local function paint(l)
    local key, kind = l[1], l[6]
    return function(parent)
        local alpha, setAlpha, resetAlpha, keepAlpha, alphaTag = own(key .. "Alpha", key)
        local color, setColor, resetColor, keepColor, colorTag = own(key .. "Color", key)
        local source, setSource, resetSource, keepSource
        local tags = { alphaTag or colorTag, alphaTag and colorTag }
        if kind == "accent" then source, setSource, resetSource, keepSource = own(key .. "Source", key) end

        local tint = {
            get = function()
                if source and source() ~= "custom" then
                    local a = Style.WindowPigment()
                    return { a[1], a[2], a[3] }
                end
                local c = color()
                return { c[1], c[2], c[3] }
            end,
            set = function(v)
                setColor({ v[1], v[2], v[3] })
                if source and source() ~= "custom" then setSource("custom") end
            end,
            keep = function()
                local c, s = keepColor(), keepSource and keepSource()
                if not c or (keepSource and not s) then return nil end
                return { undo = function()
                    local ok = c.undo()
                    if s then ok = s.undo() and ok end
                    return ok
                end }
            end,
        }
        return track(key, Controls.Slider(parent, { label = l[2] .. " (%)", min = 0, max = 100, step = 1,
            desc = DESC[key] .. (source and ns.DEFAULTS.windows[key .. "Source"] == "class" and FOLLOWS or ""), tint = tint, source = Workspace.JoinSources(tags),
            get = function() return alpha() * 100 end, set = function(v) setAlpha(v / 100) end, keep = keepAlpha,
            reset = {
                isDefault = function()
                    return resetAlpha.isDefault() and (source and resetSource.isDefault() or not source and resetColor.isDefault())
                end,
                run = function()
                    resetAlpha.run()
                    resetColor.run()
                    if source then resetSource.run() end
                end,
            } }))
    end
end

local function percent(l, desc)
    return function(parent)
        local get, set, reset, keep = own(l[1] .. "Alpha", l[1])
        return track(l[1], Controls.Slider(parent, { label = l[2] .. " opacity (%)", min = 0, max = 100, step = 1,
            desc = desc or "The quest tracker's and its detail card's alone. Its color is the shared look's.",
            get = function() return get() * 100 end, set = function(v) set(v / 100) end, keep = keep, reset = reset }))
    end
end

local function size(l)
    return function(parent)
        local get, set, reset, keep, source = own(l[1] .. "Size", l[1])
        return track(l[1], Controls.Slider(parent, { label = (l.sizeLabel or l[2] .. " size") .. " (px)", min = 0,
            max = l[5], step = l.step or 1, desc = SIZE_DESC[l[1]], source = source, get = get, set = set, keep = keep, reset = reset }))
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

-- A progress bar's texture is Daylight UI's own setting, one for its windows and one for its quest tracker.
local function barTexture(scope, path)
    return Workspace.Consumed(scope, path, { label = "Bar texture", kind = "dropdown", bars = true,
        desc = "Daylight UI's setting: it stays when PinnoUI's windows are off.",
        reason = function() return not Daylight.SettingInfo(scope, path) and "That module of Daylight UI's is off." or nil end })
end
local windowBar = barTexture("general", "windowBar")

local general = { "Windows" }
for _, w in ipairs(Style.WINDOW.windows) do add(general, windowSwitch(w[1], w[2])) end
for _, g in ipairs({ { "window", "Window" }, { "controls", "Buttons and fields" }, { "items", "Items and rows" },
    { "progress", "Progress" } }) do
    general[#general + 1] = g[2]
    for _, l in ipairs(Style.WINDOW.layers) do
        if l.group == g[1] then
            add(general, paint(l))
            if l[5] then add(general, size(l)) end
            for _, o in ipairs(Style.WINDOW.opacities) do
                if o.of == l[1] then add(general, percent(o, DESC[o[1]])) end
            end
        end
    end
    if g[1] == "progress" then add(general, windowBar) end
end
-- The tracker's text is Daylight UI's own setting, for the quest details card and progress lines too.
local function text(path, label, kind)
    return Workspace.Consumed("Quests", path, { label = label, kind = kind, fonts = kind == "dropdown",
        reason = function() return not Daylight.SettingInfo("Quests", path) and "Daylight UI's quests are off." or nil end })
end

local tracker = { "Text",
    { text("media.font", "Quest tracker font", "dropdown"), text("sizes.header", "Section header text size", "slider") },
    { text("sizes.title", "Quest title text size", "slider"), text("sizes.objective", "Objective text size", "slider") },
    { text("sizes.zone", "Zone name text size", "slider"), barTexture("Quests", "media.progress") },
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
    add(tracker, l[7] and paint(l) or percent(l, DESC[l[1]]))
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
    subtitle = "Daylight UI's windows in the Chromatic look",
    tabs = {
        { id = "general", label = "Shared look", rows = rows(general), specimen = WP.Window, specimenHeight = WP.WindowPx,
            actions = B.actions(), preview = { note = NOTE.note, parts = WP.PARTS } },
        { id = "tracker", label = "Quest tracker", rows = rows(tracker), specimen = WP.Tracker,
            specimenHeight = WP.TrackerPx, preview = NOTE },
        { id = "more", label = "Spellbook and more", rows = Theirs.Rows(nil, { { "windows", Theirs.REST } }),
            specimen = WP.Window, specimenHeight = WP.WindowPx, preview = { note = "unseen" } },
        { id = "game", label = "Game windows", rows = Theirs.Rows(nil, { { "Skins.skins", Theirs.REST } }),
            specimen = WP.Window, specimenHeight = WP.WindowPx, preview = { note = "unseen" } },
    },
})
