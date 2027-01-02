-- Settings pages made of Daylight UI's settings (WorkspaceTheirs.lua), for the parts PenUltimate UI has few or no settings of its own for:
-- what every unit frame shares, the Cooldown Manager, the personal display, proc alerts, data texts, loot and the
-- flight timer, quests, windows and the small helpers. Each has its preview (DECISIONS D15).

local _, ns = ...
if not ns.ready then return end

local Controls, Daylight, Theirs, Workspace = ns.Controls, ns.Daylight, ns.WorkspaceTheirs, ns.Workspace
local DL = Daylight.LootFeed
local REST = Theirs.REST
local part = ns.WorkspaceReveal.Part

local ribbons = {}
local feedDraw, feedHeight = Theirs.Preview({ DL.MOVER }, function() return Daylight.Mover.Scale(DL.MOVER) end, 260, function(root)
    return function()
        local shown, w, h = DL.DrawSample(ribbons, root, ns.Style.LOOT.gap)
        for _, row in ipairs(shown or {}) do ns.LootFeed.PaintSample(row) end
        return w, h
    end
end)

local function ribbon(region)
    return function(add) for _, row in ipairs(ribbons) do region(add, row) end end
end
local feedParts = {
    part("loot", "feed", "Background and border", ribbon(function(add, row) add(row) end)),
    part("loot", "feed", "Size", ribbon(function(add, row) add(row.edge) end)),
    part("loot", "feed", "Text", ribbon(function(add, row)
        add(row.name)
        add(row.count)
    end)),
}

local rollsDraw, rollsHeight, rollsWhole = Theirs.Sample("Skins.rolls", 260)
-- The timer itself, as a flight would show it.
local DF = Daylight.Flight
local timer
local flightDraw, flightHeight = Theirs.Preview({ DF.MOVER }, function() return Daylight.Mover.Scale(DF.MOVER) end, 150, function(root)
    timer = ns.FlightLook.Sample(root)
    return timer and function() return ns.FlightLook.PaintSample(timer) end
end)
local flightParts = {
    part("flight", "timer", "Background and border", function(add) add(timer and timer.box) end),
    part("flight", "timer", "What shows", function(add)
        local face = timer and ns.FlightLook.Face(timer)
        add(face and face.bar)
        add(face and face.tag)
    end),
    part("flight", "timer", "Text", function(add)
        for _, key in ipairs({ "name", "from", "time" }) do add(timer and timer[key]) end
    end),
}
local mapDraw, mapHeight = ns.WorkspaceMinimapPreview.Draw, ns.WorkspaceMinimapPreview.Height

Workspace.AddModule({
    id = "datatexts", label = "Data texts", subtitle = "The texts under the minimap, and the info panel around them",
    preview = { note = "texts", parts = ns.WorkspaceMinimapPreview.PARTS },
    tabs = {
        { id = "texts", label = "Texts", rows = Theirs.Rows(ns.WorkspaceMinimap.StripRows, { { "InfoPanel.data", REST } }), specimen = mapDraw, specimenHeight = mapHeight,
            actions = ns.WorkspaceMinimap.StripActions },
        { id = "panel", label = "Panel", rows = Theirs.Rows(nil, { { "InfoPanel.panel", REST } }), specimen = mapDraw, specimenHeight = mapHeight },
    },
})
Workspace.AddModule({
    id = "loot", label = "Loot", subtitle = "The feed of what you loot, and the rolls on group loot",
    tabs = {
        { id = "feed", label = "Loot feed", rows = Theirs.Rows(nil, { { "QoL.loot", REST } }), specimen = feedDraw, specimenHeight = feedHeight,
            preview = { note = "loot", parts = feedParts } },
        { id = "rolls", label = "Loot rolls", rows = Theirs.Rows(nil, { { "Skins.rolls", REST } }), specimen = rollsDraw, specimenHeight = rollsHeight,
            preview = { note = "rolls", parts = { part("loot", "rolls", nil, rollsWhole) } } },
    },
})
Workspace.AddModule({
    id = "flight", label = "Flight timer", subtitle = "The time left on a flight path, and the welcome on landing",
    available = function() return ns.Daylight.Flight.Here() end,
    preview = { note = "flight", parts = flightParts },
    tabs = { { id = "timer", label = "Flight timer", rows = Theirs.Rows(nil, { { "QoL.flight", REST } }), specimen = flightDraw, specimenHeight = flightHeight } },
})

