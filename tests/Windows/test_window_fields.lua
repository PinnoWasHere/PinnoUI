local stub = require("stub")
local R = require("reach")
local C = require("controls_world")
local L = require("parts_lists")
require("former_look").Use()

-- The 14 windows' field, chip and tab line on every other one Daylight UI draws (PenUltimateUI/Windows/WindowControls.lua, D22;
-- docs/tasks/global-controls-step3.yaml), on Daylight UI's real builders in a fake game.

local room, piece, drawn = C.room, C.piece, C.drawn

local function load(on, before)
    local DUI, ns, Kit = C.load(on, before)
    L.ns = ns
    return DUI, ns, Kit
end

local function put(f, at, w, h)
    f:ClearAllPoints()
    f:SetPoint("CENTER", at, "CENTER", 0, 0)
    if w then f:SetSize(w, h) end
    return f
end

local function input(DUI, at, opts)
    local e = put(DUI.Widgets.Input(at, opts), at, 180, 24)
    stub.RunTimers()
    return e
end

local function off(...)
    for _, t in ipairs({ ... }) do if t:IsShown() then return false end end
    return true
end

T.test("fields: a search box and a box for words wear the 14 windows' field, and its line sweeps in as it is typed in", function()
    local DUI, ns = load()
    local at = room(ns)
    ns.Links.SetGlobal("panel.keylineOpacity", 1)       -- the former look has no outer line
    ns.Links.SetGlobal("panel.keylineSize", 2)
    R.set(ns, "keylineAlpha", 1)
    for what, opts in pairs({ search = { search = true, hint = "Search" }, words = { hint = "Name" } }) do
        local e = input(DUI, at, opts)
        local r = ns.WindowControls.Of(e)
        T.truthy(r.on and off(e.bg, e.edge, e.lit), what .. ": Daylight UI's box is hidden")
        L.paints(r.box.well, ns.Palette.Of(ns.Style.Hex("0b0d0f")), 1, what .. ": background")
        R.near(R.vc(r.box.edges.left), ns.Style.COMIC.ink, what .. ": border")
        T.truthy(off(r.box.line.top, r.box.print.line.top), what .. ": no line at rest")
        e:SetFocus()
        if not r.box.m.on then e:GetScript("OnEditFocusGained")(e) end
        T.truthy(r.box.m.on and r.box.m.k < 1, what .. ": the sweep starts")
        for _ = 1, 30 do L.stepper()(0.03) end
        T.eq(r.box.m.k, 1, what .. ": and ends")
        L.paints(r.box.line.top, R.classColor(ns), 1, what .. ": the line in the class color")
        L.paints(r.box.print.line.top, ns.Style.COMIC.white, 1, what .. ": the white line round it")
        L.paints(r.box.well, ns.Palette.Of(ns.Style.Hex("22242b")), 1, what .. ": and a lighter ground")
        T.eq(r.box.glyph ~= nil, opts.search == true, what .. ": a magnifier of its own")
        if r.box.glyph then R.near(R.vc(r.box.glyph), R.classColor(ns), "in the same color") end
        e:ClearFocus()
        if r.box.m.on then e:GetScript("OnEditFocusLost")(e) end
        for _ = 1, 30 do L.stepper()(0.03) end
        T.truthy(off(r.box.line.top, r.box.print.line.top, r.box.glyph or e.bg), what .. ": gone as it is left")
        e:Hide()
    end
    R.noErrors()
end)

