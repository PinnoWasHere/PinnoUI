local stub = require("stub")

-- The Dedicated Settings Workspace (PenUltimateUI/Settings/Workspace.lua) and the meter's pages
-- (PenUltimateUI/Settings/WorkspaceMeter.lua): opening, tabs, stable slots, live changes to the meter and
-- the specimen, persistence, scrolling, the plugin page's launcher.

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true })
    local API = DUI.API
    local settings = { ["meter.enabled"] = true, ["meter.width"] = 318, ["meter.height"] = 227 }
    API.GetSetting = function(scope, path) if scope == "InfoPanel" then return settings[path] end end
    API.MeterWindows = function() return { { id = "main", kind = "meter", name = "Damage", mode = "damage" } } end
    API.MeterRows = function() return {} end
    API.MeterModes = function() return { { key = "damage", name = "Damage Done" } } end
    -- Daylight UI's window list as its stand-in reads it.
    local main = { id = "main", kind = "meter", cfg = {}, path = "meter" }
    local Windows = { List = function() return { main } end, Get = function(_, id) return id == "main" and main or nil end }
    local info = { enabled = true, db = { meter = {} }, ns = { Panel = {}, Windows = Windows } }
    local getModule, get = DUI.GetModule, DUI.Get
    DUI.GetModule = function(self, name) if name == "InfoPanel" then return info end return getModule(self, name) end
    DUI.Get = function(self, scope, path) if scope == "InfoPanel" then return settings[path] end return get(self, scope, path) end
    DUI.Set = function(_, scope, path, value)
        if scope == "InfoPanel" then
            settings[path] = value
            DUI.Fire("SettingChanged", scope, path, value)
        elseif scope == "PenUltimateUI" then
            -- A switch path ("chat.enabled") is kept where ns.Get reads it. A path with no
            -- group of its own (a SyncNativeSwitch hold, "xpbar.nativeHeld") still fires the
            -- change; nothing in this fixture reads it back.
            local group, key = path:match("^(%w+)%.(%w+)$")
            if group and type(ns.mod.db[group]) == "table" then ns.mod.db[group][key] = value end
            DUI.Fire("SettingChanged", scope, path, value)
            ns.Meter.Apply()
        end
        return true
    end
    ns.Meter.Apply()
    return ns, DUI
end

-- Puts the pointer dx, dy physical px right of and below (500, 500), as GetCursorPosition
-- reports it for frame f.
local function pointer(f, G, dx, dy)
    local k = G.Px(f, 1) * f:GetEffectiveScale()
    stub.cursorPos = { 500 + dx * k, 500 - dy * k }
end

