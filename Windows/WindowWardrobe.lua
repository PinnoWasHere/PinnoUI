-- The Appearances page of retail's collections window (WindowCollections.lua) as Study 078 draws it.
--
-- - Top row: Items and Sets as leaning chips, how many you have on a bar, the search, the class and the filter.
-- - Items: a leaning icon of what you wear in each slot, gray but for the picked one, which has a line in the class color, and that slot's name.
--   Under them a card for each look. The one you wear has a white line and a tag, one not collected is gray under dots, and one you can not use
--   has a red line.
-- - Sets has no drawing of its own. Its list is the Mounts page's (WindowJournals.lua), its picked set's name stands where a mount's does, and
--   each piece of the set has an icon with a rim in its quality's color. A new set or piece has a gold line.
--
-- The game keeps every word, picture, model and click.

local _, ns = ...
local Collections = ns.WindowCollections
if not Collections then return end

local Daylight, Style, Render, Passage, Media = ns.Daylight, ns.Style, ns.Render, ns.Passage, ns.Media
local Game, page, Journals, C = ns.GamePage, Collections.page, Collections.Journals, Style.COMIC
local U, hang, undo, place = Game.U, Game.Hang, page.undo, page.Place

-- In reference px (Study 078). top: a control's place and size. chips: the first one's left, their middle from the top, and the room beside a
-- word and between two. slots: the first icon's left, their middle, their size and a small one's, the room after each, and how far an icon
-- leans. looks: the first card's place, their size and room, and the star's middle. piece: a set's.
local AT = { wide = 920,
    top = { bar = { 180, 74, 220, 22 }, search = { 490, 72, 150, 26 }, class = { 662, 72, 110, 26 }, filter = { 794, 72, 102, 26 } },
    chips = { x = 26, mid = 85, pad = 12, gap = 6, high = 30 },
    slots = { x = 34, mid = 143, size = 38, small = 26, gap = 9, smallGap = 8, right = 24, title = 24, weapon = { 732, 130, 164, 26 } },
    looks = { x = 24, y = 191, wide = 398 / 3, high = 150, gap = 14, star = 30, starAt = 14,
        tag = { x = -6, y = 20, size = 15 } },
    sets = { top = 107, name = 360, label = 159, pieces = 188, size = 44, step = 54, rim = 3, variant = { 772, 126, 124, 26 }, limited = 172, progress = 5 } }

local made = {}                                     -- PenUltimate UI's pieces, by the frame they are on

local Looks = {}
Collections.Add("WardrobeCollectionFrame", Looks)

-- PenUltimate UI's pieces on region r. Read only.
function Looks.Of(r) return made[r] end
Collections.Looks = Looks

local function show(list, on) for _, t in ipairs(list) do t:SetShown(on) end end

-- == The top row ==

local function layChips(w)
    local A, x = AT.chips, AT.chips.x
    for _, b in ipairs({ w.ItemsTab, w.SetsTab }) do
        local wide = ns.GamePage.WordWide(b:GetText(), CollectionsJournal) + 2 * A.pad * U
        b:ClearAllPoints()
        b:SetPoint("LEFT", CollectionsJournal, "TOPLEFT", x * U, -A.mid * U)
        b:SetSize(wide, A.high * U)
        x = x + wide / U + A.gap
    end
end

-- The dark plate a chip stands on while it is not picked. WindowControls.lua lays the picked one's over it.
local function paintChip(b)
    local o, v = made[b], ns.Windows.Values()
    if not (Looks.on and v) then return end
    local px = ns.Geometry.Px(b, 1)
    local w, h = b:GetWidth() / px, b:GetHeight() / px
    Render.CellPaint(o, w, h, h * C.button.lean, "plate", { color = v.button.color, alpha = 1 }, { color = C.ink, alpha = 1, size = C.button.line })
end

-- The game lays the row again for the page it opens.
local function layTop(w)
    layChips(w)
    for key, at in pairs({ SearchBox = AT.top.search, ClassDropdown = AT.top.class, FilterButton = AT.top.filter }) do
        hang(w[key], CollectionsJournal, unpack(at))
    end
    paintChip(w.ItemsTab)
    paintChip(w.SetsTab)
end

