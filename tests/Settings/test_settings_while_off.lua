local stub = require("stub")
local S = require("settings_off")
local P = require("parity")

-- The chat's, meters', threat window's and experience bar's pages while they are off (DECISIONS D15 Q4, D28;
-- docs/tasks/settings-while-off.yaml): looking saves nothing, an edit takes nothing of Daylight UI's, and
-- turning the module on draws what the page and its preview showed.

local PAGES = {
    { id = "xp", path = "xp.enabled", keys = { "xp" }, live = function(ns) return ns.XPBar.Bar() ~= nil and ns.XPBar.StoodIn() end,
        spec = function(ns) return ns.WorkspaceXP.Specimen().frame end },
    { id = "meters", path = "meter.enabled", keys = { "meter_main" },
        live = function(ns) local i = ns.Meter.Instance("main") return i ~= nil and i.held == true end,
        spec = function(ns) return ns.WorkspaceMeter.Specimen().frame end },
    { id = "threat", path = "threat.enabled", keys = { "threat" },
        live = function(ns) local i = ns.Threat.Instance() return i ~= nil and i.held == true end,
        spec = function(ns) return ns.WorkspaceThreat.Specimen().frame end },
    { id = "chat", path = "chat.enabled", keys = { "chat" }, live = function(ns) return ns.ChatPanel.State() == "taken" end,
        spec = function(ns) return ns.WorkspaceChat.Specimen().frame end },
}

-- How the module got to be off: its switch or PenUltimate UI's, from the login or in this session.
local WAYS = {
    { "off from the login", world = function(p) return S.world(p.path, false) end, on = function(ns, p) ns.Daylight.SetOwn(p.path, true) end },
    { "PenUltimate UI off from the login", world = function(p) return S.world(p.path, true, false) end,
        on = function(ns) ns.Daylight.SetOwn("enabled", true) end },
    { "switched off", met = true, world = function(p)
        local ns, DUI = S.world(p.path, true)
        ns.Daylight.SetOwn(p.path, false)
        for _ = 1, 3 do stub.RunTimers() end
        return ns, DUI
    end, on = function(ns, p) ns.Daylight.SetOwn(p.path, true) end },
}

local function settle() for _ = 1, 4 do stub.RunTimers() end end

