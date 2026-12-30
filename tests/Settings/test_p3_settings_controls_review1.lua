local stub = require("stub")

-- p3-settings-controls Codex review 1 (docs/tasks/p3-settings-controls-review1.md): each finding's
-- regression. Every test here fails on the candidate the review returned (91fa1a8).

local function player(class)
    return { name = "Pinno", class = class or "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62,
        mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- PinnoUI after login at 5120 x 1440, UI scale 0.64, Player and Target listed. o.class picks
-- the player's class; o.before runs before the addon loads.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.class) })
        stub.SetScreen(5120, 1440, 0.64)
        if o.before then o.before() end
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
    local b = { v = v, sets = 0, log = {} }
    b.get = function() return b.v end
    b.set = function(x) b.v = x; b.sets = b.sets + 1; b.log[#b.log + 1] = x end
    return b
end

local function make(ns, parent, kind, o, w)
    local c = ns.Controls[kind](parent, o)
    c.font = "general"
    c:Layout(0, 0, w or 240, 1)
    return c
end

local function key(ns, k) return ns.Controls.Key(k) end
local function gliding(c) return c.driver:GetScript("OnUpdate") ~= nil end

-- A Fuse 200 px of track with its left at 100 px; at(frac) puts the pointer there.
local function fuse(ns, parent, o)
    local c = make(ns, parent, "Slider", o)
    c.hit.GetLeft = function() return 100 end
    c.hit.GetWidth = function() return 200 end
    local g = { c = c, button = true }
    local was = rawget(_G, "IsMouseButtonDown")
    _G.IsMouseButtonDown = function() return g.button end
    function g.at(frac) stub.cursorPos = { (100 + frac * 200) * c.hit:GetEffectiveScale(), 500 } end
    function g.down(frac)
        g.button = true
        g.at(frac)
        c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    end
    function g.move(frac)
        g.at(frac)
        local fn = c.hit:GetScript("OnUpdate")
        if fn then fn(c.hit, 1 / 60) end
    end
    function g.up()
        g.button = false
        c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
    end
    function g.drag(from, to)
        g.down(from)
        g.move(to)
        g.up()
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

local function near3(a, b) return math.abs(a[1] - b[1]) < 0.01 and math.abs(a[2] - b[2]) < 0.01 and math.abs(a[3] - b[3]) < 0.01 end
local function colorOf(tex) return { tex:GetVertexColor() } end

-- Every control on the open module's tabs, each tab shown in turn: fn(c, tabLabel). fn returning
-- true stops there, its tab shown.
local function each(ns, fn)
    local win = ns.Workspace.Window()
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows or {}) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.kind and fn(c, b.text and b.text:GetText() or "?") then return c end
            end
        end
    end
end

local function find(ns, kind, label)
    return each(ns, function(c)
        return c.kind == kind and (not label or (c.label and T.label(c) == label))
    end)
end

-- == 1. Settings keys never capture an external menu ==

T.test("review1 keys: a menu opened outside Settings takes no Settings keys; Escape still closes it", function()
    local ns = load()
    ns.Workspace.Open("player")
    local sp = ns.Workspace.Window().spine
    ns.WorkspaceSpine.Click(sp, "item", "player")
    T.truthy(sp.keys:IsKeyboardEnabled(), "the spine holds the keys")
    -- A chat tab's or a meter header's menu: anchored outside the Settings window.
    local outside = CreateFrame("Button", nil, UIParent)
    outside:SetSize(120, 20)
    local picked = {}
    ns.Controls.Menu(outside, { hit = outside, x = 0, y = 20, w = 140, s = 1, font = "general",
        choices = function() return { { "keep", "Keep" }, { "remove", "Remove" } } end,
        set = function(v) picked[#picked + 1] = v end })
    T.truthy(ns.Controls.PopupShown())
    T.falsy(ns.Controls.PopupIn(ns.Workspace.Window().p.frame), "the menu is not Settings' own")
    local down, up = sp.keys:GetScript("OnKeyDown"), sp.keys:GetScript("OnKeyUp")
    for _, k in ipairs({ "DOWN", "SPACE", "ENTER", "UP" }) do
        down(sp.keys, k)
        T.truthy(sp.keys:GetPropagateKeyboardInput(), k .. " passes on to the game")
        up(sp.keys, k)
    end
    T.eq(#picked, 0, "no key chose in the external menu")
    T.truthy(ns.Controls.PopupShown(), "the menu is still open")
    T.isnil(_G.PinnoUIDropdownList.lit, "no row lit by a key")
    down(sp.keys, "ESCAPE")
    T.falsy(ns.Controls.PopupShown(), "Escape closes it")
    T.truthy(ns.Workspace.IsOpen(), "and Settings stays")
    T.falsy(sp.keys:GetPropagateKeyboardInput(), "that Escape is used")
    up(sp.keys, "ESCAPE")
    ns.Workspace.Close()
end)

-- == 2. Keys during a held drag ==

T.test("review1 fuse: a key during a held drag writes nothing; the drag stores each value it draws", function()
    local ns, parent = load()
    local b = bound(0.3)
    local g = fuse(ns, parent, { label = "Opacity", min = 0, max = 1, step = 0.01, get = b.get, set = b.set })
    g.down(0.3)
    g.move(0.45)
    T.eq(ns.Controls.Focused(), g.c, "the press gave the Fuse the keys")
    T.truthy(key(ns, "END"), "End is held back from the game")
    T.truthy(key(ns, "LEFT"), "and Left")
    T.eq(b.sets, 1, "the drag's one changed value stored; no key wrote while held")
    T.eq(b.v, 0.45, "the held value")
    T.eq(g.c.field:GetText(), "0.45", "the entry still shows the held value")
    g.up()
    T.eq(b.sets, 1, "nothing on release")
    key(ns, "END")
    T.eq(b.v, 1, "after release the keys work again")
    g.done()
end)

-- == 3. Escape in the numeric entry; a fight releases it ==

local function stored(ns)
    local saved = ns.Player.Saved()
    return saved and rawget(saved, "missing.alpha")
end

T.test("review1 entry: Escape puts back the value typing began on, then closes Settings (D13, D15)", function()
    local ns = load()
    ns.Workspace.Open("player")
    local c = find(ns, "slider", "Health background opacity")
    local before = stored(ns)
    c.field:SetFocus()
    c.field:SetText("33")
    c.field:GetScript("OnTextChanged")(c.field, true)
    T.near(ns.Player.Settings()["missing.alpha"], 0.33, 1e-9, "typed: drawn at once")
    c.field:GetScript("OnEscapePressed")(c.field)
    T.falsy(c.field:HasFocus(), "the field lets go")
    T.eq(stored(ns), before, "and the stored value is as it was")
    T.falsy(ns.Workspace.IsOpen(), "then Settings closes")
end)

T.test("review1 entry: a fight makes the field let go and commit, so every key is the game's", function()
    local ns = load()
    ns.Workspace.Open("player")
    local c = find(ns, "slider", "Health background opacity")
    c.field:SetFocus()
    c.field:SetText("21")
    c.field:GetScript("OnTextChanged")(c.field, true)
    stub.EnterCombat()
    T.falsy(c.field:HasFocus(), "no field holds the keyboard in a fight")
    T.eq(stored(ns), 0.21, "what was typed is kept")
    stub.LeaveCombat()
    ns.Workspace.Close()
end)

-- == 4. and 5. Rounding and the max ==

T.test("review1 fuse: a drag rounds a decimal midpoint up, and typing keeps it", function()
    local ns, parent = load()
    local b = bound(1)
    local o = { label = "Ghost wait", min = 0.2, max = 3, step = 0.1, get = b.get, set = b.set }
    local g = fuse(ns, parent, o)
    g.type("0.25")
    T.eq(b.v, 0.25, "typed 0.25 is kept")
    -- Every midpoint and grid value of the range, typed and dragged.
    for i = 0, 55 do
        local v = 0.2 + i * 0.05
        if v < 3 then
            g.type(tostring(v))
            T.near(b.v, v, 1e-9, ("%.2f: typed"):format(v))
            b.v = 1
            g.drag((1 - 0.2) / 2.8, (v - 0.2) / 2.8)
            T.near(b.v, 0.2 + math.floor((i + 1) / 2) * 0.1, 1e-9, ("%.2f: dragged"):format(v))
        end
    end
    g.type("0.3")
    T.eq(b.v, 0.3, "a grid value is stored without float residue")
    key(ns, "RIGHT")
    T.eq(b.v, 0.4, "a key steps on the clean grid")
    g.done()
end)

T.test("review1 fuse: a range off the step grid reaches max by drag, keys and typing", function()
    local ns, parent = load()
    local b = bound(0.2)
    local g = fuse(ns, parent, { label = "Odd", min = 0.2, max = 0.9, step = 0.5, get = b.get, set = b.set })
    g.drag(0, 1)
    T.eq(b.v, 0.9, "dragged to the right edge")
    b.v = 0.2
    g.drag(0, 1.3)
    T.eq(b.v, 0.9, "dragged past it")
    g.drag(1, 0.97)
    T.eq(b.v, 0.9, "near the end, max is the nearer value")
    g.type("0.7")
    T.eq(b.v, 0.7)
    key(ns, "RIGHT")
    T.eq(b.v, 0.9, "a key steps to max")
    key(ns, "HOME")
    T.eq(b.v, 0.2)
    key(ns, "END")
    T.eq(b.v, 0.9)
    g.done()
end)

-- == 7. The Hinge's lit row follows the wheel ==

T.test("review1 hinge: the wheel under a still pointer lights the row now under it", function()
    local ns, parent = load()
    local many = {}
    for i = 1, 20 do many[i] = { "f" .. i, "Font " .. i } end
    local b = bound("f1")
    local c = make(ns, parent, "Dropdown", { label = "Font", get = b.get, set = b.set, choices = function() return many end })
    c.hit:GetScript("OnClick")(c.hit)
    local l = _G.PinnoUIDropdownList
    T.eq(l.offset, 0)
    stub.MouseEnter(l.buttons[1])
    T.eq(l.lit, 1, "the hovered row is lit")
    l:GetScript("OnMouseWheel")(l, -1)
    T.eq(l.offset, 1, "scrolled one row")
    T.eq(l.lit, 2, "the row under the pointer is lit")
    key(ns, "ENTER")
    T.eq(b.v, "f2", "Enter picks the row under the pointer, as a click does")
end)

-- == 8. The Seal rows are exactly plan 2.4's ==

-- Every Seal on every listed module's tabs, as "module / tab / label".
local function seals(ns)
    local out = {}
    for _, id in ipairs(ns.Workspace.Listed()) do
        ns.Workspace.Open(id)
        each(ns, function(c, tab)
            if c.kind == "seal" then out[#out + 1] = id .. " / " .. tab .. " / " .. T.label(c) end
        end)
    end
    ns.Workspace.Close()
    table.sort(out)
    local seen, unique = {}, {}
    for _, s in ipairs(out) do
        if not seen[s] then seen[s], unique[#unique + 1] = true, s end
    end
    return unique
end

T.test("review1 seal rows: exactly the rows plan 2.4 names are Seals", function()
    local ns = load({ before = function() end })
    local got = seals(ns)
    print("  seals: " .. #got)
    for _, s in ipairs(got) do print("    " .. s) end
    local want = {
        "arena / Health / Chromatic colors",
        "focus / Health / Chromatic colors",
        "focustarget / Health / Chromatic colors",
        "general / Colors / Box headers",
        "general / Colors / Title bars",
        "general / Endings / Style",
        "general / Panels / Main button highlight",
        "general / Panels / Panel border color",
        "meters / Appearance / Border color",
        "meters / Details window / Border color",
        "minimap / General / Map border color",
        "minimap / General / Strip border color",
        "party / Health / Color source",
        "pet / Health / Chromatic colors",
        "player / Appearance / Chromatic colors",
        "player / Appearance / Health color",
        "portraits / General / Edge color",
        "portraits / General / Shape",
        "raid / Health / Color source",
        "target / Appearance / Chromatic colors",
        "targettarget / Health / Chromatic colors",
        "threat / Appearance / Border color",
        "chat / Appearance / Border color",
    }
    if os.getenv("PINNOUI_GAME") == "retail" then want[#want + 1] = "boss / Health / Chromatic colors" end
    table.sort(want)
    T.deq(got, want, "Seal rows")
end)

-- == 9. A disabled Seal shows its reason ==

T.test("review1 seal: disabled, a hover still shows its reason", function()
    local ns, parent = load()
    local b = bound("class")
    local c = make(ns, parent, "Seal", { label = "Health color", get = b.get, set = b.set,
        choices = function() return { { "class", "Class" }, { "custom", "Custom" } } end,
        disabled = function() return true end, reason = function() return "Off under the V2 material." end }, 300)
    T.truthy(c.segs[1]:IsMouseEnabled(), "its segments take the mouse")
    local tip = { lines = {} }
    function tip:SetOwner(owner) self.owner, self.lines = owner, {} end
    function tip:GetOwner() return self.owner end
    function tip:SetText(t) self.lines[#self.lines + 1] = t end
    function tip:AddLine(t) self.lines[#self.lines + 1] = t end
    function tip:Show() self.shown = true end
    function tip:Hide() self.shown, self.owner = false, nil end
    rawset(_G, "GameTooltip", tip)
    stub.MouseEnter(c.segs[1])
    T.truthy(tip.shown, "the tooltip shows")
    T.eq(tip.lines[1], "Off under the V2 material.", "the reason")
    rawset(_G, "GameTooltip", nil)
    c.segs[2]:GetScript("OnClick")(c.segs[2])
    T.eq(b.sets, 0, "a click does nothing")
end)

-- == 10. A stationary press takes the drawing over ==

T.test("review1 fuse: a press on the held value turns the ember hot and stops a running glide", function()
    local ns, parent = load()
    local b = bound(50)
    local g = fuse(ns, parent, { label = "Size", min = 0, max = 100, step = 1, get = b.get, set = b.set })
    local c = g.c
    g.down(0.5)
    T.truthy(near3(colorOf(c.emberView.jk.disc), ns.Style.FUSE_HOT), "pressed on its value: the ember is hot")
    g.up()
    T.falsy(near3(colorOf(c.emberView.jk.disc), ns.Style.FUSE_HOT), "released: back to the accent")
    b.v = 100
    c:Refresh()
    key(ns, "HOME")
    T.truthy(gliding(c), "Home glides")
    local fn = c.driver:GetScript("OnUpdate")
    fn(c.driver, 0.05)
    g.down(0)
    T.eq(c.drawn.frac, 0, "a press at the glide's end draws there at once")
    T.isnil(c.glides.frac, "the glide is stopped")
    if c.driver:GetScript("OnUpdate") then c.driver:GetScript("OnUpdate")(c.driver, 0.05) end
    T.eq(c.drawn.frac, 0, "and stays under the still pointer")
    g.up()
    g.done()
end)

-- == 11. Right-click ==

T.test("review1 fuse: a right-click changes nothing and takes no keys", function()
    local ns, parent = load()
    local b = bound(6.5)
    local g = fuse(ns, parent, { label = "Grain", min = 0, max = 100, step = 1, get = b.get, set = b.set })
    g.at(0.5)
    g.c.hit:GetScript("OnMouseDown")(g.c.hit, "RightButton")
    g.c.hit:GetScript("OnMouseUp")(g.c.hit, "RightButton")
    T.eq(b.sets, 0, "no write")
    T.eq(b.v, 6.5)
    T.isnil(ns.Controls.Focused(), "no keys")
    T.isnil(g.c.drag, "no drag")
    g.done()
end)

-- == 12. A narrow meter menu fits its labels ==

T.test("review1 menu: a narrow header menu widens to its longest label, and a row cuts what is left", function()
    local ns = load()
    stub.measure = stub.PixelMeasure(9, 14)
    local anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetScale(1.2)
    anchor:SetSize(180, 40)
    local s = ns.Layout.Scale(anchor)
    local label = "Reset every fight"
    ns.Controls.Menu(anchor, { x = 4, y = 20, w = 140, s = s, font = "general",
        choices = function() return { { "yes", label }, { "no", "Cancel" } } end, set = function() end })
    local l = _G.PinnoUIDropdownList
    local K = function(name) return ns.Layout.Px(ns.Style.KIT[name], s) end
    local textX, pad = K("gap") + K("seal") + K("sealGap"), K("gap")
    local fs = l.buttons[1].text
    local need = math.floor(fs:GetUnboundedStringWidth() / ns.Geometry.Px(l, 1) + 0.5)
    T.truthy(l.w >= textX + need + pad, ("the list is %d px, the label needs %d"):format(l.w, textX + need + pad))
    T.falsy(fs:CanWordWrap(), "one line")
    T.truthy(fs:GetWidth() / ns.Geometry.Px(l, 1) <= l.w - textX - pad + 1e-6, "held inside its row")
    T.truthy(fs:GetWidth() >= fs:GetUnboundedStringWidth() - 1e-6, "the label is whole")
    ns.Controls.ClosePopup()
    stub.measure = nil
end)

-- == D13: the class accent on a framed card and the reset mark's hover ==

T.test("review1 accent: a framed card's line and the reset mark's hover take the class accent (Style.Accent)", function()
    local ns, parent = load({ class = "HUNTER" })
    local acc = ns.Style.Accent()
    T.falsy(near3(acc, ns.Style.PANEL.accent), "a Hunter's accent differs from the panel's fixed one")
    local sec = ns.Controls.Section(parent, { title = "Colors", framed = true })
    sec.font = "general"
    sec:Layout(0, 0, 300, 1)
    sec:Close(100)
    T.truthy(near3(colorOf(sec.view.jk.line), acc), "the card's line")
    local b = bound(5)
    local c = make(ns, parent, "Slider", { label = "Size", min = 0, max = 10, step = 1, get = b.get, set = b.set,
        reset = { isDefault = function() return b.v == 0 end, run = function() b.set(0) end } })
    T.truthy(c.mark.frame:IsShown(), "the reset mark shows")
    stub.MouseEnter(c.mark.frame)
    T.truthy(near3(colorOf(c.mark.view.jk.r1), acc), "the reset mark's hover")
end)

-- == Injected faults ==

T.test("review1 fault: a setter that writes and then raises leaves the control's own-input flag clear", function()
    local ns, parent = load()
    local b = bound(false)
    local raised = 0
    local c = make(ns, parent, "Check", { label = "Ghost", get = b.get, set = function(v)
        b.set(v)
        raised = raised + 1
        error("setter fault")
    end })
    c.hit:GetScript("OnClick")(c.hit)
    T.eq(b.v, true, "it wrote")
    T.eq(raised, 1)
    T.falsy(c.own, "c.own is clear again")
    T.truthy(key(ns, "SPACE"), "Space is used, though the setter raised")
    T.eq(raised, 2)
    T.falsy(c.own)
end)

T.test("review1 fault: a key the game refuses to hold back is the game's; the control does nothing", function()
    local ns = load()
    ns.Workspace.Open("player")
    local sp = ns.Workspace.Window().spine
    local c = find(ns, "check", "Damage flash")
    c.hit:GetScript("OnClick")(c.hit)
    local before = c.o.get()
    local set = sp.keys.SetPropagateKeyboardInput
    sp.keys.SetPropagateKeyboardInput = function(self, on)
        if on then return set(self, on) end
    end
    sp.keys:GetScript("OnKeyDown")(sp.keys, "SPACE")
    T.eq(c.o.get(), before, "Space did not toggle the switch")
    T.truthy(sp.keys:GetPropagateKeyboardInput(), "and went to the game")
    sp.keys.SetPropagateKeyboardInput = set
    sp.keys:GetScript("OnKeyUp")(sp.keys, "SPACE")
    ns.Workspace.Close()
end)

T.test("review1 fault: the shared list survives a SetClipsChildren error on its first open", function()
    local ns, parent = load({ before = function()
        local create = CreateFrame
        _G.CreateFrame = function(kind, name, ...)
            local f = create(kind, name, ...)
            if name == "PinnoUIDropdownList" then f.SetClipsChildren = function() error("clip fault") end end
            return f
        end
    end })
    local b = bound("class")
    local c = make(ns, parent, "Dropdown", { label = "Edge", get = b.get, set = b.set,
        choices = function() return { { "class", "Class" }, { "custom", "Custom" } } end })
    local ok1 = pcall(c.hit:GetScript("OnClick"), c.hit)
    T.truthy(ok1, "the first open does not raise")
    T.truthy(ns.Controls.PopupShown(), "the list opens")
    ns.Controls.ClosePopup()
    local ok2 = pcall(c.hit:GetScript("OnClick"), c.hit)
    T.truthy(ok2, "a later open works")
    local l = _G.PinnoUIDropdownList
    l.buttons[2]:GetScript("OnClick")(l.buttons[2])
    T.eq(b.v, "custom", "and picks")
end)

-- == Coverage ==

T.test("review1 hinge: Home and End open a closed list, lit on the picked row (059-J's keydown)", function()
    for _, k in ipairs({ "HOME", "END" }) do
        local ns, parent = load()
        local b = bound("b")
        local c = make(ns, parent, "Dropdown", { label = "Edge", get = b.get, set = b.set,
            choices = function() return { { "a", "A" }, { "b", "B" }, { "c", "C" } } end })
        c.hit:GetScript("OnClick")(c.hit)
        ns.Controls.ClosePopup()
        T.eq(ns.Controls.Focused(), c)
        T.truthy(key(ns, k), k .. " is used")
        T.truthy(ns.Controls.PopupShown(), k .. " opens the list")
        T.eq(_G.PinnoUIDropdownList.lit, 2, k .. ": lit on the picked row")
        T.eq(b.sets, 0, k .. ": nothing chosen")
        ns.Controls.ClosePopup()
    end
end)

-- A Seal through the Player's own binder on a linked key (texture.kind follows unit.texture): no
-- shipped Seal row is linked today, so this builds one the way a page does.
T.test("review1 source: a linked Seal shows Global, Local and Use global", function()
    local ns, parent = load()
    local P = ns.Player
    local B = ns.Workspace.Binder({ store = function() return (P.Settings()) end, edit = function() return (P.Store()) end,
        raw = function() return P.Saved() end, missing = function() return not select(2, P.Settings()) end,
        changed = function() ns.Workspace.Refresh() end, set = function(k, v) return P.Set(k, v) end,
        defaults = P.DEFAULTS, link = P.KEY })
    local c = B.seal("Texture", "texture.kind", function() return { { "grain", "Grain" }, { "smooth", "Smooth" } } end)(parent)
    c.font = "general"
    c:Layout(0, 0, 300, 1)
    T.eq(c.kind, "seal")
    T.truthy(c.src, "the Seal carries a source tag")
    T.eq(c.src.shown, ns.Controls.SOURCE.global, "Global")
    local start = c.o.get()
    local i = start == "grain" and 2 or 1
    c.segs[i]:GetScript("OnClick")(c.segs[i])
    T.truthy(c.o.get() ~= start, "a click chose")
    T.truthy(c.src.shown:find(ns.Controls.SOURCE.use, 1, true) ~= nil, "Local, with Use global")
    c.src.frame:GetScript("OnClick")(c.src.frame)
    c:Refresh()
    T.eq(c.src.shown, ns.Controls.SOURCE.global, "Use global follows the global value again")
    T.eq(c.o.get(), start, "and the Seal shows it")
    T.eq(c.pressed, i == 2 and 1 or 2, "its runner on the global value's seal")
end)
