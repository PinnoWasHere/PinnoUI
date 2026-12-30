-- The Windows page's two previews (docs/tasks/windows-one-look.yaml; exact by D17, D18): a sample window that
-- shows every shared control, and the quest tracker with its card. Each part is made and painted by the
-- builder that dresses the live one (Windows.Kit), on frames of the preview's own, in the look the saved
-- settings give now. Words, icons and places are the sample's: Daylight UI's windows keep their own. Nothing
-- here reads a live window, hears an event or takes a click.

local _, ns = ...
if not ns.ready then return end

local Render, Style, Layout, Geometry, Media, Passage = ns.Render, ns.Style, ns.Layout, ns.Geometry, ns.Media, ns.Passage
local Daylight, ChatField, WPv = ns.Daylight, ns.ChatField, ns.WorkspacePreview
local K, WC, Art = ns.Windows.Kit, ns.WindowControls, ns.ControlArt

local WP = {}
ns.WindowPreview = WP

-- The sample window, px at scale 1, and the tracker sample, UI units at the tracker's scale. The tracker's height follows its
-- text (trackerPlaces).
WP.WINDOW = { w = 414, h = 572 }
WP.TRACKER = { w = 250, gap = 12, card = 220 }

-- The look the saved settings give now, on or off.
function WP.Values()
    local _, class = UnitClass("player")
    if ns.Windows.Secret(class) then class = nil end
    return Style.WindowValues(function(key) return ns.Get("windows." .. key) end, class)
end

local TEXT, DIM = Style.PANEL.text, Style.PANEL.dim

-- == Parts ==
--
-- P.<part>(frame, state) makes a part on frame and returns its painter, paint(v), v a look. state is what a
-- live piece would hold (picked, hot, a quality).

local P = {}
WP.Parts = P

function P.shell(f, state)
    local b = K.MakeShell(f)
    b.shell = "general"
    if state then state.shell = b end
    return function(v)
        v = state and state.tracker and v.tracker or v
        K.PaintShell(b, v)
        if state and state.band then K.LayBand(f, b, v, -Geometry.Px(f, state.band)) end
    end
end

-- How far more part f stands in from its body's left and top (state.x, state.y px off) to start inside the border of v.
local function inset(f, state, v)
    return K.Inset(f, v, Geometry.Px(f, state.x or 0)), K.Inset(f, v, Geometry.Px(f, state.y or 0))
end

-- A line across f, at its top, bottom or left, in layer key. state.under: it lies under its body's border.
local function line(place)
    return function(f, state)
        local t = Render.Solid(f, state.layer or "ARTWORK", state.sub or 0)
        return function(v)
            local l = (state.tracker and v.tracker or v)[state.key]
            if state.color then l = { color = state.color(v), alpha = l.alpha, size = l.size } end
            t:ClearAllPoints()
            place(t, f, Geometry.Px(f, math.max(l.size or 0, 0.01)), state.under and select(2, inset(f, state, v)) or 0)
            K.OwnPaint(t, l)
        end
    end
end

P.top = line(function(t, f, d, down)
    t:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -down)
    t:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -down)
    t:SetHeight(d)
end)
P.bottom = line(function(t, f, d)
    t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    t:SetHeight(d)
end)
P.left = line(function(t, f, d)
    t:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    t:SetWidth(d)
end)

-- The whole of f in layer key.
function P.fill(f, state)
    local t = Render.Solid(f, "BACKGROUND", state.sub or 0)
    t:SetAllPoints(f)
    return function(v) K.OwnPaint(t, v[state.key]) end
end

-- The tracker header's tint: the whole of f inside the body's border.
function P.tint(f, state)
    local t = Render.Solid(f, "BACKGROUND", 0)
    return function(v)
        local x, y = inset(f, state, v.tracker)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
        t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -x, 0)
        K.OwnPaint(t, v.header)
    end
end

-- The tag behind the name state.fs, in layer state.key of the tracker's look; state.plain(): the name's color with none. state.drawn: the
-- look it wears, nil once the name was placed again.
function P.zoneTag(f, state)
    local o = Render.Placard(f, "BACKGROUND", 0)
    return function(v)
        local z, was = v.tracker[state.key], state.drawn
        local c = z.color
        if was and was[1] == z.alpha and was[2] == c[1] and was[3] == c[2] and was[4] == c[3] then return end
        local on = K.Tracker.ZoneTag(o, state.fs, select(2, state.fs:GetFont()), z)
        if not on then Render.TextColor(state.fs, state.plain()) end
        state.drawn = (on or z.alpha <= 0) and { z.alpha, c[1], c[2], c[3] } or nil
    end
end

-- The block in the corner of body state.body down to under the heading state.fs, in layer state.key, as Windows.lua's LX.PaintTitle draws it.
function P.titleTag(f, state)
    local cell = Render.Cell(f, "BACKGROUND", 1)
    return function(v)
        local look, fs, body, C = v.tracker[state.key], state.fs, state.body, Style.COMIC
        local on = look.alpha > 0
        local down = Geometry.Px(f, Layout.Px(2, state.scale))
        Render.TextColor(fs, on and Style.Letters(look.color) or state.plain())
        fs:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -down)
        if not on then return Render.CellAway(cell) end
        local px, edge = Geometry.Px(f, 1), K.Inset(body, v.tracker, 0)
        local pad = C.tag.pad * px
        local foot = Geometry.Px(f, state.y) + down + fs:GetHeight()
        local H = foot + pad / 2 - edge
        local lean = H * C.tag.lean
        local W = Geometry.Px(f, state.x) + fs:GetStringWidth() + pad + lean - edge
        cell.box:ClearAllPoints()
        cell.box:SetPoint("TOPLEFT", body, "TOPLEFT", edge, -edge)
        cell.box:SetSize(W, H)
        fs:SetPoint("TOPLEFT", f, "TOPLEFT", 0, K.TitleUp(H, foot - fs:GetHeight() / 2 - edge, px) - down)
        Render.CellPaint(cell, W / px, H / px, lean / px, "corner", look, { color = C.ink, alpha = look.alpha, size = C.tag.line })
    end
end

