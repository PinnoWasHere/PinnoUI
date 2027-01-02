-- The Catalog page of retail's housing dashboard, as Study 078 draws it: the kinds of decor down the left side, a tile for each piece with how
-- many the player has in store, and the picked one large on dots at the right with its name and what the game says of it in a box.
--
-- The game searches, sorts and fills, turns the model and keeps every click and tooltip. PenUltimate UI says "You have", "Budget cost", "From" and a
-- piece's size.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local Game, Housing, C = ns.GamePage, ns.WindowHousing, Style.COMIC
local U, hang, page = Game.U, Game.Hang, Housing.page
local undo, place = page.undo, page.Place

local Catalog = {}
Housing.Catalog = Catalog
Housing.Add(Catalog)

-- In reference px from the window's top left (Study 078). side: the kinds' strip and the line after it. kind: the first one's place, their size
-- and the most from one to the next, and the way back. head: the open kind's name with how many there are, and the line under them. grid: the
-- first tile's place, the room around the tiles for their lines, and in a tile its picture's size, its model's, how far both stand up from
-- the middle, its dots and its number. stage: the picked piece's ground, how far its color goes to ink, and the game's buttons on it. name:
-- its tag, with the most it is wide. info: the box, its rows' height and their words' size.
local AT = { top = 55, foot = 738, side = { 5, 79, 4 },
    kind = { x = 22, y = 75, size = 44, step = 72, foot = 14, back = { 60, 28, 15 }, crop = { left = 0.1, right = 0.9, top = 0.1, bottom = 0.9 } },
    search = { 111, 72, 368, 26 }, filter = { 502, 72, 124, 26 }, head = { x = 108, y = 129, wide = 518, size = 18, count = 15, rule = { 13, 3 } },
    grid = { x = 108, y = 155, over = 8, gap = 14, side = 490 / 3, foot = 731, icon = 72, edge = 4, model = 140, up = 4, dots = 110, tag = { 5, 15 } },
    scroll = { x = 642, wide = 8, foot = 12 },
    stage = { x = 660, wide = 378, high = 400, line = 4, shade = 0.45, inset = 10, turn = 30, arrows = 32, turns = { 36, 28, 20 } },
    name = { x = 676, y = 433, size = 23, wide = 330 }, about = { 684, 490, 16, 330 },
    info = { x = 681, y = 517, wide = 330, head = 32, rule = 3, edge = 3, title = { 14, 16, 19 }, row = 29.4, foot = 721, size = 16, gap = 12 } }

local SIZES = { Tiny = "tiny", Small = "small", Medium = "medium", Large = "large", Huge = "huge" }

local made = {}                                     -- PenUltimate UI's pieces, by the frame they are on
local pane                                          -- PenUltimate UI's own on the page
local followed = false

local function content() return rawget(_G, "HousingDashboardFrame").CatalogContent end
local function title() return Media.FontFile(Style.TYPE.title.font) end
local function strong() return Media.WindowFile("strong") end
local function body() return Media.WindowFile("body") end

-- PenUltimate UI's pieces on region r. Read only.
function Catalog.Of(r) return made[r] end
function Catalog.Pane() return pane end
Catalog.AT = AT

-- == The kinds ==

local function lightKind(b)
    local o = made[b]
    if not (o.on and ns.Windows.Values()) then return end
    local names = b.atlasNames
    local atlas = names and (names._active or names._inactive)
    if not atlas then Render.SetIcon(o.icon, b.Icon:GetTexture()) end
    Game.PickIcon(o, o.cell.box:GetWidth() / Geometry.Px(b, 1), atlas, AT.kind.crop)
    o.icon:Show()
end

