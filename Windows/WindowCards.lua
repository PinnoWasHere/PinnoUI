-- The windows drawn in Study 073: the pieces one window has and another has not, on the rules of WindowPage.lua.
--
-- - Box: a heading and what it holds, as the Character window's stats.
-- - Guild: the message of the day on a paper strip, and the member's card.
-- - Card: a friend's card. Row: the class symbol, the tag and the dot of a row.
-- - Recipe: its boxes and its two actions. Making: the bar of a run.

local _, ns = ...
if not ns.ready then return end

local Style, Render, Geometry, Passage = ns.Style, ns.Render, ns.Geometry, ns.Passage
local K, Text = ns.Windows.Kit, ns.WindowText
local Page, Sheet = K.Page, K.Sheet
local HEAD, C, REF = Style.WINDOW_HEAD, Style.COMIC, 1 / ns.Player.REF
local ink, dark = Page.Ink, Page.Dark

local WEAK = { __mode = "k" }

-- In Daylight UI's units. pad: a box's words from its side. head and row: how high its title and a line are. button: the room beside a
-- link's word on its plate. bar: the height of a run's bar. class: a class symbol in a friend's row, and room: what it takes.
-- spread: how much less than its line's height a name and the words under it take; big: under a recipe's larger title, which takes more.
local AT = { pad = 8, head = 24, row = 22, button = 9, bar = 28, class = 28, room = 34, symbol = 40, spread = 4, big = -5 }

local function px(f, n) return Geometry.Px(f, n) end
local function plain(n) return Geometry.Readable(n) and n or nil end
local function long(fs) return plain(fs:GetUnboundedStringWidth()) or 0 end

-- == Boxes ==

local boxes = setmetatable({}, WEAK)                -- frame -> its boxes, in turn

local function boxOn(host, i)
    local list = boxes[host]
    if not list then
        list = {}
        boxes[host] = list
    end
    local o = list[i]
    if o then return o end
    local function piece(sub)
        local t = Render.Solid(host, "BACKGROUND", sub)
        t:Hide()
        return t
    end
    o = { edge = piece(-8), fill = piece(-7), title = piece(-6), line = piece(-5) }
    list[i] = o
    return o
end

function Page.Boxes(host) return boxes[host] end

local LAYER = { edge = "boxEdge", fill = "strip", title = "stripHead", line = "boxEdge" }

local function paintBox(o, route, on)
    for key, layer in pairs(LAYER) do
        local v = K.values[layer]
        local a = on and K.Shown(v) or 0
        K.own[o[key]] = route
        if a > 0 then Render.Paint(o[key], v.color, a) end
        Passage.Frame(o[key], a > 0)
    end
end

-- Box o of host on route along the top of region from { region, left point, x, y, right point }, tall units tall, its title high units.
local function layBox(host, o, route, from, tall, high)
    local rule = px(host, K.values.boxEdge.size)
    o.edge:ClearAllPoints()
    o.edge:SetPoint("TOPLEFT", from[1], from[2], from[3], from[4])
    o.edge:SetPoint("TOPRIGHT", from[1], from[5], -from[3], from[4])
    o.edge:SetHeight(tall)
    o.fill:ClearAllPoints()
    o.fill:SetPoint("TOPLEFT", o.edge, "TOPLEFT", rule, -rule)
    o.fill:SetPoint("BOTTOMRIGHT", o.edge, "BOTTOMRIGHT", -rule, rule)
    o.title:ClearAllPoints()
    o.title:SetPoint("TOPLEFT", o.fill, "TOPLEFT", 0, 0)
    o.title:SetPoint("TOPRIGHT", o.fill, "TOPRIGHT", 0, 0)
    o.title:SetHeight(high - rule)
    o.line:ClearAllPoints()
    o.line:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, 0)
    o.line:SetPoint("TOPRIGHT", o.title, "BOTTOMRIGHT", 0, 0)
    o.line:SetHeight(rule)
    paintBox(o, route, true)
end

local function shift(fs, route, by)
    K.KeepSpot(fs, route)
    for i = 1, fs:GetNumPoints() do
        local p, to, on, _, y = fs:GetPoint(i)
        if p == "BOTTOMLEFT" and by > 0 or p == "BOTTOMRIGHT" and by < 0 then fs:SetPoint(p, to, on, by, y) end
    end
end

