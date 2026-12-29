-- "Managed in Daylight" (Study 059-J nativeCard; docs/tasks/native-cards.yaml): the card that ends a settings
-- section, with what Daylight UI runs for it and a button to each of its pages.

local _, ns = ...
if not ns.ready then return end

local Controls, Daylight, Style = ns.Controls, ns.Daylight, ns.Style

local Native = {}
ns.WorkspaceNative = Native

Native.TITLE = "Managed in Daylight"

-- == What each page of Daylight UI runs ==
--
-- page: Daylight UI's page id. name: what the button calls it. at: the setting it opens on, or nil for the
-- page's top. Then the lines, each naming only settings that page has (tests/test_native_cards.lua).

local clicks = { page = "UnitFrames.clickcast", name = "Click-casting", "Spells you cast by clicking or pointing at your unit frames" }
local lists = { page = "UnitFrames.auralists", name = "Aura Lists", "The spells on your hide lists and show-only lists" }
local spellColors = { page = "UnitFrames.castbars", name = "Cast Bars", "Spells with a cast bar color of their own" }
local range = { page = "UnitFrames.extras", name = "Range", at = "range.enabled",
    "Fading a unit that is out of range, how far it fades and the spell that checks it" }
local groupRange = { page = "UnitFrames.extras", name = "Range", at = "range.enabled",
    "Fading members who are out of range, and how far they fade" }
local raidInParty = { page = "UnitFrames.raid", name = "Raid 10", at = "raid.showInParty", "Using the raid frames in a party" }
local tracker = { page = "Quests.tracker", name = "Tracker", at = "maxHeight",
    "The quest tracker's width, height limit and layout",
    "Which quests it shows, their order, and what a click on one does" }

-- == The cards ==
--
-- By settings page, then section: first is the section the page opens on. A page or section with no entry
-- gets no card.

