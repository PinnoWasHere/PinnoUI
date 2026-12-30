-- Daylight UI's AFK screen as a comic page (docs/tasks/afk-screen.yaml), in one of two forms: Splash page, the class's figure in a
-- leaning panel with the name, clock and details round it, or Page strip, the class's eyes and the same words along the bottom.
--
-- Daylight UI keeps when the screen comes and goes, what ends it, how the UI fades round it and what it says. Its own pieces wait out of
-- sight while the page is on. Each piece of the page slides in after the one before it. The page leaves as one picture, at the pace the UI
-- comes back.
--
-- A view draws the page on any frame, so the settings' preview is the same code (WorkspaceAfkPreview.lua). A form's pieces are made, and
-- its art is loaded, when it is first drawn.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Media = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Media
local DA, S = Daylight.Afk, Style.AFK

local Look = {}
ns.AfkLook = Look

local DEFAULTS = Style.AfkDefaults()

-- An afk setting, plain, or its default.
local function get(key) return Style.BannerPlain(ns.Get("afk." .. key), DEFAULTS[key]) end
Look.Get = get

local LAYERS = {}
for _, l in ipairs(S.layers) do LAYERS[l[1]] = l end

local function round(v) return math.floor(v + 0.5) end

-- == A view ==

local View = {}
View.__index = View

-- The pieces of a form, back to front.
local ORDER = { "Dim", "Panel", "Figure", "Name", "Level", "Tag", "Clock", "Card", "Fact", "Hint" }

function View:color(key) return Style.AfkLayer(get, LAYERS[key], self.token) end

-- The form's pieces { root, frames, cards, texts, art }, made on its first draw.
local function newForm(host, id)
    local form = { root = CreateFrame("Frame", nil, host), frames = {}, cards = {}, texts = {}, art = {}, steps = S.steps[id] }
    form.root:SetAllPoints(host)
    form.root:EnableMouse(false)
    for i, key in ipairs(ORDER) do
        if key == "Dim" or form.steps[key] then
            local f = CreateFrame("Frame", nil, form.root)
            f:EnableMouse(false)
            f:SetFrameLevel(form.root:GetFrameLevel() + i)
            form.frames[key] = f
        end
    end
    return form
end

-- Region r at x, y, w by h px from piece f's top left.
local function put(r, f, x, y, w, h)
    r:ClearAllPoints()
    Geometry.At(r, f, x, y, w, h)
end

function View:texture(key, piece, sub, file, across, down)
    local t = self.form.art[key]
    if not t then
        t = Render.Unsnapped(Render.Solid(self.form.frames[piece], "ARTWORK", sub))
        self.form.art[key] = t
    end
    if file and t.file ~= file then
        t.file = file
        t:SetTexture(file, across or "CLAMP", down or "CLAMP")
    end
    return t
end

-- lines (Style.AFK) at the page's scale, in the player's two line colors. A line is whole px thick, so that no gray row shows between the two.
function View:lines(lines)
    local k = self.k
    return { ink = math.max(1, round(lines.ink * k)), white = math.max(1, round(lines.white * k)), x = lines.x * k, y = lines.y * k, inkColor = self:color("Line"),
        whiteColor = self:color("Edge"), shadow = lines.shadow, shadowAlpha = lines.shadowAlpha }
end

-- A card on piece, x, y, w by h px, each end leaning lean px, filled with layer's color.
function View:card(piece, layer, x, y, w, h, lean, lines)
    local o = self.form.cards[piece]
    if not o then
        o = Render.Placard(self.form.frames[piece], "ARTWORK", 0)
        self.form.cards[piece] = o
    end
    local color, alpha, light = self:color(layer)
    put(o.box, self.form.frames[piece], x, y, w, h)
    Render.PlacardPaint(o, w, h, lean, lean, { color = color, alpha = alpha }, self:lines(lines))
    return light, alpha
end

