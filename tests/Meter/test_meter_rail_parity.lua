local stub = require("stub")
local W = require("meter_world")
local load, ROWS = W.load, W.ROWS
local withBreakdownData, windowLeft, hoverRow = W.withBreakdownData, W.windowLeft, W.hoverRow

-- The meter's behavior checks that test_meter.lua and test_meter_more.lua hold on the 009 looks,
-- on the curated outlined body with Full Chromatic rows and the totals strip: the hover popup's
-- layout, its spells, targets and icons, a custom solid fill, the hover header's fade and
-- retargeting, and the responsive header.

local function hex(c) return ("%.4f,%.4f,%.4f"):format(c[1], c[2], c[3]) end
local function anchorY(r) local _, _, _, _, y = r:GetPoint(1) return y end

local function readoutRows()
    return {
        { rank = 1, name = "Pinno", class = "MAGE", amount = 1420, isMine = true },
        { rank = 2, name = "Kael", class = "PRIEST", amount = 580 },
    }
end

-- == The hover popup ==

T.test("meter rail parity: the hover popup beside the row: title, mode line, spells with icons, targets", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    ns.Meter.Apply()
    local st = ns.Meter.Instance("main").store
    T.eq(st.windowStyle .. "/" .. st.rowStyle .. "/" .. st.headerStyle, "rail/chromatic/totals", "the curated looks")
    windowLeft(ns, 900)
    local bar = hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    T.truthy(hp and hp.frame:IsShown(), "PinnoUI's popup is up")
    T.falsy(table.concat(fx.calls, ","):find("hover:", 1, true), "Daylight UI's popup stays closed")
    T.eq(stub.Text(hp.title), "2. Kael", "named as its row, rank included")
    local named, want = { hp.title:GetTextColor() }, ns.Style.ClassTextColor("PRIEST")
    T.eq(hex(named), hex(want), "the class text color")
    T.truthy(stub.Text(hp.sub):find("Damage Done", 1, true) and stub.Text(hp.sub):find("Overall", 1, true))

    -- Full Chromatic rows: no lift, a gap under the mode line.
    local text = hp.o.textSize + 4
    T.eq(hp.o.rowStyle, "chromatic", "the popup's rows follow the window's row style")
    T.eq(hp.rows[1].lift, 0, "a full-height bar")
    T.eq(anchorY(hp.rows[1].bar), -ns.Geometry.Px(hp.content, text + ns.Layout.Px(ns.MeterHover.SUB_GAP, 1)),
        "a gap under the mode line")
    T.eq(stub.Text(hp.rows[1].name), "Smite")
    T.truthy(stub.Text(hp.rows[1].value):find("(60%)", 1, true), "the share of a plain list")
    T.truthy(hp.head:IsShown(), "damage done lists targets")
    T.eq(stub.Text(hp.rows[4].name), "Dummy")
    T.falsy(hp.rows[5] and hp.rows[5].bar:IsShown())

    -- Placement: left of the window, level with the row.
    local point, rel, relPoint = hp.frame:GetPoint(1)
    T.eq(point .. ">" .. relPoint, "TOPRIGHT>TOPLEFT", "left of the window")
    T.eq(rel, bar, "level with the row")
    T.eq(ns.MeterHover.last.side, "left")

    -- Icons in a slot left of the bar; a spell without one keeps the slot; targets have none.
    T.eq(hp.rows[1].icon:GetTexture(), 135924)
    T.truthy(hp.rows[1].icon:IsShown())
    T.falsy(hp.rows[3].icon:IsShown(), "Melee has no icon")
    local function barLeft(i) local _, _, _, x = hp.rows[i].bar:GetPoint(1) return x end
    T.eq(barLeft(3), barLeft(1), "bars stay aligned")
    T.truthy(barLeft(1) > 0, "the bar starts after the icon")
    T.eq(barLeft(4), 0, "a target row has no icon slot")

    -- The window's content sizes, well and text inset.
    local mp = ns.Meter.Panel("main")
    T.eq(hp.o.rowHeight .. "/" .. hp.o.textSize, mp.o.rowHeight .. "/" .. mp.o.textSize)
    T.eq(hp.o.textInset, mp.o.textInset)
    T.near(select(4, hp.rows[1].bar.back:GetVertexColor()), 0.9, 1e-9, "the row well")
end)

T.test("meter rail parity: the popup goes right of a window at the screen's left edge", function()
    local ns, fx = load({ rows = ROWS })
    withBreakdownData(fx)
    ns.Meter.Apply()
    windowLeft(ns, 10)
    local bar = hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    local point, rel, relPoint = hp.frame:GetPoint(1)
    T.eq(point .. ">" .. relPoint, "TOPLEFT>TOPRIGHT", "right of the window")
    T.eq(rel, bar)
    T.eq(ns.MeterHover.last.side, "right")
end)

-- == A custom solid fill ==

T.test("meter rail parity: a custom solid color fills Full Chromatic rows flat, unmixed, at the fill opacity", function()
    local ns = load({ rows = ROWS })
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    ns.Meter.Set("main", "barColor", "custom")
    ns.Meter.Set("main", "barCustom", { 1, 0, 0 })
    local t = p.rows[1].bar:GetStatusBarTexture()
    local r, g, b, a = t:GetVertexColor()
    T.eq(hex({ r, g, b }), hex({ 1, 0, 0 }), "the custom color as picked")
    T.near(a, 0.85, 1e-9, "at the fill opacity")
    local er = { p.rows[1].bar.edge.on:GetVertexColor() }
    T.eq(hex(er), hex({ 1, 0, 0 }), "the edge follows the fill")
    ns.Meter.Set("main", "barColor", "class")
    T.truthy(t.__gradient, "the class pair again")
end)

