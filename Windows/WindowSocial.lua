-- The Guild and Social windows on the shared window look (docs/tasks/p3-parts-social.yaml), each behind
-- its own switch: the guild's roster, chat, news and info pages, its communities column and the member
-- card; the friends, recent allies, requests and raid pages and the card beside a list. The builders,
-- the hooks and the give-back are WindowLists.lua's and Windows.lua's (Windows.Kit); this file says
-- which piece takes which part.
--
-- Each page has one route (Daylight.Windows.Lists):
--   ghead     the Guild window's tabs, message of the day and rename line
--   gclubs    the communities column
--   gtools    over and under the roster: search, chips, the "since you last looked" line, the footer
--   groster   the roster's rows, headings and picked row
--   gcard     the member card
--   gchat     channel chips, typing box, Send
--   gnews     day rules and rows
--   ginfo     value tiles, section rules
--   shead     the Social window's tabs
--   sfriends  search, chips, headings, rows, the picked row;  sallies the same for recent allies
--   sfcard    the card beside the friends;  sacard beside the allies;  sfback a friend's friends
--   sfturn    the card turned back from a friend's friends
--   srequests rows and their buttons
--   sraid     group cards, member rows, saved instances, Convert to raid
-- Daylight UI keeps every name, status dot, class, rank, role and online color, note, count and click.
-- Nothing here invites, whispers, promotes, removes or writes a note.

local _, ns = ...
if not ns.ready then return end

local Daylight, Render, Geometry = ns.Daylight, ns.Render, ns.Geometry
local K = ns.Windows.Kit
local own = K.own
local shell = Daylight.Windows.Quests.Shell
local WEAK = { __mode = "k" }

local EDGES = { "top", "bottom", "left", "right" }

local function wants(only, group) return not only or only == group end

-- == Places for an overlay ==

local function fill(t, piece)
    t:ClearAllPoints()
    t:SetAllPoints(piece)
end

-- A vertical edge v.size px wide on piece's left side, or down the whole left side of its parent.
local function leftEdge(t, piece, v)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", piece, "TOPLEFT", 0, 0)
    t:SetPoint("BOTTOMLEFT", piece, "BOTTOMLEFT", 0, 0)
    t:SetWidth(Geometry.Px(piece:GetParent(), v.size or 1))
end

local function paneLeft(t, piece, v) leftEdge(t, piece:GetParent(), v) end

local function paneRight(t, piece, v)
    local f = piece:GetParent()
    t:ClearAllPoints()
    t:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    t:SetWidth(Geometry.Px(f, v.size or 1))
end

-- == Parts ==

