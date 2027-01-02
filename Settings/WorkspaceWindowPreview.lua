-- The previews of the Windows pages (exact by D17): a bag, for the look every window shares, a window for each page of one window's
-- settings, and the quest tracker with its card. Each part is made and painted by the
-- builder that dresses the live one (Windows.Kit), on frames of the preview's own, in the look the saved
-- settings give now. Words, icons and places are the sample's: Daylight UI's windows keep their own. Nothing
-- here reads a live window, hears an event or takes a click.

local _, ns = ...
if not ns.ready then return end

local Render, Style, Layout, Geometry, Media, Passage = ns.Render, ns.Style, ns.Layout, ns.Geometry, ns.Media, ns.Passage
local Daylight, WPv = ns.Daylight, ns.WorkspacePreview
local K = ns.Windows.Kit

local WP = {}
ns.WindowPreview = WP

-- The sample window, px at scale 1, and the tracker sample, UI units at the tracker's scale. The tracker's height follows its
-- text (trackerPlaces).
WP.WINDOW = { w = 370, h = 250 }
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

-- A line across f, at its top or bottom, in layer key. state.under: it lies under its body's border.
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

-- The block in the corner of body state.body down to under the words state.fs, as Windows.lua's LX.PaintTitle draws it. state.key: the
-- tracker's layer it is in, whose title bar comes with it (TrackerLook.lua's Look.Strip). With none it is a window's title, in the look
-- every title tag has.
function P.titleTag(f, state)
    local cell = Render.Cell(f, "BACKGROUND", 1)
    local strip = state.key and Render.Solid(state.body, "BACKGROUND", Render.GROUND.tint)
    return function(v)
        local fs, body, C = state.fs, state.body, Style.COMIC
        local shell = state.key and v.tracker or v
        local look = state.key and shell[state.key] or ns.Links.TitleTag()
        local on = look ~= nil and look.alpha > 0
        local down = Geometry.Px(f, Layout.Px(2, state.scale))
        Render.TextColor(fs, on and (look.text or Style.Letters(look.color)) or state.plain())
        fs:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -down)
        if strip and not (on and Style.TitleBar) then Render.TitleAway(strip) end
        if not on then return Render.CellAway(cell) end
        local px, edge = Geometry.Px(f, 1), K.Inset(body, shell, 0)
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
        if not (strip and Style.TitleBar) then return end
        strip:ClearAllPoints()
        strip:SetPoint("TOPLEFT", body, "TOPLEFT", edge, -edge)
        strip:SetPoint("TOPRIGHT", body, "TOPRIGHT", -edge, -edge)
        strip:SetHeight(H)
        K.TitleBar(strip, nil, Style.TitleBar, body, H, look.alpha)
        strip:Show()
    end
end

-- One of Daylight UI's own marks in the tracker. state: mark, its name; or quest, "active" or "ready", for the symbol of a quest in that
-- state (TrackerLook.lua).
function P.mark(f, state)
    local t = Render.Solid(f, "ARTWORK", 0)
    t:SetAllPoints(f)
    return function(v)
        if state.quest then
            if not Style.TRACKER.mark then return t:Hide() end
            local art = Daylight.Windows.Quests.Symbol({ id = 0, state = state.quest })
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

-- A bag slot. state: quality (nil: empty), hot.
function P.slot(f, state)
    local rec = K.MakeSlot(f, { lit = state.hot })
    return function(v)
        rec.p.color = state.quality and WP.Quality(state.quality) or nil
        K.LaySlot(rec, f, v)
        K.PaintSlot(rec, v)
    end
end

-- A list row. state: picked.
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
        if not edge then return end
        edge:SetWidth(Geometry.Px(f, math.max(v.edge.size, 0.01)))
        K.OwnPaint(edge, v.edge)
        K.OwnPaint(t, v.wash)
    end
end

