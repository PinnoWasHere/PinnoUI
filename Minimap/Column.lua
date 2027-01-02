-- The joined window (Study 075): PenUltimate UI's minimap, its data texts, Daylight UI's quest list and the damage meter as one window as
-- wide as the map and one height in all. Its parts share that height: one that grows takes it from the others (Column.Plan).
--
-- The meter lies at the bottom at its own height, and the list has what is left above it ("anchor"), or it slides down from under
-- the list ("drawer"), or it stays where the player put it ("own"). A list longer than its room scrolls, by Daylight UI's own height limit.
--
-- The map, the strip and the holds on the quest list are Minimap.lua's, the meter's window Meter.lua's. This file owns the sizes, the
-- list's box, the shadow round it all, the drawer with its tab, and the lines that size the parts. The list has secure buttons, so
-- nothing is sized by hand in a fight.
--
-- A list Daylight UI fades or hides (its fade, "Tracker in dungeons and raids") keeps its room: the other parts stay where they are, its
-- box goes with it and the pointer goes through (Column.Follow).

local _, ns = ...
if not ns.ready then return end

local floor, max, min = math.floor, math.max, math.min

local Daylight, Geometry, Layout, Render, Style, MM, Meter = ns.Daylight, ns.Geometry, ns.Layout, ns.Render, ns.Style, ns.Minimap, ns.Meter

local Column = {}
ns.Column = Column

Column.METER = "main"
Column.SHARE = 0.75                                  -- of the screen's height, the window's until the player sets one
Column.LOG_MIN = 90                                  -- UI units: the list's title and about one quest
Column.HEIGHT = { min = 200, max = 2800, step = 2 }  -- UI units, as the map's size is
Column.PART = { min = 60, max = 2000, step = 2 }

-- px at scale 1. room: what the drawer's clip leaves round the meter for its line. The tab hangs tabGap px under the drawer's foot.
-- grab is how thick a sizing line is to the pointer, line how thick it is lit.
Column.DRAWER = { room = 8, tabW = 44, tabH = 18, tabGap = 2, chevron = 10, time = 0.2 }
Column.LINE = { grab = 10, line = 3, every = 0.05 }

local live = {}            -- a drag's values over the settings: columnHeight, meterHeight
local parts                -- log, back, upper, lower, clip, tab, tabView, lines
local plan                 -- the sizes last laid out, px
local up = false           -- the window is joined and drawn
local log = {}             -- the list's box: at (its height now, px), to
local seen = 1             -- how visible the list is, 0 to 1
local slide = { p = 0, goal = 0 }

local function num(key)
    local v = live[key] or ns.Get("minimap." .. key)
    if type(v) ~= "number" or (issecretvalue and issecretvalue(v)) or v ~= v then return ns.DEFAULTS.minimap[key] end
    return v
end

function Column.Joined() return MM.Joined() end

function Column.Place()
    local v = ns.Get("minimap.meterPlace")
    return (v == "drawer" or v == "own") and v or "anchor"
end

-- Where the meter lies now: Column.Place while there is a meter to place, else "own".
local function placeNow() return Meter.Open(Column.METER) and Column.Place() or "own" end

-- == Sizes ==

-- The heights of a window total px tall whose list starts top px under its own top. meter is the meter's wanted height, joint the px
-- between two parts. "anchor": the meter's comes first and the list has the rest, neither under its least; a window too low for both is
-- as tall as they need. "drawer": the tab, and the meter while it is open, lie under the list and over the screen's foot (screen px under
-- the window's top); the list gives up what they need. Returns { log, meter, meterTop }.
function Column.Plan(q)
    local room = q.total - q.top
    if q.place == "drawer" then
        local under = q.screen - q.top - q.tab
        if not q.open then return { log = max(q.logMin, min(room, under)), meter = max(q.meterMin, q.meter) } end
        local meter = max(q.meterMin, min(q.meter, under - q.joint - q.logMin))
        return { log = max(q.logMin, min(room, under - q.joint - meter)), meter = meter }
    end
    if q.place ~= "anchor" then return { log = max(q.logMin, room), meter = max(q.meterMin, q.meter) } end
    room = max(room - q.joint, q.logMin + q.meterMin)
    local meter = max(q.meterMin, min(q.meter, room - q.logMin))
    return { log = room - meter, meter = meter, meterTop = q.top + room - meter + q.joint }
