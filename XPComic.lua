-- The experience bar's comic look (Study 074): a leaning slab in an ink and a white line, the earned part one flat color, finished quests and
-- rested XP in printed dots after it, an ink line where each part ends, and the texts off the bar: the level before it, the percent on it,
-- the finished quests after it. A bar with no room beside it, and one on the data bar's top edge, has its texts over it.
--
-- It draws on a face of the experience bar's (XPBar.NewFace), so the live bar, the reputation bar and each Settings Preview share it. On the
-- data bar (face.dock; DataBarLook.lua) the strip draws the lines, and the bar only its parts.

local _, ns = ...
if not ns.ready then return end

local Layout, Render, Style, Geometry, Construct, Media, XPBar = ns.Layout, ns.Render, ns.Style, ns.Geometry, ns.Construct, ns.Media, ns.XPBar
local C, X, D = Style.COMIC, Style.XP_COMIC, Style.XP_COMIC.dock

local XPComic = {}
ns.XPComic = XPComic

local max, min = math.max, math.min

local function floats(b) return { b[1] / 255, b[2] / 255, b[3] / 255 } end
local function px(v, k) return type(v) == "number" and math.floor(v * k + 0.5) or 0 end

function XPComic.On(st) return st.look == "comic" end

-- == The parts ==

local PARTS = { "earned", "banked", "rested" }

local function make(face)
    local layer = face.view.layer
    local function flat(sub) return Render.Unsnapped(Render.Solid(layer, "ARTWORK", sub)) end
    local c = { card = Render.Placard(layer, "ARTWORK", -8, 3), well = Render.Solid(layer, "ARTWORK", -7), parts = {}, ticks = {} }
    c.card.box:SetAllPoints(face.frame)
    c.well:SetAllPoints(face.frame)
    for _, name in ipairs(PARTS) do
        local line = flat(-3)
        line:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
        c.parts[name] = { base = flat(-5), dots = name ~= "earned" and flat(-4) or nil, line = line }
    end
    face.comic = c
    return c
end

-- Where the slanted edge at x px along the bar meets its top and its bottom. The parts share the slab's own lean; on the data bar's straight
-- edge a part's end leans by itself, and stands upright at the bar's ends.
local function edge(face, x)
    local c = face.comic
    if face.dock then
        local d = min(c.lean, 2 * x, 2 * (c.span - x)) / 2
        return x + d, x - d
    end

    -- The first and the last edge lie under the slab's ink line.

    local by = x <= 0 and -1 or x >= c.span and 1 or 0
    return x + c.lean + by, x + by
end

local function quad(face, t, x0, x1)
    local a, b = edge(face, x0)
    local c, d = edge(face, x1)
    Render.Quad(t, face.frame, { { a, 0 }, { b, face.h }, { c, 0 }, { d, face.h } }, Geometry.Px(face.frame, 1))
    return a, b, c, d
end

-- A line size px thick along the edge at x, its sides soft.
local function line(face, t, x, size, color, alpha)
    local on = size > 0 and alpha > 0 and x > 0 and x < face.comic.span
    t:SetShown(on)
    if not on then return end
    local n = max(1, min(8, math.floor(size + 0.5)))
    if t.wide ~= n then
        t.wide = n
        t:SetTexture(Media.SHAPES.line[n], "CLAMP", "CLAMP")
    end
    local top, foot = edge(face, x)
    local half = (size / 2 + size / n) * math.sqrt(1 + ((top - foot) / face.h) ^ 2)
    Render.Quad(t, face.frame, { { top - half, 0 }, { foot - half, face.h }, { top + half, 0 }, { foot + half, face.h } },
        Geometry.Px(face.frame, 1))
    Render.Paint(t, color, alpha)
end

local function dots(face, t, x0, x1, color, st)
    local a, b, c, d = quad(face, t, x0, x1)
    local E = Media.COMIC.evenDots
    if not t.dotted then
        t.dotted = true
        t:SetTexture(E.file, "REPEAT", "REPEAT")
    end
    -- The dots keep their places along the bar as a part grows: only whole pairs, the pattern's period, before it are left off.

    local pitch = st.dotSize * face.scale
    local from = math.floor(min(a, b) / (2 * pitch)) * 2 * pitch
    local function u(x) return (x - from) / (E.cols * pitch) end
    local v = face.h / (E.rows * pitch)
    t:SetTexCoord(u(a), 0, u(b), v, u(c), 0, u(d), v)
    Render.Paint(t, color, st.dotAlpha)
end

