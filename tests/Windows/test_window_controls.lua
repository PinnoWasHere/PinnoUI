local stub = require("stub")
local R = require("reach")
local C = require("controls_world")
require("former_look").Use()

-- 059-J's controls on every slider, number, switch, check box, dropdown and open list Daylight UI draws (PinnoUI/Windows/WindowControls.lua, D21;
-- docs/tasks/global-controls-step2.yaml), on Daylight UI's real builders in a fake game, each beside PinnoUI's own settings control.

local load, room, slider, switch, frames, piece, drawn, owned, lit = C.load, C.room, C.slider, C.switch, C.frames, C.piece, C.drawn, C.owned, C.lit

local FIELD = { "line", "chL0", "chR4" }

-- a is /pui's, b Daylight UI's. The windows' class color is the material's (Style.WindowValues), /pui's the game's.
local function same(ns, a, b, keys, what)
    local mine, class = ns.Style.Accent(), R.classColor(ns)
    for _, key in ipairs(keys) do
        local p, q = drawn(a, key), drawn(b, key)
        T.truthy(p and q, what .. ": both draw " .. key)
        if math.abs(p[3] - mine[1]) + math.abs(p[4] - mine[2]) + math.abs(p[5] - mine[3]) < 1e-6 then p[3], p[4], p[5] = unpack(class) end
        if keys == FIELD then q[1] = p[1] end       -- the rule is as wide as its field
        for i, n in ipairs(p) do T.near(q[i], n, 0.005, what .. ": " .. key .. " " .. i) end
    end
end

local EMBER, RIM = { "glow", "disc", "core" }, { "rimT", "rimB", "rimL", "rimR" }

T.test("controls: a slider is PinnoUI's Fuse at rest, under the pointer and held, and its number the Engraved entry", function()
    local DUI, ns = load()
    local at = room(ns)
    local mine = ns.Controls.Slider(at, { label = "Width", min = 0, max = 100, step = 1, get = function() return 40 end, set = function() end })
    mine:Layout(0, 0, 360, 1)
    local f = slider(DUI, at)
    stub.RunTimers()
    local s, r = f.slider, ns.WindowControls.Of(f.slider)
    T.truthy(r.on, "it wears the look")
    T.falsy(s.track:IsShown() or s.fill:IsShown(), "Daylight UI's line is hidden")
    T.eq(s:GetThumbTexture():GetAlpha(), 0, "and its knob")
    same(ns, mine.emberView, r.view, EMBER, "at rest")
    T.near(R.vc(r.lit)[1], R.classColor(ns)[1], 1e-6, "the line up to the value takes the class color")
    T.eq(r.ash.h, 2, "dashes 2 px high")
    T.eq(r.ash.on .. "/" .. r.ash.period, "2/6", "2 on, 4 off")
    T.near(({ s:GetThumbTexture():GetSize() })[1] / ns.Geometry.Px(s, 1), 16, 1e-6, "the knob travels from 8 px in to 8 px from the end")

    s:GetScript("OnEnter")(s)
    mine.hit:GetScript("OnEnter")(mine.hit)
    frames(8, mine.driver)
    same(ns, mine.emberView, r.view, EMBER, "under the pointer")
    T.eq(drawn(r.view, "disc")[1], 14, "the ember grew")
    T.near(s:GetThumbTexture():GetWidth() / ns.Geometry.Px(s, 1), 16, 1e-6, "the knob it hangs on did not")
    s:GetScript("OnMouseDown")(s, "LeftButton")
    stub.mouseDown = "LeftButton"
    mine.drag = 40
    mine:Refresh()
    same(ns, mine.emberView, r.view, EMBER, "held")
    R.near(R.vc(piece(r.view, "disc")), ns.Style.FUSE.hot, "the ember is hot")
    ns.WindowControls.Apply()
    R.near(R.vc(piece(r.view, "disc")), ns.Style.FUSE.hot, "and stays so when drawn again")
    s:GetScript("OnMouseUp")(s, "LeftButton")
    s:GetScript("OnLeave")(s)
    frames(8)
    T.eq(drawn(r.view, "disc")[1], 12, "and at rest again")
    R.near(R.vc(piece(r.view, "disc")), R.classColor(ns), "in the class color")

    local e = ns.WindowControls.Of(f.box)
    T.falsy(f.box.bg:IsShown() or f.box.edge:IsShown() or f.box.lit:IsShown(), "the number's box is hidden")
    T.eq(drawn(e.view, "rule")[2], 1, "a 1 px rule under it")
    R.near(R.vc(piece(e.view, "rule")), ns.Style.FUSE.edge, "in the edge color")
    T.falsy(lit(e.view), "not lit at rest")
    f.box:GetScript("OnEnter")(f.box)
    T.truthy(lit(e.view), "lit under the pointer")
    f.box:GetScript("OnLeave")(f.box)
    T.falsy(lit(e.view), "and at rest again")
    T.eq(f.box:GetJustifyH(), "RIGHT", "the number at the right")
    f.box:SetFocus()
    f.box:GetScript("OnEditFocusGained")(f.box)
    T.eq(drawn(e.view, "rule")[2], 2, "2 px while typed")
    T.near(f.box:GetTextColor(), ns.Get("windows.controlTextColor")[1], 1e-6, "and as bright as the control text goes")
    f.box:ClearFocus()
    R.noErrors()
end)

