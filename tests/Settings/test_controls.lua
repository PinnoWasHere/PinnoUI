local stub = require("stub")

-- The Study 009 control kit (PinnoUI/Settings/Controls.lua): bindings apply at once, values clamp to
-- their range and step, disabled controls stay in place, and the grid keeps every slot.

local function load()
    local _, ns = stub.LoadPlugin({ module = true })
    local parent = CreateFrame("Frame", nil, UIParent)
    parent:SetSize(600, 400)
    return ns, parent
end

local function bound(v)
    local b = { v = v, sets = 0 }
    b.get = function() return b.v end
    b.set = function(x) b.v = x; b.sets = b.sets + 1 end
    return b
end

T.test("controls: a slider sets through its binding, clamped to range and step", function()
    local ns, parent = load()
    local b = bound(18)
    local s = ns.Controls.Slider(parent, { label = "Row height", min = 0, max = 30, step = 1, get = b.get, set = b.set })
    s.font = "general"
    T.truthy(s:Layout(0, 0, 180, 1) > 0, "has a height")
    ns.Controls.Set(s, 22.6)
    T.eq(b.v, 23, "rounded to the step")
    ns.Controls.Set(s, 99)
    T.eq(b.v, 30, "clamped to max")
    s.field:SetFocus()
    s.field:SetText("7")
    s.field:GetScript("OnTextChanged")(s.field, true)
    T.eq(b.v, 7, "the embedded number sets it as it is typed")
    s.field:ClearFocus()
    T.eq(b.v, 7, "and keeps it when let go")
    T.falsy(s.hit:GetScript("OnMouseWheel"), "the wheel does not change the value")
    T.falsy(s.hit:IsMouseWheelEnabled(), "the wheel passes to the page")
end)

T.test("controls: a number typed between a slider's steps is kept, and a drag or a key still goes by the steps", function()
    local ns, parent = load()
    local function typed(step, text)
        local b = bound(10)
        local s = ns.Controls.Slider(parent, { label = "Size", min = 0, max = 100, step = step, get = b.get, set = b.set })
        s.font = "general"
        s:Layout(0, 0, 180, 1)
        s.field:SetFocus()
        s.field:SetText(text)
        s.field:GetScript("OnTextChanged")(s.field, true)
        s.field:ClearFocus()
        return b, s
    end
    local b, s = typed(5, "43")
    T.eq(b.v, 43)
    T.eq(s.field:GetText(), "43")
    s:Key("RIGHT")
    T.eq(b.v, 45, "a key goes to the next step")
    ns.Controls.Set(s, 43)
    T.eq(b.v, 45, "a drag's value is on the steps")
    T.eq(typed(2, "101").v, 100, "held to the range")
    T.eq(typed(5, "12.4").v, 12, "whole numbers where the steps are whole")
    T.near(typed(0.25, "1.3").v, 1.3, 1e-9, "two decimals where they are not")
end)

-- A 0-100 slider 200 px wide holding v, with its track's left at 100 px (the fake game resolves
-- no anchors). at(frac) puts the pointer on the track, frame() runs one held frame, up(false)
-- lifts the button without a mouse up. o adds to the slider's options. done() puts the
-- button read back.
local function gesture(v, o)
    local ns, parent = load()
    local b = bound(v)
    local opts = { label = "Row height", min = 0, max = 100, step = 1, get = b.get, set = b.set }
    for key, x in pairs(o or {}) do opts[key] = x end
    local s = ns.Controls.Slider(parent, opts)
    s.font = "general"
    s:Layout(0, 0, 200, 1)
    s.hit.GetLeft = function() return 100 end
    s.hit.GetWidth = function() return 200 end
    local g = { ns = ns, b = b, s = s, button = true }
    local was = rawget(_G, "IsMouseButtonDown")
    _G.IsMouseButtonDown = function() return g.button end
    function g.at(frac) stub.cursorPos = { (100 + frac * 200) * s.hit:GetEffectiveScale(), 500 } end
    function g.down(frac) g.at(frac); s.hit:GetScript("OnMouseDown")(s.hit, "LeftButton") end
    function g.frame(frac)
        if frac then g.at(frac) end
        local fn = s.hit:GetScript("OnUpdate")
        if fn then fn(s.hit, 1 / 60) end
    end
    function g.up() g.button = false; s.hit:GetScript("OnMouseUp")(s.hit, "LeftButton") end
    function g.done() _G.IsMouseButtonDown = was end
    return g
end

T.test("controls: a slider drag stores each changed value as it draws it (D15)", function()
    local g = gesture(50)
    g.down(0.25)
    T.eq(g.s.field:GetText(), "25", "the click jumps there")
    T.eq(g.b.v, 25, "and stores it")
    g.frame(0.3)
    g.frame(0.3)
    g.frame(0.4)
    T.eq(g.s.field:GetText(), "40", "the readout follows the drag")
    T.eq(g.b.v, 40, "the stored value follows it too")
    T.eq(g.b.sets, 3, "one set per changed value")
    g.up()
    T.eq(g.b.sets, 3, "the release sets nothing more")
    T.isnil(g.s.hit:GetScript("OnUpdate"), "the drag stops")
    T.eq(g.s.field:GetText(), "40")
    g.done()
end)

T.test("controls: a slider that waits for its release stores once, when it is let go or typed in full", function()
    local g = gesture(50, { onRelease = true })
    g.down(0.25)
    g.frame(0.4)
    T.eq(g.s.field:GetText(), "40", "the readout follows the drag")
    T.eq(g.b.sets, 0, "nothing is stored while held")
    g.up()
    T.eq(g.b.v, 40)
    T.eq(g.b.sets, 1, "one set, at the release")
    g.button = true
    g.down(0.9)
    g.frame(0.4)
    g.up()
    T.eq(g.b.sets, 1, "back on the value it began on, nothing is stored")

    local field = g.s.field
    local function type(text)
        field:SetFocus()
        field:SetText(text)
        field:GetScript("OnTextChanged")(field, true)
    end
    type("7")
    type("70")
    T.eq(g.b.v, 40, "nor while a number is typed")
    field:GetScript("OnEscapePressed")(field)
    T.eq(g.b.sets, 1, "Escape stores nothing")
    type("70")
    field:GetScript("OnEnterPressed")(field)
    T.eq(g.b.v, 70, "Enter stores it")
    g.done()
end)

T.test("controls: a slider hidden mid-drag keeps its last value and does not drag once shown", function()
    local g = gesture(50)
    g.down(0.25)
    g.frame(0.4)
    g.s.frame:Hide()
    T.eq(g.b.sets, 2, "hidden: nothing more")
    T.eq(g.b.v, 40, "the last value drawn")
    T.isnil(g.s.hit:GetScript("OnUpdate"), "the drag stops")
    g.button = false
    g.s.frame:Show()
    g.frame(0.9)
    g.frame(0.9)
    T.eq(g.b.sets, 2, "later frames set nothing")
    T.eq(g.s.field:GetText(), "40", "nor draw the pointer's value")
    g.done()
end)

T.test("controls: a slider whose button is found up ends the drag without a mouse up", function()
    local g = gesture(50)
    g.down(0.25)
    g.frame(0.4)
    g.button = false
    g.frame(0.8)
    T.eq(g.b.sets, 2, "nothing set after the button came up")
    T.eq(g.b.v, 40, "the last value drawn while held, not the pointer's after the release")
    T.isnil(g.s.hit:GetScript("OnUpdate"), "the drag stops")
    g.done()
end)

T.test("controls: a disabled slider takes no input", function()
    local g = gesture(50, { disabled = function() return true end })
    g.down(0.25)
    T.isnil(g.s.hit:GetScript("OnUpdate"), "no drag starts")
    g.frame(0.4)
    g.up()
    T.eq(g.b.sets, 0, "nothing is set")
    T.eq(g.s.field:GetText(), "50", "it shows its value")
    g.done()
end)

T.test("controls: a slider gesture that ends on its starting value puts the stored value back exactly", function()
    local undone = 0
    local g
    g = gesture(50, { keep = function() return { undo = function() undone = undone + 1; g.b.v = 50 end } end })
    g.down(0.5)
    g.frame(0.7)
    g.frame(0.5)
    g.up()
    T.eq(g.b.v, 50)
    T.eq(undone, 1, "the gesture's undo runs once")
    undone = 0
    g.button = true
    g.down(0.5)
    g.up()
    T.eq(undone, 0, "a click on the shown value writes nothing, so nothing is undone")
    g.done()
end)

