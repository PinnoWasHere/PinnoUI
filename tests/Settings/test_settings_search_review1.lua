local stub = require("stub")

-- Find a setting (PenUltimateUI/Settings/WorkspaceSearch.lua) while its answers are being read: a pending Enter, a row
-- that changes, a window out of sight, long frames and a list that moves under the pointer
-- (docs/tasks/p3-settings-search.yaml, fix1).

local function open(id)
    local DUI, ns = stub.LoadPlugin({ module = true })
    ns.Workspace.Open(id or "general")
    local win = ns.Workspace.Window()
    return ns, win, win.search, DUI
end

-- Runs f's OnUpdate up to n times, dt s apart, and says how many ran.
local function frames(f, n, dt)
    for i = 1, n do
        local fn = f:GetScript("OnUpdate")
        if not fn then return i - 1 end
        fn(f, dt or 1 / 60)
    end
    return n
end

local function search(S, text)
    S.edit:SetFocus()
    S.edit:SetText(text)
    frames(S.driver, 3000)
end

local function key(S, name)
    S.edit:GetScript(name == "ENTER" and "OnEnterPressed" or "OnArrowPressed")(S.edit, name)
end

local function where(ns, row) return row.label .. " @ " .. ns.WorkspaceSearch.Where(row) end

local function found(ns, S, text)
    for _, row in ipairs(S.results) do if where(ns, row) == text then return row end end
end

-- The indexed row with that label and place, shown now or not.
local function indexed(ns, S, text)
    for _, row in ipairs(S.index.rows) do if where(ns, row) == text then return row end end
    error("no row " .. text)
end

-- Opens row's section and sets its control as a click there does.
local function put(ns, win, row, v)
    ns.Workspace.Pick(row.place.id)
    ns.Workspace.SelectTab(row.place.tab)
    win.page.rows[row.r].controls[row.c].o.set(v)
end

local function slotOf(S, row)
    for _, b in ipairs(S.slots) do if b:IsShown() and b.row == row then return b end end
end

local function script(b, name)
    local fn = b:GetScript(name)
    if fn then fn(b, "LeftButton") end
end

-- == 1: Enter before the pages are read ==

T.test("search fix: Enter before the pages are read gives the keyboard back at once and still opens the row", function()
    local _, win, S = open()
    S.edit:SetFocus()
    S.edit:SetText("target crest size")
    key(S, "ENTER")
    T.falsy(S.edit:HasFocus(), "the keyboard is the game's while it waits")
    T.eq(win.shown, "general")
    frames(S.driver, 3000)
    T.eq(win.shown, "target")
end)

T.test("search fix: a pending Enter ends with the search cleared, another page picked or the window closed", function()
    local ns, win, S = open()
    for what, act in pairs({
        cleared = ns.Workspace.Escape,
        picked = function() ns.Workspace.Pick("player") end,
        closed = function() ns.Workspace.Close(); ns.Workspace.Open() end,
    }) do
        ns.Workspace.Pick("general")
        S.index = ns.WorkspaceSearch.NewIndex(S.o.group)
        S.edit:SetFocus()
        S.edit:SetText("target crest size")
        key(S, "ENTER")
        T.truthy(S.entered, "fixture: pending")
        act()
        frames(S.driver, 3000)
        T.truthy(win.shown ~= "target", what)
        S.edit:SetFocus()
        frames(S.driver, 3000)
        T.truthy(win.shown ~= "target", what .. ", and the field used again")
        ns.Workspace.Close()
        ns.Workspace.Open()
    end
end)

-- == 2: a row being read again ==

T.test("search fix: a row a setting just hid is neither offered nor opened before it is read again", function()
    local ns, win, S = open()

    -- Five gradient colors, then two, set while no meter is up.
    local function count(n) ns.Meter.Set("main", "barStops", { count = n, colors = ns.Meter.DEFAULTS.barStops.colors }) end
    count(5)
    search(S, "meters color 5")
    local row = indexed(ns, S, "Color 5 @ Damage meters / Appearance / Colors")
    T.eq(S.results[1], row, "offered with five colors")
    S.edit:ClearFocus()
    ns.Workspace.Pick("general")

    count(2)
    S.edit:SetFocus()
    S.edit:SetText("meters color 5")
    for _, r in ipairs(S.results) do T.truthy(r ~= row, "offered on the old answer") end
    key(S, "ENTER")
    T.truthy(S.entered and not S.edit:HasFocus(), "it waits for the answer")
    frames(S.driver, 3000)
    T.truthy(row.off)
    T.truthy(not S.mark or S.mark:IsShown() or win.shown == "general", "no page opened without its mark")
end)

