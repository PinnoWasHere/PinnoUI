local stub = require("stub")

-- The settings window's Escape and scale (docs/tasks/p3-settings-scale.yaml; D13): Escape closes
-- an open list first, else the window, with the spine engaged or not and in a fight, and never
-- reaches the game menu; every size comes from a token matched to Daylight UI's options window;
-- nothing clips at the smallest window at three UI scales.

local function player()
    return { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- PenUltimate UI after login on a w x h screen at UI scale o.scale (0.64 on 5120 x 1440), the Player
-- and Target listed. o.measure, when given, is the text measure (stub.PixelMeasure) from the start;
-- without it the stub's own. The stub is shared by every later test file, so a test that measures
-- puts it back with unmeasured().
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(o.w or 5120, o.h or 1440, o.scale or 0.64)
        stub.measure = o.measure
    end })
    ns.mod.db.player.enabled = true
    ns.mod.db.target.enabled = true
    ns.API.MotionOn = function() return true end
    return DUI, ns
end

local function unmeasured() stub.measure = nil end

-- The game's Escape (UIParent.lua CloseSpecialWindows): every shown frame named in
-- UISpecialFrames is hidden. True when one was, so ToggleGameMenu stops there and the game
-- menu does not open.
local function gameEscape()
    local found = false
    for _, name in ipairs(UISpecialFrames) do
        local f = _G[name]
        if f and f:IsShown() then
            f:Hide()
            found = true
        end
    end
    return found
end

-- The first dropdown on the shown module's pages, its tab shown.
local function firstDropdown(ns)
    local win = ns.Workspace.Window()
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows or {}) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.kind == "dropdown" and c.hit then return c end
            end
        end
    end
end

local function contains(list, v)
    for _, x in ipairs(list) do
        if x == v then return true end
    end
    return false
end

-- == Escape ==

T.test("scale escape: the window's stand-in is on the game's Escape list while the window is shown", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    T.truthy(win.esc, "Daylight UI's Motion.EscapeFor made a stand-in")
    T.truthy(contains(UISpecialFrames, win.esc:GetName()), "the stand-in is on the list")
    T.falsy(contains(UISpecialFrames, win.p.frame:GetName()), "the window itself is not (Daylight UI's guard rule)")
    T.truthy(win.esc:IsShown(), "shown while the window is")
    ns.Workspace.Close()
    T.falsy(win.esc:IsShown(), "hidden with it, without closing anything")
    ns.Workspace.Open()
    T.truthy(win.esc:IsShown(), "back on a reopen")
    ns.Workspace.Close()
end)

T.test("scale escape: Escape closes Settings with the spine not engaged; the game menu does not open", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp = ns.Workspace.Window().spine
    T.falsy(sp.engaged, "no click in the spine")
    T.falsy(sp.keys:IsKeyboardEnabled(), "the spine takes no keys")
    T.truthy(gameEscape(), "the game's Escape finds the stand-in, so ToggleGameMenu stops there")
    T.falsy(ns.Workspace.IsOpen(), "Settings closed")
    T.falsy(gameEscape(), "a second Escape finds nothing of PenUltimate UI's: the game menu as usual")
end)

T.test("scale escape: Escape closes Settings with the spine engaged; the key does not reach the game", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp, S = ns.Workspace.Window().spine, ns.WorkspaceSpine
    S.Click(sp, "item", "player")
    T.truthy(sp.engaged and sp.keys:IsKeyboardEnabled(), "engaged after a click")
    local key = sp.keys:GetScript("OnKeyDown")
    key(sp.keys, "W")
    T.truthy(sp.keys:GetPropagateKeyboardInput(), "movement keys still pass on")
    sp.keys:GetScript("OnKeyUp")(sp.keys, "W")
    key(sp.keys, "ESCAPE")
    T.falsy(ns.Workspace.IsOpen(), "Settings closed")
    T.falsy(sp.keys:GetPropagateKeyboardInput(), "the Escape was used: no game menu")
    T.falsy(sp.engaged, "the spine let go")
    T.falsy(sp.keys:IsKeyboardEnabled(), "and takes no keys while closed")
    T.falsy(ns.Workspace.Window().esc:IsShown(), "the stand-in left with the window")
end)