-- One of Daylight UI's own marks in the tracker. state: mark, its name; rests, for one that shows under the pointer alone, whose quest has
-- its symbol instead (TrackerLook.lua).
function P.mark(f, state)
    local t = Render.Solid(f, "ARTWORK", 0)
    t:SetAllPoints(f)
    return function(v)
        if state.rests then
            if not Style.TRACKER.mark then return t:Hide() end
            local art = Daylight.Windows.Quests.Symbol({ id = 0, state = "active" })
            if art then Render.GameArt(t, art) end
            t:SetShown(art ~= nil)
            return t:SetAlpha(v.tracker.mark.alpha)
        end
        local file, c = Daylight.Windows.Quests.Mark(state.mark)
        t:SetShown(file ~= nil)
        if not file then return end
        t:SetTexture(file)
        Render.Paint(t, c or TEXT, 1)
    end
end

-- The mark of the tracked quest, on the frame of its row: from state.up units over the row's top to state.foot under it, of state.h in all,
-- its title state.fs, in the color of heading state.key.
function P.tracked(f, state)
    local function layer(up)
        local g = CreateFrame("Frame", nil, f)
        g:EnableMouse(false)
        g:SetAllPoints(f)
        g:SetFrameLevel(f:GetFrameLevel() + up)
        return g
    end
    local o = { plate = Render.Strip(layer(0)), pointer = Render.Pointer(layer(8)) }
    return function(v)
        local way = v.tracked
        local on = way == "plate" or v.tracker.point.size > 0
        for name, m in pairs(o) do Passage.Frame(m.host, on and name == way) end
        if not on then return end
        local unit = f:GetHeight() / state.h
        K.Tracker.Mark.Lay(o[way], way, f, -state.up * unit, state.foot * unit, select(2, state.fs:GetFont()), v.tracker[state.key].color, v.tracker, 0)
    end
end

-- state: main (the primary action), hot (under the pointer).
function P.button(f, state)
    f.main, f.IsEnabled = state.main, function() return true end
    local o = K.MakeButton(f)
    o.over = state.hot
    return function(v) K.PaintButton(f, o, v) end
end

function P.search(f, state)
    local o = K.Ground(f, function() end)
    o:SetAllPoints(f)
    if state.icon then
        o.icon = state.icon
        o.icon:SetTexture(Daylight.SearchIcon())
        Render.Paint(o.icon, DIM, 1)
    end
    K.MakeSearch(f, o)
    o.light = state.hot and 1 or 0
    ChatField.Turn(o.m, state.focus == true, false)
    return function(v) K.PaintSearch(o, v) end
end

-- state: text, its word; picked; sealed, for one that switches something.
function P.chip(f, state)
    f.fill, f.glow, f.text = state.picked and 1 or 0, 0, state.text
    local o = K.MakeChip(f)
    o.sealed = state.sealed
    local function word(b, _, shift)
        b.text:ClearAllPoints()
        b.text:SetPoint("CENTER", b, "CENTER", shift, 0)
    end
    return function(v) K.PaintChip(f, o, v, word) end
end

-- An item tile and the rarity edge round its icon. state: icon, quality, hot.
function P.tile(f, state)
    local o, ring = K.MakeTile(f), Render.Outline(f, "OVERLAY", 1)
    o.hot = state.hot
    return function(v)
        K.PaintHousing(f, o, v)
        local r = v.rarity
        Render.OutlinePaint(ring, state.icon, WP.Quality(state.quality) or r.color, r.alpha, r.size)
    end
end

-- A bag slot. state: quality (nil: empty), hot.
function P.slot(f, state)
    local rec = K.MakeSlot(f, { lit = state.hot })
    return function(v)
        rec.p.color = state.quality and WP.Quality(state.quality) or nil
        K.LaySlot(rec, f, v)
        K.PaintSlot(rec, v)
    end
end

-- A spell icon's background. state: icon.
function P.spell(f, state)
    local t = Render.Solid(f, "BACKGROUND", 0)
    return function(v) K.PaintIcon(t, f, state.icon, v) end
end

-- A list row. state: picked, hot.
function P.row(f, state)
    local t = Render.Solid(f, "BACKGROUND", 1)
    t:SetAllPoints(f)
    t:Hide()
    local edge = state.picked and Render.Solid(f, "BORDER", 1)
    if edge then
        edge:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        edge:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    end
    return function(v)
        if edge then
            edge:SetWidth(Geometry.Px(f, math.max(v.edge.size, 0.01)))
            K.OwnPaint(edge, v.edge)
        end
        if edge or state.hot then K.OwnPaint(t, edge and v.wash or v.hover) end
    end
end

-- A progress bar as Daylight UI makes its windows' (Daylight.Windows.BarArt): a pill, or the bar textures picked on
-- General, cut to its round ends. state: share, how full.
function P.bar(f, state)
    local art = Daylight.Windows.BarArt()
    local over = CreateFrame("Frame", nil, f)       -- the filled part's place
    over:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    over:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)

    local function pill(layer, at)
        local t = Render.Solid(f, layer, 0)
        t:SetAllPoints(at)
        if art then Render.Slice(t, art.round, art.slice) end
        return t
    end
    local function capped(layer, at)
        local t = Render.Solid(f, layer, 1)
        t:SetAllPoints(at)
        t.caps = Render.Caps(f, t, at, art.left, art.right)
        t:Hide()
        return t
    end
    local track, fill = pill("BACKGROUND", f), pill("ARTWORK", over)
    local back, grain
    return function(v)
        art = Daylight.Windows.BarArt()
        over:SetWidth(math.max(0.01, f:GetWidth() * state.share))
        if art and art.back and not back then back = capped("BACKGROUND", f) end
        if art and art.fill and not grain then grain = capped("ARTWORK", over) end

        -- Daylight UI sizes the caps in a walk that ends at a missing fill texture (capSize, Widgets.lua
        -- 2965-2972), so a background picked alone has caps of no size.

        for _, t in ipairs(grain and { grain, back } or {}) do
            for _, m in ipairs(t.caps) do m:SetSize(f:GetHeight(), f:GetHeight()) end
        end

        local textured = art and art.back
        if textured then
            back:SetTexture(art.back)
            K.OwnPaint(back, v.track)
            track:Hide()
        else
            if back then back:Hide() end
            K.OwnPaint(track, v.track)
        end

        local a = v.fill.alpha
        Render.PaintPair(fill, v.fill.pair[2], v.fill.pair[1], a)
        if grain then
            grain:SetTexture(art and (art.shade or art.fill) or nil)
            grain:SetBlendMode(art and art.shade and "BLEND" or "MOD")

            -- The client draws a MOD texture at full strength whatever its alpha, so at 0 it is hidden.

            grain:SetAlpha(art and art.shade and a or 1)
            grain:SetShown(art ~= nil and art.fill ~= nil and a > 0)
        end
    end
