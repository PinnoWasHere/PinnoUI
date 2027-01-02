-- Daylight UI's flight timer in the comic look (Study 071): "Flying to" on the title tag in the box's corner, the place in the title face
-- beside it, a thick bar with a leaning end for the line, and an ink tick at each stop. On with every other box, behind windows.otherOn;
-- the box itself is Shells.lua's.
--
-- Daylight UI keeps what the timer says, its place, width, text sizes, clicks and how it glides in and out. Its line's bar still runs, out
-- of sight, and the bar here takes each value it is given. The color is the Text banners page's.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Media = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Media
local DF = Daylight.Flight
local C, L = Style.COMIC, Style.FLIGHT

local Look = {}
ns.FlightLook = Look

local on = false
local faces = setmetatable({}, { __mode = "k" })    -- a timer's frame -> { attic, bar, well, tag, words, ticks, homes }

function Look.On() return on end

-- What is drawn (tests), or nil.
function Look.Face(f) return faces[f or DF.Frame()] end

local function build(f)
    local face = { attic = CreateFrame("Frame", nil, f), ticks = {}, homes = {} }
    faces[f] = face
    face.attic:Hide()
    face.attic.holds = true
    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetFrameLevel(f.bar:GetFrameLevel())
    bar:EnableMouse(false)
    bar:SetAllPoints(f.bar)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(f.bar:GetValue())
    face.bar, face.well = bar, Render.Solid(bar, "BACKGROUND")
    face.well:SetAllPoints(bar)
    hooksecurefunc(f.bar, "SetValue", function(_, v) bar:SetValue(v) end)

    face.tag = CreateFrame("Frame", nil, f.box)
    face.tag:SetFrameLevel(f.over:GetFrameLevel())
    face.tag:EnableMouse(false)
    face.cell = Render.Cell(face.tag, "BACKGROUND", 1)
    face.words = Render.Text(face.tag)
    face.words:SetText(DF.Title())
    face.over = CreateFrame("Frame", nil, bar)
    face.over:SetAllPoints(bar)
    face.over:SetFrameLevel(bar:GetFrameLevel() + 3)
    return face
end

-- Puts region r of the timer face is on out of sight, or back. Daylight UI goes on showing and placing it.
local function put(face, r, away)
    if away and not face.homes[r] then
        face.homes[r] = r:GetParent()
        r:SetParent(face.attic)
    elseif not away and face.homes[r] then
        r:SetParent(face.homes[r])
        face.homes[r] = nil
    end
end

local function windowSetting(key) return ns.Get("windows." .. key) end

-- The tag in the box's corner. How far it reaches right of the timer's left, in its units.
local function drawTag(f, face, look)
    -- The windows' look is nil while they are off, where the settings' sample still draws.

    local v = ns.Windows.Values() or { border = Style.WindowLayerValue(windowSetting, nil, "border") }
    local px, inset = Geometry.Px(f.box, 1), ns.Windows.Kit.Inset(f.box, v, 0)
    local _, size = f.label:GetFont()
    size = size * L.tag
    Render.Font(face.words, Style.TYPE.title.font, size / px, { outline = "", shadow = false })
    Render.TextColor(face.words, look.text)
    local H, pad = Geometry.Even(size * L.tall / px), C.tag.pad
    local W = Geometry.Even(face.words:GetStringWidth() / px + 2 * pad + H * C.tag.lean)
    face.tag:ClearAllPoints()
    face.tag:SetPoint("TOPLEFT", f.box, "TOPLEFT", inset, -inset)
    face.tag:SetSize(W * px, H * px)
    face.cell.box:SetAllPoints(face.tag)
    Render.CellPaint(face.cell, W, H, H * C.tag.lean, "corner", look, { color = C.ink, alpha = 1, size = C.tag.line })
    face.words:ClearAllPoints()
    face.words:SetPoint("LEFT", face.tag, "LEFT", pad * px, H * px * 0.03)
    return inset + W * px - DF.PadX()
end

local function drawTicks(f, face)
    for i, dot in ipairs(f.stops) do
        put(face, dot, true)
        local t = face.ticks[i]
        if not t then
            t = Render.Solid(face.over, "OVERLAY")
            Render.Paint(t, C.ink, 1)
            t:SetPoint("CENTER", dot, "CENTER")
            face.ticks[i] = t
        end
        t:SetSize(Geometry.Px(f, L.tick), L.bar)
        t:SetShown(dot:IsShown())
    end
end