T.test("scale escape: an open list closes first, engaged or not, then the window", function()
    for _, engaged in ipairs({ false, true }) do
        local label = engaged and "engaged" or "not engaged"
        local _, ns = load()
        ns.Workspace.Open("general")
        local win = ns.Workspace.Window()
        local sp, S = win.spine, ns.WorkspaceSpine
        local c = firstDropdown(ns)
        T.truthy(c, "General has a dropdown")
        if engaged then S.Click(sp, "item", "general") end
        c.hit:Click()
        T.truthy(ns.Controls.PopupShown(), label .. ": the list is open")
        T.truthy(sp.keys:IsKeyboardEnabled(), label .. ": the key frame holds Escape for it")
        local key = sp.keys:GetScript("OnKeyDown")
        key(sp.keys, "ESCAPE")
        T.falsy(ns.Controls.PopupShown(), label .. ": the list closed")
        T.truthy(ns.Workspace.IsOpen(), label .. ": the window stays")
        T.falsy(sp.keys:GetPropagateKeyboardInput(), label .. ": that Escape did not reach the game")
        sp.keys:GetScript("OnKeyUp")(sp.keys, "ESCAPE")
        if sp.keys:IsKeyboardEnabled() then
            key(sp.keys, "ESCAPE")
            T.falsy(sp.keys:GetPropagateKeyboardInput(), label .. ": the second Escape is used too")
        else
            T.truthy(gameEscape(), label .. ": the second Escape goes to the game's list")
        end
        T.falsy(ns.Workspace.IsOpen(), label .. ": the second Escape closes the window")
    end
end)

T.test("scale escape: in a fight the keys stay the game's; Escape closes the list, then the window", function()
    local _, ns = load()
    ns.Workspace.Open("general")
    local win = ns.Workspace.Window()
    local sp = win.spine
    local c = firstDropdown(ns)
    ns.WorkspaceSpine.Click(sp, "item", "general")
    c.hit:Click()
    T.truthy(ns.Controls.PopupShown())
    stub.EnterCombat()
    T.falsy(sp.keys:IsKeyboardEnabled(), "every key is the game's in a fight")
    T.truthy(gameEscape(), "the game's Escape hides the stand-in")
    T.falsy(ns.Controls.PopupShown(), "the list closed first")
    T.truthy(ns.Workspace.IsOpen(), "the window stays")
    T.truthy(win.esc:IsShown(), "its stand-in is back on the list")
    T.truthy(gameEscape(), "a second Escape is PenUltimate UI's again: no game menu")
    T.falsy(ns.Workspace.IsOpen(), "Settings closed in the fight")
    stub.LeaveCombat()
    T.falsy(sp.keys:IsKeyboardEnabled(), "nothing to take keys for after the fight")
end)

T.test("scale escape: the whole UI hidden (Alt+Z) is not Escape", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    UIParent:Hide()
    UIParent:Show()
    T.truthy(ns.Workspace.IsOpen(), "Settings is still open")
    T.truthy(ns.Workspace.Window().esc:IsShown())
    ns.Workspace.Close()
end)

-- == Sizes ==

-- Daylight UI's UI units at the owner's 1.2 px per unit (5120 x 1440 at UI scale 0.64), whole.
local function at(units) return math.floor(units * 1.2 + 0.5) end

T.test("scale: the tokens: Daylight UI's options sizes at 1.2 px per unit, and the comic page's own", function()
    local DUI, ns = load()
    local K, S, R = ns.Style.KIT, ns.Style.SHEET, ns.WorkspaceSpine.ROW
    local SIZE, Nav, Panel, W = DUI.Style.SIZE, DUI.OptionsNav, DUI.OptionsPanel, DUI.Widgets
    T.truthy(SIZE and Nav and Panel and W, "Daylight UI's options tables are loaded")
    T.eq(K.text, at(SIZE.body), "labels, values, spine and tabs: SIZE.body")
    T.eq(K.small, at(SIZE.small), "small values and the footer status: SIZE.small")
    T.eq(K.heading, at(SIZE.head), "section headings: SIZE.head")
    T.eq(R.head, at(Nav.GROUP_H), "a group head")
    T.eq(R.item, at(Nav.PAGE_H), "a module row")
    T.eq(S.rail, 190, "the page list's width")
    T.eq(S.name.text .. "/" .. S.group.text .. "/" .. S.note.text .. "/" .. S.tabs.text, "23/16/15/17", "the name, its group, its line and the sections (Study 091 A)")
    T.eq(K.control, 32, "a field and a list row: the comic page's, Study 091")
    T.truthy(S.logo.high >= at(Nav.WORDMARK), "the logo is no smaller than Daylight UI's wordmark")
    T.truthy(S.logo.y + S.logo.high <= S.head + S.gutter + S.line + ns.Workspace.SPINE.top, "and ends over the first row of the page list")
end)

