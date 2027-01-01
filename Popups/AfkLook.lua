-- Daylight UI's AFK screen as a comic page (docs/tasks/afk-screen.yaml), the class's figure in a leaning panel
-- with the name, clock and details round it. Its one setting is its switch.
--
-- Daylight UI keeps when the screen comes and goes, what ends it, how the UI fades round it and what it says. Its own pieces wait out of
-- sight while the page is on. Each piece of the page slides in after the one before it. The page leaves as one picture, at the pace the UI
-- comes back.
--
-- A view draws the page on any frame, so the settings' preview is the same code (WorkspaceAfkPreview.lua). Its pieces are made, and its
-- art is loaded, when it is first drawn.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Media = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Media
local DA, S = Daylight.Afk, Style.AFK

local Look = {}
ns.AfkLook = Look

local LAYERS = {}
for _, l in ipairs(S.layers) do LAYERS[l[1]] = l end

local function round(v) return math.floor(v + 0.5) end

-- == A view ==

local View = {}
View.__index = View

-- The pieces, back to front.
local ORDER = { "Dim", "Panel", "Figure", "Name", "Level", "Tag", "Clock", "Card", "Fact", "Hint" }

function View:color(key) return Style.AfkLayer(LAYERS[key], self.token) end

-- The page's pieces { root, frames, cards, texts, art }, made on its first draw.
local function newForm(host)
    local form = { root = CreateFrame("Frame", nil, host), frames = {}, cards = {}, texts = {}, art = {} }
    form.root:SetAllPoints(host)
    form.root:EnableMouse(false)
    for i, key in ipairs(ORDER) do
        local f = CreateFrame("Frame", nil, form.root)
        f:EnableMouse(false)
        f:SetFrameLevel(form.root:GetFrameLevel() + i)
        form.frames[key] = f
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

-- lines (Style.AFK) at the page's scale. A line is whole px thick, so that no gray row shows between the two.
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
-- ("CENTER"). o: font, outline, room (the px it must fit in), lines (it wraps in room, this many lines at most).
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
    local A, f = S.art, self.form.frames.Dim
    local color, alpha = self:color("Dim")
    local shade = self:texture("shade", "Dim", 0)
    put(shade, f, 0, 0, self.w, self.h)
    Render.Fall(shade, color, A.bottom * A.top * alpha, A.bottom * alpha)
    local dots, high = self:texture("shadeDots", "Dim", 1, Media.COMIC.sheet.down, "REPEAT"), round(self.h * A.dots)
    put(dots, f, 0, self.h - high, self.w, high)
    dots:SetTexCoord(0, self.w / (high * Media.COMIC.sheet.pitch), 0, 1)
    Render.Paint(dots, color, A.dotsAlpha * alpha)
end

-- The tag with the time away. Its width counts every digit as a 0, so it holds still while they change.
function View:tag()
    local f, at = self.form.frames.Tag, self.tagAt
    local px, words = at.px, Daylight.Text("Away") .. " " .. self.said.away
    local o = { font = Media.DISPLAY }
    local fs = self:text("tag", f, "TagText", words:gsub("%d", "0"), px, "LEFT", at.x + px * 0.7, at.y + px * 1.08, o)
    local w, h = Geometry.Even(wide(fs, f) + px * 1.4), Geometry.Even(px * 1.45)
    fs:SetText(words)
    self:card("Tag", "Tag", at.x, round(at.y), w, h, round(h * 0.2), S.slim)
end

-- The time in comic letters on a white cloud, which holds still. A long one is smaller, so that the cloud keeps to its room.
function View:clock()
    local at, f = self.clockAt, self.form.frames.Clock
    local host = self.form.cloud
    if not host then
        host = CreateFrame("Frame", nil, f)
        host:EnableMouse(false)
        self.form.cloud, self.form.time = host, ns.Pow.New(host)
    end
    host:ClearAllPoints()
    host:SetPoint("CENTER", f, "TOPLEFT", Geometry.Px(f, at.x), -Geometry.Px(f, at.y))
    local cloud, letters, _, _, dots = Media.COMIC.pow.cloud, self:color("Clock"), self:color("Panel")
    local o = { words = self.said.clock, z = at.px, text = letters, fill = self:color("Cloud"), wide = cloud, dots = dots }
    ns.Pow.Rest(self.form.time, o)
    local half = self.form.time.fs:GetStringWidth() / Geometry.Px(host, 1) / 2 + cloud.half * o.z
    if half > at.room then
        o.z = o.z * at.room / half
        ns.Pow.Rest(self.form.time, o)
    end
end

-- The fact's words, on a frame of their own that fades as one goes and the next comes.
function View:fact()
    local at, f, said = self.factAt, self.form.frames.Fact, self.said
    self.form.words = self.form.words or CreateFrame("Frame", nil, f)
    local words = self.form.words
    words:SetAllPoints(f)
    f:SetShown(said.fact ~= nil)
    if not said.fact then return end
    self:text("factHead", words, "FactHead", said.head, at.px * 0.82, "LEFT", at.x, at.y, { font = Media.DISPLAY, room = at.room })
    self:text("fact", words, "FactText", said.fact, at.px, "LEFT", at.x, at.y + at.px * 1.25, { room = at.room, lines = 2 })
    words:SetAlpha(said.shown)
end