end

local function px(units) return floor(units * Layout.PxPerUnit() + 0.5) end

-- The window's whole height in UI units.
function Column.Height()
    local v = num("columnHeight")
    return v > 0 and v or floor(UIParent:GetHeight() * Column.SHARE + 0.5)
end

local function meterMin()
    local inst = Meter.Instance(Column.METER)
    if not (inst and inst.p) then return 0 end
    local _, least = Meter.Bounds(inst)
    return floor(least * Layout.Scale(inst.p.frame) + 0.5)
end

-- The plan from what is on the screen, or nil while the map has no size.
local function measure()
    local mm = rawget(_G, "Minimap")
    local w, h = Geometry.SizePx(mm)
    if not (w and w > 0) then return nil end
    w, h = floor(w + 0.5), floor(h + 0.5)
    local joint = MM.Joint()
    local top = h + joint
    if MM.StripOn() then top = top + ns.Get("minimap.height") + joint end
    local place = placeNow()
    local q = { total = px(Column.Height()), top = top, joint = joint, place = place, meter = px(num("meterHeight")),
        logMin = px(Column.LOG_MIN), meterMin = meterMin(), tab = Column.DRAWER.tabH + Column.DRAWER.tabGap }
    local _, _, mapTop = Geometry.ScreenRect(mm)
    q.screen = mapTop and floor(mapTop) or q.total

    -- The list keeps its height in a fight, so the drawer's room is as it was until the fight ends.

    q.open = ns.IsOn("minimap.drawer")
    if InCombatLockdown() and plan then q.open = plan.open end
    local r = Column.Plan(q)
    r.open, r.screen = q.open, q.screen
    r.w, r.map, r.top, r.joint, r.place, r.total = w, h, top, joint, place, q.total
    return r
end

-- The list's room in UI units, as the page shows it.
function Column.LogHeight()
    local r = measure()
    return r and floor(r.log / Layout.PxPerUnit() + 0.5) or Column.LOG_MIN
end

function Column.MeterHeight()
    local r = measure()
    return r and floor(r.meter / Layout.PxPerUnit() + 0.5) or num("meterHeight")
end

-- What the list is held to: no box of its own, and no taller than its room (Minimap.lua, questReach). Nil while nothing can be measured.
function Column.QuestHold()
    local r, q = measure(), Daylight.Minimap.Quests()
    if not (r and q) then return nil end
    local unit = Geometry.Px(q.view, 1)
    return { box = false, maxHeight = max(1, floor((r.log * unit - q.pad[2] - q.pad[3]) * 100 + 0.5) / 100) }
end

-- Where the list's top lies in UIParent units: its box's padding under the box's top. Nil before it is placed.
function Column.QuestTop()
    local q = Daylight.Minimap.Quests()
    local t = up and q and parts and parts.log:GetTop()
    if type(t) ~= "number" then return nil end
    return (t * parts.log:GetEffectiveScale() - q.pad[2] * q.view:GetEffectiveScale()) / UIParent:GetEffectiveScale()
end

-- The px the list's box is tall: its room over an anchored meter, and as much as it needs with the header folded or no meter under it. 0
-- with nothing in the list. A hidden list's is as tall as when it shows.
local function logWanted(r)
    local q = Daylight.Minimap.Quests()
    if not (q and q.rows > 1) then return 0 end
    if r.place == "anchor" and not q.folded then return r.log end
    return min(r.log, floor((q.rows + q.pad[2] + q.pad[3]) / Geometry.Px(q.view, 1) + 0.5))
end

-- == Frames ==

