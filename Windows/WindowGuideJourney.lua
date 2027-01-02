-- One journey's page in retail's adventure guide, as Study 078 draws it: its symbol, name and words on the left of a strip in its faction's color
-- with its level on a star, how far along it is, seven of its levels in a row, and what the picked level and the next one give. An encounter's
-- (delves) has the game's picture of it on the strip, and the player's companion under the levels. WindowGuideOverview.lua is a journey's overview.
--
-- The game picks the levels, scrolls them and keeps every word, number and click. The page has a record of its own that goes back as another
-- of the window's opens.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local Game, Guide, C = ns.GamePage, ns.WindowGuide, Style.COMIC
local Journeys, U, hang = Guide.Journeys, Game.U, Game.Hang

local Journey = {}
Guide.Journey = Journey
Guide.Add(Journey)

local page = Game.New()
local undo, place = page.undo, page.Place

-- In reference px from the window's top left (Study 078). strip: the band under the header, where its dark side ends at the top and foot, and
-- its lines. star: its middle, its size and its number's. steps: a level's plate, its middle's height, the first one's middle, the distance
-- to the next, and the line between two. box: what a level gives, its rows and what is in one. MOST: as many rows as the game shows. encounter:
-- where an encounter's page differs, with its picture's left side on the strip and the companion's card. A level there has room for two rows,
-- and its tip names the rest.
local MOST = 4
local AT = { strip = { y = 119, high = 150, top = 560, foot = 524, line = 4 }, symbol = { 34, 147, 92 }, name = { 152, 167, 32, 350 }, about = { 152, 188, 16, 350 },
    star = { 812, 201, 124, 56 }, level = { 774, 139, 17 }, overview = { 846, 70, 110, 30, 16 }, skip = { 724, 70, 110 },
    heading = { 24, 297, 18 }, count = { 1010, 295, 17 }, bar = { 27, 313, 986, 20 },
    steps = { shown = 7, across = Guide.AT.wide, wide = 64, high = 44, y = 391, x = 60, room = 10, white = 3, size = 28, line = { 28, 10, 4 } },
    box = { x = 27, y = 447, wide = 482, gap = 22, head = 32, rule = 3, edge = 3, title = { 14, 16, 19 }, tag = { 10, 4, 16 } },
    row = { y = 38, high = 58, icon = { 14, 5, 48 }, words = 78, name = { 20, 17 }, kind = { 41, 15 } },
    encounter = { name = { 34, 180, 32, 460 }, about = { 34, 205, 16, 440 }, star = 680, most = 2, picture = { 780, 744 },
        heading = { 24, 574, 992 }, card = { 27, 603, 986, 86, 640 }, icon = { 19, 12, 62 }, words = { 103, 42, 22 }, open = { 817, 27, 146, 34, 17 } } }

-- The part of the game's encounter button that is on the strip, as shares of the button.
local PICTURE = { left = 0.5, right = 0.95, top = 0.17, bottom = 0.72 }

local steps = Game.Steps(page, AT.steps)

local pane                                          -- PenUltimate UI's pieces on the page
local mate                                          -- and those on the companion's button
local hidden = {}                                   -- the game's cards out of sight
local followed, dressed, settling = false, nil, false      -- dressed: the game's row of levels on the page as it is dressed

local function journal() return rawget(_G, "EncounterJournal") end
local function progress() return journal().JourneysFrame.JourneyProgress end
local function title() return Media.FontFile(Style.TYPE.title.font) end
local function strong() return Media.WindowFile("strong") end
local function body() return Media.WindowFile("body") end

function Journey.Pane() return dressed and pane or nil end
Journey.AT = AT

-- == The strip ==

