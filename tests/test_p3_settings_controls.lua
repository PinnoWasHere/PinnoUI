local stub = require("stub")

-- The settings kit's 059-J control identity (docs/tasks/p3-settings-controls.yaml): Fuse,
-- Engraved entry, elastic switch, Transfer Seal and Hinge. Keyboard, mouse, Escape, the ends and
-- rounding agree; 0 and 100 opacity store 0 and 1; source tags still work; every motion glides
-- 320 ms from what is drawn and lands at once with motion off; frame costs stay in budget.

local function player()
    return { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- PinnoUI after login at 5120 x 1440, UI scale 0.64, Player and Target listed, Daylight UI's
-- motion on unless o.motion is false.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.mod.db.target.enabled = true
    ns.Player.Apply()
    ns.API.MotionOn = function() return o.motion ~= false end
    local parent = CreateFrame("Frame", nil, UIParent)
    parent:SetSize(600, 400)
    return ns, parent, DUI
end

local function bound(v)
    local b = { v = v, sets = 0 }
    b.get = function() return b.v end
    b.set = function(x) b.v = x; b.sets = b.sets + 1 end
    return b
end

-- One control on parent, laid out w px wide at scale 1.
local function make(ns, parent, kind, o, w)
    local c = ns.Controls[kind](parent, o)
    c.font = "general"
    c:Layout(0, 0, w or 240, 1)
    return c
end

-- Runs c's glide driver for ms.
local function drive(c, ms)
    local fn = c.driver:GetScript("OnUpdate")
    if fn then fn(c.driver, ms / 1000) end
end
local function gliding(c) return c.driver:GetScript("OnUpdate") ~= nil end

local function key(ns, k) return ns.Controls.Key(k) end

-- A Fuse 200 px of track with its left at 100 px (the fake game resolves no anchors); at(frac)
-- puts the pointer there.
local function fuse(ns, parent, o)
    local c = make(ns, parent, "Slider", o)
    c.hit.GetLeft = function() return 100 end
    c.hit.GetWidth = function() return 200 end
    local g = { c = c, button = true }
    local was = rawget(_G, "IsMouseButtonDown")
    _G.IsMouseButtonDown = function() return g.button end
    function g.at(frac) stub.cursorPos = { (100 + frac * 200) * c.hit:GetEffectiveScale(), 500 } end
    function g.drag(from, to)
        g.button = true
        g.at(from)
        c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
        g.at(to)
        local fn = c.hit:GetScript("OnUpdate")
        if fn then fn(c.hit, 1 / 60) end
        g.button = false
        c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
    end
    function g.type(text)
        c.field:SetFocus()
        c.field:SetText(text)
        c.field:GetScript("OnTextChanged")(c.field, true)
        c.field:ClearFocus()
    end
    function g.done() _G.IsMouseButtonDown = was end
    return g
end

-- == Fuse and Engraved entry ==

T.test("controls fuse: a drag and the keys go by the steps, typing keeps the number; both ends are reachable", function()
    local ns, parent = load()
    local b = bound(5)
    local g = fuse(ns, parent, { label = "Spread", min = 0, max = 10, step = 0.25, get = b.get, set = b.set })
    local c = g.c
    g.drag(0.5, 0.613)
    T.eq(b.v, 6.25, "a drag rounds to the step (6.13 to 6.25)")
    g.type("6.13")
    T.eq(b.v, 6.13, "the same number typed is kept")
    g.drag(0.5, 0.613)
    T.eq(ns.Controls.Focused(), c, "the click gave the Fuse the keys")
    key(ns, "LEFT")
    T.eq(b.v, 6, "Left steps down")
    key(ns, "UP")
    key(ns, "RIGHT")
    T.eq(b.v, 6.5, "Up and Right step up")
    key(ns, "DOWN")
    T.eq(b.v, 6.25, "Down steps down")
    key(ns, "HOME")
    T.eq(b.v, 0, "Home reaches the low end")
    key(ns, "LEFT")
    T.eq(b.v, 0, "and stays there")
    key(ns, "END")
    T.eq(b.v, 10, "End reaches the high end")
    g.drag(0.5, 0)
    T.eq(b.v, 0, "a drag reaches the low end")
    g.drag(0.5, 1)
    T.eq(b.v, 10, "and the high end")
    g.type("-3")
    T.eq(b.v, 0, "typing below the range clamps")
    g.type("99")
    T.eq(b.v, 10, "typing above it clamps")
    T.eq(c.field:GetText(), "10", "the entry shows what is stored")
    T.falsy(key(ns, "W"), "a key the Fuse does not use passes on")
    T.falsy(c.hit:IsMouseWheelEnabled(), "the wheel scrolls the page, never the value")
    g.done()
end)

T.test("controls fuse: a range that is not a whole number of steps still reaches its max", function()
    local ns, parent = load()
    local b = bound(3)
    local g = fuse(ns, parent, { label = "Odd", min = 0, max = 10, step = 3, get = b.get, set = b.set })
    g.drag(0.3, 1)
    T.eq(b.v, 10, "dragged to the end: 10, not 9")
    key(ns, "LEFT")
    T.eq(b.v, 9, "a step down lands on the grid")
    key(ns, "RIGHT")
    T.eq(b.v, 10, "a step up past the last grid value lands on the max")
    g.type("10")
    T.eq(b.v, 10)
    g.done()
end)

T.test("controls fuse: an unedited entry writes nothing; a click, a key or a gesture back to its start writes once or not at all", function()
    local ns, parent = load()
    local b = bound(40)
    local g = fuse(ns, parent, { label = "Opacity", min = 0, max = 100, step = 1, get = b.get, set = b.set })
    local c = g.c
    c.field:GetScript("OnEditFocusGained")(c.field)
    c.field:GetScript("OnEditFocusLost")(c.field)
    T.eq(b.sets, 0, "focus in and out writes nothing")
    g.drag(0.4, 0.4)
    T.eq(b.sets, 0, "a click on the value it holds writes nothing")
    key(ns, "HOME")
    key(ns, "HOME")
    T.eq(b.sets, 1, "Home twice writes once")
    g.done()
end)

T.test("controls fuse: the ember glides 320 ms to a value set by a key, follows a drag at once, and turns hot while held", function()
    local ns, parent = load()
    local b = bound(0)
    local g = fuse(ns, parent, { label = "Size", min = 0, max = 100, step = 1, get = b.get, set = b.set })
    local c = g.c
    T.eq(c.drawn.frac, 0)
    g.drag(0, 0)
    key(ns, "END")
    T.truthy(gliding(c), "a key's value glides")
    drive(c, 160)
    T.truthy(c.drawn.frac > 0 and c.drawn.frac < 1, "half way it is between")
    key(ns, "HOME")
    local from = c.glides.frac.from
    T.truthy(from > 0 and from < 1, "a new target glides on from what is drawn")
    drive(c, 400)
    T.eq(c.drawn.frac, 0, "it lands")
    T.falsy(gliding(c), "and the driver stops")

    g.button = true
    g.at(0.5)
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    T.eq(c.drawn.frac, 0.5, "a held drag draws where it is, no glide")
    local hot = c.emberView.jk.disc
    local r, gg, bb = hot:GetVertexColor()
    local want = ns.Style.FUSE_HOT
    T.truthy(math.abs(r - want[1]) < 0.01 and math.abs(gg - want[2]) < 0.01 and math.abs(bb - want[3]) < 0.01,
        "the ember is hot while held")
    g.button = false
    c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
    r, gg, bb = c.emberView.jk.disc:GetVertexColor()
    local acc = ns.Style.Accent()
    T.truthy(math.abs(r - acc[1]) < 0.01 and math.abs(gg - acc[2]) < 0.01, "and in the class accent at rest")
    local lr, lg, lb = c.view.jk.lit:GetVertexColor()
    T.truthy(math.abs(lr - acc[1]) < 0.01 and math.abs(lg - acc[2]) < 0.01 and math.abs(lb - acc[3]) < 0.01,
        "the lit line is the class accent (Style.Accent)")
    T.eq(c.ashFrame.dashes.shown, math.ceil(c.track.w / ns.Style.KIT.ashPeriod),
        "one dash every ashPeriod px of the track")
    g.done()
end)

-- == Switch ==

T.test("controls switch: a click, Space and Enter toggle it; its core grows in and out; On and Off read beside it", function()
    local ns, parent = load()
    local b = bound(false)
    local c = make(ns, parent, "Check", { label = "Ghost", get = b.get, set = b.set })
    T.eq(c.state:GetText(), "Off")
    T.isnil(c.view.jk.core, "no core while off")
    c.hit:GetScript("OnClick")(c.hit)
    T.eq(b.v, true, "a click turns it on")
    T.eq(c.state:GetText(), "On")
    T.truthy(gliding(c), "its core grows in")
    drive(c, 160)
    T.truthy(c.drawn.core > 0 and c.drawn.core < 1, "part grown half way")
    drive(c, 200)
    T.eq(c.drawn.core, 1, "fully grown at 320 ms")
    T.falsy(gliding(c))
    key(ns, "SPACE")
    T.eq(b.v, false, "Space turns it off")
    key(ns, "ENTER")
    T.eq(b.v, true, "Enter turns it on")
    T.falsy(key(ns, "LEFT"), "other keys pass on")
    T.eq(b.sets, 3, "one write per toggle")
end)

-- == Seal ==

local CHOICES = function() return { { "class", "Class color" }, { "graphite", "Graphite" }, { "custom", "Custom" } } end

T.test("controls seal: a click, Left, Right, Home and End choose; the runner travels to the pressed seal", function()
    local ns, parent = load()
    local b = bound("class")
    local c = make(ns, parent, "Seal", { label = "Border color", get = b.get, set = b.set, choices = CHOICES }, 300)
    local x1 = c.drawn.run
    T.truthy(x1 ~= nil, "the runner sits on the pressed seal")
    c.segs[3]:GetScript("OnClick")(c.segs[3])
    T.eq(b.v, "custom", "a click chooses")
    T.truthy(gliding(c), "the runner travels")
    drive(c, 160)
    T.truthy(c.drawn.run > x1 and c.drawn.run < c.seals[3].x + ns.Style.KIT.seal / 2, "between seals half way")
    drive(c, 200)
    T.eq(c.drawn.run, c.seals[3].x + ns.Style.KIT.seal / 2, "it lands on the third seal")
    key(ns, "RIGHT")
    T.eq(b.v, "custom", "Right at the last choice stays")
    key(ns, "LEFT")
    T.eq(b.v, "graphite")
    key(ns, "HOME")
    T.eq(b.v, "class")
    key(ns, "LEFT")
    T.eq(b.v, "class", "Left at the first stays")
    key(ns, "END")
    T.eq(b.v, "custom")
    T.eq(b.sets, 4, "one write per change; a key at an end writes nothing")
    T.falsy(key(ns, "UP"), "Up passes on")
end)

T.test("controls seal: a label too long for its segment is cut inside it", function()
    local ns, parent = load()
    stub.measure = stub.PixelMeasure(9, 14)
    local b = bound("a")
    local long = function() return { { "a", "A rather long first choice" }, { "b", "Second" }, { "c", "Third" }, { "d", "Fourth" } } end
    local c = make(ns, parent, "Seal", { label = "Choice", get = b.get, set = b.set, choices = long }, 200)
    local seal, gap = ns.Style.KIT.seal, ns.Style.KIT.sealGap
    for i, q in ipairs(c.seals) do
        local fs = c.segs[i].text
        T.falsy(fs:CanWordWrap(), i .. ": one line")
        local room = q.w - seal - gap
        T.truthy(fs:GetWidth() / ns.Geometry.Px(c.frame, 1) <= room + 1e-6, i .. ": held inside its segment")
        T.truthy(q.x >= q.seg, i .. ": its seal inside its segment")
    end
    T.truthy((c.segs[1].text:GetUnboundedStringWidth() or 0) > c.segs[1].text:GetWidth(), "the long one is cut by the client")
    stub.measure = nil
end)

-- == Hinge ==

T.test("controls hinge: keys open, move (wrapping), jump and pick; Escape closes the list and the keys stay on the field", function()
    local ns, parent = load()
    local b = bound("graphite")
    local c = make(ns, parent, "Dropdown", { label = "Edge", get = b.get, set = b.set, choices = CHOICES })
    local list = function() return _G.PinnoUIDropdownList end
    c.hit:GetScript("OnClick")(c.hit)
    T.truthy(ns.Controls.PopupShown(), "a click opens it")
    T.truthy(c.view.jk.chL0 ~= nil, "its chevron is drawn")
    c.hit:GetScript("OnClick")(c.hit)
    T.falsy(ns.Controls.PopupShown(), "a second click closes it")
    T.eq(ns.Controls.Focused(), c, "the field holds the keys")
    key(ns, "DOWN")
    T.truthy(ns.Controls.PopupShown(), "Down opens it")
    T.eq(list().lit, 2, "lit on the picked choice")
    key(ns, "DOWN")
    T.eq(list().lit, 3)
    key(ns, "DOWN")
    T.eq(list().lit, 1, "Down wraps past the last")
    key(ns, "UP")
    T.eq(list().lit, 3, "Up wraps past the first")
    key(ns, "HOME")
    T.eq(list().lit, 1, "Home")
    key(ns, "END")
    T.eq(list().lit, 3, "End")
    T.eq(b.sets, 0, "moving writes nothing")
    key(ns, "ENTER")
    T.eq(b.v, "custom", "Enter picks the lit row")
    T.falsy(ns.Controls.PopupShown(), "and closes the list")
    T.eq(ns.Controls.Focused(), c, "the keys stay on the field")
    key(ns, "SPACE")
    T.truthy(ns.Controls.PopupShown(), "Space opens it")
    key(ns, "ESCAPE")
    T.falsy(ns.Controls.PopupShown(), "Escape closes it")
    T.eq(b.v, "custom", "and picks nothing")
    T.eq(ns.Controls.Focused(), c, "the keys go back to the field")
    T.truthy(c.keyShown, "its focus line shows")
    T.truthy(c.view.jk.focusT ~= nil, "drawn")
    key(ns, "UP")
    list().buttons[1]:GetScript("OnClick")(list().buttons[1])
    T.eq(b.v, "class", "a row's click picks it")
    T.eq(b.sets, 2)
end)

T.test("controls hinge: the list unfolds from the field over 320 ms and at once with motion off", function()
    for _, on in ipairs({ true, false }) do
        local ns, parent = load({ motion = on })
        local b = bound("class")
        local c = make(ns, parent, "Dropdown", { label = "Edge", get = b.get, set = b.set, choices = CHOICES })
        c.hit:GetScript("OnClick")(c.hit)
        local l = _G.PinnoUIDropdownList
        local full = l.full
        if on then
            T.truthy(l.unfold ~= nil, "motion on: it unfolds")
            T.truthy(l:GetAlpha() < 1, "fading in")
            l:GetScript("OnUpdate")(l, 0.16)
            local h = l:GetHeight() / ns.Geometry.Px(l, 1)
            T.truthy(h > full * 0.55 and h < full, "between 55% and its height half way")
            ns.API.MotionOn = function() return false end
            l:GetScript("OnUpdate")(l, 0.016)
            T.isnil(l.unfold, "motion turned off mid-way: it lands at once")
        else
            T.isnil(l.unfold, "motion off: no unfold")
        end
        T.near(l:GetHeight() / ns.Geometry.Px(l, 1), full, 1e-6, "at its full height")
        T.eq(l:GetAlpha(), 1)
        ns.Controls.ClosePopup()
    end
end)

-- == Motion off ==

T.test("controls motion off: every control draws its end at once and runs no driver", function()
    local ns, parent = load({ motion = false })
    local b = bound(0)
    local g = fuse(ns, parent, { label = "Size", min = 0, max = 100, step = 1, get = b.get, set = b.set })
    g.drag(0, 0)
    key(ns, "END")
    T.eq(g.c.drawn.frac, 1, "Fuse")
    T.falsy(gliding(g.c))
    g.done()
    local sb = bound(false)
    local sw = make(ns, parent, "Check", { label = "Ghost", get = sb.get, set = sb.set })
    sw.hit:GetScript("OnClick")(sw.hit)
    T.eq(sw.drawn.core, 1, "switch")
    T.falsy(gliding(sw))
    local cb = bound("class")
    local seal = make(ns, parent, "Seal", { label = "Border", get = cb.get, set = cb.set, choices = CHOICES }, 300)
    seal.segs[3]:GetScript("OnClick")(seal.segs[3])
    T.eq(seal.drawn.run, seal.seals[3].x + ns.Style.KIT.seal / 2, "Seal")
    T.falsy(gliding(seal))
end)

T.test("controls motion: turned off mid-glide, each value lands on the next frame", function()
    local ns, parent = load()
    local cb = bound("class")
    local seal = make(ns, parent, "Seal", { label = "Border", get = cb.get, set = cb.set, choices = CHOICES }, 300)
    seal.segs[3]:GetScript("OnClick")(seal.segs[3])
    drive(seal, 50)
    T.truthy(gliding(seal))
    ns.API.MotionOn = function() return false end
    drive(seal, 16)
    T.eq(seal.drawn.run, seal.seals[3].x + ns.Style.KIT.seal / 2, "landed")
    T.falsy(gliding(seal), "the driver stopped")
end)

-- == In the window: Escape, keys and the spine ==

-- Every control of kind on the open module's tabs, by label, each tab shown in turn.
local function find(ns, kind, label)
    local win = ns.Workspace.Window()
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows or {}) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.kind == kind and (not label or T.label(c) == label) then return c end
            end
        end
    end
