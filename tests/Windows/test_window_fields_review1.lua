local stub = require("stub")
local R = require("reach")
local C = require("controls_world")
local L = require("parts_lists")

-- What Codex found in PenUltimate UI's fields, chips and tabs on every window (docs/tasks/global-controls-step3.yaml, fix1), on Daylight UI's real
-- builders in a fake game whose Buttons and Frames have no method of an EditBox.

local room, drawn = C.room, C.drawn

local function load(on, before, after)
    local DUI, ns, Kit = C.load(on, before, after)
    L.ns = ns
    return DUI, ns, Kit
end

local function put(f, at, w, h)
    f:ClearAllPoints()
    f:SetPoint("CENTER", at, "CENTER", 0, 0)
    if w then f:SetSize(w, h) end
    return f
end

local function make(DUI, at)
    local e, c, t = put(DUI.Widgets.Input(at, { search = true }), at, 180, 24), put(DUI.Widgets.Chip(at, "All"), at, 50, 24),
        put(DUI.Widgets.Tab(at, "One"), at, 50, 24)
    t.Pick(true)
    stub.RunTimers()
    return e, c, t
end

local function housed(ns, e, what)
    local r = ns.WindowControls.Of(e)
    T.truthy(r and r.on and not e.bg:IsShown() and not e.edge:IsShown(), what .. ": Daylight UI's box is hidden")
    T.truthy(r.box, what .. ": the housing")
    L.paints(r.box.well, ns.Palette.Of(ns.Style.Hex("0b0d0f")), 1, what .. ": background")
    R.near(R.vc(r.box.edges.left), ns.Style.COMIC.ink, what .. ": border")
    return r
end

T.test("fields review 1, 1: a tab whose height is secret keeps it, and goes back to Daylight UI's once it was read", function()
    local DUI, ns = load(false)
    local at = room(ns)
    local t = put(DUI.Widgets.Tab(at, "One"), at, 50, 24)
    t.Pick(true)
    stub.HeldSecret(t.lineRest)
    R.set(ns, "enabled", true)
    T.truthy(ns.WindowControls.On(t), "fixture: dressed")
    stub.HeldSecret(t.lineRest, false)
    T.eq(t.lineRest:GetHeight(), 2, "its height is left alone")
    R.set(ns, "tabAlpha", 0.5)
    T.near(t.lineRest:GetHeight(), L.px(t, 3), 1e-6, "3 px once it can be read")
    R.set(ns, "otherOn", false)
    T.eq(t.lineRest:GetHeight(), 2, "and back")
    R.noErrors()
end)

-- Every call on f but IsForbidden raises, as the client has it.
local function forbid(f)
    for _, name in ipairs({ "IsVisible", "IsShown", "GetSize", "GetWidth", "GetHeight", "GetParent", "GetName", "HasFocus", "IsMouseOver", "GetJustifyH",
        "IsNumeric", "CreateTexture", "GetPoint", "SetPoint", "HookScript", "GetTextColor", "SetTextColor", "GetEffectiveScale", "IsProtected" }) do
        rawset(f, name, function() error("calling '" .. name .. "' on a forbidden object", 2) end)
    end
    f.__forbidden = true
end

T.test("fields review 1, 2: a control the client keeps from addons is never asked anything", function()
    local DUI, ns = load()
    local WC, at = ns.WindowControls, room(ns)
    local e, c, t = make(DUI, at)
    T.truthy(WC.On(e) and WC.On(c) and WC.On(t), "fixture: dressed")
    for _, f in ipairs({ e, c, t }) do forbid(f) end
    R.set(ns, "searchEdgeAlpha", 0.5)
    for _, f in ipairs({ e, c, t }) do WC.Of(f).d.s.Paint(false) end
    R.set(ns, "otherOn", false)
    R.set(ns, "otherOn", true)
    R.noErrors()

    local walled = room(ns)
    local inside = put(DUI.Widgets.Chip(walled, "Inside"), walled, 50, 24)
    walled.__forbidden = true
    stub.RunTimers()
    T.falsy(WC.On(inside), "nor is one in such a frame")
    R.noErrors()
end)

T.test("fields review 1, 3: a Button drawn as a field, Daylight UI's chat's, is a field", function()
    local DUI, ns = load()
    local b = put(CreateFrame("Button", nil, room(ns)), UIParent, 200, 24)      -- Chat Box.lua BuildFooter
    DUI.Widgets.InputLook(b)
    function b:HasFocus() return false end
    stub.RunTimers()
    R.noErrors()
    housed(ns, b, "the message field")
end)

