local stub = require("stub")

-- Retail's collections window for the tests: CollectionsJournal with its Mounts, Pets, Toy Box and Appearances pages. The names and
-- the order in which a row or a card is filled are the game's (Blizzard_Collections). Its art, models and filters are left out: the
-- journeys retail-mounts, retail-pets, retail-toy-box and retail-appearances play the game's real files in the simulator.
--
-- C.load() starts retail with the window there, closed. C.Open(page) opens it on "mounts", "pets", "toys" or "looks", as a click on the tab does.

local C = {}

C.PAGES = { mounts = "MountJournal", pets = "PetJournal", toys = "ToyBox", looks = "WardrobeCollectionFrame" }

-- == Pieces ==

local function frame(kind, parent, key, w, h)
    local f = CreateFrame(kind, nil, parent)
    f:SetSize(w or 20, h or 20)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    if key then parent[key] = f end
    return f
end

local function tex(parent, ...)
    for _, key in ipairs({ ... }) do
        local t = parent:CreateTexture()
        t:SetTexture("Interface\\Game\\" .. key)
        t:SetSize(20, 20)
        t:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        parent[key] = t
    end
end

local function text(parent, key, words)
    local fs = parent:CreateFontString()
    fs:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    fs:SetText(words or key)
    parent[key] = fs
    return fs
end

local function button(parent, key, words, w)
    local b = frame("Button", parent, key, w or 100, 22)
    local fs = b:CreateFontString()
    fs:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
    fs:SetText(words or key)
    b.GetFontString, b.GetText = function() return fs end, function() return fs:GetText() end
    b.SetText = function(_, s) fs:SetText(s) end
    return b
end

-- A button's own art, by the names of its getters.
local function art(b, ...)
    for _, name in ipairs({ ... }) do
        local t = b:CreateTexture()
        t:SetTexture("Interface\\Game\\" .. name)
        b["Get" .. name .. "Texture"] = function() return t end
    end
end

local function bar(parent, key, words)
    local b = frame("StatusBar", parent, key, 196, 13)
    b:SetStatusBarTexture("Interface\\Game\\Bar")
    b:SetMinMaxValues(0, 100)
    b:SetValue(40)
    if words then text(b, words, "40 / 100") end
    return b
end

local function search(parent, key)
    local b = frame("EditBox", parent, key, 145, 20)
    tex(b, "searchIcon")
    text(b, "Instructions", "Search")
    return b
end

local function dropdown(parent, key)
    local b = frame("Button", parent, key, 90, 22)
    text(b, "Text", "Filter")
    return b
end

local function paging(parent)
    local p = frame("Frame", parent, "PagingFrame", 200, 30)
    text(p, "PageText", "Page 1 / 2")
    for _, key in ipairs({ "PrevPageButton", "NextPageButton" }) do
        frame("Button", p, key, 32, 32)
        p[key].GetFontString = function() end
    end
    p.PrevPageButton:Disable()
    return p
end

