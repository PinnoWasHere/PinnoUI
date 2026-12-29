local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local QW = require("questworld")
local L = require("parts_lists")
local PW = require("craftworld")
local P = require("parity")

-- docs/tasks/windows-one-look.yaml, review 1: an older profile's shared sizes and stripped colors, the quest
-- journal's search box, the tracker's progress bars, work done twice, and the sample window's colors and tint.

local function load(saved)
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        _G.DaylightUIDB = saved and { profiles = { Default = { modules = { PinnoUI = { windows = saved } } } } } or nil
    end })
    stub.RunTimers()
    return ns
end

local function upgraded(ns, w)
    w.schema = 4
    local p = { modules = { PinnoUI = { windows = w } } }
    ns.Windows.Upgrade(p)
    return p.modules.PinnoUI.windows
end

-- Runs fn with t[name] heard by hear(...).
local function heard(t, name, hear, fn)
    local was = t[name]
    t[name] = function(...)
        hear(...)
        return was(...)
    end
    local ok, err = pcall(fn)
    t[name] = was
    if not ok then error(err, 0) end
end

local GREEN = { 0.1, 0.9, 0.1 }

-- == A 1, 2, 10: an older profile ==

T.test("one look review1 A1: a size of a layer that shares another's now goes to that one, unless it holds the player's", function()
    local ns = load()
    for _, k in ipairs({ "ruleSize", "footerSize", "kitGroupRuleSize" }) do
        T.eq(upgraded(ns, { [k] = 3 }).sectionSize, 3, k)
    end
    for _, k in ipairs({ "kitTileEdgeSize", "kitSearchEdgeSize", "kitButtonEdgeSize" }) do
        T.eq(upgraded(ns, { [k] = 3 }).buttonEdgeSize, 3, k)
    end
    local w = upgraded(ns, { ruleSize = 3, sectionSize = 2, kitTileEdgeSize = 4, kitButtonEdgeSize = 2 })
    T.eq(w.sectionSize, 2, "the section rules' own size stays")
    T.eq(w.buttonEdgeSize, 2, "and the button border's")
    T.isnil(w.ruleSize)
    T.isnil(w.kitTileEdgeSize)
    T.eq(upgraded(ns, { ruleSize = 0 }).sectionSize, 0, "a size of 0 too")
    for _ = 1, 5 do
        T.eq(upgraded(ns, { kitGroupRuleSize = 4, footerSize = 3, ruleSize = 2 }).sectionSize, 2, "the header rule's first")
    end
    T.isnil(upgraded(ns, { npcTileEdgeSize = 3 }).buttonEdgeSize, "one kind of window's alone is dropped")

    -- The profile in use, with this build's defaults filled in before the change runs.

    ns = load({ schema = 4, ruleSize = 3, kitTileEdgeSize = 2 })
    T.eq(ns.mod.db.windows.sectionSize, 3)
    T.eq(ns.mod.db.windows.buttonEdgeSize, 2)
    R.noErrors()
end)

T.test("one look review1 A2: a color saved without its default channels keeps the player's color", function()
    local ns = load({ schema = 4, kitButtonColor = { 1 }, kitTileColor = { [2] = 0.5 } })
    local w, d = ns.mod.db.windows, ns.DEFAULTS.windows
    T.deq(w.buttonColor, { 1, d.buttonColor[2], d.buttonColor[3] })
    T.deq(w.tileColor, { d.tileColor[1], 0.5, d.tileColor[3] })
    local v = ns.Style.WindowValues(function(k) return w[k] end, "WARRIOR")
    T.deq(v.button.color, { 1, d.buttonColor[2], d.buttonColor[3] }, "drawn at the first login")
    R.noErrors()
end)

T.test("one look review1 A10: a secret channel is never compared", function()
    local ns = load()
    local d = ns.DEFAULTS.windows
    local w = upgraded(ns, { kitButtonColor = { stub.Secret(1), 0, 0 }, kitTileColor = { 1, 0, 0 },
        tileColor = { d.tileColor[1], stub.Secret(0.2), d.tileColor[3] } })
    T.isnil(w.buttonColor, "dropped")
    T.isnil(w.kitButtonColor)
    T.isnil(w.kitTileColor)
    R.noErrors()
end)

-- == A 3: the quest journal's search box ==

