local stub = require("stub")
local clip = require("chat_clip")

-- The Settings preview column (docs/tasks/p3-preview-c1.yaml; plan
-- docs/tasks/p3-settings-preview-column-plan.md 1.2 to 1.5, 3.2): its geometry at three UI
-- scales, the section Hinge in place of the tab strip, every page's preview in the column's
-- world, a grip drag that never redraws the world, and previews wider than the world drawn smaller (D15).

local function player()
    return { name = "Pinno", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load(sc)
    sc = sc or { 5120, 1440, 0.64 }
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(sc[1], sc[2], sc[3])
    end })
    ns.mod.db.player.enabled = true
    ns.mod.db.target = ns.mod.db.target or {}
    ns.mod.db.target.enabled = true
    ns.Player.Apply()
    ns.Player.Target.Apply()
    return DUI, ns
end

-- Frame f's rect in px of the window's scale: l, r, t, b with y down from the screen's top.
local function rect(ns, win, f)
    local l, r, t, b = clip.Screen(f)
    local u = ns.Geometry.Px(win.p.frame, 1) * win.p.frame:GetEffectiveScale()
    return l / u, r / u, t / u, b / u
end

local SCALES = { { 5120, 1440, 0.64 }, { 5120, 1440, 0.5333 }, { 1920, 1080, 1 } }

-- == Geometry ==

for _, sc in ipairs(SCALES) do
    T.test(("preview column: 507 px at UI scale %s, under the header to the footer, the 1.2 table inside it"):format(sc[3]),
        function()
            local _, ns = load(sc)
            ns.Workspace.Open("player")
            local W, win = ns.Workspace, ns.Workspace.Window()
            local f = win.p.frame
            local s = ns.Layout.Scale(f)
            local function P(n) return ns.Layout.Px(n, s) end
            local C, K = ns.WorkspacePreview.COLUMN, ns.Style.KIT
            T.eq(W.FRAME.preview, 507, "the widest default preview with its inset and the padding")
            local fl, fr, ft, fb = rect(ns, win, f)
            local cl, cr, ct, cb = rect(ns, win, win.column)
            T.near(cr - cl, P(507), 1e-6, "the column's width")
            T.near(cr, fr, 1e-6, "at the window's right edge")
            T.near(ft - ct, ns.Panel.Top(win.p), 1e-6, "from under the header")
            T.near(cb - fb, P(W.FRAME.footer), 1e-6, "to the footer's top")

            -- The world: the column less its padding across, at its least height, under the head.
            local wl, wr, wt, wb = rect(ns, win, win.specimen)
            T.near(wr - wl, P(507) - 2 * P(C.padX), 1e-6, "the world's width")
            T.near(wl - cl, P(C.padX), 1e-6, "padX in")
            T.near(ct - wt, P(C.padY) + P(K.control) + P(C.gap), 1e-6, "under the head and its gap")
            T.near(wt - wb, win.specH, 1e-6, "the world's height")
            T.eq(win.specH, P(271), "the least world")
            T.truthy(win.specimen:DoesClipChildren(), "the world clips what runs past it")

            -- The column's inputs fit the window at its smallest: no scroll at the least world.
            local colH = ct - cb
            T.truthy(win.columnH <= colH + 1e-6, ("the inputs fit: %d of %d"):format(win.columnH, colH))
            T.truthy(fl < cl, "the column inside the window")
            ns.Workspace.Close()
        end)
end

-- == The section Hinge ==

