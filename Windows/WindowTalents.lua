-- The Spellbook window's talent trees (Study 073, talents A): leaning panels in place of Daylight UI's square tiles and rank rings.
--
-- - Tree: its panel, a heading band in the accent while it has points, and dots that climb with them.
-- - Tile: the talent's icon in a leaning frame. Gray under dots: locked. A thin line: open to you. A white line over the accent: some
--   points. Gold: full, with a burst behind it as the last point goes in. A green rank: not applied yet. The rank stands on a small plate, which Daylight UI's badge carries.
-- - Link: the frame's line run on to the next talent, under both. Gray while the first is not full, white once the next is open to you,
--   gold once that has points. A change runs from one to the next.
--
-- Daylight UI keeps every icon, number, place, click, and what a talent's state is. Its own shapes have no picture meanwhile.

local _, ns = ...
if not ns.ready then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local K = ns.Windows.Kit
local Page, Sheet = K.Page, K.Sheet
local C, S, REF = Style.COMIC, Style.TALENT, 1 / ns.Player.REF

local Tree = {}
K.Trees = Tree

local WEAK = { __mode = "k" }
local ROUTE = "btalent"

local function px(f, n) return Geometry.Px(f, n) end
local function plain(n) return Geometry.Readable(n) and n or nil end
local function round(n) return math.floor(n + 0.5) end

local talents                                       -- Daylight UI's Book.Talents

-- == Daylight UI's own shapes ==

