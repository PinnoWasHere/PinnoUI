-- What more than one of the game's windows built to a drawing (GamePage.lua) has in it, as Study 078 draws it: a box with a titled head, a
-- reward on a bar, a tile, a picked icon and a section's name.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Geometry, Passage, Media = ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Media
local Game, C = ns.GamePage, Style.COMIC
local U, hang = Game.U, Game.Hang

-- == A box ==

-- A box on frame host by B, in reference px: wide, the height of its head and of the rule under it, its edge, and title, where its words start,
-- their middle and size. The caller places it. Paint(v) colors it by the look v.
function Game.Box(host, B)
    local b = CreateFrame("Frame", nil, host)
    for n, key in ipairs({ "edge", "fill", "head", "rule" }) do b[key] = Render.Solid(b, "BACKGROUND", n - 1) end
    b.edge:SetPoint("TOPLEFT", -B.edge * U, B.edge * U)
    b.edge:SetPoint("BOTTOMRIGHT", B.edge * U, -B.edge * U)
    b.fill:SetAllPoints(b)
    hang(b.head, b, 0, 0, B.wide, B.head)
    hang(b.rule, b, 0, B.head, B.wide, B.rule)
    b.title, b.state = Render.Text(b), Render.Text(b)
    b.title:SetPoint("LEFT", b, "TOPLEFT", B.title[1] * U, -B.title[2] * U)
    function b.Paint(v)
        Render.Paint(b.edge, C.ink, 1)
        Render.Paint(b.fill, v.strip.color, 1)
        Render.Paint(b.head, v.stripHead.color, 1)
        Render.Paint(b.rule, C.ink, 1)
        Render.Face(b.title, Media.FontFile(Style.TYPE.title.font), B.title[3] * U)
        Game.Letters(b.title, Style.Mix(v.tab.color, C.white, 0.35))
    end
    return b
end

-- == A section's name ==

local HEADING = { size = 18, count = 15, rule = { 13, 3 } }    -- in reference px. rule: from the words' middle to the line, and its height

