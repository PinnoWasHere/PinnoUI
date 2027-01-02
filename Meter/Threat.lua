-- The production threat window: Daylight UI's threat list on the outlined body the meter uses
-- (Study 038 A, D10), or on the 009 panel by choice. The title names the mob and your percent
-- stands at the right in your standing's color; the rows are the meter's; a 2 px pull line marks
-- where your threat would pull (owner, 2026-12-03). It sizes for its Rows count and shrinks to
-- the rows it shows, as Daylight UI's own window does (owner, 2026-12-12).
--
-- It stands free, or docks beside or below a meter window of PenUltimate UI's and slides out of the
-- meter's edge through a clip, as Daylight UI's own threat window slides from its panel
-- (DaylightUI_InfoPanel/ThreatMeter.lua, TM.ApplySlide). A tab on the meter's edge slides it by
-- hand until the next fight starts or ends.
--
-- Daylight UI keeps the data, the secret-safe order and when the window shows; PenUltimate UI stands
-- in for its threat window (Daylight.Take "threat") while this one is up. Settings:
-- docs/specs/threat-parity.md.

local _, ns = ...
if not ns.ready then return end

local Daylight, Panel, Style, Layout, Render, Construct, Geometry =
    ns.Daylight, ns.Panel, ns.Style, ns.Layout, ns.Render, ns.Construct, ns.Geometry

local Threat = {}
ns.Threat = Threat

Threat.ID = "threat"        -- Daylight UI's built-in threat window
Threat.KEY = "threat"       -- PenUltimate UI's instance key (no dot: the fade engine splits on dots)
Threat.HOVER_EVERY = 0.05   -- seconds between looks for the pointer near the edge tab
Threat.TICK = 0.2           -- seconds between reads while it shows, as Daylight UI's
Threat.PULL_PX = 2          -- the pull line, physical px (Structural Weight Standard)
Threat.TANK_PX = 2          -- the tank's mark at its row's start, physical px
Threat.WARN_PCT = 80        -- a row's "warn" standing from here (Daylight UI's Threat.WARN_PCT)
Threat.MOB = "target"       -- the built-in threat window reads your target, as Daylight UI's
Threat.ROWS = 5             -- the Rows setting's default (owner, 2026-12-12)
Threat.MIN_ROWS, Threat.MAX_ROWS = 2, 10   -- Daylight UI's TM.MIN_ROWS and TM.ROWS_RANGE
Threat.SIZE_RULE = 1        -- the store's size rule mark (Threat.SizeRule)