-- Text key on frame f in layer's color, px tall, its letters' foot at base px: from x to the right, to the left ("RIGHT") or round it
-- ("CENTER"). o: font, outline, heavy (Style.BURST.lines), room (the px it must fit in), lines (it wraps in room, this many lines at most).
function View:text(key, f, layer, words, px, align, x, base, o)
    local fs = self.form.texts[key]
    if not fs then
        fs = Render.Text(f)
        self.form.texts[key] = fs
    end
    local color, alpha = self:color(layer)
    local p = Geometry.Px(f, 1)
    fs:SetJustifyH(align)
    fs:SetWordWrap(o.lines ~= nil)
    Render.Font(fs, o.font or Media.GENERAL, px, { outline = o.outline or "", shadow = false })
    if o.heavy then
        ns.Burst.Letters(fs, px * p, Style.BURST.lines[o.heavy], function(t) Render.Font(t, o.font or Media.GENERAL, px, { outline = "", shadow = false }) end)
    end
    Render.TextColor(fs, color, alpha)
    fs:SetText(words)
    fs:ClearAllPoints()
    if o.lines then
        fs:SetMaxLines(o.lines)
        fs:SetJustifyV("TOP")
        fs:SetPoint("TOPLEFT", f, "TOPLEFT", x * p, -(base - px * 0.85) * p)
        fs:SetWidth(o.room * p)
    else
        fs:SetPoint(align, f, "TOPLEFT", x * p, -(base - px * 0.35) * p)
        if o.room then Render.FitFont(fs, o.room * p, math.min(px, 10)) end
    end
    fs:Show()
    return fs
end

local function wide(fs, f) return (fs:GetUnboundedStringWidth() or 0) / Geometry.Px(f, 1) end

-- The world behind the page: darker toward the bottom, where dots thicken.
function View:dim()
    local A, f = S.art[self.id], self.form.frames.Dim
    local color, alpha = self:color("Dim")
    local shade = self:texture("shade", "Dim", 0)
    put(shade, f, 0, 0, self.w, self.h)
    Render.Fall(shade, color, A.bottom * A.top * alpha, A.bottom * alpha)
    if A.dots <= 0 then return end
    local dots, high = self:texture("shadeDots", "Dim", 1, Media.COMIC.sheet.down, "REPEAT"), round(self.h * A.dots)
    put(dots, f, 0, self.h - high, self.w, high)
    dots:SetTexCoord(0, self.w / (high * Media.COMIC.sheet.pitch), 0, 1)
    Render.Paint(dots, color, A.dotsAlpha * alpha)
end

-- The tag with the time away. Its width counts every digit as a 0, so it holds still while they change.
function View:tag()
    local f, at = self.form.frames.Tag, self.tagAt
    local px, words = at.px * get("TextSize"), Daylight.Text("Away") .. " " .. self.said.away
    local o = { font = Media.DISPLAY }
    local fs = self:text("tag", f, "TagText", words:gsub("%d", "0"), px, "LEFT", at.x + px * 0.7, at.y + px * 1.08, o)
    local w, h = Geometry.Even(wide(fs, f) + px * 1.4), Geometry.Even(px * 1.45)
    fs:SetText(words)
    self:card("Tag", "Tag", at.x, round(at.y), w, h, round(h * 0.2), S.slim)
end

function View:clock()
    local at = self.clockAt
    self:text("clock", self.form.frames.Clock, "Clock", self.said.clock, at.px * get("ClockSize"), at.align, at.x, at.base,
        { font = Media.DISPLAY, heavy = "clock" })
end

-- The fact's words, on a frame of their own that fades as one goes and the next comes.
function View:fact()
    local at, f, said = self.factAt, self.form.frames.Fact, self.said
    self.form.words = self.form.words or CreateFrame("Frame", nil, f)
    local words = self.form.words
    words:SetAllPoints(f)
    f:SetShown(said.fact ~= nil)
    if not said.fact then return end
    local size = get("TextSize")
    self:text("factHead", words, at.head, said.head, at.px * 0.82 * size, "LEFT", at.x, at.y, { font = Media.DISPLAY, room = at.room })
    self:text("fact", words, at.text, said.fact, at.px * size, "LEFT", at.x, at.y + at.px * 1.25 * size, { room = at.room, lines = at.lines })
    words:SetAlpha(said.shown)
end