local function housed(name, parent, id)
    local f = CreateFrame("Frame", name, parent)
    f:EnableMouse(false)
    Render.Housing(f, { id = "column." .. id })
    Render.HousingWatch(f.housing)
    f:Hide()
    return f
end

local lay, slideStep, newLines, applySlide, joinMeter, paintBack, drawerFoot

local function build(holder)
    if not parts then
        parts = {}
        parts.log = housed("PenUltimateUIJoinedLog", holder, "log")
        parts.back = housed("PenUltimateUIJoinedShadow", UIParent, "back")
        parts.upper = housed("PenUltimateUIJoinedUpper", UIParent, "upper")
        parts.lower = housed("PenUltimateUIJoinedLower", UIParent, "lower")
        for _, key in ipairs({ "back", "upper", "lower" }) do parts[key]:SetFrameStrata("BACKGROUND") end
        local clip = CreateFrame("Frame", "PenUltimateUIJoinedDrawer", UIParent)
        clip:SetFrameStrata("MEDIUM")
        clip:SetClipsChildren(true)
        clip:EnableMouse(false)
        clip:Hide()
        parts.clip = clip
        local tab = CreateFrame("Button", "PenUltimateUIJoinedTab", UIParent)
        tab:SetFrameStrata("HIGH")                     -- over the sizing lines, which end at its place
        tab:SetFrameLevel(40)
        tab:SetScript("OnClick", function() Column.Toggle() end)
        tab:Hide()
        parts.tab, parts.tabView = tab, Render.NewView(tab, { id = "tab", level = tab:GetFrameLevel() })
        parts.driver = CreateFrame("Frame")
        parts.driver:Hide()
        parts.driver:SetScript("OnUpdate", slideStep)
        parts.grower = CreateFrame("Frame")
        parts.grower:Hide()
        parts.lines = newLines()
    end
    if parts.log:GetParent() ~= holder then parts.log:SetParent(holder) end
    parts.log:SetFrameStrata(holder:GetFrameStrata())
    parts.log:SetFrameLevel(holder:GetFrameLevel())
end

-- == The list's box ==

local function paintLog()
    local f = parts.log
    if log.at <= 0 then return f:Hide() end
    f:SetHeight(Geometry.Px(f, log.at))
    f:Show()
    local r = MM.JoinedLook("top")
    r.w, r.h, r.cut = plan.w, log.at, 0
    Render.HousingPaint(f.housing, r)
end

-- Whether the meter lies right under the list's box, with one line between them.
local function whole()
    if plan.place == "drawer" then return not slide.lifted end
    return plan.place == "anchor" and log.at >= plan.log
end

-- Draws box f behind the parts from px `from` to px `to` under the map's top, at share k: the border, its outer line and the shadow at
-- opacity a. Nothing with no height or at 0.
local function paintBehind(f, from, to, k, a)
    local mm = rawget(_G, "Minimap")
    if to <= from or k <= 0 or not mm:IsVisible() then
        if f:IsShown() then
            Render.HousingAway(f.housing)
            f:Hide()
        end
        return
    end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", mm, "TOPLEFT", 0, -Geometry.Px(f, from))
    f:SetPoint("TOPRIGHT", mm, "TOPRIGHT", 0, -Geometry.Px(f, from))
    f:SetHeight(Geometry.Px(f, to - from))
    f:SetAlpha(k)
    f:Show()
    Render.HousingPaint(f.housing, { w = plan.w, h = to - from, cut = 0, border = MM.JoinedLook().border, shadow = MM.JoinedShadow(a) })
end

-- The shadow round the parts that are together, drawn as one box behind them. The meter under a gap has its own. As the list fades, the
-- one box goes and two come: one behind the map and its texts, one behind the meter, whose top line was the list's.
paintBack = function()
    local a = num("columnShadow")
    local shown = log.at > 0 and seen or 1
    local above = plan.top - plan.joint
    local logFoot = log.at > 0 and plan.top + log.at or above
    local foot = plan.place == "drawer" and drawerFoot() or whole() and plan.meterTop + plan.meter or logFoot
    paintBehind(parts.back, 0, foot, a > 0 and shown or 0, a)
    paintBehind(parts.upper, 0, above, a > 0 and 1 - shown or 0, a)
    paintBehind(parts.lower, whole() and max(logFoot + plan.joint, foot - plan.meter) or foot, foot, 1 - shown, a)
