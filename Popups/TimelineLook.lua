-- Retail's boss timeline in the comic look (Study 078): a dark leaning track in an ink and a white line, printed red where abilities land, a
-- paper bar at its end, and each ability a leaning icon with its time on a paper tag. One about to land grows and turns red. When it lands it
-- is cut in two. Its switch, colors and text sizes are on the Text banners page.
--
-- Daylight UI keeps which abilities show, their places, sizes, marks and tooltips, and how they come, move and slide off. What is drawn here
-- lies on its frames, after each of its steps. A boss's spell name and icon are secret in the fight: they go straight to the setters.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Construct, Media, Passage = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Construct, ns.Media, ns.Passage
local DT = Daylight.Timeline
local T, C, P = Style.TIMELINE, Style.COMIC, Style.PLACARD

local Look = {}
ns.TimelineLook = Look

local on, watched = false, false
local faces = setmetatable({}, { __mode = "k" })    -- a view of Daylight UI's -> what is drawn on it

function Look.On() return on end

-- What is drawn on view v (tests), or nil.
function Look.Of(v) return faces[v] end

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end
local function round(x) return math.floor(x + 0.5) end

local ROW
for _, b in ipairs(Style.BANNERS.banners) do if b[1] == "timeline" then ROW = b end end
local class = ns.Player.OwnClass()

-- == Shapes ==

-- A slab of any four corners on frame host in an ink and a white line, in layer from sublevel sub. room: sublevels left free under its ink line.
local function shape(host, layer, sub, room)
    return { host = host, drop = Render.Unsnapped(Render.Solid(host, layer, sub)), white = Render.Ink(host, layer, sub + 1),
        fill = Render.Unsnapped(Render.Solid(host, layer, sub + 2)), ink = Render.Ink(host, layer, sub + 3 + (room or 0)) }
end

-- Paints shape s over region at, W by H px, with corners pts clockwise from the top left. look { color, alpha }, line { color, alpha }: the
-- outer line's. ink, white: the lines' px. shade: whether it has the flat shadow.
local function paintShape(s, at, W, H, pts, look, line, ink, white, shade)
    local px, a = Geometry.Px(s.host, 1), look.alpha
    local q = Construct.Grow(pts, 1)
    Render.Quad(s.fill, at, { q[1], q[4], q[2], q[3] }, px)
    Render.Paint(s.fill, look.color, a)
    s.fill:SetShown(a > 0)
    s.drop:SetShown(shade and a > 0 or false)
    if shade then
        local out = Construct.Grow(pts, ink + white)
        for _, p in ipairs(out) do p[1], p[2] = p[1] + P.x, p[2] + P.y end
        Render.Quad(s.drop, at, { out[1], out[4], out[2], out[3] }, px)
        Render.Paint(s.drop, P.shadow, P.shadowAlpha * a)
    end
    Render.InkPaint(s.white, at, W, H, pts, ink - 0.5, ink + white, line.color, white > 0 and line.alpha or 0)
    Render.InkPaint(s.ink, at, W, H, pts, 0, ink, C.ink, line.alpha)
end

local function shapeAway(s)
    s.drop:Hide()
    s.fill:Hide()
    Render.InkAway(s.white)
    Render.InkAway(s.ink)
end

-- A leaning slab's corners, W by H px. upright: its short ends lean, not its sides.
local function slab(W, H, lean, upright)
    if upright then return { { 0, lean }, { W, 0 }, { W, H - lean }, { 0, H } } end
    return { { lean, 0 }, { W, 0 }, { W - lean, H }, { 0, H } }
end

