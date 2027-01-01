-- The first-time setup's pictures of windows that move or join (Study 093): the action bars, the damage meter, the map with its quests, the
-- threat window and the combat text. Each is made by the code that draws the live one, on frames of its own, so it looks as the live one does
-- and no live frame is touched. What it says is made up here.
--
-- A sample is laid out at the screen's scale and then shown smaller, as the settings' previews are. What slides or rises plays over and over
-- while its card shows, and stands still with motion off.

local _, ns = ...
if not ns.ready then return end

local Render, Style, Geometry, Media, Passage, Layout = ns.Render, ns.Style, ns.Geometry, ns.Media, ns.Passage, ns.Layout
local Daylight, Pictures, WPv, MM, Meter, Threat = ns.Daylight, ns.SetupPictures, ns.WorkspacePreview, ns.Minimap, ns.Meter, ns.Threat
local Column, Text, ActionBars = ns.Column, ns.CombatText, ns.ActionBars
local WM, WT = ns.WorkspaceMeter, ns.WorkspaceThreat
local C, S = Style.COMIC, Style.SETUP.picture
local DRAW, newPen = Pictures.DRAW, Pictures.Pen

local MARGIN = 12                       -- px at the screen's scale kept free round a sample, for its border and shadow
local LINE = 3                          -- px of a border's outer line at least: at half its size a thinner one is lost where two pixels meet

-- == The stage ==

-- A stage in host, w by h px. Its frame holds what is drawn. Fit(wide, tall, least) shows a sample that size in the middle of host, as large
-- as fits; with least it takes that share of host's width and its foot may be cut. At(fn, ...) runs fn at the scale the sample was laid out at.
local function newStage(p, host, w, h)
    local root = CreateFrame("Frame", nil, p.frame)
    root:SetSize(1, 1)
    root:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    local f, k = CreateFrame("Frame", nil, root), 1
    f:SetSize(1, 1)
    f:SetPoint("TOPLEFT", root, "TOPLEFT", 0, 0)
    local st = { frame = f, root = root }
    function st.At(fn, ...)
        f:SetScale(1)
        ns.Links.LineFrom(LINE, fn, ...)
        f:SetScale(k)
    end
    function st.Fit(wide, tall, least)
        local W, H, px = wide + 2 * MARGIN, tall + 2 * MARGIN, Geometry.Px(root, 1)
        k = least and least * w / W or math.min(w / W, h / H)
        f:SetScale(k)
        local top = math.max(0, (h - H * k) / 2) + MARGIN * k
        root:SetPoint("TOPLEFT", host, "TOPLEFT", ((w - W * k) / 2 + MARGIN * k) * px, -top * px)
    end
    return st
end

local function frame(parent, level)
    local f = CreateFrame("Frame", nil, parent)
    f:EnableMouse(false)
    if level then f:SetFrameLevel(parent:GetFrameLevel() + level) end
    return f
end

-- r at x, y px from the stage's corner.
local function put(r, st, x, y)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", st.frame, "TOPLEFT", Geometry.Px(r, x), -Geometry.Px(r, y))
end

local STAYS = { [0] = 0.9, [1] = 2.6 }  -- seconds a drawer stays in and out

-- Slides in and out while it shows, lasts s each way: place(share, open) puts it at a share of its way. It starts out.
local function slides(st, lasts, place)
    local goal, t, rests = 1, lasts, true
    place(1, true)
    frame(st.root):SetScript("OnUpdate", function(_, dt)
        if not Passage.Moves() and rests then return end
        t = t + dt
        if rests and t < lasts + STAYS[goal] then return end
        if rests then goal, t = 1 - goal, 0 end
        local share = Threat.Ease(math.min(1, t / lasts))
        rests = t >= lasts
        st.At(place, goal == 1 and share or 1 - share, goal == 1)
    end)
end

-- == Action bars ==

local BP = ns.WorkspaceBarPreview

-- Daylight UI's action bars at their own sizes, in units: a button's side, the gap between two and the key's letters.
local BAR = { side = 45, gap = 3, key = 12 }