end

-- Follows the list's opacity: nothing moves, its box fades with it, and at 0 the pointer goes through where it was.
function Column.Follow()
    if not (up and plan) then return end
    local a = Daylight.Minimap.QuestsAlpha()
    if a == seen then return end
    local was = seen
    seen = a
    if (was <= 0) ~= (a <= 0) then
        Daylight.Minimap.QuestsMouse(a > 0)
        parts.lines.Mouse()
    end
    paintBack()
end

joinMeter = function()
    if plan.place == "own" then return Meter.Join(Column.METER, nil) end
    local inst = Meter.Instance(Column.METER)
    local together = whole()
    local look = MM.JoinedLook(together and "top" or nil)
    if num("columnShadow") > 0 and not together and plan.place == "anchor" then look.shadow = MM.JoinedShadow(num("columnShadow")) end
    Meter.Join(Column.METER, { w = plan.w, h = plan.meter, look = look })
    return inst.p.frame
end

local function growLog(to)
    if log.to == to then return end
    local from = log.at or to
    log.to = to
    local moves = not log.jump and parts.log:IsVisible() and ns.Passage.Moves()
    if not moves then
        log.at = to
        parts.grower:Hide()
        return
    end
    local t, lasts = 0, ns.Passage.Seconds()
    local was = whole()
    parts.grower:SetScript("OnUpdate", function(self, dt)
        t = t + dt
        local k = min(1, t / lasts)
        log.at = k < 1 and floor(from + (to - from) * (1 - (1 - k) * (1 - k)) + 0.5) or to
        if k >= 1 then self:Hide() end
        paintLog()
        if whole() ~= was then
            was = whole()
            joinMeter()
        end
        if plan.place == "drawer" then applySlide() end
        paintBack()
    end)
    parts.grower:Show()
end

-- == The meter in its drawer ==

-- Draws the drawer's tab t in its Render view. open: the drawer is out, or on its way.
function Column.PaintTab(t, view, open)
    local D = Column.DRAWER
    local tag = ns.Links.TitleTag() or { color = Style.PANEL.accent, alpha = 1, text = Style.COMIC.ink }
    local w, h = D.tabW, D.tabH
    t:SetSize(Geometry.Px(t, w), Geometry.Px(t, h))
    local list = Style.PanelContext({ tabFill = tag.color, tabInk = Style.COMIC.ink, tabMark = tag.text })
    local function add(key, tint, sub, x, y, rw, rh)
        list[#list + 1] = { key = key, host = "tab", role = "body", layer = "ARTWORK", sub = sub, x = x, y = y, w = rw, h = rh, alpha = tag.alpha,
            tint = { a = tint } }
    end
    add("ink", "tabInk", 0, 0, 0, w, h)
    add("fill", "tabFill", 1, 2, 2, w - 4, h - 4)

    -- The chevron points where a click sends the meter.

    local n = D.chevron
    local x, y = floor((w - n) / 2), floor((h - n / 2 - 1) / 2)
    for i = 0, n - 1 do
        local in_ = floor(math.abs(i - (n - 1) / 2))
        add("mark" .. i, "tabMark", 2, x + i, y + (open and in_ or n / 2 - 1 - in_), 1, 2)
    end
    Render.Execute(view, list)
end

-- The px from the map's top to the drawer's foot, and how far it is lifted over the log to stay on the screen. The log gives that room
-- up itself (measure), but cannot in a fight.
drawerFoot = function()
    local above = log.at > 0 and plan.top + log.at or plan.top - plan.joint
    local foot = above + floor(slide.p * (plan.joint + plan.meter) + 0.5)
    local over = min(max(0, foot + Column.DRAWER.tabGap + Column.DRAWER.tabH - plan.screen), foot - above)
    return foot - over, over
