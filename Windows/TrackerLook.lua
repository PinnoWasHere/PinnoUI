-- The quest tracker in the comic look (Study 080): each heading on a badge in the color of its kind with a line to its count, each zone
-- name on a paper tag, and quests as plain words with the game's own symbol: light titles, green once ready, over quiet objectives.
-- On Forever the heading at the top of the list is a bigger block in the box's corner, and quests have no symbol (Style.TRACKER.corner).
-- The quest you track has a plate or a pointer (TrackerMark.lua). The shorter list has smaller tags and less room (Style.TRACKER.tight).
--
-- Windows.lua calls this after each of Daylight UI's paints of a row. Daylight UI keeps every text, size, font and click. Its own mark
-- takes the symbol's place under the pointer, because clicking it makes the quest the priority one. A failed quest keeps its own, and the
-- priority one while its mark is at 0. Off, Daylight UI paints its rows again.

local _, ns = ...
if not ns.ready then return end

local Style, Passage, Render, Geometry = ns.Style, ns.Passage, ns.Render, ns.Geometry
local K, Q = ns.Windows.Kit, ns.Daylight.Windows.Quests

local Look = {}
K.Tracker = Look

local INK = Style.TRACKER
local WEAK = { __mode = "k" }
local rows = setmetatable({}, WEAK)                 -- a quest's row -> the quest whose marks are put away
local tagged                                        -- the heading on the block in the corner
local inks = setmetatable({}, WEAK)                 -- a title's line -> { its color now, key: its row's quest }
local zones = setmetatable({}, WEAK)                -- a zone's row -> the tag under its name (Render.Placard)
local heads = setmetatable({}, WEAK)                -- a heading's row -> the same
local symbols = setmetatable({}, WEAK)              -- a quest's row -> { t: its symbol, key: its quest, art: the picture it goes to, k: how far }
local dones = setmetatable({}, WEAK)                -- a quest's row -> the word at the right of a ready one

-- The color of a heading that is on no badge.
function Look.HeadInk()
    local c = Style.WindowPigment()
    return Style.Mix(c, Style.COMIC.white, INK.headLift)
end

-- size reference px, by Daylight UI's own size setting key, whose default is units.
local function sized(size, key, units)
    local now = ns.Daylight.Setting("Quests", "sizes." .. key)
    if not Geometry.Readable(now) or type(now) ~= "number" then now = units end
    return size * now / units
end

local color = ns.Render.TextColor

-- == The shorter list ==

local tight                                         -- whether the list has its shorter sizes now; nil: not laid out yet
local laid                                          -- what Daylight UI's rooms are set for

-- Gives Daylight UI the rooms of the list as it is now. glide: its rows move there.
local function rooms(glide)
    if tight == nil then tight = K.values.tight end
    local zone = K.values.tracker.zone.alpha > 0
    local key = (tight and "tight" or "full") .. (zone and ":zone" or "")
    if laid == key then return end
    laid = key
    local Z = tight and INK.tight or INK.zone
    Q.Room("ZONE_TOP", zone and Z.top or nil, glide)
    Q.Room("ZONE_GAP", zone and Z.gap or nil, glide)
    for name, units in pairs(INK.tight.rooms) do Q.Room(name, tight and units or nil, glide) end
end

-- The list out of sight by share, 0 to 1. Once it is out whole, it takes its other sizes and comes back.
local function veil(_, share)
    Q.Veil(1 - share)
    if tagged then tagged.label:SetAlpha(1 - share) end
    Look.Mark.Fade()
    if share < 1 then return end
    tight = K.values.tight
    rooms(true)
    Passage.Light(Look, false, veil)
end

-- Brings the list to the length the player picked: it fades out, and in again as its rows move.
function Look.Tight()
    if tight ~= nil then Passage.Light(Look, tight ~= K.values.tight, veil) end
end

-- A heading's size in reference px: a window title's.
function Look.HeadSize() return sized(Style.TYPE.title.size * (tight and INK.tight.title or 1), "header", INK.headUnits) end

-- == Headings ==

-- Whether header block hf stands at the top of the list. Daylight UI keeps "Quests" on the list itself, out of the rows' clip, wherever it
-- stands (Tracker.PIN); on retail Campaign can stand over it.
function Look.Tops(hf)
    local T, blk = Q.Tracker(), hf.block
    return T ~= nil and hf:GetParent() == T.content and not (blk and type(blk.y) == "number" and blk.y > 0.5)
end

