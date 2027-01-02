-- What the first-time setup's pages are built from (Study 093): words, panels, plates, tiles and marks on the comic page (Look/Sheet.lua).
--
-- Every number is px of the window as drawn, W by H. Board.At turns them into whole physical px at the window's scale. A piece is made
-- once with its page; what a pick changes on it is painted again, eased by Passage.Light.

local _, ns = ...
if not ns.ready then return end

local Render, Style, Geometry, Sheet, Passage = ns.Render, ns.Style, ns.Geometry, ns.Sheet, ns.Passage
local C, P, T = Style.COMIC, Style.SHEET, Style.SETUP

local Board = { W = 1140, H = 742 }
ns.SetupBoard = Board

local BOLD, ITALIC = "AsapCondensed600", "AsapCondensed600Italic"

-- == Scale and place ==

local s = 1

-- The window's scale: larger past 1440 px of height, and never larger than the screen.
function Board.Measure()
    local px = Geometry.Px(UIParent, 1)
    local w, h = UIParent:GetWidth() / px, UIParent:GetHeight() / px
    s = math.min(math.max(1, h / 1440), 0.96 * w / Board.W, 0.94 * h / Board.H)
    return s
end

local function U(n) return math.floor(n * s + 0.5) end
Board.Px = U

-- Region r over x, y, w, h of host. Its width and height in physical px.
local function at(r, host, x, y, w, h)
    local l, t = U(x), U(y)
    local wide, tall = math.max(1, U(x + w) - l), math.max(1, U(y + h) - t)
    r:ClearAllPoints()
    Geometry.At(r, host, l, t, wide, tall)
    return wide, tall
end
Board.At = at

-- A frame over x, y, w, h of host. kind: nil or "Button".
function Board.Frame(host, x, y, w, h, kind)
    local f = CreateFrame(kind or "Frame", nil, host)
    f.w, f.h = at(f, host, x, y, w, h)
    return f
end

-- == Words ==

-- text on host from x, its middle at y. o: to (the side x is on), size, face ("title" for the slanted one), color, outline, w (wraps in it, y
-- is then its top).
function Board.Text(host, text, x, y, o)
    o = o or {}
    local to, unit = o.to or "LEFT", Geometry.Px(host, 1)
    local fs = Render.Text(host, "GameFontHighlightSmall", o.color or C.text)
    Render.Font(fs, o.face == "title" and ITALIC or BOLD, math.max(9, U(o.size or 18)), { outline = o.outline or "" })
    Render.TextColor(fs, o.color or C.text)
    fs:SetJustifyH(to)
    if o.w then
        fs:SetWordWrap(true)
        fs:SetJustifyV("TOP")
        fs:SetWidth(U(o.w) * unit)
        fs:SetSpacing(U(4) * unit)
        fs:SetPoint("TOPLEFT", host, "TOPLEFT", U(x) * unit, -U(y) * unit)
    else
        fs:SetWordWrap(false)
        fs:SetPoint(to, host, "TOPLEFT", U(x) * unit, -U(y) * unit)
    end
    fs:SetText(text)
    return fs
end

-- The width text fs takes, in the window's px.
function Board.Wide(fs) return (fs:GetStringWidth() or 0) / Geometry.Px(fs:GetParent(), 1) / s end

-- == Panels ==

-- A panel with its ink line on page frame f, pts its corners clockwise from the top left.
function Board.Panel(f, pts, color)
    local o, out = Sheet.Panel(f), {}
    for i, p in ipairs(pts) do out[i] = { U(p[1]), U(p[2]) } end
    Sheet.PanelPaint(o, f, f.w, f.h, out, color, s)
    return o
end

-- The splash over x, y, w, h of page frame f, its right end leaning lean px in to the foot. midX and midY: its rays' middle, as shares.
function Board.Splash(f, x, y, w, h, lean, midX, midY)
    local o = Sheet.Splash(f)
    Sheet.SplashPaint(o, f, f.w, f.h, { U(x), U(y), U(w), U(h) }, { rise = 0, lean = U(lean), x = midX, y = midY }, s)
    return o
end

