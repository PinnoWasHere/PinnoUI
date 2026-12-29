local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local QW = require("questworld")

-- The Quests tab's release cost with the quest surfaces populated (docs/tasks/p3-quests-review1.md
-- finding 8). lag_drag.lua's file r sweeps the tab in a world with no quest surface shown; these
-- fixtures show them: the quest page visited (open, then the map closed after the visit), and a
-- 40-quest journal and tracker. A release is the mouse-up alone: the setting's write, the page's
-- refresh and the surfaces' repaint. A release repaints only the pieces its layer draws that show
-- now; a hidden piece takes the look at Daylight UI's next fill of it, or as it shows.
--
-- Budgets, for the populated surfaces: POPULATED_RELEASE (199000) at Settings 100%, the General
-- window layers' release budget in lag_drag.lua (WINDOW_RELEASE); POPULATED_SCALED (360000) at a
-- larger Settings scale, where the page's own refresh costs more (about 67000 more at 200% with no
-- quest piece shown). lag_drag.lua holds the same sliders to CLOSED_SURFACE_RELEASE (119000) in its
-- world, where no quest surface shows; that budget does not apply here.
--
-- Before the fix (mouse-up, Lua instructions): the details button border 1 to 3 px after a visit
-- 383000 at 100% and 450200 at 200%, page shown, back on the list or the map closed alike (every
-- footer button and the whole page repainted); the journal border with 40 quests 226600 and 293800,
-- the tracker border 192900 and 260100; the worst Quests slider with the page shown 383000. After:
-- the details button border with the page shown 114600 and 181800, on the list or closed 112900 and
-- 164800; the journal border with 40 quests 134200 and 201400, the tracker border 104200 and
-- 171500; the worst Quests slider with the page shown 148600 (the details border size).

local POPULATED_RELEASE, POPULATED_SCALED = 199000, 360000

local function count(run)
    local jitOn = jit and jit.status()
    if jit then
        jit.off()
        jit.flush()
    end
    local ticks = 0
    debug.sethook(function() ticks = ticks + 1 end, "", 100)
    local ok, err = pcall(run)
    debug.sethook()
    if jit and jitOn then jit.on() end
    if not ok then error(err, 0) end
    return ticks * 100
end

-- The pointer at frac of the slider's track (test_windows_reach_perf.lua onTrack).
local function onTrack(c, frac)
    local hit = c.hit
    if hit:GetLeft() == nil then hit.GetLeft = function() return 100 end end
    if (hit:GetWidth() or 0) <= 0 and hit:GetNumPoints() >= 2 then
        local _, a, _, x1 = hit:GetPoint(1)
        local _, b, _, x2 = hit:GetPoint(2)
        if a == b and x2 > x1 then hit.GetWidth = function() return x2 - x1 end end
    end
    stub.cursorPos = { (hit:GetLeft() + frac * hit:GetWidth()) * hit:GetEffectiveScale(), 500 }
end