-- Draws timer f in the comic look. How high it is.
local function paint(f)
    local face = faces[f] or build(f)
    local own = DF.OwnFont()
    local look, labeled, lined = ns.Links.TitleTag() or { color = C.gold, alpha = 1, text = C.ink }, f.label:IsShown(), f.bar:IsShown()
    f.bar:SetAlpha(0)
    for _, key in ipairs({ "label", "start", "finish", "spark", "head" }) do if f[key] then put(face, f[key], true) end end
    if f.box.topLine then put(face, f.box.topLine, true) end
    local title = Media.FontFile(Style.TYPE.title.font)
    for _, fs in ipairs({ f.name, f.time }) do Daylight.Windows.PlainFace(fs, not own, title) end
    Render.TextColor(f.name, C.text)
    Render.TextColor(f.from, Style.TRACKER.quiet)

    face.tag:SetShown(labeled)
    local left = labeled and drawTag(f, face, look) + L.gap or 0
    local _, nameSize = f.name:GetFont()
    local _, fromSize = f.from:GetFont()
    local _, timeSize = f.time:GetFont()
    f.name:ClearAllPoints()
    f.name:SetPoint("TOPLEFT", f, "TOPLEFT", left, 0)
    f.name:SetPoint("TOPRIGHT", f, "TOPRIGHT", -L.gap, 0)
    local y = nameSize + L.under

    face.bar:SetShown(lined)
    if lined then
        f.bar:ClearAllPoints()
        f.bar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
        f.bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -y)
        f.bar:SetHeight(L.bar)
        local color, H = ns.Banners.Get("flightTimerColor"), math.floor(L.bar / Geometry.Px(f, 1) + 0.5)
        face.bar:SetStatusBarTexture(Media.BarFile("Flat"))
        face.bar:SetStatusBarColor(color[1], color[2], color[3], 1)
        Render.Paint(face.well, L.well, 1)
        Render.BarEnd(face.bar, ns.Links.Global("panel.barEnd") and H or nil, color, 1, C.barEnd.lean, ns.Links.Global("panel.barDots"),
            { color = C.ink, alpha = 1, size = C.barEnd.line })
        drawTicks(f, face)
        y = y + L.bar + L.under
    end

    local from, time = f.from:IsShown(), f.time:IsShown()
    local row = math.max(from and fromSize or 0, time and timeSize or 0)
    f.from:ClearAllPoints()
    f.from:SetPoint("LEFT", f, "TOPLEFT", 0, -(y + row / 2))
    f.from:SetPoint("RIGHT", f, "TOP", -L.gap, -(y + row / 2))
    f.time:ClearAllPoints()
    f.time:SetPoint("RIGHT", f, "TOPRIGHT", 0, -(y + row / 2))
    return y + row
end

local function draw()
    local f = on and DF.Frame()
    if f then DF.Size(paint(f)) end
end

-- == The settings' sample ==

Look.Sample = DF.NewSample

-- Draws sample f as the timer would be with the player's settings. How wide and high it is with its box.
function Look.PaintSample(f)
    local shell = DF.FillSample(f)
    f:SetHeight(paint(f))
    if shell then ns.Shells.PaintSample(shell) end
    local x, y = DF.Pad()
    return f:GetWidth() + 2 * x, f:GetHeight() + 2 * y
end

local function wanted()
    return ns.ModuleOn("windows") and ns.Switch("windows.otherOn", true) and ns.Windows.Values() ~= nil and DF.Available()
end

local function away()
    local f = DF.Frame()
    local face = f and faces[f]
    if not face then return end
    f.bar:SetAlpha(1)
    f.bar:SetHeight(DF.Line())
    face.bar:Hide()
    face.tag:Hide()
    for r in pairs(face.homes) do put(face, r, false) end
    for _, fs in ipairs({ f.name, f.time }) do Daylight.Windows.PlainFace(fs, false) end
    DF.Redraw()
end

local watched = false
function Look.Apply()
    local want = wanted()
    if want then
        watched = watched or DF.Watch(draw)
        on = watched
        return draw()
    end
    if not on then return end
    on = false
    away()
end

Daylight.Windows.OnSetting(function(scope, path)
    if type(path) ~= "string" then return end
    if scope == "general" or scope == "PenUltimateUI" and (path == "enabled" or path:find("^windows%.") or path == "banners.flightTimerColor") then
        Look.Apply()
    end
end)
ns.me.On("Login", Look.Apply)
ns.me.On("StyleChanged", Look.Apply)
