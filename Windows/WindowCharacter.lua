-- The Character window's sheet (Study 071): what stands behind its pages and round its words. Windows.lua hears Daylight UI's hooks and calls
-- in here; every piece goes back through its ledger (Windows.Kit), on the hook's own route.
--
-- - Page: the strip behind the footer, the side pane and the dots beside the character, on the window itself, so they stay where two pages
--   both have them and fade where only one does.
-- - Tab: the picked tab's leaning plate. Daylight UI eases a pick (the tab's lit), and the plate comes and goes with it.
-- - Stats: a box round each stat group. Its foot glides as a group folds.
-- - Week: retail's nine Great Vault marks as small leaning plates, no wider than their label leaves room for.
-- - Level: the level line, on the plate beside the title's tag (WindowLine.lua).
-- - Empty: the dark well over an empty gear slot's picture.
--
-- Daylight UI keeps every word, number, icon, place and click.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Passage = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Passage
local DW, Char, K = Daylight.Windows, Daylight.Windows.Character, ns.Windows.Kit
local readable, Text = Geometry.Readable, ns.WindowText
local HEAD, REF = Style.WINDOW_HEAD, 1 / ns.Player.REF      -- REF: a reference px in units

local Sheet = {}
K.Sheet = Sheet

local WEAK = { __mode = "k" }

-- The sheet's sizes in Daylight UI's units. tab: the plate's height and how far it reaches past the word's box. box: what a stat box's title
-- stands in from its side and the room its top gives up to the box above. row: how much further in a stat's words stand than Daylight UI
-- has them. stage: the dots' square. stats: how much higher the boxes start than Daylight UI has them. name: a gear name's length beside a
-- column, in reference px. mark: a Great Vault mark's height and least height, the gaps between two marks and between two rows' marks as shares
-- of its height, and the room after the label. lean: the most px a picked row's plate leans, less than its words stand in. icon: the px of
-- the ink round a row's icon and along a bar's end.
local AT = { tab = { high = 24, out = 14 }, box = { pad = 10, top = 4, foot = 1 }, row = 5, stage = 158, stats = 12, name = 222,
    lean = 5, icon = 2,
    mark = { high = 14, least = 8, gap = 0.2, group = 0.45, clear = 12 } }
Sheet.AT = AT

local function px(f, n) return Geometry.Px(f, n) end

-- A number the client tells, or nil.
local function plain(n) return readable(n) and n or nil end

-- PinnoUI's own piece t in layer v, or away.
local function paint(t, v, route)
    K.own[t] = route
    K.OwnPaint(t, v)
end

-- == Words in the title font ==

local faced = setmetatable({}, WEAK)                -- Daylight UI's text -> its size in reference px while it has the title font

local function plainFace(fs, size)
    faced[fs] = size
    K.Quietly(DW.PlainFace, fs, size ~= nil, size and ns.Media.FontFile(Style.TYPE.title.font) or nil, size)
end

-- fs in the title font, size reference px high, with no outline, on a route's time.
local function titleFace(fs, route, size)
    K.Mark(fs, "face", route, function(t) plainFace(t, nil) end)
    if faced[fs] ~= size then plainFace(fs, size) end
end

ns.me.On("StyleChanged", function()
    for fs, size in pairs(faced) do plainFace(fs, size) end
end)

Sheet.Face = titleFace

-- Text fs's color goes back with a route.
local function noteInk(fs, route)
    if K.Marked(fs, "ink") then return K.Mark(fs, "ink", route) end
    local r, g, b, a = fs:GetTextColor()
    if not (plain(r) and plain(g) and plain(b) and plain(a)) then return end
    K.Mark(fs, "ink", route, function() Render.TextColor(fs, { r, g, b }, a) end)
end

local function inkOf(fs, route, v)
    noteInk(fs, route)
    Render.TextColor(fs, v.color, v.alpha)
end

Sheet.Ink = inkOf

-- Text fs's words with no color codes in them.
local function bare(fs)
    local s = fs:GetText()
    if ns.Windows.Secret(s) or type(s) ~= "string" then return end
    local out = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if out ~= s then K.Quietly(fs.SetText, fs, out) end
