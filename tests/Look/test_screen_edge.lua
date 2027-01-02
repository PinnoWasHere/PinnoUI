local stub = require("stub")
local clip = require("chat_clip")
local B = require("border_rows")
local R = require("reach")
local E = require("edge_world")
require("former_look").Use()

-- A box on the screen's own left or top edge keeps its border there (docs/tasks/window-small-fixes.yaml): its left and top sides take the
-- right and bottom sides' rows, mirrored. Anywhere else no pixel of a border moves.

local SCREENS = { { 5120, 1440, 0.64 }, { 5120, 1440, 0.5333 }, { 5120, 1440, 1 }, { 1920, 1080, 0.64 }, { 1920, 1080, 0.5333 }, { 1920, 1080, 1 } }
local SIZES = { 0.5, 1, 1.25, 1.5, 2, 3, 4 }

local function load(s)
    return R.load(function() stub.SetScreen(s[1], s[2], s[3]) E.use() end)
end

-- Frame f at x, y px from the screen's top left.
local function put(ns, f, x, y)
    local px = ns.Geometry.Px(f, 1)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x * px, -y * px)
    stub.RunTimers()
end

-- The pixels of a border of size px on a W by H px box with the sides in screen ("t", "l", "tl", nil) on the screen's edge.
local function rows(ns, W, H, size, screen)
    local out = {}
    for _, r in ipairs(ns.Construct.BorderRing(W, H, 0, size, nil, nil, nil, screen)) do
        for x = r.x, r.x + r.w - 1 do for y = r.y, r.y + r.h - 1 do out[x .. ":" .. y] = r.a end end
    end
    return out
end

local function same(a, b, what)
    for _, p in ipairs({ a, b }) do
        for key in pairs(p) do T.near(b[key] or 0, a[key] or 0, 1e-4, what .. ", pixel " .. key) end
    end
end

-- The share drawn across the middle of a side: row from the edge, down and right positive -> share.
local function across(px, W, H, side)
    local out, x, y = {}, math.floor(W / 2), math.floor(H / 2)
    for row = -4, 4 do
        local key = side == "left" and row .. ":" .. y or side == "right" and W + row .. ":" .. y or side == "top" and x .. ":" .. row
            or x .. ":" .. H + row
        out[row] = px[key] or 0
    end
    return out
end

-- got is a border of size px: its sides as anywhere, but one on the screen's edge the mirror of the side across.
local function sides(ns, got, W, H, size, screen, what)
    local want = rows(ns, W, H, size)
    for _, side in ipairs({ "left", "top", "right", "bottom" }) do
        local flush = side == "left" and screen:find("l") or side == "top" and screen:find("t")
        local g = across(got, W, H, side)
        local w = across(want, W, H, not flush and side or side == "left" and "right" or "bottom")
        for row = -4, 3 do T.near(g[row], w[flush and -1 - row or row], 1e-4, ("%s, %s, row %d"):format(what, side, row)) end
        if flush then T.near(g[0], math.min(1, size), 1e-4, what .. ": the " .. side .. " line fills the screen's own edge pixels") end
    end
end

T.test("screen edge: the ring's flush sides are the other sides' mirror, and the rest of it stays", function()
    local _, ns = load(SCREENS[1])
    for _, size in ipairs(SIZES) do
        for _, screen in ipairs({ "t", "l", "tl" }) do
            sides(ns, rows(ns, 60, 40, size, screen), 60, 40, size, screen, size .. " px, " .. screen)
        end
    end
end)

-- Moves f, whose border at wears, and checks what list() draws: off the screen's edge, on it and off again.
local function moves(ns, f, list, at, size, what)
    put(ns, f, 100, 100)
    local l, r, t, b = clip.Screen(at)
    local u = ns.Geometry.Px(UIParent, 1) * UIParent:GetEffectiveScale()
    local W, H = math.floor((r - l) / u + 0.5), math.floor((t - b) / u + 0.5)
    local function drawn() return B.pixels(ns, list(), at) end
    local away = drawn()
    B.same(ns, away, W, H, size, what .. ", away")
    for _, p in ipairs({ { 0, 0, "tl" }, { 0, 50, "l" }, { 50, 0, "t" } }) do
        put(ns, f, p[1], p[2])
        sides(ns, drawn(), W, H, size, p[3], what .. ", " .. p[3])
    end
    for _, p in ipairs({ { 1, 1 }, { -1, -1 }, { 100, 100 } }) do
        put(ns, f, p[1], p[2])
        same(away, drawn(), ("%s, %d px from the edge"):format(what, p[1]))
    end