local function slider(ns, label)
    ns.Workspace.Open("windows")
    for tab = 1, 2 do
        ns.Workspace.SelectTab(tab)
        for _, row in ipairs(ns.Workspace.Window().page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.o and c.o.label == label then return c end
            end
        end
    end
    error("no slider " .. label)
end

-- Pressed at v's place on the track, then let go: the mouse-up's Lua instructions.
local function release(ns, label, v)
    local c = slider(ns, label)
    local o = c.o
    onTrack(c, (v - o.min) / (o.max - o.min))
    _G.IsMouseButtonDown = function() return true end
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    T.eq(c.drag, v, "fixture: the press holds " .. v)
    _G.IsMouseButtonDown = function() return false end
    local n = count(function() c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton") end)
    T.near(o.get(), v, 1e-9, "the release stored " .. v)
    return n
end

-- Every slider that draws on a quest surface: { label, value to release at }.
local function sliders(ns)
    local out = {}
    local W = ns.Style.WINDOW
    for _, l in ipairs(W.layers) do
        out[#out + 1] = { l[2] .. " (%)", l[3] >= 0.5 and 30 or 70 }
        if l[5] then out[#out + 1] = { (l.sizeLabel or l[2] .. " size") .. " (px)", l[4] == 1 and 3 or 1 } end
    end
    for _, l in ipairs(W.tracker) do
        out[#out + 1] = { l[2] .. (l[7] and " (%)" or " opacity (%)"), l[3] >= 0.5 and 30 or 70 }
        if l[5] then out[#out + 1] = { l[2] .. " size (px)", 1 } end
    end
    return out
end

local function scaled(ns, scale)
    ns.Workspace.Open("windows")
    ns.Workspace.Window().p.frame:SetScale(scale)
    ns.Workspace.Layout()
end

-- 40 quests over four zones, each with a counted objective, every one tracked.
local function forty()
    local out = {}
    for i = 1, 40 do
        local zone = ({ "Elwynn Forest", "Westfall", "Redridge Mountains", "Duskwood" })[(i - 1) % 4 + 1]
        out[i] = QW.quest(100 + i, "Quest " .. i, { zone = zone, level = 10 + i % 7, elite = i % 5 == 0,
            objs = { { text = "Thing: " .. (i % 4) .. "/4", have = i % 4, need = 4 } } })
    end
    return out
end

-- The quest page visited: a reward quest and an objective quest opened. where: "page" (the page
-- shown), "list" (back on the list) or "closed" (the map closed after the visit).
local function visited(where, scale)
    local _, ns, qns = Q.load()
    Q.set(ns, "enabled", true)
    local f = Q.open(qns)
    qns.Journal.ShowQuest(1)
    Q.settle()
    qns.Journal.ShowQuest(3)
    Q.settle()
    if where == "list" then
        qns.Journal.ShowList()
        Q.settle()
    elseif where == "closed" then
        QW.ShowLog(false)
        Q.settle()
        T.falsy(f:IsVisible(), "fixture: the journal closed")
    end
    if scale then scaled(ns, scale) end
    return ns, f, qns
end

-- Each release over the budget, listed; over() fails the test with all of them.
local overs = {}

local function measured(ns, label, to, what, scale)
    local budget = (scale or 1) > 1 and POPULATED_SCALED or POPULATED_RELEASE
    local n = release(ns, label, to)
    print(("  %s: %d"):format(what, n))
    if n > budget then overs[#overs + 1] = ("%s released in %d Lua instructions, budget %d"):format(what, n, budget) end
    R.noErrors()
    return n
end

local function over()
    local list = overs
    overs = {}
    T.eq(#list, 0, table.concat(list, "; "))
end

T.test("windows quests perf: the details button border after a quest visit, at Settings 100% and 200%", function()
    for _, scale in ipairs({ 1, 2 }) do
        for _, where in ipairs({ "page", "list", "closed" }) do
            local ns = visited(where, scale)
            measured(ns, "Button, field and tile border size (px)", 3,
                ("details button border 1 to 3, %s, Settings %d%%"):format(where, scale * 100), scale)
        end
    end
    over()
end)

T.test("windows quests perf: the journal and tracker borders with 40 quests", function()
    for _, scale in ipairs({ 1, 2 }) do
        local _, ns, qns = Q.load({ quests = forty() })
        Q.set(ns, "enabled", true)
        Q.open(qns)
        T.truthy(#qns.Journal.frame.list.stack.pieces >= 40, "fixture: 40 rows in the journal")
        scaled(ns, scale)
        measured(ns, "Border size (px)", 3, ("journal border 1 to 3, 40 quests, Settings %d%%"):format(
            scale * 100), scale)
        local _, ns2 = Q.load({ quests = forty() })
        Q.set(ns2, "enabled", true)
        Q.settle()
        scaled(ns2, scale)
        measured(ns2, "Border size (px)", 3,
            ("tracker border 1 to 3, 40 quests, Settings %d%%"):format(scale * 100), scale)
    end
    over()
end)

-- Every Quests slider's first release with the quest page shown after a visit, the tracker
-- populated: each within the budget.
T.test("windows quests perf: every slider released with the quest page shown", function()
    local _, ns0 = Q.load()
    local worst, at = 0, nil
    for _, s in ipairs(sliders(ns0)) do
        local n = measured(visited("page"), s[1], s[2], s[1] .. " to " .. s[2])
        if n > worst then worst, at = n, s[1] end
    end
    print(("  worst: %d (%s)"):format(worst, at))
    over()
end)

-- Every Quests slider released with every surface populated and shown at once: a 40-quest journal
-- list visited, the quest page open on a reward quest (its tiles dressed), a 40-quest tracker and
-- its card open. One load, each slider released once.
T.test("windows quests perf: every slider released with the list, reward tiles, tracker and card shown", function()
    for _, scale in ipairs({ 1, 2 }) do
        local quests = forty()
        for _, q in ipairs(Q.QUESTS) do quests[#quests + 1] = q end
        local _, ns, qns = Q.load({ quests = quests })
        Q.set(ns, "enabled", true)
        local f = Q.open(qns)
        T.truthy(#f.list.stack.pieces >= 40, "fixture: 40 rows in the journal")
        qns.Journal.ShowQuest(1)
        Q.settle()
        local tiles = Q.pieces(f, function(p) return rawget(p, "edge") and rawget(p, "spec") end)
        T.truthy(#tiles >= 2, "fixture: reward tiles shown")
        T.eq(tiles[1].edge:IsShown(), false, "fixture: dressed")
        qns.Clicks.Do("details", Q.trackerRow(qns.Tracker, 1).block.quest)
        Q.settle()
        T.truthy(qns.Details.card:IsShown(), "fixture: the card open")
        T.truthy(qns.Tracker.holder:IsVisible(), "fixture: the tracker shown")
        scaled(ns, scale)
        local worst, at = 0, nil
        for _, s in ipairs(sliders(ns)) do
            local n = measured(ns, s[1], s[2], ("%s to %d, all shown, Settings %d%%"):format(s[1], s[2], scale * 100), scale)
            if n > worst then worst, at = n, s[1] end
        end
        print(("  worst at Settings %d%%: %d (%s)"):format(scale * 100, worst, at))
    end
    over()
end)
