local stub = require("stub")
local R = require("reach")
local C = require("controls_world")

-- The first review of PinnoUI's controls on Daylight UI's (docs/tasks/global-controls-step2.yaml, fix1): one test a finding.

local load, room, slider, switch, frames, piece, drawn, owned, lit = C.load, C.room, C.slider, C.switch, C.frames, C.piece, C.drawn, C.owned, C.lit

local KEYS, WORDS = { "a", "b", "c" }, { a = "Alpha", b = "Beta", c = "Gamma" }

local function open(DUI, owner, current, opts)
    DUI.Widgets.OpenMenu(owner, KEYS, WORDS, current, function() end, nil, opts)
    return DUI.Widgets.MenuRow(1), DUI.Widgets.MenuRow(2)
end

local function box(ns)
    local menu, shell = ns.Daylight.Controls.List()
    return ns.Shells.Box(shell), menu, shell
end

local function words(row) return select(4, row.text:GetPoint(1)), -select(4, row.text:GetPoint(2)) end

-- How often f of table t runs while run() does, by its first argument.
local function counted(t, f, run)
    local real, n = t[f], {}
    t[f] = function(kind, ...)
        n[kind] = (n[kind] or 0) + 1
        return real(kind, ...)
    end
    run()
    t[f] = real
    return n
end

T.test("controls review 1: a list whose owner keeps Daylight UI's look has Daylight UI's box too, whatever it was before", function()
    local DUI, ns = load()
    local plain, craft = room(ns, "DaylightUIOptions"), room(ns, "DaylightUICraft")
    local function daylight(owner, what)
        open(DUI, owner, "b")
        local _, _, shell = box(ns)
        T.falsy(ns.Shells.On(shell), what .. ": PinnoUI's box is off")
        T.truthy(shell.bg == nil or shell.bg:IsShown(), what .. ": Daylight UI's background shows")
        DUI.Widgets.CloseMenu()
    end
    daylight(plain, "the first list")
    open(DUI, craft, "b")
    local _, _, shell = box(ns)
    T.truthy(ns.Shells.On(shell), "the Professions window's wears the look")
    daylight(room(ns, "DaylightUIInstaller"), "after it, setup's")
    R.set(ns, "craftOn", false)
    daylight(craft, "a window switched off")
    R.noErrors()
end)

T.test("controls review 1: a settings page built for the controller off to the side is never touched", function()
    local DUI, ns = load()
    local home = CreateFrame("Frame", nil, UIParent)
    DUI.OptionsPanel = DUI.OptionsPanel or {}
    DUI.OptionsPanel.offstage = home
    local page = CreateFrame("Frame", nil, home)
    local f, b = slider(DUI, page), switch(DUI, page)
    local button = DUI.Widgets.Button and DUI.Widgets.Button(page, "Go")
    stub.RunTimers()
    for _, c in ipairs({ f.slider, f.box, b }) do
        T.falsy(ns.WindowControls.On(c), "it keeps Daylight UI's look")
        T.falsy(ns.WindowControls.Of(c).watched, "and nothing of PinnoUI's follows it")
    end
    if button then T.falsy(ns.WindowButtons.On(button), "a button too") end
    page:SetParent(room(ns, "DaylightUIMadeUp"))
    ns.WindowControls.Apply()
    T.truthy(ns.WindowControls.On(b), "in a window of another kind it wears the look")
    R.noErrors()
end)

T.test("controls review 1: a slider drawn at another scale leaves no dash behind, on or off", function()
    local DUI, ns = load()
    local at = room(ns)
    local f = slider(DUI, at)
    stub.RunTimers()
    local r = ns.WindowControls.Of(f.slider)
    local function shown()
        local n = 0
        for _, t in ipairs(r.ash) do if t:IsShown() then n = n + 1 end end
        return n
    end
    local before = shown()
    at:SetScale(at:GetScale() * 0.75)            -- 12 dashes for 14, by their whole px
    ns.WindowControls.Apply()
    T.truthy(r.ash.shown < before, "fewer dashes fit")
    T.eq(shown(), r.ash.shown, "no more than those show")
    ns.WindowControls.Stop()
    T.eq(shown(), 0, "none while off")
    R.noErrors()
end)