-- Texture t cut out of its picture by quad (top left, bottom left, top right, bottom right in px of a picture S px wide), so nothing in it bends.
local function crop(t, quad, S)
    local at, to = {}, 1 - 2 * T.crop
    for _, p in ipairs(quad) do at[#at + 1], at[#at + 2] = T.crop + to * p[1] / S, T.crop + to * p[2] / S end
    t:SetTexCoord(unpack(at))
end

-- == The track ==

local function layer(parent, level)
    local f = CreateFrame("Frame", nil, parent)
    f:EnableMouse(false)
    f:SetAllPoints(parent)
    f:SetFrameLevel(level)
    return f
end

local function build(v)
    local o = { of = v, marks = setmetatable({}, { __mode = "k" }), homes = {}, ticks = {} }
    faces[v] = o
    o.attic = CreateFrame("Frame", nil, v.frame)
    o.attic:Hide()
    o.attic.holds = true
    local level = v.lane:GetFrameLevel()
    o.back, o.front = layer(v.lane, level), layer(v.lane, level + 1)
    o.body = shape(o.back, "ARTWORK", -8, 5)
    o.red = Render.Unsnapped(Render.Solid(o.back, "ARTWORK", -5))
    o.dots = Render.Unsnapped(Render.Solid(o.back, "ARTWORK", -5))
    for i, k in ipairs(v.ticks) do
        o.ticks[i] = { t = k.t, ink = Render.Ink(o.back, "ARTWORK", -4), line = Render.Ink(o.back, "ARTWORK", -2), text = Render.Text(o.front) }
    end
    o.stop = CreateFrame("Frame", nil, o.front)
    o.stop:EnableMouse(false)
    o.stop:SetFrameLevel(level + 1)
    o.finish = shape(o.stop, "ARTWORK", 0)
    return o
end

-- Puts region r of Daylight UI's out of sight, or back. It goes on showing and placing it.
local function put(o, r, away)
    if away and not o.homes[r] then
        o.homes[r] = r:GetParent()
        r:SetParent(o.attic)
    elseif not away and o.homes[r] then
        r:SetParent(o.homes[r])
        o.homes[r] = nil
    end
end

-- The four corners of the track between u0 and u1 px from where abilities land: top left, bottom left, top right, bottom right.
local function band(o, u0, u1)
    local at = o.at
    if o.far then u0, u1 = u1, u0 end
    if o.up then return { at(u1, 0), at(u0, 0), at(u1, 1), at(u0, 1) } end
    return { at(u0, 0), at(u0, 1), at(u1, 0), at(u1, 1) }
end

-- The printed dots on quad q, long px along the track: thick toward where abilities land, gone at the other end.
local function printDots(o, q, long, thick)
    local n, best = 4, nil
    for count in pairs(Media.COMIC.fades) do
        local off = math.abs(long / count - T.pitch)
        if not best or off < best then n, best = count, off end
    end
    local fade = Media.COMIC.fades[n]
    local down = thick * n / (long * fade.rows)
    local first = o.up ~= o.far and 1 or 0          -- how far the dots have faded at the quad's top or left
    o.dots:SetTexture(fade.file, "CLAMP", "REPEAT")
    if o.up then
        o.dots:SetTexCoord(first, 0, 1 - first, 0, first, down, 1 - first, down)
    else
        o.dots:SetTexCoord(first, 0, first, down, 1 - first, 0, 1 - first, down)
    end
    Render.Quad(o.dots, o.back, q, o.px)
end

-- The bar where abilities land, a little outside the track's end. k: the end's lean in px.
local function drawFinish(o, thick, k)
    local E, look, px = T.finish, o.v.End, o.px
    local lean, over = round(thick * E.lean), round(thick * (1 + 2 * E.out))
    local wide = round(thick * E.wide) + lean
    local w, h = o.up and over or wide, o.up and wide or over
    local mid = o.at(k / 2 - thick * E.by, 0.5)
    o.stop:ClearAllPoints()
    o.stop:SetPoint("TOPLEFT", o.back, "TOPLEFT", round(mid[1] - w / 2) * px, -round(mid[2] - h / 2) * px)
    o.stop:SetSize(w * px, h * px)
    paintShape(o.finish, o.stop, w, h, slab(w, h, lean, o.up), look, { color = P.whiteColor, alpha = look.alpha }, T.ink, T.white)
end

local function drawTicks(o, long, W, H, right)
    local val, px, K = o.v, o.px, T.tick
    local mark, second = val.Mark, val.Second
    for _, tick in ipairs(o.ticks) do
        local u = DT.Along(long, tick.t)
        local a, b = o.at(u, 0), o.at(u, 1)
        local pts = o.up and { a, b, { W, 2 * H }, { 0, 2 * H }, open = 2 } or { a, b, { -1, H }, { -1, 0 }, open = 2 }
        Render.InkPaint(tick.ink, o.back, W, H, pts, -K.ink / 2, K.ink / 2, C.ink, mark.alpha)
        Render.InkPaint(tick.line, o.back, W, H, pts, -K.line / 2, K.line / 2, mark.color, mark.alpha)
        Render.Font(tick.text, ns.Banners.Get("font"), second.size * Daylight.Banners.TextScale() / px, { outline = ns.Banners.Get("outline") })
        Render.TextColor(tick.text, second.color, second.alpha)
        tick.text:SetText(tick.t)
        tick.text:ClearAllPoints()
        if not o.up then
            tick.text:SetPoint("TOP", o.back, "TOPLEFT", b[1] * px, -(H + K.gap) * px)
        elseif right then
            tick.text:SetPoint("LEFT", o.back, "TOPLEFT", (b[1] + K.gap) * px, -b[2] * px)
        else
            tick.text:SetPoint("RIGHT", o.back, "TOPLEFT", (a[1] - K.gap) * px, -a[2] * px)
        end
    end
end

local function track(v)
    local o, c = faces[v], v:Cfg()
    local val, px = o.v, Geometry.Px(o.back, 1)
    local thick, long = round(v.thick / px), round(v.length / px)
    local k = round(thick * T.lean)
    local up, far = v:Upright(), c.land == "end"
    local W, H = up and thick or long, up and long or thick
    o.px, o.up, o.far = px, up, far

    -- u px along the track from where abilities land, w across it from its left or top, leaning as its ends do.

    function o.at(u, w)
        local lean = k * (0.5 - w)
        if up then return { w * W, (far and u or H - u) + lean } end
        return { (far and W - u or u) + lean, w * H }
    end
    paintShape(o.body, o.back, W, H, slab(W, H, k, up), val.Card, { color = P.whiteColor, alpha = val.Card.alpha }, T.ink, T.white, true)

    local hot = DT.Along(long, v.hotAt or 5)
    local full = round(hot * T.solid)
    Render.Quad(o.red, o.back, band(o, k / 2 - 1, full), px)
    printDots(o, band(o, full, hot), hot - full, thick)
    for _, t in ipairs({ o.red, o.dots }) do Render.Paint(t, val.Hot.color, val.Hot.alpha) end
    drawTicks(o, long, W, H, c.nameSide ~= "right")
    drawFinish(o, thick, k)
end

-- == An ability ==

local function mark(o, e)
    local m = { of = e, o = o, dim = {}, held = {}, fresh = true, body = shape(e, "BACKGROUND", -4), share = 0 }
    m.dim.mark, m.held.mark = m, m
    o.marks[e] = m
    m.tag = CreateFrame("Frame", nil, e.over)
    m.tag:EnableMouse(false)
    m.tag:SetFrameLevel(e.over:GetFrameLevel())
    m.plate = shape(m.tag, "BACKGROUND", 0)
    m.time = Render.Text(m.tag)
    m.time:SetPoint("CENTER", m.tag, "CENTER")
    m.tag:Hide()
    m.name, m.status = Render.Text(e.over), Render.Text(e.over)
    for _, fs in ipairs({ m.name, m.status }) do
        fs:SetWordWrap(false)
        fs:Hide()
    end
    Render.Unsnapped(e.icon)
    return m
end

local function opacity(m) return 1 - (1 - T.dim) * math.max(Passage.Lit(m.dim), Passage.Lit(m.held)) end

-- Paints ability m, share of the way from waiting to about to land.
local function heat(m, share)
    m.share = share
    local val, S = m.o.v, m.S
    if not S or m.of.leaving then return end
    local a = opacity(m)
    paintShape(m.body, m.of, S, S, m.pts, { color = C.ink, alpha = a }, { color = Style.Mix(val.Line.color, val.Hot.color, share), alpha = a },
        T.icon.ink, T.icon.white)
    m.of.icon:SetAlpha(a)
    if not m.wide then return end
    local held, tag = Passage.Lit(m.held), val.Tag.alpha
    local paper = Style.Mix(Style.Mix(val.Tag.color, val.Hot.color, share), val.Held.color, held)
    local ink = Style.Mix(Style.Mix(val.Tagged.color, val.HotWords.color, share), Style.Letters(val.Held.color), held)
    paintShape(m.plate, m.tag, m.wide, m.high, slab(m.wide, m.high, m.high * P.lean), { color = paper, alpha = tag }, { color = C.ink, alpha = tag },
        T.tag.ink, 0)
    Render.TextColor(m.time, ink, val.Tagged.alpha)
end

local function repaint(key) heat(key.mark, key.mark.share) end

local WIDE = { ["."] = 0.26, m = 0.8 }

-- The room text s takes on a time tag, in letter sizes.
local function roomOf(s)
    local n = 0
    for i = 1, #s do n = n + (WIDE[s:sub(i, i)] or 0.52) end
    return n
end

-- The time of ability e on its tag, which grows with the icon. big: 0 at rest to 1 full grown.
local function drawTag(o, m, e, big)
    local held, hidden = e.gray == true, secret(e.raw)
    local s = held and T.held or hidden and "00" or e.said or ""
    local shown = s ~= "" and (held or o.of:Cfg().seconds ~= false)
    if shown then
        local px, G = o.px, T.tag
        local size = round(o.v.Tagged.size * Daylight.Banners.TextScale() * (1 + G.grow * big) / px)
        local high = Geometry.Even(size * G.tall)
        local wide = Geometry.Even((roomOf(s) + 2 * G.pad) * size + high * P.lean)
        if m.size ~= size then
            m.size = size
            Render.Font(m.time, ns.Banners.Get("font"), size, { outline = "", shadow = false })
        end
        if hidden and not held then m.time:SetFormattedText("%.0f", e.raw) else m.time:SetText(s) end
        local key = wide .. ":" .. high .. ":" .. m.S
        if m.tagKey ~= key then
            m.tagKey, m.wide, m.high = key, wide, high
            m.tag:SetSize(wide * px, high * px)
            m.tag:ClearAllPoints()
            if not o.up then
                m.tag:SetPoint("TOP", e, "BOTTOM", 0, m.S * G.over * px)
            elseif o.of:Cfg().nameSide ~= "right" then
                m.tag:SetPoint("BOTTOMLEFT", e, "BOTTOMRIGHT", -m.S * G.side * px, 0)
            else
                m.tag:SetPoint("BOTTOMRIGHT", e, "BOTTOMLEFT", m.S * G.side * px, 0)
            end
            heat(m, m.share)
        end
    end
    Passage.Frame(m.tag, shown)
end

-- Where ability e's name and status stand: beside a standing track, over a lying one, row steps up.
local function placeWords(o, m, e, named, status, row)
    local key = table.concat({ named and 1 or 0, status and 1 or 0, row, m.S }, ":")
    if m.wordsAt == key then return end
    m.wordsAt = key
    local px, tall = o.px, m.nameTall
    m.name:ClearAllPoints()
    m.status:ClearAllPoints()
    if o.up then
        local left = o.of:Cfg().nameSide ~= "right"
        local a, b, x = left and "RIGHT" or "LEFT", left and "LEFT" or "RIGHT", (left and -1 or 1) * (T.icon.white + T.gap) * px
        local both = named and status and tall / 2 or 0
        m.name:SetPoint(a, e, b, x, both * px)
        m.status:SetPoint(a, e, b, x, -both * px)
    else
        local y = T.icon.white + T.gap / 2 + row * tall
        m.name:SetPoint("BOTTOM", e, "TOP", 0, y * px)
        m.status:SetPoint("BOTTOM", e, "TOP", 0, (y + (named and tall or 0)) * px)
    end
end

local function drawWords(o, m, e, big, named, status, row)
    local val = o.v
    local size = round(val.Name.size * Daylight.Banners.TextScale() * (1 + T.tag.grow * big) / o.px)
    if m.nameSize ~= size then
        m.nameSize, m.nameTall, m.wordsAt = size, size * T.row, nil
        for _, fs in ipairs({ m.name, m.status }) do Render.Font(fs, ns.Banners.Get("words"), size, { outline = ns.Banners.Get("outline") }) end
        Render.TextColor(m.name, val.Name.color, val.Name.alpha)
        Render.TextColor(m.status, val.Status.color, val.Name.alpha)
    end
    if status then m.status:SetText(status) end
    if named or status then placeWords(o, m, e, named, status, row) end
    Passage.Frame(m.name, named)
    Passage.Frame(m.status, status ~= nil)
end

local rows = {}

-- The row ability e's words take over a lying track, sooner ones first, room units apart, and which of them show: one that is not due yet has
-- no name past the second row.
local function rowFor(e, named, status, room)
    if not (named or status) then return 0, false, nil end
    local row = 0
    while rows[row] and math.abs(e.x - rows[row]) < room do row = row + 1 end
    if row > 1 and not (e.hot or e.wantName or status) then return 0, false, nil end
    rows[row] = e.x
    if named and status then rows[row + 1] = e.x end
    return row, named, status
end

local function ability(v, o, e)
    local m = o.marks[e] or mark(o, e)
    if m.id ~= e.id or m.info ~= e.info then
        m.id, m.info, m.fresh, m.S = e.id, e.info, true, nil
        m.name:SetText(e.info.spellName)
    end
    for _, r in ipairs({ e.rim, e.edge, e.glow, e.secs, e.name, e.status }) do put(o, r, true) end
    local fresh = m.fresh
    m.fresh = false
    local S = math.max(8, round(e.size / o.px))
    if m.S ~= S then
        m.S = S
        m.pts = Construct.Grow(slab(S, S, S * T.icon.lean), -T.icon.ink)
        local q = Construct.Grow(m.pts, 0.5)
        q = { q[1], q[4], q[2], q[3] }
        Render.Quad(e.icon, e, q, o.px)
        crop(e.icon, q, S)
        heat(m, m.share)
    end
    Passage.Light(m.dim, DT.Far(e), repaint, fresh)
    Passage.Light(m.held, e.gray == true, repaint, fresh)
    Passage.Light(m, e.hot == true, heat, fresh)
    e.icon:SetAlpha(opacity(m))
    e.icon:SetDesaturation(Passage.Lit(m.held))

    local base = tonumber(v:Cfg().icon) or 26
    local big = math.max(0, math.min(1, (e.size / base - 1) / (DT.HotSize() - 1)))
    local status = e.wantStatus and not e.gray and e.saidStatus or nil
    local named, row = v:Cfg().names ~= false and (not o.up or e.wantName == true), 0
    if not o.up then row, named, status = rowFor(e, named, status, T.words * o.v.Name.size * Daylight.Banners.TextScale()) end
    drawTag(o, m, e, big)
    drawWords(o, m, e, big, named, status, row)
end

local function stepped(v)
    local o = faces[v]
    if not (o and o.on) then return end
    wipe(rows)
    for _, e in ipairs(v.order) do ability(v, o, e) end
end

-- == Landing: the icon is cut in two ==

local function cutParts(v, m)
    local f = CreateFrame("Frame", nil, v.frame)
    f:EnableMouse(false)
    local x = { frame = f, halves = {} }
    for i = 1, 2 do
        local h = CreateFrame("Frame", nil, f)
        h:EnableMouse(false)
        x.halves[i] = { frame = h, icon = Render.Unsnapped(Render.Solid(h, "ARTWORK")), white = Render.Ink(h, "BACKGROUND", 0), ink = Render.Ink(h, "BACKGROUND", 2) }
    end
    local over = CreateFrame("Frame", nil, f)
    over:EnableMouse(false)
    over:SetAllPoints(f)
    x.slash = Render.Unsnapped(Render.Solid(over, "OVERLAY"))
    m.cut = x
    return x
end

-- One step of cut x, share of the way: the halves part and fall, and the slash between them thins.
local function cutStep(x, share)
    local S, px, K = x.S, x.px, T.cut
    for i, h in ipairs(x.halves) do
        local way = i == 1 and -1 or 1
        local d = way * share * S * K.apart
        h.frame:ClearAllPoints()
        h.frame:SetPoint("TOPLEFT", x.frame, "TOPLEFT", d * px, (d * K.rise - share * share * S * K.fall) * px)
        h.frame:SetAlpha(1 - share)
    end
    local thin, past, slant = S * K.slash * (1 - share) / 2, S * K.past, K.top - K.foot
    local top, foot = S * K.top + past * slant, S * K.foot - past * slant
    Render.Quad(x.slash, x.frame, { { top - thin, -past }, { foot - thin, S + past }, { top + thin, -past }, { foot + thin, S + past } }, px)
    x.slash:SetAlpha(1 - share)
    if share >= 1 then x.frame:Hide() end
end

local function cut(v, o, m)
    local e, S, K, val = m.of, m.S, T.cut, o.v
    if not (S and Passage.Moves()) then return end
    local x = m.cut or cutParts(v, m)
    x.S, x.px = S, o.px
    x.frame:SetFrameLevel(e:GetFrameLevel())
    x.frame:SetSize(S * o.px, S * o.px)
    x.frame:ClearAllPoints()
    x.frame:SetPoint("CENTER", v.frame, v:At(e.x or 0))
    x.frame:Show()
    local tl, tr, br, bl = unpack(m.pts)
    local a, b = { S * K.top, tl[2] }, { S * K.foot, bl[2] }
    local parts = { { b, bl, tl, a, open = 4 }, { a, tr, br, b, open = 4 } }
    local quads = { { tl, bl, a, b }, { a, b, tr, br } }
    for i, h in ipairs(x.halves) do
        h.frame:SetSize(S * o.px, S * o.px)
        h.icon:SetTexture(e.info.iconFileID)
        Render.Quad(h.icon, h.frame, quads[i], o.px)
        crop(h.icon, quads[i], S)
        Render.InkPaint(h.white, h.frame, S, S, parts[i], T.icon.ink - 0.5, T.icon.ink + T.icon.white, val.Hot.color, 1)
        Render.InkPaint(h.ink, h.frame, S, S, parts[i], 0, T.icon.ink, C.ink, 1)
    end
    Render.Paint(x.slash, val.Line.color)
    e.icon:SetAlpha(0)
    shapeAway(m.body)
    m.S = nil
    cutStep(x, 0)
    Passage.Forget(x)
    Passage.Light(x, true, cutStep, false, "SLOW")
end

local function dropped(v, id, landed)
    local o = faces[v]
    if not (o and o.on and landed) then return end
    for e, m in pairs(o.marks) do
        if e.leaving and m.id == id and not m.gone then
            m.gone = true
            return cut(v, o, m)
        end
    end
end

-- == On and off ==

-- Daylight UI placed ability e's pieces again, so all that hangs on them is drawn again at the next step.
local function dressed(v, e)
    local o = faces[v]
    local m = o and o.on and o.marks[e]
    if not m then return end
    e.icon.quadAt = nil
    for _, key in ipairs({ "S", "gone", "tagKey", "nameSize", "size", "wordsAt" }) do m[key] = nil end
end

local function paint(v)
    local o = faces[v] or build(v)
    o.v = Style.BannerValues(ns.Banners.Get, ROW, class)
    o.on = true
    DT.Shell(v, 0)
    for _, r in ipairs({ v.tint, v.endGlow, v.endLine }) do put(o, r, true) end
    for _, k in ipairs(v.ticks) do
        put(o, k.line, true)
        put(o, k.text, true)
    end
    o.back:Show()
    o.front:Show()
    track(v)
    for _, e in pairs(v.entries) do dressed(v, e) end
    stepped(v)
end

-- Daylight UI laid view v out.
local function laid(v)
    local o = faces[v]
    if o and o.on then paint(v) end
end

local function away(v)
    local o = faces[v]
    if not (o and o.on) then return end
    o.on = false
    o.back:Hide()
    o.front:Hide()
    for e, m in pairs(o.marks) do
        for _, key in ipairs({ m, m.dim, m.held }) do Passage.Forget(key) end
        shapeAway(m.body)
        for _, r in ipairs({ m.tag, m.name, m.status }) do
            Passage.End(r)
            r:Hide()
        end
        if m.cut then
            Passage.Forget(m.cut)
            m.cut.frame:Hide()
        end
        for i = 1, 4 do e.icon:SetVertexOffset(i, 0, 0) end
        e.icon.quadAt, m.fresh, m.S, m.share = nil, true, nil, 0
        e.icon:SetAlpha(1)
        e.icon:SetDesaturation(e.gray and 1 or 0)
        DT.Crop(e.icon)
    end
    for r in pairs(o.homes) do put(o, r, false) end
    DT.Shell(v, 1)
    DT.Redraw(v)
end

local function watch()
    watched = watched or DT.Watch({ Layout = laid, Step = stepped, Drop = dropped, Dress = dressed })
    return watched
end

-- == The settings' sample: Daylight UI's own, held still ==

function Look.Sample(_, host)
    local v = DT.Sample(host)
    return v and { v } or nil
end

function Look.PaintSample(v)
    if not watch() then return end
    v.frame:ClearAllPoints()
    v.frame:SetPoint("TOPLEFT")
    if faces[v] then DT.Redraw(v) else paint(v) end
end

-- How tall the sample is, in Daylight UI's units.
function Look.Tall()
    local function set(key, default) return Daylight.Setting("general", "bossTimeline." .. key) or default end
    if set("dir") == "horizontal" then return set("thick", 26) + T.room end
    return set("length", 600) + T.room / 2
end

local function wanted() return ns.ModuleOn("banners") and ns.Banners.Get("timelineOn") and DT.Available() end

function Look.Apply()
    local v = ROW and DT.View()
    if not v then return end
    if wanted() and watch() then
        on = true
        paint(v)
    elseif on then
        on = false
        away(v)
    end
end

if not ROW then return end

Daylight.Windows.OnSetting(function(scope, path)
    if scope == "PenUltimateUI" and type(path) == "string" and (path == "enabled" or path == "banners.enabled" or path == "banners.font" or path == "banners.words"
        or path == "banners.outline" or path:find("^banners%.shadow") or path:find("^banners%.timeline")) then
        Look.Apply()
    end
end)
ns.me.On("Login", Look.Apply)
ns.me.On("StyleChanged", Look.Apply)