end

-- Places clip, the meter's frame f in it and tab t under map mm with the drawer out by share k. o: w, meter and joint, its width, the meter's
-- height and the line between two parts, foot, how far under the map's top it ends, and lifted, all px. The clip grows down from what the
-- drawer hangs under, and the meter rides its lower edge.
function Column.PlaceDrawer(clip, f, t, mm, k, o)
    local D = Column.DRAWER
    local function u(n) return Geometry.Px(clip, n) end
    clip:ClearAllPoints()
    clip:SetPoint("BOTTOMLEFT", mm, "TOPLEFT", -u(D.room), -u(o.foot + D.room))
    clip:SetSize(u(o.w + 2 * D.room), u(max(0.01, k * (o.joint + o.meter) + D.room - (o.lifted and 0 or select(2, MM.Joint())))))
    clip:SetShown(k > 0)
    if f:GetParent() ~= clip then f:SetParent(clip) end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", mm, "TOPLEFT", 0, -Geometry.Px(f, o.foot - o.meter))
    t:ClearAllPoints()
    t:SetPoint("TOP", mm, "TOP", 0, -Geometry.Px(t, o.foot + D.tabGap))
end

-- The drawer at the slide's place (0 in, 1 out), under the log's foot, or the texts' while the log has no box.
applySlide = function()
    local foot, over = drawerFoot()
    local lifted = over > 0
    if lifted ~= slide.lifted then
        slide.lifted = lifted
        joinMeter()
    end
    Column.PlaceDrawer(parts.clip, Meter.Instance(Column.METER).p.frame, parts.tab, rawget(_G, "Minimap"), slide.p,
        { w = plan.w, meter = plan.meter, joint = plan.joint, foot = foot, lifted = lifted })
    if num("columnShadow") > 0 or seen < 1 then paintBack() end
end

slideStep = function(self, dt)
    slide.t = min(1, slide.t + dt / Column.DRAWER.time)
    slide.p = slide.from + (slide.goal - slide.from) * ns.Threat.Ease(slide.t)
    if slide.t >= 1 then
        slide.p = slide.goal
        self:Hide()
    end
    applySlide()
end

local function slideTo(goal)
    if slide.goal ~= goal then
        slide.goal = goal
        if ns.Passage.Moves() and parts.tab:IsVisible() then
            slide.from, slide.t = slide.p, 0
            parts.driver:Show()
        else
            slide.p = goal
        end
    elseif not parts.driver:IsShown() then
        slide.p = goal
    end
    Column.PaintTab(parts.tab, parts.tabView, slide.goal == 1)
    applySlide()
end

-- The tab's click. The drawer stays as the player left it.
function Column.Toggle()
    if not (up and plan and plan.place == "drawer") then return end
    local open = slide.goal ~= 1
    Daylight.SetOwn("minimap.drawer", open)
    slideTo(open and 1 or 0)
end

-- == Placing it all ==

local function placeMeter()
    local f = joinMeter()
    ns.Passage.Frame(parts.tab, plan.place == "drawer" and rawget(_G, "Minimap"):IsVisible())
    if plan.place ~= "drawer" then
        parts.driver:Hide()
        parts.clip:Hide()
        slide.p, slide.goal, slide.lifted = 0, 0, nil
    end
    if not f then return end
    if plan.place == "drawer" then
        return slideTo(ns.IsOn("minimap.drawer") and 1 or 0)
    end
    if f:GetParent() ~= UIParent then f:SetParent(UIParent) end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", rawget(_G, "Minimap"), "TOPLEFT", 0, -Geometry.Px(f, plan.meterTop))
end

