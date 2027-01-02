local stub = require("stub")

-- Find a setting (PenUltimateUI/Settings/WorkspaceSearch.lua; docs/tasks/p3-settings-search.yaml): typing, the
-- results, the jump and its mark, and who holds the keyboard. That every page's rows are in the index is
-- test_settings_search_rows.lua.

local function open(id, motion)
    local DUI, ns = stub.LoadPlugin({ module = true })
    if motion ~= nil then DUI.API.MotionOn = function() return motion end end
    ns.Workspace.Open(id or "general")
    local win = ns.Workspace.Window()
    return ns, win, win.search, DUI
end

-- Runs f's OnUpdate n times, dt s apart, while it has one.
local function frames(f, n, dt)
    for _ = 1, n do
        local fn = f:GetScript("OnUpdate")
        if not fn then return end
        fn(f, dt or 1 / 60)
    end
end

-- Types text in the field and lets every page be read.
local function search(S, text)
    S.edit:SetFocus()
    S.edit:SetText(text)
    frames(S.driver, 2000)
end

local function key(S, name)
    local script = name == "ENTER" and "OnEnterPressed" or name == "ESCAPE" and "OnEscapePressed" or "OnArrowPressed"
    S.edit:GetScript(script)(S.edit, name)
end

local function where(ns, row) return row.label .. " @ " .. ns.WorkspaceSearch.Where(row) end

local function has(ns, S, text)
    for _, row in ipairs(S.results) do if where(ns, row) == text then return row end end
end

