-- The pictures on the first-time setup's pages (Study 093): what each module and each style looks like, on a flat color.
--
-- Your frame is the real thing: the code that draws it in play, on a frame and settings of its own, so no picture touches a live frame. So
-- are those of Samples.lua. The rest are small still drawings, made from the same builders and named colors with made-up players and numbers.
--
-- Pictures.Draw(host, name, w, h, o) draws picture name into frame host, w by h px. It answers the picture, whose frame is its own.

local _, ns = ...
if not ns.ready then return end

local Render, Style, Geometry, Media, Player, Portrait, WPv = ns.Render, ns.Style, ns.Geometry, ns.Media, ns.Player, ns.Portrait, ns.WorkspacePreview
local C, S = Style.COMIC, Style.SETUP.picture

local Daylight = ns.Daylight

local Pictures = {}
ns.SetupPictures = Pictures

local BOLD, ITALIC = "AsapCondensed600", "AsapCondensed600Italic"

local GROUP = { { "SHAMAN", "Brannoc", 0.84 }, { "ROGUE", "Sable", 0.63 }, { "PRIEST", "Ysolde", 0.97 }, { "MAGE", "Ilmar", 0.62 } }
local METER = { { "SHAMAN", "Brannoc", "601", 1 }, { "ROGUE", "Sable", "523", 0.87 }, { "MAGE", "Ilmar", "468", 0.78 },
    { "HUNTER", "Corvane", "293", 0.49 }, { "PRIEST", "Ysolde", "41", 0.07 } }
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

Pictures.Pen = newPen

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

-- A window's box: its shadow, its white and ink lines and its ground. open: the side another box goes on from. Its lines are whole px round
-- the ground's own, so each is as wide on every side. white: the white line's width, where it is not the pictures' own.
function Pen:Box(x, y, w, h, ground, open, white)
    local l, drop = math.max(1, self:Px(S.line)), self:Px(S.drop)
    local o = l + math.max(1, self:Px(white or S.white))
    local left, top = math.floor(self.x + x * self.k + 0.5), math.floor(self.y + y * self.k + 0.5)
    local wide, tall = math.max(1, self:Px(w)), math.max(1, self:Px(h))
    local function fill(out, by, c, a, sub)
        local t, over = Render.Solid(self.frame, "BACKGROUND", sub), open == "top" and 0 or out
        Geometry.At(t, self.frame, left - out + by, top - over + by, wide + 2 * out, tall + over + out)
        Render.Paint(t, c, a)
    end
    fill(o, drop, C.drop.color, C.drop.alpha, -4)
    fill(o, 0, C.white, 1, -3)
    fill(l, 0, C.ink, 1, -2)
    fill(0, 0, ground or C.panel, 1, -1)
end

function Pen:Tag(x, y, w, h, color, shape)
    local cell = Render.Cell(self.frame, "ARTWORK", 0)
    local W, H = self:At(cell.box, x, y, w, h)
    Render.CellPaint(cell, W, H, H * C.tag.lean, shape or "corner", { color = color, alpha = 1 }, { color = C.ink, alpha = 1, size = math.max(1, self:Px(2)) })
end

local function pairOf(token) return Style.M028.classes[token] end
local function class() return (select(2, UnitClass("player"))) end

-- == What the pictures are made of ==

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

-- == Every picture ==
--
-- { the size it is drawn for in units, draw(p, o) }. One with live = true draws at the picture's own size: draw(p, o, host, w, h).
-- Samples.lua adds the live windows.

local MODULE = { 262, 194 }
Pictures.MODULE = MODULE

local DRAW = {
    frames = { MODULE, function(p, o, host, w, h) face(p, host, w, h, o.option or "eyes") end, live = true },
    group = { MODULE, function(p, o)
        for i = 1, 3 do groupRow(p, o.option == "none" and 30 or 52, 32 + (i - 1) * 47, o.option == "none" and 202 or 190, 30, GROUP[i], o.option or "round") end
    end },
    plates = { MODULE, function(p)
        plate(p, 44, 66, 174, "Hollow Reaver", 0.83)
        plate(p, 44, 126, 174, "Gravelmaw", 0.46, true)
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
}
Pictures.DRAW = DRAW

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
-- A screen in small, each thing where its mover puts it: { Daylight UI's mover, its size in Daylight UI's units, how it is drawn, PenUltimate UI's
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

-- spot(Daylight UI's mover, PenUltimate UI's) gives a thing's place as Daylight UI keeps it, x and y from the screen's middle, or nil. wide, high:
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
