local stub = require("stub")
local R = require("reach")
local F = require("fit_world")
local TW = require("tooltip_world")

-- PenUltimate UI on a Daylight UI it was not tested on (Daylight.Fit, Compat.lua; docs/tasks/newer-daylight.yaml): what works stays on, what does not
-- is given back and told. Every internal gone or changed, one at a time, is in test_fit_needs_*.

local function noErrors() T.eq(F.errors(), "") end

-- The parts that do not work, in the order of the table.
local function off(ns)
    local parts, out = F.parts(ns), {}
    for _, p in ipairs(ns.Daylight.Fit.PARTS) do if parts[p[1]] ~= true then out[#out + 1] = p[1] end end
    return table.concat(out, " ")
end

local function drawn(ns, o, what)
    T.eq(ns.Windows.State(), "on", what .. ": windows")
    T.eq(ns.Shells.State(), "on", what .. ": boxes")
    T.truthy(ns.WindowButtons.On(o.button), what .. ": buttons")
    T.truthy(ns.WindowControls.On(o.check), what .. ": controls")
    T.truthy(ns.WindowInsides.On(), what .. ": insides")
    T.eq(o.section.line:IsShown(), false, what .. ": a heading's line")
    T.eq(ns.Tooltips.State(), "on", what .. ": tooltips")
    T.truthy(next(ns.Windows.Hooks()), what .. ": the Character window")
    T.truthy(ns.Windows.QuestHooks().qbox, what .. ": the tracker")
    T.truthy(ns.Windows.ListHooks().bagsLayout == nil or ns.Windows.ListHooks().bagsLayout, what .. ": the bags")
    for _, id in ipairs({ "level", "zone", "quest" }) do T.eq(ns.Banners.State(id), "on", what .. ": banner " .. id) end
end

for _, version in ipairs({ "3.4", "3.4.9", "3.5", "3.5.2" }) do
    T.test("fit: " .. version .. " has every part and nothing is said", function()
        local DUI, ns = F.load({ version = version })
        drawn(ns, F.play(DUI, ns), version)
        T.eq(off(ns), "")
        T.eq(#F.said(), 0, "no line in chat")
        noErrors()
    end)
end

T.test("fit: an aura button's shell, which has no background, never costs the boxes or the tooltips their look", function()
    local DUI, ns = F.load({ version = "3.5.2" })
    local S = DUI.Style
    S.Shell(CreateFrame("Button", nil, UIParent), { lean = true })
    local full, order = {}, {}
    for s in S.Shells() do table.insert(s.lean and order or full, s) end
    T.truthy(#order > 0 and #full > 0, "both kinds are there")
    for _, s in ipairs(full) do order[#order + 1] = s end
    S.Shells = function()
        local i = 0
        return function() i = i + 1 return order[i] end
    end
    DUI.API.minor = DUI.API.minor + 1                -- every part is judged afresh
    T.eq(off(ns), "")
    noErrors()
end)

for _, version in ipairs({ "3.6.0", "4.0.0" }) do
    T.test("fit: " .. version .. " with nothing changed keeps the look; the secure bag slots alone wait, and one line says so", function()
        local DUI, ns = F.load({ version = version })
        drawn(ns, F.play(DUI, ns), version)
        T.eq(off(ns), "slots")
        local lines = F.said()
        T.eq(#lines, 1, "one line")
        T.truthy(lines[1]:find("Daylight UI " .. version, 1, true), lines[1])
        T.truthy(lines[1]:find("this part until an update of PenUltimate UI brings it back: bag and bank slots. Nothing is broken.", 1, true), lines[1])
        noErrors()
    end)
end

T.test("fit: with the bag windows' switches off nothing is off that the player asked for, so nothing is said", function()
    local DUI, ns = F.load({ on = false })
    for _, id in ipairs({ "bags", "bank", "viewer" }) do ns.Daylight.SetOwn("windows." .. id .. "On", false) end
    ns.Daylight.SetOwn("windows.enabled", true)
    F.frames(3)
    T.eq(#F.said(), 0)
    ns.Daylight.SetOwn("windows.bagsOn", true)
    F.frames(3)
    T.eq(#F.said(), 1, "a switch turned on asks for them")
    T.eq(off(ns), "slots", "a data bar that was off is no changed one")
    DUI:Set("InfoPanel", "databar.enabled", true)
    F.frames(3)
    T.truthy(ns.Daylight.DataBar.Available(), "turned on, it is there")
    noErrors()
end)

T.test("fit: a login on the same version is silent, one on the next version is not", function()
    F.load()
    T.eq(#F.said(), 1)
    local function again(version)
        stub.FireEvent("PLAYER_LOGOUT")
        local db = _G.DaylightUIDB
        F.load({ version = version, db = db, on = false })
        return #F.said()
    end
    T.eq(again("3.6.0"), 0, "the same version")
    T.eq(again("3.7.0"), 1, "the next version")
end)

-- == Errors in play ==

-- Each: the part, the function of PenUltimate UI's adapter that raises (what a changed internal does to it), and what makes it run.
local RAISE = {
    { "buttons", function(ns) return ns.Daylight.Buttons, "Unit" end, function(DUI) F.window(DUI, "Another" .. math.random(1e9)) end,
        function(ns) return ns.WindowButtons.Dressed() > 0 end },
    { "controls", function(ns) return ns.WindowControls, "Paint" end, function(DUI) F.window(DUI, "Another" .. math.random(1e9)) end,
        function(ns, o) return ns.WindowControls.On(o.check) end },
    { "boxes", function(ns) return ns.Daylight.Shells, "Read" end, function(DUI) F.window(DUI, "Another" .. math.random(1e9)) end,
        function(ns) return ns.Shells.State() == "on" end },
    { "insides", function(ns) return ns.Windows.Kit, "IsTile" end, function(_, o) o.stack:End() end,
        function(ns) return ns.WindowInsides.On() end },
    { "quests", function(ns) return ns.Daylight.Windows.Quests, "Tracker" end, function() stub.quests.Tracker.FitBox(100) end,
        function(ns) return ns.Windows.QuestHooks().qbox ~= nil end },
    { "banner.level", function(ns) return ns.Style, "GainText" end, function() stub.qol.LevelUp.Play(28, 18, 15, 1, 0, 2, 0, 1, 0) end,
        function(ns) return ns.Banners.State("level") == "on" end },
}

for _, r in ipairs(RAISE) do
    local id = r[1]
    T.test("fit: " .. id .. " that keeps raising goes off for the session, gives back what it held, and says so once", function()
        local function run(version)
            local DUI, ns = F.load({ version = version, on = false })
            local o = F.window(DUI)
            local before = R.snap(o.f)
            ns.Daylight.SetOwn("windows.enabled", true)
            F.frames(5)
            T.truthy(r[4](ns, o), version .. " fixture: on")
            local said = #F.said()
            local t, name = r[2](ns)
            t[name] = function() error("Daylight UI changed this") end
            for _ = 1, 6 do
                r[3](DUI, o)
                F.frames(2)
            end
            return ns, o, before, said
        end
        local ns, o, before, said = run("3.6.0")
        T.falsy(ns.Daylight.Fit.Ok(id), "off")
        T.falsy(r[4](ns, o), "not drawn")
        T.eq(#F.said(), said + 1, table.concat(F.said(), " | "))
        T.truthy(F.said()[said + 1]:find(ns.Daylight.Fit.Words(id), 1, true), F.said()[said + 1])
        for _, p in ipairs(ns.Daylight.Fit.PARTS) do
            local fell = p[1] == id or p[1] == "slots" or p.after == id
            T.eq(ns.Daylight.Fit.Ok(p[1]), not fell, p[1])
        end
        T.eq(ns.Windows.State(), "on", "the windows stay on")

        -- With the windows' look off as well, the window is as Daylight UI drew it before the look came.

        ns.Daylight.SetOwn("windows.enabled", false)
        F.frames(5)
        R.sameSnap(before, R.snap(o.f), id)

        ns = run("3.4")
        T.truthy(ns.Daylight.Fit.Ok(id), "on a tested version it stays, and its error is reported")
        T.truthy(F.errors():find("Daylight UI changed this", 1, true), "reported")
        T.eq(#F.said(), 0)
    end)
end

T.test("fit: a button given back by its errors shows Daylight UI's pieces at once, in a fight too", function()
    local DUI, ns = F.load({ on = false })
    local o = F.window(DUI)
    local before = R.snap(o.button)
    ns.Daylight.SetOwn("windows.enabled", true)
    F.frames(5)
    T.eq(o.button.outline:IsShown(), false, "fixture: dressed")
    stub.EnterCombat()
    for _ = 1, 3 do ns.Daylight.Fit.Fault("buttons") end
    F.frames(2)
    R.sameSnap(before, R.snap(o.button), "the button")
    T.eq(ns.Shells.State(), "on", "the boxes stay")
end)

T.test("fit: the tooltips' border given back by its errors is Daylight UI's at once, on the open tooltip", function()
    local _, ns, TT = TW.load("simple", { version = "3.6.0" })
    local tip = TW.fill(Enum.TooltipDataType.Unit, { "Jaina", "Level 60 Mage" })
    F.frames(2)
    local s = TT.Tooltip.Shell(tip)
    local before = TW.colors(s)
    ns.Daylight.SetOwn("windows.enabled", true)
    ns.Daylight.SetOwn("tooltips.enabled", true)
    F.frames(3)
    T.truthy(ns.Tooltips.On(s), "fixture: dressed")
    for _ = 1, 3 do ns.Daylight.Fit.Fault("tooltips") end
    F.frames(2)
    T.eq(ns.Tooltips.State(), "off")
    T.deq(TW.colors(s), before, "the box")
end)

-- == A piece that is no texture ==

T.test("fit: a button of Daylight UI's whose piece became a frame is left alone, and never hidden", function()
    local DUI, ns = F.load({ change = function(DUI)
        local look = DUI.Widgets.ButtonLook
        DUI.Widgets.ButtonLook = function(b, s, ...)
            local a = look(b, s, ...)
            local at = s or b
            if type(at) == "table" and at.fill then at.fill = CreateFrame("Button", nil, b) end
            return a
        end
    end })
    local b = DUI.Widgets.ButtonLook and CreateFrame("Button", nil, UIParent)
    for _ = 1, 3 do
        b = DUI.Widgets.Button(UIParent, "Accept")
        F.frames(3)
        T.falsy(ns.WindowButtons.On(b), "not dressed")
        T.truthy(b.fill:IsShown(), "the frame shows")
    end
    F.frames(3)
    T.falsy(ns.Daylight.Fit.Ok("buttons"), "off after the third")
end)

-- == The page ==

local function control(ns, page, label, tab)
    ns.Workspace.Open(page)
    local w = ns.Workspace.Window()
    if tab then for _, b in ipairs(T.sections(w)) do if b.text:GetText() == tab then b:GetScript("OnClick")() end end end
    F.frames(2)
    w = ns.Workspace.Window()
    if not label then return w.switch.o end
    for _, row in ipairs(w.page.rows) do
        for _, c in ipairs(row.controls or {}) do if c and c.o.label == label then return c.o end end
    end
    error("no control " .. label)
end

T.test("fit: the switch of a part that is off rests with the reason; one that still does something says what is missing", function()
    local TipText
    local _, ns = F.load({ change = function(DUI)
        F.hide(DUI:GetModule("Quests").ns.Journal, "FillList", nil)
        F.hide(DUI:GetModule("QoL").ns.ZoneTitle, "WIDTH", nil)
        F.hide(DUI:GetModule("Tooltip").ns.Tooltip, "Skin", nil)
        F.hide(DUI:GetModule("Professions").ns.List, "Render", nil)
    end })
    TipText = ns.Controls.TipText
    local WHY = "This PenUltimate UI was not made for Daylight UI 3.6.0. Daylight UI draws this until an update of PenUltimate UI brings it back."
    local function rests(o, what)
        T.truthy(o.disabled(), what .. " rests")
        T.eq(TipText(o), WHY, what)
    end
    rests(control(ns, "windows", "Quest tracker"), "the tracker")
    rests(control(ns, "tooltips"), "the tooltips")
    rests(control(ns, "banners", "PenUltimate UI's look", "Zone title"), "the zone title")
    T.falsy(control(ns, "banners", "PenUltimate UI's look", "Level up").disabled(), "the level up banner")
    T.falsy(control(ns, "banners").disabled(), "the banners' own switch")
    T.falsy(control(ns, "windows").disabled(), "the windows' own switch")
    local map = control(ns, "windows", "World map and quest journal")
    T.falsy(map.disabled(), "the map keeps its switch")
    T.truthy(TipText(map):find("the quest", 1, true), TipText(map))
    local bags = control(ns, "windows", "Bags and bank")
    T.falsy(bags.disabled(), "the bags")
    T.truthy(TipText(bags):find("which draws bag and bank slots itself until an update.", 1, true), TipText(bags))
    T.truthy(TipText(control(ns, "windows", "Professions")):find("some of the insides of the Professions window", 1, true))
    local guild = control(ns, "windows", "Guild and social")
    T.falsy(TipText(guild):find("3.6.0", 1, true), "nothing is missing there")
    noErrors()
end)

T.test("fit: an API of another major version is told of by Daylight UI, and PenUltimate UI does nothing", function()
    _G.PenUltimateUI = nil
    pcall(F.load, { on = false, change = function(DUI) DUI.API.major = 2 end })
    T.isnil(rawget(_G, "PenUltimateUI"), "not loaded")
    T.truthy(table.concat(stub.chat, "\n"):find("PenUltimate UI", 1, true), "a line names it")
end)

T.test("fit: while PenUltimate UI is off for a reload its fit is not told, and the reason is said once", function()
    local _, ns = F.load({ version = "3.6.0" })
    F.frames(3)
    local fits = #F.said()
    local function reasons()
        local n = 0
        for _, m in ipairs(stub.chat) do if tostring(m):find("PenUltimate UI is off until you reload", 1, true) then n = n + 1 end end
        return n
    end
    local real, now = GetTime, GetTime()
    _G.GetTime = function() return now end
    ns.Daylight.StandDown("finish the import", function() return true end)
    for _ = 1, 3 do
        now = now + 1
        ns.Compat.Tell()
        F.frames(1)
    end
    _G.GetTime = real
    T.eq(reasons(), 1, "the reason")
    T.eq(#F.said(), fits, "the fit")
end)
