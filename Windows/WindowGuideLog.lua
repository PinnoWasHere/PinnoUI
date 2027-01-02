-- The Traveler's Log in retail's adventure guide, as Study 078 draws it: its kinds of activity on the left with how many each has, the month's points
-- on a bar with its rewards along it, and the activities as cards with their points on a leaning end.
--
-- The game sorts and fills the lists, counts the points and keeps every click.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local Game, Guide, C = ns.GamePage, ns.WindowGuide, Style.COMIC
local U, hang, page = Game.U, Game.Hang, Guide.page
local undo, place = page.undo, page.Place

local Log = {}
Guide.Log = Log
Guide.Add(Log)

-- In reference px from the window's top left (Study 078). pane: the left side's width, and the line beside it. kind: a row on the left. points: the
-- words over the bar. bar: the month's. reward: one on the bar, its picture, the line it hangs on and its tag. head: the open kind's name. task: a
-- card, one under another, its points' end at the top and foot, and its words' places.
local TOP = Guide.AT.head + Guide.AT.rule
local AT = { pane = 212, line = 4,
    kind = { x = 12, y = 73, wide = 188, high = 34, gap = 5, over = 4, text = 16, size = 17, count = 16, scroll = { 203, 6 }, foot = 14 },
    points = { x = 238, right = 1016, y = 83, size = 16, count = 21 }, bar = { 241, 121, 750, 30 },
    reward = { side = 40, inset = 5, line = { 4, 38 }, tag = { -24, 17, 14 } }, said = { 616, 136, 700 },
    head = { x = 238, y = 207, wide = 778, size = 18, rule = { 13, 3 } },
    list = { x = 241, y = 231, wide = 746, over = 5, foot = 5 }, scroll = { x = 1014, y = 227, wide = 9, foot = 14 },
    task = { high = 56, child = 48, gap = 10, top = 74, foot = 60, cut = 5, number = 35, points = 23, text = 92, name = 18, sub = 14, apart = 11, right = 19, count = 19,
        more = 26, room = 130, tag = { 15, 16 }, mark = 8 } }

local made = {}                                     -- PenUltimate UI's pieces, by the frame they are on
local pane                                          -- PenUltimate UI's own on the page
local followed = false
local counts, left = {}, 0                          -- how many activities each kind has, and the seconds left of the month

local function journal() return rawget(_G, "EncounterJournal") end
local function log() return journal().MonthlyActivitiesFrame end
local function title() return Media.FontFile(Style.TYPE.title.font) end
local function strong() return Media.WindowFile("strong") end
local function body() return Media.WindowFile("body") end
local function soft() return Style.Mix(ns.Windows.Values().tab.color, C.white, 0.35) end

function Log.Of(r) return made[r] end
function Log.Pane() return pane end
Log.AT = AT

-- == The kinds ==

local function lightKind(b)
    local o, v = made[b], ns.Windows.Values()
    if not (o.on and v) then return end
    local px, lit, picked = Geometry.Px(b, 1), Passage.Lit(o), Passage.Lit(o.pick)
    local w, h, seen = b:GetWidth() / px, b:GetHeight() / px, math.max(lit, picked)
    Render.CellPaint(o.cell, w, h, h * C.button.lean, "plate", { color = Style.Toward(C.button.lit, v.tab.color, picked), alpha = seen },
        { color = C.ink, alpha = seen, size = C.button.line })
    local on = Style.Letters(v.tab.color)
    page.Letters(o.name, Style.Toward(v.controlText.color, on, picked))
    page.Letters(o.count, Style.Toward(Style.TRACKER.quiet, on, picked))
end

local function pickKind(b, is, now)
    b.Label:SetAlpha(0)                             -- the game gives it a font, and with it a color
    Passage.Light(made[b].pick, is, function() lightKind(b) end, now)
    lightKind(b)
end

local function makeKind(b)
    local K = AT.kind
    local o = { cell = Render.Cell(b, "BACKGROUND", 2), pick = {}, front = CreateFrame("Frame", nil, b) }   -- Daylight UI gives a button's texts its own font
    o.cell.box:SetAllPoints(b)
    o.front:SetAllPoints(b)
    o.name, o.count = Render.Text(o.front), Render.Text(o.front)
    o.name:SetPoint("LEFT", b, "LEFT", K.text * U, 0)
    o.count:SetPoint("RIGHT", b, "RIGHT", -K.count * U, 0)
    o.name:SetPoint("RIGHT", o.count, "LEFT", -6 * U, 0)
    o.name:SetJustifyH("LEFT")
    o.name:SetWordWrap(false)
    made[b] = o
    for name, is in pairs({ OnEnter = true, OnLeave = false }) do
        b:HookScript(name, function() if o.on then Passage.Light(o, is, function() lightKind(b) end) end end)
    end
    b:HookScript("OnHide", function() Passage.Forget(o) end)
    hooksecurefunc(b, "UpdateStateInternal", function(_, is) if o.on then pickKind(b, is and true or false) end end)
    return o