-- == Unit frames ==

local frame, bar = ns.WorkspacePlayer.DrawSpecimen, Workspace.ActionBar

-- A section of cards. specimen, height, note and parts are its preview's. The player frame and the action bar bring their own parts.
local function section(id, label, cards, specimen, height, note, parts)
    parts = parts or specimen == frame and ns.WorkspacePlayer.PARTS or specimen == bar and ns.WorkspaceBarPreview.PARTS or nil
    return { id = id, label = label, rows = Theirs.Rows(nil, cards), specimen = specimen, specimenHeight = height, preview = { note = note, parts = parts } }
end

-- The same under Daylight UI's own sample of page, a click on which opens card of section at of page on.
local function sampled(id, label, cards, page, tall, on, card, at)
    local specimen, height, whole = Theirs.Sample(page, tall, 420)
    return section(id, label, cards, specimen, height, "theirs", on and { part(on, at or id, card, whole) } or nil)
end

Workspace.AddModule({
    id = "allunits", label = "All unit frames", subtitle = "What the unit frames share: click-casting, aura lists, colors, range and cast bars",
    tabs = {
        section("clicks", "Click-casting", { { "UnitFrames.clickcast", REST } }, frame, nil, "unseen"),
        section("lists", "Aura lists", { { "UnitFrames.auralists", REST } }, frame, nil, "unseen"),
        section("colors", "Heals and dispels", { { "UnitFrames.colors", "Heals and shields", "Dispel types", "Dead, offline and NPCs", "Aggro", "Ghost bar" } },
            frame, nil, "unseen"),
        -- The cast bars' cards stand only while Daylight UI draws one.
        section("range", "Range and leader tools", { { "UnitFrames.extras", "Range fade" }, { "UnitFrames.leader", REST }, { "UnitFrames.castbars", REST } },
            frame, nil, "unseen"),
    },
})

-- == Combat ==

local CDM, PERSONAL = "cdm.layout", "UnitFrames.personal"
Workspace.AddModule({
    id = "cooldowns", label = "Cooldown Manager", subtitle = "Daylight UI's icons and bars for your cooldowns and buffs", keeps = true,
    tabs = {
        section("layout", "Layout", { { CDM, "Cooldown Manager", "Profiles", REST } }, bar, nil, "unseenIcons"),
        section("icons", "Icons", { { CDM, "Look", "Icon look", "Icon text", "Cooldown shade", "Bar animation" } }, bar, nil, "bar"),
        section("fade", "Fading", { { CDM, "Opacity & fade" } }, bar, nil, "unseenIcons"),
    },
})

-- PenUltimate UI's look on the personal display (Personal.lua): its switch, and each layer PenUltimate UI draws.

local PB = Workspace.ModuleBinder("personal", Workspace.Refresh)

local function personalSwitch(parent)
    local get, set = PB.bind("enabled")
    return Controls.Check(parent, { label = "PenUltimate UI personal display",
        desc = "Daylight UI's personal display in PenUltimate UI's look: your class's color for health, your resource's for power, in one leaning "
            .. "border. Off gives Daylight UI's look back.",
        get = function() return get() == true end, set = function(v) set(v == true) end, reset = PB.reset("enabled"),
        disabled = function() return not Daylight.Personal.Available() end,
        reason = function() return "Daylight UI's Unit frames module must be on." end })
end

local function tint(label, key)
    local get, set = PB.bind(key)
    return function(parent)
        return Controls.Swatch(parent, { label = label, get = get, set = function(v) set({ v[1], v[2], v[3] }) end,
            keep = PB.keep(key), hold = PB.hold(key), reset = PB.reset(key), disabled = PB.missing })
    end
end

local function percent(label, key) return PB.slider(label, key, 0, 100, 1, 100) end