T.test("search: results take the page's place and clearing brings it back", function()
    local ns, win, S = open("player")
    ns.Workspace.SelectTab(2)
    win.scroll:SetVerticalScroll(40)
    local page, specimen = win.page, win.specimen
    search(S, "bloom")
    T.eq(win.title:GetText(), "Player frame", "the page of the preview keeps its name")
    T.truthy(win.counter.frame:IsShown(), "the count in the strip")
    T.eq(S.count:GetText(), #S.results .. " matching settings")
    T.eq(win.scroll:GetScrollChild(), S.child)
    T.falsy(win.sections.frame:IsShown(), "no sections")
    T.eq(win.specimen, specimen, "the preview stays")
    S.edit:SetText("")
    T.eq(win.title:GetText(), "Player frame")
    T.eq(win.page, page)
    T.eq(win.scroll:GetScrollChild(), page.child)
    T.eq(win.scroll:GetVerticalScroll(), 40, "where it was scrolled")
    T.eq(ns.Workspace.Tab(), 2)
    T.truthy(page.child:IsShown() and win.sections.frame:IsShown() and win.switch.frame:IsShown())
end)

T.test("search: the words on the damage meter find their colors", function()
    local ns, _, S = open()
    ns.Meter.Set("main", "headerStyle", "readout")
    local at = " @ Damage meters / Appearance / "
    for typed, row in pairs({ ["your total"] = "Your total label color" .. at .. "Your total",
        ["group share"] = "Group share label color" .. at .. "Group share",
        ["line break"] = "Line under totals color" .. at .. "Line under the totals",
        ["header line"] = "Header line color" .. at .. "Header line",
        ["current"] = "Current / Overall color" .. at .. "Header texts",
        ["combat time"] = "Fight clock color" .. at .. "Header texts" }) do
        search(S, typed)
        T.truthy(has(ns, S, row), typed .. " finds " .. row)
    end
end)

T.test("search: words are found in any order, by place, tooltip and a like word", function()
    local ns, _, S = open()
    search(S, "opacity")
    local n = #S.results
    T.truthy(n > 100)
    S.edit:SetText("transp")
    T.eq(#S.results, n, "a started like word finds the same rows")
    S.edit:SetText("softness BLOOM target")
    T.eq(where(ns, S.results[1]), "Bloom softness @ Target frame / Appearance / V2 bloom")
    S.edit:SetText("comic look")
    T.truthy(has(ns, S, "PenUltimate UI windows @ Windows"), "a page's switch, by its tooltip")
    S.edit:SetText("target width")
    for _, row in ipairs(S.results) do
        T.truthy((row.low .. row.place.low .. (row.desc or "")):find("target", 1, true), where(ns, row))
    end
    S.edit:SetText("qqqq")
    T.eq(S.count:GetText(), "No matching settings")
end)

T.test("search: a row that is hidden now is left out, a disabled one is offered", function()
    local ns, _, S = open()
    search(S, "gradient color 5")
    local id
    for _, l in ipairs(S.index.live) do
        if l.o and l.o.hidden and l.row.place.id == "meters" and l.row.off then id = l.row break end
    end
    T.truthy(id, "the meter hides colors past its gradient's count")
    S.edit:SetText(id.label)
    for _, row in ipairs(S.results) do T.truthy(row ~= id, "not offered") end
    for _, l in ipairs(S.index.live) do
        if l.row == id then l.o.hidden = function() return false end end
    end
    S:Changed()
    frames(S.driver, 200)
    local offered
    for _, row in ipairs(S.results) do offered = offered or row == id end
    T.truthy(offered, "offered once it shows, while the search is open")
    S.edit:SetText("custom bloom color")
    T.truthy(has(ns, S, "Custom bloom color @ Player frame / Appearance / V2 bloom"), "off until its source is Custom")
end)

T.test("search: Enter opens the row's section, scrolls to it and marks it; the mark fades", function()
    local ns, win, S = open()
    search(S, "target bloom softness")
    local row = S.results[1]
    key(S, "ENTER")
    T.eq(win.shown, "target")
    T.eq(ns.Workspace.Tab(), row.place.tab)
    T.falsy(S.edit:HasFocus() or S.on)
    T.eq(S.edit:GetText(), "")
    local c = win.page.rows[row.r].controls[row.c]
    T.eq(T.label(c), "Bloom softness (px)")
    local at = win.scroll:GetVerticalScroll() / ns.Geometry.Px(win.page.child, 1)
    T.truthy(c.rowTop >= at and c.rowTop + c.rowH <= at + win.areaH, "the row is in view")
    T.truthy(S.mark:IsShown() and S.mark:GetParent() == win.page.child)
    frames(S.mark, 60)
    T.eq(S.mark:GetAlpha(), 1, "held")
    frames(S.mark, 60)
    T.truthy(S.mark:GetAlpha() < 1, "fading")
    frames(S.mark, 60)
    T.falsy(S.mark:IsShown())
    T.eq(ns.Layout.Peek(ns.Workspace.KEY).module, "target", "the page is remembered, as a spine click's is")
end)

T.test("search: Enter pressed before the pages are read waits for the best row", function()
    local _, win, S = open()
    S.edit:SetFocus()
    S.edit:SetText("target bloom softness")
    key(S, "ENTER")
    T.eq(win.shown, "general")
    frames(S.driver, 2000)
    T.eq(win.shown, "target")
end)

T.test("search: arrows move the pick, a click opens a result, on the page already open too", function()
    local ns, win, S = open("player")
    search(S, "opacity")
    for _ = 1, 30 do key(S, "DOWN") end
    T.eq(S.sel, 31)
    local at = win.scroll:GetVerticalScroll() / ns.Geometry.Px(S.child, 1)
    local y = S:RowTop(31)
    T.truthy(y >= at and y + S.h <= at + S.viewH, "the pick is in view")
    T.truthy(#S.slots <= S.cols * (S.viewH / S.pitch + 2), "only the rows in view are made")
    key(S, "UP")
    T.eq(S.sel, 30)
    S.edit:SetText("player scale")
    local b
    for _, slot in ipairs(S.slots) do if slot:IsShown() and slot.row.place.id == "player" then b = slot break end end
    local row = b.row
    b:GetScript("OnClick")(b)
    T.eq(win.shown, "player")
    T.eq(ns.Workspace.Tab(), row.place.tab)
    T.truthy(S.mark:IsShown())
end)

T.test("search: a page's own switch is found and marked", function()
    local _, win, S = open()
    search(S, "penultimate ui raid")
    T.eq(S.results[1].label, "PenUltimate UI raid")
    key(S, "ENTER")
    T.eq(win.shown, "raid")
    T.eq(S.mark:GetParent(), win.switch.frame)
end)

T.test("search: Escape clears it, the next closes the window", function()
    local ns, win, S = open()
    search(S, "bloom")
    key(S, "ESCAPE")
    T.truthy(ns.Workspace.IsOpen())
    T.falsy(S.on or S.edit:HasFocus())
    T.eq(win.title:GetText(), "Global appearance")
    S.edit:SetFocus()
    key(S, "ESCAPE")
    T.falsy(ns.Workspace.IsOpen())
    ns.Workspace.Open()
    search(S, "bloom")
    S.edit:ClearFocus()
    ns.Workspace.Escape()
    T.truthy(ns.Workspace.IsOpen() and not S.on, "with the keyboard given back too")
    ns.Workspace.Escape()
    T.falsy(ns.Workspace.IsOpen())
end)

T.test("search: a click elsewhere, a fight and the window closing take the keyboard back", function()
    local ns, _, S = open()
    local heard = S.watch:GetScript("OnEvent")
    search(S, "bloom")
    S.box.IsMouseOver = function() return true end
    heard(S.watch, "GLOBAL_MOUSE_DOWN")
    T.truthy(S.edit:HasFocus(), "a click in the field keeps it")
    S.box.IsMouseOver = function() return false end
    heard(S.watch, "GLOBAL_MOUSE_DOWN")
    T.falsy(S.edit:HasFocus())
    T.truthy(S.on, "the results stay")
    S.edit:SetFocus()
    heard(S.watch, "PLAYER_REGEN_DISABLED")
    T.falsy(S.edit:HasFocus())
    S.edit:SetFocus()
    ns.Workspace.Close()
    T.falsy(S.edit:HasFocus())
    T.falsy(S.on or S.driver:GetScript("OnUpdate"), "a closed window searches and reads nothing")
    ns.Workspace.Open()
    T.eq(S.edit:GetText(), "")
    T.falsy(S.on)
end)

T.test("search: a page picked in the spine ends it", function()
    local ns, win, S = open("player")
    search(S, "bloom")
    ns.Workspace.Pick("player")
    T.falsy(S.on)
    T.eq(win.title:GetText(), "Player frame")
    search(S, "bloom")
    ns.Workspace.Pick("raid")
    T.eq(win.title:GetText(), "Raid")
    T.eq(win.scroll:GetScrollChild(), win.page.child)
end)

T.test("search: the Inset Sweep opens in 220 ms and closes in 160 in the class color, at once with motion off", function()
    local ns, _, S = open(nil, true)
    local q = S.sweep
    S.edit:SetFocus()
    frames(q.driver, 1, 0.21)
    T.truthy(q.k < 1 and q.k > 0.9 and q.clip:IsShown())
    frames(q.driver, 1, 0.02)
    T.eq(q.k, 1)
    T.falsy(q.driver:GetScript("OnUpdate"))
    local r, g, b = q.view.jk.rimT:GetVertexColor()
    local acc = ns.Style.Accent()
    T.near(r, acc[1], 0.01) T.near(g, acc[2], 0.01) T.near(b, acc[3], 0.01)
    S.edit:ClearFocus()
    frames(q.driver, 1, 0.15)
    T.truthy(q.k > 0)
    frames(q.driver, 1, 0.02)
    T.eq(q.k, 0)
    T.falsy(q.clip:IsShown())

    local _, _, still = open(nil, false)
    still.edit:SetFocus()
    T.eq(still.sweep.k, 1)
    T.falsy(still.sweep.driver:GetScript("OnUpdate"))
end)

T.test("search: a typed letter's frame reads for a fraction of a ms, unless the frame is a long one", function()
    local ns, _, S = open()
    S.edit:SetFocus()
    local given, step = nil, S.index.Step
    S.index.Step = function(self, ms) given = ms return step(self, ms) end
    S.edit:SetText("b")
    frames(S.driver, 1)
    T.truthy(given < 0.5, tostring(given))
    frames(S.driver, 1)
    T.truthy(given >= ns.WorkspaceSearch.BUDGET)
    S.edit:SetText("bl")
    frames(S.driver, 1, 0.15)
    T.truthy(given > 20, tostring(given))
end)

T.test("search: no preview is made ahead while the player searches", function()
    local ns, win, S = open()
    win.world.ready = true
    local function made()
        local n = 0
        for _ in pairs(win.fits) do n = n + 1 end
        return n
    end
    S.edit:SetFocus()
    local before = made()
    T.truthy(ns.Workspace.StepAhead(), "asked again later")
    T.eq(made(), before)
    S.edit:ClearFocus()
    ns.Workspace.StepAhead()
    T.truthy(made() > before, "made once the field lets go")
end)

T.test("search: color typed the British way finds the same rows", function()
    local _, _, S = open()
    search(S, "bloom color")
    local n = #S.results
    S.edit:SetText("bloom colour")
    T.truthy(n > 0)
    T.eq(#S.results, n)
end)
