-- The pictures on the first-time setup's pages (Study 093): what each module and each style looks like, on a flat color.
--
-- Your frame and the combat text are the real thing: the code that draws them in play, on frames and settings of its own, so no picture
-- touches a live frame. The rest are small still drawings, made from the same builders and named colors with made-up players and numbers.
-- A picture is drawn once at its size and draws nothing after that.
--
-- Pictures.Draw(host, name, w, h, o) draws picture name into frame host, w by h px. It answers the picture, whose frame is its own.

local _, ns = ...
if not ns.ready then return end

local Render, Style, Geometry, Media, Player, Portrait, WPv = ns.Render, ns.Style, ns.Geometry, ns.Media, ns.Player, ns.Portrait, ns.WorkspacePreview
local C, S = Style.COMIC, Style.SETUP.picture

local Daylight = ns.Daylight

local Pictures = {}
ns.SetupPictures = Pictures

local BOLD, ITALIC = "AsapCondensed600", "AsapCondensed700Italic"

local GROUP = { { "SHAMAN", "Brannoc", 0.84 }, { "ROGUE", "Sable", 0.63 }, { "PRIEST", "Ysolde", 0.97 }, { "MAGE", "Ilmar", 0.62 } }
local METER = { { "SHAMAN", "Brannoc", "601", 1 }, { "ROGUE", "Sable", "523", 0.87 }, { "MAGE", "Ilmar", "468", 0.78 },
    { "HUNTER", "Corvane", "293", 0.49 }, { "PRIEST", "Ysolde", "41", 0.07 } }
local THREAT = { { "WARRIOR", "Maudra", "100%", 1 }, { "SHAMAN", "Brannoc", "72%", 0.72 }, { "ROGUE", "Sable", "51%", 0.51 } }
local QUESTS = { { "The People's Militia", "Defias Trappers", "5/15" }, { "The Killing Fields", "Harvest Watchers", "20/20", true },
    { "Red Leather Bandanas", "Bandanas", "9/15" }, { "Poor Old Blanchy", "Sacks of Oats", "3/8" }, { "Goretusk Liver Pie", "Livers", "4/8" } }

-- == The pen ==
--
-- A picture is drawn in its own units, k px each, from the top left. Pen.On draws over all that came before it.

local Pen = {}
Pen.__index = Pen

local function newPen(parent, k, x, y)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f:EnableMouse(false)
    return setmetatable({ frame = f, k = k, x = x or 0, y = y or 0 }, Pen)
end

function Pen:On(x, y, k) return newPen(self.frame, self.k * (k or 1), self.x + (x or 0) * self.k, self.y + (y or 0) * self.k) end

-- v units in whole px.
function Pen:Px(v) return math.floor(v * self.k + 0.5) end

function Pen:At(r, x, y, w, h)
    local l, t = math.floor(self.x + x * self.k + 0.5), math.floor(self.y + y * self.k + 0.5)
    local wide, tall = math.max(1, self:Px(w)), math.max(1, self:Px(h))
    r:ClearAllPoints()
    Geometry.At(r, self.frame, l, t, wide, tall)
    return wide, tall
end

-- An area at the pen's own corner, for shapes given by their points. The area, then its size in px.
function Pen:Corner(layer)
    local at = Render.Area(self.frame, layer, 0)
    return at, self:At(at, 0, 0, S.corner, S.corner)
end

function Pen:Fill(x, y, w, h, c, a, sub)
    local t = Render.Solid(self.frame, "BACKGROUND", sub or 0)
    self:At(t, x, y, w, h)
    Render.Paint(t, c, a)
    return t
end

function Pen:Image(file, x, y, w, h, c, a)
    local t = Render.Solid(self.frame, "ARTWORK", 0)
    t:SetTexture(file)
    self:At(t, x, y, w, h)
    if c then Render.Paint(t, c, a) end
    return t
end

-- Text at its middle height y; to: the side x is on. o: face, color, outline, alpha.
function Pen:Text(text, to, x, y, size, o)
    o = o or {}
    local fs, unit = Render.Text(self.frame, "GameFontHighlightSmall", o.color or C.text), Geometry.Px(self.frame, 1)
    fs:SetWordWrap(false)
    fs:SetJustifyH(to)
    Render.Font(fs, o.face or BOLD, math.max(6, self:Px(size)), { outline = o.outline or "" })
    Render.TextColor(fs, o.color or C.text, o.alpha or 1)
    fs:SetPoint(to, self.frame, "TOPLEFT", (self.x + x * self.k) * unit, -(self.y + y * self.k) * unit)
    fs:SetText(text)
    return fs
end

function Pen:Placard(line, white, drop)
    return setmetatable({ ink = math.max(1, self:Px(line)), white = math.max(white > 0 and 1 or 0, self:Px(white)), x = self:Px(drop), y = self:Px(drop) },
        { __index = Style.PLACARD })
