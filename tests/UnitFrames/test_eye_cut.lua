local stub = require("stub")

-- An interrupt cuts the eye panel in two (Construct.EyeCut, Render.EyePanelPaint). Each part's
-- outline must be the outline of the part its mask shows, on both sides, and the parts must stand
-- clear of each other along the cut at every height.

local W, CUT = 376, 22

local function middle(pts)
    local x = 0
    for _, p in ipairs(pts) do x = x + p[1] / #pts end
    return x
end

-- Paints a cut panel h px high. Returns its panes, the corners each one's border was drawn along and its box.
local function cut(ns, h, mirror)
    local host = CreateFrame("Frame", nil, UIParent)
    local body = CreateFrame("Frame", nil, host)
    body:SetSize(W, 40)
    body:SetPoint("CENTER", UIParent)
    local e = ns.Render.EyePanel(host, body)
    local line = { color = { 1, 1, 1 }, alpha = 1, size = 2 }
    local paint, drawn = ns.Render.InkPaint, {}
    ns.Render.InkPaint = function(ink, f, w, h_, pts, ...)
        drawn[ink] = pts
        return paint(ink, f, w, h_, pts, ...)
    end
    ns.Render.EyePanelPaint(e, { w = W, k = 1, mirror = mirror, cut = CUT, h = h, file = "x", art = ns.Style.EYES.art.MAGE,
        tint = 1, color = { 1, 1, 1 }, deep = { 1, 1, 1 }, alpha = 1, border = line, keyline = line, split = 1 })
    ns.Render.InkPaint = paint
    local _, box = ns.Construct.EyePanel(W, h, CUT, ns.Style.EYES.foot, mirror)
    return e.panes, { drawn[e.panes[1].border], drawn[e.panes[2].border] }, box
end

for _, side in ipairs({ { "the Player's", false }, { "the Target's", true } }) do
    local name, mirror = side[1], side[2]
    local out = mirror and 1 or -1      -- the way the outer part lies

    T.test("eye cut: " .. name .. " outlines go with their own art", function()
        local _, ns = stub.LoadPlugin({ module = true })
        local panes, parts = cut(ns, 96, mirror)
        local files = ns.Media.COMIC.cut[mirror and "right" or "left"]
        T.truthy((middle(parts[1]) - middle(parts[2])) * out > 0, "part 1 is the outer one")
        for i, pane in ipairs(panes) do
            T.eq(pane.part.file, files[i], "mask " .. i)
            local _, _, _, x = pane.frame:GetPoint(1)
            T.truthy(x * (i == 1 and out or -out) > 0, "part " .. i .. " moves away from the other")
        end
    end)

    T.test("eye cut: " .. name .. " gap is as wide on a low panel as on an open one", function()
        local _, ns = stub.LoadPlugin({ module = true })
        local unit, gaps = nil, {}
        for i, h in ipairs({ ns.Style.EYES.rest, ns.Style.EYES.full }) do
            local panes, _, box = cut(ns, h, mirror)
            unit = ns.Geometry.Px(panes[1].frame, 1)
            local _, _, _, x1, y1 = panes[1].frame:GetPoint(1)
            local _, _, _, x2, y2 = panes[2].frame:GetPoint(1)
            local lean = (ns.Construct.EYE_CUT[1] - ns.Construct.EYE_CUT[2]) * box.w / h
            gaps[i] = (math.abs(x2 - x1) - math.abs(y2 - y1) * lean) / unit
        end
        T.near(gaps[1], gaps[2], 0.01, "gap")
        T.truthy(gaps[1] > 8, "the parts stand clear: " .. gaps[1])
    end)
end

T.test("eye panel: the same values again draw nothing, a changed or a secret one draws", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local host = CreateFrame("Frame", nil, UIParent)
    local body = CreateFrame("Frame", nil, host)
    body:SetSize(W, 40)
    body:SetPoint("CENTER", UIParent)
    local e, ink, drawn = ns.Render.EyePanel(host, body), ns.Render.InkPaint, 0
    ns.Render.InkPaint = function(...) drawn = drawn + 1 return ink(...) end
    local color, cell = { 1, 1, 1 }, 1
    local function paint()
        drawn = 0
        ns.Render.EyePanelPaint(e, { w = W, k = 1, cut = CUT, h = 96, file = "x", art = ns.Style.EYES.art.MAGE, cell = cell,
            tint = 1, color = color, deep = color, alpha = 1, border = { color = color, alpha = 1, size = 2 },
            keyline = { color = color, alpha = 1, size = 2 } })
        return drawn > 0
    end
    T.eq(paint(), true, "first")
    T.eq(paint(), false, "again")
    ns.Render.EyePanelAway(e)
    T.eq(paint(), false, "back after it was put away")
    T.eq(e.frame:IsShown(), true, "shown again")
    color[1] = 0.5
    T.eq(paint(), true, "a color changed in place")
    cell = stub.Secret(3)
    T.eq(paint() and paint(), true, "a secret cell, each time")
    ns.Render.InkPaint = ink
end)