end

-- A tracker objective's progress bar, in the bar texture and background the player picked for it. state: share. Plain
-- textures: the client misplaces a status bar's fill until it has drawn it, and the fit would measure that.
function P.objective(f, state)
    local back, fill = Render.Solid(f, "BACKGROUND", 0), Render.Solid(f, "ARTWORK", 0)
    back:SetAllPoints(f)
    fill:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    fill:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    return function(v)
        local art = Daylight.Windows.Quests.BarArt()
        fill:SetWidth(math.max(0.01, f:GetWidth() * state.share))
        fill:SetTexCoord(0, state.share, 0, 1)
        if art and art.fill then fill:SetTexture(art.fill) end
        if art and art.back then back:SetTexture(art.back) end
        Render.PaintPair(fill, v.fill.pair[2], v.fill.pair[1], v.fill.alpha)
        K.OwnPaint(back, v.track)
    end
end

-- A quest's tag: a box that leans left at its foot, as Daylight UI cuts it (Look.lua 121-150), one strip a
-- physical px high. The cut is its authored units snapped once, at the px a unit takes (state.scale; without it,
-- the frame's own), with Pixel.Snap's epsilon.
local TAG_CUT = 13 * 0.3

function P.tag(f, state)
    local rows = {}
    return function(v)
        local px, h, w = Geometry.Px(f, 1), select(2, Geometry.SizePx(f)), f:GetWidth()
        local cut = Geometry.Snap(TAG_CUT * (state.scale or 1 / px) + 0.001)
        for i = 1, math.max(h, #rows) do
            local t = rows[i] or Render.Solid(f, "BACKGROUND", 0)
            rows[i] = t
            if i <= h then
                local x = cut * (1 - (i - 0.5) / h) * px
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(i - 1) * px)
                t:SetSize(math.max(px, w - cut * px), px)
                K.OwnPaint(t, v.tracker.chip)
            else
                t:Hide()
            end
        end
    end
end

-- One of Daylight UI's controls in PinnoUI's art (WindowControls.lua), at the sample's scale, where a px is a UI unit.
-- state: what its record holds (on, held, over, open, picked, align), and text, its word.
local seen = {}                                     -- the look last asked for, its WC.Look and each kind's stamp

local function stampOf(v, kind)
    if seen.v ~= v then seen.v, seen.look, seen.stamps = v, WC.Look(v), {} end
    seen.stamps[kind] = seen.stamps[kind] or WC.Stamp(v, kind)
    return seen.stamps[kind]
end

local function control(kind, before)
    return function(f, state)
        local r = WC.Record(f, before and Render.Solid(f, "BACKGROUND", 0) or f)
        r.align = state.align
        r.live, r.value, r.held, r.over, r.open, r.picked = true, state.on, state.held, state.over, state.open, state.picked
        r.seals, r.from, r.till = true, 12, 30      -- a list to pick from; Daylight UI's places for a row's words (makeRow)
        r.drawn.core, r.drawn.grow = state.on and 1 or 0, (state.over or state.held) and 1 or 0
        local drawn, at
        return function(v)
            local stamp = stampOf(v, kind)
            local w, h = f:GetSize()
            local place = table.concat({ state.scale, w, h, Geometry.Px(f, 1) }, ":")
            if drawn == stamp and at == place then return end
            drawn, at = stamp, place
            r.scale, r.text = state.scale / Art.PX, state.text
            if before then before(f, state, r) end
            WC.Paint(kind, r, seen.look)
        end
    end
end

P.switch, P.entry, P.dropdown, P.listRow, P.iconTab = control("switch"), control("entry"), control("dropdown"), control("row"), control("icon")

-- state: share, how far along the handle is. The region it lies on stands in for the client's knob.
P.slider = control("slider", function(f, state, r)
    local side = Geometry.Px(f, 2 * Layout.Px(Style.KIT.trackInset, r.scale))
    r.wide, r.high = f:GetSize()
    r.at:SetAlpha(0)
    r.at:SetSize(side, side)
    r.at:ClearAllPoints()
    r.at:SetPoint("LEFT", f, "LEFT", (r.wide - side) * state.share, 0)
end)

-- A stat box of the Character window, its title's foot state.head down (WindowCharacter.lua).
function P.statBox(f, state)
    local function piece(sub) return Render.Solid(f, "BACKGROUND", sub) end
    local edge, fill, title, rule = piece(0), piece(1), piece(2), piece(3)
    edge:SetAllPoints(f)
    return function(v)
        local d = Geometry.Px(f, v.boxEdge.size)
        local foot = Geometry.Px(f, Layout.Px(state.head, state.scale))
        for _, t in ipairs({ fill, title, rule }) do t:ClearAllPoints() end
        fill:SetPoint("TOPLEFT", f, "TOPLEFT", d, -d)
        fill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -d, d)
        title:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
        title:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -d, -foot)
        rule:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, 0)
        rule:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, 0)
        rule:SetHeight(math.max(d, Geometry.Px(f, 0.01)))
        K.OwnPaint(edge, v.boxEdge)
        K.OwnPaint(fill, v.strip)
        K.OwnPaint(title, v.stripHead)
        K.OwnPaint(rule, v.boxEdge)
    end
end

-- An empty gear slot: its picture under the well.
function P.emptySlot(f)
    local t = Render.Solid(f, "OVERLAY", 0)
    t:SetAllPoints(f)
    return function(v) K.OwnPaint(t, v.emptySlot) end
end

