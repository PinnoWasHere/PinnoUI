local stub = require("stub")
local clip = require("chat_clip")
local R = require("reach")
local Q = require("quests_world")
local B = require("border_rows")

-- A window's border is the chat's and the meters', row for row at any size, on the window's own edge wherever that falls (D25), and
-- nothing the window draws along that edge covers it (D24).

local SIDES = { "top", "bottom", "left", "right" }

-- Region r's edges in screen px.
local function rect(ns, r)
    local u = ns.Geometry.Px(UIParent, 1) * UIParent:GetEffectiveScale()
    local l, rr, t, b = clip.Screen(r)
    return { left = l / u, right = rr / u, top = t / u, bottom = b / u }
end

-- How far each side of region r stands in from region of's, in px.
local function inside(ns, r, of)
    local a, b = rect(ns, r), rect(ns, of)
    return { left = a.left - b.left, right = b.right - a.right, top = b.top - a.top, bottom = a.bottom - b.bottom }
end

-- Edges o of box at, W by H px: pixel for pixel the chat's border of size px, each at alpha.
local function bordered(ns, o, at, W, H, size, alpha, what)
    local got = B.pixels(ns, B.edges(o), at)
    if size == 0 or alpha == 0 then
        for _, a in pairs(got) do T.near(a, 0, 1e-9, what .. ": nothing drawn") end
        return
    end
    for _, t in ipairs(B.edges(o)) do t:SetAlpha(1 / alpha) end
    B.same(ns, B.pixels(ns, B.edges(o), at), W, H, size, what)
    for _, t in ipairs(B.edges(o)) do t:SetAlpha(1) end
end

-- The tracker's list where Daylight UI could put it, a fraction of a px off the grid, its box a whole number of px.
local function tracker(ns, qns)
    local Tr = qns.Tracker
    Q.layoutBox(ns, Tr)
    Tr.view:ClearAllPoints()
    Tr.view:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100.3, -80.7)
    Tr.view:SetHeight(180.4)
    Tr.content:ClearAllPoints()
    Tr.content:SetPoint("TOPLEFT", Tr.view, "TOPLEFT", 0, 0)
    return Tr, ns.Windows.Body(Tr.holder)
end

T.test("windows: a border at each size is the chat's, row for row, each at the opacity set", function()
    local _, ns, qns = Q.load()
    Q.set(ns, "enabled", true)
    local Tr, live = tracker(ns, qns)
    local one = ns.Geometry.Px(Tr.view, 1)
    local pad = 2 * Tr.BOX_PAD[1]
    function Tr.view:GetWidth() return 300 * one - pad end
    Tr.view:SetHeight(200 * one - Tr.BOX_PAD[3])
    local K = ns.Windows.Kit
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetScale(0.7)
    f:SetSize(ns.Geometry.Px(f, 90), ns.Geometry.Px(f, 61))
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    local plain = K.MakeShell(f)
    for quarter = 0, 16 do
        local size = quarter / 4
        Q.set(ns, "borderSize", size)
        for _, alpha in ipairs({ 0, 0.42, 1 }) do
            Q.set(ns, "borderAlpha", alpha)
            Q.set(ns, "trackerBorderAlpha", alpha)
            K.PaintShell(plain, ns.WindowPreview.Values())
            local what = ("%s px at %d%%"):format(size, alpha * 100)
            bordered(ns, plain.edges, plain, 90, 61, size, alpha, "a window, " .. what)
            bordered(ns, live.edges, live, 300, 200, size, alpha, "the tracker, " .. what)
        end
    end
    R.noErrors()
end)

T.test("windows: by default every box, the minimap, its strip and the tooltips have the chat's border size", function()
    local _, ns = Q.load()
    local size = ns.Style.WINDOW_RAIL.border.size
    for _, path in ipairs({ "windows.borderSize", "minimap.mapBorderSize", "minimap.stripBorderSize", "tooltips.borderSize",
        "actionbars.panelBorderSize" }) do T.eq(ns.Get(path), size, path) end
    local v = ns.WindowPreview.Values()
    T.eq(v.tracker.border.size, size, "the tracker's")
    local own = ns.Style.COMIC.button.line
    T.truthy(own ~= size, "fixture: a button's line is not a box's border")
    T.eq(v.buttonEdge.size, own, "a small button keeps its own")
    for _, path in ipairs({ "windows.borderAlpha", "minimap.mapBorderAlpha", "minimap.stripBorderAlpha", "tooltips.borderAlpha" }) do
        T.eq(ns.Get(path), 1, path)
    end
end)

-- The rows a border of 0, 1, 1.25, 2 and 4 px takes inside the box: it is centered on the edge.
local INSIDE = { [0] = 0, 1, [1.25] = 1, 1, [4] = 2 }