T.test("one look review1 A3: the journal's search box takes the shared field, follows its settings and goes back", function()
    local _, ns, qns = Q.load()
    local f = Q.open(qns)
    local e = f.list.search
    e:SetSize(180, 24)
    local before = R.snap(f.list)
    Q.set(ns, "enabled", true)
    for _, k in ipairs({ "bg", "edge", "lit" }) do T.eq(e[k]:IsShown(), false, "Daylight UI's " .. k .. " hidden") end
    local o = ns.Windows.Field(e)
    T.truthy(o and o:IsShown(), "PinnoUI's field")
    o:SetSize(180, 24)                              -- the fake game lays no anchored frame out
    local v = Q.values(ns)
    L.paints(o.well, v.search.color, 1, "background")
    L.paints(o.edges.top, v.fieldEdge.color, 1, "border")
    T.isnil(o:GetScript("OnSizeChanged"), "no script inside the game's map")
    Q.set(ns, "fieldEdgeColor", GREEN)
    L.paints(o.edges.top, GREEN, 1, "border recolored")
    Q.set(ns, "buttonEdgeSize", 3)
    T.near(o.edges.top:GetHeight() > 0 and o.edges.top:GetHeight() or select(5, o.edges.top:GetPoint(2)) * -1,
        L.px(e, 3), 1e-6, "and resized")
    local painted = 0
    heard(ns.Render, "BoxPrintLay", function(print) if print == o.print then painted = painted + 1 end end, function()
        Q.set(ns, "searchFocusAlpha", 0.4)
    end)
    T.truthy(painted > 0, "the focus line follows")
    Q.set(ns, "journalOn", false)
    T.falsy(o:IsShown())
    R.sameSnap(before, R.snap(f.list), "journal off")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

-- == A 4: the tracker's progress bars ==

local function progress()
    local DUI, ns, qns = Q.load({ quests = {
        QW.quest(1, "The Defias Brotherhood", { zone = "Westfall", level = 12, elite = true, pct = 45,
            objs = { { text = "Defias driven back: 45%", type = "progressbar" } } }),
        QW.quest(2, "Westfall Stew", { zone = "Westfall", level = 12, objs = { { text = "Okra: 1/3", have = 1, need = 3 } } }),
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
        fill.__vertex, fill.__gradient, fill.__vertexAlpha = { r, g, b, a }, nil, stub.AlphaRule and a or nil
    end
    qns.Tracker.Queue(false)
    Q.settle()
    return DUI, ns, qns, bar, row
end

-- What a bar draws: each region Daylight UI made that shows, with its color, gradient and file.
local function drawn(bar)
    local out = {}
    for i, r in ipairs({ bar:GetRegions() }) do
        if r:IsShown() then
            local g, line = r.__gradient, { i, tostring(r:GetTexture()), unpack(R.vc(r)) }
            for e = 2, g and 3 or 1 do for _, k in ipairs({ "r", "g", "b", "a" }) do line[#line + 1] = g[e][k] end end
            for j = 3, #line do line[j] = ("%.4f"):format(line[j]) end
            out[#out + 1] = table.concat(line, " ")
        end
    end
    out[#out + 1] = table.concat({ bar:GetStatusBarColor() }, " ")
    return table.concat(out, "\n")
end

T.test("one look review1 A4: a tracker progress bar takes the shared progress colors, follows them, and goes back", function()
    stub.AlphaRule = true
    local ok, err = pcall(function()
        for _, sweep in ipairs({ false, true }) do
            local DUI, ns, qns, bar, row = progress()
            if sweep then
                DUI.Style.AccentSweep = function() return "daylight" end
                qns.Tracker.Queue(false)
                Q.settle()
            end
            local fill, back = bar:GetStatusBarTexture(), DUI.Style.BarBack(bar)
            local native, file = drawn(bar), fill:GetTexture()
            Q.set(ns, "enabled", true)
            local v = Q.values(ns)
            local g = fill.__gradient
            T.truthy(g, "the class pair")
            R.near({ g[3].r, g[3].g, g[3].b }, v.fill.pair[1], "the fill's light end")
            R.near({ g[2].r, g[2].g, g[2].b }, v.fill.pair[2], "and its dark end")
            T.eq(fill:GetTexture(), DUI.Style.BarFile("fill", DUI.Style.BarSlot(bar)), "in the player's bar texture")
            local track = ns.Windows.StandIn(back)
            T.eq(back:IsShown(), false, "Daylight UI's empty part hidden")
            L.paints(track, v.track.color, v.track.alpha, "track")
            Q.set(ns, "trackColor", GREEN)
            L.paints(track, GREEN, v.track.alpha, "track recolored")
            Q.set(ns, "fillSource", "custom")
            Q.set(ns, "fillColor", GREEN)
            g = fill.__gradient
            R.near({ g[3].r, g[3].g, g[3].b }, GREEN, "fill recolored")

            -- Daylight UI paints the row again; the look stays.

            qns.Tracker.Queue(false)
            Q.settle()
            R.near({ fill.__gradient[3].r, fill.__gradient[3].g, fill.__gradient[3].b }, GREEN, "after a repaint")
            Q.set(ns, "enabled", false)
            T.eq(drawn(bar), native, "off: as Daylight UI drew it")
            T.eq(fill:GetTexture(), file)
            T.eq(ns.Windows.Pending(), 0)
            T.truthy(row:IsShown())
            R.noErrors()
        end
    end)
    stub.AlphaRule = nil
    if not ok then error(err, 0) end
end)

T.test("one look review1 A4: with the version check lost, a tracker bar goes back as it was last drawn", function()
    local DUI, ns, _, bar = progress()
    local fill, back = bar:GetStatusBarTexture(), DUI.Style.BarBack(bar)
    local file, c = fill:GetTexture(), { bar:GetStatusBarColor() }
    Q.set(ns, "enabled", true)
    DUI.API.minor = 31
    Q.set(ns, "bodyAlpha", 0.5)
    T.eq(ns.Windows.State(), "off")
    T.isnil(fill.__gradient)
    R.near(R.vc(fill), c, "the fill")
    T.eq(fill:GetTexture(), file)
    T.eq(back:IsShown(), true)
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("one look: the tracker's tags keep a blue of their own, apart from the chips'", function()
    local _, ns, qns = Q.load()
    Q.set(ns, "enabled", true)
    local tag = Q.trackerRow(qns.Tracker, 1).lines.title.tag.fill
    local function is(c, a, what)
        R.near(R.vc(tag), c, what)
        T.near(R.vc(tag)[4], a, 1e-6, what)
    end
    is(ns.Style.Hex("6a9de5"), 0.30, "as shipped")
    Q.set(ns, "chipColor", GREEN)
    is(ns.Style.Hex("6a9de5"), 0.30, "the chips' color leaves them")
    Q.set(ns, "trackerTagColor", GREEN)
    Q.set(ns, "trackerTagAlpha", 0.8)
    is(GREEN, 0.8, "their own")
    T.deq(upgraded(ns, { trackerTagColor = { 1, 0, 0 }, trackerTagAlpha = 0.5 }).trackerTagColor, { 1, 0, 0 },
        "an older profile's own tag color")
    R.noErrors()
end)

-- == A 5, 6, 7, 8: work done once ==

T.test("one look review1 A5: a rarity change draws each quest reward once", function()
    local _, ns, qns = Q.load()
    Q.set(ns, "enabled", true)
    Q.open(qns)
    qns.Journal.ShowQuest(1)
    Q.settle()
    local n, tiles = {}, 0
    heard(ns.Render, "OutlinePaint", function(o) n[o] = (n[o] or 0) + 1 end, function() R.set(ns, "raritySize", 3) end)
    for _, k in pairs(n) do
        tiles = tiles + 1
        T.eq(k, 1, "a reward drawn once")
    end
    T.truthy(tiles >= 2, "fixture: rewards drawn")
    R.noErrors()
end)

T.test("one look review1 A6: a hover, tile or button change leaves the quest page's objective bars alone", function()
    local _, ns, qns = Q.load()
    Q.set(ns, "enabled", true)
    local f = Q.open(qns)
    qns.Journal.ShowQuest(3)
    Q.settle()
    local fills, n = {}, 0
    for _, p in ipairs(Q.pieces(f, function(p) return p.bar ~= nil end)) do fills[p.bar.fill] = true end
    T.truthy(next(fills), "fixture: objective bars")
    local function count(key, v)
        n = 0
        heard(ns.Render, "PaintPair", function(t) if fills[t] then n = n + 1 end end, function() R.set(ns, key, v) end)
        return n
    end
    for key, v in pairs({ hoverAlpha = 0.5, tileAlpha = 0.5, buttonAlpha = 0.5, buttonEdgeSize = 2, footerAlpha = 0.5 }) do
        T.eq(count(key, v), 0, key)
    end
    T.truthy(count("fillAlpha", 0.5) > 0, "the fill's own reaches them")
    R.noErrors()
end)

local function control(ns, tab, label)
    ns.Workspace.Open("windows")
    ns.Workspace.SelectTab(tab)
    stub.RunTimers()
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do if c and c.o.label == label then return c end end
    end
    error("no control " .. label)
end

T.test("one look review1 A7: dragging in the color picker writes custom once", function()
    local ns = load()
    local c = control(ns, 1, "Header rule (%)")
    T.eq(ns.DEFAULTS.windows.ruleSource, "class", "fixture: the class's until one is picked")
    local n = 0
    heard(ns.Daylight, "SetOwn", function(path) if path == "windows.ruleSource" then n = n + 1 end end, function()
        for i = 1, 5 do c.tint.o.set({ i / 10, 0, 0 }) end
    end)
    T.eq(n, 1)
    T.eq(ns.mod.db.windows.ruleSource, "custom")
    R.noErrors()
end)

T.test("one look review1 A8: a chip's paint reads and clamps its pick once a step", function()
    local _, ns = R.load(PW.world({}))
    PW.Open(197)
    L.frame(30)
    R.set(ns, "enabled", true)
    L.frame(30)
    local chip = stub.craft.Window.frame.pages.recipes.list.skill

    -- The reads of fill by PinnoUI: those of a step while the windows are on, less Daylight UI's own.

    local function reads()
        local v, n, meta = rawget(chip, "fill"), 0, getmetatable(chip)
        rawset(chip, "fill", nil)
        setmetatable(chip, { __newindex = rawset, __index = function(t, k)
            if k == "fill" then n = n + 1 return v end
            local i = meta.__index
            if type(i) == "function" then return i(t, k) end
            return i[k]
        end })
        chip.Paint()
        setmetatable(chip, meta)
        rawset(chip, "fill", v)
        return n
    end
    local on = reads()
    R.set(ns, "enabled", false)
    L.frame(5)
    T.eq(on - reads(), 1)
    R.noErrors()
end)

-- == A 9: the color square's outline ==

T.test("one look review1 A9: the outline of a hovered color square lies on the square", function()
    local ns = load()
    local c = control(ns, 1, "Background (%)")
    local drawn
    heard(ns.Render, "Execute", function(view, list)
        if view ~= c.view then return end
        drawn = {}
        for _, i in ipairs(list) do drawn[i.key or i.id or i.name] = i end
    end, function()
        c.tint.hit:GetScript("OnEnter")(c.tint.hit)
    end)
    local q = c.tint.rect
    T.truthy(drawn and drawn.tintEdgeB, "fixture: the outline")
    T.eq(drawn.tintEdgeB.y + drawn.tintEdgeB.h, q.y + q.h, "ends at the square's foot")
    T.eq(drawn.tintEdgeR.x + drawn.tintEdgeR.w, q.x + q.w, "and at its side")
    T.eq(drawn.tintEdgeL.y + drawn.tintEdgeL.h, q.y + q.h - 1)
    R.noErrors()
end)

-- == B: the sample window ==

local function sample(ns, id)
    local s = ns.WindowPreview.Sample(id)
    local by = {}
    for _, p in ipairs(s.parts) do
        by[p.name or "none"] = by[p.name or "none"] or {}
        table.insert(by[p.name or "none"], p)
    end
    return s, by
end

T.test("one look review1 B1: the category in the class color is Recent, the only one Daylight UI gives no color of its own", function()
    local BW = require("bagworld")
    local _, ns = R.load(BW.world(), { bags = true })
    ns.Workspace.Open("windows")
    stub.RunTimers()
    local s = sample(ns, "window")
    local cat = DaylightUI:GetModule("Bags").ns.Categories
    local words = {}
    for _, w in ipairs(s.words) do words[w.fs:GetText()] = w end
    for _, g in ipairs({ { "Recent", "recent" }, { "Weapons", "weapon" } }) do
        local c = cat.Color(g[2])
        T.eq(c == nil, g[1] == "Recent", "Daylight UI's color of " .. g[1])
    end
    local filters = 0
    for _, w in ipairs(s.words) do if w.fs:GetText() == "Weapons" then filters = filters + 1 end end
    T.truthy(words.Recent, "the heading is Recent")
    T.eq(filters, 1, "Weapons is the filter chip alone")
    R.noErrors()
end)

T.test("one look review1 B2: every filled sample slot is uncommon or better, which Daylight UI draws in the game's color", function()
    local ns = load()
    ns.Workspace.Open("windows")
    stub.RunTimers()
    local _, by = sample(ns, "window")
    for _, p in ipairs(by.slot) do
        if p.state.pic then T.truthy(p.state.quality >= 2, "quality " .. p.state.quality) end
    end
end)

T.test("one look review1 B3: the sample's header tint ends at its header rule at every scale", function()
    local ns = load()
    ns.Workspace.Open("windows")
    stub.RunTimers()
    ns.Daylight.SetOwn("windows.headerAlpha", 0.5)
    local s, by = sample(ns, "window")
    for _, scale in ipairs({ 0.64, 1, 1.5, 2 }) do
        s.Draw(ns.WindowPreview.WINDOW.w, ns.WindowPreview.WINDOW.h, scale, ns.WindowPreview.Values())
        local solve = P.Solver()
        local band
        for _, p in ipairs(by.top) do if p.state.key == "rule" then band = p end end
        local tint = by.shell[1].state.shell.band
        T.truthy(tint:IsShown())
        T.near(solve(tint)[4], solve(band.frame)[3], 0.01, "at " .. scale)
    end
    R.noErrors()
end)
