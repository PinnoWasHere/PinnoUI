-- PenUltimate UI's druid form bars (Study 102; docs/tasks/p2-druid.yaml, docs/tasks/druid-bars-finish.yaml): Daylight UI's own rows
-- (DruidBars.lua), dressed after each of its layouts, behind a switch of their own (druidBars.enabled).
--
-- Daylight UI keeps the whole model and its choices: which rows show, mana while shifted, the
-- predicted Rage and Energy, Furor's faint extension, the secret Energy pieces, the texts, the
-- under, over and pills layouts, attach, the mover and sizes. PenUltimate UI hides each row's Daylight UI
-- shell and empty part and draws one shell round the rows that stand together (Render.Stack), its ends
-- leaning as the player frame's: the well, an ink border with a seam between two rows, a white line. On
-- each bar it draws a face in the resource's pair with dots along its foot (Render.PlatePieces), anchored
-- to the fill texture, so a secret value never meets arithmetic, and cut to the shell's ends.
-- The faint part has the pair too, at Daylight UI's own faint opacity, and lies under the fill, so
-- only what goes past the fill shows. A form icon's rim has the resource's color. A row's place and
-- size go to whole px. The numbers take PenUltimate UI's General numbers font while Daylight UI's own
-- font for them is not picked.
--
-- While PenUltimate UI's Player stands in for Daylight UI's, the attached rows hang on it, dressed or
-- not, and a detached stack takes its width and first place from it (== Under PenUltimate UI's Player ==).
--
-- Daylight UI's many-color pieces on a dressed bar are taken off (its next paint lays them again).
-- A row stays Daylight UI's when they are there and cannot be taken off. A dressed row's bar runs
-- from end to end of the shell at its height, so a full fill reaches the far end; release puts
-- Daylight UI's own anchors back, on a row fading out too.
--
-- Known limit: a row switched off while it fades out (Daylight UI's 120 ms) shows no many-color
-- pieces for the rest of the fade, since Daylight UI repaints only shown rows and has no call that
-- lays one bar's pieces again.
--
-- No internal is reached here; Daylight.DruidBars holds them all.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Media, Player = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Media, ns.Player
local S, DB = Style.DRUID, Daylight.DruidBars

local D = {}
ns.Druid = D

local cells = setmetatable({}, { __mode = "k" })   -- Daylight UI's row -> PenUltimate UI's cell
local samples = setmetatable({}, { __mode = "k" }) -- the same for the Settings Preview's rows (r.sample)
local on = false

local function get(key) return ns.Get("druidBars." .. key) end

local function secret(v)
    local f = rawget(_G, "issecretvalue")
    return f ~= nil and f(v) == true
end

local function num(key, fallback)
    local v = get(key)
    if type(v) ~= "number" or secret(v) or v ~= v then return fallback end
    return v
end

local function rgb(key, fallback)
    local v = get(key)
    if type(v) == "table" and not secret(v) and type(v[1]) == "number" then return { v[1], v[2], v[3] } end
    return fallback
end

function D.State() return on and "on" or "off" end

-- The cells made so far (row -> cell), the live rows' and the Settings Preview's. Read only.
function D.Cells() return cells end
function D.Samples() return samples end

-- The resource's pair { start, end } for a row's power key ("mana", "rage", "energy").
function D.Pair(key)
    local p = S.pairs[key] or S.pairs.mana
    return { rgb(key .. "Start", p[1]), rgb(key .. "End", p[2]) }
end

-- The border's color for a shell whose first row has pair: its resource's start color, the class color, or the custom color.
local function edgeColor(pair)
    local source = get("edgeSource")
    if source == "custom" then return rgb("edgeColor", Style.DRUID.edge) end
    if source == "class" then return Style.Accent() end
    return pair[1]
end

local paintRow

local function cellOf(r)
    local all = r.sample and samples or cells
    local c = all[r]
    if c then return c end
    if not r.sample then DB.NoteLevels() end
    local f = CreateFrame("Frame", nil, r)
    f:SetAllPoints(r)
    f:EnableMouse(false)
    -- The pieces as made, so release reaches them if a live field goes.
    c = { row = r, frame = f, refs = { bar = r.bar, faint = r.faint, sbase = r.sbase, sclip = r.sclip, sgain = r.sgain } }
    c.stack = Render.Stack(f, "druid")
    c.bar = Render.PlatePieces(r.bar)
    if type(r.faint) == "table" then c.faint = Render.PlatePieces(r.faint) end
    if type(r.sbase) == "table" then c.sbase = Render.PlatePieces(r.sbase) end
    if c.sbase and type(r.sgain) == "table" and type(r.sclip) == "table" then
        c.gain = { masks = { Render.MaterialClip(c.sbase, r.sclip, { r.sgain }, true) } }
    end
    f:SetScript("OnSizeChanged", function()
        if (on or r.sample) and c.shown and paintRow(r, false) and not r.sample then DB.Values() end
    end)
    all[r] = c
    return c
end

-- Whether r carries what the dressing reads (its bar and its power's key), and its many-color
-- pieces, if any, can be taken off.
local function usable(r)
    if type(r) ~= "table" or type(r.bar) ~= "table" or type(r.power) ~= "table" then return false end
    local key = r.power.key
    if type(key) ~= "string" or secret(key) then return false end
    if DB.CanClearStops() then return true end
    for _, bar in pairs({ r.bar, r.faint, r.sbase }) do
        if DB.HasStops(bar) ~= false then return false end
    end
    return true
end

local function fillAlpha(bar, a)
    local t = type(bar) == "table" and type(bar.GetStatusBarTexture) == "function" and bar:GetStatusBarTexture()
    if t then t:SetAlpha(a) end
end

-- The bar's anchors in row r by point, when they are the two plain corner anchors Daylight UI
-- sets (placeInside, hang): { x, y } each, or nil.
local function corners(r)
    local bar = r.bar
    if bar:GetNumPoints() ~= 2 then return nil end
    local out = {}
    for i = 1, 2 do
        local p, rel, rp, x, y = bar:GetPoint(i)
        if rel ~= r or p ~= rp or secret(x) or secret(y) or type(x) ~= "number" or type(y) ~= "number" then
            return nil
        end
        out[p] = { x, y }
    end
    if not (out.TOPLEFT and out.BOTTOMRIGHT) then return nil end
    return out
end

-- Runs the bar across the row, l and w units in from its left and right, inside its border (the row's border inset T, its top
-- anchor's own offset). The anchors it had (corners), or nil when it did not move.
local function across(r, l, w)
    local c = corners(r)
    if not c then return nil end
    local T = -c.TOPLEFT[2]
    if T < 0 or c.BOTTOMRIGHT[2] ~= T then return nil end
    l, w = T + l, -T - w
    if math.abs(c.TOPLEFT[1] - l) < 1e-4 and math.abs(c.BOTTOMRIGHT[1] - w) < 1e-4 then return nil end
    r.bar:ClearAllPoints()
    r.bar:SetPoint("TOPLEFT", r, "TOPLEFT", l, -T)
    r.bar:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", w, T)
    return c
end

-- The same on a dressed row, Daylight UI's own anchors kept in cell.native for release. Whether it moved.
local function spread(r, cell, l, w)
    local was = across(r, l, w)
    cell.native = cell.native or was
    return was ~= nil
end

local function plain(v) return type(v) == "number" and not secret(v) end

-- v units on region r as whole px.
local function whole(r, v)
    local unit = Geometry.Px(r, 1)
    return Geometry.Snap(v / unit) * unit
end

-- How wide Daylight UI's border of row r is, in its units.
local function border(r)
    local at = corners(r)
    return at and whole(r, -at.TOPLEFT[2]) or 0
end

-- Row r's anchors, their offsets on whole px, or nil when one cannot be read.
local function anchors(r)
    local points = {}
    for i = 1, r:GetNumPoints() do
        local p, rel, rp, x, y = r:GetPoint(i)
        if not (plain(x) and plain(y)) then return nil end
        points[i] = { p, rel, rp, whole(r, x), whole(r, y) }
    end
    return points[1] and points
end

-- Puts the rows of one stack, just laid out by Daylight UI, on whole px: each row's height, its width when it has
-- one of its own, its offsets, and the gap between two rows. The gap is between their bars: Daylight UI's hidden borders take no room in it.
-- Returns them from the top down, as { r, top }, and keeps each row's border in its cell (cell.border) for what is drawn next.
local function tidy(rows)
    local layout, _, gap = DB.Placing()
    local list = {}
    for _, r in ipairs(rows) do
        local points = anchors(r)
        if points then
            local w, h = r:GetWidth(), r:GetHeight()
            if #points == 1 and plain(w) then r:SetWidth(whole(r, w)) end
            if plain(h) then r:SetHeight(whole(r, h)) end
            cellOf(r).border = border(r)
            list[#list + 1] = { r = r, points = points, top = points[1][5] }
        end
    end
    if layout ~= "pills" then
        table.sort(list, function(a, b) return a.top > b.top end)
        for i = 2, #list do
            local over = list[i - 1]
            list[i].top = over.top - over.r:GetHeight() + 2 * cellOf(over.r).border - whole(over.r, gap)
        end
    end
    for _, e in ipairs(list) do
        e.r:ClearAllPoints()
        for _, p in ipairs(e.points) do e.r:SetPoint(p[1], p[2], p[3], p[4], e.top) end
    end
    return list, layout == "pills"
end

-- Sorts the rows of a stack, laid out by tidy, into shells: each cell's group { head: the row that draws the shell, h: how tall its inside
-- is, seams } and span, its bar's top and bottom down that inside, in px. apart: every row has a shell of its own.
local function shells(list, apart)
    local group, floor
    local most = Style.STACK.most * num("edgeSize", S.edgeSize)
    for _, e in ipairs(list) do
        local c = cellOf(e.r)
        local unit = Geometry.Px(e.r, 1)
        local T = Geometry.Snap(c.border / unit)
        local top, high = -Geometry.Snap(e.top / unit) + T, Geometry.Snap(e.r:GetHeight() / unit) - 2 * T
        if apart or not group or top - floor > most then
            group = { head = e.r, top = top, seams = {} }
        else
            group.seams[#group.seams + 1] = { floor - group.top, top - group.top }
        end
        floor = top + high
        group.h = floor - group.top
        c.group, c.span = group, { top - group.top, floor - group.top }
    end
end

-- The numbers in PenUltimate UI's General numbers font, or Daylight UI's own again, and both texts in from the bar's ends by in_ units more
-- than Daylight UI's own 3.
local TEXT_PAD = 3
local function ink(r, mine, in_)
    local file = mine and DB.FollowsFont() and Media.FontFile(Media.GENERAL_NUMBERS) or nil
    local pad = TEXT_PAD + (in_ or 0)
    if r.label then r.label:SetPoint("LEFT", r.bar, "LEFT", pad, 0) end
    DB.EachNumber(r, function(fs)
        fs:SetPoint("RIGHT", r.bar, "RIGHT", -pad, 0)
        DB.FontFile(fs, file)
    end)
end

-- Inks the numbers of the secret Energy made since a dressed row was last inked: Daylight UI adds steps as Furor's
-- cap rises, with no layout.
local function inkNew()
    if not on then return end
    for r, c in pairs(cells) do
        local n = c.shown and type(r.steps) == "table" and #r.steps
        if n and n ~= c.steps then
            c.steps = n
            ink(r, true, c.inset)
        end
    end
end

local LEVEL = 2                                     -- the least level of a dressed row, two over its shell's shadow

-- The time gain's piece cut to the shell's ends (on), or given back whole.
local function wearGain(c, on)
    if (c.gain.off ~= true) == on then return end
    c.gain.off = not on
    for _, mk in ipairs(c.gain.masks) do
        if on then c.refs.sgain:AddMaskTexture(mk) else c.refs.sgain:RemoveMaskTexture(mk) end
    end
end

local NO_WELL = { color = S.well, alpha = 0 }

-- Paints pieces t on a bar w by h px whose ends lean by lean, across over down. o: lo, hi, alpha, file, reverse, and tone and hatch or nil.
local function paintPieces(t, w, h, lean, o)
    Render.PlatePaint(t, { well = NO_WELL, w = w, h = h, scale = 1, left = lean * h, right = lean * h, reverse = o.reverse,
        face = { lo = o.lo, hi = o.hi, alpha = o.alpha, file = o.file }, hatch = o.hatch,
        comic = { slant = { alpha = 0, size = 0 }, tone = o.tone, foot = false } })
end

local function reversed(bar)
    local v = bar:GetReverseFill()
    return not secret(v) and v == true
end

-- The shell on row r's cell c, its inside from x px across the row and y px down it, w px wide, for group g.
local function paintShell(c, g, x, y, w, lean, pair)
    local edge = edgeColor(pair)
    Render.StackPaint(c.stack, { x = x, y = y, w = w, h = g.h, left = lean, right = lean, seams = g.seams,
        well = { color = rgb("wellColor", S.well), alpha = num("wellAlpha", S.wellAlpha) },
        ink = { color = edge, alpha = num("edgeAlpha", S.edgeAlpha), size = num("edgeSize", S.edgeSize) },
        line = { color = rgb("lineColor", S.line), alpha = num("lineAlpha", S.lineAlpha), size = num("lineSize", S.lineSize) },
        glow = { color = edge, alpha = num("glowAlpha", S.glowAlpha), sigma = num("glowSoft", S.glowSoft),
            spread = num("glowSpread", S.glowSpread) },
        shadow = { color = rgb("shadowColor", S.shadow), alpha = num("shadowAlpha", S.shadowAlpha),
            sigma = num("shadowSoft", S.shadowSoft), spread = num("shadowSpread", S.shadowSpread), x = 0,
            y = -num("shadowDrop", S.shadowDrop) } })
end

-- Dresses one shown row. Its size, anchors and fill directions are plain reads; nothing reads a
-- value. A row whose size cannot be read yet (anchors not resolved) gets its shell and ends from
-- OnSizeChanged. fresh says Daylight UI has just laid the row out. Whether its bar moved.
function paintRow(r, fresh)
    if not usable(r) then return false end
    local c = cellOf(r)
    if fresh then c.native = nil end
    local W, H = Geometry.SizePx(r)
    local sized = W ~= nil and H ~= nil and W > 0 and H > 0
    local pair = D.Pair(r.power and r.power.key)
    local right = not reversed(r.bar)

    -- The shell's shadow and glow, the shell, the faint part and the fill, each a level over the last. Hung
    -- under a frame, Daylight UI has not yet put the faint part on its bar.

    if r:GetFrameLevel() < LEVEL then Player.HoldLevel(r, LEVEL) end
    local level = r:GetFrameLevel()
    c.frame:SetFrameLevel(level - 2)
    c.stack.box:SetFrameLevel(level - 1)
    if c.faint then
        r.faint:SetFrameLevel(level)
        if r.faint:GetNumPoints() == 0 then r.faint:SetAllPoints(r.bar) end
    end
    c.frame:Show()
    local rim = DB.Rim(r)
    if rim then Render.Paint(rim, pair[1], 1) end
    DB.Shell(r, true)
    local back = DB.Back(r.bar)
    if back then back:Hide() end

    local unit = Geometry.Px(r, 1)
    local T = math.max(0, Geometry.Snap((fresh and c.border or border(r)) / unit))
    local moved, lean, w, h = false, 0, 1, 1
    if sized then
        local g, span = c.group, c.span
        if not g then g, span = { head = r, h = H - 2 * T, seams = {} }, { 0, H - 2 * T } end
        local wide = W - 2 * T
        lean = math.min(math.max(0, num("lean", S.lean)), wide / 2 / math.max(1, g.h))
        local from, to = Render.StackSpan({ w = wide, h = g.h, left = lean, right = lean }, span[1], span[2])
        w, h = to - from, span[2] - span[1]
        moved = spread(r, c, from * unit, (wide - to) * unit)
        if g.head == r then paintShell(c, g, T, T, wide, lean, pair) else Render.StackAway(c.stack) end
    else
        moved = spread(r, c, 0, 0)
        Render.StackAway(c.stack)
    end
    c.inset = lean * h / 2 * unit
    ink(r, true, c.inset)

    -- The pair runs from the fill's origin to its free end.

    local lo, hi = pair[1], pair[2]
    if not right then lo, hi = hi, lo end
    local alpha, file = num("fillAlpha", S.fillAlpha), Media.BarFile(get("fillTexture"))
    local tone = { color = rgb("toneColor", S.tone), alpha = num("toneAlpha", S.toneAlpha), pitch = num("tonePitch", S.tonePitch) }
    local hatch = { color = rgb("hatchColor", S.hatch), alpha = num("hatchAlpha", S.hatchAlpha) }
    paintPieces(c.bar, w, h, lean, { lo = lo, hi = hi, alpha = alpha, file = file, reverse = not right, tone = tone, hatch = hatch })
    fillAlpha(r.bar, 0)
    DB.Stops(r.bar)
    if c.faint then
        paintPieces(c.faint, w, h, lean, { lo = lo, hi = hi, alpha = DB.FaintAlpha(), file = file, reverse = not right })
        fillAlpha(r.faint, 0)
        DB.Stops(r.faint)
    end
    if c.sbase then

        -- The secret base fills its own way (left to right while the bar is reversed).

        local fromRight = reversed(r.sbase)
        local sLo, sHi = pair[1], pair[2]
        if fromRight then sLo, sHi = sHi, sLo end
        paintPieces(c.sbase, w, h, lean, { lo = sLo, hi = sHi, alpha = alpha, file = file, reverse = fromRight, tone = tone, hatch = hatch })
        fillAlpha(r.sbase, 0)
        DB.Stops(r.sbase)
        if c.gain then
            wearGain(c, true)
            Render.PlateLean(c.sbase, r.sgain, true, fromRight)
            c.gain.textured = Render.TextureFill(r.sgain, pair[2], alpha, file, c.gain.textured)
        end
    end
    c.shown = true
    return moved
end

-- How much shorter than Daylight UI's the stack of these shown rows is once tidy has closed it up, in their units. tidied: it has.
local function slack(rows, tidied)
    if DB.Placing() == "pills" then return 0 end
    local out = 0
    for i = 2, #rows do out = out + 2 * (tidied and cellOf(rows[i]).border or border(rows[i])) end
    return out
end

local function dress(shown)
    shells(tidy(shown))
    for _, r in ipairs(shown) do paintRow(r, true) end
end

-- Dresses the rows of a stack in the Settings Preview, just laid out (Daylight.DruidBars.DrawSample), as live ones. How much shorter that made it.
function D.PaintSample(rows)
    local shown = {}
    for _, r in ipairs(rows) do if r.on then shown[#shown + 1] = r end end
    Geometry.KeepUnits({}, dress, shown)
    return slack(shown, true)
end

-- Daylight UI's own anchors back on the bar. The secret pieces were sized from the full width
-- (plain widths, Bars.Values); they change by the same share, since a row fading out gets no
-- value pass.
local function restoreAnchors(c, r)
    local k, bar = c.native, c.refs.bar
    c.native = nil
    if not (k and type(bar) == "table") then return end
    local was, wide = bar:GetWidth(), r:GetWidth()
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", r, "TOPLEFT", k.TOPLEFT[1], k.TOPLEFT[2])
    bar:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", k.BOTTOMRIGHT[1], k.BOTTOMRIGHT[2])
    if not (plain(was) and plain(wide)) or was <= 0 then return end
    local share = (wide - k.TOPLEFT[1] + k.BOTTOMRIGHT[1]) / was
    for _, p in ipairs({ c.refs.sclip, c.refs.sgain }) do
        local w = type(p) == "table" and p:GetWidth()
        if type(w) == "number" and not secret(w) and w > 0 then p:SetWidth(math.max(1, w * share)) end
    end
end

-- Gives a row back as Daylight UI drew it: its shell and empty part shown, its fills at full
-- alpha, the gain's cut off and its color Daylight UI's, its anchors Daylight UI's, PenUltimate UI's
-- pieces hidden. Daylight UI's next layout paints its colors again (D.Apply runs one); a row
-- already fading out gets no such paint, so the gain's color and anchors are set here. Fresh
-- says Daylight UI has just laid the row out. Each piece is reached through the references the
-- cell kept, so a missing live field stops nothing else.
local function release(c, fresh)
    local r, ref = c.row, c.refs
    c.shown, c.group, c.span = false, nil, nil
    Render.StackAway(c.stack)
    c.frame:Hide()
    Render.PlateAway(c.bar)
    fillAlpha(ref.bar, 1)
    if c.faint then
        Render.PlateAway(c.faint)
        fillAlpha(ref.faint, DB.FaintAlpha())
        if type(ref.bar) == "table" then ref.faint:SetFrameLevel(ref.bar:GetFrameLevel() + 1) end
    end
    ink(r, false)
    local level = DB.OwnLevel(r)
    if level then Player.HoldLevel(r, level) end
    if c.sbase then
        Render.PlateAway(c.sbase)
        fillAlpha(ref.sbase, 1)
    end
    if c.gain then
        wearGain(c, false)
        Render.PlateLean(c.sbase, ref.sgain, false)
        local cr, cg, cb = DB.PowerColor(type(r.power) == "table" and r.power.token or nil)
        if cr then c.gain.textured = Render.TextureFill(ref.sgain, { cr, cg, cb }, 1, nil, c.gain.textured) end
    end
    if fresh then c.native = nil else restoreAnchors(c, r) end
    DB.Shell(r, false)
    local back = type(ref.bar) == "table" and DB.Back(ref.bar)
    if back then back:Show() end
end

-- == Under PenUltimate UI's Player ==
--
-- Daylight UI hangs the attached stack on its own player frame, which a stand-in hides, and its
-- layout keeps that frame to itself. So after each of its layouts the rows and their holder are
-- anchored to PenUltimate UI's frame instead: under it, below its power bar and the attached cast bar, swing timer
-- and combo points, as wide as it is, with square ends, and filling the way its power bar does; or over it, clear of its
-- texts and rails. The holder takes the frame's scale, layer, level and fade (a stack moved on its own
-- fades with it too, as under Daylight UI's). The stack is the frame's guest (Player I.SetGuest): it hears the
-- frame's room as that changes, and the aura rows clear it. The rows are not protected, so all of it runs in a fight.
--
-- A detached stack has its own mover's place and scale. Its rows are as wide as the frame while Daylight UI's width for
-- them is automatic, and follow it. One the player never moved stands where the attached stack stood as it was
-- detached (druidBars.first), wherever the frame goes after.

local following = false
local short = 0                                    -- how much shorter than Daylight UI's the dressed stack is
local laid = { top = 0, bottom = 0 }               -- how far the stack reaches past the frame, and what it was laid by (key, of by)

local function playerFrame()
    if Player.StoodIn() ~= true then return nil end
    local f = Player.Frame()
    return f and f.frame, f
end

local function scaleOn(frame)
    local s, screen = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if secret(s) or secret(screen) or not (s > 0 and screen > 0) then return 1 end
    return s / screen
end

-- What the attached stack is laid by: the room above and below the frame, its scale, and whether its
-- power bar fills from the right.
local function placedBy(head, foot)
    local frame, f = playerFrame()
    local reverse = f.power:GetReverseFill()
    return math.max(head, Player.Production.RailTop()), foot, scaleOn(frame), not secret(reverse) and reverse == true
end

local function key(...)
    local out = {}
    for i = 1, select("#", ...) do out[i] = tostring((select(i, ...))) end
    return table.concat(out, "|")
end

local function attachedKey(head, foot) return key(placedBy(head, foot)) end
local function widthKey() return key(playerFrame():GetWidth()) end

-- Where the attached stack stands on the frame: its point, the frame's, and the offset in the frame's units.
local function spot(layout, head, foot, gap)
    if layout == "under" then return "TOP", "BOTTOM", 0, -(foot + gap) end
    if layout == "pills" then return "BOTTOMLEFT", "TOPLEFT", 0, head + 4 end
    return "BOTTOMRIGHT", "TOPRIGHT", -8, head + 6
end

-- == A detached stack's first place ==

local function finite(v) return plain(v) and math.abs(v) < math.huge end

local POINTS = { TOP = true, BOTTOMLEFT = true, BOTTOMRIGHT = true }

-- The one kept, { point, x, y } from the screen's center, or nil.
local function kept()
    local t = ns.Links.Module("druidBars")
    local v = t and rawget(t, "first")
    return type(v) == "table" and POINTS[v[1]] and finite(v[2]) and finite(v[3]) and v or nil
end

-- Where the attached stack would stand now, in the same form, or nil while the frame has no place.
local function standing()
    local frame = playerFrame()
    local cx, cy
    if frame then cx, cy = frame:GetCenter() end
    if not (plain(cx) and plain(cy)) then return nil end
    local layout, _, gap = DB.Placing()
    local head, foot, scale = placedBy(Player.Production.RoomBefore("druid"))
    local point, on, x, y = spot(layout, head, foot, gap)
    local w, h = frame:GetWidth() / 2, frame:GetHeight() / 2
    x = x + cx + (on:find("LEFT") and -w or on:find("RIGHT") and w or 0)
    y = y + cy + (on:find("TOP") and h or -h)
    return { point, x * scale - UIParent:GetWidth() / 2, y * scale - UIParent:GetHeight() / 2 }
end

local function firstPlace()
    local v = kept() or standing()
    return v and { v[1], UIParent, "CENTER", v[2], v[3] }
end

-- Keeps the first place of a stack just detached.
local function keep()
    if kept() or not DB.On() then return end
    local t, v = ns.Links.Module("druidBars"), standing()
    if not (t and v) then return end
    rawset(t, "first", v)
    DB.Place()
end

local function forget()
    local t = ns.Links.Module("druidBars")
    if t and rawget(t, "first") ~= nil then rawset(t, "first", nil) end
end

-- What the stack takes from PenUltimate UI's Player, for the Settings Preview: the frame's width, and, attached, its scale and
-- whether its bars fill from the right; nil while the stack is with Daylight UI's.
function D.Hung()
    local frame = playerFrame()
    if not frame then return nil end
    local _, _, scale, reverse = placedBy(0, 0)
    return frame:GetWidth(), scale, reverse
end

-- Runs after each of Daylight UI's layouts. True when it had the rows laid out again, with all that follows.
local function hang()
    local frame = following and playerFrame()
    local holder = DB.Holder()
    if not (frame and holder) then return false end
    DB.Stratify(frame)
    local top, bottom = laid.top, laid.bottom
    laid.top, laid.bottom, laid.key = 0, 0, nil
    local layout, attached, gap, width = DB.Placing()
    if attached then
        local before, below = Player.Production.RoomBefore("druid")
        local head, foot, scale, reverse = placedBy(before, below)

        -- Daylight UI sizes the rows' borders in px at the holder's scale.

        if math.abs(holder:GetScale() - scale) > 1e-4 then
            holder:SetScale(scale)
            laid.top, laid.bottom = top, bottom
            DB.Relayout()
            return true
        end
        laid.key, laid.by = key(head, foot, scale, reverse), attachedKey
        holder:ClearAllPoints()
        if layout == "under" then
            local y = foot + gap
            holder:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 0)
            if not DB.LevelPicked() then Player.HoldLevel(holder, math.max(0, frame:GetFrameLevel() - 1)) end
            for _, r in ipairs(DB.Rows()) do
                if r.on == true then
                    r:ClearAllPoints()
                    r:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -y)
                    r:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, -y)
                    r.bar:SetReverseFill(reverse)
                    r.faint:SetReverseFill(reverse)

                    -- Daylight UI cuts a hung row's ends along its own frame's.

                    if DB.Square(r) then across(r, 0, 0) end
                    y = y + r:GetHeight() + gap
                    laid.bottom = y - short
                end
            end
            DB.Values()
        else
            local point, on, x, y = spot(layout, head, foot, gap)
            holder:SetPoint(point, frame, on, x, y)
            laid.top = y + holder:GetHeight()
        end
        if not holder:IsShown() then laid.top, laid.bottom, laid.key = 0, 0, nil end
    else
        if layout == "under" and not width then
            local wide = frame:GetWidth()
            holder:SetWidth(wide)
            for _, r in ipairs(DB.Rows()) do
                if r.on == true then r:SetWidth(wide) end
            end
            DB.Values()
            laid.key, laid.by = widthKey(), widthKey
        end
        keep()
    end
    if laid.top ~= top or laid.bottom ~= bottom then Player.Production.AuraRoom() end
    return false
end

local kids, NONE = {}, {}

local guest = {
    room = function(head, foot) return math.max(0, laid.top - head), math.max(0, laid.bottom - foot) end,
    moved = function(head, foot)
        if laid.key and playerFrame() and laid.key ~= laid.by(head, foot) then DB.Relayout() end
    end,
    kids = function()
        kids[1] = DB.Holder()
        return kids[1] and kids or NONE
    end,
}

local told                                          -- called after each layout (D.OnLaid)
local after

-- Calls cb after each of Daylight UI's layouts of the live stack; nil stops it. Only while PenUltimate UI has a
-- part in them.
function D.OnLaid(cb) told = cb end

-- Hangs the stack on PenUltimate UI's Player while it stands in, else gives it back to Daylight UI's.
local function follow()
    local want = Player.OwnClass() == "DRUID" and DB.Available() and playerFrame() ~= nil
    if want == following then return end
    following = want
    if want then
        DB.After(after)
        DB.Adopt(true)
        Player.Production.SetGuest(guest, "druid")
        DB.FirstPlace(firstPlace)
        DB.Relay()
        Player.Production.GuestPaint()
    else
        Player.Production.SetGuest(nil, "druid")
        laid.top, laid.bottom, laid.key = 0, 0, nil
        DB.Adopt(false)
        DB.Stratify(nil)
        DB.FirstPlace(nil)
        DB.Relay()
        DB.FadeBack()
    end
end

local function settle() Daylight.AfterCombat(follow, "druid.follow") end

local listening = false
local function listen()
    if listening then return end

    -- The frame is built a moment after it stands in.

    listening = Daylight.OnStandIn(function() C_Timer.After(0, settle) end)
end

-- After each of Daylight UI's layouts: the attached stack on PenUltimate UI's Player, then every shown row
-- dressed. A row the dressing cannot read is left (or given back) as Daylight UI draws it. A bar
-- that moved has its secret pieces sized again by Daylight UI's value pass.
function after()
    if select(2, DB.Placing()) then forget() end
    local moved, shown = false, {}
    for _, r in ipairs(on and DB.Rows() or {}) do
        if type(r) == "table" and r.on == true then
            if usable(r) then
                shown[#shown + 1] = r
            elseif cells[r] and cells[r].shown then
                release(cells[r], true)
            end
        end
    end
    local holder = DB.Holder()
    short = holder and slack(shown) or 0
    if short > 0 then holder:SetHeight(math.max(1, holder:GetHeight() - short)) end
    if hang() then return end
    if told then told() end
    if not on then return end
    shells(tidy(shown))
    for _, r in ipairs(shown) do moved = paintRow(r, true) or moved end
    if moved then DB.Values() end
end

ns.Links.Section("druidBars", "power", { "wellColor", "wellAlpha", "fillAlpha" })
ns.Links.Section("druidBars", "edges", { "edgeAlpha", "edgeSize", "glowAlpha", "shadowAlpha" })

-- The settings' schema, stored as druidBars.schema. 1: the settings Global appearance has are
-- PenUltimate UI's to default (Links.Settle). Run at each Apply and before the page writes a setting.
D.SCHEMA = 1

function D.Migrate(t)
    t = t or ns.Links.Module("druidBars")
    if not t then return end
    local v = rawget(t, "schema")
    local had = type(v) == "number" and not secret(v) and v >= D.SCHEMA
    ns.Links.Settle("druidBars", t, not had)
    if not had then rawset(t, "schema", D.SCHEMA) end
end

-- Turns the dressing on or off from the switches, and repaints on a setting change. Each turn
-- runs Daylight UI's layout once, so its paint comes first and PenUltimate UI's follows.
function D.Apply()
    D.Migrate()
    listen()
    settle()
    local want = ns.ModuleOn("druidBars") and DB.Available()
    if want then
        on = true
        DB.After(after)
        DB.AfterValues(inkNew)
        DB.Relayout()
    elseif on then
        on = false
        for _, c in pairs(cells) do Daylight.Run(release, c, false) end
        DB.Relayout()
    end
end