-- A scroll list with its rows laid out by its view: rows made by make(box, i), and filled by fill(row). The view lays them again when its data
-- is told to have changed (ScrollBoxListView.lua), by its element extent, or what its calculator says of each.
local function list(parent, count, make, fill)
    local box, heard = frame("Frame", parent, "ScrollBox", 260, 480), {}
    local view = { elementExtent = 46, padding = { top = 0, spacing = 0 } }
    box.rows = {}
    for i = 1, count do box.rows[i] = make(box, i) end
    function view:GetPadding() return self.padding end
    function view:SetPadding(top, _, _, _, spacing) self.padding = { top = top, spacing = spacing } end
    function view:SetElementExtent(n) self.elementExtent = n end
    function view:ClearCachedData() end
    function view:SignalDataChangeEvent() box:Rebuild() end
    function box:GetView() return view end
    function box:HasDataProvider() return true end
    function box:ForEachFrame(fn) for _, b in ipairs(self.rows) do fn(b) end end
    function box:Hear(fn) heard[#heard + 1] = fn end
    function box:Rebuild()
        local y = view.padding.top
        for i, b in ipairs(self.rows) do
            local high = view.elementExtentCalculator and view.elementExtentCalculator(i, b) or view.elementExtent
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
            b:SetPoint("RIGHT", self, "RIGHT", 0, 0)
            b:SetHeight(high)
            y = y + high + view.padding.spacing
            fill(b)
            for _, fn in ipairs(heard) do fn(nil, b) end
        end
    end
    local s = frame("Frame", parent, "ScrollBar", 8, 480)
    frame("Frame", s, "Track", 8, 400)
    local thumb = frame("Button", s.Track, "Thumb", 8, 60)
    s.GetThumb = function() return thumb end
    s.HasScrollableExtent = function() return true end
    frame("Button", s, "Back")
    frame("Button", s, "Forward")
    return box
end

-- A spell of the game's in the foot (Heal pets, Random favorite).
local function spell(parent, key)
    local f = frame("Frame", parent, key, 160, 36)
    text(f, "Label")
    frame("Button", f, "Button", 33, 33)
    tex(f.Button, "texture")
    return f
end

-- == Mounts ==

C.MOUNTS = {
    { name = "Black Ram", kind = 230, has = true, active = true },
    { name = "Swift Gryphon", kind = 248, has = true },
    { name = "Sea Turtle", kind = 231 },
}

local function mountRow(box, i)
    local b = frame("Button", box, nil, 208, 46)
    b.at = i
    tex(b, "background", "icon", "selectedTexture", "factionIcon", "iconBorder", "newGlow", "favorite")
    text(b, "name")
    text(b, "new", "New")
    text(b, "SteadyFlightLabel", "Steady Flight")
    b.SteadyFlightLabel:Hide()
    art(b, "Highlight")
    b.icon:SetSize(38, 38)
    frame("Button", b, "DragButton", 38, 38)
    tex(b.DragButton, "ActiveTexture")
    b:SetScript("OnClick", function()
        MountJournal.selected = b.at
        MountJournal_UpdateMountDisplay()
        MountJournal.ScrollBox:Rebuild()
    end)
    return b
end

local function mounts(f)
    local r = CreateFrame("Frame", "MountJournal", f)
    r:SetAllPoints(f)
    r.selected = 1
    _G.C_MountJournal = {
        GetMountInfoByID = function(id) local m = C.MOUNTS[id] return m.name, id, 1000 + id, m.active, m.has, 1, false, false, nil, false, m.has == true, id end,
        GetMountInfoExtraByID = function(id) return 1, "", "", false, C.MOUNTS[id].kind end,
    }
    _G.MOUNT_JOURNAL_FILTER_GROUND, _G.MOUNT_JOURNAL_FILTER_FLYING, _G.MOUNT_JOURNAL_FILTER_AQUATIC = "Ground", "Flying", "Aquatic"
    _G.MountJournal_InitMountButton = function(b)
        local m = C.MOUNTS[b.at]
        b.mountID, b.active, b.selected = b.at, m.active, r.selected == b.at
        b.name:SetText(m.name)
        b.icon:SetTexture(1000 + b.at)
        b.icon:SetAlpha(m.has and 1 or 0.25)
        b.selectedTexture:SetShown(b.selected)
        b.DragButton.ActiveTexture:SetShown(m.active == true)
        b.new:Hide()
        b.favorite:Hide()
    end
    _G.MountJournal_UpdateMountDisplay = function()
        local info = r.MountDisplay.InfoButton
        info.Name:SetText(C.MOUNTS[r.selected].name)
        info.Source:SetText("|cffffd200Vendor:|r Veron Amberstill")
    end
    _G.MountJournal_UpdateEquipmentPalette = function() end
    list(r, #C.MOUNTS, mountRow, function(b) MountJournal_InitMountButton(b) end)
    search(r, "searchBox")
    dropdown(r, "FilterDropdown")
    for _, key in ipairs({ "LeftInset", "RightInset", "MountCount", "BottomLeftInset" }) do frame("Frame", r, key) end
    text(r.MountCount, "Count", "2")
    button(r, "MountButton", "Mount")
    local d = frame("Frame", r, "MountDisplay", 400, 400)
    frame("Frame", d, "ModelScene", 400, 400)
    frame("Button", d, "InfoButton", 40, 40)
    tex(d.InfoButton, "Icon")
    for _, key in ipairs({ "Name", "Source", "Lore" }) do text(d.InfoButton, key) end
    local foot = r.BottomLeftInset
    frame("Button", foot, "SlotButton", 38, 38)
    tex(foot.SlotButton, "ItemIcon", "ItemBorder")
    foot.SlotButton.ItemBorder:Hide()
    frame("Frame", foot.SlotButton, "NewAlert", 38, 38)
    for _, key in ipairs({ "Label", "BGLabel" }) do text(foot.SlotButton.NewAlert, key, "New") end
    foot.SlotButton.NewAlert:Hide()
    text(foot, "SlotLabel", "Mount equipment")
    text(foot, "SlotRequirementLabel", "")
    spell(r, "SummonRandomFavoriteSpellFrame")
    MountJournal_UpdateMountDisplay()
end

-- == Pets ==

C.PETS = {
    { name = "Mechanical Squirrel", level = 25, rarity = 4 },
    { name = "Bombay Cat", level = 7, rarity = 3 },
    { name = "Cornish Rex Cat", level = 1, rarity = 2 },
}

local function petRow(box, i)
    local b = frame("Button", box, nil, 208, 46)
    b.at = i
    tex(b, "background", "icon", "selectedTexture", "iconBorder", "petTypeIcon", "newGlow", "isDead")
    text(b, "name")
    text(b, "subName")
    text(b, "new", "New")
    art(b, "Highlight")
    frame("Button", b, "dragButton", 38, 38)
    tex(b.dragButton, "ActiveTexture", "levelBG", "favorite")
    text(b.dragButton, "level")
    b:SetScript("OnClick", function()
        PetJournal.selected = b.at
        PetJournal_UpdatePetCard(PetJournalPetCard)
        PetJournal.ScrollBox:Rebuild()
    end)
    return b
end

local function ability(parent, key)
    local b = frame("CheckButton", parent, key, 44, 44)
    tex(b, "icon", "selected", "BlackCover")
    text(b, "LevelRequirement", "10")
    b.LevelRequirement:Hide()
    art(b, "Highlight", "Pushed", "Checked")
    return b
end

-- What the picked pet's card and a card of the team both have.
local function petPieces(info)
    tex(info, "icon", "isDead", "qualityBorder", "levelBG")
    info.isDead:Hide()
    for _, key in ipairs({ "name", "subName", "level" }) do text(info, key) end
    info.subName:Hide()
end

local function petBar(parent)
    local b = bar(parent, "xpBar", "rankText")
    return b
end

local function model(parent)
    local s = frame("Frame", parent, "modelScene", 100, 100)
    frame("Button", s, "cardButton", 100, 100)
end

local function fillPet(info, at)
    local p = C.PETS[at]
    info.name:SetText(p.name)
    info.level:SetText(tostring(p.level))
    info.icon:SetTexture(2000 + at)
end

local function pets(f)
    local r = CreateFrame("Frame", "PetJournal", f)
    r:SetAllPoints(f)
    r.selected = 1
    _G.PET_BATTLE_STAT_HEALTH, _G.PET_BATTLE_STAT_POWER, _G.PET_BATTLE_STAT_SPEED, _G.PET_BATTLE_STAT_QUALITY = "Health", "Power", "Speed", "Quality"
    _G.C_PetJournal = { GetPetStats = function(id) local p = C.PETS[id] return p.level * 60, p.level * 60, p.level * 11, p.level * 10, p.rarity end }
    list(r, #C.PETS, petRow, function(b) PetJournal_InitPetButton(b) end)
    search(r, "searchBox")
    dropdown(r, "FilterDropdown")
    for _, key in ipairs({ "PetCount", "LeftInset", "RightInset", "PetCardInset", "loadoutBorder", "MainHelpButton" }) do frame("Frame", r, key) end
    text(r.PetCount, "Count", "3")
    spell(r, "HealPetSpellFrame")
    spell(r, "SummonRandomPetSpellFrame")
    button(r, "FindBattleButton", "Find Battle")
    button(r, "SummonButton", "Summon")
    frame("Button", r, "AchievementStatus", 100, 20)
    text(r.AchievementStatus, "SumText", "120")

    local c = CreateFrame("Button", "PetJournalPetCard", r)
    c:SetSize(411, 171)
    c:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
    r.PetCard = c
    frame("Button", c, "PetInfo", 40, 40)
    petPieces(c.PetInfo)
    text(c.PetInfo, "new", "New")
    c.PetInfo.new:Hide()
    model(c)
    frame("Frame", c, "TypeInfo", 60, 20)
    tex(c.TypeInfo, "typeIcon")
    text(c.TypeInfo, "type", "Mechanical")
    text(c, "CannotBattleText", "")
    for key, words in pairs({ HealthFrame = "health", PowerFrame = "power", SpeedFrame = "speed", QualityFrame = "quality" }) do
        frame("Frame", c, key, 60, 20)
        text(c[key], words)
    end
    bar(c.HealthFrame, "healthBar")
    for i = 1, 6 do ability(c, "spell" .. i) end
    petBar(c)

    local team = frame("Frame", r, "Loadout", 411, 320)
    for i = 1, 3 do
        local p = frame("Button", team, "Pet" .. i, 405, 104)
        petPieces(p)
        frame("Button", p, "dragButton", 40, 40)
        frame("Button", p, "MenuRegion", 40, 40)
        frame("Button", p, "setButton", 40, 40)
        tex(p.setButton, "glow")
        model(p)
        frame("Frame", p, "healthFrame", 150, 20)
        bar(p.healthFrame, "healthBar")
        text(p.healthFrame, "healthValue", "900/1500")
        for n = 1, 3 do ability(p, "spell" .. n) end
        petBar(p)
        frame("Frame", p, "helpFrame", 400, 100)
        text(p.helpFrame, "text", "Earn this slot")
        p.helpFrame:Hide()
        frame("Frame", p, "emptyslot", 400, 100)
        text(p.emptyslot, "slot", "Battle Pet Slot")
        text(p.emptyslot, "draghere", "Drag a pet here")
        frame("Frame", p, "requirement", 200, 20)
        text(p.requirement, "str", "")
    end
    local s = frame("Frame", r, "SpellSelect", 100, 50)
    ability(s, "Spell1")
    ability(s, "Spell2")
    s:Hide()

    _G.PetJournal_InitPetButton = function(b)
        local p, d = C.PETS[b.at], b.dragButton
        b.speciesID, b.petID, b.owned, b.selected = 500 + b.at, b.at, true, r.selected == b.at
        b.name:SetText(p.name)
        b.icon:SetTexture(2000 + b.at)
        b.subName:Hide()
        b.new:Hide()
        b.isDead:Hide()
        b.iconBorder:Show()
        b.selectedTexture:SetShown(b.selected)
        d.level:SetText(tostring(p.level))
        d.favorite:Hide()
        d.ActiveTexture:SetShown(b.at == 1)
    end
    _G.PetJournal_UpdatePetCard = function(card)
        card.petID, card.speciesID = r.selected, 500 + r.selected
        fillPet(card.PetInfo, r.selected)
        card.PetInfo.sourceText = "|cffffd200Vendor:|r Donni Anthania|n|cffffd200Zone:|r Elwynn Forest"
        for i = 1, 6 do card["spell" .. i].LevelRequirement:SetShown(C.PETS[r.selected].level < i * 4) end
    end
    _G.PetJournal_UpdatePetLoadOut = function()
        for i = 1, 3 do
            local p = team["Pet" .. i]
            local locked = C.locked == i
            p.petID = not locked and i or nil
            fillPet(p, i)
            for _, key in ipairs({ "icon", "name", "level" }) do p[key]:SetShown(not locked) end
            p.healthFrame:SetShown(not locked)
            p.helpFrame:SetShown(locked)
            p.emptyslot:Hide()
        end
    end
    _G.PetJournal_ShowPetSelect = function() s:Show() end
    PetJournal_UpdatePetCard(c)
    PetJournal_UpdatePetLoadOut()
end

-- == Toy Box ==

C.TOYS, C.OWN = 11, 9                               -- how many the game has here, and the first of them you own

local function toys(f)
    local r = CreateFrame("Frame", "ToyBox", f)
    r:SetAllPoints(f)
    r.page = 1
    _G.C_ToyBox = { GetToyInfo = function(id) return id, "Toy " .. id, 3000 + id, false, false, 3 end }
    bar(r, "progressBar", "text")
    search(r, "searchBox")
    dropdown(r, "FilterDropdown")
    frame("Frame", r, "iconsFrame", 660, 500)
    paging(r)
    for i = 1, 18 do
        local b = frame("CheckButton", r.iconsFrame, "spellButton" .. i, 50, 50)
        tex(b, "iconTexture", "iconTextureUncollected", "slotFrameCollected", "slotFrameUncollected", "slotFrameUncollectedInnerGlow", "HighlightTexture")
        text(b, "name", "")
        text(b, "new", "New")
        art(b, "Pushed", "Checked")
        frame("Cooldown", b, "cooldown", 50, 50)
        frame("Frame", b, "cooldownWrapper", 50, 50)
        tex(b.cooldownWrapper, "slotFavorite")
        b.at = i
    end
    _G.ToySpellButton_UpdateButton = function(b)
        local id = (r.page - 1) * 18 + b.at
        b.itemID = id <= C.TOYS and id or -1
        b:SetShown(b.itemID ~= -1)
        if b.itemID == -1 then return end
        local has = id <= C.OWN
        b.iconTexture:SetTexture(3000 + id)
        b.iconTextureUncollected:SetTexture(3000 + id)
        b.iconTexture:SetShown(has)
        b.iconTextureUncollected:SetShown(not has)
        b.slotFrameCollected:SetShown(has)
        b.slotFrameUncollected:SetShown(not has)
        b.cooldownWrapper.slotFavorite:Hide()
        b.name:SetText("Toy " .. id)
    end
    for i = 1, 18 do ToySpellButton_UpdateButton(r.iconsFrame["spellButton" .. i]) end
end

-- == Appearances ==

C.SLOTS = { "HEADSLOT", "SHOULDERSLOT", "CHESTSLOT", "MAINHANDSLOT" }

-- Looks 1 to 10 are yours, the third is what you wear, the fourth is not for your class.
local function lookInfo(i)
    if i > 14 then return nil end
    return { visualID = 700 + i, isCollected = i <= 10, isUsable = i ~= 4 }
end

local function looks(f)
    local w = CreateFrame("Frame", "WardrobeCollectionFrame", f)
    w:SetAllPoints(f)
    for _, s in ipairs(C.SLOTS) do _G[s] = s:sub(1, 1) .. s:sub(2, -5):lower() end
    _G.WEAPON_ENCHANTMENT, _G.LEFTSHOULDERSLOT, _G.NEW = "Weapon Enchantment", "Left Shoulder", "New"
    _G.C_PaperDollInfo = setmetatable({ GetInventorySlotInfo = function() return 1, 4000 end }, { __index = _G.C_PaperDollInfo })
    _G.C_TransmogCollection = setmetatable({ GetSourceInfo = function() return { quality = 4 } end }, { __index = _G.C_TransmogCollection })
    _G.ScrollUtil = _G.ScrollUtil or {}
    ScrollUtil.AddInitializedFrameCallback = function(box, fn) box:Hear(fn) end
    button(w, "ItemsTab", "Items", 60)
    button(w, "SetsTab", "Sets", 60)
    bar(w, "progressBar", "text")
    search(w, "SearchBox")
    dropdown(w, "ClassDropdown")
    dropdown(w, "FilterButton")
    frame("Button", w, "InfoButton")

    local items = frame("Frame", w, "ItemsCollectionFrame", 660, 500)
    items.transmogLocation, items.slot = {}, 1
    frame("Frame", items, "SlotsFrame", 600, 40)
    dropdown(items, "WeaponDropdown"):Hide()
    paging(items)
    items.SlotsFrame.Buttons, items.Models = {}, {}
    for i, slot in ipairs(C.SLOTS) do
        local b = frame("Button", items.SlotsFrame, nil, 31, 31)
        b.slot, b.transmogLocation = slot, { IsIllusion = function() return false end }
        tex(b, "NormalTexture", "Highlight", "SelectedTexture")
        b:SetScript("OnClick", function() items:SetActiveCategory(i) end)
        items.SlotsFrame.Buttons[i] = b
    end
    for i = 1, 18 do
        local m = frame("DressUpModel", items, nil, 78, 104)
        m.SetDesaturated = function(self, on) self.gray = on end
        tex(m, "Background", "Border", "DisabledOverlay", "SlotInvalidTexture")
        m.SlotInvalidTexture:Hide()
        text(m, "NewString", "New")
        m.NewString:Hide()
        frame("Frame", m, "Favorite")
        tex(m.Favorite, "Icon")
        items.Models[i] = m
    end
    function items:GetActiveSlotInfo() return { selectedVisualID = 703 } end
    function items:UpdateSlotButtons() end
    function items:UpdateItems()
        for i, m in ipairs(self.Models) do
            m.visualInfo = lookInfo(i)
            m:SetShown(m.visualInfo ~= nil)
        end
    end
    function items:SetActiveCategory(i)
        self.slot = i
        for n, b in ipairs(self.SlotsFrame.Buttons) do b.SelectedTexture:SetShown(n == i) end
        self.WeaponDropdown:SetShown(C.SLOTS[i] == "MAINHANDSLOT")
        self:UpdateItems()
    end
    items:SetActiveCategory(1)

    local sets = frame("Frame", w, "SetsCollectionFrame", 660, 500)
    for _, key in ipairs({ "LeftInset", "RightInset", "Model", "DetailsFrame", "ListContainer" }) do frame("Frame", sets, key, 300, 400) end
    local D = sets.DetailsFrame
    for _, key in ipairs({ "Name", "LongName", "Label" }) do text(D, key) end
    frame("Frame", D, "LimitedSet")
    text(D.LimitedSet, "Text", "Limited")
    dropdown(D, "VariantSetsDropdown")
    local active = {}
    D.itemFramesPool = { EnumerateActive = function() return next, active end, IsActive = function(_, p) return active[p] == true end }
    for i = 1, 5 do
        local p = frame("Button", D, nil, 32, 32)
        tex(p, "Icon", "IconBorder", "New")
        p.New:Hide()
        p.at, p.collected, p.sourceID = i, i < 4, i
        active[p] = true
    end
    function sets:SetItemFrameQuality() end
    function sets:DisplaySet(at)
        self.selected = at
        D.Name:SetText("Set " .. at)
        for p in pairs(active) do
            p:ClearAllPoints()
            p:SetPoint("TOP", D, "TOP", (p.at - 3) * 37, -94)
            self:SetItemFrameQuality(p)
        end
    end
    list(sets.ListContainer, 3, function(box, i)
        local b = frame("Button", box, nil, 208, 46)
        b.at, b.setID = i, 900 + i
        tex(b, "Background", "SelectedTexture", "HighlightTexture", "ProgressBar", "New")
        text(b, "Name")
        text(b, "Label", "Raid Finder")
        frame("Frame", b, "IconFrame", 38, 38)
        tex(b.IconFrame, "Icon", "Favorite")
        function b:SetSelected(on) self.SelectedTexture:SetShown(on) end
        b:SetScript("OnClick", function()
            sets:DisplaySet(i)
            for _, o in ipairs(box.rows) do o:SetSelected(o.at == i) end
        end)
        return b
    end, function(b)
        b.Name:SetText("Set " .. b.at)
        b.IconFrame.Icon:SetDesaturation(b.at == 3 and 1 or 0)
        b.New:Hide()
        b.IconFrame.Favorite:Hide()
        b:SetSelected((sets.selected or 1) == b.at)
    end)
    sets:DisplaySet(1)
    sets:Hide()
    function w:SetTab(id)
        items:SetShown(id == 1)
        sets:SetShown(id == 2)
        self.SearchBox:ClearAllPoints()             -- the game lays the row again for each page
        self.SearchBox:SetPoint("TOPRIGHT", self, "TOPRIGHT", -107, -35)
    end
    function w:ClickTab(b) self:SetTab(b == self.SetsTab and 2 or 1) end
    for _, key in ipairs({ "ItemsTab", "SetsTab" }) do w[key]:SetScript("OnClick", function(b) w:ClickTab(b) end) end
end

-- == The window ==

local function build()
    _G.ScrollBoxConstants = _G.ScrollBoxConstants or { RetainScrollPosition = true }
    _G.C_XMLUtil = setmetatable({ GetTemplateInfo = function() return { height = 46 } end }, { __index = _G.C_XMLUtil })
    C.locked = nil
    stub.measure = stub.PixelMeasure()
    local f = CreateFrame("Frame", "CollectionsJournal", UIParent)
    f:SetSize(703, 606)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:Hide()
    frame("Frame", f, "NineSlice", 703, 606)
    tex(f, "Bg")
    frame("Frame", f, "TitleContainer", 600, 20)
    text(f.TitleContainer, "TitleText", "Collections")
    frame("Button", f, "CloseButton", 24, 24)
    art(f.CloseButton, "Normal", "Pushed", "Highlight", "Disabled")
    for _, t in ipairs({ { "MountsTab", "Mounts" }, { "PetsTab", "Pet Journal" }, { "ToysTab", "Toy Box" }, { "HeirloomsTab", "Heirlooms" },
        { "WardrobeTab", "Appearances" }, { "WarbandScenesTab", "Campsites" } }) do button(f, t[1], t[2], 80) end
    mounts(f)
    pets(f)
    toys(f)
    looks(f)
    _G.CollectionsJournal_UpdateSelectedTab = function() end
    for _, name in pairs(C.PAGES) do _G[name]:Hide() end
    stub.loadedAddOns.Blizzard_Collections = true
    return f
end

-- With Daylight UI's Skins on, which draw this window under PenUltimate UI's look.
function C.load()
    local DUI, ns = stub.LoadPlugin({ module = true, skins = true, game = "retail", before = function()
        stub.addonMeta.DaylightUI = { Version = require("pu_harness").PIN.version }
        build()
    end })
    stub.RunTimers()
    return DUI, ns
end

function C.Open(page)
    for key, name in pairs(C.PAGES) do _G[name]:SetShown(key == page) end
    CollectionsJournal:Show()
    CollectionsJournal_UpdateSelectedTab(CollectionsJournal)
    stub.RunTimers()
end

return C