-- A heading's or a title's rule. One Daylight UI hides (a card's line with no title) stays hidden.
-- inDrawn: whether its window is built to its drawing, where the caller knows.
local function rule(line, route, only, inDrawn)
    if not wants(only, "section") or type(line) ~= "table" then return end
    if inDrawn == nil then inDrawn = K.Page.Drawn(line) end
    K.Overlay(line, inDrawn and "inkRule" or "section", K.TopRule, route)
    local h, t = K.held[line], ns.Windows.Overlay(line)
    if h and t and not h.want then t:Hide() end
end

local function card(piece, route, only)
    if wants(only, "card") then K.Overlay(piece, "side", fill, route) end
end

-- The member card has no background of Daylight UI's, so its ground is a new texture of its own.
local grounds = setmetatable({}, WEAK)              -- frame -> PenUltimate UI's ground on it

local function ground(f, route, only)
    if not wants(only, "card") then return end
    local t = grounds[f]
    if not t then
        t = Render.Solid(f, "BACKGROUND", 0)
        t:SetAllPoints(f)
        grounds[f] = t
    end
    own[t] = route
    K.OwnPaint(t, K.values.side)
end

-- A value tile (Widgets.Tile): Daylight UI's shell hidden under the item tile's fill and border.
local plates = setmetatable({}, WEAK)               -- tile -> { well, edges }

local function plate(b, route, only)
    local s = wants(only, "tile") and shell(b)
    if not s then return end
    local o = plates[b]
    if not o then
        o = { well = Render.Solid(b, "BACKGROUND", 0), edges = K.Strips(b, "BORDER", 0) }
        o.well:SetAllPoints(b)
        plates[b] = o
    end
    own[o.well] = route
    for _, k in ipairs(EDGES) do own[o.edges[k]] = route end
    local hid = K.Hide(s, route)
    local v = K.values
    local px = v.tileEdge.size or 0
    if px > 0 then K.LayStrips(o.edges, b, Geometry.Px(b, px)) end
    K.PaintStrips(o.edges, v.tileEdge, hid and px > 0)
    if hid then K.OwnPaint(o.well, v.tile) else o.well:Hide() end
end

-- == Rows ==
--
-- These windows' own rows (the roster's, a friend's, a request's, a raid member's) have a Stack line's
-- hover wash, and most its pick wash and edge, but keep the picked state elsewhere. Each is handed to
-- the line builder (Kit.Line) as a record of those pieces. A roster row has no edge of its own, so
-- PenUltimate UI's rides its wash, made at the row's first pick.

local records = setmetatable({}, WEAK)              -- row -> its record

local function recordOf(b, picked)
    local r = records[b]
    if not r then
        r = { hi = b.hi, pick = b.pick, pickEdge = b.pickEdge, lineSpec = {},
            GetEffectiveScale = function() return b:GetEffectiveScale() end, GetParent = function() return b:GetParent() end }
        records[b] = r
    end
    if picked and not r.made and type(b.pick) == "table" and type(b.pickEdge) ~= "table" then
        local e = Render.Solid(b, "BORDER", 1)
        e:SetPoint("TOPLEFT", b.pick, "TOPLEFT", 0, 0)
        e:SetPoint("BOTTOMLEFT", b.pick, "BOTTOMLEFT", 0, 0)
        e:Hide()
        r.pickEdge, r.made = e, e
    end
    return r
end

-- inDrawn: whether its window is built to its drawing, where the caller knows.
local function row(b, route, only, picked, inDrawn)
    if type(b.hi) ~= "table" or not (wants(only, "tile") or only == "hover") then return end
    if inDrawn == nil then inDrawn = K.Page.Drawn(b) end
    if inDrawn then return K.Page.Row(b, route, only, picked == true) end
    local r = recordOf(b, picked)
    r.lineSpec.picked = picked == true
    if r.made then own[r.made] = route end
    K.Line(r, route, only)
    if not r.made or only == "hover" then return end
    if picked then K.ShowOwn(r.made) else r.made:Hide() end
end

K.Row = row

-- A Parts.Table's rows in view. The table hands its frames to other rows as it scrolls, sorts or
-- resizes, each time through its own Draw, which is heard on that table alone.
-- drew: Daylight UI has just drawn it, and a row it did not fill again is still dressed. It fills a row
-- again when the row left the view, or its place, data or the table's gen changed (Windows/Parts.lua 1649).
local dressed = setmetatable({}, WEAK)              -- row -> what it showed when dressed: { data, gen, index, picked, pass }
local passes = setmetatable({}, WEAK)               -- table -> how many times its rows were gone through

local function dressTable(t, route, only, drew)
    local last, inDrawn = passes[t] or 0, K.Page.Drawn(t.head.rule)
    if not (drew and last > 0) then rule(t.head.rule, route, only, inDrawn) end
    if not only then passes[t] = last + 1 end
    for i, b in pairs(t.shown) do
        local picked, d = t.picked == i, dressed[b]
        if drew and d and d.pass == last and d.index == i and d.data == b.data and d.gen == b.gen and d.picked == picked then
            d.pass = last + 1
        else
            if b.label and b.fold and wants(only, "section") and inDrawn then K.Page.Section(b, route) end
            rule(b.line, route, only, inDrawn)
            row(b, route, only, picked, inDrawn)
            if not only then
                d = d or {}
                dressed[b], d.data, d.gen, d.index, d.picked, d.pass = d, b.data, b.gen, i, picked, last + 1
            end
        end
    end
end

local drawn = setmetatable({}, WEAK)                -- table -> true once its Draw is heard

local function watchTable(t, route)
    if drawn[t] then return end
    drawn[t] = K.HookOnce(t, "Draw", function()
        if K.Quiet() or not K.Running(route) then return end
        if not K.Checked() then return K.Queue() end
        K.Again(dressTable, t, route, nil, true)
        K.Settle()
    end)
end

-- Daylight UI redraws some lists through a function it kept by value before the page's hook was made: the
-- guild's column (Guild/Clubs.lua 299), and a friends' or allies' heading as it folds (Social/Friends.lua
-- 471, Social/Allies.lua 208-211). Each is heard on the list's own End, from its page's first dressing.
local ended = setmetatable({}, WEAK)                -- stack -> true once its End is heard