T.test("search fix: a change while results show takes its rows out at once, and a press on one opens nothing", function()
    local ns, win, S = open()
    search(S, "bloom")
    local l
    for _, x in ipairs(S.index.live) do if x.row and x.row.label == "Show interrupts" and x.row.place.id == "player" then l = x break end end
    S.edit:SetText(l.row.label)
    local b = slotOf(S, l.row)
    T.truthy(b, "fixture: in view")

    -- Hidden with no word of it: the pick asks once more.
    l.o.hidden = function() return true end
    script(b, "OnMouseDown")
    script(b, "OnClick")
    T.eq(win.shown, "general")
    T.truthy(S.on, "the search stays")
    T.falsy(slotOf(S, l.row), "and the row is gone from it")

    l.o.hidden = function() return false end
    S:Changed()
    frames(S.driver, 3000)
    T.truthy(slotOf(S, l.row))
    S:Changed()
    T.falsy(slotOf(S, l.row), "out until it is read again")
    frames(S.driver, 3000)
    T.truthy(slotOf(S, l.row), "back")
end)

T.test("search fix: a change between the click in the field and the first letter counts too", function()
    local _, _, S = open()
    search(S, "bloom")
    local l
    for _, x in ipairs(S.index.live) do if x.row and x.row.off then l = x break end end
    S.edit:SetText("")
    T.truthy(S.edit:HasFocus() and not S.on)
    l.o.hidden = function() return false end
    S:Changed()
    S.edit:SetText(l.row.label)
    frames(S.driver, 3000)
    local offered
    for _, row in ipairs(S.results) do offered = offered or row == l.row end
    T.truthy(offered)
end)

T.test("search fix: the row the arrows moved to is still the pick after it was read again", function()
    local ns, _, S = open()
    search(S, "show interrupts")
    local l
    for _, x in ipairs(S.index.live) do if x.row and x.row == S.results[2] then l = x end end
    T.truthy(l, "fixture: the second result can change")
    for i, row in ipairs(S.results) do if row == l.row then for _ = 2, i do key(S, "DOWN") end end end
    T.eq(S.results[S.sel], l.row)
    S:Changed()
    frames(S.driver, 3000)
    T.eq(where(ns, S.results[S.sel]), where(ns, l.row))
end)

T.test("search fix: one row that raises leaves the rest readable", function()
    local _, _, S = open()
    search(S, "bloom")
    local bad, good
    for _, l in ipairs(S.index.live) do
        if l.row and not bad then bad = l elseif l.row and l.row.off then good = l end
    end
    bad.o.hidden = function() error("no answer") end
    good.o.hidden = function() return false end
    S:Changed()
    pcall(frames, S.driver, 3000)
    S.edit:SetText(good.row.label)
    local offered
    for _, row in ipairs(S.results) do
        offered = offered or row == good.row
        T.truthy(row ~= bad.row)
    end
    T.truthy(offered)
end)

-- == 3: out of sight and back ==

-- What the center shows, for one look at it whole.
local function center(win)
    return table.concat({ win.title:GetText(), tostring(win.switch.frame:IsVisible()), tostring(win.sections.frame:IsVisible()),
        tostring(win.actions.reset.frame:IsVisible()), tostring(win.page.child:IsVisible()),
        tostring(win.scroll:GetScrollChild() == win.page.child), win.scroll:GetVerticalScroll() }, " ")
end