-- A tab or a button: a leaning plate. state: lit, the picked tab or the main button.
function P.plate(f, state)
    local cell = Render.Cell(f, "BACKGROUND", 1)
    return function(v)
        local W, H = Geometry.SizePx(f)
        local C, look = Style.COMIC, state.lit and v.tab or v.button
        cell.box:SetAllPoints(f)
        Render.CellPaint(cell, W, H, H * C.button.lean, "plate", look, { color = C.ink, alpha = 1, size = C.button.line })
        Render.TextColor(state.fs, Style.Letters(look.color))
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
        local own = Daylight.Windows.Quests.BarPair()
        if own then
            Render.PaintPair(fill, own[1], own[2], 1)
        else
            Render.PaintPair(fill, v.fill.pair[2], v.fill.pair[1], v.fill.alpha)
        end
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

    -- own: it stays at the top left of its world, else it is fitted in a preview.

    function S.Draw(w, h, s, v, look, own)
        place(w, h, s, look)
        if S.Ink then S.Ink(v) end                   -- a font set in place puts the string's first color back
        if S.Tail then S.Tail(s) end
        if own then S.root:SetPoint("TOPLEFT", world, "TOPLEFT", 0, 0) else WPv.Place(S.root, world, Layout.Px(w, s), Layout.Px(h, s)) end
        for _, p in ipairs(S.parts) do if p.paint then p.paint(v) end end
        S.root:Show()
    end
    return S
end

-- == The sample windows ==

-- What lies in the bag, slot by slot: { icon, quality }.
local BAG = {}
for i = 1, 11 do BAG[i] = { Media.BAR_SAMPLE[i], i % 4 == 2 and 3 or i % 5 == 4 and 4 or 1 } end

local SLOT = { across = 6, down = 3, size = 50, pitch = 56, x = 20, y = 54, inset = 2 }

-- A window named title: its sample and its body.
local function framed(world, title)
    local S = newSample(world)
    local W, H = WP.WINDOW.w, WP.WINDOW.h
    local body = S.Part("shell", 0, 0, W, H, { down = 40 })       -- a preset's title bar, that high
    local tag = S.Part("titleTag", 18, 8, W - 36, 20, { body = body.frame, plain = function() return TEXT end }, body)
    local name = S.Word(tag, title, 0, 2, Style.TYPE.title.size)
    name.face, tag.state.fs = Style.TYPE.title.font, name.fs
    return S, body
end

-- Slots of pics in body from x, y, across to a row, size px each and pitch apart, count in all.
local function slots(S, body, pics, x, y, across, size, pitch, count)
    for i = 1, count or #pics do
        local pic = pics[i]
        S.Part("slot", x + (i - 1) % across * pitch, y + math.floor((i - 1) / across) * pitch, size, size,
            { pic = pic, quality = pic and (i % 3 == 2 and 3 or i % 4 == 3 and 2 or 1), inset = pic and SLOT.inset }, body)
    end
end

-- Plates with words side by side from x, y, each { word, width }; the one at lit is lit.
local function plates(S, body, x, y, list, lit)
    for i, t in ipairs(list) do
        local p = S.Part("plate", x, y, t[2], 24, { lit = i == lit }, body)
        p.state.fs = S.Word(p, t[1], 0, 0, 13, TEXT, "CENTER").fs
        x = x + t[2] + 6
    end
end

-- Rows of a list in body from x, y, w px wide and h high, each { left word, right word, icon }; the one at picked is picked.
local function list(S, body, x, y, w, h, rows, picked)
    for i, t in ipairs(rows) do
        local r = S.Part("row", x, y + (i - 1) * (h + 2), w, h, { picked = i == picked }, body)
        if t[3] then S.Part("slot", 4, 2, h - 4, h - 4, { pic = t[3], quality = 1, inset = 1 }, r) end
        S.Word(r, t[1], t[3] and h + 8 or 10, 0, 13, TEXT, "LEFT")
        if t[2] then S.Word(r, t[2], -8, 0, 13, DIM, "RIGHT") end
    end
end

local GEAR, GOODS = Media.GEAR_SAMPLE, Media.GOODS_SAMPLE