T.test("windows: the tint, the top line and the shadow start inside the border, and at the edge with it off", function()
    local _, ns, qns = Q.load()
    Q.set(ns, "enabled", true)
    for key, v in pairs({ headerAlpha = 1, topLineAlpha = 1, shadowAlpha = 1, trackerShadowAlpha = 1 }) do Q.set(ns, key, v) end
    local Tr, live = tracker(ns, qns)
    local journal = Q.open(qns)
    local own, header = {}, Q.header(Tr)
    header:ClearAllPoints()
    header:SetPoint("TOPLEFT", Tr.content, "TOPLEFT", 0, 0)
    header:SetSize(Tr.view:GetWidth(), 30)
    for _, r in ipairs({ header:GetRegions() }) do own[r] = true end

    local book = DaylightUI.Win.New({ name = "DaylightUISocial", w = 400, h = 300 })
    book:ClearAllPoints()
    book:SetScale(0.5)                              -- so small that Daylight UI's place for the line lies under a 4 px border
    book:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -40)
    book:Show()
    stub.RunTimers()
    local body = ns.Windows.Body(book)
    T.truthy(body and journal, "fixture: a dressed window")
    local line, spot = book.topLine, { book.topLine:GetPoint(1) }

    for _, at in ipairs({ { 4, 1 }, { 4, 0 }, { 0, 1 }, { 1, 1 }, { 1.25, 1 } }) do
        Q.set(ns, "borderSize", at[1])
        Q.set(ns, "borderAlpha", at[2])
        Q.set(ns, "trackerBorderAlpha", at[2])
        local px, what = at[2] > 0 and INSIDE[at[1]] or 0, ("%d px at %d%%"):format(at[1], at[2] * 100)
        for _, k in ipairs(SIDES) do
            T.near(inside(ns, live.shade[k], live)[k], px, 1e-6, what .. ": the tracker's shadow, " .. k)
            T.near(inside(ns, body.shade[k], body)[k], px, 1e-6, what .. ": the window's shadow, " .. k)
        end
        T.near(inside(ns, body.band, body).top, px, 1e-6, what .. ": the window's tint")
        T.near(inside(ns, body.band, body).left, px, 1e-6, what .. ": the window's tint, left")
        local unit = 1 / ns.Geometry.Px(book, 1)
        T.near(inside(ns, line, book).top, math.max(2 * unit, px), 1e-6, what .. ": the top line")
        local tint
        for _, r in ipairs({ header:GetRegions() }) do
            if r:GetObjectType() == "Texture" and r ~= header.rule and r ~= header.chevron and r:IsShown() then tint = r end
        end
        T.truthy(tint, "fixture: the tracker header's tint")
        T.near(inside(ns, tint, live).top, px, 1e-6, what .. ": the tracker's tint")
    end

    -- Given back as Daylight UI had it.

    Q.set(ns, "borderSize", 4)
    T.truthy(select(5, line:GetPoint(1)) < spot[5] - 1e-6, "fixture: moved down")
    Q.set(ns, "enabled", false)
    T.near(select(5, line:GetPoint(1)), spot[5], 1e-6, "the top line's own place")
    T.eq(ns.Windows.Pending(), 0)
    R.noErrors()
end)

T.test("shells: another box's top line and shadow start inside its border too", function()
    local _, ns = Q.load()
    Q.set(ns, "enabled", true)
    for key, v in pairs({ topLineAlpha = 1, shadowAlpha = 1 }) do Q.set(ns, key, v) end
    local f = DaylightUI.Win.New({ name = "DaylightUIAskBox", w = 300, h = 200 })
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -40)
    f:Show()
    stub.RunTimers()
    local s = DaylightUI.Style.GetShell(f)
    local box = ns.Shells.Box(s)
    T.truthy(box, "fixture: a box of the other windows")
    local had = select(5, f.topLine:GetPoint(1))
    for _, at in ipairs({ { 4, 1 }, { 4, 0 }, { 2, 1 } }) do
        Q.set(ns, "borderSize", at[1])
        Q.set(ns, "borderAlpha", at[2])
        local px = at[2] > 0 and INSIDE[at[1]] or 0
        T.near(inside(ns, box.shade.top, s).top, px, 1e-6, "the shadow")
        T.near(inside(ns, f.topLine, f).top, math.max(2 / ns.Geometry.Px(f, 1), px), 1e-6, "the top line")
    end
    Q.set(ns, "borderSize", 4)
    Q.set(ns, "otherOn", false)
    T.near(select(5, f.topLine:GetPoint(1)), had, 1e-6, "the top line's own place")
    R.noErrors()
end)
