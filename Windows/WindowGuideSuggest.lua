-- The Suggested Content page of retail's adventure guide, as Study 078 draws it: the first suggestion on a large card and the next two on small ones,
-- each with a picture over a slanted line, its name on a tag, its words, its reward and its button.
--
-- A dungeon's or raid's suggestion has the place's picture. Any other has the game's icon on a field in the class color. Two plates on the large card
-- turn to other suggestions, which the drawing does not show.
--
-- The game picks the suggestions and keeps every word and click.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local Game, Guide, C = ns.GamePage, ns.WindowGuide, Style.COMIC
local U, hang, page = Game.U, Game.Hang, Guide.page
local undo, place = page.undo, page.Place

local Suggest = {}
Guide.Suggest = Suggest
Guide.Add(Suggest)

-- In reference px (Study 078). Each card: its size, its picture's height, its tag's place (from the left, over the picture's foot) and letters, its
-- words' place, letters and rows, its reward's size, its button's size, letters and place from the card's bottom right, its line, the size of the
-- game's icon where there is no picture, and the part of the game's picture that shows. places: the cards' in the window. slope: how far the
-- picture's foot stands under its height at the left and over it at the right. turn: the two plates that turn to other suggestions.
local LARGE = { wide = 560, high = 636, picture = 406, tag = { 18, 22, 28 }, words = { 22, 46, 18, 4 }, reward = 44, button = { 168, 38, 20, 22, 18 }, line = 5, icon = 150,
    crop = { left = 0.055, right = 0.685, top = 0.09, bottom = 0.58 } }
local SMALL = { wide = 400, high = 306, picture = 128, tag = { 18, 14, 20 }, words = { 22, 36, 16, 3 }, reward = 34, button = { 122, 30, 16, 18, 14 }, line = 3, icon = 72,
    crop = { left = 0.055, right = 0.685, top = 0.15, bottom = 0.3988 } }
local AT = { places = { { 28, 77 }, { 612, 77 }, { 612, 407 } }, slope = { 16, 14 }, cut = 5, edge = 3,
    turn = { wide = 62, high = 28, size = 16, y = 14, right = 14, gap = 8 }, label = 17, foot = 14 }

local NAMES = { "Suggestion1", "Suggestion2", "Suggestion3" }

local cards                                         -- PenUltimate UI's three cards, by the game's names for them
local followed = false

local function journal() return rawget(_G, "EncounterJournal") end
local function title() return Media.FontFile(Style.TYPE.title.font) end
local function body() return Media.WindowFile("body") end
local function buttonOf(s) return s.button or s.centerDisplay.button end

function Suggest.Card(name) return cards and cards[name] end
Suggest.AT = AT

-- == A card ==

local function makeCard(s, A)
    local o = { A = A, f = CreateFrame("Frame", nil, s) }
    local f, tall = o.f, A.picture + AT.slope[1]
    f:SetAllPoints(s)
    f:SetFrameLevel(s:GetFrameLevel())
    for i, key in ipairs({ "line", "edge", "fill", "field", "dots", "picture" }) do o[key] = Render.Solid(f, "BACKGROUND", i - 8) end
    for i, key in ipairs({ "line", "edge", "fill" }) do
        local out = ({ A.line, AT.edge, 0 })[i]
        hang(o[key], f, -out, -out, A.wide + 2 * out, A.high + 2 * out)
    end
    for _, key in ipairs({ "field", "dots", "picture" }) do hang(o[key], f, 0, 0, A.wide, tall) end
    o.picture:SetTexCoord(A.crop.left, A.crop.right, A.crop.top, A.crop.bottom)
    local rise = Media.COMIC.rise
    o.dots:SetTexture(rise.file, "REPEAT", "CLAMP")
    o.dots:SetTexCoord(0, A.wide / tall * rise.rows / rise.across, 0, 1)

    o.icon, o.iconCell = Render.Icon(f, "ARTWORK"), Render.Cell(f, "BORDER", 0)
    o.iconCell.box:SetPoint("CENTER", f, "TOPLEFT", A.wide / 2 * U, -(A.picture - 20) / 2 * U)
    o.under, o.cut = Render.Unsnapped(Render.Solid(f, "ARTWORK", 2)), Render.Unsnapped(Render.Solid(f, "ARTWORK", 3))

    o.name, o.words = Render.Text(f), Render.Text(f)
    o.tag = Game.Tag(f, o.name, A.tag[3], 1)
    o.tag.box:SetPoint("TOPLEFT", f, "TOPLEFT", A.tag[1] * U, -(A.picture - A.tag[2]) * U)
    o.words:SetPoint("TOPLEFT", f, "TOPLEFT", A.words[1] * U, -(A.picture + A.words[2]) * U)
    o.words:SetWidth((A.wide - 2 * A.words[1]) * U)
    o.words:SetJustifyH("LEFT")
    o.words:SetMaxLines(A.words[4])

    -- What the reward is, on the game's own frame for it.

    local r = s.reward
    o.well, o.rim, o.thing = Render.Solid(r, "BACKGROUND", 0), Render.Solid(r, "BACKGROUND", 1), Render.Icon(r, "BORDER")
    for i, key in ipairs({ "well", "rim", "thing" }) do
        local inset = ({ -3, 0, 2 })[i]
        o[key]:SetSize((A.reward - 2 * inset) * U, (A.reward - 2 * inset) * U)
        o[key]:SetPoint("RIGHT", r, "RIGHT", -inset * U, 0)
    end
    o.label = Render.Text(r)
    o.label:SetPoint("LEFT", r, "LEFT", 0, 0)
    return o
end

-- The place's picture for suggestion data, or nil.
local function pictureOf(data)
    if not (data.ej_instanceID and data.ej_instanceID > 0) then return nil end
    return (select(5, EJ_GetInstanceInfo(data.ej_instanceID)))
end

local function paintReward(s, o, v)
    local data = s.reward.data
    local quality = data and data.itemLink and C_Item.GetItemQualityByID(data.itemLink)
    Render.SetIcon(o.thing, s.reward.icon:GetTexture())
    Render.Paint(o.well, C.ink, 1)
    Render.Paint(o.rim, quality and Style.QUALITY[quality] or C.ink, 1)
    page.Letters(o.label, Style.Mix(v.tab.color, C.white, 0.35))
end

-- A long name is written smaller, so its tag stays on the card.
local function paintName(o, name)
    local A = o.A
    local size, room = A.tag[3], A.wide - 2 * A.tag[1]
    Render.Face(o.name, title(), size * U)
    o.name:SetText(name)
    local wide = o.name:GetUnboundedStringWidth() / U + 1.15 * size
    if wide > room then Render.Face(o.name, title(), size * room / wide * U) end
    o.tag.Paint(C.gold)
end

-- Card s with suggestion data, or none.
local function fill(s, o, data)
    local v, A, b = ns.Windows.Values(), o.A, buttonOf(s)
    o.f:SetShown(data ~= nil)
    if not (v and data) then return end
    if o.of and o.of ~= data.title then Passage.In(o.f) end
    o.of = data.title
    local px = Geometry.Px(o.f, 1)
    local k = U / px
    local W, l, r = A.wide * k, (A.picture + AT.slope[1]) * k, (A.picture - AT.slope[2]) * k
    local art = pictureOf(data)
    Render.Paint(o.line, A == LARGE and C.white or C.ink, 1)
    Render.Paint(o.edge, C.ink, 1)
    Render.Paint(o.fill, v.strip.color, 1)
    Render.Paint(o.field, Style.Mix(v.tab.color, C.ink, 0.45), 1)
    Render.Paint(o.dots, v.tab.color, 1)
    if art then o.picture:SetTexture(art) end
    Render.Paint(o.picture, C.white, art and 1 or 0)
    if art then
        o.icon:Hide()
        Render.CellAway(o.iconCell)
    else
        local n = A.icon * k
        o.iconCell.box:SetSize(A.icon * U, A.icon * U)
        Render.SetIcon(o.icon, data.iconPath or QUESTION_MARK_ICON)
        Render.LeanIcon(o.iconCell, o.icon, n, n, n * 0.2, 5)
    end
    Render.Quad(o.under, o.f, { { 0, l }, { 0, l + 2 }, { W, r }, { W, l + 2 } }, px)
    Render.Paint(o.under, v.strip.color, 1)
    Render.Stroke(o.cut, o.f, { 0, l }, { W, r }, AT.cut * k, AT.cut * k, px)
    Render.Paint(o.cut, C.ink, 1)
    paintName(o, data.title)
    Render.Face(o.words, body(), A.words[3] * U)
    o.words:SetText(data.description or "")
    page.Letters(o.words, v.controlText.color)
    paintReward(s, o, v)

    -- The game makes the button as wide as its words in its own font.

    local B = A.button
    b:SetSize(math.max(B[1], Game.WordWide(b:GetText() or "", o.f) / U * B[3] / ns.WindowControls.PLATE.size + 40) * U, B[2] * U)
    page.PaintButton(b)
end

-- The page as the game has just filled it.
function Suggest.Follow()
    if not Suggest.on then return end
    local f = journal().suggestFrame
    for name, o in pairs(cards) do fill(f[name], o, f.suggestions[f[name].index]) end
    for _, key in ipairs({ "prevButton", "nextButton" }) do page.PaintButton(f.Suggestion1[key]) end
end

-- == The page ==

local function dressCard(f, s, o, at)
    local A = o.A
    local B, b, r = A.button, buttonOf(s), s.reward
    place(s, A.wide, A.high, "TOPLEFT", f, "TOPLEFT", at[1] * U, -at[2] * U)
    for _, t in ipairs({ s.bg, s.icon, s.iconRing, s.centerDisplay.title, s.centerDisplay.description, r.icon, r.iconRing, r.iconRingHighlight }) do page.Fade(t) end
    if r.text then page.Fade(r.text) end
    page.Button(b, B[1], B[2], nil, A == LARGE, B[3], "BOTTOMRIGHT", s, "BOTTOMRIGHT", -B[4] * U, B[5] * U)
    Render.Face(o.label, title(), AT.label * U)
    o.label:SetText(A == LARGE and AJ_PRIMARY_REWARD_TEXT or "")
    local word = A == LARGE and o.label:GetUnboundedStringWidth() / U + 14 or 0
    place(r, A.reward + word, A.reward, "BOTTOMLEFT", s, "BOTTOMLEFT", A.words[1] * U, AT.foot * U)
    o.tag.Dress(page)
    local own = { o.f, o.well, o.rim, o.thing, o.label }
    for _, t in ipairs(own) do t:Show() end
    undo[#undo + 1] = function()
        o.of = nil
        for _, t in ipairs(own) do t:Hide() end
    end
end

function Suggest.whole(f)
    local p = f.suggestFrame
    if not (p and p.suggestions) then return false end
    for _, name in ipairs(NAMES) do
        local s = p[name]
        local r, m = s and s.reward, s and s.centerDisplay
        if not (r and r.icon and r.iconRing and r.iconRingHighlight and m and m.title and m.description and buttonOf(s)) then return false end
        if not (s.index and s.bg and s.icon and s.iconRing) then return false end
    end
    return p.Suggestion1.prevButton and p.Suggestion1.nextButton and true or false
end

function Suggest.dress(f)
    local p, T = f.suggestFrame, AT.turn
    if not cards then
        cards = {}
        for i, name in ipairs(NAMES) do cards[name] = makeCard(p[name], i == 1 and LARGE or SMALL) end
    end
    undo[#undo + 1] = function() if p:IsShown() then EJSuggestFrame_RefreshDisplay() end end
    for i, name in ipairs(NAMES) do dressCard(f, p[name], cards[name], AT.places[i]) end
    for i, key in ipairs({ "nextButton", "prevButton" }) do
        page.Button(p.Suggestion1[key], T.wide, T.high, i == 1 and NEXT or BACK, false, T.size,
            "TOPRIGHT", p.Suggestion1, "TOPRIGHT", -(T.right + (i - 1) * (T.wide + T.gap)) * U, -T.y * U)
    end
    if followed then return end
    followed = true
    for _, name in ipairs({ "EJSuggestFrame_RefreshDisplay", "EJSuggestFrame_RefreshRewards" }) do hooksecurefunc(name, Suggest.Follow) end
end

function Suggest.paint() Suggest.Follow() end
