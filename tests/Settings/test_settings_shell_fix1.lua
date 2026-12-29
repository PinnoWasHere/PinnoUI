local stub = require("stub")
local clip = require("chat_clip")

-- The settings window's shell under a resize, its scroll bar, its footer and its retitled cards
-- (docs/tasks/p3-settings-shell.yaml, fix1).

local function open(id, tab)
    local _, ns = stub.LoadPlugin({ module = true })
    ns.Workspace.Open(id)
    if tab then
        for i, t in ipairs(ns.Workspace.TabLabels(id)) do
            if t == tab then ns.Workspace.SelectTab(i) end
        end
    end
    return ns, ns.Workspace.Window()
end

-- Frame f's screen rect in px: left, right, top, bottom (y up).
local function rect(ns, f)
    local l, r, t, b = clip.Screen(f)
    if not l then return nil end
    local unit = ns.Geometry.Px(UIParent, 1) * UIParent:GetEffectiveScale()
    return l / unit, r / unit, t / unit, b / unit
end

-- Gives f the height its anchors give it, as the client reads it.
local function tall(f)
    local function height(self)
        self.GetHeight = nil
        local _, _, t, b = clip.Screen(self)
        self.GetHeight = height
        return (t - b) / self:GetEffectiveScale()
    end
    f.GetHeight = height
end

local function saved(ns) return ns.Layout.Store(ns.Workspace.KEY) end

local function sized(ns, w, h)
    local st = saved(ns)
    st.w, st.h = w, h
    ns.Workspace.Layout()
end

-- Takes hold of the grip; step(dw, dh) moves it to that far from where it was taken, in px.
local function grab(ns, win)
    local f = win.p.frame
    local k = ns.Geometry.Px(f, 1) * f:GetEffectiveScale()
    stub.cursorPos = { 3000, 3000 }
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    return function(dw, dh)
        stub.cursorPos = { 3000 + dw * k, 3000 - dh * k }
        win.grip:GetScript("OnUpdate")(win.grip, 1 / 60)
    end, function() win.grip:GetScript("OnMouseUp")(win.grip, "LeftButton") end
end

local function control(win, label)
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and T.label(c) == label then return c end
        end
    end
end

T.test("shell fix1: a grip drag saves only the side that was dragged", function()
    local ns, win = open("player")
    sized(ns, 900, 1000)
    local least = win.p.w
    T.truthy(least > 900, "drawn wider than it is saved")
    local step, drop = grab(ns, win)
    step(0, 40)
    drop()
    T.eq(saved(ns).w .. "x" .. saved(ns).h, "900x1040", "dragged down only")
    step, drop = grab(ns, win)
    step(60, 0)
    drop()
    T.eq(saved(ns).w .. "x" .. saved(ns).h, (least + 60) .. "x1040", "dragged across only")
end)

T.test("shell fix1: Reset section resets what its tooltip names, on the Player and the Target", function()
    for _, id in ipairs({ "player", "target" }) do
        local ns, win = open(id, "Appearance")
        local unit = id == "player" and ns.Player or ns.Player.Target
        local reset, follow = win.actions.reset.action(), win.actions.follow.action()
        T.truthy(unit.Set("power.alpha", 0.4))
        T.truthy(unit.Set("bloom.alpha", 0.1))
        reset.run()
        T.isnil(rawget(unit.Store(), "power.alpha"), id .. ": Power opacity goes back")
        T.isnil(rawget(unit.Store(), "bloom.alpha"), id .. ": and Bloom opacity")
        T.truthy(reset.desc:find("Health, Power, Rail and Text", 1, true), id .. ": " .. reset.desc)
        T.truthy(follow.desc:find("Health, Power, Rail and Text", 1, true), id .. ": " .. follow.desc)
        T.eq(control(win, "Power opacity").o.desc, "Follow global and Reset section include this setting.", id)
    end
end)

T.test("shell fix1: Global appearance's Reset section names both groups it resets", function()
    local _, win = open("general", "Unit frames")
    local desc = win.actions.reset.action().desc
    T.truthy(desc:find("Health and Power", 1, true), desc)
end)

T.test("shell fix1: a window grown while scrolled to the end keeps the page's end at the bottom", function()
    local ns, win = open("player", "Appearance")
    tall(win.scroll)
    sized(ns, 1289, 912)
    local child = win.scroll:GetScrollChild()
    local function range() return math.max(0, child:GetHeight() - win.scroll:GetHeight()) end
    T.truthy(range() > 300, "the page scrolls: " .. range())
    win.scroll:SetVerticalScroll(range())
    win.bar:Refresh()
    local step, drop = grab(ns, win)
    step(0, 200)
    T.near(win.scroll:GetVerticalScroll(), range(), 0.01, "held: no space under the page")
    drop()
    -- A page that fits goes back to its top before the bar hides.
    child:SetHeight(win.scroll:GetHeight() - 10)
    win.bar:Refresh()
    T.eq(win.scroll:GetVerticalScroll(), 0, "a page that fits")
    T.falsy(win.bar.frame:IsShown(), "and no bar")
end)

T.test("shell fix1: the thumb follows a scroll the bar did not make", function()
    local _, win = open("player", "Appearance")
    tall(win.scroll)
    win.bar:Refresh()
    local function top() return select(5, win.bar.thumb:GetPoint(1)) end
    local at = top()
    win.scroll:SetVerticalScroll(150)
    local moved = win.scroll:GetScript("OnVerticalScroll")
    T.truthy(moved, "the bar listens")
    moved(win.scroll, 150)
    T.truthy(top() < at, "the thumb went down")
end)