-- Dresses button b, its key's name key, as Daylight.ActionBars.DrawSample does, in PinnoUI's part of the look alone. values: ActionBars.Values,
-- keys: ActionBars.Keys.
local function dress(b, key, values, keys)
    local under, letters = frame(b, -1), Render.Text(b.TextOverlayContainer, nil, C.paper)
    Render.Face(letters, Media.FontFile(Style.KEYS.font), BAR.key)
    letters:SetText(key)
    local shape = keys and keys.shape
    local inset = Geometry.Px(b, shape and keys.line + keys.ink or values["look.border"])
    b.icon:ClearAllPoints()
    b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", inset, -inset)
    b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -inset, inset)
    if not shape then
        local ink = Render.Solid(under, "BORDER", 0)
        ink:SetAllPoints(b)
        Render.Paint(ink, values["look.borderCustom"])
        b.icon:SetTexCoord(unpack(Render.ICON_CROP))
        letters:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
        return
    end
    local st = { key = letters, shapeShadow = Render.Solid(under, "BACKGROUND", -8), shapeOuter = Render.Solid(under, "BORDER", 0),
        shapeBand = Render.Solid(under, "BORDER", 1), shapeBg = Render.Solid(under, "BORDER", 2) }
    st.shapeHole = Render.Cutter(under, { st.shapeOuter, st.shapeBand })
    st.shapeMask = Render.Cutter(b, { b.icon })
    ns.ActionKeys.Dress(b, { st = st, icon = b.icon, overlays = {}, cds = {}, crop = function(of)
        local cut = 0.42 * math.min(1, of)
        return { 0.08, 0.92, 0.5 - cut, 0.5 + cut }
    end }, keys)
    Render.Paint(st.shapeOuter, keys.lineColor)
end