local personalLook = PB.rows({
    "Background and edge",
    { tint("Background color", "wellColor"), percent("Background opacity", "wellAlpha") },
    { tint("Edge color", "edgeColor"), percent("Edge opacity", "edgeAlpha"), PB.slider("Edge thickness (px)", "edgeSize", 0, 6, 0.25) },
    "White line",
    { tint("Line color", "lineColor"), percent("Line opacity", "lineAlpha"), PB.slider("Line thickness (px)", "lineSize", 0, 4, 0.25) },
    "Printed dots",
    { tint("Dot color", "toneColor"), percent("Dot opacity", "toneAlpha"), PB.slider("Dot spacing (px)", "tonePitch", 2, 12, 0.5) },
    "End of the health fill",
    { tint("Slash color", "slashColor"), percent("Slash opacity", "slashAlpha"), PB.slider("Slash thickness (px)", "slashSize", 0, 6, 0.25) },
    { percent("Fading dots opacity", "fadeAlpha"), PB.slider("Fading dots width (px)", "fadeWidth", 0, 120) },
    "Light along the health bar",
    { tint("Light color", "shineColor"), percent("Light opacity", "shineAlpha"), PB.slider("Light thickness (px)", "shineSize", 0, 4, 0.25) },
})

local look = sampled("look", "Look", {}, PERSONAL, 200, "personal", "Background and edge")
look.rows, look.actions = personalLook, PB.actions()

local function theirLook() return not Workspace.ModuleOn("personal") end

Workspace.AddModule({
    id = "personal", label = "Personal display", subtitle = "Your health and power under your character",
    enabled = "personal.enabled", switch = personalSwitch,
    tabs = {
        sampled("shows", "What shows", { { PERSONAL, "Personal display", "Combo points", "Docked bars", REST },
            { "UnitFrames.extras", "Combo points", only = { ["combo.border"] = true }, titles = { ["Combo points"] = "Combo point border" } } }, PERSONAL, 200, "personal", "Bars", "bars"),
        sampled("bars", "Bars and text", { { PERSONAL, "Bars", "Text" }, { PERSONAL, "Border and shadow", shown = theirLook },
            { PERSONAL, "Bar animation" } }, PERSONAL, 200, "personal", "Bars"),
        look,
        sampled("auras", "Auras", { { PERSONAL, "Debuffs", "Buffs", "Icon borders" } }, PERSONAL, 200, "personal", "Bars", "bars"),
        sampled("fade", "Fading", { { PERSONAL, "Opacity & fade" } }, PERSONAL, 200, "personal", "Bars", "bars"),
    },
})
Workspace.AddModule({
    id = "procs", label = "Proc alerts", subtitle = "The art beside your character when an ability lights up",
    tabs = {
        sampled("alerts", "Alerts", { { "Procs.alerts", REST } }, "Procs.alerts", 260, "procs", "Look"),
        sampled("every", "Every alert", { { "Procs.general", REST } }, "Procs.alerts", 260, "procs", "Look", "alerts"),
    },
})

-- == Quests ==

local WP = ns.WindowPreview

-- The same under a sample of the window it sets (WP.Of), or of the quest tracker.
local OWN = {
    journal = { row = { "questjournal", "map", "Quest list" } },
    character = { slot = { "character", "window", "Look" } },
    window = { slot = { "bags", "bags", "Item icons" } },
    bank = { slot = { "bags", "bank", "Layout" } },
    alts = { slot = { "bags", "alts", "Layout" }, row = { "bags", "alts", "Bank and alts" } },
    groups = { slot = { "bags", "groups", "Groups" } },
    npc = { row = { "npc", "window", "Window" } },
    auction = { row = { "auction", "window", "Window" } },
    trade = { slot = { "auction", "trade", "Selling" }, row = { "auction", "trade", "Selling" } },
    prices = { row = { "auction", "prices", "Price memory" } },
}
local function windowed(id, label, cards, window)
    return section(id, label, cards, WP.Of[window] or WP.Window, WP.WindowPx, "unseen", WP.WindowParts(window, OWN[window]))
