-- The Endeavors page of retail's housing dashboard, as Study 078 draws it: the neighborhood's endeavor with how long it has left, its progress on a
-- bar with the rewards along it, its tasks in one box and who did what in another.
--
-- The game sorts and fills the lists, moves the bar and keeps every click and tooltip. Its log names no classes, so the names in it have the
-- text's color but for the player's own.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local Game, Housing, C = ns.GamePage, ns.WindowHousing, Style.COMIC
local U, hang, page = Game.U, Game.Hang, Housing.page
local undo, place = page.undo, page.Place

local Work = {}
Housing.Work = Work
Housing.Add(Work)

-- In reference px from the window's top left (Study 078). time: the tag's right end, its middle and its words' size. bonus: what the game says of
-- a neighborhood group. bar: the endeavor's, with its number. reward: Game.Prize, and how far the last one stands in from the bar's end. tasks and
-- log: the two boxes. row: a task, row by row, its pieces' places and their words' sizes. entry: a line of the log. other: another
-- neighborhood's endeavor, its words' middle and its button.
local BOX = { y = 281, high = 432, head = 32, rule = 3, edge = 3, title = { 14, 16, 19 } }
local function box(x, wide) return setmetatable({ x = x, wide = wide }, { __index = BOX }) end
local AT = { name = { 27, 137, 30, 640 }, about = { 27, 161, 16, 640 }, time = { 1012, 137, 18 }, bonus = { 1012, 172, 14, 320 },
    bar = { 27, 201, 986, 32 }, points = { 14, 19 }, reward = { side = 44, inset = 5, line = { 4, 40 }, tag = { -28, 20, 14 }, last = 26 },
    tasks = box(27, 594), log = box(643, 370), count = 15, scroll = { 14, 42, 8, 8 },
    row = { high = 63, child = 50, tag = { 18, 18, 30 }, words = 92, name = 18, right = 42, count = 18, done = { 36, 16 }, more = 22, room = 170, mark = 8, pick = { 2, 4, 22, 54 } },
    entry = { high = 63, x = 16, name = { 21, 17 }, task = { 43, 15 }, right = 14, amount = 18, room = 80 },
    other = { 520, 450, 20, 240, 38, 20 } }

local CHECK = "activities-icon-checkmark-small-yellow"  -- the game's, by a task the player follows

local made = {}                                     -- PenUltimate UI's pieces, by the frame they are on
local pane                                          -- PenUltimate UI's own on the page
local followed = false

local function dashboard() return rawget(_G, "HousingDashboardFrame") end
local function frame() return dashboard().HouseInfoContent.ContentFrame.InitiativesFrame end
local function title() return Media.FontFile(Style.TYPE.title.font) end
local function strong() return Media.WindowFile("strong") end
local function body() return Media.WindowFile("body") end

function Work.Of(r) return made[r] end
function Work.Pane() return pane end
Work.AT = AT

-- == The bar ==

-- Reward r at its place on the bar, with points of the endeavor's.
local function reward(p, r, points, now)
    local A, B, need, own = AT.reward, AT.bar, r.thresholdInfo.requiredContributionAmount, r.Reward
    if not made[r] then
        made[r] = Game.Prize(r, A)
        hooksecurefunc(own.Icon, "SetTexture", function() if made[r].on then Work.Points() end end)      -- it comes a moment later
    end
    local o = made[r]
    if not o.on then
        o.On(page)
        ns.Daylight.Controls.DressItem(own)
        for _, f in ipairs({ r, own }) do
            for _, t in ipairs({ f:GetRegions() }) do
                page.Fade(t)
                if t ~= own.Icon then page.Blank(t) end         -- the game's animations give them an opacity
            end
        end
        for _, f in ipairs({ own:GetChildren() }) do page.Fade(f) end
        place(r, A.side, A.side, "CENTER", p.InitiativeSetFrame.ProgressBar, "LEFT", 0, 0)
        now = true
    end
    r:SetPoint("CENTER", p.InitiativeSetFrame.ProgressBar, "LEFT", math.min(need / p.thresholdMax * B[3], B[3] - A.last) * U, 0)
    local got = points >= need
    o.Say(own.Icon:GetTexture(), got, got and "Earned" or nil, now)
end

-- The bar and its rewards as they stand. now: with no fade.
function Work.Points(now)
    local p, v = frame(), ns.Windows.Values()
    if not (Work.on and v and p.thresholdMax and p.thresholdMax > 0) then return end
    local at = p.InitiativeSetFrame.ProgressBar:GetValue()
    pane.bar:SetValue(at / p.thresholdMax)
    pane.points:SetText(BreakUpLargeNumbers(math.floor(at)) .. " / " .. BreakUpLargeNumbers(p.thresholdMax))
    for _, r in ipairs(p.thresholdFrames) do if r.thresholdInfo then reward(p, r, at, now) end end
