-- Settings pages of Daylight UI's settings alone (WorkspaceTheirs.lua), for the parts PinnoUI has no settings of its own for:
-- what every unit frame shares, the Cooldown Manager, the personal display, proc alerts, data texts, loot and the
-- flight timer, quests, windows and the small helpers. Each has its preview (DECISIONS D15).

local _, ns = ...
if not ns.ready then return end

local Daylight, Theirs, Workspace = ns.Daylight, ns.WorkspaceTheirs, ns.Workspace
local DL = Daylight.LootFeed
local REST = Theirs.REST

local feedDraw, feedHeight = Theirs.Preview({ DL.MOVER }, function() return Daylight.Mover.Scale(DL.MOVER) end, 260, function(root)
    local rows = {}
    return function()
        local shown, w, h = DL.DrawSample(rows, root, ns.Style.LOOT.gap)
        for _, row in ipairs(shown or {}) do ns.LootFeed.PaintSample(row) end
        return w, h
    end
end)

local rollsDraw, rollsHeight = Theirs.Sample("Skins.rolls", 260)
local flightDraw, flightHeight = ns.WorkspaceBannersPreview.Of("flight")
local mapDraw, mapHeight = ns.WorkspaceMinimapPreview.Draw, ns.WorkspaceMinimapPreview.Height

Workspace.AddModule({
    id = "datatexts", label = "Data texts", subtitle = "The texts under the minimap, and the info panel around them",
    preview = { note = "texts" },
    tabs = {
        { id = "texts", label = "Texts", rows = Theirs.Rows(nil, { { "InfoPanel.data", REST } }), specimen = mapDraw, specimenHeight = mapHeight },
        { id = "panel", label = "Panel", rows = Theirs.Rows(nil, { { "InfoPanel.panel", REST } }), specimen = mapDraw, specimenHeight = mapHeight },
    },
})
Workspace.AddModule({
    id = "loot", label = "Loot", subtitle = "The feed of what you loot, and the rolls on group loot",
    tabs = {
        { id = "feed", label = "Loot feed", rows = Theirs.Rows(nil, { { "QoL.loot", REST } }), specimen = feedDraw, specimenHeight = feedHeight,
            preview = { note = "loot" } },
        { id = "rolls", label = "Loot rolls", rows = Theirs.Rows(nil, { { "Skins.rolls", REST } }), specimen = rollsDraw, specimenHeight = rollsHeight,
            preview = { note = "rolls" } },
    },
})
Workspace.AddModule({
    id = "flight", label = "Flight timer", subtitle = "The time left on a flight path, and the welcome on landing",
    available = function() return ns.Daylight.Flight.Here() end,
    preview = { note = "banner" },
    tabs = { { id = "timer", label = "Flight timer", rows = Theirs.Rows(nil, { { "QoL.flight", REST } }), specimen = flightDraw, specimenHeight = flightHeight } },
})

-- == Unit frames ==

-- A section of cards. specimen, height and note are its preview's; class: it has the class and state pickers of a unit's.
local function section(id, label, cards, specimen, height, note)
    return { id = id, label = label, rows = Theirs.Rows(nil, cards), specimen = specimen, specimenHeight = height, preview = { note = note } }
end

-- The same under Daylight UI's own sample of page.
local function sampled(id, label, cards, page, tall)
    local specimen, height = Theirs.Sample(page, tall, 420)
    return section(id, label, cards, specimen, height, "theirs")
end

local frame = ns.WorkspacePlayer.DrawSpecimen
Workspace.AddModule({
    id = "allunits", label = "All unit frames", subtitle = "What the unit frames share: click-casting, aura lists, colors, range and cast bars",
    tabs = {
        section("clicks", "Click-casting", { { "UnitFrames.clickcast", REST } }, frame, nil, "unseen"),
        section("lists", "Aura lists", { { "UnitFrames.auralists", REST } }, frame, nil, "unseen"),
        section("colors", "Heals and dispels", { { "UnitFrames.colors", "Heals and shields", "Dispel types", "Dead, offline and NPCs", "Aggro", "Ghost bar" } },
            frame, nil, "unseen"),
        section("range", "Range", { { "UnitFrames.extras", "Range fade" } }, frame, nil, "unseen"),
        sampled("casts", "Cast bars", { { "UnitFrames.castbars", REST } }, "UnitFrames.castbars", 160),
        section("leader", "Leader tools", { { "UnitFrames.leader", REST } }, frame, nil, "unseen"),
    },
})

-- == Combat ==

local bar, CDM, PERSONAL = ns.WorkspaceBarPreview.Draw, "cdm.layout", "UnitFrames.personal"
Workspace.AddModule({
    id = "cooldowns", label = "Cooldown Manager", subtitle = "Daylight UI's icons and bars for your cooldowns and buffs",
    tabs = {
        section("layout", "Layout", { { CDM, "Cooldown Manager", "Profiles", REST } }, bar, nil, "bar"),
        section("icons", "Icons", { { CDM, "Look", "Icon look", "Icon text", "Cooldown shade", "Bar animation" } }, bar, nil, "bar"),
        section("fade", "Fading", { { CDM, "Opacity & fade" } }, bar, nil, "bar"),
    },
})
Workspace.AddModule({
    id = "personal", label = "Personal display", subtitle = "Your health and power under your character",
    tabs = {
        sampled("shows", "What shows", { { PERSONAL, "Personal display", "Combo points", "Docked bars", REST } }, PERSONAL, 200),
        sampled("bars", "Bars and text", { { PERSONAL, "Bars", "Text", "Border and shadow", "Bar animation" } }, PERSONAL, 200),
        sampled("auras", "Auras", { { PERSONAL, "Debuffs", "Buffs", "Icon borders" } }, PERSONAL, 200),
        sampled("fade", "Fading", { { PERSONAL, "Opacity & fade" } }, PERSONAL, 200),
    },
})
Workspace.AddModule({
    id = "procs", label = "Proc alerts", subtitle = "The art beside your character when an ability lights up",
    tabs = {
        sampled("alerts", "Alerts", { { "Procs.alerts", REST } }, "Procs.alerts", 260),
        sampled("every", "Every alert", { { "Procs.general", REST } }, "Procs.alerts", 260),
    },
})

-- == Quests ==

local WP = ns.WindowPreview

-- The same under a sample of the window it sets (WP.Of), or of the quest tracker.
local function windowed(id, label, cards, window)
    return section(id, label, cards, WP.Of[window], WP.WindowPx, "unseen")
end
local function tracked(id, label, cards) return section(id, label, cards, WP.Tracker, WP.TrackerPx, "unseen") end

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
        section("bags", "Bags", { { "Bags.bags", REST, done = shareIcons } }, WP.Window, WP.WindowPx, "unseen"),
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