end

local function strokes(h)
    return function()
        local out = {}
        for _, t in pairs(h.view.jk) do out[#out + 1] = t end
        return out
    end
end

T.test("screen edge: a window, another box, the chat's and a meter's keep every side, at each scale and screen", function()
    for _, s in ipairs(SCREENS) do
        local DUI, ns = load(s)
        local at = ("%d by %d at %s"):format(s[1], s[2], s[3])
        R.set(ns, "enabled", true)
        local px = ns.Geometry.Px(UIParent, 1)
        local size = ns.Get("windows.borderSize")

        local win = DUI.Win.New({ name = "DaylightUISocial", w = 300, h = 200 })
        win:SetScale(1)
        win:SetSize(ns.Geometry.Px(win, 300), ns.Geometry.Px(win, 200))
        win:Show()
        stub.RunTimers()
        local b = ns.Windows.Body(win)
        moves(ns, win, function() return B.edges(b.edges) end, b, size, at .. ": a window")

        local f = CreateFrame("Frame", "DaylightUITestBox", UIParent)
        f:SetSize(120 * px, 80 * px)
        put(ns, f, 100, 100)
        local shell = DUI.Style.Shell(f, {})
        moves(ns, f, function() return B.edges(ns.Shells.Box(shell)) end, shell, size, at .. ": another box")

        local v = ns.Style.WindowRailValues({}, "MAGE", { tab = 18 })
        local w = ns.Panel.RailWindow(UIParent, { name = "PenUltimateUITestChat" })
        ns.Panel.RailPaint(w, { values = v, scale = 1, window = { x = 100, y = 100, w = 252, h = 128 } })
        moves(ns, w.frame, strokes(w.railHousing), w.rail, v.border.size, at .. ": the chat's tabs")

        local p = { frame = CreateFrame("Frame", "PenUltimateUITestMeter", UIParent), o = { pad = 6 }, w = 140, h = 90 }
        p.frame:SetSize(140 * px, 90 * px)
        p.title = p.frame:CreateFontString()
        local st = ns.Panel.BodyDefaults({})
        ns.Panel.PaintBody(p, st, 1, { head = 21, rule = 21, ruleSize = 0, contentTop = 24 })
        moves(ns, p.frame, strokes(p.body.housing), p.body, st["border.size"], at .. ": a meter")
        R.noErrors()
    end
end)

T.test("screen edge: a tooltip is the same everywhere, and nothing asks where it stands", function()
    local W = require("tooltip_world")
    local DUI, ns, TT = W.load("simple")
    E.use()
    ns.mod.db.windows.enabled, ns.mod.db.tooltips.enabled = true, true
    ns.Windows.Apply()
    ns.Tooltips.Apply()
    stub.RunTimers()
    stub.units.mouseover = { name = "Jaina", class = "MAGE", isPlayer = true }
    local tip = W.fill(2, { "Jaina", "Level 60 Mage" }, function(t) t.__unit = "mouseover" end)
    W.update(tip)
    stub.RunTimers()
    local s = TT.Tooltip.Shell(tip)
    local px = ns.Geometry.Px(tip, 1)
    tip:SetSize(180 * px, 90 * px)
    put(ns, tip, 100, 100)
    local o = ns.Render.ThinRingOf(s)
    local u = ns.Geometry.Px(UIParent, 1) * UIParent:GetEffectiveScale()
    local function row(n) return math.floor(n / u + 0.5) end
    local function lines()
        local l, r, t, b = clip.Screen(s)
        local _, _, t0, t1 = clip.Screen(o.ring.TOP)
        local l0, l1 = clip.Screen(o.ring.LEFT)
        local r0, r1 = clip.Screen(o.ring.RIGHT)
        local _, _, b0, b1 = clip.Screen(o.ring.BOTTOM)
        return ("top %d to %d, left %d to %d, right %d to %d, bottom %d to %d, background from %d"):format(row(t - t0), row(t - t1),
            row(l0 - l), row(l1 - l), row(r0 - r), row(r1 - r), row(b - b0), row(b - b1), row(t - select(3, clip.Screen(o.skirt.TOP))))
    end
    local away = lines()
    T.eq(away, "top -1 to 0, left -1 to 0, right -1 to 0, bottom -1 to 0, background from 0")
    put(ns, tip, 0, 0)
    DUI.Style.PaintShellColors(s)
    T.eq(lines(), away, "on the screen's corner")
    T.eq(#E.watching(s) + #E.watching(tip), 0, "nothing hangs on it")
    R.noErrors()
end)

T.test("screen edge: a place the client keeps secret leaves the border as it is, and a drop on the edge is heard", function()
    local _, ns = load(SCREENS[1])
    local host = CreateFrame("Frame", "PenUltimateUITestHost", UIParent)
    host:SetSize(100, 60)
    local n = 0
    ns.Render.WatchScreen(host, function() n = n + 1 ns.Render.AtScreen(host) end)
    put(ns, host, 0, 0)
    T.eq(ns.Render.AtScreen(host), "tl", "fixture: seen on the corner")
    T.eq(n, 1, "told once")
    local get = stub.Widget.GetLeft
    stub.Widget.GetLeft = function(f) if f == host then return stub.Secret(0) end return get(f) end
    T.eq(ns.Render.AtScreen(host), nil, "secret")
    stub.Widget.GetLeft = get
    host:StopMovingOrSizing()
    stub.RunTimers()
    T.eq(n, 2, "let go after a drag")
    T.eq(#E.watching(host), 0, "nothing hangs on it")
    R.noErrors()
end)

T.test("screen edge: nothing is anchored to a window, the game's or an addon's, nor to what lies in it or hangs on it", function()
    local DUI, ns = load(SCREENS[1])
    R.set(ns, "enabled", true)
    local loot = CreateFrame("Frame", "LootFrame", UIParent)
    loot:SetSize(220, 290)
    loot:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -40)
    local shell = DUI.Style.Shell(loot, {})
    stub.RunTimers()
    T.truthy(ns.Shells.Box(shell), "fixture: its box is PenUltimate UI's")
    local inside = CreateFrame("Frame", "DaylightUITestInside", loot)
    inside:SetPoint("CENTER", loot)
    local beside = CreateFrame("Frame", "DaylightUITestBeside", UIParent)
    beside:SetPoint("LEFT", loot, "RIGHT")
    local nameless = CreateFrame("Frame", nil, UIParent)
    local window = DUI.Win.New({ name = "DaylightUISocial", w = 300, h = 200 })
    window:Show()
    stub.RunTimers()
    T.eq(#E.watching(window) + #E.watching(ns.Windows.Body(window)), 0, "a window of Daylight UI's: it could not be dragged")
    for _, f in ipairs({ inside, beside, nameless }) do ns.Render.WatchScreen(f, function() end) end
    for _, f in ipairs({ shell, inside, beside, nameless }) do T.eq(#E.watching(f), 0, tostring(f:GetName())) end
    T.eq(#E.watching(loot), 1, "the loot window has this test's own frame alone")
    loot:ClearAllPoints()
    loot:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    T.eq(ns.Render.AtScreen(shell), "tl", "its place is read")
    R.noErrors()
end)

T.test("screen edge: the data bar's full border keeps its top and left on the screen", function()
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        stub.SetScreen(5120, 1440, 0.64)
        require("panelworld").world()
        E.use()
    end })
    stub.RunTimers()
    DUI:Set("InfoPanel", "databar.enabled", true)
    DUI:Set("InfoPanel", "databar.angled", false)
    stub.RunTimers()
    R.set(ns, "enabled", true)
    R.set(ns, "dataBarBorder", true)
    ns.Daylight.SetOwn("databar.look", "daylight")
    stub.RunTimers()
    local Bar = DUI:GetModule("InfoPanel").ns.DataBar
    local e = ns.Shells.Box(DUI.Style.GetShell(Bar.body))
    local px = ns.Geometry.Px(Bar.body, 1)
    local function whole(v) return math.floor(v / px + 0.5) end
    local function line()
        return whole(select(5, e.top:GetPoint(1))), whole(select(5, e.top:GetPoint(2))), whole(select(4, e.left:GetPoint(1)))
    end
    local frame = Bar.body:GetParent()
    frame:SetSize(300 * px, 20 * px)
    Bar.body:SetAllPoints(frame)
    put(ns, frame, 100, 100)
    local a, b, c = line()
    T.eq(("%.0f %.0f %.0f"):format(a, b + 0, c), "1 0 -1", "away: the px outside")
    put(ns, frame, 0, 0)
    a, b, c = line()
    T.eq(("%.0f %.0f %.0f"):format(a + 0, b, c + 0), "0 -1 0", "on the corner: the screen's own")
    R.noErrors()
end)