end

-- == Behind the pages ==

local sheets = setmetatable({}, WEAK)               -- window -> its pieces

function Sheet.Of(f) return sheets[f] end

-- Piece t in layer v while its page has it, faded both ways.
local function stand(t, v, has)
    K.own[t] = "page"
    local a = K.Shown(v)
    if has and a > 0 then Render.Paint(t, v.color, a) end
    Passage.Frame(t, has and a > 0)
end

local function sheetOf(f)
    local o = sheets[f]
    if o then return o end
    local at = Render.GROUND.tint
    o = { side = Render.Solid(f, "BACKGROUND", at), foot = Render.Solid(f, "BACKGROUND", at), stage = Render.Solid(f, "BACKGROUND", at),
        sideLine = Render.Solid(f, "BACKGROUND", at + 1), footLine = Render.Solid(f, "BACKGROUND", at + 1) }
    o.stage:SetTexture(ns.Media.COMIC.corner)
    for _, t in pairs(o) do t:Hide() end
    sheets[f] = o
    return o
end

-- How far piece r's top left corner is from its page's, in units.
local function corner(r)
    if type(r) ~= "table" or not r.GetPoint then return nil end
    local p, _, _, x, y = r:GetPoint(1)
    if p ~= "TOPLEFT" or not (plain(x) and plain(y)) then return nil end
    return x, y
end

local function lay(t, a, x1, y1, b, corner2, x2, y2)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", a, "TOPLEFT", x1, y1)
    t:SetPoint("BOTTOMRIGHT", b, corner2, x2, y2)
end

-- The open page of window f. A page of another addon's has none of it.
function Sheet.Page(f)
    if type(f) ~= "table" or type(f.pages) ~= "table" then return end
    for _, b in ipairs(type(f.tabs) == "table" and f.tabs or {}) do Sheet.Watch(b) end
    local p, v, o = K.OwnPage(f.current) and f.pages[f.current] or nil, K.values, sheetOf(f)
    local inside, line = K.Inside(f), px(f, v.stroke.size)

    local _, footY = corner(p and p.foot)
    if footY then
        lay(o.foot, p, inside, footY, f, "BOTTOMRIGHT", -inside, inside)
        lay(o.footLine, p, inside, footY + line, o.foot, "TOPRIGHT", 0, 0)
    end
    stand(o.foot, v.strip, footY ~= nil)
    stand(o.footLine, v.stroke, footY ~= nil)

    local sideX = corner(p and (p.pane or p.stats))
    if sideX then
        if footY then lay(o.side, p, sideX, 0, o.footLine, "TOPRIGHT", 0, 0) else lay(o.side, p, sideX, 0, f, "BOTTOMRIGHT", -inside, inside) end
        o.sideLine:ClearAllPoints()
        o.sideLine:SetPoint("TOPRIGHT", o.side, "TOPLEFT", 0, 0)
        o.sideLine:SetPoint("BOTTOMRIGHT", o.side, "BOTTOMLEFT", 0, 0)
        o.sideLine:SetWidth(math.max(line, px(f, 0.01)))
        o.stage:ClearAllPoints()
        o.stage:SetPoint("BOTTOMRIGHT", o.sideLine, "BOTTOMLEFT", 0, 0)
        o.stage:SetSize(AT.stage, AT.stage)
    end
    stand(o.side, v.side, sideX ~= nil)
    stand(o.sideLine, v.stroke, sideX ~= nil)
    stand(o.stage, v.stage, sideX ~= nil and type(p.model) == "table")
    local scroll = type(p and p.stats) == "table" and p.stats.scroll
    if scroll and not K.Marked(scroll, "spot") then
        local at, to, on, x, y = scroll:GetPoint(1)
        K.KeepSpot(scroll, "page")
        scroll:SetPoint(at, to, on, x, y + AT.stats)
    end
    if type(p and p.foot) ~= "table" then return end
    if type(p.foot.sets) == "table" then Sheet.Foot(p.foot) elseif p.foot.loyaltyText then Sheet.PetFoot(p) end
