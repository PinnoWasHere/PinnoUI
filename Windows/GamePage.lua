-- What a window of the game's own needs to stand in the look of Daylight UI's windows as drawn (WindowProfessions.lua, WindowCollections.lua and its
-- pages, WindowGuide.lua and its pages): its pieces moved, restyled and blanked with what brings each back, a skill bar, a button, a search box, a
-- dropdown, a scrollbar, a leaning plate over a button, a tag behind a text, the tabs in its header, and the header strip, foot strip and dots behind its page.
--
-- Game.New() is one window's record. Each of its functions notes how to give back what it changes, and Back() runs those, last first.
-- Shells.lua asks Game.Of(f) for the page of the window it draws a box on, and calls its Stand(f, on).
--
-- The game keeps every word, number and click. Nothing here is called in a fight but the painting.

local _, ns = ...
if not ns.ready then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local C = Style.COMIC
local Forbidden = ns.Daylight.Controls.Forbidden

local Game = {}
ns.GamePage = Game

local U = 1 / ns.Player.REF                         -- a reference px in units
Game.U = U

-- == The windows ==

local pages = {}                                    -- a game window's global name -> its page: Stand(f, on)

function Game.Add(name, page) pages[name] = page end

local lettered = {}                                 -- the texts in a color of PenUltimate UI's by the frame they are on: each one's color
local sheer = setmetatable({}, { __mode = "k" })    -- and their opacity, where it is not 1

local relights = ns.Daylight.Retail()
local unseen = setmetatable({}, { __mode = "k" })   -- the game's texts a page hides

local function write(fs, c)
    if relights then fs:SetShadowOffset(0, 0) end
    Render.TextColor(fs, c, sheer[fs] or 1)
end

-- Text fs in color c at opacity a (nil: 1), whatever color the Skins give it after (no c: theirs again).
function Game.Letters(fs, c, a)
    local f = fs:GetParent()
    sheer[fs] = a
    lettered[f] = lettered[f] or {}
    lettered[f][fs] = c
    if c then write(fs, c) end
end

-- The Skins make a window's letters light, with a shadow, and a hidden text is seen again as it takes a color.
if relights then
    ns.Daylight.Controls.GameInk(function(f)
        for fs, c in pairs(lettered[f] or {}) do write(fs, c) end
    end)
    ns.Daylight.Controls.GameLight(function(fs)
        if unseen[fs] then fs:SetAlpha(0) end
        local on = type(fs) == "table" and fs.GetParent and lettered[fs:GetParent()]
        if on and on[fs] then write(fs, on[fs]) end
    end)
end

-- The page of game window f, or nil.
function Game.Of(f)
    for name, page in pairs(pages) do
        if f == rawget(_G, name) then return page end
    end
end

-- Region t at x, y from at's top left, w by h, all in reference px.
function Game.Hang(t, at, x, y, w, h)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", at, "TOPLEFT", x * U, -y * U)
    t:SetSize(w * U, h * U)
end

-- == The header's tabs ==

-- In reference px. head: the header strip, rule: the line under it. close: the close button's middle, from the window's right and top. right: the
-- tabs' distance from the window's right, mid: to their middle, pad: each one's room beside its word, gap: from one to the next.
Game.HEAD = { head = 52, rule = 3, close = { 24, 27 }, tabs = { right = 42, mid = 27, pad = 12, gap = 2, high = 34 } }

-- Words s in one color: the game's codes go.
function Game.Plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local ruler                                         -- an unseen text, for the width of a tab's word

-- How wide word s of a tab is, in units. f: a window.
function Game.WordWide(s, f)
    ruler = ruler or Render.Text(f)
    ruler:SetAlpha(0)
    Render.Face(ruler, Media.FontFile(Style.TYPE.title.font), ns.WindowControls.PLATE.size * U)
    ruler:SetText(s)
    return ruler:GetUnboundedStringWidth()
end

