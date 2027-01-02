-- A dungeon's or raid's page in retail's adventure guide, as Study 078 draws a boss's: the way back and the bosses on the left, and on the right the
-- place's picture, what is open on a tag, and its overview, loot, abilities and model. Study 078 draws the loot; the other pages take its cards.
--
-- The game fills every row, text and picture and keeps every click.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Passage, Media = ns.Style, ns.Render, ns.Passage, ns.Media
local Game, Guide, C = ns.GamePage, ns.WindowGuide, Style.COMIC
local U, hang, page = Game.U, Game.Hang, Guide.page
local undo, place = page.undo, page.Place

local Boss = {}
Guide.Boss = Boss
Guide.Add(Boss)

-- In reference px from the window's top left (Study 078). pane: the left side's width and the line beside it. row: a boss's plate, the room over
-- and beside it for its picture and white line, its picture and its name. banner: the place's picture and the part of the game's that shows.
-- body: what a tab opens. item: a loot card, its icon, its words' places and what stands between two cards.
local TOP = Guide.AT.head + Guide.AT.rule
local AT = { pane = 330, line = 4, way = { x = 20, y = 71, high = 28, gap = 10, home = 84, pad = 14, size = 16 },
    list = { x = 8, y = 101, right = 322, foot = 5, scroll = { 321, 6 } },
    row = { x = 10, over = 28, right = 8, high = 78, gap = 26, white = 2.5, text = 164, wide = 116, size = 18, dots = { 30, 126, 2 }, shade = 0.3,
        picture = { x = 0, y = 3, wide = 160, high = 86, crop = { left = 12 / 172, right = 1, top = 0, bottom = 1 } } },
    banner = { high = 112, crop = { left = 0.055, right = 0.685, top = 0.25, bottom = 0.3506 }, shade = 0.25, tag = { 350, 139, 28 } },
    chips = { x = 356, mid = 216, high = 28, pad = 14, gap = 9, size = 16 },
    class = { 800, 203, 196, 26 }, slot = { 686, 203, 106, 26 }, level = { 836, 128, 160, 26 },
    body = { x = 359, y = 251, wide = 634, foot = 14, text = 624 }, scroll = { x = 1014, y = 245, wide = 9 },
    item = { high = 66, gap = 12, over = 5, icon = 50, at = { 10, 8 }, rim = 3, text = 75, right = 17, name = 12, sub = 14, divider = 34 },
    lore = { high = 250, crop = { left = 0.055, right = 0.685, top = 0.15, bottom = 0.3984 }, gap = 18, map = { 132, 32, 14 } } }

local TABS = { "overviewTab", "lootTab", "bossTab", "modelTab" }

local made = {}                                     -- PenUltimate UI's pieces, by the frame they are on
local pane                                          -- the frame of PenUltimate UI's behind it all: ground, line, banner, shade, rule, tag
local followed = false

local function journal() return rawget(_G, "EncounterJournal") end
local function title() return Media.FontFile(Style.TYPE.title.font) end
local function strong() return Media.WindowFile("strong") end
local function body() return Media.WindowFile("body") end

function Boss.Of(r) return made[r] end
function Boss.Pane() return pane end