T.test("controls review 1: a list keeps Daylight UI's width; its words give way to the seal, and a submenu's row has none unless picked", function()
    local DUI, ns = load(false)
    stub.measure = function(fs) return 8 * #(fs.__text or "") end
    local owner = room(ns)
    owner:SetSize(60, 20)
    local opts = { more = { c = true } }
    open(DUI, owner, "a", opts)
    local _, menu = box(ns)
    local width = menu:GetWidth()
    DUI.Widgets.CloseMenu()
    R.set(ns, "enabled", true)
    for _, size in ipairs({ 14, 24 }) do
        R.set(ns, "markSize", size)
        open(DUI, owner, "a", opts)
        T.eq(menu:GetWidth(), width, "the width at mark size " .. size)
        for i = 1, 3 do
            local row = DUI.Widgets.MenuRow(i)
            row:SetSize(width, 26)
            ns.WindowControls.Apply()
            local from, till = words(row)
            T.near(from, i == 3 and 12 or (14 + size + 7) / 1.2, 1e-6, i == 3 and "a submenu's words stay" or "past the seal")
            T.truthy(width - from - till >= 1, "and never inside out")
        end
        T.eq(select(2, words(DUI.Widgets.MenuRow(3))), 30, "clear of the submenu's arrow")
        DUI.Widgets.CloseMenu()
        open(DUI, owner, "c", opts)
        T.near(words(DUI.Widgets.MenuRow(3)), (14 + size + 7) / 1.2, 1e-6, "the picked submenu's row has its seal")
        DUI.Widgets.CloseMenu()
    end
    ns.WindowControls.Stop()
    local from, till = words(DUI.Widgets.MenuRow(1))
    T.eq(from .. "/" .. till, "12/30", "and exactly where they were")
    stub.measure = nil
    R.noErrors()
end)

T.test("controls review 1: the picked and the hovered row lie inside the list's border", function()
    local DUI, ns = load()
    local first, picked = open(DUI, room(ns), "b")
    first:GetScript("OnEnter")(first)
    for _, px in ipairs({ 1, 4 }) do
        R.set(ns, "buttonEdgeSize", px)
        for _, row in ipairs({ first, picked }) do
            local t, unit = piece(ns.WindowControls.ListRow(row).view, "ground"), ns.Geometry.Px(row, 1)
            T.near(select(4, t:GetPoint(1)), px * unit, 1e-6, "its left at a border of " .. px)
            T.near(select(4, t:GetPoint(2)), -px * unit, 1e-6, "its right")
        end
        local bar = piece(ns.WindowControls.ListRow(picked).view, "bar")
        T.near(select(4, bar:GetPoint(1)), px * ns.Geometry.Px(picked, 1), 1e-6, "the bar")
    end
    R.noErrors()
end)

T.test("controls review 1: Daylight UI's own border and background opacity do not reach the list", function()
    local DUI, ns = load()
    DUI.DB.General().borderAlpha = 0
    open(DUI, room(ns), "b")
    local b, _, shell = box(ns)
    DUI.Style.PaintShellColors(shell)
    T.truthy(b.top:IsShown() and b.left:IsShown(), "the border shows")
    T.near(select(4, b.top:GetVertexColor()) or b.top:GetAlpha(), 1, 1e-6, "at PinnoUI's opacity")
    T.truthy(b.back:IsShown(), "and the background")
    R.set(ns, "searchEdgeAlpha", 0.3)
    T.near(select(4, b.top:GetVertexColor()), 0.3, 0.005, "its own option sets it")
    R.noErrors()
end)

T.test("controls review 1: mark size 0 draws no mark at all, and the words are where Daylight UI has them", function()
    local DUI, ns = load()
    local d = owned(DUI, room(ns))
    stub.RunTimers()
    R.set(ns, "markSize", 0)
    d:GetScript("OnClick")(d)
    local head, picked = ns.WindowControls.Of(d), ns.WindowControls.ListRow(DUI.Widgets.MenuRow(2))
    for _, key in ipairs({ "chL0", "chR0" }) do T.falsy(piece(head.view, key), "no arrow") end
    for _, key in ipairs({ "bar", "sealT", "core" }) do T.falsy(piece(picked.view, key), "no " .. key) end
    local ground = R.vc(piece(picked.view, "ground"))
    picked.frame:GetScript("OnEnter")(picked.frame)
    R.near(R.vc(piece(picked.view, "ground")), ground, "its ground says which is picked, under the pointer too")
    T.eq(words(picked.frame), 12, "the words")
    R.noErrors()
end)