end

-- A leaning slab, its first share in pair's colors. o: line, white, drop, lean (of its height), ground, alpha.
function Pen:Slab(x, y, w, h, color, share, o)
    o = o or {}
    local card = Render.Placard(self.frame, "BORDER", 0)
    local W, H = self:At(card.box, x, y, w, h)
    local lean = H * (o.lean or C.button.lean)
    Render.PlacardPaint(card, W, H, lean, lean, { color = o.ground or S.well, alpha = o.alpha or 1 },
        self:Placard(o.line or S.line, o.white or S.white, o.drop or 0), share and { share = share, color = color, alpha = 1 } or nil)
    return card
end

-- A shape from its corners, clockwise, y down, in an ink line and a white one.
function Pen:Shape(pts, color, line, white)
    local at, W, H = self:Corner("BACKGROUND")
    local out = {}
    for i, p in ipairs(pts) do out[i] = { p[1] * self.k, p[2] * self.k } end
    Render.FanPaint(Render.Fan(self.frame, "ARTWORK", 0), at, out, color, 1)
    line, white = (line or S.line) * self.k, (white or 0) * self.k
    if white > 0 then Render.InkPaint(Render.Ink(self.frame, "ARTWORK", 1), at, W, H, out, line - 0.5, line + white, C.white, 1) end
    Render.InkPaint(Render.Ink(self.frame, "ARTWORK", 2), at, W, H, out, -0.5, line, C.ink, 1)
end

-- A window's box: its shadow, its white and ink lines and its ground. open: the side another box goes on from.
function Pen:Box(x, y, w, h, ground, open)
    local l, o = S.line, S.white
    local top = open == "top" and 0 or l + o
    self:Fill(x - l - o + S.drop, y - top + S.drop, w + 2 * (l + o), h + top + l + o, C.drop.color, C.drop.alpha, -4)
    self:Fill(x - l - o, y - top, w + 2 * (l + o), h + top + l + o, C.white, 1, -3)
    self:Fill(x - l, y - (open == "top" and 0 or l), w + 2 * l, h + l + (open == "top" and 0 or l), C.ink, 1, -2)
    self:Fill(x, y, w, h, ground or C.panel, 1, -1)
end

-- A window's head: a band in color c, its title on a tag and a quiet word at its right.
function Pen:Head(x, y, w, h, title, wide, word, c)
    self:Fill(x, y, w, h, Style.Mix(c, C.ink, 0.6), 1, 0)
    self:Fill(x, y + h, w, 1.5, C.ink, 1, 1)
    self:Tag(x, y, wide, h - 1, C.gold)
    self:Text(title, "LEFT", x + 6, y + h / 2 - 1, h * 0.62, { face = ITALIC, color = C.ink })
    if word then self:Text(word, "RIGHT", x + w - 5, y + h / 2, h * 0.5, { color = S.dim }) end
end

function Pen:Tag(x, y, w, h, color, shape)
    local cell = Render.Cell(self.frame, "ARTWORK", 0)
    local W, H = self:At(cell.box, x, y, w, h)
    Render.CellPaint(cell, W, H, H * C.tag.lean, shape or "corner", { color = color, alpha = 1 }, { color = C.ink, alpha = 1, size = math.max(1, self:Px(2)) })
end

local function pairOf(token) return Style.M028.classes[token] end
local function class() return (select(2, UnitClass("player"))) end

-- == What the pictures are made of ==

local function rows(p, x, y, w, h, gap, list)
    for i, r in ipairs(list) do
        local at, c = y + (i - 1) * (h + gap), pairOf(r[1])
        p:Fill(x, at, w, h, S.well, 1, 0)
        p:Fill(x, at, w * r[4], h, c[1], 1, 1)
        p:Fill(x, at + h * 0.55, w * r[4], h * 0.45, c[2], 1, 2)
        local over = { outline = "OUTLINE", color = C.white }
        p:Text(i .. ". " .. r[2], "LEFT", x + 4, at + h / 2, h * 0.72, over)
        p:Text(r[3], "RIGHT", x + w - 4, at + h / 2, h * 0.72, over)
    end
end

local METER_HIGH, THREAT_HIGH = 92, 62
local function meter(p, x, y, w, open)
    p:Box(x, y, w, METER_HIGH, nil, open)
    p:Head(x, y, w, 17, "Damage done", 66, "25.2K", Style.Accent())
    rows(p, x + 4, y + 22, w - 8, 11.5, 2, METER)
end

local function threat(p, x, y, w)
    p:Box(x, y, w, THREAT_HIGH)
    p:Head(x, y, w, 17, "Threat", 42, nil, Style.Accent())
    rows(p, x + 4, y + 22, w - 8, 11, 2, THREAT)
