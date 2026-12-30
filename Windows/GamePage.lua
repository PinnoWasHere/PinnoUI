-- What a window of the game's own needs to stand in the look of Daylight UI's windows as drawn (WindowProfessions.lua, WindowCollections.lua and its
-- pages): its pieces moved, restyled and blanked with what brings each back, a skill bar, a leaning plate over a button, and the header strip,
-- foot strip and dots behind its page.
--
-- Game.New() is one window's record. Each of its functions notes how to give back what it changes, and Back() runs those, last first.
-- Shells.lua asks Game.Of(f) for the page of the window it draws a box on, and calls its Stand(f, on).
--
-- The game keeps every word, number and click. Nothing here is called in a fight but the painting.

local _, ns = ...
if not ns.ready then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local C = Style.COMIC

local Game = {}
ns.GamePage = Game

local U = 1 / ns.Player.REF                         -- a reference px in units
Game.U = U

-- == The windows ==

local pages = {}                                    -- a game window's global name -> its page: Stand(f, on)

function Game.Add(name, page) pages[name] = page end

local onFill = {}                                   -- a bar's record (page.Bar), by the frame its letters over the fill are on

-- The Skins make dark letters light again, with a shadow.
if ns.Daylight.Retail() then
    ns.Daylight.Controls.GameInk(function(f)
        local o = onFill[f]
        if not (o and o.text:IsShown()) then return end
        o.text:SetShadowOffset(0, 0)
        Render.TextColor(o.text, o.letters, 1)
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

-- == A button ==

-- A leaning plate of PinnoUI's own over the game's button b, W by H reference px, for one with a picture where the drawing has words. hot: its
-- color under the pointer (nil: a button's). Its Say(words, size) writes on it, paint(_, share) draws it lit by share, and f is its frame.
function Game.Plate(b, W, H, hot)
    local f = CreateFrame("Frame", nil, b)
    f:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    f:SetSize(W * U, H * U)
    f:EnableMouse(false)
    local o = { f = f, cell = Render.Cell(f, "BACKGROUND", 0), text = Render.Text(f) }
    o.cell.box:SetAllPoints(f)
    o.text:SetPoint("CENTER", f, "CENTER", 0, 0)
    function o.paint(_, share)
        local v = ns.Windows.Values()
        if not (f:IsShown() and v) then return end
        local px = Geometry.Px(f, 1)
        local w, h = f:GetWidth() / px, f:GetHeight() / px
        Render.CellPaint(o.cell, w, h, h * C.button.lean, "plate", { color = Style.Toward(v.button.color, hot or C.button.lit, share), alpha = 1 },
            { color = C.ink, alpha = 1, size = C.button.line })
        Render.TextColor(o.text, Style.Toward(v.controlText.color, C.white, share), 1)
    end
    function o.Say(words, size)
        Render.Face(o.text, Media.FontFile(Style.TYPE.title.font), size * U)
        o.text:SetText(words)
    end
    b:HookScript("OnEnter", function() if f:IsShown() then Passage.Light(o, true, o.paint) end end)
    b:HookScript("OnLeave", function() if f:IsShown() then Passage.Light(o, false, o.paint) end end)
    return o
end

-- == One window ==

local GROUND = { "header", "line", "dots", "foot", "footLine" }

function Game.New()
    local page = { undo = {} }
    local undo = page.undo                          -- what puts the game's own back, last first
    local bars, ground = {}, nil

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
        if type(t) ~= "table" or not t.SetTexture then return end
        local was, atlas = t:GetTexture(), t:GetAtlas()
        undo[#undo + 1] = function() if atlas then t:SetAtlas(atlas) else t:SetTexture(was) end end
        t:SetTexture(Media.COMIC.clear)
    end

    -- Every picture of frame r's own, unseen, but for those in keep.
    function page.Clear(r, keep)
        for _, t in ipairs({ r:GetRegions() }) do
            if t:GetObjectType() == "Texture" and not (keep and keep[t]) and t:GetAlpha() > 0 then page.Fade(t) end
        end
    end

    -- Region or frame r, unseen.
    function page.Fade(r)
        local a = r:GetAlpha()
        undo[#undo + 1] = function() r:SetAlpha(a) end
        r:SetAlpha(0)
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

    -- Status bar b in ink on the field's ground. words: the game's text on it, or nil. PinnoUI draws them itself, size reference px high (nil:
    -- 16) in the bar's middle, or right reference px from its right end: a split text has functions of PinnoUI's on it, which the game would run.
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
            o.letters = Style.Letters(c)
            Render.TextColor(o.text, o.letters, 1)
            Render.TextSplit(o.text, b, Style.Letters(v.search.color), 1)
            onFill[o.text:GetParent()] = o
        end
    end

    -- PinnoUI's pieces on status bar b. Read only.
    function page.BarOf(b) return bars[b] end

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
        o.header:SetHeight(at.head * U - side)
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
        undo[#undo + 1] = function() for _, key in ipairs(GROUND) do if o[key] then o[key]:Hide() end end end
        return o
    end

    -- The dots n reference px square.
    function page.Dots(n) if ground then ground.dots:SetSize(n * U, n * U) end end

    function page.PaintGround(v)
        local o = ground
        Render.Paint(o.header, v.strip.color, v.strip.alpha)
        Render.Paint(o.line, C.ink, 1)
        Render.Paint(o.dots, v.stage.color, v.stage.alpha)
        if not o.foot then return end
        Render.Paint(o.foot, v.strip.color, v.strip.alpha)
        Render.Paint(o.footLine, C.ink, 1)
    end

    return page
end