local function watchEnd(stack, route, f, a, b)
    if ended[stack] then return end
    ended[stack] = K.HookOnce(stack, "End", function()
        if K.Quiet() or not K.Running(route) then return end
        if not K.Checked() then return K.Queue() end
        K.Again(f, a, b)
        K.Settle()
    end)
end

-- A list of the Social window's: headings, saved lines, and its own rows (Lfg/Rows.lua), whose pick is
-- in their spec.
local pickedRow = setmetatable({}, WEAK)            -- stack -> its row dressed as picked

local function isPicked(b)
    local s = b.spec
    return type(s) == "table" and s.picked == true
end

local function dressList(page, route, only)
    local inDrawn = K.Page.Drawn(page.stack.pieces[1])
    K.DressParts(page, route, only)
    if not only then pickedRow[page.stack] = nil end
    for _, b in ipairs(page.stack.pieces) do
        if type(b.pickEdge) == "table" and type(b.spec) == "table" then
            local on = isPicked(b)
            if on then pickedRow[page.stack] = b end
            row(b, route, only, on, inDrawn)
        end
    end
end

-- A pick moves the look between two rows.
local function repick(page, route)
    local s = page.stack
    local was, now = pickedRow[s], nil
    for _, b in ipairs(s.pieces) do
        if isPicked(b) and type(b.pickEdge) == "table" then
            now = b
            break
        end
    end
    pickedRow[s] = now
    if was and was ~= now then row(was, route, "tile", isPicked(was)) end
    if now then row(now, route, "tile", true) end
end

-- The card beside a list (Social/Detail.lua): its ground, rules, and the round badge that holds a letter where
-- there is no class icon.
local function dressCard(d, route, only)
    local f = d.frame
    card(f.fill, route, only)
    if not K.Page.Drawn(f) then
        rule(f.rule, route, only, false)
        for _, r in ipairs(d.rows) do rule(r.rule, route, only, false) end
    end
    if wants(only, "tile") then K.Stand(f.avatar, route, K.Layer("wash")) end
end

K.Detail = dressCard

-- With its buttons.
local function dressDetail(d, route, only)
    dressCard(d, route, only)
    for _, b in ipairs(d.buttons) do K.DressButton(b, route, only) end
end

-- The communities column's two lists. The lower one is filled last.
local function dressClubs(f, only)
    K.DressParts({ stack = f.cards }, "gclubs", only)
    K.DressParts({ stack = f.footList }, "gclubs", only)
    for _, s in ipairs(not only and K.Page.Drawn(f) and { f.cards, f.footList } or {}) do
        for _, b in ipairs(s.pieces) do ns.WindowText.Role(b.text or b.name, "tab") end
    end
end

-- == The pages ==