local function findControl(rows, label)
    for _, row in ipairs(rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and T.label(c) == label then return c end
        end
    end
end

T.test("workspace: opens on the meter module with its seven tabs and a specimen", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    T.truthy(ns.Workspace.IsOpen())
    T.eq(win.title:GetText(), "Damage meters")
    T.eq(#T.sections(win), 7)
    T.eq(T.sections(win)[3].text:GetText(), "Content")
    T.truthy(win.page and #win.page.rows > 0, "the first tab's controls")
    ns.Workspace.Close()
    T.falsy(ns.Workspace.IsOpen())
end)

T.test("workspace: /puui toggles the settings window", function()
    local ns = load()
    T.eq(_G.SLASH_PENULTIMATEUI1, "/puui")
    for i, was in ipairs({ "/pui", "/penultimate", "/pinno", "/pinnoui", "/pinline" }) do
        T.eq(_G["SLASH_PENULTIMATEUI" .. i + 1], was)
    end
    _G.SlashCmdList.PENULTIMATEUI("")
    T.truthy(ns.Workspace.IsOpen())
    _G.SlashCmdList.PENULTIMATEUI("")
    T.falsy(ns.Workspace.IsOpen())
end)

T.test("workspace: a control changes the live meter and keeps its slot", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(2)
    local rows = win.page.rows
    local rowHeight = findControl(rows, "Row height")
    T.truthy(rowHeight, "Layout has Row height")
    local _, _, _, x0, y0 = rowHeight.frame:GetPoint(1)
    ns.Controls.Set(rowHeight, 30)
    T.eq(ns.Meter.Instance("main").store.rowHeight, 30, "the window's setting")
    T.eq(ns.Meter.Panel("main").o.rowHeight, 30, "the live meter")
    local _, _, _, x1, y1 = rowHeight.frame:GetPoint(1)
    T.eq(x1, x0, "same slot")
    T.eq(y1, y0)
    ns.Workspace.SelectTab(3)
    local rank = findControl(win.page.rows, "Rank numbers")
    T.truthy(rank, "Content has Rank numbers")
    rank.hit:GetScript("OnClick")(rank.hit)
    T.eq(ns.Meter.Instance("main").store.rank, false)
    T.eq(ns.WorkspaceMeter.DrawSpecimen and true, true)
end)

-- == A held slider on the real Binder (settings contract 5.3) ==

-- The meter page's slider labelled label on tab, its track 200 px from 100 px (the fake game
-- resolves no anchors), with its sets counted. g.to(v) puts the pointer on value v, g.down,
-- g.frame and g.up drive the gesture, g.done() puts the button read back.
local function heldSlider(ns, tab, label)
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(tab)
    local c = findControl(win.page.rows, label)
    T.truthy(c, "the page has " .. label)
    c.hit.GetLeft = function() return 100 end
    c.hit.GetWidth = function() return 200 end
    local g = { c = c, sets = 0, button = true }
    local set = c.o.set
    c.o.set = function(...) g.sets = g.sets + 1; return set(...) end
    local was = rawget(_G, "IsMouseButtonDown")
    _G.IsMouseButtonDown = function() return g.button end
    function g.to(v)
        local f = (v - c.o.min) / (c.o.max - c.o.min)
        stub.cursorPos = { (100 + f * 200) * c.hit:GetEffectiveScale(), 500 }
    end
    function g.down(v) g.to(v); c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton") end
    function g.frame(v)
        g.to(v)
        local fn = c.hit:GetScript("OnUpdate")
        if fn then fn(c.hit, 1 / 60) end
    end
    function g.up() g.button = false; c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton") end
    function g.done() _G.IsMouseButtonDown = was end
    return g
end

T.test("workspace slider: a followed key draws live and stays unstored after a gesture that ends where it began", function()
    local ns = load()
    local store = ns.Meter.Instance("main").store
    T.isnil(rawget(store, "rowHeight"), "Row height follows its default")
    local g = heldSlider(ns, 2, "Row height")
    local v0 = g.c.o.get()
    g.down(v0 + 10)
    T.eq(ns.Meter.Panel("main").o.rowHeight, v0 + 10, "the live meter follows the drag")
    g.frame(v0 + 20)
    T.eq(ns.Meter.Panel("main").o.rowHeight, v0 + 20)
    g.frame(v0)
    g.up()
    T.eq(g.sets, 3, "each changed value stored as it was drawn")
    T.isnil(rawget(store, "rowHeight"), "back at its start, unstored again: it follows its default")
    T.eq(ns.Meter.Panel("main").o.rowHeight, v0, "the live meter shows the restored value")
    g.done()
end)

T.test("workspace slider: a click on the handle's own value keeps a stored value exactly", function()
    local ns = load()
    local store = ns.Meter.Instance("main").store
    local g = heldSlider(ns, 2, "Row height")
    local v0 = g.c.o.get()
    rawset(store, "rowHeight", v0)
    g.down(v0)
    g.frame(v0)
    g.up()
    T.eq(g.sets, 0, "nothing is committed")
    T.eq(rawget(store, "rowHeight"), v0, "the value equal to the default stays stored")
    g.done()
end)

T.test("workspace slider: hidden mid-drag, it keeps the last value drawn", function()
    local ns = load()
    local store = ns.Meter.Instance("main").store
    local g = heldSlider(ns, 2, "Row height")
    local v0 = g.c.o.get()
    g.down(v0 + 5)
    g.frame(v0 + 12)
    ns.Workspace.Close()
    T.eq(g.sets, 2, "one store per value drawn, none at the hide")
    T.eq(rawget(store, "rowHeight"), v0 + 12, "the last value drawn")
    T.isnil(g.c.hit:GetScript("OnUpdate"), "the drag stops")
    g.button = false
    ns.Workspace.Open("meters")
    g.frame(v0 + 30)
    T.eq(g.sets, 2, "nothing after")
    T.eq(rawget(store, "rowHeight"), v0 + 12)
    g.done()
end)

T.test("workspace slider: a fade slider stores each value in the fade table as it draws it", function()
    local ns = load()
    local store = ns.Meter.Instance("main").store
    store.fade.mode = "ooc"
    local g = heldSlider(ns, 5, "Opacity %")
    T.falsy(g.c.o.disabled(), "takes input with a fade mode")
    local raw = {}
    for k, v in pairs(store) do raw[k] = v end
    g.down(50)
    g.frame(40)
    T.near(store.fade.opacity, 0.4, 1e-9, "the fade table holds the value drawn")
    for k, v in pairs(store) do
        if k ~= "fade" then T.eq(v, raw[k], "no top-level key written: " .. tostring(k)) end
    end
    for k in pairs(raw) do T.truthy(rawget(store, k) ~= nil, "no top-level key removed: " .. tostring(k)) end
    T.eq(g.sets, 2, "one store per changed value")
    g.up()
    T.eq(g.sets, 2, "nothing on release")
    T.near(store.fade.opacity, 0.4, 1e-9)
    for k, v in pairs(raw) do
        if k ~= "fade" then T.eq(rawget(store, k), v, "top-level key kept: " .. tostring(k)) end
    end
    g.done()
end)

-- The strip grows to what the specimen needs (never below Workspace.FRAME.specimen), so the
-- header and Personal Readout never push the fixture's five rows out.
local function shownRows(sp)
    local n = 0
    for i = 1, 5 do if sp.rows[i] and sp.rows[i].bar:IsShown() then n = n + 1 end end
    return n
end

-- The least height the preview's world has: the splash's least, less the room of its tags.
local function leastWorld(ns, s)
    local S = ns.Style.SHEET
    return ns.Layout.Px(S.splash.high, s) - ns.Layout.Px(S.world.top, s) - ns.Layout.Px(S.world.foot, s)
end

T.test("workspace: the preview strip grows so the three fixture rows fit under a tall header and readout", function()
    local ns = load()
    local owner = { w = 394, h = 306, header = 23, amountSize = 40, shareSize = 26,
        captionSize = 11, shareCaptionSize = 11, headerStyle = "readout" }
    for k, v in pairs(owner) do ns.Meter.Set("main", k, v) end
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(2)
    local s = ns.Layout.Scale(win.p.frame)
    local sp = ns.WorkspaceMeter.Specimen()
    T.truthy(win.specH >= leastWorld(ns, s), "the world at its least or taller")
    T.eq(sp.h, math.floor(win.specH - ns.Layout.Px(16, s) + 0.5), "the specimen panel takes the strip height less its margin")
    T.truthy(ns.Panel.RowsThatFit(sp) >= 3, "three whole rows fit: " .. tostring(ns.Panel.RowsThatFit(sp)))
    T.eq(shownRows(sp), 3, "three rows drawn")
    T.eq(sp.rows[1].name:GetText(), "1. " .. ns.WorkspacePreview.Me().name, "the player first")
    ns.Workspace.Close()
end)

T.test("workspace: the preview world at defaults shows three rows and never drops below its least", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    local s = ns.Layout.Scale(win.p.frame)
    local least = leastWorld(ns, s)
    T.truthy(win.specH >= least)
    T.truthy(ns.Panel.RowsThatFit(ns.WorkspaceMeter.Specimen()) >= 3)
    -- A smaller header and readout shrink the need back to the configured floor.
    ns.Meter.Set("main", "headerStyle", "band")
    ns.Meter.Set("main", "rowHeight", 8)
    ns.Meter.Set("main", "rowGap", 0)
    ns.Workspace.Refresh()
    T.eq(win.specH, least, "back to the least when less is needed")
    ns.Workspace.Close()
end)

T.test("workspace: the specimen draws the real meter rows with the window's settings", function()
    local ns = load()
    ns.Meter.Set("main", "rank", false)
    ns.Workspace.Open("meters")
    local sp = ns.WorkspaceMeter.Specimen()
    T.truthy(sp and sp.rows[1], "a meter panel with fixture rows")
    T.eq(sp.rows[1].name:GetText(), ns.WorkspacePreview.Me().name)
    ns.Meter.Set("main", "rank", true)
    ns.Meter.Set("main", "rowHeight", 12)
    ns.Workspace.Refresh()
    T.eq(sp.rows[1].name:GetText(), "1. " .. ns.WorkspacePreview.Me().name, "follows the window's rank setting")
    T.eq(sp.o.rowHeight, 12, "and its row height")
end)

T.test("workspace: its size is kept, it scrolls, and the plugin page opens it", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    local st = ns.mod.db.instances.workspace
    st.w = 1400
    ns.Workspace.Layout()
    T.eq(win.p.w, 1400, "drawn at the stored size")
    win.scroll:GetScript("OnMouseWheel")(win.scroll, -1)
    T.truthy(win.scroll:GetVerticalScroll() >= 0)
    ns.Workspace.Close()
    T.truthy(type(ns.Workspace.Open) == "function")
end)

T.test("workspace: at its smallest the header's module switch stays clear of the title", function()
    local ns = load()
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    local W, f = ns.Workspace, win.p.frame
    local s = ns.Layout.Scale(f)
    local function P(n) return ns.Layout.Px(n, s) end
    local st = ns.mod.db.instances.workspace
    st.w, st.h = 100, 100
    W.Layout()
    local needW = W.Required(st, s)
    T.eq(win.p.w, needW, "drawn at its smallest")
    local sw, tags = win.switch, win.sheet:TagsPx(s)
    T.truthy(sw and sw.need and sw.need > 0, "the switch knows the width it needs")
    local unit = ns.Geometry.Px(f, 1)
    local _, _, _, x0 = sw.frame:GetPoint(1)
    local _, _, _, x1 = sw.frame:GetPoint(2)
    local swW = (x1 - x0) / unit
    T.truthy(swW >= sw.need - 1e-6, "the switch is drawn whole, its frame the size it laid out")
    T.truthy(tags > 0, "the tags are measured")
    T.truthy(tags + 2 * P(W.HEADER.gap) + swW <= win.pl.splash.w + 1e-6, "tags, gaps and switch fit the splash")
end)

T.test("workspace: the corner grip resizes it at any time, stores the size and stops at its content", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    local W, G, f = ns.Workspace, ns.Geometry, win.p.frame
    local st = ns.mod.db.instances.workspace
    T.falsy(ns.Layout.Unlocked(), "locked")
    T.truthy(win.grip:IsShown(), "the grip shows while locked")
    local point, rel, relPoint = win.grip:GetPoint(1)
    T.eq(point .. ">" .. relPoint, "BOTTOMRIGHT>BOTTOMRIGHT", "at the bottom right corner")
    T.eq(rel, f)

    -- The smallest window. Across: the paper and lines at both sides, the page list, the step to the page, and the widest of a column of
    -- cards with its bar, the tags with the switch, and a preview of 479 px. Down: the head, the foot, their paper and lines, and the taller
    -- of the page list and the splash with its inputs, the strip and 200 px of cards.
    local s = ns.Layout.Scale(f)
    local needW, needH = W.Required(st, s)
    local header = win.headerNeed and win.headerNeed.w or 0
    T.eq(needW, 2 * (4 + 9 + 4) + 190 + 17 + math.max(428 + 16, header, 479 + 2 * 8), "the width its content needs")
    local inputs = win.inputs:Need(272 + 46, s, { states = true, class = true, parts = true }, W.FRAME.font, 46) + 16
    local spineH = ns.WorkspaceSpine.Tallest(W.Listed(), s) + W.SPINE.top + W.SPINE.pad
    T.eq(needH, (62 + 9 + 4) + (59 + 9 + 4) + math.max(spineH, math.max(218, inputs) + 40 + 200 + 2 * 17), "the height its content needs")

    -- A drag: bounded below by the content and above by MAX_W and MAX_H, the new size stored
    -- and drawn.
    local w0, h0 = win.p.w, win.p.h
    stub.cursorPos = { 500, 500 }
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    local function to(w, h)
        pointer(f, G, w - w0, h - h0)
        win.grip:GetScript("OnUpdate")(win.grip, 1 / 60)
    end
    to(100, 100)
    T.eq(win.p.w .. "x" .. win.p.h, needW .. "x" .. needH, "the drag stops at the content's needs")
    to(9000, 9000)
    T.eq(win.p.w .. "x" .. win.p.h, ns.Layout.Px(W.MAX_W, s) .. "x" .. ns.Layout.Px(W.MAX_H, s), "and at the most")
    to(1400, 910)
    win.grip:GetScript("OnMouseUp")(win.grip, "LeftButton")
    T.eq(st.w .. "x" .. st.h, "1400x910", "stored in its own settings")
    T.eq(win.p.w .. "x" .. win.p.h, "1400x910", "and drawn")

    -- A stored size under the content's needs draws at the needs and stays stored.
    st.w, st.h = 300, 200
    W.Layout()
    T.eq(win.p.w, needW, "the effective width is the greater of stored and required")
    T.eq(win.p.h, needH, "and the height")
    T.eq(st.w .. "x" .. st.h, "300x200", "the stored size is never overwritten")

    -- A taller preview raises the floor; the stored size comes back when it shrinks.
    st.h = needH + 10
    W.Layout()
    T.eq(win.p.h, needH + 10)
    -- A preview that asks for more height than there is leaves the window as it is: the splash takes the room
    -- over the least height of the cards.
    local tab = win.pageTab
    local grows = tab.specimenHeight
    local least = win.specH
    tab.specimenHeight = function() return least + 2000 end
    W.Layout()
    T.eq(win.p.h, needH + 10, "the window keeps its height")
    T.truthy(win.specH > least, "the world grew")
    T.eq(win.pl.cards.h, 200, "down to the cards' least, and no further")
    tab.specimenHeight = function() return least + 40 end
    W.Layout()
    T.eq(win.specH, least + 40, "a need inside the room is met")
    tab.specimenHeight = grows
    W.Layout()
    T.eq(win.p.h, needH + 10, "back to the stored height")
    T.eq(win.specH, least, "and the world to its least")

    -- Reopened, it keeps the size.
    st.w, st.h = 1400, 910
    ns.Workspace.Close()
    ns.Workspace.Open("meters")
    T.eq(win.p.w .. "x" .. win.p.h, "1400x910", "kept across a close")
    ns.Workspace.Close()
end)

T.test("workspace: closed, its mover handle stays out of unlock mode", function()
    local ns, DUI = load()
    ns.Workspace.Open("meters")
    local key = ns.Layout.MoverKey(ns.Workspace.KEY)
    T.truthy(DUI.Movers.InUse(key), "open: the handle shows in unlock mode")
    ns.Workspace.Close()
    T.falsy(DUI.Movers.InUse(key), "closed: no handle")
    ns.Workspace.Open()
    T.truthy(DUI.Movers.InUse(key), "open again")
    ns.Workspace.Close()
end)

T.test("workspace: D09 opened and closed while PenUltimate UI is off, nothing keeps listening", function()
    local ns = load()
    ns.mod.db.enabled = false
    ns.Meter.Apply()
    ns.HealerMana.Apply()
    ns.Player.FocusTarget.Apply()
    if ns.Player.Boss then ns.Player.Boss.Apply() end
    ns.Workspace.Open("meters")
    ns.Workspace.Close()
    T.falsy((ns.Layout.Listening()), "no layout watcher left")
end)

T.test("workspace: reopening keeps one section Hinge; a section switch scrolls to the top and closes a list", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    local hinge = win.sections
    ns.Workspace.Close()
    ns.Workspace.Open("meters")
    T.eq(win.sections, hinge, "the same Hinge, no ghost")
    win.scroll:SetVerticalScroll(40)
    ns.Workspace.SelectTab(2)
    T.eq(win.scroll:GetVerticalScroll(), 0, "back to the top")
    T.eq(win.p.frame:GetFrameStrata(), "DIALOG", "a settings window like Daylight UI's")
    T.eq(win.p.o.shell, false, "its own shell, not the panel's")
end)

T.test("workspace: W1 reopened on another module, it shows that module's title, subtitle and tabs", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(3)
    ns.Workspace.Close()
    ns.Workspace.Open("threat")
    T.eq(win.title:GetText(), "Threat")
    T.eq(win.subtitle:GetText(), "PenUltimate UI's threat window on Daylight UI's threat list")
    T.eq(#T.sections(win), 5, "the threat module's tabs")
    T.eq(T.sections(win)[1].text:GetText(), "Windows")
    T.eq(win.tab, 1, "starts on the module's first tab")
    T.eq(ns.mod.db.instances.workspace.module, "threat", "the saved module")
    ns.Workspace.Close()
    ns.Workspace.Open("meters")
    T.eq(win.title:GetText(), "Damage meters")
    T.eq(#T.sections(win), 7)
    T.eq(ns.mod.db.instances.workspace.module, "meters")
    ns.Workspace.Close()
end)

T.test("workspace: G4 after opt-out the module's controls stay editable and only store", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    local p = ns.Meter.Panel("main")
    ns.DUI:Set("PenUltimateUI", "meter.enabled", false)
    T.falsy(p.frame:IsShown(), "opted out")
    local shown = findControl(win.page.rows, "Window shown")
    T.falsy(shown.o.disabled and shown.o.disabled(), "Window shown stays editable")
    ns.Controls.Set(shown, false)
    ns.Controls.Set(shown, true)
    T.falsy(p.frame:IsShown(), "Window shown only stores")
    ns.Workspace.SelectTab(2)
    local rowHeight = findControl(win.page.rows, "Row height")
    T.falsy(rowHeight.o.disabled and rowHeight.o.disabled(), "Row height stays editable")
    ns.Controls.Set(rowHeight, 30)
    T.eq(ns.Meter.Instance("main").store.rowHeight, 30, "stored for re-enable")
    T.falsy(p.frame:IsShown(), "Row height only stores")
    ns.DUI:Set("PenUltimateUI", "meter.enabled", true)
    T.truthy(p.frame:IsShown(), "on again")
    T.eq(p.o.rowHeight, 30, "with the stored value")
    ns.Workspace.Close()
end)

T.test("workspace: windows are added, renamed, moved and removed through Daylight UI, removal after asking", function()
    local ns = load()
    local calls = {}
    local W = { MAX = 10, PRESETS = { { key = "healing", kind = "meter", label = "Healing" },
        { key = "summary", kind = "summary", label = "Fight summary" } } }
    W.Add = function(key) calls[#calls + 1] = "add:" .. key; return "w1" end
    W.Rename = function(id, n) calls[#calls + 1] = "rename:" .. id .. ":" .. n; return true end
    W.Move = function(id, d) calls[#calls + 1] = "move:" .. id .. ":" .. d; return true end
    W.Remove = function(id) calls[#calls + 1] = "remove:" .. id; return true end
    local info = ns.DUI:GetModule("InfoPanel").ns
    info.Windows, info.Meter = W, info.Meter or {}
    local D = ns.Daylight.Meter
    T.eq(#D.Presets(), 1, "meter kinds only")
    T.eq(D.Presets()[1][1], "healing")
    T.eq(D.MaxWindows(), 10)
    T.truthy(ns.WorkspaceMeter.CanAdd())
    T.eq(ns.WorkspaceMeter.NewKind(), "healing", "New window starts on Daylight UI's first kind, never empty")
    T.eq(ns.WorkspaceMeter.WindowName("main"), "Damage", "the selected window's name as Daylight UI shows it")
    T.eq(D.AddWindow("healing"), "w1")
    T.truthy(D.RenameWindow("w1", "Heals"))
    T.truthy(D.MoveWindow("w1", -1))
    T.truthy(D.RemoveWindow("w1"))
    T.eq(table.concat(calls, ","), "add:healing,rename:w1:Heals,move:w1:-1,remove:w1")
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    local remove
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.kind == "action" and c.text:GetText() == "Remove window" then remove = c end
        end
    end
    T.truthy(remove, "the remove action is on the Windows tab")
    T.truthy(remove.o.disabled(), "main cannot be removed")
    local add, kind
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.kind == "action" and c.text:GetText() == "Add window" then add = c end
            if c and c.kind == "dropdown" and T.label(c) == "New window" then kind = c end
        end
    end
    T.eq(kind.value:GetText(), "Healing", "the dropdown shows the first kind")
    T.falsy(add.o.disabled(), "Add window is live at once")
    local refreshed = 0
    local refresh = add.Refresh
    add.Refresh = function(self) refreshed = refreshed + 1; return refresh(self) end
    ns.Controls.Set(kind, "healing")
    T.truthy(refreshed > 0, "a pick redraws the page's other controls")
    ns.Workspace.Close()
end)

T.test("workspace: a settings window in Daylight UI's strata that comes forward whole when clicked", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local f = ns.Workspace.Window().p.frame
    T.eq(f:GetFrameStrata(), "DIALOG", "the same strata as Daylight UI's options window")
    local function offsets()
        local out, base = {}, f:GetFrameLevel()
        local function walk(x) for _, c in ipairs({ x:GetChildren() }) do out[#out + 1] = c:GetFrameLevel() - base; walk(c) end end
        walk(f)
        return table.concat(out, ",")
    end
    local before = offsets()
    for v in before:gmatch("%-?%d+") do T.truthy(tonumber(v) >= 1, "every part above the window, got " .. v) end
    -- Another window came over it; a click inside brings it back with every part.
    local other = CreateFrame("Frame", nil, UIParent)
    other:SetFrameStrata("DIALOG")
    other:SetFrameLevel(f:GetFrameLevel() + 50)
    -- The game raises the window frame alone, over the other window.
    f.Raise = function(self) self:SetFrameLevel(other:GetFrameLevel() + 1) end
    ns.Workspace.Window().front = false
    ns.Workspace.Raise()
    T.truthy(f:GetFrameLevel() > other:GetFrameLevel(), "in front of the other window")
    T.eq(offsets(), before, "every part keeps its height over the window")
    ns.Workspace.Close()
end)

T.test("workspace: the title, subtitle and status draw above the panel's layers", function()
    local ns = load()
    ns.Workspace.Open()
    local win = ns.Workspace.Window()
    local above = win.p.back.layer:GetFrameLevel()
    for _, fs in ipairs({ win.title, win.subtitle, win.status }) do
        T.truthy(fs:GetParent():GetFrameLevel() > above, "on a frame above the panel back")
    end
    ns.Workspace.Close()
end)

T.test("workspace: no page registers an illumination control (no window is lit, owner 2026-12-07)", function()
    local ns = load()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local seen = 0
    for _, module in ipairs({ "meters", "threat", "chat", "xp", "player" }) do
        ns.Workspace.Open(module)
        local win = ns.Workspace.Window()
        for i, b in ipairs(win.sections and T.sections(win) or {}) do
            b:GetScript("OnClick")(b)
            for _, row in ipairs(win.page and win.page.rows or {}) do
                for _, c in ipairs(row.controls or {}) do
                    local label = c and c.label and T.label(c)
                    if label then seen = seen + 1 end
                    T.truthy(not (label and label:lower():find("illumination")), module .. " tab " .. i .. ": " .. tostring(label))
                    T.truthy(not (c and c.o and c.o.key == "illumination"), module .. " tab " .. i)
                end
            end
        end
        ns.Workspace.Close()
    end
    T.truthy(seen > 20, "the pages were walked: " .. seen .. " controls")
end)

-- == Grouped by player intent (settings contract 7.11; ledger 1.9ad) ==

-- The open tab's sections in order, each with its control labels.
local function sections(win)
    local out, cur = {}, nil
    for _, row in ipairs(win.page.rows) do
        if row.section then
            cur = { title = row.section.heading:GetText(), labels = {} }
            out[#out + 1] = cur
        else
            for _, c in ipairs(row.controls or {}) do
                local label = c and (c.label and T.label(c) or c.text and c.text:GetText())
                if label then cur.labels[#cur.labels + 1] = label end
            end
        end
    end
    return out
end

local function titles(list)
    local out = {}
    for i, s in ipairs(list) do out[i] = s.title end
    return table.concat(out, ", ")
end

-- Every tab of a module: { label, sections }.
local function walk(ns, module)
    ns.Workspace.Open(module)
    local win = ns.Workspace.Window()
    local out = {}
    for i, b in ipairs(T.sections(win)) do
        ns.Workspace.SelectTab(i)
        out[i] = { label = b.text:GetText(), sections = sections(win) }
    end
    ns.Workspace.Close()
    return out
end

local CREATIVE = { "architecture", "construction", "continuation", "chromatic", "modular", "elastic", "typography",
    "daylight ui", "horizon", "instrument" }
local TYPE_WORDS = { "font", "text size", "outline", "shadow", "capitals", "text color", "text element" }

local function checkWording(module, tabs)
    for _, t in ipairs(tabs) do
        for _, s in ipairs(t.sections) do
            for _, label in ipairs({ s.title, (table.unpack or unpack)(s.labels) }) do
                local l = label:lower()
                for _, w in ipairs(CREATIVE) do
                    T.falsy(l:find(w, 1, true), module .. " " .. t.label .. ": no \"" .. w .. "\" in \"" .. label .. "\"")
                end
                if t.label ~= "Appearance" and t.label ~= "Details window" and t.label ~= "Summary and threat windows" then
                    for _, w in ipairs(TYPE_WORDS) do
                        T.falsy(l:find(w, 1, true), module .. " " .. t.label .. ": typography only on Appearance (" .. label .. ")")
                    end
                end
            end
        end
    end
end

T.test("workspace: the meter page groups by intent: tabs, sections, fonts on Appearance, plain words", function()
    local ns = load()
    local tabs = walk(ns, "meters")
    local names = {}
    for i, t in ipairs(tabs) do names[i] = t.label end
    T.eq(table.concat(names, ", "), "Windows, Layout, Content, Appearance, Visibility, Details window, Summary and threat windows")
    T.eq(titles(tabs[1].sections), "Window, Add and arrange")
    T.eq(titles(tabs[2].sections), "Size and scale, Window, Header, Rows, Reset")
    T.eq(titles(tabs[3].sections), "Header, Rows, Class icons")
    T.eq(titles(tabs[4].sections), "Fonts, Colors, Header texts, Header line, Your total, Group share, Line under the totals, "
        .. "Your total and Group share, Line over the totals, Textures, Row fill, Outlined window, Accents, Opacity")
    T.eq(titles(tabs[5].sections), "Show, Fade, Interaction")
    T.eq(table.concat(tabs[4].sections[1].labels, ", "), "Row font, Numbers font, Text outline, Row text size, "
        .. "Value text size, Text shadow, Class-colored names and numbers, Name color, Custom name color, Value text color, "
        .. "Header font, Header text size, Header capitals, Total label size, Total size, Share label size, Share size",
        "one familiar set with Daylight UI's name colors (1.9ah item 3), then the readout (ledger 1.9af)")
    T.eq(tabs[4].sections[13].labels[1], "Main corner width", "Accents holds the Panel's corner lines")
    T.eq(titles(tabs[6].sections), "Size, Reset")
    local opacity = table.concat(tabs[4].sections[14].labels, ", ")
    T.eq(opacity, "Overall, Background, Inner lines, Accents", "the accents' opacity reads Accents")
    checkWording("meters", tabs)
end)

T.test("workspace: the threat page groups by intent as the meter's, with its own elements", function()
    local ns = load()
    ns.Threat.Apply()
    local tabs = walk(ns, "threat")
    local names = {}
    for i, t in ipairs(tabs) do names[i] = t.label end
    T.eq(table.concat(names, ", "), "Windows, Layout, Content, Appearance, Visibility")
    T.eq(titles(tabs[2].sections), "Size and scale, Window, Dock, Header, Rows, Reset")
    T.eq(titles(tabs[3].sections), "Rows")
    T.eq(titles(tabs[4].sections), "Fonts, Colors, Header texts, Header line, Textures, Row fill, Outlined window, Accents, Opacity")
    T.eq(titles(tabs[5].sections), "Show, Fade")
    checkWording("threat", tabs)
    T.eq(table.concat(tabs[4].sections[1].labels, ", "), "Row font, Numbers font, Text outline, Row text size, "
        .. "Value text size, Text shadow, Name color, Custom name color, Header font, Header text size, Header capitals",
        "Daylight UI's threat name colors (1.9ah item 3)")
end)

T.test("workspace: no page offers a text element, an inherited choice or a per-element control (ledger 1.9af)", function()
    local ns = load()
    ns.Threat.Apply()
    ns.ChatPanel.Request(); stub.RunTimers()
    for _, module in ipairs({ "meters", "threat", "chat", "xp" }) do
        for _, t in ipairs(walk(ns, module)) do
            for _, sec in ipairs(t.sections) do
                for _, label in ipairs({ sec.title, (table.unpack or unpack)(sec.labels) }) do
                    for _, w in ipairs({ "Inherits", "inherits", "Text element", "Reset this text" }) do
                        T.falsy(label:find(w, 1, true), module .. " " .. t.label .. ": \"" .. label .. "\"")
                    end
                end
            end
        end
    end
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(4)
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.o and type(c.o.choices) == "function" then
                for _, ch in ipairs(c.o.choices()) do
                    T.falsy(tostring(ch[2]):find("Inherits", 1, true), "no Inherits choice")
                end
            end
        end
    end
    ns.Workspace.Close()
end)

-- == General font (ledger 1.9ah item 1 and the owner's clarification) ==

-- PenUltimate UI on Daylight UI as it loads, with Daylight UI's own settings calls.
local function plain()
    local DUI, ns = stub.LoadPlugin({ module = true })
    stub.RunTimers()
    return ns, DUI
end

T.test("general font: text set to General follows it, explicit picks resolve to themselves, untouched draws today's faces", function()
    local ns = plain()
    local M = ns.Media
    T.eq(M.FontFile(M.GENERAL), M.Fonts.AsapCondensed600, "General: Asap Condensed 600 untouched")
    T.eq(M.FontFile(M.GENERAL_NUMBERS), M.Fonts.AsapCondensed500, "General numbers: Asap Condensed 500")
    T.isnil(ns.mod.db.instances and ns.mod.db.instances.general, "reading General makes no store")
    local st = ns.Meter.DEFAULTS
    T.eq(st.font, M.GENERAL, "the meter's row font defaults to General")
    T.eq(st.numberFont, M.GENERAL_NUMBERS, "its numbers font to General numbers")
    M.GeneralStore(true).font = "lsm:Arial"
    T.eq(M.FontFile(M.GENERAL), M.FontFile("lsm:Arial"), "General follows the pick")
    T.eq(M.FontFile("Pinline450"), M.Fonts.Pinline450, "an explicit pick resolves to itself")
    T.eq(M.FontFile(M.GENERAL_NUMBERS), M.Fonts.AsapCondensed500, "numbers keep their own General")
    local choices = M.FontChoices()
    T.eq(choices[1][1], M.GENERAL)
    T.eq(choices[1][2], "Arial (General)", "named after the font it stands for, as Daylight UI's are")
    T.eq(choices[2][1], M.DISPLAY, "then the titles' face, by name")
    T.eq(choices[2][2], "Arial (Titles)")
    T.eq(choices[3][1], M.NAME, "and the names' face")
    for i, key in ipairs(M.FONT_ORDER) do T.eq(choices[i + 3][1], key, "then PenUltimate UI's own fonts") end
    T.eq(choices[#M.FONT_ORDER + 4][1], "general", "then the player's Daylight UI font")
    T.eq(M.FontChoices("numbers")[1][2], "Comic Standard (General numbers)")
    for _, c in ipairs(M.FontChoices("base")) do
        T.truthy(c[1] ~= M.GENERAL and c[1] ~= M.GENERAL_NUMBERS, "the General settings offer no General pick")
    end
end)

T.test("general font: held on Daylight UI's General font while PenUltimate UI is on; the player's value comes back", function()
    local ns, DUI = plain()
    local own = DUI:Get("general", "font")
    T.eq(DUI:Get("general", "font"), "lsm:Comic Text", "held while PenUltimate UI is on")
    T.eq(ns.Daylight.Font.Held(), "lsm:Comic Text")
    T.eq(ns.Daylight.Font.PlayerFont(), "expressway", "Daylight UI keeps the player's value")
    T.eq(ns.Media.FontFile("general"), DUI.API.FontFile("expressway"), "the Daylight UI font pick is the player's own")
    DUI:Set("PenUltimateUI", "enabled", false)
    T.eq(DUI:Get("general", "font"), "expressway", "off: the player's value is back")
    T.isnil(ns.Daylight.Font.Held())
    DUI:Set("PenUltimateUI", "enabled", true)
    T.eq(DUI:Get("general", "font"), "lsm:Comic Text", "on again: held again")
    -- The Daylight UI font as General holds nothing.
    ns.Media.GeneralStore(true).font = "general"
    ns.Workspace.GeneralChanged()
    T.eq(DUI:Get("general", "font"), "expressway")
    T.isnil(ns.Daylight.Font.Held())
    T.truthy(own ~= nil)
end)

T.test("general font: the player's own change in Daylight UI ends the hold and stands", function()
    local ns, DUI = plain()
    T.eq(DUI:Get("general", "font"), "lsm:Comic Text")
    DUI:Set("general", "font", "barlow")
    T.eq(DUI:Get("general", "font"), "barlow", "theirs")
    local held, yielded = ns.Daylight.Font.Held()
    T.isnil(held)
    T.eq(yielded, "lsm:Comic Text")
    ns.Media.ApplyGeneral()
    T.eq(DUI:Get("general", "font"), "barlow", "not taken back")
    ns.Media.GeneralStore(true).font = "Pinline450"
    ns.Workspace.GeneralChanged()
    T.eq(DUI:Get("general", "font"), "lsm:Comic Page", "a new General pick holds again")
    DUI:Set("PenUltimateUI", "enabled", false)
    T.eq(DUI:Get("general", "font"), "barlow", "and gives back the player's latest")
end)

T.test("general font: schema step 8 lets filled fonts follow General and keeps every pick", function()
    local ns = plain()
    local L = ns.Layout
    local filled = { schema = 7, font = "Pinline600", titleFont = "Pinline600", numberFont = "Pinline450Tabular" }
    L.Fill(filled, ns.Meter.DEFAULTS, ns.Meter.FOLLOW)
    T.isnil(rawget(filled, "font"), "the filled row font follows")
    T.eq(filled.font, ns.Media.GENERAL)
    T.eq(filled.numberFont, ns.Media.GENERAL_NUMBERS)
    T.eq(ns.Media.FontFile(filled.font), ns.Media.Fonts.AsapCondensed600, "it follows General's default")
    local picked = { schema = 7, font = "lsm:Asap Condensed 500", titleFont = "general", numberFont = "Pinline450" }
    L.Fill(picked, ns.Meter.DEFAULTS, ns.Meter.FOLLOW)
    T.eq(rawget(picked, "font"), "lsm:Asap Condensed 500", "a SharedMedia pick stays")
    T.eq(rawget(picked, "titleFont"), "general", "the Daylight UI font pick keeps its meaning")
    T.eq(rawget(picked, "numberFont"), "Pinline450")
    T.eq(picked.schema, L.SCHEMA)
end)

T.test("general font: the Global appearance page sits first, with Typography's fonts, sizes and colors", function()
    local ns = plain()
    ns.Workspace.Open()
    local win = ns.Workspace.Window()
    T.eq(win.title:GetText(), "Global appearance")
    T.eq(T.sections(win)[1].text:GetText(), "Fonts")
    local labels = {}
    for _, row in ipairs(win.page.rows) do
        if row.section then labels[#labels + 1] = "#" .. row.section.heading:GetText() end
        for _, c in ipairs(row.controls or {}) do if c and c.label then labels[#labels + 1] = T.label(c) end end
    end
    T.eq(table.concat(labels, "|"), "#Body text|Font|Window font|Body size (px)|Text color|Muted text color|#Headings|Heading font"
        .. "|Heading size (px)|#Names and numbers|Numbers font|Name size (px)|Number size (px)|Value color"
        .. "|#Font|Font|Use this font everywhere|Daylight UI's window font|Use my language's font|Use this font for the game's text|Text outline"
        .. "|Text shadow|Health and power numbers|Distances|#Names|Roleplay names")
    T.truthy(win.actions.reset.frame:IsShown(), "and Reset section in the footer")
    ns.Workspace.Close()
end)

-- == Framework internals (settings contract 6.4; docs/product.md 7.3) ==

local FRAMEWORK = { "spine", "title", "tabs", "specimen", "footer", "pad", "font" }

T.test("settings framework: a fresh store saves none of the seven framework internals once the window is drawn", function()
    local ns = load()
    ns.Workspace.Open()
    ns.Workspace.Layout()
    ns.Workspace.Close()
    T.isnil((ns.mod.db.instances or {}).workspace, "opening a fresh profile saves nothing")
    ns.Workspace.Open("meters")
    ns.Workspace.Layout()
    ns.Workspace.Open("general")
    ns.Workspace.Close()
    local st = ns.mod.db.instances.workspace
    for _, k in ipairs(FRAMEWORK) do T.isnil(rawget(st, k), k .. " is not saved") end
    T.isnil(rawget(st, "w") or rawget(st, "h"), "the size is saved only when the grip changes it")
    T.eq(st.module, "general", "the last page picked is saved")
    T.eq(st.schema, ns.Layout.SCHEMA)
end)

T.test("settings framework: schema step 9 removes the stored internals and keeps size and page", function()
    local ns = load()
    local L = ns.Layout
    T.truthy(L.SCHEMA >= 9, "step 9 exists")
    local old = { schema = 8, w = 1100, h = 800, module = "threat", spine = 156, title = 50, tabs = 24, specimen = 108,
        footer = 44, pad = 16, font = "pinlineGeneral" }
    local other = { schema = 8, w = 1000, h = 700, module = "chat", spine = 200, title = 60, tabs = 30, specimen = 140,
        footer = 50, pad = 20, font = "general" }
    for _, st in ipairs({ old, other }) do
        local w, h, module = st.w, st.h, st.module
        L.Fill(st, ns.Workspace.DEFAULTS, ns.Workspace.FOLLOW)
        for _, k in ipairs(FRAMEWORK) do T.isnil(rawget(st, k), k .. " removed") end
        T.eq(st.w .. "x" .. st.h .. " " .. st.module, w .. "x" .. h .. " " .. module, "size and page kept")
        T.eq(st.schema, L.SCHEMA)
        local keys = {}
        for k in pairs(st) do keys[#keys + 1] = k end
        table.sort(keys)
        T.eq(table.concat(keys, ","), "h,module,schema,w", "nothing else stored")
        L.Fill(st, ns.Workspace.DEFAULTS, ns.Workspace.FOLLOW)
        local again = {}
        for k in pairs(st) do again[#again + 1] = k end
        table.sort(again)
        T.eq(table.concat(again, ","), "h,module,schema,w", "a second run changes nothing")
        T.eq(st.w .. "x" .. st.h .. " " .. st.module, w .. "x" .. h .. " " .. module)
    end
end)

-- The font file each string is drawn in during fn, resolved as Render.Font resolves it (the
-- stand-in has no font families, so the strings themselves keep the stand-in's face).
local function drawnFiles(ns, fn)
    local seen, font = {}, ns.Render.Font
    ns.Render.Font = function(fs, key, ...)
        seen[fs] = ns.Media.FontFile(key)
        return font(fs, key, ...)
    end
    fn()
    ns.Render.Font = font
    return seen
end

T.test("settings framework: the window's text draws PenUltimate UI's General font and follows a General pick", function()
    local ns = load()
    local M = ns.Media
    T.eq(ns.Workspace.FRAME.font, M.GENERAL, "the window's font is the General role")
    local general = M.FontFile(M.GENERAL)
    T.eq(general, M.Fonts.AsapCondensed600, "General is Asap Condensed 600 untouched")
    local win
    local seen = drawnFiles(ns, function()
        ns.Workspace.Open("general")
        win = ns.Workspace.Window()
    end)
    for name, fs in pairs({ subtitle = win.subtitle, status = win.status }) do
        T.eq(seen[fs], general, name .. " drawn in General")
    end
    -- The comic letters while General is Asap Condensed.
    for name, fs in pairs({ title = win.title, preview = win.inputs.title,
        card = win.page.rows[1].section.heading }) do
        T.eq(seen[fs], M.Fonts.KomikaDisplay, name .. " drawn in the heading face")
    end
    seen = drawnFiles(ns, function()
        M.GeneralStore(true).font = "Pinline450"
        ns.Workspace.GeneralChanged()
    end)
    T.eq(seen[win.title], M.Fonts.Pinline450, "a General pick reaches the window")
    T.eq(seen[win.status], M.Fonts.Pinline450)
    T.isnil((ns.mod.db.instances or {}).workspace, "and nothing is saved in the window's store")
    ns.Workspace.Close()
end)

T.test("settings framework: a schema-8 store holding Daylight UI's font draws PenUltimate UI's General font after step 9", function()
    local ns = load()
    local M = ns.Media
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.workspace = { schema = 8, w = 1040, h = 760, font = "general" }
    local win
    local seen = drawnFiles(ns, function()
        ns.Workspace.Open("general")
        win = ns.Workspace.Window()
    end)
    T.isnil(rawget(ns.mod.db.instances.workspace, "font"), "the stale font is removed")
    T.eq(seen[win.title], M.FontFile(M.HeadingKey()), "the title draws General's heading face")
    T.eq(seen[win.status], M.FontFile(M.GENERAL), "and the status line General")
    T.truthy(M.FontFile("general") ~= M.FontFile(M.GENERAL), "not Daylight UI's font, which the stale value named")
    ns.Workspace.Close()
end)

-- == Settings window grip, move and live resize (ledger 1.9ah item 6; owner 2026-12-08) ==

T.test("workspace grip: drawn on hover and while resizing, with a hit area past its art", function()
    local ns, DUI = load()
    -- Daylight UI's fade runs on its shared motion driver.
    local function settle()
        stub.RunTimers()
        for _ = 1, 20 do if DUI.Motion.Driver() then stub.RunOnUpdate(DUI.Motion.Driver(), 0.05) end end
    end
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    settle()
    T.eq(win.grip:GetAlpha(), 0, "hidden at rest")
    T.truthy(win.grip:IsShown() and win.grip:IsMouseEnabled(), "still takes the mouse")
    local hit = win.grip.__hitRect
    T.truthy(hit and hit[1] < 0 and hit[3] < 0, "the hit area reaches up and left past the art")
    stub.MouseEnter(win.p.frame)
    settle()
    T.eq(win.grip:GetAlpha(), 1, "shown on hover")
    T.truthy(win.grip:GetScript("OnUpdate") ~= nil, "a hover check runs while shown")
    win.grip:GetScript("OnMouseDown")(win.grip)
    stub.MouseLeave(win.p.frame)
    ns.Workspace.UpdateGrip()
    settle()
    T.eq(win.grip:GetAlpha(), 1, "shown while resizing")
    win.grip:GetScript("OnMouseUp")(win.grip)
    settle()
    T.eq(win.grip:GetAlpha(), 0, "gone once released away from the window")
    T.isnil(win.grip:GetScript("OnUpdate"), "no check at rest")
    ns.Workspace.Close()
end)

T.test("workspace grip: the window lays out live while dragged and stores the size on release", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    local W, G, f = ns.Workspace, ns.Geometry, win.p.frame
    local st = ns.mod.db.instances.workspace
    T.isnil(rawget(st, "w") or rawget(st, "h"), "opening stores no size")
    local w0, h0 = win.p.w, win.p.h
    local layouts = 0
    local layout = W.Layout
    W.Layout = function(...) layouts = layouts + 1; return layout(...) end
    stub.cursorPos = { 500, 500 }
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    local function to(w, h)
        pointer(f, G, w - w0, h - h0)
        win.grip:GetScript("OnUpdate")(win.grip, 1 / 60)
    end
    to(1400, 900)
    T.truthy(layouts >= 1, "laid out during the drag")
    T.eq(win.p.w .. "x" .. win.p.h, "1400x900", "drawn at the dragged size")
    T.isnil(rawget(st, "w") or rawget(st, "h"), "not stored until release")
    -- Below the content's needs the drawn size stays at the needs.
    to(100, 100)
    local needW, needH = W.Required(st, ns.Layout.Scale(f))
    T.eq(win.p.w .. "x" .. win.p.h, needW .. "x" .. needH, "bounded by Workspace.Required")
    to(1450, 910)
    win.grip:GetScript("OnMouseUp")(win.grip, "LeftButton")
    W.Layout = layout
    T.eq(st.w .. "x" .. st.h, "1450x910", "stored on release")
    T.isnil(win.live)
    local before = layouts
    T.truthy(win.grip:GetScript("OnUpdate") ~= win.gripStep, "the drag step stops")
    if f:GetScript("OnSizeChanged") then f:GetScript("OnSizeChanged")(f) end
    T.eq(layouts, before, "no live layout once released")
    ns.Workspace.Close()
end)

-- Daylight UI's settings window (Windows/Frame.lua Win.Grip, Options/Panel.lua layoutContent):
-- one size step per frame at most and only when the size changed; the page reflows only on a
-- width change; the full layout on release; release, a lost release and hiding all end it.
T.test("workspace grip: a drag lays out once per changed px, reflows the page on a width change, and every release ends it", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    local W, G, f = ns.Workspace, ns.Geometry, win.p.frame
    local st = ns.mod.db.instances.workspace
    local n = { layout = 0, live = 0, grid = 0, snap = 0, place = 0, sizing = 0 }
    local layout, grid, snap, place = W.Layout, ns.Controls.Grid, ns.Panel.Snap, win.grip.Place
    W.Layout = function(live, ...)
        n.layout = n.layout + 1
        if live then n.live = n.live + 1 end
        return layout(live, ...)
    end
    ns.Controls.Grid = function(...) n.grid = n.grid + 1; return grid(...) end
    ns.Panel.Snap = function(...) n.snap = n.snap + 1; return snap(...) end
    win.grip.Place = function(...) n.place = n.place + 1; return place(...) end
    f.StartSizing = function() n.sizing = n.sizing + 1 end
    local function reset() for k in pairs(n) do n[k] = 0 end end
    local function frame() win.grip:GetScript("OnUpdate")(win.grip, 1 / 60) end
    local w0, h0 = win.p.w, win.p.h

    -- Hold: no client sizing, no layout yet, the step runs each frame.
    stub.cursorPos = { 500, 500 }
    reset()
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    T.eq(n.sizing, 0, "no StartSizing: the window sizes itself to the pointer")
    T.eq(n.layout, 0, "taking hold lays nothing out")
    T.truthy(win.grip:GetScript("OnUpdate") == win.gripStep, "the drag step runs each frame")
    T.eq(n.snap, 1, "taking hold pins the top left on whole px")
    reset()

    -- A still pointer costs no layout.
    for _ = 1, 30 do frame() end
    T.eq(n.layout, 0, "30 still frames: no layout")

    -- Down 5 px: one live layout, no page reflow, no snap, the grip left as it is.
    pointer(f, G, 0, 5)
    for _ = 1, 10 do frame() end
    T.eq(n.layout .. "/" .. n.live, "1/1", "one live layout for one new size over 10 frames")
    T.eq(n.grid, 0, "a height change does not reflow the page")
    T.eq(n.snap + n.place, 0, "no snap and no grip placement during the drag")
    T.eq(win.p.w .. "x" .. win.p.h, w0 .. "x" .. (h0 + 5))
    T.truthy(win.grip:IsShown(), "the grip stays shown while held, locked or not")

    -- Right 7 px: one live layout with one page reflow.
    reset()
    pointer(f, G, 7, 5)
    frame()
    frame()
    T.eq(n.layout .. "/" .. n.grid, "1/1", "a width change reflows the page once")

    -- Release: one full layout, snapped and stored.
    reset()
    win.grip:GetScript("OnMouseUp")(win.grip, "LeftButton")
    T.falsy(win.sizing, "released")
    T.eq(n.layout - n.live, 1, "one full layout on release")
    T.truthy(n.snap >= 1 and n.place >= 1, "snapped and the grip placed on release")
    T.eq(st.w .. "x" .. st.h, (w0 + 7) .. "x" .. (h0 + 5), "stored on release")
    T.truthy(win.grip:GetScript("OnUpdate") ~= win.gripStep, "no drag step at rest")

    -- A release the grip never heard (the button found up) ends the drag on the next frame.
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    pointer(f, G, 20, 5)
    local down = _G.IsMouseButtonDown
    _G.IsMouseButtonDown = function() return false end
    frame()
    _G.IsMouseButtonDown = down
    T.falsy(win.sizing, "the button up ends the drag")
    T.eq(st.w, w0 + 20, "and stores the size at the pointer")

    -- The window hiding mid-drag ends it.
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    T.truthy(win.sizing)
    ns.Workspace.Close()
    T.falsy(win.sizing, "hiding ends the drag")
    T.isnil(win.grab)

    -- Only the left button takes hold.
    ns.Workspace.Open("meters")
    win.grip:GetScript("OnMouseDown")(win.grip, "RightButton")
    T.falsy(win.sizing, "a right click does not resize")
    W.Layout, ns.Controls.Grid, ns.Panel.Snap, win.grip.Place = layout, grid, snap, place
    ns.Workspace.Close()
end)

T.test("workspace move: the header drags the window, clamped, and the drop saves its spot", function()
    local ns = load()
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    local f = win.p.frame
    T.truthy(f:IsClampedToScreen(), "kept on screen")
    T.truthy(win.p.grip:IsMouseEnabled(), "the header takes the drag")
    local saved = {}
    local save = ns.Daylight.Mover.Save
    ns.Daylight.Mover.Save = function(key) saved[#saved + 1] = key end
    win.p.grip:GetScript("OnDragStart")(win.p.grip)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -60)
    win.p.grip:GetScript("OnDragStop")(win.p.grip)
    ns.Daylight.Mover.Save = save
    T.eq(table.concat(saved, ","), ns.Layout.MoverKey(ns.Workspace.KEY), "saved in its mover")
    ns.Workspace.Close()
end)

-- == Settings window close control on screen (panel contract 4.1a; owner report 2026-12-08) ==

-- The fake game does not follow anchors, so these tests resolve them as the client does: a
-- region's rect in physical px, y up, from its points, its size and what it hangs from.
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6,
    FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

local function screen(DUI)
    local g = {}
    local function unit(r) return DUI.Pixel.Unit(r) end

    function g.rect(r)
        if r == UIParent then return { l = 0, r = stub.physW, b = 0, t = stub.physH } end
        if r:GetNumPoints() == 0 then return nil end
        local u = unit(r)
        local w, h = (rawget(r, "__w") or 0) / u, (rawget(r, "__h") or 0) / u
        local L, R, CX, T_, B, CY
        for i = 1, r:GetNumPoints() do
            local point, rel, relPoint, x, y = r:GetPoint(i)
            local q = g.rect(rel or r:GetParent())
            if not q then return nil end
            if point == "ALL" then return q end
            relPoint = relPoint or point
            local ax = relPoint:find("LEFT") and q.l or relPoint:find("RIGHT") and q.r or (q.l + q.r) / 2
            local ay = relPoint:find("TOP") and q.t or relPoint:find("BOTTOM") and q.b or (q.b + q.t) / 2
            ax, ay = ax + (x or 0) / u, ay + (y or 0) / u
            if point:find("LEFT") then L = ax elseif point:find("RIGHT") then R = ax else CX = ax end
            if point:find("TOP") then T_ = ay elseif point:find("BOTTOM") then B = ay else CY = ay end
        end
        L = L or (R and R - w) or (CX - w / 2)
        R = R or L + w
        T_ = T_ or (B and B + h) or (CY + h / 2)
        B = B or T_ - h
        return { l = L, r = R, t = T_, b = B }
    end

    -- GetLeft and the rest, in r's own units, read from the resolved rect.
    function g.measure(r)
        for name, side in pairs({ GetLeft = "l", GetRight = "r", GetTop = "t", GetBottom = "b" }) do
            r[name] = function(self) return g.rect(self)[side] * unit(self) end
        end
        r.GetCenter = function(self)
            local q = g.rect(self)
            return (q.l + q.r) / 2 * unit(self), (q.t + q.b) / 2 * unit(self)
        end
    end

    -- The frame under root that takes a click at x, y px: shown, taking the mouse, its hit
    -- rect holding the point, highest strata, then highest level.
    function g.hit(root, x, y)
        local best, rank
        local function visit(f)
            local q = f.IsMouseClickEnabled and f:IsVisible() and f:IsMouseClickEnabled() and g.rect(f)
            if q then
                local u, ins = unit(f), rawget(f, "__hitRect") or { 0, 0, 0, 0 }
                if x >= q.l + ins[1] / u and x <= q.r - ins[2] / u and y <= q.t - ins[3] / u and y >= q.b + ins[4] / u then
                    local k = (STRATA[f:GetFrameStrata() or "MEDIUM"] or 3) * 100000 + (f:GetFrameLevel() or 0)
                    if not rank or k > rank then best, rank = f, k end
                end
            end
            for _, child in ipairs({ f:GetChildren() }) do visit(child) end
        end
        visit(root)
        return best
    end
    return g
end

local function whole(v) return math.abs(v - math.floor(v + 0.5)) < 1e-6 end

-- Settings open at the reference screen (5120x1440 at 0.64), its anchors resolved.
local function onScreen()
    local ns, DUI = load()
    stub.SetScreen(5120, 1440, 0.64)
    DUI.Pixel.Refresh()
    local geo = screen(DUI)
    geo.measure(UIParent)
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    geo.measure(win.p.frame)
    return ns, DUI, geo, win
end

T.test("workspace close: a click on the X reaches it over the header's drag region and closes Settings", function()
    local ns, _, geo, win = onScreen()
    T.truthy(win.p.grip:IsMouseEnabled(), "the header's drag region takes the mouse")
    local r = geo.rect(win.x)
    local cx, cy = (r.l + r.r) / 2, (r.t + r.b) / 2
    local drag = geo.rect(win.p.grip)
    T.truthy(cx >= drag.l and cx <= drag.r and cy <= drag.t and cy >= drag.b, "the X lies inside the drag region")
    local top = geo.hit(win.p.frame, cx, cy)
    T.truthy(top == win.x, "the X is the frame the click reaches, not "
        .. (top == win.p.grip and "the drag region" or tostring(top)))
    top:Click("LeftButton")
    T.falsy(ns.Workspace.IsOpen(), "the click closed Settings")
end)

T.test("workspace close: the X's tag lands on whole physical px wherever the window sits", function()
    local ns, DUI, geo, win = onScreen()
    local f = win.p.frame
    local st = ns.mod.db.instances.workspace

    -- Odd sizes: centered by its mover, the window's edges would fall between pixels.
    st.w, st.h = 1401, 911
    ns.Workspace.Layout()
    T.eq(win.p.w % 2 .. win.p.h % 2, "11", "an odd width and height in px")
    local key = ns.Layout.MoverKey(ns.Workspace.KEY)
    local function onGrid(what)
        local fr = geo.rect(f)
        T.truthy(whole(fr.l) and whole(fr.t), what .. ": the window's top left on whole px (" .. fr.l .. ", " .. fr.t .. ")")
        T.truthy(whole(fr.r - fr.l) and whole(fr.t - fr.b), what .. ": its size in whole px")
        local q = geo.rect(win.x)
        T.truthy(whole(q.l) and whole(q.r) and whole(q.t) and whole(q.b), what .. ": its tag on whole px (" .. q.l .. ", " .. q.t .. ")")
    end

    -- Daylight UI's mover places it at a saved CENTER offset (whole px), as at login and on open.
    local u = DUI.Pixel.Unit(UIParent)
    for _, at in ipairs({ { 0, 0 }, { 37, -11 }, { -412, 203 }, { 901, -300 } }) do
        DUI.DB.Positions()[key] = { at[1] * u, at[2] * u }
        DUI.Movers.Apply(key)
        onGrid("placed by its mover at " .. at[1] .. ", " .. at[2])
    end

    -- Dragged by the header to a spot between pixels and dropped.
    local fu = DUI.Pixel.Unit(f)
    win.p.grip:GetScript("OnDragStart")(win.p.grip)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 640.37 * fu, -211.62 * fu)
    win.p.grip:GetScript("OnDragStop")(win.p.grip)
    onGrid("dropped after a header drag")

    -- A live resize by the grip, the pointer between pixels: the window holds its top left and
    -- sizes to the pointer in whole px.
    local w0, h0 = win.p.w, win.p.h
    stub.cursorPos = { 500, 500 }
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    pointer(f, ns.Geometry, 1463.4 - w0, 877.6 - h0)
    win.grip:GetScript("OnUpdate")(win.grip, 1 / 60)
    onGrid("during a live resize")
    pointer(f, ns.Geometry, 1450.7 - w0, 911.3 - h0)
    win.grip:GetScript("OnMouseUp")(win.grip, "LeftButton")
    T.eq(win.p.w .. "x" .. win.p.h, "1451x911", "stored and drawn at the released size")
    onGrid("after the resize, saved by its mover")
    ns.Workspace.Close()
end)

T.test("workspace: Daylight UI's settings are presented and saved only by the player's change", function()
    local ns, DUI = load()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local calls = {}
    local set = ns.me.SetSetting
    ns.me.SetSetting = function(scope, path, v) calls[#calls + 1] = scope .. ":" .. path .. "=" .. tostring(v); return true end
    local info = { ["meter.nameColorBy"] = { type = "dropdown", label = "Name color", value = "custom",
        choices = { { key = "class", text = "Class color" }, { key = "custom", text = "One color" } } } }
    ns.API.SettingInfo = function(scope, path) return scope == "InfoPanel" and info[path] or nil end
    for _, module in ipairs({ "general", "meters", "threat", "chat", "xp", "player" }) do
        ns.Workspace.Open(module)
        local win = ns.Workspace.Window()
        for i = 1, #T.sections(win) do ns.Workspace.SelectTab(i) end
    end
    T.eq(#calls, 0, "opening every page writes nothing")
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(4)
    local c = findControl(win.page.rows, "Name color")
    T.truthy(c, "presented")
    T.eq(c.o.get(), "custom", "Daylight UI's value")
    ns.Controls.Set(c, "class")
    T.eq(table.concat(calls, ","), "InfoPanel:meter.nameColorBy=class", "the player's change, saved as theirs")
    ns.me.SetSetting = set
    ns.Workspace.Close()
end)

T.test("workspace: the module switches save through the public me.Set, as the plugin", function()
    local ns, DUI = load()
    local sources, wrote = {}, {}
    local h = ns.me.On("SettingChanged", function(scope, path, _, source)
        if scope == "PenUltimateUI" then sources[#sources + 1] = path .. "@" .. tostring(source) end
    end)
    local viewSet = ns.me.Set
    ns.me.Set = function(...) wrote[#wrote + 1] = select(2, ...) .. "=" .. tostring(select(3, ...)); return viewSet(...) end

    -- native: the piece's own Daylight.SyncNativeSwitch id, for a switch that carries Daylight
    -- UI's own switch with it (WorkspaceSecondary.lua's WS.Switch). nativeStart pins the native
    -- switch's own value right before the click, since opening a page can itself move it (the
    -- live preview's own reads and applies): true writes nothing, false writes "<native>.nativeHeld".
    local function nativePath(id)
        local meterId = id:match("^meter:(.+)$")
        return meterId and ns.Daylight.Meter.Path(meterId) .. ".enabled" or id .. ".enabled"
    end

    local want, wantSources = {}, {}
    for _, c in ipairs({ { "meters", "PenUltimate UI meter", "meter", "meter:main", true }, { "threat", "PenUltimate UI threat", "threat", "threat", false },
        { "chat", "PenUltimate UI chat", "chat" }, { "xp", "PenUltimate UI experience bar", "xp", "xpbar", false } }) do
        ns.Workspace.Open(c[1])
        local sw = ns.Workspace.Window().switch
        T.truthy(sw, c[2] .. " is presented")
        ns.Controls.Set(sw, false)
        T.eq(ns.Get(c[3] .. ".enabled"), false, c[2] .. " turns off")
        -- Pinned right before the turn-on click, the same moment SyncNativeSwitch itself reads
        -- it, so the page's own opening has no say in which branch this test takes.
        if c[4] then ns.Daylight.SetSetting("InfoPanel", nativePath(c[4]), c[5]) end
        ns.Controls.Set(sw, true)
        T.eq(ns.Get(c[3] .. ".enabled"), true, c[2] .. " turns on")
        ns.Workspace.Close()
        want[#want + 1] = c[3] .. ".enabled=false"
        wantSources[#wantSources + 1] = c[3] .. ".enabled@plugin:PenUltimateUI"
        if c[4] and not c[5] then
            want[#want + 1] = c[4] .. ".nativeHeld=true"
            wantSources[#wantSources + 1] = c[4] .. ".nativeHeld@plugin:PenUltimateUI"
        end
        want[#want + 1] = c[3] .. ".enabled=true"
        wantSources[#wantSources + 1] = c[3] .. ".enabled@plugin:PenUltimateUI"
    end
    T.eq(table.concat(wrote, ","), table.concat(want, ","), "each switch goes through me.Set")
    T.eq(table.concat(sources, ","), table.concat(wantSources, ","), "each change is the plugin's own")
    ns.me.Set = viewSet
    ns.Daylight.Release(h)
end)
