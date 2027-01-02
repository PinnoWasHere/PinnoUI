-- The Journeys page of retail's adventure guide, as Study 078 draws it: the renowns two to a row, each card with its faction's color and symbol on a
-- leaning field, its level and how far along it is, and the encounters under them with the game's picture. WindowGuideJourney.lua is one journey.
--
-- The game keeps every word, number, picture and click.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local Game, Guide, C = ns.GamePage, ns.WindowGuide, Style.COMIC
local U, hang, page = Game.U, Game.Hang, Guide.page
local undo = page.undo

local Journeys = {}
Guide.Journeys = Journeys
Guide.Add(Journeys)

-- In reference px (Study 078). list: its place in the window and the room past a card's edges for its white line. card: its size and the distance
-- to the next. head: a section's height, its words' middle and its line's length, the first one beside the dropdown. Each kind of card: its field's
-- width at the top and foot, where its words start, and how far its bar stops from the right. vault: the Great Vault's button.
local AT = { list = { x = 24, y = 65, over = 8, right = 1006, foot = 5 }, scroll = { x = 1014, y = 115, wide = 9, foot = 14 },
    card = { wide = 476, high = 114, gap = 20, edge = 3, line = 5, name = { 30, 22 }, level = { 60, 16, 22 }, bar = { 82, 14 }, lock = { 442, 30 }, watch = { 290, 60 } },
    head = { first = { 42, 22, 300 }, next = { 9, 1, 952 }, size = 18, rule = { 13, 3 } },
    renown = { top = 118, foot = 92, words = 134, bar = 130, right = 22, symbol = { 20, 25, 60 } },
    encounter = { top = 168, foot = 142, words = 186, bar = 182, right = 22 },
    vault = { 974, 67, 36 }, divide = 5, shade = 0.45 }

-- The part of the game's encounter button that is its picture, as shares of the button.
local PICTURE = { left = 0.5, right = 0.95, top = 0.1, bottom = 0.79 }

local made = {}                                     -- PenUltimate UI's pieces, by the frame they are on
local followed = false

local function journal() return rawget(_G, "EncounterJournal") end
local function title() return Media.FontFile(Style.TYPE.title.font) end
local function body() return Media.WindowFile("body") end

function Journeys.Of(r) return made[r] end
Journeys.AT = AT

-- == What a journey is ==

-- The color of journey data: its faction's, or the class color.
function Journeys.Tone(data)
    local c = data.factionFontColor and data.factionFontColor.color
    return c and { c.r, c.g, c.b } or ns.Windows.Values().tab.color
end

-- How far journey data is to its next level, 0 to 1: full at the last one, and past that to its next reward.
function Journeys.Share(data)
    local more, need = data.paragonInfo, data.renownLevelThreshold
    if data.renownLevel == data.maxLevel then
        return more and (more.value - more.threshold * more.level) / more.threshold or 1
    end
    return need > 0 and data.renownReputationEarned / need or 0
end

-- == A leaning field, and a symbol on a leaning plate ==

function Journeys.Field(host, sub)
    local o = {}
    for i, key in ipairs({ "fill", "dots", "edge" }) do o[key] = Render.Unsnapped(Render.Solid(host, "BACKGROUND", sub + i - 1)) end
    return o
end

-- Field o in color c on region at, H reference px high: from left to top wide along its top and to foot along its foot. at: W px wide. left: nil: 0.
-- turned: its leaning side is its left one, and it runs on to W.
function Journeys.FieldPaint(o, at, W, H, top, foot, c, turned)
    local px = Geometry.Px(at, 1)
    local k = U / px
    W, H, top, foot = W * k, H * k, top * k, foot * k
    local a, b, x, y = 0, 0, top, foot
    if turned then a, b, x, y = top, foot, W, W end
    Render.Quad(o.fill, at, { { a, 0 }, { b, H }, { x, 0 }, { y, H } }, px)
    Render.Paint(o.fill, Style.Mix(c, C.ink, AT.shade), 1)
    local rise = Media.COMIC.rise
    local u = rise.rows / rise.across / H
    Render.Quad(o.dots, at, { { a, 0 }, { b, H }, { x, 0 }, { y, H } }, px)
    o.dots:SetTexture(rise.file, "REPEAT", "CLAMP")
    o.dots:SetTexCoord(a * u, 0, b * u, 1, x * u, 0, y * u, 1)
    Render.Paint(o.dots, c, 1)
    local half = AT.divide * k / 2
    Render.SoftQuad(o.edge, at, W, H, { { top - half, 0 }, { top + half, 0 }, { foot + half, H }, { foot - half, H } }, px)
    Render.Paint(o.edge, C.ink, 1)
end