T.test("fields review 1, 4: Daylight UI's pieces are back though its repaint fails", function()
    local DUI, ns = load()
    local at = room(ns)
    local _, c, t = make(DUI, at)
    c.Paint = function() error("a plugin's paint") end
    t.Paint = c.Paint
    R.set(ns, "otherOn", false)
    for _, k in ipairs({ "base", "bg", "edge", "lit" }) do T.truthy(c[k]:IsShown(), "the chip's " .. k) end
    T.falsy(ns.WindowControls.Of(c).box.well:IsShown(), "PenUltimate UI's is gone")
    T.eq(t.lineRest:GetHeight(), 2, "the tab line's height")
end)

T.test("fields review 1, 5: a plugin's place and color of a chip's and a tab's word stay", function()
    local DUI, ns = load(false)
    local at = room(ns)
    local _, c, t = make(DUI, at)
    c.SetOn(true)
    C.frames(10)
    c.text:ClearAllPoints()
    c.text:SetPoint("LEFT", c, "LEFT", 9, 1)
    c.text:SetTextColor(0.9, 0.1, 0.2, 1)
    t.text:SetTextColor(0.1, 0.9, 0.2, 1)
    local function same(what)
        local p, rel, relP, x, y = c.text:GetPoint(1)
        T.eq(table.concat({ p, tostring(rel == c), relP, x, y }, " "), "LEFT true LEFT 9 1", what .. ": the chip's word stands where it was")
        T.eq(c.text:GetNumPoints(), 1, what .. ": by one point")
        R.near({ t.text:GetTextColor() }, { 0.1, 0.9, 0.2 }, what .. ": the tab's word")
    end
    R.set(ns, "enabled", true)
    T.truthy(ns.WindowControls.On(c), "fixture: dressed")
    same("on")
    R.near({ c.text:GetTextColor() }, ns.Style.PANEL.text, "on: a picked chip's word is light")
    R.set(ns, "chipAlpha", 0.5)
    R.set(ns, "otherOn", false)
    same("off")
    R.near({ c.text:GetTextColor() }, { 0.9, 0.1, 0.2 }, "off: the chip's own color")
    R.noErrors()
end)

-- A plugin's window with Daylight UI's header tabs, its first one picked.
local function window(DUI)
    local f = DUI.Win.New({ name = "SomePluginWindow", w = 400, h = 300 })
    DUI.Win.Header(f, { title = "Some plugin" })
    f.tab = "one"
    DUI.Win.Tabs(f, { { id = "one", text = "One" }, { id = "two", text = "Two" } }, function() end)
    f:Show()
    stub.RunTimers()
    return f
end

T.test("fields review 1, 6: a plugin that claims the windows' tabs keeps them, from before or after", function()
    local DUI, ns = load()
    local f = window(DUI)
    local b, WC = f.tabs[1], ns.WindowControls
    T.truthy(WC.On(b), "fixture: the window's tab wears the line")
    local body = put(DUI.Widgets.Tab(f, "Body"), f, 60, 24)
    body.Pick(true)
    stub.RunTimers()
    local h = DUI.API.For("Peer").Paint("window", function(w, parts)
        for _, x in ipairs(w == f and parts.tabs or {}) do x.line:SetVertexColor(0, 0, 1, 0.8) end
    end, { owns = { "tabs" } })
    stub.RunTimers()
    local function peers(what)
        T.falsy(WC.On(b), what .. ": left to the plugin")
        R.near(R.vc(b.line), { 0, 0, 1 }, what .. ": its blue")
        T.eq(b.lineRest:GetHeight(), 2, what .. ": Daylight UI's height")
    end
    peers("claimed")
    T.truthy(WC.On(body), "a tab in the window's body is no window tab")
    R.set(ns, "tabAlpha", 0.5)
    peers("a new opacity")
    R.set(ns, "otherOn", false)
    peers("off")
    R.set(ns, "otherOn", true)
    peers("on again")
    DUI.API.Off(h)
    stub.RunTimers()
    T.truthy(WC.On(b), "the claim is over")
    R.noErrors()
end)

