local stub = require("stub")
local R = require("reach")
local A = require("angled")

-- The angled ends and the cut corner of a dressed box (Render.EdgesLay, Render.Angled; docs/tasks/lane-look-ends.yaml): sides and angled
-- lines meet at any border size, scale, form and height.

local function load()
    local DUI, ns = R.load(function() end)
    R.set(ns, "enabled", true)
    return DUI, ns
end

local function box(DUI, scale, high)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetScale(scale)
    f:SetSize(200, high)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    local s = DUI.Style.Shell(f, {})

    -- The fake game gives a frame on another's corners no size of its own.

    s:SetSize(200, high)
    return f, s
end

-- The border of shell s joins, but for the hair the sides lie outside it (Render.lua, HAIR): at each angled end the outer edges of top, line and bottom meet, and top and bottom end inside the line.
local function joined(ns, s, side, what)
    local b, px, high = ns.Shells.Box(s), ns.Geometry.Px(s, 1), s:GetHeight()
    local at = A.Read(b.ends[side])
    local i = side == "left" and 0 or 2
    T.truthy(b.ends[side]:IsShown() and not b[side]:IsShown(), what .. ": a line in place of the side")
    T.near(at.thick, ns.Windows.Values().border.size * px, 1e-6, what .. ": as thick as the sides")
    for _, k in ipairs({ "top", "bottom" }) do
        local c = A.Corners(b[k])
        for j = 1, 2 do
            local x, y = c[i + j][1], c[i + j][2]
            T.truthy(x >= at.left(y) - 1e-6 and x <= at.right(y) + 1e-6, ("%s: the %s ends inside the line, %.2f in %.2f to %.2f"):format(what, k, x,
                at.left(y), at.right(y)))
        end
    end
    T.near(at.high[2], A.Corners(b.top)[1][2], 0.021 * px, what .. ": up to the top's outer row")
    T.near(at.low[2], A.Corners(b.bottom)[2][2], 0.021 * px, what .. ": down to the bottom's")

    -- The line's outer edge is the box's own cut, which its background is cut on.

    local d = s.geo
    local under = d.under == side or d.under == "both"
    local sign, outer = side == "left" and 1 or -1, side == "left" and at.left or at.right
    T.near(outer(high), sign * (under and d.cut or 0), 1e-6, what .. ": from the box's top")
    T.near(outer(0), sign * (under and 0 or d.cut), 1e-6, what .. ": to its bottom")
end

local FORMS = { { "right" }, { "left" }, { "both" }, { "both", "left" }, { "both", "right" }, { "both", "both" } }

T.test("angled ends: sides and line meet at each border size, scale and form", function()
    local DUI, ns = load()
    for _, scale in ipairs({ 0.5, 0.64, 1, 1.4 }) do
        local f, s = box(DUI, scale, 26)
        for size = 1, 4 do
            R.set(ns, "borderSize", size)
            for _, form in ipairs(FORMS) do
                DUI.Style.Slant(f, form[1], 16, nil, form[2])
                for _, side in ipairs({ "left", "right" }) do
                    if form[1] == side or form[1] == "both" then
                        joined(ns, s, side, ("scale %s, %d px, %s %s, %s"):format(scale, size, form[1], form[2] or "", side))
                    end
                end
            end
        end
        DUI.Style.Slant(f, nil, 0)
        local b = ns.Shells.Box(s)
        T.falsy(b.ends.left:IsShown() or b.ends.right:IsShown(), "square again: no line")
        for _, k in ipairs({ "top", "bottom" }) do
            local c = A.Corners(b[k])
            T.near(c[1][1], c[2][1], 1e-6, "and square corners")
            T.near(c[3][1], c[4][1], 1e-6)
        end
    end
    R.noErrors()
end)

T.test("angled ends: a box dressed before it has a size, and one resized after, are drawn for the height they have", function()
    local DUI, ns = load()
    local f = CreateFrame("Frame", nil, UIParent)
    local s = DUI.Style.Shell(f, {})
    DUI.Style.Slant(f, "right", 16)
    stub.RunTimers()
    T.eq(s.geo.H, 1, "fixture: Daylight UI laid it out with no height")

    -- A bar out of a pool is dressed again with no place, a frame before it has one.

    DUI.Style.Slant(f, "right", 15)
    s:SetSize(200, 26)
    stub.RunTimers()
    joined(ns, s, "right", "its first height")
    s:SetSize(200, 40)
    s:GetScript("OnSizeChanged")(s, 200, 40)
    joined(ns, s, "right", "a new height")
    R.noErrors()
end)

T.test("angled ends: a bar hung under a frame carries on that frame's angle", function()
    local DUI, ns = load()
    local f = box(DUI, 1, 40)
    DUI.Style.Slant(f, "both", 20)
    local h, s = box(DUI, 1, 10)

    -- 50 px in all, the gap between them 0, so its cut goes on from 20 to 25. The left end starts 10 px lower.

    DUI.Style.Slant(h, "both", 25, { frame = f, height = 50, drop = { left = 10 } })
    T.truthy(s.geo.joined, "fixture")
    local b = ns.Shells.Box(s)
    local right, left = A.Read(b.ends.right), A.Read(b.ends.left)
    T.near(right.right(10), -20, 1e-6, "its top is where the frame's end stops")
    T.near(right.right(0), -25, 1e-6, "and it leans as much")
    T.near(left.left(10), 15, 1e-6, "a dropped end")
    T.near(left.left(0), 20, 1e-6)
    R.noErrors()
end)

T.test("angled ends: a cut corner's line meets the bottom and the right side", function()
    local DUI, ns = load()
    for _, scale in ipairs({ 0.64, 1, 1.4 }) do
        local f, s = box(DUI, scale, 100)
        DUI.Style.CutShell(f, 12)
        for size = 1, 4 do
            R.set(ns, "borderSize", size)
            local b, what = ns.Shells.Box(s), ("scale %s, %d px"):format(scale, size)
            local at, bottom, right = A.Read(b.ends.corner), A.Corners(b.bottom), A.Corners(b.right)
            local hair = ns.Geometry.Px(s, 0.021)
            T.near(at.thick, ns.Geometry.Px(s, size), 1e-6, what)
            T.near(at.right(0), -12, 1e-6, what .. ": on Daylight UI's cut")
            T.near(at.low[2], bottom[4][2], hair, what .. ": down to the bottom's outer row")
            T.near(at.high[1], right[4][1], hair, what .. ": out to the right side's")
            for _, p in ipairs({ bottom[3], bottom[4], right[2], right[4] }) do
                T.truthy(p[1] >= at.left(p[2]) - 1e-6 and p[1] <= at.right(p[2]) + 1e-6, what .. ": a side ends inside the line")
            end
        end
    end
    R.noErrors()
end)