end

local MAP, STRIP = 128, 15
local function strip(p, x, y, w)
    p:Fill(x, y, w, STRIP, C.panel, 1, 0)
    for i, word in ipairs({ "400g", "Gear 91%", "Bags 28", "60 fps" }) do
        p:Text(word, "CENTER", x + w * (i - 0.5) / 4, y + STRIP / 2, 7.5)
        if i > 1 then p:Fill(x + w * (i - 1) / 4, y, 1.5, STRIP, C.ink, 1, 1) end
    end
end

-- The map with its strip: docked, one box; else the strip under it on its own.
local function map(p, x, y, docked)
    if not docked then p:Box(x, y + MAP + 7, MAP, STRIP) end
    p:Box(x, y, MAP, docked and MAP + STRIP + 2 or MAP, S.grass)
    local g = p:On(x, y)
    local at = Render.Area(g.frame, "BACKGROUND", 0)
    g:At(at, 0, 0, MAP, MAP)
    local unit, k = Geometry.Px(g.frame, 1), g.k
    local road = { { 2, 97 }, { 34, 84 }, { 62, 78 }, { 90, 62 }, { 126, 30 } }
    for i = 1, #road - 1 do
        local a, b = road[i], road[i + 1]
        local t = Render.Unsnapped(Render.Solid(g.frame, "BACKGROUND", 2))
        Render.Stroke(t, at, { a[1] * k, a[2] * k }, { b[1] * k, b[2] * k }, 8 * k, 8 * k, unit)
        Render.Paint(t, S.road, 1)
    end
    for i, d in ipairs({ { 72, 76, 48, 30, S.lake }, { 14, 34, 9, 9, S.tree }, { 29, 28, 8, 8, S.tree }, { 78, 24, 9, 9, S.tree }, { 26, 104, 9, 9, S.tree },
        { 60, 104, 8, 8, S.tree }, { 104, 58, 8, 8, S.tree }, { 48, 54, 8, 8, S.tree } }) do
        local t = Render.Solid(g.frame, "BACKGROUND", i == 1 and 1 or 3)
        t:SetTexture(Media.DISC[64])
        g:At(t, d[1], d[2], d[3], d[4])
        Render.Paint(t, d[5], 1)
    end
    local over = p:On(x, y)
    over:Shape({ { 63, 54 }, { 69, 70 }, { 63, 66 }, { 57, 70 } }, C.white, 1.5)
    over:Shape({ { 87, 38 }, { 91, 42 }, { 87, 46 }, { 83, 42 } }, C.gold, 1.5)
    over:Tag(0, 0, 74, 14, C.paper)
    over:Text("Gravelmaw's Hollow", "LEFT", 5, 6.5, 8, { face = ITALIC, color = C.ink })
    over:Text("48.2, 61.7", "LEFT", 5, MAP - 7, 8, { outline = "OUTLINE" })
    over:Text("21:14", "RIGHT", MAP - 5, MAP - 7, 9, { outline = "OUTLINE" })
    if docked then
        over:Fill(0, MAP, MAP, 2, C.ink, 1, 4)
        strip(over, 0, MAP + 2, MAP)
    else
        strip(over, 0, MAP + 7, MAP)
    end
end

local function questsHigh(tight) return tight and 106 or 142 end
local function quests(p, x, y, tight, open)
    local h = questsHigh(tight)
    p:Box(x, y, MAP, h, nil, open)
    p:Head(x, y, MAP, 17, "Quests", 38, "5 of 25", Style.Accent())
    local step, at = tight and 8 or 10.8, y + 17 + (tight and 6 or 9)
    p:Text("Westfall", "LEFT", x + 6, at, 7.5, { color = S.dim })
    for _, q in ipairs(QUESTS) do
        p:Text(q[1], "LEFT", x + 6, at + step, tight and 7.5 or 8.5, { color = q[4] and Style.GOOD or C.text })
        p:Text(q[2], "LEFT", x + 11, at + 2 * step, tight and 7 or 8)
        p:Text(q[3], "RIGHT", x + MAP - 6, at + 2 * step, tight and 7 or 8, { color = S.dim })
        at = at + 2 * step + (tight and 0.4 or 1)
    end
end

-- The drawer's handle under a box, its arrow down while it is closed.
local function handle(p, x, y, open)
    local h = p:On()
    h:Fill(x, y, 22, 9, C.ink, 1, 0)
    h:Fill(x + 1.5, y, 19, 7.5, C.gold, 1, 1)
    local a, b = open and 5.5 or 2, open and 2 or 5.5
    local pts = open and { { x + 11, y + b }, { x + 14, y + a }, { x + 8, y + a } } or { { x + 8, y + a }, { x + 14, y + a }, { x + 11, y + b } }
    h:Shape(pts, C.ink, 0.3)
