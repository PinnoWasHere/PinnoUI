local Scan = require("ring_scan")
local stub = require("stub")
require("former_look").Use()

-- The rail window (Studies 037 and 038; docs/tasks/p1-window-rail.yaml): a tab rail over a body
-- with a gap, each a housing with its own perimeter and shadow, and the rail tab style's
-- underline moving by Elastic.

local function load()
    local _, N = stub.LoadPlugin({ module = true, before = function() stub.SetScreen(5120, 1440, 0.64) end })
    return N
end

-- The handoff's spaced window: a gap under the rail, a thin perimeter and a soft shadow under each piece.
local SPACED = { gap = 3, ["border.size"] = 1.25, ["shadow.softness"] = 3, ["shadow.x"] = 0, ["shadow.y"] = -3 }

local function shown(view, prefix)
    local n = 0
    for key, t in pairs(view.jk) do
        if (not prefix or key:find(prefix, 1, true) == 1) and t:IsShown() then n = n + 1 end
    end
    return n
end

local function rect(r) return ("%d,%d %dx%d"):format(r.x, r.y, r.w, r.h) end

-- A chat window (252 x 128, tab 18) at reference scale, its values for class token.
local function chat(N, st, class, o)
    local w = N.Panel.RailWindow(UIParent, o or { labels = { "General", "Guild", "Party" }, motionOn = function() return true end })
    local v = N.Style.WindowRailValues(st, class or "MAGE", { tab = 18 })
    local g = N.Panel.RailPaint(w, { values = v, scale = 1, window = { x = 10, y = 20, w = 252, h = 128 } })
    return w, g, v
end

-- == Geometry ==

T.test("rail window: the window placement puts the rail on top, the gap, then the body and its pad", function()
    local C = load().Construct
    local g = C.RailWindow({ tab = 18, gap = 3, pad = 6, window = { x = 0, y = 0, w = 252, h = 128 } })
    T.eq(rect(g.rail), "0,0 252x18", "the rail, tab tall")
    T.eq(rect(g.body), "0,21 252x107", "the body under a 3 px gap")
    T.eq(rect(g.content), "6,27 240x95", "the content inside a 6 px pad")
    T.eq(rect(g.outer), "0,0 252x128")
    g = C.RailWindow({ tab = 20 * 0.8333, gap = 3 * 0.8333, pad = 6 * 0.8333, window = { x = 0, y = 0, w = 250, h = 150 } })
    T.eq(g.tab .. "/" .. g.gap .. "/" .. g.pad, "17/2/5", "16.67, 2.50 less a hair and 5.00 round to whole px")
end)

T.test("rail window: a content rect given from outside grows the body around it and sets the rail above", function()
    local C = load().Construct
    local g = C.RailWindow({ tab = 18, gap = 3, pad = 6, content = { x = 10, y = 30, w = 240, h = 95 } })
    T.eq(rect(g.content), "10,30 240x95", "the content stays where it was given")
    T.eq(rect(g.body), "4,24 252x107", "the body pad px around it")
    T.eq(rect(g.rail), "4,3 252x18", "the rail gap px above the body")
    T.eq(rect(g.outer), "4,3 252x128")
end)

T.test("rail window: a tab of 0 leaves the rail and the gap out", function()
    local C = load().Construct
    local g = C.RailWindow({ tab = 0, gap = 3, pad = 6, window = { x = 0, y = 0, w = 252, h = 128 } })
    T.eq(g.rail.h, 0)
    T.eq(rect(g.body), "0,0 252x128", "the body is the whole window")
end)