-- The strip on frame host with a journey's symbol or picture on it, and its level on a star. Lay(f, record, x, picture) puts it in window f, on
-- the page of that record, with the star's middle x reference px from the left. picture: where the game's picture of the journey starts at the
-- strip's top and foot, in place of a symbol. Paint(data) colors it by journey data.
function Journey.Band(host)
    local o, star = {}, { unpack(AT.star) }
    o.strip = CreateFrame("Frame", nil, host)
    o.dark = Render.Solid(host, "BACKGROUND", -8)
    o.field = Journeys.Field(host, -7)
    for i, key in ipairs({ "picture", "cut", "top", "foot" }) do o[key] = Render.Solid(host, "BACKGROUND", i - 5) end
    for _, key in ipairs({ "picture", "cut" }) do Render.Unsnapped(o[key]) end
    o.symbol = Journeys.Plate(host, Render.Solid(host, "ARTWORK", 0), -4)
    o.star = Game.Star(host, star)
    o.word = Render.Text(host)
    o.tag = Game.Tag(host, o.word, AT.level[3], 1)

    function o.Lay(f, record, x, picture)
        local S, I, wide = AT.strip, AT.symbol, Guide.AT.wide - 10
        o.at, star[1] = picture, x
        hang(o.strip, f, 5, S.y, wide, S.high)
        hang(o.dark, f, 5, S.y, wide, S.high)
        hang(o.top, f, 5, S.y - S.line, wide, S.line)
        hang(o.foot, f, 5, S.y + S.high, wide, S.line)
        o.symbol.white.box:ClearAllPoints()
        o.symbol.white.box:SetPoint("TOPLEFT", f, "TOPLEFT", I[1] * U, -I[2] * U)
        o.star.Place(f)
        o.tag.box:ClearAllPoints()
        o.tag.box:SetPoint("TOPLEFT", f, "TOPLEFT", (x + AT.level[1] - AT.star[1]) * U, -AT.level[2] * U)
        o.tag.Dress(record)
    end

    function o.Paint(data)
        local c, S, wide, P = Journeys.Tone(data), AT.strip, Guide.AT.wide - 10, o.at
        Render.Paint(o.dark, ns.Windows.Values().search.color, 1)
        Journeys.FieldPaint(o.field, o.strip, wide, S.high, S.top - 5, S.foot - 5, c, true)
        for _, key in ipairs({ "top", "foot" }) do Render.Paint(o[key], C.ink, 1) end
        for _, key in ipairs({ "picture", "cut" }) do o[key]:SetShown(P ~= nil) end
        o.symbol.art:SetShown(P == nil)
        if P then
            local k = U / Geometry.Px(o.strip, 1)
            Journeys.PlateAway(o.symbol)
            Game.Slant(o.picture, o.strip, ("ui-journeys-%s-button"):format(data.textureKit), PICTURE, S.high, P[1], P[2], wide, wide)
            Render.Stroke(o.cut, o.strip, { P[1] * k, 0 }, { P[2] * k, S.high * k }, Journeys.AT.divide * k, Journeys.AT.divide * k, U / k)
            Render.Paint(o.cut, C.ink, 1)
        else
            o.symbol.art:SetAtlas(("majorfactions_icons_%s512"):format(data.textureKit))
            Journeys.PlatePaint(o.symbol, AT.symbol[3], Style.Mix(c, C.ink, 0.75), 13)
        end

        -- A locked one has no level yet. After the last level the rewards count on.

        local more = data.renownLevel == data.maxLevel and data.paragonInfo
        o.star.Say(data.isUnlocked and data.renownLevel + (more and more.level or 0) or nil)
        o.word:SetShown(data.isUnlocked)
        o.word:SetText(LEVEL)
        o.tag.Paint(C.paper)
    end
    return o
end

-- == What a level gives ==

local KINDS = { "ITEM", "SPELL", "MOUNT", "TRANSMOG", "TRANSMOGSET", "ILLUSION", "TITLE", "FOLLOWER" }
local PLAIN = { "Item", "Spell", "Mount", "Appearance", "Appearance set", "Illusion", "Title", "Companion", "Currency" }

-- What kind of thing reward is: the game's own word where it has one, an item's type, or a plain word.
local function kindOf(reward, form)
    form = form or KINDS[reward.rewardType] and rawget(_G, "RENOWN_REWARD_" .. KINDS[reward.rewardType] .. "_NAME_FORMAT")
    local word = form and Game.Plain(form):gsub("%%s", ""):gsub("^[%s:%-]+", ""):gsub("[%s:%-]+$", "") or ""
    if word ~= "" then return word end
    local group, kind, _
    if reward.itemID then _, group, kind = C_Item.GetItemInfoInstant(reward.itemID) end
    return kind and kind ~= "" and kind or group or PLAIN[reward.rewardType] or ""
end

