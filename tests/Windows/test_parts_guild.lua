local stub = require("stub")
local R = require("reach")
local GW = require("guildworld")
local L = require("parts_lists")
require("former_look").Use()

-- The Guild window's parts (docs/tasks/p3-parts-social.yaml): tabs, the communities column, the
-- roster's tools, rows, pick and footer, the member card, and the chat, news and info pages.

local NEWS = { { isHeader = true, weekday = 1, day = 3, month = 4 }, { newsType = 2, who = "Aldric", what = "Onyxia" },
    { newsType = 2, who = "Ysella", what = "Ragnaros" } }

local function load(on, spec)
    spec = spec or {}
    spec.news = spec.news or NEWS
    spec.log = spec.log or { { "join", "Brannoc", nil, nil, 0, 0, 1, 2 } }
    spec.chat = spec.chat or { [1] = { { who = "Aldric", text = "Evening" } } }
    local DUI, ns = R.load(GW.world(spec))
    L.ns = ns
    GW.ClubsLoad()
    if on then R.set(ns, "enabled", true) end
    return DUI, ns
end

local function open(id)
    if not (stub.guild.Window.frame and stub.guild.Window.frame:IsShown()) then GW.Toggle() end
    L.frame(30)
    local n = stub.guild
    if id then
        stub.Key(function() n.Window.ShowTab(id, true) end)
        L.frame(30)
    end
    return n, n.Window.frame
end

local function rowOf(n, name)
    for _, b in pairs(n.Roster.page.table.shown) do
        if b.data and b.data.kind == "member" and b.data.r.name == name then return b end
    end
end

local function click(b, button) b:GetScript("OnClick")(b, button or "LeftButton") end

-- A roster row in the picked look: the wash, and PinnoUI's edge riding it.
local function picked(ns, b, what)
    local accent = R.classColor(ns)
    L.paints(b.pick, accent, 0.21, what .. ": wash")
    local e = ns.Windows.RowEdge(b)
    L.paints(e, accent, 1, what .. ": edge")
    T.near(e:GetWidth(), L.px(b, 3), 1e-6, what .. ": edge 3 px")
    local _, rel = e:GetPoint(1)
    T.eq(rel, b.pick, what .. ": the edge rides the wash")
end

local function sendsNothing() L.sendsNothing(GW.state.calls) end

T.test("parts guild: the roster's headings, rows, hover and pick", function()
    local _, ns = load(true)
    local n = open("roster")
    local t = n.Roster.page.table
    local heads = 0
    for _, b in pairs(t.shown) do
        if b.kind == "sec" then
            heads = heads + 1
            L.section(ns, b, "heading")
        end
    end
    T.truthy(heads >= 1, "fixture: a heading")
    L.section(ns, { line = t.head.rule }, "the columns")
    local b = rowOf(n, "Brannoc")
    L.hovers(ns, b, b.hi, "a member")
    click(b)
    L.frame(30)
    b = rowOf(n, "Brannoc")
    picked(ns, b, "the picked member")
    local other = rowOf(n, "Ysella")
    T.falsy(ns.Windows.RowEdge(other) and ns.Windows.RowEdge(other):IsShown(), "no edge on another")
    click(other)
    L.frame(30)
    picked(ns, rowOf(n, "Ysella"), "the next pick")
    b = rowOf(n, "Brannoc")
    T.eq(b.pick:IsShown(), false, "off the first")
    T.falsy(ns.Windows.RowEdge(b):IsShown(), "and its edge")
    T.near(R.vc(b.pick)[4], 0.16, 1e-6, "whose wash is Daylight UI's again")
    sendsNothing()
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts guild: status, class, rank and note colors stay Daylight UI's", function()
    local _, ns = load()
    local n = open("roster")
    local function read()
        local out = {}
        for i, b in pairs(n.Roster.page.table.shown) do
            if b.kind == "member" then
                out[i] = { b.name:GetText(), { b.name:GetTextColor() }, R.vc(b.dot), b.rank:GetText(), { b.rank:GetTextColor() },
                    { b.zone:GetTextColor() }, b.note:GetText(), { b.note:GetTextColor() }, { b.level:GetTextColor() } }
            end
        end
        return out
    end
    local before = read()
    R.set(ns, "enabled", true)
    T.deq(read(), before)
end)