function P.quietText(fs)
    return function(v) Render.TextColor(fs, v.quietText.color, K.Shown(v.quietText)) end
end

function P.dots(f)
    local t = Render.Solid(f, "BACKGROUND", 0)
    t:SetAllPoints(f)
    t:SetTexture(Media.COMIC.corner)
    return function(v) K.OwnPaint(t, v.stage) end
end

-- A scrollbar at its top, its handle state.share of it.
function P.scrollbar(f, state)
    local track, handle = Render.Solid(f, "BACKGROUND", 0), Render.Solid(f, "ARTWORK", 0)
    track:SetPoint("TOP", f, "TOP", 0, 0)
    track:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
    return function(v)
        local wide = Layout.Px(v.scroll.size, state.scale)
        local inset = math.min(WC.SCROLL.inset, math.floor(wide / 3))
        track:SetWidth(Geometry.Px(f, math.max(1, wide)))
        handle:ClearAllPoints()
        handle:SetPoint("TOP", f, "TOP", 0, -Geometry.Px(f, inset))
        handle:SetSize(Geometry.Px(f, math.max(1, wide - 2 * inset)), f:GetHeight() * state.share)
        K.OwnPaint(track, v.scrollTrack)
        K.OwnPaint(handle, v.scroll)
    end
end

-- An open list's box, as Shells.lua draws the live one.
local SQUARE = { border = true, back = true, corner = 0 }

function P.list(f)
    local box, drawn = Render.Box(f), nil
    return function(v)
        local stamp = stampOf(v, "row") .. Geometry.Px(f, 1)
        if drawn == stamp then return end
        drawn = stamp
        local l = WC.ListLook(v)
        Render.BoxLay(box, SQUARE, l.border)
        Render.BoxFill(box, SQUARE, l.body.color, l.body.alpha, l.shadow, l.border)
        Render.BoxEdge(box, l.border.color, l.border.alpha)
    end
end

-- The game's color for item quality q, as Daylight UI draws an item's edge in it.
function WP.Quality(q)
    local C = rawget(_G, "C_Item")
    if q == nil or type(C) ~= "table" or type(C.GetItemQualityColor) ~= "function" then return nil end
    local r, g, b = C.GetItemQualityColor(q)
    return r and { r, g, b } or nil
end

-- == A sample ==
--
-- A sample is a root frame, its parts ({ frame, x, y, w, h, paint }) and its words. Everything is placed in
-- whole px at the scale it is drawn at.