end
local function tracked(id, label, cards) return section(id, label, cards, WP.Tracker, WP.TrackerPx, "unseen", WP.TrackerParts) end

local TRACKER = "Quests.tracker"
Workspace.AddModule({
    id = "questtracker", label = "Quest tracker", subtitle = "What the quest tracker shows, how it is laid out and what a click does",
    tabs = {
        tracked("layout", "Layout", { { TRACKER, "Layout", "Text", "Borders and background" } }),
        tracked("behavior", "Behavior", { { TRACKER, "Behavior", "Quest progress pop-up", REST },
            -- The game's own tracker, a page Daylight UI has while its tracker is off.
            { "InfoPanel.tracker", REST, quiet = true } }),
        tracked("colors", "Colors", { { "Quests.colors", REST } }),
        tracked("fade", "Fading", { { TRACKER, "Opacity & fade" } }),
    },
})
Workspace.AddModule({
    id = "questjournal", label = "Quest log and map", subtitle = "The quest log beside the map, and the way to your quests in the world",
    tabs = {
        windowed("map", "Map", { { "Quests.map", REST } }, "journal"),
        section("marker", "Marker and arrow", { { "Quests.navigation", REST } }, frame, nil, "unseen"),
    },
})

-- == Windows ==

Workspace.AddModule({
    id = "character", label = "Character", subtitle = "The character window",
    tabs = { windowed("window", "Window", { { "Character.window", REST } }, "character") },
})
-- The bank and the bank and alts window, where they do not have the bags' look, take the bags' switches for an item's icon.
local function shareIcons()
    for _, window in ipairs(Theirs.BANKS) do
        for _, key in ipairs(Daylight.Setting("Bags", window .. ".ownLook") == true and Theirs.ICONS or {}) do
            local path, on = window .. "." .. key, Daylight.Setting("Bags", key)
            if Daylight.SettingInfo("Bags", path) and Daylight.Setting("Bags", path) ~= on then Daylight.SetSetting("Bags", path, on) end
        end
    end
end

Workspace.AddModule({
    id = "bags", label = "Bags and bank", subtitle = "Your bags, the bank and your other characters' things",
    tabs = {
        windowed("bags", "Bags", { { "Bags.bags", REST, done = shareIcons } }, "window"),
        windowed("bank", "Bank", { { "Bags.bags_bank", REST, done = shareIcons } }, "bank"),
        windowed("alts", "Alts", { { "Bags.bags_viewer", REST, done = shareIcons } }, "alts"),
        windowed("groups", "Groups", { { "Bags.bags_categories", REST } }, "groups"),
    },
})
Workspace.AddModule({
    id = "npc", label = "Vendors and dialogue", subtitle = "The window for quests, talk, vendors and trainers",
    tabs = { windowed("window", "Window", { { "NPC.window", REST } }, "npc") },
})
Workspace.AddModule({
    id = "auction", label = "Auction house", subtitle = "The auction window, how you buy and sell, and the prices it remembers",
    tabs = {
        windowed("window", "Window", { { "AuctionHouse.window", REST } }, "auction"),
        windowed("trade", "Buying and selling", { { "AuctionHouse.trade", REST } }, "trade"),
        windowed("prices", "Prices", { { "AuctionHouse.prices", REST } }, "prices"),
    },
})

-- == Quality of life ==

local LIFE = "QoL.qol"
Workspace.AddModule({
    id = "life", label = "Quality of life", subtitle = "Small helpers: looting, quests, the cursor, resting and battlegrounds",
    tabs = {
        section("everyday", "Everyday", { { LIFE, "Items and loot", "Quests and NPCs", "Combat log", "Error messages", "Game and camera", REST } }, frame, nil, "unseen"),
        section("resting", "Cursor and resting", { { LIFE, "Cursor ring", "Resting" } }, frame, nil, "unseen"),
        section("battlegrounds", "Battlegrounds", { { LIFE, "Battlegrounds", "Battleground borders and background" } }, frame, nil, "unseen"),
        section("scenes", "Scenes", { { "QoL.scenes", REST } }, frame, nil, "unseen"),
    },
})