-- Textures of list with no picture, put back by the note of obj. A color or a Show of Daylight UI's changes nothing on one.
local function strip(obj, tag, list, back)
    if K.Marked(obj, tag) then return K.Mark(obj, tag, ROUTE) end
    local was = {}
    for _, t in ipairs(list) do was[#was + 1] = { t, t:GetTexture() } end
    K.Mark(obj, tag, ROUTE, function()
        for _, w in ipairs(was) do w[1]:SetTexture(w[2]) end
        back()
    end)
    for _, t in ipairs(list) do t:SetTexture(nil) end
end

-- == A tile ==

local tiles = setmetatable({}, WEAK)                -- Daylight UI's tile -> its pieces

function Tree.Tile(b) return tiles[b] end

local LOOKS = {
    locked = { line = C.ink, alpha = 0, wide = 0, halo = 0, under = 0, dots = 1, plate = S.lockedPlate, word = S.lockedWord },
    open = { line = C.paper, alpha = 1, wide = S.thin, halo = 0, under = 0, dots = 0, plate = C.button.fill, word = C.text },
    part = { line = C.white, alpha = 1, wide = S.line, halo = 0, under = 1, dots = 0, plate = C.paper, word = C.ink },
    full = { line = C.gold, alpha = 1, wide = S.line, halo = 1, under = 0, dots = 0, plate = C.gold, word = C.ink },
}
local STATES = { max = "full", part = "part", avail = "open", locked = "locked" }

-- What tile b looks like for its talent now, its line a whole number of px thick.
local function lookOf(b)
    local node = b.node
    local state = STATES[talents.StateOf(node)]
    local out = {}
    for k, v in pairs(LOOKS[state]) do out[k] = v end
    if node.broken then
        out.line, out.plate, out.word = Style.HARM, Style.HARM, C.white
    elseif node.rank > 0 and talents.Staged(node) then
        out.plate, out.word = S.staged, C.ink
    end
    if b.hit then out.line = K.values.tab.color end
    if b.hit or b.over then out.alpha, out.wide = 1, S.line end
    out.wide = math.max(1, round(out.wide * tiles[b].k))
    return out
end

local COLORS, SHARES = { "line", "plate", "word" }, { "alpha", "wide", "halo", "under", "dots" }

local function keyOf(v)
    local out = {}
    for _, k in ipairs(COLORS) do
        for i = 1, 3 do out[#out + 1] = v[k][i] end
    end
    for _, k in ipairs(SHARES) do out[#out + 1] = v[k] end
    return table.concat(out, ":")
end

local function between(a, b, k)
    local out = {}
    for _, key in ipairs(COLORS) do out[key] = Style.Toward(a[key], b[key], k) end
    for _, key in ipairs(SHARES) do out[key] = a[key] + (b[key] - a[key]) * k end
    return out
end

local function pieces(b)
    local o = tiles[b]
    if o then return o end
    local function solid(layer, sub) return Render.Unsnapped(Render.Solid(b, layer, sub)) end
    o = { pop = Render.Unsnapped(Render.Solid(b:GetParent(), "BACKGROUND", 1)), popped = {}, box = Render.Area(b, "BACKGROUND", -8), underInk = solid("BACKGROUND", -6), under = solid("BACKGROUND", -5), halo = solid("BACKGROUND", -4),
        line = solid("BACKGROUND", 2), dots = solid("ARTWORK", 1), ink = Render.Ink(b, "ARTWORK", 2), plate = Render.Cell(b.badge, "BACKGROUND", 1), step = {} }
    o.box:SetPoint("CENTER", b, "CENTER", 0, 0)
    o.plate.box:SetAllPoints(b.badge)
    o.pop:SetTexture(Media.COMIC.pop.file)
    for _, r in ipairs({ o.box, o.plate.box, o.pop }) do r:Hide() end
    tiles[b] = o
    return o
end

-- The panel's four corners in px of its box, top left, bottom left, top right and bottom right, and where each is in a square picture
-- whose middle is the box's.
local function corners(o)
    return { { o.lean, 0 }, { 0, o.H }, { o.W, 0 }, { o.W - o.lean, o.H } }
end

local function mapped(t, o, map)
    local at = {}
    for _, p in ipairs(corners(o)) do at[#at + 1], at[#at + 2] = map(p[1], p[2]) end
    t:SetTexCoord(unpack(at))
end

-- Lays tile b's pieces for its size now.
local function lay(b, o, unit)
    local side = b.side / unit * S.size
    o.k = side / S.drawn
    o.H, o.W, o.lean = round(side), round(side * S.wide), round(side * S.lean)
    o.box:SetSize(o.W * unit, o.H * unit)
    Render.Quad(b.icon, o.box, corners(o), unit)
    mapped(b.icon, o, function(x, y)
        local span = (1 - 2 * S.crop) / o.W
        return S.crop + x * span, 0.5 + (y - o.H / 2) * span
    end)
    Render.Quad(o.dots, o.box, corners(o), unit)
    local rise = Media.COMIC.rise
    o.dots:SetTexture(rise.file, "REPEAT", "CLAMP")
    mapped(o.dots, o, function(x, y) return x / o.H * S.rows / rise.across, 1 - (1 - y / o.H) * S.rows / rise.rows end)
    o.PH = round(side * S.plate.high)
    o.PW = round(o.PH * S.plate.wide)
end

-- Moves tile b's panel by under a px, so that its level sides lie on whole ones: Daylight UI places the tiles at any fraction of one.
local function seat(b, o, unit)
    local l, r, t, foot = Geometry.ScreenRect(b)
    if not l then return end
    local x, y = (l + r - o.W) / 2, (t + foot + o.H) / 2
    o.box:SetPoint("CENTER", b, "CENTER", (round(x) - x) * unit, (round(y) - y) * unit)
end

local function paint(b, o, v)
    local unit, k = px(b, 1), o.k
    o.now = v
    local function slab(t, out, x, c, a)
        t:SetShown(a > 0)
        if a <= 0 then return end
        Render.SlabOut(t, o.box, o.W, o.H, o.lean, round(out), round(x), round(x), unit)
        Render.Paint(t, c, a)
    end
    slab(o.halo, S.halo * k, 0, C.ink, v.halo)
    slab(o.underInk, S.ink * k, S.drop * o.H, C.ink, v.under)
    slab(o.under, 0, S.drop * o.H, K.values.tab.color, v.under)
    Render.SlabOut(o.line, o.box, o.W, o.H, o.lean, v.wide, 0, 0, unit)
    Render.Paint(o.line, v.line, v.alpha)
    o.line:SetShown(v.alpha > 0)
    o.dots:SetShown(v.dots > 0)
    if v.dots > 0 then Render.Paint(o.dots, C.ink, S.dots * v.dots) end
    local w = math.max(1, round(S.ink * k))
    local x = o.lean
    Render.InkPaint(o.ink, o.box, o.W, o.H, { { o.W, 0 }, { o.W - x, o.H }, { 0, o.H }, { x, 0 } }, -w, w, C.ink, 1)
    Render.CellPaint(o.plate, o.PW, o.PH, o.PH * C.button.lean, "plate", { color = v.plate, alpha = 1 },
        { color = C.ink, alpha = 1, size = math.max(1, round(S.plate.line * k)) })
    Page.Ink(b.rank, v.word, 1)
end

local popAway

local function draw(b)
    local o, node = tiles[b], b.node
    if not (o and o.on and node and plain(b.side)) then return end
    local unit = px(b, 1)
    local size = b.side .. ":" .. unit
    if o.size ~= size then lay(b, o, unit) end
    seat(b, o, unit)
    b.badge:SetSize(o.PW * unit, o.PH * unit)
    b.badge:Show()
    local want = lookOf(b)
    local key = keyOf(want)
    if o.key == key and o.size == size and o.of == node.id and o.accent == K.values.tab.color then return end
    local eases = o.now and o.size == size and o.of == node.id and o.key ~= key and b:IsVisible()
    local was = o.of
    o.key, o.size, o.of, o.accent = key, size, node.id, K.values.tab.color
    Passage.Forget(o.step)
    if o.of ~= was then popAway(o) end
    if not eases then return paint(b, o, want) end
    local from = o.now
    o.step = {}
    Passage.Light(o.step, true, function(_, share) paint(b, o, between(from, want, share)) end)
end

-- == The burst ==
--
-- It stands on the trees' own ground, under every link and talent.

local function smooth(t) return t * t * (3 - 2 * t) end

popAway = function(o)
    Passage.Forget(o.popped)
    o.pop:Hide()
end

-- The burst behind tile b at share of its time.
local function drawPop(b, o, share)
    local t, P = 1 - math.sqrt(1 - share), S.pop            -- plain time again: Passage.Light eases out
    local q = t < P.peak and smooth(t / P.peak) or 1 - smooth((t - P.peak) / (1 - P.peak))
    if q <= 0 then return o.pop:Hide() end
    local tall = b.side * S.size
    local half = tall * (P.from + P.by * q) * Media.COMIC.pop.box
    o.pop:ClearAllPoints()
    o.pop:SetPoint("CENTER", o.box, "CENTER", tall * P.x, 0)
    o.pop:SetSize(2 * half, 2 * half)
    Render.Paint(o.pop, C.gold, math.min(1, q * P.solid))
    o.pop:Show()
end

local clicked                                       -- the talent the player clicked last

-- Daylight UI moves tile b's rank to share to. Only a click's last point plays the burst: a loaded build fills many at once.
local function moved(b, _, to)
    local o, node = tiles[b], b.node
    if not (o and o.on and node and clicked == node.id) then return end
    clicked = nil
    popAway(o)
    if to < 1 or not b:IsVisible() then return end
    o.popped = {}
    Passage.Light(o.popped, true, function(_, share) drawPop(b, o, share) end, false, "SLOW")
end

local function tileAway(b, o, crop)
    o.on, o.now, o.key, o.size = false, nil, nil, nil
    Passage.Forget(o.step)
    popAway(o)
    for _, t in ipairs({ o.halo, o.underInk, o.under, o.line, o.dots }) do t:Hide() end
    Render.InkAway(o.ink)
    Render.CellAway(o.plate)
    Page.Ink(b.rank, nil)
    for i = 1, 4 do b.icon:SetVertexOffset(i, 0, 0) end
    b.icon.quadAt = nil
    b.icon:ClearAllPoints()
    b.icon:SetSize(0, 0)
    b.icon:SetAllPoints(b)
    b.icon:SetTexCoord(unpack(crop))
    b.badge:SetHeight(13)
    if b.node then K.Quietly(talents.PaintTile, b) end
end

local function dressTile(b)
    local o = pieces(b)
    if not K.Marked(b, "talent") then
        local crop = { b.icon:GetTexCoord() }
        local own = { b.ring, b.tip, b.well, b.flash, b.badge.bg }
        for _, t in ipairs(b.arc) do own[#own + 1] = t end
        Render.Unsnapped(b.icon)
        strip(b, "talent", own, function() tileAway(b, o, crop) end)
    else
        K.Mark(b, "talent", ROUTE)
    end
    o.on = true
    local tall, unit = b.side * S.size, px(b, 1)
    K.KeepSpot(b.badge, ROUTE)
    b.badge:ClearAllPoints()
    b.badge:SetPoint("BOTTOMRIGHT", o.box, "BOTTOMRIGHT", round(tall * S.plate.x / unit) * unit, -round(tall * S.plate.y / unit) * unit)
    Sheet.Face(b.rank, ROUTE, math.max(S.plate.least, round(tall * S.plate.word / REF)))
    draw(b)
end

-- == The links ==

local links = setmetatable({}, WEAK)                -- Daylight UI's arrow -> its pieces

function Tree.Link(a) return links[a] end

local LINK = { [-1] = S.link.off, [0] = C.paper, [1] = C.gold }

local function linkOf(a)
    if a.from.rank < a.from.max then return -1 end
    return a.to.rank > 0 and 1 or 0
end

-- The ways a link goes, in the grid's units with y down: straight, or across on the first talent's row and then down. Its ends are under
-- the two panels.
local function wayOf(from, to)
    local half, tuck = from.side / 2, from.side * (0.5 - S.link.tuck)
    local x0, y0, x1, y1 = from.at[1] + half, half - from.at[2], to.at[1] + half, half - to.at[2]
    if x0 == x1 then
        local d = y1 > y0 and tuck or -tuck
        return { { x0, y0 + d, x0, y1 - d } }
    end
    local d = x1 > x0 and tuck or -tuck
    if y0 == y1 then return { { x0 + d, y0, x1 - d, y0 } } end
    return { { x0 + d, y0, x1, y0 }, { x1, y0, x1, y1 + (y1 > y0 and -tuck or tuck) } }
end

local function long(s) return math.abs(s[3] - s[1]) + math.abs(s[4] - s[2]) end

-- Texture t along way s, units w across, from its start over share of its length; its ends reach end_ further.
local function run(t, host, s, w, share, end_)
    local x, y = s[1] + (s[3] - s[1]) * share, s[2] + (s[4] - s[2]) * share
    local flat = s[2] == s[4]
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", host, "TOPLEFT", math.min(s[1], x) - (flat and end_ or w / 2), -math.min(s[2], y) + (flat and w / 2 or end_))
    t:SetSize(flat and math.abs(x - s[1]) + 2 * end_ or w, flat and w or math.abs(y - s[2]) + 2 * end_)
    t:SetShown(share > 0)
end

local function drawLink(a, o, share)
    local host, unit = a.parent, px(a.parent, 1)
    local thick, ink = math.max(2, round(S.link.line * o.k)) * unit, math.max(1, round(S.link.ink * o.k)) * unit
    local total = 0
    for _, s in ipairs(o.way) do total = total + long(s) end
    local left = total * share
    for i = 1, 2 do
        local p, s = o[i], o.way[i]
        if s then
            local n = long(s)
            local bend = #o.way > 1 and thick / 2 or 0
            run(p.ink, host, s, thick + 2 * ink, 1, #o.way > 1 and thick / 2 + ink or 0)
            run(p.base, host, s, thick, 1, bend)
            run(p.fill, host, s, thick, n > 0 and math.max(0, math.min(1, left / n)) or 0, bend)
            Render.Paint(p.ink, C.ink, 1)
            Render.Paint(p.base, LINK[o.from], 1)
            Render.Paint(p.fill, LINK[o.to], 1)
            left = left - n
        else
            for _, t in pairs(p) do t:Hide() end
        end
    end
end

local function linkAway(o)
    Passage.Forget(o.step)
    o.key, o.state = nil, nil
    for i = 1, 2 do
        for _, t in pairs(o[i]) do t:Hide() end
    end
end

local function piecesOf(a)
    local o = links[a]
    if o then return o end
    o = { step = {} }
    for i = 1, 2 do
        o[i] = { ink = Render.Solid(a.parent, "BORDER", 4), base = Render.Solid(a.parent, "BORDER", 5), fill = Render.Solid(a.parent, "BORDER", 6) }
        for _, t in pairs(o[i]) do t:Hide() end
    end
    links[a] = o
    return o
end

local function dressLink(box, a)
    local from, to = box.byNode[a.from.id], box.byNode[a.to.id]
    if not (from and to and plain(from.side)) then return end
    local o = piecesOf(a)
    local own = { a.head, a.bloom }
    for _, list in ipairs({ a.segs, a.lit, a.halo, a.motes }) do
        for _, t in ipairs(list) do own[#own + 1] = t end
    end
    strip(a, "link", own, function() linkAway(o) end)
    local unit = px(a.parent, 1)
    o.way, o.k = wayOf(from, to), from.side / unit * S.size / S.drawn
    local key = table.concat({ a.from.id, a.to.id }, ":")
    local state = linkOf(a)
    local moves = o.key == key and o.state ~= nil and a.parent:IsVisible()
    if moves and o.state == state then return drawLink(a, o, Passage.Lit(o.step)) end
    Passage.Forget(o.step)
    o.step = {}

    -- A link that opens fills from the first talent on, and one that closes runs back to it.

    local up = not moves or state > o.state
    o.from, o.to = up and (moves and o.state or state) or state, up and state or o.state
    o.key, o.state = key, state
    if not moves then return Passage.Light(o.step, true, function(_, k) drawLink(a, o, k) end, true) end
    if up then
        Passage.Light(o.step, true, function(_, k) drawLink(a, o, k) end, false, "SLOW")
    else
        Passage.Light(o.step, true, function() end, true)
        Passage.Light(o.step, false, function(_, k) drawLink(a, o, k) end, false, "SLOW")
    end
end

-- == A tree ==

local trees = setmetatable({}, WEAK)                -- Daylight UI's tree -> its pieces

function Tree.Of(box) return trees[box] end

local function treePieces(box)
    local o = trees[box]
    if o then return o end
    o = { ring = Render.Outline(box, "BACKGROUND", -2), ink = Render.Outline(box, "BACKGROUND", -1), dots = Render.Solid(box, "BACKGROUND", 2),
        band = Render.Unsnapped(Render.Solid(box, "BACKGROUND", 3)), rule = Render.Ink(box, "BACKGROUND", 4), step = {} }
    trees[box] = o

    -- The window slides in and is dragged to any fraction of a px. Once the tree has moved and stands still, its tiles take their whole px.

    local f, x, y, moving = CreateFrame("Frame", nil, box), nil, nil, false
    f:SetScript("OnUpdate", function()
        local l, _, t = Geometry.ScreenRect(box)
        if l ~= x or t ~= y then
            x, y, moving = l, t, true
        elseif moving then
            moving = false
            for _, b in ipairs(box.tiles) do
                local p = tiles[b]
                if p and p.on and p.size then seat(b, p, px(b, 1)) end
            end
        end
    end)
    o.watch = f
    return o
end

-- The heading band and the dots with share of the way to a tree with points.
local function paintTree(box, o, share)
    local v, unit = K.values, px(box, 1)
    local W, H = plain(box:GetWidth()), plain(box:GetHeight())
    if not (W and H) then return end
    W, H = round(W / unit), round(H / unit)
    o.share = share
    local accent = v.tab.color
    local ring = v.keyline.size > 0 and v.keyline.size or 0
    Render.OutlinePaint(o.ink, box, C.ink, 1, 1)
    Render.OutlinePaint(o.ring, box, Style.Toward(C.ink, v.keyline.color, share), 1, 1 + ring)
    local high, low = round(S.band.high / unit), round(S.band.low / unit)
    Render.Quad(o.band, box, { { 0, 0 }, { 0, low }, { W, 0 }, { W, high } }, unit)
    Render.Paint(o.band, Style.Toward(v.stripHead.color, accent, share), 1)
    o.band:Show()
    Render.InkPaint(o.rule, box, W, H, { { W, high }, { 0, low }, { 0, 0 }, { W, 0 }, open = 2 }, -S.band.line / 2, S.band.line / 2, C.ink, 1)
    Page.Ink(box.name, Style.Toward(Style.TRACKER.quiet, Page.Dark(accent), share), 1)
    Page.Ink(box.pts, Style.Toward(S.lockedWord, Page.Dark(accent), share), 1)

    local climb = H * (S.climb.from + S.climb.by * math.min(o.spent, S.climb.most))
    o.dots:SetShown(share > 0)
    if share <= 0 then return end
    local rise = Media.COMIC.rise
    o.dots:SetTexture(rise.file, "REPEAT", "CLAMP")
    o.dots:ClearAllPoints()
    o.dots:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
    o.dots:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    o.dots:SetHeight(climb * unit)
    o.dots:SetTexCoord(0, W / climb * rise.rows / rise.across, 0, 1)
    Render.Paint(o.dots, accent, S.climb.alpha * share)
end

local function treeAway(box, o)
    Passage.Forget(o.step)
    o.share, o.to = nil, nil
    o.watch:Hide()
    Render.OutlineAway(o.ring)
    Render.OutlineAway(o.ink)
    Render.InkAway(o.rule)
    o.dots:Hide()
    o.band:Hide()
    Page.Ink(box.name, nil)
    Page.Ink(box.pts, nil)
end

local function dressTree(box)
    local o = treePieces(box)
    o.watch:Show()
    K.Mark(box, "tree", ROUTE, function() treeAway(box, o) end)
    K.Hide(box.glow, ROUTE)
    K.Hide(box.icon, ROUTE)
    K.Stand(box.bg, ROUTE, K.Layer("side"))
    Sheet.Face(box.name, ROUTE, S.band.name)
    Sheet.Face(box.pts, ROUTE, S.band.points)
    K.KeepSpot(box.name, ROUTE)
    box.name:ClearAllPoints()
    box.name:SetPoint("LEFT", box, "TOPLEFT", S.band.x, -S.band.high / 2)
    box.name:SetPoint("RIGHT", box.pts, "LEFT", -6, 0)
    K.KeepSpot(box.pts, ROUTE)
    box.pts:ClearAllPoints()
    box.pts:SetPoint("RIGHT", box, "TOPRIGHT", -S.band.x, -S.band.high / 2)
    o.spent = plain(box.tree and box.tree.spent) or 0
    local to = o.spent > 0 and 1 or 0
    if o.to == nil or o.to == to or not box:IsVisible() then
        Passage.Forget(o.step)
        o.to = to
        return paintTree(box, o, to)
    end
    local from = o.share
    o.to, o.step = to, {}
    Passage.Light(o.step, true, function(_, k) paintTree(box, o, from + (to - from) * k) end)
end

-- The trees of the Spellbook namespace n's talent page.
function Tree.Dress(n)
    talents = n.Talents
    K.HookOnce(talents, "PaintTile", function(b)
        local o = tiles[b]
        if o and o.on and K.On() and not K.Quiet() then K.Again(draw, b) end
    end)
    K.HookOnce(talents, "Click", function(b) clicked = b.node and b.node.id end)
    K.HookOnce(talents, "Sweep", moved)
    for _, box in ipairs(talents.page.trees) do
        if box:IsShown() then
            dressTree(box)
            for _, b in ipairs(box.tiles) do
                if b:IsShown() and b.node then dressTile(b) end
            end
            local used = {}
            for _, a in ipairs(box.links or {}) do
                used[a] = true
                if not a.line then dressLink(box, a) end
            end
            for _, a in ipairs(box.arrows) do
                if links[a] and not used[a] then linkAway(links[a]) end
            end
        end
    end
end