-- Every Render.Font size the window draws while laid out, by font string.
local function fonts(ns, fn)
    local got, real = {}, ns.Render.Font
    ns.Render.Font = function(fs, key, px, style)
        got[fs] = px
        return real(fs, key, px, style)
    end
    fn()
    ns.Render.Font = real
    return got
end

T.test("scale: the window draws each text and row at its token", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    local s = ns.Layout.Scale(win.p.frame)
    local function P(n) return ns.Layout.Px(n, s) end
    local K, S, R = ns.Style.KIT, ns.Style.SHEET, ns.WorkspaceSpine.ROW
    -- Layout's sliders; a General font change lays the window out again in full.
    ns.Workspace.SelectTab(2)
    stub.RunTimers()
    local got = fonts(ns, function() ns.Workspace.GeneralChanged() end)
    T.eq(got[win.crumb], P(S.group.text), "the page's group")
    T.eq(got[win.title], P(S.name.text), "its name")
    T.eq(got[win.subtitle], P(S.note.text), "its line")
    T.eq(got[win.status], P(K.small), "footer status")
    for i = 1, win.sections.shown do T.eq(got[win.sections.slots[i].text], P(S.tabs.text), "section " .. i) end
    T.eq(got[win.inputs.title], P(K.heading), "Live preview")
    T.eq(got[win.inputs.note], P(K.small), "the preview's note")
    for _, b in pairs(win.spine.buttons) do
        if b.placed then T.eq(got[b.text], P(K.text), "spine " .. b.kind .. " " .. b.id) end
    end
    for _, r in ipairs(win.spine.rows) do
        T.eq(r.h, P(r.kind == "head" and R.head or R.item), "spine row " .. r.id)
    end
    -- A slider's label and its bounds come from the kit.
    local seen = 0
    for _, row in ipairs(win.page.rows or {}) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and c.kind == "slider" and c.label then
                T.eq(got[c.label], P(K.text), "a slider's label")
                if c.hi then T.eq(got[c.hi], P(K.small), "a slider's upper bound") end
                seen = seen + 1
            end
        end
    end
    T.truthy(seen > 0, "the page shows a slider")
    ns.Workspace.Close()
end)

-- The screens and UI scales the window is checked at: the owner's, Daylight UI's other default,
-- and a 16:9 screen at 1.
local SCALES = { { 5120, 1440, 0.64 }, { 5120, 1440, 0.5333 }, { 1920, 1080, 1 } }