-- The details, a name and a value a row: names from x, values to at.
function View:rows(f, x, at, room, base, step, px)
    local rows = self.said.rows
    for i = 1, math.max(#rows, self.form.rows or 0) do
        local r = rows[i]
        if r then
            self:text("label" .. i, f, "Label", r[1], px, "LEFT", x, base + (i - 1) * step, {})
            self:text("value" .. i, f, "Text", r[2], px, "RIGHT", at, base + (i - 1) * step, { room = room })
        else
            self.form.texts["label" .. i]:Hide()
            self.form.texts["value" .. i]:Hide()
        end
    end
    self.form.rows = math.max(#rows, self.form.rows or 0)
end

-- == The page ==

function View:page()
    local k, said, F = self.k, self.said, self.form.frames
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

    -- The figure and its flat shadow.

    local class = Style.M028.classes[self.token] ~= nil
    F.Figure:SetShown(class)
    if class then
        local file, tint, seen = Media.FIGURES .. self.token .. ".tga", self:color("Figure")
        local fw = N(1180)
        local fh = round(fw / Style.EYES.figure.aspect)
        local fx, fy = X(840) - round(fw / 2), Y(1009) - fh
        local shadow, art = self:texture("shadow", "Figure", 0, file), self:texture("figure", "Figure", 1, file)
        put(shadow, F.Figure, fx + N(10), fy + N(12), fw, fh)
        put(art, F.Figure, fx, fy, fw, fh)
        Render.Paint(shadow, S.big.shadow, 0.5 * seen)
        Render.Paint(art, tint, seen)
    end

    -- The name across its feet, the level under it and the time away over it.

    local nh = N(150)
    self:card("Name", "Name", X(285), Y(1050) - nh, N(920), nh, N(30), S.lines)
    self:text("name", F.Name, "NameText", said.name, 124 * k, "CENTER", X(745), Y(1050) - nh / 2 + 124 * k * 0.35,
        { font = Media.DISPLAY, room = N(790) })
    local sub = self:text("sub", F.Level, "LevelText", Style.ReadableCodes(said.sub, { (self:color("Level")) }), 32 * k, "CENTER", X(700), Y(1093) + 11 * k, { font = Media.DISPLAY })
    local lw = math.max(N(572), Geometry.Even(wide(sub, F.Level) + 90 * k))
    self:card("Level", "Level", X(700) - round(lw / 2), Y(1062), lw, N(62), N(12), S.lines)
    sub:SetPoint("CENTER", F.Level, "TOPLEFT", Geometry.Px(F.Level, X(700)), -Geometry.Px(F.Level, Y(1062) + N(62) / 2))
    self.tagAt = { x = X(366), y = Y(1050) - nh - 48 * k, px = 40 * k }
    self:tag()

    -- The right side: the clock, the details and the fact.

    self.clockAt = { x = X(1840), y = Y(428), px = 165 * k, room = 352 * k }
    self:clock()
    local step = 46 * k
    local ch = round(#said.rows * step + 38 * k)
    F.Card:SetShown(#said.rows > 0)
    if #said.rows > 0 then
        self:card("Card", "Card", X(1500), Y(620), N(680), ch, 0, S.lines)
        self:rows(F.Card, X(1530), X(2150), N(450), Y(620) + step / 2 + 27.4 * k, step, 24 * k)
    else
        ch = 0
    end
    local top, fh = Y(620) + ch + (ch > 0 and N(44) or 0), N(128)
    self.factAt = { x = X(1526), y = top + 36 * k, px = 28 * k, room = N(436) }
    self:card("Fact", "Fact", X(1504), top, N(480), fh, 0, S.lines)
    self:fact()
    self:text("hint", F.Hint, "Hint", said.hint, 25 * k, "CENTER", round(self.x + S.page[1] / 2 * k), Y(1376), { outline = "OUTLINE" })
end

-- == Drawing and moving a view ==

-- Draws the page on the view's host, w by h px, moved dx px right and dy px down. said: { name, sub, rows, hint, away, clock, head, fact,
-- shown }, shown the share the fact has faded in. token: the class.
function View:Draw(said, token, w, h, dx, dy)
    local k = math.min(w / S.page[1], h / S.page[2])
    self.said, self.token, self.w, self.h, self.k = said, token, w, h, k
    self.x, self.y = (w - S.page[1] * k) / 2 + dx, (h - S.page[2] * k) / 2 + dy
    self.form = self.form or newForm(self.host)
    for _, f in pairs(self.form.frames) do f:SetSize(Geometry.Px(f, w), Geometry.Px(f, h)) end
    self:dim()
    self:page()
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
    for _, s in pairs(S.steps) do last = math.max(last, s[1] + 1) end
    return last * S.time
end

-- The pieces as they stand t seconds after the page began to come in; nil: all in. The figure sways a little once it is.
function View:Pose(t)
    local time, B = S.time, S.bob
    for key, f in pairs(self.form.frames) do
        local step, share, x, y = S.steps[key], 1, 0, 0
        if step and t then
            share = 1 - (1 - math.max(0, math.min(1, t / time - step[1]))) ^ 3
            x, y = (1 - share) * step[2] * self.k, (1 - share) * step[3] * self.k
        end
        if key == "Figure" and t then y = y + math.sin(t * B.pace) * B.away * self.k * math.max(0, math.min(1, t - B.after)) end
        f:SetAlpha(share)
        f:SetPoint("TOPLEFT", self.form.root, "TOPLEFT", Geometry.Px(f, x), -Geometry.Px(f, y))
    end
end

-- A view on frame host.
function Look.New(host) return setmetatable({ host = host }, View) end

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
