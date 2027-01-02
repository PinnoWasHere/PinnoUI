-- Retail's group finder (Daylight UI's Lfg/Retail) as Study 078 draws it, behind the switch of everything else (windows.otherOn). Its header,
-- side panes, picked rows and words' font are the drawn windows' own (WindowPage.lua). WindowInsides.lua dresses what the shared builders
-- make, on every page. This file has what only this window has:
--
--   fhead   the list of pages: its headings in the title font over an ink rule, and its rows' words
--   fkeys   Mythic+: the rating, the week's affixes, the vault's bar, a picture card for each dungeon and the card beside them
--   ffind   Find a group: a row's wide picture, rating and state on a tag, and the open places on plates
--
-- Daylight UI keeps every word, number, picture's subject, place in a list, tooltip and click, and the game keeps its Great Vault button.

local _, ns = ...
if not ns.ready or not ns.Daylight.Retail() then return end

local Style, Render, Geometry, Passage = ns.Style, ns.Render, ns.Geometry, ns.Passage
local K, Text = ns.Windows.Kit, ns.WindowText
local Page, Sheet = K.Page, K.Sheet
local HEAD, C = Style.WINDOW_HEAD, Style.COMIC
local ink, dark = Page.Ink, Page.Dark

local WEAK = { __mode = "k" }

-- In Daylight UI's units but for line, edge and white, in px. pad: a heading from its list's side, and a tag's words from its ends. tile: a
-- dungeon's card, its level and time tags' heights, how far they reach past its picture, and the part of the game's picture it shows, whose
-- file is twice as wide as high (theirs, theirsTop: what Daylight UI cuts from an icon's sides and ends). cover: the height of the card's
-- picture. under: Daylight UI's room under the card's list. art: a group's picture. seat: the plate of an open place.
local AT = { pad = 14, line = 2, rating = 32,
    tag = { pad = 7, lean = 0.25 },
    tile = { edge = 3, white = 5, level = 24, time = 18, out = 5, top = 0.17, foot = 0.83, wide = 2, theirs = 0.06, theirsTop = 0.2 },
    cover = 150, title = 24, under = 12, bar = 14, affix = 0.12,
    art = { w = 62, h = 36 }, seat = 22, state = 20 }

local function px(f, n) return Geometry.Px(f, n) end
local function plain(n) return Geometry.Readable(n) and n or nil end
local function long(fs) return plain(fs:GetUnboundedStringWidth()) or 0 end

-- Whether a hook of route's own hears now.
local function live(route) return not K.Quiet() and K.Running(route) and K.Checked() end

local function put(r, route, ...)
    K.KeepSpot(r, route)
    r:ClearAllPoints()
    r:SetPoint(...)
end

-- == Pieces ==

local tags = setmetatable({}, WEAK)                 -- text -> its tag's cell

-- Text fs on a leaning tag high units tall in color, on host. The tag stands at the point the rest names, or round the text where it is.
local function tag(host, fs, route, size, high, color, ...)
    local o = tags[fs]
    if not o then
        o = Render.Cell(host, "ARTWORK", 4)
        tags[fs] = o
    end
    if size then Sheet.Face(fs, route, size) end
    local unit, W = px(host, 1), long(fs) + 2 * AT.tag.pad + high * AT.tag.lean
    o.box:SetSize(W, high)
    o.box:ClearAllPoints()
    if ... then
        o.box:SetPoint(...)
        put(fs, route, "CENTER", o.box, "CENTER", 0, 0)
    else
        o.box:SetPoint("CENTER", fs, "CENTER", 0, 0)
    end
    K.Mark(fs, "tag", route, function()
        Render.CellAway(o)
        ink(fs, nil)
    end)
    Render.CellPaint(o, W / unit, high / unit, high * AT.tag.lean / unit, "plate", { color = color, alpha = 1 }, { color = C.ink, alpha = 1, size = C.button.line })
    ink(fs, dark(color), 1)
    return W
end

local function untag(fs) K.GiveBack(fs, "tag") end

local lines = setmetatable({}, WEAK)                -- a heading of the list -> the rule under it

local function underline(h, route)
    local t = lines[h]
    if not t then
        t = Render.Solid(h, "ARTWORK")
        t:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", AT.pad, 1)
        t:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -AT.pad, 1)
        lines[h] = t
    end
    K.own[t] = route
    t:SetHeight(px(h, AT.line))
    K.OwnPaint(t, K.values.stroke)