T.test("scale: at the smallest window nothing clips, at UI scales 0.64, 0.5333 and 1", function()
    local clip = require("chat_clip")
    for _, sc in ipairs(SCALES) do
        local label = "scale " .. sc[3]
        -- A letter about 0.45 of the label size wide, in UIParent's units (768 high).
        local K = nil
        local _, ns = load({ w = sc[1], h = sc[2], scale = sc[3],
            measure = stub.PixelMeasure(0.45 * 16 * 768 / sc[2], 14) })
        K = ns.Style.KIT
        ns.mod.db.instances = ns.mod.db.instances or {}
        ns.mod.db.instances.workspace = { w = 100, h = 100 }
        ns.Workspace.Open("player")
        local W = ns.Workspace
        local win = W.Window()
        local f = win.p.frame
        local s = ns.Layout.Scale(f)
        local function P(n) return ns.Layout.Px(n, s) end
        local needW, needH = W.Required(ns.mod.db.instances.workspace, s)
        T.eq(win.p.w .. "x" .. win.p.h, needW .. "x" .. needH, label .. ": drawn at its smallest")

        -- The page list's tallest accordion inside its panel, every group open in turn.
        local S, sp, pl = ns.WorkspaceSpine, win.spine, win.pl
        for _, g in ipairs(S.Shown(sp.items)) do
            local rows = S.Rows(sp.items, g.id, s)
            local last = rows[#rows]
            T.truthy(P(W.SPINE.top) + last.y + last.h <= pl.rail.h, label .. ": " .. g.label .. " open stays inside its panel")
        end

        -- The panels one under the other inside the window, the tags and the switch across the splash.
        T.truthy(pl.splash.y + pl.splash.h <= pl.strip.y and pl.strip.y + pl.strip.h <= pl.cards.y, label .. ": splash, strip, cards")
        T.truthy(pl.cards.y + pl.cards.h <= win.p.h - P(ns.Style.SHEET.foot), label .. ": above the foot")
        T.truthy(pl.splash.x + pl.splash.w < win.p.w, label .. ": inside the right edge")
        local unit = ns.Geometry.Px(f, 1)
        T.truthy(pl.splash.x + win.sheet:TagsPx(s) <= select(4, win.switch.frame:GetPoint(1)) / unit, label .. ": the switch clear of the tags")
        T.truthy(select(4, win.switch.frame:GetPoint(2)) / unit <= pl.splash.x + pl.splash.w, label .. ": and on the splash")

        -- The sections inside the strip, those with no room under More.
        local last = win.sections.slots[win.sections.shown + (#win.sections.hidden > 0 and 1 or 0)]
        T.truthy(select(4, last:GetPoint(1)) / ns.Geometry.Px(last:GetParent(), 1) + last.w <= pl.strip.w, label .. ": the sections inside the strip")
        T.eq(win.sections.slots[1].text:GetText(), "General", label .. ": the first section")

        -- No room beside the preview: its inputs stand in the box under Preview options.
        T.isnil(pl.aside, label .. ": no inputs beside it")
        T.truthy(win.options.button.frame:IsShown(), label .. ": Preview options")
        T.truthy(pl.cards.w >= ns.Controls.RowNeed(s) - 1, label .. ": a row at its least")
        local r = win.close.rect
        local point, _, _, _, cy = win.close.frame:GetPoint(1)
        T.truthy(r and r.h == P(ns.Style.SHELL.button.height), label .. ": the footer button at 059-J's height")
        T.eq(point, "BOTTOMRIGHT", label .. ": it hangs from the window's corner")
        T.truthy(cy >= 0 and cy / ns.Geometry.Px(f, 1) + r.h <= P(ns.Style.SHEET.foot), label .. ": inside the footer")
        -- The status line ends before the footer's leftmost part, on the page with every action.
        W.SelectTab(4)
        T.truthy(win.actions.follow.frame:IsShown() and win.actions.reset.frame:IsShown(), label .. ": both actions show")
        local left = win.actions.follow.frame
        local _, _, _, bx = left:GetPoint(1)
        local _, _, _, sx = win.status:GetPoint(1)
        T.truthy(sx + win.status:GetUnboundedStringWidth() < f:GetWidth() + bx - left:GetWidth(),
            label .. ": the footer's parts stay apart")
        ns.Workspace.Close()
    end
    unmeasured()
end)

T.test("scale: a grip drag measures no text and finds the same smallest size each frame", function()
    local _, ns = load()
    ns.Workspace.Open("party")
    local win = ns.Workspace.Window()
    local fonts, real = 0, ns.Render.Font
    ns.Render.Font = function(...)
        fonts = fonts + 1
        return real(...)
    end
    local s = ns.Layout.Scale(win.p.frame)
    local w0, h0 = ns.Workspace.Required({}, s)
    for _ = 1, 5 do
        local w, h = ns.Workspace.Required({}, s)
        T.eq(w .. "x" .. h, w0 .. "x" .. h0, "the same need")
    end
    ns.Render.Font = real
    T.eq(fonts, 0, "the smallest size sets no font: no tab strip to measure")
    ns.Workspace.Close()
end)

-- Last in the file: the stub is shared with every later file, and a text measure left here made
-- test_workspace's windows too wide when the two ran in one process (p3-settings-controls).
T.test("scale: the file leaves the stub's own text measure behind", function()
    T.isnil(stub.measure, "no test measure left on the stub")
end)