-- By the page or section they stand for (WorkspaceTheirsPages.lua).
local WINDOWS = {
    character = function(world)
        local S, body = framed(world, "Character")
        slots(S, body, { unpack(GEAR, 1, 4) }, 20, 48, 1, 36, 41)
        slots(S, body, { unpack(GEAR, 5, 8) }, 314, 48, 1, 36, 41)
        list(S, body, 72, 48, 226, 25, { { "Item level", "61" }, { "Strength", "142" }, { "Agility", "87" }, { "Stamina", "165" },
            { "Armor", "3,204" }, { "Critical strike", "12.4%" } }, 1)
        plates(S, body, 20, 217, { { "Character", 92 }, { "Reputation", 98 }, { "Skills", 70 } }, 1)
        return S
    end,
    bank = function(world)
        local S, body = framed(world, "Bank")
        plates(S, body, 20, 46, { { "Bank", 64 }, { "Bag 1", 64 }, { "Bag 2", 64 } }, 1)
        slots(S, body, { GOODS[1], GOODS[1], GOODS[2], GOODS[2], GOODS[3], GOODS[5], GEAR[3], GEAR[6], GOODS[7], GEAR[1], GOODS[4] }, 20, 80, 8, 38, 42, 24)
        S.Word(body, "13 free", 20, 218, 14, DIM)
        return S
    end,
    alts = function(world)
        local S, body = framed(world, "Your characters")
        list(S, body, 14, 50, 126, 28, { { "Kaladin" }, { "Navani" }, { "Rock" }, { "Teft" } }, 2)
        slots(S, body, { GEAR[2], GOODS[3], GOODS[3], GEAR[5], GOODS[1], GOODS[6], GOODS[2] }, 156, 50, 5, 36, 40, 20)
        S.Word(body, "Navani's bags", 156, 218, 14, DIM)
        return S
    end,
    groups = function(world)
        local S, body = framed(world, "Backpack")
        for i, g in ipairs({ { "Gear", { GEAR[1], GEAR[3], GEAR[8], GOODS[7] } }, { "Trade goods", { GOODS[1], GOODS[2], GOODS[3] } },
            { "Food and potions", { GOODS[6], GOODS[4] } } }) do
            local y = 44 + (i - 1) * 66
            S.Word(body, g[1], 20, y, 13, DIM)
            slots(S, body, g[2], 20, y + 18, 8, 38, 42)
        end
        return S
    end,
    npc = function(world)
        local S, body = framed(world, "Gryan Stoutmantle")
        S.Word(body, "Westfall needs every pair of hands it can get.", 20, 50, 13, TEXT)
        S.Word(body, "Will you help the People's Militia?", 20, 68, 13, TEXT)
        list(S, body, 14, 98, 342, 28, { { "The Defias Brotherhood", "Ready" }, { "The People's Militia", "New" }, { "Let me browse your goods." } }, 1)
        plates(S, body, 266, 212, { { "Goodbye", 84 } })
        return S
    end,
    auction = function(world)
        local S, body = framed(world, "Auction house")
        plates(S, body, 20, 46, { { "Buy", 60 }, { "Sell", 60 }, { "Auctions", 86 } }, 1)
        list(S, body, 14, 78, 342, 28, { { "Linen Cloth (20)", "4s 50c", GOODS[1] }, { "Copper Ore (10)", "12s", GOODS[2] },
            { "Healing Potion (5)", "9s 75c", GOODS[4] }, { "Silver Ring", "1g 20s", GOODS[7] } }, 2)
        plates(S, body, 286, 212, { { "Buy", 64 } }, 1)
        return S
    end,
    trade = function(world)
        local S, body = framed(world, "Auction house")
        plates(S, body, 20, 46, { { "Buy", 60 }, { "Sell", 60 }, { "Auctions", 86 } }, 2)
        slots(S, body, { GOODS[2] }, 20, 82, 1, 50, 56)
        S.Word(body, "Copper Ore", 82, 88, 16, TEXT)
        S.Word(body, "You have 40", 82, 110, 13, DIM)
        list(S, body, 14, 142, 342, 28, { { "Stacks of 10", "4" }, { "Price of a stack", "11s 95c" } })
        plates(S, body, 230, 212, { { "Create auction", 120 } }, 1)
        return S
    end,
    prices = function(world)
        local S, body = framed(world, "Prices")
        list(S, body, 14, 50, 342, 30, { { "Linen Cloth", "22c, today", GOODS[1] }, { "Copper Ore", "1s 20c, today", GOODS[2] },
            { "Earthroot", "85c, 2 days ago", GOODS[3] }, { "Healing Potion", "1s 95c, 3 days ago", GOODS[4] }, { "Silver Ring", "1g 20s, 5 days ago", GOODS[7] } })
        return S
    end,
    journal = function(world)
        local S, body = framed(world, "Quest log")
        S.Word(body, "Westfall", 20, 50, 13, DIM)
        list(S, body, 14, 70, 164, 28, { { "Defias Brotherhood", "Elite" }, { "Westfall Stew", "2/3" }, { "Red Leather", "0/15" }, { "The Killing Fields" } }, 2)
        S.Word(body, "Westfall Stew", 196, 50, 16, TEXT)
        S.Word(body, "Bring Salma her meat.", 196, 76, 13, TEXT)
        S.Part("bottom", 196, 96, 156, 6, { key = "section" }, body)
        S.Word(body, "Stringy Vulture Meat 2/3", 196, 110, 13, DIM)
        S.Word(body, "Murloc Eye 3/3", 196, 128, 13, DIM)
        plates(S, body, 196, 212, { { "Track", 70 }, { "Share", 70 } }, 1)
        return S
    end,
}