end

-- The footer's words. A count that rolls writes its color codes at each step.
local function footText(fs, s)
    if not K.Running("page") or ns.Windows.Secret(s) or type(s) ~= "string" then return end
    local out = Style.QualityCodes(s)
    if out ~= s then K.Quietly(fs.SetText, fs, out) end
end

function Sheet.Foot(foot)
    for _, fs in ipairs({ foot.level, foot.dura, foot.ammo }) do
        Text.Role(fs, "foot")
        inkOf(fs, "page", { color = Style.TRACKER.quiet, alpha = 1 })
    end
    K.HookOnce(foot.level, "SetText", footText)
    footText(foot.level, foot.level:GetText())
    titleFace(foot.sets.text, "page", HEAD.words)
end

-- The Pet page's footer: its mood, loyalty, diet and experience, laid again at their new widths.
function Sheet.PetFoot(p)
    local roles = {}
    for _, key in ipairs({ "moodText", "loyaltyText", "dietText", "xpText" }) do
        if type(p.foot[key]) == "table" then roles[p.foot[key]] = "foot" end
    end
    if Text.Roles(roles) then K.Quietly(Char.FillPetFoot, p) end
end

-- == Tabs ==

local plates = setmetatable({}, WEAK)               -- tab -> its plate (Render.Cell)

function Sheet.Plate(b) return plates[b] end

-- Tab b's word and line as Daylight UI paints them. Its hooks here do not hear it, or giving a tab back would ask for itself again.
local function ownPaint(b) if type(b.Paint) == "function" then K.Quietly(b.Paint, b.over) end end

function Sheet.TabAway(b)
    Render.CellAway(plates[b])
    K.GiveBack(b.text, "ink")
    K.GiveBack(b.text, "face")
    K.GiveBack(b.line, "shown")
end