local function top(f, w)
    for _, b in ipairs({ w.ItemsTab, w.SetsTab }) do
        place(b, nil, nil, "LEFT", f, "TOPLEFT", 0, 0)
        if not made[b] then
            made[b] = Render.Cell(b, "BACKGROUND", -2)
            made[b].box:SetAllPoints(b)
        end
        undo[#undo + 1] = function() Render.CellAway(made[b]) end
    end
    local bar = w.progressBar
    page.Clear(bar, { [bar:GetStatusBarTexture()] = true })
    page.Put(f, bar, AT.top.bar)
    page.Bar(bar, bar.text)
    page.Search(f, w.SearchBox, AT.top.search)
    page.Dropdown(f, w.ClassDropdown, AT.top.class)
    page.Dropdown(f, w.FilterButton, AT.top.filter)
    w.InfoButton:Hide()                             -- Daylight UI hangs it over the title's tag
    undo[#undo + 1] = function() w.InfoButton:Show() end
    layTop(w)
end

-- == The slots ==

local function slotName(b)
    if b.transmogLocation:IsIllusion() then return WEAPON_ENCHANTMENT end
    if b.isSmallButton then return LEFTSHOULDERSLOT end
    return rawget(_G, b.slot)
end

local function lightSlot(b)
    local o, v = made[b], ns.Windows.Values()
    if not (Looks.on and v) then return end
    Game.PickIcon(o, b:GetWidth() / ns.Geometry.Px(b, 1))
end

local function makeSlot(b)
    local o = { cell = Render.Cell(b, "BACKGROUND", 1), icon = Render.Icon(b), pick = {} }
    o.cell.box:SetAllPoints(b)
    made[b] = o
    local function hot(is) return function() if Looks.on then Passage.Light(o, is, function() lightSlot(b) end) end end end
    b:HookScript("OnEnter", hot(true))
    b:HookScript("OnLeave", hot(false))
end

local function paintSlots(items)
    local title = made[items].title
    for _, b in ipairs(items.SlotsFrame.Buttons) do
        local o, picked = made[b], b.SelectedTexture:IsShown()
        local id, empty = C_PaperDollInfo.GetInventorySlotInfo(b.slot)
        Render.SetIcon(o.icon, b.transmogLocation:IsIllusion() and Media.ENCHANT or GetInventoryItemTexture("player", id) or empty)
        Passage.Light(o.pick, picked, function() lightSlot(b) end)
        lightSlot(b)
        if picked then title:SetText(slotName(b)) end
    end
    title:SetShown(not items.WeaponDropdown:IsShown())
end

-- The game hangs one slot on another, and some of them again each time you change your shoulders.
local function laySlots(f, items)
    local S = AT.slots
    local x = S.x
    for _, b in ipairs(items.SlotsFrame.Buttons) do
        if b:IsShown() then
            local size = b.isSmallButton and S.small or S.size
            b:ClearAllPoints()
            b:SetPoint("LEFT", f, "TOPLEFT", x * U, -S.mid * U)
            b:SetSize(size * U, size * U)
            x = x + size + (b.isSmallButton and S.smallGap or S.gap)
        end
    end
end

local function slots(f, items)
    local S, o = AT.slots, made[items]
    if not o then
        o = { title = Render.Text(items) }
        o.title:SetPoint("RIGHT", f, "TOPRIGHT", -S.right * U, -S.mid * U)
        made[items] = o
    end
    Render.Face(o.title, Media.FontFile(Style.TYPE.title.font), S.title * U)
    undo[#undo + 1] = function() o.title:Hide() end
    for _, b in ipairs(items.SlotsFrame.Buttons) do
        if not made[b] then makeSlot(b) end
        for _, t in ipairs({ b.NormalTexture, b.Highlight, b.SelectedTexture }) do page.Fade(t) end
        place(b, nil, nil, "LEFT", f, "TOPLEFT", 0, 0)
        undo[#undo + 1] = function()
            local m = made[b]
            Render.LeanIconAway(m.cell, m.icon)
            m.icon:Hide()
            Passage.Forget(m)
            Passage.Forget(m.pick)
        end
    end
    laySlots(f, items)
    page.Dropdown(f, items.WeaponDropdown, S.weapon)
end

-- == A look's card ==

local function lightLook(m)
    local o, v = made[m], ns.Windows.Values()
    if not (Looks.on and v and o.state) then return end
    o.Light(o.state.worn and C.white or o.state.barred and Style.HARM or nil)
end

local function tag(m, words, color)
    local o = made[m]
    o.word:SetShown(words ~= nil)
    if words then o.word:SetText(words) end
    o.tag.Paint(color)
end

-- Card m as the game has just filled it. worn: the look of what you wear in this slot.
local function paintLook(m, worn)
    local o, v, info = made[m], ns.Windows.Values(), m.visualInfo
    if not (Looks.on and v and info) then return end
    local has = info.isCollected
    o.state = { worn = info.visualID == worn, barred = has and not info.isUsable }
    o.Paint(has)
    m:SetDesaturated(not has or m.SlotInvalidTexture:IsShown())
    if o.state.worn then tag(m, "Worn", v.tab.color) else tag(m, m.NewString:IsShown() and NEW or nil, C.gold) end
    lightLook(m)
end

local function makeLook(m)
    local L = AT.looks
    local o = Game.Tile(m, L.wide, L.high)
    o.word = Render.Text(m)
    o.word:SetDrawLayer("OVERLAY", 7)
    o.tag = Game.Tag(m, o.word, L.tag.size, 2)
    o.tag.box:SetPoint("TOPLEFT", m, "BOTTOMLEFT", L.tag.x * U, L.tag.y * U)
    made[m] = o
    local function hot(is)
        return function()
            if not (Looks.on and m.visualInfo) then return end
            if is and not o.state.worn then tag(m, nil) end         -- the game takes a look's New away as you point at it
            Passage.Light(o, is, function() lightLook(m) end)
        end
    end
    m:HookScript("OnEnter", hot(true))
    m:HookScript("OnLeave", hot(false))
    m:HookScript("OnHide", function() Passage.Forget(o) end)
end

local function look(f, m, i)
    local L, col, row = AT.looks, (i - 1) % 6, math.floor((i - 1) / 6)
    if not made[m] then makeLook(m) end
    local o = made[m]
    page.Clear(m, { [m.DisabledOverlay] = true, [m.SlotInvalidTexture] = true })
    page.Fade(m.NewString)
    o.tag.Dress(page)
    o.On(page)
    undo[#undo + 1] = function()
        o.word:Hide()
        o.state = nil
        m:SetDesaturated(m.SlotInvalidTexture:IsShown())
    end
    place(m, L.wide, L.high, "TOPLEFT", f, "TOPLEFT", (L.x + col * (L.wide + L.gap)) * U, -(L.y + row * (L.high + L.gap)) * U)
    page.Points(m.DisabledOverlay, { "TOPLEFT", m, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", m, "BOTTOMRIGHT", 0, 0 })
    place(m.Favorite.Icon, L.star, L.star, "CENTER", m, "TOPLEFT", L.starAt * U, -L.starAt * U)
end

local function paintItems(items)
    if not (Looks.on and items.transmogLocation) then return end
    paintSlots(items)
    local worn = items:GetActiveSlotInfo().selectedVisualID
    for _, m in ipairs(items.Models) do paintLook(m, worn) end
end

-- == Sets ==

local function setRow(b)
    if not Looks.on then return end
    local icon, first = b.IconFrame.Icon, not made[b]
    Journals.Dress(b, { b.Background, b.SelectedTexture, b.HighlightTexture, b.Label, b.New })
    if first then
        made[b] = true
        hooksecurefunc(b, "SetSelected", setRow)
    end
    local v, S = ns.Windows.Values(), AT.sets
    if not v then return end
    b.ProgressBar:ClearAllPoints()
    b.ProgressBar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", Journals.AT.row.text * U, S.progress * U)
    b.ProgressBar:SetTexture(Media.WHITE)
    Render.Paint(b.ProgressBar, v.tab.color, 1)
    icon:SetAlpha(1)
    Journals.Row(b, icon:GetDesaturation() == 0, nil, b.Label:GetText(), b.SelectedTexture:IsShown(), b.setID)
    Render.Paint(Journals.Of(b).well, b.New:IsShown() and C.gold or C.ink, 1)
end

local pieces = {}                                   -- every one PenUltimate UI has drawn on

-- The line round piece p: gold while it is new. The game takes that away as you point at it, and it fades.
local function lightPiece(p)
    local o = made[p]
    if Looks.on then Render.Paint(o.well, Style.Toward(C.ink, C.gold, Passage.Lit(o)), 1) end
end

-- The frame the Skins hang on a piece, seen or not.
local function skinFrame(p, a)
    for _, c in ipairs({ p:GetChildren() }) do if c ~= p.Favorite then c:SetAlpha(a) end end
end

Daylight.Controls.GameItems(function(p) if Looks.on and pieces[p] then skinFrame(p, 0) end end)

-- Piece p of the picked set, as the game has just filled it.
local function paintPiece(_, p)
    if not Looks.on then return end
    local o, S = made[p], AT.sets
    if not o then
        o = { well = Render.Solid(p, "BACKGROUND", 1), rim = Render.Solid(p, "BACKGROUND", 2) }
        o.well:SetAllPoints(p)
        hang(o.rim, p, S.rim, S.rim, S.size - 2 * S.rim, S.size - 2 * S.rim)
        made[p], pieces[p] = o, true
        p:HookScript("OnEnter", function() Passage.Light(o, false, function() lightPiece(p) end) end)
    end
    show({ o.well, o.rim }, true)
    p.IconBorder:SetAlpha(0)
    skinFrame(p, 0)
    p.Icon:SetTexCoord(unpack(Render.ICON_CROP))
    local info = p.collected and C_TransmogCollection.GetSourceInfo(p.sourceID)
    p.New:SetTexture(Media.COMIC.clear)            -- its opacity is moving
    Passage.Light(o, p.New:IsShown(), function() lightPiece(p) end, true)
    lightPiece(p)
    Render.Paint(o.rim, info and Style.QUALITY[info.quality] or C.ink, 1)
end

-- The picked set's pieces in a row from the left. The game lays them round the middle, in the order they are worn.
local function layPieces(sets)
    if not Looks.on then return end
    local S, D, row = AT.sets, sets.DetailsFrame, {}
    for p in D.itemFramesPool:EnumerateActive() do
        local point, _, _, x = p:GetPoint(1)
        if point == "TOP" then made[p].x = x end
        row[#row + 1] = p
    end
    table.sort(row, function(a, b) return made[a].x < made[b].x end)
    local inner = S.size - 4 * S.rim + 2
    for i, p in ipairs(row) do
        hang(p, CollectionsJournal, Journals.AT.info.x + (i - 1) * S.step, S.pieces, S.size, S.size)
        p.Icon:SetSize(inner * U, inner * U)
    end
end

local function piecesBack(D)
    for p in pairs(pieces) do
        local o = made[p]
        show({ o.well, o.rim }, false)
        Passage.Forget(o)
        skinFrame(p, 1)
        p.New:SetAtlas("GarrMission-AbilityHighlight")
        p.IconBorder:SetAlpha(p.collected and 1 or 0.3)
        Render.WholeIcon(p.Icon)
        p.Icon:SetSize(28, 28)
        p:SetSize(32, 32)
        if o.x and D.itemFramesPool:IsActive(p) then
            p:ClearAllPoints()
            p:SetPoint("TOP", D, "TOP", o.x, -94)
        end
    end
end

local function details(f, sets)
    local S, I, D = AT.sets, Journals.AT.info, sets.DetailsFrame
    local foot = (Collections.AT.foot + Collections.AT.rule) * U
    for _, r in ipairs({ sets.LeftInset, sets.RightInset }) do page.Fade(r) end
    for _, r in ipairs({ D, sets.Model }) do
        page.Points(r, { "TOPLEFT", f, "TOPLEFT", (Journals.AT.left + Journals.AT.line) * U, -(S.top + 3) * U }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", -5 * U, foot })
    end
    page.Clear(D)
    for key, size in pairs({ Name = 28, LongName = 19 }) do
        page.Face(D[key], Media.FontFile(Style.TYPE.title.font), size, "LEFT")
        place(D[key], nil, nil, "LEFT", f, "TOPLEFT", I.x * U, -(S.top + 32) * U)
        D[key]:SetWidth(S.name * U)
    end
    page.Face(D.Label, Media.WindowFile("body"), 16, "LEFT")
    place(D.Label, nil, nil, "TOPLEFT", f, "TOPLEFT", I.x * U, -S.label * U)
    D.Label:SetWidth(S.name * U)
    page.Face(D.LimitedSet.Text, Media.WindowFile("body"), 15)
    page.Points(D.LimitedSet, { "TOPRIGHT", f, "TOPRIGHT", -AT.slots.right * U, -(S.limited - 10) * U })
    page.Dropdown(f, D.VariantSetsDropdown, S.variant)
    undo[#undo + 1] = function() piecesBack(D) end
end

local function setsPage(f, sets)
    local box, bar = sets.ListContainer.ScrollBox, sets.ListContainer.ScrollBar
    local o = made[sets]
    if not o then
        o = { line = Render.Solid(sets, "BACKGROUND", -4) }
        hang(o.line, f, 5, AT.sets.top, AT.wide - 10, 3)
        made[sets] = o
    end
    o.line:Show()
    undo[#undo + 1] = function() o.line:Hide() end
    details(f, sets)
    return Journals.List(f, sets, box, bar, AT.sets.top + 3)
end

-- == On and off ==

function Looks.whole(w)
    local items, sets = w.ItemsCollectionFrame, w.SetsCollectionFrame
    if not (w.ItemsTab and w.SetsTab and w.SearchBox and w.progressBar and w.FilterButton and w.ClassDropdown and w.InfoButton and items and sets) then return false end
    local D, list = sets.DetailsFrame, sets.ListContainer
    return items.PagingFrame and items.WeaponDropdown and items.SlotsFrame and items.SlotsFrame.Buttons and items.Models and #items.Models == 18
        and items.GetActiveSlotInfo and D and D.itemFramesPool and D.VariantSetsDropdown and D.LimitedSet and sets.Model and sets.LeftInset and sets.RightInset
        and list and list.ScrollBar and list.ScrollBox and list.ScrollBox:GetView() and true or false
end

local followed = false

local function follow(f, w)
    local items, sets = w.ItemsCollectionFrame, w.SetsCollectionFrame
    followed = true
    local function again() if Looks.on then layTop(w) end end
    hooksecurefunc(w, "SetTab", again)
    hooksecurefunc(w, "ClickTab", again)
    hooksecurefunc(items, "UpdateItems", paintItems)
    hooksecurefunc(items, "SetActiveCategory", paintItems)
    hooksecurefunc(items, "UpdateSlotButtons", function() if Looks.on then laySlots(f, items) end end)
    hooksecurefunc(sets, "SetItemFrameQuality", paintPiece)
    hooksecurefunc(sets, "DisplaySet", layPieces)
    ScrollUtil.AddInitializedFrameCallback(sets.ListContainer.ScrollBox, function(_, b) setRow(b) end, Looks, false)
end

function Looks.dress(f, w)
    local items, sets = w.ItemsCollectionFrame, w.SetsCollectionFrame
    top(f, w)
    page.Points(items, { "TOPLEFT", f, "TOPLEFT", 0, -(Collections.AT.head + Collections.AT.rule) * U }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0 })
    page.Clear(items)
    if items.NineSlice then page.Fade(items.NineSlice) end
    slots(f, items)
    for i, m in ipairs(items.Models) do look(f, m, i) end
    Collections.Paging(f, items.PagingFrame)
    local relay = setsPage(f, sets)
    if not followed then follow(f, w) end
    for p in sets.DetailsFrame.itemFramesPool:EnumerateActive() do paintPiece(sets, p) end
    layPieces(sets)
    relay()
end

function Looks.paint(v)
    local w = WardrobeCollectionFrame
    local items, sets = w.ItemsCollectionFrame, w.SetsCollectionFrame
    local D = sets.DetailsFrame
    page.PaintBar(w.progressBar, v)
    paintChip(w.ItemsTab)
    paintChip(w.SetsTab)
    Collections.PaintPaging(items.PagingFrame, v)
    Render.TextColor(made[items].title, v.controlText.color, 1)
    paintItems(items)
    Render.Paint(made[sets].line, C.ink, 1)
    Journals.PaintList(sets, v)
    for _, fs in ipairs({ D.Name, D.LongName }) do Render.TextColor(fs, v.controlText.color, 1) end
    Render.TextColor(D.Label, Style.TRACKER.quiet, 1)
    sets.ListContainer.ScrollBox:ForEachFrame(setRow)
end