end

-- == A task ==

local function paintRow(b)
    local o, v, P = made[b], ns.Windows.Values(), AT.row.pick
    if not (o.on and v) then return end
    local px, lit, done = Geometry.Px(b, 1), Passage.Lit(o), Passage.Lit(o.done)
    local w, h, on = (AT.tasks.wide - P[3]) * U / px, (b:GetHeight() - (AT.row.high - P[4]) * U) / px, Style.Letters(v.tab.color)
    Render.Paint(o.shade, C.ink, o.odd and 0 or 0.22)
    Render.CellPaint(o.cell, w, h, h * C.button.lean * 0.6, "plate", { color = v.tab.color, alpha = lit }, { color = C.ink, alpha = lit, size = C.button.line })
    page.Letters(o.name, Style.Toward(Style.Toward(v.controlText.color, Style.TRACKER.quiet, done), on, lit))
    page.Letters(o.count, Style.Toward(v.controlText.color, on, lit))
    page.Letters(o.more, Style.Toward(Style.TRACKER.quiet, on, lit))
    o.worth.Paint(Style.Toward(C.gold, Style.GOOD, done))
end

local function makeRow(b)
    local K, P = AT.row, AT.row.pick
    local back = CreateFrame("Frame", nil, b)           -- Daylight UI hides every picture of a row's own
    back:SetAllPoints(b)
    back:SetFrameLevel(b:GetFrameLevel())
    local o = { cell = Render.Cell(back, "BACKGROUND", 3), shade = Render.Solid(back, "BACKGROUND", 1), done = {}, front = CreateFrame("Frame", nil, b) }
    o.shade:SetAllPoints(b)
    o.cell.box:SetPoint("TOPLEFT", b, "TOPLEFT", P[1] * U, -P[2] * U)
    o.cell.box:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -(P[3] - P[1]) * U, (K.high - P[2] - P[4]) * U)
    o.front:SetAllPoints(b)                             -- Daylight UI gives a button's texts its own font
    for _, key in ipairs({ "number", "name", "count", "more", "word" }) do o[key] = Render.Text(o.front) end
    o.name:SetPoint("LEFT", b, "LEFT", K.words * U, 0)
    o.name:SetWidth((AT.tasks.wide - K.words - K.room) * U)
    o.name:SetJustifyH("LEFT")
    o.name:SetMaxLines(2)
    o.mark = Render.Icon(o.front, "ARTWORK")
    Render.WholeIcon(o.mark)
    o.mark:SetAtlas(CHECK, true)
    o.more:SetPoint("RIGHT", b, "RIGHT", -K.more * U, 0)
    o.count:SetPoint("RIGHT", b, "RIGHT", -K.right * U, 0)
    o.worth = Game.Tag(o.front, o.number, K.tag[2], 1)
    o.worth.box:SetPoint("LEFT", b, "LEFT", K.tag[1] * U, 0)
    o.tag = Game.Tag(o.front, o.word, K.done[2], 1)
    o.tag.box:SetPoint("RIGHT", b, "RIGHT", -K.done[1] * U, 0)
    made[b] = o
    for _, key in ipairs({ "SetCollapseState", "UpdateTracked" }) do hooksecurefunc(b, key, function() if o.on then Work.Row(b) end end) end
    for name, is in pairs({ OnEnter = true, OnLeave = false }) do
        b:HookScript(name, function() if o.on then Passage.Light(o, is, function() paintRow(b) end) end end)
    end
    b:HookScript("OnHide", function() Passage.Forget(o) end)
    return o
end