end

T.test("controls window: a clicked control takes the keys; Escape closes Settings, with a list open it closes the list first", function()
    local ns = load()
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    local sp = win.spine
    local c = find(ns, "slider")
    T.truthy(c, "the Player has a Fuse")
    T.falsy(sp.keys:IsKeyboardEnabled(), "no keys before a click")
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
    T.truthy(sp.keys:IsKeyboardEnabled(), "the click gave the Fuse the keys")
    local down, up = sp.keys:GetScript("OnKeyDown"), sp.keys:GetScript("OnKeyUp")
    down(sp.keys, "W")
    T.truthy(sp.keys:GetPropagateKeyboardInput(), "movement passes on")
    up(sp.keys, "W")
    local before = c.o.get()
    down(sp.keys, "HOME")
    T.falsy(sp.keys:GetPropagateKeyboardInput(), "Home is the Fuse's")
    up(sp.keys, "HOME")
    T.eq(c.o.get(), c.o.min, "and moved it")
    T.truthy(before ~= nil)

    -- A click anywhere else lets the keys go.
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    T.isnil(ns.Controls.Focused(), "let go")
    T.falsy(sp.keys:IsKeyboardEnabled(), "no keys held")

    -- A Hinge's list, then Escape twice.
    local d = find(ns, "dropdown")
    T.truthy(d, "the Player has a Hinge")
    d.hit:GetScript("OnClick")(d.hit)
    T.truthy(ns.Controls.PopupShown())
    down(sp.keys, "ESCAPE")
    T.falsy(ns.Controls.PopupShown(), "the first Escape closes the list")
    T.truthy(ns.Workspace.IsOpen(), "the window stays")
    T.falsy(sp.keys:GetPropagateKeyboardInput(), "that Escape is used")
    up(sp.keys, "ESCAPE")
    T.eq(ns.Controls.Focused(), d, "the keys are back on the field")
    down(sp.keys, "ESCAPE")
    T.falsy(ns.Workspace.IsOpen(), "the second Escape closes Settings (D13)")
    T.falsy(sp.keys:GetPropagateKeyboardInput(), "and does not reach the game menu")
    up(sp.keys, "ESCAPE")
    T.isnil(ns.Controls.Focused(), "closing lets the keys go")
    T.falsy(sp.keys:IsKeyboardEnabled())
end)

