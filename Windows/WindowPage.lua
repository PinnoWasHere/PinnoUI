-- The windows drawn in Study 073 (Professions, Spellbook, Bank, Guild, Social, the NPC window): the pieces they share, on the rules of the
-- Character window (WindowCharacter.lua). Windows.lua and the list files call in here for a window built to its drawing (Page.Drawn);
-- every piece goes back through the ledger (Windows.Kit).
--
-- - Head: one line on the plate beside the title's tag (WindowLine.lua). The round portrait is away.
-- - Tab: a header tab on the leaning plate, with the room the plate takes.
-- - Section: a heading in the title font over an ink rule.
-- - Chip and Label: a filter's leaning plate, and a button's words and fill.
-- - Pick and Edge: the picked row's leaning plate, and the thin line round the row under the pointer.
-- - Ground: the foot strip, the side panes and the dots behind a page, on the window itself.
--
-- Daylight UI keeps every word, number, icon, place in a list and click.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Passage = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Passage
local DW, K, Text = Daylight.Windows, ns.Windows.Kit, ns.WindowText
local Sheet, readable = K.Sheet, Geometry.Readable
local HEAD, C, REF = Style.WINDOW_HEAD, Style.COMIC, 1 / ns.Player.REF

local Page = {}
K.Page = Page

local WEAK = { __mode = "k" }

-- In Daylight UI's units. tab: the room added to a tab and how far its plate reaches past it. least: the least gap beside the tag and the
-- line. piece: piece to piece. dots: their square. top: where a page starts. foot: Daylight UI's footer. chip: the room added to one.
local AT = { tab = 12, out = 8, least = 10, piece = 12, bar = 24, barHigh = 10, dots = 110,
    top = 57, foot = 50, chip = 4, edge = 16 }
Page.AT = AT

local function px(f, n) return Geometry.Px(f, n) end
local function plain(n) return readable(n) and n or nil end
local function long(fs) return plain(fs:GetUnboundedStringWidth()) or 0 end

-- Whether region r is in a window built to one of these drawings.
function Page.Drawn(r)
    local id = ns.Windows.Scope(r)
    return id ~= nil and id ~= "character" and Style.WINDOW.drawn[id] == true
end

-- == The header ==

local titles = setmetatable({}, WEAK)               -- window -> its body
local stood = setmetatable({}, WEAK)                -- window -> { id, route, n, page, seen }, what its ground was last laid for
local heard = setmetatable({}, WEAK)                -- text of a header line -> its window
local due, laying = {}, false

local function relay()
    laying = true
    for f in pairs(due) do
        due[f] = nil
        local b, o = titles[f], stood[f]
        if b and K.On() and b:IsShown() then
            if o and K.Running(o.route) then K.Again(Page.Stand, f, o.id, o.route, o.n) end
            K.Again(Page.Head, b)
        end
    end
    laying = false
end

-- Window f's ground and header laid again on the next frame.
function Page.Relay(f)
    if laying or not titles[f] then return end
    due[f] = true
    K.Soon(relay)
end

local function changed(r)
    if not K.Quiet() then Page.Relay(heard[r]) end
end

local function follow(f, r, ...)
    if heard[r] then return end
    heard[r] = f
    for _, name in ipairs({ ... }) do K.HookOnce(r, name, changed) end
end

local function put(r, ...)
    K.KeepSpot(r, "public")
    K.Quietly(function(...)
        r:ClearAllPoints()
        for i = 1, select("#", ...) do
            local p = select(i, ...)
            r:SetPoint(p[1], p[2], p[3], p[4], p[5])
        end
    end, ...)
end

-- The header's own tabs: the window's, the bank's or the viewer's, or the vendor's while its page is open.
local function tabsOf(f)
    local own = f.bankTabs or f.viewTabs
    if type(own) == "table" then return own end
    local shop = f.current == "shop" and type(f.pages) == "table" and f.pages.shop
    if shop and shop.tabShop then return { shop.tabShop, shop.tabBack } end
    return type(f.tabs) == "table" and f.tabs or {}
end

-- The pieces hung in the header left of its icons, from the right: the vendor's money, unless it stands on the foot strip, and what the
-- shelf costs besides money.
local footed = setmetatable({}, WEAK)               -- window -> true while its money stands on the foot strip

