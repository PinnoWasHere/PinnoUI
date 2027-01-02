local stub = require("stub")
local R = require("reach")
local C = require("controls_world")
require("former_look").Use()

-- 059-J's controls on every slider, number, switch, check box, dropdown and open list Daylight UI draws (PenUltimateUI/Windows/WindowControls.lua, D21;
-- docs/tasks/global-controls-step2.yaml), on Daylight UI's real builders in a fake game.

local load, room, slider, switch, frames, piece, drawn, owned, lit = C.load, C.room, C.slider, C.switch, C.frames, C.piece, C.drawn, C.owned, C.lit

-- want: piece key = { width, height, color, opacity } in px.
local function looks(v, want, what)
    for key, w in pairs(want) do
        local p = drawn(v, key)
        T.truthy(p, what .. ": draws " .. key)
        for i, n in ipairs({ w[1], w[2], w[3][1], w[3][2], w[3][3], w[4] }) do T.near(p[i], n, 0.005, what .. ": " .. key .. " " .. i) end
    end
end

-- An ember disc, core and glow px wide in color, its glow at alpha.
local function ember(ns, disc, core, glow, color, alpha)
    return { disc = { disc, disc, color, 1 }, core = { core, core, ns.Style.FUSE.text, 1 }, glow = { glow, glow, color, alpha } }
end

