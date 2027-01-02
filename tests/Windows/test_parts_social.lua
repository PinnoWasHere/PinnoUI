local stub = require("stub")
local R = require("reach")
local SW = require("socialworld")
local L = require("parts_lists")
require("former_look").Use()

-- The Social window's parts (docs/tasks/p3-parts-social.yaml): tabs, the friends and allies lists with
-- the card beside them, a friend's friends, requests, and the raid page.

local function load(on, spec)
    local DUI, ns = R.load(SW.world(spec))
    L.ns = ns
    if on then R.set(ns, "enabled", true) end
    return DUI, ns
end

local function open(id)
    if not (stub.social.Window.frame and stub.social.Window.frame:IsShown()) then SW.Toggle(SW.TAB.Friends) end
    L.frame(30)
    local n = stub.social
    if id then
        stub.Key(function() n.Window.ShowTab(id, true) end)
        L.frame(30)
    end
    return n, n.Window.frame
end

local function rows(stack, kind) return L.pieces(stack, function(p) return p.spec ~= nil and p.spec.kind == kind end) end

local function friend(n, id)
    for _, b in ipairs(rows(n.Friends.page.stack, "friend")) do if b.spec.friend.id == id then return b end end
end

local function click(b, button) b:GetScript("OnClick")(b, button or "LeftButton") end
local function sendsNothing() L.sendsNothing(SW.state.calls) end

-- The card beside a list: ground, rules, and each button it shows.
local function detail(ns, d, what)
    local f = d.frame
    T.truthy(f:IsVisible(), "fixture: " .. what .. " open")
    T.eq(f.fill:IsShown(), false, what .. ": Daylight UI's fill hidden")
    L.paints(ns.Windows.Overlay(f.fill), ns.Palette.Of(ns.Style.Hex("1b1c21")), 1, what .. ": ground")
    L.section(ns, { line = f.rule }, what .. ": rule")
    local titled, plain = 0, 0
    for _, r in ipairs(d.rows) do
        local t = ns.Windows.Overlay(r.rule)
        T.eq(t:IsShown(), r.label:IsShown(), what .. ": a rule under each title alone")
        T.eq(r.rule:IsShown(), false, what .. ": Daylight UI's rule hidden")
        if r.label:IsShown() then titled = titled + 1 else plain = plain + 1 end
    end
    T.truthy(titled > 0 and plain > 0, "fixture: titled and plain lines")
    local n = 0
    for _, b in ipairs(d.buttons) do
        if b:IsShown() then
            n = n + 1
            L.button(ns, b, what .. " button " .. n)
        end
    end
    T.truthy(n > 0, "fixture: a button")
end

