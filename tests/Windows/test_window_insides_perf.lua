local stub = require("stub")
local R = require("reach")
local C = require("controls_world")
local L = require("parts_lists")

-- What the insides of the windows outside the 14 cost (docs/tasks/windows-insides.yaml): Lua instructions of the whole call with the JIT off,
-- Daylight UI's own among them, with Everything else off and on. Budgets are the measure plus a fifth.
--
-- Measured 2026-12-24, off and on: mail opened 2,061,400 and 2,325,500, refilled 502,000 and 524,200; the groups opened 646,500 and 829,700, a
-- pick 66,900 and 99,400; the table's 40 scrolls 870,600 and 1,174,000, refilled 87,800 and 118,800.
-- The groups opened again 2026-12-28, with the title on its tag: 696,900 and 988,000.
-- The pick again 2026-12-28: 69,800 and 120,500, of which the comic button animations are 1,100.

local BUDGET = {
    ["mail, 50 letters: opened"] = 2790000, ["mail, 50 letters: refilled"] = 630000,
    ["group finder: groups opened"] = 996000, ["group finder: a pick"] = 145000,
    ["1000 rows with icons and bars: 40 scrolls of 3 rows"] = 1410000, ["1000 rows with icons and bars: refilled"] = 143000,
}

local function within(what, off, on)
    print(("    %s: %d off, %d on"):format(what, off, on))
    T.truthy(on <= BUDGET[what], what .. " within " .. BUDGET[what] .. ": " .. on)
end

local function windows(ns, is)
    R.set(ns, "otherOn", is)
    R.set(ns, "enabled", true)
    L.frame(60)
end

T.test("insides cost: the mailbox opened and refilled", function()
    local MW = require("mailworld")
    local letters, open, refill = {}, {}, {}
    for i = 1, 50 do letters[i] = { sender = "Mira " .. i, subject = "Letter " .. i, money = i % 2 == 0 and 100 or nil } end
    for _, is in ipairs({ false, true }) do
        local _, ns = R.load(MW.world({ letters = letters }))
        windows(ns, is)
        open[is] = L.count(function()
            MW.Open()
            L.frame(30)
        end)
        refill[is] = L.count(function() stub.mail.Inbox.Render() end)
        R.noErrors()
    end
    within("mail, 50 letters: opened", open[false], open[true])
    within("mail, 50 letters: refilled", refill[false], refill[true])
end)

T.test("insides cost: the group finder opened and a group picked", function()
    local LW = require("lfgworld")
    local open, pick = {}, {}
    for _, is in ipairs({ false, true }) do
        local _, ns = R.load(LW.world({}))
        windows(ns, is)
        LW.Toggle(1)
        L.frame(30)
        open[is] = L.count(function()
            stub.Key(function() stub.lfg.Window.ShowTab("find", true) end)
            L.frame(40)
        end)
        local row = L.pieces(stub.lfg.Browse.page.stack, function(p) return p.pickEdge ~= nil end)[1]
        pick[is] = L.count(function() row:GetScript("OnClick")(row, "LeftButton") end)
        R.noErrors()
    end
    within("group finder: groups opened", open[false], open[true])
    within("group finder: a pick", pick[false], pick[true])
end)

-- The auction house's results and the meter's breakdown are both a Parts.Table, which hands its frames to other rows as it scrolls.

T.test("insides cost: a long table scrolled and refilled", function()
    local scroll, refill = {}, {}
    for _, is in ipairs({ false, true }) do
        local DUI, ns = C.load(false)
        windows(ns, is)
        local P, W = DUI.Win.Parts, DUI.Widgets
        local f = DUI.Win.New({ name = "SomeNewWindow", w = 600, h = 500 })
        f:Show()
        local function make(b)
            P.ItemIcon(b, 20)
            b.bar = W.Bar(b)
        end
        local function fill(b, d)
            P.SetItemIcon(b, 1, d.quality)
            W.BarAccent(b.bar)
        end
        local t = P.Table(f, { head = { { id = "name", text = "Name", fill = true } }, make = { line = make }, fill = { line = fill } })
        local rows = {}
        for i = 1, 1000 do rows[i] = { kind = "line", quality = i % 5 } end
        t:SetRows(rows)
        refill[is] = L.count(function() t:SetRows(rows, true) end)
        scroll[is] = L.count(function() for i = 1, 40 do t:Scroll(i * 3 * P.LINE) end end)
        R.noErrors()
    end
    within("1000 rows with icons and bars: 40 scrolls of 3 rows", scroll[false], scroll[true])
    within("1000 rows with icons and bars: refilled", refill[false], refill[true])
end)

T.test("insides cost: nothing runs at rest", function()
    local DUI = C.load()
    local f = DUI.Win.New({ name = "SomeNewWindow", w = 600, h = 500 })
    f:Show()
    local s = DUI.Win.Parts.Stack(f, {})
    s:Begin()
    s:Section("Heading")
    s:Line({ text = "One", picked = true })
    s:End()
    L.frame(60)
    local real, asked = C_Timer.After, 0
    C_Timer.After = function(...)
        asked = asked + 1
        return real(...)
    end
    L.frame(20)
    C_Timer.After = real
    T.eq(asked, 0, "no timer goes on")
    R.noErrors()
end)
