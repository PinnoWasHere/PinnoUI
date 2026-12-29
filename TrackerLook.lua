-- The quest tracker's words in the comic look (Study 070): "Quests" on the title tag in the box's corner, the other headings in the
-- title face and the class color, zone names on paper tags, quest titles light and green once ready, and no ring or question mark beside them.
--
-- Windows.lua calls this after each of Daylight UI's paints of a row. Daylight UI keeps every text, size, font, place and click; a row's
-- mark comes back under the pointer, because clicking it makes the quest the priority one. The priority quest and a failed one keep
-- theirs. Off, Daylight UI paints its rows again.

local _, ns = ...
if not ns.ready then return end

local Style, Passage, Render, Geometry = ns.Style, ns.Passage, ns.Render, ns.Geometry
local K, Q = ns.Windows.Kit, ns.Daylight.Windows.Quests

local Look = {}
K.Tracker = Look

local INK = Style.TRACKER
local WEAK = { __mode = "k" }
local rows = setmetatable({}, WEAK)                 -- a quest's row -> the quest whose marks are put away
local inks = setmetatable({}, WEAK)                 -- a title's line -> { its color now, key: its row's quest }
local tagged                                        -- the header on the title tag
local zones = setmetatable({}, WEAK)                -- a zone's row -> the tag under its name (Render.Placard)

-- The color of a heading that is on no tag.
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

-- A heading's size in reference px: a window title's.
function Look.HeadSize() return sized(Style.TYPE.title.size, "header", INK.headUnits) end

local color = ns.Render.TextColor

-- == Headings ==

-- Header block hf over body b. first: it lies in the box's corner, on the title tag.
function Look.Header(hf, b, first)
    local blk = hf.block
    if not blk then return end
    local tag = first and b and ns.Links.TitleTag() ~= nil
    hf.label:SetText(blk.label)
    if not blk.ink then color(hf.count, INK.quiet) end
    if tagged == hf and not tag then
        tagged = nil
        if b then K.TitleAway(b) end
    end
    local px = Look.HeadSize()
    ns.Daylight.Windows.PlainFace(hf.label, true, ns.Media.FontFile(Style.TYPE.title.font), px)
    if tag then
        tagged = hf
        return K.Title(b, b.host, hf.label, px)
    end
    color(hf.label, Look.HeadInk())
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
    local H = math.floor(size * Z.high / px + 0.5)
    local lean = math.floor(H * Z.lean + 0.5)
    local out = lean + math.floor(size * Z.pad / px + 0.5)
    local W = math.floor(wide / px + 0.5) + 2 * out
    o.box:ClearAllPoints()

    -- The name can stand between two px of its row. This puts the tag on whole ones, or its edges are drawn gray.

    local _, _, _, _, y = fs:GetPoint(1)
    local tall = fs:GetHeight()
    y, tall = Geometry.Readable(y) and y or 0, Geometry.Readable(tall) and tall or 0
    o.box:SetPoint("TOPLEFT", fs, "TOPLEFT", -out * px, math.floor((y + (H * px - tall) / 2) / px + 0.5) * px - y)
    o.box:SetSize(W * px, H * px)
    Render.PlacardPaint(o, W, H, lean, lean, v, Z.lines)
    color(fs, Style.Light(v.color) > Style.TIP.dark and Style.CHAT_TAG.text or INK.title)
    return true
end

function Look.Zone(f)
    if not f.block then return end
    local v, Face, Z = K.values.tracker.zone, ns.Daylight.Windows, INK.zone
    Q.ZoneRoom(v.alpha > 0 and Z.top or nil, v.alpha > 0 and Z.gap or nil)
    f.label:SetText(f.block.label)
    color(f.count, INK.quiet)
    local on = v.alpha > 0 and Face.PlainFace(f.label, true, ns.Media.FontFile(Style.TYPE.title.font), sized(Z.size, "zone", Z.units))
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

-- The marks of row f at its share of light, over the share Daylight UI dims the row to.
local function marks(f)
    local q = rows[f]
    if not q then return end
    local a = (q.focus and 1 or Passage.Lit(f)) * (f.dim or 1)
    f.ring:SetAlpha(a)
    f.ready:SetAlpha(a)
end

local function titleInk(q)
    if q.state == "failed" or K.values.levelTitles then return nil end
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
    if not (q and q.state ~= "popup") then return Look.RowAway(f) end
    if rows[f] and rows[f].id ~= q.id then Passage.Forget(f) end
    rows[f] = q
    title(f, q)
    marks(f)
end

function Look.RowAway(f)
    if not rows[f] then return end
    rows[f] = nil
    Passage.Forget(f)
    f.ring:SetAlpha(f.dim or 1)
    f.ready:SetAlpha(f.dim or 1)
end

-- After Daylight UI lights row f (on) or dims it.
function Look.Hover(f, on)
    if rows[f] then Passage.Light(f, on and true or false, marks) end
end

Look.Dim = marks

-- == Off ==

function Look.Away()
    for f in pairs(rows) do Look.RowAway(f) end
    for hf in pairs(K.TrackerHeaders()) do
        ns.Daylight.Windows.PlainFace(hf.label, false)
    end
    for f in pairs(zones) do Look.ZoneAway(f) end
    Q.ZoneRoom()
    tagged = nil
    Q.Redraw()
end