-- Picture t of the game's on a leaning plate on frame host.
function Journeys.Plate(host, t, sub)
    local o = { white = Render.Cell(host, "BORDER", sub), well = Render.Cell(host, "BORDER", sub + 2), art = t }
    o.well.box:SetPoint("CENTER", o.white.box, "CENTER", 0, 0)
    return o
end

-- side: the plate's, in reference px. ground: its color. inset: how far the picture stands in. crop: the part of its atlas that shows, in shares.
function Journeys.PlatePaint(o, side, ground, inset, crop)
    local px = Geometry.Px(o.white.host, 1)
    local n = side * U / px
    o.white.box:SetSize(n * px, n * px)
    Render.CellPaint(o.white, n, n, n * 0.2, "plate", { color = C.white, alpha = 1 }, { color = C.ink, alpha = 1, size = 3 })
    local m = n - 10
    o.well.box:SetSize(m * px, m * px)
    Render.CellPaint(o.well, m, m, m * 0.2, "plate", { color = ground, alpha = 1 }, { color = C.ink, alpha = 1, size = 1 })
    local t, at = o.art, inset * U
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", o.white.box, "TOPLEFT", at, -at)
    t:SetPoint("BOTTOMRIGHT", o.white.box, "BOTTOMRIGHT", -at, at)
    if not crop then return end
    Game.Crop(t, t:GetAtlas(), crop)
    local lean = (side - 2 * inset) * 0.2 * U
    for i, x in ipairs({ lean, 0, 0, -lean }) do t:SetVertexOffset(i, x, 0) end
end

function Journeys.PlateAway(o)
    Render.CellAway(o.white)
    Render.CellAway(o.well)
    for i = 1, 4 do o.art:SetVertexOffset(i, 0, 0) end
end

-- == A card ==

local function lightCard(b)
    local o, v = made[b], ns.Windows.Values()
    if not (o.on and v) then return end
    local lit = Passage.Lit(o)
    Render.Paint(o.line, C.white, lit)
    Render.Paint(o.edge, C.ink, 1)
    Render.Paint(o.fill, Style.Toward(v.strip.color, v.stripHead.color, lit), 1)
end