T.test("parts guild: a sort and a scroll keep the look on the picked member alone", function()
    local members = {}
    for i = 1, 80 do
        members[i] = { id = i, name = ("Member%02d"):format(i), class = "MAGE", level = 1 + i % 60, zone = "Ironforge", rank = i == 1 and 2 or 4,
            isSelf = i == 1 }
    end
    local _, ns = load(true, { members = members })
    local n = open("roster")
    local t = n.Roster.page.table
    n.Roster.Sort("name", false)
    L.frame(30)
    click(rowOf(n, "Member03"))
    L.frame(30)
    picked(ns, rowOf(n, "Member03"), "picked")
    local function edges()
        local shown = {}
        for _, b in pairs(t.shown) do
            local e = ns.Windows.RowEdge(b)
            if e and e:IsShown() then shown[#shown + 1] = b.data.r.name end
        end
        return table.concat(shown, ",")
    end
    t:Scroll(800)
    T.isnil(rowOf(n, "Member03"), "fixture: scrolled away")
    T.eq(edges(), "", "its frame went to another member")
    t:Scroll(0)
    T.eq(edges(), "Member03", "and back")
    picked(ns, rowOf(n, "Member03"), "scrolled back")
    n.Roster.Sort("name", true)
    L.frame(30)
    t:Scroll(1e6)
    T.eq(edges(), "Member03", "sorted the other way")
    R.noErrors()
end)

T.test("parts guild: search, chips and the footer, which still filter", function()
    local _, ns = load(true)
    local n = open("roster")
    local page = n.Roster.page
    L.search(ns, page.search, "search")
    page.search:SetText("ysella")
    L.frame(2)
    T.truthy(rowOf(n, "Ysella"), "found")
    T.isnil(rowOf(n, "Brannoc"), "filtered")
    page.search:SetText("")
    L.frame(2)
    local chip = page.chips.byId.online
    T.eq(chip.bg:IsShown(), false, "Daylight UI's chip hidden")
    chip:Click()
    L.frame(30)
    L.paints(ns.Windows.Chip(chip).wash, R.classColor(ns), 0.18, "the picked chip's fill")
    T.falsy(ns.Windows.Chip(chip).seal.top:IsShown(), "one of a set has no box")
    T.eq(n.Roster.state.filter, "online")
    T.eq(page.footer.frame.line:IsShown(), false)
    L.paints(ns.Windows.Overlay(page.footer.frame.line), R.classColor(ns), 0.30, "footer rule")
    for i = 1, 2 do L.button(ns, page.footer.buttons[i], "footer button " .. i) end
    sendsNothing()
    R.noErrors()
end)

T.test("parts guild: the member card's ground, edge, rule, notes and buttons", function()
    local _, ns = load(true)
    local n = open("roster")
    click(rowOf(n, "Brannoc"))
    L.frame(30)
    local f = n.Card.frame
    T.truthy(f:IsVisible(), "fixture: the card")
    local g = ns.Windows.Ground(f)
    L.paints(g, ns.Palette.Of(ns.Style.Hex("1b1c21")), 1, "ground")
    T.eq(g:GetParent(), f, "the card's own texture")
    T.eq((g:GetDrawLayer()), "BACKGROUND")
    L.section(ns, { line = f.split }, "the split")
    L.paints(ns.Windows.Overlay(f.rule), R.classColor(ns), 0.40, "side edge")
    T.near(ns.Windows.Overlay(f.rule):GetWidth(), L.px(f, 1), 1e-6, "1 px")
    for _, k in ipairs({ "rankMenu", "whisper", "invite", "remove" }) do L.button(ns, f[k], k) end
    T.eq(f.note.box.bg:IsShown(), false, "the note's own housing hidden")
    T.truthy(ns.Windows.Field(f.note.box):IsShown())
    T.eq(f.note.Value(), "", "fixture: Brannoc has no note")
    T.eq(f.rankMenu.text:GetText(), "Veteran")
    sendsNothing()
    R.noErrors()
end)

T.test("parts guild: the tabs, the message of the day and the communities column", function()
    local _, ns = load(true, { clubs = { { id = 5, name = "Fishing Club" } } })
    local n, f = open("roster")
    GW.Motd("Raid on Thursday.")
    L.frame(30)
    for _, b in ipairs(f.tabs) do if b.picked then L.tab(ns, b, "the open page") end end
    T.eq(f.motd:IsShown(), true, "fixture: a message")
    L.paints(ns.Windows.Overlay(f.motd.back), ns.Palette.Of(ns.Style.Hex("1b1c21")), 1, "message ground")
    L.paints(ns.Windows.Overlay(f.motd.edge), R.classColor(ns), 1, "message edge")
    local guild, club = n.Clubs.Line("guild"), n.Clubs.Line("club:5")
    L.picked(ns, guild, "your guild")
    L.hovers(ns, club, club.hi, "a community")

    -- Daylight UI fills the column from its own events past the hooked function.

    GW.Unread(5, 1, true)
    L.frame(3)
    L.picked(ns, n.Clubs.Line("guild"), "after an unread mark")
    R.noErrors()
end)

T.test("parts guild: an unread mark keeps the look on a column that was open before it", function()
    local _, ns = load(false, { clubs = { { id = 5, name = "Fishing Club" } } })
    local n = open("roster")
    R.set(ns, "enabled", true)
    L.picked(ns, n.Clubs.Line("guild"), "your guild")
    GW.Unread(5, 1, true)
    L.frame(3)
    L.picked(ns, n.Clubs.Line("guild"), "after an unread mark")
    local club = n.Clubs.Line("club:5")
    L.hovers(ns, club, club.hi, "a community")
    R.noErrors()
end)

T.test("parts guild: the chat's chips, box and Send; news; info", function()
    local _, ns = load(true)
    local n = open("chat")
    local page = n.Chat.page
    T.truthy(#page.chips.list >= 2, "fixture: two channels")
    for _, b in ipairs(page.chips.list) do T.eq(b.bg:IsShown(), false, "a channel's chip") end
    L.button(ns, page.send, "Send")
    L.search(ns, page.box, "the typing box")
    open("news")
    local days, hovered = 0, false
    for _, b in pairs(n.News.page.table.shown) do
        if b.kind == "day" then
            days = days + 1
            L.section(ns, b, "a day")
        elseif b.kind == "news" and not hovered then
            hovered = true
            L.hovers(ns, b, b.hi, "a news line")
        end
    end
    T.truthy(days >= 1 and hovered, "fixture: news")
    L.button(ns, n.News.page.filterButton, "Filter")
    stub.Key(function() n.Window.ShowTab("info", true) end)
    L.frame(30)
    local stack = n.Info.page.stack
    T.eq(#L.sections(stack), 3, "fixture: three sections")
    for _, s in ipairs(L.sections(stack)) do L.section(ns, s, "section") end
    for _, p in ipairs(stack.pieces) do
        for _, b in ipairs(p.tiles or {}) do
            T.eq(DaylightUI.Style.GetShell(b):IsShown(), false, "Daylight UI's tile hidden")
            local o = ns.Windows.Plate(b)
            L.paints(o.well, ns.Style.Hex("77757a"), 0.10, "tile")
            L.paints(o.edges.left, R.classColor(ns), 0.18, "tile border")
        end
    end
    sendsNothing()
    R.noErrors()
end)

T.test("parts guild: a pick and the footer keep the look in a fight, and after it", function()
    local _, ns = load(true)
    local n = open("roster")
    local page = n.Roster.page
    T.truthy(page:IsVisible(), "fixture: open")
    stub.EnterCombat()
    click(rowOf(n, "Brannoc"))
    L.frame(30)
    picked(ns, rowOf(n, "Brannoc"), "picked in the fight")
    T.eq(page.footer.buttons[2].off, true, "fixture: Guild Control waits for the fight's end")
    L.button(ns, page.footer.buttons[2], "Guild Control, off")
    stub.LeaveCombat()
    L.frame(30)
    T.falsy(page.footer.buttons[2].off, "fixture: on again")
    L.button(ns, page.footer.buttons[2], "Guild Control, on")
    picked(ns, rowOf(n, "Brannoc"), "after it")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts guild: every setting reaches the open roster at once", function()
    local _, ns = load(true)
    local n = open("roster")
    click(rowOf(n, "Brannoc"))
    L.frame(30)
    local b, f = rowOf(n, "Brannoc"), n.Card.frame
    R.set(ns, "washAlpha", 1)
    T.near(R.vc(b.pick)[4], 1, 1e-6, "wash at 100")
    R.set(ns, "washAlpha", 0)
    T.near(R.vc(b.pick)[4], 0, 1e-6, "wash at 0")
    R.set(ns, "washSize", 6)
    T.near(ns.Windows.RowEdge(b):GetWidth(), L.px(b, 6), 1e-6, "edge 6 px")
    R.set(ns, "sideAlpha", 0)
    T.falsy(ns.Windows.Ground(f):IsShown(), "card at 0")
    R.set(ns, "sideAlpha", 1)
    T.near(R.vc(ns.Windows.Ground(f))[4], 1, 1e-6, "card at 100")
    R.set(ns, "sectionSize", 4)
    T.near(ns.Windows.Overlay(f.rule):GetWidth(), L.px(f, 4), 1e-6, "side edge 4 px")
    R.set(ns, "sectionAlpha", 0)
    T.falsy(ns.Windows.Overlay(f.split):IsShown(), "split at 0")
    R.set(ns, "buttonAlpha", 0)
    T.falsy(L.housing(f.whisper).well:IsShown(), "button at 0")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts guild: a page hidden during a change takes it when its tab is clicked", function()
    local _, ns = load(true)
    local n = open("info")
    open("roster")
    R.set(ns, "sectionAlpha", 0.9)
    stub.Key(function() n.Window.ShowTab("info", true) end)
    L.frame(30)
    local s = L.sections(n.Info.page.stack)[1]
    T.near(R.vc(ns.Windows.Overlay(s.line))[4], 0.9, 1e-6)
    R.noErrors()
end)

T.test("parts guild: another window's table wears the look, and stays when the guild's switch goes off", function()
    local DUI, ns = load(true)
    open("roster")
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(400, 300)
    local t = DUI.Win.Parts.Table(host, { head = { { id = "name", text = "Name", fill = true } } })
    t:SetRows({ { kind = "line" }, { kind = "line" } })
    t:Pick(1)
    local b = t:Row(1)
    R.set(ns, "guildOn", false)
    T.near(R.vc(b.pick)[4], 0.21, 1e-6, "its pick")
    L.hovers(ns, b, b.hi, "its hover")
    T.eq(t.head.rule:IsShown(), false, "its column rule")
    T.truthy(ns.Windows.RowEdge(b):IsShown(), "its edge")
    R.set(ns, "otherOn", false)
    T.near(R.vc(b.pick)[4], 0.16, 1e-6, "Everything else off: Daylight UI's pick")
    T.eq(t.head.rule:IsShown(), true, "its column rule")
    T.falsy(ns.Windows.RowEdge(b):IsShown(), "no edge")
    R.noErrors()
end)

for _, id in ipairs({ "roster", "chat", "news", "info" }) do
    T.test("parts guild: the " .. id .. " page goes back as found", function()
        local _, ns = load()
        local n, f = open(id)
        if id == "roster" then click(rowOf(n, "Brannoc")) end
        L.gives(ns, "guild", f, id)
    end)
end

-- With the JIT off, 500 members, Daylight UI's own work and the dressed work (measured 2026-12-21): a draw
-- 177200 and 225900, the first pick (which dresses the card) 229200 and 418000
-- (2026-12-28, with the comic look's print and typing boxes), a scroll 123000 and 136300
-- (2026-12-28, with the window words' font heard at each write).
local BUDGET = { draw = 250000, pick = 439000, scroll = 140900 }

T.test("parts guild: 500 members draw, pick and scroll within their budgets", function()
    local members = {}
    for i = 1, 500 do
        members[i] = { id = i, name = ("Member%03d"):format(i), class = i % 2 == 0 and "MAGE" or "PRIEST", level = 1 + i % 60,
            zone = "Ironforge", rank = i == 1 and 2 or 4, isSelf = i == 1, note = "note " .. i,
            presence = i > 250 and "Offline" or nil, off = i > 250 and { 0, 0, 1, 2 } or nil }
    end
    local function measure(on)
        load(on, { members = members })
        local n = open("roster")
        local t = n.Roster.page.table
        T.truthy(#t.rows >= 250, "fixture: 250 rows and more")
        local out = { draw = L.count(function() n.Roster.Render(true) end) }
        local b = rowOf(n, t.rows[5].r.name)
        out.pick = L.count(function() click(b) end)
        L.frame(30)
        out.scroll = L.count(function() t:Scroll(200) end)
        R.noErrors()
        return out
    end
    local a, b = measure(false), measure(true)
    for _, k in ipairs({ "draw", "pick", "scroll" }) do
        print(("    500 members: a %s %d off, %d dressed"):format(k, a[k], b[k]))
        T.truthy(b[k] <= BUDGET[k], k .. " within " .. BUDGET[k] .. ": " .. b[k])
    end
end)