end

-- Picture t shows part of its file: left, right, top, bottom. Daylight UI's own part comes back with its next fill.
local function crop(t, route, back, ...)
    K.Mark(t, "crop", route, back)
    K.Quietly(t.SetTexCoord, t, ...)
end

-- == The list of pages ==

-- Daylight UI writes a heading in capitals, and its own words are in what the list was filled from.
local function headings(r)
    local i = 0
    for _, e in ipairs(r.list) do
        if e.head then
            i = i + 1
            Page.Heading(r.heads[i].text, "fhead", e.head)
            underline(r.heads[i], "fhead")
        end
    end
end

local function rail(n)
    local r = n.rail
    K.Hide(r.shade, "fhead")
    headings(r)
    for _, name in ipairs({ "Set", "Paint" }) do
        K.HookOnce(r, name, function() if live("fhead") then K.Again(headings, r) end end)
    end
    for _, b in pairs(r.rows) do
        Text.Role(b.name, "name")
        Text.Role(b.value, "level")
    end
end

-- The shade of the card or filters beside the open page, whose ground PenUltimate UI draws.
local function beside(n)
    local f = n.frame
    local p = f.pages[f.current]
    for _, side in ipairs({ p and p.card or false, p and p.panel or false }) do
        if type(side) == "table" and type(side.shade) == "table" then K.Hide(side.shade, "fhead") end
    end
end

-- == Mythic+ ==

local tiles = setmetatable({}, WEAK)                -- a dungeon's button -> its pieces

local function piece(b, sub)
    local t = Render.Solid(b, "BACKGROUND", sub)
    t:Hide()
    return t
end

local function round(t, b, out)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", b, "TOPLEFT", -out, out)
    t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", out, -out)
end

local function drawTile(b, o, share)
    local v = K.values
    Render.Paint(o.white, C.white, share)
    o.white:SetShown(share > 0)
    Render.Paint(o.edge, C.ink, 1)
    Render.Paint(o.strip, Style.Toward(v.strip.color, v.tab.color, share), 1)
    ink(b.name, share > 0 and dark(v.tab.color) or nil, share)
end

local function tile(b, picked, route)
    local A, o, m = AT.tile, tiles[b], b.data
    if not o then
        o = { white = piece(b, 1), edge = piece(b, 2), strip = piece(b, 3) }
        o.draw = function(_, share) if o.on then drawTile(b, o, share) end end
        o.strip:SetPoint("TOPLEFT", b.view, "BOTTOMLEFT", 0, 0)
        o.strip:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
        tiles[b] = o
    end
    local other = o.of ~= m.id
    o.on, o.of = true, m.id
    for _, key in ipairs({ "white", "edge", "strip" }) do K.own[o[key]] = route end
    K.Mark(b, "tile", route, function()
        o.on = false
        Passage.Forget(o)
        for _, key in ipairs({ "white", "edge", "strip" }) do o[key]:Hide() end
        ink(b.name, nil)
    end)
    round(o.white, b, px(b, A.edge + A.white))
    round(o.edge, b, px(b, A.edge))
    o.edge:Show()
    o.strip:Show()
    for _, t in ipairs({ b.shade, b.trace.top, b.trace.right, b.trace.left, b.trace.bottom }) do K.Hide(t, route) end

    local w, h = plain(b.view:GetWidth()), plain(b.view:GetHeight())
    if m.art and w and h and h > 0 then
        local half = math.min(0.46, w / h * (A.foot - A.top) / A.wide / 2)
        K.Mark(b.icon, "art", route, function()
            b.icon:SetTexture(b.data.icon)
            b.icon:SetTexCoord(A.theirs, 1 - A.theirs, A.theirsTop, 1 - A.theirsTop)
        end)
        b.icon:SetTexture(m.art)
        b.icon:SetTexCoord(0.46 - half, 0.46 + half, A.top, A.foot)
    end

    Sheet.Face(b.name, route, HEAD.words)
    put(b.name, route, "LEFT", o.strip, "LEFT", 8, 0)
    b.name:SetPoint("RIGHT", o.strip, "RIGHT", -6, 0)
    if m.level > 0 then
        local color = Style.QualityInk(m.color) or C.paper
        tag(b.view, b.level, route, Style.TYPE.title.size + 2, A.level, color, "TOPLEFT", b.view, "TOPLEFT", -A.out, -A.out)
        tag(b.view, b.time, route, HEAD.words - 2, A.time, m.late and Style.HARM or C.paper, "BOTTOMRIGHT", b.view, "BOTTOMRIGHT", A.out - 1, 5)
    else
        untag(b.level)
        untag(b.time)
    end
    Passage.Light(o, picked, o.draw, other)
    o.draw(nil, Passage.Lit(o))