-- Tab b as far as Daylight UI's pick has come. Its line is hidden under the plate, which has its own edge. route: the tab's (nil: this
-- window's); out: how far its plate reaches past it.
function Sheet.Tab(b, route, out)
    route, out = route or "tab", out or AT.tab.out
    local v, C = K.values.tab, Style.COMIC
    if type(b.line) ~= "table" or type(b.text) ~= "table" then return end
    local a = K.Shown(v)
    if a <= 0 then return Sheet.TabAway(b) end
    K.Hide(b.line, route)
    local lit = plain(b.lit) or b.picked and 1 or 0
    local o = plates[b]
    if lit >= 0.5 then titleFace(b.text, route, HEAD.words) else K.GiveBack(b.text, "face") end
    if lit <= 0 then
        Render.CellAway(o)
        return K.Forget(b.text, "ink")              -- Daylight UI has just painted the word
    end
    if not o then
        o = Render.Cell(b, "BACKGROUND", 0)
        o.box:Hide()                                -- it only holds the place
        plates[b] = o

        -- The ledger hides one piece: a ground, which takes the plate's fill and ink with it.

        o.ground = K.Ground(b, function() Render.CellAway(o) end)
    end
    K.own[o.ground] = route
    local unit, w = px(b, 1), plain(b:GetWidth())
    if not w then return end
    local W, H = (w + 2 * out) / unit, AT.tab.high / unit
    o.box:ClearAllPoints()
    o.box:SetPoint("CENTER", b, "CENTER", 0, 0)
    o.box:SetSize(W * unit, H * unit)
    o.ground:Show()
    Render.CellPaint(o, W, H, H * C.button.lean, "plate", { color = v.color, alpha = a * lit },
        { color = C.ink, alpha = lit, size = C.button.line })
    local word = Style.Letters(v.color)
    K.Mark(b.text, "ink", route, function() ownPaint(b) end)
    Render.TextColor(b.text, Style.Toward(Style.PANEL.dim, word, lit), 1)
end

-- Follows tab b through its own Paint, which Daylight UI calls at each step of a pick and as the pointer comes and goes.
function Sheet.Watch(b)
    if type(b) ~= "table" or not K.OwnPage(b.id) or type(b.Paint) ~= "function" then return end
    K.HookOnce(b, "Paint", function()
        if K.Quiet() or not K.Running("tab") then return end
        if not K.Checked() then return K.Queue() end
        if DW.Claimed("tabs") == false then K.Again(Sheet.Tab, b) end
    end)
end

-- == The header ==

-- The header's height, and every window text's font, with the windows on or off.
function Sheet.Sync()
    Text.Sync()
    local on = K.On() and K.Wanted("character") and K.Checked()
    if not Char.Header(on and HEAD.page * REF or nil, HEAD.foot * REF, HEAD.mid * REF) then K.Owe() end
end

-- Window f's title while it stands on its tag, or nil.
local function tagOf(f)
    local b = type(f) == "table" and K.bodies[f]
    return b and b.title and b.title.on and b.title or nil
end

local ends = setmetatable({}, WEAK)                 -- window -> where its level line's plate ends, from the window's left

-- The level line on the plate beside the tag of body b's title. With no tag it is Daylight UI's own second line.
function Sheet.Level(b)
    local t = b.title
    local f = t and t.f
    if f and K.idOf[f] ~= "character" and Style.WINDOW.drawn[K.idOf[f]] then return K.Page.Head(b) end
    local sub = f and f.sub
    if type(sub) ~= "table" or K.idOf[f] ~= "character" then return end
    if not t.on then
        K.Beside.Away(f)
        return K.GiveBack(f.tabs[1], "place")
    end
    if not t.wide then return end
    ends[f] = K.Beside.Words(f, t, math.huge)
    if K.Running("tabs") then Sheet.Tabs(f) end
end

-- The tabs in a row from beside the level line, or as far left as the buttons at the right leave them. With no room for that they stay where
-- Daylight UI has them.
function Sheet.Tabs(f)
    local t = tagOf(f)
    if not t or type(f.tabs) ~= "table" or not f.tabs[1] then return end
    local shown, total = {}, 0
    for _, b in ipairs(f.tabs) do
        if b.id and Text.Role(b.text, "tab") then b.FitWidth(4) end
        if b:IsShown() then
            shown[#shown + 1] = b
            total = total + b:GetWidth() + (#shown > 1 and HEAD.gap * REF or 0)
        end
    end
    local after, W = ends[f], plain(f:GetWidth())
    if not (after and W and shown[1]) then return end
    local right = W + select(4, f.close:GetPoint(1)) - f.close:GetWidth() - (f.headerRoom or 0) - HEAD.gap * REF
    local x = math.min(math.max(HEAD.tabs * REF, after + HEAD.clear * REF), right - total)
    if x < after + AT.tab.out then return K.GiveBack(f.tabs[1], "place") end
    K.Mark(f.tabs[1], "place", "tabs", Char.FillHeader)
    for i, b in ipairs(shown) do
        b:ClearAllPoints()
        if i == 1 then b:SetPoint("LEFT", f, "TOPLEFT", x, -HEAD.mid * REF) else b:SetPoint("LEFT", shown[i - 1], "RIGHT", HEAD.gap * REF, 0) end
    end
end

-- The header as Daylight UI has just written it.
function Sheet.Header(f)
    local t = tagOf(f)
    if t then Sheet.Level(t.b) end
end

-- == Stat boxes ==

local boxes = setmetatable({}, WEAK)                -- a stat group's head -> its box

function Sheet.Box(head) return boxes[head] end

local function hang(fs, head, side, x)
    K.KeepSpot(fs, "stats")
    fs:ClearAllPoints()
    fs:SetPoint(side, head, side, x, -AT.box.top / 2)
end

-- A stat's word fs further in from its row's side. Daylight UI places it again each time it fills the page.
local rowAt = setmetatable({}, WEAK)                -- text -> its place across as laid here
local function indent(fs, by)
    local p, to, at, x, y = fs:GetPoint(1)
    if not (p and plain(x) and plain(y)) or rowAt[fs] == x then return end
    K.KeepSpot(fs, "stats")
    rowAt[fs] = x + by
    fs:ClearAllPoints()
    fs:SetPoint(p, to, at, x + by, y)
end

local function boxOf(content, head)
    local o = boxes[head]
    if o then return o end
    local function piece(sub) return Render.Solid(content, "BACKGROUND", sub) end
    o = { edge = piece(-8), fill = piece(-7), title = piece(-6), line = piece(-5), stripes = {}, step = {} }
    boxes[head] = o
    return o
end

-- A box high units tall from its top.
local function tall(o, high)
    o.high = high
    o.edge:SetHeight(high)
end

-- The box's own height reached by the client's next frames when a fold moved it, else at once.
local function reach(o, high, folded)
    local from = o.high
    if o.to == high then return end
    o.to = high
    Passage.Forget(o.step)
    if not (from and folded) then return tall(o, high) end
    o.step = {}
    Passage.Light(o.step, true, function(_, k) tall(o, from + (high - from) * k) end)
end

-- The rows of group g that are open: how many, and where the last one ends under the head's top.
local function rowsOf(g)
    local n, foot = 0, nil
    for _, r in ipairs(g.rows) do
        local high = plain(r:GetHeight())
        if r:IsShown() and not r.closing and plain(r.y) and high then
            n = n + 1
            foot = math.max(foot or 0, r.y + high)
        end
    end
    return n, foot and foot - g.y or nil
end

local function group(content, name, g)
    local head, v, rule = g.head, K.values, px(content, K.values.boxEdge.size)
    local high = plain(head:GetHeight())
    if not (high and plain(g.y)) then return end
    local o = boxOf(content, head)
    local n, foot = rowsOf(g)
    K.Hide(head.line, "stats")

    -- The edge is a ground the fill lies in, so nothing is drawn twice where two sides meet.

    o.edge:ClearAllPoints()
    o.edge:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -AT.box.top)
    o.edge:SetPoint("TOPRIGHT", head, "TOPRIGHT", 0, -AT.box.top)
    lay(o.fill, o.edge, rule, -rule, o.edge, "BOTTOMRIGHT", -rule, rule)
    lay(o.title, o.edge, rule, -rule, head, "BOTTOMRIGHT", -rule, 0)
    o.line:ClearAllPoints()
    o.line:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, 0)
    o.line:SetPoint("TOPRIGHT", o.title, "BOTTOMRIGHT", 0, 0)
    o.line:SetHeight(rule)
    reach(o, (foot and foot + AT.box.foot or high) - AT.box.top + rule, o.n ~= nil and o.n ~= n)
    o.n = n
    paint(o.edge, v.boxEdge, "stats")
    paint(o.fill, v.strip, "stats")
    paint(o.title, v.stripHead, "stats")
    paint(o.line, v.boxEdge, "stats")

    local word = Char.StatLabel(name)
    if word then head.text:SetText(word) end
    titleFace(head.text, "stats", Style.TYPE.title.size)
    noteInk(head.text, "stats")
    Render.TextColor(head.text, Style.Mix(v.tab.color, Style.COMIC.white, 0.35), 1)
    inkOf(head.state, "stats", v.controlText)
    hang(head.text, head, "LEFT", AT.box.pad)
    hang(head.state, head, "RIGHT", -AT.box.pad)

    for i, r in ipairs(g.rows) do
        K.Stripe(r.stripe, "stats")
        indent(r.label, AT.row)
        indent(r.value, -AT.row)
        local striped, t = i % 2 == 0, o.stripes[i]
        if striped and not t then
            t = Render.Solid(r, "BACKGROUND", 1)
            t:SetPoint("TOPLEFT", r, "TOPLEFT", rule, 0)
            t:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -rule, 0)
            o.stripes[i] = t
        end
        if striped then paint(t, v.side, "stats") end
        local row = r.row
        inkOf(r.label, "stats", v.controlText)
        if row and row.buff == "up" and not row.stale then
            inkOf(r.value, "stats", { color = Style.RAISED, alpha = 1 })
        elseif row and not (row.stale or row.buff == "down") then
            inkOf(r.value, "stats", v.controlText)
        else
            K.Forget(r.value, "ink")                -- Daylight UI's own color says something
        end
    end