-- A leaning plate over x, y, w, h of host, with words in its middle. o: color, ink (the words' color), shape, size, kind (of frame). The
-- plate's Tint(color, ink) colors it again.
function Board.Plate(host, x, y, w, h, text, o)
    local f = Board.Frame(host, x, y, w, h, o.kind)
    local cell, shape = Render.Cell(f, "ARTWORK", 0), o.shape or "plate"
    cell.box:SetAllPoints(f)
    f.text = Board.Text(f, text, w / 2, h / 2, { to = "CENTER", size = o.size or 17, face = "title", color = o.ink })
    function f.Tint(color, ink)
        Render.CellPaint(cell, f.w, f.h, f.h * (shape == "corner" and C.tag.lean or C.button.lean), shape, { color = color, alpha = 1 },
            { color = C.ink, alpha = 1, size = math.max(2, U(P.line)) })
        Render.TextColor(f.text, ink)
    end
    -- Its words x px right of its middle, for a mark at their left.

    function f.Shift(x) f.text:SetPoint("CENTER", f, "TOPLEFT", U(w / 2 + x) * Geometry.Px(f, 1), -U(h / 2) * Geometry.Px(f, 1)) end
    f.Tint(o.color, o.ink or C.text)
    return f
end

local TITLE = 200      -- the room the logo takes

-- A page's name on its gold tag beside the logo, with what to do beside it.
function Board.Title(f, title, words)
    local size = Board.Text(f, title, 0, 0, { size = 25, face = "title" })
    local w = Board.Wide(size) + 46
    size:Hide()
    Board.Plate(f, TITLE, 0, w, 42, title, { color = C.gold, ink = C.ink, size = 25, shape = "corner" })
    Board.Text(f, words, TITLE + w + 14, 21)
end

-- A check mark in a box size px on host at x, y, in color c.
function Board.Check(host, x, y, size, c)
    local box, unit, k = Render.Area(host, "ARTWORK", 2), Geometry.Px(host, 1), U(size)
    at(box, host, x, y, size, size)
    local mark = {}
    for i, l in ipairs({ { { 0.08, 0.52 }, { 0.40, 0.86 } }, { { 0.33, 0.86 }, { 0.94, 0.14 } } }) do
        local t = Render.Unsnapped(Render.Solid(host, "ARTWORK", 2))
        Render.Stroke(t, box, { l[1][1] * k, l[1][2] * k }, { l[2][1] * k, l[2][2] * k }, 0.2 * k, 0.2 * k, unit)
        Render.Paint(t, c, 1)
        mark[i] = t
    end

    -- One that is not there is hidden too, so no fade of what holds it can show it.

    function mark.Alpha(a)
        mark.alpha = a
        for _, t in ipairs(mark) do
            t:SetAlpha(a)
            t:SetShown(a > 0)
        end
    end
    function mark.Color(color) for _, t in ipairs(mark) do Render.Paint(t, color, mark.alpha or 1) end end
    return mark
end

-- == Tiles ==

local FOOT = 62

-- One answer: a picture over a name and a few words, in a frame of its own, x, y, w, h of host. o: name, desc, click(). kind "pick" turns
-- its line gold and shows a check while it is the one; "tick" has a check box and goes dark while it is off. tile.picture is where its
-- picture goes. tile.Set(on, words) draws it so: words stand for its desc, in gold.
function Board.Tile(host, x, y, w, h, kind, o)
    local f = Board.Frame(host, x, y, w, h, "Button")
    local ph, line, tick = h - FOOT, kind == "pick" and 5 or 4, kind == "tick"
    local function solid(sub, l, t, wide, tall)
        local r = Render.Solid(f, "BACKGROUND", sub)
        at(r, f, l, t, wide, tall)
        return r
    end
    local edge = solid(-4, -line, -line, w + 2 * line, h + 2 * line)
    Render.Paint(solid(-3, -2.5, -2.5, w + 5, h + 5), C.ink, 1)
    Render.Paint(solid(-2, 0, 0, w, ph), T.tile, 1)
    local foot = solid(-2, 0, ph + 3, w, FOOT - 3)
    f.picture = Board.Frame(f, 0, 0, w, ph)
    f.picture:SetClipsChildren(true)

    -- The words and the shade lie over the picture, however deep its frames go.

    local over = Board.Frame(f, 0, 0, w, h)
    over:SetFrameLevel(f:GetFrameLevel() + 160)
    over:EnableMouse(false)
    local shade = Render.Solid(over, "BACKGROUND", 0)
    at(shade, over, 0, 0, w, ph)
    local name = Board.Text(over, o.name, 12, ph + 22, { size = 19, face = "title" })
    local desc = Board.Text(over, o.desc or "", 12, ph + 45, { size = 15, color = P.muted })
    local box, mark
    if tick then
        local rim = Render.Solid(over, "ARTWORK", 0)
        at(rim, over, w - 32, ph + 12, 21, 21)
        Render.Paint(rim, C.ink, 1)
        box = Render.Solid(over, "ARTWORK", 1)
        at(box, over, w - 29, ph + 15, 15, 15)
        mark = Board.Check(over, w - 28, ph + 16, 13, C.ink)
    else
        mark = Board.Check(over, w - 32, ph + 14, 20, C.gold)
    end

    local on
    local function paint()
        local share, lit = Passage.Lit(over), Passage.Lit(f)
        if tick then
            Render.Paint(edge, Style.Mix(Style.Mix(C.ink, C.paper, share), C.gold, lit), 1)
            Render.Paint(foot, Style.Mix(P.field, P.raised, share), 1)
            Render.Paint(shade, C.ink, 0.72 * (1 - share))
            Render.Paint(box, Style.Mix(P.plate, Style.Accent(), share), 1)
            Render.TextColor(name, Style.Mix(P.muted, C.text, share))
        else
            Render.Paint(edge, Style.Mix(C.paper, C.gold, math.max(share, 0.55 * lit)), 1)
            Render.Paint(foot, P.raised, 1)
            Render.Paint(shade, C.ink, 0)
        end
        mark.Alpha(share)
    end
    function f.Set(yes, words)
        desc:SetText(words or o.desc or "")
        Render.TextColor(desc, words and C.gold or P.muted)
        local first = on == nil
        on = yes == true
        Passage.Light(over, on, paint, first)
        if first then paint() end
    end
    f:SetScript("OnEnter", function() Passage.Light(f, true, paint) end)
    f:SetScript("OnLeave", function() Passage.Light(f, false, paint) end)
    f:SetScript("OnClick", o.click)
    return f
end

-- A card over x, y, w, h of host, which click() picks: its line turns gold while it is the one. What is on it is the page's own.
function Board.Card(host, x, y, w, h, click)
    local f, key = Board.Frame(host, x, y, w, h, "Button"), {}
    local function solid(sub, out)
        local t = Render.Solid(f, "BACKGROUND", sub)
        at(t, f, -out, -out, w + 2 * out, h + 2 * out)
        return t
    end
    local rim = solid(-4, 5)
    Render.Paint(solid(-3, 2.5), C.ink, 1)
    local function paint() Render.Paint(rim, Style.Mix(C.paper, C.gold, math.max(Passage.Lit(key), 0.55 * Passage.Lit(f))), 1) end
    function f.Set(on) Passage.Light(key, on, paint) end
    f:SetScript("OnClick", click)
    f:SetScript("OnEnter", function() Passage.Light(f, true, paint) end)
    f:SetScript("OnLeave", function() Passage.Light(f, false, paint) end)
    paint()
    return f
end

-- == Buttons ==

-- One of the settings window's buttons, x, y, w of host, h px high (nil: 33). main: the gold one; b.Main(on) turns it gold or back.
function Board.Button(host, x, y, w, label, main, run, h)
    local o = { label = label, kind = main and "primary" or "plain", run = run }
    local b = ns.Controls.Button(host, o)
    b.font = ITALIC
    b:Layout(U(x), U(y), U(w), s, U(h or 33))
    function b.Main(on)
        local kind = on and "primary" or "plain"
        if o.kind == kind then return end
        o.kind, b.drawn = kind, nil
        b:Refresh()
    end
    function b.Say(text) b.text:SetText(text) end
    return b
end