end

-- A column of the three: how they stand is the style's option id. shut: the drawer is closed.
local function column(p, x, y, id, tight, shut)
    map(p, x, y, id ~= "apart")
    if id == "apart" then
        local at = y + MAP + 7 + STRIP + 8
        quests(p, x, at, tight)
        return meter(p, x, at + questsHigh(tight) + 10, MAP)
    end
    local at = y + MAP + STRIP + 2 + S.line
    quests(p, x, at, tight, "top")
    at = at + questsHigh(tight)
    if id == "quests" then return meter(p, x, at + 22, MAP) end
    if shut then return handle(p, x + MAP / 2 - 11, at + S.line) end
    meter(p, x, at + S.line, MAP, "top")
    if id == "drawer" then handle(p, x + MAP / 2 - 11, at + METER_HIGH + 2 * S.line, true) end
end

local function groupRow(p, x, y, w, h, m, look)
    local c = pairOf(m[1])
    p:Slab(x, y, w, h, c[1], m[3], { ground = C.well })
    local over = p:On()
    if look ~= "none" then
        local z, square = h * 1.42, look == "square"
        local px, py, collection = x - z * 0.62, y + h / 2 - z / 2, look == "eyes" and "Eyes" or "Figure"
        if square then
            over:Fill(px - 2.5, py - 2.5, z + 5, z + 5, C.white, 1, 0)
            over:Fill(px - 1.5, py - 1.5, z + 3, z + 3, C.ink, 1, 1)
            over:Image(Media.PortraitIcon(collection, m[1], over:Px(z)), px, py, z, z)
        else
            local ring = over:Image(Media.DISC[64], px - 2.5, py - 2.5, z + 5, z + 5, C.ink, 1)
            ring:SetDrawLayer("BACKGROUND", 0)
            over:Image(Media.RoundIcon(collection, m[1], over:Px(z)), px, py, z, z)
        end
    end
    over:Text(m[2], "LEFT", x + h * (look == "none" and 0.5 or 0.62), y + h / 2, h * 0.55, { face = ITALIC, outline = "OUTLINE", color = C.white })
    over:Text(("%d%%"):format(m[3] * 100), "RIGHT", x + w - h * 0.45, y + h / 2, h * 0.62, { face = ITALIC, outline = "OUTLINE", color = C.white })
end

local function plate(p, x, y, w, name, share, picked)
    p:Slab(x, y, w, 20, S.enemy, share, { white = 0 })
    p:On():Text(name, "CENTER", x + w / 2, y - 10, 15, { face = ITALIC, outline = "THICKOUTLINE", color = C.white })
    p:On():Text(("%d%%"):format(share * 100), "RIGHT", x + w - 11, y + 10, 13, { face = ITALIC, outline = "OUTLINE", color = C.white })
    if not picked then return end
    for _, side in ipairs({ -1, 1 }) do
        local at = side < 0 and x - 6 or x + w + 6
        local top, tip, foot, notch = { at + side * 26, y - 4 }, { at, y + 10 }, { at + side * 26, y + 24 }, { at + side * 18, y + 10 }
        p:On():Shape(side < 0 and { top, tip, foot, notch } or { top, notch, foot, tip }, C.gold, 2.5)
    end
end

-- An action button, side units, in the look of one of the Action bars page's styles.
local function key(p, x, y, side, i, look)
    local K = Style.KEYS[look]
    local wide = K and side * K.wide or 0
    local t = p:Image(Media.BAR_SAMPLE[i], x - wide, y, side + 2 * wide, side)
    t:SetTexCoord(unpack(Render.ICON_CROP))
    local over = p:On()
    local at = Render.Area(over.frame, "ARTWORK", 0)
    local W, H = over:At(at, x - wide, y, side + 2 * wide, side)
    local pts = {}
    for n, c in ipairs(K and K.corners or { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }) do pts[n] = { c[1] * W, c[2] * H } end
    if K then Render.CutTo(t, p.frame, Media.Nearest(Media.KEYS[look], W).file) end
    local ink, white = math.max(1, over:Px(2)), K and math.max(1, over:Px(1.5)) or 0
    if white > 0 then Render.InkPaint(Render.Ink(over.frame, "ARTWORK", 1), at, W, H, pts, -white, 0, C.white, 1) end
    Render.InkPaint(Render.Ink(over.frame, "ARTWORK", 2), at, W, H, pts, -white - ink, -white, C.ink, 1)
    local word = ({ "1", "2", "3", "4", "Q", "E", "R", "F", "Z", "X", "C", "V" })[i]
    if K then
        over:Fill(x + wide * 0.4, y + 3, side * 0.27, side * 0.27, C.paper, 1, 5):SetDrawLayer("OVERLAY", 0)
        over:On():Text(word, "CENTER", x + wide * 0.4 + side * 0.135, y + 3 + side * 0.135, side * 0.24, { face = ITALIC, color = C.ink })
    else
        over:On():Text(word, "RIGHT", x + side - 3, y + side * 0.17, side * 0.27, { face = ITALIC, outline = "OUTLINE", color = C.white })
    end
