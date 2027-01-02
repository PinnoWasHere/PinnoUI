local stub = require("stub")

-- The Reference Spine (docs/tasks/p3-settings-spine.yaml; Study 059-J): the groups and what is
-- hidden, the accordion's state, the marker's 320 ms Elastic glide and its retargets, motion
-- off, the selection staying inside the window, keys and focus, every page reachable with the
-- same tabs, controls and values, the saved selection, the accent, and the spine's frame costs.

-- Retail has no druid form bars, no flight timer and no PvP frames of ours, so no page for them. It alone has boss frames.
local RETAIL = os.getenv("PENULTIMATEUI_GAME") == "retail"
local GONE = RETAIL and 2 or 0

local function pages(list)
    return RETAIL and (list:gsub(" druidbars", ""):gsub(" flight", ""):gsub(" arena", " boss")) or list
end

local function player()
    return { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- PenUltimate UI after login at 5120 x 1440 and UI scale o.scale (0.64), the Player and Target
-- listed, Daylight UI's motion on unless o.motion is false.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(o.w or 5120, o.h or 1440, o.scale or 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.mod.db.target.enabled = true
    -- o.liveMotion keeps Daylight UI's own motion setting (general.motion).
    if not o.liveMotion then ns.API.MotionOn = function() return o.motion ~= false end end
    if o.module then
        ns.mod.db.instances = ns.mod.db.instances or {}
        ns.mod.db.instances.workspace = { module = o.module }
    end
    -- o.gated lists the Player and Target only while they are on, as a page whose Daylight UI
    -- module is missing is listed (Workspace.AddModule available). Shipped, every built module
    -- is listed whether on or off (D15 Q4); the gate exercises the relist alone.
    if o.gated then
        local i, defs = 1, nil
        while not defs do
            local name, v = debug.getupvalue(ns.Workspace.Label, i)
            if not name then break end
            if name == "modules" then defs = v end
            i = i + 1
        end
        for _, id in ipairs({ "player", "target" }) do
            defs[id].available = function() return ns.IsOn("enabled") and ns.IsOn(id .. ".enabled") end
        end
    end
    return DUI, ns
end

local function spineOf(ns) return ns.Workspace.Window().spine end
local function drive(sp, ms)
    local fn = sp.driver:GetScript("OnUpdate")
    if fn then fn(sp.driver, ms / 1000) end
end
local function gliding(sp) return sp.driver:GetScript("OnUpdate") ~= nil end
local function span(t) return t and (t[1] .. ".." .. t[2]) or "nil" end
local function rowsText(sp)
    local out = {}
    for _, r in ipairs(sp.rows) do out[#out + 1] = (r.kind == "head" and "#" or "") .. r.id end
    return table.concat(out, " ")
end

-- A table as text, keys sorted, for comparing two values by content.
local function dump(v, seen)
    if type(v) ~= "table" then return type(v) == "number" and ("%.6f"):format(v) or tostring(v) end
    seen = seen or {}
    if seen[v] then return "<cycle>" end
    seen[v] = true
    local keys = {}
    for k in next, v do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k], seen) end
    seen[v] = nil
    return "{" .. table.concat(out, ",") .. "}"
end

-- == Groups ==