T.test("rail window: the underline's center is tab - border / 2 - size / 2 - clear, inset 3 from the span", function()
    local C = load().Construct
    local o = { size = 1.25, inset = 3, clear = 2, border = 1.25 }
    local p = C.RailUnderline(0, 84, 18, o)
    local rows, x0, x1, cover = {}, math.huge, -math.huge, 0
    for _, it in ipairs(p) do
        rows[#rows + 1] = it.y .. ":" .. it.a
        x0, x1 = math.min(x0, it.x), math.max(x1, it.x + it.w)
        cover = cover + it.a * it.w * it.h
    end
    table.sort(rows)
    T.eq(table.concat(rows, ","), "14:1,15:0.25", "14.125 to 15.375, moved up .125 to fill row 14")
    T.eq(x0 .. "-" .. x1, "3-81", "3 px in from each end")
    T.near(cover, 78 * 1.25, 1e-9, "1.25 px over the span")

    -- The clear follows the border's width.

    p = C.RailUnderline(0, 84, 18, { size = 1.25, inset = 3, clear = 2, border = 2 })
    local bottom = 0
    for _, it in ipairs(p) do bottom = math.max(bottom, it.y + it.h) end
    T.eq(bottom, 15, "a 2 px border: the bottom at 18 - 1 - 2")
    T.eq(#C.RailUnderline(0, 84, 18, { size = 0, inset = 3, clear = 2, border = 1.25 }), 0, "size 0 draws nothing")
    T.eq(#C.RailUnderline(10, 15, 18, o), 0, "a span shorter than the insets draws nothing")
end)

-- == Values ==

T.test("rail window: values default to the look's, ink first, the class pigment, Graphite and custom by choice", function()
    local N = load()
    local St = N.Style
    local v = St.WindowRailValues({}, "MAGE", { tab = 20 })
    local C = St.COMIC
    T.eq(St.ToHex(v.rail.color) .. " " .. v.rail.alpha, St.ToHex(C.panel) .. " " .. C.panelAlpha, "the rail's background")
    T.eq(St.ToHex(v.body.color) .. " " .. v.body.alpha, St.ToHex(C.panel) .. " " .. C.panelAlpha, "and the body's")
    T.eq(St.ToHex(v.border.color), St.ToHex(C.ink), "the perimeter in ink")
    T.eq(v.border.size, C.border)
    T.eq(St.ToHex(v.underline.color), St.ToHex(St.M028.classes.MAGE[1]), "the underline in the class pigment")
    T.eq(v.gap .. "/" .. v.pad .. "/" .. v.tab, "0/6/20", "no gap, pad 6, the meter's tab 20")
    T.eq(St.ToHex(v.shadow.color), St.ToHex(C.drop.color))
    T.eq(table.concat({ v.shadow.alpha, v.shadow.sigma, v.shadow.x, v.shadow.y }, " "),
        table.concat({ C.drop.alpha, 0, C.drop.x, -C.drop.y }, " "), "a flat shadow, right and down")
    v = St.WindowRailValues({ ["border.source"] = "class" }, "MAGE")
    T.eq(St.ToHex(v.border.color), St.ToHex(St.M028.classes.MAGE[1]), "the class start pigment by choice")
    v = St.WindowRailValues({ ["border.source"] = "graphite" }, "MAGE")
    T.eq(St.ToHex(v.border.color), "#343E40", "Graphite")
    v = St.WindowRailValues({ ["border.source"] = "custom", ["border.color"] = { 1, 0, 0 } }, "MAGE")
    T.eq(St.ToHex(v.border.color), "#FF0000", "custom")
    T.eq(St.ToHex(St.WindowRailValues({ ["border.source"] = "class" }, "NOTACLASS").border.color), "#343E40", "no pair: Graphite")
    v = St.WindowRailValues({ ["rail.on"] = false, ["shadow.on"] = false, ["underline.alpha"] = 0 }, "MAGE")
    T.eq(v.rail.alpha + v.shadow.alpha + v.underline.alpha, 0, "off and 0 come back at alpha 0")
    T.truthy(not pcall(St.WindowRailValues, {}, "MAGE", { tabb = 1 }), "a misspelled name fails")
    for _, p in ipairs(St.WINDOW_RAIL_PROPS) do
        T.truthy(p[1] and p[2] and p[3] ~= nil and p[4], "prop " .. tostring(p[1]) .. " is whole")
    end
end)

-- == Drawing ==

T.test("rail window: with a gap, two housings, each with its well, a 1.25 perimeter and its own shadow", function()
    local N = load()
    local C = N.Construct
    local player = N.Player
    N.Player = setmetatable({}, { __index = function(_, k) error("the rail window reached Player." .. tostring(k), 2) end })
    local w, g, v = chat(N, SPACED)
    N.Player = player
    T.eq(rect(g.rail) .. " | " .. rect(g.body), "10,20 252x18 | 10,41 252x107")
    local rh, bh = w.railHousing, w.bodyHousing
    T.truthy(rh.well:IsShown() and bh.well:IsShown(), "both wells")
    T.eq(shown(rh.view), #C.BorderRing(252, 18, 0, 1.25), "the rail's perimeter")
    T.eq(shown(bh.view), #C.BorderRing(252, 107, 0, 1.25), "the body's perimeter")
    T.eq(rh.shadow.used, #C.SoftOutline(252, 18, 0, C.BlurSigma(3), 0, 3, 0), "the rail's shadow, sigma 3, 3 down")
    T.eq(bh.shadow.used, #C.SoftOutline(252, 107, 0, C.BlurSigma(3), 0, 3, 0), "the body's shadow")
    local _, _, _, wa = bh.well:GetVertexColor()
    T.near(wa, v.body.alpha, 1e-6, "the body's well at its opacity")
    T.eq(w.rail:GetFrameLevel(), w.body:GetFrameLevel(), "rail and body at one level")
    T.truthy(w.content:GetFrameLevel() > rh.view.layer:GetFrameLevel(), "content over the perimeter")
    T.truthy(w.tabs.top.layer:GetFrameLevel() > rh.view.layer:GetFrameLevel(), "the underline over the rail's stroke")
end)

T.test("rail window: with no gap the two are one box, its outer line and flat shadow round both", function()
    local N = load()
    local C, S = N.Construct, N.Style.COMIC
    T.truthy(N.Links.SetGlobal("panel.keylineOpacity", 1))
    local w, g = chat(N)
    T.eq(rect(g.rail) .. " | " .. rect(g.body), "10,20 252x18 | 10,38 252x110", "the body on the rail's foot")
    local rh, bh = w.railHousing, w.bodyHousing
    T.eq(shown(rh.view), #C.BorderRing(252, 18, 0, S.border), "the rail's perimeter")
    T.eq(shown(bh.view), #C.BorderRing(252, 110, 0, S.border), "the body's perimeter")
    T.eq((rh.shadow and rh.shadow.used or 0) + (bh.shadow and bh.shadow.used or 0), 0, "no soft shadow")
    local function on(t)
        local out = {}
        for _, k in ipairs({ "top", "bottom", "left", "right" }) do if t[k] and t[k]:IsShown() then out[#out + 1] = k end end
        return table.concat(out, " ")
    end
    T.eq(on(rh.print.line) .. " | " .. on(rh.print.drop), "top left right | right", "nothing of the rail's where the body starts")
    T.eq(on(bh.print.line) .. " | " .. on(bh.print.drop), "bottom left right | bottom right", "and nothing of the body's at its top")
    N.Panel.RailAway(w)
    T.falsy(rh.print.line.top:IsVisible() or bh.print.drop.right:IsVisible(), "put away")
end)

T.test("rail window: the rail hosts three equal tabs and the class underline under the first", function()
    local N = load()
    local w = chat(N)
    local s = w.tabs
    T.eq(s.o.style, "rail")
    local spans = {}
    for i, b in ipairs(s.buttons) do
        local _, _, _, x = b:GetPoint(1)
        spans[i] = math.floor(x / N.Geometry.Px(w.rail, 1) + 0.5)
    end
    T.eq(table.concat(spans, ","), "0,84,168", "equal spans over the rail")
    T.eq(s.line[1] .. "-" .. s.line[2], "0-84")
    T.eq(shown(s.top, "line:"), #N.Construct.RailUnderline(0, 84, 18, { size = 1.25, inset = 3, clear = 2, border = N.Style.WINDOW_RAIL.border.size }),
        "the underline's pixels")
    local t = s.top.jk["line:1"]
    local r, gg, b = t:GetVertexColor()
    local m = N.Style.M028.classes.MAGE[1]
    T.near(r + gg + b, m[1] + m[2] + m[3], 1e-6, "in the class pigment")
end)

T.test("rail window: a click moves the underline by Elastic; a repaint mid-move does not restart it", function()
    local N = load()
    local motion = true
    local w = chat(N, nil, nil, { labels = { "A", "B", "C" }, motionOn = function() return motion end })
    local s = w.tabs
    N.Panel.Select(s, 3)
    local tick = s.driver:GetScript("OnUpdate")
    T.truthy(tick, "the underline animates")
    tick(s.driver, 0.25)
    T.truthy(s.line[1] < 10 and s.line[2] > 240, "near the union at mid-time")
    local mid = { s.line[1], s.line[2] }

    -- An unrelated repaint (a class change) keeps the drawn span and the running move.

    N.Panel.RailPaint(w, { values = N.Style.WindowRailValues({}, "DRUID", { tab = 18 }), scale = 1,
        window = { x = 10, y = 20, w = 252, h = 128 } })
    T.eq(s.line[1] .. "-" .. s.line[2], mid[1] .. "-" .. mid[2], "drawn where it was")
    T.eq(s.driver:GetScript("OnUpdate"), tick, "the same move runs on")
    tick(s.driver, 0.25)
    T.eq(s.line[1] .. "-" .. s.line[2], "168-252", "lands at 500 ms, not restarted")
    T.isnil(s.driver:GetScript("OnUpdate"), "no work at rest")
    N.Panel.Select(s, 3)
    T.isnil(s.driver:GetScript("OnUpdate"), "the same tab starts nothing")
    motion = false
    N.Panel.Select(s, 1)
    T.eq(s.line[1] .. "-" .. s.line[2], "0-84", "motion off snaps")
    T.isnil(s.driver:GetScript("OnUpdate"))
end)

T.test("rail window: every layer off or at 0 draws nothing", function()
    local N = load()
    local w = chat(N, { ["rail.on"] = false, ["body.alpha"] = 0, ["border.size"] = 0, ["shadow.alpha"] = 0,
        ["underline.on"] = false })
    local rh, bh = w.railHousing, w.bodyHousing
    T.truthy(not (rh.well and rh.well:IsShown()), "rail off: no well")
    T.truthy(not (bh.well and bh.well:IsShown()), "body alpha 0: no well")
    T.eq(shown(rh.view) + shown(bh.view), 0, "border size 0: no perimeter")
    T.eq((rh.shadow and rh.shadow.used or 0) + (bh.shadow and bh.shadow.used or 0), 0, "shadow alpha 0: none")
    T.eq(shown(w.tabs.top, "line:"), 0, "underline off: none")
    local w2 = chat(N, { tab = 0 })
    T.falsy(w2.rail:IsShown(), "tab 0: no rail")
    T.eq(w2.rects.body.h, 128, "the body takes the window")
    N.Panel.RailAway(w)
    T.falsy(w.frame:IsShown(), "put away")
end)

T.test("rail window: placed around a content rect another frame owns, which never moves", function()
    local N = load()
    local lines = CreateFrame("Frame", nil, UIParent)
    lines:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -200)
    lines:SetSize(200, 80)
    local p1 = { lines:GetPoint(1) }
    local w = N.Panel.RailWindow(UIParent, { labels = { "General", "Guild", "Party" } })
    local g = N.Panel.RailPaint(w, { values = N.Style.WindowRailValues(SPACED, "MAGE"), scale = 1, anchor = lines,
        content = { x = 0, y = 0, w = 240, h = 96 } })
    T.eq(rect(g.body), "-6,-6 252x108", "the body around the given content")
    T.eq(rect(g.rail), "-6,-39 252x30", "the rail above it")
    local _, rel = w.frame:GetPoint(1)
    T.eq(rel, lines, "the holder hangs on the content's frame")
    local p2 = { lines:GetPoint(1) }
    T.eq(table.concat({ tostring(p2[1]), tostring(p2[4]), tostring(p2[5]) }, ","),
        table.concat({ tostring(p1[1]), tostring(p1[4]), tostring(p1[5]) }, ","), "the content's frame is not moved")
    T.eq(lines:GetNumPoints(), 1)
end)

-- == Collapse, the underline's fit, motion and reuse ==

-- Every texture of housing h the player could see.
local function seen(h)
    local n = (h.well and h.well:IsVisible()) and 1 or 0
    for _, t in pairs(h.view.jk) do if t:IsVisible() then n = n + 1 end end
    for _, layer in ipairs({ h.bloom or {}, h.shadow or {} }) do
        for _, t in ipairs(layer.pool or {}) do if t:IsVisible() then n = n + 1 end end
    end
    for _, print in ipairs({ h.print and h.print.line or {}, h.print and h.print.drop or {} }) do
        for _, t in pairs(print) do if t:IsVisible() then n = n + 1 end end
    end
    return n
end

local function lineSeen(s)
    local n = 0
    for key, t in pairs(s.top.jk) do if key:find("line:", 1, true) == 1 and t:IsVisible() then n = n + 1 end end
    return n
end

local function paintAt(N, w, x, y, wd, ht, st)
    return N.Panel.RailPaint(w, { values = N.Style.WindowRailValues(st or {}, "MAGE", { tab = 18 }), scale = 1,
        window = { x = x, y = y, w = wd, h = ht } })
end

local function softs(h) return h.shadow and h.shadow.used or 0 end

-- A window with settings st, its gap drawn gap px, painted without room for a piece and whole again.
local function collapses(N, st, gap)
    local C = N.Construct
    local w = chat(N, st)
    local whole = { rail = seen(w.railHousing), body = seen(w.bodyHousing) }
    T.truthy(whole.rail > 0 and whole.body > 0, "drawn at 252 x 128")

    -- The tab and the gap alone leave the body no height.

    local g = paintAt(N, w, 10, 20, 252, 18 + gap, st)
    T.eq(g.body.h, 0)
    T.falsy(w.body:IsShown(), "the body is hidden")
    T.eq(seen(w.bodyHousing), 0, "no well, perimeter or shadow for a body with no height")
    T.eq(softs(w.bodyHousing), 0, "the body's shadow is put away")
    T.falsy(w.content:IsVisible(), "no content")
    T.eq(seen(w.railHousing), whole.rail + (gap > 0 and 0 or 2), "the rail still draws whole, and its foot where the body was")

    paintAt(N, w, 10, 20, 252, 128, st)
    T.eq(seen(w.bodyHousing), whole.body, "the body draws whole again")
    T.eq(softs(w.bodyHousing), gap > 0 and #C.SoftOutline(252, 107, 0, C.BlurSigma(3), 0, 3, 0) or 0)
    T.truthy(w.content:IsVisible(), "the content again")

    -- A window with no width leaves both pieces nothing to draw.

    paintAt(N, w, 10, 20, 0, 128, st)
    T.falsy(w.rail:IsShown() or w.body:IsShown(), "both hidden")
    T.eq(seen(w.railHousing) + seen(w.bodyHousing), 0, "neither draws")
    T.eq(lineSeen(w.tabs), 0, "no underline")
    paintAt(N, w, 10, 20, 252, 128, st)
    T.eq(seen(w.railHousing) .. "/" .. seen(w.bodyHousing), whole.rail .. "/" .. whole.body, "both whole again")
    T.truthy(lineSeen(w.tabs) > 0, "the underline again")

    -- A body only as tall as its pad leaves the content no height.

    g = paintAt(N, w, 10, 20, 252, 18 + gap + 12, st)
    T.eq(g.body.h .. "/" .. g.content.h, "12/0")
    T.truthy(w.body:IsShown(), "the body draws")
    T.falsy(w.content:IsShown(), "the content is hidden")
    paintAt(N, w, 10, 20, 252, 128, st)
    T.truthy(w.content:IsShown(), "and shown again")

    -- Tab 0 hides the rail, then a tab draws it whole again.

    local v0 = N.Style.WindowRailValues(setmetatable({ tab = 0 }, { __index = st }), "MAGE")
    N.Panel.RailPaint(w, { values = v0, scale = 1, window = { x = 10, y = 20, w = 252, h = 128 } })
    T.eq(seen(w.railHousing), 0, "tab 0: no rail")
    T.eq(lineSeen(w.tabs), 0, "tab 0: no underline")
    paintAt(N, w, 10, 20, 252, 128, st)
    T.eq(seen(w.railHousing), whole.rail, "the rail whole again")
end

T.test("rail window: a body, rail or content with no area draws nothing and comes back whole", function()
    local N = load()
    collapses(N, SPACED, 3)
    T.truthy(N.Links.SetGlobal("panel.keylineOpacity", 1))
    collapses(N, {}, 0)
end)

-- The share of each pixel row the rail's two strokes cover.
local function strokeRows(tab, border)
    local rows = {}
    for _, at in ipairs({ 0, tab }) do
        local a, b = Scan.span(at, border)
        for y = math.floor(a), math.ceil(b) - 1 do rows[y] = (rows[y] or 0) + math.min(b, y + 1) - math.max(a, y) end
    end
    return rows
end

T.test("rail window: the underline keeps its full size and formula wherever it fits, and draws nothing where not", function()
    local C = load().Construct

    -- The review's case: tab 4, border 2, size 1.25, clear 2 would need its top at -.25.

    T.eq(#C.RailUnderline(0, 84, 4, { size = 1.25, inset = 3, clear = 2, border = 2 }), 0, "no thinner or shifted line")
    T.truthy(#C.RailUnderline(0, 84, 4, { size = 0.8, inset = 3, clear = 2, border = 1.2 }) > 0,
        "a decimal exact fit draws (tab 4, border 1.2, size 0.8, clear 2)")

    local fits, misses = 0, 0
    for _, tab in ipairs({ 3, 4, 5, 6, 7, 8, 12, 17, 18, 20 }) do
        for _, border in ipairs({ 0, 1, 1.25, 1.5, 2, 2.5 }) do
            for _, size in ipairs({ 1, 1.25, 2, 2.5 }) do
                for _, clear in ipairs({ 0, 1.5, 2, 2.5 }) do
                    local o = { size = size, inset = 3, clear = clear, border = border }
                    local p = C.RailUnderline(0, 84, tab, o)
                    local bottom = tab - border / 2 - clear
                    local fit = bottom - size >= border / 2
                    local name = ("tab %s border %s size %s clear %s"):format(tab, border, size, clear)
                    if not fit then
                        misses = misses + 1
                        T.eq(#p, 0, name .. ": does not fit, draws nothing")
                    else
                        fits = fits + 1
                        local got, sum, mid, top = {}, 0, 0, 0
                        for _, it in ipairs(p) do
                            T.eq(it.x .. "+" .. it.w, "3+78", name .. ": inset 3 over the span")
                            for j = it.y, it.y + it.h - 1 do got[j] = (got[j] or 0) + it.a end
                        end
                        local strokes = strokeRows(tab, border)
                        local _, room = Scan.span(0, border)
                        local roomy = math.floor((Scan.span(tab, border))) - math.ceil(room) >= 1
                        for j, a in pairs(got) do
                            sum, mid, top = sum + a, mid + a * (j + 0.5), math.max(top, a)
                            T.truthy(not roomy or a + (strokes[j] or 0) <= 1 + 1e-9, name .. ": clear of the border on row " .. j)
                        end
                        T.near(sum, size, 1e-9, name .. ": full size")
                        T.near(top, 1, 1e-9, name .. ": one row whole")
                        T.near(mid / sum, bottom - size / 2, 1, name .. ": the center formula, within a pixel")
                    end
                end
            end
        end
    end
    T.truthy(fits > 0 and misses > 0, "both sides of the rule are exercised")
end)

T.test("rail window: a retarget mid-move starts from the drawn span; RailAway mid-move stops it", function()
    local N = load()
    local w = chat(N, nil, nil, { labels = { "A", "B", "C" }, motionOn = function() return true end })
    local s = w.tabs
    N.Panel.Select(s, 3)
    local tick = s.driver:GetScript("OnUpdate")
    tick(s.driver, 0.1)
    local drawn = { s.line[1], s.line[2] }
    T.truthy(drawn[1] ~= 0 or drawn[2] ~= 84, "moved off the first span")
    N.Panel.Select(s, 2)
    T.eq(s.line[1] .. "-" .. s.line[2], drawn[1] .. "-" .. drawn[2], "the new move starts where the line is drawn")
    local tick2 = s.driver:GetScript("OnUpdate")
    T.truthy(tick2 and tick2 ~= tick, "a new move")
    tick2(s.driver, 0.5)
    T.eq(s.line[1] .. "-" .. s.line[2], "84-168", "lands on the second span")
    T.isnil(s.driver:GetScript("OnUpdate"))

    N.Panel.Select(s, 1)
    s.driver:GetScript("OnUpdate")(s.driver, 0.1)
    N.Panel.RailAway(w)
    T.isnil(s.driver:GetScript("OnUpdate"), "put away: the move stops")
    T.eq(s.line[1] .. "-" .. s.line[2], "0-84", "at rest on the active span")
    T.falsy(w.frame:IsShown())
    paintAt(N, w, 10, 20, 252, 128)
    T.truthy(w.frame:IsShown() and lineSeen(s) > 0, "the next paint draws it whole")
    T.eq(seen(w.bodyHousing), seen(chat(N).bodyHousing), "the body as a fresh window draws it")
end)

T.test("rail window: repeated paint and put away reuses its frames and buttons", function()
    local N = load()
    local w = chat(N)
    local s = w.tabs
    local made, create = 0, _G.CreateFrame
    _G.CreateFrame = function(...) made = made + 1; return create(...) end
    local counts = {}
    for i = 1, 5 do
        paintAt(N, w, 10, 20, 252, i % 2 == 0 and 18 or 128)
        N.Panel.RailAway(w)
        paintAt(N, w, 10, 20, 252, 128, i == 3 and { tab = 0 } or nil)
        counts[i] = #{ w.frame:GetChildren() } .. "/" .. #{ w.rail:GetChildren() } .. "/" .. #s.buttons
    end
    _G.CreateFrame = create
    T.eq(made, 0, "no frame made after the first paint")
    T.eq(w.tabs, s, "the same strip")
    for i = 2, 5 do T.eq(counts[i], counts[1], "cycle " .. i) end
    T.eq(#s.buttons, 3)
end)

T.test("rail window: a content placement's offsets and sizes follow a repaint", function()
    local N = load()
    local lines = CreateFrame("Frame", nil, UIParent)
    lines:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -200)
    lines:SetSize(200, 80)
    local w = N.Panel.RailWindow(UIParent, { labels = { "General", "Guild", "Party" } })
    local function at(region, i)
        local _, rel, _, x, y = region:GetPoint(i)
        local u = N.Geometry.Px(rel, 1)
        return math.floor(x / u + 0.5) .. "," .. math.floor(-y / u + 0.5)
    end
    local function placed()
        return table.concat({ at(w.frame, 1), at(w.frame, 2), at(w.rail, 1), at(w.rail, 2), at(w.body, 1), at(w.body, 2),
            at(w.content, 1), at(w.content, 2) }, " ")
    end
    N.Panel.RailPaint(w, { values = N.Style.WindowRailValues(SPACED, "MAGE"), scale = 1, anchor = lines,
        content = { x = 0, y = 0, w = 240, h = 96 } })
    T.eq(placed(), "-6,-39 246,102 0,0 252,30 0,33 252,141 6,39 246,135",
        "outer from the anchor; rail, body and content from the outer's top left")
    local g = N.Panel.RailPaint(w, { values = N.Style.WindowRailValues(SPACED, "MAGE", { tab = 18 }), scale = 1, anchor = lines,
        content = { x = 4, y = 2, w = 200, h = 60 } })
    T.eq(rect(g.outer), "-2,-25 212x93")
    T.eq(placed(), "-2,-25 210,68 0,0 212,18 0,21 212,93 6,27 206,87", "every piece follows the new rects")
end)