end

-- == The list pages' words (Reputation, Currency and the others on Character/List.lua) ==

local edges = setmetatable({}, WEAK)                -- a row's icon -> its ink edge

local function iconEdge(r, on)
    local o = edges[r.icon]
    if not on then return o and Render.OutlineAway(o) end
    if not o then
        o = Render.Outline(r, "ARTWORK", 1)
        edges[r.icon] = o
    end
    K.Mark(r.icon, "edge", "draw", function() Render.OutlineAway(o) end)
    Render.OutlinePaint(o, r.icon, Style.COMIC.ink, 1, AT.icon)
end

-- The leaning end of list bar b's fill in color c at alpha a, with its dots.
function Sheet.BarEnd(b, c, a)
    local E, high = Style.COMIC.barEnd, plain(b:GetHeight())
    if not high then return end
    K.Mark(b, "end", "bar", function() Render.BarEnd(b, nil) end)
    Render.BarEnd(b, high / px(b, 1), c, a, E.lean, E.dots, { color = Style.COMIC.ink, alpha = 1, size = AT.icon })
end

-- The rows of list L: a heading in the title font in its own letters, a name in the names' face, and what stands at a row's end in the title font.
-- The picked row stands on the leaning plate, and an icon has an ink edge.
function Sheet.Rows(L)
    for _, r in ipairs(L.rows) do
        local item = r.item
        if type(item) == "table" then
            local picked = item.kind ~= "head" and item.key ~= nil and item.key == L.selectedKey
            K.Page.Pick(r, r.pick, r.mark, "draw", picked, item.key, AT.lean)
            iconEdge(r, item.icon ~= nil)
            Text.Role(r.text, "name")
            Text.Role(r.right, "amount")
            if item.kind == "head" and type(item.text) == "string" then
                local fs = r.head
                K.Page.Words(fs, "draw", (item.folded and "+  " or "-  ") .. item.text)
                Sheet.Face(fs, "draw", Style.TYPE.title.size)
                K.Mark(fs, "ink", "draw", function() K.Page.Ink(fs, nil) end)
                K.Page.Ink(fs, Style.Mix(K.values.tab.color, Style.COMIC.white, 0.35), 1)
            end
        end
    end