T.test("controls window: in a fight every key is the game's; a focused control takes none", function()
    local ns = load()
    ns.Workspace.Open("player")
    local sp = ns.Workspace.Window().spine
    local c = find(ns, "check", "Damage flash")
    c.hit:GetScript("OnClick")(c.hit)
    T.truthy(sp.keys:IsKeyboardEnabled())
    stub.EnterCombat()
    T.falsy(sp.keys:IsKeyboardEnabled(), "off in a fight")
    stub.LeaveCombat()
    T.truthy(sp.keys:IsKeyboardEnabled(), "back after it, the control still holding them")
    ns.Workspace.Close()
end)

-- == Opacity 0 and 100 ==

T.test("controls opacity: drag, keys and typing reach 0 and 100 and store 0 and 1", function()
    local ns = load()
    ns.Workspace.Open("player")
    local c = find(ns, "slider", "Health background opacity")
    T.truthy(c, "the Player's background opacity is a Fuse")
    local function stored()
        local saved = ns.Player.Saved()
        return saved and rawget(saved, "missing.alpha")
    end
    c.hit.GetLeft = function() return 100 end
    c.hit.GetWidth = function() return 200 end
    local down = rawget(_G, "IsMouseButtonDown")
    local held = true
    _G.IsMouseButtonDown = function() return held end
    local function dragTo(frac)
        held = true
        stub.cursorPos = { (100 + 0.5 * 200) * c.hit:GetEffectiveScale(), 500 }
        c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
        stub.cursorPos = { (100 + frac * 200) * c.hit:GetEffectiveScale(), 500 }
        c.hit:GetScript("OnUpdate")(c.hit, 1 / 60)
        held = false
        c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
    end
    dragTo(0)
    T.eq(c.o.get(), 0, "dragged to 0")
    T.eq(stored(), 0, "stores 0")
    dragTo(1)
    T.eq(c.o.get(), 100, "dragged to 100")
    T.eq(stored(), 1, "stores 1")
    key(ns, "HOME")
    T.eq(stored(), 0, "Home stores 0")
    key(ns, "END")
    T.eq(stored(), 1, "End stores 1")
    c.field:SetFocus()
    c.field:SetText("0")
    c.field:GetScript("OnTextChanged")(c.field, true)
    T.eq(stored(), 0, "typed 0 stores 0")
    c.field:SetText("100")
    c.field:GetScript("OnTextChanged")(c.field, true)
    T.eq(stored(), 1, "typed 100 stores 1")
    c.field:ClearFocus()
    _G.IsMouseButtonDown = down
    ns.Workspace.Close()
end)