end

-- Row b as the game has just filled it with data.
local function kind(b, data)
    if not Log.on then return end
    local o, K = made[b] or makeKind(b), AT.kind
    if not o.on then
        o.on = true
        o.front:Show()
        undo[#undo + 1] = function()
            o.on = false
            o.front:Hide()
            Render.CellAway(o.cell)
            for _, key in ipairs({ o, o.pick }) do Passage.Forget(key) end
        end
        page.Clear(b, { [b.LockIcon] = true, [o.cell.fill] = true })
        page.Fade(b.Label)
    end
    b:SetHeight(K.high * U)
    Render.Face(o.name, strong(), K.size * U)
    Render.Face(o.count, title(), K.count * U)
    o.name:SetText(data.filter)
    o.count:SetText(b.LockIcon:IsShown() and "" or counts[data.filter] or 0)
    pickKind(b, log().FilterList:GetFilterSetting() == data.filter, o.of ~= data.filter)
    o.of = data.filter
end

local function sayHead()
    local filter = log().FilterList:GetFilterSetting()
    pane.head:SetText(filter)
    pane.count:SetText(counts[filter] or 0)
end

-- An activity that takes another's place is in the list under it, so the first of each row counts.
local function count(activities)
    wipe(counts)
    for _, a in pairs(activities) do
        if a.supersedes == 0 then
            counts[ALL] = (counts[ALL] or 0) + 1
            for _, tag in pairs(a.tagNames) do counts[tag] = (counts[tag] or 0) + 1 end
        end
    end
    if not Log.on then return end
    sayHead()
    log().FilterList.ScrollBox:ForEachFrame(kind)
end

-- == The month's points ==

-- Reward r at its place on the bar, with points of the month's.
local function reward(r, points, now)
    local A, B, info = AT.reward, AT.bar, r.thresholdInfo
    made[r] = made[r] or Game.Prize(r, A)
    local o = made[r]
    local cash, thing = r.RewardCurrency, r.RewardItem
    if not o.on then
        o.On(page)
        page.Clear(r)
        for _, f in ipairs({ r.LineIncomplete, thing }) do page.Fade(f) end
        for _, t in ipairs({ cash:GetRegions() }) do if t:GetObjectType() == "Texture" then page.Blank(t) end end
        page.Fade(cash.Points)
        place(thing, A.side, A.side, "CENTER", r, "CENTER", 0, 0)
        page.Points(cash, { "TOPLEFT", r, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0 })
        now = true
    end
    cash.Points:SetAlpha(0)
    r:SetPoint("CENTER", r:GetParent(), "BOTTOMLEFT", info.requiredContributionAmount / log().thresholdMax * B[3] * U, B[4] / 2 * U)

    -- With a thing to win as well, the picture tells of it and the tag of the coins.

    local own = info.itemReward and true or false
    cash:ClearAllPoints()
    cash:SetPoint("TOPLEFT", own and o.tag.box or o.cell.box, "TOPLEFT", 0, 0)
    cash:SetPoint("BOTTOMRIGHT", o.tag.box, "BOTTOMRIGHT", 0, 0)
    local got = points >= info.requiredContributionAmount
    o.Say(own and C_Item.GetItemIconByID(info.itemReward) or Media.TENDER, got, got and "Earned" or info.requiredContributionAmount, now)
end

-- The month's bar and its rewards, at points. now: with no fade.
local function points(at, now)
    local m = log()
    local T, v = m.ThresholdContainer, ns.Windows.Values()
    if not (Log.on and v and m.thresholdMax) then return end
    for _, b in ipairs({ T.ThresholdBar, T.BonusThresholdBar }) do b:SetAlpha(0) end
    pane.bar:SetValue(at / m.thresholdMax)
    pane.bar:SetShown(not m.RestrictedText:IsShown())
    for _, r in ipairs(m.thresholdFrames) do reward(r, at, now) end
end

local function pointsNow()
    local T = log().ThresholdContainer
    return T.BonusThresholdBar:IsShown() and T.BonusThresholdBar:GetValue() or T.ThresholdBar:GetValue()
end

-- == An activity ==

local function makeTask(b)
    local K = AT.task
    local o = Game.Card(b)
    o.band, o.cut = Render.Unsnapped(Render.Solid(b, "BACKGROUND", 5)), Render.Unsnapped(Render.Solid(b, "BACKGROUND", 6))
    o.done = {}
    o.front = CreateFrame("Frame", nil, b)              -- Daylight UI gives a button's texts its own font
    o.front:SetAllPoints(b)
    for _, key in ipairs({ "number", "name", "sub", "count", "more", "word" }) do o[key] = Render.Text(o.front) end
    o.number:SetPoint("CENTER", b, "LEFT", K.number * U, 0)
    o.more:SetPoint("RIGHT", b, "RIGHT", -K.right * U, 0)
    for _, key in ipairs({ "name", "sub" }) do
        o[key]:SetJustifyH("LEFT")
        o[key]:SetWidth((AT.list.wide - K.text - K.room) * U)
    end
    o.name:SetMaxLines(2)
    o.sub:SetMaxLines(1)
    o.sub:SetPoint("LEFT", b, "LEFT", K.text * U, -K.apart * U)
    o.tag = Game.Tag(o.front, o.word, K.tag[2], 1)
    made[b] = o
    for _, key in ipairs({ "UpdateButtonState", "UpdateTracked" }) do hooksecurefunc(b, key, function() if o.on then Log.Task(b) end end) end
    return o
end

local function paintTask(b)
    local o, v, K = made[b], ns.Windows.Values(), AT.task
    if not (o.on and v) then return end
    local px = Geometry.Px(b, 1)
    local k, H, done = U / px, b:GetHeight() / px, Passage.Lit(o.done)
    o.Paint()
    if o.open then Render.Paint(o.ring, v.tab.color, 1) end
    Render.Quad(o.band, b, { { 0, 0 }, { 0, H }, { K.top * k, 0 }, { K.foot * k, H } }, px)
    local half = K.cut * k / 2
    Render.SoftQuad(o.cut, b, b:GetWidth() / px, H, { { K.top * k - half, 0 }, { K.top * k + half, 0 }, { K.foot * k + half, H }, { K.foot * k - half, H } }, px)
    local fill = o.worth and Style.Toward(C.gold, Style.GOOD, done) or v.button.color
    Render.Paint(o.band, fill, 1)
    Render.Paint(o.cut, C.ink, 1)
    page.Letters(o.number, Style.Letters(fill))
    page.Letters(o.name, o.over and v.quietText.color or Style.Toward(v.controlText.color, Style.TRACKER.quiet, done))
    page.Letters(o.count, v.controlText.color)
    page.Letters(o.more, Style.TRACKER.quiet)
end

local function dressTask(b, o)
    o.on = true
    o.On(page)
    local own = { o.front, o.band, o.cut }
    for _, r in ipairs(own) do r:Show() end
    undo[#undo + 1] = function()
        o.on, o.id = false, nil
        for _, r in ipairs(own) do r:Hide() end
        Passage.Forget(o.done)
    end
    for _, key in ipairs({ "Coin", "CheckmarkFlipbook" }) do if b[key] then page.Blank(b[key]) end end      -- the game's animations give them an opacity
    page.Clear(b, { [b.TrackingCheckmark] = true, [o.edge] = true, [o.ring] = true, [o.fill] = true, [o.band] = true, [o.cut] = true })
    page.Fade(b.Points)
    page.Fade(b.TextContainer)
    place(b.TrackingCheckmark, nil, nil, "RIGHT", o.count, "LEFT", -AT.task.mark * U, 0)
    o.tag.Dress(page)
end

-- Card b as the game has just filled it.
function Log.Task(b)
    local data = Log.on and b:GetData()
    if not data then return end
    local o, K = made[b] or makeTask(b), AT.task
    if not o.on then dressTask(b, o) end
    b:SetHeight((data.isChild and K.child or K.high) * U)
    b.Points:SetAlpha(0)                            -- the game gives it a font, and with it a color
    o.worth = not data.restricted and (data.completed or data.rewardAvailable)
    o.over = not data.completed and data.eventEndTime and GetServerTime() > data.eventEndTime
    o.open = b.NormalTexture:GetAtlas() == "activities-incomplete-active"
    Render.Face(o.number, title(), K.points * U)
    Render.Face(o.name, strong(), K.name * U)
    Render.Face(o.sub, body(), K.sub * U)
    Render.Face(o.count, title(), K.count * U)
    Render.Face(o.more, title(), K.points * U)
    o.number:SetText(o.worth and data.points or "")
    o.name:SetText(data.name)
    local when = b.TextContainer.ConditionsText:GetText() or ""
    o.sub:SetText(when)
    o.name:SetMaxLines(when == "" and 2 or 1)
    o.name:SetPoint("LEFT", b, "LEFT", K.text * U, when == "" and 0 or (K.apart - 2) * U)
    page.Letters(o.sub, data.areAllConditionsMet == false and not data.completed and Style.BAD or Style.TRACKER.quiet)

    -- One with others to come after it opens onto them.

    local shift = data.hasChild and K.more or 0
    o.more:SetText(data.hasChild and (b:GetElementData():IsCollapsed() and "+" or "-") or "")
    o.count:SetPoint("RIGHT", b, "RIGHT", -(K.right + shift) * U, 0)
    o.count:SetText(data.completed and "" or Game.Progress(data.requirementsList))
    o.word:SetText("Done")
    o.word:SetShown(data.completed)
    o.tag.box:SetPoint("RIGHT", b, "RIGHT", -(K.tag[1] + shift) * U, 0)
    o.tag.Paint(Style.GOOD)
    b.TrackingCheckmark:SetPoint("RIGHT", data.completed and o.tag.box or o.count, "LEFT", -K.mark * U, 0)
    Passage.Light(o.done, data.completed, function() paintTask(b) end, o.id ~= data.ID)
    o.id = data.ID
    paintTask(b)
end

-- == The page ==

local function makePane(m)
    pane = CreateFrame("Frame", nil, m)
    pane:SetAllPoints(m)
    pane:SetFrameLevel(m:GetFrameLevel())
    for i, key in ipairs({ "ground", "line", "rule" }) do pane[key] = Render.Solid(pane, "BACKGROUND", i - 7) end
    pane.head, pane.count = Render.Text(pane), Render.Text(pane)
    pane.bar = Render.Bar(m.ThresholdContainer)     -- it goes with the game's as every reward is earned
    pane.bar.back:SetAlpha(0)
    pane.bar:SetAllPoints(m.ThresholdContainer)
end

local function layPane(f)
    local H = AT.head
    hang(pane.ground, f, 5, TOP, AT.pane - 5, Guide.AT.high - TOP - 5)
    hang(pane.line, f, AT.pane, TOP, AT.line, Guide.AT.high - TOP - 5)
    hang(pane.rule, f, H.x, H.y + H.rule[1], H.wide, H.rule[2])
    pane.head:ClearAllPoints()
    pane.head:SetPoint("LEFT", f, "TOPLEFT", H.x * U, -H.y * U)
    pane.count:ClearAllPoints()
    pane.count:SetPoint("RIGHT", f, "TOPLEFT", (H.x + H.wide) * U, -H.y * U)
    Render.Face(pane.head, title(), H.size * U)
    Render.Face(pane.count, body(), 15 * U)
    for _, r in ipairs({ pane, pane.bar }) do r:Show() end
    undo[#undo + 1] = function() for _, r in ipairs({ pane, pane.bar }) do r:Hide() end end
    page.Bar(pane.bar)
end

local function lists(f, m)
    local K, L, S, T, F = AT.kind, AT.list, AT.scroll, AT.task, m.FilterList
    page.Clear(F)
    place(F, K.wide + 2 * K.over, Guide.AT.high - K.y - K.foot, "TOPLEFT", f, "TOPLEFT", (K.x - K.over) * U, -(K.y - K.over) * U)
    page.ScrollBar(F.ScrollBar, { "TOPLEFT", f, "TOPLEFT", K.scroll[1] * U, -K.y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (K.scroll[1] + K.scroll[2]) * U, K.foot * U })
    page.List(F.ScrollBox, K.high * U, { K.over, K.over, K.over, K.over, K.gap })()
    page.Points(m.ScrollBox, { "TOPLEFT", f, "TOPLEFT", (L.x - L.over) * U, -(L.y - L.over) * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (L.x + L.wide + L.over) * U, L.foot * U })
    page.ScrollBar(m.ScrollBar, { "TOPLEFT", f, "TOPLEFT", S.x * U, -S.y * U }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", (S.x + S.wide) * U, S.foot * U })
    page.List(m.ScrollBox, function(_, node) return (node:GetData().isChild and T.child or T.high) * U end, { L.over, L.over, L.over, L.over, T.gap })()
end

local function layPoints(f, m)
    local T, P, S = m.ThresholdContainer, AT.points, AT.said
    undo[#undo + 1] = function()
        for _, r in ipairs(m.thresholdFrames or {}) do
            r:SetPoint("CENTER", T, "BOTTOMLEFT", r.thresholdInfo.requiredContributionAmount * T:GetWidth() / m.thresholdMax, 0)
        end
    end
    place(T, AT.bar[3], AT.bar[4], "TOPLEFT", f, "TOPLEFT", AT.bar[1] * U, -AT.bar[2] * U)
    for _, t in ipairs({ T:GetRegions() }) do page.Blank(t) end     -- the game's animations give them an opacity
    for _, r in ipairs({ T.ThresholdBar, T.BonusThresholdBar, T.BarEnd }) do page.Fade(r) end
    local words = T.TextContainer
    page.Face(words.Points, body(), P.size, "LEFT")
    place(words.Points, nil, nil, "LEFT", f, "TOPLEFT", P.x * U, -P.y * U)
    page.Face(words.ProgressText, title(), P.count, "RIGHT")
    place(words.ProgressText, nil, nil, "RIGHT", f, "TOPLEFT", P.right * U, -P.y * U)
    for _, fs in ipairs({ m.BarComplete.AllRewardsCollectedText, m.BarComplete.PendingRewardsText, m.RestrictedText }) do
        page.Face(fs, title(), 20)
        place(fs, nil, nil, "CENTER", f, "TOPLEFT", S[1] * U, -S[2] * U)
    end
end

function Log.name(f)
    local m = f.MonthlyActivitiesFrame
    if not m:IsShown() then return nil end
    local days = math.floor(left / 86400)
    local rest = days > 1 and days .. " days left" or left > 0 and m.TimeLeftFormatter:Format(left) .. " left" or nil
    local month = m.HeaderContainer.Month:GetText() or ""
    return f.MonthlyActivitiesTab:GetText(), rest and month .. ", " .. rest or month
end

function Log.whole(f)
    local m = f.MonthlyActivitiesFrame
    local T, F = m and m.ThresholdContainer, m and m.FilterList
    if not (T and T.ThresholdBar and T.BonusThresholdBar and T.BarEnd and T.TextContainer) then return false end
    return F and F.ScrollBox and F.ScrollBox:GetView() and F.ScrollBar and F.GetFilterSetting and m.ScrollBox and m.ScrollBox:GetView() and m.ScrollBar and m.HeaderContainer
        and m.ThemeContainer and m.HelpButton and m.BarComplete and m.RestrictedText and true or false
end

local function hooks(m)
    followed = true
    ScrollUtil.AddInitializedFrameCallback(m.FilterList.ScrollBox, function(_, b, data) kind(b, data) end, Log)
    ScrollUtil.AddInitializedFrameCallback(m.ScrollBox, function(_, b) Log.Task(b) end, Log)
    hooksecurefunc(m, "SetActivities", function(_, activities) count(activities) end)
    hooksecurefunc(m, "SetCurrentPoints", function(_, at) points(at) end)
    hooksecurefunc(m, "UpdateTime", function(_, _, seconds)
        left = seconds
        Guide.Follow()
    end)
end

function Log.dress(f)
    local m = f.MonthlyActivitiesFrame
    undo[#undo + 1] = function() if m:IsShown() then m:UpdateActivities(ScrollBoxConstants.RetainScrollPosition) end end
    if not pane then makePane(m) end
    layPane(f)
    page.Clear(m)
    for _, r in ipairs({ m.HeaderContainer, m.ThemeContainer }) do page.Fade(r) end
    m.HelpButton:Hide()                             -- it stands over the title's tag
    undo[#undo + 1] = function() m.HelpButton:Show() end
    layPoints(f, m)
    if not followed then hooks(m) end
    lists(f, m)
    if m:IsShown() then m:UpdateActivities(ScrollBoxConstants.RetainScrollPosition) end
end

function Log.paint(v)
    local m = log()
    Render.Paint(pane.ground, v.side.color, v.side.alpha)
    for _, t in ipairs({ pane.line, pane.rule }) do Render.Paint(t, C.ink, 1) end
    page.Letters(pane.head, soft())
    page.Letters(pane.count, Style.TRACKER.quiet)
    page.PaintBar(pane.bar, v)
    local words, said = m.ThresholdContainer.TextContainer, m.BarComplete
    page.Letters(words.Points, Style.TRACKER.quiet)
    for _, fs in ipairs({ words.ProgressText, said.AllRewardsCollectedText, said.PendingRewardsText, m.RestrictedText }) do page.Letters(fs, v.controlText.color) end
    for _, bar in ipairs({ m.ScrollBar, m.FilterList.ScrollBar }) do page.PaintScroll(bar) end
    sayHead()
    m.FilterList.ScrollBox:ForEachFrame(kind)
    m.ScrollBox:ForEachFrame(Log.Task)
    if m.thresholdFrames then points(pointsNow(), true) end
end