end

local function keys(p, x, y, side, look, columns, count)
    local gap = look == "page" and 5 or look == "lean" and side * 0.2 + 3 or 6
    local lines = math.ceil(count / columns)
    if look == "page" then
        local pad = 7
        p:Fill(x - pad - 3, y - pad - 3, columns * (side + gap) - gap + 2 * pad + 6, lines * (side + gap) - gap + 2 * pad + 6, C.ink, 1, 0)
        p:Fill(x - pad, y - pad, columns * (side + gap) - gap + 2 * pad, lines * (side + gap) - gap + 2 * pad, C.paper, 1, 1)
    end
    local on = p:On()
    for i = 1, count do
        key(on, x + ((i - 1) % columns) * (side + gap), y + math.floor((i - 1) / columns) * (side + (look == "lean" and 6 or gap)), side, i, look)
    end
    return columns * (side + gap) - gap
end

-- == Your own frame, live ==
--
-- A player frame on a store of its own. The store holds what the option sets on the Player, and the portraits what it sets there.
-- A portrait beside the bar is drawn at a party portrait's size with no status icons on it, so the face reads in a small picture.

local faces = 0
local function face(p, host, w, h, option)
    local store, portraits = {}, Portrait.Read()
    portraits.master, portraits.enabled, portraits.collection, portraits.shape = true, true, "Figure", "round"
    for _, s in ipairs(ns.Answers.Option("face", option).sets) do
        local name, look = s[1]:match("^player/(.+)$"), s[1]:match("^portraits%.(.+)$")
        if name then store[name] = s[2] elseif look then portraits[look] = s[2] end
    end
    faces = faces + 1
    local fixture = WPv.Bind(WPv.Copy(ns.WorkspacePlayer.FIXTURE), { class = true, fixed = true, hp = 76 })
    fixture.combat, fixture.IsResting = true, false
    if portraits.player then
        portraits.playerSize = Style.PORTRAIT.party.size
        store.showThreat, store.showLeader, store.showPvP = false, false, false
    end
    local I = Player.New({ key = Player.KEY .. ".setup" .. faces, unit = "player", store = function() return store end, fixture = fixture,
        sample = true, events = false, shows = Player.KEY, portraits = function() return portraits end })
    local stage = CreateFrame("Frame", nil, p.frame)
    stage:SetSize(1, 1)
    stage:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    local f = I.Build(stage).frame
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
    I.Start(stage)

    -- All it draws, art above the body and a portrait beside it, fits the picture. The client has placed it a frame after it was made.

    function p.Fit(share)
        local l, r, t, b = Geometry.Drawn(f)
        local fl, _, ft = Geometry.ScreenRect(f)
        if not (l and fl) then return false end
        local now = stage:GetScale()
        local wide, tall = (r - l) / now, (t - b) / now
        local k = math.min(share * w / wide, 0.86 * h / tall)
        stage:SetScale(k)
        local px = Geometry.Px(stage, 1)
        stage:ClearAllPoints()
        stage:SetPoint("TOPLEFT", host, "TOPLEFT", ((w - wide * k) / 2 + (fl - l) / now * k) * px, -((h - tall * k) / 2 + (t - ft) / now * k) * px)
        return true
    end
end

-- == The combat text, live ==

local LINES = { { "miss", "Parry", false, 0.95 }, { "hit", "1,386", true, 0.75 }, { "hit", "412", false, 0.45 }, { "hit", "388", false, 0.2 } }
local function combat(p, look)
    local Text = ns.CombatText
    local view = Text.New(p.frame)
    view.look, view.still = look, true
    local at = CreateFrame("Frame", nil, p.frame)
    p:At(at, 131, 150, 1, 1)
    local scale = p.k / Text.Share() * 1.05
    local stream = view:Stream("foe", at, function() return scale end)
    local ages = {}
    for i, l in ipairs(LINES) do
        view:Say(stream, l[1], l[3], true, "%s", l[2])
        ages[i] = l[4] * Text.Get("time") / 1.35
    end
    view:Pose(stream, ages)
end

-- == Every picture ==
--
-- { the size it is drawn for in units, draw(p, o) }. One with live = true draws at the picture's own size: draw(p, o, host, w, h).

local MODULE = { 262, 194 }