-- How far piece p's top is under its list's.
local function topOf(p) return -(plain(select(5, p:GetPoint(1))) or 0) end

-- The headings of stack s on route, each in a box with the pieces under it.
local function boxed(s, route)
    local n, first, foot = 0, nil, 0
    local host = nil
    local function close()
        if not first then return end
        n = n + 1
        host = first:GetParent()
        layBox(host, boxOn(host, n), route, { first, "TOPLEFT", 0, 0, "TOPRIGHT" }, foot - topOf(first) + AT.pad / 2, first:GetHeight())
    end
    for _, p in ipairs(s.pieces) do
        if p.isSection then
            close()
            first, foot = p, 0
            K.Hide(p.line, route)
            shift(p.text, route, AT.pad)
            shift(p.value, route, -AT.pad)
        end
        foot = math.max(foot, topOf(p) + (plain(p:GetHeight()) or 0))
    end
    close()
    for i, o in ipairs(host and boxes[host] or {}) do
        if i > n then paintBox(o, route, false) end
    end
end

Page.Boxed = boxed

local titles = setmetatable({}, WEAK)               -- frame -> the title of its own box

-- Frame f's own box named word, from y units under its top and high units tall, its title included.
local function ownBox(f, route, word, y, high, on)
    local fs, o = titles[f], boxOn(f, 1)
    if not fs then
        if not on then return end
        fs = Render.Text(f, nil, nil, "ARTWORK")
        fs:Hide()
        titles[f] = fs
    end
    if on then
        layBox(f, o, route, { f, "TOPLEFT", AT.pad, -y, "TOPRIGHT" }, high, AT.head)
        Render.Face(fs, ns.Media.FontFile(Style.TYPE.title.font), Style.TYPE.title.size * REF)
        fs:SetText(word)
        fs:SetPoint("LEFT", o.title, "LEFT", AT.pad, 0)
        Render.TextColor(fs, Style.Mix(K.values.tab.color, C.white, 0.35), 1)
    else
        paintBox(o, route, false)
    end
    K.own[fs] = route
    Passage.Frame(fs, on)
end

local function put(r, route, ...)
    K.KeepSpot(r, route)
    r:ClearAllPoints()
    for i = 1, select("#", ...) do
        local p = select(i, ...)
        r:SetPoint(p[1], p[2], p[3], p[4], p[5])
    end
end

-- Text fs at the side of its box, and back on its own side with the route.
local function side(fs, route, how)
    local was = fs:GetJustifyH()
    K.Mark(fs, "justify", route, function() fs:SetJustifyH(was) end)
    fs:SetJustifyH(how)
end

-- == The guild's message of the day ==

local papers = setmetatable({}, WEAK)               -- its line -> { paper, tag }

local function drawPaper(m)
    local o = papers[m]
    local unit = px(m, 1)
    local W, H, wide = plain(m:GetWidth()), plain(m:GetHeight()), long(m.key)
    if not (o and o.on and W and H and W > 0) then return end
    local lean = math.min(H * 0.25, 8) / unit
    Render.PlacardPaint(o.paper, W / unit, H / unit, 0, lean, { color = C.paper, alpha = 1 }, Style.WINDOW_PAPER)
    local tall = Style.WINDOW_HEAD.words + 8
    o.tag.box:SetSize(wide + 16, tall)
    Render.CellPaint(o.tag, (wide + 16) / unit, tall / unit, 6 / unit, "plate", { color = K.values.tab.color, alpha = 1 },
        { color = C.ink, alpha = 1, size = C.button.line })
end

local function paper(m, route)
    local o = papers[m]
    if not o then
        o = { paper = Render.Placard(m, "BACKGROUND", 0), tag = Render.Cell(m, "BORDER", 0) }
        o.paper.box:SetAllPoints(m)
        o.tag.box:SetPoint("LEFT", m.key, "LEFT", -8, 0)
        papers[m] = o
        m:HookScript("OnSizeChanged", drawPaper)
    end
    o.on = true
    K.Mark(m, "paper", route, function()
        o.on = false
        Render.PlacardAway(o.paper)
        Render.CellAway(o.tag)
        ink(m.text, nil)
        ink(m.key, nil)
    end)
    K.Hide(m.back, route)
    K.Hide(m.edge, route)
    Page.Words(m.key, route)
    Sheet.Face(m.key, route, HEAD.words)
    ink(m.key, dark(K.values.tab.color), 1)
    ink(m.text, C.ink, 1)
    drawPaper(m)