Native.CARDS = {
    general = {
        first = {
            { page = "appearance", name = "Appearance", at = "font",
                "Daylight UI's own font, borders and shadows",
                "Its scale, its text scale and its motion effects" },
        },
    },
    actionbars = {
        first = {
            { page = "ActionBars.barlayout", name = "Bars", "Which action bars show, their buttons, rows, size and spacing" },
            { page = "ActionBars.bars", name = "Button look", "Keybinds, macro names, cooldown numbers and out of range colors" },
        },
    },
    profiles = {
        first = {
            { page = "profiles", name = "Daylight's profiles",
                "Which Daylight UI profile this character and each talent set uses",
                "Ready-made profiles, export and import" },
        },
    },
    player = {
        first = {
            clicks,
            { page = "UnitFrames.colors", name = "Shared look", at = "colors.healColor",
                "Colors of incoming heals, absorbs and dispel types" },
        },
        content = { lists },
        visibility = { { page = "fade", name = "Fade", at = "fadeOnFlight", "Fading everything on a flight path" } },
        cast = { spellColors },
    },
    target = {
        first = {
            clicks,
            { page = "UnitFrames.colors", name = "Shared look", at = "colors.tapped",
                "Colors of incoming heals, absorbs, dispel types and a target tapped by someone else" },
        },
        content = { lists },
        visibility = { range },
        cast = { spellColors },
        combo = {
            { page = "UnitFrames.extras", name = "Combo Points", at = "combo.anchor",
                "The frame the points attach to, their side, their alignment and matching the frame's width" },
        },
    },
    targettarget = { first = { clicks, range } },
    focus = { first = { clicks, range }, cast = { spellColors } },
    focustarget = { first = { clicks, range } },
    pet = { first = { clicks } },
    arena = { first = { clicks, range } },
    party = {
        first = {
            clicks, groupRange, raidInParty,
            { page = "UnitFrames.party", name = "Party pets", at = "partyPet.enabled",
                "A small bar beside each member for their pet: its side, size, colors and texts" },
            { page = "UnitFrames.partyTarget", name = "Party Targets", at = "partyTarget.enabled",
                "A small frame beside each member for their target: its side, size and texts" },
        },
        auras = {
            { page = "UnitFrames.party", name = "Party", at = "party.auras.buffs.hide", "Which lists the party's buffs and debuffs follow" },
            lists,
        },
    },
    raid = {
        first = {
            clicks, groupRange, raidInParty,
            { page = "UnitFrames.raid", name = "Raid pets", at = "raid.pets.show",
                "The raid's pets as tiles beside it: their side, size and how many in a line" },
        },
        auras = {
            { page = "UnitFrames.raid", name = "Raid 10", at = "raid.auras.buffs.hide", "Which lists the raid's buffs and debuffs follow" },
            lists,
        },
    },
    druidbars = {
        first = {
            { page = "UnitFrames.druidbars", name = "Druid Form Bars", at = "druid.media.bar",
                "The bars' colors, texture, ends and border while PinnoUI's druid bars are off" },
        },
    },
    totems = {
        first = { { page = "ActionBars.barlayout", name = "Bars", "The Totem Bar: its buttons, size and spacing" } },
    },
    plates = {
        first = {
            { page = "Nameplates.plates", name = "Nameplates", at = "scale",
                "The plates' scale, width, height, view distance, click area and stacking" },
            { page = "Nameplates.cast", name = "Plate cast bar", "The enemy cast bar, its icon, texts and interrupt marks" },
            { page = "Nameplates.auras", name = "Plate auras", "Your debuffs, crowd control, big defensives and buffs you can purge" },
            { page = "Nameplates.friendly", name = "Friendly plates", "Plates over friendly players and NPCs" },
        },
        body = {
            { page = "Nameplates.bars", name = "Health & Names", "Health text, quest marks, raid markers and execute range",
                "Bosses, rares, casters and enemy players in colors of their own" },
            { page = "Nameplates.threat", name = "Threat", "Threat percent, and plates that change size with threat" },
        },
    },
    buffs = {
        first = {
            { page = "Buffs.buffs", name = "Buffs", "Buff size, spacing, order, icons per row and missing buff reminders" },
            { page = "Buffs.debuffs", name = "Debuffs", "Debuff size, spacing, order, icons per row and filter" },
            { page = "Buffs.categories", name = "Categories", "The categories and the buffs in each" },
        },
    },
    minimap = {
        first = {
            { page = "InfoPanel.map", name = "Minimap", at = "map.iconScale",
                "Map icon size, the calendar and tracking buttons, and the drawer for addon buttons",
                "The clock's 24 hours, seconds and server time",
                "Your target and focus on the map" },
        },
    },
    databar = {
        first = { { page = "InfoPanel.data", name = "Data texts", at = "data.goldChars", "Whose gold the gold text's tooltip lists, and the soul bag's size" } },
    },
    xp = {
        reputation = {
            { page = "InfoPanel.xp", name = "Experience bar", at = "rep.barFx.style", "The reputation bar's animation" },
        },
    },
    meters = {
        first = {
            { page = "InfoPanel.meter", name = "Meters", at = "meters.sameFight",
                "Windows that show the same fight, and going back to the current one on a pull",
                "What the meters do when you join a group or enter a new instance" },
        },
    },
    threat = {
        first = { { page = "InfoPanel.meter", name = "Meters", "Threat windows of your own, and whose threat each lists" } },
    },
    chat = {
        first = {
            { page = "Chat.chat", name = "Chat", at = "shortTags",
                "Channel tags, timestamps, levels and links in messages, and their colors",
                "Whispers: their tab, previews, sounds and away message",
                "Hiding repeated messages, adverts and words you pick",
                "The second panel, chat history and chat bubbles" },
        },
    },
    tooltips = {
        first = {
            { page = "Tooltip.tooltip", name = "Tooltips",
                "The tooltips' style, position, scale and fonts",
                "What player, creature, item and spell tooltips show",
                "Hiding unit tooltips in combat" },
        },
    },
    banners = {
        level = { { page = "QoL.qol", name = "Quality of Life", at = "levelUp", "Showing the level-up animation at all" } },
        zone = {
            { page = "QoL.zone", name = "Zone title", at = "zoneTitle",
                "The zone title's animation and scale, or none",
                "When the subzone and the PvP status show" },
        },
        quest = { { page = "Quests.tracker", name = "Tracker", at = "progress", "Showing the quest progress pop-up at all" } },
        pull = { { page = "UnitFrames.leader", name = "Leader tools", at = "pull.enabled", "Showing the pull timer at all" } },
        rep = { { page = "QoL.qol", name = "Quality of Life", at = "repBanner", "Showing the reputation banner at all" } },
        death = { { page = "QoL.qol", name = "Quality of Life", at = "lastLight", "Showing Last light, the death screen, at all" } },
        flight = {
            { page = "QoL.flight", name = "Flight timer", at = "flightWelcome",
                "Showing the welcome on landing, and its scale", "The flight timer" },
        },
    },
    windows = {
        first = {
            { page = "windows", name = "More windows",
                "Spellbook, inspect, professions, group finder, mailbox, social, guild and Legacy: on or off, and their scale" },
            { page = "Character.window", name = "Character window", "The character window's scale, item details and stat groups" },
            { page = "Bags.bags", name = "Bags", "Bag columns, slot size, sorting, item marks and selling junk" },
            { page = "NPC.window", name = "NPC window", "The vendor and trainer windows, and the dialogue keys" },
            { page = "Skins.skins", name = "Game window skins", "Which of the game's own windows and other addons wear a skin" },
        },
        tracker = { tracker },
    },
}

-- == The card ==

local function button(parent, entry)
    return Controls.Action(parent, { label = "Open " .. entry.name, words = table.concat(entry, " "),
        desc = "Opens this page of Daylight UI's options. PinnoUI's settings close.",
        disabled = function() return Daylight.PageMissing(entry.page) ~= nil end,
        reason = function() return Daylight.PageMissing(entry.page) end,
        run = function() Native.Open(entry.page, entry.at) end })
end

-- Opens Daylight UI's options on page, at a setting when given, in place of the settings window: both are centered
-- on one layer, and Escape closes every window at once. The settings window stays when Daylight UI opens nothing.
function Native.Open(page, at)
    if Daylight.OpenOptions(page, at) then ns.Workspace.Close() end
end

-- Puts the card of section tab, the i-th of settings page id, after its rows (Controls.Grid items).
function Native.Add(rows, id, tab, i, parent)
    local card = Native.CARDS[id]
    card = card and (card[tab] or i == 1 and card.first)
    if not card then return rows end
    rows[#rows + 1] = { section = Controls.Section(parent, { title = Native.TITLE }) }
    for _, entry in ipairs(card) do
        for _, line in ipairs(entry) do
            rows[#rows + 1] = { note = Controls.Note(parent, { text = "• " .. line, color = Style.SHELL.text }) }
        end
        rows[#rows + 1] = { controls = { button(parent, entry) } }
    end
    return rows
end
