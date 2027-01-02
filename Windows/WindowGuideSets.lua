-- The Item Sets page of retail's adventure guide, as Study 078 draws it: a card for each set with its name, its item level and its pieces, and the
-- class and spec in a dropdown over them. The expansion, the search and Shadowlands' choice of view, which the drawing leaves out, stand in the
-- same row. The runeforged powers of Shadowlands keep the game's layout.
--
-- The game keeps every word, picture, number and click.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Passage, Media = ns.Style, ns.Render, ns.Passage, ns.Media
local Game, Guide, C = ns.GamePage, ns.WindowGuide, Style.COMIC
local U, hang, page = Game.U, Game.Hang, Guide.page
local undo, place = page.undo, page.Place

local Sets = {}
Guide.Sets = Sets
Guide.Add(Sets)

-- In reference px (Study 078). view: the dropdown for the choice of view. list: its place and the room past a card's edges. row: a card's
-- height and the distance to the next, its words' start, their middles and sizes. item: a piece's side, the distance from one to the next, how
-- far the last is from the card's right end, and how far its rim and its picture stand in.
local AT = { class = { 792, 72, 220, 26 }, view = { 489, 72, 210, 26 }, list = { x = 27, y = 121, right = 979, over = 5, foot = 5 }, scroll = { x = 1014, y = 115, wide = 9, foot = 14 },
    row = { high = 62, gap = 12, wide = 952, x = 19, name = { 21, 20 }, level = { 45, 15 } }, item = { side = 44, step = 52, right = 23, rim = 3, icon = 5 } }

local EPIC = 4

local made = {}                                     -- PenUltimate UI's pieces, by the frame they are on
local followed = false

local function panel() return rawget(_G, "EncounterJournal").LootJournalItems end

function Sets.Of(r) return made[r] end

-- == A piece ==