local function tip(r)
    local reward = r.reward
    if not reward then return end
    local _, name, _, words = RenownRewardUtil.GetUnformattedRenownRewardInfo(reward, function() end)
    GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
    GameTooltip_SetTitle(GameTooltip, name or "")
    if reward.isAccountUnlock then GameTooltip_AddColoredLine(GameTooltip, RENOWN_REWARD_ACCOUNT_UNLOCK_LABEL, ACCOUNT_WIDE_FONT_COLOR, false) end
    if words then
        GameTooltip_AddBlankLineToTooltip(GameTooltip)
        GameTooltip_AddNormalLine(GameTooltip, words)
    end
    local state = reward.isCollected and JOURNEYS_KNOWN_ITEM or r.waits and JOURNEYS_UNCLAIMED_ITEM
    if state then
        GameTooltip_AddBlankLineToTooltip(GameTooltip)
        GameTooltip_AddColoredLine(GameTooltip, state, r.waits and LIGHTBLUE_FONT_COLOR or ERROR_COLOR, false)
    end
    GameTooltip:Show()
end

local function makeRow(box, i)
    local R = AT.row
    local r = CreateFrame("Frame", nil, box)
    hang(r, box, 0, R.y + (i - 1) * R.high, AT.box.wide, R.high)
    r.shade = Render.Solid(r, "BACKGROUND", 4)
    r.shade:SetAllPoints(r)
    r.well, r.rim = Render.Solid(r, "BORDER", 1), Render.Solid(r, "BORDER", 2)
    local x, y, s = R.icon[1], R.icon[2], R.icon[3]
    hang(r.well, r, x, y, s, s)
    hang(r.rim, r, x + 3, y + 3, s - 6, s - 6)
    r.icon = Render.Icon(r, "ARTWORK")
    hang(r.icon, r, x + 5, y + 5, s - 10, s - 10)
    for _, key in ipairs({ "name", "kind" }) do
        r[key] = Render.Text(r)
        r[key]:SetPoint("LEFT", r, "TOPLEFT", R.words * U, -R[key][1] * U)
        r[key]:SetWidth((AT.box.wide - R.words - 12) * U)
        r[key]:SetJustifyH("LEFT")
        r[key]:SetWordWrap(false)
    end
    r:EnableMouse(true)
    r:SetScript("OnEnter", tip)
    r:SetScript("OnLeave", function() if GameTooltip:GetOwner() == r then GameTooltip_Hide() end end)
    return r
end

local function makeBox(i)
    local B = AT.box
    local b = Game.Box(pane, B)
    b.x = B.x + (i - 1) * (B.wide + B.gap)
    b.tag = Game.Tag(b, b.state, B.tag[3], 1)
    b.tag.box:SetPoint("TOPRIGHT", b, "TOPRIGHT", -B.tag[1] * U, -B.tag[2] * U)
    b.rows = {}
    return b
end

-- Box b with what level gives. have: the level the player has. rows: how many rows it is high, and has at most. left: what is missing to the next level.
local function fillBox(b, level, have, rows, left)
    local v, B, R, info = ns.Windows.Values(), AT.box, AT.row, progress().renownLevelsInfo[level]
    if b.level and b.level ~= level then Passage.In(b) end
    b.level = level
    hang(b, journal(), b.x, B.y, B.wide, R.y + rows * R.high)
    b.Paint(v)
    b.title:SetText(LEVEL .. " " .. level)
    local earned = level <= have
    b.state:SetText(earned and "Earned" or BreakUpLargeNumbers(left) .. " to go")
    b.state:SetShown(earned or level == have + 1)
    b.tag.Paint(earned and Style.GOOD or C.button.fill)
    for i = 1, MOST do
        local reward = i <= rows and info.rewardInfo[i] or nil
        local r = b.rows[i]
        if reward and not r then
            r = makeRow(b, i)
            b.rows[i] = r
        end
        if r then r:SetShown(reward ~= nil) end
        if reward then
            local icon, name, form = RenownRewardUtil.GetUnformattedRenownRewardInfo(reward, function() Journey.Follow() end)
            r.reward, r.waits = reward, earned and reward.isCollected == false
            Render.SetIcon(r.icon, icon)
            r.icon:SetShown(icon ~= nil)
            Render.Face(r.name, strong(), R.name[2] * U)
            Render.Face(r.kind, body(), R.kind[2] * U)
            r.name:SetText(Game.Plain(name or ""))
            r.kind:SetText(r.waits and JOURNEYS_UNCLAIMED_ITEM or kindOf(reward, form))
            page.Letters(r.name, v.controlText.color)
            page.Letters(r.kind, r.waits and C.gold or Style.TRACKER.quiet)
            Render.Paint(r.shade, C.ink, i % 2 == 0 and 0.22 or 0)
            Render.Paint(r.well, C.ink, 1)
            Render.Paint(r.rim, earned and C.gold or C.ink, 1)
        end
    end
