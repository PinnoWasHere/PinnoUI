-- A journey's overview in retail's adventure guide, as Study 078 draws it: the strip of its page (WindowGuideJourney.lua) with its name on it, what it
-- is about, and a card for each of its highlights with the level that gives it on a tag, gold once the player has that level.
--
-- The game has the words, and the button back.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Media = ns.Style, ns.Render, ns.Media
local Game, Guide, C = ns.GamePage, ns.WindowGuide, Style.COMIC
local U, hang, page = Game.U, Game.Hang, Guide.page
local undo, place = page.undo, page.Place

local Overview = {}
Guide.Overview = Overview
Guide.Add(Overview)

-- In reference px from the window's top left (Study 078). name: its words' start, their middle and size. about: its words' place, size, width
-- and the room between two rows. heading: its place, how far under the words it is at least, and its line's length. card: the first one's distance under
-- the heading, how many stand in a row, their size and the room to the next, and the room left under the last. A third row makes each less high.
local AT = { name = { 152, 180, 32 }, warband = { 152, 209, 16 }, back = { 846, 70, 110, 30, 16 }, lock = 44, about = { 27, 291, 17, 986, 5 },
    heading = { 24, 374, 31, 992 }, card = { x = 27, y = 37, across = 3, wide = 986 / 3 - 40 / 3, high = 124, gap = 20, down = 28, foot = 24, edge = 3,
        name = { 16, 27, 20 }, words = { 16, 50, 16 }, tag = { 5, 10, 15 } } }

local pane                                          -- PenUltimate UI's pieces on the page
local followed = false

local function shown() return rawget(_G, "EncounterJournal").JourneysFrame.JourneyOverview end
local function title() return Media.FontFile(Style.TYPE.title.font) end
local function body() return Media.WindowFile("body") end

function Overview.Pane() return pane end

-- == A highlight ==

local function makeCard()
    local K = AT.card
    local b = CreateFrame("Frame", nil, pane)
    b.edge, b.fill = Render.Solid(b, "BACKGROUND", 0), Render.Solid(b, "BACKGROUND", 1)
    b.edge:SetPoint("TOPLEFT", -K.edge * U, K.edge * U)
    b.edge:SetPoint("BOTTOMRIGHT", K.edge * U, -K.edge * U)
    b.fill:SetAllPoints(b)
    b.name, b.words, b.level = Render.Text(b), Render.Text(b), Render.Text(b)
    b.name:SetPoint("LEFT", b, "TOPLEFT", K.name[1] * U, -K.name[2] * U)
    b.words:SetPoint("TOPLEFT", b, "TOPLEFT", K.words[1] * U, -K.words[2] * U)
    for _, key in ipairs({ "name", "words" }) do
        b[key]:SetWidth((K.wide - 2 * K[key][1]) * U)
        b[key]:SetJustifyH("LEFT")
    end
    b.name:SetWordWrap(false)
    b.words:SetJustifyV("TOP")
    b.tag = Game.Tag(b, b.level, K.tag[3], 1)
    b.tag.box:SetPoint("TOPRIGHT", b, "TOPRIGHT", K.tag[1] * U, K.tag[2] * U)
    return b
end

-- The i-th card with highlight h, high reference px tall at x and y from the window's top left. have: the level the player has.
local function card(i, h, x, y, high, have)
    local K, v = AT.card, ns.Windows.Values()
    local b = pane.cards[i] or makeCard()
    pane.cards[i] = b
    hang(b, rawget(_G, "EncounterJournal"), x, y, K.wide, high)
    b:Show()
    Render.Paint(b.edge, C.ink, 1)
    Render.Paint(b.fill, v.strip.color, 1)
    Render.Face(b.name, title(), K.name[3] * U)
    Render.Face(b.words, body(), K.words[3] * U)
    b.words:SetHeight((high - K.words[2] - 6) * U)
    b.name:SetText(h.title)
    b.words:SetText(h.description)
    page.Letters(b.name, v.controlText.color)
    page.Letters(b.words, Style.TRACKER.quiet)
    b.tag.Dress(page)
    b.level:SetText(JOURNEYS_HIGHLIGHT_LEVEL_LABEL:format(h.level))
    b.level:SetShown(h.level > 0)
    b.tag.Paint(h.level <= have and C.gold or C.paper)
end

-- == The page ==