-- == Source tags ==

-- The first control of kind on the open module's tabs with a source tag.
local function linked(ns, kind)
    local win = ns.Workspace.Window()
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows or {}) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.kind == kind and c.src then return c end
            end
        end
    end
end

T.test("controls source: Global, Local and Use global work on the restyled Fuse, switch, Seal and Hinge", function()
    local ns = load()
    ns.Workspace.Open("player")
    local seen = 0
    for _, kind in ipairs({ "slider", "check", "dropdown", "seal" }) do
        local c = linked(ns, kind)
        if c then
            seen = seen + 1
            local was = c.src.shown
            T.truthy(type(was) == "string", kind .. ": a tag is shown")
            -- A local value through the control itself.
            if kind == "slider" then
                ns.Controls.Set(c, c.o.get() == c.o.max and c.o.min or c.o.max)
            elseif kind == "check" then
                ns.Controls.Set(c, not c.o.get())
            else
                local list = c.o.choices()
                local pick = list[1][1] == c.o.get() and list[2][1] or list[1][1]
                ns.Controls.Set(c, pick)
            end
            T.truthy(c.src.shown:find(ns.Controls.SOURCE.use, 1, true) ~= nil, kind .. ": a local value offers Use global")
            c.src.frame:GetScript("OnClick")(c.src.frame)
            T.eq(c.src.shown, ns.Controls.SOURCE.global, kind .. ": Use global follows the global value again")
        end
    end
    T.truthy(seen >= 2, "the Player shows linked rows of at least two kinds, got " .. seen)
    ns.Workspace.Close()
end)