T.test("shell fix1: the wheel scrolls over the bar's track and thumb as over the page", function()
    local _, win = open("player", "Appearance")
    win.scroll:GetScript("OnMouseWheel")(win.scroll, -1)
    local notch = win.scroll:GetVerticalScroll()
    T.truthy(notch > 0)
    for i, f in ipairs({ win.bar.frame, win.bar.thumb }) do
        T.truthy(f:IsMouseWheelEnabled(), "takes the wheel")
        f:GetScript("OnMouseWheel")(f, -1)
        T.near(win.scroll:GetVerticalScroll(), notch * (i + 1), 0.01)
    end
end)

T.test("shell fix1: the grip's hit area leaves Close alone", function()
    local ns, win = open("player")
    local _, right = rect(ns, win.close.frame)
    local edge = rect(ns, win.grip) - 10
    T.truthy(right <= edge + 0.01, ("Close ends at %.1f, the grip's reach starts at %.1f"):format(right, edge))
end)

T.test("shell fix1: at the least width a row's control has its least room beside the gutter", function()
    local ns, win = open("player", "Appearance")
    sized(ns, 100, 100)
    local C, s = ns.Controls, ns.Layout.Scale(win.p.frame)
    local l, r = rect(ns, control(win, "Bloom opacity").frame)
    local w = math.floor(r - l + 0.5)
    local room = w - C.RowSplit(w, s)
    T.truthy(room >= ns.Layout.Px(C.ROW.control, s) - 0.01, "the control column has " .. room)
end)

T.test("shell fix1: a card that gains and loses its note keeps one", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local parent = CreateFrame("Frame", nil, UIParent)
    parent:SetSize(600, 600)
    local titles = { "Off", "In a group: the plates look as they do in play (Threat look is Off)",
        "In a group: the plates look as they do in play (Threat look is Fill only)" }
    local now = 1
    local c = ns.Controls.Section(parent, { title = function() return titles[now] end })
    local function show(i)
        now = i
        c:Refresh()
        return c:Layout(0, 0, 500, 1)
    end
    local bare = show(1)
    local tall = show(2)
    T.truthy(tall > bare, "the note takes a line")
    local n = select("#", c.frame:GetChildren())
    for _ = 1, 3 do
        T.eq(show(1), bare, "no note, no room")
        T.eq(show(3), tall)
    end
    T.eq(select("#", c.frame:GetChildren()), n, "the same note frame")
    T.truthy(c.note.frame:IsShown())
    T.eq(c.note.text:GetText(), "Threat look is Fill only")
    show(1)
    T.falsy(c.note.frame:IsShown())
end)

-- Every drawn piece of view v lies inside frame f, give or take out px, and none is inside out.
local function whole(ns, v, f, out, what)
    local fl, fr, ft, fb = rect(ns, f)
    local n, slack = 0, out + 0.01
    for key, t in pairs(v.jk) do
        local l, r, top, b = rect(ns, t)
        T.truthy(r >= l - 0.01 and top >= b - 0.01, what .. ": " .. key .. " is inside out")
        T.truthy(l >= fl - slack and r <= fr + slack, what .. ": " .. key .. " reaches past a side")
        T.truthy(top <= ft + slack and b >= fb - slack, what .. ": " .. key .. " reaches past the top or bottom")
        n = n + 1
    end
    T.truthy(n > 0, what .. ": drawn")
end

T.test("shell fix1: a window dragged small keeps its grounds and cards inside its edges at every step", function()
    local ns, win = open("player", "Appearance")
    for _, from in ipairs({ { 1800, 1400 }, { 2400, 1600 } }) do
        sized(ns, from[1], from[2])
        T.eq(win.p.w .. "x" .. win.p.h, from[1] .. "x" .. from[2])
        local step, drop = grab(ns, win)
        for i = 1, 14 do
            step(-100 * i, -70 * i)
            local at = win.p.w .. "x" .. win.p.h
            whole(ns, win.shellView, win.p.frame, 3, at .. " shell")
            whole(ns, win.spineView, win.p.frame, 0, at .. " spine")
            whole(ns, win.centerView, win.p.frame, 0, at .. " center")
            whole(ns, win.columnView, win.column, 0, at .. " column")
            for _, row in ipairs(win.page.rows) do
                if row.section then whole(ns, row.section.view, row.section.frame, 0, at .. " card") end
            end
        end
        T.eq(win.p.w, (ns.Workspace.Required(saved(ns), 1)), "at its least")
        drop()
        T.truthy(win.soft.under:IsShown(), "the shadow is back")
        whole(ns, win.shellView, win.p.frame, 3, "let go")
    end
end)

T.test("shell fix1: the window's grounds are its own textures, under all it holds", function()
    local ns, win = open("player")
    for _, v in ipairs({ win.shellView, win.spineView, win.centerView }) do T.eq(v.layer, win.p.frame, v.id) end
    -- The shadow stays off the window and its rim, so it covers neither at any frame level.
    local l, r, t, b = rect(ns, win.p.frame)
    local pieces = 0
    for i = 1, win.soft.shadow.used do
        local pl, pr, pt, pb = rect(ns, win.soft.shadow.pool[i])
        T.truthy(pr <= l - 2.99 or pl >= r + 2.99 or pb >= t + 2.99 or pt <= b - 2.99, "shadow piece " .. i .. " is outside the rim")
        pieces = pieces + 1
    end
    T.truthy(pieces > 3, "the shadow is drawn")
end)