T.test("fields: the whispers' Reply box wears the chat's typing box, and follows it on and off", function()
    local DUI, ns = load()
    local e = input(DUI, room(ns), { hint = "Reply..." })
    local r, look = ns.WindowControls.Of(e), nil
    ns.Daylight.Chat.Replies = function() return { e } end
    ns.ChatField.Look = function() if look then return look, { edge = 4, scale = 1 } end end
    look = { rest = { 0.1, 0.2, 0.3 }, typing = { 0.3, 0.2, 0.1 }, color = { 1, 0, 1 }, alpha = 1, line = 1, size = 2, edge = 1 }
    ns.WindowControls.ReplyLook()
    L.paints(r.box.well, look.rest, 1, "the chat's ground")
    e:SetFocus()
    if not r.box.m.on then e:GetScript("OnEditFocusGained")(e) end
    for _ = 1, 30 do L.stepper()(0.03) end
    L.paints(r.box.well, look.typing, 1, "its ground while typed in")
    L.paints(r.box.line.top, look.color, 1, "its line")
    T.truthy(off(r.box.print.line.top), "and no white line round it")
    e:ClearFocus()
    if r.box.m.on then e:GetScript("OnEditFocusLost")(e) end
    for _ = 1, 30 do L.stepper()(0.03) end
    look = nil
    ns.WindowControls.ReplyLook()
    L.paints(r.box.well, ns.Palette.Of(ns.Style.Hex("0b0d0f")), 1, "the chat off: every other box's")
    R.noErrors()
end)