end

-- The member's card (Guild/Card.lua): the class symbol beside the name, and what it tells in a box. It keeps Daylight UI's places in a
-- window too low for that.
local symbols = setmetatable({}, WEAK)              -- frame -> its class symbol

local function symbolOn(f, route, token, size)
    local t = symbols[f]
    local file, l, r, top, b
    if token then file, l, r, top, b = ns.Media.ClassSymbol(token, size / px(f, 1)) end
    if not file then
        if t then t:Hide() end
        return nil
    end
    if not t then
        t = Render.Solid(f, "ARTWORK")
        symbols[f] = t
    end
    K.own[t] = route
    t:SetSize(size, size)
    t:SetTexture(file)
    t:SetTexCoord(l, r, top, b)
    K.ShowOwn(t)
    return t
end

function Page.Symbol(f) return symbols[f] end

local MOVED = { "zoneKey", "rankKey", "onlineKey", "split", "noteLabel", "noteHint", "note", "officerLabel", "officer" }
local cardRows = setmetatable({}, WEAK)             -- card -> its labels, which Daylight UI keeps no name for

-- The labels of card f's three lines, found by their place in Daylight UI's own layout.
local function labelsOf(f, A)
    local o = cardRows[f]
    if o then return o end
    o = {}
    for _, r in ipairs({ f:GetRegions() }) do
        if r:GetObjectType() == "FontString" and r ~= f.rankKey then
            local p, to, _, x, y = r:GetPoint(1)
            if p == "TOPLEFT" and to == f and plain(x) == A.PAD and plain(y) then
                local from = -A.TOP - A.NAME - A.SUB - A.GAP - 4
                if math.abs(y - from) < 1 then o.zoneKey = r elseif math.abs(y - (from - 2 * A.ROW)) < 1 then o.onlineKey = r end
            end
        end
    end
    cardRows[f] = o
    return o
end

local CARD = { top = 62, symbol = 40, lines = 3 }