-- == The rows plan 2.4 names ==

T.test("controls seal rows: plan 2.4's choices are Seals, every other multi-choice row a Hinge", function()
    local ns = load()
    local function kindOf(module, label)
        ns.Workspace.Open(module)
        local win = ns.Workspace.Window()
        for _, b in ipairs(T.sections(win)) do
            b:GetScript("OnClick")(b)
            for _, row in ipairs(win.page.rows or {}) do
                for _, c in ipairs(row.controls or {}) do
                    if type(c) == "table" and c.label and T.label(c) == label then return c.kind end
                end
            end
        end
    end
    T.eq(kindOf("player", "Chromatic colors"), "seal", "Player health source")
    T.eq(kindOf("party", "Color source"), "seal", "Party fill source")
    T.eq(kindOf("portraits", "Shape"), "seal", "portrait housing")
    T.eq(kindOf("portraits", "Edge color"), "seal", "portrait edge color")
    T.eq(kindOf("minimap", "Map border color"), "seal", "Minimap accent")
    T.eq(kindOf("minimap", "Strip border color"), "seal", "Data texts accent")
    T.eq(kindOf("player", "Fill"), "dropdown", "a row plan 2.4 does not name stays a Hinge")
    ns.Workspace.Close()
end)

-- == Costs ==