local function lines(face, st, c)
    local k = face.scale
    return { ink = st.border ~= false and px(st.borderSize, k) or 0, inkAlpha = st.borderAlpha, inkColor = floats(c.border),
        white = px(st.rimSize, k), whiteAlpha = st.rimAlpha, whiteColor = st.rimColor,
        x = px(st.shadowY, k), y = px(st.shadowY, k), shadow = floats(c.shadow), shadowAlpha = st.shadow ~= false and st.shadowAlpha or 0 }
end

-- Draws the bar and its parts at shown values s with settings st and colors c (XPBar.Colors). file: another bar texture than the settings' own.
local function drawParts(face, s, st, c, file)
    local o = face.comic or make(face)
    local W, H, k = face.w, face.h, face.scale
    o.on = true
    o.lean = face.dock and H * D.lean or math.floor(min(H * st.lean, W / 4) + 0.5)
    o.span = face.dock and W or W - o.lean
    local track, P = floats(c.track), lines(face, st, c)
    o.well:SetShown(face.dock ~= nil)
    if face.dock then
        Render.PlacardAway(o.card)
        Render.Paint(o.well, track, st.trackAlpha)
    else
        Render.PlacardPaint(o.card, W, H, o.lean, o.lean, { color = track, alpha = 1 }, P)
        Render.Paint(o.card.fill, track, st.trackAlpha)
    end

    local g = Construct.XPGeometry(o.span, H, s, "full")
    file = file or Media.BarFile(st.barTexture)
    for _, name in ipairs(PARTS) do
        local p, at, color = o.parts[name], g[name], floats(c[name])
        local on = at.w > 0
        p.base:SetShown(on)
        if p.dots then p.dots:SetShown(on and st.dotAlpha > 0) end
        if on then
            quad(face, p.base, at.x, at.x + at.w)
            if p.file ~= file then
                p.file = file
                p.base:SetTexture(file)
            end
            Render.Paint(p.base, p.dots and Style.Mix(track, color, X.under) or color, 1)
            if p.dots then dots(face, p.dots, at.x, at.x + at.w, color, st) end
        end
        line(face, p.line, on and at.x + at.w or 0, X.line * k, floats(c.border), st.border ~= false and st.borderAlpha or 0)
    end

    local n = st.ticks ~= false and Style.XP_B.ticks.count or 0
    for i = 1, n do
        local t = o.ticks[i]
        if not t then
            t = Render.Unsnapped(Render.Solid(face.view.layer, "ARTWORK", -3))
            t:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
            o.ticks[i] = t
        end
        line(face, t, o.span * i / (n + 1), px(st.tickSize, k), floats(c.tick), st.tickAlpha)
    end
    for i = n + 1, #o.ticks do o.ticks[i]:Hide() end
end

function XPComic.Away(face)
    local o = face.comic
    if not (o and o.on) then return end
    o.on = false
    Render.PlacardAway(o.card)
    o.well:Hide()
    for _, p in pairs(o.parts) do
        for _, t in pairs({ p.base, p.line, p.dots }) do t:Hide() end
    end
    for _, t in ipairs(o.ticks) do t:Hide() end
    ns.Passage.End(face.right)
end

-- == The texts ==

-- Whether the level fits before the bar and the finished quests after it, on the screen. True while its place cannot be read.
local function roomy(face, size)
    if face.sample then return true end
    local l, r = Geometry.ScreenRect(face.frame)
    local _, wide = Geometry.ScreenRect(UIParent)
    return not (l and wide) or l >= size * X.before and wide - r >= size * X.after
end

local function high(face, size)
    local _, _, top = Geometry.ScreenRect(face.frame)
    local _, _, screen = Geometry.ScreenRect(UIParent)
    return top ~= nil and screen ~= nil and not face.sample and top + 2 * size > screen
end