local function away()
    if not up then return end
    up, plan = false, nil
    wipe(live)
    parts.grower:Hide()
    parts.driver:Hide()
    for _, key in ipairs({ "log", "back", "upper", "lower" }) do parts[key]:Hide() end
    Daylight.Minimap.QuestsMouse(true)
    seen = 1
    parts.clip:Hide()
    ns.Passage.Frame(parts.tab, false)
    parts.lines.Away()
    log = {}
    slide.p, slide.goal, slide.lifted = 0, 0, nil
    Meter.Join(Column.METER, nil)
    ns.Windows.TrackerJoined()
end

-- Lays the parts out from the settings and a drag's values.
lay = function()
    plan = measure() or plan
    if not plan then return end
    local f = parts.log
    local above = MM.StripOn() and MM.Frames().strip or rawget(_G, "Minimap")
    local down = -Geometry.Px(f, plan.joint)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, down)
    f:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, down)
    growLog(logWanted(plan))
    paintLog()
    placeMeter()
    paintBack()
    parts.lines.Place()
end

local hooked = {}
local soonAsked = false

-- The list or the meter changed: laid out again on the next frame. A list Questie's tracker took the place of leaves the window, and
-- joins it when it is back.
local function soon()
    if soonAsked then return end
    soonAsked = true
    C_Timer.After(0, function()
        soonAsked = false
        if up ~= (Daylight.Minimap.Quests() ~= nil) then return Column.Apply() end
        if not up then return end
        if seen <= 0 then Daylight.Minimap.QuestsMouse(false) end
        local was = plan and plan.place
        lay()
        if was ~= plan.place then MM.FitQuests() end
    end)
end

local function follow(holder)
    hooked.rows = hooked.rows or Daylight.Minimap.OnQuestRows(soon)
    if hooked.holder ~= holder then
        hooked.holder = holder
        holder:HookScript("OnShow", soon)
        holder:HookScript("OnHide", soon)
        Daylight.Minimap.OnQuestsAlpha(holder, Column.Follow)
    end
    if not hooked.meter then
        hooked.meter = true
        Meter.Listen(function() if up and placeNow() ~= plan.place then soon() end end)
    end
end

-- Joins the parts or takes them apart, as the settings say. The minimap calls it whenever it is laid out. A list the player moves by
-- hand leaves the window.
function Column.Apply()
    local q = MM.Styling() and MM.Joined() and Daylight.Minimap.Quests()
    if not q then return away() end
    if Daylight.Minimap.QuestsMoved() then
        if up then
            away()
            Daylight.SetOwn("minimap.joined", false)
            return
        end
        Daylight.Minimap.HangQuests()
    end
    build(q.holder)
    local first = not up
    up = true
    log.jump = first or next(live) ~= nil
    lay()
    log.jump = false
    follow(q.holder)
    Column.Follow()
    if first then ns.Windows.TrackerJoined() end
end

-- == The lines that size the parts ==
--
-- One lies under the map (its size), one on the meter's top (list against meter), one at the window's foot (its height) and one at an
-- open drawer's (the meter). Each lights under the pointer, out of a fight only. One on the list's edge (log) is off while the list is
-- hidden.

local LINES = {
    { key = "size", at = function() return plan.map + plan.joint / 2 end,
        read = MM.MapSize, range = MM.SIZE, sign = 1 },
    { key = "meterHeight", log = function() return true end, at = function() return plan.place == "anchor" and log.at > 0 and plan.meterTop - plan.joint / 2 or nil end,
        read = Column.MeterHeight, range = Column.PART, sign = -1 },
    { key = "columnHeight", log = function() return plan.place ~= "anchor" end, at = function()
        if plan.place == "anchor" then return plan.meterTop + plan.meter end
        return log.at > 0 and plan.top + log.at or nil
    end, read = Column.Height, range = Column.HEIGHT, sign = 1 },
    { key = "meterHeight", at = function() return plan.place == "drawer" and slide.goal == 1 and drawerFoot() or nil end,
        read = Column.MeterHeight, range = Column.PART, sign = 1 },
}