local function makeWindow(world)
    local S, bag = framed(world, "Backpack")
    for i = 1, SLOT.across * SLOT.down do
        local it, col, row = BAG[i] or {}, (i - 1) % SLOT.across, math.floor((i - 1) / SLOT.across)
        S.Part("slot", SLOT.x + col * SLOT.pitch, SLOT.y + row * SLOT.pitch, SLOT.size, SLOT.size,
            { pic = it[1], quality = it[2], inset = it[1] and SLOT.inset }, bag)
    end
    S.Word(bag, "7 free", 20, 226, 14, DIM)
    S.Word(bag, "412g 18s", -20, 226, 14, TEXT, "TOPRIGHT")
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

-- The sample's headings: the one over its quests, the one its ready quest is under while those go last, then one of each other kind this
-- game's list has, folded.
local HEADS = { { "Quests", "4/40", key = "quests" }, { "Ready to turn in", "1", key = "other", ready = true }, { "Campaign", "2", key = "campaign", retail = true },
    { "World Quests", "1", key = "world", retail = true }, { "Bonus Objectives", "1", key = "bonus", retail = true },
    { "Achievements", "2", key = "other" } }
for i = #HEADS, 1, -1 do if HEADS[i].retail and not Daylight.Retail() then table.remove(HEADS, i) end end
local LAYER_OF = { quests = "trackerQuests", campaign = "trackerCampaign", world = "trackerWorld", bonus = "trackerBonus", other = "trackerOther" }