T.test("fields review 1, 7: what a plugin made before PenUltimate UI loaded is found", function()
    local e, c, t, area, side, slider
    local DUI, ns = load(false, nil, function(DUI)
        local at = CreateFrame("Frame", nil, UIParent)
        at:SetPoint("CENTER")
        at:SetSize(400, 300)
        e, c, t = make(DUI, at)
        area = DUI.Widgets.TextArea(at, { outline = true })
        area:SetSize(100, 60)
        area:SetPoint("CENTER", at, "CENTER", 0, 0)
        slider = C.slider(DUI, at)
        side = put(CreateFrame("Button", nil, at), at, 32, 32)
        side.Icon = side:CreateTexture()
        DUI.Skins.Kit().SideTab(side, function() return true end, nil, true)
    end)
    local WC = ns.WindowControls
    T.isnil(WC.Of(e), "fixture: its builder was not followed")
    R.set(ns, "enabled", true)
    for _ = 1, 60 do stub.RunTimers() end
    T.truthy(ns.WindowButtons.Searched(), "fixture: the search is over")
    for what, f in pairs({ field = e, chip = c, tab = t, ["text area"] = area.box, ["icon tab"] = side }) do T.truthy(WC.On(f), what) end
    T.isnil(WC.Of(slider.box), "a slider's number stays with its slider")
    housed(ns, e, "the field")
    c.SetOn(true)
    C.frames(10)
    T.truthy(WC.Of(c).box.wash:IsShown(), "and followed from then on")
    R.set(ns, "otherOn", false)
    T.truthy(e.bg:IsShown() and c.base:IsShown() and t.lineRest:GetHeight() == 2, "off gives them back")
    R.noErrors()
end)

T.test("fields review 1, 9: a field with no size yet is drawn whole", function()
    local DUI, ns = load(false)
    local at = room(ns)
    local e = DUI.Widgets.Input(at, { search = true })
    e:SetPoint("CENTER", at, "CENTER", 0, 0)
    e:SetSize(0, 0)
    R.set(ns, "enabled", true)
    housed(ns, e, "no size")
    R.noErrors()
end)

T.test("fields review 1, 9: a control that cannot be drawn for want of a size keeps Daylight UI's until it can", function()
    local DUI, ns = load(false)
    local s = C.switch(DUI, room(ns))
    stub.HeldSecret(s.track)
    R.set(ns, "enabled", true)
    T.truthy(s.track:IsShown() and s.knob:IsShown() and not ns.WindowControls.On(s), "a secret size: Daylight UI's")
    stub.HeldSecret(s.track, false)
    s.SetOn(true)
    T.truthy(ns.WindowControls.On(s) and not s.track:IsShown(), "PenUltimate UI's from its next paint")
    R.noErrors()
end)

T.test("fields review 1, 10: an addon's box is dim while disabled, as soon as it says so", function()
    local DUI, ns = load()
    local at = room(ns)
    local w = { type = "EditBox", SetDisabled = function(self, is) self.disabled = is end }
    local e = put(CreateFrame("EditBox", nil, at), at, 120, 20)
    w.editbox, e.obj = e, w
    DUI.Widgets.InputLook(e, {})
    stub.RunTimers()
    local o = ns.WindowControls.Of(e).box
    T.truthy(o, "the housing")
    T.near(R.vc(o.edges.left)[4], 1, 1e-6, "live")
    w:SetDisabled(true)
    T.near(R.vc(o.edges.left)[4], 0.4, 1e-6, "disabled: its border")
    T.near(R.vc(o.well)[4], 0.4, 1e-6, "and its background")
    R.set(ns, "fieldEdgeAlpha", 0.5)
    T.near(R.vc(o.edges.left)[4], 0.2, 1e-6, "at the new opacity")
    w:SetDisabled(false)
    T.near(R.vc(o.edges.left)[4], 0.5, 1e-6, "and live again")
    R.noErrors()
end)

T.test("fields review 1, 11: a tab line its maker hides stays hidden, picked while the tab opacity is 0", function()
    stub.AlphaRule = true                           -- a texture's alpha is the last one set, as the client has it
    local DUI, ns = load()
    local at = room(ns)
    local chat = put(DUI.Widgets.Tab(at, "Guild", { paintLine = function(t) t:SetAlpha(0) end }), at, 60, 24)
    local plain = put(DUI.Widgets.Tab(at, "Buy"), at, 60, 24)
    stub.RunTimers()
    R.set(ns, "tabAlpha", 0)
    chat.Pick(true)
    plain.Pick(true)
    T.eq(plain.line:GetAlpha(), 0, "fixture: opacity 0")
    R.set(ns, "tabAlpha", 1)
    T.eq(chat.line:GetAlpha(), 0, "hidden still")
    T.eq(plain.line:GetAlpha(), 1, "another tab's is back")
    stub.AlphaRule = nil
    R.noErrors()
end)