-- The dock (Study 038 A's threat dock), px at local scale 1: the room the clip leaves round the
-- window for its shadow, the edge tab's size, its inset from the window's top and how far past
-- its edges it feels the pointer, and the gap between the meter's last row and a window docked
-- below it (Daylight UI's TM.BELOW_GAP). over is how many frame levels a window below sits over
-- its meter.
Threat.DOCK = { margin = 8, tabW = 10, tabH = 22, tabTop = 7, tabReach = 4, line = 1, mark = { 6, 4, 6 }, gap = 4, over = 10 }
Threat.DOCKS = { left = true, right = true, below = true }
Threat.MIN_DOCK_W, Threat.MAX_DOCK_W = 100, 600

-- The row styles: Full Chromatic is the curated one, as the meter's (Meter.ROW_STYLES); Thin
-- Track and Full Row keep the threat window's earlier sizes, 11 and 10 text and Porcelain.
Threat.ROW_STYLES = {
    chromatic = ns.Meter.ROW_STYLES.chromatic,
    thin = { rowHeight = Panel.ROW_STYLES.thin.rowHeight, rowGap = Panel.ROW_STYLES.thin.rowGap,
        trackHeight = Panel.ROW_STYLES.thin.trackHeight, textSize = 11, valueSize = 10, material = "Porcelain" },
    full = { rowHeight = Panel.ROW_STYLES.full.rowHeight, rowGap = Panel.ROW_STYLES.full.rowGap,
        textSize = 11, valueSize = 10, material = "Porcelain" },
}

-- PenUltimate UI's own settings (px at local scale 1). Panel and row values as the meter's. rows is
-- the row count the window is sized for; it is PenUltimate UI's own, never Daylight UI's threat.rows.
local CHROMATIC = Threat.ROW_STYLES.chromatic
Threat.DEFAULTS = {
    w = 280, rows = Threat.ROWS, header = 18, pad = 6, primaryV = 15, secondaryV = 10,
    -- The window: "rail" (the meter's outlined body; the stored name is the meter's) or "panel".
    windowStyle = "rail",
    rowStyle = "chromatic", rowHeight = CHROMATIC.rowHeight, rowGap = CHROMATIC.rowGap,
    trackHeight = Panel.ROW_STYLES.thin.trackHeight, textSize = CHROMATIC.textSize, valueSize = CHROMATIC.valueSize,
    font = Style.TYPE.body.font, titleFont = Style.TYPE.title.font, titleSize = Style.TYPE.title.size,
    numberFont = Style.TYPE.numbers.font, outline = "", shadow = true, titleCase = "upper",
    shown = true,
    material = CHROMATIC.material, edge = 0, overall = 1, background = 0.8, support = 0.8, architecture = 1,
    reach = 0.4, secondaryReach = 0.192,
    cornerWeight = Construct.PANEL.weight, cornerWeight2 = Construct.PANEL.weight2,
    -- Bars: "class" or "level" (your standing's color on each row; class when values are secret).
    barColor = "class",
    fade = { mode = "never", opacity = 1, alpha = 0, mouseover = true, target = false, targetEnemy = false, delay = 4.5 },

    -- Full Chromatic rows, as the meter's: the row well, the fill and the row text's opacity.
    ["well.on"] = true, ["well.color"] = Style.METER_CHROMATIC.well, ["well.alpha"] = Style.METER_CHROMATIC.wellAlpha,
    ["fill.on"] = true, ["fill.alpha"] = Style.METER_CHROMATIC.fill, ["rowText.alpha"] = 1,

    ["title.color"] = Style.PANEL.text, ["title.alpha"] = 1,

    -- Placement: "free", or docked "left", "right" or "below" a meter window (dockTo, Daylight UI's
    -- window id); the docked width beside it (Study 038 A's 200); the slide's seconds (Daylight
    -- UI's normal motion, 0.2; the study's 300 ms is a demo value); the edge tab.
    dock = "left", dockTo = "main", dockW = 240, slideTime = 0.2,
    ["tab.on"] = true, ["tab.color"] = Style.WINDOW_RAIL.body.color, ["tab.alpha"] = 1,
}
Panel.BodyDefaults(Threat.DEFAULTS)

-- Keys stored only when the player sets them: appearance keys as the meter's (Meter.FOLLOW),
-- with the threat window's row styles, its look and its dock.
Threat.LOOK_KEYS = { "windowStyle", "well.on", "well.color", "well.alpha", "fill.on", "fill.alpha", "rowText.alpha",
    "title.color", "title.alpha" }
Threat.DOCK_KEYS = { "dock", "dockTo", "dockW", "slideTime", "tab.on", "tab.color", "tab.alpha" }
Threat.FOLLOW = {
    keys = { "overall", "background", "support", "architecture", "edge", "rowStyle", "rowHeight", "rowGap",
        "material", "trackHeight", "textSize", "valueSize", "primaryV", "secondaryV", "cornerWeight", "cornerWeight2",
        "header", "font", "titleFont", "numberFont", "titleSize" },
    filled = { overall = 1, background = 0.8, support = 0.8, architecture = 1, edge = 1, rowHeight = 18, rowGap = 2,
        material = "SoftRelief", primaryV = 15, secondaryV = 10, header = 18,
        font = Style.FILLED_FONTS.body, titleFont = Style.FILLED_FONTS.body, numberFont = Style.FILLED_FONTS.numbers,
        titleSize = 11 },
    since = { rowHeight = 3, rowGap = 3, material = 4, primaryV = 5, secondaryV = 5, header = 6,
        font = 8, titleFont = 8, numberFont = 8, titleSize = 13 },
    -- An untouched Header height reads the curated header at local scale 1 (the window has no
    -- close glyph).
    computed = {
        header = function(st)
            return Construct.HeaderHeight(nil, { header = Threat.DEFAULTS.header, titleSize = math.max(4, Threat.HeaderTextSize(st)),
                weights = ns.Meter.Weights(st) })
        end,
    },
    retired = { "illumination" },
    styled = { key = "rowStyle", values = Threat.ROW_STYLES },
    inherits = { valueSize = "textSize" },
}
for _, list in ipairs({ Threat.LOOK_KEYS, Panel.BODY_KEYS, Panel.RULE_KEYS, Threat.DOCK_KEYS }) do
    for _, k in ipairs(list) do Threat.FOLLOW.keys[#Threat.FOLLOW.keys + 1] = k end
end
Threat.FOLLOW.link, Threat.FOLLOW.linked = ns.Links.Stage(Threat.KEY)
Panel.LinkSections(Threat.KEY, Panel.BODY_KEYS, "")
ns.Links.Section(Threat.KEY, "text", { "font", "numberFont", "titleFont", "outline", "shadow", "titleCase", "textSize",
    "valueSize", "titleSize", "rowText.alpha", "title.color", "title.alpha" })
Threat.SIZE_KEYS = { "w", "rows" }
Threat.CONTENT_KEYS = { "header", "pad", "rowHeight", "rowGap", "trackHeight", "textSize", "valueSize", "font", "titleFont", "titleSize",
    "numberFont", "outline", "shadow", "titleCase" }
Threat.MIN_W, Threat.MAX_W = 100, 1200

-- While PenUltimate UI's threat window exists: { store, host, clip, p, grip, pull, held, live, dock,
-- slide, manual, tab, driver }.
local inst
local ticker, events, handles

-- == Settings ==

-- The size rule, once per store (owner, 2026-12-12): a window starts at PenUltimate UI's width and
-- Threat.ROWS rows, never at Daylight UI's threat window's size. A store whose size an earlier
-- build copied from Daylight UI (its mark inherited) drops its height and the old mark, so it
-- takes the default Rows count; its width stays. A height set by hand on such a store cannot be
-- told from the copied one and goes too. sizeRule marks the store; Threat.RowsRule then turns a
-- height set afterwards into a row count.
function Threat.SizeRule(store)
    if rawget(store, "sizeRule") == Threat.SIZE_RULE then return end
    if rawget(store, "inherited") == true then store.h = nil end
    store.inherited = nil
    store.sizeRule = Threat.SIZE_RULE
end

-- The dock rule, once per store (D4, an explicit stored value wins): a store with no stored dock
-- that the player placed or sized before the dock existed stays free, so an upgrade never moves
-- a window the player put somewhere. Placed is a saved spot on the window's mover (Daylight UI's
-- positions, Daylight.Mover.Saved); sized is a stored height, or a stored width or row count
-- other than the defaults the store was filled with. Such a store gets dock = "free", stored; any
-- other store follows the curated dock.
Threat.DOCK_RULE = 1
Threat.FILLED_W = 240      -- the width earlier builds filled in

-- placed: whether that spot is saved, for a store of a profile not in use (Profiles.lua).
function Threat.DockRule(store, placed)
    if rawget(store, "dockRule") == Threat.DOCK_RULE then return end
    store.dockRule = Threat.DOCK_RULE
    if rawget(store, "dock") ~= nil then return end
    local w, rows = rawget(store, "w"), rawget(store, "rows")
    local sized = rawget(store, "h") ~= nil or (w ~= nil and w ~= Threat.DEFAULTS.w and w ~= Threat.FILLED_W)
        or (rows ~= nil and rows ~= Threat.DEFAULTS.rows)
    if placed == nil then placed = Daylight.Mover.Saved(Layout.MoverKey(Threat.KEY)) ~= nil end
    if sized or placed then store.dock = "free" end
end

-- What first use does to a store's settings.
local function prepare(store)
    Threat.DockRule(store)
    Threat.SizeRule(store)
    Layout.Fill(store, Threat.DEFAULTS, Threat.FOLLOW)
    Threat.RowsRule(store)
end

function Threat.Store()
    local store = Layout.Store(Threat.KEY)
    if not store then return nil end
    prepare(store)
    return store
end

local draft = Layout.Drafts(prepare)

-- The window's settings for the Settings page: the window's, else as it would draw them once made
-- (Layout.Drafts), which saves nothing. Then the saved table alone, or nil, and the table an edit
-- goes into, made when none is saved.
function Threat.Settings() return inst and inst.store or draft(Threat.KEY) end
function Threat.Saved() return inst and inst.store or Layout.Peek(Threat.KEY) end
function Threat.Edit() return inst and inst.store or Threat.Store() end

-- == Drawing ==

-- The height in px of n rows in panel options o, as the window lays them out (Panel.RowsThatFit
-- fits exactly n): from the body's content top, or under the panel's header.
function Threat.RowsHeight(o, n)
    local top = o.contentTop or Construct.PanelTop(o.preset, o)
    return top + n * (o.rowHeight + o.rowGap) - o.rowGap + o.pad
end

-- The nearest whole row count to a height of h px at local scale 1 in settings st, from
-- Threat.MIN_ROWS to Threat.MAX_ROWS (Daylight UI's TM.Resized snaps its grip the same way,
-- DaylightUI_InfoPanel/ThreatMeter.lua:773-782).
function Threat.RowsFor(st, h)
    local o = Threat.SizesFor(st, 1)
    local pitch = o.rowHeight + o.rowGap
    local top = o.contentTop or Construct.PanelTop(o.preset, o)
    local n = math.floor((h - top - o.pad + o.rowGap) / pitch + 0.5)
    return math.max(Threat.MIN_ROWS, math.min(Threat.MAX_ROWS, n))
end

-- The rows rule (owner, 2026-12-12): a height an earlier build stored becomes the nearest row
-- count once, and the height goes. A store with no height keeps its count.
function Threat.RowsRule(store)
    local h = rawget(store, "h")
    if h == nil then return end
    store.h = nil
    if type(h) == "number" then store.rows = Threat.RowsFor(store, h) end
end

-- The window's panel options at local scale s from its settings st, w px wide at local scale 1
-- (st.w when absent), and its outlined body's layout (Panel.BodyFrame; nil for the panel). The
-- content starts at the body's top (o.contentTop); Threat.Shell chooses the shell. The
-- panel-windows probe draws its 009 fixture with them too. The height is st.rows rows at s, so
-- the rows snapped at s always fit.
function Threat.SizesFor(st, s, w)
    local px = function(k) return Layout.Px(st[k], s) end
    local o = {
        w = Layout.Px(w or st.w, s), pad = px("pad"), primaryV = px("primaryV"),
        secondaryV = px("secondaryV"), rowHeight = math.max(1, px("rowHeight")), rowGap = px("rowGap"),
        textSize = math.max(4, px("textSize")), valueSize = math.max(4, px("valueSize")), font = st.font,
        preset = Construct.PANEL.preset,
        titleFont = st.titleFont, titleSize = math.max(4, px("titleSize")),
        numberFont = st.numberFont, outline = st.outline, shadow = st.shadow, titleCase = st.titleCase,
        material = st.material, edge = st.edge, reach = st.reach, secondaryReach = st.secondaryReach,
        background = st.background * st.overall, support = st.support * st.overall, overall = st.overall,
        architecture = st.architecture * st.overall, tone = "pure", rowFade = true, weights = ns.Meter.Weights(st),
    }
    o.titleSize = math.max(4, Layout.Px(Threat.HeaderTextSize(st), s))
    o.header, o.headerRule = Panel.HeaderSetting(st, s, Threat.DEFAULTS)
    for k, v in pairs(Panel.RowStyle(st.rowStyle, s, st)) do o[k] = v end
    Panel.RowLook(o, st, s)
    local g = Panel.BodyFrame(st, s, Threat.DEFAULTS)
    o.contentTop = g and g.contentTop or false
    o.h = Threat.RowsHeight(o, st.rows)
    return o, g
end

-- The text the header holds, px at local scale 1: the title and your percent share the
-- header's font and size.
function Threat.HeaderTextSize(st)
    return st.titleSize
end

-- The px panel p's title may take at local scale s: up to the window's edge, or to your percent with a target (Panel.TitleRoom).
local function titleRoom(p, s)
    local right = p.targeted and p.yoursW and 2 * p.o.pad + 2 + p.yoursW or p.edge or 0
    local room = Panel.TitleRoom(p, s, right)
    p.title:SetWidth(Geometry.Px(p.frame, room))
    return room
end

-- The header's texts on panel p at local scale s: the title on the band (the body's, or the
-- panel's own placing), your percent at the right on the same line, the title ending before it.
local function headerTexts(p, s)
    local f = p.frame
    if p.o.shell == false then Panel.BodyTitle(p, s) end
    if not p.yours then return end
    p.yours:ClearAllPoints()
    p.yours:SetPoint("RIGHT", f, "TOPRIGHT", -Geometry.Px(f, p.o.pad + 2), -Geometry.Px(f, p.band.h / 2))
end

-- Draws panel p's window for settings st at local scale s from its panel options o and body g
-- (Threat.SizesFor): the outlined body through the meter's code path (Panel.DrawBody) or the 009
-- panel, the title and your percent on the header band, both at Overall. Returns the band.
function Threat.Shell(p, st, s, o, g)
    o.w = Geometry.Even(o.w)
    local band = Panel.DrawBody(p, st, s, o, g)
    if p.yours then
        if p.yours:GetParent() ~= p.ink then p.yours:SetParent(p.ink) end
        Render.Font(p.yours, p.o.titleFont, p.o.titleSize)

        -- Room for three digits, so the title stands still while the percent runs.

        p.yours:SetText("000%")
        p.yoursW = math.ceil(p.yours:GetStringWidth() / Geometry.Px(p.frame, 1))
        p.yours:SetText("")
    end
    headerTexts(p, s)
    Panel.TitleTag(p, p.title, s, st["title.color"], st["title.alpha"] * st.overall, titleRoom(p, s))
    return band
end

-- Your standing's color for the percent in the header (Style.GOOD, and Daylight UI's WARN and BAD).
local LEVEL = { warn = "WARN", aggro = "BAD" }
local function levelColor(level)
    if level == "safe" then return Style.GOOD end
    local colors = ns.API.Colors and ns.API.Colors()
    local c = level and type(colors) == "table" and colors[LEVEL[level]]
    return type(c) == "table" and c or Style.PANEL.text
end

-- A row's standing from its plain percent ("safe", "warn", "aggro"), as Daylight UI's
-- ThreatView.LevelOf. Plain values only: the secret path never calls it.
local function levelOf(scaled)
    if scaled >= 100 then return "aggro" end
    if scaled >= Threat.WARN_PCT then return "warn" end
    return "safe"
end

-- A row's bar color and gradient stops in settings st: by standing when chosen (plain rows
-- only), else the meter's class colors, the Study 028 class pair under Full Chromatic.
function Threat.RowColors(st, class, scaled, secret)
    if st.barColor == "level" and not secret then return levelColor(levelOf(scaled)), nil end
    local c, stops = ns.Meter.RowColors(st, class)
    return c, stops
end

-- The marks over the rows of a panel with options o, in view: the pull line (x px into the
-- content, h px tall, in Daylight UI's pull color, none when x is nil) and the tank's 2 px
-- accent from the top of row tank for the row height, in either row style, both at Overall.
-- view is a Render view with id "pull"; the meter-rows probe draws its fixture's marks with it too.
function Threat.DrawMarks(view, o, x, h, tank)
    local list = Style.PanelContext({ pull = Daylight.Threat.Setting("pullColor") or Style.PANEL.accent })
    local k = o.overall or 1
    if x then
        list[#list + 1] = { key = "pull", host = "pull", role = "accent", layer = "OVERLAY", sub = 0,
            x = x, y = 0, w = Threat.PULL_PX, h = h, alpha = k, tint = { a = "pull" } }
    end
    if tank then
        list[#list + 1] = { key = "tank", host = "pull", role = "accent", layer = "OVERLAY", sub = 1,
            x = 0, y = (tank - 1) * (o.rowHeight + o.rowGap), w = Threat.TANK_PX, h = o.rowHeight, alpha = k,
            tint = { a = "accent" } }
    end
    Render.Execute(view, list)
end

local function drawMarks(x, h, tank) Threat.DrawMarks(inst.pull, inst.p.o, x, h, tank) end

local applySlide

-- The panel h px tall, from its top. The outlined body is painted again at the new height, and the
-- dock's clip, tab and the meter's reserved room follow it.
local function setHeight(p, h)
    if p.h == h then return end
    local s = inst.place.s
    Panel.SetSize(p, p.w, h)
    if inst.g then Panel.PaintBody(p, inst.store, s, inst.g) end
    headerTexts(p, s)
    if inst.dock then applySlide() end
end

-- Moves the panel's height to inst.fit.to over Daylight UI's NORMAL. It runs only while the height moves.
local function growing(self, dt)
    local g = inst.fit
    if not (g and inst.place) then return self:Hide() end
    g.t = g.t + dt
    local k = math.min(1, g.t / g.lasts)
    setHeight(inst.p, k < 1 and math.floor(g.from + (g.to - g.from) * (1 - (1 - k) * (1 - k)) + 0.5) or g.to)
    if k >= 1 then
        inst.fit = nil
        self:Hide()
    end
end

-- The panel as tall as n rows: eased while it is in sight, at once otherwise.
local function fitTo(p, n)
    inst.rowsShown = n
    local h, g = Threat.RowsHeight(p.o, n), inst.fit
    if h == (g and g.to or p.h) then return end
    if not (p.frame:IsVisible() and ns.Passage.Moves()) then
        inst.fit = nil
        return setHeight(p, h)
    end
    inst.fit = { from = p.h, to = h, t = 0, lasts = ns.Passage.Seconds() }
    if not inst.grower then
        inst.grower = CreateFrame("Frame")
        inst.grower:SetScript("OnUpdate", growing)
    end
    inst.grower:Show()
end

-- Reads Daylight UI's threat list for the Rows count and draws it. The window is as tall as
-- the rows it shows, at least Threat.MIN_ROWS, so a short list or no target sits in a small
-- box (Daylight UI's TM.Draw, DaylightUI_InfoPanel/ThreatMeter.lua:286-314). Secret rows (a
-- boss) are drawn as given, in Daylight UI's order, as percent of 100, with no pull line and no
-- tank mark (Daylight UI orders them by role instead); plain rows against the bars' max. Every
-- text, bar and mark takes Overall.
function Threat.Draw()
    local p = inst and inst.p
    if not (p and p.frame:IsShown()) then return end
    local st = inst.store
    local count = st.rows
    local sample = Layout.Unlocked()
    local rows, secretRows, pull, top, sampleMob = Daylight.Threat.Rows(count, Threat.MOB, sample)
    fitTo(p, math.min(count, math.max(rows and #rows or 0, Threat.MIN_ROWS)))
    if p.targeted ~= (rows ~= nil) then
        p.targeted = rows ~= nil
        p.tag.room = titleRoom(p, inst.place.s)
    end
    if not rows then
        Panel.SetTitle(p, "No target")
        p.yours:SetText("")
        Panel.HideRowsFrom(p, 0)
        return drawMarks(nil)
    end

    -- The mob's name may be secret: handed to the title whole.

    if sampleMob ~= nil then Panel.SetTitle(p, sampleMob) else Panel.SetTitle(p, Daylight.Threat.UnitName(Threat.MOB)) end
    local mine
    for _, e in ipairs(rows) do if e.me then mine = e end end
    if mine then
        if secretRows then p.yours:SetFormattedText("%.0f%%", mine.scaled)
        else p.yours:SetFormattedText("%d%%", math.floor((mine.scaled or 0) + 0.5)) end
        Render.TextColor(p.yours, levelColor(not sample and Daylight.Threat.Level(Threat.MOB) or nil), st.overall)
    else
        p.yours:SetText("")
    end
    local n = math.min(#rows, count)
    local ink = Panel.RowTextAlpha(p)
    local tank
    for i = 1, n do
        local e = rows[i]
        local c, stops = Threat.RowColors(st, e.class, e.scaled, secretRows)
        -- Names in Daylight UI's threat name color (Meter.TextColors).
        local tc, vc = ns.Meter.TextColors("threat", e.class)
        if secretRows then
            Panel.SetRow(p, i, e.scaled, 100, nil, nil, c, stops, tc, vc)
            p.rows[i].value:SetFormattedText("%.0f%%", e.scaled)
        else
            Panel.SetRow(p, i, e.value, top, nil, nil, c, stops, tc, vc)
            p.rows[i].value:SetFormattedText("%d%%", math.floor(e.scaled + 0.5))
            if e.tank == true and not tank then tank = i end
        end
        p.rows[i].name:SetText(e.name)
        -- Your own number in the accent, as Daylight UI marks your row.
        if e.me == true then Render.TextColor(p.rows[i].value, Style.PANEL.accent, ink) end
    end
    Panel.HideRowsFrom(p, n)
    local o = p.o
    if secretRows or not pull or n == 0 or Daylight.Threat.Setting("pullLine") == false then return drawMarks(nil, nil, tank) end
    local cw = p.w - 2 * o.pad
    local x = math.min(cw - Threat.PULL_PX, math.floor(cw * math.min(1, pull / top) + 0.5))
    drawMarks(x, n * (o.rowHeight + o.rowGap) - o.rowGap, tank)
end

-- == The dock ==

-- One rule places the docked window (Construct.DockPlace). Threat.Placement reads the frames and
-- hands their rects to it; Threat.OutState says whether the window is out; the appliers below
-- set the clip, the panel, the tab, the meter's reserved room and the slide from those two
-- answers and decide nothing.

local function shownMeter(m)
    local f = m and m.held and m.p and m.p.frame
    return f and f:IsShown() and f or nil
end

-- The meter window the dock follows: dockTo, else main.
local function meterOf(id)
    local M = ns.Meter
    return M.Instance and (M.Instance(id) or M.Instance("main")) or nil
end

local function screenRect(f)
    local l, r, t, b = Geometry.ScreenRect(f)
    return l and { l = l, r = r, t = t, b = b } or nil
end

-- The edge tab's size in px at local scale s: across the edge, then along it.
local function tabSize(s)
    local D = Threat.DOCK
    return Layout.Px(D.tabW, s), Layout.Px(D.tabH, s)
end

-- The window's full height in px at local scale s, as many rows as its Rows setting.
local function fullHeight(st, s)
    local c = inst and inst.heights
    if c and c[s] then return c[s] end
    local h = Threat.SizesFor(st, s).h
    if c then c[s] = h end
    return h
end

-- Where the window goes for settings st: Construct.DockPlace's answer with every number the
-- appliers draw with. w is the width in px at local scale 1 (the meter's below, the docked width
-- beside it, its own free), s the local scale it is drawn at, h its full height in px at s.
-- While docked it also names the meter it hangs on ({ side, id, meter, frame }). Reads the
-- frames; decides nothing.
function Threat.Placement(st)
    local m = meterOf(st.dockTo)
    local mf = shownMeter(m)
    local s = mf and Layout.Scale(mf) or 1
    local tw, th = tabSize(s)
    local q = { dock = st.dock, w = Layout.Px(st.dockW, s), h = fullHeight(st, s), gap = Layout.Px(Threat.DOCK.gap, s),
        screen = screenRect(UIParent), tabW = tw, tabH = th, tabTop = Layout.Px(Threat.DOCK.tabTop, s), others = {} }
    if mf then q.meter = { rect = screenRect(mf), h = m.p.h, keep = ns.Meter.Keep(m.id) or m.p.h } end
    for _, id in ipairs(ns.Meter.Ids()) do
        local other = ns.Meter.Instance(id)
        local f = other ~= m and shownMeter(other)
        local r = f and screenRect(f)
        if r then q.others[#q.others + 1] = r end
    end
    local r = Construct.DockPlace(q)
    if r.mode == "free" then
        r.s = inst and inst.host and Layout.Scale(inst.host) or 1
        r.w, r.h = st.w, fullHeight(st, r.s)
        return r
    end
    r.side, r.id, r.meter, r.frame, r.s, r.h = r.mode, m.id, m, mf, s, q.h
    r.w = r.mode == "below" and m.store.w or st.dockW
    return r
end

-- Whether two placements lay the window out the same: every number the appliers draw with. The
-- window hangs on the meter's frame, so the meter moving changes nothing here.
local function samePlace(a, b)
    if a == nil or b == nil then return a == b end
    return a.mode == b.mode and a.frame == b.frame and a.s == b.s and a.w == b.w and a.h == b.h
        and a.reserve == b.reserve
end

-- The rows meter window id gives up for the window docked below it; 0 gives them back.
local function reserve(id, px)
    local was = inst.reservedId
    if was and was ~= id then ns.Meter.Reserve(was, 0) end
    if id then ns.Meter.Reserve(id, px) end
    inst.reservedId = (id and px > 0) and id or nil
end

-- Frame f's level and every part's under it, each part keeping its height over f as first seen.
local function relevel(f, level)
    if f:GetFrameLevel() == level then return end
    inst.levels = inst.levels or setmetatable({}, { __mode = "k" })
    local H, base = inst.levels, f:GetFrameLevel()
    local function walk(x)
        for _, c in ipairs({ x:GetChildren() }) do
            if not H[c] then H[c] = math.max(1, c:GetFrameLevel() - base) end
            walk(c)
        end
    end
    walk(f)
    f:SetFrameLevel(level)
    local function put(x)
        for _, c in ipairs({ x:GetChildren() }) do
            c:SetFrameLevel(level + H[c])
            put(c)
        end
    end
    put(f)
end

-- The drawing of edge tab t, in Render view of its own, on side of a meter at local scale s: a box in tab.color at tab.alpha,
-- its outline and a three-bar mark in the window's border color, all at Overall. Below, it lies on its side.
function Threat.PaintTab(t, view, side, st, s)
    local w, h = tabSize(s)
    if side == "below" then w, h = h, w end
    t:SetSize(Geometry.Px(t, w), Geometry.Px(t, h))
    local ok, _, class = Daylight.Guarded(UnitClass, "player")
    if not ok then class = nil end
    local v = Style.WindowRailValues(st, class)
    local k = st.overall * st["tab.alpha"]
    local D, list = Threat.DOCK, Style.PanelContext({ tabFill = st["tab.color"], tabMark = v.border.color })
    local line = math.max(1, Layout.Px(D.line, s))
    local function add(key, tint, x, y, rw, rh)
        list[#list + 1] = { key = key, host = "tab", role = "body", layer = "ARTWORK", sub = key == "fill" and 0 or 1,
            x = x, y = y, w = rw, h = rh, alpha = k, tint = { a = tint } }
    end
    add("fill", "tabFill", 0, 0, w, h)
    add("top", "tabMark", 0, 0, w, line)
    add("bottom", "tabMark", 0, h - line, w, line)
    add("left", "tabMark", 0, 0, line, h)
    add("right", "tabMark", w - line, 0, line, h)

    -- The mark: three bars 6, 11 and 16 px along the tab, 2 px in from its edge (Study 038 A).

    local inset = Layout.Px(2, s)
    for i, len in ipairs(D.mark) do
        local at, l = Layout.Px(6 + (i - 1) * 5, s), Layout.Px(len, s)
        if side == "below" then add("mark" .. i, "tabMark", at, inset, line, l)
        else add("mark" .. i, "tabMark", inset, at, l, line) end
    end
    Render.Execute(view, list)
end

-- Whether the tab can be seen: docked, on, the window's own switch on, and some opacity.
local function tabVisible()
    local st = inst.store
    return inst.dock ~= nil and inst.live == true and st["tab.on"] ~= false and st.shown ~= false
        and st.overall * st["tab.alpha"] > 0
end

-- Places clip, window f in it, w by h px and full px at its tallest, and tab t on side of meter frame mf at share k of the slide (0 in,
-- 1 out). Beside, the clip grows out of the meter's edge and the window rides its far edge; below, the clip grows up from the meter's
-- bottom inside it. The clip's alpha follows the slide.
function Threat.PlaceSlide(side, mf, clip, f, t, s, k, w, h, full)
    local M, top = Layout.Px(Threat.DOCK.margin, s), Layout.Px(Threat.DOCK.tabTop, s)
    local function px(n) return Geometry.Px(clip, n) end
    clip:ClearAllPoints()
    f:ClearAllPoints()
    t:ClearAllPoints()
    if side == "below" then
        clip:SetPoint("BOTTOMLEFT", mf, "BOTTOMLEFT", 0, 0)
        clip:SetSize(px(w), px(math.max(0.01, k * h)))
        f:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, 0)
        t:SetPoint("TOPLEFT", mf, "BOTTOMLEFT", px(top), 0)
    else
        if side == "left" then
            clip:SetPoint("TOPRIGHT", mf, "TOPLEFT", 0, px(M))
            f:SetPoint("TOPLEFT", clip, "TOPLEFT", px(M), -px(M))
            t:SetPoint("TOPRIGHT", mf, "TOPLEFT", -px(k * w), -px(top))
        else
            clip:SetPoint("TOPLEFT", mf, "TOPRIGHT", 0, px(M))
            f:SetPoint("TOPRIGHT", clip, "TOPRIGHT", -px(M), -px(M))
            t:SetPoint("TOPLEFT", mf, "TOPRIGHT", px(k * w), -px(top))
        end
        clip:SetSize(px(math.max(0.01, k * (w + M))), px(full + 2 * M))
    end
    clip:SetAlpha(k)
end

-- The slide at its progress. Below, the meter's rows stop above the window while it is out.
applySlide = function()
    local d, sl, p = inst.dock, inst.slide, inst.p
    if not d then return end
    local clip, f, t = inst.clip, p.frame, inst.tab
    local out = sl.p > 0 or sl.goal == 1
    clip:SetShown(out)
    f:SetShown(out)
    if d.side == "below" then reserve(d.id, out and p.h + Layout.Px(Threat.DOCK.gap, d.s) or 0) else reserve(nil, 0) end
    Threat.PlaceSlide(d.side, d.frame, clip, f, t, d.s, sl.p, p.w, p.h, inst.fullH)
    local seen = tabVisible()
    t:SetShown(seen)
    t:EnableMouse(seen and inst.near == true)
    if not out and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

-- How far a slide has come at share t of its time.
function Threat.Ease(t) if t < 0.5 then return 4 * t * t * t end return 1 - ((-2 * t + 2) ^ 3) / 2 end

-- Whether the slide jumps: motion off or no slide time.
local function still()
    local dur = inst.store.slideTime
    return not Daylight.MotionOn() or type(dur) ~= "number" or dur <= 0
end

-- Heads the slide for goal (1 out, 0 in) from where it is. It jumps when motion is off, the slide
-- time is zero, or the placement just changed (inst.jump), so a wanted window never rests in.
-- The driver runs only while the slide moves.
local function slideTo(goal)
    local sl = inst.slide
    if inst.jump or still() then
        inst.jump = false
        sl.p, sl.goal, sl.moving = goal, goal, false
        inst.driver:Hide()
        return applySlide()
    end
    if sl.goal ~= goal or (not sl.moving and sl.p ~= goal) then
        sl.from, sl.goal, sl.t, sl.moving = sl.p, goal, 0, true
    end
    inst.driver:SetShown(sl.moving == true)
    applySlide()
end

-- One frame of the slide. Motion turned off mid-slide ends it at its goal.
local function slideStep(_, elapsed)
    local sl = inst.slide
    if not sl.moving then return inst.driver:Hide() end
    if still() then sl.t = 1
    else sl.t = math.min(1, sl.t + (elapsed or 0) / math.max(inst.store.slideTime, 1e-3)) end
    sl.p = sl.from + (sl.goal - sl.from) * Threat.Ease(sl.t)
    if sl.t >= 1 then
        sl.p, sl.moving = sl.goal, false
        inst.driver:Hide()
    end
    applySlide()
end

-- Whether the pointer is in frame f, or within pad units of its edges, whatever lies over f. A
-- secret answer counts as no.
local function over(f, pad)
    local v = f:IsMouseOver(pad, -pad, -pad, pad)
    return not (issecretvalue and issecretvalue(v)) and v == true
end

-- Whether the pointer is on the meter window, the threat window's clip while it is out, or the
-- tab. The clip reaches past the tab's inner edge all through the slide; the window does not.
local function near()
    local t = inst.tab
    return over(inst.dock.frame, 0) or (inst.clip:IsShown() and over(inst.clip, 0))
        or over(t, Geometry.Px(t, Layout.Px(Threat.DOCK.tabReach, inst.dock.s)))
end

-- The tab shows and takes clicks while the pointer is near.
local function hover()
    local now = near()
    if now == inst.near then return end
    inst.near = now
    Daylight.Fade(inst.tab, now and 1 or 0, "FAST")
    inst.tab:EnableMouse(now)
end

-- Looks every Threat.HOVER_EVERY seconds while the tab is up, as Daylight UI's fold tabs do
-- (DaylightUI_InfoPanel/Panel.lua, Panel.WatchHover). OnEnter cannot tell: the meter's rows and
-- header buttons take the mouse from its frame, and the threat window takes none.
local function watch(self, elapsed)
    self.waited = (self.waited or 0) + (elapsed or 0)
    if self.waited < Threat.HOVER_EVERY then return end
    self.waited = 0
    hover()
end

-- A fight starting or ending clears the tab's manual choice, whether the module is on or off.
-- The listener runs only while a choice stands.
local boundary
local function watchBoundary()
    if not boundary then
        boundary = CreateFrame("Frame")
        boundary:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            if inst then inst.manual = nil end
        end)
    end
    boundary:RegisterEvent("PLAYER_REGEN_DISABLED")
    boundary:RegisterEvent("PLAYER_REGEN_ENABLED")
end

-- The tab's click slides the docked window out or in by hand, until the next fight starts or
-- ends (Daylight UI's TM.manual). A window switched off takes no choice.
function Threat.Toggle()
    if not (inst and inst.dock and inst.live) or inst.store.shown == false then return end
    inst.manual = inst.slide.goal ~= 1
    watchBoundary()
    Threat.Update()
end

-- == Visibility ==

-- Daylight UI's rule for its threat window (its Auto setting).
local function rule() return Daylight.Threat.Wanted(Daylight.Threat.Setting("auto")) end

-- Whether the window is out, from Daylight UI's rule, the tab's manual choice (nil for none),
-- unlock mode and the window's own switch. Pure. Only a fight starting or ending clears the
-- manual choice.
function Threat.OutState(wanted, manual, unlocked, shown)
    if shown == false then return false end
    if unlocked then return true end
    if manual ~= nil then return manual end
    return wanted == true
end

-- Shown: PenUltimate UI's switch for the window, then Daylight UI's own rule (always in unlock).
function Threat.Wanted()
    if not inst then return false end
    return Threat.OutState(rule(), nil, Layout.Unlocked(), inst.store.shown)
end

-- Out: Threat.Wanted, with the tab's choice standing in for Daylight UI's rule while docked.
function Threat.Out()
    if not inst then return false end
    local manual
    if inst.dock then manual = inst.manual end
    return Threat.OutState(rule(), manual, Layout.Unlocked(), inst.store.shown)
end

local function stopTicker()
    if ticker then ticker:Cancel() end
    ticker = nil
end

local function startTicker()
    if not ticker then ticker = C_Timer.NewTicker(Threat.TICK, Threat.Draw) end
end

-- The tab hidden and the hover forgotten, so the tab comes back hidden until the pointer is near.
local function tabAway()
    inst.tab:Hide()
    inst.tab:EnableMouse(false)
    inst.near = false
    Daylight.FadeStop(inst.tab, 0)
end

-- Everything hidden, the slide at rest and in, the meter's rows given back. The next update
-- places the window afresh.
local function hideAll()
    inst.host:Hide()
    inst.p.frame:Hide()
    ns.Passage.End(inst.clip)
    inst.clip:Hide()
    tabAway()
    inst.driver:Hide()
    inst.slide.p, inst.slide.goal, inst.slide.moving = 0, 0, false
    reserve(nil, 0)
    inst.place = nil
    stopTicker()
end

-- == Layout ==

-- Puts the window where placement P says: in the clip on the meter's edge or inside its bottom,
-- or free on its mover frame. Free, the mover's handle comes back on the saved spot; docked, it
-- is suspended and the spot kept (Layout.Active). Then lays the window out at P's width, scale
-- and height.
local function layout(P)
    local p, st, f, clip = inst.p, inst.store, inst.p.frame, inst.clip
    local d = P.mode ~= "free" and P or nil
    inst.dock = d
    Layout.Active(Threat.KEY, inst.live == true and d == nil)
    local parent = d and d.side == "below" and d.frame or UIParent
    if clip:GetParent() ~= parent then clip:SetParent(parent) end
    if d then
        ns.Passage.End(clip)
        clip:SetClipsChildren(true)
        clip:SetScale(d.side == "below" and 1 or d.s)
        inst.tab:SetScale(d.s)
    else
        inst.driver:Hide()
        inst.slide.moving = false
        tabAway()
        reserve(nil, 0)
        clip:SetClipsChildren(false)
        clip:SetAlpha(1)
        clip:ClearAllPoints()
        clip:SetAllPoints(inst.host)
        clip:SetScale(Layout.Scale(inst.host))
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", inst.host, "TOPLEFT", 0, 0)
    end

    -- Below, the window draws over the meter it lies in; else at its own level.

    if d and d.side == "below" then
        clip:SetFrameStrata(d.frame:GetFrameStrata() or "MEDIUM")
        relevel(clip, d.frame:GetFrameLevel() + Threat.DOCK.over)
    else
        clip:SetFrameStrata("MEDIUM")
        relevel(clip, inst.level)
    end
    local s = P.s
    local o, g = Threat.SizesFor(st, s, P.w)
    inst.g = g
    inst.fullH = P.h

    -- Laid out as tall as the rows it last showed, so the next draw paints the body once.

    inst.fit = nil
    o.h = Threat.RowsHeight(o, math.min(st.rows, inst.rowsShown or st.rows))
    Threat.Shell(p, st, s, o, g)
    local host = inst.host
    if not d then host:SetSize(Geometry.Px(host, p.w), Geometry.Px(host, Geometry.Even(inst.fullH))) end
    inst.pull.layer:SetFrameLevel(p.content:GetFrameLevel() + 5)
    inst.grip.Place()
    if d then
        inst.tab:SetFrameLevel(inst.clip:GetFrameLevel() + 10)
        Threat.PaintTab(inst.tab, inst.tabView, inst.dock.side, st, s)
    end
end

-- The meter windows the dock watches: each frame's showing, hiding and size. Hooked once per
-- frame, whether the window docks to it or not.
local hooked = setmetatable({}, { __mode = "k" })
local pending = false
local function soon()
    if pending then return end
    pending = true
    C_Timer.After(0, function()
        pending = false
        if inst and inst.live then Threat.Update() end
    end)
end

local function watchMeters()
    for _, id in ipairs(ns.Meter.Ids()) do
        local m = ns.Meter.Instance(id)
        local mf = m and m.p and m.p.frame
        if mf and not hooked[mf] then
            hooked[mf] = true
            for _, script in ipairs({ "OnShow", "OnHide", "OnSizeChanged" }) do mf:HookScript(script, soon) end
        end
    end
end

-- Every path that shows the window comes here: events, the watches, the setters, a pending
-- timer. It places the window (Threat.Placement), lays it out again when the placement changed
-- or force is set, then applies the out state. After opt-out or global disable it hides the
-- window and stops the ticker.
local function update(force)
    if not inst then return end
    if not (Threat.Wants() and inst.held) then return hideAll() end
    watchMeters()
    local P = Threat.Placement(inst.store)
    local moved = not samePlace(P, inst.place)
    if moved then inst.jump = true end
    if force or moved then
        inst.place = P
        layout(P)
    end
    if inst.dock then
        inst.host:Hide()
        slideTo(Threat.Out() and 1 or 0)
        if inst.slide.goal == 1 then startTicker() end
    else
        local on = Threat.Wanted()
        if on then
            inst.host:Show()
            inst.p.frame:Show()
        end
        ns.Passage.Frame(inst.clip, on, function()
            inst.host:Hide()
            inst.p.frame:Hide()
        end)
        if on then startTicker() else stopTicker() end
    end
    Threat.Draw()
end
Threat.Update = function() update(false) end

-- Lays the window out again where its placement puts it, and shows it as its state says.
function Threat.Layout()
    if not (inst and inst.p) then return end
    inst.heights = {}
    update(true)
end

-- == Window ==

-- The grip's drag range in px at local scale 1: the width's, and Threat.MIN_ROWS to
-- Threat.MAX_ROWS rows tall.
function Threat.GripBounds(st)
    local o = Threat.SizesFor(st, 1)
    return Threat.MIN_W, Threat.RowsHeight(o, Threat.MIN_ROWS), Threat.MAX_W, Threat.RowsHeight(o, Threat.MAX_ROWS)
end

-- The window is a mover frame the Rows count sizes, which unlock mode moves and the grip
-- resizes, as Daylight UI's own threat window is (ThreatMeter.lua:428-439, 656-668), and the
-- panel hung from its top, as tall as the rows shown. The panel lives in a clip frame: free, the
-- clip covers the mover frame and clips nothing; docked, it grows out of the meter's edge.
local function build()
    local st = inst.store
    local host = CreateFrame("Frame", "PenUltimateUIThreat", UIParent)
    host:SetFrameStrata("MEDIUM")
    host:SetClampedToScreen(true)
    host:EnableMouse(false)
    inst.host = host
    local clip = CreateFrame("Frame", "PenUltimateUIThreatDock", UIParent)
    clip:SetFrameStrata("MEDIUM")
    clip:EnableMouse(false)
    inst.clip = clip
    inst.level = clip:GetFrameLevel()
    inst.heights = {}
    local p = Panel.New({ name = "PenUltimateUIThreatPanel", parent = clip, title = "", preset = Construct.PANEL.preset,
        w = st.w, h = Threat.SizesFor(st, 1).h, noDrag = true })
    inst.p = p
    local f = p.frame
    f:SetClampedToScreen(false)
    f:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    f:EnableMouse(false)
    p.yours = Render.Text(Panel.InkHost(p), "GameFontHighlightSmall", Style.PANEL.text)
    p.yours:SetJustifyH("RIGHT")
    inst.pull = Render.NewView(p.content, { id = "pull", level = p.content:GetFrameLevel() + 5 })

    -- The slide (0 in, 1 out), its driver, and the edge tab with its hover watch.
    inst.slide = { p = 0, goal = 0 }
    inst.driver = CreateFrame("Frame", nil, UIParent)
    inst.driver:Hide()
    inst.driver:SetScript("OnUpdate", slideStep)
    local tab = CreateFrame("Button", "PenUltimateUIThreatTab", UIParent)
    tab:SetFrameStrata("MEDIUM")
    tab:SetAlpha(0)
    tab:Hide()
    tab:EnableMouse(false)
    tab:SetScript("OnClick", function() Threat.Toggle() end)
    inst.tab = tab
    inst.tabView = Render.NewView(tab, { id = "tab", level = tab:GetFrameLevel() })

    inst.watcher = CreateFrame("Frame", nil, tab)
    inst.watcher:SetScript("OnUpdate", watch)

    -- Where it goes first: left of PenUltimate UI's main meter, else under the middle.
    local home = { x = 0, y = -200 }
    local meter = ns.Meter.Panel and ns.Meter.Panel("main")
    if meter and meter.frame.GetCenter then
        local cx, cy = meter.frame:GetCenter()
        local ux, uy = UIParent:GetCenter()
        if type(cx) == "number" and type(ux) == "number" then
            local r = meter.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
            home = { x = math.floor((cx * r - ux) - meter.frame:GetWidth() * r + 0.5), y = math.floor((cy * r - uy) + 0.5) }
        end
    end
    Layout.Mover(host, Threat.KEY, "PenUltimate UI threat", home)

    -- The grip stores the width and the nearest whole row count, and the frame snaps to it
    -- (Daylight UI's TM.Resized, ThreatMeter.lua:771-782).

    inst.grip = Layout.Grip(host, {
        mover = Threat.KEY,
        bounds = function() return Threat.GripBounds(inst.store) end,
        onResize = function(w, h)
            st.w, st.rows = w, Threat.RowsFor(st, h)
            Threat.Layout()
        end,
    })
    Daylight.RegisterFade({ key = Threat.KEY, scope = "PenUltimateUI", path = "instances." .. Threat.KEY .. ".fade",
        frames = function() return inst and inst.live and inst.p.frame:IsShown() and { inst.p.frame } or {} end }, "InfoPanel.threat")
end

-- == Lifecycle ==

local GAME_EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED",
    "UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }

local function listen()
    if not events then
        events = CreateFrame("Frame")

        -- Daylight UI sets its combat flag on the same events: read the rule a frame later. The
        -- boundary listener clears the tab's choice (watchBoundary).

        events:SetScript("OnEvent", function() C_Timer.After(0, update) end)
    end
    for _, e in ipairs(GAME_EVENTS) do events:RegisterEvent(e) end
    if not handles and ns.me and ns.me.On then
        handles = { ns.me.On("UnlockChanged", function() update() end),
            ns.me.On("SettingChanged", function(scope, path)
                if scope == "InfoPanel" and type(path) == "string" and path:find("^threat%.") and path ~= "threat.enabled" then
                    ns.Meter.ForgetNameStyles()
                    update()
                end
            end) }
    end
end

local function unlisten()
    if events then events:UnregisterAllEvents() end
    stopTicker()
    if handles and ns.API.Off then
        for _, h in ipairs(handles) do ns.API.Off(h) end
    end
    handles = nil
end

-- Whether PenUltimate UI draws the threat window: PenUltimate UI on, its threat module on, the source up.
function Threat.Wants()
    return ns.ModuleOn("threat") and Daylight.Available("threat")
end

-- A hold an earlier build saved in the active profile (its instances.threat.meterPrior),
-- given back before anything is stood in. True while one is still unresolved.
local function unresolved()
    local db = ns.mod and ns.mod.db
    local saved = type(db) == "table" and type(db.instances) == "table" and db.instances[Threat.KEY]
    return not Daylight.Meter.RestorePrior(Threat.ID, saved)
end

-- PenUltimate UI's window hidden, its updates, watchers and mover handle let go. The tab's manual
-- choice stays until a fight starts or ends, which the boundary listener still hears.
local function stop()
    unlisten()
    if not inst then return end
    inst.live, inst.held = false, false
    Layout.Unwatch(inst.watch)
    Layout.Unwatch(inst.screenWatch)
    inst.watch, inst.screenWatch = nil, nil
    if inst.p then hideAll() end
    inst.dock = nil
    Layout.Active(Threat.KEY, false)
end

-- Meter windows taken, added, removed (Meter.Apply) or laid out again (Meter.Layout: sized,
-- scaled, restyled) place the window again. Listened to once.
local meterHook = false
local function watchMeterList()
    if meterHook then return end
    meterHook = true
    ns.Meter.Listen(soon)
end

-- Takes the threat window or gives it back, as the settings say. PenUltimate UI's window shows only
-- while it stands in for Daylight UI's.
function Threat.Apply()
    local open = unresolved()
    if not Threat.Wants() then return Threat.Off() end
    if open or not Daylight.Take("threat", stop) then return stop() end
    if not inst then
        local store = Threat.Store()
        if not store then return end
        inst = { store = store }
        build()
    end
    inst.live, inst.held = true, true

    -- The window's own mover lays it out again. Any mover placed or scaled (a meter window's
    -- among them), the screen's size and unlock mode place it again. Meter windows' showing,
    -- hiding, sizing and coming or going do too (watchMeters, watchMeterList). All of it is
    -- watched from the start, docked or not.

    if not inst.watch then
        inst.watch = Layout.Watch(Threat.KEY, function() if inst and inst.p then Threat.Layout() end end)
    end
    if not inst.screenWatch then
        inst.screenWatch = Layout.Watch(nil, function() if inst and inst.live then Threat.Update() end end)
    end
    watchMeterList()
    listen()
    Threat.Layout()
end

-- Removes PenUltimate UI's window and its updates and gives Daylight UI its threat window back.
function Threat.Off()
    stop()
    Daylight.Give("threat")
end

-- Sets one of PenUltimate UI's threat settings and redraws. While the window is off the value is only
-- stored, for the next Apply. False when it cannot be stored.
function Threat.Set(key, value)
    local store = Threat.Edit()
    if not store then return false end
    store[key] = value
    Threat.Redraw()
end

-- Draws the stored settings again. Every setting lays the window out.
function Threat.Redraw()
    if inst and Threat.Wants() then Threat.Layout() end
end

-- A global value the window follows (Links.lua).
ns.Links.REDRAW[Threat.KEY] = function(k, force)
    if not (inst and (force or ns.Links.Follows(Threat.KEY, inst.store, k))) then return false end
    Threat.Redraw()
    return true
end

function Threat.SetShown(on) Threat.Set("shown", on == true) end

-- Puts one group back: "size", "content", "position" or "scale".
function Threat.ResetPart(part)
    local key = Layout.MoverKey(Threat.KEY)
    if part == "size" or part == "content" then
        local store = Threat.Edit()
        if store then Layout.Reset(store, Threat.DEFAULTS, part == "size" and Threat.SIZE_KEYS or Threat.CONTENT_KEYS) end
    elseif part == "position" then Daylight.Mover.ResetPosition(key)
    elseif part == "scale" then Daylight.Mover.SetPieceScale(key, 1) end
    if Threat.Wants() then Threat.Layout() end
end

function Threat.Instance() return inst end
function Threat.Host() return inst and inst.host end
function Threat.Ticking() return ticker ~= nil end
function Threat.Panel() return inst and inst.p end
function Threat.Dock() return inst and inst.dock end