end

-- The pane beside a list: what it is about, its standing or amount, and the words under its bar.
function Sheet.Pane(P)
    if type(P.title) ~= "table" or type(P.sub) ~= "table" or type(P.toggles) ~= "table" then return end
    Text.Roles({ [P.title] = "subject", [P.sub] = "standing", [P.barText] = "line" })
end

-- == The Great Vault's marks ==
--
-- Retail's stats column (Character/StatColumn.lua) hangs nine marks over the end of the vault's row, three for each kind of content, and its
-- label runs on under them.

local trays = setmetatable({}, WEAK)                -- the vault's row -> its marks here

function Sheet.Marks(row) return trays[row] end

local function trayOf(row)
    local o = trays[row]
    if o then return o end
    local f = CreateFrame("Frame", nil, row)
    f:SetAllPoints(row)
    f:EnableMouse(false)
    f:Hide()
    o = { frame = f }
    for i = 1, #row.pips do o[i] = { cell = Render.Cell(f, "ARTWORK", 0) } end
    trays[row] = o
    return o
end

-- The marks' height in units with room units for all nine: a mark is as wide as it is high, plus its lean.
local function markHigh(room, lean)
    local M = AT.mark
    return math.max(M.least, math.min(M.high, room / (9 + lean + 6 * M.gap + 2 * M.group)))
end