T.test("controls: a slider tells its listeners once when a gesture ends", function()
    local ended = {}
    local g = gesture(50)
    g.ns.Controls.OnGestureEnd(function(c, wrote) ended[#ended + 1] = (c == g.s and "slider" or "?") .. " " .. tostring(wrote) end)
    g.down(0.25)
    T.eq(g.ns.Controls.Dragging(), g.s, "held")
    g.frame(0.4)
    g.up()
    T.isnil(g.ns.Controls.Dragging(), "let go")
    T.eq(table.concat(ended, ", "), "slider true")
    g.done()
end)

T.test("controls: a number typed stores at each keystroke that reads as one, and Escape puts it back", function()
    local ns, parent = load()
    local b = bound(18)
    local s = ns.Controls.Slider(parent, { label = "Row height", min = 2, max = 30, step = 1, get = b.get, set = b.set })
    s.font = "general"
    s:Layout(0, 0, 180, 1)
    local f = s.field
    f:SetFocus()
    local function key(text)
        f:SetText(text)
        f:GetScript("OnTextChanged")(f, true)
    end
    key("2")
    T.eq(b.v, 2, "the first digit stores")
    key("25")
    T.eq(b.v, 25, "the second too, before Enter")
    key("")
    T.eq(b.v, 25, "text that is no number stores nothing")
    key("99")
    T.eq(b.v, 30, "held to the range")
    T.eq(f:GetText(), "99", "the text typed stays while typing")
    f:GetScript("OnEscapePressed")(f)
    T.eq(b.v, 18, "Escape puts the value it began on back")
    T.falsy(f:HasFocus(), "and lets go")
    T.eq(f:GetText(), "18")
end)

T.test("controls: a disabled control keeps its place and takes no input", function()
    local ns, parent = load()
    local b = bound(false)
    local off = true
    local c = ns.Controls.Check(parent, { label = "Rank", get = b.get, set = b.set, disabled = function() return off end })
    c.font = "general"
    c:Layout(10, 20, 180, 1)
    c.hit:GetScript("OnClick")(c.hit)
    T.eq(b.sets, 0, "no change while disabled")
    T.truthy(c.frame:IsShown(), "still shown in its slot")
    off = false
    c.hit:GetScript("OnClick")(c.hit)
    T.eq(b.v, true)
end)

T.test("controls: a dropdown lists its choices and sets the picked one", function()
    local ns, parent = load()
    local b = bound("suspended")
    local d = ns.Controls.Dropdown(parent, { label = "Panel separation", get = b.get, set = b.set,
        choices = function() return { { "suspended", "Suspended" }, { "upper", "Upper" }, { "lower", "Lower" } } end })
    d.font = "general"
    d:Layout(0, 0, 200, 1)
    T.eq(d.value:GetText(), "Suspended")
    d.hit:GetScript("OnClick")(d.hit)
    local list = _G.PinnoUIDropdownList
    T.truthy(list and list:IsShown(), "the list opens")
    list.buttons[3]:GetScript("OnClick")(list.buttons[3])
    T.eq(b.v, "lower")
    T.falsy(list:IsShown(), "and closes")
    T.eq(d.value:GetText(), "Lower")
end)

T.test("controls: a stepper steps within its range; an action runs", function()
    local ns, parent = load()
    local b = bound(348)
    local st = ns.Controls.Stepper(parent, { label = "Frame width", min = 100, max = 350, step = 1, get = b.get, set = b.set })
    st.font = "general"
    st:Layout(0, 0, 200, 1)
    st.plus:GetScript("OnClick")(st.plus)
    st.plus:GetScript("OnClick")(st.plus)
    st.plus:GetScript("OnClick")(st.plus)
    T.eq(b.v, 350, "stops at the limit")
    st.minus:GetScript("OnClick")(st.minus)
    T.eq(b.v, 349)
    local ran = 0
    local a = ns.Controls.Action(parent, { label = "Reset size", run = function() ran = ran + 1 end })
    a.font = "general"
    a:Layout(0, 0, 200, 1)
    a.hit:GetScript("OnClick")(a.hit)
    T.eq(ran, 1)
end)

T.test("controls: the grid is one column of rows, label left and control right, sections across", function()
    local ns, parent = load()
    local C, R = ns.Controls, ns.Controls.ROW
    local b = bound(1)
    local sec = C.Section(parent, { title = "Row architecture" })
    local s1 = C.Slider(parent, { label = "A", min = 0, max = 10, get = b.get, set = b.set })
    local s3 = C.Slider(parent, { label = "C", min = 0, max = 10, get = b.get, set = b.set })
    local h = C.Grid(parent, { { section = sec }, { controls = { s1, false, s3 } } }, 0, 0, 600, 1, "general")
    local _, _, _, x1, y1 = s1.frame:GetPoint(1)
    local _, _, _, x3, y3 = s3.frame:GetPoint(1)
    T.eq(x3, x1, "both start at the left edge")
    T.truthy(y3 < y1, "the second control takes the next row down")
    -- A card: its plate, the two rows at their least, its bottom pad and the gap under it.
    local K, left = ns.Style.SHELL.card, 1 + ns.Style.SHELL.card.pad
    T.eq(h, K.head + 2 * R.min + K.bottom + K.gap, "a card with two rows at the row's least height")
    T.eq(sec.h, h - K.gap, "the card is drawn round its rows")
    T.near(x1 / ns.Geometry.Px(parent, 1), left, 1e-6, "the rows sit inside the card")
    -- 059-J's 1fr to 1.22fr split of the row less the gap; the label column at its least or more.
    local rw = 600 - left - K.pad
    local split = C.RowSplit(rw, 1)
    T.eq(split, math.floor((rw - R.gap) / (1 + R.share)) + R.gap)
    T.eq(s1.split, split)
    T.eq(s1.track.x, split + ns.Style.KIT.trackInset, "the track starts in the control column")
    local U = ns.Style.KIT
    T.eq(s1.entryRect.x + s1.entryRect.w, rw - U.unitGap - U.unitRoom, "the entry ends before the unit's room")
    T.eq(s1.h, ns.Style.KIT.control, "a row's control is one line tall")
    local _, _, _, _, ly = s1.label:GetPoint(1)
    T.near(-ly / ns.Geometry.Px(s1.frame, 1), math.floor((31 - 16) / 2 + 0.5), 1e-6, "the label is centered on the control's line")
    -- The narrowest row keeps both columns at their least.
    T.eq(C.RowNeed(1), R.label + R.gap + R.control + left + K.pad)
    T.eq(C.RowSplit(C.RowNeed(1) - left - K.pad, 1), R.label + R.gap)
    local h2 = C.Grid(parent, { { section = sec }, { controls = { s1, false, s3 } } }, 0, 0, 600, 1.5, "general")
    T.truthy(h2 > h, "a bigger scale makes the grid taller")
    -- A rule under each row but a section's last.
    T.truthy(parent.pinnoRules[1]:IsShown(), "a rule under the first row")
    T.falsy(parent.pinnoRules[2]:IsShown(), "none under the section's last")
end)

T.test("controls: in a row, each control's field sits right of its label", function()
    local ns, parent = load()
    local C = ns.Controls
    local b = bound(1)
    local choices = function() return { { 1, "One" }, { 2, "Two" } } end
    local four = function() return { { 1, "A" }, { 2, "B" }, { 3, "C" }, { 4, "D" } } end
    local d = C.Dropdown(parent, { label = "D", get = b.get, set = b.set, choices = choices })
    local se = C.Seal(parent, { label = "S", get = b.get, set = b.set, choices = choices })
    local wide = C.Seal(parent, { label = "W", get = b.get, set = b.set, choices = four })
    local sw = C.Swatch(parent, { label = "Color", get = function() return { 1, 0, 0 } end, set = function() end })
    local st = C.Stepper(parent, { label = "N", min = 0, max = 5, get = b.get, set = b.set })
    local fi = C.Field(parent, { label = "Name", get = function() return "x" end, set = function() end })
    local ac = C.Action(parent, { label = "Reset", alignBelowLabel = true, run = function() end })
    local ch = C.Check(parent, { label = "On", get = function() return true end, set = function() end })
    C.Grid(parent, { { controls = { d, se, wide } }, { controls = { sw, st, fi } }, { controls = { ac, ch } } },
        0, 0, 600, 1, "general")
    local left, right = C.CardInset(1)
    local rw = 600 - left - right
    local split = C.RowSplit(rw, 1)
    T.eq(d.fieldRect.x, split, "the Hinge in the control column")
    T.eq(d.fieldRect.x + d.fieldRect.w, rw)
    T.eq(d.fieldRect.y, 0, "on the label's line")
    T.eq(se.row.x, split, "a Seal of two in the control column")
    T.eq(se.seals[1].seg, split)
    T.eq(wide.row.x, 0, "a Seal of four takes the whole row")
    T.truthy(wide.row.y > 0, "under its label")
    T.eq(sw.rect.x, split, "the swatch in the control column")
    T.eq(st.rect.x, split, "the stepper in the control column")
    T.eq(fi.rect.x, split, "the field in the control column")
    T.eq(ac.rect.x, split, "an action in the control column")
    T.eq(ac.rect.y, 0, "an action in a row needs no label line")
    T.eq(ch.box.x + ch.box.w + math.floor(ns.Style.KIT.gap / 2) + ch.stateW, rw, "the switch, then its word at the row's right end")
end)

T.test("controls: drawn in the shell's colors, not the junction neutral", function()
    local ns, parent = load()
    local b = bound(false)
    local c = ns.Controls.Check(parent, { label = "Rank", get = b.get, set = b.set })
    c.font = "general"
    c:Layout(0, 0, 180, 1)
    local rim = c.view.jk.rimT
    local r, g, bl = rim:GetVertexColor()
    local want = ns.Style.SHELL.muted
    T.truthy(math.abs(r - want[1]) < 0.01 and math.abs(g - want[2]) < 0.01 and math.abs(bl - want[3]) < 0.01,
        ("an off switch's rim is muted, got %.2f %.2f %.2f"):format(r, g, bl))
end)

T.test("controls: a swatch sets from its hex value and from the color picker", function()
    local ns, parent = load()
    local b = bound({ 1, 0, 0 })
    local picked
    ns.DUI.Widgets = ns.DUI.Widgets or {}
    ns.DUI.Widgets.OpenColorPicker = function(start, onChange) picked = start; onChange({ 0, 1, 0 }) end
    local sw = ns.Controls.Swatch(parent, { label = "Custom bar color", get = b.get, set = b.set })
    sw.font = "general"
    sw:Layout(0, 0, 200, 1)
    T.eq(sw.field:GetText(), "#FF0000")
    sw.field:SetFocus()
    sw.field:SetText("#0000f")
    sw.field:GetScript("OnTextChanged")(sw.field, true)
    T.eq(b.v[1], 1, "a part of a color stores nothing")
    sw.field:SetText("#0000ff")
    sw.field:GetScript("OnTextChanged")(sw.field, true)
    T.eq(b.v[3], 1, "hex sets it as it is typed")
    sw.field:SetText("nonsense")
    sw.field:GetScript("OnTextChanged")(sw.field, true)
    sw.field:ClearFocus()
    T.eq(b.v[3], 1, "a bad value changes nothing")
    sw.hit:GetScript("OnClick")(sw.hit)
    T.eq(picked[3], 1, "the picker starts at the current color")
    T.eq(b.v[2], 1, "the picked color is set")
    local r, g = sw.view.jk.swatch:GetVertexColor()
    T.truthy(g > 0.99 and r < 0.01, "the square shows it")
end)

T.test("controls: a long dropdown list scrolls, shows texture previews and closes on an outside click", function()
    local ns, parent = load()
    local choices = {}
    for i = 1, 30 do choices[i] = { "v" .. i, "Choice " .. i, i == 3 and ns.Media.WHITE or nil } end
    local b = bound("v1")
    local d = ns.Controls.Dropdown(parent, { label = "Bar texture", get = b.get, set = b.set,
        choices = function() return choices end })
    d.font = "general"
    d:Layout(0, 0, 200, 1)
    d.hit:GetScript("OnClick")(d.hit)
    local list = _G.PinnoUIDropdownList
    T.eq(list.rows, ns.Controls.LIST_ROWS, "at most twelve rows")
    T.truthy(list.view.jk.pv3, "a texture choice shows its texture")
    list:GetScript("OnMouseWheel")(list, -1)
    T.eq(list.offset, 1, "the wheel scrolls the list")
    T.eq(list.buttons[1].text:GetText(), "Choice 2")
    list.buttons[1]:GetScript("OnClick")(list.buttons[1])
    T.eq(b.v, "v2", "picks what is shown")
    d.hit:GetScript("OnClick")(d.hit)
    T.truthy(list:IsShown())
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    T.falsy(list:IsShown(), "a click elsewhere closes it")
end)

T.test("controls: a list of textures has no marks on its rows, and the next list has its own", function()
    local ns, parent = load()
    local b = bound("a")
    local function open(file)
        local d = ns.Controls.Dropdown(parent, { label = "D", get = b.get, set = b.set,
            choices = function() return { { "a", "One", file }, { "b", "Two", file } } end })
        d.font = "general"
        d:Layout(0, 0, 200, 1)
        d.hit:GetScript("OnClick")(d.hit)
        local list = _G.PinnoUIDropdownList
        local function drawn(key) local t = list.view.jk[key] return t ~= nil and t:IsShown() end
        local marks, x = 0, select(4, list.buttons[1].text:GetPoint(1))
        for _, key in ipairs({ "seal1T", "core1", "bar1", "seal2T" }) do if drawn(key) then marks = marks + 1 end end
        T.truthy(not file or drawn("pv1"), "its texture")
        ns.Controls.ClosePopup()
        return marks, x
    end
    local marks, x = open()
    T.eq(marks, 4, "a plain list has its marks")
    local none, left = open(ns.Media.WHITE)
    T.eq(none, 0, "a texture list has none")
    T.truthy(left < x, "its names stand at the row's start")
    T.eq(open(), 4, "and a plain list after it has them")
end)

T.test("controls: a hidden control takes no row; hover lights a Hinge's rule", function()
    local ns, parent = load()
    local C = ns.Controls
    local b = bound(1)
    local shown = false
    local a1 = C.Slider(parent, { label = "A", min = 0, max = 10, get = b.get, set = b.set })
    local a2 = C.Slider(parent, { label = "B", min = 0, max = 10, get = b.get, set = b.set, hidden = function() return not shown end })
    local a3 = C.Slider(parent, { label = "C", min = 0, max = 10, get = b.get, set = b.set })
    local rows = { { controls = { a1, a2, a3 } } }
    local h = C.Grid(parent, rows, 0, 0, 600, 1, "general")
    T.falsy(a2.frame:IsShown(), "hidden")
    T.eq(h, 2 * C.ROW.min + ns.Style.SHELL.card.bottom + ns.Style.SHELL.card.gap, "two rows, in a card with no plate")
    local _, _, _, _, y3 = a3.frame:GetPoint(1)
    T.falsy(C.RefreshAll(rows), "nothing shown or hidden")
    shown = true
    T.truthy(C.RefreshAll(rows), "a control shown asks for a layout")
    T.truthy(C.Grid(parent, rows, 0, 0, 600, 1, "general") > h, "three rows")
    T.truthy(a2.frame:IsShown())
    local _, _, _, _, y3b = a3.frame:GetPoint(1)
    T.truthy(y3b < y3, "the third moved down a row")
    local d = C.Dropdown(parent, { label = "D", get = b.get, set = b.set, choices = function() return { { 1, "One" } } end })
    d.font = "general"
    d:Layout(0, 0, 200, 1)
    d.hit:GetScript("OnEnter")(d.hit)
    local r, g, bl = d.view.jk.line:GetVertexColor()
    local acc = ns.Style.Accent()
    T.truthy(math.abs(r - acc[1]) < 0.01 and math.abs(g - acc[2]) < 0.01 and math.abs(bl - acc[3]) < 0.01,
        "the Hinge's rule lights in the class accent on hover")
end)

T.test("controls: a text field sets at each keystroke, Escape puts it back, and it shows the bound text otherwise", function()
    local ns, parent = load()
    local b = bound("Healing")
    local f = ns.Controls.Field(parent, { label = "Name", get = b.get, set = b.set })
    f.font = "general"
    T.truthy(f:Layout(0, 0, 180, 1) > 0)
    T.eq(f.field:GetText(), "Healing")
    f.field:SetFocus()
    f.field:SetText("Heals")
    f.field:GetScript("OnTextChanged")(f.field, true)
    T.eq(b.v, "Heals", "set as it is typed")
    f.field:GetScript("OnTextChanged")(f.field, true)
    T.eq(b.sets, 1, "no set when nothing changed")
    f.field:ClearFocus()
    T.eq(b.v, "Heals", "kept when let go")
    f.field:SetFocus()
    f.field:SetText("Heal")
    f.field:GetScript("OnTextChanged")(f.field, true)
    f.field:GetScript("OnEscapePressed")(f.field)
    T.eq(b.v, "Heals", "Escape puts back the text typing began on")
    T.eq(f.field:GetText(), "Heals")
end)

T.test("controls: a menu opens under its anchor, sets the pick, and a second click closes it", function()
    local ns, parent = load()
    local got
    local o = { w = 120, x = 4, y = 18, choices = function() return { { "a", "A" }, { "b", "B" } } end,
        set = function(v) got = v end }
    T.truthy(ns.Controls.Menu(parent, o))
    local list = _G.PinnoUIDropdownList
    T.truthy(list:IsShown())
    list.buttons[2]:GetScript("OnClick")(list.buttons[2])
    T.eq(got, "b")
    T.falsy(list:IsShown(), "closed by the pick")
    ns.Controls.Menu(parent, o)
    T.isnil(ns.Controls.Menu(parent, o), "the same anchor again closes it")
    T.falsy(list:IsShown())
end)

T.test("controls: a font choice shows its name in its own font, in the list and in the field", function()
    local ns, parent = load()
    local b = bound("b")
    local d = ns.Controls.Dropdown(parent, { label = "Font", get = b.get, set = b.set,
        choices = function() return { { "a", "A", nil, "general" }, { "b", "B", nil, "lsm:B" } } end })
    d.font = "general"
    d:Layout(0, 0, 180, 1)
    local faces = {}
    local font = ns.Render.Font
    ns.Render.Font = function(fs, key, px) faces[fs] = key; return font(fs, key, px) end
    d:Refresh()
    T.eq(faces[d.value], "lsm:B", "the field in the picked font")
    d.hit:GetScript("OnClick")(d.hit)
    local list = _G.PinnoUIDropdownList
    T.eq(faces[list.buttons[1].text], "general")
    T.eq(faces[list.buttons[2].text], "lsm:B", "each row in its own font")
    ns.Render.Font = font
    ns.Controls.ClosePopup()
end)

T.test("controls: a name over a texture is outlined, and a plain choice on the same row is not", function()
    local ns, parent = load()
    local white = ns.Media.WHITE
    local b = bound("flat")
    local choices = { { "flat", "Flat", white }, { "glass", "Glass", white } }
    local d = ns.Controls.Dropdown(parent, { label = "Bar texture", get = b.get, set = b.set,
        choices = function() return choices end })
    d.font = "general"
    d:Layout(0, 0, 200, 1)
    local function outline(fs) return (select(3, fs:GetFont())) end
    local function ink(fs)
        local r, g, bl = fs:GetTextColor()
        return ns.Style.ToHex({ r, g, bl })
    end
    local light = ns.Style.ToHex(ns.Style.SHELL.text)
    T.eq(outline(d.value), "OUTLINE", "the field")
    T.eq(ink(d.value), light, "in the light ink")
    d.hit:GetScript("OnClick")(d.hit)
    local list = _G.PinnoUIDropdownList
    T.eq(outline(list.buttons[1].text), "OUTLINE", "the picked row")
    T.eq(outline(list.buttons[2].text), "OUTLINE", "a plain row")
    ns.Controls.ClosePopup()

    b.v, choices = 1, { { 1, "One" }, { 2, "Two" } }
    d:Refresh()
    T.eq(outline(d.value), "", "the field without a texture")
    T.eq(ink(d.value), ns.Style.ToHex(ns.Style.SHELL.secondary), "its own ink again")
    d.hit:GetScript("OnClick")(d.hit)
    T.eq(outline(list.buttons[1].text), "", "a row reused for a plain choice")
    T.eq(outline(list.buttons[2].text), "")
    ns.Controls.ClosePopup()
end)

T.test("controls: a disabled field's name stays strong over its texture", function()
    local ns, parent = load()
    local file = ns.Media.WHITE
    local d = ns.Controls.Dropdown(parent, { label = "Bar texture", get = function() return 1 end, set = function() end,
        disabled = function() return true end, choices = function() return { { 1, "Flat", file } } end })
    d.font = "general"
    d:Layout(0, 0, 200, 1)
    local full, behind = ns.Style.SHELL, ns.Style.SHELL.card.fill[2][2]
    T.near((d.value:GetTextColor()), ns.Style.Mix(behind, full.text, 0.7)[1], 1e-6)
    file = nil
    d:Refresh()
    T.near((d.value:GetTextColor()), ns.Style.Mix(behind, full.secondary, 0.4)[1], 1e-6, "a plain name fades with its field")
end)

T.test("controls: a control that is off is gray in every text from its layout on, and when its answer changes", function()
    local ns, parent = load()
    local off = true
    local function shared(o)
        o.disabled = function() return off end
        o.set = function() end
        return o
    end
    local K, color = ns.Controls, function() return { 0, 0, 0 } end
    local made = {
        K.Swatch(parent, shared({ label = "Custom border color", get = color })),
        K.Slider(parent, shared({ label = "Border thickness (px)", min = 0, max = 10, get = function() return 4 end })),
        K.Dropdown(parent, shared({ label = "Border color", get = function() return 1 end, choices = function() return { { 1, "Black ink" } } end })),
    }
    local S = ns.Style.SHELL
    local function texts(share, say)
        for _, c in ipairs(made) do
            local want = { [c.label] = S.text }
            if c.field then want[c.field] = c.kind == "slider" and ns.Style.FUSE.text or S.text end
            if c.unit then want[c.unit] = S.muted end
            if c.value then want[c.value] = S.secondary end
            for fs, ink in pairs(want) do
                local r, _, _, a = fs:GetTextColor()
                T.near(r, ns.Style.Mix(S.card.fill[2][2], ink, share)[1], 1e-6, c.kind .. say)
                T.eq(a or 1, 1, c.kind .. ": opaque")
            end
        end
    end
    for _, c in ipairs(made) do
        c.font = "general"
        c:Layout(0, 0, 300, 1)
    end
    texts(0.4, ": laid out while off")
    for _, c in ipairs(made) do ns.Render.Font(c.label, "general", 14) end
    texts(0.4, ": its font set again")
    off = false
    for _, c in ipairs(made) do c:Refresh() end
    texts(1, ": on")
end)

-- == 009-P Junction Response ==

-- The colors of a button's plate and how many sides of its accent line show.
local function plateOf(c)
    local n = 0
    for _, t in ipairs(c.ring.quads) do if t:IsShown() then n = n + 1 end end
    return { c.cell.fill:GetVertexColor() }, n
end

T.test("controls: a row's button leans like any other: dark at rest, a line in the accent under the pointer, gold as the main action", function()
    local ns, parent = load()
    local S, off = ns.Style, false
    local C = S.COMIC
    local a = ns.Controls.Action(parent, { label = "Move up", run = function() end, disabled = function() return off end })
    a.font = "general"
    a:Layout(0, 0, 200, 1)
    local fill, lines = plateOf(a)
    T.rgb(fill, C.button.fill, "dark at rest")
    T.eq(lines, 0, "no line at rest")
    a.hit:GetScript("OnEnter")(a.hit)
    fill, lines = plateOf(a)
    T.rgb(fill, C.button.lit, "lighter under the pointer")
    T.eq(lines, 4, "with a line on each side")
    a.hit:GetScript("OnLeave")(a.hit)
    T.eq(select(2, plateOf(a)), 0, "and away with it")
    off = true
    a:Refresh()
    a.hit:GetScript("OnEnter")(a.hit)
    T.eq(select(2, plateOf(a)), 0, "off: it does not light")
    T.truthy(a.view.layer:GetAlpha() < 1, "and is drawn weaker")

    local go = ns.Controls.Action(parent, { label = "Add window", primary = true, run = function() end })
    go.font = "general"
    go:Layout(0, 0, 200, 1)
    T.rgb((plateOf(go)), C.gold, "the main action is gold")
    T.rgb({ go.text:GetTextColor() }, C.ink, "with black letters")
end)

-- Where each corner of a button's plate stands, in px from the plate's top left.
local function cornersOf(c)
    local out, unit = {}, c.unit
    local W, H = c.rect.w, c.rect.h
    local function add(name, t)
        local at = {}
        for n = 1, t:GetNumPoints() do
            local point, _, to, x, y = t:GetPoint(n)
            at[point] = { (to:find("RIGHT") and W or 0) + x / unit, (to:find("BOTTOM") and H or 0) - y / unit }
        end
        local a, b = at.TOPLEFT, at.BOTTOMRIGHT
        for i, corner in ipairs({ { a[1], a[2] }, { a[1], b[2] }, { b[1], a[2] }, { b[1], b[2] } }) do
            local o = t.__vertexOffsets[i]
            out[#out + 1] = ("%s %d: %.2f %.2f"):format(name, i, corner[1] + o[1] / unit, corner[2] - o[2] / unit)
        end
    end
    add("fill", c.cell.fill)
    for i, t in ipairs(c.cell.ink.quads) do add("ink " .. i, t) end
    for i, t in ipairs(c.ring.quads) do add("ring " .. i, t) end
    return table.concat(out, "\n")
end

T.test("controls: a lit button that gets wider or moves stands as one drawn there, with no new paint; a narrow one is drawn again", function()
    local ns, parent = load()
    local R = ns.Render
    local function button(w, x)
        local c = ns.Controls.Action(parent, { label = "Move up", run = function() end })
        c.font = "general"
        c:Layout(x or 0, 0, w, 1)
        c.hit:GetScript("OnEnter")(c.hit)
        c.unit = ns.Geometry.Px(c.frame, 1)
        return c
    end
    local c = button(200)
    local paint, paints = R.CellPaint, 0
    R.CellPaint = function(...) paints = paints + 1; return paint(...) end
    for _, w in ipairs({ 201, 330, 260 }) do
        c:Layout(5, 0, w, 1)
        T.eq(paints, 0, w .. " px wide: no paint")
        T.eq(cornersOf(c), cornersOf(button(w, 5)), w .. " px wide")
        paints = 0
    end
    c:Layout(5, 0, 30, 1)
    T.eq(paints, 1, "too narrow for its corners to keep their sides")
    T.eq(cornersOf(c), cornersOf(button(30, 5)), "30 px wide")
    R.CellPaint = paint
end)

-- == The shared close control (panel contract 4.1a) ==

-- A close control on a host at the screen and UI scale given, laid in a headerH px band with
-- its ink right px from the host's right.
local function closeAt(physH, uiScale, headerH, right, motionOn)
    local DUI, ns = stub.LoadPlugin({ module = true })
    stub.SetScreen(physH * 16 / 9, physH, uiScale)
    DUI.Pixel.Refresh()
    local host = CreateFrame("Frame", nil, UIParent)
    local c = ns.Controls.Close(host, { run = function() end, motionOn = motionOn or function() return false end })
    c:Layout(host, headerH, right or 8, 1)
    return ns, c
end

-- The drawn runs as a coverage grid [y][x], read from the view's textures.
local function inkGrid(c)
    local grid = {}
    for key in pairs(c.view.jk) do T.truthy(key:match("^x%d+$"), "only ink is drawn, no wash: " .. key) end
    for i, r in ipairs(c.ink) do
        local t = c.view.jk["x" .. i]
        T.truthy(t and t:IsShown(), "run " .. i .. " drawn")
        T.near(t:GetAlpha(), r.a, 1e-9, "run " .. i .. " at its coverage")
        for x = r.x, r.x + r.w - 1 do
            grid[r.y] = grid[r.y] or {}
            T.isnil(grid[r.y][x], "runs never overlap")
            grid[r.y][x] = r.a
        end
    end
    return grid
end

T.test("close: the ink is 10 physical px at the reference, 8 at 0.5333, with a 24 px area", function()
    local ns, c = closeAt(1440, 0.64, 24)
    T.eq(c.rect.glyph, 10, "10 px ink at 1440 and 0.64")
    T.eq(ns.Controls.CLOSE.glyph, 10, "the reference glyph the headers count")
    T.eq(c.rect.w, 24, "24 px interaction area")
    T.eq(c.rect.h, 24)
    local minX, maxX, minY, maxY = math.huge, -1, math.huge, -1
    for y, row in pairs(inkGrid(c)) do
        for x in pairs(row) do
            minX, maxX, minY, maxY = math.min(minX, x), math.max(maxX, x), math.min(minY, y), math.max(maxY, y)
        end
    end
    T.eq(maxX - minX + 1, 10, "visible extent 10 px wide")
    T.eq(maxY - minY + 1, 10, "and 10 px tall")

    local _, small = closeAt(1440, 0.5333, 24)
    T.eq(small.rect.glyph, 8, "8 px at 0.5333: the ink follows the UI scale")
    T.eq(small.rect.w, 20, "20 px area")
    local _, big = closeAt(2160, 0.64, 24)
    T.eq(big.rect.glyph, 15, "15 px on a 2160 screen at 0.64")
    T.eq(big.rect.w, 36, "the area is the full 20 units wide")
    T.eq(big.rect.h, 24, "and never taller than the header")
end)

T.test("close: a 1.5 px stroke draws as a full core with 56% neighbors, never rounded", function()
    local _, c = closeAt(1440, 0.64, 24)
    local grid = inkGrid(c)
    local side = 1 - (2 - 1.5 / math.sqrt(2)) ^ 2 / 2
    T.near(side, 0.5589, 1e-4, "the neighbor's covered share")
    T.eq(grid[0][0], 1, "corner pixel is core")
    T.near(grid[0][1], side, 1e-9, "its neighbor partial")
    T.isnil(grid[0][2], "nothing beyond")
    T.near(grid[2][1], side, 1e-9)
    T.eq(grid[2][2], 1)
    T.near(grid[2][3], side, 1e-9)
    T.eq(grid[2][7], 1, "the other stroke's core")

    -- A row with two separate strokes holds two 1.5 px strokes' horizontal ink, 1.5 x sqrt 2 each.
    local sum = 0
    for _, a in pairs(grid[2]) do sum = sum + a end
    T.near(sum, 2 * 1.5 * math.sqrt(2), 0.01, "ink per row is a 1.5 px stroke's")
    for y = 0, 9 do
        for x = 0, 9 do
            T.eq(grid[y] and grid[y][x], grid[y] and grid[y][9 - x], "mirrored at " .. x .. "," .. y)
        end
    end
end)

T.test("close: the cell sits at the padding and the ink centers in it, 7 px inside the padding", function()
    for _, h in ipairs({ 24, 25, 60, 18, 15 }) do
        local _, c = closeAt(1440, 0.64, h, 6)
        local r = c.rect
        local top = r.top + r.inkY
        local bottom = h - top - r.glyph
        T.truthy(math.abs(top - bottom) <= 1, h .. " px header: ink centered (" .. top .. " over, " .. bottom .. " under)")
        T.eq(r.right, 6, h .. " px header: the cell's right edge at the padding")
        T.eq(r.w, 24, h .. " px header: the cell keeps its full width")
        T.eq(r.inkX, 7, h .. " px header: the ink centered across the cell")
        T.eq(c:InkRight(), 13, h .. " px header: the ink's right edge 6 + 7 px from the window's")
        T.eq(r.h, math.min(24, h), h .. " px header: the cell no taller than the band")
        T.eq(r.top, math.floor((h - r.h) / 2 + 0.5), h .. " px header: cell centered down")
    end
    local _, wide = closeAt(1440, 0.64, 50, 16)
    T.eq(wide:InkRight(), 23, "the Settings window's 16 px padding: 16 + 7")
    local _, flush = closeAt(1440, 0.64, 24, 0)
    T.eq(flush.rect.right, 0, "never past the host's right edge")
end)

T.test("close: #BBBBBB at rest, the accent on hover, at once with motion off", function()
    local ns, c = closeAt(1440, 0.64, 24)
    T.rgb(c.color, { 0xBB / 255, 0xBB / 255, 0xBB / 255 }, "#BBBBBB at rest")
    local r, g, b = c.view.jk.x1:GetVertexColor()
    T.rgb({ r, g, b }, ns.Style.CLOSE.rest, "drawn in it")
    c.frame:GetScript("OnEnter")(c.frame)
    T.rgb(c.color, ns.Style.Accent(), "the accent on hover")
    r, g, b = c.view.jk.x1:GetVertexColor()
    T.rgb({ r, g, b }, ns.Style.Accent(), "every run in it")
    T.isnil(c.driver:GetScript("OnUpdate"), "no driver with motion off")
    c.frame:GetScript("OnLeave")(c.frame)
    T.rgb(c.color, ns.Style.CLOSE.rest, "back at rest")
end)

T.test("close: with motion on the color moves over 180 ms from the color drawn", function()
    local ns, c = closeAt(1440, 0.64, 24, 8, function() return true end)
    c.frame:GetScript("OnEnter")(c.frame)
    local tick = c.driver:GetScript("OnUpdate")
    T.truthy(tick, "moving")
    T.rgb(c.color, ns.Style.CLOSE.rest, "starts from rest")
    tick(c.driver, 0.09)
    local mid = c.color
    T.truthy((mid[3] - ns.Style.CLOSE.rest[3]) * (mid[3] - ns.Style.Accent()[3]) < 0, "halfway between")
    c.frame:GetScript("OnLeave")(c.frame)
    T.rgb(c.color, mid, "an interruption continues from the drawn color")
    c.driver:GetScript("OnUpdate")(c.driver, 0.2)
    T.rgb(c.color, ns.Style.CLOSE.rest, "settles exactly")
    T.isnil(c.driver:GetScript("OnUpdate"), "idle at rest")
end)

-- == Precision Line utility icons (ledger 1.9ak) ==

-- An icon at the screen and UI scale given, laid out at local scale 1.
local function iconAt(physH, uiScale, o)
    local DUI, ns = stub.LoadPlugin({ module = true })
    stub.SetScreen(physH * 16 / 9, physH, uiScale)
    DUI.Pixel.Refresh()
    local host = CreateFrame("Frame", nil, UIParent)
    o = o or {}
    o.glyph = o.glyph or "chat"
    o.motionOn = o.motionOn or function() return false end
    local c = ns.Controls.Icon(host, o)
    c:Layout(1)
    return ns, c
end

-- The drawn ink as a coverage grid [y][x] from the frame's top left, with its extent and sum.
local function iconGrid(c)
    local grid, box, sum = {}, { l = math.huge, t = math.huge, r = -math.huge, b = -math.huge }, 0
    for key in pairs(c.view.jk) do T.truthy(key:match("^x%d+$"), "only ink is drawn, no wash: " .. key) end
    for i, r in ipairs(c.ink) do
        local t = c.view.jk["x" .. i]
        T.truthy(t and t:IsShown(), "run " .. i .. " drawn")
        T.near(t:GetAlpha(), r.a, 1e-9, "run " .. i .. " at its coverage")
        for x = r.x, r.x + r.w - 1 do
            grid[r.y] = grid[r.y] or {}
            T.isnil(grid[r.y][x], "runs never overlap")
            grid[r.y][x] = r.a
            sum = sum + r.a
            box.l, box.r = math.min(box.l, x), math.max(box.r, x)
            box.t, box.b = math.min(box.t, r.y), math.max(box.b, r.y)
        end
    end
    return grid, box, sum
end

-- The approved specimen at 1:1, measured per glyph from its 16 px frame's top left: ink extent
-- (l, r, t, b) and the summed coverage in px (docs/evidence/precision-line/).
local SPECIMEN = {
    chat = { 0, 15, 0, 17, 83.23 }, lines = { 0, 15, 1, 14, 63.69 }, copy = { 0, 15, 0, 16, 96.61 },
    unlock = { 2, 14, -2, 16, 83.49 }, sliders = { 0, 15, -1, 16, 87.71 },
}

T.test("icon: each glyph's ink matches the specimen at the reference, 16 px wide in a 24 px area", function()
    for name, want in pairs(SPECIMEN) do
        local ns, c = iconAt(1440, 0.64, { glyph = name })
        T.eq(c.rect.glyph, 16, name .. ": a 16 px frame at 1440 and 0.64")
        T.eq(ns.Controls.ICON.glyph, 16)
        T.eq(c.rect.w, 24, name .. ": 24 px interaction area")
        T.eq(c.rect.h, 24)
        T.eq(c.rect.inkX, 4, name .. ": the frame centered in the area")
        local _, box, sum = iconGrid(c)
        T.eq(box.l, want[1], name .. ": ink's left")
        T.eq(box.r, want[2], name .. ": ink's right")
        T.eq(box.t, want[3], name .. ": ink's top")
        T.eq(box.b, want[4], name .. ": ink's bottom")
        -- Within 1.5 px: the specimen's browser drew the shackle's curve a little lighter.
        T.near(sum, want[5], 1.5, name .. ": as much ink as the specimen")
        T.truthy(box.t + c.rect.inkY >= 0 and box.b + c.rect.inkY < 24, name .. ": ink inside the area")
    end
    local _, lock = iconAt(1440, 0.64, { glyph = "lock" })
    local _, box = iconGrid(lock)
    T.eq(box.r - box.l + 1, 13, "the locked padlock is as wide as the open one's body")
    T.eq(box.b - box.t + 1, 19, "and as tall")

    local _, small = iconAt(1440, 0.5333, { glyph = "lines" })
    T.eq(small.rect.glyph, 13, "13 px at 0.5333: the glyph follows the UI scale")
    T.eq(small.rect.w, 20, "20 px area")
    local _, big = iconAt(2160, 0.64, { glyph = "lines" })
    T.eq(big.rect.glyph, 24, "24 px on a 2160 screen at 0.64")
    T.eq(big.rect.w, 36)
end)

T.test("icon: a 1.5 px stroke draws as two 75% pixels with square 56% ends at every scale", function()
    local _, c = iconAt(1440, 0.64, { glyph = "lines" })
    local grid = iconGrid(c)
    for _, y in ipairs({ 1, 2, 13, 14 }) do
        T.eq(grid[y][0], 0.5625, "row " .. y .. ": square end, 0.75 by 0.75")
        for x = 1, 14 do T.eq(grid[y][x], 0.75, "row " .. y .. ", " .. x .. ": half of 1.5 px") end
        T.eq(grid[y][15], 0.5625)
        T.isnil(grid[y][16], "nothing past the end")
    end
    T.eq(grid[7][11], 0.5625, "the short line ends at 11.75")
    T.isnil(grid[3], "lines 6 px apart")

    local _, chat = iconAt(1440, 0.64, { glyph = "chat" })
    local g = iconGrid(chat)
    T.eq(g[0][0], 0.5625, "a square corner")
    T.eq(g[1][1], 0.9375, "the corner's inner pixel")
    T.eq(g[14][4], 1, "the tail's diagonal runs through pixel centers")
    T.eq(g[17][2] > 0 and g[17][2] < 0.5, true, "its miter tip")

    -- The tail's joins are miters, as the specimen's: its pixels within 0.05 of the specimen's.
    local TAIL = {
        [11] = { 0.75, 0.94, 0.75, 0.57, 0.00, 0.00, 0.52, 0.75, 0.75 },
        [12] = { 0.57, 0.75, 0.94, 0.75, 0.00, 0.56, 1.00, 0.79, 0.75 },
        [13] = { 0.00, 0.00, 0.75, 0.75, 0.56, 1.00, 0.55, 0.00, 0.00 },
        [14] = { 0.00, 0.00, 0.75, 0.98, 1.00, 0.52, 0.00, 0.00, 0.00 },
        [15] = { 0.00, 0.00, 0.75, 1.00, 0.52, 0.00, 0.00, 0.00, 0.00 },
        [16] = { 0.00, 0.00, 0.75, 0.55, 0.00, 0.00, 0.00, 0.00, 0.00 },
        [17] = { 0.00, 0.00, 0.30, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00 },
    }
    for y, row in pairs(TAIL) do
        for i, want in ipairs(row) do
            T.near((g[y] or {})[i - 1] or 0, want, 0.05, "tail pixel " .. (i - 1) .. ", " .. y)
        end
    end

    -- The locked shackle's apex centerline sits on a whole px, as every other stroke's does:
    -- two 75% pixels at the top, no full row with faint fringes.
    local _, lock = iconAt(1440, 0.64, { glyph = "lock" })
    local lg = iconGrid(lock)
    T.near(lg[-2][8], 0.75, 0.02, "the apex's upper pixel")
    T.near(lg[-1][8], 0.75, 0.02, "the apex's lower pixel")
    for x = 3, 14 do T.near((lg[-2][x] or 0), (lg[-2][16 - x] or 0), 1e-9, "the arch symmetric about the body") end

    -- At 0.5333 the strokes stay 1.5 px: each line still holds 1.5 px of ink across its width.
    local _, s = iconAt(1440, 0.5333, { glyph = "lines" })
    local sg = iconGrid(s)
    local column = 0
    for y = -4, 16 do column = column + ((sg[y] or {})[5] or 0) end
    T.near(column, 3 * 1.5, 1e-9, "three 1.5 px strokes down one column")
end)

T.test("icon: cream at rest, the accent on hover, at once with motion off; a tooltip", function()
    local ns, c = iconAt(1440, 0.64, { glyph = "copy", tip = { "Copy chat", "Opens the chat's text." } })
    T.rgb(c.color, { 0xE5 / 255, 0xD6 / 255, 0xB9 / 255 }, "#E5D6B9 at rest")
    local r, g, b = c.view.jk.x1:GetVertexColor()
    T.rgb({ r, g, b }, ns.Style.ICON.rest, "drawn in it")
    local was = rawget(_G, "GameTooltip")
    local tip = { lines = {} }
    function tip:SetOwner(owner) self.owner, self.lines = owner, {} end
    function tip:GetOwner() return self.owner end
    function tip:SetText(t) self.lines[#self.lines + 1] = t end
    function tip:AddLine(t) self.lines[#self.lines + 1] = t end
    function tip:Show() self.shown = true end
    function tip:Hide() self.shown, self.owner = false, nil end
    rawset(_G, "GameTooltip", tip)
    c.frame:GetScript("OnEnter")(c.frame)
    T.rgb(c.color, ns.Style.Accent(), "the accent on hover")
    r, g, b = c.view.jk.x1:GetVertexColor()
    T.rgb({ r, g, b }, ns.Style.Accent(), "every run in it")
    T.eq(table.concat(tip.lines, "|"), "Copy chat|Opens the chat's text.", "its tooltip")
    T.isnil(c.driver:GetScript("OnUpdate"), "no driver with motion off")
    c.frame:GetScript("OnLeave")(c.frame)
    T.rgb(c.color, ns.Style.ICON.rest, "back at rest")
    T.falsy(tip.shown, "the tooltip goes with the pointer")
    rawset(_G, "GameTooltip", was)

    local _, m = iconAt(1440, 0.64, { glyph = "copy", motionOn = function() return true end })
    m.frame:GetScript("OnEnter")(m.frame)
    local tick = m.driver:GetScript("OnUpdate")
    T.truthy(tick, "moving with motion on")
    tick(m.driver, 0.09)
    T.truthy((m.color[3] - ns.Style.ICON.rest[3]) * (m.color[3] - ns.Style.Accent()[3]) < 0, "halfway at 90 ms")
    tick(m.driver, 0.1)
    T.rgb(m.color, ns.Style.Accent(), "the accent at 180 ms")
    T.isnil(m.driver:GetScript("OnUpdate"), "idle once there")
end)

-- == A consumed control's reason (settings contract 5.9, 5.10, 7.8) ==

-- A game tooltip that records what it is given.
local function recordingTip()
    local tip = { lines = {} }
    function tip:SetOwner(owner) self.owner, self.lines, self.shown = owner, {}, false end
    function tip:GetOwner() return self.owner end
    function tip:SetText(t) self.lines[#self.lines + 1] = t end
    function tip:AddLine(t) self.lines[#self.lines + 1] = t end
    function tip:Show() self.shown = true end
    function tip:Hide() self.shown, self.owner = false, nil end
    return tip
end

-- PinnoUI on Daylight UI's info panel, standing in for its experience bar: Daylight UI's xp
-- rows are disabled while it does. on(false) gives the bar back, and the rows take input.
local function consumedWorld()
    _G.UnitXP, _G.UnitXPMax = function() return 600 end, function() return 1000 end
    _G.UnitLevel, _G.GetMaxPlayerLevel = function() return 52 end, function() return 60 end
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true })
    DUI:Set("InfoPanel", "xp.showText", true)
    local parent = CreateFrame("Frame", nil, UIParent)
    parent:SetSize(600, 400)
    local w = { DUI = DUI, ns = ns, parent = parent }
    function w.on(stoodIn)
        ns.mod.db.xp.enabled = stoodIn
        ns.XPBar.Apply()
    end
    return w
end

-- The four kinds Workspace.Consumed builds, each on a Daylight UI xp row.
local KINDS = { { "check", "xp.banked" }, { "dropdown", "xp.color" }, { "swatch", "xp.restedColor" }, { "slider", "xp.textSize" } }

local function consumed(w, path, reason)
    local frames, create = 0, CreateFrame
    _G.CreateFrame = function(...) frames = frames + 1 return create(...) end
    local c = w.ns.Workspace.Consumed("InfoPanel", path, { reason = reason })(w.parent)
    _G.CreateFrame = create
    c.font = "general"
    c:Layout(0, 0, 200, 1)
    return c, frames
end

local function enter(c) c.hit:GetScript("OnEnter")(c.hit) end
local function leave(c) c.hit:GetScript("OnLeave")(c.hit) end

T.test("consumed reason: shown in the game tooltip only while the control is disabled and the reason has text", function()
    local w = consumedWorld()
    local was, tip = rawget(_G, "GameTooltip"), recordingTip()
    rawset(_G, "GameTooltip", tip)
    local text = "Shown while the bar is drawn here."
    local say = true
    local function reason() return say and text or nil end
    for _, kind in ipairs(KINDS) do
        local c = consumed(w, kind[2], reason)
        T.eq(c.kind, kind[1], kind[2] .. " builds a " .. kind[1])
        T.truthy(w.ns.XPBar.StoodIn(), "standing in")
        say = true
        tip:Hide()
        enter(c)
        T.truthy(tip.shown and tip.owner == c.hit, kind[1] .. ": disabled, the reason shows")
        T.eq(table.concat(tip.lines, "|"), text, kind[1] .. ": the reason's own text")
        leave(c)
        T.falsy(tip.shown, kind[1] .. ": hidden on leave")
        say = false
        enter(c)
        T.falsy(tip.shown, kind[1] .. ": a nil reason shows nothing")
        leave(c)
        say = true
        w.on(false)
        c:Refresh()
        enter(c)
        T.falsy(tip.shown, kind[1] .. ": live, nothing shows")
        leave(c)
        w.on(true)
    end
    rawset(_G, "GameTooltip", was)
end)

T.test("consumed reason: a disabled control still takes no input, writes nothing and keeps its look", function()
    local w = consumedWorld()
    local was, tip = rawget(_G, "GameTooltip"), recordingTip()
    rawset(_G, "GameTooltip", tip)
    local API = w.DUI.API
    local function reason() return "Not now." end
    for _, kind in ipairs(KINDS) do
        local path = kind[2]
        local plain = consumed(w, path)
        local c = consumed(w, path, reason)
        local before = API.GetSetting("InfoPanel", path)
        T.truthy(c.hit:IsMouseEnabled(), kind[1] .. ": the hit area still takes the pointer")
        enter(c)
        enter(plain)
        local list, plainList = {}, {}
        for k, t in pairs(c.view.jk) do list[k] = t:IsShown() and t:GetAlpha() or false end
        for k, t in pairs(plain.view.jk) do plainList[k] = t:IsShown() and t:GetAlpha() or false end
        for k, a in pairs(plainList) do T.eq(list[k], a, kind[1] .. ": " .. k .. " drawn as with no reason") end
        T.eq(c.label:GetTextColor(), plain.label:GetTextColor(), kind[1] .. ": the disabled label's color")
        if kind[1] == "slider" then
            c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
            T.isnil(c.drag, "a disabled slider takes no drag")
            T.isnil(c.hit:GetScript("OnUpdate"), "and runs no drag frame")
            c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
        else
            local opened = 0
            local open = w.ns.Daylight.OpenColorPicker
            w.ns.Daylight.OpenColorPicker = function() opened = opened + 1 end
            c.hit:GetScript("OnClick")(c.hit)
            w.ns.Daylight.OpenColorPicker = open
            T.eq(opened, 0, kind[1] .. ": no picker")
        end
        leave(c)
        leave(plain)
        local after = API.GetSetting("InfoPanel", path)
        T.eq(type(after) == "table" and table.concat(after, ",") or tostring(after),
            type(before) == "table" and table.concat(before, ",") or tostring(before), kind[1] .. ": nothing written")
    end
    rawset(_G, "GameTooltip", was)
end)

T.test("consumed reason: no control gains a frame, and one with no reason shows no tooltip", function()
    local w = consumedWorld()
    local was, tip = rawget(_G, "GameTooltip"), recordingTip()
    rawset(_G, "GameTooltip", tip)
    for _, kind in ipairs(KINDS) do
        local plain, n0 = consumed(w, kind[2])
        local _, n1 = consumed(w, kind[2], function() return "Not now." end)
        T.eq(n1, n0, kind[1] .. ": the same frames with a reason")
        enter(plain)
        T.falsy(tip.shown, kind[1] .. ": no reason, no tooltip")
        leave(plain)
        T.falsy(tip.shown)
    end
    rawset(_G, "GameTooltip", was)
end)

T.test("icon: the lock swaps between locked and unlocked on its state, keeping its color", function()
    local locked, ran = false, 0
    local ns, c = iconAt(1440, 0.64, {
        glyph = function() return locked and "lock" or "unlock" end,
        run = function() ran = ran + 1; locked = not locked end,
    })
    T.eq(c.name, "unlock", "unlocked to start")
    local open = #c.ink
    c.frame:GetScript("OnEnter")(c.frame)
    c.frame:GetScript("OnClick")(c.frame)
    T.eq(ran, 1, "the click runs the action")
    T.eq(c.name, "lock", "the glyph follows the new state at once")
    T.eq(c.ink, ns.Construct.IconInk("lock", 16, 1.5), "the locked ink")
    T.truthy(#c.ink ~= open, "not the open one's")
    T.rgb(c.color, ns.Style.Accent(), "still lit under the pointer")
    local grid = iconGrid(c)
    T.truthy(grid[5][12] and grid[5][12] > 0.7, "both legs reach the body")
    T.isnil(grid[3][14], "no open shackle left behind")
    locked = false
    c:Refresh()
    T.eq(c.name, "unlock", "and back when the state changes elsewhere")
    grid = iconGrid(c)
    T.isnil(grid[5][12], "the right leg lifted")

    local _, off = iconAt(1440, 0.64, { glyph = "lines", run = function() ran = ran + 10 end,
        disabled = function() return true end })
    off.frame:GetScript("OnEnter")(off.frame)
    off.frame:GetScript("OnClick")(off.frame)
    T.eq(ran, 1, "a disabled icon does nothing")
    T.rgb(off.color, ns.Style.ICON.rest, "and does not light")
end)

-- == A tooltip left by another window ==

-- Daylight UI's options rows can leave their tooltip up when a window covers them
-- (docs/tasks/stuck-options-tooltip.md). Entering a PinnoUI control hides a tooltip owned
-- outside the control's window and keeps one owned inside it.
T.test("controls: entering a control hides a tooltip owned by another window, not by its own", function()
    local ns, parent = load()
    local b = bound(false)
    local c = ns.Controls.Check(parent, { label = "Rank", get = b.get, set = b.set })
    c:Layout(0, 0, 180, 1)
    local other = CreateFrame("Button", nil, CreateFrame("Frame", nil, UIParent))
    local was = rawget(_G, "GameTooltip")
    local tip = recordingTip()
    rawset(_G, "GameTooltip", tip)
    tip:SetOwner(other)
    tip:Show()
    enter(c)
    T.falsy(tip.shown, "a tooltip owned by another window goes")
    local mine = CreateFrame("Button", nil, parent)
    tip:SetOwner(mine)
    tip:Show()
    enter(c)
    T.truthy(tip.shown, "a tooltip owned inside the window stays")
    rawset(_G, "GameTooltip", was)
end)

-- == 059-J's shell pieces (docs/tasks/p3-settings-shell.yaml) ==

T.test("controls: a number's unit is drawn after it and leaves the label; other brackets stay", function()
    local ns, parent = load()
    local C = ns.Controls
    for _, e in ipairs({ { "Width (px)", "Width", "px" }, { "Fill opacity (%)", "Fill opacity", "%" }, { "Vibrancy %", "Vibrancy", "%" },
        { "Expiring from (s)", "Expiring from", "s" }, { "Hit flash fade (ms)", "Hit flash fade", "ms" },
        { "Lane (main hand)", "Lane (main hand)", nil }, { "Scale", "Scale", nil } }) do
        local text, unit = C.SplitUnit(e[1])
        T.eq(text, e[2], e[1])
        T.eq(unit, e[3], e[1] .. ": its unit")
    end
    local b = bound(5)
    local s = C.Slider(parent, { label = "Width (px)", min = 0, max = 10, get = b.get, set = b.set })
    local share = C.Slider(parent, { label = "Fill opacity", unit = "%", min = 0, max = 100, get = b.get, set = b.set })
    C.Grid(parent, { { controls = { s, share } } }, 0, 0, 600, 1, "general")
    T.eq(s.label:GetText(), "Width")
    T.eq(s.unit:GetText(), "px")
    T.eq(share.unit:GetText(), "%")
    local _, rel, relPoint = s.unit:GetPoint(1)
    T.truthy(rel == s.field and relPoint == "RIGHT", "it hangs from the number's right")
end)

T.test("controls: a card is drawn at a layout and stretched, not drawn, by a grip step", function()
    local ns, parent = load()
    local C = ns.Controls
    local b = bound(5)
    local sec = C.Section(parent, { title = "Geometry" })
    local rows = { { section = sec }, { controls = { C.Slider(parent, { label = "A", min = 0, max = 10, get = b.get, set = b.set }) } } }
    C.Grid(parent, rows, 0, 0, 600, 1, "general")
    local draws, real = 0, ns.Render.Execute
    ns.Render.Execute = function(v, ...)
        if v == sec.view then draws = draws + 1 end
        return real(v, ...)
    end
    for w = 601, 610 do C.Grid(parent, rows, 0, 0, w, 1, "general", true) end
    T.eq(draws, 0, "no card drawn while the grip is held")
    C.Grid(parent, rows, 0, 0, 610, 1, "general")
    T.eq(draws, 1, "one at the release")
    C.Grid(parent, rows, 0, 0, 610, 1, "general")
    T.eq(draws, 1, "an unchanged card is left as it is")
    ns.Render.Execute = real
    local point, rel, relPoint = sec.frame:GetPoint(2)
    T.eq(point .. ">" .. relPoint, "TOPRIGHT>TOPRIGHT", "it hangs from the page's right")
    T.truthy(rel == parent)
end)

T.test("controls: a card's left line takes the accent while a control inside holds the keys", function()
    local ns, parent = load()
    local C = ns.Controls
    local b = bound(true)
    local sec = C.Section(parent, { title = "Geometry" })
    local c = C.Check(parent, { label = "On", get = b.get, set = b.set })
    C.Grid(parent, { { section = sec }, { controls = { c } } }, 0, 0, 600, 1, "general")
    local function line() local r, g, bl = sec.view.jk.line:GetVertexColor(); return ("%.2f %.2f %.2f"):format(r, g, bl) end
    local function of(t) return ("%.2f %.2f %.2f"):format(t[1], t[2], t[3]) end
    T.eq(line(), of(ns.Style.SHELL.card.line))
    c.hit:GetScript("OnClick")(c.hit)
    T.eq(line(), of(ns.Style.Accent()), "lit")
    C.Blur()
    T.eq(line(), of(ns.Style.SHELL.card.line), "and back")
end)

T.test("controls: a button runs, says why it is off and draws a line in the accent under the pointer", function()
    local ns, parent = load()
    local ran, off = 0, false
    local c = ns.Controls.Button(parent, { label = "Reset section", run = function() ran = ran + 1 end,
        disabled = function() return off end })
    c.font = "general"
    local w = c:Need(1)
    T.truthy(w > 2 * ns.Style.SHELL.button.pad, "as wide as its label and its padding")
    c:Layout(0, 0, w, 1)
    c.hit:GetScript("OnClick")(c.hit)
    T.eq(ran, 1)
    local function lit()
        local n = 0
        for _, t in ipairs(c.ring.quads) do if t:IsShown() then n = n + 1 end end
        return n
    end
    T.eq(lit(), 0, "no line at rest")
    c.hit:GetScript("OnEnter")(c.hit)
    local acc = ns.Style.Accent()
    T.eq(lit(), 4, "a line on each side")
    for _, t in ipairs(c.ring.quads) do
        T.deq({ t:GetVertexColor() }, { acc[1], acc[2], acc[3], 1 }, "in the class accent")
    end
    c.hit:GetScript("OnLeave")(c.hit)
    T.eq(lit(), 0, "and away with the pointer")
    off = true
    c:Refresh()
    c.hit:GetScript("OnClick")(c.hit)
    T.eq(ran, 1, "off: a click does nothing")
end)

T.test("controls: a stepper's signs take the class accent (p3-settings-accent-followup)", function()
    local ns, parent = load()
    ns.Style.Accent = function() return { 0.67, 0.83, 0.45 } end
    local b = bound(5)
    local st = ns.Controls.Stepper(parent, { label = "N", min = 0, max = 9, get = b.get, set = b.set })
    st.font = "general"
    st:Layout(0, 0, 200, 1)
    local want = ns.Style.StepColor({ 0.67, 0.83, 0.45 }, false)
    T.near((st.plus.text:GetTextColor()), want[1], 1e-6, "the stepper's sign")
    T.near((st.field:GetTextColor()), ns.Style.SHELL.text[1], 1e-6, "its number in the text color, not the game's gold")
end)