end

-- An affix is a leaning picture in an ink and a white line, where Daylight UI has a round one.
local affixes = setmetatable({}, WEAK)

local function affix(b, route)
    local o = affixes[b]
    if not o then
        o = { cell = Render.Cell(b, "BACKGROUND", 0) }
        o.cell.box:SetAllPoints(b)
        for i = 1, b.icon:GetNumMaskTextures() do o.mask = b.icon:GetMaskTexture(i) end
        affixes[b] = o
    end
    K.Hide(b.ring, route)
    local W, H, unit = plain(b:GetWidth()), plain(b:GetHeight()), px(b, 1)
    K.Mark(b, "affix", route, function()
        Render.LeanIconAway(o.cell, b.icon)
        if o.mask then b.icon:AddMaskTexture(o.mask) end
        b.icon:SetAllPoints(b)
    end)
    if o.mask then b.icon:RemoveMaskTexture(o.mask) end
    Render.LeanIcon(o.cell, b.icon, W / unit, H / unit, H * AT.affix / unit, 5)
end

local function vault(b, route)
    local was = plain(b.bar:GetHeight())
    K.Mark(b.bar, "high", route, function() b.bar:SetHeight(was) end)
    b.bar:SetHeight(AT.bar)
    Text.Role(b.count, "level")
    Sheet.Ink(b.count, route, { color = C.paper, alpha = 1 })
    Text.Role(b.note, "line")
end