-- == The hover header ==

T.test("meter rail parity: the hover header fades title, fight label and close over 180 ms; rows, body and totals stay", function()
    local ns, fx = load({ rows = readoutRows(), settings = { ["meter.header"] = "hover" } })
    local fades = {}
    local fade = ns.Daylight.Fade
    ns.Daylight.Fade = function(region, alpha, speed) fades[#fades + 1] = { region, alpha, speed }; return fade(region, alpha, speed) end
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    local p = inst.p
    local rowY, totY = anchorY(p.rows[1].bar), anchorY(p.totals.amount)
    local wellA = p.body.housing.last.well.alpha
    for _, r in ipairs({ p.title, p.fightButton, p.close }) do
        T.eq(r:GetAlpha(), 0, "built at rest, hidden at once")
        for _, f in ipairs(fades) do T.truthy(f[1] ~= r, "no fade at build") end
    end
    local n = #fades
    p.frame.__over = true
    ns.Meter.HeaderHover(inst)
    T.eq(#fades, n + 3, "title, fight label and close")
    for i = n + 1, n + 3 do T.eq(fades[i][2], 1); T.eq(fades[i][3], 0.18, "over 180 ms") end
    T.eq(fades[n + 1][1], p.title)
    ns.Meter.HeaderHover(inst)
    T.eq(#fades, n + 3, "no new fade while the target holds")
    p.frame.__over = false
    ns.Meter.HeaderHover(inst)
    T.eq(fades[#fades][2], 0, "leaving retargets to 0")
    T.eq(anchorY(p.rows[1].bar), rowY, "rows stationary")
    T.eq(anchorY(p.totals.amount), totY, "totals stationary")
    T.eq(p.body.housing.last.well.alpha, wellA, "the body never fades")
    T.truthy(p.totals.amount:IsShown() and p.body:IsShown(), "totals and body visible")

    -- The title under the pointer counts as the window.
    local b = p.modeButton
    p.frame.__over = true
    b:GetScript("OnEnter")(b)
    T.eq(fades[#fades][2], 1, "the title's hover shows the header")
    p.frame.__over = false
    b:GetScript("OnLeave")(b)
    T.eq(fades[#fades][2], 0)

    -- Motion off: set at once; "always" keeps it shown, at Overall.
    ns.Daylight.MotionOn = function() return false end
    p.frame.__over = true
    n = #fades
    ns.Meter.HeaderHover(inst)
    T.eq(#fades, n, "motion off: no fade")
    T.eq(p.title:GetAlpha(), 1, "set at once")
    fx.settings["meter.header"] = "always"
    p.frame.__over = false
    ns.Meter.HeaderHover(inst)
    T.eq(p.title:GetAlpha(), 1, "always: shown")
    ns.Meter.Set("main", "overall", 0.5)
    T.near(p.title:GetAlpha(), 0.5, 1e-9, "at Overall")
    T.near(p.close:GetAlpha(), 0.5, 1e-9)
end)

-- == The responsive header ==

T.test("meter rail parity: the close control and fight label in the body's band; the band grows to the title", function()
    local ns = load({ rows = readoutRows() })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    local p, st = inst.p, inst.store
    local s = ns.Layout.Scale(p.frame)
    local c = p.closeCtl
    local ink = math.floor(ns.Controls.CLOSE.ink * ns.Layout.PxPerUnit() + 0.5)
    T.eq(c.rect.glyph, ink, "the ink follows the UI scale")
    local g = ns.Meter.BodyFrame(st, s)
    T.eq(c.rect.h, math.min(g.head, c.rect.h), "no taller than the band")
    T.eq(c.rect.right, p.o.pad, "its right edge at the window's padding")
    local point, rel, relPoint = p.fightButton:GetPoint(1)
    T.eq(rel, p.close, "the fight label sits left of the close area")
    T.eq(point .. ">" .. relPoint, "RIGHT>LEFT")

    -- Large text: the band grows; nothing is compressed; the stored height stays.
    local h0 = st.h
    ns.Meter.Set("main", "titleSize", 20)
    g = ns.Meter.BodyFrame(st, s)
    T.eq(g.head, ns.Layout.Px(20 + ns.Meter.BODY.titleGap, s), "grown to the title")
    T.eq(p.band.h, g.head)
    T.isnil(rawget(st, "header"), "nothing stored")
    T.eq(st.h, h0, "the stored height stays")
    T.eq(c.rect.glyph, ink, "the ink ignores the window's text sizes")
    T.eq(ns.Panel.Top(p), g.contentTop + p.o.lead, "the rule and rows follow it")
    T.eq(anchorY(p.title), -ns.Geometry.Px(p.frame, p.band.top + p.band.h / 2), "the title centered in the band")

    -- A set Header height is the band's height, never below the title.
    ns.Meter.Set("main", "header", 40)
    T.eq(p.band.h, ns.Layout.Px(40, s), "a taller set band")
    ns.Meter.Set("main", "header", 12)
    T.eq(p.band.h, ns.Layout.Px(20, s), "raised to the title")
    ns.Meter.ResetPart("main", "content")
    T.isnil(rawget(st, "header"))
    T.eq(p.band.h, ns.Layout.Px(ns.Meter.BODY.head, s), "curated again")

    -- Hover never changes the band.
    local h = p.band.h
    p.frame.__over = true
    ns.Meter.HeaderHover(inst)
    p.frame.__over = false
    ns.Meter.HeaderHover(inst)
    T.eq(p.band.h, h)
    c.frame:GetScript("OnClick")(c.frame)
    T.falsy(p.frame:IsShown(), "close still hides the window")
end)