local DRAW = {
    frames = { MODULE, function(p, o, host, w, h) face(p, host, w, h, o.option or "eyes") end, live = true },
    group = { MODULE, function(p, o)
        for i = 1, 3 do groupRow(p, o.option == "none" and 30 or 52, 32 + (i - 1) * 47, o.option == "none" and 202 or 190, 30, GROUP[i], o.option or "round") end
    end },
    plates = { MODULE, function(p)
        plate(p, 44, 66, 174, "Hollow Reaver", 0.83)
        plate(p, 44, 126, 174, "Gravelmaw", 0.46, true)
    end },
    bars = { MODULE, function(p) keys(p, 28, 20, 44, "lean", 4, 12) end },
    buttons = { { 355, 194 }, function(p, o)
        local side = 62
        local wide = 4 * side + 3 * (o.option == "page" and 5 or o.option == "lean" and side * 0.2 + 3 or 6)
        keys(p, (355 - wide) / 2, 32, side, o.option, 4, 8)
    end },
    buffs = { MODULE, function(p)
        for i, b in ipairs({ { 4, "4s" }, { 10, "22s" }, { 5, "41m" }, { 12, "50m" } }) do
            local x = 24 + (i - 1) * 55
            p:Fill(x - 4, 66, 54, 54, C.white, 1, 0)
            p:Fill(x - 3, 67, 52, 52, C.ink, 1, 1)
            p:Image(Media.BAR_SAMPLE[b[1]], x, 70, 46, 46):SetTexCoord(unpack(Render.ICON_CROP))
            local over = p:On()
            over:Slab(x + 4, 104, 38, 24, nil, nil, { ground = C.paper, white = 0, line = 2.5 })
            over:On():Text(b[2], "CENTER", x + 23, 116, 16, { face = ITALIC, color = C.ink })
        end
    end },
    chat = { MODULE, function(p) meter(p:On(16, 22, 1.55), 0, 0, 148) end },
    map = { MODULE, function(p) map(p:On(52, 10, 1.2), 0, 0, true) end },
    windows = { MODULE, function(p)
        local g = p:On(16, 28)
        g:Box(0, 0, 230, 134)
        g:Fill(0, 0, 230, 28, pairOf("PRIEST")[1], 1, 0)
        g:Fill(0, 28, 230, 3, C.ink, 1, 1)
        g:Text("Ysolde Dawnmere", "LEFT", 10, 14, 15, { face = ITALIC, color = C.ink })
        local over = g:On()
        over:Fill(192, 0, 38, 28, C.gold, 1, 0)
        over:Fill(190, 0, 3, 28, C.ink, 1, 1)
        over:Text("60", "CENTER", 212, 14, 15, { face = ITALIC, color = C.ink })
        for i, t in ipairs({ { "Priest", pairOf("PRIEST")[1], C.ink }, { "Human", C.button.fill, C.text } }) do
            local x = 10 + (i - 1) * 62
            over:Slab(x, 40, 54, 17, nil, nil, { ground = t[2], white = 0, line = 2 })
            over:On():Text(t[1], "CENTER", x + 27, 48.5, 11, { face = ITALIC, color = t[3] })
        end
        over:Text("Guild", "LEFT", 10, 71, 11, { color = S.dim })
        over:Text("The Last Lantern", "RIGHT", 220, 71, 11, { color = Style.GOOD })
        over:Text("Item level", "LEFT", 10, 88, 11, { color = S.dim })
        over:Text("61", "RIGHT", 220, 88, 11)
        over:Slab(10, 104, 208, 17, pairOf("PRIEST")[1], 0.84, { white = 0, line = 2, lean = 0 })
        over:On():Text("84%", "RIGHT", 214, 112.5, 11, { face = ITALIC, outline = "OUTLINE", color = C.white })
    end },
    column = { { 157, 440 }, function(p, o) column(p, 15, 15, o.option, o.tight) end },
    drawer = { { 330, 440 }, function(p, o)
        column(p, 25, 15, "drawer", o.tight, true)
        column(p, 177, 15, "drawer", o.tight)
    end },
    threat = { { 355, 194 }, function(p, o)
        local at = ({ left = { 178, 45, 26, 45 }, right = { 27, 45, 179, 45 }, below = { 103, 14, 103, 117 }, free = { 30, 24, 180, 110 } })[o.option]
        meter(p, at[1], at[2], 150)
        threat(p, at[3], at[4], 146)
    end },
    text = { MODULE, function(p, o)
        plate(p, 56, 164, 150, "", 0.46)
        combat(p, o.option)
    end },
}

function Pictures.Draw(host, name, w, h, o)
    local d = DRAW[name]
    local size = d[1]
    local k = math.min(w / size[1], h / size[2])
    local p = newPen(host, k, (w - size[1] * k) / 2, (h - size[2] * k) / 2)
    p.frame:SetClipsChildren(true)
    d[2](p, o or {}, host, w, h)
    return p