newLines = function()
    local out, held, fighting = {}, nil, InCombatLockdown()
    local watch = CreateFrame("Frame")
    watch:Hide()

    local function light(b, on)
        ns.Passage.Light(b, on, function(_, k)
            local v = b.look or Style.COMIC
            Render.Paint(b.line, v.color or Style.PANEL.accent, k)
        end)
    end

    local function pointer() return select(2, GetCursorPosition()) / UIParent:GetEffectiveScale() end

    -- Ends the drag: its value is the setting now.

    local function stop()
        if not held then return end
        local b, v = held, held.value
        held = nil
        watch:Hide()
        wipe(live)
        light(b, b:IsMouseOver() and not InCombatLockdown())
        if v then Daylight.SetOwn("minimap." .. b.spec.key, v) end
        MM.Apply()
        if ns.Workspace and ns.Workspace.Refresh then ns.Workspace.Refresh() end
    end

    watch:SetScript("OnUpdate", function(self, dt)
        if not (held and up) or InCombatLockdown() or not IsMouseButtonDown("LeftButton") then return stop() end
        local b, R = held, held.spec.range
        local v = max(R.min, min(R.max, floor(b.from + b.spec.sign * (b.y - pointer()) + 0.5)))
        self.waited = (self.waited or 0) + dt
        if v == b.value or v == b.from and not b.value or self.waited < Column.LINE.every then return end
        self.waited, b.value = 0, v
        if b.spec.key == "size" then
            Daylight.SetOwn("minimap.size", v)
            return
        end
        live[b.spec.key] = v
        Column.Apply()
        MM.FitQuests()
    end)

    for i, spec in ipairs(LINES) do
        local b = CreateFrame("Button", nil, UIParent)
        b.spec = spec
        b:SetFrameStrata("HIGH")
        b.line = Render.Solid(b, "OVERLAY", 0)
        b.look = ns.Links.TitleTag()
        b:SetScript("OnEnter", function() if not InCombatLockdown() then light(b, true) end end)
        b:SetScript("OnLeave", function() if held ~= b then light(b, false) end end)
        b:SetScript("OnMouseDown", function(_, button)
            if button ~= "LeftButton" or InCombatLockdown() then return end
            held, b.from, b.y, b.value = b, spec.read(), pointer(), nil
            watch:Show()
        end)
        b:SetScript("OnMouseUp", stop)
        b:Hide()
        Render.Paint(b.line, Style.PANEL.accent, 0)
        out[i] = b
    end

    function out.Place()
        local mm, L = rawget(_G, "Minimap"), Column.LINE
        for _, b in ipairs(out) do
            local y = ns.Switch("minimap.columnLines", true) and mm:IsVisible() and b.spec.at() or nil
            b:SetShown(y ~= nil)
            if y then
                out.Mouse(b)
                b.look = ns.Links.TitleTag()
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", mm, "TOPLEFT", 0, -Geometry.Px(b, floor(y - L.grab / 2 + 0.5)))
                b:SetSize(Geometry.Px(b, plan.w), Geometry.Px(b, L.grab))
                b.line:ClearAllPoints()
                b.line:SetPoint("LEFT")
                b.line:SetPoint("RIGHT")
                b.line:SetHeight(Geometry.Px(b, L.line))
            end
        end
    end

    -- A fight begins: the held line lets go before the lockdown, and none takes the pointer until it ends.

    function out.Fight(on)
        if on then stop() end
        fighting = on
        out.Mouse()
    end

    -- Whether line b, or each, takes the pointer now.

    function out.Mouse(b)
        if not b then
            for _, each in ipairs(out) do out.Mouse(each) end
            return
        end
        local on = not fighting and not (seen <= 0 and plan and b.spec.log and b.spec.log())
        if b:IsMouseEnabled() == on then return end
        b:EnableMouse(on)
        if not on then light(b, false) end
    end

    function out.Away()
        held = nil
        watch:Hide()
        for _, b in ipairs(out) do b:Hide() end
    end
    return out
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if parts then parts.lines.Fight(event == "PLAYER_REGEN_DISABLED") end
end)

-- The parts, the plan and the slide, for tests and the Studio.
function Column.Report() return parts, plan, log.at, slide end
