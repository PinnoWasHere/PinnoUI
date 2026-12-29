local stub = require("stub")

-- The "Managed in Daylight" cards (PinnoUI/WorkspaceNative.lua; docs/tasks/native-cards.yaml), against the
-- pages the pinned Daylight UI registers.

local ALL = { "module", "actionbars", "buffs", "skins", "bags", "nameplates", "tooltip", "procs", "qol", "auctionhouse", "chat",
    "infopanel", "quests" }

local function load(...)
    local spec = {}
    for _, name in ipairs(... and { ... } or ALL) do spec[name] = true end
    local DUI, ns = stub.LoadPlugin(spec)
    return ns, DUI
end

-- Settings pages with nothing left to Daylight UI.
local NOTHING = { portraits = "PinnoUI's class art takes the place of Daylight UI's portraits",
    afk = "Daylight UI has one setting for its AFK screen, whether it shows, and PinnoUI's page has that row" }

-- What each line promises: settings of the page it opens, by key, or by label for one with no key.
local SHOWS = {
    ["Spells you cast by clicking or pointing at your unit frames"] = { "Bindings", "Mouseover casting" },
    ["The spells on your hide lists and show-only lists"] = { "Spells on this list", "New hide list", "New show-only list" },
    ["Spells with a cast bar color of their own"] = { "Spell colors" },
    ["Fading a unit that is out of range, how far it fades and the spell that checks it"] = { "range.enabled", "range.alpha", "range.spell" },
    ["Fading members who are out of range, and how far they fade"] = { "range.enabled", "range.alpha", "range.groupOwn", "range.alphaGroup" },
    ["Using the raid frames in a party"] = { "raid.showInParty" },
    ["A small bar beside each member for their pet: its side, size, colors and texts"] = { "partyPet.enabled", "partyPet.spot", "partyPet.width",
        "partyPet.height", "partyPet.color", "partyPetText.name" },
    ["A small frame beside each member for their target: its side, size and texts"] = { "partyTarget.enabled", "partyTarget.spot",
        "partyTarget.width", "partyTarget.height", "partyTargetText.name" },
    ["The raid's pets as tiles beside it: their side, size and how many in a line"] = { "raid.pets.show", "raid.pets.at",
        "raid.pets.extraWidth", "raid.pets.extraHeight", "raid.pets.perLine" },
    ["The quest tracker's width, height limit and layout"] = { "width", "maxHeight", "compact", "growUp" },
    ["Which quests it shows, their order, and what a click on one does"] = { "filter", "sort", "clicks.click" },
    ["Daylight UI's own font, borders and shadows"] = { "font", "borderPx", "shadowPx" },
    ["Its scale, its text scale and its motion effects"] = { "scale", "fontScale", "motion" },
    ["Which action bars show, their buttons, rows, size and spacing"] = { "Action Bar 1", "Buttons", "Rows", "Button size", "Button spacing" },
    ["Keybinds, macro names, cooldown numbers and out of range colors"] = { "Show keybinds", "Show macro names", "Show cooldown numbers", "Out of range color" },
    ["Which Daylight UI profile this character and each talent set uses"] = { "Profile", "Primary talents", "Secondary talents" },
    ["Ready-made profiles, export and import"] = { "Healer", "Export", "Import" },
    ["Colors of incoming heals, absorbs and dispel types"] = { "colors.healColor", "colors.absorbColor", "colors.dispelMagic" },
    ["Fading everything on a flight path"] = { "fadeOnFlight" },
    ["Colors of incoming heals, absorbs, dispel types and a target tapped by someone else"] = { "colors.healColor", "colors.absorbColor", "colors.dispelMagic", "colors.tapped" },
    ["The frame the points attach to, their side, their alignment and matching the frame's width"] = { "combo.anchor", "combo.side", "combo.align", "combo.stretch" },
    ["Which lists the party's buffs and debuffs follow"] = { "party.auras.buffs.hide", "party.auras.buffs.only", "party.auras.debuffs.hide" },
    ["Which lists the raid's buffs and debuffs follow"] = { "raid.auras.buffs.hide", "raid.auras.buffs.only", "raid.auras.debuffs.hide" },
    ["The bars' colors, texture, ends and border while PinnoUI's druid bars are off"] = { "druid.colors.mana", "druid.media.bar", "druid.slantLeft", "druid.shell.own" },
    ["The Totem Bar: its buttons, size and spacing"] = { "Totem Bar", "Buttons", "Button size", "Button spacing" },
    ["The plates' scale, width, height, view distance, click area and stacking"] = { "scale", "width", "height", "range", "clickPad", "stacking" },
    ["The enemy cast bar, its icon, texts and interrupt marks"] = { "Cast bar spell icon", "castSpell.show", "castTime.show", "Interrupt ready mark" },
    ["Your debuffs, crowd control, big defensives and buffs you can purge"] = { "Your debuffs", "Crowd control", "Big defensives", "Buffs you can purge or steal" },
    ["Plates over friendly players and NPCs"] = { "Friendly names", "Friendly health bar" },
    ["Health text, quest marks, raid markers and execute range"] = { "Health text", "Quest mark", "Raid marker size", "Execute range" },
    ["Bosses, rares, casters and enemy players in colors of their own"] = { "Bosses in their own color", "Rares in their own color", "Casters in their own color",
        "Enemy players in their own color" },
    ["Threat percent, and plates that change size with threat"] = { "Threat %", "Plate size by threat" },
    ["Buff size, spacing, order, icons per row and missing buff reminders"] = { "Icon size", "Spacing", "Buff order", "Icons per row", "Show missing buffs" },
    ["Debuff size, spacing, order, icons per row and filter"] = { "Icon size", "Spacing", "Debuff order", "Icons per row", "Debuff filter" },
    ["The categories and the buffs in each"] = { "Categories", "Assign a buff" },
    ["Map icon size, the calendar and tracking buttons, and the drawer for addon buttons"] = { "map.iconScale", "map.buttons", "map.drawer" },
    ["The clock's 24 hours, seconds and server time"] = { "map.clock.twentyFour", "map.clock.seconds", "map.clock.useServer" },
    ["Your target and focus on the map"] = { "map.target", "map.focus" },
    ["Whose gold the gold text's tooltip lists, and the soul bag's size"] = { "data.goldChars", "data.soulBag" },
    ["The reputation bar's animation"] = { "rep.barFx.style" },
    ["Windows that show the same fight, and going back to the current one on a pull"] = { "meters.sameFight", "meters.backToCurrent" },
    ["What the meters do when you join a group or enter a new instance"] = { "meter.onJoin", "meter.onInstance" },
    ["Threat windows of your own, and whose threat each lists"] = { "New window", "win.unit" },
    ["Channel tags, timestamps, levels and links in messages, and their colors"] = { "shortTags", "timestamps", "levels", "links", "Say color" },
    ["Whispers: their tab, previews, sounds and away message"] = { "whisperTabs", "whisperPreview", "whisperSound", "awayOn" },
    ["Hiding repeated messages, adverts and words you pick"] = { "spamRepeats", "spamAds", "Words and phrases to hide" },
    ["The second panel, chat history and chat bubbles"] = { "Second chat panel", "history", "bubbles" },
    ["The tooltips' style, position, scale and fonts"] = { "style", "anchor", "scale", "media.font" },
    ["What player, creature, item and spell tooltips show"] = { "pieces.player.guild", "pieces.mob.quests", "itemLevel", "showIDs" },
    ["Hiding unit tooltips in combat"] = { "hideInCombat" },
    ["Showing the level-up animation at all"] = { "levelUp" },
    ["The zone title's animation and scale, or none"] = { "zoneTitle", "Zone title scale" },
    ["When the subzone and the PvP status show"] = { "zoneTitleSub", "zoneTitlePvP" },
    ["Showing the quest progress pop-up at all"] = { "progress" },
    ["Showing the pull timer at all"] = { "pull.enabled" },
    ["Showing the reputation banner at all"] = { "repBanner" },
    ["Showing Last light, the death screen, at all"] = { "lastLight" },
    ["Showing the welcome on landing, and its scale"] = { "flightWelcome", "Landing welcome scale" },
    ["The flight timer"] = { "flightTimer" },
    ["Spellbook, inspect, professions, group finder, mailbox, social, guild and Legacy: on or off, and their scale"] = {
        "Spellbook scale", "Inspect window scale", "Profession window scale", "Group finder scale", "Mailbox scale", "Social window scale", "Guild window scale", "Legacy window scale" },
    ["The character window's scale, item details and stat groups"] = { "Character window scale", "Item level line", "Open stat groups" },
    ["Bag columns, slot size, sorting, item marks and selling junk"] = { "Bag columns", "Bag slot size", "Arrange items", "Show item level", "Sell junk automatically" },
    ["The vendor and trainer windows, and the dialogue keys"] = { "Vendor window", "Trainer window", "Dialogue keys" },
    ["Which of the game's own windows and other addons wear a skin"] = { "Flight map", "Game menu", "Questie" },
}