local function dressKind(b)
    local o = made[b]
    if not o then
        o = { cell = Render.Cell(b, "BACKGROUND", 1), icon = Render.Icon(b), pick = {} }
        o.cell.box:SetAllPoints(b)
        made[b] = o
        for name, is in pairs({ OnEnter = true, OnLeave = false }) do
            b:HookScript(name, function() if o.on then Passage.Light(o, is, function() lightKind(b) end) end end)
        end
    end
    if o.on then return o end
    local w, h = b:GetSize()
    o.on = true
    undo[#undo + 1] = function()
        o.on, o.shown = false, nil
        b:SetSize(w, h)
        Render.LeanIconAway(o.cell, o.icon)
        o.icon:Hide()
        Passage.Forget(o)
        Passage.Forget(o.pick)
    end
    for _, t in ipairs({ b.Icon, b.HoverIcon, b.ExpandedArrow }) do page.Fade(t) end
    if b.SelectedBackground then page.Fade(b.SelectedBackground) end
    return o
end

-- The way back to every kind, a plate with the game's word.
local function layBack(b, f, y)
    local B, o = AT.kind.back, Housing.Of(b)
    if not (o and o.f:IsShown()) then
        for _, r in ipairs({ b.Icon, b.HoverIcon, b.Text }) do page.Fade(r) end
        o = Housing.Plate(b, B[1], B[2])
    end
    o.Say(b.Text:GetText(), B[3])
    o.paint(nil, Passage.Lit(o))
    hang(b, f, AT.side[1] + (AT.side[2] - B[1]) / 2, y + (AT.kind.size - B[2]) / 2, B[1], B[2])
end

-- The game's column of kinds, or of the open one's own under the way back. A long one stands closer.
local function kinds()
    if not (Catalog.on and ns.Windows.Values()) then return end
    local list, K, f = content().Categories, AT.kind, rawget(_G, "HousingDashboardFrame")
    local row = {}
    for _, b in ipairs({ list:GetChildren() }) do if b:IsShown() and b.layoutIndex then row[#row + 1] = b end end
    table.sort(row, function(a, b) return a.layoutIndex < b.layoutIndex end)
    local step = math.min(K.step, (AT.foot - K.foot - K.y) / math.max(#row, 1))
    local size = math.min(K.size, step - 8)
    for i, b in ipairs(row) do
        local y = K.y + (i - 1) * step
        if b == list.BackButton then
            layBack(b, f, y)
        else
            local o = dressKind(b)
            local key = b.atlasKey or b.ID or b
            hang(b, f, K.x, y, size, size)
            Passage.Light(o.pick, b:IsActive() == true, function() lightKind(b) end, o.shown ~= key)
            o.shown = key
            lightKind(b)
        end
    end
end

-- == A piece's tile ==

local function picked(info)
    local at = content().PreviewFrame.catalogEntryInfo
    return at ~= nil and at.recordID == info.recordID and at.entryType == info.entryType
end

local function lightTile(b)
    local o, v = made[b], ns.Windows.Values()
    if not (o.on and v) then return end
    local on = Passage.Lit(o.pick)
    o.Light(C.white, on)
    Render.Paint(o.corner, v.tab.color, 0.6 * on)
end

local function makeTile(b)
    local G = AT.grid
    local over = CreateFrame("Frame", nil, b)           -- a model has a frame of its own
    over:SetAllPoints(b)
    over:SetFrameLevel(b.ModelScene:GetFrameLevel() + 2)
    over:EnableMouse(false)
    local o = Game.Tile(b, G.side, G.side, over)
    o.pick, o.word = {}, Render.Text(over)
    o.corner, o.well = Render.Solid(b, "BACKGROUND", 4), Render.Solid(b, "BACKGROUND", 5)
    o.corner:SetTexture(Media.COMIC.corner)
    o.corner:SetSize(G.dots * U, G.dots * U)
    o.corner:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
    o.well:SetPoint("TOPLEFT", b.Icon, "TOPLEFT", -G.edge * U, G.edge * U)
    o.well:SetPoint("BOTTOMRIGHT", b.Icon, "BOTTOMRIGHT", G.edge * U, -G.edge * U)
    o.word:SetDrawLayer("OVERLAY", 7)
    o.tag = Game.Tag(over, o.word, G.tag[2], 2)
    o.tag.box:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", G.tag[1] * U, 0)
    made[b] = o
    for name, is in pairs({ OnEnter = true, OnLeave = false }) do
        b:HookScript(name, function() if o.on then Passage.Light(o, is, function() lightTile(b) end) end end)
    end
    hooksecurefunc(b, "UpdateVisuals", function() Catalog.Tile(b) end)
    return o
end

local function dressTile(b, o)
    local G = AT.grid
    local w, h = b:GetSize()
    o.on = true
    undo[#undo + 1] = function()
        o.on, o.key = false, nil
        for _, r in ipairs({ o.over, o.corner, o.well }) do r:Hide() end
        Passage.Forget(o.pick)
        b:SetSize(w, h)
        Render.WholeIcon(b.Icon)
        b:UpdateVisuals()
    end
    o.On(page)
    o.over:Show()
    o.corner:Show()
    for _, t in ipairs({ b.Background, b.HoverBackground, b.InfoText }) do page.Fade(t) end
    place(b.Icon, G.icon - 2 * G.edge, G.icon - 2 * G.edge, "CENTER", b, "CENTER", 0, G.up * U)
    place(b.ModelScene, G.model, G.model, "CENTER", b, "CENTER", 0, G.up * U)
    o.tag.Dress(page)
end

-- Tile b as the game has just filled it.
function Catalog.Tile(b)
    local info, v = b.entryInfo, ns.Windows.Values()
    if not (Catalog.on and v and info and b.ModelScene) then return end
    local o = made[b] or makeTile(b)
    if not o.on then dressTile(b, o) end
    local G, has = AT.grid, Blizzard_HousingCatalogUtil.GetEntryTotalOwned(info) > 0
    local actor = b.ModelScene:GetActorByTag("decor")
    b:SetSize(G.side * U, G.side * U)
    o.Paint(has)
    if info.iconTexture then b.Icon:SetTexCoord(unpack(Render.ICON_CROP)) end
    o.well:SetShown(info.iconTexture ~= nil)
    Render.Paint(o.well, C.ink, 1)
    if not has then
        b.Icon:SetDesaturated(true)
        if actor then actor:SetDesaturation(1) end
    end
    o.word:SetShown(not b.InfoIcon:IsShown())
    o.word:SetText(Blizzard_HousingCatalogUtil.GetEntryQuantity(info))
    o.tag.Paint(has and C.paper or v.button.color)
    if not has then page.Letters(o.word, v.quietText.color) end
    Passage.Light(o.pick, picked(info), function() lightTile(b) end, o.key ~= info.recordID)
    o.key = info.recordID
    lightTile(b)
end

local function tiles() content().OptionsContainer.ScrollBox:ForEachFrame(Catalog.Tile) end

-- How many pieces the list holds.
local function count()
    local list = content().OptionsContainer.ScrollBox:GetDataProvider()
    pane.count:SetText(list and list:GetSize() or 0)
end

-- == The picked piece ==

-- What the game says of where a piece comes from, line by line: its label and what stands after it.
local function sources(text)
    local list = {}
    for line in (Game.Plain(text or "") .. "\n"):gsub("|n", "\n"):gmatch("([^\n]*)\n") do
        line = line:match("^%s*(.-)%s*$")
        local label, value = line:match("^([^:]+):%s*(.+)$")
        if line ~= "" then list[#list + 1] = { label or "From", value or line } end
    end
    return list
end

-- The kind of a piece and its size. The game says no kind twice.
local function about(info)
    local id, words = info.subcategoryIDs and info.subcategoryIDs[1], {}
    if id then
        local kind, part = C_HousingCatalog.GetCatalogCategoryAndSubcategoryNames(id)
        if kind and not (part and part:find(kind, 1, true)) then words[1] = kind end
        if part then words[#words + 1] = part end
    end
    for key, word in pairs(SIZES) do if info.size == Enum.HousingCatalogEntrySize[key] then words[#words + 1] = word end end
    local s = table.concat(words, ", ")
    return s:sub(1, 1):upper() .. s:sub(2)
end

local function line(i)
    local I = AT.info
    local o = pane.lines[i]
    if o then return o end
    o = { at = CreateFrame("Frame", nil, pane.box), shade = Render.Solid(pane.box, "BACKGROUND", 4) }
    o.shade:SetAllPoints(o.at)
    o.label, o.value = Render.Text(o.at), Render.Text(o.at)
    o.label:SetPoint("LEFT", o.at, "LEFT", I.title[1] * U, 0)
    o.value:SetPoint("RIGHT", o.at, "RIGHT", -I.title[1] * U, 0)
    o.value:SetJustifyH("RIGHT")
    pane.lines[i] = o
    return o
end

-- The box's rows, each { what, its value, the game's text whose tooltip it has }. One with a long value is as high as it needs, and too many
-- for the room all stand closer.
local function layLines(rows, v)
    local I, y, highs, all = AT.info, AT.info.head + AT.info.rule, {}, 0
    for i, r in ipairs(rows) do
        local o = line(i)
        Render.Face(o.label, body(), I.size * U)
        Render.Face(o.value, strong(), I.size * U)
        o.label:SetText(r[1])
        o.value:SetWidth(I.wide * U - o.label:GetUnboundedStringWidth() - (2 * I.title[1] + I.gap) * U)
        o.value:SetWordWrap(true)
        o.value:SetText(r[2])
        highs[i] = math.max(I.row, o.value:GetStringHeight() / U + 10)
        all = all + highs[i]
    end
    local room = I.foot - I.y - y
    for i, o in ipairs(pane.lines) do
        local r = rows[i]
        o.at:SetShown(r ~= nil)
        o.shade:SetShown(r ~= nil)
        if r then
            local high = all > room and room / #rows or highs[i]
            if all > room then o.value:SetWordWrap(false) end
            hang(o.at, pane.box, 0, y, I.wide, high)
            Render.Paint(o.shade, C.ink, i % 2 == 0 and 0.22 or 0)
            Game.Letters(o.label, Style.TRACKER.quiet)
            Game.Letters(o.value, v.controlText.color)
            if r[3] then
                r[3]:ClearAllPoints()
                r[3]:SetAllPoints(o.at)
            end
            y = y + high
        end
    end
    pane.box:SetHeight(y * U)
end

-- The picked piece's words, or none before the game has one.
local function piece()
    local p, v = content().PreviewFrame, ns.Windows.Values()
    if not (Catalog.on and v) then return end
    local info, variant = p.catalogEntryInfo, p.variantInfo
    local on = info ~= nil and p:IsShown()
    pane.piece:SetShown(on)
    if not on then return end

    local N, T, words = AT.name, p.TextContainer, p.NameContainer
    pane.name:SetText(info.name)
    Render.Face(pane.name, title(), N.size * U)
    local wide = pane.name:GetUnboundedStringWidth()
    if wide > N.wide * U then Render.Face(pane.name, title(), N.size * U * N.wide * U / wide) end
    pane.tag.Paint(C.gold)
    Render.Face(pane.about, body(), AT.about[3] * U)
    pane.about:SetText(about(info))
    Game.Letters(pane.about, Style.TRACKER.quiet)

    -- A dyed one is counted by itself, as the game does.

    local plain = not variant or variant.entryVariantID.variantIdentifier == 0
    local rows = { { "You have", plain and Blizzard_HousingCatalogUtil.GetEntryTotalOwned(info) or variant.numStored, T.NumOwned }, { "Budget cost", info.placementCost, words.PlacementCost } }
    if plain then for _, r in ipairs(sources(info.sourceText)) do rows[#rows + 1] = r end end
    if T.CollectionBonus:IsShown() then rows[#rows + 1] = { Game.Plain(T.CollectionBonus:GetText() or ""), "", T.CollectionBonus } end
    if T.DyesLabel:IsShown() then rows[#rows + 1] = { Game.Plain(T.DyesLabel:GetText() or ""), "", T.DyesLabel } end
    pane.box.Paint(v)
    pane.box.title:SetText("About")
    layLines(rows, v)
    if T.DyesLabel:IsShown() then
        T.DyeDisplay:ClearAllPoints()
        T.DyeDisplay:SetPoint("RIGHT", pane.lines[#rows].at, "RIGHT", -AT.info.title[1] * U, 0)
    end
end

-- == The page ==

local function makePane(c)
    pane = CreateFrame("Frame", nil, c)
    pane:SetAllPoints(c)
    pane:SetFrameLevel(c:GetFrameLevel())
    for i, key in ipairs({ "left", "right", "leftLine", "rightLine", "stage", "dots", "stageLine", "rule" }) do pane[key] = Render.Solid(pane, "BACKGROUND", i - 8) end
    pane.dots:SetTexture(Media.COMIC.stage.file, "REPEAT")
    pane.count = Render.Text(pane)
    pane.piece = CreateFrame("Frame", nil, pane)        -- over the model
    pane.piece:SetAllPoints(pane)
    pane.piece:SetFrameLevel(c:GetFrameLevel() + 6)
    pane.name, pane.about = Render.Text(pane.piece), Render.Text(pane.piece)
    pane.name:SetDrawLayer("OVERLAY", 7)
    pane.tag = Game.Tag(pane.piece, pane.name, AT.name.size, 2)
    pane.box, pane.lines = Game.Box(pane.piece, AT.info), {}
end

local function layPane(f)
    local L, S, H, A = AT.side, AT.stage, AT.head, AT.about
    local high = AT.foot - AT.top
    hang(pane.left, f, L[1], AT.top, L[2], high)
    hang(pane.leftLine, f, L[1] + L[2], AT.top, L[3], high)
    hang(pane.right, f, S.x, AT.top, S.wide, high)
    hang(pane.rightLine, f, S.x - S.line, AT.top, S.line, high)
    for _, key in ipairs({ "stage", "dots" }) do hang(pane[key], f, S.x, AT.top, S.wide, S.high) end
    pane.dots:SetTexCoord(0, S.wide / (S.high * Media.COMIC.stage.pitch), 0, 1)
    hang(pane.stageLine, f, S.x, AT.top + S.high, S.wide, S.line)
    hang(pane.rule, f, H.x, H.y + H.rule[1], H.wide, H.rule[2])
    pane.count:ClearAllPoints()
    pane.count:SetPoint("RIGHT", f, "TOPLEFT", (H.x + H.wide) * U, -H.y * U)
    Render.Face(pane.count, body(), H.count * U)
    pane.tag.box:ClearAllPoints()
    pane.tag.box:SetPoint("TOPLEFT", f, "TOPLEFT", AT.name.x * U, -AT.name.y * U)
    pane.about:ClearAllPoints()
    pane.about:SetPoint("LEFT", f, "TOPLEFT", A[1] * U, -A[2] * U)
    pane.about:SetWidth(A[4] * U)
    pane.about:SetJustifyH("LEFT")
    pane.about:SetWordWrap(false)
    hang(pane.box, f, AT.info.x, AT.info.y, AT.info.wide, AT.info.head)
    pane:Show()
    undo[#undo + 1] = function() pane:Hide() end
    pane.tag.Dress(page)
end

local function layGrid(f, o)
    local G, S, box = AT.grid, AT.scroll, o.ScrollBox
    local view = box:GetView()
    page.Points(box, { "TOPLEFT", f, "TOPLEFT", (G.x - G.over) * U, -(G.y - G.over) * U },
        { "BOTTOMRIGHT", f, "TOPLEFT", (G.x + 3 * G.side + 2 * G.gap + G.over) * U, -G.foot * U })
    page.ScrollBar(o.ScrollBar, { "TOPLEFT", f, "TOPLEFT", S.x * U, -G.y * U }, { "BOTTOMRIGHT", f, "TOPLEFT", (S.x + S.wide) * U, -(AT.foot - S.foot) * U })
    local padding, sizeOf = view:GetPadding(), view:GetElementSizeCalculator()
    local function relay()
        view:ClearCachedData()
        if box:HasDataProvider() then box:Rebuild(ScrollBoxConstants.RetainScrollPosition) end
    end

    -- A unit to spare at the right: three tiles and their gaps fill the row to its end.

    view:SetPadding(G.over * U, G.gap * U, G.over * U, G.over * U - 1, G.gap * U, G.gap * U)
    view:SetElementSizeCalculator(function(at, data)
        if data.entryVariantID then return G.side * U, G.side * U end
        return sizeOf(at, data)
    end)
    undo[#undo + 1] = function()
        view.padding = padding
        view:SetElementSizeCalculator(sizeOf)
        relay()
    end
    relay()
end

local function layPiece(f, p)
    local S, T = AT.stage, p.TextContainer
    local mid, high = S.x + S.wide / 2, AT.top + S.high
    undo[#undo + 1] = function() if p.catalogEntryInfo then p:ApplyCurrentVariant() end end
    page.Points(p, { "TOPLEFT", f, "TOPLEFT", S.x * U, -AT.top * U }, { "BOTTOMRIGHT", f, "TOPLEFT", (S.x + S.wide) * U, -AT.foot * U })
    for _, t in ipairs({ p.PreviewBackground, p.PreviewCornerLeft, p.PreviewCornerRight }) do page.Blank(t) end
    page.Points(p.ModelScene, { "TOPLEFT", f, "TOPLEFT", (S.x + S.inset) * U, -(AT.top + S.inset) * U },
        { "BOTTOMRIGHT", f, "TOPLEFT", (S.x + S.wide - S.inset) * U, -(high - S.inset) * U })
    place(p.ModelSceneControls, nil, nil, "BOTTOM", f, "TOPLEFT", mid * U, -(high - S.turn) * U)
    for i, b in ipairs({ p.VariantLeftButton, p.VariantRightButton }) do
        place(b, S.turns[1], S.turns[2], "CENTER", f, "TOPLEFT", (i == 1 and S.x + S.arrows or S.x + S.wide - S.arrows) * U, -(AT.top + S.high / 2) * U)
        page.Clear(b)
        local o = Housing.Plate(b, S.turns[1], S.turns[2])
        o.Say(i == 1 and "<" or ">", S.turns[3])
    end
    page.Face(p.PreviewUnavailableText, title(), 18)
    place(p.PreviewUnavailableText, nil, nil, "CENTER", f, "TOPLEFT", mid * U, -(AT.top + S.high / 2) * U)

    -- The game's own words stay under PenUltimate UI's, unseen, for their tooltips.

    for _, fs in ipairs({ p.NameContainer.PlacementCost, T.NumOwned, T.CollectionBonus, T.DyesLabel }) do
        page.Fade(fs)
        page.Points(fs, { fs:GetPoint(1) })
    end
    for _, r in ipairs({ p.NameContainer.Name, T.SourceInfo }) do page.Fade(r) end
    page.Points(p.NameContainer.Name, { "TOPLEFT", pane.tag.box, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", pane.tag.box, "BOTTOMRIGHT", 0, 0 })
    page.Points(T.DyeDisplay, { T.DyeDisplay:GetPoint(1) })
end

local PIECES = { "Background", "Divider", "Filters", "SearchBox", "Categories", "OptionsContainer", "PreviewFrame" }
local PREVIEW = { "PreviewBackground", "PreviewUnavailableText", "NameContainer", "TextContainer", "ModelScene", "ModelSceneControls", "VariantLeftButton",
    "VariantRightButton", "ApplyCurrentVariant" }

function Catalog.whole(f)
    local c = f.CatalogContent
    for _, key in ipairs(PIECES) do if not (c and c[key]) then return false end end
    for _, key in ipairs(PREVIEW) do if not c.PreviewFrame[key] then return false end end
    local o, T = c.OptionsContainer, c.PreviewFrame.TextContainer
    if not (o.ScrollBox and o.ScrollBar and o.CategoryText and o.ScrollBox:GetView() and o.ScrollBox:GetView().GetElementSizeCalculator) then return false end
    if not (c.Categories.BackButton and c.Categories.SubcategoriesDivider and c.Filters.FilterDropdown and Blizzard_HousingCatalogUtil) then return false end
    return T.NumOwned and T.CollectionBonus and T.DyesLabel and T.DyeDisplay and T.SourceInfo and c.PreviewFrame.NameContainer.PlacementCost and true or false
end

local function hooks(c)
    local p, o = c.PreviewFrame, c.OptionsContainer
    followed = true
    ScrollUtil.AddInitializedFrameCallback(o.ScrollBox, function(_, b) Catalog.Tile(b) end, Catalog)
    for _, key in ipairs({ "Layout", "UpdateDisplayedCategories" }) do hooksecurefunc(c.Categories, key, kinds) end
    hooksecurefunc(c, "UpdateCatalogData", function() if Catalog.on then count() end end)
    hooksecurefunc(p, "ApplyCurrentVariant", function()
        if not Catalog.on then return end
        piece()
        tiles()
    end)
    for _, name in ipairs({ "OnShow", "OnHide" }) do p:HookScript(name, piece) end
end

function Catalog.dress(f)
    local c, H = f.CatalogContent, AT.head
    local o, list = c.OptionsContainer, c.Categories
    if not pane then makePane(c) end
    undo[#undo + 1] = function() list:MarkDirty() end
    layPane(f)
    for _, t in ipairs({ c.Background, c.Divider, list.Background, list.TopBorder, list.SubcategoriesDivider }) do page.Blank(t) end
    page.Search(f, c.SearchBox, AT.search)
    page.Dropdown(f, c.Filters.FilterDropdown, AT.filter)
    page.Face(o.CategoryText, title(), H.size, "LEFT")
    place(o.CategoryText, nil, nil, "LEFT", f, "TOPLEFT", H.x * U, -H.y * U)
    layPiece(f, c.PreviewFrame)
    if not followed then hooks(c) end
    layGrid(f, o)
end

function Catalog.paint(v)
    if not Catalog.on then return end
    local c, S = content(), AT.stage
    for _, key in ipairs({ "left", "right" }) do Render.Paint(pane[key], v.side.color, v.side.alpha) end
    for _, key in ipairs({ "leftLine", "rightLine", "stageLine", "rule" }) do Render.Paint(pane[key], C.ink, 1) end
    Render.Paint(pane.stage, Style.Mix(v.tab.color, C.ink, S.shade), 1)
    Render.Paint(pane.dots, v.tab.color, 1)
    page.Letters(c.OptionsContainer.CategoryText, Style.Mix(v.tab.color, C.white, 0.35))
    page.Letters(pane.count, Style.TRACKER.quiet)
    page.Letters(c.PreviewFrame.PreviewUnavailableText, C.white)
    page.PaintScroll(c.OptionsContainer.ScrollBar)
    for _, key in ipairs({ "VariantLeftButton", "VariantRightButton" }) do
        local o = Housing.Of(c.PreviewFrame[key])
        o.paint(nil, Passage.Lit(o))
    end
    count()
    kinds()
    tiles()
    piece()
end