-- The tabs of window f, by their names on it from left to right, in its header. Each hangs on the window by move(tab, its point), not on its
-- neighbor: the game hangs one tab on another, and two on each other is an error. words: each one's word by its name, for tabs without one.
function Game.LayTabs(f, names, move, words)
    local A = Game.HEAD.tabs
    local x = A.right
    for i = #names, 1, -1 do
        local b = f[names[i]]
        if b and b:IsShown() then
            local wide = Game.WordWide(words and words[names[i]] or b:GetText(), f) + 2 * A.pad * U
            move(b, "RIGHT", f, "TOPRIGHT", -x * U, -A.mid * U)
            b:SetSize(wide, A.high * U)
            x = x + wide / U + A.gap
        end
    end
end

-- == A button ==

-- A leaning plate of PenUltimate UI's own over the game's button b, W by H reference px, for one with a picture where the drawing has words. hot: its
-- color under the pointer (nil: a button's). kind: "main" for a gold one, "tab" for a word alone until it is picked. Its Say(words, size) writes
-- on it, paint(_, share) draws it lit by share, Pick(is, now) says whether it is the picked one of its row, and f is its frame.
function Game.Plate(b, W, H, hot, kind)
    local f = CreateFrame("Frame", nil, b)
    f:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    f:SetSize(W * U, H * U)
    f:EnableMouse(false)
    local o = { f = f, cell = Render.Cell(f, "BACKGROUND", 0), text = Render.Text(f), pick = {} }
    o.cell.box:SetAllPoints(f)
    o.text:SetPoint("CENTER", f, "CENTER", 0, 0)
    function o.paint(_, share)
        local v = ns.Windows.Values()
        if not (f:IsShown() and v) then return end
        local px = Geometry.Px(f, 1)
        local w, h, picked = f:GetWidth() / px, f:GetHeight() / px, Passage.Lit(o.pick)
        local live, seen = not b.IsEnabled or b:IsEnabled(), kind == "tab" and picked or 1
        local main = kind == "main" and live and not o.waits
        local words = not (live and not o.waits) and v.quietText.color or main and Style.Letters(C.gold)
            or Style.Toward(kind == "tab" and Style.PANEL.dim or v.controlText.color, kind == "tab" and Style.PANEL.text or C.white, share)
        local rest = main and C.gold or v.button.color
        local fill = Style.Toward(Style.Toward(rest, main and C.button.mainLit or hot or C.button.lit, share), v.tab.color, picked)
        Render.CellPaint(o.cell, w, h, h * C.button.lean, "plate", { color = fill, alpha = seen }, { color = C.ink, alpha = seen, size = C.button.line })
        Game.Letters(o.text, Style.Toward(words, Style.Letters(v.tab.color), picked))
    end
    function o.Pick(is, now) Passage.Light(o.pick, is, function() o.paint(nil, Passage.Lit(o)) end, now) end
    function o.Say(words, size)
        Render.Face(o.text, Media.FontFile(Style.TYPE.title.font), size * U)
        o.text:SetText(words)
    end
    b:HookScript("OnEnter", function() if f:IsShown() then Passage.Light(o, true, o.paint) end end)
    b:HookScript("OnLeave", function() if f:IsShown() then Passage.Light(o, false, o.paint) end end)
    return o
end

-- The chips of window f in a row by A: x and mid, where the first one starts and their middle, high, pad, gap and size, in reference px. chips:
-- each one's button of the game's b, its Plate o, its word, and whether it is the picked one.
function Game.Chips(f, A, chips)
    local x = A.x
    for _, c in ipairs(chips) do
        local wide = math.ceil(Game.WordWide(c.word, f) / U * A.size / ns.WindowControls.PLATE.size) + 2 * A.pad
        c.o.f:SetSize(wide * U, A.high * U)
        c.o.Say(c.word, A.size)
        c.b:SetSize(wide * U, A.high * U)
        c.b:ClearAllPoints()
        c.b:SetPoint("LEFT", f, "TOPLEFT", x * U, -A.mid * U)
        if c.b:IsShown() then x = x + wide + A.gap end
        c.o.Pick(c.picked)
        c.o.paint(nil, Passage.Lit(c.o))
    end
end

-- == A part of a picture ==

-- Texture t with part crop of the game's picture name, in shares of it: left, right, top and bottom.
function Game.Crop(t, name, crop)
    local a = name and C_Texture.GetAtlasInfo(name)
    if not a then return end
    local w, h = a.rightTexCoord - a.leftTexCoord, a.bottomTexCoord - a.topTexCoord
    t:SetTexture(a.file or a.filename)
    t:SetTexCoord(a.leftTexCoord + w * crop.left, a.leftTexCoord + w * crop.right, a.topTexCoord + h * crop.top, a.topTexCoord + h * crop.bottom)
end

-- Texture t with part P of the game's picture name on a field of region at, H reference px high, from l0 at its top and l1 at its foot to r0 and
-- r1. It is unseen where the game has no such picture.
function Game.Slant(t, at, name, P, H, l0, l1, r0, r1)
    local px = Geometry.Px(at, 1)
    local k = U / px
    Render.Quad(t, at, { { l0 * k, 0 }, { l1 * k, H * k }, { r0 * k, 0 }, { r1 * k, H * k } }, px)
    local a = C_Texture.GetAtlasInfo(name or "")
    if a then
        local w, h = a.rightTexCoord - a.leftTexCoord, a.bottomTexCoord - a.topTexCoord
        local from, wide = math.min(l0, l1), math.max(r0, r1) - math.min(l0, l1)
        local function u(x) return a.leftTexCoord + w * (P.left + (P.right - P.left) * (x - from) / wide) end
        local top, foot = a.topTexCoord + h * P.top, a.topTexCoord + h * P.bottom
        t:SetTexture(a.file or a.filename)
        t:SetTexCoord(u(l0), top, u(l1), foot, u(r0), top, u(r1), foot)
    end
    Render.Paint(t, C.white, a and 1 or 0)
end

-- == A card ==

local CARD = { "edge", "ring", "fill" }

-- The card behind the game's frame b, a row of a list or a button that opens one: On(page) shows it until the page goes, Paint() colors it. It
-- lights under the pointer. inset: how far its line stands in from past b's edges, in reference px (nil: 0, the line all outside).
function Game.Card(b, inset)
    local o = {}
    for i, key in ipairs(CARD) do
        local out = ({ 3, 0, -2 })[i] - (inset or 0)
        o[key] = Render.Solid(b, "BACKGROUND", i)
        o[key]:SetPoint("TOPLEFT", b, "TOPLEFT", -out * U, out * U)
        o[key]:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", out * U, -out * U)
    end
    function o.Paint()
        local v = ns.Windows.Values()
        if not (o.on and v) then return end
        local lit = Passage.Lit(o)
        local fill = Style.Toward(v.strip.color, v.stripHead.color, lit * 0.5)
        Render.Paint(o.edge, C.ink, 1)
        Render.Paint(o.fill, fill, 1)
        Render.Paint(o.ring, Style.Toward(fill, v.tab.color, lit), 1)
    end
    function o.On(page)
        o.on = true
        for _, key in ipairs(CARD) do o[key]:Show() end
        page.undo[#page.undo + 1] = function()
            o.on = false
            Passage.Forget(o)
            for _, key in ipairs(CARD) do o[key]:Hide() end
        end
    end
    for name, is in pairs({ OnEnter = true, OnLeave = false }) do
        b:HookScript(name, function() if o.on then Passage.Light(o, is, o.Paint) end end)
    end
    b:HookScript("OnHide", function() Passage.Forget(o) end)
    return o
end

-- == A tag ==

-- A leaning tag behind text fs, size reference px high, at sublevel sub of frame host's overlay. The caller places its box. Dress(page) puts the
-- text on it and Paint(color) makes it as wide as the words, or takes it away while the text is hidden.
function Game.Tag(host, fs, size, sub)
    local o = { cell = Render.Cell(host, "OVERLAY", sub), text = fs }
    o.box = o.cell.box
    function o.Dress(page)
        page.Face(fs, Media.FontFile(Style.TYPE.title.font), size)
        page.Place(fs, 0, 0, "CENTER", o.box, "CENTER", 0, 0)
        page.undo[#page.undo + 1] = function()
            Render.CellAway(o.cell)
            Game.Letters(fs, nil)
        end
    end
    function o.Paint(color)
        if not fs:IsShown() then return Render.CellAway(o.cell) end
        local px = Geometry.Px(host, 1)
        local w, h = fs:GetUnboundedStringWidth() + 1.15 * size * U, 1.5 * size * U
        o.box:SetSize(w, h)
        Render.CellPaint(o.cell, w / px, h / px, h / px * C.button.lean, "plate", { color = color, alpha = 1 }, { color = C.ink, alpha = 1, size = C.button.line })
        Game.Letters(fs, Style.Letters(color))
    end
    return o
end

-- == A star ==

-- A gold star on frame host with a number on it. at: its middle from the window's top left, its size, and the number's, in reference px. Place(f)
-- puts it in window f, and Say(n) writes on it, or takes it away with nil.
function Game.Star(host, at)
    local o = { burst = ns.Burst.New(host, "BACKGROUND", 0), number = Render.Text(host) }
    local function face(fs) Render.Face(fs, Media.FontFile(Style.TYPE.title.font), at[4] * U) end
    function o.Place(f)
        for _, r in ipairs({ o.burst.box, o.number }) do
            r:ClearAllPoints()
            r:SetPoint("CENTER", f, "TOPLEFT", at[1] * U, -at[2] * U)
        end
        face(o.number)
        ns.Burst.Letters(o.number, at[4] * U, Style.BURST.lines.number, face, Game.Letters)
    end
    function o.Say(n)
        if n then ns.Burst.Paint(o.burst, at[3] / 2 * U / Geometry.Px(host, 1), C.gold, 1) else ns.Burst.Away(o.burst) end
        o.number:SetShown(n ~= nil)
        o.number:SetText(n or "")
        Game.Letters(o.number, C.text)
    end
    return o
end

-- == One window ==

-- In reference px. search: the magnifier's size and distance, where the words start and the room left for the clear button.
local SEARCH = { icon = 14, pad = 12, word = 32, clear = 24 }

local GROUND = { "header", "line", "dots", "foot", "footLine" }

function Game.New()
    local page = { undo = {} }
    local undo = page.undo                          -- what puts the game's own back, last first
    local bars, buttons, scrolls, ground = {}, {}, {}, nil

    function page.Back()
        for i = #undo, 1, -1 do undo[i]() end
        wipe(undo)
    end

    -- Region r at the points given, { point, to, its point, x, y } each in units.
    function page.Points(r, ...)
        local points = {}
        for i = 1, r:GetNumPoints() do points[i] = { r:GetPoint(i) } end
        undo[#undo + 1] = function()
            r:ClearAllPoints()
            for _, q in ipairs(points) do r:SetPoint(unpack(q)) end
        end
        r:ClearAllPoints()
        for i = 1, select("#", ...) do r:SetPoint(unpack((select(i, ...)))) end
    end

    -- Region r at one point, w by h reference px (nil: as it is).
    function page.Place(r, w, h, ...)
        local W, H = r:GetSize()
        if r:GetObjectType() == "FontString" then         -- a text with no width of its own is as wide as its words
            W, H = math.abs(W - r:GetUnboundedStringWidth()) > 1 and W or 0, 0
        end
        undo[#undo + 1] = function() r:SetSize(W, H) end
        page.Points(r, { ... })
        if w then r:SetSize(w * U, h * U) end
    end

    -- Texture t with no picture, whether the game shows it or not.
    function page.Blank(t)
        if type(t) ~= "table" or not t.SetTexture or Forbidden(t) then return end
        local was, atlas = t:GetTexture(), t:GetAtlas()
        undo[#undo + 1] = function() if atlas then t:SetAtlas(atlas) else t:SetTexture(was) end end
        t:SetTexture(Media.COMIC.clear)
    end

    -- Every picture of frame r's own, unseen, but for those in keep. So is what the Skins draw on it later.
    local cleared = {}
    function page.Clear(r, keep)
        if not cleared[r] then
            undo[#undo + 1] = function() cleared[r] = nil end
            cleared[r] = true
        end
        for _, t in ipairs({ r:GetRegions() }) do
            if not Forbidden(t) and t:GetObjectType() == "Texture" and not (keep and keep[t]) and t:GetAlpha() > 0 then page.Fade(t) end
        end
    end

    -- Region or frame r, unseen, unless the client keeps it from addons. The game's item buttons have a SetAlpha of their own, which leaves out what else is on them.
    function page.Fade(r)
        if Forbidden(r) then return end
        local a, SetAlpha = r:GetAlpha(), r:IsObjectType("Frame") and UIParent.SetAlpha or r.SetAlpha
        undo[#undo + 1] = function()
            unseen[r] = nil
            SetAlpha(r, a)
        end
        unseen[r] = r:GetObjectType() == "FontString" or nil
        SetAlpha(r, 0)
    end

    -- The page draws the game's button b itself: the shared button look and Daylight UI's stay off it, and its own words out of sight.
    function page.Own(b)
        undo[#undo + 1] = function() ns.WindowButtons.Fill(b, nil) end
        local own = b:GetFontString()
        if own then page.Fade(own) end
        ns.WindowButtons.Fill(b, function()
            if own then own:SetAlpha(0) end
            return false
        end)
    end

    -- Text fs in color c until the page goes, whatever color the Skins give it.
    local mine = {}
    function page.Letters(fs, c)
        if not mine[fs] then
            mine[fs] = true
            undo[#undo + 1] = function()
                mine[fs] = nil
                Game.Letters(fs, nil)
            end
        end
        Game.Letters(fs, c)
    end

    -- Text fs in typeface file, size reference px high.
    function page.Face(fs, file, size, justify)
        local font, high, flags = fs:GetFont()
        local side, r, g, b, a = fs:GetJustifyH(), fs:GetTextColor()
        local x, y = fs:GetShadowOffset()
        undo[#undo + 1] = function()
            if font then Render.Face(fs, font, high, flags) end
            fs:SetJustifyH(side)
            Render.TextColor(fs, { r, g, b }, a)
            fs:SetShadowOffset(x, y)
        end
        Render.Face(fs, file, size * U)
        fs:SetShadowOffset(0, 0)
        if justify then fs:SetJustifyH(justify) end
    end

    -- Status bar b in ink on the field's ground. words: the game's text on it, or nil. PenUltimate UI draws them itself, size reference px high (nil:
    -- 16) in the bar's middle, or right reference px from its right end: a split text has functions of PenUltimate UI's on it, which the game would run.
    function page.Bar(b, words, size, right)
        local o = bars[b]
        if not o then
            o = { edge = Render.Solid(b, "BACKGROUND", -2), back = Render.Solid(b, "BACKGROUND", -1) }
            o.edge:SetPoint("TOPLEFT", -2 * U, 2 * U)
            o.edge:SetPoint("BOTTOMRIGHT", 2 * U, -2 * U)
            o.back:SetAllPoints(b)
            if words then
                local front = CreateFrame("Frame", nil, b)      -- over the fill's leaning end
                front:SetAllPoints(b)
                front:SetFrameLevel(b:GetFrameLevel() + 4)
                front:EnableMouse(false)
                local side = right and "RIGHT" or "CENTER"
                o.text = Render.Text(front)
                Render.TextTwin(o.text)
                o.text:SetPoint(side, b, side, -(right or 0) * U, 0)
                o.text:SetJustifyH(side)
                local function follow() o.text:SetText(words:GetText()) end
                hooksecurefunc(words, "SetText", follow)
                hooksecurefunc(words, "SetFormattedText", follow)
                follow()
            end
            bars[b] = o
        end
        local fill = b:GetStatusBarTexture()
        local was, r, g, bl = fill:GetTexture(), b:GetStatusBarColor()
        fill:SetTexture(Media.WHITE)
        local pieces = { o.edge, o.back, o.text }
        for _, t in ipairs(pieces) do t:Show() end
        undo[#undo + 1] = function()
            fill:SetTexture(was)
            b:SetStatusBarColor(r, g, bl)
            for _, t in ipairs(pieces) do t:Hide() end
            Render.BarEnd(b, nil)
        end
        if words then
            page.Fade(words)
            Render.Face(o.text, Media.FontFile(Style.TYPE.title.font), (size or 16) * U)
        end
        return o
    end

    -- Its words are dark on the fill and light past it. c: the fill's color (nil: the class color).
    function page.PaintBar(b, v, c)
        local o, E = bars[b], C.barEnd
        c = c or v.tab.color
        Render.Paint(o.edge, C.ink, 1)
        Render.Paint(o.back, v.search.color, 1)
        b:SetStatusBarColor(c[1], c[2], c[3])
        Render.BarEnd(b, b:GetHeight() / Geometry.Px(b, 1), c, 1, E.lean, E.dots, { color = C.ink, alpha = 1, size = 2 })
        if o.text then
            Render.TextSplit(o.text, b, Style.Letters(v.search.color), 1)
            Game.Letters(o.text, Style.Letters(c))      -- by the frame the split puts it on
        end
    end

    -- PenUltimate UI's pieces on status bar b. Read only.
    function page.BarOf(b) return bars[b] end

    -- Region r at at, { x, y, width, height } from window f's top left, in reference px.
    function page.Put(f, r, at)
        page.Place(r, at[3], at[4], "TOPLEFT", f, "TOPLEFT", at[1] * U, -at[2] * U)
        ns.WindowControls.Sized(r)
    end

    -- Search box b at at: its magnifier, and its words after it.
    function page.Search(f, b, at)
        page.Put(f, b, at)
        page.Place(b.searchIcon, SEARCH.icon, SEARCH.icon, "LEFT", b, "LEFT", SEARCH.pad * U, 0)
        page.Points(b.Instructions, { "TOPLEFT", b, "TOPLEFT", SEARCH.word * U, 0 }, { "BOTTOMRIGHT", b, "BOTTOMRIGHT", -SEARCH.clear * U, 0 })
        local l, r, t, m = b:GetTextInsets()
        b:SetTextInsets(SEARCH.word * U, SEARCH.clear * U, t, m)
        undo[#undo + 1] = function() b:SetTextInsets(l, r, t, m) end
    end

    function page.Dropdown(f, b, at)
        page.Put(f, b, at)
        page.Place(b.Text, nil, nil, "LEFT", b, "LEFT", SEARCH.pad * U, 0)
    end

    -- The game's button b in the drawn windows' button, W by H reference px at the point the rest names. words: what stands on it (nil: its
    -- own). main: gold while it can be clicked. size: its words', in reference px.
    function page.Button(b, W, H, words, main, size, ...)
        local o, own = buttons[b], b:GetFontString()
        if not o then
            o = { front = CreateFrame("Frame", nil, b) }    -- Daylight UI gives every text on a page button its own font
            o.front:SetAllPoints(b)
            o.text = Render.Text(o.front)
            o.text:SetPoint("CENTER", b, "CENTER", 0, 0)
            if own then hooksecurefunc(b, "SetText", function(_, now) if o.own then o.text:SetText(now) end end) end
            local function again() page.PaintButton(b) end
            b:HookScript("OnEnable", again)
            b:HookScript("OnDisable", again)
            buttons[b] = o
        end
        undo[#undo + 1] = function() ns.WindowButtons.Fill(b, nil) end
        page.Place(b, W, H, ...)
        Render.Face(o.text, Media.FontFile(Style.TYPE.title.font), size * U)
        o.on, o.main, o.own = true, main, words == nil
        if own then page.Fade(own) end
        o.text:SetText(words or b:GetText())
        o.text:Show()
        undo[#undo + 1] = function()
            o.on = false
            o.text:Hide()
            if o.arrow then o.arrow:SetAlpha(1) end
        end

        -- Daylight UI draws the button, and its arrow with it, after this page is first laid out.

        ns.WindowButtons.Fill(b, function(live)
            page.PaintButton(b)
            return main and live and { color = C.gold, alpha = 1 } or nil
        end)
        page.PaintButton(b)
    end

    function page.PaintButton(b)
        local o, v, own = buttons[b], ns.Windows.Values(), b:GetFontString()
        if not (o.on and v) then return end
        o.arrow = o.arrow or ns.Daylight.Controls.PageArrow(b)
        if o.arrow then o.arrow:SetAlpha(0) end
        if own then own:SetAlpha(0) end
        Render.TextColor(o.text, not b:IsEnabled() and v.quietText.color or o.main and Style.InkOn({ C.gold }, { C.ink, 0 }, { C.white, 1 }) or v.controlText.color, 1)
    end

    -- The rows of the game's list box high units tall, or what high(place, data) says of each, with pads, { over, under, left, right, between } in
    -- reference px. Gives back what lays its rows again.
    function page.List(box, high, pads)
        local view = box:GetView()
        local was, extent, calculator = view:GetPadding(), view.elementExtent, view.elementExtentCalculator
        local function relay()                      -- its Rebuild would drop what is picked in it
            if not box:HasDataProvider() then return end
            view:SignalDataChangeEvent(1)               -- ScrollBoxListView.lua's DataProviderReassigned: every row is taken again
        end
        view:SetPadding(pads[1] * U, pads[2] * U, pads[3] * U, pads[4] * U, pads[5] * U)
        view.elementExtentCalculator = type(high) == "function" and high or nil
        view.elementExtent = type(high) == "number" and high or nil
        view:ClearCachedData()
        undo[#undo + 1] = function()
            view.padding, view.elementExtent, view.elementExtentCalculator = was, extent, calculator
            view:ClearCachedData()
            relay()
        end
        return relay
    end

    local function paintScroll(o, share)
        o.light = share
        ns.WindowControls.Paint("scroll", o, ns.WindowControls.Look(ns.Windows.Values()))
        for _, t in ipairs({ o.ground, o.handle }) do t:SetShown(o.d.bar:HasScrollableExtent()) end     -- none where there is nothing to scroll
    end

    -- The scrollbar bar of a list of the game's, between the two points given (Points).
    function page.ScrollBar(bar, ...)
        local o = scrolls[bar]
        if not o then
            o = ns.WindowControls.Record(bar)
            o.d = { kind = "scroll", thumb = bar:GetThumb(), bar = bar }
            scrolls[bar] = o
            hooksecurefunc(bar, "SetVisibleExtentPercentage", function() if o.dressed then page.PaintScroll(bar) end end)
            for name, is in pairs({ OnEnter = true, OnLeave = false }) do
                o.d.thumb:HookScript(name, function()
                    if o.dressed then Passage.Light(o, is, function(_, share) paintScroll(o, share) end) end
                end)
            end
        end
        o.dressed = true
        undo[#undo + 1] = function()
            o.dressed = false
            Passage.Forget(o)
            for _, t in ipairs({ o.ground, o.handle }) do t:Hide() end
        end
        page.Points(bar, ...)
        for _, key in ipairs({ "Back", "Forward" }) do if bar[key] then page.Fade(bar[key]) end end
        page.Points(bar.Track, { "TOPLEFT", bar, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0 })     -- over its arrows' room
        page.Clear(bar.Track)
        page.Clear(o.d.thumb)
    end

    -- The Skins dress what is in a page as it is first shown, which may be after the page is laid out.
    if relights then
        ns.Daylight.Controls.GameShells(function(f, pieces)
            if not cleared[f] then return end
            for _, t in ipairs(pieces) do
                if t:IsShown() then
                    t:Hide()
                    undo[#undo + 1] = function() t:Show() end
                end
            end
        end)
        ns.Daylight.Controls.GameScrolls(function(bar)
            local o = scrolls[bar]
            if not (o and o.dressed) then return end
            for _, r in ipairs({ bar.Track, o.d.thumb }) do page.Clear(r) end
        end)
    end

    function page.PaintScroll(bar) paintScroll(scrolls[bar], Passage.Lit(scrolls[bar])) end

    -- Behind window f's page: the header strip at.head tall with a line at.rule tall under it, dots in its bottom right corner and, with
    -- at.foot, a strip that tall along its foot.
    function page.Ground(f, at)
        local o = ground
        if not o then
            o = { header = Render.Solid(f, "BACKGROUND", 1), line = Render.Solid(f, "BACKGROUND", 2), dots = Render.Solid(f, "BACKGROUND", 1) }
            o.dots:SetTexture(Media.COMIC.corner)
            if at.foot then o.foot, o.footLine = Render.Solid(f, "BACKGROUND", 1), Render.Solid(f, "BACKGROUND", 2) end
            ground = o
        end
        local side = Geometry.Px(f, (ns.Windows.Values() or Style.WindowValues()).border.size)
        o.header:ClearAllPoints()
        o.header:SetPoint("TOPLEFT", f, "TOPLEFT", side, -side)
        o.header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -side, -side)
        o.high = at.head * U - side
        o.header:SetHeight(o.high)
        o.line:ClearAllPoints()
        o.line:SetPoint("TOPLEFT", o.header, "BOTTOMLEFT", 0, 0)
        o.line:SetPoint("TOPRIGHT", o.header, "BOTTOMRIGHT", 0, 0)
        o.line:SetHeight(at.rule * U)
        if o.foot then
            o.foot:ClearAllPoints()
            o.foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", side, side)
            o.foot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -side, side)
            o.foot:SetHeight(at.foot * U - side)
            o.footLine:ClearAllPoints()
            o.footLine:SetPoint("BOTTOMLEFT", o.foot, "TOPLEFT", 0, 0)
            o.footLine:SetPoint("BOTTOMRIGHT", o.foot, "TOPRIGHT", 0, 0)
            o.footLine:SetHeight(at.rule * U)
        end
        o.dots:ClearAllPoints()
        if o.foot then
            o.dots:SetPoint("BOTTOMRIGHT", o.footLine, "TOPRIGHT", 0, 0)
        else
            o.dots:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -side, side)
        end
        page.Dots(at.dots)
        for _, key in ipairs(GROUND) do if o[key] then o[key]:Show() end end
        undo[#undo + 1] = function()
            for _, key in ipairs(GROUND) do if o[key] then o[key]:Hide() end end
            Render.TitleAway(o.header)
        end
        return o
    end

    -- The dots n reference px square.
    function page.Dots(n) if ground then ground.dots:SetSize(n * U, n * U) end end

    function page.PaintGround(v)
        local o = ground
        local host = o.header:GetParent()
        ns.Windows.Kit.TitleBar(o.header, v.strip, v.character.titleBar, host, o.high)
        Render.Paint(o.line, C.ink, 1)
        Render.Paint(o.dots, v.stage.color, v.stage.alpha)
        if not o.foot then return end
        Render.Paint(o.foot, v.strip.color, v.strip.alpha)
        Render.Paint(o.footLine, C.ink, 1)
    end

    return page
end
