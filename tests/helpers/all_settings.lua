local stub = require("stub")

-- What the tests of Daylight UI's settings on PenUltimate UI's pages share (test_all_settings.lua, test_all_settings_save_*.lua).

-- Daylight UI's pages that live in PenUltimate UI whole, and the settings page each is on.
local HOME = { ["Chat.chat"] = "chat", ["InfoPanel.map"] = "minimap", ["InfoPanel.data"] = "datatexts", ["InfoPanel.panel"] = "datatexts",
    ["InfoPanel.xp"] = "xp", ["InfoPanel.meter"] = "meters", ["Tooltip.tooltip"] = "tooltips", ["QoL.zone"] = "banners",
    ["QoL.loot"] = "loot", ["Skins.rolls"] = "loot", ["QoL.flight"] = "flight",
    ["UnitFrames.clickcast"] = "allunits", ["UnitFrames.auralists"] = "allunits", ["UnitFrames.castbars"] = "allunits", ["UnitFrames.leader"] = "allunits",
    ["UnitFrames.partyTarget"] = "party", ["UnitFrames.personal"] = "personal", ["cdm.layout"] = "cooldowns", ["Procs.alerts"] = "procs",
    ["Procs.general"] = "procs", ["combattext"] = "combattext", ["damage"] = "combattext", ["ActionBars.bars"] = "actionbars",
    ["ActionBars.menus"] = "actionbars", ["Nameplates.plates"] = "plates", ["Nameplates.target"] = "plates", ["Nameplates.bars"] = "plates",
    ["Nameplates.threat"] = "plates", ["Nameplates.cast"] = "plates", ["Nameplates.auras"] = "plates", ["Nameplates.friendly"] = "plates",
    ["Buffs.buffs"] = "buffs", ["Buffs.debuffs"] = "buffs", ["Buffs.categories"] = "buffs",
    ["appearance"] = "general", ["gradients"] = "general", ["fade"] = "general", ["layout"] = "general", ["profiles"] = "profiles",
    ["QoL.qol"] = "life", ["QoL.scenes"] = "life", ["Quests.tracker"] = "questtracker", ["Quests.colors"] = "questtracker", ["InfoPanel.tracker"] = "questtracker",
    ["Quests.map"] = "questjournal", ["Quests.navigation"] = "questjournal", ["Character.window"] = "character", ["Bags.bags"] = "bags",
    ["Bags.bags_bank"] = "bags", ["Bags.bags_viewer"] = "bags", ["Bags.bags_categories"] = "bags", ["NPC.window"] = "npc",
    ["AuctionHouse.window"] = "auction", ["AuctionHouse.trade"] = "auction", ["AuctionHouse.prices"] = "auction",
    ["windows"] = "windows", ["Skins.skins"] = "windows" }
if os.getenv("PENULTIMATEUI_GAME") == "retail" then HOME["QoL.flight"] = nil end      -- the flight timer is Forever only

-- Rows PenUltimate UI's page has a control of its own for.
local OWN = { ["InfoPanel.meter"] = { ["Settings for"] = "a list of the windows Daylight UI draws",
    ["Your windows"] = "their name, order and removal", ["New window"] = "a button for each kind PenUltimate UI does not draw" },
    ["QoL.qol"] = { ["Preview the level-up animation"] = "on Text banners, beside the banner", ["Preview the reputation banner"] = "the same" },
    ["appearance"] = { ["Show NEW on options added since"] = "its marks are in Daylight UI's own window alone" } }

-- Rows PenUltimate UI's page keeps out of sight with every PenUltimate UI part on.
local HIDES = { ["InfoPanel.xp"] = { ["Settings for"] = "PenUltimate UI draws the experience bar, so only the reputation bar's animation is left" }, combattext = {} }
for _, label in ipairs({ "Combat text preset", "Crit style", "Crit light", "Crit underline", "Crit exclamation mark", "Color spell hits by school",
    "Show the left stream", "Left stream motion", "Left stream text size", "Left stream crit size", "Left stream alignment",
    "Left stream time on screen", "Left stream travel distance", "Left stream max shown" }) do
    HIDES.combattext[label] = "PenUltimate UI's combat text says those"
end
for _, label in ipairs({ "Combat text font", "Combat text outline", "Combat text shadow", "Combat text slanted mark", "Plus and minus signs",
    "Move the text streams", "Right stream crit size", "Top stream travel distance" }) do
    HIDES.combattext[label] = "they do nothing in PenUltimate UI's letters and places"
end
HIDES.gradients = { ["Interrupt on cooldown"] = "Interrupt colors is off", ["Can't interrupt (nameplates)"] = "Interrupt colors is off",
    ["All points"] = "combo points take one color, not a gradient" }
for _, label in ipairs({ "Attacking you", "About to switch", "Not attacking you", "Another tank has it" }) do
    HIDES.gradients[label] = "nameplates take a flat color for threat"
end
if os.getenv("PENULTIMATEUI_GAME") == "retail" then
    for _, label in ipairs({ "Main hand", "Off hand", "Ranged", "Attack queued", "Cleave queued" }) do HIDES.gradients[label] = "retail has no swing timer" end
end
for i = 1, 10 do HIDES.gradients["Point " .. i] = "combo points take one color, not one for each point" end
HIDES["UnitFrames.personal"] = {}
for _, label in ipairs({ "Own border and shadow", "Border thickness", "Corner rounding", "Border opacity", "Border color", "Custom border color",
    "Shadow size", "Shadow color", "Custom shadow color", "Border glow" }) do
    HIDES["UnitFrames.personal"][label] = "PenUltimate UI's own border stands there, set on the Look tab, and it draws no shadow or glow"
end

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, chat = true, infopanel = true, tooltip = true, qol = true, skins = true, quests = true,
        actionbars = true, nameplates = true, buffs = true, procs = true, bags = true, auctionhouse = true })
    if type(C_Item) == "table" and not C_Item.GetItemNameByID then C_Item.GetItemNameByID = function() end end
    return ns, DUI
end

-- Builds every section of settings page id. Gives how often each of Daylight UI's rows was made a control there, and the
-- last of them, by its item. of: count the rows of that page of Daylight UI alone; two of its pages can share an item.
local function built(ns, id, of)
    local times, controls = {}, {}
    local K = ns.WorkspaceTheirs.KINDS
    for kind, make in pairs(K) do
        K[kind] = function(row, card)
            local maker = make(row, card)
            return function(parent)
                local c = maker(parent)
                if row.page.id == of then times[row.item], controls[row.item] = (times[row.item] or 0) + 1, c end
                return c
            end
        end
    end
    ns.Workspace.Open(id)
    for i in ipairs(ns.Workspace.TabLabels(id)) do ns.Workspace.SelectTab(i) end
    return times, controls
end

local function section(ns, id, tab)
    ns.Workspace.Open(id)
    for _, m in ipairs(ns.Workspace.Window().search.o.modules()) do
        for i, t in ipairs(m.id == id and m.tabs or {}) do
            if t.id == tab then ns.Workspace.SelectTab(i) end
        end
    end
    local by = {}
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and type(c.o.label) == "string" then by[c.o.label] = c end
        end
    end
    return by
end

return { HOME = HOME, OWN = OWN, HIDES = HIDES, load = load, built = built, section = section }