T.test("controls review 1: the sample lays and colors a row's words as the live row does, at every mark size", function()
    local DUI, ns = load()
    local row = open(DUI, room(ns), "a")
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetScale(row:GetEffectiveScale() / UIParent:GetEffectiveScale())
    f:SetSize(200, 26)
    row:SetSize(200, 26)
    local text = f:CreateFontString()
    local paint = ns.WindowPreview.Parts.listRow(f, { picked = true, text = text, scale = ns.ControlArt.Scale(row) * ns.ControlArt.PX })
    for _, size in ipairs({ 14, 24, 0, 7 }) do
        R.set(ns, "markSize", size)
        paint(ns.WindowPreview.Values())
        local from, till = words(row)
        T.near(select(4, text:GetPoint(1)), from, 1e-6, "where they start at " .. size)
        T.near(-select(4, text:GetPoint(2)), till, 1e-6, "and end")
        R.near({ text:GetTextColor() }, { row.text:GetTextColor() }, "their color")
    end
    R.noErrors()
end)

T.test("controls review 1: under the pointer a control is lit over what it has at rest, whoever tells of the pointer, and in the sample", function()
    local DUI, ns = load(false)
    local row = CreateFrame("Button", nil, room(ns))
    row:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    row:SetSize(200, 20)
    local own, told = switch(DUI, room(ns)), switch(DUI, row)
    told:EnableMouse(false)
    R.set(ns, "enabled", true)
    R.set(ns, "switchAlpha", 0.5)
    row:GetScript("OnEnter")(row)
    own:GetScript("OnEnter")(own)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetSize(own:GetSize())
    ns.WindowPreview.Parts.switch(f, { over = true, scale = 1 })(ns.WindowPreview.Values())
    local function look(v)
        local rim, hot = drawn(v, "rimT"), drawn(v, "hotT")
        T.truthy(rim and hot, "both edges are drawn")
        return ("%.2f %.2f %.2f %.2f, %.2f %.2f %.2f %.2f"):format(rim[3], rim[4], rim[5], rim[6], hot[3], hot[4], hot[5], hot[6])
    end
    local a, b = ns.WindowControls.Of(own).view, ns.WindowControls.Of(told).view
    T.eq(look(b), look(a), "lit from its row as from its own frame")
    T.truthy(lit(b, "hotT"), "now")
    local n = 0
    for _, t in ipairs({ f:GetRegions() }) do if t:IsShown() and t:GetDrawLayer() == "OVERLAY" then n = n + 1 end end
    T.eq(n, 4, "the sample has the lit edge over its own")
    row:Hide()
    T.falsy(lit(b, "hotT"), "hidden with its row, it is at rest")
    R.noErrors()
end)

T.test("controls review 1: Control text sets a number's and a list's words, typed, picked and quiet, and off gives theirs back", function()
    local DUI, ns = load(false)
    local host = room(ns)
    local f = slider(DUI, host)
    local was = { f.box:GetTextColor() }
    R.set(ns, "enabled", true)
    local quiet, picked = open(DUI, host, "b")
    local P, F = ns.Style.PANEL, ns.Style.FUSE
    R.near({ f.box:GetTextColor() }, ns.Style.COMIC.text, "the number as the art has it")
    R.near({ picked.text:GetTextColor() }, P.text, "the picked row")
    R.near({ quiet.text:GetTextColor() }, P.dim, "a quiet one")
    R.set(ns, "controlTextColor", { 0.5, 0, 0 })
    R.set(ns, "controlTextAlpha", 0.6)
    f.box:SetFocus()
    f.box:GetScript("OnEditFocusGained")(f.box)
    for what, fs in pairs({ typed = f.box, picked = picked.text, quiet = quiet.text }) do
        local r, g, b, a = fs:GetTextColor()
        T.truthy(r > 0.3 and g == 0 and b == 0, what .. " takes the color")
        T.near(a, 0.6, 1e-6, what .. " and the opacity")
    end
    f.box:ClearFocus()
    ns.WindowControls.Stop()
    R.near({ f.box:GetTextColor() }, was, "the number's own color again")
    R.near({ picked.text:GetTextColor() }, { DUI.Style.Accent() }, "and the picked row's")
    R.noErrors()
end)