-- Lua instructions in one frame, counted every 10th instruction as test_lag does, with the
-- compiler off (compiled code skips the count hook).
local function cost(fn)
    local ticks = 0
    local compiler = rawget(_G, "jit")
    if compiler then
        compiler.off()
        compiler.flush()
    end
    debug.sethook(function() ticks = ticks + 1 end, "", 10)
    fn()
    debug.sethook()
    if compiler then compiler.on() end
    return ticks * 10
end

-- A control's worst glide frame and a held Fuse's drag frame (its own drawing, no page), at scale
-- 1 in the fake game, whose widget calls count too. Measured 2026-12-19: Fuse glide 5230, Fuse
-- drag 6080, switch 3760, Seal 6570 (the spine's glide frame is 5360). Each budget is its measure
-- plus about a fifth.
local BUDGET = { fuseGlide = 6300, fuseDrag = 7300, switch = 4500, seal = 7900 }

T.test("controls costs: a glide frame and a held drag frame stay in budget; drivers stop on arrival", function()
    local ns, parent = load()
    local worst = {}
    local function glideCost(name, c, start)
        start()
        local w, frames = 0, 0
        while gliding(c) and frames < 40 do
            w = math.max(w, cost(function() drive(c, 16) end))
            frames = frames + 1
        end
        worst[name] = w
        T.truthy(frames >= 19 and frames <= 21, name .. ": " .. frames .. " frames for 320 ms")
        T.falsy(gliding(c), name .. ": idle once arrived")
    end
    local b = bound(0)
    local g = fuse(ns, parent, { label = "Size", min = 0, max = 100, step = 1, get = b.get, set = b.set })
    glideCost("fuseGlide", g.c, function() g.drag(0, 0); key(ns, "END") end)
    g.button = true
    g.at(0.2)
    g.c.hit:GetScript("OnMouseDown")(g.c.hit, "LeftButton")
    local step = g.c.hit:GetScript("OnUpdate")
    local w = 0
    for i = 1, 20 do
        g.at(0.2 + i * 0.03)
        w = math.max(w, cost(function() step(g.c.hit, 1 / 60) end))
    end
    worst.fuseDrag = w
    g.button = false
    g.c.hit:GetScript("OnMouseUp")(g.c.hit, "LeftButton")
    g.done()
    local sb = bound(false)
    local sw = make(ns, parent, "Check", { label = "Ghost", get = sb.get, set = sb.set })
    glideCost("switch", sw, function() sw.hit:GetScript("OnClick")(sw.hit) end)
    local cb = bound("class")
    local seal = make(ns, parent, "Seal", { label = "Border", get = cb.get, set = cb.set, choices = CHOICES }, 300)
    glideCost("seal", seal, function() seal.segs[3]:GetScript("OnClick")(seal.segs[3]) end)
    for name, budget in pairs(BUDGET) do
        print(("  %s: worst %d Lua instructions, budget %d"):format(name, worst[name], budget))
    end
    for name, budget in pairs(BUDGET) do
        T.truthy(worst[name] <= budget, ("%s: %d over its budget %d"):format(name, worst[name], budget))
        T.truthy(worst[name] >= budget / 2, ("%s: %d under half its budget %d: lower it"):format(name, worst[name], budget))
    end
end)

-- == Hinge: a long selection stays in its field ==

T.test("controls hinge: a long selection is cut inside the field, left of the chevron; the whole name is in the tooltip", function()
    local LONG = "Asap Condensed 600 (General)"
    for _, sc in ipairs({ 0.64, 1 }) do
        local ns, parent = load()
        stub.SetScreen(5120, 1440, sc)
        stub.measure = stub.PixelMeasure(9, 14)
        local b = bound("a")
        local c = make(ns, parent, "Dropdown", { label = "Font", get = b.get, set = b.set,
            choices = function() return { { "a", LONG }, { "b", "Short" } } end }, 160)
        local gap, cv = ns.Style.KIT.gap, ns.Style.KIT.chevron
        local u = ns.Geometry.Px(c.frame, 1)
        local fs = c.value
        T.falsy(fs:CanWordWrap(), sc .. ": one line")
        T.truthy((fs:GetUnboundedStringWidth() or 0) > fs:GetWidth(), sc .. ": cut by the client")
        T.truthy(gap + fs:GetWidth() / u <= 160 - gap - cv + 1e-6, sc .. ": ends before the chevron")
        T.eq(c.cut, LONG, sc .. ": the whole name is kept for the tooltip")
        b.v = "b"
        c:Refresh()
        T.isnil(c.cut, sc .. ": a short one is not cut")
        stub.measure = nil
    end
end)