-- Places the texts for settings st at local scale s.
function XPComic.Lay(face, st, s)
    local f, size = face.frame, max(4, Layout.Px(XPBar.TextPx(st), s))
    for _, fs in ipairs({ face.left, face.center, face.right }) do
        Render.Font(fs, st.font, size, { outline = "THICKOUTLINE" })
        fs:ClearAllPoints()
    end
    local rim = (st.border ~= false and px(st.borderSize, s) or 0) + px(st.rimSize, s)
    local beside, low = not face.dock and roomy(face, size), high(face, size)
    local gap = Geometry.Px(f, rim + px(X.gap, s))
    face.beside, face.over = beside, not beside and not low and size + px(X.up, s) or 0
    face.thin = beside and face.h < Layout.Px(Style.XP.thinTags, s)
    if beside then
        face.left:SetPoint("RIGHT", f, "LEFT", -gap, 0)
        face.center:SetPoint("CENTER", f, "CENTER", 0, 0)
        face.right:SetPoint("LEFT", f, "RIGHT", gap, 0)
        return
    end
    local up = Geometry.Px(f, rim + px(X.up, s))
    face.center:SetPoint(low and "TOP" or "BOTTOM", f, low and "BOTTOM" or "TOP", 0, low and -up or up)
    face.left:SetPoint("RIGHT", face.center, "LEFT", -gap, 0)
    face.right:SetPoint("LEFT", face.center, "RIGHT", gap, 0)
end

-- The words after the bar as shown now: the finished quests' or rested XP's share, or nil.
local function rightText(choice, s, d)
    local function pct(v) return math.floor(100 * v / d.max + 0.5) end
    if choice == "banked" and s.known and d.known and d.banked > 0 then return ("+%d%% quests"):format(pct(d.banked)) end
    if choice == "rested" and not d.rep and d.rested > 0 then return ("+%d%% rested"):format(pct(d.rested)) end
end

-- Shows text t (XPBar.Tags). The words after the bar come and go in a fade and keep saying what they said on their way out.
local function say(face, t)
    face.left:SetShown(t.leftShown)
    face.center:SetShown(t.centerShown and not face.thin)
    ns.Passage.Frame(face.right, t.rightShown)
end

-- Colors the texts. Class (dark) has no fill to stand on here, so each takes its own color of the look.
function XPComic.Ink(face, st, c)
    local own = { level = C.text, percent = C.white, tag = floats(st.tagRight == "rested" and c.rested or c.banked) }
    if face.last and face.last.rep then own.tag = C.text end
    for _, t in ipairs(XPBar.TEXTS) do
        local name, fs = t[1], face[t[2]]
        local source, alpha = st[name .. ".source"], st[name .. ".alpha"]
        Render.TextSplit(fs, nil)
        if source == "class" then
            local function fade(key, n) return Layout.Touched(st, name .. key) and st[name .. key] or floats(c.pairs.earned[n]) end
            Render.TextGradient(fs, fade(".from", 1), fade(".to", 2), alpha)
        else
            Render.TextGradient(fs, nil)
            Render.TextColor(fs, source == "custom" and st[name .. ".custom"] or own[name], alpha)
        end
    end
end

-- == A face ==

local NOTHING = { mode = "owner", colors = {} }

-- As XPBar.DrawFace.
function XPComic.DrawFace(face, s, d, st, c, file)
    face.list = NOTHING
    Render.Execute(face.view, NOTHING, face.origin)
    Render.SoftAway(face.soft)
    drawParts(face, s, st, c, file)
    local t = XPBar.Tags(s, d, st, false)
    local right = rightText(st.tagRight, s, d)
    face.left:SetText(t.left)
    face.center:SetText(t.center)
    if right then face.right:SetText(right) end
    t.rightShown = right ~= nil and t.leftShown
    say(face, t)
    XPComic.Ink(face, st, c)
end

-- == What a gain draws ==

local WHITE = { r = 1, g = 1, b = 1 }

-- Draws list (XPFeedback.lua: a flash, a light) on frame host over face, each piece with the bar's lean.
function XPComic.Lights(host, list, face)
    host.quads = host.quads or {}
    for _, t in pairs(host.quads) do t:Hide() end
    local scale = face.comic.span / face.w
    for _, it in ipairs(list) do
        local t = host.quads[it.key]
        if not t then
            t = Render.Unsnapped(Render.Solid(host, "ARTWORK", 1))
            host.quads[it.key] = t
        end
        local function at(x, y) return x * scale + (face.dock and 0 or face.comic.lean * (1 - y / face.h)) end
        local x0, x1, y0, y1 = it.x, it.x + it.w, it.y, it.y + it.h
        Render.Quad(t, face.frame, { { at(x0, y0), y0 }, { at(x0, y1), y1 }, { at(x1, y0), y0 }, { at(x1, y1), y1 } }, Geometry.Px(face.frame, 1))
        local color = list.colors[it.tint.a]
        if it.grad then
            Render.Fading(t, color, it.alpha)
        else
            Render.Paint(t, color or WHITE, it.alpha)
        end
        t:Show()
    end
end

function XPComic.LightsAway(host)
    for _, t in pairs(host.quads or {}) do t:Hide() end
end