local GAMES = { "JourneyName", "JourneyWarbandLabel", "JourneyDescription", "HighlightLabel", "LevelText", "Highlights", "OverviewProgressBar" }

function Overview.whole(f)
    local p = f.JourneysFrame and f.JourneysFrame.JourneyOverview
    if not (Guide.Journeys.on and p and p.LockIcon and p.OverviewBtn) then return false end
    for _, key in ipairs(GAMES) do if not p[key] then return false end end
    return true
end

local function makePane(p)
    pane = CreateFrame("Frame", nil, p)
    pane:SetAllPoints(p)
    pane:SetFrameLevel(p:GetFrameLevel())
    pane.band, pane.heading, pane.cards = Guide.Journey.Band(pane), Game.Heading(pane), {}
    for _, key in ipairs({ "name", "warband", "about" }) do pane[key] = Render.Text(pane) end
    pane.tag = Game.Tag(pane, pane.warband, AT.warband[3], 1)
    pane.about:SetWidth(AT.about[4] * U)
    pane.about:SetJustifyH("LEFT")
    pane.about:SetSpacing(AT.about[5] * U)
end

function Overview.dress(f)
    local p, B, star = f.JourneysFrame.JourneyOverview, AT.back, Guide.Journey.AT.star
    if not pane then makePane(p) end
    pane:Show()
    undo[#undo + 1] = function() pane:Hide() end
    page.Clear(p, { [p.LockIcon] = true })
    for _, key in ipairs(GAMES) do page.Fade(p[key]) end
    place(p.LockIcon, AT.lock, AT.lock, "CENTER", f, "TOPLEFT", star[1] * U, -star[2] * U)
    ns.Daylight.Controls.DressButton(p.OverviewBtn)
    page.Button(p.OverviewBtn, B[3], B[4], nil, false, B[5], "TOPLEFT", f, "TOPLEFT", B[1] * U, -B[2] * U)
    pane.band.Lay(f, page, star[1])
    for key, point in pairs({ name = "LEFT", about = "TOPLEFT" }) do
        pane[key]:ClearAllPoints()
        pane[key]:SetPoint(point, f, "TOPLEFT", AT[key][1] * U, -AT[key][2] * U)
    end
    pane.tag.box:ClearAllPoints()
    pane.tag.box:SetPoint("TOPLEFT", f, "TOPLEFT", AT.warband[1] * U, -AT.warband[2] * U)
    pane.tag.Dress(page)
    if followed then return end
    followed = true
    p:HookScript("OnShow", function() if Overview.on then Overview.paint() end end)
end

function Overview.paint()
    local p, v, H, K = shown(), ns.Windows.Values(), AT.heading, AT.card
    local data = p.majorFactionData
    if not (v and p:IsShown() and data and data.factionID) then return end
    pane.band.Paint(data)
    page.PaintButton(p.OverviewBtn)
    Render.Face(pane.name, title(), AT.name[3] * U)
    pane.name:SetText(data.name)
    page.Letters(pane.name, v.controlText.color)
    pane.warband:SetText(p.JourneyWarbandLabel:GetText())
    pane.warband:SetShown(p.JourneyWarbandLabel:IsShown())
    pane.tag.Paint(C.warband)
    Render.Face(pane.about, body(), AT.about[3] * U)
    pane.about:SetText(data.description or "")
    page.Letters(pane.about, v.controlText.color)

    local all = data.highlights or {}
    local y = math.max(H[2], AT.about[2] + pane.about:GetStringHeight() / U + H[3])
    pane.heading.Shown(#all > 0)
    pane.heading.Place(rawget(_G, "EncounterJournal"), H[1], y, H[4])
    pane.heading.Say(JOURNEYS_HIGHLIGHT_LABEL, #all)
    pane.heading.Paint(v)
    local top, rows = y + K.y, math.ceil(#all / K.across)
    local high = math.min(K.high, (Guide.AT.high - K.foot - top + K.down) / math.max(rows, 1) - K.down)
    for i, h in ipairs(all) do
        local n = i - 1
        card(i, h, K.x + n % K.across * (K.wide + K.gap), top + math.floor(n / K.across) * (high + K.down), high, data.isUnlocked and data.renownLevel or 0)
    end
    for i = #all + 1, #pane.cards do pane.cards[i]:Hide() end
end