end

-- == The page ==

local TRACKS = { "RenownTrackFrame", "EncounterRewardProgressFrame" }

local TEXTS = { "about", "heading", "count" }

local function makePane(p)
    pane = CreateFrame("Frame", nil, p)
    pane:SetAllPoints(p)
    pane:SetFrameLevel(p:GetFrameLevel())
    pane.band = Journey.Band(pane)
    for _, key in ipairs(TEXTS) do pane[key] = Render.Text(pane) end
    pane.about:SetJustifyH("LEFT")
    pane.about:SetJustifyV("TOP")
    pane.about:SetMaxLines(3)
    pane.bar = Render.Bar(pane)
    pane.bar.back:SetAlpha(0)
    pane.boxes = { makeBox(1), makeBox(2) }
end

-- E: AT.encounter on an encounter's page.
local function layPane(f, E)
    local about = (E or AT).about
    pane.about:SetWidth(about[4] * U)
    local at = { about = { "TOPLEFT", about }, heading = { "LEFT", AT.heading }, count = { "RIGHT", AT.count } }
    for key, a in pairs(at) do
        pane[key]:ClearAllPoints()
        pane[key]:SetPoint(a[1], f, "TOPLEFT", a[2][1] * U, -a[2][2] * U)
    end
    hang(pane.bar, f, AT.bar[1], AT.bar[2], AT.bar[3], AT.bar[4])
    Render.Face(pane.about, body(), AT.about[3] * U)
    Render.Face(pane.heading, title(), AT.heading[3] * U)
    Render.Face(pane.count, title(), AT.count[3] * U)
    pane:Show()
    undo[#undo + 1] = function() pane:Hide() end
    page.Bar(pane.bar)
    pane.band.Lay(f, page, E and E.star or AT.star[1], E and E.picture)
    for _, b in ipairs(pane.boxes) do b.tag.Dress(page) end
end

-- What comes after the last level needs room.
local function layTrack(f, track)
    steps.Lay(f, track)
    local more = track.ClipFrame.ParagonLevelFrame
    page.Clear(more, { [more.Icon] = true })
    page.Face(more.Label, strong(), 15, "LEFT")
    page.Face(more.Level, title(), 20)
end

-- == The companion of an encounter ==

local function makeMate(b)
    local E = AT.encounter
    mate = { heading = Game.Heading(pane), card = Game.Card(b), front = CreateFrame("Frame", nil, b), open = Game.Plate(b, E.open[3], E.open[4], nil, "main") }
    mate.front:SetAllPoints(b)
    mate.name = Render.Text(mate.front)
    mate.name:SetPoint("LEFT", b, "TOPLEFT", E.words[1] * U, -E.words[2] * U)
    mate.icon = Journeys.Plate(b, b.Icon, -4)
    mate.icon.white.box:SetPoint("TOPLEFT", b, "TOPLEFT", E.icon[1] * U, -E.icon[2] * U)
    mate.open.f:ClearAllPoints()
    mate.open.f:SetPoint("TOPLEFT", b, "TOPLEFT", E.open[1] * U, -E.open[2] * U)
    hooksecurefunc(b, "UpdateHighlightForState", function() if mate.on then Journeys.Hush(b) end end)
end

local function layMate(f, p)
    local E, b = AT.encounter, p.DelvesCompanionConfigurationFrame.CompanionConfigBtn
    if not mate then makeMate(b) end
    mate.on = true
    for _, r in ipairs({ mate.front, mate.open.f }) do r:Show() end
    undo[#undo + 1] = function()
        mate.on = false
        for _, r in ipairs({ mate.front, mate.open.f }) do r:Hide() end
        Journeys.PlateAway(mate.icon)
    end
    mate.heading.On(page)
    mate.card.On(page)
    page.Own(b)
    Journeys.Hush(b, page)
    page.Place(b, E.card[3], E.card[4], "TOPLEFT", f, "TOPLEFT", E.card[1] * U, -E.card[2] * U)
    page.Place(b.Icon, E.icon[3], E.icon[3], "CENTER", mate.icon.white.box, "CENTER", 0, 0)
    for _, r in ipairs({ b.IconBorder, b.CompanionName }) do page.Fade(r) end
    mate.open.Say("Set up", E.open[5])
end

-- rows: how many rows the boxes over it are high.
local function paintMate(p, v, rows)
    local E, b = AT.encounter, p.DelvesCompanionConfigurationFrame.CompanionConfigBtn
    local has, f = p.majorFactionData.playerCompanionID ~= nil and b:IsVisible(), journal()
    local y = math.min(E.card[2] + (rows - 1) * AT.row.high, E.card[5])
    b:SetAlpha(has and 1 or 0)
    b:EnableMouse(has)
    mate.heading.Shown(has)
    if not has then return end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", f, "TOPLEFT", E.card[1] * U, -y * U)
    mate.heading.Place(f, E.heading[1], y + E.heading[2] - E.card[2], E.heading[3])
    mate.heading.Say("Your companion")
    mate.heading.Paint(v)
    Render.Face(mate.name, title(), E.words[3] * U)
    mate.name:SetText(b.CompanionName:GetText())
    page.Letters(mate.name, v.controlText.color)
    Journeys.PlatePaint(mate.icon, E.icon[3], v.search.color, 8)
    mate.card.Paint()
    mate.open.paint(nil, Passage.Lit(mate.open))
end

local function dress(f, p)
    local E = not p.majorFactionData.isRenownJourney and AT.encounter or nil
    local O, K, N = AT.overview, AT.skip, (E or AT).name
    dressed = p.track
    undo[#undo + 1] = function()
        p:SetupRewardTrack()
        p:SelectLevel(math.min(p.displayLevel + 1, p.maxLevel), true)
    end
    if not pane then makePane(p) end
    layPane(f, E)
    page.Face(p.JourneyName, title(), N[3], "LEFT")
    place(p.JourneyName, N[4], 40, "LEFT", f, "TOPLEFT", N[1] * U, -N[2] * U)
    for _, key in ipairs({ "DividerTexture", "DividerGlowTexture" }) do page.Blank(p[key]) end
    for _, r in ipairs({ p.ProgressDetailsFrame, p.DelveRewardProgressBar }) do page.Fade(r) end
    place(p.LockedStateFrame, 360, 25, "CENTER", f, "TOPLEFT", (E and E.star or AT.star[1]) * U, -AT.star[2] * U)
    page.Face(p.LockedStateFrame.JourneyLockedText, title(), 20)
    ns.Daylight.Controls.DressButton(p.OverviewBtn)
    page.Button(p.OverviewBtn, O[3], O[4], nil, false, O[5], "TOPLEFT", f, "TOPLEFT", O[1] * U, -O[2] * U)
    page.Button(p.LevelSkipButton, K[3], O[4], nil, true, O[5], "TOPLEFT", f, "TOPLEFT", K[1] * U, -K[2] * U)
    layTrack(f, dressed)
    if E then layMate(f, p) end
    p:SetupRewardTrack()
end

-- The game's cards of the picked level: PenUltimate UI's boxes say what is on them.
local function hideCards(p)
    for r in p.rewardPool:EnumerateActive() do
        if not hidden[r] then
            hidden[r] = {}
            page.Fade(r)
            r:EnableMouse(false)
            undo[#undo + 1] = function()
                hidden[r] = nil
                r:EnableMouse(true)
            end
        end
    end
end

local function paint()
    local p, v = progress(), ns.Windows.Values()
    local data = p.majorFactionData
    if not v then return end
    local c, locked, E = Journeys.Tone(data), not data.isUnlocked, not data.isRenownJourney and AT.encounter or nil
    local track, last = p.track, data.maxLevel
    local have, share = locked and 0 or p.displayLevel, locked and 0 or Journeys.Share(data)
    local more = data.renownLevel == last and data.paragonInfo or nil

    pane.band.Paint(data)
    page.Letters(p.JourneyName, v.controlText.color)
    pane.about:SetText(data.description or "")
    page.Letters(pane.about, Style.TRACKER.quiet)
    page.Letters(p.LockedStateFrame.JourneyLockedText, v.controlText.color)

    local need = more and more.threshold or data.renownLevelThreshold
    local got = more and more.value - more.threshold * more.level or data.renownReputationEarned
    local on = data.renownLevel < last
    pane.heading:SetText(REWARDS)
    page.Letters(pane.heading, Style.Mix(v.tab.color, C.white, 0.35))
    pane.count:SetShown(not locked)
    pane.count:SetText(not on and not more and JOURNEYS_MAX_LEVEL_LABEL
        or ("%s / %s"):format(BreakUpLargeNumbers(got), BreakUpLargeNumbers(need)) .. (on and (" to level %d"):format(data.renownLevel + 1) or ""))
    page.Letters(pane.count, v.controlText.color)
    pane.bar:SetValue(share)
    page.PaintBar(pane.bar, v, c)

    local at = track.selectedIndex or 1
    steps.Paint(track, have, on and share or 0, last, track.ClipFrame.ParagonLevelFrame:IsShown())
    page.PaintButton(p.LevelSkipButton)
    page.PaintButton(p.OverviewBtn)
    page.Letters(track.ClipFrame.ParagonLevelFrame.Label, v.controlText.color)
    page.Letters(track.ClipFrame.ParagonLevelFrame.Level, C.gold)

    local first = math.max(math.min(at, last - 1), 1)
    local info = p.renownLevelsInfo
    local rows = math.max(1, math.min(E and E.most or MOST, math.max(#info[first].rewardInfo, info[first + 1] and #info[first + 1].rewardInfo or 0)))
    for i, b in ipairs(pane.boxes) do
        local level = first + i - 1
        b:SetShown(info[level] ~= nil)
        if info[level] then fillBox(b, level, have, rows, math.max(need - got, 0)) end
    end
    hideCards(p)
    if E then paintMate(p, v, rows) end
end

local function away()
    if not dressed then return end
    dressed = nil
    settling = true
    page.Back()
    settling = false
end

-- The page as the game's has it now, in the drawing while a journey is open. moved: the game has just filled it, and its row stands at the level after
-- the player's.
function Journey.Follow(moved)
    if settling then return end
    local f = journal()
    local p = progress()
    local data = p.majorFactionData
    if not (Journey.on and p:IsShown() and data and data.factionID and p.renownLevelsInfo) then return away() end
    if dressed ~= p.track then away() end
    settling = true
    local fresh = not dressed
    if fresh then dress(f, p) end
    if fresh or moved then p:SelectLevel(p.isLocked and 1 or p.displayLevel, true) end
    settling = false
    paint()
end

function Journey.name(f)
    if not Guide.InJourney() then return nil end
    local j = f.JourneysFrame
    local data = j.JourneyProgress:IsShown() and j.JourneyProgress.majorFactionData or j.JourneyOverview.majorFactionData
    return f.JourneysTab:GetText(), data and data.name
end

function Journey.whole(f)
    local p = Journeys.on and f.JourneysFrame.JourneyProgress
    local button = p and p.DelvesCompanionConfigurationFrame and p.DelvesCompanionConfigurationFrame.CompanionConfigBtn
    if not (button and button.Icon and button.IconBorder and button.CompanionName and button.UpdateHighlightForState) then return false end
    for _, key in ipairs({ "LockedStateFrame", "OverviewBtn", "LevelSkipButton", "rewardPool", "JourneyName", "ProgressDetailsFrame", "DelveRewardProgressBar" }) do
        if not p[key] then return false end
    end
    for _, key in ipairs(TRACKS) do
        local track = p[key]
        if not (track and steps.Whole(track) and track.ClipFrame.ParagonLevelFrame) then return false end
    end
    return true
end

function Journey.dress(f)
    if followed then return end
    followed = true
    local p = f.JourneysFrame.JourneyProgress
    hooksecurefunc(p, "Refresh", function() Journey.Follow(true) end)
    hooksecurefunc(p, "OnTrackUpdate", function() if dressed then Journey.Follow() end end)
    for _, key in ipairs(TRACKS) do hooksecurefunc(p[key], "SetSelection", steps.Seat) end
    p:HookScript("OnHide", function() Journey.Follow() end)
end

function Journey.paint() Journey.Follow() end

-- The windows' look goes, and this page with it.
function Journey.away() away() end