end

-- == A color preset ==

-- A small window in preset id's own colors, w by h of the page's px, over the whole of host: its name, a few words, a box and a bar.
function Pictures.Preset(host, w, h, id, name, words)
    local PR, given = Style.PRESET, {}
    for _, p in ipairs(Style.PRESETS) do if p[1] == id then given = p[4] end end
    local function v(g)
        if given[g] ~= nil then return given[g] end
        return ns.Links.GLOBAL[g].default
    end
    local mine, k = pairOf(class()) or { Style.Accent(), Style.Accent() }, host.w / w
    local p = newPen(host, k)
    p:Fill(0, 0, w, h, v("color.ground"), 1, 0)
    local dots = { alpha = 1, color = Style.Mix(v("color.ground"), mine[2], 0.35) }
    local low = p:Fill(0, 168, w, h - 168, v("color.ground"), 1, 1)
    Render.TitlePaint(low, nil, { color = v("color.ground"), alpha = 1, dots = dots }, p:Px(w), p:Px(h - 168), k)
    local bar, byClass = p:Fill(0, 0, w, 46, C.ink, 1, 1), v("bar.source") == "class"
    Render.TitlePaint(bar, { color = v("color.strip"), alpha = 1 },
        byClass and { color = Style.Sink(mine[2], PR.bar), alpha = 1, dots = { color = Style.Sink(mine[2], PR.dots), alpha = 1 } } or nil, p:Px(w), p:Px(46), k)
    p:Fill(0, 46, w, 3, C.ink, 1, 3)
    local over = p:On()
    local title = over:Text(name, "LEFT", 13, 16, 21, { face = ITALIC, color = C.ink })
    p:Tag(0, 0, (title:GetStringWidth() or 0) / Geometry.Px(over.frame, 1) / k + 38, 33, v("color.gold"))
    over:Text(words, "LEFT", 17, 71, 18)

    -- The box, its header plain or in the class's color.

    local x, wide, head = 17, w - 34, v("box.source") == "class" and mine[1] or v("color.head")
    p:Fill(x - 3, 89, wide + 6, 76, C.ink, 1, 2)
    p:Fill(x, 92, wide, 36, head, 1, 3)
    p:Fill(x, 131, wide, 31, v("color.strip"), 1, 3)
    over:Text("Attributes", "LEFT", x + 14, 110, 20, { face = ITALIC, color = v("box.source") == "class" and Style.Letters(mine[1]) or Style.Mix(mine[1], C.white, 0.3) })
    over:Text("Strength", "LEFT", x + 14, 146.5, 18, { color = v("color.quiet") })
    over:Text("51", "RIGHT", x + wide - 14, 146.5, 18, { color = v("color.good") })

    -- The bar, with the band along its foot.

    local y, long, tall = h - 50, w * 0.55, 32
    p:Fill(x - 3, y - 3, long + 6, tall + 6, C.ink, 1, 2)
    p:Fill(x, y, long, tall, v("color.field"), 1, 3)
    local full, lean, foot = long * 0.82, tall * 0.3, v("foot.size")
    local at = over:Corner("BACKGROUND")
    local function quad(from, sub, color, alpha)
        local a, b = x + full - lean * from, x + full - lean
        local pts = { { x * k, (y + tall * from) * k }, { a * k, (y + tall * from) * k }, { b * k, (y + tall) * k }, { x * k, (y + tall) * k } }
        Render.FanPaint(Render.Fan(over.frame, "BACKGROUND", sub), at, pts, color, alpha)
    end
    quad(0, 1, mine[1], 1)
    if v("foot.opacity") > 0 then quad(1 - foot, 2, v("foot.color"), v("foot.opacity")) end
    p:On():Text("82%", "RIGHT", x + long - 8, y + tall / 2, 20, { face = ITALIC, outline = "OUTLINE", color = C.white })
    return p
end

-- == Where everything sits ==
--
-- A screen in small, each thing where its mover puts it: { Daylight UI's mover, its size in Daylight UI's units, how it is drawn, PinnoUI's
-- own mover }.