T.test("controls: a slider is PenUltimate UI's Fuse at rest, under the pointer and held, and its number the Engraved entry", function()
    local DUI, ns = load()
    local at = room(ns)
    local f = slider(DUI, at)
    stub.RunTimers()
    local s, r = f.slider, ns.WindowControls.Of(f.slider)
    T.truthy(r.on, "it wears the look")
    T.falsy(s.track:IsShown() or s.fill:IsShown(), "Daylight UI's line is hidden")
    T.eq(s:GetThumbTexture():GetAlpha(), 0, "and its knob")
    local class, hot = R.classColor(ns), ns.Style.FUSE.hot
    looks(r.view, ember(ns, 12, 5, 32, class, 0x6e / 255), "at rest")
    T.near(R.vc(r.lit)[1], R.classColor(ns)[1], 1e-6, "the line up to the value takes the class color")
    T.eq(r.ash.h, 2, "dashes 2 px high")
    T.eq(r.ash.on .. "/" .. r.ash.period, "2/6", "2 on, 4 off")
    T.near(({ s:GetThumbTexture():GetSize() })[1] / ns.Geometry.Px(s, 1), 16, 1e-6, "the knob travels from 8 px in to 8 px from the end")

    s:GetScript("OnEnter")(s)
    frames(8)
    looks(r.view, ember(ns, 14, 6, 38, class, 0x6e / 255), "under the pointer")
    T.eq(drawn(r.view, "disc")[1], 14, "the ember grew")
    T.near(s:GetThumbTexture():GetWidth() / ns.Geometry.Px(s, 1), 16, 1e-6, "the knob it hangs on did not")
    s:GetScript("OnMouseDown")(s, "LeftButton")
    stub.mouseDown = "LeftButton"
    looks(r.view, ember(ns, 14, 6, 42, hot, 0x77 / 255), "held")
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

T.test("controls: a switch is PenUltimate UI's elastic switch, off, on and gliding, in a pill and in a game's check box", function()
    local DUI, ns, Kit = load()
    local at, muted, class = room(ns), ns.Style.Hex("a89d8a"), R.classColor(ns)
    local b = switch(DUI, at)
    stub.RunTimers()
    local r = ns.WindowControls.Of(b)
    T.falsy(b.track:IsShown() or b.knob:IsShown(), "Daylight UI's pill is hidden")
    looks(r.view, { rimT = { 19, 2, muted, 1 }, rimB = { 19, 2, muted, 1 }, rimL = { 2, 15, muted, 1 }, rimR = { 2, 15, muted, 1 } }, "off")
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
    looks(r.view, { rimT = { 19, 2, class, 1 }, rimL = { 2, 15, class, 1 }, core = { 10, 10, class, 1 } }, "on")
    T.eq(#{ b:GetChildren() }, 0, "no frame of PenUltimate UI's on it")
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
    R.near(R.vc(piece(r.view, "rimT")), ns.Style.Hex("a89d8a"), "at rest")
    row:GetScript("OnEnter")(row)
    T.truthy(lit(r.view, "hotT"), "lit")
    R.near(R.vc(piece(r.view, "hotT")), R.classColor(ns), "in the class color")
    row:GetScript("OnLeave")(row)
    T.falsy(lit(r.view, "hotT"), "and at rest again")
    R.noErrors()
end)

-- The comic look's lines, which the look this file loads has not.
local function comicLines(ns)
    R.set(ns, "buttonEdgeSize", 3)
    R.set(ns, "keylineAlpha", 1)
end

T.test("controls: a dropdown is a dark field in an ink line, its chevron turns, and its open list is the settings window's", function()
    local DUI, ns = load()
    comicLines(ns)
    local at = room(ns)
    local b = owned(DUI, at)
    stub.RunTimers()
    local r = ns.WindowControls.Of(b)
    T.falsy(b.bg:IsShown() or b.edge:IsShown() or b.arrow:IsShown(), "Daylight UI's box is hidden")
    R.near(R.vc(piece(r.view, "edgeT")), ns.Style.COMIC.ink, "its line")
    T.eq(drawn(r.view, "edgeT")[2], 3, "3 px")
    R.near(R.vc(piece(r.view, "field")), ns.Style.SHELL.field, "the settings' own field color")
    T.near(drawn(r.view, "field")[6], 1, 0.005, "solid")
    local tip = select(5, piece(r.view, "chL0"):GetPoint(1))
    b:GetScript("OnClick")(b)
    T.truthy(select(5, piece(r.view, "chL0"):GetPoint(1)) < tip, "the chevron turned up")
    T.truthy(lit(r.view, "hotT"), "the line is lit")
    R.near(R.vc(piece(r.view, "hotT")), R.classColor(ns), "in the class color")

    local W = DUI.Widgets
    local first, picked = W.MenuRow(1), W.MenuRow(2)
    local menu, shell = ns.Daylight.Controls.List()
    T.falsy(picked.check:IsShown(), "Daylight UI's tick is hidden")
    local list = ns.Shells.Box(shell)
    R.near(R.vc(list.back), ns.Style.SHELL.field, "the list's ground")
    R.near(R.vc(list.top), ns.Style.COMIC.ink, "in an ink line")
    T.truthy(list.print and list.print.line.top:IsShown(), "with a line outside it")
    R.near(R.vc(list.print.line.top), ns.Style.COMIC.white, "which is white")
    first:GetScript("OnEnter")(first)
    local made = ns.WindowControls.ListRow(first)
    R.near(R.vc(piece(made.view, "ground")), ns.Style.COMIC.button.lit, "the row under the pointer")
    first:GetScript("OnLeave")(first)
    T.falsy(piece(made.view, "ground"), "and at rest")
    T.falsy(piece(made.view, "bar") or piece(made.view, "sealT"), "no bar and no seal")
    local p = ns.WindowControls.ListRow(picked)
    T.eq(drawn(p.view, "bar")[1], ns.Layout.Px(ns.Style.KIT.picked, ns.ControlArt.Scale(first)), "the picked row's bar")
    R.near(R.vc(piece(p.view, "bar")), R.classColor(ns), "in the class color")
    T.falsy(piece(p.view, "sealT"), "and no seal")
    T.eq(select(4, picked.text:GetPoint(1)), 12, "the words are where Daylight UI has them")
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
    R.near(R.vc(piece(r.view, "edgeT")), ns.Style.COMIC.ink, "the line at rest")
    dd:GetScript("OnEnter")(dd)
    T.truthy(lit(r.view, "hotT"), "lit under the pointer")
    dd:GetScript("OnLeave")(dd)
    T.falsy(lit(r.view, "hotT"), "and at rest")
    dd:OnMenuOpened()
    T.truthy(lit(r.view, "hotT"), "lit while its menu is open")
    dd:OnMenuClosed()
    Kit.Restyle()
    T.falsy(s.bg:IsShown(), "a style change does not bring the Kit's box back")
    R.noErrors()
end)

-- A menu of the game's (Blizzard_Menu MenuVariants.lua): a button a row, its marks and words attached to it.
local function gameMenu()
    local menu = CreateFrame("Frame", nil, UIParent)
    menu:SetSize(160, 120)
    menu:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    local function row(mark, tick, on)
        local b = CreateFrame("Button", nil, menu)
        b:SetSize(144, 20)
        b:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -8)
        b.highlight = b:CreateTexture()
        b.highlight:SetBlendMode("ADD")
        b.words = b:CreateFontString()
        b.words:SetTextColor(1, 1, 1)
        for key, atlas in pairs({ leftTexture1 = mark, leftTexture2 = tick }) do
            local t = b:CreateTexture()
            t:SetAtlas(atlas)
            t.GetAtlas = function(self) return self.atlas end
            t.atlas = atlas
            hooksecurefunc(t, "SetTexture", function(self) self.atlas = nil end)
            b[key] = t
        end
        if b.leftTexture2 then b.leftTexture2:SetShown(on) end
        return b
    end
    local radio = { "common-dropdown-tickradial", "common-dropdown-icon-radialtick-yellow" }
    local box = { "common-dropdown-ticksquare", "common-dropdown-icon-checkmark-yellow" }
    return menu, { picked = row(radio[1], radio[2], true), other = row(radio[1], radio[2], false), on = row(box[1], box[2], true),
        off = row(box[1], box[2], false), plain = row() }
end

T.test("controls: the game's right-click menus have the settings window's list, and nothing is made on them", function()
    local open
    local DUI, ns = load(true, function()
        _G.EventRegistry = { RegisterCallback = function(_, event, f, owner)
            if event == "MenuProxy.OnShow" then open = function(menu) f(owner, menu) end end
        end }
    end)
    T.truthy(open, "fixture: the Skins listen for menus")
    comicLines(ns)
    local menu, rows = gameMenu()
    local function count()
        local n = menu:GetNumChildren()
        for _, b in pairs(rows) do n = n + b:GetNumRegions() end
        return n
    end
    local made = count()
    local function show()
        open(menu)
        stub.RunTimers()
        local holder
        for _, f in ipairs({ UIParent:GetChildren() }) do if rawget(f, "menu") == menu then holder = f end end
        T.truthy(holder, "the Skins' box")
        stub.RunOnUpdate(holder, 0.01)
        return holder
    end
    local holder = show()
    local bars = function()
        local out = {}
        for _, t in ipairs({ holder:GetRegions() }) do
            local _, at = t:GetPoint(1)
            for name, b in pairs(rows) do if at == b and t:IsShown() then out[name] = t end end
        end
        return out
    end
    T.eq(count(), made, "nothing new on the menu")
    local list = ns.Shells.Box(ns.Daylight.Shells.Of(holder))
    R.near(R.vc(list.back), ns.Style.SHELL.field, "its ground")
    T.truthy(list.print and list.print.line.top:IsShown(), "and the white line")
    R.near(R.vc(rows.plain.highlight), ns.Style.COMIC.button.lit, "a row under the pointer")
    T.eq(rows.plain.highlight:GetBlendMode(), "BLEND", "flat")
    local at = bars()
    T.truthy(at.picked, "a bar beside the picked row")
    R.near(R.vc(at.picked), R.classColor(ns), "in the class color")
    T.eq(rows.picked.leftTexture2:GetAlpha(), 0, "in place of its dot")
    DUI.Widgets.OpenMenu(room(ns), { "a", "b" }, { a = "A", b = "B" }, "b", function() end)
    R.near({ rows.picked.words:GetTextColor() }, { DUI.Widgets.MenuRow(2).text:GetTextColor() }, "its words are as bright as in Daylight UI's list")
    R.near({ rows.other.words:GetTextColor() }, { DUI.Widgets.MenuRow(1).text:GetTextColor() }, "and the other choice's as dim")
    T.truthy(rows.plain.words:GetTextColor() > rows.other.words:GetTextColor(), "a row that is no choice keeps its own")
    DUI.Widgets.CloseMenu()
    for _, name in ipairs({ "other", "on", "off", "plain" }) do T.falsy(at[name], "none beside " .. name) end
    T.eq(rows.on.leftTexture1:GetAlpha(), 1, "a check box shows")
    T.eq(rows.off.leftTexture1:GetAlpha(), 1, "one that is off too")
    T.eq(rows.on.leftTexture2:GetAlpha(), 1, "and its tick")

    rows.picked.leftTexture2:Hide()
    rows.other.leftTexture2:Show()
    local bright = { rows.picked.words:GetTextColor() }
    rows.picked.words:SetTextColor(0.64, 0.21, 0.93)
    show()
    at = bars()
    R.near({ rows.other.words:GetTextColor() }, bright, "the new pick's words brighten")
    R.near({ rows.picked.words:GetTextColor() }, { 0.64, 0.21, 0.93 }, "words in a color of their own keep it")
    T.truthy(at.other and not at.picked, "opened again, the bar is beside the new pick")
    T.eq(rows.off.leftTexture1:GetAlpha(), 1, "and the check boxes still show")

    R.set(ns, "otherOn", false)
    T.falsy(next(bars()), "off, the bars go")
    show()
    T.falsy(next(bars()), "and none comes back")
    _G.EventRegistry = nil
    R.noErrors()
end)

T.test("controls: a menu row the client keeps from addons is passed over", function()
    local _, ns = load()
    local menu, rows = gameMenu()
    rows.on.IsForbidden = function() return true end
    rows.on.IsObjectType = function() error("asked a forbidden row") end
    local seen = 0
    ns.Daylight.Controls.MenuRows(menu, nil, function() seen = seen + 1 end)
    T.eq(seen, 4, "the other rows")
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

T.test("controls: Daylight UI's settings and setup, PenUltimate UI's own frames and a window switched off keep Daylight UI's, lists too", function()
    local DUI, ns = load()
    local WC = ns.WindowControls
    for _, name in ipairs({ "DaylightUIOptions", "DaylightUIInstaller", "PenUltimateUITestFrame", "DaylightUIMadeUp" }) do
        local host = room(ns, name)
        local f, b, d = slider(DUI, host), switch(DUI, host), owned(DUI, host)
        stub.RunTimers()
        local worn = name == "DaylightUIMadeUp"
        for _, c in ipairs({ f.slider, f.box, b, d }) do T.eq(WC.On(c), worn, name) end
        T.eq(b.track:IsShown(), not worn, name .. ": Daylight UI's pill")
        d:GetScript("OnClick")(d)
        T.eq(WC.ListRow(DUI.Widgets.MenuRow(2)) ~= nil and WC.ListRow(DUI.Widgets.MenuRow(2)).on == true,
            worn or name == "PenUltimateUITestFrame", name .. ": its list")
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
    T.truthy(ns.Daylight.SetOwn("windows.otherOn", false), "Windows off")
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
    for path, e in pairs(now) do if not before[path] then T.falsy(e.drawn, path .. " of PenUltimate UI's is gone") end end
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