local DRESS = {
    ghead = function(n, only)
        local f = n.Window.frame
        if wants(only, "tab") and type(f.tabs) == "table" then K.Tabs(f.tabs, "ghead", true) end
        local drawn = K.Page.Drawn(f)
        if not drawn then card(f.motd.back, "ghead", only) end
        if not drawn and wants(only, "tile") then K.Overlay(f.motd.edge, "edge", leftEdge, "ghead") end

        -- The rename line's own edge is a warning color, so it stays.

        card(f.alert.back, "ghead", only)
    end,
    gclubs = function(n, only)
        local f = n.Clubs.frame
        watchEnd(f.footList, "gclubs", dressClubs, f)
        if wants(only, "sideEdge") then K.Page.Rule(f.rule, "gclubs", "section", paneRight) end
        dressClubs(f, only)
    end,
    gtools = function(n, only)
        local page = n.Roster.page
        K.DressSearch(page.search, "gtools", only)
        K.DressChips(page.chips.list, "gtools", only)
        card(page.since.back, "gtools", only)
        K.Footer(page.footer, "gtools", only)
    end,
    groster = function(n, only)
        local t = n.Roster.page.table
        watchTable(t, "groster")
        dressTable(t, "groster", only)
    end,
    gcard = function(n, only)
        local f = n.Card.frame
        if wants(only, "sideEdge") then K.Page.Rule(f.rule, "gcard", "section", paneLeft) end
        if not K.Page.Drawn(f) then
            ground(f, "gcard", only)
            rule(f.split, "gcard", only)
        end
        for _, note in ipairs({ f.note, f.officer }) do K.DressSearch(note.box, "gcard", only) end
        if not only and K.Page.Drawn(f) then K.Page.Member(n, "gcard") end
        for _, b in ipairs({ f.rankMenu, f.whisper, f.invite, f.remove }) do K.DressButton(b, "gcard", only) end
    end,
    gchat = function(n, only)
        local page = n.Chat.page
        K.DressChips(page.chips.list, "gchat", only)
        K.DressSearch(page.box, "gchat", only)
        K.DressButton(page.send, "gchat", only)
    end,
    gnews = function(n, only)
        local page = n.News.page
        K.DressButton(page.filterButton, "gnews", only)
        watchTable(page.table, "gnews")
        dressTable(page.table, "gnews", only)
    end,
    ginfo = function(n, only)
        local page = n.Info.page
        K.DressParts(page, "ginfo", only)
        for _, p in ipairs(page.stack.pieces) do
            for _, b in ipairs(type(p.tiles) == "table" and p.tiles or {}) do plate(b, "ginfo", only) end
        end
    end,
    shead = function(n, only)
        local f = n.Window.frame
        if wants(only, "tab") and type(f.tabs) == "table" then K.Tabs(f.tabs, "shead", true) end
    end,
    sfcard = function(n, only)
        dressDetail(n.Friends.page.detail, "sfcard", only)
        if not only then K.Page.Card(n.Friends.page.detail, "sfcard", n.Friends.PaintDetail) end
    end,
    sacard = function(n, only)
        dressDetail(n.Allies.page.detail, "sacard", only)
        if not only then K.Page.Card(n.Allies.page.detail, "sacard", n.Allies.PaintDetail) end
    end,
    sfback = function(n, only)
        card(n.Friends.page.detail.back.fill, "sfback", only)
        K.DressChips(n.Friends.fof.chips, "sfback", only)
        dressList(n.Friends.fof, "sfback", only)
    end,
    srequests = function(n, only)
        for _, b in ipairs(n.Requests.page.stack.pieces) do
            row(b, "srequests", only)
            K.DressButton(b.accept, "srequests", only)
            K.DressButton(b.decline, "srequests", only)
        end
    end,
    sraid = function(n, only)
        local page = n.Raid.page
        for _, c in ipairs(page.cards) do
            card(c.bg, "sraid", only)

            -- The group a held member would drop into.

            if wants(only, "tile") then K.Stand(c.drop, "sraid", K.Layer("wash")) end
            for _, s in ipairs(c.slots) do row(s, "sraid", only) end
        end
        K.DressButton(page.convert, "sraid", only)
        K.DressParts(page, "sraid", only)
    end,
}

local function dressTools(page, route, only)
    K.DressSearch(page.search, route, only)
    K.DressChips(page.chips, route, only)
end