-- A body with its eyes above it, as wide as the body and leaning in to it.
local function little(art, color, share)
    return function(p, x, y, w, h)
        local c, token = color(), art()
        local E, on = Style.EYES.art[token], p:On()
        local top, foot, k = y, y + h * 0.56, on.k
        local at, W, H = on:Corner("BACKGROUND")
        local function px(pts)
            local out = {}
            for i, q in ipairs(pts) do out[i] = { q[1] * k, q[2] * k } end
            return out
        end
        local pts = px({ { x, top }, { x + w, top + h * 0.12 }, { x + w * 0.95, foot }, { x + w * 0.05, foot } })
        local wide = w * E.zoom
        local high = wide / E.aspect
        local t = Render.Solid(on.frame, "ARTWORK", 0)
        t:SetTexture(Media.EyeFile(token))
        Render.Patch(t, on.frame, at, W, H, pts, { (x + w / 2 - wide * E.x) * k, ((top + foot) / 2 - high * E.y) * k, wide * k, high * k })
        Render.Paint(t, Style.EyeColor(c), 1)
        Render.InkPaint(Render.Ink(on.frame, "ARTWORK", 1), at, W, H, pts, 0.6 * k, 1.6 * k, C.white, 1)
        Render.InkPaint(Render.Ink(on.frame, "ARTWORK", 2), at, W, H, pts, -0.4 * k, 0.6 * k, C.ink, 1)
        p:On():Slab(x, foot, w, h * 0.44, c, share, { line = 1.2, white = 0.8 })
    end
end
local function window(p, x, y, w, h)
    p:Box(x, y, w, h)
    p:Fill(x, y, w, math.min(h, 7), Style.Mix(Style.Accent(), C.ink, 0.6), 1, 0)
    p:Fill(x, y, math.min(w * 0.4, 24), math.min(h, 6), C.gold, 1, 1)
end
local PLACES = {
    { "chat", { 540, 300 }, window },
    { "infopanel", { 266, 266 }, function(p, x, y, w, h)
        window(p, x, y + h + 6, w, h * 0.8)
        for i = 1, 5 do p:Fill(x + 4, y + h + 12 + i * 6, w * (i % 2 == 1 and 0.6 or 0.45), 2, i == 3 and Style.GOOD or S.dim, 1, 2) end
        p:Box(x, y, w, h, S.grass)
        p:On():Shape({ { x + w / 2, y + h / 2 - 4 }, { x + w / 2 + 3, y + h / 2 + 4 }, { x + w / 2 - 3, y + h / 2 + 4 } }, C.white, 0.8)
    end },
    { "infopanel.meter", { 300, 220 }, function(p, x, y, w, h)
        window(p, x, y, w, h)
        for i, r in ipairs(METER) do
            local tall = (h - 10) / 5
            if tall > 2 then p:Fill(x + 2, y + 8 + (i - 1) * tall, (w - 4) * r[4], tall - 1.2, pairOf(r[1])[1], 1, 2) end
        end
    end, "meter.main" },
    { "unitframes.party", { 230, 330 }, function(p, x, y, w, h)
        for i, m in ipairs(GROUP) do
            p:Slab(x, y + (i - 1) * h / 4, w, h / 4 * 0.52, pairOf(m[1])[1], m[3], { line = 1.2, white = 0.8 })
        end
    end, "party" },
    { "unitframes.player", { 330, 150 }, little(class, Style.Accent, 0.82), "player" },
    { "unitframes.target", { 330, 150 }, little(function() return "BOSS" end, function() return S.enemy end, 1), "target" },
    { "actionbars.main", { 180, 140 }, false }, { "actionbars.bar2", { 180, 140 }, false },
}
local SCREEN = { 520, 292 }

-- spot(Daylight UI's mover, PinnoUI's) gives a thing's place as Daylight UI keeps it, x and y from the screen's middle, or nil. wide, high:
-- the screen's size in its units.
function Pictures.Places(host, w, h, spot, wide, high)
    local k = math.min(w / SCREEN[1], h / SCREEN[2])
    local p = newPen(host, k, (w - SCREEN[1] * k) / 2, (h - SCREEN[2] * k) / 2)
    p.frame:SetClipsChildren(true)
    local z = math.min(SCREEN[1] / wide, SCREEN[2] / high)
    for _, d in ipairs(PLACES) do
        local x, y = spot(d[1], d[4] and Daylight.Mover.MINE .. d[4])
        if x then
            local pw, ph = d[2][1] * z, d[2][2] * z
            local left = math.max(4, math.min(SCREEN[1] - pw - 4, SCREEN[1] / 2 + x * z - pw / 2))
            local top = math.max(4, math.min(SCREEN[2] - ph - 4, SCREEN[2] / 2 - y * z - ph / 2))
            local on = p:On()
            if d[3] then
                d[3](on, left, top, pw, ph)
            else
                local side = pw / 4 - 1.5
                for i = 1, 12 do
                    local kx, ky = left + ((i - 1) % 4) * (side + 1.5), top + math.floor((i - 1) / 4) * (side + 1.5)
                    on:Fill(kx - 1, ky - 1, side + 2, side + 2, C.ink, 1, 0)
                    on:Image(Media.BAR_SAMPLE[i], kx, ky, side, side)
                end
            end
        end
    end
    return p
end