T.test("preview column: the section Hinge names every Party section, picks one, and keeps saved views", function()
    local _, ns = load()
    ns.Workspace.Open("party")
    local W, win = ns.Workspace, ns.Workspace.Window()
    local labels = W.TabLabels("party")
    T.eq(#labels, 13, "Party has thirteen sections")
    local choices = win.sections.o.choices()
    T.eq(#choices, 13, "the Hinge lists every one")
    for i, ch in ipairs(choices) do T.eq(ch[2], labels[i], "section " .. i) end
    T.truthy(win.sections.frame:IsShown() and win.sectionLabel:IsShown(), "shown for a module with sections")
    T.eq(win.sectionLabel:GetText(), "Section")
    T.eq(win.sections.value:GetText(), labels[1])

    -- A pick through the Hinge shows that section, scrolled to the top.
    win.scroll:SetVerticalScroll(40)
    ns.Controls.Set(win.sections, 4)
    T.eq(win.tab, 4)
    T.eq(win.sections.value:GetText(), labels[4], "the Hinge names it")
    T.eq(win.scroll:GetVerticalScroll(), 0)

    -- The keys open its list; Escape closes the list and keeps the window.
    T.truthy(win.sections:Key("DOWN"), "Down opens the list")
    T.truthy(ns.Controls.PopupShown(), "the list is open")
    ns.Workspace.Escape()
    T.falsy(ns.Controls.PopupShown(), "Escape closes the list")
    T.truthy(ns.Workspace.IsOpen(), "and leaves Settings open")

    -- A saved view comes back on its section.
    local view = W.View()
    ns.Controls.Set(win.sections, 2)
    T.truthy(W.ShowView(view))
    T.eq(win.tab, 4, "the view's section")
    T.falsy(W.SelectTab(14), "no fourteenth section")
    T.eq(win.tab, 4)
    ns.Workspace.Escape()
    T.falsy(ns.Workspace.IsOpen(), "Escape closes Settings")
end)

T.test("preview column: a module with one section shows no Hinge, its controls start under the page head", function()
    local _, ns = load()
    ns.Workspace.Open("npc")
    local win = ns.Workspace.Window()
    T.eq(#ns.Workspace.TabLabels("npc"), 1)
    T.falsy(win.sections.frame:IsShown() or win.sectionLabel:IsShown(), "no Hinge")
    local _, _, ft = rect(ns, win, win.p.frame)
    local _, _, st = rect(ns, win, win.scroll)
    local s = ns.Layout.Scale(win.p.frame)
    T.near(ft - st, ns.Panel.Top(win.p) + ns.Layout.Px(ns.Style.SHELL.head.top, s) + ns.Controls.PageHeadPx(s, ns.Workspace.TYPE),
        1e-6, "the controls under the title bar and the page head")
    ns.Workspace.Close()
end)

-- == Every existing preview in the column ==

T.test("preview column: every existing preview draws in the world", function()
    local _, ns = load()
    local function inWorld(win, frame, what)
        local p = frame
        while p and p ~= win.specimen do p = p:GetParent() end
        T.truthy(p == win.specimen, what .. ": in the world")
        T.truthy(frame:IsVisible(), what .. ": shown")
    end
    for _, page in ipairs({
        { "player", 1, function() return ns.WorkspacePlayer.Preview().Frame().frame end, "Player" },
        { "target", 1, function() return ns.WorkspacePlayer.Target.Preview().Frame().frame end, "Target" },
        { "general", 1, function()
            for _, c in ipairs({ ns.Workspace.Window().specimen:GetChildren() }) do if c:IsShown() then return c end end
        end, "Typography" },
        { "general", 2, function() return ns.WorkspacePreview.Sample().Frame().frame end, "Unit frames" },
        { "meters", 1, function() return ns.WorkspaceMeter.Specimen().frame end, "Damage meters" },
        { "threat", 1, function() return ns.WorkspaceThreat.Specimen().frame end, "Threat" },
        { "xp", 1, function() return ns.WorkspaceXP.Specimen().frame end, "Experience bar" },
        { "chat", 1, function() return ns.WorkspaceChat.Specimen().frame end, "Chat" },
    }) do
        ns.Workspace.Open(page[1])
        ns.Workspace.SelectTab(page[2])
        local win = ns.Workspace.Window()
        local frame = page[3]()
        T.truthy(frame, page[4] .. ": a preview frame")
        inWorld(win, frame, page[4])
        ns.Workspace.Close()
    end
end)

-- == The grip ==

T.test("preview column: a grip drag moves the column, never draws the world, and keeps its width", function()
    local _, ns = load()
    ns.Workspace.Open("meters")
    local W, win = ns.Workspace, ns.Workspace.Window()
    local f, G = win.p.frame, ns.Geometry
    local tab = win.pageTab
    local draws, wells, real, well = 0, 0, tab.specimen, W.DrawWell
    tab.specimen = function(...) draws = draws + 1; return real(...) end
    W.DrawWell = function(...) wells = wells + 1; return well(...) end
    local wl, wr = rect(ns, win, win.specimen)
    local unit = G.Px(f, 1) * f:GetEffectiveScale()
    stub.cursorPos = { 500, 500 }
    _G.IsMouseButtonDown = function() return true end
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    for i = 1, 20 do
        stub.cursorPos = { 500 + 7 * i * unit, 500 - 5 * i * unit }
        win.grip:GetScript("OnUpdate")(win.grip, 1 / 60)
        local l, r = rect(ns, win, win.specimen)
        local _, fr = rect(ns, win, f)
        T.near(r - l, wr - wl, 1e-6, "frame " .. i .. ": the world's width")
        T.near(fr - r, ns.Layout.Px(ns.WorkspacePreview.COLUMN.padX, ns.Layout.Scale(f)), 1e-6,
            "frame " .. i .. ": the column follows the right edge")
    end
    T.eq(draws .. "/" .. wells, "0/0", "no preview draw and no well during the drag")
    _G.IsMouseButtonDown = function() return false end
    win.grip:GetScript("OnMouseUp")(win.grip, "LeftButton")
    tab.specimen, W.DrawWell = real, well
    ns.Workspace.Close()
end)

-- == D15 ==

-- Without the client's measures the fit reads each preview's body alone.
T.test("preview column: XP, meter, Threat and Player previews wider than the world draw smaller, whole (D15)", function()
    local _, ns = load()
    local function P(win, n) return ns.Layout.Px(n, ns.Layout.Scale(win.p.frame)) end
    local function width(win, frame) local l, r = rect(ns, win, frame); return r - l end
    local function room(win) return width(win, win.specimen) - 2 * P(win, ns.WorkspacePreview.COLUMN.inset) end

    T.truthy(ns.XPBar.Set("w", 1000))
    ns.Workspace.Open("xp")
    local win = ns.Workspace.Window()
    local f = win.specimen:GetScale()
    T.truthy(f < 1, "the XP bar at 1000 drawn smaller: " .. f)
    local bw = width(win, ns.WorkspaceXP.Specimen().frame)
    T.truthy(bw <= room(win) + 1e-6, ("the bar fits: %.1f of %.1f"):format(bw, room(win)))
    T.near(bw, P(win, 1000) * f, 1, "the bar at 1000 times the scale")
    T.eq(ns.XPBar.Settings().w, 1000, "the stored width stays")
    ns.Workspace.Close()

    -- No meter window is made here: the page sets one up while it is off.
    T.isnil(ns.Meter.Instance("main"), "no meter window")
    for _, c in ipairs({ { "meters", function(k, v) ns.Meter.Set("main", k, v) end, 900, function() return ns.WorkspaceMeter.Specimen().frame end },
        { "threat", ns.Threat.Set, 800, function() return ns.WorkspaceThreat.Specimen().frame end } }) do
        c[2]("w", c[3])
        ns.Workspace.Open(c[1])
        win = ns.Workspace.Window()
        f = win.specimen:GetScale()
        T.truthy(f < 1, c[1] .. " at " .. c[3] .. " drawn smaller: " .. f)
        local w = width(win, c[4]())
        T.truthy(w <= room(win) + 1e-6, ("%s fits: %.1f of %.1f"):format(c[1], w, room(win)))
        ns.Workspace.Close()
    end

    T.truthy(ns.Player.Set("w", 1000 / ns.Player.REF))
    ns.Workspace.Open("player")
    win = ns.Workspace.Window()
    f = win.specimen:GetScale()
    local live, preview = ns.Player.Frame(), ns.WorkspacePlayer.Preview().Frame()
    T.truthy(f < 1, "the Player at 1000 drawn smaller: " .. f)
    T.truthy(width(win, preview.frame) <= room(win) + 1e-6, "the Player's body fits")
    T.truthy(width(win, live.health) > width(win, win.specimen), "the live frame keeps its width (D14)")
    ns.Workspace.Close()
end)