-- The details, a name and a value a row: names from x, values to (or from) at.
function View:rows(f, x, at, align, room, base, step, px)
    local rows = self.said.rows
    for i = 1, math.max(#rows, self.form.rows or 0) do
        local r = rows[i]
        if r then
            self:text("label" .. i, f, "Label", r[1], px, "LEFT", x, base + (i - 1) * step, {})
            self:text("value" .. i, f, "Text", r[2], px, align, at, base + (i - 1) * step, { room = room })
        else
            self.form.texts["label" .. i]:Hide()
            self.form.texts["value" .. i]:Hide()
        end
    end
    self.form.rows = math.max(#rows, self.form.rows or 0)
end

-- == Splash page ==

function View:splash()
    local k, form, said = self.k, self.form, self.said
    local F, size = form.frames, get("TextSize")
    local function X(v) return round(self.x + v * k) end
    local function Y(v) return round(self.y + v * k) end
    local function N(v) return round(v * k) end

    -- The panel: a leaning card with dots that run together toward its top.

    local x, y, w, h, lean = X(234), Y(300), N(1142), N(660), N(132)
    local light, alpha = self:card("Panel", "Panel", x, y, w, h, lean, S.big)
    local dots = self:texture("dots", "Panel", 2, Media.COMIC.sheet.up, "REPEAT")
    Render.Quad(dots, F.Panel, { { x + lean, y }, { x, y + h }, { x + w, y }, { x + w - lean, y + h } }, Geometry.Px(F.Panel, 1))
    local pitch = h * Media.COMIC.sheet.pitch
    dots:SetTexCoord(lean / pitch, 0, 0, 1, w / pitch, 0, (w - lean) / pitch, 1)
    Render.Paint(dots, light, S.dots * alpha)

    -- The figure and its flat shadow. It grows from the middle of its foot.

    local class = Style.M028.classes[self.token] ~= nil
    F.Figure:SetShown(class)
    if class then
        local file, tint, seen = Media.FIGURES .. self.token .. ".tga", self:color("Figure")
        local fw = N(1180 * get("FigureSize"))
        local fh = round(fw / Style.EYES.figure.aspect)
        local fx, fy = X(840) - round(fw / 2), Y(1009) - fh
        local shadow, art = self:texture("shadow", "Figure", 0, file), self:texture("figure", "Figure", 1, file)
        put(shadow, F.Figure, fx + N(10), fy + N(12), fw, fh)
        put(art, F.Figure, fx, fy, fw, fh)
        Render.Paint(shadow, S.big.shadow, 0.5 * seen)
        Render.Paint(art, tint, seen)
    end

    -- The name across its feet, the level under it and the time away over it.

    local tall = get("NameSize")
    local nh = N(150 * tall)
    self:card("Name", "Name", X(285), Y(1050) - nh, N(920), nh, N(30 * tall), S.lines)
    self:text("name", F.Name, "NameText", said.name, 124 * k * tall, "CENTER", X(745), Y(1050) - nh / 2 + 124 * k * tall * 0.35,
        { font = Media.DISPLAY, room = N(790) })
    local sub = self:text("sub", F.Level, "LevelText", said.sub, 32 * k * size, "CENTER", X(700), Y(1093) + 11 * k * size, { font = Media.DISPLAY })
    local lw = math.max(N(572), Geometry.Even(wide(sub, F.Level) + 90 * k))
    self:card("Level", "Level", X(700) - round(lw / 2), Y(1062), lw, N(62 * size), N(12), S.lines)
    sub:SetPoint("CENTER", F.Level, "TOPLEFT", Geometry.Px(F.Level, X(700)), -Geometry.Px(F.Level, Y(1062) + N(62 * size) / 2))
    self.tagAt = { x = X(366), y = Y(1050) - nh - 48 * k, px = 40 * k }
    self:tag()

    -- The right side: the clock, the details and the fact.

    self.clockAt = { x = X(1494), base = Y(560), px = 230 * k, align = "LEFT" }
    self:clock()
    local step = 46 * size * k
    local ch = round(#said.rows * step + 38 * k)
    F.Card:SetShown(#said.rows > 0)
    if #said.rows > 0 then
        self:card("Card", "Card", X(1500), Y(620), N(680), ch, 0, S.lines)
        self:rows(F.Card, X(1530), X(2150), "RIGHT", N(450), Y(620) + step / 2 + 19 * k + 8.4 * k * size, step, 24 * k * size)
    else
        ch = 0
    end
    local top, fh = Y(620) + ch + (ch > 0 and N(44) or 0), N(128 * size)
    self.factAt = { x = X(1526), y = top + 36 * k * size, px = 28 * k, room = N(436), lines = 2, head = "FactHead", text = "FactText" }
    self:card("Fact", "Fact", X(1504), top, N(480), fh, 0, S.lines)
    self:fact()
    self:text("hint", F.Hint, "Hint", said.hint, 25 * k * size, "CENTER", round(self.x + S.page[1] / 2 * k), Y(1376), { outline = "OUTLINE" })
end

-- == Page strip ==

-- Texture t as picture art (Style.EYES.art), covering a box w by h px at x, y on f. Its left end leans l px in to the top, its right end lean px
-- in to the bottom.
local function cover(t, f, art, x, y, w, h, l, lean)
    Render.Quad(t, f, { { x + l, y }, { x, y + h }, { x + w, y }, { x + w - lean, y + h } }, Geometry.Px(f, 1))
    if not art then return end
    local high = math.max(h, w / art.aspect) * 1.02
    local long = high * art.aspect
    local left = math.max(w - long, math.min(0, w / 2 - art.x * long))
    local top = math.max(h - high, math.min(0, h / 2 - art.y * high))
    local function u(at) return (at - left) / long end
    local v0, v1 = -top / high, (h - top) / high
    t:SetTexCoord(u(l), v0, u(0), v1, u(w), v0, u(w - lean), v1)
end

-- The strip's leaning line key, an ink bar with a white line in it, its middle at x on the strip's foot. The white line meets the one along
-- the strip's top, up px over y.
function View:bar(key, x, y, h, lean, up)
    local F, art = self.form.frames.Panel, self.form.art
    for i, r in ipairs({ { key, 20, "Line", 0 }, { key .. "Edge", 6, "Edge", up } }) do
        local t, box = self:texture(r[1], "Panel", 4 + i), art[r[1] .. "Box"]
        if not box then
            box = Render.Area(F, "ARTWORK", 0)
            art[r[1] .. "Box"] = box
        end
        local thick, high = round(r[2] * self.k), h + r[4]
        local over = round(lean * high / h)
        put(box, F, x - round(thick / 2), y - r[4], over + thick, high)
        Render.Slab(t, F, box, over + thick, high, over, 0)
        Render.Paint(t, self:color(r[3]), 1)
        t:Show()
    end
end

function View:strip()
    local k, form, said = self.k, self.form, self.said
    local F, size = form.frames, get("TextSize")
    local L, R = self.left, self.right
    local function X(v) return round(L + v * k) end
    local function Y(v) return round(self.h - (S.page[2] - v) * k) end
    local function N(v) return round(v * k) end

    -- The strip over the whole width, and the class's eyes at its left in a panel with a leaning end. Where the panel starts short of
    -- the screen's side, that end leans too.

    local y, h = Y(1140), self.h - Y(1140)
    local ground, seen = self:color("Card")
    local ink, white = self:color("Line"), self:color("Edge")
    for i, r in ipairs({ { "edge", -N(14), N(5), white, 1 }, { "line", N(-9), N(9), ink, 1 }, { "ground", 0, h, ground, seen } }) do
        local t = self:texture(r[1], "Panel", i - 1)
        put(t, F.Panel, 0, y + r[2], self.w, r[3])
        Render.Paint(t, r[4], r[5])
    end
    local w, lean = N(1037), N(54)
    local begin = L > 0 and lean or 0
    local color, alpha, light = self:color("Panel")
    local under = self:texture("under", "Panel", 3)
    cover(under, F.Panel, nil, L, y, w, h, begin, lean)
    Render.Paint(under, color, alpha)
    local key = Style.EYES.art[self.token] and self.token or "HUMANOID"
    local tint, shown = self:color("Figure")
    local eyes = self:texture("eyes", "Panel", 4, Media.EYES .. key .. ".tga")
    cover(eyes, F.Panel, Style.EYES.art[key], L, y, w, h, begin, lean)
    Render.Paint(eyes, { light[1] * tint[1], light[2] * tint[2], light[3] * tint[3] }, shown)
    self:bar("bar", L + w - lean, y, h, lean, N(9))
    if L > 0 then
        self:bar("start", L, y, h, lean, N(9))
    elseif form.art.start then
        form.art.start:Hide()
        form.art.startEdge:Hide()
    end

    local tall = get("NameSize")
    local nh = N(112 * tall)
    self:card("Name", "Name", X(759), Y(1406) - nh, N(462), nh, N(22 * tall), S.lines)
    self:text("name", F.Name, "NameText", said.name, 98 * k * tall, "CENTER", X(990), Y(1406) - nh / 2 + 98 * k * tall * 0.35,
        { font = Media.DISPLAY, room = N(392) })
    self.tagAt = { x = X(795), y = Y(1406) - nh - 44 * k, px = 36 * k }
    self:tag()

    self:text("sub", F.Level, "LevelText", said.sub, 30 * k * size, "LEFT", X(1290), Y(1216), { font = Media.DISPLAY, room = N(420) })
    local step = math.min(42 * k * size, 160 * k / math.max(1, #said.rows))
    self:rows(F.Level, X(1290), X(1440), "LEFT", N(270), Y(1262), step, math.min(24 * k * size, step * 0.8))

    self.factAt = { x = X(1740), y = Y(1216), px = 28 * k, room = N(290), lines = 4, head = "Label", text = "Text" }
    self:fact()
    self.clockAt = { x = R - N(60), base = Y(1320), px = 170 * k, align = "RIGHT" }
    self:clock()
    self:text("hint", F.Hint, "Hint", said.hint, 23 * k * size, "RIGHT", R - N(64), Y(1396), {})
end

-- == Drawing and moving a view ==

-- Draws the page on the view's host, w by h px, moved dx px right and dy px down. said: { name, sub, rows, hint, away, clock, head, fact,
-- shown }, shown the share the fact has faded in. token: the class.
function View:Draw(said, token, w, h, dx, dy)
    local id = get("form") == "strip" and "strip" or "splash"
    local k = math.min(w / S.page[1], h / S.page[2])
    self.said, self.token, self.id, self.w, self.h, self.k = said, token, id, w, h, k
    self.x, self.y = (w - S.page[1] * k) / 2 + dx, (h - S.page[2] * k) / 2 + dy

    -- The strip's words keep to the screen's ends. Over several monitors, or once moved, they keep to one page's width.

    self.left, self.right = 0, w
    if dx ~= 0 or w > h * S.wide then
        self.left = round(math.max(0, math.min(w - S.page[1] * k, self.x)))
        self.right = self.left + round(S.page[1] * k)
    end

    for other, form in pairs(self.forms) do form.root:SetShown(other == id) end
    self.form = self.forms[id]
    if not self.form then
        self.form = newForm(self.host, id)
        self.forms[id] = self.form
    end
    for _, f in pairs(self.form.frames) do f:SetSize(Geometry.Px(f, w), Geometry.Px(f, h)) end
    self:dim()
    self[id](self)
end

-- Writes the times and the fact again.
function View:Say(said)
    self.said = said
    self:tag()
    self:clock()
    self:fact()
end

-- How many seconds the pieces take to come in, all of them.
function View:Lasts()
    local last = 0
    for _, s in pairs(self.form.steps) do last = math.max(last, s[1] + 1) end
    return last * get("time")
end

-- The pieces as they stand t seconds after the page began to come in; nil: all in. The figure sways a little once it is.
function View:Pose(t)
    local time, B = get("time"), S.bob
    for key, f in pairs(self.form.frames) do
        local step, share, x, y = self.form.steps[key], 1, 0, 0
        if step and t and time > 0 then
            share = 1 - (1 - math.max(0, math.min(1, t / time - step[1]))) ^ 3
            x, y = (1 - share) * step[2] * self.k, (1 - share) * step[3] * self.k
        end
        if key == "Figure" and t then y = y + math.sin(t * B.pace) * B.away * self.k * math.max(0, math.min(1, t - B.after)) end
        f:SetAlpha(share)
        f:SetPoint("TOPLEFT", self.form.root, "TOPLEFT", Geometry.Px(f, x), -Geometry.Px(f, y))
    end
end

-- A view on frame host.
function Look.New(host) return setmetatable({ host = host, forms = {} }, View) end

-- == The live screen ==

local PIECES = { "dim", "model", "panel", "hint" }

local view, attic, clock
local homes = {}                                    -- Daylight UI's pieces out of sight now -> their frame level, or true
local again = false                                 -- whether the next frame draws once more: a font's first draw measures nothing

local function wanted() return ns.ModuleOn("afk") and DA.Available() end

-- Whether Daylight UI's screen is PinnoUI's page.
function Look.On() return wanted() end

-- What is drawn (tests), or nil.
function Look.Live() return view end

local function words()
    local said = DA.Read()
    if not said then return nil end
    said.away, said.clock = DA.Times()
    said.head, said.fact, said.shown = DA.Fact()
    said.head, said.fact = Style.PlainText(said.head or ""), said.fact and Style.PlainText(said.fact)
    if said.guild then table.insert(said.rows, 1, { Daylight.Text("Guild"), (said.guild:gsub("^<(.*)>$", "%1")) }) end
    return said
end

local function draw()
    local said = words()
    if not said then return false end
    local dx, dy = DA.Moved()
    local px = Geometry.Px(UIParent, 1)
    local w, h = round(UIParent:GetWidth() / px), round(UIParent:GetHeight() / px)
    view:Draw(said, ns.Player.OwnClass(), w, h, round(dx / px), -round(dy / px))
    return true
end

local function park(s, away)
    for _, key in ipairs(PIECES) do
        local r = s[key]
        if away and not homes[r] then
            homes[r] = r.GetFrameLevel and r:GetFrameLevel() or true
            r:SetParent(attic)
        elseif not away and homes[r] then
            r:SetParent(s)
            if homes[r] ~= true then r:SetFrameLevel(homes[r]) end
            homes[r] = nil
        end
    end
end

-- The page is drawn to a buffer, so that it leaves as one picture. A buffer has its own opacity alone, so it takes the screen's.
local function step(host, dt)
    host:SetAlpha(DA.Share())
    if again then
        again = false
        draw()
    end
    if not Daylight.MotionOn() then return end
    clock = clock + dt
    view:Pose(clock)
    local _, fact, shown = DA.Fact()
    if fact and view.form.words then view.form.words:SetAlpha(shown) end
end

local function build(s)
    attic = CreateFrame("Frame", nil, s)
    attic:Hide()
    attic.holds = true
    local host = CreateFrame("Frame", nil, s)
    host:SetAllPoints(s)
    host:EnableMouse(false)
    host:SetIgnoreParentAlpha(true)
    Render.Whole(host, true)
    host:SetScript("OnUpdate", step)
    view = Look.New(host)
end

local function away()
    local s = view and DA.Frame()
    if not s then return end
    view.host:Hide()
    park(s, false)
end

local function shown()
    local s = DA.Up() and DA.Frame()
    if not s then return end
    if not wanted() then return away() end
    if not view then build(s) end

    -- A screen called back while it leaves goes on from where it is.

    if not (clock and DA.Share() > 0) then clock = 0 end
    if not draw() then return away() end
    park(s, true)
    again = true
    view:Pose(Daylight.MotionOn() and clock or nil)
    view.host:SetAlpha(DA.Share())
    view.host:Show()
end

local function told()
    if view and view.form and view.host:IsVisible() and DA.Up() then
        local said = words()
        if said then view:Say(said) end
    end
end

local watched = false
function Look.Apply()
    if not wanted() then return away() end
    watched = watched or DA.Watch(shown, told)
    if watched then shown() end
end

-- Daylight UI tells of a setting at once.
Daylight.Windows.OnSetting(function(scope, path)
    if scope == "PinnoUI" and type(path) == "string" and (path == "enabled" or path:find("^afk%.")) then Look.Apply() end
end)
ns.me.On("Login", Look.Apply)