local function piece(b, row)
    local I = AT.item
    local o = made[b]
    if not o then
        o = { well = Render.Solid(b, "BACKGROUND", -2), rim = Render.Solid(b, "BACKGROUND", -1) }
        o.well:SetAllPoints(b)
        hang(o.rim, b, I.rim, I.rim, I.side - 2 * I.rim, I.side - 2 * I.rim)
        made[b] = o
        for name, is in pairs({ OnEnter = true, OnLeave = false }) do
            b:HookScript(name, function() if o.on then Passage.Light(made[row], is, made[row].Paint) end end)
        end
    end
    if not o.on then
        o.on = true
        for _, t in ipairs({ o.well, o.rim }) do t:Show() end
        undo[#undo + 1] = function()
            o.on = false
            for _, t in ipairs({ o.well, o.rim }) do t:Hide() end
        end
        place(b, I.side, I.side, "RIGHT", row, "RIGHT", 0, 0)
        place(b.Icon, I.side - 2 * I.icon, I.side - 2 * I.icon, "CENTER", b, "CENTER", 0, 0)
        local crop = { b.Icon:GetTexCoord() }
        b.Icon:SetTexCoord(unpack(Render.ICON_CROP))
        undo[#undo + 1] = function() b.Icon:SetTexCoord(unpack(crop)) end
        page.Fade(b.Border)
    end
    b.Border:SetAlpha(0)                            -- the game colors it as it learns what the piece is
    Render.Paint(o.well, C.ink, 1)
    Render.Paint(o.rim, Style.QUALITY[C_Item.GetItemQualityByID(b.itemID) or EPIC] or Style.QUALITY[EPIC], 1)
end

-- == A set ==

local function makeRow(b)
    local R, o = AT.row, Game.Card(b)
    o.front = CreateFrame("Frame", nil, b)              -- Daylight UI gives a button's texts its own font
    o.front:SetAllPoints(b)
    for _, key in ipairs({ "name", "level" }) do
        o[key] = Render.Text(o.front)
        o[key]:SetPoint("LEFT", b, "TOPLEFT", R.x * U, -R[key][1] * U)
        o[key]:SetJustifyH("LEFT")
        o[key]:SetWordWrap(false)
    end
    made[b] = o
    return o
end

-- Card b as the game has just filled it.
local function row(b)
    if not Sets.on then return end
    local o, v, R, I = made[b] or makeRow(b), ns.Windows.Values(), AT.row, AT.item
    if not v then return end
    if not o.on then
        o.On(page)
        o.front:Show()
        undo[#undo + 1] = function() o.front:Hide() end
        for _, key in ipairs({ "Background", "SetName", "ItemLevel" }) do page.Fade(b[key]) end
    end
    b.SetName:SetAlpha(0)                           -- the game colors it by the last piece
    local n = 0
    for _, k in ipairs(b.ItemButtons) do if k:IsShown() then n = n + 1 end end
    for i = 1, n do
        local k = b.ItemButtons[i]
        piece(k, b)
        k:ClearAllPoints()
        k:SetPoint("RIGHT", b, "RIGHT", -(I.right + (n - i) * I.step) * U, 0)
    end
    Render.Face(o.name, Media.FontFile(Style.TYPE.title.font), R.name[2] * U)
    Render.Face(o.level, Media.WindowFile("body"), R.level[2] * U)
    for key, of in pairs({ name = b.SetName, level = b.ItemLevel }) do
        o[key]:SetWidth(math.max(R.wide - R.x - I.right - n * I.step - 8, 60) * U)
        o[key]:SetText(of:GetText())
    end
    page.Letters(o.name, v.controlText.color)
    page.Letters(o.level, Style.TRACKER.quiet)
    o.Paint()
end

-- == The page ==

function Sets.whole(f)
    local p = f.LootJournalItems
    local s = p and p.ItemSetsFrame
    return s and s.ScrollBox and s.ScrollBox:GetView() and s.ScrollBar and s.ClassDropdown and s.ConfigureItemButton and f.LootJournalViewDropdown and true or false
end

-- The game hangs the choice of view on the page it opens.
local function seat()
    local f = rawget(_G, "EncounterJournal")
    if not (Sets.on and panel():IsShown()) then return end
    f.LootJournalViewDropdown:ClearAllPoints()
    f.LootJournalViewDropdown:SetPoint("TOPLEFT", f, "TOPLEFT", AT.view[1] * U, -AT.view[2] * U)
end

function Sets.dress(f)
    local p, L, S = f.LootJournalItems, AT.list, AT.scroll
    local s = p.ItemSetsFrame
    for _, r in ipairs({ p, s }) do page.Clear(r) end
    page.Dropdown(f, s.ClassDropdown, AT.class)
    page.Dropdown(f, f.LootJournalViewDropdown, AT.view)
    page.Points(s.ScrollBox, { "TOPLEFT", f, "TOPLEFT", (L.x - L.over) * U, -(L.y - L.over) * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (L.right + L.over) * U, L.foot * U })
    page.ScrollBar(s.ScrollBar, { "TOPLEFT", f, "TOPLEFT", S.x * U, -S.y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (S.x + S.wide) * U, S.foot * U })
    if not followed then
        followed = true
        ScrollUtil.AddInitializedFrameCallback(s.ScrollBox, function(_, b) row(b) end, Sets)
        hooksecurefunc(s, "ConfigureItemButton", function(_, k) if Sets.on then row(k:GetParent()) end end)
        hooksecurefunc("EncounterJournal_CheckAndDisplayLootJournalViewDropdown", seat)
        p:HookScript("OnShow", seat)
    end
    page.List(s.ScrollBox, AT.row.high * U, { L.over, L.over, L.over, L.over, AT.row.gap })()
end

function Sets.paint()
    local s = panel().ItemSetsFrame
    page.PaintScroll(s.ScrollBar)
    s.ScrollBox:ForEachFrame(row)
end