-- The card's list starts under the name's tag. Daylight UI places it again at the end of each fill.
local function lower(h, c, route)
    put(h, route, "TOPLEFT", c.art, "BOTTOMLEFT", 0, -AT.title / 2)
    K.Quietly(h.SetPoint, h, "BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, AT.under)      -- its own hook hears this point
end

-- The card's picture is higher, with the dungeon's name on a gold tag over its foot, and what it tells in boxes.
local function cover(c, route, titled)
    local was = plain(c.art:GetHeight())
    K.Mark(c.art, "high", route, function() c.art:SetHeight(was) end)
    c.art:SetHeight(AT.cover)
    K.Hide(c.fade, route)
    lower(c.holder, c, route)
    K.HookOnce(c.holder, "SetPoint", function(h, point) if point == "BOTTOMRIGHT" and live(route) then K.Again(lower, h, c, route) end end)
    if titled then tag(c, c.title, route, Style.TYPE.title.size, AT.title, C.gold, "BOTTOMLEFT", c.art, "BOTTOMLEFT", 10, -AT.title / 2) end
    for _, p in ipairs(c.body.pieces) do
        if p.label and p.value then
            put(p.label, route, "LEFT", p, "LEFT", AT.pad / 2 + 1, 0)
            p.label:SetPoint("RIGHT", p.value, "LEFT", -8, 0)
            put(p.value, route, "RIGHT", p, "RIGHT", -AT.pad / 2 - 1, 0)
        end
    end
    Page.Boxed(c.body, route)
end

-- Daylight UI's picture drifts from side to side in a flatter window: the same drift, in the part the higher one has room for.
local function drift(art, l)
    if K.Quiet() or not K.Marked(art, "crop") or not plain(l) then return end
    local wide = plain(art:GetWidth())
    if not wide then return end
    local A = AT.tile
    local share = wide / AT.cover * (A.foot - A.top) / A.wide
    local from = l / 0.08 * math.max(0, 0.92 - share)
    K.Quietly(art.SetTexCoord, art, from, from + share, A.top, A.foot)
end

local function keys(n)
    local p, route = n.frame.pages.keys, "fkeys"
    if not (p and p:IsShown() and p.maps) then return end
    K.HookOnce(p.card.body, "End", function()
        if K.Quiet() or not K.Running(route) then return end
        if not K.Checked() then return K.Queue() end
        K.Again(keys, n)
        K.Settle()
    end)
    Sheet.Face(p.rating.value, route, AT.rating)
    vault(p.vault, route)
    for _, b in ipairs(p.affixes) do if b:IsShown() then affix(b, route) end end
    Page.Heading(p.title, route)
    for _, b in ipairs(p.tiles) do
        if b:IsShown() then tile(b, p.pick ~= nil and b.data.id == p.pick.id, route) end
    end
    K.HookOnce(p.card.art, "SetTexCoord", drift)
    K.Mark(p.card.art, "crop", route, function(t) t:SetTexCoord(0, 0.92, AT.tile.top, AT.tile.foot) end)
    cover(p.card, route, p.pick ~= nil)
    if p.pick then drift(p.card.art, plain(p.card.art:GetTexCoord()) or 0) end
end

-- == Find a group ==

local seats = setmetatable({}, WEAK)                -- a place in a group -> its plate

local function seat(s, route)
    local open = s:IsShown() and not s.class:IsShown()
    local o = seats[s]
    if not open then
        if o then K.GiveBack(s, "seat") end
        return
    end
    if not o then
        o = Render.Cell(s, "BACKGROUND", 0)
        o.box:SetPoint("CENTER", s, "CENTER", 0, 0)
        o.box:SetSize(AT.seat, AT.seat)
        seats[s] = o
    end
    K.Mark(s, "seat", route, function() Render.CellAway(o) end)
    local side = AT.seat / px(s, 1)
    Render.CellPaint(o, side, side, side * AT.tag.lean, "plate", { color = K.values.button.color, alpha = 1 }, { color = C.ink, alpha = 1, size = C.button.line })
end

-- Text fs in one color: the codes in its words go, until Daylight UI writes them again.
local function bare(fs, route)
    local was = fs:GetText()
    if type(was) ~= "string" or ns.Windows.Secret(was) then return end
    local now = was:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if now == was then return end
    K.Mark(fs, "words", route, function() if fs:GetText() == now then fs:SetText(was) end end)
    K.Quietly(fs.SetText, fs, now)
end

local function lit(b) return rawget(b, "active") and K.values.tab.color or nil end
local picked = setmetatable({}, WEAK)               -- the row that is picked -> true
local function first(b) return picked[b:GetParent()] and C.gold or nil end

-- Button b in the drawn windows' look, its fill what tone gives.
local function button(b, route, tone, size)
    if not b:IsShown() then return end
    Page.Tone(b, tone, size)
    K.DressButton(b, route)
end

-- The filters' buttons, a filter that is on in the picked color.
local function filters(body, route)
    for _, p in ipairs(body.pieces) do
        for _, key in ipairs({ "buttons", "picks", "pics", "menus" }) do
            for _, b in ipairs(p[key] or {}) do
                button(b, route, lit, key == "pics" and HEAD.words - 2 or nil)
                if b.best then Sheet.Ink(b.best, route, { color = lit(b) and dark(K.values.tab.color) or Style.TRACKER.quiet, alpha = 1 }) end
            end
        end
    end
end

-- What came of a sign-up, on a tag: red for a no, gold while it waits.
local function state(b, n, route)
    local g = b.data and b.data.g
    local s = g and not g.hasSelf and n.Groups.State(g)
    if not (s and (s.on or s.declined) and long(b.state) > 0) then return untag(b.state) end
    bare(b.state, route)
    b.state:SetWidth(0)
    K.Mark(b.state, "wide", route, function() b.state:SetWidth(92) end)
    tag(b, b.state, route, HEAD.words - 2, AT.state, s.declined and Style.HARM or s.over and K.values.button.color or C.gold)
end

-- A group's picture is as wide as the drawing's: the square part of the file Daylight UI shows, less of it over and under.
local function picture(b, route)
    local l, t, _, foot, r = b.icon:GetTexCoord()
    if not (plain(l) and plain(t) and plain(foot) and plain(r)) then return end
    local side = plain(b.edge:GetWidth())
    K.Mark(b.edge, "wide", route, function() b.edge:SetSize(side, side) end)
    b.edge:SetSize(AT.art.w, AT.art.h)
    K.Quietly(Render.Paint, b.edge, C.ink, 1)
    local mid, half = (t + foot) / 2, (foot - t) / 2 * AT.art.h / AT.art.w
    crop(b.icon, route, function(i) i:SetTexCoord(l, r, t, foot) end, l, r, mid - half, mid + half)
end

local function group(b, n, route, fresh)
    if not b.data then return end
    if fresh or not K.Marked(b.icon, "crop") then picture(b, route) end
    Text.Role(b.name, "name")
    Text.Role(b.sub, "line")
    Text.Role(b.rating, "level")
    for _, s in ipairs(b.places.spots) do seat(s, route) end
    button(b.go, route, first)
    state(b, n, route)
end

-- Daylight UI fills a row as the list scrolls and as its group changes, and its state's clock each second.
local heard = setmetatable({}, WEAK)

local function hear(b, n, route)
    if heard[b] then return end
    heard[b] = true
    K.HookOnce(b.wash, "SetShown", function() if live(route) then K.Again(group, b, n, route, true) end end)
    K.HookOnce(b.state, "SetPoint", function() if live(route) then K.Again(state, b, n, route) end end)
end

local function find(n)
    local p, route = n.frame.pages.find, "ffind"
    if not (p and p.table and p.at) then return end
    local t = p.table
    K.HookOnce(t, "Draw", function()
        if K.Quiet() or not K.Running(route) then return end
        if not K.Checked() then return K.Queue() end
        K.Again(find, n)
        K.Settle()
    end)

    -- Its count is in Daylight UI's own color, after the word.

    local count = (p.head:GetText() or ""):match("^[^|]+(  |c.*)$")
    Page.Heading(p.head, route, count and type(GROUPS) == "string" and GROUPS .. count or nil)
    for i, b in pairs(t.shown) do
        picked[b] = i == t.picked or nil
        hear(b, n, route)
        group(b, n, route)
    end
    Text.Role(p.foot, "line")
    button(p.refresh, route)
    button(p.filters, route, lit)
    if lit(p.filters) then bare(p.filters.text, route) end
    for _, b in ipairs(p.viewButtons) do button(b, route, lit) end
    if p.panel:IsShown() then filters(p.panel.body, route) end
    if p.card:IsShown() then
        button(p.card.go, route)
        if p.card.side then button(p.card.side, route) end
    end
    Sheet.Face(p.panel.title, route, Style.TYPE.title.size + 3)
end

-- == The routes ==

local function window(n) return n.frame end

K.Add("other", {
    routes = { "fhead", "fkeys", "ffind" }, head = "fhead",
    page = { fhead = window, fkeys = function(n) return n.frame.pages.keys end, ffind = function(n) return n.frame.pages.find end },
    dress = {
        fhead = function(n)
            rail(n)
            beside(n)
        end,
        fkeys = keys, ffind = find,
    },
    heard = { fhead = function(n)
        K.Dress("fhead", n)
        K.Flush("other", true)
    end },
})