local function has(page, want)
    for _, g in ipairs(page.groups) do
        for _, item in ipairs(g.items or {}) do
            if item.key == want or item.label == want then return true end
        end
    end
    return false
end

T.test("native cards: every page a card opens is Daylight UI's, with each setting its lines name", function()
    local ns, DUI = load()
    local used, lacks = {}, {}
    local function need(ok, what) if not ok then lacks[#lacks + 1] = what end end
    for id, sections in pairs(ns.WorkspaceNative.CARDS) do
        for section, card in pairs(sections) do
            for _, entry in ipairs(card) do
                local at = id .. "/" .. section .. ": " .. entry.page
                local page = DUI.Options.GetPage(entry.page)
                T.truthy(page, at .. " is a page")
                if entry.at then need(has(page, entry.at), at .. " at " .. entry.at) end
                T.truthy(#entry > 0, at .. " says what it runs")
                for _, line in ipairs(entry) do
                    used[line] = true
                    T.truthy(SHOWS[line], at .. ": name the settings of '" .. line .. "' in SHOWS")
                    for _, want in ipairs(SHOWS[line]) do need(has(page, want), at .. " has " .. want) end
                end
            end
        end
    end
    T.eq(table.concat(lacks, "\n"), "")
    for line in pairs(SHOWS) do T.truthy(used[line], "a card says: " .. line) end
end)

-- The rows of a card in a built section: its first row's place, and its buttons.
local function cardIn(ns, rows)
    for i, row in ipairs(rows) do
        if row.section and row.section.o.title == ns.WorkspaceNative.TITLE then
            local buttons = {}
            for k = i + 1, #rows do
                T.falsy(rows[k].section, "the card is last")
                for _, c in ipairs(rows[k].controls or {}) do buttons[#buttons + 1] = c end
            end
            return i, buttons
        end
    end
end

T.test("native cards: every settings page has one, last in its section", function()
    local ns = load()
    ns.Workspace.Open("general")
    local win, listed = ns.Workspace.Window(), {}
    for _, m in ipairs(win.search.o.modules()) do
        listed[m.id] = true
        local sections, seen, tabs = ns.WorkspaceNative.CARDS[m.id], 0, { first = true }
        T.eq(sections == nil, NOTHING[m.id] ~= nil, m.id .. " has a card, or a reason for none")
        for i, tab in ipairs(m.tabs) do
            tabs[tab.id] = true
            ns.Workspace.Pick(m.id)
            ns.Workspace.SelectTab(i)
            local at, buttons = cardIn(ns, win.page.rows)
            local want = sections and (sections[tab.id] or i == 1 and sections.first)
            T.eq(at ~= nil, want and true or false, m.id .. "/" .. tab.id)
            if at then
                seen = seen + 1
                T.eq(#buttons, #want, m.id .. "/" .. tab.id .. ": a button for each page")
                for _, b in ipairs(buttons) do T.truthy(b.shown and not b.o.disabled(), b.o.words) end
            end
        end
        T.eq(seen > 0, sections ~= nil, m.id)
        for section in pairs(sections or {}) do T.truthy(tabs[section], m.id .. " has a section " .. section) end
    end
    for id in pairs(ns.WorkspaceNative.CARDS) do T.truthy(listed[id], id .. " is a settings page") end
end)

local function press(c) c.hit:GetScript("OnClick")(c.hit) end

local function buttonOf(ns, id, i)
    ns.Workspace.Open(id)
    local _, buttons = cardIn(ns, ns.Workspace.Window().page.rows)
    return buttons[i or 1]
end

T.test("native cards: a button opens its page alone on the screen, saves nothing, in a fight too", function()
    for _, fight in ipairs({ false, true }) do
        local ns, DUI = load("module")
        local b, wrote = buttonOf(ns, "player", 2), {}
        DUI.On("SettingChanged", function(scope, path) wrote[#wrote + 1] = scope .. "." .. path end)
        stub.inCombat = fight
        press(b)
        T.eq(DUI.OptionsPanel.IsShown() and DUI.OptionsPanel.Current(), "UnitFrames.colors")
        T.falsy(ns.Workspace.IsOpen(), "the settings window is closed")
        T.eq(table.concat(wrote, " "), "")
        ns.Workspace.Open()
        T.eq(ns.Workspace.Window().shown, "player", "and opens again where it was")
    end
end)

T.test("native cards: a button rests while Daylight UI has no such page, and says why", function()
    local ns, DUI = load("module")
    local off = buttonOf(ns, "general")
    T.falsy(off.o.disabled(), "Appearance is there")
    ns.Workspace.Pick("actionbars")
    local _, bars = cardIn(ns, ns.Workspace.Window().page.rows)
    T.eq(bars[1].o.reason(), "This version of Daylight UI has no such page.", "its module is not there")
    press(bars[1])
    T.truthy(ns.Workspace.IsOpen() and not DUI.OptionsPanel.IsShown(), "a click does nothing")

    local get = DUI.GetModule
    DUI.GetModule = function(self, name)
        if name == "ActionBars" then return { label = "Action Bars", enabled = false } end
        return get(self, name)
    end
    T.eq(bars[1].o.reason(), "Action Bars is off in Daylight UI.")
    DUI.GetModule = get

    -- Gone since the button was drawn: the settings window stays.
    ns.WorkspaceNative.Open("Nope.nope")
    T.truthy(ns.Workspace.IsOpen())
end)

T.test("native cards: search finds a card by what it lists and lands on its button", function()
    local ns = load()
    ns.Workspace.Open("general")
    local win = ns.Workspace.Window()
    local S = win.search
    S.edit:SetFocus()
    S.edit:SetText("away message whispers")
    for _ = 1, 3000 do
        local step = S.driver:GetScript("OnUpdate")
        if not step then break end
        step(S.driver, 1 / 60)
    end
    T.eq(#S.results, 1)
    T.eq(ns.WorkspaceSearch.Where(S.results[1]), "Chat / Layout / Managed in Daylight")
    S:Pick(S.results[1])
    T.eq(win.shown, "chat")
    local _, buttons = cardIn(ns, win.page.rows)
    T.truthy(S.mark:IsShown(), "marked")
    T.near(select(5, S.mark:GetPoint(1)), -buttons[1].rowTop * ns.Geometry.Px(win.page.child, 1), 0.01, "on the button's row")
end)

T.test("native cards: a held slider never asks Daylight UI for a page", function()
    local ns, DUI = load("module")
    ns.Workspace.Open("focus")
    local win, slider = ns.Workspace.Window(), nil
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do slider = slider or c and c.kind == "slider" and c or nil end
    end
    local asked, get = 0, DUI.Options.GetPage
    DUI.Options.GetPage = function(id) if id == "UnitFrames.clickcast" then asked = asked + 1 end return get(id) end
    local hit = slider.hit
    hit.GetLeft, hit.GetWidth = function() return 100 end, function() return 200 end
    IsMouseButtonDown = function() return true end
    stub.cursorPos = { hit:GetLeft() * hit:GetEffectiveScale(), 500 }
    hit:GetScript("OnMouseDown")(hit, "LeftButton")
    T.truthy(ns.Controls.Dragging(), "held")
    local was = slider.o.get()
    for i = 1, 20 do
        stub.cursorPos = { (100 + i * 10) * hit:GetEffectiveScale(), 500 }
        hit:GetScript("OnUpdate")(hit, 1 / 60)
    end
    T.truthy(slider.o.get() ~= was, "it moved")
    T.eq(asked, 0)
    hit:GetScript("OnMouseUp")(hit, "LeftButton")
    ns.Workspace.Refresh()
    T.truthy(asked > 0, "asked again once let go")
end)