T.test("controls review 1: a row lit by a secure button's hand-over is drawn lit", function()
    local DUI, ns = load(false)
    local row = open(DUI, room(ns), "b")
    row.hl.SetShown = function(t, is) t.__shown = is end        -- the client's calls no Show or Hide of the texture's
    R.set(ns, "enabled", true)
    local r = ns.WindowControls.ListRow(row)
    row.hl:SetShown(true)
    T.truthy(piece(r.view, "ground"), "lit")
    row.hl:SetShown(false)
    T.falsy(piece(r.view, "ground"), "and at rest")
    R.noErrors()
end)

T.test("controls review 1: a slider hidden while dragged is at rest when it shows again", function()
    local DUI, ns = load()
    local f = slider(DUI, room(ns))
    stub.RunTimers()
    local s, r = f.slider, ns.WindowControls.Of(f.slider)
    s:GetScript("OnEnter")(s)
    s:GetScript("OnMouseDown")(s, "LeftButton")
    s:GetScript("OnLeave")(s)
    frames(8)
    T.eq(drawn(r.view, "disc")[1], 14, "held, it is large")
    f:Hide()
    f:Show()
    T.eq(drawn(r.view, "disc")[1], 12, "at rest")
    R.near(R.vc(piece(r.view, "disc")), R.classColor(ns), "and not hot")
    R.noErrors()
end)

T.test("controls review 1: a list is painted once as it opens, again or in place of another", function()
    local DUI, ns = load()
    local owner, WC = room(ns), ns.WindowControls
    open(DUI, owner, "b")
    local n = counted(WC, "Paint", function() open(DUI, owner, "c") end)
    T.eq(n.row, 3, "in place of another")
    DUI.Widgets.CloseMenu()
    n = counted(WC, "Paint", function() open(DUI, owner, "a") end)
    T.eq(n.row, 3, "opened again")
    T.truthy(piece(WC.ListRow(DUI.Widgets.MenuRow(1)).view, "bar"), "with its new pick")
    T.falsy(piece(WC.ListRow(DUI.Widgets.MenuRow(2)).view, "bar"), "and not the last one's")
    R.noErrors()
end)

T.test("controls review 1: a step on the Windows page draws the kinds that show it and no other", function()
    local DUI, ns = load()
    local host = room(ns)
    slider(DUI, host)
    switch(DUI, host)
    owned(DUI, host)
    stub.RunTimers()
    open(DUI, host, "b")
    stub.RunTimers()                                -- the list's own scrollbar has its first paint
    for path, kinds in pairs({ switchAlpha = "switch", sliderGlowAlpha = "slider", dropdownAlpha = "dropdown", searchFocusAlpha = "chip entry field", searchWashAlpha = "chip", fieldEdgeAlpha = DUI.IS_RETAIL and "dropdown field" or "field", fieldOnAlpha = "field",
        listHoverAlpha = "row", controlTextAlpha = "entry row", switchOffAlpha = "row switch", bodyAlpha = "" }) do
        local out = {}
        for kind in pairs(counted(ns.WindowControls, "Paint", function() R.set(ns, path, 0.4) end)) do out[#out + 1] = kind end
        table.sort(out)
        T.eq(table.concat(out, " "), kinds, path)
    end
    R.noErrors()
end)

T.test("controls review 1: a menu of actions has no seals and keeps its words in place; a list with a value or ticks has them", function()
    local DUI, ns = load()
    local owner = room(ns)
    local function seals(current, opts)
        local row = open(DUI, owner, current, opts)
        local r = ns.WindowControls.ListRow(row)
        T.truthy(r.on, "it wears the look")
        DUI.Widgets.CloseMenu()
        return piece(r.view, "sealT") ~= nil, (words(row))
    end
    local function is(what, want, current, opts)
        local has, from = seals(current, opts)
        T.eq(has, want, what)
        T.near(from, want and 35 / 1.2 or 12, 1e-6, what .. ": its words")
    end
    is("a current value", true, "b")
    is("a menu of actions, in the same rows", false, nil)
    is("a menu of ticks", true, nil, { checked = function() return false end })
    is("Click again", false, nil, { confirm = { a = true }, atCursor = true })
    is("nothing picked yet", true, "")
    is("a bag item's menu, which names a group it does not offer", false, "consumables", { atCursor = true })
    R.noErrors()
end)