local LISTS = { sfriends = "Friends", sallies = "Allies" }

for route, at in pairs(LISTS) do
    DRESS[route] = function(n, only)
        local page = n[at].page
        watchEnd(page.stack, route, dressList, page, route)
        dressTools(page, route, only)
        dressList(page, route, only)
    end
end

-- The frame a route's pieces sit on, or nil while Daylight UI has not built it.
local function window(n) return n.Window.frame end
local function roster(n) return n.Roster.page end

local function cardBeside(at)
    return function(n)
        local d = n[at].page and n[at].page.detail
        return d and d.frame
    end
end

local PAGE = {
    ghead = window, gtools = roster, groster = roster, shead = window,
    gclubs = function(n) return n.Clubs.frame end,
    gcard = function(n) return n.Card.frame end,
    gchat = function(n) return n.Chat.page end,
    gnews = function(n) return n.News.page end,
    ginfo = function(n) return n.Info.page end,
    sfriends = function(n) return n.Friends.page end,
    sallies = function(n) return n.Allies.page end,
    sfcard = cardBeside("Friends"), sacard = cardBeside("Allies"),
    sfback = function(n) return n.Friends.fof and n.Friends.page.detail.back end,
    srequests = function(n) return n.Requests.page end,
    sraid = function(n) return n.Raid.page end,
}

-- == What a hook hears beyond its own page's dressing ==

-- The column's rows are dressed as its last list ends.
local function hearClubs(n)
    if not ended[n.Clubs.frame.footList] then K.Dress("gclubs", n) end
end

-- A list's rows are dressed as it ends, inside the page's Render.
local function hearList(route)
    return function(n)
        local page = n[LISTS[route]].page
        if not ended[page.stack] then return K.Dress(route, n) end
        dressTools(page, route)
    end
end

-- The roster's rows are dressed as its table draws them, inside Roster.Render; the pick comes after.
local function hearRoster(n)
    local t = n.Roster.page.table
    if not drawn[t] then return K.Dress("groster", n) end
    local b = t.picked and t.shown[t.picked]
    if b then row(b, "groster", "tile", true) end
end

-- A pick fills the card last: the rows follow it, and an open card is dressed.
local function hearCard(at, route, list)
    return function(n)
        if K.hooks[list] then repick(n[at].page, list) end
        if n[at].page.detail:IsOpen() then K.Dress(route, n) end
    end
end

local function hearHead(route, id)
    return function(n)
        K.Dress(route, n)
        K.Flush(id, true)
    end
end

K.Add("guild", {
    routes = { "ghead", "gclubs", "gtools", "groster", "gcard", "gchat", "gchatmore", "gnews", "ginfo" },
    head = "ghead", page = PAGE, dress = DRESS, helps = { gchatmore = "gchat" },
    hovers = { "gclubs", "groster", "gnews" },
    heard = { ghead = hearHead("ghead", "guild"), gclubs = hearClubs, groster = hearRoster,
        gchatmore = function(n) DRESS.gchat(n) end },
})
K.Add("social", {
    routes = { "shead", "sfriends", "sfcard", "sfturn", "sfback", "sallies", "sacard", "srequests", "sraid" },
    head = "shead", page = PAGE, dress = DRESS, helps = { sfturn = "sfcard" },
    hovers = { "sfriends", "sfback", "sallies", "srequests", "sraid" },
    heard = { shead = hearHead("shead", "social"), sfriends = hearList("sfriends"), sallies = hearList("sallies"),

        -- The card turned back to its front, which Daylight UI does not fill again.

        sfturn = function() K.Flush("social") end,
        sfcard = hearCard("Friends", "sfcard", "sfriends"),
        sacard = hearCard("Allies", "sacard", "sallies") },
})

-- PenUltimate UI's ground on the member card, a value tile's housing and a row's own pick edge, or nil. Read only.
function ns.Windows.Ground(f) return grounds[f] end
function ns.Windows.Plate(b) return plates[b] end
function ns.Windows.RowEdge(b) return records[b] and records[b].made end