T.test("search fix: the UI hidden and shown keeps the search as it was, and clearing it gives the page back whole", function()
    local ns, win, S = open("player")
    ns.Workspace.SelectTab(3)
    win.scroll:SetVerticalScroll(40)
    local whole = center(win)
    T.truthy(whole:find("true true true true true 40", 1, true), "fixture: " .. whole)
    search(S, "opacity")
    local n = #S.results
    for _ = 1, 30 do key(S, "DOWN") end
    local at = win.scroll:GetVerticalScroll()
    UIParent:Hide()
    T.falsy(S.edit:HasFocus(), "the keyboard is the game's")
    UIParent:Show()
    T.truthy(S.on and S.child:IsVisible(), "the results are still there")
    T.eq(S.edit:GetText(), "opacity")
    T.eq(#S.results, n)
    T.eq(S.sel, 31)
    T.eq(win.scroll:GetVerticalScroll(), at)
    ns.Workspace.Escape()
    T.eq(center(win), whole)
end)

T.test("search fix: a pending Enter outlives the UI hidden and shown", function()
    local _, win, S = open()
    S.edit:SetFocus()
    S.edit:SetText("target crest size")
    key(S, "ENTER")
    UIParent:Hide()
    UIParent:Show()
    frames(S.driver, 3000)
    T.eq(win.shown, "target")
end)

T.test("search fix: the game closing its windows (Alt+Z, a loss of control) clears the search and frees the keyboard", function()
    local ns, win, S = open("player")
    search(S, "opacity")
    win.esc:Hide()
    T.truthy(ns.Workspace.IsOpen() and win.sections.frame:IsShown() and not S.on)
    T.falsy(S.edit:HasFocus())
    win.esc:Hide()
    T.falsy(ns.Workspace.IsOpen())
end)

T.test("search fix: the window hidden and shown past Open has its page whole", function()
    local ns, win, S = open("player")
    ns.Workspace.SelectTab(3)
    win.scroll:SetVerticalScroll(40)
    local whole = center(win)
    search(S, "opacity")
    win.p.frame:Hide()
    T.falsy(S.on, "closed, the search is over")
    win.p.frame:Show()
    T.eq(center(win), whole)
end)

-- == 4: long frames ==

T.test("search fix: at 150 ms a frame and longer the pages are read and a pending Enter opens", function()
    for _, dt in ipairs({ 0.15, 0.4 }) do
        local _, win, S = open()
        S.edit:SetFocus()
        S.edit:SetText("target crest size")
        key(S, "ENTER")
        local n = frames(S.driver, 400, dt)
        T.truthy(n < 400 and not S.index:Busy(), dt .. ": still reading")
        T.eq(win.shown, "target")
    end
end)

T.test("search fix: a letter typed every frame does not stop the reading", function()
    local _, _, S = open()
    S.edit:SetFocus()
    local n = 0
    repeat
        n = n + 1
        S.edit:SetText(n % 2 == 0 and "bloom" or "bloo")
    until frames(S.driver, 1) == 0 or n > 4000
    T.truthy(n <= 4000)
    T.falsy(S.index:Busy())
end)

-- == 5: the tooltip the player would see ==

T.test("search fix: a disabled row is found by the reason it shows, not by the description it does not", function()
    local ns, _, S = open()
    search(S, "side-by-side row only")
    local shut
    for _, row in ipairs(S.results) do if row.place.id == "target" and row.label == "Gap between cast and power" then shut = row end end
    T.truthy(shut, "Target's Gap between cast and power")

    local row = found(ns, S, where(ns, shut))
    local l
    for _, x in ipairs(S.index.tips or {}) do if x.row == row then l = x end end
    T.truthy(l, "its tooltip is read again")
    l.o.disabled, l.o.desc = function() return false end, "Turns the zebra round"
    S:Changed()
    for _, r in ipairs(S.results) do T.truthy(r ~= row, "no match on the old tooltip") end
    frames(S.driver, 3000)
    for _, r in ipairs(S.results) do T.truthy(r ~= row, "enabled, the reason is gone") end
    S.edit:SetText("zebra")
    T.eq(S.results[1], row, "and the description is there")
    S.edit:SetText("gap between cast target")
    S:Changed()
    T.eq(S.results[1], row, "a changing tooltip does not take away a row found by its name")
end)

T.test("search fix: the tooltip searched is the one a hover shows", function()
    local ns = open()
    local C = ns.Controls
    local o = { desc = "live words", reason = function() return "why not" end, disabled = function() return false end }
    T.eq(C.TipText(o), "live words")
    o.disabled = function() return true end
    T.eq(C.TipText(o), "why not")
    o.reason = nil
    T.eq(C.TipText(o), nil)
    o.disabled, o.desc = nil, function() return "" end
    T.eq(C.TipText(o), nil)
end)

-- == 6 and 7: a list that moves, a place that changes ==

T.test("search fix: a press opens the row it was on when the list moves before the release", function()
    local ns, win, S = open()
    search(S, "border opacity")
    local row, other = S.results[1], nil
    for _, r in ipairs(S.results) do if r.place.id ~= row.place.id then other = r break end end
    local b = slotOf(S, row)
    script(b, "OnMouseDown")
    table.insert(S.results, 1, other)
    S:Fill()
    T.eq(b.row, other, "fixture: the button shows another row")
    script(b, "OnClick")
    T.eq(win.shown, row.place.id)
    T.eq(ns.Workspace.Tab(), row.place.tab)
end)

T.test("search fix: a result says its card's title, without the note under it", function()
    local ns, win, S = open()
    search(S, "threat look nameplates")
    local look
    for _, row in ipairs(S.results) do if row.place.id == "plates" and row.label == "Threat look" then look = row break end end
    T.truthy(look, "fixture")
    local b = slotOf(S, look)
    local before = b.where:GetText()
    T.truthy(before:find("In a group", 1, true) and not before:find("solo", 1, true), before)
    put(ns, win, look, "all")
    search(S, "threat look nameplates")
    b = slotOf(S, look)
    T.truthy(b, "in view")
    T.eq(b.where:GetText(), ns.WorkspaceSearch.Where(look))
    T.eq(b.where:GetText(), before, "the note changed, the title did not")
end)

-- == 8: card notes ==

T.test("search fix: a card's title is searched and the note in it is not", function()
    local _, _, S = open()
    search(S, "changes wait for combat")
    for _, row in ipairs(S.results) do T.truthy(row.place.id ~= "raid", row.label) end
    S.edit:SetText("raid tile size")
    local sized
    for _, row in ipairs(S.results) do sized = sized or row.place.card == "Tile size" end
    T.truthy(sized)
end)