local function dressRow(b, o)
    o.on = true
    o.front:Show()
    o.shade:Show()
    undo[#undo + 1] = function()
        o.on, o.id = false, nil
        o.front:Hide()
        o.shade:Hide()
        Render.CellAway(o.cell)
        for _, key in ipairs({ o, o.done }) do Passage.Forget(key) end
    end
    page.Clear(b)
    for _, fs in ipairs({ b.Title, b.ActivityXP }) do page.Fade(fs) end
    o.worth.Dress(page)
    o.tag.Dress(page)
end

-- Row b as the game has just filled it.
function Work.Row(b)
    local data = Work.on and b:GetData()
    if not data then return end
    local o, K = made[b] or makeRow(b), AT.row
    if not o.on then dressRow(b, o) end
    local node = b:GetElementData()
    local again = data.taskType == Enum.NeighborhoodInitiativeTaskType.RepeatableInfinite
    local done = data.completed and not again
    b:SetHeight((data.isSubtask and K.child or K.high) * U)
    o.odd = (frame().InitiativeSetFrame.InitiativeTasks.TaskList:FindElementDataIndex(node) or 1) % 2 == 1
    for key, a in pairs({ name = { strong(), K.name }, count = { title(), K.count }, more = { title(), K.count + 5 } }) do Render.Face(o[key], a[1], a[2] * U) end
    o.number:SetText("+" .. data.progressContributionAmount)
    o.name:SetText(b.Title:GetText())
    o.count:SetText(done and "" or Game.Progress(data.requirementsList))
    o.more:SetText(data.hasChild and (node:IsCollapsed() and "+" or "-") or "")
    o.word:SetText("Done")
    o.word:SetShown(done)
    o.tag.Paint(Style.GOOD)
    o.mark:SetShown(b.TrackingCheckmark ~= nil and b.TrackingCheckmark:IsShown())
    o.mark:SetPoint("RIGHT", done and o.tag.box or o.count, "LEFT", -K.mark * U, 0)
    Passage.Light(o.done, done, function() paintRow(b) end, o.id ~= data.ID)
    o.id = data.ID
    paintRow(b)
end

-- How many of the tasks are done, by what stands in the list with nothing opened.
local function count()
    local list = frame().InitiativeSetFrame.InitiativeTasks.TaskList:GetDataProvider()
    local done, all = 0, 0
    for _, node in ipairs(list and list:GetRootNode():GetNodes() or {}) do
        all = all + 1
        if node:GetData().completed then done = done + 1 end
    end
    pane.tasks.state:SetText(all > 0 and ("%d of %d"):format(done, all) or "")
end

-- == A line of the log ==

local function entry(b, data)
    if not Work.on then return end
    local o, E, v = made[b], AT.entry, ns.Windows.Values()
    if not o then
        o = { shade = Render.Solid(b, "BACKGROUND", 1) }
        o.shade:SetAllPoints(b)
        for _, key in ipairs({ "name", "task", "amount" }) do o[key] = Render.Text(b) end
        for _, key in ipairs({ "name", "task" }) do
            o[key]:SetPoint("LEFT", b, "TOPLEFT", E.x * U, -E[key][1] * U)
            o[key]:SetWidth((AT.log.wide - E.x - (key == "name" and E.room or E.right)) * U)
            o[key]:SetJustifyH("LEFT")
            o[key]:SetWordWrap(false)
        end
        o.amount:SetPoint("RIGHT", b, "TOPRIGHT", -E.right * U, -E.name[1] * U)
        made[b] = o
    end
    if not o.on then
        local own = { o.shade, o.name, o.task, o.amount }
        o.on = true
        for _, r in ipairs(own) do r:Show() end
        undo[#undo + 1] = function()
            o.on = false
            for _, r in ipairs(own) do r:Hide() end
        end
        page.Clear(b, { [o.shade] = true })
        page.Fade(b.ActivityMessage)
    end
    b:SetHeight(E.high * U)
    local at = frame().InitiativeSetFrame.InitiativeActivity.ActivityLog:FindElementDataIndex(data) or 1
    local mine = data.playerName == UnitName("player")
    Render.Paint(o.shade, C.ink, at % 2 == 0 and 0.22 or 0)
    Render.Face(o.name, title(), E.name[2] * U)
    Render.Face(o.task, body(), E.task[2] * U)
    Render.Face(o.amount, title(), E.amount * U)
    o.name:SetText(mine and "You" or data.playerName)
    o.task:SetText(data.taskName)
    o.amount:SetText("+" .. data.amount)
    page.Letters(o.name, mine and Style.ClassTextColor(select(2, UnitClass("player"))) or v.controlText.color)
    page.Letters(o.task, Style.TRACKER.quiet)
    page.Letters(o.amount, C.gold)
end

-- == The page ==

local function makePane(s)
    pane = CreateFrame("Frame", nil, s)
    pane:SetAllPoints(s)
    pane:SetFrameLevel(s:GetFrameLevel())
    pane.bar = Render.Bar(pane)
    pane.bar.back:SetAlpha(0)
    pane.over = CreateFrame("Frame", nil, pane.bar)
    pane.over:SetAllPoints(pane.bar)
    pane.points, pane.left = Render.Text(pane.over), Render.Text(pane)
    pane.time = Game.Tag(pane, pane.left, AT.time[3], 1)

    -- Each box goes with the game's own list.

    pane.tasks, pane.log = Game.Box(s.InitiativeTasks, AT.tasks), Game.Box(s.InitiativeActivity, AT.log)
    pane.tasks.state:SetPoint("RIGHT", pane.tasks, "TOPRIGHT", -BOX.title[1] * U, -BOX.title[2] * U)
    for _, b in ipairs({ pane.tasks, pane.log }) do b:SetFrameLevel(s:GetFrameLevel()) end
end

local function layPane(f)
    local B, T = AT.bar, AT.time
    hang(pane.bar, f, B[1], B[2], B[3], B[4])
    pane.points:ClearAllPoints()
    pane.points:SetPoint("LEFT", pane.bar, "LEFT", AT.points[1] * U, 0)
    Render.Face(pane.points, title(), AT.points[2] * U, "OUTLINE")
    pane.time.box:ClearAllPoints()
    pane.time.box:SetPoint("RIGHT", f, "TOPLEFT", T[1] * U, -T[2] * U)
    for key, A in pairs({ tasks = AT.tasks, log = AT.log }) do hang(pane[key], f, A.x, A.y, A.wide, A.high) end
    Render.Face(pane.tasks.state, body(), AT.count * U)
    local own = { pane, pane.tasks, pane.log }
    for _, r in ipairs(own) do r:Show() end
    undo[#undo + 1] = function() for _, r in ipairs(own) do r:Hide() end end
    page.Bar(pane.bar)
    pane.time.Dress(page)
end

local function words(f, s)
    local N, A, T = AT.name, AT.about, AT.bonus
    page.Face(s.InitiativeName, title(), N[3], "LEFT")
    place(s.InitiativeName, nil, 40, "LEFT", f, "TOPLEFT", N[1] * U, -N[2] * U)
    page.Face(s.InitiativeDescription, body(), A[3], "LEFT")
    place(s.InitiativeDescription, A[4], 40, "TOPLEFT", f, "TOPLEFT", A[1] * U, -A[2] * U)
    page.Face(s.NeighborhoodGroupText, body(), T[3], "RIGHT")
    place(s.NeighborhoodGroupText, T[4], 34, "RIGHT", f, "TOPLEFT", T[1] * U, -T[2] * U)
end

-- List of the game's box in PenUltimate UI's box A, its rows high reference px tall, or what high says of each.
local function list(f, scrolls, bar, A, high)
    local S, top = AT.scroll, A.y + A.head + A.rule
    page.Points(scrolls, { "TOPLEFT", f, "TOPLEFT", A.x * U, -top * U }, { "BOTTOMRIGHT", f, "TOPLEFT", (A.x + A.wide) * U, -(A.y + A.high) * U })
    page.ScrollBar(bar, { "TOPLEFT", f, "TOPLEFT", (A.x + A.wide - S[1]) * U, -(A.y + S[2]) * U },
        { "BOTTOMRIGHT", f, "TOPLEFT", (A.x + A.wide - S[1] + S[3]) * U, -(A.y + A.high - S[4]) * U })
    local level = bar:GetFrameLevel()
    undo[#undo + 1] = function() bar:SetFrameLevel(level) end
    bar:SetFrameLevel(scrolls:GetFrameLevel() + 20)      -- over the rows, which go under it
    page.List(scrolls, high, { 0, 0, 0, 0, 0 })()
end

-- Another neighborhood's endeavor, which the player can turn to.
local function layOther(f, s)
    local O, other = AT.other, s.InitiativeActiveNeighborhoodSwitcher
    page.Face(other.ActiveEndeavorHelpText, body(), 17)
    place(other.ActiveEndeavorHelpText, nil, nil, "CENTER", f, "TOPLEFT", O[1] * U, -O[2] * U)
    page.Button(other.SwitchActiveNeighborhoodBtn, O[4], O[5], nil, true, O[6], "TOP", other.ActiveEndeavorHelpText, "BOTTOM", 0, -O[3] * U)
end

local PIECES = { "InitiativeName", "InitiativeDescription", "NeighborhoodGroupText", "InitiativeTimer", "ProgressBar", "InitiativeActiveNeighborhoodSwitcher" }

function Work.whole(f)
    local p = f.HouseInfoContent.ContentFrame.InitiativesFrame
    local s = p and p.InitiativeSetFrame
    for _, key in ipairs(PIECES) do if not (s and s[key]) then return false end end
    local tasks, log = s.InitiativeTasks, s.InitiativeActivity
    if not (tasks and tasks.TaskList and tasks.TaskList:GetView() and tasks.ScrollBar and tasks.TaskListTitleContainer) then return false end
    if not (log and log.ActivityLog and log.ActivityLog:GetView() and log.ScrollBar and log.ActivityLogTitleContainer and log.NoActivityText) then return false end
    return p.InitiativesArt and p.NoInitiativeSetFrame and p.thresholdFrames and p.SetCurrentPoints and s.InitiativeActiveNeighborhoodSwitcher.SwitchActiveNeighborhoodBtn and true
        or false
end

local function hooks(p, s)
    followed = true
    ScrollUtil.AddInitializedFrameCallback(s.InitiativeTasks.TaskList, function(_, b) Work.Row(b) end, Work)
    ScrollUtil.AddInitializedFrameCallback(s.InitiativeActivity.ActivityLog, function(_, b, data) entry(b, data) end, Work)
    hooksecurefunc(p, "RefreshInitiativeTab", Work.paint)
    hooksecurefunc(p, "SetCurrentPoints", function() Work.Points() end)
end

function Work.dress(f)
    local p = f.HouseInfoContent.ContentFrame.InitiativesFrame
    local s = p.InitiativeSetFrame
    local bar, tasks, log = s.ProgressBar, s.InitiativeTasks, s.InitiativeActivity
    undo[#undo + 1] = function() if p:IsVisible() then p:RefreshInitiativeTab() end end
    if not pane then makePane(s) end
    layPane(f)
    words(f, s)
    page.Fade(p.InitiativesArt)
    page.Fade(s.InitiativeTimer)
    page.Put(f, bar, AT.bar)
    page.Fade(bar.BarFill)
    page.Clear(bar)
    for _, r in ipairs({ bar.TextContainer, bar.BarEnd, tasks.TaskListTitleContainer, log.ActivityLogTitleContainer }) do page.Fade(r) end
    for _, r in ipairs({ tasks, log, s.InitiativeActiveNeighborhoodSwitcher }) do
        for _, t in ipairs({ r:GetRegions() }) do page.Blank(t) end      -- Daylight UI gives their lines its own color, and with it an opacity
    end
    page.Face(log.NoActivityText, title(), 18)
    page.Face(p.NoInitiativeSetFrame.TitleText, title(), 24)
    layOther(f, s)
    if not followed then hooks(p, s) end
    list(f, tasks.TaskList, tasks.ScrollBar, AT.tasks, function(_, node) return (node:GetData().isSubtask and AT.row.child or AT.row.high) * U end)
    list(f, log.ActivityLog, log.ScrollBar, AT.log, AT.entry.high * U)
end

function Work.paint()
    local p, v = frame(), ns.Windows.Values()
    if not (Work.on and v) then return end
    local s, info = p.InitiativeSetFrame, p.currentInitiative
    local seconds = info and info.duration or 0
    page.Letters(s.InitiativeName, v.controlText.color)
    for _, fs in ipairs({ s.InitiativeDescription, s.InitiativeActiveNeighborhoodSwitcher.ActiveEndeavorHelpText, s.InitiativeActivity.NoActivityText }) do
        page.Letters(fs, Style.TRACKER.quiet)
    end
    page.Letters(s.NeighborhoodGroupText, info and C_NeighborhoodInitiative.IsPlayerInNeighborhoodGroup() and C.gold or Style.TRACKER.quiet)
    page.Letters(p.NoInitiativeSetFrame.TitleText, v.controlText.color)
    pane.left:SetShown(seconds > 0)
    pane.left:SetText(seconds > 0 and SecondsToTime(seconds, false, true, 1):lower() .. " left" or "")
    pane.time.Paint(C.paper)
    page.PaintBar(pane.bar, v)
    page.Letters(pane.points, C.white)
    for b, words in pairs({ [pane.tasks] = s.InitiativeTasks.TaskListTitleContainer, [pane.log] = s.InitiativeActivity.ActivityLogTitleContainer }) do
        b.Paint(v)
        b.title:SetText(words.Title:GetText())
    end
    page.Letters(pane.tasks.state, Style.TRACKER.quiet)
    count()
    for _, bar in ipairs({ s.InitiativeTasks.ScrollBar, s.InitiativeActivity.ScrollBar }) do page.PaintScroll(bar) end
    page.PaintButton(s.InitiativeActiveNeighborhoodSwitcher.SwitchActiveNeighborhoodBtn)
    s.InitiativeTasks.TaskList:ForEachFrame(Work.Row)
    s.InitiativeActivity.ActivityLog:ForEachFrame(entry)
    Work.Points(true)
end