T.test("parts social: the friends' headings, rows, hover, pick and card", function()
    local _, ns = load(true)
    local n, f = open("friends")
    for _, b in ipairs(f.tabs) do if b.picked then L.tab(ns, b, "the open page") end end
    local page = n.Friends.page
    local heads = L.sections(page.stack)
    T.truthy(#heads >= 3, "fixture: headings")
    for _, s in ipairs(heads) do L.section(ns, s, "heading") end
    local kit = friend(n, 3)
    L.hovers(ns, kit, kit.hi, "a friend")
    click(kit)
    L.frame(30)
    L.picked(ns, friend(n, 3), "the picked friend")
    detail(ns, page.detail, "the card")
    click(friend(n, 1))
    L.picked(ns, friend(n, 1), "the next one, at once")
    local was = friend(n, 3)
    T.eq(was.pick:IsShown(), false, "off the first")
    T.near(R.vc(was.pick)[4], 0.16, 1e-6, "whose wash is Daylight UI's again")
    T.near(was.pickEdge:GetWidth(), 2, 1e-6, "and its edge")
    L.frame(30)
    L.picked(ns, friend(n, 1), "at rest")
    sendsNothing()
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts social: a friend with no class keeps the letter in a class colored badge", function()
    local _, ns = load(true)
    local n = open("friends")
    click(friend(n, 5))
    L.frame(30)
    local f = n.Friends.page.detail.frame
    T.eq(f.letter:IsShown(), true, "fixture: a letter")
    T.eq(f.avatar:IsShown(), false)
    L.paints(ns.Windows.StandIn(f.avatar), R.classColor(ns), 0.21, "badge")
    click(friend(n, 3))
    L.frame(30)
    T.eq(f.icon:IsShown(), true, "fixture: a class icon")
    T.falsy(ns.Windows.StandIn(f.avatar):IsShown(), "no badge behind it")
    R.noErrors()
end)

T.test("parts social: status, class and faction colors and texts stay Daylight UI's", function()
    local _, ns = load()
    local n = open("friends")
    local function read()
        local out = {}
        for i, b in ipairs(rows(n.Friends.page.stack, "friend")) do
            out[i] = { b.name:GetText(), { b.name:GetTextColor() }, b.sub:GetText(), { b.sub:GetTextColor() }, R.vc(b.dot),
                b.dot:IsShown(), b.action:IsShown() }
        end
        return out
    end
    local before = read()
    T.truthy(#before >= 5, "fixture: friends")
    R.set(ns, "enabled", true)
    T.deq(read(), before)
end)

T.test("parts social: search, fold and an event keep the look and the filter", function()
    local _, ns = load(true)
    local n = open("friends")
    local page = n.Friends.page
    L.search(ns, page.search, "search")
    page.search:SetText("kit")
    L.frame(5)
    T.eq(#rows(page.stack, "friend"), 1, "filtered")
    page.search:SetText("")
    L.frame(5)
    click(friend(n, 3))
    L.frame(30)
    click(L.sections(page.stack)[1])
    L.frame(30)
    L.picked(ns, friend(n, 3), "after a fold")
    SW.Login(6)
    L.frame(30)
    L.picked(ns, friend(n, 3), "after a friend came online")
    for _, s in ipairs(L.sections(page.stack)) do L.section(ns, s, "heading") end
    sendsNothing()
    R.noErrors()
end)

T.test("parts social: a friend's friends on the card's back", function()
    local _, ns = load(true, { fof = { [3] = { { id = 41, name = "Juniper" }, { id = 42, name = "Sorrel", mutual = true } } } })
    local n = open("friends")
    local f
    for _, x in ipairs(n.Friends.list) do if x.id == 3 then f = x end end
    if not n.Data.CanViewFriends(f) then n.Data.CanViewFriends = function() return true end end
    n.Friends.ShowFriendsOf(f)
    L.frame(30)
    local fof = n.Friends.fof
    T.truthy(fof.title:IsVisible(), "fixture: the back")
    L.paints(ns.Windows.Overlay(n.Friends.page.detail.back.fill), ns.Palette.Of(ns.Style.Hex("1b1c21")), 1, "ground")
    for _, b in pairs(fof.chips) do T.eq(b.bg:IsShown(), false, "a view's chip") end
    L.paints(ns.Windows.Chip(fof.chips.all).wash, R.classColor(ns), 0.18, "the picked view's fill")
    for _, b in ipairs(rows(fof.stack, "fof")) do L.hovers(ns, b, b.hi, "a friend's friend") end
    T.eq(#SW.Calls("BNSendFriendInviteByID"), 0)
    R.noErrors()
end)

T.test("parts social: recent allies take the same list and card", function()
    local _, ns = load(true)
    local n = open("allies")
    local page = n.Allies.page
    for _, s in ipairs(L.sections(page.stack)) do L.section(ns, s, "heading") end
    for _, b in pairs(page.chips) do T.eq(b.bg:IsShown(), false, "a chip") end
    T.truthy(ns.Windows.Field(page.search):IsShown(), "search")
    local list = rows(page.stack, "ally")
    T.truthy(#list >= 2, "fixture: allies")
    L.hovers(ns, list[1], list[1].hi, "an ally")
    click(list[1])
    L.frame(30)
    L.picked(ns, rows(page.stack, "ally")[1], "the picked ally")
    detail(ns, page.detail, "the ally's card")
    sendsNothing()
    R.noErrors()
end)

T.test("parts social: requests take the hover and buttons; one Accept is one call", function()
    local _, ns = load(true)
    local n = open("requests")
    local list = L.pieces(n.Requests.page.stack, function(p) return p.request ~= nil end)
    T.eq(#list, 2, "fixture: two requests")
    for _, b in ipairs(list) do
        L.button(ns, b.accept, "Accept")
        L.button(ns, b.decline, "Decline")
        L.hovers(ns, b, b.hi, "a request")
    end
    sendsNothing()
    list[1].accept:Click()
    L.frame(30)
    T.eq(#SW.Calls("BNAcceptFriendInvite"), 1)
    R.noErrors()
end)

T.test("parts social: the raid's groups, members and saved instances", function()
    local _, ns = load(true, { raid = SW.Roster() })
    local n = open("raid")
    local page = n.Raid.page
    T.eq(page.inRaid:IsShown(), true, "fixture: a raid")
    for _, c in ipairs(page.cards) do
        T.eq(c.bg:IsShown(), false, "Daylight UI's card hidden")
        L.paints(ns.Windows.Overlay(c.bg), ns.Palette.Of(ns.Style.Hex("1b1c21")), 1, "group " .. c.group)
        T.falsy(ns.Windows.StandIn(c.drop):IsShown(), "no drop mark at rest")
    end
    local s = page.cards[1].slots[2]
    T.eq(s.member.name, "Brannoc Ironvein", "fixture")
    L.hovers(ns, s, s.hi, "a member")
    page.cards[2].drop:Show()
    L.paints(ns.Windows.StandIn(page.cards[2].drop), R.classColor(ns), 0.21, "the group a held member drops into")
    page.cards[2].drop:Hide()
    T.falsy(ns.Windows.StandIn(page.cards[2].drop):IsShown())
    L.section(ns, L.sections(page.stack)[1], "Saved instances")
    local l = L.lines(page.stack)[1]
    L.hovers(ns, l, l.hi, "a saved instance")
    sendsNothing()
    R.noErrors()
end)

-- A heading drawn before the look came on keeps Daylight UI's own renderer, which no hook on the page hears.
for _, case in ipairs({ { id = "friends", page = "Friends", kind = "friend", head = "offline" },
    { id = "allies", page = "Allies", kind = "ally", head = "recent" } }) do
    T.test("parts social: rows unfolded from a heading older than the look take it, " .. case.id, function()
        local _, ns = load()
        local n = open(case.id)
        local P = n[case.page]
        local stack = P.page.stack
        if not P.folds[case.head] then
            click(stack.heads[case.head])
            L.frame(30)
        end
        T.eq(P.folds[case.head], true, "fixture: folded")
        local before = #rows(stack, case.kind)
        R.set(ns, "enabled", true)
        L.frame(30)
        click(stack.heads[case.head])
        L.frame(30)
        local list = rows(stack, case.kind)
        T.truthy(#list > before, "fixture: more rows")
        for i, b in ipairs(list) do L.hovers(ns, b, b.hi, "row " .. i) end
        for _, s in ipairs(L.sections(stack)) do L.section(ns, s, "heading") end
        click(list[#list])
        L.frame(30)
        local picked
        for _, b in ipairs(rows(stack, case.kind)) do if b.spec.picked then picked = b end end
        L.picked(ns, picked, "the picked row")
        T.eq(ns.Windows.Pending(), 0)
        R.noErrors()
    end)
end

T.test("parts social: a card turned back to its front has the settings changed meanwhile", function()
    local _, ns = load(true, { fof = { [3] = { { id = 41, name = "Juniper" } } } })
    local n = open("friends")
    click(friend(n, 3))
    L.frame(30)
    local d = n.Friends.page.detail
    n.Data.CanViewFriends = function() return true end
    n.Friends.ShowFriendsOf(friend(n, 3).spec.friend)
    L.frame(30)
    T.eq(d.frame:IsShown(), false, "fixture: the front hidden")
    R.set(ns, "sideAlpha", 0.6)
    R.set(ns, "sectionSize", 4)
    click(n.Friends.fof.back)
    T.near(R.vc(ns.Windows.Overlay(d.frame.fill))[4], 0.6, 1e-6, "the ground, at once")
    L.frame(30)
    T.eq(d.back:IsShown(), false, "fixture: the back hidden")
    L.paints(ns.Windows.Overlay(d.frame.fill), ns.Palette.Of(ns.Style.Hex("1b1c21")), 0.6, "the ground")
    T.near(ns.Windows.Overlay(d.frame.rule):GetHeight(), L.px(d.frame, 4), 1e-6, "the rule")
    R.noErrors()
end)

T.test("parts social: outside a raid, Convert to raid", function()
    local _, ns = load(true)
    local n = open("raid")
    L.button(ns, n.Raid.page.convert, "Convert to raid")
    sendsNothing()
    R.noErrors()
end)

T.test("parts social: every setting reaches the open page at once", function()
    local _, ns = load(true)
    local n = open("friends")
    click(friend(n, 3))
    L.frame(30)
    local b, d = friend(n, 3), n.Friends.page.detail
    R.set(ns, "washAlpha", 1)
    T.near(R.vc(b.pick)[4], 1, 1e-6, "wash at 100")
    R.set(ns, "washAlpha", 0)
    T.near(R.vc(b.pick)[4], 0, 1e-6, "wash at 0")
    R.set(ns, "washSize", 6)
    T.near(b.pickEdge:GetWidth(), L.px(b, 6), 1e-6, "edge 6 px")
    R.set(ns, "sideAlpha", 1)
    T.near(R.vc(ns.Windows.Overlay(d.frame.fill))[4], 1, 1e-6, "card at 100")
    R.set(ns, "sectionSize", 4)
    T.near(ns.Windows.Overlay(d.frame.rule):GetHeight(), L.px(d.frame, 4), 1e-6, "rules 4 px")
    R.set(ns, "sectionAlpha", 0)
    T.falsy(ns.Windows.Overlay(L.sections(n.Friends.page.stack)[1].line):IsShown(), "heading rule at 0")
    R.set(ns, "hoverAlpha", 1)
    b:GetScript("OnEnter")(b)
    L.frame(30)
    T.near(R.vc(ns.Windows.StandIn(b.hi))[4], 1, 1e-6, "hover at 100")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("parts social: a page whose function is gone stays Daylight UI's, and is taken up once it is back", function()
    local _, ns = load()
    local n, f = open("friends")
    local render = n.Friends.Render
    n.Friends.Render = nil
    R.set(ns, "enabled", true)
    T.isnil(ns.Windows.ListHooks().sfriends)
    T.eq(L.sections(n.Friends.page.stack)[1].line:IsShown(), true, "Daylight UI's heading")
    for _, b in ipairs(f.tabs) do if b.picked then L.tab(ns, b, "the tab") end end
    n.Friends.Render = render
    DaylightUI.Win.Repaint(f)
    L.frame(2)
    L.section(ns, L.sections(n.Friends.page.stack)[1], "heading")
    R.noErrors()
end)

for _, id in ipairs({ "friends", "allies", "requests", "raid" }) do
    T.test("parts social: the " .. id .. " page goes back as found", function()
        local _, ns = load(false, { raid = id == "raid" and SW.Roster() or nil })
        local n, f = open(id)
        if id == "friends" then click(friend(n, 3)) end
        L.gives(ns, "social", f, id)
    end)
end

T.test("parts social: a piece of PenUltimate UI's still drawn after the look went off fails the snapshot", function()
    local _, ns = load()
    local n, f = open("friends")
    L.frame(90)
    local before = R.snapOf(ns, f)
    R.set(ns, "enabled", true)
    L.frame(30)
    R.set(ns, "enabled", false)
    L.frame(30)
    R.sameSnap(before, R.snapOf(ns, f), "off")
    local t = ns.Windows.Overlay(L.sections(n.Friends.page.stack)[1].line)
    t:Show()
    local ok, err = pcall(R.sameSnap, before, R.snapOf(ns, f), "off")
    T.eq(ok, false, "a rule left on a heading is seen")
    T.truthy(tostring(err):find("still drawn", 1, true), tostring(err))
    t:Hide()
end)

T.test("parts social: the window's own switch leaves the Guild and Spellbook hooks alone", function()
    local _, ns = load(true)
    open("friends")
    T.truthy(ns.Windows.ListHooks().sfriends)
    R.set(ns, "guildOn", false)
    for name in pairs(ns.Windows.ListHooks()) do T.falsy(name:find("^s"), name .. " ended") end
    R.noErrors()
end)

-- With the JIT off, 200 friends, Daylight UI's own work and the dressed work (measured 2026-12-21): a
-- redraw 1072300 and 1176300, the first pick (which dresses the card) 117900 and 213100 (2026-12-23, with
-- the card's buttons, their line and lights in the class color).
local BUDGET = { draw = 1300000, pick = 248000 }     -- a pick: 245700 (2026-12-28), plus 1 percent

T.test("parts social: 200 friends redraw and pick within their budgets", function()
    local function measure(on)
        local friends = {}
        for i = 1, 200 do
            friends[i] = { bnetAccountID = i, accountName = "Friend" .. i, battleTag = "Friend" .. i .. "#1",
                gameAccountInfo = { gameAccountID = 1000 + i, clientProgram = "WoW", isOnline = true, wowProjectID = WOW_PROJECT_ID,
                    characterName = "Char" .. i, classFilename = "MAGE", characterLevel = 40, areaName = "Tanaris", raceName = "Gnome",
                    playerGuid = "Player-1-" .. i } }
        end
        load(on, { friends = friends })
        local n = open("friends")
        T.eq(#rows(n.Friends.page.stack, "friend"), 200, "fixture: 200 rows")
        local draw = L.count(function() n.Friends.Render(true) end)
        local b = friend(n, 7)
        local pick = L.count(function() click(b) end)
        R.noErrors()
        return { draw = draw, pick = pick }
    end
    local a, b = measure(false), measure(true)
    for _, k in ipairs({ "draw", "pick" }) do
        print(("    200 friends: a %s %d off, %d dressed"):format(k, a[k], b[k]))
        T.truthy(b[k] <= BUDGET[k], k .. " within " .. BUDGET[k] .. ": " .. b[k])
    end
end)