local function newSample(world)
    local S = { root = CreateFrame("Frame", nil, world), parts = {}, words = {} }
    S.root:EnableMouse(false)

    -- A part on a frame of its own; on: the part it stands on (nil: the sample's root). Its k, the scale it and what stands on it are drawn
    -- at next to the sample's, is its owner's unless it is given one.
    function S.Part(name, x, y, w, h, state, on)
        local f = CreateFrame("Frame", nil, on and on.frame or S.root)
        f:EnableMouse(false)
        local p = { frame = f, x = x, y = y, w = w, h = h, on = on, name = name, state = state }
        S.parts[#S.parts + 1] = p
        if name then
            if state and state.pic then
                state.icon = Render.Icon(f)
                Render.SetIcon(state.icon, state.pic)
            end
            p.paint = P[name](f, state or {})
        end
        return p
    end

    local function scale(p) return p and (p.k or scale(p.on)) or 1 end

    -- A word at x, y in part p. px: its size, or the kind of text it is in the look. at: the point it hangs from ("LEFT":
    -- centered down the part; "CHIP": where its part puts it). The word's record: room, the px it is cut at.
    function S.Word(p, text, x, y, px, color, at)
        local fs = Render.Text(p.frame, nil, color or TEXT)
        fs:SetText(text)
        local word = { fs = fs, part = p, on = p.frame, x = x, y = y, px = px or 12, at = at or "TOPLEFT" }
        S.words[#S.words + 1] = word
        return word
    end

    -- Everything in its place at local scale s, its text as look has it (trackerText; nil: General's font). What it was
    -- placed at already is let be.
    local placed

    local function place(w, h, s, look)
        local font = look and look.font or Media.GENERAL
        local at = table.concat({ s, Geometry.Px(S.root, 1), tostring(Media.FontFile(font)), look and look.stamp or "" }, ":")
        if placed == at then return end
        placed = nil
        if look then S.Flow(look) end
        local function px(n, k) return Layout.Px(n, s * (k or 1)) end
        S.root:SetSize(Geometry.Px(S.root, px(w)), Geometry.Px(S.root, px(h)))
        for _, p in ipairs(S.parts) do
            local f = p.frame
            f:ClearAllPoints()
            local on, k = scale(p.on), scale(p)
            local x, y = px(p.x, on), px(p.y, on)
            f:SetPoint("TOPLEFT", p.on and p.on.frame or S.root, "TOPLEFT", Geometry.Px(f, x), -Geometry.Px(f, y))
            f:SetSize(Geometry.Px(f, px(p.x * on + p.w * k) - x), Geometry.Px(f, px(p.y * on + p.h * k) - y))
            if p.state then p.state.scale, p.state.x, p.state.y = s * k, x, y end
            if p.state and p.state.down then p.state.band = px(p.state.down) end
            local icon = p.state and p.state.pic and p.state.icon
            if icon then
                local d = Geometry.Px(f, px(p.state.inset or 0))
                local side = f:GetHeight() - 2 * d
                icon:ClearAllPoints()
                icon:SetPoint("TOPLEFT", f, "TOPLEFT", d, -d)
                icon:SetSize(side, side)
            end
        end
        for _, t in ipairs(S.words) do
            local k = scale(t.part)
            Render.Font(t.fs, t.face or font, px(type(t.px) == "string" and look[t.px] * look.scale * (t.by or 1) or t.px, k))
            if t.room then
                t.fs:SetWordWrap(false)
                t.fs:SetJustifyH("LEFT")
                t.fs:SetWidth(Geometry.Px(t.on, px(t.room, k)))
            end
            if t.at ~= "CHIP" then
                t.fs:ClearAllPoints()
                t.fs:SetPoint(t.at, t.on, t.at, Geometry.Px(t.on, px(t.x, k)), -Geometry.Px(t.on, px(t.y, k)))
            end
        end
        placed = at
    end

    function S.Draw(w, h, s, v, look)
        place(w, h, s, look)
        if S.Ink then S.Ink(v) end                   -- a font set in place puts the string's first color back
        if S.Tail then S.Tail(s) end
        WPv.Place(S.root, world, Layout.Px(w, s), Layout.Px(h, s))
        for _, p in ipairs(S.parts) do if p.paint then p.paint(v) end end
        S.root:Show()
    end
    return S
end

-- == The sample window ==

local function makeWindow(world)
    local S = newSample(world)
    local W, H = WP.WINDOW.w, WP.WINDOW.h
    local sword, dagger, bow = Media.WEAPON_SAMPLE.main, Media.WEAPON_SAMPLE.off, Media.WEAPON_SAMPLE.ranged
    local aura = Media.AURA_SAMPLE

    -- The header's tint ends at its rule (down).

    local win = S.Part("shell", 0, 0, W, H, { down = 34 })
    S.Word(win, "Professions", 14, 10, 15)
    S.Part("top", 6, 2, W - 12, 32, { key = "topLine", sub = 1, under = true }, win)
    S.Part("top", 10, 34, W - 20, 6, { key = "rule" }, win)

    for i, name in ipairs({ "Recipes", "Items", "Skills" }) do
        local t = S.Part(i == 1 and "bottom" or nil, 12 + (i - 1) * 80, 40, 74, 24, { key = "tab" }, win)
        S.Word(t, name, 0, 0, 12, i == 1 and TEXT or DIM, "CENTER")
    end
    for i, pic in ipairs({ sword, dagger }) do
        S.Part("iconTab", 274 + (i - 1) * 32, 38, 26, 26, { pic = pic, inset = 3, picked = i == 1, over = i == 2 }, win)
    end

    -- A typing box at rest, under the pointer and typed in.

    for i, it in ipairs({ { "Search", {} }, { "Search", { hot = true } }, { "Linen", { focus = true } } }) do
        it[2].pic, it[2].inset = 134400, 6
        S.Word(S.Part("search", 12 + (i - 1) * 86, 74, 78, 24, it[2], win), it[1], 23, 0, 12, i == 3 and TEXT or DIM, "LEFT")
    end

    -- Two of a set to pick from, and one that switches something.

    for i, it in ipairs({ { "Weapons", 60, true }, { "Armor", 48 }, { "Usable", 64, true, true } }) do
        local c = S.Part(nil, ({ 12, 76, 130 })[i], 104, it[2], 20, nil, win)
        c.state = { picked = it[3], sealed = it[4], text = S.Word(c, it[1], 0, 0, 11, it[3] and TEXT or DIM, "CHIP").fs }
        c.name, c.paint = "chip", P.chip(c.frame, c.state)
    end

    local function section(name, y)
        S.Word(S.Part("bottom", 12, y, 250, 18, { key = "section" }, win), name, 0, 1, 12, DIM)
    end
    section("Reagents", 130)
    for i, it in ipairs({ { "Iron Sword", sword, 2 }, { "Fine Dagger", dagger, 3, true } }) do
        local t = S.Part("tile", 12 + (i - 1) * 129, 154, 121, 34, { pic = it[2], inset = 5, quality = it[3], hot = it[4] }, win)
        S.Word(t, it[1], 37, 0, 11, TEXT, "LEFT")
    end
    section("Recipes", 192)
    for i, name in ipairs({ "Selected recipe", "Recipe under the pointer", "Another recipe" }) do
        local r = S.Part("row", 12, 214 + (i - 1) * 21, 250, 20, { picked = i == 1, hot = i == 2 }, win)
        S.Word(r, name, 10, 0, 12, i == 3 and DIM or TEXT, "LEFT")
    end
    S.Word(S.Part(nil, 12, 282, 250, 14, nil, win), "Blacksmithing 195 / 300", 0, 0, 11, DIM)
    S.Part("bar", 12, 302, 250, K.OBJ_BAR, { share = 0.65 }, win)

    local pane = S.Part("fill", 274, 74, 128, 236, { key = "side" }, win)
    S.Part("left", 0, 0, 128, 236, { key = "section", layer = "BORDER" }, pane)
    local function category(name, y, color)
        S.Word(S.Part("bottom", 10, y, 108, 18, { key = "groupRule", color = color }, pane), name, 0, 1, 11, DIM)
    end
    category("Recent", 6, Style.Accent)
    for i, it in ipairs({ { sword, 2 }, { dagger, 3 }, { bow, 4 }, { dagger, 2, true }, {}, {}, {}, {} }) do
        S.Part("slot", 10 + ((i - 1) % 4) * 28, 30 + math.floor((i - 1) / 4) * 28, 24, 24,
            { pic = it[1], quality = it[2], hot = it[3], inset = it[1] and 2 }, pane)
    end
    category("Quest items (folded)", 90)
    S.Word(S.Part("bottom", 10, 122, 108, 18, { key = "section" }, pane), "Spells", 0, 1, 11, DIM)
    for i, pic in ipairs({ aura.fortitude, aura.renew, aura.frost }) do
        S.Part("spell", 13 + (i - 1) * 36, 150, 26, 26, { pic = pic }, pane)
    end

    section("Settings", 320)
    for i, it in ipairs({ { 0.6, "60" }, { 0.35, "35", true } }) do
        local y = 344 + (i - 1) * 26
        S.Part("slider", 12, y, 196, 22, { share = it[1], held = it[3] }, win)
        local number = S.Part("entry", 216, y, 46, 22, {}, win)
        number.state.text = S.Word(number, it[2], 0, 0, 14, nil, "RIGHT").fs
    end
    S.Word(S.Part("dropdown", 12, 400, 150, 26, { open = true }, win), "Picked choice", 12, 0, 12, TEXT, "LEFT")
    S.Part("switch", 184, 405, 16, 16, { on = true }, win)
    S.Part("switch", 214, 405, 16, 16, {}, win)
    S.Part("switch", 244, 405, 16, 16, { over = true }, win)
    local list = S.Part("list", 274, 344, 128, 86, {}, win)
    for i, name in ipairs({ "Picked choice", "Under the pointer", "Another choice" }) do
        local r = S.Part("listRow", 0, 4 + (i - 1) * 26, 128, 26, { picked = i == 1, over = i == 2 }, list)
        r.state.text = S.Word(r, name, 0, 0, 11, nil, "CHIP").fs
        r.state.text:SetWordWrap(false)
        r.state.text:SetJustifyH("LEFT")
    end

    section("Character", 438)
    local box = S.Part("statBox", 12, 462, 170, 54, { head = 24 }, win)
    S.Word(box, "Attributes", 10, 5, 12)
    S.Word(box, "Strength", 10, 32, 11)
    S.Word(box, "300", -10, 32, 11, nil, "TOPRIGHT")
    S.Part("emptySlot", 198, 462, 34, 34, { pic = bow }, win)
    local missing = S.Part(nil, 198, 500, 60, 14, nil, win)
    missing.paint = P.quietText(S.Word(missing, "Empty", 0, 0, 11).fs)
    S.Part("dots", 274, 462, 84, 54, nil, win)
    S.Part("left", 360, 462, 8, 54, { key = "stroke" }, win)
    S.Part("scrollbar", 382, 462, 20, 54, { share = 0.5 }, win)

    S.Part("top", 10, 522, W - 20, 6, { key = "footer" }, win)
    for _, b in ipairs({ { "Create", 12, 104, true }, { "Create all", 124, 104, false, true }, { "Close", 312, 90 } }) do
        local p = S.Part("button", b[2], 534, b[3], 26, { main = b[4], hot = b[5] }, win)
        S.Word(p, b[1], 0, 0, 12, TEXT, "CENTER")
    end
    return S
end

-- == The quest tracker and its card ==
--
-- In UI units at the live tracker's scale, in the places Daylight UI's layout gives them (DaylightUI_Quests/Layout.lua 11-37, Rows.lua).

-- The tracker's text as Daylight UI's Quests settings have it: its font (Media's key) and each kind's size, and the card's; scale: General's
-- text scale on them all. stamp: what the places depend on.
local SIZES = { header = 12, title = 12, objective = 11, zone = 10 }
local CARD = { title = 18, head = 15, text = 13 }
local Q = Daylight.Windows.Quests

-- The sample's headings: the one over its quests, then one of each other kind this game's list has, folded.
local HEADS = { { "Quests", "3/40", key = "quests" }, { "Campaign", "2", key = "campaign", retail = true },
    { "World Quests", "1", key = "world", retail = true }, { "Bonus Objectives", "1", key = "bonus", retail = true },
    { "Achievements", "2", key = "other" } }
for i = #HEADS, 1, -1 do if HEADS[i].retail and not Daylight.Retail() then table.remove(HEADS, i) end end
local LAYER_OF = { quests = "trackerQuests", campaign = "trackerCampaign", world = "trackerWorld", bonus = "trackerBonus", other = "trackerOther" }

local function trackerText()
    local font = Daylight.Setting("Quests", "media.font")
    if type(font) ~= "string" or font == Media.DAYLIGHT then font = Media.GENERAL end
    local out, stamp = { font = font, tag = 10, scale = Daylight.Banners.TextScale() }, {}
    for key, at in pairs(SIZES) do
        local v = Daylight.Setting("Quests", "sizes." .. key)
        out[key] = Geometry.Readable(v) and v or at
    end
    local card = Q.CardText() or CARD
    out.cardTitle, out.cardHead, out.cardText = card.title, card.head, card.text
    local side, top, foot = Q.BoxReach()
    out.side, out.top, out.foot = side or 8, top or 0, foot or 6
    out.live, out.card = Q.Scales()
    out.tagged = Style.WindowPlain("trackerZoneAlpha", ns.Get("windows.trackerZoneAlpha"), ns.DEFAULTS.windows.trackerZoneAlpha) > 0
    for _, key in ipairs({ "header", "title", "objective", "zone", "scale", "cardTitle", "cardHead", "cardText", "side", "top", "foot", "live", "card" }) do
        stamp[#stamp + 1] = out[key]
    end
    stamp[#stamp + 1] = out.tagged and "tag" or "plain"
    out.tight = ns.IsOn("windows.trackerTight") and Style.TRACKER.tight or nil
    stamp[#stamp + 1] = out.tight and "tight" or "full"
    out.badged = {}
    for _, h in ipairs(HEADS) do
        local key = LAYER_OF[h.key]
        out.badged[h.key] = Style.WindowPlain(key .. "Alpha", ns.Get("windows." .. key .. "Alpha"), ns.DEFAULTS.windows[key .. "Alpha"]) > 0
        stamp[#stamp + 1] = out.badged[h.key] and "badge" or "plain"
    end
    out.stamp = table.concat(stamp, ":")
    return out
end

-- The sample's quests: title, objective, count, tag, progress, and how far the quest's level is from the player's.
local QUESTS = { { "The Defias Brotherhood", "Defias driven back", "45%", "elite", 0.45, over = 3 },
    { "Under the pointer", "Speak with Gryan Stoutmantle", "", over = 0 }, { "Westfall Stew", "Stringy Vulture Meat", "2/3", over = -4 } }

-- Daylight UI's rooms, and the most a hovered row's wash goes under its last line (Layout.lua 23-33, Rows.PlaceWash).
local ROOMS, WASH = { LEADING = 3, LINE_GAP = 1, HEADER_PAD = 3, HEADER_GAP = 6, ["QUEST_GAP.normal"] = 7 }, 5
local function roomsOf(look) return look.tight and look.tight.rooms or ROOMS end

-- The places for text look: each line is as tall as its own text. The body's height, the card's and the whole's.
local function trackerPlaces(look)
    local L = roomsOf(look)
    local GAP = L["QUEST_GAP.normal"]
    local function line(key) return look[key] * look.scale + L.LEADING end
    local out = { head = 2 + line("header") + L.HEADER_PAD, up = math.ceil(GAP / 2), rows = {}, card = {} }
    out.zone = look.top + out.head + 2 + L.HEADER_GAP
    local Z = look.tagged and (look.tight or Style.TRACKER.zone)
    out.zoneTop = Z and Z.top or 2
    local y = out.zone + out.zoneTop + line("zone") + (Z and Z.gap or 3)
    for i, q in ipairs(QUESTS) do
        local obj = line("title") + L.LINE_GAP
        local last = obj + line("objective")
        out.rows[i] = { y = y, obj = obj, bar = last + 3, wash = last + math.min(WASH, GAP - 1), h = last + (q[5] and 12 or 0) + GAP }
        y = y + out.rows[i].h
    end
    out.heads = { look.top }
    for i = 2, #HEADS do
        out.heads[i] = y + 6
        y = y + 6 + out.head + 2 + L.HEADER_GAP
    end
    out.body = y + look.foot
    local at = 12 + line("cardTitle")
    for i = 1, 2 do
        out.card[i] = { head = at + 6, text = at + 6 + line("cardHead") + 2 }
        at = out.card[i].text + line("cardText")
    end
    out.cardH = at + 12
    out.h = out.body + WP.TRACKER.gap + out.cardH * look.card / look.live
    return out
end

local function makeTracker(world)
    local S = newSample(world)
    local T = WP.TRACKER
    local body = S.Part("shell", 0, 0, T.w, 1, { tracker = true })
    local head = S.Part("tint", 0, 0, 1, 1, {}, body)
    local heads, corner, objX = {}, Style.TRACKER.corner, Style.TRACKER.mark and 18 or 24
    for i, h in ipairs(HEADS) do
        local p = S.Part(corner and i == 1 and "titleTag" or "zoneTag", 0, 0, 1, 1, { key = h.key, plain = K.Tracker.HeadInk, body = body.frame }, body)
        heads[i] = { part = p, name = S.Word(p, h[1], 0, 2, "header", TEXT), count = S.Word(p, h[2], -16, 2, "header", DIM, "TOPRIGHT"),
            chevron = S.Part("mark", 0, 3, 12, 12, { mark = "chevron" }, p),
            line = S.Part("top", 0, 0, 1, 6, { key = "rule", tracker = true, color = function(v) return v.tracker[h.key].color end }, p) }
        heads[i].name.face, p.state.fs = Style.TYPE.title.font, heads[i].name.fs
    end
    local zone = S.Part("zoneTag", 0, 0, 1, 1, { key = "zone", plain = function() return Style.TRACKER.quiet end }, body)
    local zoneWord, Z = S.Word(zone, "Westfall", 18, 2, "zone", DIM), Style.TRACKER.zone
    zone.state.fs = zoneWord.fs

    -- The first quest is the tracked one. A row's part is its wash, which starts half the gap over the row.

    local mark = S.Part("tracked", 0, 0, 1, 1, { key = "quests" }, body)
    local rows = {}
    for i, q in ipairs(QUESTS) do
        local r = S.Part("row", 0, 0, 1, 1, { hot = i == 2 }, body)
        r.frame:SetFrameLevel(mark.frame:GetFrameLevel() + 1)
        rows[i] = { part = r, title = S.Word(r, q[1], 18, 0, "title"), line = S.Word(r, q[2], objX, 0, "objective", DIM),
            count = S.Word(r, q[3], 0, 0, "objective", DIM, "TOPRIGHT") }
        rows[i].mark = S.Part("mark", 0, 0, 13, 13, { mark = "progress", rests = i ~= 2 }, r)
        if q[4] then
            rows[i].tag = S.Part("tag", 0, 0, 1, 13, {}, r)
            rows[i].word = S.Word(rows[i].tag, "", 0, 0, "tag", TEXT, "CENTER")
        end
        if q[5] then rows[i].bar = S.Part("objective", objX, 0, 1, 7, { share = q[5] }, r) end
    end

    mark.state.fs = rows[1].title.fs

    local card = S.Part("shell", 0, 0, T.card, 1, { tracker = true })
    local cardTitle, cards = S.Word(card, "Westfall Stew", 12, 12, "cardTitle"), {}
    for i, h in ipairs({ { "Objectives", "Stringy Vulture Meat 2/3" }, { "Rewards", "85 silver" } }) do
        local p = S.Part("bottom", 12, 0, T.card - 24, 1, { key = "section" }, card)
        cards[i] = { part = p, head = S.Word(p, h[1], 0, 0, "cardHead", DIM), text = S.Word(card, h[2], 12, 0, "cardText") }
    end

    -- The words as the live tracker writes them now.

    function S.Ink(v)
        local mine = UnitLevel("player")
        mine = Geometry.Readable(mine) and mine or 1
        local INK, levels = Style.TRACKER, v.levelTitles
        local plain = not levels and Daylight.Setting("Quests", "objColors") == "plain"
        for _, h in ipairs(heads) do Render.TextColor(h.count.fs, INK.quiet) end
        for i, r in ipairs(rows) do
            local q = QUESTS[i]
            local level = math.max(1, mine + q.over)
            r.title.fs:SetText(Q.TitleText(q[1], level))
            Render.TextColor(r.title.fs, levels and Q.TitleColor(level) or INK.title)
            Q.Word(r.line.fs, "objective", q[2])
            Q.Word(r.count.fs, "count", q[3])
            if plain then
                Render.TextColor(r.line.fs, INK.quiet)
                Render.TextColor(r.count.fs, INK.quiet)
            end
            if r.tag then
                local word, color = Q.Tag(q[4])
                r.tag.frame:SetShown(word ~= nil)
                r.word.fs:SetText(word or "")
                Render.TextColor(r.word.fs, color or TEXT)
            end
        end
        local _, pop = Q.CardText()
        Render.TextColor(cardTitle.fs, Q.TitleColor(math.max(1, mine + QUESTS[3].over)) or TEXT)
        for _, c in ipairs(cards) do Render.TextColor(c.head.fs, pop or DIM) end
    end

    function S.Flow(look)
        local at, wide, tight = trackerPlaces(look), T.w - 2 * look.side, look.tight
        local up = at.up
        zone.state.drawn = nil
        zoneWord.face, zoneWord.by = look.tagged and Style.TYPE.title.font or nil, look.tagged and (tight and tight.zone or Z.size) / ns.Player.REF / Z.units or 1
        body.h = at.body
        head.x, head.y, head.w, head.h = look.side, look.top, wide, at.head
        for i, h in ipairs(heads) do
            local on, B = look.badged[HEADS[i].key] and not (corner and i == 1), Style.TRACKER.badge
            local px = (on and (tight and tight.badge or B.size) or Style.TYPE.title.size * (tight and tight.title or 1)) / ns.Player.REF / Style.TRACKER.headUnits
            local size = look.header * look.scale * px
            h.part.x, h.part.y, h.part.w, h.part.h, h.part.state.drawn = look.side, at.heads[i], wide, at.head, nil
            h.name.by, h.name.x = px, on and size * (Z.high * Z.lean + Z.pad) + Z.lines.ink or 0
            h.chevron.x, h.middle = wide - 12, 2 + size / 2
            h.line.y, h.line.w = at.head, wide
        end
        zone.x, zone.y, zone.w, zoneWord.y = look.side, at.zone, wide, at.zoneTop
        local first, sits = at.rows[1], mark.state
        mark.x, mark.y, mark.w, mark.h = look.side, first.y, wide, first.h
        local gap = roomsOf(look)["QUEST_GAP.normal"]
        local over, under = K.Tracker.Mark.Reach(gap)
        sits.up, sits.foot, sits.h = over, first.h - gap + under, first.h
        for i, r in ipairs(rows) do
            local p = at.rows[i]
            r.part.x, r.part.y, r.part.w, r.part.h = look.side, p.y - up, wide, up + p.wash
            r.title.y, r.mark.y, r.line.y, r.count.y = up, up + 1, up + p.obj, up + p.obj
            r.line.room = wide - objX - 34
            if r.bar then r.bar.y, r.bar.w = up + p.bar, wide - objX end
            if r.tag then r.tag.y = up + math.floor((look.title + 3 - 13) / 2 + 0.5) end
        end
        card.k = look.card / look.live
        card.x, card.y, card.h = (T.w - T.card * card.k) / 2, at.body + T.gap, at.cardH
        for i, c in ipairs(cards) do
            c.part.y, c.part.h, c.text.y = at.card[i].head, at.card[i].text - at.card[i].head - 1, at.card[i].text
        end
    end

    -- A heading's line runs from its badge to its count, or on Forever under it. A tag follows its title's own end, as wide as its word
    -- (Look.lua boxWidth, Rows.lua paintTag).

    function S.Tail(s)
        for _, h in ipairs(corner and {} or heads) do
            local f, host = h.line.frame, h.part.frame
            local function px(n) return Geometry.Px(f, Layout.Px(n, s)) end
            local gap = Style.TRACKER.badge.gap
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", host, "TOPLEFT", px(2 * h.name.x + gap) + h.name.fs:GetStringWidth(), -px(h.middle))
            f:SetPoint("TOPRIGHT", host, "TOPRIGHT", -px(16 + gap) - h.count.fs:GetStringWidth(), -px(h.middle))
        end
        for _, r in ipairs(rows) do
            if r.tag then
                local f = r.tag.frame
                local function px(n) return Geometry.Px(f, Layout.Px(n, s)) end
                local room = r.part.frame:GetWidth() - px(18)
                local w = r.word.fs:GetStringWidth() + px(2 * 5) + px(TAG_CUT)
                f:SetWidth(w)
                f:SetPoint("TOPLEFT", r.part.frame, "TOPLEFT", px(18 + 5) + math.min(r.title.fs:GetStringWidth(), room - w - px(5)), -px(r.tag.y))
            end
        end
    end
    return S
end

-- == The specimens (Workspace.AddModule's tabs) ==

local samples = {}

-- size() answers the sample's width and height, and the text look it is drawn in.
local function specimen(id, make, size)
    -- The tracker's is drawn at the live one's scale, whatever the settings window's.

    local function unit(look)
        return look and Layout.PxPerUnit() * look.live / Layout.Scale(ns.Workspace.Window().p.frame) or 1
    end
    local function draw(world, _, _, s)
        local S = samples[id]
        if not S then
            S = make(world)
            samples[id] = S
        end
        local w, h, look = size()
        S.stamp = look and look.stamp
        S.Draw(w, h, s * unit(look), WP.Values(), look)
    end
    local function height(s)
        local _, h, look = size()
        return Layout.Px(h, s * unit(look)) + 2 * Layout.Px(WPv.COLUMN.inset, s)
    end
    return draw, height
end

WP.Window, WP.WindowPx = specimen("window", makeWindow, function() return WP.WINDOW.w, WP.WINDOW.h end)
function WP.TrackerSize()
    local look = trackerText()
    return WP.TRACKER.w, trackerPlaces(look).h, look
end

WP.Tracker, WP.TrackerPx = specimen("tracker", makeTracker, WP.TrackerSize)

-- Unlock mode and General can give the tracker or its card another scale while its page shows.
local watch
WPv.WhileOpen(function()
    watch = Layout.Watch(nil, function()
        local S = samples.tracker
        if S and S.root:IsVisible() and trackerText().stamp ~= S.stamp then WPv.Again("scale") end
    end)
end, function()
    Layout.Unwatch(watch)
    watch = nil
end)

-- The sample drawn as id ("window", "tracker"), or nil. Read only.
function WP.Sample(id) return samples[id] end

-- The card of the Shared look section that holds the settings of each kind of part the sample window draws.
local CARDS = {
    Window = { "shell" },
    ["Buttons and fields"] = { "search", "chip", "slider", "entry", "dropdown", "switch", "list", "button", "iconTab" },
    ["Items and rows"] = { "tile", "row", "slot", "spell" },
    Progress = { "bar" },
}

-- What a click on each part of the sample window opens (WorkspaceReveal.lua).
WP.PARTS = {}
for card, kinds in pairs(CARDS) do
    local on = {}
    for _, kind in ipairs(kinds) do on[kind] = true end
    WP.PARTS[#WP.PARTS + 1] = { to = { page = "windows", section = "general", row = card }, at = function(add)
        for _, p in ipairs(samples.window and samples.window.parts or {}) do
            if on[p.name] then add(p.frame) end
        end
    end }
end