-- tight: whether it is the shorter list, as the player has it when left out. boxed: its box is a joined window's.
local function trackerText(tight, boxed)
    local font = Daylight.Setting("Quests", "media.font")
    if type(font) ~= "string" or font == Media.DAYLIGHT then font = Media.GENERAL end
    local out, stamp = { font = font, tag = 10, scale = Daylight.Banners.TextScale() }, {}
    for key, at in pairs(SIZES) do
        local v = Daylight.Setting("Quests", "sizes." .. key)
        out[key] = Geometry.Readable(v) and v or at
    end
    local card = Q.CardText() or CARD
    out.cardTitle, out.cardHead, out.cardText = card.title, card.head, card.text
    local side, top, foot = Q.BoxReach(boxed)
    out.side, out.top, out.foot = side or 8, top or 0, foot or 6
    out.live, out.card = Q.Scales()
    out.tagged = Style.WindowPlain("trackerZoneAlpha", ns.Get("windows.trackerZoneAlpha"), ns.DEFAULTS.windows.trackerZoneAlpha) > 0
    for _, key in ipairs({ "header", "title", "objective", "zone", "scale", "cardTitle", "cardHead", "cardText", "side", "top", "foot", "live", "card" }) do
        stamp[#stamp + 1] = out[key]
    end
    stamp[#stamp + 1] = out.tagged and "tag" or "plain"
    out.last, out.fold = Daylight.Setting("Quests", "readyLast") == true, Daylight.Setting("Quests", "foldReady") == true
    stamp[#stamp + 1] = (out.last and "last" or "in") .. (out.fold and "fold" or "")
    if tight == nil then tight = ns.IsOn("windows.trackerTight") end
    out.tight = tight and Style.TRACKER.tight or nil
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

-- The sample's quests: title, objective, count, tag, progress, and how far the quest's level is from the player's. The last is ready.
local QUESTS = { { "The Defias Brotherhood", "Defias driven back", "45%", "elite", 0.45, over = 3 },
    { "The People's Militia", "Defias Trapper", "3/15", over = 0 }, { "Westfall Stew", "Stringy Vulture Meat", "2/3", over = -4 },
    { "The Killing Fields", "Return to Farmer Saldean", "", over = -2, ready = true } }

-- Daylight UI's rooms, and the most a row goes under its last line (Layout.lua 23-33, Rows.PlaceWash).
local ROOMS, WASH = { LEADING = 3, LINE_GAP = 1, HEADER_PAD = 3, HEADER_GAP = 6, ["QUEST_GAP.normal"] = 7 }, 5
local function roomsOf(look) return look.tight and look.tight.rooms or ROOMS end

-- What a tracker sample holds: w units wide, its headings, its quests, whether the card lies under it, and bare, with no box of its own
-- and the title bar behind its first heading (P.titleTag).
local WHOLE = { w = WP.TRACKER.w, heads = HEADS, quests = QUESTS, card = true }

-- The places for text look in a sample of o: each line is as tall as its own text. The body's height, the card's and the whole's.
local function trackerPlaces(look, o)
    local L = roomsOf(look)
    local GAP = L["QUEST_GAP.normal"]
    local function line(key) return look[key] * look.scale + L.LEADING end
    local out = { head = 2 + line("header") + L.HEADER_PAD, up = math.ceil(GAP / 2), rows = {}, card = {} }
    out.zone = look.top + out.head + 2 + L.HEADER_GAP
    local Z = look.tagged and (look.tight or Style.TRACKER.zone)
    out.zoneTop = Z and Z.top or 2
    local y = out.zone + out.zoneTop + line("zone") + (Z and Z.gap or 3)
    local function quest(i, q)
        local obj = line("title") + L.LINE_GAP
        local last = q.ready and look.fold and line("title") or obj + line("objective")
        out.rows[i] = { y = y, obj = obj, bar = last + 3, wash = last + math.min(WASH, GAP - 1), h = last + (q[5] and 12 or 0) + GAP }
        y = y + out.rows[i].h
    end
    for i, q in ipairs(o.quests) do if not (q.ready and look.last) then quest(i, q) end end
    out.heads = { look.top }
    for i = 2, #o.heads do
        if look.last or not o.heads[i].ready then
            out.heads[i] = y + 6
            y = y + 6 + out.head + 2 + L.HEADER_GAP
            if o.heads[i].ready then quest(#o.quests, o.quests[#o.quests]) end
        end
    end
    out.body = y + look.foot
    local at = 12 + line("cardTitle")
    for i = 1, 2 do
        out.card[i] = { head = at + 6, text = at + 6 + line("cardHead") + 2 }
        at = out.card[i].text + line("cardText")
    end
    out.cardH = at + 12
    out.h = out.body + (o.card and WP.TRACKER.gap + out.cardH * look.card / look.live or 0)
    return out
end

local function makeTracker(world, o)
    o = o or WHOLE
    local S = newSample(world)
    local T = WP.TRACKER
    local body = S.Part(not o.bare and "shell" or nil, 0, 0, o.w, 1, { tracker = true })
    local head = S.Part("tint", 0, 0, 1, 1, {}, body)
    local heads, corner, objX = {}, Style.TRACKER.corner, Style.TRACKER.mark and 18 or 24
    for i, h in ipairs(o.heads) do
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
    for i, q in ipairs(o.quests) do
        local r = S.Part("row", 0, 0, 1, 1, {}, body)
        r.frame:SetFrameLevel(mark.frame:GetFrameLevel() + 1)
        rows[i] = { part = r, title = S.Word(r, q[1], 18, 0, "title"), line = S.Word(r, q[2], objX, 0, "objective", DIM),
            count = S.Word(r, q[3], 0, 0, "objective", DIM, "TOPRIGHT") }
        rows[i].mark = S.Part("mark", 0, 0, 13, 13, { quest = q.ready and "ready" or "active" }, r)
        if q.ready and Style.TRACKER.mark then S.Word(r, DONE or "", 0, 0, "title", Style.TRACKER.ready, "TOPRIGHT") end
        if q[4] then
            rows[i].tag = S.Part("tag", 0, 0, 1, 13, {}, r)
            rows[i].word = S.Word(rows[i].tag, "", 0, 0, "tag", TEXT, "CENTER")
        end
        if q[5] then rows[i].bar = S.Part("objective", objX, 0, 1, 7, { share = q[5] }, r) end
    end

    mark.state.fs = rows[1].title.fs

    local card = o.card and S.Part("shell", 0, 0, T.card, 1, { tracker = true })
    local cardTitle, cards = card and S.Word(card, "Westfall Stew", 12, 12, "cardTitle"), {}
    for i, h in ipairs(card and { { "Objectives", "Stringy Vulture Meat 2/3" }, { "Rewards", "85 silver" } } or {}) do
        local p = S.Part("bottom", 12, 0, T.card - 24, 1, { key = "section" }, card)
        cards[i] = { part = p, head = S.Word(p, h[1], 0, 0, "cardHead", DIM), text = S.Word(card, h[2], 12, 0, "cardText") }
    end

    S.at = { heads = heads, rows = rows, zone = zone, zoneWord = zoneWord, mark = mark }

    -- The words as the live tracker writes them now.

    function S.Ink(v)
        local mine = UnitLevel("player")
        mine = Geometry.Readable(mine) and mine or 1
        local INK, theirs = Style.TRACKER, K.Tracker.TheirTitles(v)
        local line, count = K.Tracker.WordInk("objective", v), K.Tracker.WordInk("count", v)
        for _, h in ipairs(heads) do Render.TextColor(h.count.fs, INK.quiet) end
        for i, r in ipairs(rows) do
            local q = o.quests[i]
            local level = math.max(1, mine + q.over)
            r.title.fs:SetText(Q.TitleText(q[1], level))
            Render.TextColor(r.title.fs, theirs and Q.TitleColor(level) or q.ready and INK.ready or INK.title)
            Q.Word(r.line.fs, "objective", q[2])
            Q.Word(r.count.fs, "count", q[3])
            if line then Render.TextColor(r.line.fs, line) end
            if count then Render.TextColor(r.count.fs, count) end
            if r.tag then
                local word, color = Q.Tag(q[4])
                r.tag.frame:SetShown(word ~= nil)
                r.word.fs:SetText(word or "")
                Render.TextColor(r.word.fs, color or TEXT)
            end
        end
        if not card then return end
        local _, pop = Q.CardText()
        Render.TextColor(cardTitle.fs, Q.TitleColor(math.max(1, mine + o.quests[3].over)) or TEXT)
        for _, c in ipairs(cards) do Render.TextColor(c.head.fs, pop or DIM) end
    end

    function S.Flow(look)
        local at, wide, tight = trackerPlaces(look, o), o.w - 2 * look.side, look.tight
        local up = at.up
        zone.state.drawn = nil
        zoneWord.face, zoneWord.by = look.tagged and Style.TYPE.title.font or nil, look.tagged and (tight and tight.zone or Z.size) / ns.Player.REF / Z.units or 1
        body.h = at.body
        head.x, head.y, head.w, head.h = look.side, look.top, wide, at.head
        for i, h in ipairs(heads) do
            local on, B = look.badged[o.heads[i].key] and not (corner and i == 1), Style.TRACKER.badge
            local px = (on and (tight and tight.badge or B.size) or Style.TYPE.title.size * (tight and tight.title or 1)) / ns.Player.REF / Style.TRACKER.headUnits
            local size = look.header * look.scale * px
            h.part.frame:SetShown(at.heads[i] ~= nil)
            h.part.x, h.part.y, h.part.w, h.part.h, h.part.state.drawn = look.side, at.heads[i] or 0, wide, at.head, nil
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
            r.line.fs:SetShown(not (o.quests[i].ready and look.fold))
            if r.bar then r.bar.y, r.bar.w = up + p.bar, wide - objX end
            if r.tag then r.tag.y = up + math.floor((look.title + 3 - 13) / 2 + 0.5) end
        end
        if not card then return end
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

local function windowSize() return WP.WINDOW.w, WP.WINDOW.h end
WP.Window, WP.WindowPx = specimen("window", makeWindow, windowSize)

-- The draw of the sample window of each page of one window's settings, as tall as WP.WindowPx.
WP.Of = {}
for id, make in pairs(WINDOWS) do WP.Of[id] = specimen(id, make, windowSize) end
function WP.TrackerSize()
    local look = trackerText()
    return WP.TRACKER.w, trackerPlaces(look, WHOLE).h, look
end

-- A short quest list in frame parent, with no card, for a picture of it beside other windows (Setup/Samples.lua). o: w, its units, quests,
-- as QUESTS has them, and bare. Its Lay(s, tight) draws it at local scale s at its parent's top left and returns its height in px.
function WP.NewList(parent, o)
    o.heads = { HEADS[1] }
    local S = makeTracker(parent, o)
    function S.Lay(s, tight)
        local look = trackerText(tight, o.bare)
        local h = trackerPlaces(look, o).h
        local v = WP.Values()
        v.keyline.size = ns.Links.LineSize(v.keyline.size)
        S.Draw(o.w, h, s, v, look, true)
        return Layout.Px(h, s)
    end
    return S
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

-- == What a click on each part opens (WorkspaceReveal.lua) ==

local part = ns.WorkspaceReveal.Part

-- at: calls add for each piece of sample id called name.
local function pieces(id, name)
    return function(add)
        for _, p in ipairs(samples[id] and samples[id].parts or {}) do
            if p.name == name then add(p.frame) end
        end
    end
end

-- The parts of the sample window drawn as id: its body and its title, then its own, a piece's name to { page, section, card }.
function WP.WindowParts(id, own)
    local out = { part("windows", "general", "Look", pieces(id, "shell")), part("general", "colors", "Title bars", pieces(id, "titleTag")) }
    for name, to in pairs(own or {}) do out[#out + 1] = part(to[1], to[2], to[3], pieces(id, name)) end
    return out
end

WP.TrackerParts = {}
do
    -- A row's name in the page's list: a layer's with a color of its own is its label, any other's says opacity.
    local rows = {}
    for _, l in ipairs(Style.WINDOW.tracker) do rows[l[1]] = l[7] and l[2] or l[2] .. " opacity" end
    local function tracker(row, at)
        if row then WP.TrackerParts[#WP.TrackerParts + 1] = part("windows", "tracker", row, at) end
    end
    local function each(list, field)
        return function(add)
            local S = samples.tracker
            for _, r in ipairs(S and S.at[list] or {}) do
                local p = r[field]
                add(p and (p.fs or p.frame))
            end
        end
    end
    tracker(rows.trackerBody, pieces("tracker", "shell"))
    tracker("Section header text size", each("heads", "name"))
    tracker("Section header text size", each("heads", "count"))
    tracker("Quest title text size", each("rows", "title"))
    tracker("Objective text size", each("rows", "line"))
    tracker("Objective text size", each("rows", "count"))
    tracker("Zone name text size", function(add) add(samples.tracker and samples.tracker.at.zoneWord.fs) end)
    tracker(rows.trackerZone, function(add) add(samples.tracker and samples.tracker.at.zone.frame) end)
    tracker(rows.trackerMark, each("rows", "mark"))
    tracker(rows.trackerTag, each("rows", "tag"))
    tracker("Progress bar texture", each("rows", "bar"))
    tracker("Tracked quest", function(add) add(samples.tracker and samples.tracker.at.mark.frame) end)
    for i, h in ipairs(HEADS) do
        tracker(rows[LAYER_OF[h.key]], function(add)
            local S = samples.tracker
            add(S and S.at.heads[i].part.frame)
        end)
    end
end

-- The sample drawn as id ("window", "tracker", one of WP.Of), or nil. Read only.
function WP.Sample(id) return samples[id] end