T.test("fields: a game's box the Skins dress is covered as wide as Daylight UI's was", function()
    local _, ns, Kit = load()
    local at = room(ns)
    local e = put(CreateFrame("EditBox", nil, at), at, 120, 20)
    e.GetTextInsets = function() return 0, 0, 0, 0 end
    Kit.EditBox(e)
    stub.RunTimers()
    local r, s = ns.WindowControls.Of(e), Kit.InputOf(e)
    T.truthy(r.on and off(s.bg, s.edge, s.lit), "it wears the look")
    T.eq(select(2, r.box.well:GetPoint(1)), s.bg, "its background covers Daylight UI's, which reaches past the box")
    T.eq(#{ e:GetChildren() }, 0, "with no frame of PenUltimate UI's on it")
    R.noErrors()
end)

T.test("fields: Daylight UI's fade of a field under the pointer draws it once", function()
    local DUI, ns = load()
    local e = input(DUI, room(ns), { search = true })
    local real, n = ns.WindowControls.Paint, 0
    ns.WindowControls.Paint = function(...) n = n + 1 return real(...) end
    e.IsMouseOver = function() return true end
    e:GetScript("OnEnter")(e)
    C.frames(10)
    ns.WindowControls.Paint = real
    T.eq(n, 1, "drawn once")
    local o = ns.WindowControls.Of(e).box
    R.near(R.vc(o.edges.left), ns.Style.COMIC.ink, "its border stays")
    L.paints(o.line.left, ns.Style.COMIC.paper, 0.45, "the line in it is lit")
    L.paints(o.well, ns.Palette.Of(ns.Style.Hex("2b2d36")), 1, "and its ground")
    R.noErrors()
end)

T.test("chips: one of a set or a shortcut has no box, and its border and fill tell which is picked", function()
    local DUI, ns = load()
    local at = room(ns)
    local b = put(DUI.Widgets.Chip(at, "Browse"), at, 70, 24)
    stub.RunTimers()
    local r = ns.WindowControls.Of(b)
    local o = r.box
    T.truthy(r.on and off(b.base, b.bg, b.edge, b.lit), "Daylight UI's pill is hidden")
    T.truthy(off(o.seal.top, o.core, o.wash), "no box and no fill")
    T.eq(select(4, b.text:GetPoint(1)), 0, "its word in the middle")
    R.near(R.vc(o.edges.top), ns.Style.FUSE.edge, "its border at rest")
    b.SetOn(true)
    C.frames(10)
    T.truthy(off(o.seal.top, o.core), "still no box")
    L.paints(o.wash, R.classColor(ns), 0.18, "the fill")
    R.near(R.vc(o.edges.top), R.classColor(ns), "its border")
    R.near({ b.text:GetTextColor() }, ns.Style.PANEL.text, "its word is light")
    R.set(ns, "otherOn", false)
    T.truthy(b.base:IsShown() and b.bg:IsShown() and off(o.well, o.wash, o.edges.top), "off gives Daylight UI's back")
    R.near({ b.text:GetTextColor() }, { DUI.Widgets.OnAccent()[1], DUI.Widgets.OnAccent()[2], DUI.Widgets.OnAccent()[3] }, "its word too")
    R.noErrors()
end)

T.test("chips: in the Auction House only Usable has a box, its fields and tabs wear the look", function()
    local AHW = require("ahworld")
    local real = stub.Load
    stub.Load = function(o)
        stub.Load, o.module = real, true
        return stub.LoadPlugin(o)
    end
    local ok, _, A = pcall(AHW.Load, { auctions = {} }, { before = function() stub.addonMeta.DaylightUI = { Version = "3.4" } end })
    stub.Load = real
    T.truthy(ok, tostring(_))
    local ns = stub.plugin or _G.PenUltimateUI
    L.ns = ns
    stub.RunTimers()
    R.set(ns, "enabled", true)
    AHW.Open()
    AHW.Settle()
    stub.RunTimers()
    local WC, page = ns.WindowControls, A.BuyPage.page
    T.truthy(page and page.usable, "fixture: the Buy page")
    T.truthy(WC.On(page.usable) and WC.Of(page.usable).box.seal.top:IsShown(), "Usable has a box")
    local n = 0
    for _, b in pairs(A.BuyPage.Left.pane.chips) do
        n = n + 1
        T.truthy(WC.On(b) and off(WC.Of(b).box.seal.top), "Browse, Recent and Favorites have none")
    end
    T.eq(n, 3, "fixture: three")
    T.truthy(WC.On(page.maxPrice) and WC.Of(page.maxPrice).box.well:IsShown(), "Max price has the box the search has")
    A.Window.ShowTab("buy")
    local picked
    for _, b in ipairs(A.Window.frame.tabs) do if b.picked then picked = b end end
    L.tab(ns, picked, "the open page's tab")
    R.noErrors()
end)

T.test("tabs: the picked one's line is the 14 windows', and goes back as Daylight UI had it", function()
    local DUI, ns, Kit = load()
    local at = room(ns)
    local b = put(DUI.Widgets.Tab(at, "Buy"), at, 60, 24)
    local game = put(CreateFrame("Button", nil, at), at, 60, 24)
    game.Text = game:CreateFontString()
    game.Text:SetText("Shop")
    local picked = false
    Kit.Tab(game, function() return picked end)
    b.Pick(true)
    picked = true
    game:GetScript("OnEnable")(game)
    stub.RunTimers()
    L.tab(ns, b, "a plugin's")
    local t = Kit.TabOf(game)
    T.near(t.lineRest:GetHeight(), L.px(game, 3), 1e-6, "a game's: 3 px")
    R.near(R.vc(t.line), R.classColor(ns), "in the class color")
    b:GetScript("OnEnter")(b)
    L.tab(ns, b, "after Daylight UI painted it again")
    R.set(ns, "tabAlpha", 0)
    R.set(ns, "tabAlpha", 1)
    L.tab(ns, b, "its opacity at 0 and back")
    R.set(ns, "otherOn", false)
    T.eq(b.lineRest:GetHeight(), 2, "off: its height")
    local want = at:CreateTexture()
    DUI.Style.PaintAccent(want, 1)
    R.near(R.vc(b.line), R.vc(want), "off: its color")
    R.noErrors()
end)

T.test("tabs: a line its maker keeps unseen stays unseen, and one at opacity 0 comes back", function()
    stub.AlphaRule = true                           -- a texture's alpha is the last one set, as the client has it
    local DUI, ns = load()
    local at = room(ns)
    local b = put(DUI.Widgets.Tab(at, "Guild", { paintLine = function(t) t:SetAlpha(0) end }), at, 60, 24)
    b.Pick(true)
    stub.RunTimers()
    T.eq(b.line:GetAlpha(), 0, "unseen")
    local seen = put(DUI.Widgets.Tab(at, "Buy"), at, 60, 24)
    seen.Pick(true)
    stub.RunTimers()
    R.set(ns, "tabAlpha", 0)
    T.eq(seen.line:GetAlpha(), 0, "opacity 0")
    R.set(ns, "tabAlpha", 1)
    T.eq(seen.line:GetAlpha(), 1, "and back")
    stub.AlphaRule = nil
    R.noErrors()
end)

T.test("tabs: one with no word has the button's box, and the tab line along its foot while picked", function()
    local _, ns, Kit = load()
    local at = room(ns)
    local b, on = put(CreateFrame("Button", nil, at), at, 32, 32), true
    b.Icon = b:CreateTexture()
    b.Icon:SetAllPoints(b)
    Kit.SideTab(b, function() return on end, nil, true)
    stub.RunTimers()
    local row = Kit.RowOf(b)
    local r = ns.WindowControls.Of(row.shell.host)
    T.truthy(r.on and off(unpack(row.shell.edges)), "Daylight UI's box is hidden")
    T.eq(row.fill:GetAlpha(), 0, "and its fill")
    local line = drawn(r.view, "line")
    T.eq(line[2], 3, "the tab line, 3 px")
    R.near({ line[3], line[4], line[5] }, R.classColor(ns), "in the class color")
    T.near(drawn(r.view, "edgeT")[6], 0.45, 1e-6, "the button's border")
    b:GetScript("OnEnter")(b)
    T.near(drawn(r.view, "edgeT")[6], 1, 1e-6, "lit under the pointer")
    b:GetScript("OnLeave")(b)
    T.near(drawn(r.view, "edgeT")[6], 0.45, 1e-6, "and at rest again")
    on = false
    Kit.RepaintRow(b)
    T.isnil(drawn(r.view, "line"), "another is picked")
    R.set(ns, "otherOn", false)
    T.truthy(row.shell.edges[1]:IsShown() and row.fill:GetAlpha() == 1, "off gives Daylight UI's back")

    R.set(ns, "otherOn", true)
    local game = put(CreateFrame("Button", nil, at), at, 32, 32)
    game.Icon = game:CreateTexture()
    game.isSelected = true
    Kit.Tab(game)
    stub.RunTimers()
    T.truthy(drawn(ns.WindowControls.Of(game).view, "line"), "a game's picked tab with an icon")
    R.noErrors()
end)

T.test("fields, chips and tabs: Daylight UI's settings, a window switched off and PenUltimate UI's chat keep theirs, and a fight waits for nothing", function()
    local DUI, ns = load()
    local WC = ns.WindowControls
    local function made(name)
        local at = room(ns, name)
        local e, c, t = input(DUI, at, { search = true }), put(DUI.Widgets.Chip(at, "All"), at, 50, 24), put(DUI.Widgets.Tab(at, "One"), at, 50, 24)
        t.Pick(true)
        stub.RunTimers()
        return function(want, what, chip)
            for _, f in ipairs({ e, t }) do T.eq(WC.On(f), want, name .. ", " .. what) end
            T.eq(WC.On(c), chip or want, name .. ", " .. what .. ": the chip")
        end
    end
    made("DaylightUIOptions")(false, "Daylight UI's settings")
    local mail, guild, chat = made("DaylightUIMail"), made("DaylightUIGuild"), made("DaylightUIChatPanelX")
    mail(true, "a window of its own")
    guild(true, "one of the 14")
    R.set(ns, "guildOn", false)
    guild(false, "switched off")
    chat(true, "Daylight UI's chat")
    local state = ns.ChatPanel.State
    ns.ChatPanel.State = function() return "taken" end
    ns.Shells.Stale("chat")
    stub.RunTimers()
    chat(false, "PenUltimate UI's chat, whose one chip is the Newest pill", true)
    ns.ChatPanel.State = state
    ns.Shells.Stale("chat")
    stub.RunTimers()
    chat(true, "Daylight UI's again")
    stub.combat = true
    local fight = InCombatLockdown
    InCombatLockdown = function() return true end
    ns.Daylight.SetOwn("windows.otherOn", false)
    mail(false, "off at once in a fight")
    InCombatLockdown = fight
    R.noErrors()
end)

T.test("fields: one of a slider's number is no field, and one Windows.lua draws is drawn by it alone", function()
    local DUI, ns = load()
    local f = C.slider(DUI, room(ns))
    stub.RunTimers()
    T.eq(ns.WindowControls.Of(f.box).d.kind, "entry", "the number of a slider")
    T.eq(f.box:GetJustifyH(), "RIGHT", "at the right")
    local PW = require("craftworld")
    local _, two = R.load(PW.world({}))
    R.set(two, "enabled", true)
    PW.Open(197)
    L.ns = two
    L.frame(30)
    local pane, WC = stub.craft.List.pane, two.WindowControls
    for what, b in pairs({ search = pane.search, chip = pane.skill, tab = stub.craft.Window.frame.tabs[1] }) do T.falsy(WC.On(b), what) end
    for _, name in ipairs({ "rarity", "skill", "mats", "profit" }) do
        T.truthy(two.Windows.Chip(pane[name]).seal.top:IsShown(), name .. " switches something, so it has a box")
    end
    T.falsy(two.Windows.Chip(pane.slot).seal.top:IsShown(), "Slot opens a menu")
    R.set(two, "enabled", false)
    L.frame(5)
    for _, b in ipairs(stub.craft.Window.frame.tabs) do T.eq(b.lineRest:GetHeight(), 2, "a tab's line goes back") end
    R.noErrors()
end)

T.test("fields: the group finder's note, drawn by hand there, is a field too, and its line follows the game's box", function()
    local LW = require("lfgworld")
    local _, ns = R.load(LW.world())
    L.ns = ns
    R.set(ns, "enabled", true)
    LW.Toggle(1)
    L.frame(20)
    local n = stub.lfg
    local page = n.Listing.page
    n.Listing.LendNote(page)
    L.frame(2)
    local r = ns.WindowControls.Of(page.noteBox)
    T.truthy(r and r.on and off(page.noteBg, page.noteEdge, page.noteLit), "it wears the look")
    local focus = true
    r.d.typed = function() return { HasFocus = function() return focus end, IsMouseOver = function() return false end, IsVisible = function() return true end } end
    n.Listing.Glow(true)
    L.frame(5)
    T.eq(r.box.m.on, true, "typed in")
    focus = false
    n.Listing.Glow(false)
    L.frame(5)
    T.eq(r.box.m.on, false, "and left")
    R.noErrors()
end)

T.test("fields: the check boxes of unlock mode's and test mode's box are PenUltimate UI's switch", function()
    local DUI, ns = load()
    local shown = { a = true, b = false }
    local U = DUI.TestBox.Unlock
    DUI.Movers.Areas = function() return { { key = "a", label = "Bars" }, { key = "b", label = "Other" } } end
    DUI.Movers.AreaShown = function(k) return shown[k] end
    U.Layout()
    U.frame:Show()
    stub.RunTimers()
    local WC, one, two = ns.WindowControls, U.box.rows[1], U.box.rows[2]
    T.truthy(WC.On(one) and WC.On(two) and off(one.box, two.box) and not one.check:GetTexture(), "Daylight UI's box and tick are hidden")
    T.truthy(drawn(WC.Of(one).view, "core") and not drawn(WC.Of(two).view, "core"), "the first is on")
    shown.a, shown.b = false, true
    U.box.Refresh()
    C.frames(8)
    T.truthy(not two.check:GetTexture() and drawn(WC.Of(two).view, "core") and not drawn(WC.Of(one).view, "core"), "a click turned both over")
    R.set(ns, "otherOn", false)
    T.truthy(two.box:IsShown() and two.check:IsShown() and one.box:IsShown() and not one.check:IsShown() and two.check:GetTexture(), "off gives Daylight UI's back")
    R.noErrors()
end)