local STATES = { "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }

-- The game's pictures of button b in each state, out of sight. record: the page (GamePage.lua) that brings them back as it goes, or nil.
function Journeys.Hush(b, record)
    for _, key in ipairs(STATES) do
        local t = b[key](b)
        if t and record then record.Fade(t) elseif t then t:SetAlpha(0) end
    end
end

local function makeCard(b, A)
    local K = AT.card
    local o = {}
    for i, key in ipairs({ "line", "edge", "fill" }) do
        local out = ({ K.line, K.edge, 0 })[i]
        o[key] = Render.Solid(b, "BACKGROUND", i - 9)
        hang(o[key], b, -out, -out, K.wide + 2 * out, K.high + 2 * out)
    end
    o.field = Journeys.Field(b, -5)
    o.front = CreateFrame("Frame", nil, b)              -- Daylight UI gives a button's texts its own font
    o.front:SetAllPoints(b)
    for _, key in ipairs({ "name", "word", "number", "of" }) do o[key] = Render.Text(o.front) end
    o.name:SetPoint("LEFT", b, "TOPLEFT", A.words * U, -K.name[1] * U)
    o.name:SetWidth((K.lock[1] - 20 - A.words) * U)
    o.name:SetJustifyH("LEFT")
    o.name:SetWordWrap(false)
    o.word:SetPoint("LEFT", b, "TOPLEFT", A.words * U, -K.level[1] * U)
    o.number:SetPoint("LEFT", o.word, "RIGHT", 6 * U, 0)
    o.of:SetPoint("LEFT", o.number, "RIGHT", 6 * U, 0)
    o.bar = Render.Bar(b)
    o.bar.back:SetAlpha(0)
    hang(o.bar, b, A.bar, K.bar[1], K.wide - A.bar - A.right, K.bar[2])
    if A.symbol then
        o.plate = Journeys.Plate(b, b.IconFrame.Icon, -4)
        o.plate.white.box:SetPoint("TOPLEFT", b, "TOPLEFT", A.symbol[1] * U, -A.symbol[2] * U)
    else
        o.picture = Render.Unsnapped(Render.Solid(b, "BACKGROUND", -4))
    end
    made[b] = o
    for name, is in pairs({ OnEnter = true, OnLeave = false }) do
        b:HookScript(name, function() if o.on then Passage.Light(o, is, function() lightCard(b) end) end end)
    end
    b:HookScript("OnHide", function() Passage.Forget(o) end)
    hooksecurefunc(b, "UpdateHighlightForState", function() if o.on then Journeys.Hush(b) end end)
    return o
end

local function dressCard(b, o)
    local K, plain = AT.card, { o.line, o.edge, o.fill, o.field.fill, o.field.dots, o.field.edge, o.front, o.bar, o.picture }
    o.on = true
    for _, r in pairs(plain) do r:Show() end
    undo[#undo + 1] = function()
        o.on = false
        for _, r in pairs(plain) do r:Hide() end
        Passage.Forget(o)
    end
    Journeys.Hush(b, page)
    for _, key in ipairs({ "RenownCardFactionName", "RenownCardFactionLevel", "RenownCardProgressBar", "JourneyCardName", "JourneyCardLevel", "JourneyCardProgressBar" }) do
        if b[key] then page.Fade(b[key]) end
    end
    page.Place(b.LockFrame, 40, 40, "CENTER", b, "TOPLEFT", K.lock[1] * U, -K.lock[2] * U)
    page.Bar(o.bar)
    if not o.plate then return end
    page.Fade(b.IconFrame.Border)
    local icon = b.IconFrame.Icon
    page.Place(icon, nil, nil, "CENTER", b.IconFrame, "CENTER", 0, 0)
    undo[#undo + 1] = function() Journeys.PlateAway(o.plate) end
    local w = b.WatchedFactionToggleFrame
    page.Place(w, 170, 20, "LEFT", b, "TOPLEFT", K.watch[1] * U, -K.watch[2] * U)
    page.Face(w.WatchFactionCheckbox.Label, body(), 14, "LEFT")
end

-- Card b as the game has just filled it with journey data.
local function card(b, data)
    local renown = data.isRenownJourney
    local A, K, v = renown and AT.renown or AT.encounter, AT.card, ns.Windows.Values()
    if not v then return end
    local o = made[b] or makeCard(b, A)
    if not o.on then dressCard(b, o) end
    Journeys.Hush(b)
    local locked, c = not data.isUnlocked, Journeys.Tone(data)
    local last = data.renownLevel == data.maxLevel
    Journeys.FieldPaint(o.field, b, K.wide, K.high, A.top, A.foot, locked and v.button.color or c)
    if o.plate then
        Journeys.PlatePaint(o.plate, A.symbol[3], Style.Mix(c, C.ink, 0.75), 9)
    else
        Game.Slant(o.picture, b, b.NormalTexture:GetAtlas(), PICTURE, K.high, 0, 0, A.top, A.foot)
    end

    -- A locked one says so, and the last level has no next.

    local quiet = Style.TRACKER.quiet
    for _, key in ipairs({ "word", "of" }) do Render.Face(o[key], body(), K.level[2] * U) end
    Render.Face(o.name, title(), K.name[2] * U)
    Render.Face(o.number, title(), K.level[3] * U)
    o.name:SetText(data.name)
    local counts = not locked and not last
    o.word:SetText(locked and MAJOR_FACTION_BUTTON_FACTION_LOCKED or last and JOURNEYS_MAX_LEVEL_LABEL or LEVEL)
    o.number:SetText(counts and data.renownLevel or "")
    o.of:SetText(counts and ("of %d"):format(data.maxLevel) or "")
    page.Letters(o.name, locked and v.quietText.color or v.controlText.color)
    page.Letters(o.word, locked and v.quietText.color or quiet)
    page.Letters(o.number, renown and Style.Mix(c, C.white, 0.3) or v.controlText.color)
    page.Letters(o.of, quiet)
    o.bar:SetValue(locked and 0 or renown and last and 1 or Journeys.Share(data))
    page.PaintBar(o.bar, v, c)
    if b.WatchedFactionToggleFrame then page.Letters(b.WatchedFactionToggleFrame.WatchFactionCheckbox.Label, quiet) end
    lightCard(b)
end

-- == A section's name, and the line the game puts between two ==

local function isFirst(data)
    local j = journal().JourneysFrame
    return data.category == JOURNEYS_RENOWN_LABEL or #j.renownJourneyData == 0
end

local function section(b, data)
    local H, v, j = AT.head, ns.Windows.Values(), journal().JourneysFrame
    if not v then return end
    local o = made[b]
    if not o then
        o = { count = Render.Text(b), rule = Render.Solid(b, "ARTWORK", 0) }
        made[b] = o
    end
    if not o.on then
        o.on = true
        o.count:Show()
        o.rule:Show()
        undo[#undo + 1] = function()
            o.on = false
            o.count:Hide()
            o.rule:Hide()
        end
        page.Face(b.CategoryName, title(), H.size, "LEFT")
        page.Place(b.CategoryName, nil, nil, "LEFT", b, "TOPLEFT", 0, 0)
    end
    local at = isFirst(data) and H.first or H.next
    b.CategoryName:SetPoint("LEFT", b, "TOPLEFT", 0, -at[2] * U)
    hang(o.rule, b, 0, at[2] + H.rule[1], at[3], H.rule[2])
    o.count:ClearAllPoints()
    o.count:SetPoint("RIGHT", b, "TOPLEFT", at[3] * U, -at[2] * U)
    Render.Face(o.count, body(), 15 * U)
    o.count:SetText(#(data.category == JOURNEYS_RENOWN_LABEL and j.renownJourneyData or j.encountersJourneyData))
    page.Letters(b.CategoryName, Style.Mix(v.tab.color, C.white, 0.35))
    page.Letters(o.count, Style.TRACKER.quiet)
    Render.Paint(o.rule, C.ink, 1)
end

-- Daylight UI gives the line a color, and with it an opacity.
local function divider(b)
    if made[b] then return end
    made[b] = {}
    undo[#undo + 1] = function() made[b] = nil end
    page.Blank(b.CategoryDivider)
end

local function filled(b, data)
    if not Journeys.on then return end
    if data.category then section(b, data) elseif data.divider then divider(b) else card(b, data) end
end

local function sizeOf(_, data)
    local K, H = AT.card, AT.head
    local whole = 2 * K.wide + K.gap
    if data.divider then return whole * U, U end
    if data.category then return whole * U, (isFirst(data) and H.first or H.next)[1] * U end
    return K.wide * U, K.high * U
end

-- == The Great Vault ==

local function paintVault()
    local b = journal().instanceSelect.GreatVaultButton
    local o = made[b]
    Journeys.PlatePaint(o, AT.vault[3], C.ink, 5, { left = 0.14, right = 0.86, top = 0.14, bottom = 0.86 })
end

local function dressVault(f, b)
    local V = AT.vault
    page.Place(b, V[3], V[3], "TOPLEFT", f, "TOPLEFT", V[1] * U, -V[2] * U)
    if not made[b] then
        made[b] = Journeys.Plate(b, Render.Solid(b, "ARTWORK", 0), 0)
        made[b].white.box:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    end
    local o, name = made[b], b.NormalTexture:GetAtlas()
    o.art:SetAtlas(name)
    o.art:Show()
    o.on = true
    undo[#undo + 1] = function()
        o.on = false
        Journeys.PlateAway(o)
        o.art:Hide()
    end
    Journeys.Hush(b, page)
end

-- == The page ==

-- Whether a journey is open in the place of the list.
function Guide.InJourney()
    local j = journal().JourneysFrame
    return j and j:IsShown() and not j.JourneysList:IsShown() or false
end

function Journeys.whole(f)
    local j, r = f.JourneysFrame, f.instanceSelect
    return j and j.JourneysList and j.JourneysList:GetView() and j.JourneysList:GetView().SetElementSizeCalculator and j.ScrollBar and j.BorderFrame
        and j.JourneyProgress and j.JourneyOverview and r and r.GreatVaultButton and true or false
end

local function hooks(j)
    followed = true
    ScrollUtil.AddInitializedFrameCallback(j.JourneysList, function(_, b, data) filled(b, data) end, Journeys)
    for _, r in ipairs({ j.JourneysList, j.JourneyProgress, j.JourneyOverview }) do r:HookScript("OnShow", Guide.Opened) end
    hooksecurefunc(journal().instanceSelect.GreatVaultButton, "UpdateHighlightForState", function(b) if Journeys.on then Journeys.Hush(b) end end)
end

function Journeys.dress(f)
    local j, L, S, K = f.JourneysFrame, AT.list, AT.scroll, AT.card
    local box = j.JourneysList
    local view = box:GetView()
    page.Fade(j.BorderFrame)
    page.Points(box, { "TOPLEFT", f, "TOPLEFT", (L.x - L.over) * U, -(L.y - L.over) * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", L.right * U, L.foot * U })
    page.ScrollBar(j.ScrollBar, { "TOPLEFT", f, "TOPLEFT", S.x * U, -S.y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (S.x + S.wide) * U, S.foot * U })
    dressVault(f, f.instanceSelect.GreatVaultButton)
    if not followed then hooks(j) end
    local padding = view:GetPadding()
    local function relay()
        view:ClearCachedData()
        if box:HasDataProvider() then box:Rebuild(ScrollBoxConstants.RetainScrollPosition) end
    end
    view:SetPadding(L.over * U, L.over * U, L.over * U, 0, K.gap * U, K.gap * U)
    view:SetElementSizeCalculator(sizeOf)
    undo[#undo + 1] = function()
        view.padding = padding
        view:SetElementSizeCalculator(nil)
        relay()
    end
    relay()
end

function Journeys.paint()
    local j = journal().JourneysFrame
    page.PaintScroll(j.ScrollBar)
    paintVault()
    j.JourneysList:ForEachFrame(filled)
end