-- A section's name on frame host, over a line, with a count at its right end. Place(f, x, y, wide) puts the name's middle at x, y from window f's
-- top left, Say(words, count) writes on it and Paint(v) colors it. On(page) shows it until the page goes.
function Game.Heading(host)
    local H, o = HEADING, { name = Render.Text(host), count = Render.Text(host), rule = Render.Solid(host, "ARTWORK", 0) }
    local parts = { o.name, o.count, o.rule }
    function o.Shown(is) for _, r in ipairs(parts) do r:SetShown(is) end end
    function o.On(page)
        o.Shown(true)
        page.undo[#page.undo + 1] = function() o.Shown(false) end
    end
    function o.Place(f, x, y, wide)
        for key, at in pairs({ name = x, count = x + wide }) do
            o[key]:ClearAllPoints()
            o[key]:SetPoint(key == "name" and "LEFT" or "RIGHT", f, "TOPLEFT", at * U, -y * U)
        end
        hang(o.rule, f, x, y + H.rule[1], wide, H.rule[2])
    end
    function o.Say(words, count)
        Render.Face(o.name, Media.FontFile(Style.TYPE.title.font), H.size * U)
        Render.Face(o.count, Media.WindowFile("body"), H.count * U)
        o.name:SetText(words)
        o.count:SetText(count or "")
    end
    function o.Paint(v)
        Game.Letters(o.name, Style.Mix(v.tab.color, C.white, 0.35))
        Game.Letters(o.count, Style.TRACKER.quiet)
        Render.Paint(o.rule, C.ink, 1)
    end
    return o
end

-- == A reward on a bar ==

-- PenUltimate UI's reward over the game's frame r by A, in reference px: side and inset, its picture's size and what is cut off it, line, the one it
-- hangs on, and tag, where that starts from the picture's middle and its words' size. On(page) shows it until the page goes, and Say(icon, got,
-- word, now) gives it its picture, gold once it is got, and what is on its tag (nil: none). now: with no fade.
function Game.Prize(r, A)
    local o = { front = CreateFrame("Frame", nil, r) }
    o.front:SetAllPoints(r)
    o.line = Render.Solid(o.front, "BACKGROUND", 0)
    o.line:SetSize(A.line[1] * U, A.line[2] * U)
    o.line:SetPoint("CENTER", r, "CENTER", 0, 0)
    o.cell = Render.Cell(o.front, "BORDER", 0)
    o.cell.box:SetSize(A.side * U, A.side * U)
    o.cell.box:SetPoint("CENTER", r, "CENTER", 0, 0)
    o.icon = Render.Icon(o.front, "ARTWORK")
    o.word = Render.Text(o.front)
    o.tag = Game.Tag(o.front, o.word, A.tag[3], 1)
    o.tag.box:SetPoint("TOPLEFT", r, "CENTER", A.tag[1] * U, -A.tag[2] * U)

    local function paint()
        if not o.on then return end
        local lit, side = Passage.Lit(o), A.side * U / Geometry.Px(o.front, 1)
        Render.LeanIcon(o.cell, o.icon, side, side, side * 0.2, A.inset, Style.Toward(C.white, C.gold, lit))
        o.icon:SetDesaturation(1 - lit)
        Render.Paint(o.line, C.ink, 1)
        o.tag.Paint(Style.Toward(C.paper, C.gold, lit))
    end

    function o.On(page)
        o.on = true
        o.front:Show()
        page.undo[#page.undo + 1] = function()
            o.on = false
            o.front:Hide()
            Passage.Forget(o)
        end
        o.tag.Dress(page)
    end

    function o.Say(icon, got, word, now)
        Render.SetIcon(o.icon, icon)
        o.word:SetText(word or "")
        o.word:SetShown(word ~= nil)
        Passage.Light(o, got, paint, now)
        paint()
    end
    return o
end

-- == A tile ==

-- line and edge: how far a tile's own line and the ink one stand out, dot: how far apart its dots are, in reference px.
local TILE = { line = 5, edge = 3, dot = 3.5 }

-- The tile behind the game's frame b, wide by high reference px, for a thing the player may have. over: the frame its shade is on (nil: b), over
-- a model that has a frame of its own. On(page) shows it until the page goes, Paint(has) colors it, in shade under dots while it is not the
-- player's, and Light(rest, share) draws the line round it: in color rest by share (nil: whole), and in the class color under the pointer.
function Game.Tile(b, wide, high, over)
    local T, E = TILE, Media.COMIC.evenDots
    local o = { over = over or b }
    for i, key in ipairs({ "line", "edge", "fill" }) do o[key] = Render.Solid(b, "BACKGROUND", i) end
    for i, key in ipairs({ "shade", "dots" }) do o[key] = Render.Solid(o.over, "OVERLAY", i - 3) end
    for _, key in ipairs({ "line", "edge" }) do hang(o[key], b, -T[key], -T[key], wide + 2 * T[key], high + 2 * T[key]) end
    for _, key in ipairs({ "fill", "shade", "dots" }) do o[key]:SetAllPoints(b) end
    o.dots:SetTexture(E.file, "REPEAT", "REPEAT")
    o.dots:SetTexCoord(0, wide / (E.cols * T.dot), 0, high / (E.rows * T.dot))
    local function show(keys, on) for _, key in ipairs(keys) do o[key]:SetShown(on) end end

    function o.On(page)
        show({ "line", "edge", "fill" }, true)
        page.undo[#page.undo + 1] = function()
            show({ "line", "edge", "fill", "shade", "dots" }, false)
            Passage.Forget(o)
        end
    end

    function o.Paint(has)
        local v = ns.Windows.Values()
        Render.Paint(o.edge, C.ink, 1)
        Render.Paint(o.fill, has and v.strip.color or Style.Mix(v.body.color, v.strip.color, 0.4), 1)
        Render.Paint(o.shade, v.body.color, 0.55)
        Render.Paint(o.dots, C.ink, 0.4)
        show({ "shade", "dots" }, not has)
    end

    function o.Light(rest, share)
        local lit, accent = Passage.Lit(o), ns.Windows.Values().tab.color
        share = rest and (share or 1) or 0
        Render.Paint(o.line, rest and Style.Toward(accent, rest, share * (1 - lit)) or accent, math.max(share, lit))
    end
    return o
end

-- == A picked icon ==

local REST = 0.6                                    -- an icon's opacity while it is not the picked one

-- Icon o.icon leaning in cell o.cell, side px wide: gray but for the picked one of its row (o.pick), with a line in the class color round that
-- one and a white one under the pointer. crop: the part of its picture that shows, for one of the game's atlas pictures, or nil.
function Game.PickIcon(o, side, atlas, crop)
    local lit, picked = Passage.Lit(o), Passage.Lit(o.pick)
    Render.LeanIcon(o.cell, o.icon, side, side, side * 0.2, 5, Style.Toward(Style.Toward(C.ink, C.white, lit), ns.Windows.Values().tab.color, picked))
    if atlas then Game.Crop(o.icon, atlas, crop) end
    o.icon:SetDesaturation(1 - picked)
    o.icon:SetAlpha(REST + (1 - REST) * math.max(lit, picked))
end

-- == How far along ==

-- How far along something is, from the first line of what the game asks for that says so: "3 / 5".
function Game.Progress(requirements)
    for _, r in ipairs(requirements or {}) do
        local have, need = Game.Plain(r.requirementText):match("(%d[%d,%.]*)%s*/%s*(%d[%d,%.]*)")
        if have then return have .. " / " .. need end
    end
    return ""
end