function Sheet.Week(p)
    local row = type(p.stats) == "table" and type(p.stats.week) == "table" and p.stats.week.vault
    if type(row) ~= "table" or type(row.pips) ~= "table" or #row.pips ~= 9 or type(row.data) ~= "table" then return end
    local wide, M, C, v = plain(row:GetWidth()), AT.mark, Style.COMIC, K.values
    if not (wide and wide > 0) then return end
    local on = row.data.waiting ~= true and type(row.data.rows) == "table"
    for _, pip in ipairs(row.pips) do K.Hide(pip, "week") end
    local o, lean, unit = trayOf(row), C.button.lean, px(row, 1)
    K.Mark(row, "marks", "week", function() Passage.Frame(o.frame, false) end)
    Passage.Frame(o.frame, on)
    if not on then return K.GiveBack(row.label, "spot") end

    local high = markHigh(wide - (plain(row.label:GetUnboundedStringWidth()) or 0) - M.clear, lean)
    local across = high * (1 + lean)
    local x = wide
    for i = 9, 1, -1 do
        local m = o[i]
        x = x - across
        m.cell.box:ClearAllPoints()
        m.cell.box:SetPoint("LEFT", row, "LEFT", x, 0)
        m.cell.box:SetSize(across, high)
        if i > 1 then x = x + high * (lean - (i % 3 == 1 and M.group or M.gap)) end
        local line = row.data.rows[math.ceil(i / 3)]
        local done = type(line) == "table" and plain(line.done) or 0
        local function draw(m, share)
            Render.CellPaint(m.cell, across / unit, high / unit, high / unit * lean, "plate",
                { color = Style.Toward(v.button.color, v.tab.color, share), alpha = 1 }, { color = C.ink, alpha = 1, size = 2 })
        end
        local lit = (i - 1) % 3 < done
        draw(m, Passage.Lit(m))
        Passage.Light(m, lit, draw)
    end

    -- A label in a longer language ends before the first mark.

    K.KeepSpot(row.label, "week")
    row.label:ClearAllPoints()
    row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.label:SetPoint("RIGHT", row, "LEFT", x - M.clear / 2, 0)
end

-- == Empty gear slots ==

local wells = setmetatable({}, WEAK)                -- gear slot -> the well over its picture

function Sheet.Well(h) return wells[h] end

function Sheet.Empty(h, empty)
    local t, v = wells[h], K.values.emptySlot
    if not t then
        if not empty then return end
        t = Render.Solid(h.icon, "ARTWORK", 2)
        t:SetAllPoints(h.icon)
        t:Hide()
        wells[h] = t
        K.own[t] = "slot"
    end
    local a = K.Shown(v)
    if empty and a > 0 then Render.Paint(t, v.color, a) end
    Passage.Frame(t, empty and a > 0)
end

-- == A gear slot's words ==

-- What Daylight UI had, so the words go back with none of its own calls: a gear name's width, a slot's anchors under a one-line name, and
-- each text's color and words.
local ownWide, ownPoints, ownInk, ownText = setmetatable({}, WEAK), setmetatable({}, WEAK), setmetatable({}, WEAK), setmetatable({}, WEAK)
local inkNow, textNow = setmetatable({}, WEAK), setmetatable({}, WEAK)      -- text -> the color and words given here

local function same(a, b) return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4] end

local function tint(fs, color, alpha)
    local r, g, b, a = fs:GetTextColor()
    if plain(r) and plain(g) and plain(b) and plain(a) and not same(inkNow[fs], { r, g, b, a }) then ownInk[fs] = { r, g, b, a } end
    Render.TextColor(fs, color, alpha)
    inkNow[fs] = { fs:GetTextColor() }
end

local function plainWords(fs)
    local s = fs:GetText()
    if ns.Windows.Secret(s) or s == textNow[fs] then return end
    bare(fs)
    ownText[fs], textNow[fs] = s, fs:GetText()
end

local function points(fs)
    local out = {}
    for i = 1, fs:GetNumPoints() do out[i] = { fs:GetPoint(i) } end
    return out
end

local function put(fs, list)
    fs:ClearAllPoints()
    for _, q in ipairs(list) do fs:SetPoint(q[1], q[2], q[3], q[4], q[5]) end
end