-- The look { color, alpha } of the badge under heading id (Daylight UI's section: "quests", "campaign").
function Look.Badge(id, v) return v[INK.kinds[id] or "other"] end

-- Lays the line of heading hf from x units to its count, down units under the row's top. Both ends hang from the row's top, so the line
-- follows a count that grows.
local function line(hf, x, down)
    local r, gap = hf.rule, INK.badge.gap
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", hf, "TOPLEFT", x + gap, -down)
    r:SetPoint("TOPRIGHT", hf.count, "TOPLEFT", -gap, Q.HeaderTop() - down)
end

-- The title bar along the top of the list's body b, down to the foot of heading hf's block in its corner, at the block's opacity share.
-- No hf: none.
function Look.Strip(b, hf, share)
    local t, bar = b.titleStrip, Style.TitleBar
    local top, foot = b:GetTop(), hf and hf.label:GetBottom()
    if not (hf and bar and Geometry.Readable(top) and Geometry.Readable(foot)) then
        if t then Render.TitleAway(t) end
        return
    end
    if not t then
        t = Render.Solid(b.host, "BACKGROUND", Render.GROUND.tint)
        b.titleStrip = t
    end
    local d, px = K.Inset(b.host, K.values.tracker, 0), Geometry.Px(b.host, 1)
    local high = math.max(px, top - foot + Style.COMIC.tag.pad * px / 2 - d)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", b, "TOPLEFT", d, -d)
    t:SetPoint("TOPRIGHT", b, "TOPRIGHT", -d, -d)
    t:SetHeight(high)
    K.TitleBar(t, nil, bar, b, high, share)
    t:Show()
end

-- Header block hf over body b: its name on a badge in the color of its kind, and a line in that color to its count.
function Look.Header(hf, b)
    local blk, Face = hf.block, ns.Daylight.Windows
    if not blk then return end
    rooms()
    local v, fs = Look.Badge(blk.id, K.values.tracker), hf.label
    fs:SetText(blk.label)
    if not blk.ink then color(hf.count, INK.quiet) end
    local on = v.alpha > 0
    local corner = on and INK.corner and b and Look.Tops(hf)
    if tagged == hf and not corner then
        tagged = nil
        if b then
            K.TitleDrop(b)
            Look.Strip(b)
        end
    end
    Face.PlainFace(fs, true, ns.Media.FontFile(Style.TYPE.title.font),
        on and not corner and sized(tight and INK.tight.badge or INK.badge.size, "header", INK.headUnits) or Look.HeadSize())
    if corner then
        tagged = hf
        if heads[hf] then Render.PlacardAway(heads[hf]) end
        Look.Strip(b, hf, v.alpha)
        return K.Title(b, b.host, fs, Look.HeadSize(), { color = v.color, alpha = v.alpha, text = Style.Letters(v.color) })
    end
    local unit, size, tall = Geometry.Px(hf, 1), select(2, fs:GetFont()), fs:GetHeight()
    if not (Geometry.Readable(size) and Geometry.Readable(tall)) then return end
    if not heads[hf] then
        heads[hf] = Render.Placard(hf, "BACKGROUND", 1)
        heads[hf].box:Hide()
    end
    local x, top, H, out = 0, Q.HeaderTop(), Look.TagSize(size, unit)
    if on then
        x, top = (out + INK.zone.lines.ink) * unit, (INK.zone.lines.ink + math.max(0, H - tall / unit) / 2) * unit
    end
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", hf, "TOPLEFT", x, -top)
    if not Look.ZoneTag(heads[hf], fs, size, v) then color(fs, Look.HeadInk()) end
    if INK.corner then return end
    local wide = fs:GetStringWidth()
    line(hf, 2 * x + (Geometry.Readable(wide) and wide or 0), math.floor((top + tall / 2) / unit) * unit)
end

-- A tag's height and the room past its name at each end, in px of unit units, for a name of font size units.
function Look.TagSize(size, unit)
    local Z = INK.zone
    local H = math.floor(size * Z.high / unit + 0.5)
    return H, math.floor(H * Z.lean + 0.5) + math.floor(size * Z.pad / unit + 0.5)
end

-- Paints tag o (Render.Placard) behind the zone name fs, of font size units, in layer v, and gives the name the color that reads on it.
-- False with no tag: v is at 0, or the client has no size for the name.
function Look.ZoneTag(o, fs, size, v)
    local wide = fs:GetStringWidth()
    if v.alpha <= 0 or not (Geometry.Readable(wide) and Geometry.Readable(size)) or wide <= 0 then
        Render.PlacardAway(o)
        return false
    end
    local Z, px = INK.zone, Geometry.Px(o.host, 1)
    local H, out = Look.TagSize(size, px)
    local lean = math.floor(H * Z.lean + 0.5)
    local W = math.floor(wide / px + 0.5) + 2 * out
    o.box:ClearAllPoints()

    -- The name can stand between two px of its row. This puts the tag on whole ones, or its edges are drawn gray.

    local _, _, _, _, y = fs:GetPoint(1)
    local tall = fs:GetHeight()
    y, tall = Geometry.Readable(y) and y or 0, Geometry.Readable(tall) and tall or 0
    o.box:SetPoint("TOPLEFT", fs, "TOPLEFT", -out * px, math.floor((y + (H * px - tall) / 2) / px + 0.5) * px - y)
    o.box:SetSize(W * px, H * px)
    Render.PlacardPaint(o, W, H, lean, lean, v, Z.lines)
    color(fs, Style.Letters(v.color))
    return true
end

function Look.Zone(f)
    if not f.block then return end
    local v, Face, Z = K.values.tracker.zone, ns.Daylight.Windows, INK.zone
    rooms()
    f.label:SetText(f.block.label)
    color(f.count, INK.quiet)
    local on = v.alpha > 0 and Face.PlainFace(f.label, true, ns.Media.FontFile(Style.TYPE.title.font), sized(tight and INK.tight.zone or Z.size, "zone", Z.units))
    if on then
        if not zones[f] then
            zones[f] = Render.Placard(f, "BACKGROUND", 0)
            zones[f].box:Hide()
        end
        on = Look.ZoneTag(zones[f], f.label, select(2, f.label:GetFont()), v)
    end
    if on then return end
    Look.ZoneAway(f)
    color(f.label, INK.quiet)
end

function Look.ZoneAway(f)
    if not zones[f] then return end
    Render.PlacardAway(zones[f])
    ns.Daylight.Windows.PlainFace(f.label, false)
end

-- Every zone name again: its tag's color or opacity changed. With no tag made yet, Daylight UI paints the list again.
function Look.Zones()
    if not next(zones) then return Q.Redraw() end
    for f in pairs(zones) do if f:IsShown() then Look.Zone(f) end end
end

-- == Quests ==

-- The marks of row f at its share of light, over the share Daylight UI dims the row to: Daylight UI's own comes as the symbol goes.
local function marks(f)
    local q, s, dim = rows[f], symbols[f], f.dim or 1
    if not q then return end
    local lit = q.focus and not Look.Mark.Draws() and 1 or Passage.Lit(f)
    f.ring:SetAlpha(lit * dim)
    f.ready:SetAlpha(lit * dim)
    if s then s.t:SetAlpha((1 - lit) * s.k * dim * K.values.tracker.mark.alpha) end
    if dones[f] then dones[f]:SetAlpha(dones[f].k * dim) end
end

-- The symbol of quest q as the game's own log has it, or nil: a quest that failed, and one the client has no picture for.
local function symbol(f, q)
    local art = q.state ~= "failed" and Q.Symbol(q) or nil
    local s = symbols[f]
    if not s then
        if not art then return end
        s = { t = Render.Icon(f), k = 0 }
        s.t:SetPoint("CENTER", f.ring, "CENTER")
        symbols[f] = s
    end
    local size, same = tight and INK.tight.mark or INK.mark, s.key == f.key
    s.t:SetSize(size, size)
    if same and s.art == art then return end
    local was = same and s.art or nil
    s.key, s.art = f.key, art

    -- Another picture on the same quest: the old one goes, then the new one comes.

    local function step(k)
        local now = k < 0.5 and was or art
        if now then Render.GameArt(s.t, now) end
        s.k = (was and k < 0.5) and 1 - 2 * k or art and (was and 2 * k - 1 or k) or 0
        marks(f)
    end
    if not Q.Ease("quests:symbol:" .. tostring(f.key), 0, 1, not same, step) then step(1) end
end

-- The word at the right of a ready quest's title, while the title leaves room for it.
local function done(f, q)
    local l, fs = f.lines.title, dones[f]
    local ln = f.block.lines and f.block.lines[1]
    local on = l ~= nil and ln ~= nil and q.state == "ready" and not (ln.party or ln.voice or ln.note or ln.slots and #ln.slots > 0)
    if not fs then
        if not on then return end
        fs = Render.Text(f, nil, INK.ready)
        dones[f] = fs
        fs.k = 0
    end
    if on then
        Render.Face(fs, l.label:GetFont())
        fs:SetText(DONE)
        fs:ClearAllPoints()
        fs:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -ln.y)
        local title, own, wide = l.label:GetStringWidth(), fs:GetStringWidth(), f:GetWidth()
        local tag = l.tag:IsShown() and l.tag:GetWidth() + INK.gap or 0
        on = Geometry.Readable(title) and Geometry.Readable(own) and Geometry.Readable(wide)
            and title + tag + own + 2 * INK.gap + Q.TitleX() <= wide
    end
    local to, same = on and 1 or 0, fs.key == f.key
    if same and fs.to == to then return end
    local from = fs.k
    fs.key, fs.to = f.key, to
    local function step(k)
        fs.k = from + (to - from) * k
        marks(f)
    end
    if not Q.Ease("quests:done:" .. tostring(f.key), 0, 1, not same, step) then step(1) end
end

-- Whether the titles have Daylight UI's colors: by level, or the one color the player picked.
function Look.TheirTitles(v) return (v or K.values).levelTitles or ns.Daylight.Setting("Quests", "colors.titleMode") == "one" end

-- The color of the words named key ("objective", "count", "done") under a title, or nil for Daylight UI's: by progress, or the color the player picked.
function Look.WordInk(key, v)
    if (v or K.values).levelTitles or ns.Daylight.Setting("Quests", "objColors") ~= "plain" or not ns.Daylight.IsDefault("Quests", "colors." .. key) then return nil end
    return INK.quiet
end

local QUIET = { obj = true, text = true, turnin = true, waypoint = true }

local function words(f)
    local objective, done, count = Look.WordInk("objective"), Look.WordInk("done"), Look.WordInk("count")
    for _, l in pairs(f.lines) do
        if QUIET[l.kind] and l.label then
            local ink = objective
            if l.kind == "obj" and l.last and l.last.done then ink = done end
            if ink then color(l.label, ink) end
            if l.count and count then color(l.count, count) end
        end
    end
end

local function titleInk(q)
    if q.state == "failed" or Look.TheirTitles() then return nil end
    if q.focus and ns.Daylight.Setting("Quests", "colors.focusTitle") == true then return nil end
    return q.state == "ready" and INK.ready or INK.title
end

-- Eases the title from the color it had to its own, over Daylight UI's own ease of it.
local function title(f, q)
    local l = f.lines.title
    if not (l and l.last) then return end
    local to, was = titleInk(q), inks[l]
    if not to then
        inks[l] = nil
        return
    end
    l.last = { to[1], to[2], to[3] }
    inks[l] = { to, key = f.key }
    local from = was and was.key == f.key and was[1] or to
    local function step(k) color(l.label, Style.Mix(from, to, k)) end
    if not Q.Ease("quests:title:" .. tostring(f.key), 0, 1, from == to, step) then step(1) end
end

function Look.Row(f)
    local q = f.block and f.block.quest
    rooms()
    Q.Room("OBJ_X", INK.mark and Q.TitleX() or nil)
    words(f)
    if not (q and q.state ~= "popup") then return Look.RowAway(f) end
    if rows[f] and rows[f].id ~= q.id then Passage.Forget(f) end
    rows[f] = q
    title(f, q)
    if INK.mark then
        symbol(f, q)
        done(f, q)
    end
    Look.Mark.Row(f, q)
    marks(f)
end

function Look.RowAway(f)
    if not rows[f] then return end
    rows[f] = nil
    Look.Mark.Row(f)
    Passage.Forget(f)
    f.ring:SetAlpha(f.dim or 1)
    f.ready:SetAlpha(f.dim or 1)
    local s, fs = symbols[f], dones[f]
    if s then
        s.key, s.art, s.k = nil, nil, 0
        s.t:SetAlpha(0)
    end
    if fs then
        fs.key, fs.to, fs.k = nil, nil, 0
        fs:SetAlpha(0)
    end
end

-- Every quest's symbol again: its opacity changed.
function Look.Marks() for f in pairs(rows) do marks(f) end end

-- The tracked quest's mark again: its kind, color, opacity or size changed.
function Look.Tracked()
    for f, q in pairs(rows) do
        if q.focus then
            Look.Mark.Row(f, q)
            marks(f)
        end
    end
end

-- After Daylight UI lights row f (on) or dims it.
function Look.Hover(f, on)
    if rows[f] then Passage.Light(f, on and true or false, marks) end
end

function Look.Dim(f)
    marks(f)
    Look.Mark.Fade()
end

-- == Off ==

function Look.Away()
    for f in pairs(rows) do Look.RowAway(f) end
    for hf in pairs(K.TrackerHeaders()) do
        ns.Daylight.Windows.PlainFace(hf.label, false)
        if heads[hf] then Render.PlacardAway(heads[hf]) end
    end
    for f in pairs(zones) do Look.ZoneAway(f) end
    for _, name in ipairs({ "ZONE_TOP", "ZONE_GAP", "OBJ_X" }) do Q.Room(name) end
    for name in pairs(INK.tight.rooms) do Q.Room(name) end
    Passage.Forget(Look)
    Q.Veil(1)
    tagged, tight, laid = nil, nil, nil
    Q.Redraw()
end
