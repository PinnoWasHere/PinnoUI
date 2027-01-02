local stub = require("stub")
local R = require("reach")
local Q = require("quests_world")
local QW = require("questworld")
local L = require("parts_lists")
local PW = require("craftworld")

-- docs/tasks/windows-one-look.yaml, review 1: the quest journal's search box, the tracker's progress bars and work done twice.

local function load(saved)
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        _G.DaylightUIDB = saved and { profiles = { Default = { modules = { PenUltimateUI = { windows = saved } } } } } or nil
    end })
    stub.RunTimers()
    return ns
end

local function upgraded(ns, w)
    w.schema = 4
    local p = { modules = { PenUltimateUI = { windows = w } } }
    ns.Windows.Upgrade(p)
    return p.modules.PenUltimateUI.windows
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
    T.truthy(o and o:IsShown(), "PenUltimate UI's field")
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
    Q.set(ns, "mapOn", false)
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

T.test("one look review1 A8: a chip's paint reads and clamps its pick once a step", function()
    local _, ns = R.load(PW.world({}))
    PW.Open(197)
    L.frame(30)
    R.set(ns, "enabled", true)
    L.frame(30)
    local chip = stub.craft.Window.frame.pages.recipes.list.skill

    -- The reads of fill by PenUltimate UI: those of a step while the windows are on, less Daylight UI's own.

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
    local c = control(ns, 2, "Tag background (%)")
    local drawn
    heard(ns.Render, "Execute", function(view, list)
        if view ~= c.ground then return end
        drawn = {}
        for _, i in ipairs(list) do drawn[i.key or i.id or i.name] = i end
    end, function()
        c.tint.hit:GetScript("OnEnter")(c.tint.hit)
    end)
    local q = c.tint.rect
    T.truthy(drawn and drawn.tintInk and drawn.tintLitB, "fixture: the outline")
    local ink, B, side = drawn.tintInk, drawn.tintLitB, drawn.tintLitR
    T.eq(table.concat({ ink.x, ink.y, ink.w, ink.h }, " "), table.concat({ q.x, q.y, q.w, q.h }, " "), "the ink is the square")
    local edge = drawn.tint.x - q.x
    T.eq(B.y + B.h, q.y + q.h - edge, "the light ends at the ink's foot")
    T.eq(side.x + side.w, q.x + q.w - edge, "and at its side")
    R.noErrors()
end)