-- Slot h's name in one line, as long as the drawing has it beside a column's slot; a longer one ends in dots, and its tooltip has it whole.
local function oneLine(h)
    if h.wrap then
        h.name:SetWordWrap(false)
        h.name:SetMaxLines(1)
    end
    if Char.SideSlot(h) then
        local now, wide = plain(h.name:GetWidth()), AT.name * REF
        if now and math.abs(now - wide) > 0.01 then
            ownWide[h.name] = now
            h.name:SetWidth(wide)
        end
    end
    if h.three or h.lineless or h.lineWrap or not h.wrap then
        ownPoints[h] = nil                          -- Daylight UI has placed them again
        return
    end
    local right = h.side == "right"
    local p, edge, x = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT", right and -h.gap or h.gap
    if h.name:GetPoint(1) ~= "BOTTOM" .. p then ownPoints[h] = { name = points(h.name), line = points(h.line) } end
    put(h.name, { { "BOTTOM" .. p, h.icon, edge, x, 1 } })
    put(h.line, { { "TOP" .. p, h.icon, edge, x, -1 } })
end

-- Slot h's words as Daylight UI has them. At a version not checked it is not asked to paint them.
local function ownWords(h)
    local wide, at = ownWide[h.name], ownPoints[h]
    ownWide[h.name], ownPoints[h] = nil, nil
    if wide then h.name:SetWidth(wide) end
    if at then
        put(h.name, at.name)
        put(h.line, at.line)
    end
    h.name:SetWordWrap(h.wrap == true)
    h.name:SetMaxLines(h.wrap and 2 or 0)
    for _, fs in ipairs({ h.name, h.line, h.enchant }) do
        local ink, s = ownInk[fs], ownText[fs]
        if s ~= nil and fs:GetText() == textNow[fs] then fs:SetText(s) end
        if ink then Render.TextColor(fs, ink, ink[4]) end
        ownInk[fs], inkNow[fs], ownText[fs], textNow[fs] = nil, nil, nil, nil
    end
    return not K.Checked() or Char.PaintSlot(h)
end

-- Slot h's name in its item's quality, its lines in the control text's color, and what is missing in the quiet one. A warning keeps
-- Daylight UI's color, and so does a name under the pointer.
function Sheet.Words(h, e)
    local v = K.values
    if type(h.name) ~= "table" or type(e) ~= "table" then return end
    local fresh = Text.Role(h.name, "name")
    fresh = Text.Role(h.line, "line") or fresh
    fresh = Text.Role(h.enchant, "enchant") or fresh
    if fresh then K.Quietly(Char.FitSlot, h) end
    K.Mark(h.name, "words", "slot", function() return ownWords(h) end)
    if h.names then oneLine(h) end
    if e.empty then
        tint(h.name, v.quietText.color, v.quietText.alpha)
        return tint(h.line, v.quietText.color, v.quietText.alpha)
    end
    local own = Char.QualityColor(e.quality)
    if own and not h.over then tint(h.name, Style.QualityInk(own), 1) end
    if not (e.wear or h.leftOut) then
        plainWords(h.line)
        tint(h.line, v.controlText.color, v.controlText.alpha)
    end
    if e.enchant then tint(h.enchant, Style.COMIC.gold, 1) else tint(h.enchant, v.quietText.color, v.quietText.alpha) end
end

-- Page p's stat groups, as Daylight UI has just filled them.
function Sheet.Stats(p)
    local pane = p.stats
    if type(pane) ~= "table" or type(pane.groups) ~= "table" or type(pane.content) ~= "table" then return end
    if pane.column then return end                      -- retail's column has no groups to box
    local fresh = false
    for _, g in pairs(pane.groups) do
        for _, r in ipairs(g.rows) do
            fresh = Text.Role(r.label, "stat") or fresh
            fresh = Text.Role(r.value, "value") or fresh
        end
    end
    if fresh then K.Quietly(Char.FillStats, p) end      -- a row is as tall as its words
    for name, g in pairs(pane.groups) do group(pane.content, name, g) end
end