T.test("spine: 059-J's groups in order, unbuilt destinations and an empty group hidden", function()
    local _, ns = load()
    ns.Workspace.Open("general")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    local heads = {}
    for _, g in ipairs(S.Shown(sp.items)) do heads[#heads + 1] = g.label end
    T.eq(table.concat(heads, ", "), "General, Unit frames, Combat, Buffs & Auras, Info & Chat, Quests, Windows",
        "in 059-J's order")
    local listed = {}
    for _, id in ipairs(ns.Workspace.Listed()) do listed[id] = true end
    for id, name in pairs(S.UNBUILT) do
        T.falsy(listed[id], name .. " has no page: no row")
    end
    -- Every module registered today is placed by the table, none by the fallback.
    for _, id in ipairs(ns.Workspace.Listed()) do
        local _, place = S.GroupOf(id)
        T.truthy(place ~= math.huge, id .. " is in Spine.GROUPS")
    end
    T.eq(table.concat(ns.Workspace.Listed(), " "),
        pages("general profiles life allunits player target targettarget focus focustarget pet arena party raid healermana portraits totems druidbars actionbars cooldowns plates personal procs combattext buffs minimap databar datatexts xp meters"
        .. " threat chat tooltips banners loot flight afk questtracker questjournal character bags npc auction windows"), "spine order")
    ns.Workspace.Close()
end)

T.test("spine: a module that is not listed (Player off) has no row; its group keeps the rest", function()
    local _, ns = load({ gated = true })
    ns.mod.db.player.enabled = false
    ns.Workspace.Open("target")
    local sp = spineOf(ns)
    T.falsy(rowsText(sp):find(" player ", 1, true), rowsText(sp))
    T.truthy(rowsText(sp):find("#units allunits target", 1, true), "Target follows what all of them share")
    ns.Workspace.Close()
end)

-- == Accordion ==

T.test("spine: one group open at a time; the marker sits on a closed group's head", function()
    local _, ns = load()
    ns.Workspace.Open("threat")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    T.eq(sp.open, "info", "the selected module's group opens")
    T.eq(rowsText(sp), pages("#general #units #combat #auras #info minimap databar datatexts xp meters threat chat tooltips banners loot flight afk #quests #windows"))
    local active = sp.rows[S.ActiveRow(sp.rows, sp.current, sp.open)]
    T.eq(active.kind .. ":" .. active.id, "item:threat")

    S.Click(sp, "head", "units")
    T.eq(sp.open, "units", "another group opens and the first closes")
    T.eq(rowsText(sp), pages("#general #units allunits player target targettarget focus focustarget pet arena party raid healermana portraits totems druidbars #combat"
        .. " #auras #info #quests #windows"))
    active = sp.rows[S.ActiveRow(sp.rows, sp.current, sp.open)]
    T.eq(active.kind .. ":" .. active.id, "head:info", "the marker on the closed group's head")
    T.eq(sp.current, "threat", "opening a group selects nothing")
    T.eq(ns.Workspace.Window().title:GetText(), "Threat", "the page stays")

    S.Click(sp, "head", "units")
    T.isnil(sp.open, "a click on the open head closes it")
    T.eq(rowsText(sp), "#general #units #combat #auras #info #quests #windows")

    S.Click(sp, "head", "auras")
    S.Click(sp, "item", "buffs")
    T.eq(sp.current, "buffs")
    T.eq(sp.open, "auras")
    T.eq(ns.Workspace.Window().title:GetText(), "Buffs")
    ns.Workspace.Close()
end)

-- == Marker motion ==

T.test("spine: the marker glides 320 ms on Construct.Elastic and stops its driver at the target", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    T.falsy(gliding(sp), "opening draws the marker at its target")
    local from = { sp.drawn[1], sp.drawn[2] }
    ns.Workspace.Pick("pet")
    local to = { sp.target[1], sp.target[2] }
    T.truthy(gliding(sp), "a pick starts a glide")
    T.eq(sp.motion.duration, 320)
    drive(sp, 100)
    local a, b = ns.Construct.ElasticSnap(100, from, to, 320)
    T.eq(span(sp.drawn), a .. ".." .. b, "the span at 100 ms is Construct.Elastic's")
    drive(sp, 219)
    T.truthy(gliding(sp), "still gliding at 319 ms")
    drive(sp, 1)
    T.eq(span(sp.drawn), span(to), "at the target at 320 ms")
    T.falsy(gliding(sp), "the driver stops")
    ns.Workspace.Close()
end)

T.test("spine: rapid picks retarget from the drawn span, never from a row, one draw per frame", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp = spineOf(ns)
    ns.Workspace.Pick("raid")
    drive(sp, 60)
    local mid = { sp.drawn[1], sp.drawn[2] }
    ns.Workspace.Pick("target")
    T.eq(span(sp.motion.from), span(mid), "the new glide starts where the marker is drawn")
    T.eq(span(sp.drawn), span(mid), "no jump on the retarget")
    drive(sp, 30)
    mid = { sp.drawn[1], sp.drawn[2] }
    ns.WorkspaceSpine.Click(sp, "head", "units")
    T.eq(span(sp.motion.from), span(mid), "closing the group mid-glide retargets from the drawn span too")
    local extra = {}
    for f = 1, 30 do
        local before, was = sp.draws, gliding(sp)
        drive(sp, 16)
        local want = was and 1 or 0
        if sp.draws - before ~= want then extra[#extra + 1] = ("frame %d: %d draws"):format(f, sp.draws - before) end
    end
    T.eq(table.concat(extra, ", "), "", "one marker draw per gliding frame, none after")
    T.falsy(gliding(sp))
    local head = sp.rows[ns.WorkspaceSpine.ActiveRow(sp.rows, sp.current, sp.open)]
    T.eq(head.kind .. ":" .. head.id, "head:units")
    T.eq(span(sp.drawn), span(ns.WorkspaceSpine.SpanOf(head, ns.Layout.Scale(ns.Workspace.Window().p.frame))))

    -- The same target again keeps the glide under way.
    ns.Workspace.Pick("focus")
    drive(sp, 50)
    local motion = sp.motion
    ns.WorkspaceSpine.Retarget(sp)
    T.truthy(sp.motion == motion, "an unchanged target does not restart")
    ns.Workspace.Close()
end)

T.test("spine: with Daylight UI's motion off the marker is at its target at once", function()
    local _, ns = load({ motion = false })
    ns.Workspace.Open("player")
    local sp = spineOf(ns)
    ns.Workspace.Pick("chat")
    T.falsy(gliding(sp), "no driver")
    T.eq(span(sp.drawn), span(sp.target), "drawn at the target")
    ns.WorkspaceSpine.Click(sp, "head", "units")
    T.falsy(gliding(sp))
    T.eq(span(sp.drawn), span(sp.target))
    T.eq(ns.WorkspaceSpine.Duration(function() return false end), 0)
    T.eq(ns.WorkspaceSpine.Duration(function() return true end), 320)
    ns.Workspace.Close()
end)

T.test("spine: hiding the window mid-glide ends the glide at the target", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp = spineOf(ns)
    ns.Workspace.Pick("raid")
    drive(sp, 40)
    ns.Workspace.Close()
    T.falsy(gliding(sp), "nothing runs while closed")
    T.eq(span(sp.drawn), span(sp.target))
end)

-- == Selection visible ==

-- Every row of every accordion state inside the window: under the brand, above the footer.
local function allInside(ns, label)
    local W, S = ns.Workspace, ns.WorkspaceSpine
    local win = W.Window()
    local sp, f = win.spine, win.p.frame
    local s = ns.Layout.Scale(f)
    local rail = win.pl.rail
    local top, bottom = rail.y + ns.Layout.Px(W.SPINE.top, s), rail.y + rail.h
    for _, g in ipairs(S.Shown(sp.items)) do
        local rows = S.Rows(sp.items, g.id, s)
        local last = rows[#rows]
        T.truthy(top + last.y + last.h <= bottom, ("%s, %s open: the last row ends at %d, the panel at %d")
            :format(label, g.label, top + last.y + last.h, bottom))
    end
end

T.test("spine: every row stays inside the window at its smallest size, every group open, at three scales", function()
    for _, scale in ipairs({ 0.64, 0.5333, 1 }) do
        local _, ns = load({ scale = scale, w = scale == 1 and 1920 or 5120, h = scale == 1 and 1080 or 1440 })
        ns.Workspace.Open("player")
        local win = ns.Workspace.Window()
        local st = ns.mod.db.instances.workspace
        st.w, st.h = 100, 100
        ns.Workspace.Layout()
        local s = ns.Layout.Scale(win.p.frame)
        local needW, needH = ns.Workspace.Required(st, s)
        T.eq(win.p.w .. "x" .. win.p.h, needW .. "x" .. needH, "drawn at its smallest")
        allInside(ns, "scale " .. scale)
        ns.Workspace.Close()
    end
end)

T.test("spine: scrolling the controls and dragging the grip leave the rows and the marker in place", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    local sp, S = win.spine, ns.WorkspaceSpine
    local rows, drawn = rowsText(sp), span(sp.drawn)
    win.scroll:GetScript("OnMouseWheel")(win.scroll, -1)
    win.scroll:GetScript("OnMouseWheel")(win.scroll, -1)
    T.eq(span(sp.drawn), drawn, "the center scrolls; the marker stays")

    -- A held grip lays out live each frame; the spine is not laid out again.
    local reflows, reflow = 0, S.Reflow
    S.Reflow = function(...) reflows = reflows + 1; return reflow(...) end
    _G.IsMouseButtonDown = function() return true end
    stub.cursorPos = { 500, 500 }
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    for i = 1, 20 do
        stub.cursorPos = { 500 + i * 3, 500 - i * 3 }
        win.grip:GetScript("OnUpdate")(win.grip, 1 / 60)
    end
    T.eq(reflows, 0, "no spine layout while the grip is held")
    _G.IsMouseButtonDown = function() return false end
    win.grip:GetScript("OnMouseUp")(win.grip, "LeftButton")
    S.Reflow = reflow
    T.eq(rowsText(sp), rows)
    T.eq(span(sp.drawn), drawn, "the marker where it was after the release")
    allInside(ns, "after a resize")
    ns.Workspace.Close()
end)

-- == Keys and focus ==

T.test("spine: a click takes the keys; arrows, Enter, Left and Right move and open; focus never strands", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    T.falsy(sp.keys:IsKeyboardEnabled(), "no keys until the spine is clicked: movement keys reach the game")
    S.Click(sp, "item", "target")
    T.truthy(sp.keys:IsKeyboardEnabled(), "keys on after a click")
    T.truthy(sp.keys:GetPropagateKeyboardInput(), "passing every key on until one is used")
    T.eq(sp.focus.kind .. ":" .. sp.focus.id, "item:target")
    T.falsy(sp.focusVisible, "no focus line after a click")

    local key = sp.keys:GetScript("OnKeyDown")
    key(sp.keys, "DOWN")
    T.eq(sp.focus.id, "targettarget")
    T.truthy(sp.focusVisible, "a key shows the focus line")
    T.falsy(sp.keys:GetPropagateKeyboardInput(), "a used key does not reach the game")
    sp.keys:GetScript("OnKeyUp")(sp.keys, "DOWN")
    T.truthy(sp.keys:GetPropagateKeyboardInput(), "passing keys on again after the key is up")
    key(sp.keys, "W")
    T.truthy(sp.keys:GetPropagateKeyboardInput(), "an unused key goes to the game")

    key(sp.keys, "ENTER")
    T.eq(sp.current, "targettarget", "Enter selects")
    T.eq(ns.Workspace.Window().title:GetText(), "Target of target")

    key(sp.keys, "LEFT")
    T.eq(sp.focus.kind .. ":" .. sp.focus.id, "head:units", "Left goes to the group's head")
    key(sp.keys, "LEFT")
    T.isnil(sp.open, "Left on an open head closes it")
    T.eq(sp.focus.kind .. ":" .. sp.focus.id, "head:units", "focus stays on the head")
    key(sp.keys, "RIGHT")
    T.eq(sp.open, "units", "Right opens")
    key(sp.keys, "RIGHT")
    T.eq(sp.focus.kind .. ":" .. sp.focus.id, "item:allunits", "Right again goes to the first row")

    key(sp.keys, "END")
    T.eq(sp.focus.kind .. ":" .. sp.focus.id, "head:windows")
    key(sp.keys, "SPACE")
    T.eq(sp.open, "windows", "Space opens a head")
    key(sp.keys, "HOME")
    T.eq(sp.focus.kind .. ":" .. sp.focus.id, "head:general")

    -- A group closed by the mouse while a row in it has focus: focus moves to its head.
    S.Click(sp, "item", "windows")
    S.Click(sp, "head", "windows")
    T.eq(sp.focus.kind .. ":" .. sp.focus.id, "head:windows")
    sp.focus = { kind = "item", id = "minimap" }
    S.Reflow(sp)
    T.eq(sp.focus.kind .. ":" .. sp.focus.id, "head:info", "focus on a hidden row moves to its head")
    T.truthy(S.FocusRow(sp), "the focused row is drawn")
    ns.Workspace.Close()
end)

T.test("spine: Escape closes an open list and keeps focus, then closes the window", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    S.Click(sp, "item", "player")
    local key = sp.keys:GetScript("OnKeyDown")
    key(sp.keys, "DOWN")
    local open = true
    local shown, close = ns.Controls.PopupShown, ns.Controls.ClosePopup
    ns.Controls.PopupShown = function() return open end
    ns.Controls.ClosePopup = function() open = false end
    key(sp.keys, "ESCAPE")
    T.falsy(open, "the list closes")
    T.truthy(sp.engaged, "the spine keeps the keys")
    T.eq(sp.focus.kind .. ":" .. sp.focus.id, "item:target", "and its focus")
    T.falsy(sp.keys:GetPropagateKeyboardInput(), "that Escape does not open the game menu")
    sp.keys:GetScript("OnKeyUp")(sp.keys, "ESCAPE")
    ns.Controls.PopupShown, ns.Controls.ClosePopup = shown, close
    key(sp.keys, "ESCAPE")
    T.falsy(ns.Workspace.IsOpen(), "a second Escape closes the window (D13)")
    T.falsy(sp.keys:GetPropagateKeyboardInput(), "and does not reach the game menu")
    T.falsy(sp.engaged, "it lets go")
    T.falsy(sp.keys:IsKeyboardEnabled(), "every key goes to the game")
    T.eq(sp.focus.id, "target", "the focus is remembered")
    ns.Workspace.Open()
    S.Click(sp, "item", "target")
    T.truthy(sp.keys:IsKeyboardEnabled(), "a click takes them again")
    ns.Workspace.Close()
    T.falsy(sp.engaged, "closing the window lets go")
    T.falsy(sp.keys:IsKeyboardEnabled())
end)

T.test("spine: a click elsewhere lets the keys go", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    S.Click(sp, "item", "player")
    sp.keys:GetScript("OnEvent")(sp.keys, "GLOBAL_MOUSE_DOWN", "LeftButton")
    T.falsy(sp.engaged, "the pointer was over no row")
    S.Click(sp, "item", "player")
    sp.buttons["item:player"].__over = true
    sp.keys:GetScript("OnEvent")(sp.keys, "GLOBAL_MOUSE_DOWN", "LeftButton")
    T.truthy(sp.engaged, "a click on a row keeps them")
    sp.buttons["item:player"].__over = nil
    ns.Workspace.Close()
end)

T.test("spine: in a fight every key goes to the game; the keys come back after it", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    S.Click(sp, "item", "player")
    T.truthy(sp.keys:IsKeyboardEnabled())
    sp.keys:GetScript("OnEvent")(sp.keys, "PLAYER_REGEN_DISABLED")
    stub.combat = true
    T.falsy(sp.keys:IsKeyboardEnabled(), "dropped as the fight starts")
    T.truthy(sp.keys:GetPropagateKeyboardInput(), "passing keys on")
    local ok, err = pcall(sp.keys:GetScript("OnKeyDown"), sp.keys, "DOWN")
    T.truthy(ok, tostring(err))
    T.eq(sp.focus.id, "player", "a key in a fight moves nothing")
    S.Click(sp, "item", "target")
    T.falsy(sp.keys:IsKeyboardEnabled(), "a click in a fight does not turn keys on")
    stub.combat = false
    sp.keys:GetScript("OnEvent")(sp.keys, "PLAYER_REGEN_ENABLED")
    T.truthy(sp.keys:IsKeyboardEnabled(), "back after the fight while still engaged")
    ns.Workspace.Close()
end)

-- == Pages ==

-- What a page shows: its title, its tab labels and each tab's controls with their values.
local function pageView(ns)
    local win = ns.Workspace.Window()
    local out = { title = win.title:GetText(), subtitle = win.subtitle:GetText(), tabs = {} }
    for t, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        local tab = { label = b.text:GetText(), controls = {} }
        for _, row in ipairs(win.page.rows or {}) do
            local cs = row.section and { row.section } or row.controls or {}
            for _, c in ipairs(cs) do
                if c then
                    local v = "?"
                    if c.o and c.o.get then
                        local ok, got = pcall(c.o.get)
                        v = ok and dump(got) or "error"
                    end
                    tab.controls[#tab.controls + 1] = (c.kind or "?") .. "|" .. (c.label and T.label(c) or "")
                        .. "|" .. v
                end
            end
        end
        out.tabs[t] = tab
    end
    ns.Workspace.SelectTab(1)
    return out
end

T.test("spine: every page opens from its row with its tabs, controls and values, and nothing is written", function()
    local _, ns = load()
    ns.Workspace.Open("general")
    local db0 = dump(ns.mod.db.instances and ns.mod.db.instances or {})
    local direct = {}
    for _, id in ipairs(ns.Workspace.Listed()) do
        ns.Workspace.Open(id)
        direct[id] = dump(pageView(ns))
    end
    ns.Workspace.Open("general")
    for _, id in ipairs(ns.Workspace.Listed()) do
        T.truthy(ns.Workspace.Pick(id), id .. " has a row")
        local win = ns.Workspace.Window()
        T.eq(win.title:GetText(), ns.Workspace.Label(id), id .. ": its title")
        T.eq(table.concat(ns.Workspace.TabLabels(win.shown), ", "), table.concat(ns.Workspace.TabLabels(id), ", "), id .. ": its tabs")
        T.eq(dump(pageView(ns)), direct[id], id .. ": the same controls and values from the spine")
        T.eq(ns.mod.db.instances.workspace.module, id, id .. ": the selection is stored")
    end
    ns.Workspace.Pick("general")
    local after = {}
    for k, v in pairs(ns.mod.db.instances or {}) do after[k] = v end
    local ws = after.workspace
    after.workspace = nil
    T.eq(dump(ws), "{module=general,schema=" .. ("%.6f"):format(ns.Layout.SCHEMA) .. "}", "only the page is saved")
    T.eq(dump(after), db0, "visiting every page from the spine wrote nothing else")
    ns.Workspace.Close()
end)

T.test("spine: a saved selection opens the same page, and an unknown one the first", function()
    for _, id in ipairs({ "threat", "raid", "windows", "general", "portraits", "totems" }) do
        local _, ns = load({ module = id })
        ns.Workspace.Open()
        local sp = spineOf(ns)
        T.eq(sp.current, id, id .. ": the spine's selection")
        T.eq(ns.Workspace.Window().title:GetText(), ns.Workspace.Label(id), id .. ": its page")
        T.eq(sp.open, ns.WorkspaceSpine.GroupId(id), id .. ": its group open")
        T.eq(ns.mod.db.instances.workspace.module, id, id .. ": kept")
        ns.Workspace.Close()
    end
    local _, ns = load({ module = "nosuchpage" })
    ns.Workspace.Open()
    T.eq(spineOf(ns).current, ns.Workspace.Listed()[1], "the first page")
    ns.Workspace.Close()
end)

-- == Accent ==

T.test("spine: the marker and focus line take the class color (Style.Accent, D13)", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    local want = ns.Style.Accent()
    T.truthy(sp.marker:IsShown(), "the marker is drawn")
    local r, g, b = sp.plate.cell.fill:GetVertexColor()
    T.near(r, want[1], 1e-6)
    T.near(g, want[2], 1e-6)
    T.near(b, want[3], 1e-6)
    local panel = ns.Style.PANEL.accent
    T.truthy(math.abs(r - panel[1]) + math.abs(g - panel[2]) + math.abs(b - panel[3]) > 0.01,
        "not the panel's fixed accent")
    S.Click(sp, "item", "player")
    sp.keys:GetScript("OnKeyDown")(sp.keys, "DOWN")
    local top = sp.staticView.jk.fT
    T.truthy(top and top:IsShown(), "the focus line is drawn")
    r, g, b = top:GetVertexColor()
    T.near(r, want[1], 1e-6)
    ns.Workspace.Close()
end)

-- == Costs ==

-- Lua instructions per glide frame, counted every 10th instruction as test_lag does.
-- Measured 1880 in the worst frame at 0.64 with the compiler off (2026-12-30: the marker's plate is
-- painted at both ends of a glide and stretches between); the budget is
-- that plus about a fifth.
local GLIDE_BUDGET = 2250

T.test("spine: a glide frame stays in budget and the driver is idle once the marker arrives", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp = spineOf(ns)
    ns.Workspace.Pick("windows")
    local worst, ticks = 0, 0
    local function tick() ticks = ticks + 1 end
    local frames = 0
    -- Compiled code skips the count hook, so the count runs with the compiler off.
    local compiler = rawget(_G, "jit")
    if compiler then
        compiler.off()
        compiler.flush()
    end
    while gliding(sp) and frames < 40 do
        ticks = 0
        debug.sethook(tick, "", 10)
        drive(sp, 16)
        debug.sethook()
        worst = math.max(worst, ticks * 10)
        frames = frames + 1
    end
    if compiler then compiler.on() end
    print(("  spine glide: %d frames, worst %d Lua instructions, budget %d"):format(frames, worst, GLIDE_BUDGET))
    T.truthy(frames >= 19 and frames <= 21, frames .. " frames for 320 ms at 60 a second")
    T.truthy(worst <= GLIDE_BUDGET, ("worst glide frame %d over its budget %d"):format(worst, GLIDE_BUDGET))
    T.truthy(worst >= GLIDE_BUDGET / 2, ("worst glide frame %d under half its budget %d: lower it"):format(worst,
        GLIDE_BUDGET))
    T.falsy(gliding(sp), "no OnUpdate once arrived")
    ns.Workspace.Close()
end)

-- == Review 1 (docs/tasks/p3-settings-spine-review1.md) ==

-- The first dropdown on the shown module's pages, with its tab shown.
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

-- Counts calls of the named WorkspaceSpine functions while fn runs.
local function counting(S, names, fn)
    local n, kept = {}, {}
    for _, name in ipairs(names) do
        n[name], kept[name] = 0, S[name]
        S[name] = function(...) n[name] = n[name] + 1; return kept[name](...) end
    end
    local ok, err = pcall(fn)
    for _, name in ipairs(names) do S[name] = kept[name] end
    if not ok then error(err, 0) end
    return n
end

T.test("spine review 1: a programmatic pick selects without the keyboard or the spine's focus", function()
    local _, ns = load()
    ns.Workspace.Open("threat")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    S.Click(sp, "head", "units")
    sp.keys:GetScript("OnEvent")(sp.keys, "GLOBAL_MOUSE_DOWN", "LeftButton")
    T.falsy(sp.engaged, "a click elsewhere let go")
    ns.Workspace.Pick("meters")
    T.eq(sp.current, "meters")
    T.eq(ns.Workspace.Window().title:GetText(), ns.Workspace.Label("meters"))
    T.falsy(sp.engaged, "a pick does not engage the spine")
    T.falsy(sp.keys:IsKeyboardEnabled(), "and takes no keys")
    T.eq(sp.focus.kind .. ":" .. sp.focus.id, "head:units", "the focus stays where the player left it")
    T.eq(S.State(sp).open, "info", "State reads the open group")
    ns.Workspace.Pick("threat")
    S.Restore(sp, { open = "units", focus = { kind = "head", id = "units" }, focusVisible = false })
    T.eq(sp.open, "units", "the accordion comes back")
    T.eq(sp.current, "threat")
    T.falsy(sp.keys:IsKeyboardEnabled(), "a restore takes no keys")
    ns.Workspace.Close()
end)

T.test("spine review 1: asking which modules are listed changes nothing the window shows", function()
    local _, ns = load({ gated = true })
    ns.Workspace.Open("general")
    T.eq(#spineOf(ns).items, 43 - GONE)
    ns.mod.db.enabled = false
    T.eq(#ns.Workspace.Listed(), 41 - GONE, "Player and Target are not available with PenUltimate UI off")
    T.eq(#spineOf(ns).items, 43 - GONE, "the open window keeps its list until it is told")
    ns.Workspace.Close()
    ns.Workspace.Open()
    local sp = spineOf(ns)
    T.eq(#sp.items, #ns.Workspace.Listed(), "the next open shows what is available")
    T.falsy(rowsText(sp):find("player", 1, true), rowsText(sp))
    T.falsy(sp.buttons["item:player"] and sp.buttons["item:player"]:IsShown(), "no Player row left over")
    ns.Workspace.Close()
end)

-- The marker as drawn: its anchor and height in UI units.
local function lineAt(sp)
    local t = sp.marker
    local out = {}
    for _, v in ipairs({ t:GetPoint(1) }) do
        out[#out + 1] = type(v) == "number" and ("%.4f"):format(v) or tostring(v)
    end
    out[#out + 1] = ("%.4f"):format(t:GetHeight())
    return table.concat(out, " ")
end

T.test("spine review 1: a UI scale change with Settings open puts the marker back on its row", function()
    local _, ns = load()
    ns.Workspace.Open("totems")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    local before = lineAt(sp)
    stub.SetScreen(5120, 1440, 0.5333)
    stub.FireEvent("UI_SCALE_CHANGED")
    local after = lineAt(sp)
    T.truthy(after ~= before, "redrawn in the new UI units")
    S.Snap(sp)
    T.eq(after, lineAt(sp), "where a fresh draw at the new scale puts it")
    T.falsy(gliding(sp))
    ns.Workspace.Close()
end)

T.test("spine review 1: a module gone shows the fallback's own title and tabs, and the saved id is kept", function()
    local DUI, ns = load({ gated = true })
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(3)
    ns.Workspace.Close()
    ns.mod.db.enabled = false
    ns.Workspace.Open()
    local sp = spineOf(ns)
    T.eq(sp.current, "general", "the first listed page")
    T.eq(win.title:GetText(), ns.Workspace.Label("general"), "its title, not Player's")
    T.eq(table.concat(ns.Workspace.TabLabels(win.shown), ","), table.concat(ns.Workspace.TabLabels("general"), ","), "its tabs")
    T.eq(win.tab, 1)
    T.eq(ns.mod.db.instances.workspace.module, "player", "the saved Player page is kept")

    -- While Settings is open: the master switch on lists Player again at once, and off takes
    -- the page shown out and falls back without saving the fallback.
    DUI:Set("PenUltimateUI", "enabled", true)
    T.eq(sp.items[5], "player", "listed again at once")
    ns.Workspace.Pick("target")
    DUI:Set("PenUltimateUI", "enabled", false)
    T.falsy(rowsText(sp):find("target", 1, true), "Target leaves the open spine")
    T.eq(sp.current, "general", "the page falls back")
    T.eq(win.title:GetText(), ns.Workspace.Label("general"))
    T.eq(table.concat(ns.Workspace.TabLabels(win.shown), ","), table.concat(ns.Workspace.TabLabels("general"), ","))
    T.eq(ns.mod.db.instances.workspace.module, "target", "the fallback is not saved")
    ns.Workspace.Close()
end)

T.test("spine review 1: Escape closes a dropdown opened after a spine click, with the real list and mouse down", function()
    local _, ns = load()
    ns.Workspace.Open("general")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    local c = firstDropdown(ns)
    T.truthy(c, "General has a dropdown")
    S.Click(sp, "item", "general")
    T.truthy(sp.engaged)
    c.hit.__over = true
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    c.hit:GetScript("OnClick")(c.hit)
    c.hit.__over = nil
    T.falsy(sp.engaged, "the click on the field took the spine's keys away")
    T.truthy(ns.Controls.PopupShown(), "the list is open")
    T.truthy(sp.keys:IsKeyboardEnabled(), "Escape can reach it")
    T.truthy(sp.keys:GetPropagateKeyboardInput(), "every other key passes on")
    local key = sp.keys:GetScript("OnKeyDown")
    key(sp.keys, "W")
    T.truthy(sp.keys:GetPropagateKeyboardInput(), "movement keys go to the game")
    key(sp.keys, "ESCAPE")
    T.falsy(ns.Controls.PopupShown(), "Escape closes the list")
    T.falsy(sp.keys:GetPropagateKeyboardInput(), "that Escape does not open the game menu")
    sp.keys:GetScript("OnKeyUp")(sp.keys, "ESCAPE")
    T.truthy(sp.keys:IsKeyboardEnabled(), "the keys go back to the field (p3-settings-controls)")
    key(sp.keys, "W")
    T.truthy(sp.keys:GetPropagateKeyboardInput(), "movement keys still go to the game")
    sp.keys:GetScript("OnKeyUp")(sp.keys, "W")

    -- A list closed by a click outside it lets the keys go too.
    c.hit:GetScript("OnClick")(c.hit)
    T.truthy(sp.keys:IsKeyboardEnabled())
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    T.falsy(ns.Controls.PopupShown())
    T.falsy(sp.keys:IsKeyboardEnabled())
    ns.Workspace.Close()
end)

T.test("spine review 1: Daylight UI's motion turned off mid-glide puts the marker on its row at once", function()
    local DUI, ns = load({ liveMotion = true })
    ns.Workspace.Open("player")
    local sp = spineOf(ns)
    ns.Workspace.Pick("raid")
    drive(sp, 80)
    T.truthy(gliding(sp))
    DUI:Set("general", "motion", false)
    T.falsy(gliding(sp), "the glide stops")
    T.eq(span(sp.drawn), span(sp.target), "drawn at the target")
    DUI:Set("general", "motion", true)
    ns.Workspace.Close()

    -- The same target asked again with motion off ends a glide too.
    local o = {}
    local _, ns2 = load()
    ns2.Workspace.Open("player")
    local sp2 = spineOf(ns2)
    sp2.o.motionOn = function() return o.off ~= true end
    ns2.Workspace.Pick("raid")
    drive(sp2, 80)
    o.off = true
    ns2.WorkspaceSpine.Retarget(sp2)
    T.falsy(gliding(sp2))
    T.eq(span(sp2.drawn), span(sp2.target))
    ns2.Workspace.Close()
end)

T.test("spine review 1: a click on the page shown saves it and keeps its tab and scroll", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    ns.Workspace.SelectTab(4)
    win.scroll:SetVerticalScroll(120)
    local page = win.page
    ns.mod.db.instances.workspace.module = "chat"
    S.Click(sp, "item", "player")
    T.eq(ns.mod.db.instances.workspace.module, "player", "the page shown is saved")
    T.eq(win.scroll:GetVerticalScroll(), 120, "the scroll stays")
    T.eq(win.tab, 4, "the tab stays")
    T.truthy(win.page == page, "the same page")
    ns.Workspace.Close()
end)

T.test("spine review 1: one selection computes its target once", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    local n = counting(S, { "Reflow", "Retarget", "SpanOf", "ActiveRow", "DrawStatic" },
        function() S.Click(sp, "item", "raid") end)
    T.eq(n.Reflow .. "/" .. n.Retarget .. "/" .. n.SpanOf .. "/" .. n.ActiveRow, "1/1/1/1",
        "Reflow, Retarget, SpanOf and ActiveRow once each")
    T.eq(n.DrawStatic, 1, "the static art drawn once")
    n = counting(S, { "Reflow", "Retarget", "SpanOf" }, function() ns.Workspace.Pick("target") end)
    T.eq(n.Reflow .. "/" .. n.Retarget .. "/" .. n.SpanOf, "1/1/1", "a pick too")
    ns.Workspace.Close()
end)

T.test("spine review 1: taking the grip mid-glide ends the glide at its row", function()
    local _, ns = load()
    ns.Workspace.Open("totems")
    local win = ns.Workspace.Window()
    local sp, S = win.spine, ns.WorkspaceSpine
    S.Click(sp, "head", "units")
    drive(sp, 32)
    T.truthy(gliding(sp))
    _G.IsMouseButtonDown = function() return true end
    stub.cursorPos = { 500, 500 }
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    T.falsy(gliding(sp), "no glide while the grip is held")
    T.eq(span(sp.drawn), span(sp.target))
    _G.IsMouseButtonDown = function() return false end
    win.grip:GetScript("OnMouseUp")(win.grip, "LeftButton")
    ns.Workspace.Close()
end)

-- == Review 1: injected faults ==

T.test("spine review 1 fault: keys that cannot be set to pass on again turn the keyboard off", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    S.Click(sp, "item", "player")
    sp.keys:GetScript("OnKeyDown")(sp.keys, "DOWN")
    T.falsy(sp.keys:GetPropagateKeyboardInput(), "Down used")
    local set = sp.keys.SetPropagateKeyboardInput
    sp.keys.SetPropagateKeyboardInput = function(self, on)
        if on then error("injected refusal") end
        return set(self, on)
    end
    sp.keys:GetScript("OnKeyUp")(sp.keys, "DOWN")
    sp.keys.SetPropagateKeyboardInput = set
    T.falsy(sp.keys:IsKeyboardEnabled(), "no key is swallowed: the keyboard is off")
    ns.Workspace.Close()
end)

T.test("spine review 1 fault: a secret saved page is never compared or replaced", function()
    local _, ns = load()
    ns.mod.db.instances = { workspace = { module = stub.Secret("threat") } }
    ns.Workspace.Open()
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    T.eq(sp.current, "general", "a secret saved page reads as none")
    S.Click(sp, "item", "general")
    S.Click(sp, "item", "chat")
    ns.Workspace.Open("raid")
    ns.Workspace.Close()
    ns.Workspace.Open()
    T.truthy(issecretvalue(ns.mod.db.instances.workspace.module), "the secret is left in place")
    ns.Workspace.Close()
end)

T.test("spine review 1 fault: a marker draw that raises stops the glide and keeps the drawn span", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp = spineOf(ns)
    ns.Workspace.Pick("raid")
    drive(sp, 100)
    local drawn = span(sp.drawn)
    local place = ns.Geometry.AtUnit
    ns.Geometry.AtUnit = function(t, ...)
        if t == sp.marker then error("injected draw failure") end
        return place(t, ...)
    end
    local ok = pcall(drive, sp, 16)
    ns.Geometry.AtUnit = place
    T.truthy(ok, "the error is reported, not raised every frame")
    T.falsy(gliding(sp), "the driver stops")
    T.eq(span(sp.drawn), drawn, "the drawn span is the one last drawn")
    ns.Workspace.Close()
end)

-- == Review 1: coverage ==

T.test("spine review 1: opening Settings on a fresh profile writes nothing; an unavailable saved page is kept", function()
    local _, ns = load({ gated = true })
    ns.Workspace.Open()
    ns.Workspace.Layout()
    ns.Workspace.Close()
    ns.Workspace.Open("general")
    ns.Workspace.Close()
    T.isnil(ns.mod.db.instances and ns.mod.db.instances.workspace, "no workspace store")
    for _, id in ipairs({ "player", "target" }) do
        local _, n2 = load({ module = id, gated = true })
        n2.mod.db[id].enabled = false
        n2.Workspace.Open()
        T.eq(spineOf(n2).current, "general", id .. " off: the first page shows")
        n2.Workspace.Layout()
        n2.Workspace.Close()
        n2.Workspace.Open()
        T.eq(n2.mod.db.instances.workspace.module, id, id .. ": the saved page is kept")
        T.isnil(rawget(n2.mod.db.instances.workspace, "w"), id .. ": no size written")
        n2.Workspace.Close()
    end
end)

-- Every shown row's label measured with its anchors solved (chat_clip.Screen) at letter width
-- letterW: each held on both sides inside its row, the row inside the band, a head's label clear
-- of its chevron. Returns how many labels are wider than the room they have.
local function labelsCut(letterW)
    local clip = require("chat_clip")
    local _, ns = load({ gated = true })
    ns.Media.GeneralStore(true).font = "Pinline600"
    ns.Workspace.GeneralChanged()
    local measure = stub.measure
    stub.measure = stub.PixelMeasure(letterW, 14)
    ns.Workspace.Open("general")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    local f = ns.Workspace.Window().p.frame
    local s = ns.Layout.Scale(f)
    local fl, fr = clip.Screen(f)
    local es = f:GetEffectiveScale()
    local rail = ns.Workspace.Window().pl.rail
    local band = (rail.x + rail.w) * ns.Geometry.Px(f, 1) * es
    local cut, rows = 0, 0
    for _, g in ipairs(S.Shown(sp.items)) do
        if sp.open ~= g.id then S.Toggle(sp, g.id) end
        for _, r in ipairs(sp.rows) do
            local b = sp.buttons[r.kind .. ":" .. r.id]
            local fs = b.text
            T.falsy(fs:CanWordWrap(), r.id .. ": one line")
            local p1, p2 = { fs:GetPoint(1) }, { fs:GetPoint(2) }
            T.eq(p1[1] .. "/" .. p2[1], "LEFT/RIGHT", r.id .. ": held on both sides, so the client cuts it")
            local bl, br = clip.Screen(b)
            local tl, tr = clip.Screen(fs)
            T.truthy(bl and tl, r.id .. ": placed")
            T.truthy(tr - tl > 0, r.id .. ": its label has room")
            T.truthy(tl >= bl - 1e-6 and tr <= br + 1e-6, r.id .. ": inside its row")
            T.truthy(bl >= fl - 1e-6 and br <= fl + band + 1e-6 and br <= fr, r.id .. ": its row inside the band")
            if r.kind == "head" then
                local chev = ns.Layout.Px(S.ROW.labelPad + S.ROW.chevron, s) * ns.Geometry.Px(b, 1) * b:GetEffectiveScale()
                T.truthy(br - tr >= chev - 1e-6, r.id .. ": clear of the chevron")
            end
            rows = rows + 1
            local room = (tr - tl) / fs:GetEffectiveScale()
            if (fs:GetUnboundedStringWidth() or 0) > room + 1e-6 then cut = cut + 1 end
        end
    end
    stub.measure = measure
    ns.Workspace.Close()
    T.truthy(rows > 0)
    return cut
end

T.test("spine review 1: long labels in a wide font stay in their rows, one line, clear of the chevron", function()
    T.eq(labelsCut(4), 0, "a narrow font fits every label")
    T.truthy(labelsCut(9) > 0, "the wide font makes some labels longer than their rows")
end)

-- == Review 2 (docs/tasks/p3-settings-spine-review2.md) ==

-- The registered module defs (Workspace's own table), for the fault that wraps a page builder.
local function modulesOf(ns)
    local i = 1
    while true do
        local name, v = debug.getupvalue(ns.Workspace.Label, i)
        if not name then return nil end
        if name == "modules" then return v end
        i = i + 1
    end
end

local function popupFrame() return _G.PenUltimateUIDropdownList end

T.test("spine review 2: a switch turned off in a fight takes its pages out at once; none can be picked or saved", function()
    local DUI, ns = load({ gated = true })
    ns.Workspace.Open("player")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    stub.EnterCombat()
    DUI:Set("PenUltimateUI", "enabled", false)
    T.eq(#sp.items, 41 - GONE, "the open spine takes the new list in the fight")
    T.falsy(rowsText(sp):find("target", 1, true), rowsText(sp))
    T.eq(sp.current, "general", "the page falls back")
    S.Click(sp, "item", "target")
    T.falsy(ns.Workspace.Pick("target"), "a pick of a page gone is refused")
    T.eq(sp.current, "general")
    T.eq(ns.mod.db.instances.workspace.module, "player", "nothing unavailable is saved")
    stub.LeaveCombat()
    T.eq(sp.current, "general")
    T.eq(ns.mod.db.instances.workspace.module, "player")
    ns.Workspace.Close()

    -- No event at all: a click on a row whose page is gone is refused and the list follows.
    local _, n2 = load({ gated = true })
    n2.Workspace.Open("general")
    local sp2 = spineOf(n2)
    n2.mod.db.enabled = false
    n2.WorkspaceSpine.Click(sp2, "item", "player")
    T.eq(sp2.current, "general", "refused")
    T.isnil(n2.mod.db.instances and n2.mod.db.instances.workspace and n2.mod.db.instances.workspace.module,
        "and not saved")
    T.eq(#sp2.items, 41 - GONE, "the window took the new list")
    n2.Workspace.Close()
end)

T.test("spine review 2: a longer list makes the window tall enough again, keeping the tab and the scroll", function()
    local _, ns = load({ gated = true })
    ns.mod.db.instances = { workspace = { module = "general", h = 100 } }
    ns.mod.db.enabled = false
    ns.Workspace.Open()
    local win = ns.Workspace.Window()
    local sp = win.spine
    T.eq(#sp.items, 41 - GONE)
    T.eq(sp.current, "general")
    T.truthy(win.sections.frame:IsShown(), "Global appearance's section Hinge")
    ns.Workspace.SelectTab(2)
    win.scroll:SetVerticalScroll(30)
    local short = win.p.h
    -- The relist alone, with no other part laying the window out after it.
    ns.mod.db.enabled = true
    ns.Workspace.Relist()
    T.eq(#sp.items, 43 - GONE)
    local s = ns.Layout.Scale(win.p.frame)
    local _, needH = ns.Workspace.Required(ns.mod.db.instances.workspace, s)
    local spineH = ns.WorkspaceSpine.Tallest(ns.Workspace.Listed(), s) + ns.Layout.Px(ns.Style.SHEET.head, s)
        + ns.Layout.Px(ns.Style.SHEET.foot, s)
    T.truthy(needH >= short and needH >= spineH, "the longer list's spine fits the height needed")
    T.eq(win.p.h, needH, "the window grew to it")
    allInside(ns, "after the list grew")
    T.eq(sp.current, "general")
    T.eq(win.tab, 2, "the tab stays")
    T.eq(win.scroll:GetVerticalScroll(), 30, "the scroll stays")
    ns.Workspace.Close()
end)

T.test("spine review 2: a relist is one reflow and one target, glides on, and keeps a group the player opened", function()
    local DUI, ns = load({ gated = true })
    ns.Workspace.Open("player")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    local drawn = span(sp.drawn)
    local n = counting(S, { "Reflow", "Retarget", "SpanOf", "DrawMarker" },
        function() DUI:Set("PenUltimateUI", "enabled", false) end)
    T.eq(n.Reflow .. "/" .. n.Retarget .. "/" .. n.SpanOf, "1/1/1", "one reflow and one target")
    T.eq(sp.current, "general")
    T.truthy(gliding(sp), "the marker glides to the fallback")
    T.truthy(sp.drawn ~= nil, "it was never cleared")
    T.eq(span(sp.drawn), drawn, "the glide starts where the marker was drawn")
    drive(sp, 400)
    T.eq(span(sp.drawn), span(sp.target))

    -- The window opened again on a changed list: one target too.
    ns.Workspace.Close()
    ns.mod.db.enabled = true
    n = counting(S, { "Reflow", "Retarget", "SpanOf" }, function() ns.Workspace.Open() end)
    T.eq(n.Retarget .. "/" .. n.SpanOf, "1/1", "one target on a reopen with a changed list")
    ns.Workspace.Close()

    -- Chat shown, Unit frames opened by hand: turning PenUltimate UI off leaves Unit frames open.
    ns.Workspace.Open("chat")
    S.Toggle(sp, "units")
    T.eq(sp.open, "units")
    DUI:Set("PenUltimateUI", "enabled", false)
    T.eq(sp.current, "chat")
    T.eq(sp.open, "units", "the group the player opened stays open")
    ns.Workspace.Close()
end)

T.test("spine review 2: an open list has the keys first: Escape closes it, its own keys move in it, every other key passes on", function()
    local _, ns = load()
    ns.Workspace.Open("general")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    local c = firstDropdown(ns)
    T.truthy(c, "General has a dropdown")
    S.Click(sp, "item", "general")
    sp.keys:GetScript("OnKeyDown")(sp.keys, "DOWN")
    sp.keys:GetScript("OnKeyUp")(sp.keys, "DOWN")
    T.truthy(sp.engaged)
    local function keys(open)
        local focus, opened = sp.focus.kind .. ":" .. sp.focus.id, sp.open
        local key = sp.keys:GetScript("OnKeyDown")
        -- The list's own keys (p3-settings-controls) move its lit row; Enter and Space pick, so
        -- they are left to the Hinge tests.
        for _, k in ipairs({ "UP", "DOWN", "HOME", "END" }) do
            key(sp.keys, k)
            T.falsy(sp.keys:GetPropagateKeyboardInput(), open .. ": " .. k .. " moves in the list")
            sp.keys:GetScript("OnKeyUp")(sp.keys, k)
        end
        for _, k in ipairs({ "LEFT", "RIGHT", "W" }) do
            key(sp.keys, k)
            T.truthy(sp.keys:GetPropagateKeyboardInput(), open .. ": " .. k .. " passes on")
            sp.keys:GetScript("OnKeyUp")(sp.keys, k)
        end
        T.eq(sp.focus.kind .. ":" .. sp.focus.id, focus, open .. ": the focus did not move")
        T.eq(sp.open, opened, open .. ": the accordion did not change")
        T.truthy(ns.Controls.PopupShown(), open .. ": the list stays open")
        key(sp.keys, "ESCAPE")
        T.falsy(ns.Controls.PopupShown(), open .. ": Escape closes the list")
        T.falsy(sp.keys:GetPropagateKeyboardInput(), open .. ": that Escape is used")
        sp.keys:GetScript("OnKeyUp")(sp.keys, "ESCAPE")
    end

    -- The field's button clicked with no mouse-down first: the spine is still engaged.
    c.hit:Click()
    T.truthy(sp.engaged and ns.Controls.PopupShown(), "engaged, with the list open")
    keys("dropdown")
    T.truthy(sp.engaged, "the spine keeps its focus for after the list")

    -- A menu in the list's look, opened while engaged.
    local anchor = ns.Workspace.Window().p.frame
    ns.Controls.Menu(anchor, { choices = function() return { { "a", "A" }, { "b", "B" } } end, set = function() end,
        w = 120, x = 0, y = 0, s = 1 })
    keys("menu")
    ns.Workspace.Close()
end)

T.test("spine review 2: a list whose window or UIParent hides closes for good", function()
    local _, ns = load()
    ns.Workspace.Open("general")
    local sp = spineOf(ns)
    local c = firstDropdown(ns)
    c.hit:Click()
    T.truthy(ns.Controls.PopupShown())
    UIParent:Hide()
    UIParent:Show()
    T.falsy(ns.Controls.PopupShown(), "not back without its owner")
    T.falsy(popupFrame():IsVisible())
    T.falsy(sp.keys:IsKeyboardEnabled(), "no keys held for it")

    -- Its window hidden by anything but Close: the list closes on its next frame.
    c.hit:Click()
    T.truthy(ns.Controls.PopupShown())
    ns.Workspace.Window().p.frame:Hide()
    local tick = popupFrame():GetScript("OnUpdate")
    if tick and popupFrame():IsVisible() then tick(popupFrame(), 0.016) end
    T.falsy(ns.Controls.PopupShown(), "closed with its window")
end)

T.test("spine review 2: a held input takes no keys and uses none; the keys come back only while engaged", function()
    local _, ns = load()
    ns.Workspace.Open("player")
    local sp, S = spineOf(ns), ns.WorkspaceSpine
    S.Click(sp, "head", "units")
    T.truthy(sp.keys:IsKeyboardEnabled())
    ns.Workspace.HoldKeys(true)
    T.falsy(sp.keys:IsKeyboardEnabled(), "held: keyboard off")
    local open = sp.open
    T.falsy(S.Key(sp, "HOME") or S.Key(sp, "SPACE"), "keys are not used")
    T.eq(sp.open, open)
    ns.Workspace.HoldKeys(false)
    T.truthy(sp.keys:IsKeyboardEnabled(), "still engaged: the keys come back")
    ns.Workspace.HoldKeys(true)
    sp.keys:GetScript("OnEvent")(sp.keys, "GLOBAL_MOUSE_DOWN", "LeftButton")
    ns.Workspace.HoldKeys(false)
    T.falsy(sp.keys:IsKeyboardEnabled(), "released meanwhile: the keys stay free")
    ns.Workspace.Close()
end)

T.test("spine review 2: a grip drag that ends at its starting size stores nothing", function()
    local _, ns = load()
    ns.Workspace.Open("general")
    local win = ns.Workspace.Window()
    _G.IsMouseButtonDown = function() return true end
    stub.cursorPos = { 500, 500 }
    win.grip:GetScript("OnMouseDown")(win.grip, "LeftButton")
    stub.cursorPos = { 560, 440 }
    ns.Workspace.GripStep()
    T.truthy(win.live, "the drag sized the window")
    stub.cursorPos = { 500, 500 }
    ns.Workspace.GripStep()
    _G.IsMouseButtonDown = function() return false end
    win.grip:GetScript("OnMouseUp")(win.grip, "LeftButton")
    local ws = ns.mod.db.instances and ns.mod.db.instances.workspace
    T.isnil(ws and rawget(ws, "w"), "no width stored")
    T.isnil(ws and rawget(ws, "h"), "no height stored")
    T.isnil(ws and rawget(ws, "schema"), "no schema stored")
    ns.Workspace.Close()
end)

-- == Review 2: injected faults ==

T.test("spine review 2 fault: a relist that fails to draw never stops the frames following the switch", function()
    local DUI, ns = load({ gated = true })
    ns.Workspace.Open("player")
    local sp = spineOf(ns)
    local applied = { player = 0, target = 0 }
    local pa, ta = ns.Player.Apply, ns.Player.Target.Apply
    ns.Player.Apply = function(...) applied.player = applied.player + 1; return pa(...) end
    ns.Player.Target.Apply = function(...) applied.target = applied.target + 1; return ta(...) end
    local place, failed = ns.Geometry.AtUnit, false
    ns.Geometry.AtUnit = function(t, ...)
        if t == sp.marker and not failed then
            failed = true
            error("injected draw failure")
        end
        return place(t, ...)
    end
    local ok, err = pcall(DUI.Set, DUI, "PenUltimateUI", "enabled", false)
    ns.Geometry.AtUnit = place
    ns.Player.Apply, ns.Player.Target.Apply = pa, ta
    T.truthy(ok, tostring(err))
    T.truthy(failed, "the draw failed")
    T.truthy(applied.player > 0 and applied.target > 0, "Player and Target still follow the switch")
    ns.Workspace.Close()
end)

T.test("spine review 2 fault: a relist asked while a page is built waits until it is in place", function()
    local DUI, ns = load({ gated = true })
    local defs = modulesOf(ns)
    local tab = defs.player.tabs[1]
    local rows, fired = tab.rows, false
    tab.rows = function(page)
        if not fired then
            fired = true
            DUI:Set("PenUltimateUI", "enabled", false)
        end
        return rows(page)
    end
    ns.Workspace.Open("player")
    tab.rows = rows
    T.truthy(fired)
    local win = ns.Workspace.Window()
    T.eq(spineOf(ns).current, "general")
    T.eq(win.shown, "general")
    T.eq(win.title:GetText(), ns.Workspace.Label("general"), "General's title")
    T.eq(table.concat(ns.Workspace.TabLabels(win.shown), ","), table.concat(ns.Workspace.TabLabels("general"), ","), "its tabs")
    local visible = 0
    for key, page in pairs(win.pages) do
        if page.child:IsShown() then
            visible = visible + 1
            T.truthy(key:find("^general:"), key .. " is General's")
        end
    end
    T.eq(visible, 1, "one page shown")
    ns.Workspace.Close()
end)

-- A marker draw that fails as the glide arrives, then drawing works again.
local function failedArrival(o)
    local DUI, ns = load(o)
    ns.Workspace.Open("player")
    local sp = spineOf(ns)
    ns.Workspace.Pick("raid")
    drive(sp, 100)
    local place = ns.Geometry.AtUnit
    ns.Geometry.AtUnit = function(t, ...)
        if t == sp.marker then error("injected draw failure") end
        return place(t, ...)
    end
    drive(sp, 400)
    ns.Geometry.AtUnit = place
    T.falsy(gliding(sp))
    T.truthy(span(sp.drawn) ~= span(sp.target), "left short of its target")
    return DUI, ns, sp
end

T.test("spine review 2 fault: a failed marker draw is put right on the same target", function()
    local _, ns, sp = failedArrival()
    ns.Workspace.Layout()
    T.eq(span(sp.drawn), span(sp.target), "a layout draws it at its target")
    ns.Workspace.Close()

    _, ns, sp = failedArrival()
    ns.Workspace.Pick("raid")
    T.eq(span(sp.drawn), span(sp.target), "picking the same page again")
    ns.Workspace.Close()

    local DUI
    DUI, ns, sp = failedArrival({ liveMotion = true })
    DUI:Set("general", "motion", false)
    T.eq(span(sp.drawn), span(sp.target), "motion turned off")
    DUI:Set("general", "motion", true)
    ns.Workspace.Close()
end)
