local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local QW = require("questworld")

-- docs/tasks/windows-one-look.yaml, review 2: a tracker bar whose row folds or is reused, the journal's search
-- box on a scale change, a sample tag's cut, and a color picker left open after Settings closes.

local function count(t, name, hear, fn)
    local was, n = t[name], 0
    t[name] = function(...)
        if hear(...) then n = n + 1 end
        return was(...)
    end
    local ok, err = pcall(fn)
    t[name] = was
    if not ok then error(err, 0) end
    return n
end

-- == A 11: a tracker bar in its row's spares (Rows.lua) ==

local function progress()
    local DUI, ns, qns = Q.load({ quests = {
        QW.quest(1, "The Defias Brotherhood", { zone = "Westfall", level = 12, pct = 45,
            objs = { { text = "Defias driven back: 45%", type = "progressbar" } } }),
    } })
    Q.settle()
    local row = Q.trackerRow(qns.Tracker, 1)
    local bar
    for _, l in pairs(row.lines) do if l.kind == "bar" then bar = l.bar end end
    T.truthy(bar, "fixture: a progress bar")

    -- In the client a bar's color is its fill's vertex color, and ends a gradient on it.

    local fill, set = bar:GetStatusBarTexture(), bar.SetStatusBarColor
    function bar:SetStatusBarColor(r, g, b, a)
        set(self, r, g, b, a)
        fill.__vertex, fill.__gradient = { r, g, b, a }, nil
    end
    qns.Tracker.Queue(false)
    Q.settle()

    local back = DUI.Style.BarBack(bar)
    local function drawn()
        local out = { tostring(fill:GetTexture()), tostring(back:IsShown()) }
        local g = fill.__gradient
        for i = 2, g and 3 or 1 do for _, k in ipairs({ "r", "g", "b", "a" }) do out[#out + 1] = ("%.4f"):format(g[i][k]) end end
        if not g then for _, v in ipairs(R.vc(fill)) do out[#out + 1] = ("%.4f"):format(v) end end
        return table.concat(out, " ")
    end
    local native = drawn()
    local w = { ns = ns, Tr = qns.Tracker, row = row, bar = bar }
    function w.plain(what)
        T.eq(drawn(), native, what .. ": as Daylight UI drew it")
        local s = ns.Windows.StandIn(back)
        T.falsy(s and s:IsShown(), what .. ": no PenUltimate UI track")
    end
    function w.dressed(what)
        local g = fill.__gradient
        T.truthy(g, what .. ": the class pair")
        R.near({ g[3].r, g[3].g, g[3].b }, Q.values(ns).fill.pair[1], what .. ": its light end")
        T.eq(back:IsShown(), false, what .. ": Daylight UI's empty part hidden")
        T.eq(ns.Windows.StandIn(back):IsShown(), true, what .. ": PenUltimate UI's track")
    end
    function w.fold()
        w.Tr.ToggleFold("q1")
        Q.settle()
    end
    function w.spare() return row.spare.bar and row.spare.bar[1] and row.spare.bar[1].bar == bar end
    return w
end

T.test("one look review2 A11: a folded quest's bar goes back, and is dressed again as it unfolds", function()
    local w = progress()
    Q.set(w.ns, "enabled", true)
    w.dressed("on")
    w.fold()
    T.truthy(w.spare(), "fixture: the bar is in the row's spares")
    w.plain("folded")
    Q.set(w.ns, "trackColor", { 0.1, 0.9, 0.1 })
    w.plain("a new look leaves it")
    w.fold()
    T.falsy(w.spare(), "fixture: the same bar came back")
    w.dressed("unfolded")
    T.eq(w.ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("one look review2 A11: a popup in a progress quest's row leaves Daylight UI its bar", function()
    local w = progress()
    Q.set(w.ns, "enabled", true)
    local quest = QW.state.quests[1]
    quest.watched = false
    stub.FireEvent("QUEST_WATCH_LIST_CHANGED")
    Q.settle()
    T.truthy(w.spare(), "fixture: the row was freed")
    QW.state.titles = { [77] = "Westfall Stew" }
    QW.state.popups = { { 77, "OFFER" } }
    stub.FireEvent("QUEST_FINISHED")
    Q.settle()
    T.truthy(w.Tr.frames["popup:77"] == w.row, "fixture: the popup took the row")
    w.plain("under a popup")
    QW.state.popups = {}
    stub.FireEvent("QUEST_FINISHED")
    Q.settle()
    quest.watched = true
    stub.FireEvent("QUEST_WATCH_LIST_CHANGED")
    Q.settle()
    T.truthy(w.Tr.frames["quest:1"] == w.row and not w.spare(), "fixture: the quest took it back")
    w.dressed("tracked again")
    R.noErrors()
end)

T.test("one look review2 A11: the windows turned off while a quest is folded leave its bar Daylight UI's", function()
    local w = progress()
    Q.set(w.ns, "enabled", true)
    w.fold()
    Q.set(w.ns, "enabled", false)
    w.plain("off")
    w.fold()
    w.plain("unfolded")
    T.eq(w.ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == A 12: the journal's search box on a scale change ==

T.test("one look review2 A12: the search box's border hangs on its box, a whole number of px at a new size and scale", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    Q.set(ns, "enabled", true)
    local o = ns.Windows.Field(f.list.search)
    T.truthy(o and o:IsShown(), "fixture: PenUltimate UI's field")
    local function held(what)
        Q.settle()
        local px = ns.Geometry.Px(f.list.search, Q.values(ns).buttonEdge.size)
        T.near(-select(5, o.edges.top:GetPoint(2)), px, 1e-6, what .. ": the top's thickness")
        T.near(select(4, o.edges.left:GetPoint(2)), px, 1e-6, what .. ": the left's")
        for _, k in ipairs({ "left", "right", "top", "bottom" }) do T.eq(select(2, o.edges[k]:GetPoint(1)), o, what .. ": anchored, " .. k) end
    end
    held("at first")
    f:SetSize(f:GetWidth() + 40, f:GetHeight())
    held("a new size")
    f:SetScale(1.3)
    held("a new scale")
    R.noErrors()
end)

-- == B 4: the sample tag's cut ==

T.test("one look review2 B4: the sample tag's cut is Daylight UI's at every scale", function()
    local _, ns, qns = Q.load()
    ns.Workspace.Open("windows")
    ns.Workspace.SelectTab(2)
    stub.RunTimers()
    local WP, Px = ns.WindowPreview, ns.Geometry.Px
    local s = WP.Sample("tracker")
    local tag
    for _, p in ipairs(s.parts) do if p.name == "tag" then tag = p.frame end end
    local live = CreateFrame("Frame", nil, UIParent)
    local unit = Px(live, 1)
    for i = 50, 250 do
        local scale = i / 100

        -- A live tag whose UI unit takes scale px.

        live:SetScale(scale * unit)
        T.near(Px(live, 1), 1 / scale, 1e-6, "fixture: a unit is " .. scale .. " px")
        local w, h, look = WP.TrackerSize()
        s.Draw(w, h, scale, WP.Values(), look)
        local strip
        for _, r in ipairs({ tag:GetRegions() }) do if r.__type == "Texture" then strip = strip or r end end
        T.near((tag:GetWidth() - strip:GetWidth()) / Px(tag, 1), qns.Look.TagCut(live) / Px(live, 1), 1e-3, "at " .. scale)
    end
    R.noErrors()
end)

-- == B 5: a color picker left open ==

T.test("one look review2 B5: a pick after Settings closes is stored and draws nothing until it opens", function()
    local _, ns, qns = Q.load()
    Q.set(ns, "enabled", true)
    ns.Workspace.Open("windows")
    ns.Workspace.SelectTab(2)
    stub.RunTimers()
    local c
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, x in ipairs(row.controls or {}) do if x and x.o.label == "Tag background (%)" then c = x end end
    end
    T.truthy(c, "fixture: the tag's color")
    local s, picked = ns.WindowPreview.Sample("tracker"), nil
    local open = ns.Daylight.OpenColorPicker
    ns.Daylight.OpenColorPicker = function(_, set) picked = set return true end
    c.tint.hit:GetScript("OnClick")(c.tint.hit, "LeftButton")
    ns.Daylight.OpenColorPicker = open
    T.truthy(picked, "fixture: the picker opened")

    local function any() return true end
    local function draws(rgb) return count(c, "Paint", any, function() picked(rgb) end) end
    local function previews(rgb) return count(s, "Draw", any, function() picked(rgb) end) end
    T.truthy(previews({ 0.2, 0.3, 0.4 }) > 0, "open: the preview follows")
    T.truthy(draws({ 0.3, 0.3, 0.4 }) > 0, "and the control")
    ns.Workspace.Close()
    T.eq(previews({ 0.9, 0.1, 0.1 }), 0, "closed: no preview")
    T.eq(draws({ 0.1, 0.9, 0.1 }), 0, "no control")
    R.near(ns.mod.db.windows.trackerTagColor, { 0.1, 0.9, 0.1 }, "stored")
    R.near(R.vc(Q.trackerRow(qns.Tracker, 1).lines.title.tag.fill), { 0.1, 0.9, 0.1 }, "and the live tag wears it")
    T.truthy(count(s, "Draw", any, function()
        ns.Workspace.Open("windows")
        stub.RunTimers()
    end) > 0, "opened again: drawn")
    R.near(c.colors.tint, { 0.1, 0.9, 0.1 }, "the control shows the pick")
    R.noErrors()
end)