T.test("controls: a slider keeps its value, and a drag writes as before", function()
    local DUI, ns = load()
    local f, value = slider(DUI, room(ns))
    stub.RunTimers()
    f.slider:GetScript("OnMouseDown")(f.slider, "LeftButton")
    f.slider:GetScript("OnValueChanged")(f.slider, 70)
    f.slider:GetScript("OnMouseUp")(f.slider, "LeftButton")
    T.eq(value(), 70, "the value")
    T.eq(f.box:GetText(), "70", "the number")

    -- Daylight UI 3.1 shows its knob at each value it writes.

    T.eq(f.slider:GetThumbTexture():GetAlpha(), 0, "its knob stays hidden after a drag")
    f.Refresh()
    T.eq(f.slider:GetThumbTexture():GetAlpha(), 0, "and after a refresh")
    R.set(ns, "enabled", false)
    T.eq(f.slider:GetThumbTexture():GetAlpha(), 1, "shown once the look is off")
    f.Refresh()
    T.eq(f.slider:GetThumbTexture():GetAlpha(), 1, "and left alone")
    R.noErrors()
end)

T.test("controls: a switch is PinnoUI's elastic switch, off, on and gliding, in a pill and in a game's check box", function()
    local DUI, ns, Kit = load()
    local at, on = room(ns), false
    local mine = ns.Controls.Check(at, { label = "Rim", get = function() return on end, set = function(v) on = v end })
    mine:Layout(0, 0, 300, 1)
    local b = switch(DUI, at)
    stub.RunTimers()
    local r = ns.WindowControls.Of(b)
    T.falsy(b.track:IsShown() or b.knob:IsShown(), "Daylight UI's pill is hidden")
    same(ns, mine.view, r.view, RIM, "off")
    T.falsy(piece(r.view, "core"), "no core while off")
    T.falsy(lit(r.view, "hotT"), "not lit at rest")
    b:GetScript("OnEnter")(b)
    T.truthy(lit(r.view, "hotT"), "its rim is lit under the pointer")
    b:GetScript("OnLeave")(b)

    b.SetOn(true)
    frames(2)
    local n = drawn(r.view, "core")
    T.truthy(n and n[1] < 10 and n[1] > 0, "the core grows")
    frames(8)
    on = true
    mine:Refresh()
    same(ns, mine.view, r.view, { "rimT", "rimL", "core" }, "on")
    T.eq(#{ b:GetChildren() }, 0, "no frame of PinnoUI's on it")
    for _, side in ipairs({ "LEFT", "RIGHT", "CENTER" }) do
        b:ClearAllPoints()
        b:SetPoint(side, at, side, 0, 0)
        ns.WindowControls.Apply()
        local x = r.view.last[piece(r.view, "rimT")].x
        T.eq(x, side == "LEFT" and 0 or side == "RIGHT" and 17 or 8, "hung from its " .. side)
    end
    b.off = true
    b.SetOn(true)
    T.near(drawn(r.view, "rimT")[6], 0.4, 1e-6, "off is dim")

    local box = CreateFrame("CheckButton", nil, at)
    box:SetSize(24, 24)
    box:SetPoint("CENTER", at, "CENTER", 0, 0)
    Kit.Check(box)
    stub.RunTimers()
    T.eq(drawn(ns.WindowControls.Of(box).view, "rimT")[1], 19, "a check box has the switch at its size")
    local small = CreateFrame("CheckButton", nil, at)
    small:SetSize(10, 10)
    small:SetPoint("CENTER", at, "CENTER", 0, 0)
    Kit.Check(small)
    stub.RunTimers()
    T.truthy(drawn(ns.WindowControls.Of(small).view, "rimT")[1] < 14, "one with less room has it smaller")
    R.noErrors()
end)

T.test("controls: a switch whose row takes the mouse lights from the row", function()
    local DUI, ns = load(false)
    local row = CreateFrame("Button", nil, room(ns))
    row:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    row:SetSize(200, 20)
    local b = switch(DUI, row)
    b:EnableMouse(false)
    R.set(ns, "enabled", true)
    local r = ns.WindowControls.Of(b)
    R.near(R.vc(piece(r.view, "rimT")), ns.Style.SHELL.muted, "at rest")
    row:GetScript("OnEnter")(row)
    T.truthy(lit(r.view, "hotT"), "lit")
    R.near(R.vc(piece(r.view, "hotT")), R.classColor(ns), "in the class color")
    row:GetScript("OnLeave")(row)
    T.falsy(lit(r.view, "hotT"), "and at rest again")
    R.noErrors()
end)

T.test("controls: a dropdown is PinnoUI's Hinge, its chevron turns, and its open list has the seals and the picked row's bar", function()
    local DUI, ns = load()
    local at = room(ns)
    local mine = ns.Controls.Dropdown(at, { label = "Pick", get = function() return "b" end, set = function() end,
        choices = function() return { { "a", "Alpha" }, { "b", "Beta" } } end })
    mine.o.bare = true
    mine:Layout(0, 0, 180, 1)
    local b = owned(DUI, at)
    stub.RunTimers()
    local r = ns.WindowControls.Of(b)
    T.falsy(b.bg:IsShown() or b.edge:IsShown() or b.arrow:IsShown(), "Daylight UI's box is hidden")
    same(ns, mine.view, r.view, FIELD, "closed")
    T.near(drawn(r.view, "field")[6], 0.5, 0.005, "the field's opacity")
    local tip = select(5, piece(r.view, "chL0"):GetPoint(1))
    b:GetScript("OnClick")(b)
    T.truthy(select(5, piece(r.view, "chL0"):GetPoint(1)) < tip, "the chevron turned up")
    T.truthy(lit(r.view), "the rule is lit")
    R.near(R.vc(piece(r.view, "hot")), R.classColor(ns), "in the class color")

    local W = DUI.Widgets
    local first, picked = W.MenuRow(1), W.MenuRow(2)
    local menu, shell = ns.Daylight.Controls.List()
    T.falsy(picked.check:IsShown(), "Daylight UI's tick is hidden")
    T.near(R.vc(ns.Shells.Box(shell).back)[1], ns.Style.SHELL.field[1], 1e-6, "the list's ground")
    first:GetScript("OnEnter")(first)
    local made = ns.WindowControls.ListRow(first)
    R.near(R.vc(piece(made.view, "ground")), ns.Style.SHELL.fieldHover, "the row under the pointer")
    first:GetScript("OnLeave")(first)
    T.falsy(piece(made.view, "ground"), "and at rest")
    local function px(n) return ns.Layout.Px(n, ns.ControlArt.Scale(first)) end
    T.eq(drawn(made.view, "sealT")[1], px(14), "a seal")
    T.falsy(piece(made.view, "bar"), "no bar")
    local p = ns.WindowControls.ListRow(picked)
    T.eq(drawn(p.view, "bar")[1], 2, "the picked row's bar")
    T.eq(drawn(p.view, "core")[1], px(7), "and its seal's core")
    T.near(select(4, picked.text:GetPoint(1)), 35 / 1.2, 1e-6, "the words follow the seal")
    T.truthy(menu:IsShown(), "open")
    W.CloseMenu()
    T.near(select(5, piece(r.view, "chL0"):GetPoint(1)), tip, 1e-6, "closed, it turns down")
    R.noErrors()
end)

T.test("controls: a list keeps its headings and its warning; scrolled rows are drawn again", function()
    local DUI, ns = load()
    local W, keys, values = DUI.Widgets, {}, {}
    for i = 1, 20 do keys[i], values[i] = i, "Choice " .. i end
    local owner = room(ns)
    W.OpenMenu(owner, keys, values, 1, function() end, nil, { titles = { [2] = true }, confirm = { [3] = true } })
    local title = ns.WindowControls.ListRow(W.MenuRow(2))
    T.falsy(piece(title.view, "sealT"), "a heading has no seal")
    T.eq(select(4, title.frame.text:GetPoint(1)), 12, "and stays in place")
    local row = W.MenuRow(3)
    row:GetScript("OnClick")(row, "LeftButton")
    local warn = DUI.Style.INK.WARN
    R.near({ row.text:GetTextColor() }, warn, "Click again keeps its warning color")
    W.ScrollMenu(8)
    frames(10)
    T.falsy(piece(ns.WindowControls.ListRow(W.MenuRow(1)).view, "bar"), "no picked row in view")
    W.CloseMenu()
    R.noErrors()
end)

T.test("controls: a game's dropdown the Skins dress follows its pointer and its own menu", function()
    local _, ns, Kit = load()
    local dd = CreateFrame("Button", nil, room(ns))
    dd:SetSize(140, 26)
    dd:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    dd.Text = dd:CreateFontString()
    dd.OnMenuOpened, dd.OnMenuClosed = function() end, function() end
    Kit.Dropdown(dd)
    stub.RunTimers()
    local r, s = ns.WindowControls.Of(dd), Kit.ShellOf(dd)
    T.truthy(r and r.on, "it wears the look")
    T.falsy(s.bg:IsShown() or s.edges[1]:IsShown(), "the Kit's box is hidden")
    R.near(R.vc(piece(r.view, "line")), ns.Style.FUSE.edge, "the rule at rest")
    dd:GetScript("OnEnter")(dd)
    T.truthy(lit(r.view), "lit under the pointer")
    dd:GetScript("OnLeave")(dd)
    T.falsy(lit(r.view), "and at rest")
    dd:OnMenuOpened()
    T.truthy(lit(r.view), "lit while its menu is open")
    dd:OnMenuClosed()
    Kit.Restyle()
    T.falsy(s.bg:IsShown(), "a style change does not bring the Kit's box back")
    R.noErrors()
end)

T.test("controls: an Ace3 window's slider, number, check box and dropdown wear it, and dim while disabled", function()
    local lib = {}
    function lib:RegisterAsWidget(w) w.frame.obj = w return w end
    lib.RegisterAsContainer = lib.RegisterAsWidget
    local _, ns = load(true, function()
        _G.LibStub = setmetatable({}, { __call = function(_, name) return name == "AceGUI-3.0" and lib or nil end })
    end)
    local at, was = room(ns), ns.WindowControls.Dressed()
    local function widget(kind)
        local w = { type = kind, frame = CreateFrame("Button", nil, at) }
        w.frame:SetSize(200, 44)
        w.frame:SetPoint("CENTER", at, "CENTER", 0, 0)
        function w:SetDisabled(is) self.disabled = is end
        function w:Fire() end
        return w
    end
    local s = widget("Slider")
    s.slider, s.editbox = CreateFrame("Slider", nil, s.frame), CreateFrame("EditBox", nil, s.frame)
    s.slider:SetSize(180, 15)
    s.slider:SetPoint("CENTER", s.frame, "CENTER", 0, 0)
    s.slider:SetMinMaxValues(0, 10)
    s.editbox:SetSize(70, 14)
    s.editbox:SetPoint("TOP", s.slider, "BOTTOM", 0, 0)
    s.slider.obj, s.editbox.obj = s, s
    lib:RegisterAsWidget(s)
    local d = widget("Dropdown")
    d.dropdown, d.button = CreateFrame("Frame", nil, d.frame), CreateFrame("Button", nil, d.frame)
    d.button:SetSize(24, 24)
    d.button:SetPoint("RIGHT", d.frame, "RIGHT", 0, 0)
    d.text = d.frame:CreateFontString()
    lib:RegisterAsWidget(d)
    for _, f in ipairs({ d.frame:GetChildren() }) do if f:GetHeight() == 0 then f:SetSize(200, 26) end end
    local c = widget("CheckBox")
    c.checkbg = c.frame:CreateTexture()
    c.checkbg:SetSize(24, 24)
    c.checkbg:SetPoint("LEFT", c.frame, "LEFT", 0, 0)
    lib:RegisterAsWidget(c)
    stub.RunTimers()

    local WC = ns.WindowControls
    T.truthy(WC.On(s.slider), "the slider")
    T.truthy(WC.On(s.editbox), "its number")
    T.near(drawn(WC.Of(s.slider).view, "disc")[6], 1, 1e-6, "live")
    s:SetDisabled(true)
    T.near(drawn(WC.Of(s.slider).view, "disc")[6], 0.4, 1e-6, "disabled")
    local n = WC.Dressed()
    T.eq(n.dropdown - was.dropdown, 1, "the dropdown")
    T.eq(n.switch - was.switch, 1, "the check box")
    _G.LibStub = nil
    R.noErrors()
end)

T.test("controls: Daylight UI's settings and setup, PinnoUI's own frames and a window switched off keep Daylight UI's, lists too", function()
    local DUI, ns = load()
    local WC = ns.WindowControls
    for _, name in ipairs({ "DaylightUIOptions", "DaylightUIInstaller", "PinnoUITestFrame", "DaylightUIMadeUp" }) do
        local host = room(ns, name)
        local f, b, d = slider(DUI, host), switch(DUI, host), owned(DUI, host)
        stub.RunTimers()
        local worn = name == "DaylightUIMadeUp"
        for _, c in ipairs({ f.slider, f.box, b, d }) do T.eq(WC.On(c), worn, name) end
        T.eq(b.track:IsShown(), not worn, name .. ": Daylight UI's pill")
        d:GetScript("OnClick")(d)
        T.eq(WC.ListRow(DUI.Widgets.MenuRow(2)) ~= nil and WC.ListRow(DUI.Widgets.MenuRow(2)).on == true,
            worn or name == "PinnoUITestFrame", name .. ": its list")
        DUI.Widgets.CloseMenu()
    end
    local craft = room(ns, "DaylightUICraft")
    local b = switch(DUI, craft)
    stub.RunTimers()
    T.truthy(WC.On(b), "the Professions window's")
    R.set(ns, "craftOn", false)
    T.falsy(WC.On(b), "switched off")
    T.truthy(b.track:IsShown(), "with Daylight UI's pill")
    R.noErrors()
end)

T.test("controls: made before the windows go on, they wear it once on; off gives each back as it was, in a fight too", function()
    local DUI, ns, Kit = load(false)
    local host = room(ns)
    local f, b, d = slider(DUI, host), switch(DUI, host), owned(DUI, host)
    b.SetOn(true)
    frames(10)
    local dd = CreateFrame("Button", nil, host)
    dd:SetSize(140, 26)
    dd.Text = dd:CreateFontString()
    Kit.Dropdown(dd)
    stub.RunTimers()
    T.falsy(ns.WindowControls.On(b), "Daylight UI's while the windows are off")
    local before = R.snap(host)
    local text, justify = { f.box:GetTextColor() }, f.box:GetJustifyH()
    R.set(ns, "enabled", true)
    stub.RunTimers()
    for _, c in ipairs({ f.slider, f.box, b, d, dd }) do T.truthy(ns.WindowControls.On(c), "worn") end
    d:GetScript("OnClick")(d)
    stub.combat = true
    T.truthy(ns.Daylight.SetOwn("windows.otherOn", false), "Everything else off")
    for _, c in ipairs({ f.slider, f.box, b, d, dd }) do T.falsy(ns.WindowControls.On(c), "given back at once") end
    local row = DUI.Widgets.MenuRow(2)
    T.truthy(row.check:IsShown(), "the open list's tick")
    T.eq(select(4, row.text:GetPoint(1)), 12, "its words in place")
    stub.combat = false
    DUI.Widgets.CloseMenu()
    stub.RunTimers()
    local now = R.snap(host)
    for path, e in pairs(before) do
        if e.drawn ~= nil then
            T.eq(now[path].drawn, e.drawn, path .. " shows as before")
            if e.drawn then for i = 2, 4 do T.near(now[path][i], e[i], 1e-6, path .. " " .. i) end end
        end
    end
    for path, e in pairs(now) do if not before[path] then T.falsy(e.drawn, path .. " of PinnoUI's is gone") end end
    R.near({ f.box:GetTextColor() }, text, "the number's color")
    T.eq(f.box:GetJustifyH(), justify, "and its side")
    R.noErrors()
end)

T.test("controls: every option of theirs reaches what it names", function()
    local DUI, ns = load()
    local host = room(ns)
    local f, b, d = slider(DUI, host), switch(DUI, host), owned(DUI, host)
    b.SetOn(true)
    frames(10)
    local WC = ns.WindowControls
    local s, w, h = WC.Of(f.slider), WC.Of(b), WC.Of(d)
    local red = { 1, 0, 0 }
    for _, e in ipairs({ { "slider", function() return drawn(s.view, "disc") end }, { "sliderGlow", function() return drawn(s.view, "glow") end },
        { "sliderCore", function() return drawn(s.view, "core") end }, { "switch", function() return drawn(w.view, "core") end },
        { "dropdown", function() return drawn(h.view, "field") end }, { "mark", function() return drawn(h.view, "chL0") end } }) do
        R.set(ns, e[1] .. "Color", red)
        if ns.Style.WindowLayer(e[1])[6] == "accent" then R.set(ns, e[1] .. "Source", "custom") end
        R.set(ns, e[1] .. "Alpha", 0.3)
        local p = e[2]()
        R.near({ p[3], p[4], p[5] }, red, e[1] .. "'s color")
        T.near(p[6], 0.3, 0.005, e[1] .. "'s opacity")
    end
    R.set(ns, "sliderSize", 18)
    T.eq(drawn(s.view, "disc")[1], 18, "the handle's size")
    R.set(ns, "switchSize", 26)
    T.eq(drawn(w.view, "rimT")[1], 26, "the switch's")
    b.SetOn(false)
    R.set(ns, "switchOffColor", red)
    R.near(R.vc(piece(w.view, "rimT")), red, "the switch's edge while off")
    R.set(ns, "sliderHotColor", { 0, 0, 1 })
    f.slider:GetScript("OnMouseDown")(f.slider, "LeftButton")
    R.near(R.vc(piece(s.view, "disc")), { 0, 0, 1 }, "the handle while dragged")
    T.near(drawn(s.view, "glow")[6], 0.47, 0.005, "its light as shipped")
    R.set(ns, "sliderHotGlowAlpha", 1)
    T.near(drawn(s.view, "glow")[6], 1, 0.005, "its light at its own opacity")
    R.set(ns, "sliderHotAlpha", 0.5)
    T.near(drawn(s.view, "glow")[6], 1, 0.005, "which the handle's does not change")
    f.slider:GetScript("OnMouseUp")(f.slider, "LeftButton")
    d:GetScript("OnClick")(d)
    local row = WC.ListRow(DUI.Widgets.MenuRow(1))
    R.set(ns, "listHoverColor", red)
    row.frame:GetScript("OnEnter")(row.frame)
    R.near(R.vc(piece(row.view, "ground")), red, "the row under the pointer")
    R.set(ns, "listColor", red)
    local _, shell = ns.Daylight.Controls.List()
    R.near(R.vc(ns.Shells.Box(shell).back), red, "the list's ground")
    DUI.Widgets.CloseMenu()
    R.noErrors()
end)

T.test("controls: nothing runs at rest, and what they cost", function()
    local DUI, ns = load(false)
    local host, n = room(ns), 0
    for _ = 1, 40 do
        slider(DUI, host)
        switch(DUI, host)
        owned(DUI, host)
    end
    stub.RunTimers()
    local function cost(f)
        n = 0
        debug.sethook(function() n = n + 1 end, "", 1000)
        f()
        debug.sethook()
        return n * 1000
    end
    local function make()
        for _ = 1, 20 do
            slider(DUI, host)
            switch(DUI, host)
            owned(DUI, host)
        end
        stub.RunTimers()
    end
    local keys, values = {}, {}
    for i = 1, 12 do keys[i], values[i] = i, "Choice " .. i end
    local function list()
        DUI.Widgets.OpenMenu(host, keys, values, 3, function() end)
        DUI.Widgets.CloseMenu()
    end
    list()
    local plain, bare = cost(make), cost(list)
    local on = cost(function() ns.WindowControls.Apply() end)
    T.truthy(on < 5000, "off, Apply does nothing: " .. on)
    R.set(ns, "enabled", true)
    local again = cost(function()
        ns.WindowControls.Apply()
        stub.RunTimers()
    end)
    list()
    local dressed, worn = cost(make), cost(list)
    print(("  20 sliders, switches and dropdowns made: %.2fM Lua instructions without the look, %.2fM with it. A list of 12 opened: %.3fM and %.3fM")
        :format(plain / 1e6, dressed / 1e6, bare / 1e6, worn / 1e6))
    print(("  120 controls and 40 numbers drawn again: %.2fM Lua instructions"):format(again / 1e6))
    T.truthy(again < 12e6, "drawn again: " .. again)
    for _, name in ipairs({ "slider", "switch", "dropdown", "entry" }) do T.truthy(ns.WindowControls.Dressed()[name] >= 40, name) end
    frames(10)
    for _, r in pairs({ ns.WindowControls.Of(slider(DUI, host).slider) }) do T.falsy(r.driver and r.driver:GetScript("OnUpdate"), "at rest") end
    R.noErrors()
end)
