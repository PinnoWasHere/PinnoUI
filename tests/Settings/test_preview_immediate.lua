local stub = require("stub")
local clip = require("chat_clip")
local drawn = require("drawn")

-- Settings opens with its art, fonts and preview ready (docs/tasks/preview-immediate.yaml): files
-- load once before the window opens and never in a fight, a preview is first seen at its measured
-- scale and place, and the previews of the open page's other sections are made ahead while the pointer rests. A section or a page
-- that comes back keeps the preview and the rows nothing changed.

local PLAYER = { name = "Pinno", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
    maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }

-- Loads PenUltimate UI, noting each file a texture asks to block for.
local function load(o)
    o = o or {}
    local asked = {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = PLAYER })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    stub.FireEvent("PLAYER_LOGIN")
    for _, unit in ipairs({ "player", "target", "focus", "pet" }) do ns.mod.db[unit].enabled = true end
    if o.portraits then
        ns.mod.db.portraits.enabled = true
        ns.Portrait.Take()
    end
    local real = ns.Render.Preload
    ns.Render.Preload = function(host, file)
        asked[#asked + 1] = file
        local make = host.CreateTexture
        host.CreateTexture = function(...)
            local t = make(...)
            t.SetBlockingLoadsRequested = function(self, on) self.blocking = on end
            return t
        end
        local t = real(host, file)
        host.CreateTexture = nil
        T.eq(t.blocking, true, "asked to block: " .. file)
        return t
    end
    return DUI, ns, asked
end

-- The class portraits the loader adds: the player's (a Druid here) and the previews' five, the nine small ones
-- of the meters' rows in their three sizes, the two pairs of eyes, the sheet of enemy eyes and the class's figure.
local PORTRAITS = 6 + 9 * 3 + 3 + 1

-- And one picture of each game's own: a combo point (Daylight.Combo.File) on Forever's target, the boss's eyes on retail.
local POINT = 1

-- Runs fn with the client's edges on every widget, solved from anchors (as test_p3_preview_scale).
local function measured(fn)
    local W = stub.Widget
    local keep = { W.GetLeft, W.GetRight, W.GetTop, W.GetBottom }
    local function edge(key)
        return function(self)
            local s = drawn.own(self)
            return s and s[key] / (self:GetEffectiveScale() or 1) or nil
        end
    end
    W.GetLeft, W.GetRight, W.GetTop, W.GetBottom = edge("l"), edge("r"), edge("t"), edge("b")
    local ok, err = pcall(fn)
    W.GetLeft, W.GetRight, W.GetTop, W.GetBottom = keep[1], keep[2], keep[3], keep[4]
    if not ok then error(err, 0) end
end

local function once(list)
    local seen = {}
    for _, f in ipairs(list) do
        T.truthy(not seen[f], "loaded twice: " .. f)
        seen[f] = true
    end
end

-- The body's screen rect in the open preview, as text.
local function where(ns)
    local l, r, t, b = clip.Screen(ns.Workspace.PreviewOf().instance().Frame().frame)
    return ("%.3f %.3f %.3f %.3f"):format(l, r, t, b)
end

T.test("immediate: files load once each, none in a fight, and an opening loads what is left", function()
    local _, ns, asked = load()
    stub.combat = true
    ns.Workspace.Open("player")
    T.eq(#asked, 0, "opened in a fight: nothing loads early")
    ns.Workspace.Close()
    stub.combat = false
    ns.Workspace.Open("player")
    local all = #ns.Media.SettingsFiles() + PORTRAITS + POINT + 1    -- the raid markers
    T.truthy(all > 80, "files to load: " .. all)
    T.eq(#asked, all, "all of them before the window shows")
    once(asked)
    local held = ns.Warm.State().held
    for _, key in ipairs({ ns.Media.HeadingKey(), ns.Media.GENERAL, ns.Media.GENERAL_NUMBERS }) do
        T.truthy(held[ns.Media.FontFile(key)], "the font " .. key)
    end
    ns.Workspace.Close()
    ns.Workspace.Open("target")
    T.eq(#asked, all, "never again")
end)

T.test("immediate: after login the loader works a step a frame, stops for a fight and comes to rest", function()
    local _, ns, asked = load()
    local driver = ns.Warm.driver
    local function running() return driver:GetScript("OnUpdate") ~= nil end
    local function run() driver:GetScript("OnUpdate")(driver, 0.01) end
    ns.Warm.BUDGET = 0
    local ok, err = pcall(function()
        stub.FireEvent("PLAYER_ENTERING_WORLD")
        T.truthy(running(), "a driver runs")
        for _ = 1, 20 do run() end
        local n = #asked
        T.truthy(n > 0 and n <= 20, "one file a step: " .. n)
        stub.combat = true
        run()
        T.eq(#asked, n, "none in a fight")
        T.eq(running(), false, "and the driver stops")
        stub.combat = false
        stub.FireEvent("PLAYER_REGEN_ENABLED")
        stub.RunTimers()
        T.truthy(running(), "back after it")
        for _ = 1, 1000 do if running() then run() end end
        T.eq(#asked, #ns.Media.SettingsFiles() + PORTRAITS + POINT + 1, "all loaded")
        T.eq(running(), false, "at rest")
        once(asked)
    end)
    stub.combat = false
    if not ok then error(err, 0) end
end)

T.test("immediate: every file of ours that a page with a preview names was loaded first", function()
    local _, ns = load({ portraits = true })
    ns.Warm.Finish()
    local held, missing, W = ns.Warm.State().held, {}, stub.Widget
    local real = { SetTexture = W.SetTexture, SetStatusBarTexture = W.SetStatusBarTexture }
    for name, fn in pairs(real) do
        W[name] = function(self, file, ...)
            if type(file) == "string" and file:find("PenUltimateUI", 1, true) and not held[file] then missing[file] = true end
            return fn(self, file, ...)
        end
    end
    local ok, err = pcall(function()
        for _, id in ipairs(ns.Workspace.Listed()) do
            ns.Workspace.Open(id)
            local tab = ns.Workspace.Window().pageTab
            if tab and tab.specimen then T.truthy(ns.Workspace.Window().world.frame:IsShown(), id) end
        end
        ns.Workspace.Open("general")
        ns.Workspace.SelectTab(2)
    end)
    for name, fn in pairs(real) do W[name] = fn end
    if not ok then error(err, 0) end
    local list = {}
    for f in pairs(missing) do list[#list + 1] = f end
    table.sort(list)
    T.eq(table.concat(list, "\n"), "", "named but not loaded")
end)

T.test("immediate: a first opening is seen once its preview is measured, and nothing moves after", function()
    local _, ns = load()
    measured(function()
        local W = ns.Workspace
        W.Open("player")
        local win = W.Window()
        T.eq(win.p.frame:GetAlpha(), W.HELD, "the window waits for the measure")
        local n = 0
        while win.p.frame:GetAlpha() ~= 1 do
            n = n + 1
            T.truthy(n <= 5, "frames held")
            stub.RunTimersOnce()
        end
        T.eq(win.specimen:GetAlpha(), 1)
        T.eq(win.scroll:GetAlpha(), 1)
        local at = where(ns)
        stub.RunTimers()
        T.eq(where(ns), at, "in place from its first frame")

        W.Pick("target")
        T.eq(win.p.frame:GetAlpha(), 1, "an open window stays")
        T.eq(win.scroll:GetAlpha(), W.HELD, "the page and")
        T.eq(win.specimen:GetAlpha(), W.HELD, "its preview wait together")
        stub.RunTimers()
        T.eq(win.scroll:GetAlpha(), 1)
        T.eq(win.specimen:GetAlpha(), 1)

        W.Pick("player")
        T.eq(win.specimen:GetAlpha(), 1, "a page seen before shows at once")
        T.eq(win.scroll:GetAlpha(), 1)
        T.eq(where(ns), at, "where it was")
        W.Close()
        W.Open("player")
        T.eq(win.p.frame:GetAlpha(), 1, "and so does the window")
        T.eq(where(ns), at)
    end)
end)

T.test("immediate: a window closed before the measure is held again on its next opening", function()
    local _, ns = load()
    measured(function()
        local W = ns.Workspace
        W.Open("player")
        W.Close()
        stub.RunTimers()
        W.Open("player")
        T.eq(W.Window().p.frame:GetAlpha(), W.HELD)
        stub.RunTimers()
        T.eq(W.Window().p.frame:GetAlpha(), 1)
    end)
end)

-- The client gives a frame back the opacity a fade started over as the fade ends, which left a page at the one it waits at: blank.

T.test("immediate: a page picked while the last one still fades in ends that fade before it waits, and is seen", function()
    local _, ns = load()
    measured(function()
        local W = ns.Workspace
        W.Open("player")
        stub.RunTimers()
        local win, ended = W.Window(), {}
        local over = ns.Passage.End
        ns.Passage.End = function(f)
            if f == win.scroll then ended[#ended + 1] = f:GetAlpha() end
            return over(f)
        end
        W.Pick("target")
        T.deq(ended, { 1 }, "as it starts to wait")
        T.eq(win.scroll:GetAlpha(), W.HELD)
        stub.RunTimers()
        ns.Passage.End = over
        T.deq(ended, { 1, W.HELD }, "and as it comes in sight")
        T.eq(win.scroll:GetAlpha(), 1)
        W.Close()
    end)
end)

T.test("immediate: the open page's previews are made ahead, one a step, and its sections open whole", function()
    local _, ns = load()
    measured(function()
        local W = ns.Workspace
        W.Open("banners")
        stub.RunTimers()
        local win = W.Window()
        local function place()
            local w, out = win.world, {}
            for f, at in pairs(w.at) do out[#out + 1] = tostring(f) .. "@" .. at[1] .. "," .. at[2] end
            table.sort(out)
            return w.scale .. "|" .. table.concat(out, ";")
        end
        local function step(dt) win.aheadDriver:GetScript("OnUpdate")(win.aheadDriver, dt or 1) end
        local function made()
            local n = 0
            for k, w in pairs(win.fits) do if type(k) == "function" and w.ready then n = n + 1 end end
            return n
        end
        T.eq(made(), 1, "the page shown")
        local cursor, x = GetCursorPosition, 0
        _G.GetCursorPosition = function() x = x + 1; return x, 0 end
        for _ = 1, 5 do step() end
        T.eq(win.ahead, nil, "not while the pointer moves")
        x = x + 1
        _G.GetCursorPosition = function() return x, 0 end
        step()
        step(0.01)
        T.eq(win.ahead, nil, "not before it rested")
        stub.combat = true
        step()
        T.eq(win.ahead, nil, "not in a fight")
        stub.combat = false
        local open = place()
        step()
        T.truthy(win.ahead and win.ahead.frame:GetAlpha() == W.HELD, "one is drawn unseen")
        T.eq(win.specimen:GetAlpha(), 1, "the open one stays")
        stub.RunTimers()
        T.eq(made(), 2)
        T.eq(place(), open, "and does not move")
        local n = 0
        while win.aheadDriver:GetScript("OnUpdate") do
            n = n + 1
            T.truthy(n < 160, "comes to rest")
            step()
            stub.RunTimers()
        end
        local shown = 0
        for _, w in pairs(win.fits) do
            T.eq(w.failed, nil)
            if w.frame:IsShown() then shown = shown + 1 end
        end
        T.eq(shown, 1, "one world shows")

        _G.GetCursorPosition = cursor
        local waits = {}
        for k in pairs(win.fits) do waits[k] = type(k) == "function" or nil end
        for i = 1, #W.TabLabels("banners") do
            local id = "section " .. i
            local make, count = stub.Widget.CreateTexture, 0
            stub.Widget.CreateTexture = function(self, ...)
                local p = self
                while p do
                    if p == win.specimen then count = count + 1 end
                    p = p.GetParent and p:GetParent()
                end
                return make(self, ...)
            end
            W.SelectTab(i)
            stub.Widget.CreateTexture = make
            T.eq(count, 0, id .. ": nothing made")
            waits[win.pageTab.specimen] = nil
            T.eq(win.scroll:GetAlpha(), 1, id .. ": the page at once")
            T.eq(win.specimen:GetAlpha(), 1, id .. ": the preview with it")
            local at = place()
            stub.RunTimers()
            T.eq(place(), at, id .. ": where it stays")
        end
        T.isnil(next(waits), "another page's waits for its page")
    end)
end)

-- How often a preview is drawn and a page's rows are laid out while fn runs.
local function work(ns, fn)
    local WPv, C = ns.WorkspacePreview, ns.Controls
    local begin, grid, n = WPv.FitBegin, C.Grid, { draws = 0, grids = 0 }
    WPv.FitBegin = function(...) n.draws = n.draws + 1; return begin(...) end
    C.Grid = function(...) n.grids = n.grids + 1; return grid(...) end
    local ok, err = pcall(fn)
    WPv.FitBegin, C.Grid = begin, grid
    if not ok then error(err, 0) end
    return n.draws, n.grids
end

T.test("immediate: a section that comes back keeps its rows and its preview, until something changed", function()
    local DUI, ns = load()
    measured(function()
        local W = ns.Workspace
        W.Open("party")
        stub.RunTimers()
        local function turn(i) return function() W.SelectTab(i); stub.RunTimers() end end
        turn(2)()
        turn(1)()
        local draws, grids = work(ns, turn(2))
        T.eq(draws, 0, "the preview stands")
        T.eq(grids, 0, "and so do the rows")

        -- A setting changed anywhere draws it again once its section opens; the rows read their settings and stay.

        W.Pick("general")
        stub.RunTimers()
        W.Pick("party")
        stub.RunTimers()
        W.Pick("general")
        stub.RunTimers()
        T.eq(work(ns, function() W.Pick("party"); stub.RunTimers() end), 0, "back from another page: kept")
        W.Pick("general")
        DUI:Set("UnitFrames", "range.enabled", not DUI:Get("UnitFrames", "range.enabled"))
        stub.RunTimers()
        T.truthy(work(ns, function() W.Pick("party"); stub.RunTimers() end) > 0, "a change is drawn")
        W.Pick("general")
        T.truthy(ns.Player.Set("health.custom", { 0.1, 0.8, 0.3 }), "stored by no control of the page")
        stub.RunTimers()
        T.truthy(work(ns, function() W.Pick("party"); stub.RunTimers() end) > 0, "one of PenUltimate UI's own is too")

        -- A new layout of the window lays every page out again.

        turn(1)()
        W.Layout()
        stub.RunTimers()
        draws, grids = work(ns, turn(2))
        T.truthy(grids > 0, "laid out again")
        turn(1)()
        W.Close()
        stub.RunTimers()
        draws, grids = work(ns, function() W.Open("party"); stub.RunTimers() end)
        T.truthy(draws > 0 and grids > 0, "a new opening draws all")
    end)
end)

T.test("immediate: a control's value changed while its section was away shows as it comes back", function()
    local _, ns = load()
    local W = ns.Workspace
    W.Open("party")
    stub.RunTimers()
    local function check()
        for _, row in ipairs(W.Window().page.rows) do
            for _, c in ipairs(row.controls or {}) do if c and c.kind == "check" and c.shown then return c end end
        end
    end
    local c = check()
    T.truthy(c, "a switch")
    local was, seen = c.o.get(), nil
    W.SelectTab(2)
    c.o.get = function() seen = true; return not was end
    W.SelectTab(1)
    T.truthy(seen, "read again")
    T.eq(c.state:GetText(), ns.Controls.SWITCH[was and "off" or "on"])
end)

T.test("immediate: a page's first preview is drawn the frame after its pick, and a page seen before keeps it", function()
    local _, ns = load()
    measured(function()
        local W = ns.Workspace
        W.Open("general")
        stub.RunTimers()
        local win, drawn = W.Window(), 0
        W.Pick("target")
        local tab = win.pageTab
        local draw = tab.specimen
        tab.specimen = function(...) drawn = drawn + 1; return draw(...) end
        win.fits[tab.specimen], win.fits[draw] = win.fits[draw], nil
        T.eq(win.growing, win.world, "the pick waits for its preview")
        T.eq(drawn, 0, "not drawn in the pick")
        stub.RunTimersOnce()
        T.eq(drawn > 0, true, "drawn on the next frame")
        stub.RunTimers()
        T.eq(win.scroll:GetAlpha(), 1, "the page and")
        T.eq(win.specimen:GetAlpha(), 1, "its preview are seen together")
        tab.specimen = draw
    end)
end)

T.test("immediate: a group's preview is made over frames in an open window, its page held until it is whole", function()
    local _, ns = load()
    measured(function()
        local W = ns.Workspace
        W.Open("general")
        stub.RunTimers()
        W.GROW_MS = 0
        W.Pick("raid")
        local win, frames = W.Window(), 0
        T.eq(win.world.ready, nil)
        T.eq(win.scroll:GetAlpha(), W.HELD, "held")
        local made, most, real = 0, 0, ns.Player.New
        ns.Player.New = function(...) made = made + 1; return real(...) end
        while win.growing do
            made, frames = 0, frames + 1
            T.truthy(frames < 60, "comes to an end")
            if frames == 3 then W.Refresh() end
            stub.RunTimersOnce()
            most = math.max(most, made)
        end
        ns.Player.New = real
        T.eq(most, 1, "one member a frame")
        T.truthy(frames >= 10, "frames: " .. frames)
        stub.RunTimers()
        T.eq(win.world.ready, true)
        T.eq(win.scroll:GetAlpha(), 1)

        -- Another page picked meanwhile ends it.

        W.Pick("party")
        T.truthy(win.growing)
        W.Pick("general")
        T.eq(win.growing, nil)
        stub.RunTimers()
        W.Pick("party")
        stub.RunTimers()
        T.eq(win.world.ready, true, "whole later")
    end)
end)

T.test("immediate: Daylight UI's sample of a page is made on one frame and laid out on a later one", function()
    local _, ns = load()
    measured(function()
        local W = ns.Workspace
        W.Open("party")
        stub.RunTimers()
        W.GROW_MS = 0
        local sample, made, laid = ns.Daylight.Rows.Sample, 0, 0
        ns.Daylight.Rows.Sample = function(...)
            local frame, lay = sample(...)
            made = made + 1
            return frame, lay and function() laid = laid + 1; return lay() end
        end
        local function tab(name) for i, l in ipairs(W.TabLabels("party")) do if l == name then W.SelectTab(i) end end end
        tab("Pets")
        T.eq(made, 0, "not in the click")
        stub.RunTimersOnce()
        T.eq(made, 1, "made")
        T.eq(laid, 0, "not laid out yet")
        stub.RunTimers()
        T.eq(made, 1, "made once")
        T.truthy(laid > 0, "laid out")
        T.eq(W.Window().world.ready, true)

        -- It draws from settings alone, so it stands until one changes.

        tab("Health")
        stub.RunTimers()
        laid = 0
        tab("Pets")
        stub.RunTimers()
        T.eq(laid, 0, "kept")
        W.News()
        tab("Health")
        tab("Pets")
        stub.RunTimers()
        T.truthy(laid > 0, "laid out again after a change")
        ns.Daylight.Rows.Sample = sample
    end)
end)

T.test("immediate: what is drawn while the window grows out of its button has its own size once the window stands", function()
    for _, page in ipairs({ "player", "target", "targettarget", "focus", "focustarget", "arena", "party", "raid", "meters" }) do
        local _, ns = load()
        measured(function()
            local W = ns.Workspace
            W.Open(page)
            for _ = 1, 10 do stub.RunTimers() end
            local win = W.Window()

            -- Every shown frame of the preview and the page, as wide and high as the screen has it.

            local function sizes()
                local out = {}
                local function walk(f, path)
                    for i, c in ipairs({ f:GetChildren() }) do
                        if c:IsShown() then
                            local k = c:GetEffectiveScale()
                            out[#out + 1] = ("%s.%d %.1f x %.1f"):format(path, i, (c:GetWidth() or 0) * k, (c:GetHeight() or 0) * k)
                            walk(c, path .. "." .. i)
                        end
                    end
                end
                walk(win.world.frame, "preview")
                walk(win.scroll, "page")
                return out
            end
            W.Refresh()
            W.Layout()
            stub.RunTimers()
            local want = sizes()
            local f, scale = win.p.frame, win.p.frame:GetScale()
            ns.Geometry.Share(f, 0.125)                   -- as Passage.Whole has it on its way
            f:SetScale(scale * 0.125)
            W.Refresh()
            W.Layout()
            stub.RunTimers()
            ns.Geometry.Share(f, nil)
            f:SetScale(scale)
            stub.RunTimers()
            local got, off = sizes(), {}
            for i = 1, math.max(#want, #got) do
                if want[i] ~= got[i] then off[#off + 1] = tostring(got[i]) .. ", at rest " .. tostring(want[i]) end
            end
            T.eq(#off, 0, page .. ": " .. table.concat(off, "; ", 1, math.min(4, #off)))
        end)
    end
end)

T.test("immediate: a growing window gives its frames their scale at rest, and leaves every other frame alone", function()
    local _, ns = load()
    local Layout, Geometry = ns.Layout, ns.Geometry
    ns.Workspace.Open("target")
    stub.RunTimers()
    local f, live = ns.Workspace.Window().p.frame, CreateFrame("Frame", nil, UIParent)
    live:SetScale(0.8)
    local function read() return { Layout.Scale(f), Geometry.Px(f, 1), Layout.Scale(live), Geometry.Px(live, 1) } end
    local want, scale = read(), f:GetScale()
    Geometry.Share(f, 0.125)
    f:SetScale(scale * 0.125)
    local got = read()
    Geometry.Share(f, nil)
    f:SetScale(scale)
    for i = 1, 2 do T.near(got[i], want[i], 1e-9) end
    for i = 3, 4 do T.eq(got[i], want[i]) end
end)

-- How many frames and regions of the open preview show.
local function showing(f)
    local n = 0
    for _, list in ipairs({ { f:GetChildren() }, { f:GetRegions() } }) do
        for _, c in ipairs(list) do
            if c:IsShown() then n = n + 1 + (c.GetChildren and showing(c) or 0) end
        end
    end
    return n
end

T.test("immediate: a preview left partway is whole when its page comes back", function()
    for _, page in ipairs({ "target", "party", "raid" }) do
        local function whole(leave)
            local n
            local _, ns = load()
            measured(function()
                local W = ns.Workspace
                W.Open("general")
                stub.RunTimers()
                W.GROW_MS = 0
                W.HoldAhead(true)
                if leave then
                    for frames = 0, 3 do
                        W.Pick(page)
                        for _ = 1, frames do stub.RunTimersOnce() end
                        leave(W)
                    end
                end
                W.Pick(page)
                local win = W.Window()
                for _ = 1, 10 do stub.RunTimers() end
                T.eq(win.growing, nil, page .. " comes to an end")
                T.eq(win.world.ready, true, page .. " is measured")
                T.eq(win.scroll:GetAlpha(), 1, page .. " shows")
                n = showing(win.world.frame)
            end)
            return n
        end
        local want = whole()
        T.truthy(want > 5, page .. " draws")
        T.eq(whole(function(W) W.Pick("general") stub.RunTimersOnce() end), want, page .. " after another page")
        T.eq(whole(function(W) W.Close() W.Open("general") stub.RunTimersOnce() end), want, page .. " after the window closed")
        T.eq(whole(function(W) W.SelectTab(2) stub.RunTimersOnce() W.SelectTab(1) end), want, page .. " after another tab")
    end
end)

T.test("immediate: a preview that raises leaves its page shown", function()
    local _, ns = load()
    measured(function()
        local W = ns.Workspace
        W.Open("general")
        stub.RunTimers()
        W.Pick("target")
        local win = W.Window()
        local tab, draw = win.pageTab, win.pageTab.specimen
        tab.specimen = function() error("no preview") end
        stub.RunTimers()
        tab.specimen = draw
        T.eq(win.scroll:GetAlpha(), 1, "the page shows")
        T.eq(win.turn, nil)
        for i = #stub.errors, 1, -1 do stub.errors[i] = nil end
    end)
end)

T.test("immediate: nothing in a preview made ahead shows at an opacity of its own", function()
    local W, own = stub.Widget, {}
    local keep = {}
    for _, name in ipairs({ "SetIsFrameBuffer", "SetIgnoreParentAlpha" }) do
        local real = rawget(W, name)
        keep[name] = real or false
        W[name] = function(self, on, ...)
            own[self] = on or nil
            if real then return real(self, on, ...) end
        end
    end
    local ok, err = pcall(function()
        local DUI, ns = load()
        T.eq(DUI:Get("UnitFrames", "range.enabled"), true, "range fading is on")
        measured(function()
            ns.Workspace.Open("player")
            stub.RunTimers()
            local win = ns.Workspace.Window()
            for _ = 1, 200 do
                ns.Workspace.StepAhead()
                stub.RunTimers()
            end
            for f in pairs(own) do
                local p = f
                while p and p ~= win.p.frame do p = p:GetParent() end
                T.eq(p, nil, "one in the settings window")
            end
        end)
    end)
    for name, real in pairs(keep) do W[name] = real or nil end
    if not ok then error(err, 0) end
end)

T.test("immediate: a preview drawn smaller keeps its scale each time its page opens", function()
    local _, ns = load()
    measured(function()
        local W = ns.Workspace
        for _, width in ipairs({ 613, 700, 757, 811, 853, 900 }) do
            T.truthy(ns.XPBar.Set("w", width))
            W.Open("xp")
            stub.RunTimers()
            local world = W.Window().world
            local f = world.scale
            T.truthy(f < 1, width .. ": drawn smaller")
            for _ = 1, 3 do
                W.Pick("pet")
                stub.RunTimers()
                W.Pick("xp")
                T.eq(world.scale, f, width .. ": at once")
                stub.RunTimersOnce()
                T.eq(world.scale, f, width .. ": a frame later")
                stub.RunTimers()
            end
            W.Close()
        end
    end)
end)

T.test("immediate: a preview's frames read their live frame's scale as it is at every zoom, and no other frame does", function()
    local _, ns = load()
    local Layout, key = ns.Layout, ns.Player.KEY
    local real, mover = stub.Widget.GetEffectiveScale, Layout.MoverScale
    local cell = require("ffi").new("float[1]")

    -- The client answers a scale in 32 bits.

    stub.Widget.GetEffectiveScale = function(self)
        cell[0] = real(self)
        return tonumber(cell[0])
    end
    Layout.MoverScale = function() return 0.9765625 end
    local world, other = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
    other:SetScale(0.9765625 * 1.0000003)
    local ok, why = pcall(function()
        local stage = ns.WorkspacePreview.NewStage({ key })
        local alone, read = Layout.Scale(other), {}
        for _, zoom in ipairs({ 1, 0.991, 0.97, 0.813, 0.711, 0.633, 0.517, 0.309 }) do
            world:SetScale(zoom)
            stage.Show(world)
            stage.At(function() read[zoom] = Layout.Scale(stage.frame) end)
            T.eq(read[zoom], 0.9765625, "at zoom " .. zoom)
            T.eq(Layout.Scale(other), alone, "a live frame after it")
        end
        stage.Rest()
    end)
    stub.Widget.GetEffectiveScale, Layout.MoverScale = real, mover
    if not ok then error(why, 0) end
end)