-- Every way PenUltimate UI takes something of Daylight UI's, counted.
local function watched(ns)
    local n = { total = 0 }
    local function count(t, name)
        local was = t[name]
        t[name] = function(...)
            n.total = n.total + 1
            n[#n + 1] = name
            return was(...)
        end
    end
    count(ns.Daylight, "Take")
    for _, name in ipairs({ "Hold", "Paint", "HideTabs", "HideIcon", "MenuButton", "Input" }) do count(ns.Daylight.Chat, name) end
    for _, name in ipairs({ "RegisterMover", "RegisterFade", "StandIn", "Override", "Hook" }) do
        T.truthy(type(ns.me[name]) == "function", name)
        count(ns.me, name)
    end
    return n
end

for _, p in ipairs(PAGES) do
    for _, way in ipairs(WAYS) do
        T.test(("settings while off: %s, %s: looking saves nothing, edits touch nothing live, and on draws them"):format(p.id, way[1]), function()
            local ns, DUI = way.world(p)
            local M = DUI.Movers
            local key = ns.Layout.MoverKey(p.id == "meters" and "meter.main" or p.id)
            if not way.met then
                for _, k in ipairs(p.keys) do T.isnil(ns.Layout.Peek(k), k .. ": nothing saved at the login") end
                T.isnil(M.Get(key), "no mover")
            end
            T.falsy(p.live(ns), "not live")
            ns.Workspace.Open(p.id)
            local took = watched(ns)
            local saved = S.text(DUI.DB.Active())
            S.each(ns, p.id, function() end)
            if not way.met then
                for _, k in ipairs(p.keys) do T.isnil(ns.Layout.Peek(k), k .. ": looking saves nothing") end
            end
            T.eq(S.text(DUI.DB.Active()), saved, "the profile is as it was")

            -- Each of PenUltimate UI's own rows that takes input now gets another value, the scale of a mover included,
            -- but the chat's look, whose other choice puts most of the page to rest.

            local wrote, was = 0, {}
            S.each(ns, p.id, function(name, c)
                if S.Rests(c) or S.Hides(c) or not S.Mine(ns, c) or name == "Appearance / Window look" or name == "Windows / Window" then return end
                was[name] = S.text(c.o.get())
                ns.Controls.Set(c, S.Another(c))
                T.truthy(S.text(c.o.get()) ~= was[name], name .. " takes an edit")
                wrote = wrote + 1
            end)
            T.truthy(wrote >= 25, wrote .. " rows edited")
            settle()
            T.eq(table.concat(took, " "), "", "nothing of Daylight UI's is taken")
            T.falsy(p.live(ns), "still not live")
            if not way.met then T.isnil(M.Get(key), "still no mover") end

            local shown = {}
            S.each(ns, p.id, function(name, c) if c.o.get then shown[name] = S.text(c.o.get()) end end)
            ns.Workspace.SelectTab(1)
            settle()
            local win = ns.Workspace.Window()
            T.eq(win.specimen:GetAlpha(), ns.Workspace.OFF.alpha, "the preview is dimmed")
            local off = ns.WorkspacePreview.NOTE[ns.IsOn("enabled") and "off" or "master"]
            T.eq(win.inputs.note:GetText(), off, "with its note")
            local function pieces()
                local f = p.spec(ns)
                return P.Pieces({ frames = { f }, alpha = { [f] = 1 }, names = {}, unit = P.Screen(win.specimen) })
            end
            local before = pieces()
            T.truthy(#before > 3, #before .. " pieces drawn")

            way.on(ns, p)
            settle()
            T.truthy(p.live(ns), "live once on")
            ns.Workspace.Refresh()
            settle()
            T.eq(win.specimen:GetAlpha(), 1, "the preview at full strength")
            local bad = {}
            S.each(ns, p.id, function(name, c)
                if c.o.get and not S.Hides(c) and S.text(c.o.get()) ~= shown[name] then
                    bad[#bad + 1] = name .. ": " .. tostring(shown[name]) .. " -> " .. S.text(c.o.get())
                end
            end)
            T.eq(table.concat(bad, "\n"), "", "every row that shows reads what was set")
            ns.Workspace.SelectTab(1)
            settle()

            -- The fake game lays out no chat: test_chat.lua compares its preview over a chat with sizes.

            if p.id ~= "chat" then
                T.eq(P.Text(P.Match(before, pieces(), 0.6), 12), P.Text({}, 12), "the preview draws the same")
            end
            ns.Workspace.Close()
        end)
    end
end

local function find(ns, id, name)
    local got
    S.each(ns, id, function(at, c) if at == name then got = got or c end end)
    return got
end

local function press(c)
    T.falsy(S.Rests(c), S.label(c) .. " takes a click")
    c.hit:GetScript("OnClick")(c.hit, "LeftButton")
end

-- Chooses key in the menu control c opens.
local function choose(ns, c, key)
    local menu, picked = ns.Controls.Menu, false
    ns.Controls.Menu = function(_, o)
        for _, ch in ipairs(o.choices()) do picked = picked or ch[1] == key end
        o.set(key)
    end
    press(c)
    ns.Controls.Menu = menu
    T.truthy(picked, key .. " is a choice")
end

T.test("settings while off: meter windows are added, set up, hidden, shown and removed, and each stands as set once on", function()
    local ns, DUI = S.world("meter.enabled", false)
    local WM = ns.WorkspaceMeter
    ns.Workspace.Open("meters")
    ns.Workspace.SelectTab(1)
    press(find(ns, "meters", "Windows / Add window"))
    local id = WM.selected
    T.truthy(id ~= "main", "the new window is selected")
    local key = ns.Meter.Key(id)
    T.isnil(ns.Layout.Peek(key), "nothing of PenUltimate UI's saved for it yet")
    ns.Controls.Set(find(ns, "meters", "Layout / Width"), 333)
    ns.Controls.Set(find(ns, "meters", "Windows / Window shown"), false)
    T.eq(ns.Layout.Peek(key).w .. " " .. tostring(ns.Layout.Peek(key).shown), "333 false")
    T.isnil(ns.Layout.Peek("meter_main"), "the main window has none")
    press(find(ns, "meters", "Windows / Show every window"))
    T.eq(ns.Layout.Peek(key).shown, true, "shown again")
    T.isnil(ns.Layout.Peek("meter_main"), "a window that shows is left alone")

    ns.Daylight.SetOwn("meter.enabled", true)
    settle()
    T.eq(ns.Meter.Instance(id).store.w, 333, "at its width")
    T.eq(ns.Meter.Instance(id).store.inherited, true, "its spot taken")
    ns.Daylight.SetOwn("meter.enabled", false)
    settle()

    for _, met in ipairs({ true, false }) do
        if not met then
            press(find(ns, "meters", "Windows / Add window"))
            id = WM.selected
            key = ns.Meter.Key(id)
            ns.Controls.Set(find(ns, "meters", "Layout / Width"), 444)
        end
        local what = met and "a window that was on this session" or "one that never was"
        choose(ns, find(ns, "meters", "Windows / Remove window"), "yes")
        T.eq(WM.selected, "main")
        T.isnil(ns.Layout.Peek(key), what .. ": its settings go with it")
    end
    ns.Workspace.Close()
end)

T.test("settings while off: a meter set up before it is on starts where Daylight UI's stands then", function()
    local ns = S.world("meter.enabled", false)
    ns.Controls.Set(find(ns, "meters", "Layout / Row height"), 24)
    local at = CreateFrame("Frame", nil, UIParent)
    at:SetSize(200, 100)
    local center = rawget(UIParent, "GetCenter")
    UIParent.GetCenter = function() return 1000, 700 end
    at.GetCenter = function() return 1300, 500 end
    ns.Daylight.Meter.Window = function() return at end
    ns.Daylight.SetOwn("meter.enabled", true)
    settle()
    UIParent.GetCenter = center
    local st = ns.Meter.Instance("main").store
    T.eq(st.home.x .. " " .. st.home.y .. " " .. st.rowHeight, "300 -200 24")
    ns.Workspace.Close()
end)

T.test("settings while off: Use global, Follow global and Reset section work with nothing saved", function()
    for _, p in ipairs({ { "xp", "Appearance / Border opacity", "xp" }, { "chat", "Appearance / Border opacity", "chat" },
        { "threat", "Appearance / Border opacity", "threat" }, { "meters", "Appearance / Border opacity", "meter_main" } }) do
        local ns = S.world(S.PAGES[p[1]], false)
        ns.Links.SetGlobal("panel.borderOpacity", 0.3)
        local c = find(ns, p[1], p[2])
        T.near(c.o.get(), 30, 1e-6, p[1] .. ": reads the global value")
        T.eq(c.o.source.state(), "global")
        T.isnil(ns.Layout.Peek(p[3]), "reading makes no store")
        ns.Controls.Set(c, 70)
        T.eq(c.o.source.state(), "local")
        c.o.source.use()
        T.near(c.o.get(), 30, 1e-6, p[1] .. ": Use global")
        ns.Controls.Set(c, 70)
        local win = ns.Workspace.Window()
        for i, tab in ipairs(ns.Workspace.TabLabels(p[1])) do if tab == "Appearance" then ns.Workspace.SelectTab(i) end end
        local follow, reset = win.pageTab.actions.follow, win.pageTab.actions.reset
        T.falsy(follow.disabled(), "Follow global takes a click")
        follow.run()
        T.near(c.o.get(), 30, 1e-6, p[1] .. ": Follow global")
        ns.Controls.Set(c, 70)
        T.falsy(reset.disabled())
        reset.run()
        T.near(c.o.get(), 30, 1e-6, p[1] .. ": Reset section")
        ns.Workspace.Close()
    end
end)