function Page.Member(n, route)
    local A, f = n.Card, n.Card.frame
    local r = A.r
    if not r then return end
    local keys = labelsOf(f, A)
    Sheet.Face(f.name, route, Style.TYPE.title.size + 3)
    local by = CARD.top + AT.head + 4 - (A.TOP + A.NAME + A.SUB + A.GAP)
    local need = (f.officer:IsShown() and 226 or 180) + by + (f.wide and 3 or 2) * (A.BUTTON + A.BUTTON_GAP) + A.BOTTOM
    local high = plain(f:GetHeight())
    local roomy = keys.zoneKey and keys.onlineKey and high and high >= need or false
    local t = symbolOn(f, route, roomy and r.class or nil, CARD.symbol)
    local moved = { f.name, f.sub, f.zone, f.rank, f.online, f.rankMenu, f.dot }
    if not roomy then
        for _, key in ipairs(MOVED) do moved[#moved + 1] = f[key] or keys[key] end
        for _, x in ipairs(moved) do K.GiveBack(x, "spot") end
        for _, x in ipairs({ f.zone, f.rank, f.online }) do K.GiveBack(x, "justify") end
        K.GiveBack(f.dot, "shown")
        return ownBox(f, route, "About", 0, 0, false)
    end
    local x = A.PAD
    if t then
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", f, "TOPLEFT", A.PAD - 2, -A.TOP + 2)
        x = A.PAD + CARD.symbol + 6
    end
    put(f.name, route, { "TOPLEFT", f, "TOPLEFT", x, -A.TOP }, { "RIGHT", f, "RIGHT", -A.PAD, 0 })
    put(f.sub, route, { "TOPLEFT", f, "TOPLEFT", x, -A.TOP - A.NAME - 2 }, { "RIGHT", f, "RIGHT", -A.PAD, 0 })

    local y = CARD.top + AT.head
    ownBox(f, route, "About", CARD.top, AT.head + CARD.lines * AT.row + 4, true)
    K.Hide(f.dot, route)
    for i, line in ipairs({ { keys.zoneKey, f.zone }, { f.rankKey, f.rank }, { keys.onlineKey, f.online } }) do
        local at = -(y + (i - 1) * AT.row) - 5
        put(line[1], route, { "TOPLEFT", f, "TOPLEFT", A.PAD, at })
        put(line[2], route, { "TOPLEFT", f, "TOPLEFT", A.PAD + A.KEY_W, at }, { "RIGHT", f, "RIGHT", -A.PAD, 0 })
        side(line[2], route, "RIGHT")
    end
    put(f.rankMenu, route, { "TOPRIGHT", f, "TOPRIGHT", -A.PAD, -(y + AT.row) - 1 })

    local first = A.TOP + A.NAME + A.SUB + A.GAP + 3 * A.ROW + 2
    local down = y + CARD.lines * AT.row + 4 + 10 - (first + A.GAP)
    K.Hide(f.split, route)
    for _, key in ipairs({ "noteLabel", "noteHint", "note", "officerLabel", "officer" }) do
        local p = f[key]
        if not K.Marked(p, "spot") then
            local at = {}
            for i = 1, p:GetNumPoints() do
                local a, to, on, px1, py = p:GetPoint(i)
                at[i] = { a, to, on, px1, a:find("TOP") and py - down or py }
            end
            put(p, route, unpack(at))
        end
    end
end

-- The paper strip ends at the member's card, and the card starts under the header beside it.
local asideTo, slides = setmetatable({}, WEAK), setmetatable({}, WEAK)      -- window -> where it is going, and its light
local asides = setmetatable({}, WEAK)               -- window -> how far the strip is in from its right

local function hang(f)
    local room = asides[f] or 0
    local m = f.motd
    for i = 1, m:GetNumPoints() do
        local p, to, on, _, y = m:GetPoint(i)
        if p == "TOPRIGHT" then m:SetPoint(p, to, on, -(Page.AT.edge + room), y) end
    end
end

function Page.Guild(f, n, route)
    paper(f.motd, route)
    local card, room = n.Card.frame, f.current == "roster" and n.Window.side.roster and n.Window.SIDE or 0
    K.KeepSpot(f.motd, route)
    K.HookOnce(n.Window, "Alert", function()
        if K.Marked(f.motd, "spot") and not K.Quiet() then hang(f) end
    end)
    local from = asides[f]
    if from == nil or not f:IsVisible() then
        asides[f] = room
    elseif asideTo[f] ~= room then
        slides[f] = {}
        Passage.Light(slides[f], true, function(_, k)
            asides[f] = from + (room - from) * k
            hang(f)
        end)
    end
    asideTo[f] = room
    hang(f)
    if card and not InCombatLockdown() then
        K.KeepSpot(card, route)
        card:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -Page.AT.top)
    end
end

-- == A friend's card ==