-- PenUltimate UI's plate over the game's button b until the page goes, W by H reference px.
local function plate(b, W, H)
    made[b] = made[b] or Game.Plate(b, W, H)
    made[b].f:Show()
    undo[#undo + 1] = function() made[b].f:Hide() end
    page.Own(b)
end

-- == The way back ==

-- Home and the place's name, one after the other. The game's third, the boss's, says what the tag says. Over a journey Home alone: the window's
-- title has its name.
local function layWay()
    local f = journal()
    local bar, W, x = f.navBar, AT.way, AT.way.x
    local most = f.encounter:IsShown() and 2 or Guide.InJourney() and 1 or 0
    if not Boss.on or most == 0 then return end
    for i, b in ipairs(bar.navList) do
        b:SetShown(i <= most)
        if i <= most then
            local wide = i == 1 and W.home or math.min(AT.pane - W.x - x, Game.WordWide(b:GetText(), f) / U * W.size / ns.WindowControls.PLATE.size + 2 * W.pad)
            if not (made[b] and made[b].f:IsShown()) then
                place(b, wide, W.high, "TOPLEFT", f, "TOPLEFT", x * U, -W.y * U)
                page.Clear(b)
                plate(b, wide, W.high)
                if b.MenuArrowButton then
                    page.Fade(b.MenuArrowButton)
                    b.MenuArrowButton:EnableMouse(false)
                    undo[#undo + 1] = function() b.MenuArrowButton:EnableMouse(true) end
                end
            end
            hang(b, f, x, W.y, wide, W.high)
            made[b].f:SetWidth(wide * U)
            made[b].Say(b:GetText(), W.size)
            made[b].paint(nil, Passage.Lit(made[b]))
            x = x + wide + W.gap
        end
    end
    bar.overflow:Hide()
end

-- == A boss ==

local function lightRow(b)
    local o, v = made[b], ns.Windows.Values()
    if not (o.on and v) then return end
    local R, px = AT.row, ns.Geometry.Px(b, 1)
    local w, h = b:GetWidth() / px, b:GetHeight() / px
    local lean, out, lit, picked = h * C.button.lean, R.white * U / px, Passage.Lit(o), Passage.Lit(o.pick)
    local fill = Style.Toward(Style.Toward(v.button.color, C.button.lit, lit), v.tab.color, picked)
    Render.CellPaint(o.plate, w, h, lean, "plate", { color = fill, alpha = 1 }, { color = C.ink, alpha = 1, size = C.button.line })
    if picked > 0 then
        Render.CellPaint(o.white, w + 2 * out, h + 2 * out, lean, "plate", { color = C.white, alpha = picked }, { color = C.white, alpha = 1, size = 1 })
    else
        Render.CellAway(o.white)
    end
    Render.Paint(o.dots, C.ink, picked * R.shade)
    page.Letters(o.name, Style.Toward(v.controlText.color, Style.Letters(v.tab.color), picked))
end

local function makeRow(b)
    local R, D = AT.row, AT.row.dots
    local o = { white = Render.Cell(b, "BACKGROUND", -8), plate = Render.Cell(b, "BACKGROUND", -6), dots = Render.Solid(b, "BACKGROUND", -4), pick = {} }
    o.white.box:SetPoint("TOPLEFT", -R.white * U, R.white * U)
    o.white.box:SetPoint("BOTTOMRIGHT", R.white * U, -R.white * U)
    o.plate.box:SetAllPoints(b)
    o.dots:SetTexture(Media.COMIC.corner)
    hang(o.dots, b, D[1], R.high - D[2] - D[3], D[2], D[2])
    o.front = CreateFrame("Frame", nil, b)              -- Daylight UI gives a button's texts its own font
    o.front:SetAllPoints(b)
    o.name = Render.Text(o.front)
    o.name:SetJustifyH("LEFT")
    o.name:SetPoint("LEFT", b, "LEFT", R.text * U, 0)
    o.name:SetWidth(R.wide * U)
    made[b] = o
    for name, is in pairs({ OnEnter = true, OnLeave = false }) do
        b:HookScript(name, function() if o.on then Passage.Light(o, is, function() lightRow(b) end) end end)
    end
    b:HookScript("OnHide", function() Passage.Forget(o) end)
    return o
end

-- Row b as the game has just filled it.
local function row(b)
    if not (Boss.on and b.creature) then return end
    local o, R = made[b] or makeRow(b), AT.row
    if not o.on then
        o.on = true
        o.front:Show()
        o.dots:Show()
        undo[#undo + 1] = function()
            o.on, o.key = false, nil
            o.front:Hide()
            o.dots:Hide()
            for _, cell in ipairs({ o.white, o.plate }) do Render.CellAway(cell) end
            for _, key in ipairs({ o, o.pick }) do Passage.Forget(key) end
        end
        for _, key in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do page.Blank(b[key](b)) end
        page.Own(b)
        local P, t = R.picture, b.creature
        local crop = { t:GetTexCoord() }
        t:SetTexCoord(P.crop.left, P.crop.right, P.crop.top, P.crop.bottom)
        undo[#undo + 1] = function() t:SetTexCoord(unpack(crop)) end
        place(t, P.wide, P.high, "BOTTOMLEFT", b, "BOTTOMLEFT", P.x * U, P.y * U)
        place(b.DefeatedOverlay, nil, nil, "TOPRIGHT", b, "TOPRIGHT", -8 * U, -6 * U)
    end
    Render.Face(o.name, title(), R.size * U)
    o.name:SetText(b:GetText())
    local key = b.encounterID
    Passage.Light(o.pick, journal().encounterID == key, function() lightRow(b) end, o.key ~= key)
    o.key = key
    lightRow(b)
end

-- == Loot ==

local SECOND = { "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_HASTE_RATING_SHORT", "ITEM_MOD_MASTERY_RATING_SHORT", "ITEM_MOD_VERSATILITY" }
local FIRST = { "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_INTELLECT_SHORT" }

-- The names of what item link gives, the most first: its secondary stats, or with none its main ones.
local function gives(link)
    local stats = link and C_Item.GetItemStats(link)
    if not stats then return "" end
    for _, list in ipairs({ SECOND, FIRST }) do
        local has = {}
        for _, key in ipairs(list) do if stats[key] and rawget(_G, key) then has[#has + 1] = key end end
        table.sort(has, function(a, b) return stats[a] > stats[b] end)
        for i, key in ipairs(has) do has[i] = _G[key] end
        if #has > 0 then return table.concat(has, ", ") end
    end
    return ""
end

-- The game writes an item's name in its quality's color.
local function qualityOf(name)
    local hex = name and name:match("^|c(%x%x%x%x%x%x%x%x)")
    for q, c in pairs(ITEM_QUALITY_COLORS) do if hex and c.hex == "|c" .. hex then return q end end
end

local OWN = { "well", "rim", "sub", "level", "stats" }    -- PenUltimate UI's own on an item's card

local function item(b)
    b:SetHeight(AT.item.high * U)                   -- the game gives a row its own height as it fills it
    local I = AT.item
    local o = made[b]
    if not o then
        local x, y, s = I.at[1], I.at[2], I.icon
        o = Game.Card(b)
        made[b] = o
        o.well, o.rim = Render.Solid(b, "BACKGROUND", 4), Render.Solid(b, "BACKGROUND", 5)
        hang(o.well, b, x - I.rim, y - I.rim, s + 2 * I.rim, s + 2 * I.rim)
        hang(o.rim, b, x, y, s, s)
        for _, key in ipairs({ "sub", "level", "stats" }) do o[key] = Render.Text(b) end
        o.sub:SetPoint("LEFT", b, "LEFT", I.text * U, -I.sub * U)
        o.level:SetPoint("RIGHT", b, "RIGHT", -I.right * U, I.name * U)
        o.stats:SetPoint("RIGHT", b, "RIGHT", -I.right * U, -I.sub * U)
    end
    if not o.on then
        o.On(page)
        undo[#undo + 1] = function() for _, key in ipairs(OWN) do o[key]:Hide() end end
        for _, key in ipairs({ "bossTexture", "bosslessTexture", "IconBorder", "slot", "armorType", "boss" }) do page.Fade(b[key]) end
        local crop = { b.icon:GetTexCoord() }
        b.icon:SetTexCoord(unpack(Render.ICON_CROP))
        undo[#undo + 1] = function() b.icon:SetTexCoord(unpack(crop)) end
        local layer, sub = b.icon:GetDrawLayer()
        b.icon:SetDrawLayer("ARTWORK", 0)
        undo[#undo + 1] = function() b.icon:SetDrawLayer(layer, sub) end
        place(b.icon, I.icon - 4, I.icon - 4, "TOPLEFT", b, "TOPLEFT", (I.at[1] + 2) * U, -(I.at[2] + 2) * U)
        page.Face(b.name, strong(), 18, "LEFT")
        place(b.name, 440, 24, "LEFT", b, "LEFT", I.text * U, I.name * U)
    end
    local v, name = ns.Windows.Values(), b.name:GetText()
    local tone = Style.QUALITY[qualityOf(name)]
    if tone then b.name:SetText(Game.Plain(name)) end
    if tone or not o.tone then o.tone = tone or v.controlText.color end
    page.Letters(b.name, o.tone)
    local kind, armor, boss = b.slot:GetText() or "", b.armorType:GetText() or "", b.boss:IsShown() and b.boss:GetText()
    for key, size in pairs({ sub = 15, stats = 15 }) do Render.Face(o[key], body(), size * U) end
    Render.Face(o.level, title(), 20 * U)
    o.sub:SetText(kind .. (kind ~= "" and armor ~= "" and ", " or "") .. armor)
    o.level:SetText(b.link and C_Item.GetDetailedItemLevelInfo(b.link) or "")
    o.stats:SetText(boss or gives(b.link))
    for _, key in ipairs(OWN) do o[key]:Show() end
    for _, key in ipairs({ "sub", "stats" }) do page.Letters(o[key], Style.TRACKER.quiet) end
    page.Letters(o.level, v.controlText.color)
    Render.Paint(o.well, C.ink, 1)
    Render.Paint(o.rim, o.tone, 1)
    o.Paint()
end

-- What a group of loot is, over it.
local function divider(b)
    if not made[b] or not made[b].on then
        made[b] = { on = true }
        undo[#undo + 1] = function() made[b].on = false end
        page.Face(b.name, title(), 18, "LEFT")
        place(b.name, nil, nil, "BOTTOMLEFT", b, "BOTTOMLEFT", 0, 2 * U)
    end
    page.Letters(b.name, Style.Mix(ns.Windows.Values().tab.color, C.white, 0.35))
end

local function loot(b)
    if not Boss.on then return end
    if b.icon then item(b) else divider(b) end
end

local function layLoot()
    if not Boss.on then return end
    local f, B, over = journal(), AT.body, AT.item.over
    local box = f.encounter.info.LootContainer.ScrollBox
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", f, "TOPLEFT", (B.x - over) * U, -(B.y - over) * U)
    box:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", (B.x + B.wide + over) * U, over * U)
end

-- == Overview and abilities ==

-- The game's SimpleHTML h and the text of a section in PenUltimate UI's face. True the first time, for the game has measured it in its own.
local function html(h)
    if made[h] and made[h].on then return false end
    made[h] = { on = true }
    local back = Render.Html(h, body(), 16 * U, ns.Windows.Values().controlText.color)
    undo[#undo + 1] = function()
        made[h].on = false
        back()
    end
    return true
end

local function wordsOf(b)
    local v = ns.Windows.Values()
    page.Letters(b.title, v.controlText.color)
    page.Letters(b.expandedIcon, Style.TRACKER.quiet)
end

-- Section h: its button as a card, and its text on a dark ground under it. True the first time.
local function section(h)
    local b, v = h.button, ns.Windows.Values()
    local o = made[b]
    if not o then
        o = Game.Card(b, 3)                         -- the page it is in cuts off what is past its edges
        made[b] = o
    end
    local fresh = not o.on
    if fresh then
        page.Clear(b, { [b.abilityIcon] = true, [o.edge] = true, [o.ring] = true, [o.fill] = true })
        o.On(page)
        local high = b.title:GetHeight()
        b.title:SetHeight(24 * U)
        undo[#undo + 1] = function() b.title:SetHeight(high) end
        local crop = { b.abilityIcon:GetTexCoord() }
        b.abilityIcon:SetTexCoord(unpack(Render.ICON_CROP))
        undo[#undo + 1] = function() b.abilityIcon:SetTexCoord(unpack(crop)) end
        for _, k in ipairs({ b:GetChildren() }) do
            if k:GetName() == b:GetName() .. "Glow" then page.Clear(k) end
        end
        for _, t in ipairs({ b.portrait:GetRegions() }) do if t ~= b.portrait.icon then page.Blank(t) end end
        page.Face(b.title, title(), 17, "LEFT")
        page.Face(b.expandedIcon, title(), 18)
        page.Face(h.description, body(), 16, "LEFT")
        page.Blank(h.descriptionBGBottom)
        page.Blank(h.descriptionBG)
        h.descriptionBG:SetTexture(Media.WHITE)
    end
    Render.Face(b.title, title(), 17 * U)           -- the game gives a section its own font as it opens
    Render.Paint(h.descriptionBG, v.search.color, 0.6)
    page.Letters(h.description, v.controlText.color)
    wordsOf(b)
    o.Paint()
    return fresh
end

local relaying = false

local function sections()
    if not Boss.on or relaying then return end
    local e, fresh = journal().encounter, false
    for _, h in pairs(e.usedHeaders) do fresh = section(h) or fresh end
    for _, h in ipairs(e.overviewFrame.overviews) do section(h) end
    if not fresh then return end
    relaying = true
    EncounterJournal_ShiftHeaders(1)
    relaying = false
end

-- The game measures a text as it fills it, so a text in PenUltimate UI's face for the first time is filled again.
local function bullets(object, words, hidden)
    if not Boss.on or relaying then return end
    local fresh = html(object.Text)
    for _, b in ipairs(object:GetParent().Bullets or {}) do fresh = html(b.Text) or fresh end
    if not fresh then return end
    relaying = true
    EncounterJournal_SetBullets(object, words, hidden)
    relaying = false
end

local function scrolls(f, info)
    local B, S = AT.body, AT.scroll
    local e = f.encounter
    for _, key in ipairs({ "overviewScroll", "detailsScroll" }) do
        local s = info[key]
        page.Points(s, { "TOPLEFT", f, "TOPLEFT", (B.x - 3) * U, -(B.y - 3) * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (B.x + B.wide + 3) * U, B.foot * U })
        page.ScrollBar(s.ScrollBar, { "TOPLEFT", f, "TOPLEFT", S.x * U, -S.y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (S.x + S.wide) * U, B.foot * U })
        local child, wide = s.child, s.child:GetWidth()
        child:SetWidth(B.text * U)
        undo[#undo + 1] = function() child:SetWidth(wide) end
    end
    page.Face(e.infoFrame.description, body(), 16, "LEFT")
    page.Face(e.overviewFrame.loreDescription, body(), 16, "LEFT")
    page.Blank(e.overviewFrame.header)
    for _, fs in ipairs({ e.overviewFrame:GetRegions() }) do
        if fs:GetObjectType() == "FontString" and fs ~= e.overviewFrame.loreDescription then
            page.Face(fs, title(), 18, "LEFT")
            page.Points(fs, { "TOPLEFT", e.overviewFrame.loreDescription, "BOTTOMLEFT", 0, -14 * U })
            made[e.overviewFrame] = { name = fs }
        end
    end
end

-- == The place's own page, and the model ==

local function lore(f, e)
    local r, B, L = e.instance, AT.body, AT.lore
    local crop = { r.loreBG:GetTexCoord() }
    r.loreBG:SetTexCoord(L.crop.left, L.crop.right, L.crop.top, L.crop.bottom)
    undo[#undo + 1] = function() r.loreBG:SetTexCoord(unpack(crop)) end
    place(r.loreBG, B.wide, L.high, "TOPLEFT", f, "TOPLEFT", B.x * U, -B.y * U)
    for _, t in ipairs({ r.title, r.titleBG }) do page.Fade(t) end
    local text, y = r.LoreScrollingFont, B.y + L.high + L.gap
    page.Points(text, { "TOPLEFT", f, "TOPLEFT", B.x * U, -y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (B.x + B.text) * U, B.foot * U })
    page.Face(text:GetFontString(), body(), 17, "LEFT")
    page.ScrollBar(r.LoreScrollBar, { "TOPLEFT", f, "TOPLEFT", AT.scroll.x * U, -y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (AT.scroll.x + AT.scroll.wide) * U, B.foot * U })
    local b, M = r.mapButton, L.map
    page.Clear(b)
    place(b, M[1], M[2], "BOTTOMRIGHT", r.loreBG, "BOTTOMRIGHT", -M[3] * U, M[3] * U)
    plate(b, M[1], M[2])
    made[b].Say(ENCOUNTER_JOURNAL_SHOW_MAP, 16)
    if not made[r] then
        made[r] = { edge = Render.Solid(r, "BACKGROUND", -1) }
        hang(made[r].edge, f, B.x - 3, B.y - 3, B.wide + 6, L.high + 6)
    end
    made[r].edge:Show()
    undo[#undo + 1] = function() made[r].edge:Hide() end
end

local function model(f, m)
    local B = AT.body
    page.Points(m, { "TOPLEFT", f, "TOPLEFT", B.x * U, -B.y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (B.x + B.wide) * U, B.foot * U })
    page.Clear(m)
    page.Face(m.imageTitle, title(), 20)
end

-- == The page ==

local function makePane(e)
    pane = CreateFrame("Frame", nil, e)
    pane:SetFrameLevel(e:GetFrameLevel())
    for i, key in ipairs({ "ground", "line", "banner", "shade", "rule" }) do pane[key] = Render.Solid(pane, "BACKGROUND", i - 7) end
    pane.front = CreateFrame("Frame", nil, pane)
    pane.front:SetFrameLevel(pane:GetFrameLevel() + 6)
    pane.name = Render.Text(pane.front)
    pane.name:SetDrawLayer("OVERLAY", 7)
    pane.tag = Game.Tag(pane.front, pane.name, AT.banner.tag[3], 1)
end

local function layPane(f)
    local B, high = AT.banner, Guide.AT.high
    pane:SetAllPoints(f)
    pane.front:SetAllPoints(f)
    hang(pane.ground, f, 5, TOP, AT.pane - 5, high - TOP - 5)
    hang(pane.line, f, AT.pane, TOP, AT.line, high - TOP - 5)
    local x = AT.pane + AT.line
    for _, t in ipairs({ pane.banner, pane.shade }) do hang(t, f, x, TOP, Guide.AT.wide - x - 5, B.high) end
    pane.banner:SetTexCoord(B.crop.left, B.crop.right, B.crop.top, B.crop.bottom)
    hang(pane.rule, f, x, TOP + B.high, Guide.AT.wide - x - 5, AT.line)
    pane.tag.box:ClearAllPoints()
    pane.tag.box:SetPoint("TOPLEFT", f, "TOPLEFT", B.tag[1] * U, -B.tag[2] * U)
    pane.tag.Dress(page)
    pane:Show()
    undo[#undo + 1] = function() pane:Hide() end
end

local function chips(f, info)
    local list = {}
    for i, key in ipairs(TABS) do
        local b = info[key]
        list[i] = { b = b, o = made[b], word = b.tooltip or "", picked = info.tab == b:GetID() }
    end
    Game.Chips(f, AT.chips, list)
end

-- What the game has just opened: the picture, the tag, the chips and the way back.
local function follow()
    local f = journal()
    if not Boss.on then return end
    local info, name, _, _, _, picture = f.encounter.info, EJ_GetInstanceInfo()
    pane.banner:SetTexture(picture)
    local boss = f.encounterID and EJ_GetEncounterInfo(f.encounterID)
    pane.name:SetText(boss or name or "")
    pane.tag.Paint(C.gold)
    chips(f, info)
    layWay()
    layLoot()
    sections()
    Guide.Follow()
end

function Boss.name(f)
    if not f.encounter:IsShown() then return nil end
    local level = f.encounter.info.difficulty:IsShown() and DifficultyUtil.GetDifficultyName(EJ_GetDifficulty()) or nil
    return EJ_GetInstanceInfo(), level
end

function Boss.whole(f)
    local e = f.encounter
    local info, r = e and e.info, e and e.instance
    local loots = info and info.LootContainer
    if not (loots and loots.ScrollBox and loots.ScrollBox:GetView() and loots.ScrollBar and loots.filter and loots.slotFilter and loots.classClearFilter) then return false end
    for _, key in ipairs(TABS) do if not info[key] then return false end end
    return info.BossesScrollBox and info.BossesScrollBox:GetView() and info.BossesScrollBar and info.overviewScroll and info.detailsScroll and info.difficulty and info.model
        and r and r.loreBG and r.mapButton and r.LoreScrollingFont and r.LoreScrollBar and e.usedHeaders and e.overviewFrame and f.navBar and true or false
end

local function hooks(e, info)
    followed = true
    for _, name in ipairs({ "EncounterJournal_DisplayInstance", "EncounterJournal_DisplayEncounter", "EncounterJournal_SetTab", "NavBar_CheckLength" }) do
        hooksecurefunc(name, function(bar)
            if name ~= "NavBar_CheckLength" then follow() elseif bar == journal().navBar then layWay() end
        end)
    end
    hooksecurefunc("EncounterJournal_UpdateFilterString", layLoot)
    hooksecurefunc("EncounterJournal_ToggleHeaders", sections)
    hooksecurefunc("EncounterJournal_SetBullets", bullets)
    hooksecurefunc("EncounterJournal_UpdateButtonState", function(b) if Boss.on and made[b] then wordsOf(b) end end)
    ScrollUtil.AddInitializedFrameCallback(info.BossesScrollBox, function(_, b) row(b) end, Boss)
    ScrollUtil.AddInitializedFrameCallback(info.LootContainer.ScrollBox, function(_, b) loot(b) end, Boss)
end

local function again()
    local f = journal()
    if f.encounter:IsShown() and f.instanceID then EncounterJournal_Refresh() end
end

function Boss.dress(f)
    local e = f.encounter
    local info, B, S, L, R = e.info, AT.body, AT.scroll, AT.list, AT.row
    local loots = info.LootContainer
    undo[#undo + 1] = function()
        NavBar_CheckLength(f.navBar)
        again()
    end
    if not pane then makePane(e) end
    layPane(f)
    page.Clear(info)
    for _, r in ipairs({ info.encounterTitle, info.instanceTitle, info.instanceButton, loots.classClearFilter }) do page.Fade(r) end
    for _, r in ipairs({ info.instanceButton, loots.classClearFilter, (loots.classClearFilter:GetChildren()) }) do
        r:EnableMouse(false)
        undo[#undo + 1] = function() r:EnableMouse(true) end
    end
    page.Clear(f.navBar)
    for _, key in ipairs({ "InsetBorderBottom", "InsetBorderLeft", "InsetBorderRight", "InsetBorderBottomLeft", "InsetBorderBottomRight", "overlay" }) do
        if f.navBar[key] then page.Fade(f.navBar[key]) end
    end

    for _, key in ipairs(TABS) do
        local b = info[key]
        place(b, nil, nil, "LEFT", f, "TOPLEFT", 0, 0)
        page.Clear(b)
        plate(b, 1, AT.chips.high)
    end
    page.Dropdown(f, loots.filter, AT.class)
    page.Dropdown(f, loots.slotFilter, AT.slot)
    page.Dropdown(f, info.difficulty, AT.level)

    page.Points(info.BossesScrollBox, { "TOPLEFT", f, "TOPLEFT", L.x * U, -L.y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", L.right * U, L.foot * U })
    page.ScrollBar(info.BossesScrollBar, { "TOPLEFT", f, "TOPLEFT", L.scroll[1] * U, -(L.y + R.over) * U },
        { "BOTTOMRIGHT", f, "BOTTOMLEFT", (L.scroll[1] + L.scroll[2]) * U, B.foot * U })
    page.List(info.BossesScrollBox, R.high * U, { R.over, R.right, R.x, R.right, R.gap })

    page.Points(loots.ScrollBox, { "TOPLEFT", f, "TOPLEFT", 0, 0 })
    page.ScrollBar(loots.ScrollBar, { "TOPLEFT", f, "TOPLEFT", S.x * U, -S.y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (S.x + S.wide) * U, B.foot * U })
    local I = AT.item
    page.List(loots.ScrollBox, function(_, data) return (data.header and I.divider or I.high) * U end, { I.over, I.over, I.over, I.over, I.gap })

    scrolls(f, info)
    lore(f, e)
    model(f, info.model)
    if not followed then hooks(e, info) end
    again()
    follow()
end

function Boss.paint(v)
    local f = journal()
    local e = f.encounter
    local info = e.info
    Render.Paint(pane.ground, v.side.color, v.side.alpha)
    for _, t in ipairs({ pane.line, pane.rule, made[e.instance].edge }) do Render.Paint(t, C.ink, 1) end
    Render.Paint(pane.banner, C.white, 1)
    Render.Paint(pane.shade, C.ink, AT.banner.shade)
    for _, bar in ipairs({ info.BossesScrollBar, info.LootContainer.ScrollBar, info.overviewScroll.ScrollBar, info.detailsScroll.ScrollBar, e.instance.LoreScrollBar }) do page.PaintScroll(bar) end
    for _, fs in ipairs({ e.infoFrame.description, e.overviewFrame.loreDescription, e.instance.LoreScrollingFont:GetFontString(), info.model.imageTitle }) do page.Letters(fs, v.controlText.color) end
    local over = made[e.overviewFrame]
    if over then page.Letters(over.name, Style.Mix(v.tab.color, C.white, 0.35)) end
    made[e.instance.mapButton].paint(nil, 0)
    info.BossesScrollBox:ForEachFrame(row)
    info.LootContainer.ScrollBox:ForEachFrame(loot)
    follow()
end
