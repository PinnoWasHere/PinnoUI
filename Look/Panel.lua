-- Production architectural primitives (Study 009): a PenUltimate UI panel window, meter rows with
-- the Continuous Edge, and an Embedded tab strip with Elastic motion. Geometry comes from
-- Construct, colors from Style, drawing from Render. Sizes are physical px.

local _, ns = ...
if not ns.ready then return end

local Construct, Render, Style, Geometry = ns.Construct, ns.Render, ns.Style, ns.Geometry

local Panel = {}
ns.Panel = Panel

local floor = math.floor
local function round(n) return floor(n + 0.5) end

Panel.ROW = { height = 18, gap = 2, iconGap = 2 }

-- The meter row styles (meter contract 4.3): curated reference sizes, px at local scale 1, not
-- limits. Thin Track draws the bar as a track trackHeight tall whose bottom sits bottomInset
-- above the row's bottom, with the text centered in the space above it; at the reference row
-- of 22 that puts the 4 px track 15 below the row's top. Full Row draws the bar over the whole
-- row. Both take the full row as their hit area.
-- Style "chromatic" (Full Chromatic, Study 038 A) places its bar as Full Row does and colors it
-- apart (Panel.SetRow): the well under the whole row, the fill's gradient at o.fillAlpha, the
-- text o.textInset px in from the row's ends. Its sizes are the consumer's (Meter.ROW_STYLES).
Panel.ROW_STYLES = {
    thin = { rowHeight = 22, rowGap = 2, trackHeight = 4, bottomInset = 3 },
    full = { rowHeight = 18, rowGap = 2 },
}

-- Ends snap half up. A scale read back from frames can carry float noise below a half, so the
-- half is taken within a millionth of a pixel.

local function snap(v) return floor(v + 0.5 + 1e-6) end

-- A row style's panel options at local scale s, in px as drawn, from the configured row
-- height and track height (sizes = { rowHeight, trackHeight }, px at local scale 1; the
-- style's curated sizes when absent). Both track ends snap on their own and the height comes
-- from them. The text center is the middle of the region above the track, snapped. An
-- unknown style is Full Row.
--
-- Clamps, for safety only: the track's bottom stays inside the row and at least 1 px down (a
-- row shorter than the inset); its top stays at or below the row's top (a track taller than
-- the row) and at least 1 px above its bottom (a track of at least 1 px).
function Panel.RowStyle(style, s, sizes)
    if style == "chromatic" then return { rowStyle = "chromatic" } end
    local t = Panel.ROW_STYLES[style]
    if not (t and t.trackHeight) then return { rowStyle = "full" } end
    s, sizes = s or 1, sizes or {}
    local R = type(sizes.rowHeight) == "number" and sizes.rowHeight or t.rowHeight
    local H = type(sizes.trackHeight) == "number" and sizes.trackHeight or t.trackHeight
    local rowH = math.max(1, floor(R * s + 0.5))
    local bottom = math.min(rowH, math.max(1, snap((R - t.bottomInset) * s)))
    local top = math.min(bottom - 1, math.max(0, snap((R - t.bottomInset - H) * s)))
    return { rowStyle = style, trackTop = top, trackHeight = bottom - top, textCenter = snap(top / 2) }
end

-- The material a row draws: the panel's, except Porcelain in gradient mode, which keeps the
-- gradient as built on Soft Relief. A Porcelain gradient waits for a localized verification
-- (meter contract 4.3, ledger 1.9v item 3).
Panel.GRADIENT_MATERIAL = "SoftRelief"

function Panel.Material(material, gradient)
    if gradient and material == "Porcelain" then return Panel.GRADIENT_MATERIAL end
    return material
end

-- == Panel window ==

-- Whether v is secret: it may then be handed on whole, never tested, compared or counted.
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

-- v, or fallback when v is nil. A secret v is handed back whole.
local function given(v, fallback)
    if secret(v) or v ~= nil then return v end
    return fallback
end

-- Opens a panel: a movable PenUltimate UI frame w by h px. o: title, preset, primary, secondary2,
-- background, support, architecture, accent, material, onMoved(p), and the content sizes
-- below (px as drawn, local scale already applied). Panel.Configure changes them later.
--   header, pad, primaryV, secondaryV   panel lengths (Construct.PANEL by default)
--   rowHeight, rowGap, textSize, font   rows (Panel.ROW, 11 px, the player's font by default)
--   iconGap                             between a row's icon and its bar (Panel.ROW)
--   titleFont, titleSize                the header's text (the rows' when absent)
-- Sets a panel's title in its heading case (o.titleCase "upper" or "natural"). A secret
-- title (a unit name in combat) is shown as given: it cannot be read to change its case.
-- string.upper changes only ASCII letters.
function Panel.SetTitle(p, text)
    text = given(text, "")
    p.titleRaw = text
    if not secret(text) and type(text) == "string" and p.o and p.o.titleCase == "upper" then text = text:upper() end
    p.title:SetText(text)
    if p.tag and p.tag.fs == p.title then Panel.TitleTag(p) end
end

-- A panel's text treatment from its options: outline flags and shadow (nil keeps each
-- string's own shadow).
function Panel.TextStyle(o)
    return { outline = o.outline or "", shadow = o.shadow }
end

function Panel.New(o)
    local f = CreateFrame("Frame", o.name, o.parent or UIParent)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    local p = { frame = f, o = o, rows = {} }
    p.back = Render.NewView(f, { id = "back", level = f:GetFrameLevel() })
    p.art = Render.NewView(f, { id = "art", level = f:GetFrameLevel() + 6 })
    p.content = CreateFrame("Frame", nil, f)
    p.content:SetFrameLevel(f:GetFrameLevel() + 3)
    p.content:SetClipsChildren(true)
    p.title = Render.Text(f, "GameFontHighlightSmall", Style.PANEL.text)
    p.title:SetJustifyH("LEFT")
    p.title:SetWordWrap(false)
    Panel.SetTitle(p, o.title or "")

    -- The header drags the panel unless o.noDrag (a component on Daylight UI's movers moves
    -- in unlock mode instead); the drop snaps it to whole pixels.

    p.grip = CreateFrame("Frame", nil, f)
    p.grip:SetFrameLevel(f:GetFrameLevel() + 4)
    if not o.noDrag then
        p.grip:EnableMouse(true)
        p.grip:RegisterForDrag("LeftButton")
        p.grip:SetScript("OnDragStart", function() f:StartMoving() end)
        p.grip:SetScript("OnDragStop", function()
            f:StopMovingOrSizing()
            Panel.Snap(p)
            if o.onMoved then o.onMoved(p) end
        end)
    end
    Panel.SetSize(p, o.w or 286, o.h or 160)
    return p
end

-- Merges content sizes into the panel's options and lays it out again.
function Panel.Configure(p, sizes)
    for k, v in pairs(sizes) do p.o[k] = v end
    Panel.SetSize(p, p.o.w or p.w, p.o.h or p.h)
end

-- Sets the panel's size in px and lays it out again.
function Panel.SetSize(p, w, h)
    p.w, p.h = round(w), round(h)
    local f = p.frame
    f:SetSize(Geometry.Px(f, p.w), Geometry.Px(f, p.h))
    Panel.Layout(p)
end

local function pad(p) return p.o.pad or Construct.PANEL.pad end
-- The header's resolved height (Construct.HeaderHeight): the configured one, grown to its
-- contents. Every header placement reads it.
local function header(p) return Construct.HeaderHeight(p.o.preset, p.o) end
Panel.Header = header

-- The top of the content area, in px from the panel's top: under the header, or at o.contentTop
-- when a window draws its own shell, plus o.lead (a meter's Personal Readout reserves its height
-- there).
function Panel.Top(p)
    local top = p.o.contentTop or Construct.PanelTop(p.o.preset, p.o)
    return top + (p.o.lead or 0)
end