-- The bar of d in rows rows while Daylight UI's action bars are off, as DrawSample draws it while they are on. Its page's panel, or nil.
local function loose(d, rows, values, over, keys)
    local across, step = math.ceil(#d.buttons / rows), BAR.side + BAR.gap
    d.holder:SetSize(across * step - BAR.gap, rows * step - BAR.gap)
    for i, b in ipairs(d.buttons) do
        b:SetPoint("TOPLEFT", d.holder, "TOPLEFT", (i - 1) % across * step, -math.floor((i - 1) / across) * step)
        dress(b, d.slots[i].key, values, keys)
    end
    if not (over and over.back) then return nil end
    local panel, pad, c = frame(d.holder, 1), over.backPad, over.backColor
    panel:SetPoint("TOPLEFT", d.holder, "TOPLEFT", -pad, pad)
    panel:SetPoint("BOTTOMRIGHT", d.holder, "BOTTOMRIGHT", pad, -pad)
    local fill = Render.Solid(panel, "BACKGROUND", 0)
    fill:SetAllPoints(panel)
    Render.Paint(fill, c, c[4])
    return panel
end

-- count keys, rows of them, in look style.
local function bars(p, host, w, h, style, count, rows)
    local st, token = newStage(p, host, w, h), WPv.OwnClass()
    local d = { holder = frame(st.frame, 2), buttons = {}, slots = {} }

    -- Placed before it is drawn: a panel with no place has no size, and its border draws nothing then.

    d.holder:SetPoint("TOPLEFT", st.frame, "TOPLEFT", 0, 0)
    for i = 1, count do
        d.slots[i] = { key = BP.SLOTS[i].key }
        d.buttons[i] = BP.Button(d.holder, d.slots[i], i)
    end
    local values, over, keys = ActionBars.Values(token), ActionBars.Keys(style)
    local panel, drawn
    if Daylight.ActionBars.SampleAvailable() then
        panel, drawn = Daylight.ActionBars.DrawSample(d, values, token, over, keys,
            { icons = count, rows = rows, vertical = false, corner = "topleft", height = 100 })
        if not drawn then return end
    else
        panel = loose(d, rows, values, over, keys)
    end
    if panel then ActionBars.PaintSample(panel, token, style) end

    -- A leaning key and a page reach past the bar's own ends.

    local k, wide, tall = Layout.Scale(d.holder) * Layout.PxPerUnit(), Geometry.SizePx(d.holder)
    local out = ((over and over.backPad or 0) + (keys and keys.shape == "lean" and BAR.side * Style.KEYS.lean.wide or 0)) * k
    st.Fit(wide + 2 * out, tall + 2 * out)
    d.holder:SetPoint("TOPLEFT", st.frame, "TOPLEFT", Geometry.Px(d.holder, out), -Geometry.Px(d.holder, out))
end

-- == The meter and the threat window ==

local FIGHTERS = { { "Brannoc", "SHAMAN", 601 }, { "Sable", "ROGUE", 523 }, { "Ilmar", "MAGE", 468 }, { "Corvane", "HUNTER", 293 } }
local ROWS = {}
for i, r in ipairs(FIGHTERS) do ROWS[i] = { rank = i, name = r[1], class = r[2], amount = r[3] * WM.FIGHT.seconds, perSecond = r[3], isMine = i == 1 } end
local AGGRO = { { "Maudra", "WARRIOR", 100, nil, true }, { "Brannoc", "SHAMAN", 72, true }, { "Sable", "ROGUE", 51 } }

-- The px meter settings st need for n rows.
local function meterHigh(st, n)
    local o = Meter.SizesFor(st, 1)
    local g = Meter.BodyFrame(st, 1)
    local top = g and g.contentTop or ns.Construct.PanelTop(o.preset, o)
    return Geometry.Even(top + Meter.ReadoutLead(st, 1) + n * (o.rowHeight + o.rowGap) - o.rowGap + o.pad + Meter.TotalsFoot(st, 1, o.pad))
end

-- The damage meter in parent, w by h px. as: as WM.DrawSample takes it.
local function meter(parent, w, h, as)
    local m = WM.NewSample(parent)
    as = as or {}
    as.rows = ROWS
    WM.DrawSample(m, Meter.Settings("main"), 1, w, h, "main", as)
    return m
end

local FREE = 28                         -- px between two windows that stand apart

local function threat(p, host, w, h, dock)
    local st, M, T = newStage(p, host, w, h), Meter.Settings("main"), Threat.Settings()
    local mw, D = Layout.Px(M.w, 1), Threat.DOCK
    local below, free = dock == "below", dock == "free"
    local tw = Layout.Px(below and M.w or free and T.w or T.dockW, 1)
    local th = Geometry.Even(Threat.RowsHeight((Threat.SizesFor(T, 1)), #AGGRO))
    local high = meterHigh(M, #ROWS)
    if below then high = math.max(high, meterHigh(M, 2) + th + D.gap) end
    local clip = not (below or free) and frame(st.frame)
    local m = meter(st.frame, mw, high)
    put(m.frame, st, dock == "left" and tw + D.margin or 0, 0)
    if free then
        local t = WT.NewSample(st.frame, "Threat")
        WT.DrawSample(t, T, 1, tw, th, AGGRO)
        put(t.frame, st, mw + FREE, FREE)
        return st.Fit(mw + FREE + tw, math.max(high, FREE + th))
    end
    clip = clip or frame(m.frame, D.over)
    clip:SetClipsChildren(true)
    local t = WT.NewSample(clip, "Threat")
    WT.DrawSample(t, T, 1, tw, th, AGGRO)
    local tab = frame(clip:GetParent())
    tab:SetFrameLevel(clip:GetFrameLevel() + 10)
    Threat.PaintTab(tab, Render.NewView(tab, { id = "tab", level = tab:GetFrameLevel() }), dock, T, 1)
    local rows = 0
    slides(st, math.max(T.slideTime, 0.01), function(k)
        Threat.PlaceSlide(dock, m.frame, clip, t.frame, tab, 1, k, tw, th, th)

        -- The rows stop above a window below them while it is out.

        local room = below and k > 0 and th + D.gap or 0
        if room == rows then return end
        rows = room
        WM.DrawSample(m, M, 1, mw, high, "main", { rows = ROWS, reserve = room })
    end)
    st.Fit(below and mw or mw + tw + D.margin, high + (below and D.tabW or 0))
end

-- == The map, the quests and the meter ==

local QUESTS = { { "The People's Militia", "Defias Trappers slain", "5/15", over = 0 }, { "Red Leather Bandanas", "Bandanas", "9/15", over = 1 },
    { "Poor Old Blanchy", "Sacks of Oats", "3/8", over = -2 } }
local LAND = 128                        -- the map's ground is drawn in a square this wide

-- The ground of a zone, drawn over map frame mm, side px wide: the game's own map cannot be shown twice.
local function land(mm, side)
    local k = side / LAND
    local g = newPen(mm, k)
    g:Fill(0, 0, LAND, LAND, S.grass, 1, -1)
    local at = Render.Area(g.frame, "BACKGROUND", 0)
    g:At(at, 0, 0, LAND, LAND)
    local unit = Geometry.Px(g.frame, 1)
    local road = { { 2, 97 }, { 34, 84 }, { 62, 78 }, { 90, 62 }, { 126, 30 } }
    for i = 1, #road - 1 do
        local a, b = road[i], road[i + 1]
        local t = Render.Unsnapped(Render.Solid(g.frame, "BACKGROUND", 2))
        Render.Stroke(t, at, { a[1] * k, a[2] * k }, { b[1] * k, b[2] * k }, 8 * k, 8 * k, unit)
        Render.Paint(t, S.road, 1)
    end
    for i, d in ipairs({ { 72, 76, 48, 30, S.lake }, { 14, 34, 9, 9, S.tree }, { 29, 28, 8, 8, S.tree }, { 78, 24, 9, 9, S.tree }, { 26, 98, 9, 9, S.tree },
        { 60, 104, 8, 8, S.tree }, { 104, 58, 8, 8, S.tree }, { 48, 54, 8, 8, S.tree } }) do
        local t = Render.Solid(g.frame, "BACKGROUND", i == 1 and 1 or 3)
        t:SetTexture(Media.DISC[64])
        g:At(t, d[1], d[2], d[3], d[4])
        Render.Paint(t, d[5], 1)
    end
    g:On():Shape({ { 63, 54 }, { 69, 70 }, { 63, 66 }, { 57, 70 } }, C.white, 1.5)
end

-- The map with its texts and the strip under it, at the stage's corner. Its frame, its width and how far down it all reaches, px. Daylight UI's
-- info panel writes the texts and the strip, so while it is off the map is drawn without them.
local function map(st, token, joined)
    local mm = frame(st.frame, 2)
    local side = MM.MapSize()
    mm:SetScale(Daylight.Minimap.PanelScale())
    mm:SetSize(side, side)
    mm:SetPoint("TOPLEFT", st.frame, "TOPLEFT", 0, 0)
    local w = math.floor(Geometry.SizePx(mm) + 0.5)
    land(mm, w)
    local set, texts = MM.NewSample(st.frame), {}
    set.strip:SetFrameLevel(mm:GetFrameLevel() + 20)
    Daylight.Minimap.DrawMapTexts(texts, mm, token)
    local zone = texts.location and texts.location:IsShown() and texts.location.text
    if zone then MM.ZoneTag(zone, mm, texts.coords) end

    -- Their sizes are set too: a border drawn before the client has worked its place out draws nothing.

    for _, f in ipairs({ set.ring, set.shade, set.strip }) do f:SetSize(Geometry.Px(f, w), Geometry.Px(f, w)) end
    MM.PaintSample(set, mm, mm, token, zone or nil, joined)
    local gap = joined and MM.Joint() or ns.Get("minimap.gap")
    local strip = MM.StripOn() and Daylight.Minimap.SampleAvailable()
    set.strip:SetShown(strip)
    if not strip then return mm, w, w end
    local words, least = Daylight.Minimap.SampleTexts(MM.PANEL, MM.SPEC, token)
    MM.DressSample(set, words, least, Geometry.Px(set.strip, w), set.strip:GetHeight())
    return mm, w, w + gap + ns.Get("minimap.height")
end

-- The quest list at top px, w px wide. joined: it is a part of the window. Its height in px.
local function quests(st, top, w, tight, joined)
    local f = frame(st.frame, joined and 1 or 2)
    local _, _, look = ns.WindowPreview.TrackerSize()
    local s = Layout.PxPerUnit() * look.live
    put(f, st, 0, top)
    f:SetSize(Geometry.Px(f, w), 1)
    local h = ns.WindowPreview.NewList(f, { w = w / s, quests = QUESTS, bare = joined }).Lay(s, tight)
    f:SetHeight(Geometry.Px(f, h))
    if joined then
        local r = MM.JoinedLook("top")
        r.w, r.h, r.cut = w, h, 0
        Render.HousingPaint(Render.Housing(f, { id = "log" }), r)
    end
    return h
end

-- how: "apart", "quests", "all" or "drawer". least: as the stage's Fit takes it.
local function column(p, host, w, h, how, tight, least)
    local st, joined = newStage(p, host, w, h), how ~= "apart"
    local mm, wide, foot = map(st, WPv.OwnClass(), joined)
    local joint, apart = MM.Joint(), ns.Get("minimap.gap") + 6
    local top = foot + (joined and joint or apart)
    local log = top + quests(st, top, wide, tight, joined)
    local high = meterHigh(Meter.Settings("main"), #ROWS)
    if how == "drawer" then
        local D, clip = Column.DRAWER, frame(st.frame)
        clip:SetClipsChildren(true)
        local m = meter(clip, wide, high, { join = MM.JoinedLook("top") })
        local tab = frame(st.frame, 40)
        local view, was = Render.NewView(tab, { id = "tab", level = tab:GetFrameLevel() }), nil
        slides(st, D.time, function(k, open)
            if open ~= was then Column.PaintTab(tab, view, open) end
            was = open
            Column.PlaceDrawer(clip, m.frame, tab, mm, k,
                { w = wide, meter = high, joint = joint, foot = log + math.floor(k * (joint + high) + 0.5), lifted = false })
        end)
        return st.Fit(wide, log + joint + high + D.tabGap + D.tabH)
    end
    local m = meter(st.frame, wide, high, how == "all" and { join = MM.JoinedLook("top") } or nil)
    local at = log + (how == "all" and joint or how == "quests" and FREE or apart)
    put(m.frame, st, 0, at)
    st.Fit(wide, at + high, least)
end

-- == The combat text ==

-- Px as drawn at 1440 high: the half of the picture's width, the enemy's place from the top, yours, your figure's height, and how far from your
-- middle the numbers round you rise.
local FIGHT = { half = 292, foe = 285, you = 610, figure = 230, out = 128, high = 640 }

-- An enemy with your hits beside its nameplate, over your figure with what you take and heal, in look.
local function fight(p, host, w, h, look)
    local st = newStage(p, host, w, h)
    local k, px = Geometry.ScreenPx(1000) / 1000, Geometry.Px(st.frame, 1)
    local function spot(parent, x, y)
        local f = frame(parent)
        f:SetSize(px, px)
        f:SetPoint("CENTER", st.frame, "TOPLEFT", x * k * px, -y * k * px)
        return f
    end
    local foe, you = spot(st.frame, FIGHT.half, FIGHT.foe), spot(st.frame, FIGHT.half, FIGHT.you)
    local draw, plate = ns.WorkspacePlatePreview.One(foe, "threat")
    if draw and draw() then
        plate:ClearAllPoints()
        plate:SetPoint("CENTER", foe)
    else
        plate = nil
    end
    local tall = FIGHT.figure * k
    local broad = tall * Style.EYES.figure.aspect
    Render.FigurePaint(Render.Figure(st.frame, you), Media.FIGURES .. (WPv.OwnClass() or "SHAMAN") .. ".tga", broad, tall,
        { x = -broad / 2, y = 0, color = C.white, alpha = 1 })

    local over = frame(st.frame, 10)
    over:SetAllPoints(st.frame)
    local view = Text.New(over)

    -- The stage runs it, so the view has no timer of its own.

    view.look, view.still = look, true
    local to = { foe = view:Hits(plate or foe, plate ~= nil), hurt = view:Stream("hurt", spot(over, FIGHT.half - FIGHT.out, FIGHT.you - FIGHT.figure / 2)),
        heal = view:Stream("heal", spot(over, FIGHT.half + FIGHT.out, FIGHT.you - FIGHT.figure / 2)) }
    local now = 0

    -- Goes on by dt s and says what comes in that time.

    local function go(dt)
        view:Step(dt)
        for _, e in ipairs(Text.SHOW) do
            if e[1] >= now and e[1] < now + dt then view:Play(to[e[2]], e) end
        end
        now = now + dt
        if now >= Text.EVERY then now = 0 end
    end
    for _ = 1, 22 do go(0.1) end
    view:Landed()
    st.Fit(2 * FIGHT.half * k, FIGHT.high * k)
    frame(st.root):SetScript("OnUpdate", function(_, dt) if Passage.Moves() then st.At(go, math.min(dt, 0.1)) end end)
end

-- == The pictures ==

local MODULE = Pictures.MODULE
local function live(size, draw) return { size, function(...) ns.Links.LineFrom(LINE, draw, ...) end, live = true } end

DRAW.bars = live(MODULE, function(p, _, host, w, h) bars(p, host, w, h, "lean", 12, 3) end)
DRAW.buttons = live(MODULE, function(p, o, host, w, h) bars(p, host, w, h, o.option, 8, 2) end)
DRAW.chat = live(MODULE, function(p, _, host, w, h)
    local st, M = newStage(p, host, w, h), Meter.Settings("main")
    local high, wide = meterHigh(M, #ROWS), Layout.Px(M.w, 1)
    put(meter(st.frame, wide, high).frame, st, 0, 0)
    st.Fit(wide, high)
end)
DRAW.map = live(MODULE, function(p, _, host, w, h) column(p, host, w, h, "all", false, 0.68) end)
DRAW.column = live(MODULE, function(p, o, host, w, h) column(p, host, w, h, o.option, o.tight) end)
DRAW.threat = live(MODULE, function(p, o, host, w, h) threat(p, host, w, h, o.option) end)
DRAW.text = live(MODULE, function(p, o, host, w, h) fight(p, host, w, h, o.option) end)