T.test("fields review 1, 12: the pointer never lights the group finder's note, as in Daylight UI", function()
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
    r.d.typed = function()
        return { HasFocus = function() return true end, IsMouseOver = function() return true end, IsVisible = function() return true end }
    end
    n.Listing.Glow(true)
    L.frame(5)
    T.eq(r.box.m.on, true, "clicked into")
    R.near(R.vc(r.box.edges.left), ns.Style.COMIC.ink, "its border is the resting one")
    R.noErrors()
end)

T.test("fields review 1, 13: a refresh of unlock mode's box pops no tick and draws no row that did not change", function()
    local DUI, ns = load()
    local shown, areas = {}, {}
    for i = 1, 15 do
        shown["a" .. i] = true
        areas[i] = { key = "a" .. i, label = "Area " .. i }
    end
    local U = DUI.TestBox.Unlock
    DUI.Movers.Areas = function() return areas end
    DUI.Movers.AreaShown = function(k) return shown[k] end
    U.Layout()
    U.frame:Show()
    stub.RunTimers()
    local WC, rows = ns.WindowControls, U.box.rows
    T.truthy(WC.On(rows[1]) and WC.On(rows[15]), "fixture: dressed")
    local pops, paints, pop, paint = 0, 0, DUI.Motion.Pop, WC.Paint
    DUI.Motion.Pop = function(...) pops = pops + 1 return pop(...) end
    WC.Paint = function(...) paints = paints + 1 return paint(...) end
    local function leave()
        pops, paints = 0, 0
        rows[1]:GetScript("OnLeave")(rows[1])
        return pops, paints
    end
    local a, b = leave()
    T.eq(a, 0, "no tick pops")
    T.eq(b, 0, "no row is drawn")
    shown.a2 = false
    a, b = leave()
    T.eq(a, 0, "one turned off pops none")
    T.eq(b, 1, "and is drawn alone")
    DUI.Motion.Pop, WC.Paint = pop, paint
    for _, row in ipairs(rows) do T.falsy(row.check:GetTexture(), "no tick has a picture") end
    R.set(ns, "otherOn", false)
    T.truthy(rows[1].check:GetTexture() and rows[1].check:IsShown() and not rows[2].check:IsShown(), "off: Daylight UI's ticks")
    R.noErrors()
end)

T.test("fields review 1: a number typed in has the box words have, and the one beside a slider the rule", function()
    local DUI, ns = load()
    local at = room(ns)
    for what, opts in pairs({ ["how many"] = { justify = "CENTER", numeric = true }, ["max price"] = { justify = "RIGHT", hint = "Max price" } }) do
        local e = put(DUI.Widgets.Input(at, opts), at, 80, 24)
        e.IsNumeric = function() return opts.numeric == true end
        local ink = { e:GetTextColor() }
        stub.RunTimers()
        local r = housed(ns, e, what)
        T.eq(e:GetJustifyH(), opts.justify, what .. ": its text stays there")
        R.near({ e:GetTextColor() }, ink, what .. ": in its own color")
        e:SetFocus()
        if not r.box.m.on then e:GetScript("OnEditFocusGained")(e) end
        T.truthy(r.box.m.on, what .. ": the line sweeps in as it is typed in")
    end
    local s = C.slider(DUI, at)
    stub.RunTimers()
    local r = ns.WindowControls.Of(s.box)
    T.truthy(drawn(r.view, "rule") and not r.box, "beside a slider")
    R.noErrors()
end)

T.test("fields review 1: a box whose own HasFocus cannot answer until it is built is drawn, and lit once typed in", function()
    local DUI, ns = load()
    local b = put(CreateFrame("Frame", nil, room(ns)), UIParent, 200, 24)       -- retail's group finder, Lfg/Retail/Search.lua Holder
    local lent
    b.HasFocus = function() return lent.typing end
    DUI.Widgets.InputLook(b)
    R.noErrors()
    lent = { typing = false }
    stub.RunTimers()
    local r = housed(ns, b, "the borrowed box")
    T.falsy(r.box.m.on, "not lit at rest")
    lent.typing = true
    b.Ease()
    b.Paint()
    T.truthy(r.box.m.on, "the line sweeps in as it is typed in")
    R.noErrors()
end)