local function hungOf(f)
    local out = {}
    for _, r in ipairs(type(f.headerHung) == "table" and f.headerHung or {}) do
        if not (footed[f] and r == f.money) then out[#out + 1] = r end
    end
    out[#out + 1] = f.wallet
    return out
end

local function filled(r) return r:IsShown() and (plain(r:GetWidth()) or 0) > 1 end

-- How far the header is free, from the window's left: up to its tabs, or to the pieces at its right end.
local function stopOf(f)
    local W = plain(f.goalW) or plain(f:GetWidth())
    local at = plain(select(4, f.close:GetPoint(1)))
    if not (W and at) then return nil end
    local x = W + at - f.close:GetWidth()
    if f.headerRight then x = x - (plain(f.headerRoom) or 0) end
    for _, r in ipairs(hungOf(f)) do
        if filled(r) then x = x - r:GetWidth() - AT.piece end
    end
    local tabs, n = tabsOf(f), 0
    for i = #tabs, 1, -1 do
        local b = tabs[i]
        if b:IsShown() then
            x, n = x - b:GetWidth() - DW.TabGap(), n + 1
        end
    end
    return x - (n > 0 and AT.out or 0)
end

-- The longest a title's tag may be on window f, or nil.
function Page.Room(f)
    local x = stopOf(f)
    return x and x - K.Inside(f) - AT.least or nil
end

local function shown(r, on)
    if type(r) ~= "table" then return end
    if on then K.GiveBack(r, "shown") else K.Hide(r, "public") end
end

-- The pieces beside a tag, by window: line(f, t, room) lays them on the plate beside title t's tag, room units long.
local LINE = {}

local function words(f, t, room)
    if type(f.sub) == "table" and not K.Beside.Words(f, t, room) then K.Beside.Away(f) end
end

local function high(r, n)
    local was = plain(r:GetHeight())
    K.Mark(r, "high", "public", function() r:SetHeight(was) end)
    r:SetHeight(n)
end

-- The skill, its bar and the Unlearn link, each while there is room for it whole. The title's right click has Unlearn too.
function LINE.craft(f, t, room)
    local stop = K.Beside.Words(f, t, room)
    if not stop then return end
    local x, mid = stop + AT.piece, K.Beside.Mid(f)
    room = K.Inside(f) + t.wide + room - x
    local bar = f.skill
    if type(bar) ~= "table" then return end
    local wide = math.min(96, room)
    shown(bar, wide >= AT.bar)
    if wide >= AT.bar then
        high(bar, AT.barHigh)
        put(bar, { "LEFT", f, "TOPLEFT", x, -mid })
        K.Mark(bar, "wide", "public", function() end)
        bar:SetWidth(wide)
        x, room = x + wide + AT.piece, room - wide - AT.piece
    end
    local drop = f.drop
    if type(drop) ~= "table" then return end
    local fits = room >= (plain(drop:GetWidth()) or 0)
    shown(drop, fits)
    if fits then put(drop, { "LEFT", f, "TOPLEFT", x, -mid }) end
end

-- Whether Daylight UI wants piece r shown.
local function wanted(r)
    local h = K.held[r]
    if h then return h.want end
    return r:IsShown()
end

-- The player's status, the BattleTag while there is room for it whole, and the friends online.
function LINE.social(f, t, room)
    local dot, status, tag, online = f.statusDot, f.status, f.tag, f.online
    if not (type(status) == "table" and type(status.text) == "table") then return words(f, t, room) end
    follow(f, online, "SetPoint", "SetText")
    follow(f, status, "Show", "Hide", "SetShown")
    Text.Role(status.text, "level")
    Text.Role(tag.text, "level")
    Text.Role(online, "level")
    Sheet.Ink(online, "public", { color = C.white, alpha = 1 })
    local connected = wanted(status)
    local w = connected and dot:GetWidth() + 5 + long(status.text) or 0
    local on = long(online)
    local ends = K.Beside.Ends
    local fits = wanted(tag) and room >= w + long(tag.text) + on + 30 + ends
    shown(tag, fits)
    shown(f.tagDot, fits)
    local after = fits and tag.text or connected and status.text or nil
    local wide = w + on + (after and 6 or 0) + (fits and long(tag.text) + 6 + long(f.tagDot) + 6 or 0)
    local has = wide <= room - ends
    for _, r in ipairs({ dot, status }) do shown(r, has) end
    shown(online, has)
    local x = K.Beside.Span(f, t, has and wide or 0)
    put(dot, { "LEFT", f, "TOPLEFT", x, -K.Beside.Mid(f) })
    if after then put(online, { "LEFT", after, "RIGHT", 6, 0 }) else put(online, { "LEFT", f, "TOPLEFT", x, -K.Beside.Mid(f) }) end
end

local PORTRAIT = { "portrait", "portraitRim", "portraitGlow", "emblem" }
local EXTRA = { "sub", "skill", "drop", "statusDot", "status", "tag", "tagDot", "online" }

-- The vendor's money at the left of the foot strip while its buttons leave room for it, and in the header where they do not.
local function footMoney(f, page, on)
    local r, first = f.money, nil
    for _, b in ipairs(on and type(page.foot) == "table" and page.foot.buttons or {}) do
        local x = b:IsShown() and plain(b:GetLeft())
        if x and (not first or x < first) then first = x end
    end
    local left = plain(f:GetLeft())
    on = first and left and first - left >= AT.edge + (plain(r:GetWidth()) or 0) + AT.piece or false
    footed[f] = on or nil
    if on then
        put(r, { "LEFT", f, "BOTTOMLEFT", AT.edge, AT.foot / 2 })
        put(f.wallet, { "RIGHT", f.headerRight or f.close, "LEFT", -AT.least, 0 })
    else
        K.GiveBack(r, "spot")
        K.GiveBack(f.wallet, "spot")
    end
end

-- The vendor's two tabs hung in the header, and its search and shelf moved up into their room.
local function shopTabs(f, on)
    local page = type(f.pages) == "table" and f.pages.shop
    local a, b = page and page.tabShop, page and page.tabBack
    if not (a and b) then return end
    if f.money and f.wallet then footMoney(f, page, on) end
    local scroll = type(page.stack) == "table" and page.stack.scroll
    if not on then
        for _, r in ipairs({ a, b, page.search, scroll or nil }) do K.GiveBack(r, "spot") end
        return
    end
    local right = f.headerRight or f.close
    for _, r in ipairs(hungOf(f)) do
        if filled(r) then right = r end
    end
    put(b, { "RIGHT", right, "LEFT", -DW.TabGap(), 0 })
    put(a, { "RIGHT", b, "LEFT", -DW.TabGap(), 0 })
    for _, r in ipairs({ page.search, scroll or nil }) do
        if not K.Marked(r, "spot") then
            local up, points = a:GetHeight() + 8, {}
            for i = 1, r:GetNumPoints() do
                local p, to, at, x, y = r:GetPoint(i)
                points[i] = { p, to, at, x, p:find("TOP") and y + up or y }
            end
            put(r, unpack(points))
        end
    end
end

-- The header of body b's window, or Daylight UI's own while its title stands on no tag.
function Page.Head(b)
    local t = b.title
    local f = t and t.f
    if not f then return end
    local first = titles[f] == nil
    titles[f] = b
    if first then Page.Relay(f) end
    if not t.on then
        for _, key in ipairs(PORTRAIT) do shown(f[key], true) end
        for _, key in ipairs(EXTRA) do
            local r = f[key]
            if type(r) == "table" then
                for _, tag in ipairs({ "spot", "shown", "ink", "high" }) do K.GiveBack(r, tag) end
            end
        end
        K.Beside.Away(f)
        return shopTabs(f, false)
    end
    for _, key in ipairs(PORTRAIT) do shown(f[key], false) end
    shopTabs(f, f.current == "shop")
    local wide = t.wide
    local x = stopOf(f)
    if not (wide and x) then return end
    if type(f.sub) == "table" then follow(f, f.sub, "SetText") end
    if type(f.sub) == "table" then (LINE[K.idOf[f]] or words)(f, t, x - K.Inside(f) - wide - AT.least) end
end

-- == Widths given back ==
--
-- A tab or chip takes its width from its words, whose font can go back after it: it is fitted again on the next frame, and its row laid.

local loose, LAYS = {}, {}                          -- tab or chip that went back -> its route; route -> Daylight UI's layout of its row
local fits = setmetatable({}, WEAK)                 -- tab -> how Daylight UI last fitted it: { pad, least }, or the width it had

-- lay() is Daylight UI's own layout of the row of route's chips.
function Page.Lays(route, lay) LAYS[route] = lay end

local function fitBack(b)
    local was = fits[b]
    if type(was) == "number" then return b:SetWidth(was) end
    K.Quietly(b.FitWidth, was and was[1], was and was[2])
end

local function refit()
    if InCombatLockdown() then return ns.Daylight.AfterCombat(refit, "windowpage.refit") end
    local rows = {}
    for b, route in pairs(loose) do
        loose[b] = nil
        if not K.Marked(b, "fit") then
            fitBack(b)
            rows[route] = LAYS[route]
        end
    end
    for _, lay in pairs(rows) do K.Quietly(lay) end
end

local function letGo(b, route)
    fitBack(b)
    loose[b] = route
    K.Soon(refit)
end

-- == Tabs ==

-- Header tab b on route: as wide as its word and its plate's ends.
function Page.Tab(b, route)
    Text.Role(b.text, "tab")
    if type(b.FitWidth) == "function" then
        if not K.Marked(b, "fit") then
            if type(fits[b]) ~= "table" then fits[b] = plain(b:GetWidth()) end
            K.HookOnce(b, "FitWidth", function(pad, least)
                if K.Quiet() then return end
                fits[b] = { pad, least }
                if not (K.Marked(b, "fit") and K.On()) then return end
                K.Quietly(b.FitWidth, 4 + AT.tab)
            end)
            K.Mark(b, "fit", route, function() letGo(b, route) end)
        else
            K.Mark(b, "fit", route)
        end
        K.Quietly(b.FitWidth, 4 + AT.tab)
    end
    if b.text:GetPoint(1) ~= "CENTER" then
        K.KeepSpot(b.text, route)
        b.text:ClearAllPoints()
        b.text:SetPoint("CENTER", b, "CENTER", 0, 1)
    end
    Sheet.Tab(b, route, AT.out)
end

-- Tab b as Daylight UI has it: another painter claims the windows' tabs.
function Page.TabAway(b)
    Sheet.TabAway(b)
    K.GiveBack(b, "fit")
    K.GiveBack(b.text, "spot")
end

-- == Headings ==

local uppers = setmetatable({}, WEAK)               -- a heading's text -> { its words here, as Daylight UI wrote them }

-- A heading's words s as they are written, not in capitals, or nil. Daylight UI tells only the capitals of some.
local function natural(s)
    if type(s) ~= "string" or ns.Windows.Secret(s) or s:find("|", 1, true) or s:find("[\128-\255]") or s:find("%l") then return nil end
    return (s:sub(1, 1) .. s:sub(2):lower())
end

local function pale(v) return Style.Mix(v.tab.color, C.white, 0.35) end

-- Text fs in its own words in place of its capitals, on route. label: the words, when Daylight UI tells them.
function Page.Words(fs, route, label)
    local now = fs:GetText()
    local word = not ns.Windows.Secret(now) and (label or natural(now)) or nil
    if word and now ~= word then
        uppers[fs] = { word, now }
        K.Mark(fs, "words", route, function()
            local w = uppers[fs]
            if fs:GetText() == w[1] then fs:SetText(w[2]) end
        end)
        K.Quietly(fs.SetText, fs, word)
    end
end

-- Heading text fs on route in the title font.
function Page.Heading(fs, route, label)
    Page.Words(fs, route, label)
    Sheet.Face(fs, route, Style.TYPE.title.size)
    Sheet.Ink(fs, route, { color = pale(K.values), alpha = 1 })
end

local QUIET = { "value", "count", "state", "fold" }

-- Heading p of a list on route, its count and its fold mark in the quiet color.
function Page.Section(p, route)
    local fs = p.text or p.label
    if type(fs) ~= "table" then return end
    Page.Heading(fs, route, type(p.stackKey) == "string" and p.stackKey:match("^section:(.+)$"))
    for _, key in ipairs(QUIET) do
        if type(p[key]) == "table" then Sheet.Ink(p[key], route, { color = Style.TRACKER.quiet, alpha = 1 }) end
    end
end

-- Heading h of the bank's shelf on route: its own words in the title font, its count in the quiet color. It is written again at each hover.
local SHELF = 14

function Page.Shelf(h, route)
    Page.Words(h.text, route, type(h.name) == "string" and h.name or nil)
    Sheet.Face(h.text, route, SHELF)
    for fs, color in pairs({ [h.text] = pale(K.values), [h.count] = Style.TRACKER.quiet }) do
        K.Mark(fs, "ink", route, function() Page.Ink(fs, nil) end)
        Page.Ink(fs, color, 1)
    end
end

-- == Filters and buttons ==

-- The words in the text of piece b, in color, over what Daylight UI writes at each hover.
local inks = setmetatable({}, WEAK)                 -- text -> { color, base }

local function given(fs, o)
    o.now = Style.Toward(o.base, o.color, o.share)
    K.Quietly(Render.TextColor, fs, o.now, 1)
end

local function reink(fs, r, g, b, a)
    local o = inks[fs]
    if not o or K.Quiet() then return end
    if not (readable(r) and readable(g) and readable(b)) then return end

    -- A font change reads the text's color and writes it again: the one given here is not Daylight UI's.

    local n = o.now
    if n and math.abs(n[1] - r) + math.abs(n[2] - g) + math.abs(n[3] - b) < 0.01 then return end
    o.base = { r, g, b, readable(a) and a or 1 }
    if o.color then given(fs, o) end
end

-- Text fs share of the way from Daylight UI's color to color (nil: Daylight UI's own).
local function ink(fs, color, share)
    local o = inks[fs]
    if not o then
        if not color then return end
        local r, g, b, a = fs:GetTextColor()
        if not (plain(r) and plain(g) and plain(b)) then return end
        o = { base = { r, g, b, plain(a) or 1 } }
        inks[fs] = o
        K.HookOnce(fs, "SetTextColor", reink)
    end
    o.color, o.share = color, share or 1
    if color then
        given(fs, o)
    else
        inks[fs] = nil                              -- its next color is read afresh
        if o.now then K.Quietly(Render.TextColor, fs, o.base, o.base[4]) end
    end
end

Page.Ink = ink

local wider = setmetatable({}, WEAK)                -- chip -> true while it has the added room

-- Chip b as wide as its word in the title font. True when that is another width.
function Page.Fit(b, route)
    Sheet.Face(b.text, route, HEAD.words)
    if type(b.FitWidth) ~= "function" then return false end
    local was = plain(b:GetWidth())
    if not wider[b] then
        K.HookOnce(b, "FitWidth", function()
            local w = wider[b] and plain(b:GetWidth())
            if w then b:SetWidth(w + AT.chip) end
        end)
        wider[b] = true
        K.Mark(b, "fit", route, function()
            wider[b] = nil
            letGo(b, route)
        end)
    else
        K.Mark(b, "fit", route)
    end
    K.Quietly(b.FitWidth)
    return was ~= plain(b:GetWidth())
end

local function byLeft(a, b) return a[1] < b[1] end

-- The chips of list in their row again, each beside the one before it, after one took another width.
function Page.Line(list, route, gap)
    local row = {}
    for _, b in pairs(list) do
        local x = b and b:IsShown() and plain(select(4, b:GetPoint(1)))
        if x then row[#row + 1] = { x, b } end
    end
    table.sort(row, byLeft)
    local x = row[1] and row[1][1]
    for _, o in ipairs(row) do
        local b = o[2]
        if o[1] ~= x then
            local p, to, at, _, y = b:GetPoint(1)
            K.KeepSpot(b, route)
            b:SetPoint(p, to, at, x, y)
        end
        x = x + b:GetWidth() + gap
    end
end

local dark = Style.Letters
Page.Dark = dark

-- Chip b's plate, picked by share on and lit by the pointer by share lit. o: the chip's pieces (WindowLists.lua).
function Page.Chip(b, o, on, lit)
    local v, unit = K.values, px(b, 1)
    local W, H = plain(b:GetWidth()), plain(b:GetHeight())
    if not (W and H) then return end
    if not o.cell then
        o.cell = Render.Cell(b, "BACKGROUND", 2)
        o.cell.box:SetAllPoints(b)
    end
    W, H = W / unit, H / unit
    local fill = Style.Toward(Style.Toward(v.button.color, C.button.lit, lit), v.tab.color, on)
    Render.CellPaint(o.cell, W, H, H * C.button.lean, "plate", { color = fill, alpha = K.Shown(v.button) },
        { color = C.ink, alpha = 1, size = C.button.line })
    K.Mark(b, "plate", o.route, function() Render.CellAway(o.cell) end)
    K.Mark(b.text, "ink", o.route, function() ink(b.text, nil) end)
    ink(b.text, Style.Toward(v.controlText.color, dark(v.tab.color), on), 1)
end

local tones = setmetatable({}, WEAK)                -- button -> { fill, size }: what its page gives it

-- Button b's fill is the color f(b) gives, while it gives one. size: its words', where they have less room.
function Page.Tone(b, f, size) tones[b] = { fill = f, size = size } end

-- Button b's words in the title font, and the fill it has in place of the look's: gold for the main action, red for a harmful one.
-- live: it can be clicked.
function Page.Label(b, route, live)
    local fs, own = b.text, tones[b]
    if type(fs) ~= "table" or not fs.GetFont then return nil end
    Sheet.Face(fs, route, own and own.size or HEAD.words)
    local v = K.values
    local main = rawget(b, "main") == true
    local tone = not main and own and own.fill and own.fill(b) or nil
    local fill = main and { color = v.buttonPrimary.color, alpha = v.buttonPrimary.alpha }
        or tone and { color = tone, alpha = v.button.alpha }
        or rawget(b, "toneInk") and { color = Style.HARM, alpha = v.button.alpha } or nil
    K.Mark(fs, "ink", route, function() ink(fs, nil) end)
    if not live then ink(fs, nil) else ink(fs, (main or tone) and dark(fill.color) or v.controlText.color, 1) end
    return live and fill or nil
end

-- == Rows ==

local picks = setmetatable({}, WEAK)                -- row -> its plate
local rows = setmetatable({}, WEAK)                 -- row -> the record of its hover wash

function Page.Plate(b) return picks[b] end

local function wordsOf(b)
    local out = {}
    for _, at in ipairs({ b, type(b.block) == "table" and b.block or nil }) do
        for _, r in ipairs({ at:GetRegions() }) do
            if r:GetObjectType() == "FontString" then out[#out + 1] = r end
        end
    end
    if type(b.tag) == "table" and type(b.tag.text) == "table" then out[#out + 1] = b.tag.text end
    return out
end

-- The words of a picked row in one color: a name's own color codes go, and come back with the pick's end.
local function bare(o, fs)
    local s = fs:GetText()
    if ns.Windows.Secret(s) or type(s) ~= "string" then return end
    local out = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if out == s then return end
    o.coded[fs] = { s, out }
    K.Quietly(fs.SetText, fs, out)
end

local function unpick(o)
    Render.CellAway(o.cell)
    if o.well then o.well:Hide() end
    for fs in pairs(o.words) do ink(fs, nil) end
    for fs, w in pairs(o.coded) do
        local now = fs:GetText()
        if not ns.Windows.Secret(now) and now == w[2] then K.Quietly(fs.SetText, fs, w[1]) end
    end
    if o.mark then K.Quietly(Render.Paint, o.mark.of, o.mark.color, o.mark.alpha) end
    o.mark = nil
    wipe(o.words)
    wipe(o.coded)
end

local function drawPick(b, o, share)
    local v, unit = K.values, px(b, 1)
    local W, H = plain(b:GetWidth()), plain(b:GetHeight())
    if share <= 0 or not (W and H) or not o.ground:IsShown() then
        return unpick(o)
    end
    W, H = W / unit, H / unit
    Render.CellPaint(o.cell, W, H, math.min(H * 0.2, o.lean), "plate", { color = v.tab.color, alpha = K.Shown(v.tab) * share },
        { color = C.ink, alpha = share, size = C.button.line })

    -- A bar on the row keeps its dark track.

    if type(b.bar) == "table" and b.bar.track then
        if not o.well then
            o.well = Render.Solid(b, "BACKGROUND", 4)
            o.well:SetAllPoints(b.bar)
        end
        Render.Paint(o.well, C.ink, share)
        o.well:SetShown(b.bar:IsShown())
    end
    local word = dark(v.tab.color)
    for _, fs in ipairs(wordsOf(b)) do
        o.words[fs] = true
        bare(o, fs)
        ink(fs, word, share)
    end

    -- A currency's check for the backpack.

    local mark = b.bonus
    if type(mark) == "table" and mark.GetVertexColor then
        if not o.mark then
            local r, g, bl, a = mark:GetVertexColor()
            o.mark = { of = mark, color = { r, g, bl }, alpha = a }
        end
        K.Quietly(Render.Paint, mark, Style.Toward(o.mark.color, word, share), 1)
    end
end

-- Row b picked or not, on route. key: what the row shows, so a row handed to another thing changes with it at once.
-- lean: the most px its plate leans.
function Page.Pick(b, pick, edge, route, on, key, lean)
    local o = picks[b]
    if not o and not on then return end
    if not o then
        o = { cell = Render.Cell(b, "BACKGROUND", 2), words = {}, coded = {}, lean = lean or 9 }
        o.cell.box:SetAllPoints(b)
        o.ground = K.Ground(b, function()
            Passage.Forget(o)
            unpick(o)
        end)
        o.draw = function(_, share) drawPick(b, o, share) end
        picks[b] = o
        K.HookOnce(b, "SetWidth", function() drawPick(b, o, Passage.Lit(o)) end)
    end
    K.own[o.ground] = route
    K.ShowOwn(o.ground)
    K.Hide(pick, route)
    if edge then K.Hide(edge, route) end
    local other = o.of ~= key
    o.of = key
    if (Passage.Lit(o) > 0) == on and not other then return drawPick(b, o, Passage.Lit(o)) end
    Passage.Light(o, on, o.draw, other and not on)
end

-- What row b shows, so a row handed to another thing is told from one filled again.
local function keyOf(b)
    local d, s = b.data, b.spec
    local member = type(d) == "table" and type(d.r) == "table" and d.r
    local key = member and (member.guid or member.name) or type(s) == "table" and s.id or nil
    if key == nil or ns.Windows.Secret(key) then return b end
    return key
end

-- A window's own row b (a member's, a friend's) on route: its hover wash, and its plate while it is picked.
function Page.Row(b, route, only, picked)
    if only ~= "tile" then
        local r = rows[b]
        if not r then
            r = { hi = b.hi, GetEffectiveScale = function() return b:GetEffectiveScale() end, GetParent = function() return b:GetParent() end }
            rows[b] = r
        end
        K.Line(r, route, "hover")
    end
    if only ~= "hover" then Page.Marks(b, route) end
    if only ~= "hover" and type(b.pick) == "table" then Page.Pick(b, b.pick, b.pickEdge, route, picked, keyOf(b)) end
end

-- The line round hover wash s, share of the way lit.
local lines = setmetatable({}, WEAK)

function Page.Edge(s, share)
    local e = lines[s]
    if share <= 0 then
        if e then K.PaintStrips(e, K.values.lit, false) end
        return
    end
    local host = s:GetParent()
    if not e then
        e = K.Strips(host, "BORDER", 2)
        lines[s] = e
    end
    K.LayStrips(e, s, px(host, 2))
    local v = K.values.lit
    K.PaintStrips(e, { color = v.color, alpha = v.alpha * share }, true)
end

function Page.EdgeOf(s) return lines[s] end

-- == Behind a page ==

local grounds = setmetatable({}, WEAK)              -- window -> its pieces

function Page.Of(f) return grounds[f] end

local PIECES = { foot = 0, left = 0, right = 0, dots = 0, footLine = 1, leftLine = 1, rightLine = 1 }

local function groundOf(f, route)
    local o = grounds[f]
    if not o then
        o = {}
        for key, sub in pairs(PIECES) do
            o[key] = Render.Solid(f, "BACKGROUND", Render.GROUND.tint + sub)
            o[key]:Hide()
        end
        o.dots:SetTexture(ns.Media.COMIC.corner)
        o.step = {}
        grounds[f] = o
    end
    for key in pairs(PIECES) do K.own[o[key]] = route end
    return o
end

local function stand(t, v, on)
    local a = K.Shown(v)
    if on and a > 0 then Render.Paint(t, v.color, a) end
    Passage.Frame(t, on and a > 0)
end

-- A dividing line at the side of pane that p1 and p2 name.
local function divide(line, pane, p1, p2, a, b, wide)
    line:ClearAllPoints()
    line:SetPoint("TOP" .. p1, pane, "TOP" .. p2, 0, 0)
    line:SetPoint("BOTTOM" .. a, pane, "BOTTOM" .. b, 0, 0)
    line:SetWidth(wide)
end

-- Side pane p with its foot y units over where Daylight UI has it, clear of the foot strip. A click piece laid over a pane's button
-- keeps it still in a fight.
local lifted = setmetatable({}, WEAK)               -- pane -> how far it is lifted

local function lift(p, y, route)
    if (lifted[p] or 0) == y then return end
    if InCombatLockdown() then return K.Owe() end
    lifted[p] = y
    K.KeepSpot(p, route)
    K.Mark(p, "lift", route, function() lifted[p] = nil end)
    for i = 1, p:GetNumPoints() do
        local at, to, on, x = p:GetPoint(i)
        if at:find("BOTTOM") then p:SetPoint(at, to, on, x, y) end
    end
end

-- The ground's pieces with the foot strip high units tall.
local function place(f, o, high)
    local at, inside, line = o.at, o.inside, o.line
    local low = high > 0 and high + line or inside
    o.high = high
    for _, p in ipairs(at.raise or {}) do lift(p, high, o.route) end
    if high > 0 then
        o.foot:ClearAllPoints()
        o.foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", inside, inside)
        o.foot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inside, inside)
        o.foot:SetHeight(math.max(1, high - inside))
        o.footLine:ClearAllPoints()
        o.footLine:SetPoint("BOTTOMLEFT", o.foot, "TOPLEFT", 0, 0)
        o.footLine:SetPoint("BOTTOMRIGHT", o.foot, "TOPRIGHT", 0, 0)
        o.footLine:SetHeight(line)
    end
    if at.left then
        o.left:ClearAllPoints()
        o.left:SetPoint("TOPLEFT", f, "TOPLEFT", inside, -AT.top)
        o.left:SetPoint("BOTTOMRIGHT", at.left, "BOTTOMRIGHT", 0, low - (lifted[at.left] or 0))
        divide(o.leftLine, o.left, "LEFT", "RIGHT", "LEFT", "RIGHT", line)
    end
    if at.right then
        o.right:ClearAllPoints()
        o.right:SetPoint("TOPRIGHT", f, "TOPRIGHT", -inside, -AT.top)
        o.right:SetPoint("BOTTOMLEFT", at.right, "BOTTOMLEFT", 0, low - (at.lift or lifted[at.right] or 0))
        divide(o.rightLine, o.right, "RIGHT", "LEFT", "RIGHT", "LEFT", line)
    end
    o.dots:ClearAllPoints()
    if at.right then
        o.dots:SetPoint("BOTTOMRIGHT", o.rightLine, "BOTTOMLEFT", 0, 0)
    else
        o.dots:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inside, low)
    end
    o.dots:SetSize(AT.dots, AT.dots)
end

-- The ground of window f on route. at: foot, how high the foot strip is; left and right, the side panes' frames, which end at the window's
-- foot (right: lift units over it). A strip that takes another height glides to it.
function Page.Ground(f, route, at)
    local o, v = groundOf(f, route), K.values
    local foot = at.foot or 0
    local glides = o.high ~= nil and f:IsVisible()
    o.at = { left = at.left or o.at and o.at.left, right = at.right or nil, lift = at.lift, raise = at.raise }
    o.route = route
    o.inside, o.line = K.Inside(f), px(f, v.stroke.size)
    Passage.Forget(o.step)
    if glides and o.high ~= foot then
        local from = o.high
        o.step = {}
        place(f, o, from)
        Passage.Light(o.step, true, function(_, k) place(f, o, from + (foot - from) * k) end)
    else
        place(f, o, foot)
    end
    stand(o.foot, v.strip, foot > 0)
    stand(o.footLine, v.stroke, foot > 0)
    stand(o.left, v.side, at.left ~= nil)
    stand(o.leftLine, v.stroke, at.left ~= nil)
    stand(o.right, v.side, at.right ~= nil)
    stand(o.rightLine, v.stroke, at.right ~= nil)
    if o.beside ~= at.right then
        if o.beside ~= nil or at.right then Passage.In(o.dots) end
        o.beside = at.right
    end
    stand(o.dots, v.stage, true)
end

-- What stands behind each window's open page: STAND[id](f, n), n its namespace. Daylight UI's footers are AT.foot units high.
local STAND = {}

function STAND.craft(f, n)
    if f.current ~= "recipes" then return {} end
    return { foot = AT.foot, left = n.List.pane }
end

local BOOK = { spells = "Spells", training = "Training", talents = "Talents" }

function STAND.book(f, n)
    local at = BOOK[f.current]
    return { foot = at and n[at] and n[at].FOOT or 0 }
end

function STAND.guild(f, n)
    local roster = f.current == "roster"
    local foot = roster and n.Roster.hasFooter and AT.foot or 0
    local card = roster and n.Window.side.roster and n.Card.frame or nil
    return { foot = foot, left = n.Clubs.frame, right = card, raise = { n.Clubs.frame, n.Card.frame } }
end

function STAND.social(f, n)
    local page = f.current == "friends" and n.Friends.page or f.current == "allies" and n.Allies.page or nil
    local d = page and page.detail
    if not (d and d:IsOpen()) then return {} end
    return { right = d.frame, lift = n.Detail.REST }
end

function STAND.bank(f, n) return { foot = n.Window.EDGE + n.Window.FOOTER + n.Window.GAP / 2 } end
STAND.viewer = STAND.bank
function STAND.npc() return { foot = AT.foot } end

-- Retail's group finder: the list of its pages, and the card or the filters beside the open one.
function STAND.other(f, n)
    local p = f.pages[f.current]
    local side = p and (p.side == "filter" and p.panel or p.card)
    return { left = n.rail, right = type(side) == "table" and side:IsShown() and side or nil }
end

-- The words on the foot strip: FEET[id](f, n) gives each its role, and what lays the strip again at their new widths. Button words have a face
-- of their own.
local FEET = {}

function FEET.craft(_, n)
    local row = n.Spells.row
    return { [row and row.label or false] = "foot" }, n.Spells.Fill
end

function FEET.book(f, n)
    local p = type(f.pages) == "table" and f.pages[f.current]
    if type(p) ~= "table" then return {} end
    if f.current == "spells" then
        return { [p.switch and p.switch.text or false] = "foot", [p.passives and p.passives.text or false] = "foot" }
    elseif f.current == "training" then
        return { [p.totalLabel or false] = "foot", [p.total or false] = "foot" }
    elseif f.current == "talents" and type(p.foot) == "table" then
        return { [p.foot.left or false] = "footCount", [p.foot.label or false] = "foot", [p.foot.split or false] = "foot" },
            function() n.Talents.FitFoot(p) end
    end
    return {}
end

function FEET.bank(f) return { [f.free or false] = "foot", [f.money or false] = "foot" } end
FEET.viewer = FEET.bank

-- The vendor's money and what its shelf costs besides stand side by side, on the strip or in the header.
function FEET.npc(f) return { [f.money or false] = "foot", [f.wallet or false] = "foot" } end

local function feet(f, id, n)
    if not FEET[id] then return end
    local roles, lay = FEET[id](f, n)
    if Text.Roles(roles) and lay then K.Quietly(DW.Guard, lay) end
end

-- Daylight UI shows a page it filled before without filling it again, so each page of a window is heard as it shows.
local function hear(f, o)
    for _, p in pairs(type(f.pages) == "table" and f.pages or {}) do
        if not o.seen[p] then
            o.seen[p] = true
            p:HookScript("OnShow", function()
                if K.On() and not K.Quiet() then Page.Relay(f) end
            end)
        end
    end
end

-- Window f, id's, with its open page's ground on route.
function Page.Stand(f, id, route, n)
    if not (STAND[id] and K.Wanted(id)) then return end
    local o = stood[f]
    if not o then
        o = { seen = setmetatable({}, WEAK) }
        stood[f] = o
    end
    o.id, o.route, o.n = id, route, n
    hear(f, o)
    if not titles[f] then return end
    if o.page ~= f.current or id == "npc" then
        o.page = f.current
        Page.Relay(f)
    end
    if id == "guild" then Page.Guild(f, n, route) end
    feet(f, id, n)
    Page.Ground(f, route, STAND[id](f, n))
end

-- The rule over a footer, or between a page's sides: the ground has its own line there. In any other window it is an overlay in layer, laid by lay.
function Page.Rule(line, route, layer, lay)
    if Page.Drawn(line) then return K.Hide(line, route) end
    K.Overlay(line, layer, lay, route)
end