-- The px the content leaves free above its bottom padding: o.foot (a meter's totals strip).
local function foot(p) return p.o.foot or 0 end

-- A window's header option and rule (Construct.HeaderHeight) at local scale s from its settings
-- st and their defaults. A Header height the player set is theirs ("set"); an untouched one
-- keeps the curated header grown from the default ("auto").
function Panel.HeaderSetting(st, s, defaults)
    if st ~= defaults and rawget(st, "header") ~= nil then return ns.Layout.Px(st.header, s), "set" end
    return ns.Layout.Px(defaults.header, s), "auto"
end

-- Draws the shell and corners, and places the title, grip, content and rows.
function Panel.Layout(p)
    local o, f = p.o, p.frame

    -- No window is lit (owner, 2026-12-07). A gameplay window (o.tone "pure") draws the flat
    -- Pure Tonal body with the window tints and no gap tint (panel contract 4.2, 4.3; C2). Any
    -- other panel draws the unlit 009-P neutral base with the tinted header. o.surface = false
    -- draws the flat 009 panel (Lab boards); a table is used as is.
    -- o.shell = false draws no shell: the window draws its own (a meter on the rail window).

    if o.shell == false then
        Render.Execute(p.back, {})
        Render.Execute(p.art, {})
    else
        local surface = o.surface
        local pure = surface == nil and o.tone == "pure"
        if surface == nil and not pure then surface = { header = "tint" } end
        local tints
        if pure then tints = Style.WindowTints()
        elseif surface and surface.header == "tint" then tints = Style.SeparationTints(o.separation) end
        local back, strokes = Construct.Panel(0, 0, p.w, p.h, { preset = o.preset, primary = o.primary,
            secondary2 = o.secondary2, background = o.background, support = o.support, architecture = o.architecture,
            header = o.header, headerRule = o.headerRule, corners = o.corners, titleSize = o.titleSize or o.textSize,
            closeSize = o.closeSize, primaryV = o.primaryV, secondaryV = o.secondaryV, reach = o.reach, secondary = o.secondary,
            secondaryReach = o.secondaryReach, weights = o.weights, surface = surface, tints = tints,
            back = "back", host = "art", prefix = "panel" })
        p.pure = pure
        local extra = Style.Separation(o.separation) or {}
        if pure then extra.body = Style.PURE_TONAL end
        extra.surface = Style.SURFACE_TINT
        extra.tintWhite, extra.tintBlack = Style.TINT_WHITE, Style.TINT_BLACK
        local list = Style.PanelContext(extra, o.accent)
        for _, it in ipairs(back) do list[#list + 1] = it end
        for _, it in ipairs(strokes) do list[#list + 1] = it end
        Render.Execute(p.back, list)
        Render.Execute(p.art, list)
    end
    Render.Font(p.title, o.titleFont or o.font, o.titleSize or o.textSize or 11, Panel.TextStyle(o))
    if secret(p.titleRaw) or p.titleRaw ~= nil then Panel.SetTitle(p, p.titleRaw) end
    p.title:ClearAllPoints()
    p.title:SetPoint("LEFT", f, "TOPLEFT", Geometry.Px(f, pad(p) + 2), -Geometry.Px(f, header(p) / 2))
    p.grip:ClearAllPoints()
    Geometry.At(p.grip, f, 0, 0, p.w, header(p))
    local top = Panel.Top(p)
    p.content:ClearAllPoints()
    Geometry.At(p.content, f, pad(p), top, p.w - 2 * pad(p), math.max(1, p.h - top - pad(p) - foot(p)))
    for i in ipairs(p.rows) do Panel.PlaceRow(p, i) end
end

-- Moves the panel to the nearest whole pixel from UIParent's top left.
function Panel.Snap(p)
    local f = p.frame
    local l, _, t = Geometry.ScreenRect(f)
    local _, _, pt = Geometry.ScreenRect(UIParent)
    if not (l and pt) then return end
    local x, y = round(l), round(pt - t)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", Geometry.Px(f, x), -Geometry.Px(f, y))
    p.x, p.y = x, y
end

-- Places the panel at x, y px from UIParent's top left.
function Panel.Place(p, x, y)
    local f = p.frame
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", Geometry.Px(f, round(x)), -Geometry.Px(f, round(y)))
    p.x, p.y = round(x), round(y)
end

-- == Meter rows ==

-- Row i of the panel's content, made on first use: a bar with its edge, a name and a value.
function Panel.Row(p, i)
    local r = p.rows[i]
    if r then return r end
    local c = p.content
    r = { bar = Render.Bar(c, p.o.material) }

    -- The texts lie over the fill's leaning end, a frame of the bar's own (Render.BarEnd).

    r.ink = CreateFrame("Frame", nil, r.bar)
    r.ink:SetAllPoints(r.bar)
    r.ink:SetFrameLevel(r.bar:GetFrameLevel() + 3)
    r.ink:EnableMouse(false)
    r.name = Render.Text(r.ink, "GameFontHighlightSmall", Style.PANEL.text)
    r.value = Render.Text(r.ink, "GameFontHighlightSmall", Style.PANEL.text)
    r.value:SetJustifyH("RIGHT")
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    Render.FillEdge(r.bar)
    p.rows[i] = r
    Panel.PlaceRow(p, i)
    return r
end

local function rowSizes(p)
    return p.o.rowHeight or Panel.ROW.height, p.o.rowGap or Panel.ROW.gap
end

-- The px a row's text sits in from the row's ends: o.textInset in Full Chromatic, else a fifth
-- of the row's height and at least 2. Text cells and column headers use it too.
function Panel.RowInset(p)
    if p.o.rowStyle == "chromatic" and p.o.textInset then return p.o.textInset end
    return math.max(2, round((rowSizes(p)) / 5))
end

-- The alpha of a row's text: o.textAlpha times Overall under o.overallInk, else nil (each
-- color's own). Text cells take it as the name and value do.
function Panel.RowTextAlpha(p)
    if not p.o.overallInk then return nil end
    return (p.o.overall or 1) * (p.o.textAlpha or 1)
end

-- Lays row i out at its slot (or the spot Panel.RowAt gave it), full content width. In Thin
-- Track (o.rowStyle "thin", with o.trackTop, o.trackHeight, o.textCenter from Panel.RowStyle)
-- the bar is the track, its hit area reaches over the whole row, and the text is centered above
-- the track. o.valueSize sizes the value text apart from the name (o.textSize).
-- r.lift is how far the bar's top sits below the row's top.
function Panel.PlaceRow(p, i)
    local r, c = p.rows[i], p.content
    local h, gap = rowSizes(p)
    local w = p.w - 2 * pad(p)
    local y = r.at or (i - 1) * (h + gap)
    local lead = r.slot and h + (p.o.iconGap or Panel.ROW.iconGap) or 0
    local thin = p.o.rowStyle == "thin" and p.o.trackTop ~= nil
    local bt, bh = 0, h
    if thin then

        -- Options set apart from Panel.RowStyle may not fit the row: the track stays inside it.

        bt = math.max(0, math.min(p.o.trackTop, h - 1))
        bh = math.max(1, math.min(p.o.trackHeight or 1, h - bt))
    end
    r.lift, r.tall = bt, bh
    r.bar:ClearAllPoints()
    Geometry.At(r.bar, c, lead, y + bt, math.max(1, w - lead), bh)
    r.bar:SetHitRectInsets(0, 0, -Geometry.Px(c, bt), -Geometry.Px(c, h - bt - bh))
    if r.icon then
        r.icon:ClearAllPoints()
        Geometry.At(r.icon, c, 0, y, h, h)
    end
    r.material = Panel.Material(p.o.material, r.gradient)
    Render.BarTexture(r.bar, r.material)
    local tp = round((p.o.textSize or 11))
    local ts = Panel.TextStyle(p.o)
    Render.Font(r.name, p.o.font, tp, ts)
    Render.Font(r.value, p.o.numberFont or p.o.font, round(p.o.valueSize or tp), ts)
    local inset = Geometry.Px(c, Panel.RowInset(p))

    -- The badge lies on the row at its left inset, level with the text, and the name starts past it.

    local badge, nameX = p.o.badge, inset
    r.badgeOf = nil
    if badge then
        nameX = inset + Geometry.Px(c, badge.size + badge.gap)
        if r.badge then
            local middle = thin and (p.o.textCenter or bt / 2) or h / 2
            r.badge:ClearAllPoints()
            Geometry.At(r.badge, c, lead + Panel.RowInset(p), y + round(middle - badge.size / 2), badge.size, badge.size)
            r.badge:SetAlpha(badge.alpha)
        end
    elseif r.badge then
        r.badge:Hide()
    end

    -- Text anchors: the bar's middle in Full Row; in Thin Track the middle of the region above
    -- the track (o.textCenter, never below the track's top). Name and value share the center
    -- whatever their sizes.

    local left, right, ty = "LEFT", "RIGHT", 0
    if thin then
        left, right = "TOPLEFT", "TOPRIGHT"
        local center = math.max(0, math.min(p.o.textCenter or floor(bt / 2 + 0.5), bt))
        ty = Geometry.Px(c, bt - center)
    end
    r.textY = ty
    r.name:ClearAllPoints()
    r.name:SetPoint("LEFT", r.bar, left, nameX, ty)
    r.value:ClearAllPoints()
    r.value:SetPoint("RIGHT", r.bar, right, -inset, ty)
    if not r.cols then
        r.value:Show()
        r.name:SetPoint("RIGHT", r.value, "LEFT", -inset, 0)
        for _, fs in ipairs(r.cells or {}) do fs:Hide() end
        return r
    end

    -- Columns: each cell at its span, measured from the content's left like a header's.
    r.value:Hide()
    local spans, nameEnd = Panel.CellSpans(p, r.cols)
    for k, fs in ipairs(r.cells) do
        local sp = spans[k]
        fs:SetShown(sp ~= nil)
        if sp then
            Render.Font(fs, p.o.numberFont or p.o.font, round(p.o.valueSize or tp), ts)
            fs:ClearAllPoints()
            fs:SetPoint("LEFT", r.bar, left, Geometry.Px(c, sp.x - lead), ty)
            fs:SetWidth(Geometry.Px(c, sp.w))
            fs:SetJustifyH(r.cols[k].justify or "RIGHT")
        end
    end
    r.name:SetPoint("RIGHT", r.bar, left, Geometry.Px(c, nameEnd - lead), ty)
    return r
end

-- Where columns sit in a row: cols = { { w = px, justify } ... } left to right, the last at
-- the row's right inset, gap px between them (o.colGap, 8 by default). Returns { x, w } px
-- from the content's left per column, and where the name ends. Headers use the same spans.
function Panel.CellSpans(p, cols)
    local gap = p.o.colGap or 8
    local right = p.w - 2 * pad(p) - Panel.RowInset(p)
    local out = {}
    for k = #cols, 1, -1 do
        right = right - cols[k].w
        out[k] = { x = right, w = cols[k].w }
        right = right - gap
    end
    return out, right
end

-- Gives row i text columns (Panel.CellSpans) in place of its single value, or plain again
-- for nil. r.cells[k] is column k's font string; the caller sets their text and color.
function Panel.RowCells(p, i, cols)
    local r = Panel.Row(p, i)
    r.cols = cols
    r.cells = r.cells or {}
    for k = 1, cols and #cols or 0 do
        if not r.cells[k] then
            local fs = Render.Text(r.ink, "GameFontHighlightSmall", Style.PANEL.text)
            fs:SetWordWrap(false)
            r.cells[k] = fs
        end
    end
    Panel.PlaceRow(p, i)
    return r
end

-- Places row i y px below the content's top instead of in its slot, for a list broken by
-- headings. Nil puts it back in its slot.
function Panel.RowAt(p, i, y)
    local r = Panel.Row(p, i)
    r.at = y
    Panel.PlaceRow(p, i)
    return r
end

-- Gives row i an icon slot, a square row-height wide left of its bar, showing icon (a game
-- file id or path; nil leaves the slot empty, so bars stay aligned). slot false removes it.
-- The icon belongs to the bar, so it hides with the row.
function Panel.RowIcon(p, i, slot, icon)
    local r = Panel.Row(p, i)
    slot = slot == true
    if slot and not r.icon then r.icon = Render.Icon(r.bar) end
    local moved = (r.slot == true) ~= slot
    r.slot = slot
    if not slot then icon = nil end
    if r.icon then Render.SetIcon(r.icon, icon) end
    if moved then Panel.PlaceRow(p, i) end
    return r
end

-- Shows a picture (a file, and its coordinates when it is one of a sheet) on row i's badge, over its fill, or none for nil. Every row keeps the
-- badge's room, so names line up. o.badge = { size, gap (px as drawn), alpha }; without it a row has no badge.
function Panel.RowBadge(p, i, file, l, r2, t, b)
    local r = Panel.Row(p, i)
    if not r.badge then
        r.badge = Render.Icon(r.ink, "BORDER")
        Render.WholeIcon(r.badge)
        Panel.PlaceRow(p, i)
    end
    if file then r.badge:SetTexCoord(l or 0, r2 or 1, t or 0, b or 1) end
    Render.SetIcon(r.badge, file)
end

-- Row r comes and goes. o.rowFade eases it in and out over Daylight UI's normal speed, on from the opacity it shows at.
local function rowIn(p, r)
    local bar = r.bar
    if not (p.o.rowFade and ns.Daylight.MotionOn()) then
        if r.faded then ns.Daylight.FadeStop(bar, 1) end
        r.leaving, r.faded = nil, nil
        return bar:Show()
    end
    if bar:IsShown() and not r.leaving then return end
    if not bar:IsShown() then ns.Daylight.FadeStop(bar, 0) end
    r.leaving, r.faded = nil, true
    bar:Show()
    ns.Daylight.Fade(bar, 1, "NORMAL")
end

local function rowOut(p, r)
    local bar = r.bar
    if not (p.o.rowFade and ns.Daylight.MotionOn() and bar:IsVisible()) then
        r.leaving = nil
        return bar:Hide()
    end
    if r.leaving then return end
    local leave = {}
    r.leaving, r.faded = leave, true
    ns.Daylight.Fade(bar, 0, "NORMAL")
    C_Timer.After(ns.Daylight.Speed("NORMAL"), function()
        if r.leaving ~= leave then return end
        r.leaving = nil
        bar:Hide()
    end)
end

-- Shows row i: amount of top (either may be secret), name and value text, bar color c (or a
-- gradient over stops, two to five colors, each under the 009 row fill), name color tc and
-- value color vc (009 text when absent). The material's fill and track colors apply (Style.MaterialFill,
-- MaterialTrack), the track at Style.TrackAlpha. Values go to the bar and the font strings
-- only, never compared.
--
-- o.overallInk: Overall also takes the fill, the edge and the text, the text at o.textAlpha
-- times Overall. o.fillOn = false draws no fill. o.barAlpha, o.trackColor and o.trackAlpha are a list's own fill
-- opacity and track, in place of the material's.
function Panel.SetRow(p, i, amount, top, name, value, c, stops, tc, vc)
    local r = Panel.Row(p, i)
    r.bar:SetMinMaxValues(0, given(top, 1))
    r.bar:SetValue(given(amount, 0))
    r.name:SetText(given(name, ""))
    r.value:SetText(given(value, ""))
    local filled
    if stops then
        filled = {}
        for k, col in ipairs(stops) do filled[k] = Style.RowFill(col) end
    end
    r.gradient = stops ~= nil
    local mat = Panel.Material(p.o.material, r.gradient)
    if r.material ~= mat then
        r.material = mat
        Render.BarTexture(r.bar, mat)
    end
    local ink = p.o.overallInk and (p.o.overall or 1) or nil
    local fillOff = p.o.fillOn == false
    local shownFill
    if p.o.rowStyle == "chromatic" then

        -- Full Chromatic: the well under the whole row, the bar color or its stops unmixed over the
        -- fill at the fill opacity, both times Overall.

        local C, k = Style.METER_CHROMATIC, p.o.overall or 1
        local wellAlpha, fillAlpha = p.o.wellAlpha or C.wellAlpha, p.o.fillAlpha or C.fill
        shownFill = fillOff and 0 or fillAlpha * k
        Render.BarColors(r.bar, c, p.o.wellColor or C.well, wellAlpha * k, stops, shownFill)
    else
        local fa = fillOff and 0 or p.o.barAlpha or ink
        shownFill = fa or 1
        Render.BarColors(r.bar, Style.MaterialFill(mat, c), p.o.trackColor or Style.MaterialTrack(mat),
            p.o.trackAlpha or Style.TrackAlpha(mat, p.o.support, p.o.overall), filled, fa)
    end
    Render.EdgeColor(r.bar, c, (p.o.edge or 1) * (ink or 1))
    local E = Style.COMIC.barEnd
    Render.BarEnd(r.bar, ns.Links.Global("panel.barEnd") and r.tall or nil, stops and stops[#stops] or c, shownFill, E.lean,
        ns.Links.Global("panel.barDots"), { color = Style.COMIC.ink, alpha = 1, size = E.line })
    if not ns.Links.Global("panel.barEnd") then Render.BarFoot(r.bar, r.tall, shownFill) end
    local ta = Panel.RowTextAlpha(p)
    Render.TextColor(r.name, tc or Style.PANEL.text, ta)
    Render.TextColor(r.value, vc or Style.PANEL.text, ta)

    -- Under o.overallInk the row's icon takes Overall too.

    if r.icon and ink then r.icon:SetAlpha(ink) end
    rowIn(p, r)
end

-- Adds the row options a window's settings st give at local scale s to its panel options o:
-- Full Chromatic's well, fill opacity and text inset, the fill switch and the row text's
-- opacity. Overall takes every row's fill, edge and text (o.overallInk).
function Panel.RowLook(o, st, s)
    o.textInset = ns.Layout.Px(Style.METER_CHROMATIC.inset, s)
    o.wellColor = st["well.color"]
    o.wellAlpha = st["well.alpha"]
    if st["well.on"] == false then o.wellAlpha = 0 end
    o.fillAlpha = st["fill.alpha"]
    o.fillOn = st["fill.on"] ~= false
    o.overallInk = true
    o.textAlpha = st["rowText.alpha"]
    return o
end

-- == Row lists ==

-- A list of rows anywhere in a window, outside a panel's own content: a clipped frame on
-- parent whose rows are made and drawn by Panel.Row, SetRow, RowAt, RowIcon, RowCells and
-- HideRowsFrom as a panel's are. o: rowHeight, rowGap, textSize, font, material, support, overall,
-- edge, iconGap, colGap. Placed with Panel.PlaceList.
function Panel.List(parent, o)
    local c = CreateFrame("Frame", nil, parent)
    c:SetClipsChildren(true)
    local l = { frame = c, content = c, parent = parent, o = o or {}, rows = {}, w = 1, h = 1 }
    l.o.pad = 0
    return l
end

-- Places list l at x, y px from its parent's top left, w by h, merging sizes in o.
function Panel.PlaceList(l, x, y, w, h, o)
    for k, v in pairs(o or {}) do l.o[k] = v end
    l.o.pad = 0
    l.w, l.h = round(w), round(h)
    l.content:ClearAllPoints()
    Geometry.At(l.content, l.parent, x, y, math.max(1, l.w), math.max(1, l.h))
    for i in ipairs(l.rows) do Panel.PlaceRow(l, i) end
end

-- How many whole rows fit list l.
function Panel.ListFits(l)
    local h, gap = rowSizes(l)
    return math.max(0, floor((l.h + gap) / (h + gap)))
end

-- Hides rows from n + 1 on.
function Panel.HideRowsFrom(p, n)
    for i = n + 1, #p.rows do
        rowOut(p, p.rows[i])
    end
end

-- How many whole rows fit the panel's content area.
function Panel.RowsThatFit(p)
    local h, gap = rowSizes(p)
    local room = p.h - Panel.Top(p) - pad(p) - foot(p)
    return math.max(0, floor((room + gap) / (h + gap)))
end

-- == Raising a window ==

-- moves: whether f's parts change levels of their own (movesLevels on a frame: it and all under it).
local function descendants(f, out, moves)
    for _, c in ipairs({ f:GetChildren() }) do
        local own = moves or c.movesLevels == true
        out[#out + 1] = { c, c:GetFrameLevel(), own }
        descendants(c, out, own)
    end
    return out
end

-- Brings panel p's window to the front of its strata with everything in it. Each part keeps
-- one height over the window, recorded the first time it is seen: parts first seen at or
-- below the window (a strata change after building moves the window, not its parts) are
-- lifted above it in their order. A part that changes levels of its own (a settings preview's, as its
-- pieces come and go) keeps the height it has now. One still at the level the last raise gave it may
-- have been left there by the client while hidden, so it keeps its last height. p.stand(), when set,
-- puts parts the client may have left behind back in place; it runs before the levels are read and
-- once they are set.
function Panel.Raise(p)
    local f = p.frame
    if p.stand then p.stand() end
    local base = f:GetFrameLevel()
    local parts = descendants(f, {})
    p.heights, p.levels = p.heights or {}, p.levels or {}
    local H, given, low = p.heights, p.levels, 1
    for _, e in ipairs(parts) do
        if not H[e[1]] then low = math.min(low, e[2] - base) end
    end
    for _, e in ipairs(parts) do
        local moved = e[3] and e[2] ~= given[e[1]]
        if moved and e[2] > base then H[e[1]] = e[2] - base elseif not H[e[1]] then H[e[1]] = e[2] - base - low + 1 end
    end
    f:Raise()
    local now = f:GetFrameLevel()

    -- The client moves a frame's children with it, so most parts stand right already, and setting a level again is
    -- slow over the thousands of parts of the settings window.

    for _, e in ipairs(parts) do
        local want = now + H[e[1]]
        if e[1]:GetFrameLevel() ~= want then e[1]:SetFrameLevel(want) end
    end
    if p.stand then p.stand() end
    for _, e in ipairs(parts) do
        given[e[1]] = e[1]:GetFrameLevel()
        if e[3] then H[e[1]] = given[e[1]] - now end
    end
    p.front = true
end

-- A click inside an open window raises it, once: only when a click elsewhere since may have
-- brought another window over it (raising on every click would climb toward the game's cap).
-- The click listener runs only while one of these panels is shown.
local raised, clicks = {}, nil

local function listenClicks()
    local open = false
    for _, q in ipairs(raised) do
        if q.frame:IsShown() then open = true end
    end
    if open then clicks:RegisterEvent("GLOBAL_MOUSE_DOWN") else clicks:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
end

function Panel.RaiseOnClick(p)
    raised[#raised + 1] = p
    if not clicks then
        clicks = CreateFrame("Frame")
        clicks:SetScript("OnEvent", function()
            for _, q in ipairs(raised) do
                if q.frame:IsShown() then
                    if not q.frame:IsMouseOver() then q.front = false
                    elseif not q.front then Panel.Raise(q) end
                end
            end
        end)
    end

    -- PenUltimate UI's own panel frame, never a game frame.
    p.frame:HookScript("OnShow", listenClicks)
    p.frame:HookScript("OnHide", listenClicks)
    listenClicks()
end

-- == Embedded tabs with Elastic ==

-- A tab strip on parent at x, y px, w long (o.vertical: a spine, w tall). o: labels,
-- spans { { a, b } } along the strip (made equal when absent), thick (the strip's depth:
-- 130 px for a spine, 18 for tabs), accentPx, support, onSelect(i), motionOn() (Daylight
-- UI's motion setting by default), font and textPx for the labels. track = false leaves the
-- strip's band out, for tabs sitting on a panel's header. style "wash" (chat contract 4.2)
-- draws no track and no active fill: a horizontal accent wash at o.wash fading to clear and a
-- 1 px indicator at o.indicator along the row's bottom, both over the same span, a hover fill
-- (o.hoverTint at o.hoverAlpha) under the label, buttons the row's full height, labels at
-- o.labelPad from the left. o.fitPad (horizontal, default style) holds each label o.fitPad px
-- inside both ends of its tab, so the client cuts a long one. style "rail" (Panel.RailWindow) draws only the underline: equal spans
-- over the whole strip, buttons the strip's full height, the underline by Construct.RailUnderline
-- (o.corner: they start in a window's corner)
-- from o.underline { size, inset, clear, border, alpha } in tint "underline". o.colors joins the
-- color context by tint name. The moving highlight takes the class color (Style.Accent, D16),
-- read at each draw.
function Panel.Tabs(parent, o)
    local s = { parent = parent, o = o, buttons = {}, active = o.active or 1 }
    s.view = Render.NewView(parent, { id = "tabs", level = parent:GetFrameLevel() + 1 })
    s.top = Render.NewView(parent, { id = "tabline", level = parent:GetFrameLevel() + 3 })
    s.driver = CreateFrame("Frame", nil, parent)
    for i, label in ipairs(o.labels) do
        local b = CreateFrame("Button", nil, parent)
        b:SetFrameLevel(parent:GetFrameLevel() + 2)
        b.text = Render.Text(b, "GameFontHighlightSmall", Style.PANEL.dim)
        b.text:SetPoint("CENTER")
        b.text:SetText(label)
        b:SetScript("OnClick", function() Panel.Select(s, i) end)
        if o.style == "wash" then
            local function relit(_, share)
                b.light = share
                Panel.DrawTabs(s, s.line and s.line[1], s.line and s.line[2])
            end
            b:SetScript("OnEnter", function()
                if ns.Controls then ns.Controls.ClearForeignTip(b) end
                s.hover = i
                ns.Passage.Light(b, true, relit)
            end)
            b:SetScript("OnLeave", function()
                if s.hover == i then s.hover = nil end
                ns.Passage.Light(b, false, relit)
            end)
        end
        s.buttons[i] = b
    end
    Panel.LayoutTabs(s)
    return s
end

local function spansOf(s)
    local o = s.o
    if o.spans then return o.spans end
    local n, out = #o.labels, {}
    if o.style == "rail" then
        for i = 1, n do out[i] = { round((i - 1) * o.w / n), round(i * o.w / n) } end
        return out
    end
    local tw = (o.w - 4) / n
    for i = 1, n do out[i] = { round(2 + (i - 1) * tw), round(2 + i * tw) } end
    return out
end

local function thickness(o) return o.thick or (o.vertical and 130 or 18) end

-- The strip's draw list: track, active tab, accent over the span l, r.
local function tabList(s, l, r)
    local o, x, y = s.o, s.o.x or 0, s.o.y or 0
    local sup = o.support or 0.8
    s.accent = Style.Accent()
    local list = Style.PanelContext(o.colors, s.accent)
    local sp = spansOf(s)[s.active]
    local px = o.accentPx or 1
    local function add(host, key, tint, ix, iy, w, h, alpha, layer, sub)
        list[#list + 1] = { key = key, host = host, role = "body", layer = layer, sub = sub, x = ix, y = iy,
                            w = w, h = h, alpha = alpha, tint = { a = tint } }
    end
    local T = thickness(o)
    if o.style == "wash" then
        local a, w = round(l), round(r) - round(l)
        list[#list + 1] = { key = "wash", host = "tabs", role = "body", layer = "BACKGROUND", sub = 4, x = x + a, y = y,
            w = w, h = T, alpha = (o.architecture or 1), tint = { a = "accent" }, grad = { "HORIZONTAL", 1, 1, o.wash or 0.18, 0 } }
        for i, hs in ipairs(spansOf(s)) do
            local light = s.buttons[i] and s.buttons[i].light or 0
            if light > 0 then
                add("tabs", s.hover == i and "hover" or "hover" .. i, o.hoverTint or "hover", x + hs[1], y, hs[2] - hs[1], T,
                    (o.hoverAlpha or 0.03) * light, "BACKGROUND", 5)
            end
        end
        add("tabline", "line", "accent", x + a, y + T - px, w, px, (o.indicator or 0.75) * (o.architecture or 1), "ARTWORK", 4)
    elseif o.style == "rail" and s.tag then
        return list
    elseif o.style == "rail" then
        local u = o.underline or {}
        local pieces = (u.alpha or 1) > 0 and Construct.RailUnderline(l, r, T, u) or {}
        for i, it in ipairs(pieces) do
            add("tabline", "line:" .. i, "underline", x + it.x, y + it.y, it.w, it.h, it.a * (u.alpha or 1), "ARTWORK", 4)
        end
    elseif o.vertical and o.box then
        -- The workspace spine (009 L3 SVG): no track; the active entry is a nav box with the
        -- active fill inset 2 px and the accent on its left, moving with Elastic.
        local ins = o.box
        add("tabs", "box", "nav", x + ins, y + round(l), T - 2 * ins, round(r) - round(l), 1, "BACKGROUND", 3)
        add("tabs", "active", "active", x + ins + 2, y + round(l) + 2, T - 2 * ins - 4, round(r) - round(l) - 4, 1, "BACKGROUND", 4)
        add("tabline", "line", "accent", x + ins + 2, y + round(l) + 2, px, round(r) - round(l) - 4, 0.75 * (o.architecture or 1), "ARTWORK", 4)
    elseif o.vertical then
        add("tabs", "track", "nav", x, y, T, o.w, sup, "BACKGROUND", 3)
        add("tabs", "active", "active", x + 2, y + sp[1], T - 4, sp[2] - sp[1], sup, "BACKGROUND", 4)
        add("tabline", "line", "accent", x + 2, y + round(l), px, round(r) - round(l), 0.75 * (o.architecture or 1), "ARTWORK", 4)
    else
        if o.track ~= false then add("tabs", "track", "nav", x, y, o.w, T, sup, "BACKGROUND", 3) end
        add("tabs", "active", "active", x + sp[1], y + 2, sp[2] - sp[1], T - 4, sup, "BACKGROUND", 4)
        add("tabline", "line", "accent", x + round(l), y + T - 2 - px, round(r) - round(l), px, 0.75 * (o.architecture or 1), "ARTWORK", 4)
    end
    return list
end

-- Takes a strip away for good: buttons hidden, motion stopped, both views cleared. A dropped
-- strip never draws again, even from a selection already under way when it was dropped.
function Panel.DropTabs(s)
    if not s or s.dead then return end
    s.dead = true
    for _, b in ipairs(s.buttons) do b:Hide() end
    s.driver:SetScript("OnUpdate", nil)
    Render.HideView(s.view)
    Render.HideView(s.top)
end

-- The title tag behind rail strip s's active tab, over the span l, r: it stands in place of the underline, which shows while the tags
-- are off or no tab is marked.
local function tabTag(s, l, r)
    local o = s.o
    local look = o.style == "rail" and not o.none and o.textShown ~= false and ns.Links.TitleTag()
    s.tag = look or nil
    if not look then return Render.CellAway(s.cell) end
    local C, edge = Style.COMIC, (o.underline or {}).border or 0

    -- Over a rail's title strip and its dots (Panel.RailPaint: BORDER 0 and 1).

    s.cell = s.cell or Render.Cell(s.parent, "BORDER", 2)
    local first = o.corner and l <= edge
    local a, b = first and edge or l, r
    local H = thickness(o) - edge
    local W, lean = math.max(1, b - a), H * C.tag.lean
    Geometry.At(s.cell.box, s.parent, (o.x or 0) + a, (o.y or 0) + edge, W, H)
    Render.CellPaint(s.cell, W, H, lean, first and "corner" or "tab", look, { color = C.ink, alpha = 1, size = C.tag.line })
end

-- Draws the strip with the accent over l, r (the active span when absent).
function Panel.DrawTabs(s, l, r)
    if s.dead then return end
    local sp = spansOf(s)[s.active]
    s.line = { l or sp[1], r or sp[2] }
    tabTag(s, s.line[1], s.line[2])
    local list = tabList(s, s.line[1], s.line[2])
    Render.Execute(s.view, list)
    Render.Execute(s.top, list)
end

-- Draws a resting strip again when the class color changed since its last draw. A strip on the
-- move reads the color at its next frame; the rail's underline has its own color.
function Panel.RecolorTabs(s)
    if s.dead or s.o.style == "rail" or s.driver:GetScript("OnUpdate") then return end
    local was, now = s.accent, Style.Accent()
    if was and was[1] == now[1] and was[2] == now[2] and was[3] == now[3] then return end
    Panel.DrawTabs(s)
end

-- Places the buttons and labels and draws the strip at rest.
function Panel.LayoutTabs(s)
    local o, x, y = s.o, s.o.x or 0, s.o.y or 0
    for i, sp in ipairs(spansOf(s)) do
        local b = s.buttons[i]
        b:ClearAllPoints()
        local T = thickness(o)
        if o.vertical and o.box then
            Geometry.At(b, s.parent, x + o.box, y + sp[1], T - 2 * o.box, sp[2] - sp[1])
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT", b, "LEFT", Geometry.Px(b, 8), 0)
        elseif o.vertical then
            Geometry.At(b, s.parent, x + 2, y + sp[1], T - 4, sp[2] - sp[1])
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT", b, "LEFT", Geometry.Px(b, 8), 0)
        elseif o.style == "wash" or o.style == "rail" then
            Geometry.At(b, s.parent, x + sp[1], y, sp[2] - sp[1], T)
            if o.labelPad then
                b.text:ClearAllPoints()
                b.text:SetPoint("LEFT", b, "LEFT", Geometry.Px(b, o.labelPad), 0)
            end
        else
            Geometry.At(b, s.parent, x + sp[1], y + 2, sp[2] - sp[1], T - 4)
            local inset = o.fitPad and Geometry.Px(b, o.fitPad)
            if inset and b.fitInset ~= inset then
                -- Held on both sides and never wrapped: the client cuts a long label with "...".
                -- The anchors follow the tab, so they are set again only for a new inset.
                b.fitInset = inset
                b.text:ClearAllPoints()
                b.text:SetPoint("LEFT", b, "LEFT", inset, 0)
                b.text:SetPoint("RIGHT", b, "RIGHT", -inset, 0)
                b.text:SetJustifyH("CENTER")
                if b.text.SetWordWrap then b.text:SetWordWrap(false) end
            end
        end
        if o.textPx then Render.Font(b.text, o.font, o.textPx) end
    end
    Panel.TabLabels(s)
    Panel.DrawTabs(s)
end

-- Colors the strip's labels: the active tab's in o.textColor, the rest in o.dimColor (the
-- panel's text and dim when absent), at o.textAlpha, the rest at o.dimAlpha when given. o.none
-- marks no tab; o.textShown = false hides the labels and leaves the buttons.
function Panel.TabLabels(s)
    local o = s.o
    local tag = o.style == "rail" and ns.Links.TitleTag() or nil
    for i, b in ipairs(s.buttons) do
        local on = i == s.active and not o.none
        local c = on and tag and tag.text or on and (o.textColor or Style.PANEL.text) or (o.dimColor or Style.PANEL.dim)
        Render.TextColor(b.text, c, not on and o.dimAlpha or o.textAlpha)
        b.text:SetShown(o.textShown ~= false)
    end
end

-- Selects tab i: the selection and content change now; the accent moves over 500 ms from
-- where it is drawn (an interrupted move continues from there), or jumps with motion off.
function Panel.Select(s, i)
    if i == s.active or s.dead then return end
    local from = s.line and { s.line[1], s.line[2] } or spansOf(s)[s.active]
    s.active = i
    Panel.LayoutTabs(s)
    if s.o.onSelect then s.o.onSelect(i) end
    if s.dead then return end
    local motionOn = s.o.motionOn or function() return ns.Daylight.MotionOn() end
    local to = spansOf(s)[i]
    if not motionOn() then
        s.driver:SetScript("OnUpdate", nil)
        Panel.DrawTabs(s)
        return
    end
    local ms = 0
    Panel.DrawTabs(s, from[1], from[2])
    s.driver:SetScript("OnUpdate", function(_, elapsed)
        ms = ms + (elapsed or 0) * 1000
        local l, r = Construct.Elastic(ms, from, to)
        Panel.DrawTabs(s, l, r)
        if ms >= Construct.ELASTIC.duration then s.driver:SetScript("OnUpdate", nil) end
    end)
end

-- == Window rail (Studies 037 and 038; docs/tasks/p1-window-rail.yaml) ==

-- A window drawn as a tab rail over a body with a gap between them, each a housing
-- (Render.Housing) with its own well, perimeter and shadow. The rail hosts a "rail" tab strip
-- when o.labels is given; the body holds w.content, the consumer's content area. o: name,
-- labels, active, onSelect(i), motionOn(), font, textPx (reference px, Style.WINDOW_RAIL.textPx
-- when absent), textColor, dimColor, textAlpha, textShown and none (Panel.TabLabels), level (the
-- holder's frame level; the client's when absent), sample (a settings preview, which is never on the
-- screen's edge). Panel.RailPaint places and draws it.
--
-- Levels from the holder's L: the rail and the body at L + 2 (their borders at L + 3, their
-- under frames at L + 1), the tab buttons at L + 4, the underline at L + 5, the content at L + 5.
function Panel.RailWindow(parent, o)
    parent = parent or UIParent
    o = o or {}
    local f = CreateFrame("Frame", o.name, parent)
    if o.level then f:SetFrameLevel(o.level) end
    local L = f:GetFrameLevel()
    local w = { frame = f, parent = parent, o = o }
    w.rail = CreateFrame("Frame", nil, f)
    w.rail:SetFrameLevel(L + 2)
    w.body = CreateFrame("Frame", nil, f)
    w.body:SetFrameLevel(L + 2)
    w.content = CreateFrame("Frame", nil, w.body)
    w.content:SetFrameLevel(L + 5)
    w.railHousing = Render.Housing(w.rail, { id = "rail" })
    w.bodyHousing = Render.Housing(w.body, { id = "body" })
    if not o.sample then
        Render.HousingWatch(w.railHousing)
        Render.HousingWatch(w.bodyHousing)
    end
    return w
end

-- A piece's housing values from the rail window's values v at k px per reference px.
local function railHousing(layer, v, rect, k, open)
    return { w = rect.w, h = rect.h, scale = k, cut = 0, open = open, well = { color = layer.color, alpha = layer.alpha },
        border = { color = v.border.color, alpha = v.border.alpha, size = v.border.size, keyline = ns.Links.Keyline() },
        shadow = { color = v.shadow.color, alpha = v.shadow.alpha, sigma = v.shadow.sigma, spread = v.shadow.spread,
            x = v.shadow.x, y = v.shadow.y } }
end

local function placeIn(t, f, rect, origin)
    t:ClearAllPoints()
    Geometry.At(t, f, rect.x - origin.x, rect.y - origin.y, math.max(1, rect.w), math.max(1, rect.h))
end

local function hasArea(rect) return rect.w > 0 and rect.h > 0 end

-- Places piece t over rect and draws its housing h from values, or hides t and puts h away
-- when rect has no area. True when it draws.
local function railPiece(t, h, f, rect, origin, values)
    local on = hasArea(rect)
    t:SetShown(on)
    if not on then
        Render.HousingAway(h)
        return false
    end
    placeIn(t, f, rect, origin)
    Render.HousingPaint(h, values)
    return true
end

-- Places and draws rail window w. r:
--   values   Style.WindowRailValues's result (reference px)
--   scale    px per reference px (1)
--   anchor   the region the rects measure from (the parent when absent)
--   window   { x, y, w, h } px: the whole window, the rail at its top
--   content  { x, y, w, h } px: the content rect, given from outside; the body grows around it
-- One of window and content. A repaint during the underline's move keeps the drawn span, and
-- the move runs on. A rail, body or content with no width or height is hidden and draws
-- nothing; the next paint that gives it area draws it whole. A hidden rail stops the move and
-- rests the underline on the active tab. Returns Construct.RailWindow's rects.
function Panel.RailPaint(w, r)
    local v, k = r.values, r.scale or 1
    local g = Construct.RailWindow({ tab = v.tab * k, gap = v.gap * k, pad = v.pad * k, window = r.window,
        content = r.content })
    w.rects = g
    local f, O = w.frame, g.outer
    f:ClearAllPoints()
    Geometry.At(f, r.anchor or w.parent, O.x, O.y, math.max(1, O.w), math.max(1, O.h))
    local joined = v.gap <= 0 and hasArea(g.rail) and hasArea(g.body)
    railPiece(w.body, w.bodyHousing, f, g.body, O, railHousing(v.body, v, g.body, k, joined and "top"))
    placeIn(w.content, f, g.content, O)
    w.content:SetShown(hasArea(g.content))
    if not railPiece(w.rail, w.railHousing, f, g.rail, O, railHousing(v.rail, v, g.rail, k, joined and "bottom")) then
        if w.tabs then
            w.tabs.driver:SetScript("OnUpdate", nil)
            Panel.DrawTabs(w.tabs)
        end
        f:Show()
        return g
    end

    -- The rail is a title bar, under its housing's lines.

    local bar, strip = Style.TitleBar, w.titleStrip
    if bar then
        if not strip then
            strip = Render.Solid(w.rail, "BORDER", 0)
            strip:SetAllPoints(w.rail)
            w.titleStrip = strip
        end
        Render.TitlePaint(strip, nil, bar, g.rail.w, g.rail.h, k)
        strip:Show()
    elseif strip then
        Render.TitleAway(strip)
    end
    local o = w.o
    if o.labels then
        local u = v.underline
        local border = v.border.alpha > 0 and v.border.size * k or 0
        local to = { style = "rail", labels = o.labels, active = o.active, onSelect = o.onSelect, motionOn = o.motionOn,
            font = o.font, textPx = round((o.textPx or Style.WINDOW_RAIL.textPx) * k), textColor = o.textColor,
            dimColor = o.dimColor, textAlpha = o.textAlpha, textShown = o.textShown, none = o.none, corner = true, x = 0, y = 0, w = g.rail.w,
            thick = g.rail.h, colors = { underline = u.color },
            underline = { size = u.size * k, inset = u.inset * k, clear = u.clear * k, border = border, alpha = u.alpha } }
        local s = w.tabs
        if not s then
            w.tabs = Panel.Tabs(w.rail, to)
        else
            to.active = nil
            for key, val in pairs(to) do s.o[key] = val end
            local line = s.line and { s.line[1], s.line[2] }
            local moving = s.driver:GetScript("OnUpdate") ~= nil
            Panel.LayoutTabs(s)
            if moving and line then Panel.DrawTabs(s, line[1], line[2]) end
        end
    end
    f:Show()
    return g
end

-- Puts rail window w away: both housings released, the underline's move stopped, hidden. The
-- next Panel.RailPaint draws it whole.
function Panel.RailAway(w)
    Render.HousingAway(w.railHousing)
    Render.HousingAway(w.bodyHousing)
    if w.tabs then
        w.tabs.driver:SetScript("OnUpdate", nil)
        Panel.DrawTabs(w.tabs)
    end
    w.frame:Hide()
end

-- == The outlined body (Study 038 A's body; D10) ==

-- One Render.Housing over a whole window with its header band at the window's top, drawn for
-- the meter and the threat window by the same calls. A window's settings name it with
-- windowStyle "rail" (the stored name stays); any other value draws the panel's own shell.

-- The body's header, px at local scale 1: head tall, grown to the title's size plus titleGap, or
-- the Header height the player set; the title titleX in from the padding; a rule at the header's
-- bottom; the content below px under the rule.
Panel.BODY = { head = 36, titleGap = 17, titleX = 2, below = 9 }

-- The body's settings, stored by their Style.WINDOW_RAIL_PROPS names, and its header rule's.
Panel.BODY_KEYS = { "body.on", "body.color", "body.alpha",
    "border.on", "border.source", "border.color", "border.alpha", "border.size",
    "shadow.on", "shadow.color", "shadow.alpha", "shadow.softness" }
Panel.RULE_KEYS = { "headRule.on", "headRule.color", "headRule.alpha", "headRule.size" }

-- The sections of store id's page for Follow global and Reset section (Links.lua): the layers of the outlined body
-- among keys, a list of its settings under prefix.
function Panel.LinkSections(id, keys, prefix)
    local by = { body = {}, border = {}, shadow = {} }
    for _, k in ipairs(keys) do
        local list = by[k:sub(#prefix + 1):match("^(%a+)%.")]
        if list then list[#list + 1] = k end
    end
    ns.Links.Section(id, "ground", by.body)
    ns.Links.Section(id, "border", by.border)
    ns.Links.Section(id, "shadow", by.shadow)
end

-- Adds the body's and its rule's defaults to defaults: the WINDOW_RAIL_PROPS values, and a
-- 1 px rule in Style.METER_RAIL.rule.
function Panel.BodyDefaults(defaults)
    local props = {}
    for _, p in ipairs(Style.WINDOW_RAIL_PROPS) do props[p[1]] = p[3] end
    for _, k in ipairs(Panel.BODY_KEYS) do defaults[k] = props[k] end
    defaults["headRule.on"], defaults["headRule.color"] = true, Style.METER_RAIL.rule
    defaults["headRule.alpha"], defaults["headRule.size"] = 1, 1
    return defaults
end

-- The body's vertical layout at local scale s for settings st with their defaults (px): the
-- header band's height, the rule's y and size, and the content's top. nil for the panel.
function Panel.BodyFrame(st, s, defaults)
    if st.windowStyle ~= "rail" then return nil end
    local R = Panel.BODY

    -- A Header height the player set is the band's height, never below the title.

    local hd, rule = Panel.HeaderSetting(st, s, defaults)
    local head
    if rule == "set" then head = math.max(hd, ns.Layout.Px(st.titleSize, s))
    else head = math.max(ns.Layout.Px(R.head, s), ns.Layout.Px(st.titleSize + R.titleGap, s)) end
    local g = { head = head, rule = head }
    g.ruleSize = st["headRule.on"] ~= false and ns.Layout.Px(st["headRule.size"], s) or 0
    g.contentTop = g.rule + g.ruleSize + ns.Layout.Px(R.below, s)
    return g
end

-- A frame over panel p for its texts, above the body: the title moves onto it.
function Panel.InkHost(p)
    if p.ink then return p.ink end
    local f = p.frame
    p.ink = CreateFrame("Frame", nil, f)
    p.ink:SetAllPoints(f)
    p.ink:SetFrameLevel(f:GetFrameLevel() + 7)
    p.title:SetParent(p.ink)
    return p.ink
end

local function playerClass()
    local ok, _, token = ns.Daylight.Guarded(UnitClass, "player")
    if ok then return token end
end

-- Paints panel p's outlined body for settings st at local scale s (g: Panel.BodyFrame): one
-- housing over the whole window, under the rows, and the rule under the header. Every layer's
-- alpha takes Overall. With g nil it puts the body away once for the panel. p.o.join { well, border, shadow, open, over } stands in for
-- the window's own look, its sizes in px, while the panel is a part of a joined window (Column.lua).
function Panel.PaintBody(p, st, s, g)
    local b = p.body
    if not g then
        if b and not p.bodyAway then
            Render.HousingAway(b.housing)
            b:Hide()
            Render.Execute(p.ruleView, {})
        end
        p.bodyAway = true
        return
    end
    p.bodyAway = false
    if not b then
        b = CreateFrame("Frame", nil, p.frame)
        b:SetFrameLevel(p.frame:GetFrameLevel() + 2)
        local housing = Render.Housing(b, { id = "body" })
        if not p.o.sample then Render.HousingWatch(housing) end
        p.body = b
        p.ruleView = Render.NewView(Panel.InkHost(p), { id = "headRule", level = p.ink:GetFrameLevel() })
    end
    local k = p.o.overall or 1
    local v = Style.WindowRailValues(st, playerClass())
    local join = p.o.join
    if join then v = { body = join.well, border = join.border, shadow = join.shadow } end
    p.edge = v.border.alpha > 0 and Render.EdgePx({ size = v.border.size * (join and 1 or s), alpha = 1 }) or 0
    b:ClearAllPoints()
    Geometry.At(b, p.frame, 0, 0, math.max(1, p.w), math.max(1, p.h))
    b:Show()
    Render.HousingPaint(b.housing, { w = p.w, h = p.h, scale = join and 1 or s, cut = 0, open = join and join.open or nil, over = join and join.over or nil,
        well = { color = v.body.color, alpha = v.body.alpha * k },
        border = { color = v.border.color, alpha = v.border.alpha * k, size = v.border.size, keyline = ns.Links.Keyline(k) },
        shadow = { color = v.shadow.color, alpha = v.shadow.alpha * k, sigma = v.shadow.sigma, spread = v.shadow.spread,
            x = v.shadow.x, y = v.shadow.y } })

    -- The title bar lies on the body's ground, under everything in the header and inside the border.

    local bar, strip, e = Style.TitleBar, p.titleStrip, p.edge
    if bar and g.head > e then
        if not strip then
            strip = Render.Solid(b, "BACKGROUND", Render.GROUND.tint)
            p.titleStrip = strip
        end
        local w = math.max(1, p.w - 2 * e)
        Geometry.At(strip, p.frame, e, e, w, g.head - e)
        Render.TitlePaint(strip, nil, { color = bar.color, alpha = bar.alpha * k, dots = bar.dots }, w, g.head - e, s)
        strip:Show()
    elseif strip then
        Render.TitleAway(strip)
    end
    local list = Style.PanelContext({ headRule = st["headRule.color"] })
    if g.ruleSize > 0 then
        list[#list + 1] = { key = "rule", host = "headRule", role = "accent", layer = "ARTWORK", sub = 0,
            x = p.o.pad, y = g.rule, w = math.max(1, p.w - 2 * p.o.pad), h = g.ruleSize,
            alpha = st["headRule.alpha"] * k, tint = { a = "headRule" } }
    end
    Render.Execute(p.ruleView, list)
end

-- The px panel p's title may take at local scale s, its tag's end included, when the header keeps right px free at the window's right end.
Panel.TITLE_MIN = 9        -- px, the smallest a title is set to fit
function Panel.TitleRoom(p, s, right)
    local C, tagged = Style.COMIC.tag, p.o.shell == false and ns.Links.TitleTag()
    local past = tagged and ns.Layout.Px(C.pad, s) + (p.band.h - (p.edge or 0)) * C.lean or 0
    return math.max(1, math.floor(p.w - right - (p.o.shell == false and p.titleX or pad(p) + 2) - past))
end

-- Draws tag t of panel p W px wide with its letters at share k of their opacity.
local function paintTag(p, t, W, k)
    local f, v, C, look = p.frame, p.edge or 0, Style.COMIC, t.look
    t.at = W
    Geometry.At(t.cell.box, f, v, v, W, t.H)
    Render.CellPaint(t.cell, W, t.H, t.H * C.tag.lean, "corner", { color = look.color, alpha = look.alpha * (p.o.overall or 1) },
        { color = C.ink, alpha = p.o.overall or 1, size = ns.Layout.Px(C.tag.line, t.s) })
    Render.TextColor(t.fs, look.text, t.a * k)
end

-- Puts title fs of panel p on a tag in the window's top left corner, down to the header band's end, at local scale s; color and alpha are
-- the title's own, which it takes while the tags are off. The tag is as wide as its text, and a text wider than room px is set smaller
-- (Render.FitFont). A text whose width the client keeps takes the whole room. Again with no other argument after its text changed: in
-- sight, the tag then eases to its new width and the letters come in on it. x: the title's left (nil: Panel.BodyTitle's), bottom: the
-- tag's foot (nil: the band's), px.
function Panel.TitleTag(p, fs, s, color, alpha, room, x, bottom)
    local t = p.tag
    if not t then
        if not s then return end
        t = {}
        p.tag = t
    end
    if s then t.fs, t.s, t.color, t.a, t.room, t.x, t.foot = fs, s, color, alpha, room, x, bottom end
    local look = p.o.shell == false and ns.Links.TitleTag()
    Render.Bare(t.fs, look and true or false)
    local f = p.frame
    local unit = Geometry.Px(f, 1)
    Render.FitFont(t.fs, t.room * unit, Panel.TITLE_MIN)
    local w = look and t.fs:GetUnboundedStringWidth() or 0
    local hidden = secret(w)
    if not look or not hidden and w <= 0 then
        ns.Passage.Forget(t)
        t.to, t.at = nil, nil
        Render.CellAway(t.cell)
        Render.Bare(t.fs, false)
        return Render.TextColor(t.fs, t.color, t.a)
    end
    local v, C = p.edge or 0, Style.COMIC
    t.cell = t.cell or Render.Cell(t.fs:GetParent(), "BACKGROUND", 1)
    t.look, t.H = look, (t.foot or p.band.h) - v
    local W = round((t.x or p.titleX) - v + (hidden and t.room or math.min(w / unit, t.room)) + ns.Layout.Px(C.tag.pad, t.s) + t.H * C.tag.lean)
    local from = t.at
    if not s and from and t.to ~= W and f:IsVisible() and ns.Passage.Moves() then
        t.to = W
        ns.Passage.Forget(t)
        paintTag(p, t, from, 0)
        return ns.Passage.Light(t, true, function(_, k) paintTag(p, t, from + (W - from) * k, k) end)
    end
    if t.to == W and ns.Passage.Lit(t) > 0 and ns.Passage.Lit(t) < 1 then return end
    t.to = W
    ns.Passage.Forget(t)
    paintTag(p, t, W, 1)
end

-- Lays panel p out from its panel options o and draws its window for settings st at local
-- scale s: the outlined body when g (Panel.BodyFrame) is given, else the panel's own shell.
-- The title sits on the body's band. Returns the header band { top, h } in px from the top.
function Panel.DrawBody(p, st, s, o, g)
    o.shell = g == nil
    o.contentTop = g and g.contentTop or false
    Panel.Configure(p, o)
    Panel.InkHost(p)
    Panel.PaintBody(p, st, s, g)
    p.band = { top = 0, h = g and g.head or header(p) }
    if g then Panel.BodyTitle(p, s) end
    return p.band
end

-- Puts panel p's title on its body's band at local scale s, titleX in from the padding. A
-- layout of the panel alone (Panel.SetSize) puts it back under the panel's header.
function Panel.BodyTitle(p, s)
    local f = p.frame
    p.title:ClearAllPoints()
    p.titleX = p.o.pad + ns.Layout.Px(Panel.BODY.titleX, s)
    p.title:SetPoint("LEFT", f, "TOPLEFT", Geometry.Px(f, p.titleX), -Geometry.Px(f, p.band.h / 2))
end

-- Selects rail window w's tab i through Panel.Select. Returns false and changes nothing when
-- the rail has no strip (no labels, not painted yet, or no area) or i is not a whole tab index.
function Panel.RailSelect(w, i)
    local s = w and w.tabs
    if not s or s.dead or not w.rail:IsShown() then return false end
    if type(i) ~= "number" or i ~= math.floor(i) or i < 1 or i > #s.buttons then return false end
    Panel.Select(s, i)
    return true
end