-- Card d (Social/Detail.lua) on route, as Daylight UI has just filled it: its titled lines in a box, name and value side by side. A line too
-- long for that stands under the box as Daylight UI writes it. again: fills it once more, for Daylight UI's own places.
function Page.Card(d, route, again)
    local f, D = d.frame, getmetatable(d).__index
    if not Page.Drawn(f) then return end
    Sheet.Face(f.title, route, Style.TYPE.title.size + 3)
    K.Mark(f, "lines", route, function()
        for _, r in ipairs(d.rows) do r.value:SetJustifyH("LEFT") end
        if d:IsOpen() then again() end
    end)
    local top = plain(select(5, f.rule:GetPoint(1)))
    local wide = plain(d.w)
    if not (top and wide) then return end
    K.Hide(f.rule, route)
    local y = -top + 2
    local short, tall = {}, {}
    for _, r in ipairs(d.rows) do
        K.Hide(r.rule, route)
        r.value:SetJustifyH("LEFT")
        if r.value:IsShown() then
            if not r.label:IsShown() then
                r.value:ClearAllPoints()
                r.value:SetPoint("TOPLEFT", f, "TOPLEFT", D.PAD, -y)
                y = y + (plain(r.value:GetStringHeight()) or D.LINE_H) + 6
            elseif long(r.label) + long(r.value) + 4 * AT.pad + 12 <= wide - 2 * AT.pad then
                short[#short + 1] = r
            else
                tall[#tall + 1] = r
            end
        end
    end
    y = y + 4
    ownBox(f, route, "About", y, AT.head + #short * AT.row + 4, #short > 0)
    if #short > 0 then y = y + AT.head end
    for _, r in ipairs(short) do
        r.label:ClearAllPoints()
        r.label:SetPoint("TOPLEFT", f, "TOPLEFT", 2 * AT.pad, -y - 5)
        r.value:ClearAllPoints()
        r.value:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2 * AT.pad, -y - 5)
        r.value:SetJustifyH("RIGHT")
        y = y + AT.row
    end
    y = y + 14
    for _, r in ipairs(tall) do
        r.label:ClearAllPoints()
        r.label:SetPoint("TOPLEFT", f, "TOPLEFT", D.PAD, -y)
        y = y + (plain(r.label:GetStringHeight()) or D.LINE_H) + 4
        r.value:ClearAllPoints()
        r.value:SetPoint("TOPLEFT", f, "TOPLEFT", D.PAD, -y)
        y = y + (plain(r.value:GetStringHeight()) or D.LINE_H) + 10
    end
end

-- == Rows ==

local tags = setmetatable({}, WEAK)                 -- row -> the plate of its "You"

-- Row b's own marks on route: a member's tag, a friend's class symbol, and the square dot of both.
function Page.Marks(b, route)
    if type(b.dot) == "table" and not K.Marked(b.dot, "square") then
        local was = b.dot:GetTexture()
        K.Mark(b.dot, "square", route, function(t) t:SetTexture(was) end)
        b.dot:SetTexture(ns.Media.WHITE)
    elseif type(b.dot) == "table" then
        K.Mark(b.dot, "square", route)
    end
    if type(b.you) == "table" then
        local on, o = b.you:IsShown(), tags[b]
        if on and not o then
            o = Render.Cell(b, "ARTWORK", 0)
            o.box:SetPoint("CENTER", b.you, "CENTER", 0, 0)
            tags[b] = o
        end
        if on then
            local unit, W, H = px(b, 1), long(b.you) + 12, 15
            o.box:SetSize(W, H)
            K.Mark(b.you, "tag", route, function()
                Render.CellAway(o)
                ink(b.you, nil)
            end)
            Render.CellPaint(o, W / unit, H / unit, 4 / unit, "plate", { color = C.gold, alpha = 1 }, { color = C.ink, alpha = 1, size = 2 })
            ink(b.you, C.ink, 1)
        elseif o then
            K.GiveBack(b.you, "tag")
        end
    end
    local s = b.spec
    if type(s) ~= "table" or s.kind ~= "friend" then return end
    local who = type(s.friend) == "table" and s.friend or {}
    local t = symbolOn(b, route, who.class, AT.class)
    if t then
        t:ClearAllPoints()
        t:SetPoint("LEFT", b, "LEFT", 6, 0)
        t:SetDesaturated(who.status == "off")
        t:SetAlpha(who.status == "off" and 0.5 or 1)
    end
    for i = 1, b.name:GetNumPoints() do
        local p, to, on, x, y = b.name:GetPoint(i)
        if p:find("LEFT") and to == b and plain(x) and x < AT.room then
            K.KeepSpot(b.name, route)
            b.name:SetPoint(p, to, on, x + AT.room, y)
        end
    end
end

-- == A recipe ==

local plates = setmetatable({}, WEAK)               -- link -> its plate

local function plate(b, route)
    local o = plates[b]
    if not o then
        o = Render.Cell(b, "BACKGROUND", 0)
        plates[b] = o
        o.box:SetPoint("TOPLEFT", b.text, "TOPLEFT", -AT.button, 5)
        o.box:SetPoint("BOTTOMRIGHT", b.text, "BOTTOMRIGHT", AT.button, -5)
    end
    Sheet.Face(b.text, route, HEAD.words)
    local W, H, unit = long(b.text) + 2 * AT.button, (plain(b.text:GetStringHeight()) or 14) + 10, px(b, 1)
    K.Mark(b, "plate", route, function() Render.CellAway(o) end)
    local v = K.values.button
    Render.CellPaint(o, W / unit, H / unit, H / unit * C.button.lean, "plate", { color = v.color, alpha = K.Shown(v) },
        { color = C.ink, alpha = 1, size = C.button.line })
end

-- The recipe's two actions (Craft/Recipe.lua PaintActs), each on a plate.
local function acts(n, route)
    local b = n.Recipe.acts
    if type(b) ~= "table" or not b:IsShown() then return end
    K.HookOnce(n.Recipe, "PaintActs", function()
        if K.Quiet() or not K.Running(route) then return end
        if not K.Checked() then return K.Queue() end
        K.Again(acts, n, route)
    end)
    for _, link in ipairs({ b.fav, b.track }) do plate(link, route) end
    put(b.fav, route, { "LEFT", b, "LEFT", AT.button, -4 })
    if b.fav:IsShown() then
        put(b.track, route, { "LEFT", b.fav, "RIGHT", 2 * AT.button + 8, 0 })
    else
        put(b.track, route, { "LEFT", b, "LEFT", AT.button, -4 })
    end
end

-- A line's name and the words under it, spread over the line: they are larger here than Daylight UI's block has room for.
local blocks = setmetatable({}, WEAK)                -- a line's block -> { Daylight UI's height, the one here }

local function spread(p, route, less)
    local b, spec, high = p.block, p.lineSpec, plain(p:GetHeight())
    if type(b) ~= "table" or not high or (spec.sub or "") == "" then return end
    local was, to = b:GetHeight(), high - (less or AT.spread)
    if was ~= to then blocks[b] = { was, to } end
    K.Mark(b, "high", route, function()
        if b:GetHeight() == blocks[b][2] then b:SetHeight(blocks[b][1]) end
    end)
    b:SetHeight(to)
end

-- The recipe's name in the title font, the other lines' names and each count at its end.
local function recipeWords(pane, route)
    local roles = {}
    for _, p in ipairs(pane.stack.pieces) do
        if type(p.lineSpec) == "table" then
            local head = p == pane.head
            roles[p.name], roles[p.value] = head and "title" or "name", "amount"
            spread(p, route, head and AT.big)
        end
    end
    for _, tile in ipairs(pane.tiles or {}) do roles[tile.name], roles[tile.sub] = "name", "value" end
    Text.Roles(roles)
end

-- The recipe list's names, and how many of each can be made.
function Page.Recipes(pieces, route)
    for _, p in ipairs(pieces) do
        if type(p.lineSpec) == "table" then
            Text.Role(p.name, "name")
            Text.Role(p.value, "amount")
            spread(p, route)
        end
    end
end

function Page.Recipe(n, route)
    recipeWords(n.Recipe.pane, route)
    boxed(n.Recipe.pane.stack, route)
    acts(n, route)
end

-- == A run's bar ==

local runs = setmetatable({}, WEAK)                 -- progress row -> its placard

local function drawRun(row)
    local o = runs[row]
    local W, unit = o and o.on and plain(o.card.box:GetWidth()), px(row, 1)
    if not (W and W > 0) then return end
    local lo, hi = row.bar:GetMinMaxValues()
    local at = plain(row.bar:GetValue())
    lo, hi = plain(lo), plain(hi)
    local share = at and lo and hi and hi > lo and (at - lo) / (hi - lo) or 0
    Render.PlacardPaint(o.card, W / unit, AT.bar / unit, AT.bar / unit * 0.25, AT.bar / unit * 0.25, { color = C.ink, alpha = 1 },
        Style.WINDOW_PAPER, { share = share, color = K.values.tab.color, alpha = 1 })
end

-- The progress row of a run (Craft/Make.lua): Daylight UI's thin bar goes under a bar as high as the buttons, which holds its words.
function Page.Making(row, route)
    local o = runs[row]
    if not o then
        o = { card = Render.Placard(row, "BACKGROUND", 0) }
        o.card.box:SetPoint("LEFT", row, "LEFT", 4, 0)
        o.card.box:SetPoint("RIGHT", row.stop, "LEFT", -14, 0)
        o.card.box:SetHeight(AT.bar)
        runs[row] = o
        K.HookOnce(row.bar, "SetValue", function() drawRun(row) end)
        row:HookScript("OnSizeChanged", drawRun)
    end
    o.on = true
    K.Mark(row, "run", route, function()
        o.on = false
        Render.PlacardAway(o.card)
        row.bar:SetAlpha(1)
        ink(row.text, nil)
    end)
    row.bar:SetAlpha(0)
    Sheet.Face(row.text, route, HEAD.words)
    Sheet.Face(row.time, route, HEAD.words)
    put(row.text, route, { "LEFT", row, "LEFT", 18, 0 })
    put(row.time, route, { "RIGHT", row.stop, "LEFT", -28, 0 })
    drawRun(row)
end
