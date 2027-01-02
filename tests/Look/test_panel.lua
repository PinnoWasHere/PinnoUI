local stub = require("stub")

-- Production primitives: the Daylight UI adapter, the 009 panel window, meter rows with the
-- Continuous Edge, and the Embedded tab strip with Elastic.

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true })
    return DUI, ns
end

-- == Adapter ==

T.test("adapter: meter calls pass through; missing ones read as unavailable", function()
    local DUI, ns = load()
    DUI.API.MeterRows = function(id) return { { rank = 1, name = "Pinno", window = id } } end
    DUI.API.MeterWindows = function() return { { id = "main" } } end
    local rows = ns.Daylight.Meter.Rows()
    T.eq(rows[1].window, "main")
    T.truthy(ns.Daylight.Available("meter"))
    DUI.API.MeterRows = function() error("boom") end
    T.isnil(ns.Daylight.Meter.Rows("main"), "an error reads as nothing")
    DUI.API.MeterRows = nil
    T.falsy(ns.Daylight.Available("meter"))
end)

T.test("adapter: threat rows are copied from the backend; chat tabs and pick go through the public calls", function()
    local DUI, ns = load()
    local list = { { name = "Kaladin", class = "WARRIOR", value = 12400, scaled = 100, tank = true } }
    local TM = { SAMPLE_TARGET = "Torol Sadeas" }
    function TM.Sample() return true end
    function TM.Mob() return nil end
    function TM.Collect() return list, false, 13640, 17732 end
    local picked
    local Box = { main = { picked = 2 } }
    function Box.Tabs() return { { name = "General" }, { name = "Guild" } } end
    function Box.Pick(i) picked = i end
    DUI.GetModule = function(_, name)
        if name == "InfoPanel" then return { enabled = true, ns = { ThreatMeter = TM } } end
        if name == "Chat" then return { enabled = true, ns = { Box = Box } } end
    end
    local rows, secret, pull, top, target = ns.Daylight.Threat.Rows()
    T.eq(rows[1].name, "Kaladin")
    T.truthy(rows[1] ~= list[1], "a copy, not the backend's reused entry")
    T.eq(secret, false)
    T.eq(pull, 13640)
    T.eq(top, 17732)
    T.eq(target, "Torol Sadeas")
    -- Public calls first (API 1.23).
    DUI.API.ChatTabs = function()
        return { { index = 1, name = "General", unread = 0 }, { index = 2, name = "Guild", unread = 3, picked = true } }
    end
    DUI.API.SelectChatTab = function(i) picked = "api:" .. i; return true end
    local tabs, sel = ns.Daylight.Chat.Tabs()
    T.eq(#tabs, 2)
    T.eq(sel, 2)
    T.eq(tabs[2].unread, 3)
    T.truthy(ns.Daylight.Chat.Pick(1))
    T.eq(picked, "api:1")
    -- Daylight UI 3.0.1 (API 1.32) is the least PenUltimate UI runs on, so the box's own list is never asked.
    DUI.API.ChatTabs, DUI.API.SelectChatTab = nil, nil
    T.isnil(ns.Daylight.Chat.Tabs(), "no public list: none")
    T.falsy(ns.Daylight.Chat.Pick(1))
    T.eq(picked, "api:1", "the box is never picked directly")
    T.truthy(ns.Daylight.Available("threat") and ns.Daylight.Available("chat"))
    DUI.GetModule = function() return { enabled = false } end
    T.falsy(ns.Daylight.Available("chat"), "a module that is off is unavailable")
    T.isnil(ns.Daylight.Threat.Rows())
end)

-- Daylight UI's InfoPanel with a meter switch and a fold arrow its layout shows when off,
-- read and written through Daylight UI's Get, Set and GetSetting.
local function infoPanel(DUI, enabled)
    local arrow = CreateFrame("Button", nil, UIParent)
    arrow:Hide()
    local main = { id = "main", kind = "meter", cfg = {}, path = "meter" }
    local mod = { enabled = true, db = { meter = { enabled = enabled } }, ns = { Panel = { arrow = arrow },
        Windows = { List = function() return { main } end, Get = function(_, id) return id == "main" and main or nil end } } }
    local writes = {}
    local getModule, get = DUI.GetModule, DUI.Get
    DUI.GetModule = function(self, name) if name == "InfoPanel" then return mod end return getModule(self, name) end
    DUI.Get = function(self, scope, path)
        if scope == "InfoPanel" and path == "meter.enabled" then return mod.db.meter.enabled end
        return get(self, scope, path)
    end
    DUI.API.GetSetting = function(scope, path)
        if scope == "InfoPanel" and path == "meter.enabled" then return mod.db.meter.enabled end
    end
    DUI.Set = function(_, scope, path, value)
        writes[#writes + 1] = path .. "=" .. tostring(value)
        mod.db.meter.enabled = value
        arrow:SetShown(value ~= true)
        DUI.Fire("SettingChanged", scope, path, value)
        return true
    end
    return mod, arrow, writes
end

T.test("adapter: a stand-in switches Daylight UI's meter off and keeps its fold arrow hidden; giving it back puts it back", function()
    local DUI, ns = load()
    local mod, arrow, writes = infoPanel(DUI, true)
    T.truthy(ns.Daylight.Take("meter:main"))
    T.truthy(DUI.APIReport.StoodIn("meter:main"), "Daylight UI's public stand-in, never a write of PenUltimate UI's own")
    T.eq(mod.db.meter.enabled, false)
    T.falsy(arrow:IsShown(), "the fold arrow stays hidden")
    arrow:Show()
    T.falsy(arrow:IsShown(), "a layout that shows it again is undone")
    T.truthy(ns.Daylight.Take("meter:main"), "a second take keeps the same stand-in")
    T.eq(#writes, 1, "no second write")
    ns.Daylight.Give("meter:main")
    T.eq(mod.db.meter.enabled, true)
    T.falsy(ns.Daylight.Meter.Held())
    T.falsy(DUI.APIReport.StoodIn("meter:main"))
    arrow:Show()
    T.truthy(arrow:IsShown(), "the arrow is Daylight UI's again")
end)

T.test("adapter: a meter the player had off is not taken; nothing is taken without the info panel", function()
    local DUI, ns = load()
    local mod, _, writes = infoPanel(DUI, false)
    T.falsy(ns.Daylight.Take("meter:main"))
    T.eq(#writes, 0, "already off: nothing written")
    T.falsy(DUI.APIReport.StoodIn("meter:main"))
    mod.db.meter.enabled = true
    mod.enabled = false
    DUI.API.GetSetting = function() return nil end
    T.falsy(ns.Daylight.Take("meter:main"), "no InfoPanel, no stand-in")
    T.falsy(DUI.APIReport.StoodIn("meter:main"))
end)

T.test("adapter: the player switching a held window on ends the stand-in and tells the module once", function()
    local DUI, ns = load()
    local mod = infoPanel(DUI, true)
    local lost = 0
    T.truthy(ns.Daylight.Take("meter:main", function() lost = lost + 1 end))
    DUI:Set("InfoPanel", "meter.enabled", true)
    T.eq(lost, 1)
    T.falsy(ns.Daylight.Holds("meter:main"))
    T.eq(mod.db.meter.enabled, true, "the player's choice stands")
    T.falsy(ns.Daylight.Take("meter:main"), "not taken again until it is given")
    ns.Daylight.Give("meter:main")
    T.truthy(ns.Daylight.Take("meter:main"), "the module's next start takes it")
end)

-- == Panel ==

T.test("panel: M6 the raise listener runs only while a raised panel is open", function()
    local _, ns = load()
    local made = {}
    local create = _G.CreateFrame
    _G.CreateFrame = function(...)
        local f = create(...)
        made[#made + 1] = f
        return f
    end
    local p = ns.Panel.New({ name = "PenUltimateUITestRaiseA", title = "", w = 100, h = 80 })
    local q = ns.Panel.New({ name = "PenUltimateUITestRaiseB", title = "", w = 100, h = 80 })
    p.frame:Hide()
    q.frame:Hide()
    ns.Panel.RaiseOnClick(p)
    ns.Panel.RaiseOnClick(q)
    _G.CreateFrame = create
    local function listening()
        for _, f in ipairs(made) do
            if f:IsEventRegistered("GLOBAL_MOUSE_DOWN") then return true end
        end
        return false
    end
    T.falsy(listening(), "both closed: no listener")
    p.frame:Show()
    T.truthy(listening(), "one open: listening")
    p.front = true
    stub.FireEvent("GLOBAL_MOUSE_DOWN")
    T.falsy(p.front, "a click outside marks it covered, as before")
    q.frame:Show()
    p.frame:Hide()
    T.truthy(listening(), "the other still open")
    q.frame:Hide()
    T.falsy(listening(), "both closed again")
end)

T.test("panel: layers under the content, corners over it, content below the separation", function()
    local _, ns = load()
    local p = ns.Panel.New({ title = "Damage Done", w = 286, h = 135, primary = "right", secondary2 = "left" })
    T.eq(p.w, 286)
    T.eq(ns.Panel.Top(p), 34, "a 24 px header (11 px title, 3.5 above and below, the 3 px corner each side) + 2 + 2 + 6")
    T.eq(p.title:GetText(), "Damage Done")
    T.truthy(p.back.layer:GetFrameLevel() < p.content:GetFrameLevel(), "layers under the rows")
    T.truthy(p.art.layer:GetFrameLevel() > p.content:GetFrameLevel(), "corners over them")
    local n = 0
    for _ in pairs(p.back.jk) do n = n + 1 end
    T.eq(n, 5, "unlit surface base, header, ledge, gap tints, hairline")
    n = 0
    for _ in pairs(p.art.jk) do n = n + 1 end
    T.eq(n, 4, "two corners of two runs each")
    T.eq(ns.Panel.RowsThatFit(p), 4, "(135 - 34 - 6 + 2) / 20: the responsive header is 6 px taller")
end)

T.test("panel: a row sets its bar from amount and top without reading them, edge on the fill", function()
    local _, ns = load()
    local p = ns.Panel.New({ title = "Damage Done", w = 286, h = 135 })
    ns.Panel.SetRow(p, 1, 820, 1000, "1. Pinno", "820", { 0.78, 0.61, 0.43 })
    local r = p.rows[1]
    T.eq(r.bar:GetValue(), 820)
    T.eq(select(2, r.bar:GetMinMaxValues()), 1000)
    T.eq(r.name:GetText(), "1. Pinno")
    local fill = r.bar:GetStatusBarTexture()
    local _, rel = r.bar.edge.on:GetPoint(2)
    T.eq(rel, fill, "the bright half ends at the fill")
    local _, rel2 = r.bar.edge.off:GetPoint(1)
    T.eq(rel2, fill, "the dim half starts there")
    ns.Panel.SetRow(p, 2, 1, 2, "2. Kael", "1", { 0.41, 0.8, 0.94 })
    ns.Panel.HideRowsFrom(p, 1)
    T.falsy(r.bar:IsShown() == false, "row 1 kept")
    T.falsy(p.rows[2].bar:IsShown(), "row 2 hidden")
end)

T.test("panel: RowAt places a row at its own spot and keeps it through a relayout", function()
    local _, ns = load()
    local p = ns.Panel.New({ title = "Breakdown", w = 240, h = 200, rowHeight = 18, rowGap = 2 })
    local r = ns.Panel.RowAt(p, 2, 50)
    local function top(bar)
        local _, _, _, _, y = bar:GetPoint(1)
        return y
    end
    T.eq(top(r.bar), -ns.Geometry.Px(p.content, 50), "50 px down, not slot 2's 20")
    ns.Panel.Configure(p, { rowHeight = 20 })
    T.eq(top(r.bar), -ns.Geometry.Px(p.content, 50), "kept after a relayout")
    ns.Panel.RowAt(p, 2, nil)
    T.eq(top(r.bar), -ns.Geometry.Px(p.content, 22), "nil puts it back in its slot")
end)

T.test("panel: a row list anywhere in a window; cells at the header's spans, name before them", function()
    local _, ns = load()
    local p = ns.Panel.New({ title = "Details", w = 400, h = 300 })
    local l = ns.Panel.List(p.content, { rowHeight = 20, rowGap = 2 })
    ns.Panel.PlaceList(l, 10, 30, 200, 100)
    T.eq(ns.Panel.ListFits(l), 4, "(100 + 2) / 22")
    local cols = { { w = 50 }, { w = 30 } }
    local spans, nameEnd = ns.Panel.CellSpans(l, cols)
    T.eq(spans[2].x, 200 - 4 - 30, "the last column at the right inset")
    T.eq(spans[1].x, spans[2].x - 8 - 50, "8 px between columns")
    T.eq(nameEnd, spans[1].x - 8)
    local r = ns.Panel.RowCells(l, 1, cols)
    ns.Panel.SetRow(l, 1, 5, 10, "Smite", "x", { 1, 1, 1 })
    T.falsy(r.value:IsShown(), "cells replace the value")
    T.truthy(r.cells[1]:IsShown() and r.cells[2]:IsShown())
    local _, _, _, x = r.cells[2]:GetPoint(1)
    T.eq(x, ns.Geometry.Px(l.content, spans[2].x), "at its span")
    ns.Panel.RowCells(l, 1, nil)
    T.truthy(r.value:IsShown(), "plain again")
    T.falsy(r.cells[1]:IsShown())
end)

-- == Tabs ==

T.test("tabs: selection is immediate; the accent moves 500 ms through the union, or jumps with motion off", function()
    local _, ns = load()
    local p = ns.Panel.New({ title = "Chat", w = 300, h = 166 })
    local chosen
    local motion = true
    local s = ns.Panel.Tabs(p.content, { labels = { "General", "Guild", "Trade" }, w = 288,
        spans = { { 2, 60 }, { 60, 106 }, { 106, 152 } }, onSelect = function(i) chosen = i end,
        motionOn = function() return motion end })
    T.eq(s.line[1], 2)
    ns.Panel.Select(s, 3)
    T.eq(s.active, 3, "selected now")
    T.eq(chosen, 3, "content told now")
    local tick = s.driver:GetScript("OnUpdate")
    T.truthy(tick, "the accent animates")
    tick(s.driver, 0.25)
    T.truthy(s.line[1] < 10 and s.line[2] > 140, "near the union at mid-time")
    tick(s.driver, 0.3)
    T.eq(s.line[1], 106)
    T.eq(s.line[2], 152)
    T.isnil(s.driver:GetScript("OnUpdate"), "no work at rest")
    motion = false
    ns.Panel.Select(s, 1)
    T.eq(s.line[1], 2, "motion off: jumps")
    T.isnil(s.driver:GetScript("OnUpdate"))
end)

T.test("tabs: a retarget mid-move continues from the drawn span", function()
    local _, ns = load()
    local p = ns.Panel.New({ title = "Chat", w = 300, h = 166 })
    local s = ns.Panel.Tabs(p.content, { labels = { "A", "B", "C" }, w = 288,
        spans = { { 2, 60 }, { 60, 106 }, { 106, 152 } }, motionOn = function() return true end })
    ns.Panel.Select(s, 3)
    s.driver:GetScript("OnUpdate")(s.driver, 0.1)
    local mid = { s.line[1], s.line[2] }
    ns.Panel.Select(s, 2)
    T.eq(s.line[1], mid[1], "starts where it was drawn")
    T.eq(s.line[2], mid[2])
    s.driver:GetScript("OnUpdate")(s.driver, 0.6)
    T.eq(s.line[1], 60)
    T.eq(s.line[2], 106)
end)

T.test("panel: material separation is 40% by default, 18% is the base colors", function()
    local _, ns = load()
    local L = ns.Style
    T.isnil(L.Separation(L.SEPARATION_BASE), "18% draws Style.PANEL as is")
    local c = L.Separation()
    local step = (L.PANEL.header[1] - L.PANEL.body[1]) * 0.4 / 0.18
    T.near(c.header[1], L.PANEL.body[1] + step, 1e-9, "header 40% over the body")
end)

-- == Heading case ==

T.test("panel: titles follow the heading case; a secret title is shown as given", function()
    local _, ns = load()
    local p = ns.Panel.New({ parent = UIParent, title = "Damage Done", w = 200, h = 100 })
    ns.Panel.Configure(p, { titleCase = "upper" })
    T.eq(p.title:GetText(), "DAMAGE DONE", "upper re-applies to the title already set")
    ns.Panel.Configure(p, { titleCase = "natural" })
    T.eq(p.title:GetText(), "Damage Done", "natural gives the text back as written")
    ns.Panel.Configure(p, { titleCase = "upper" })
    local secret = stub.Secret("Torol Sadeas")
    ns.Panel.SetTitle(p, secret)
    T.eq(p.title:GetText(), secret, "a secret is not read")
end)

T.test("panel: a panel with no tone draws the unlit 009-P base; no panel is lit; false keeps the flat 009 body", function()
    local _, ns = load()
    local p = ns.Panel.New({ w = 286, h = 135 })
    local base = p.back.jk["panel:L1"]
    T.truthy(base and base:GetTexture() == ns.Media.SURFACE.base.left, "the unlit neutral base")
    ns.Panel.Configure(p, { illumination = 1 })
    local n = 0
    for _ in pairs(p.back.jk) do n = n + 1 end
    T.eq(n, 5, "a stray illumination draws nothing more: base, header, ledge, gap, hairline")
    T.isnil(ns.Media.SURFACE.primary, "no light texture is named")
    T.isnil(ns.Construct.SURFACE, "no light peaks")
    local flat = ns.Panel.New({ w = 286, h = 135, surface = false })
    local n = 0
    for _ in pairs(flat.back.jk) do n = n + 1 end
    T.eq(n, 5, "flat 009 panel")
end)

-- == Gameplay window construction (panel contract 4, ledger 1.9v item 2) ==

local function find(list, pred)
    for _, it in ipairs(list) do if pred(it) then return it end end
end

local function bytes(r, g, b) return math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5) end

T.test("panel: gameplay tints are header 0.025 and ledge 0.1175 times support", function()
    local _, ns = load()
    local C, L = ns.Construct, ns.Style
    local hd = C.HeaderHeight(nil, {})
    for _, c in ipairs({ { 0.8, 0.020, 0.094 }, { 1, 0.025, 0.1175 }, { 0.5, 0.0125, 0.05875 } }) do
        local back = C.Panel(0, 0, 200, 120, { tints = L.WindowTints(), support = c[1] })
        local head = find(back, function(it) return it.y == 0 and it.h == hd and it.tint.a == "tintWhite" end)
        local ledge = find(back, function(it) return it.y == hd and it.h == C.PANEL.ledge and it.tint.a == "tintWhite" end)
        T.near(head.alpha, c[2], 1e-12, "header at support " .. c[1])
        T.near(ledge.alpha, c[3], 1e-12, "ledge at support " .. c[1])
    end
end)

T.test("panel: a gameplay window always draws the flat Pure Tonal body at the background multiplier, no gap tint", function()
    local _, ns = load()
    local p = ns.Panel.New({ w = 286, h = 135 })
    ns.Panel.Configure(p, { tone = "pure", background = 0.8, support = 0.8 })
    T.truthy(p.pure, "Pure Tonal")
    local body = p.back.jk["panel:L1"]
    T.eq(select(1, bytes(body:GetVertexColor())), 0x16, "body #161616")
    local r, g, b = bytes(body:GetVertexColor())
    T.truthy(r == 0x16 and g == 0x16 and b == 0x16)
    T.near(body:GetAlpha(), 0.8, 1e-12, "at the background multiplier")
    for key in pairs(p.back.jk) do T.falsy(key:find("surface"), "no 009-P surface or light: " .. key) end
    ns.Panel.Configure(p, { background = 0.4 })
    T.near(body:GetAlpha(), 0.4, 1e-12)
    local head = p.back.jk["panel:L2"]
    T.near(head:GetAlpha(), 0.02, 1e-12, "header tint 2.0% at support 80%")
    T.near(p.back.jk["panel:L3"]:GetAlpha(), 0.094, 1e-12, "ledge tint 9.4% at support 80%")
    local hair = p.back.jk["panel:L4"]
    local hr, hg, hb = bytes(hair:GetVertexColor())
    local ar, ag, ab = bytes(ns.Style.PANEL.accent[1], ns.Style.PANEL.accent[2], ns.Style.PANEL.accent[3])
    T.truthy(hr == ar and hg == ag and hb == ab, "the fourth layer is the hairline: no gap tint between")
    local n = 0
    for _ in pairs(p.back.jk) do n = n + 1 end
    T.eq(n, 4, "body, header, ledge, hairline")
    -- A saved illumination from an earlier build changes nothing.
    ns.Panel.Configure(p, { illumination = 0.41 })
    T.truthy(p.pure)
    for key in pairs(p.back.jk) do T.falsy(key:find("surface"), "still no surface: " .. key) end
    local back = ns.Construct.Panel(0, 0, 200, 120, { tints = ns.Style.WindowTints(), support = 1 })
    T.falsy(find(back, function(it) return it.tint.a == "tintBlack" end), "no black tint anywhere")
    T.eq(#back, 4)
end)

T.test("panel: the preserved construction keeps its corners, reaches, ledge and hairline", function()
    local _, ns = load()
    local C, L = ns.Construct, ns.Style
    local S = C.PANEL
    -- 2/2 interior corners are the curated default for every architectural window (ledger 1.9ae).
    T.eq(S.weight, 2); T.eq(S.weight2, 2); T.eq(S.corners, "interior")
    T.eq(C.CHAT.primary, 2); T.eq(C.CHAT.secondary, 2)
    T.eq(S.ledge, 2); T.eq(S.hairlinePx, 2); T.eq(S.hairline, 0.8)
    T.eq(S.reach, 0.4); T.eq(S.primaryV, 15); T.eq(S.secondaryV, 10); T.eq(S.secondaryAlpha, 0.8)
    T.eq(ns.Meter.DEFAULTS.reach, 0.4); T.eq(ns.Meter.DEFAULTS.secondaryReach, 0.192)
    T.eq(ns.Threat.DEFAULTS.reach, 0.4); T.eq(ns.Threat.DEFAULTS.secondaryReach, 0.192)
    local back, strokes = C.Panel(0, 0, 200, 120, { tints = L.WindowTints(), reach = 0.4, secondaryReach = 0.192,
        architecture = 0.5 })
    local hair = find(back, function(it) return it.tint.a == "accent" end)
    T.eq(hair.h, 2, "2 px hairline")
    T.near(hair.alpha, 0.8 * 0.5, 1e-12, "80% intrinsic times architecture")
    -- Interior 2/2: a run's foot plus the corner square under the leg make the reach.
    T.truthy(find(strokes, function(it) return it.h == 2 and it.w == 80 - 2 end), "primary run 2 px, 40% of 200")
    T.truthy(find(strokes, function(it) return it.w == 2 and it.h == 19 end), "primary leg 2 px, 19 visible")
    T.near(find(strokes, function(it) return it.h == 19 end).alpha, 0.5, 1e-12, "primary at full times architecture")
    T.truthy(find(strokes, function(it) return it.w == 2 and it.h == 13 end), "secondary leg 2 px, 13 visible")
    local run2 = find(strokes, function(it) return it.h == 2 and it.w == 38 - 2 end)
    T.truthy(run2, "secondary run 2 px, 19.2% of 200")
    T.near(run2.alpha, 0.8 * 0.5, 1e-12, "secondary at 80% times architecture")
end)

-- == Row styles (meter contract 4.3) ==

-- A row's bar, hit area and text in physical px from the content's top. y is the row's top.
local function rowGeometry(ns, p, i)
    local r = p.rows[i]
    local unit = ns.Geometry.Px(p.content, 1)
    local function px(v) return math.floor(v / unit + 0.5) end
    local _, _, _, _, y1 = r.bar:GetPoint(1)
    local _, _, _, _, y2 = r.bar:GetPoint(2)
    local hit = r.bar.__hitRect or { 0, 0, 0, 0 }
    local _, _, rel, _, ty = r.name:GetPoint(1)
    local top, bottom = px(-y1), px(-y2)
    local row = top - (r.lift or 0)
    return { row = row, top = top - row, height = bottom - top, hitTop = top + px(hit[3]) - row,
        hitBottom = bottom - px(hit[4]) - row, textAnchor = rel, textY = px(ty) }
end

-- A panel drawing the given row style at local scale s, as Meter.SizesFor hands it over.
local function styled(ns, style, s, h)
    local sizes = ns.Panel.ROW_STYLES[style]
    local o = { title = "Damage Done", w = 286, h = h or 400, rowHeight = ns.Layout.Px(sizes.rowHeight, s),
        rowGap = ns.Layout.Px(sizes.rowGap, s), textSize = ns.Layout.Px(11, s) }
    for k, v in pairs(ns.Panel.RowStyle(style, s)) do o[k] = v end
    local p = ns.Panel.New(o)
    for i = 1, 3 do ns.Panel.SetRow(p, i, 900 - i, 1000, "P" .. i, "1", { 0.41, 0.8, 0.94 }) end
    return p
end

T.test("rows: Thin Track at 0.64 is a 22 px row with a 4 px track 15 down, text centered above it, the full row to hover", function()
    local _, ns = load()
    local p = styled(ns, "thin", 1)
    local g1, g2 = rowGeometry(ns, p, 1), rowGeometry(ns, p, 2)
    T.eq(g2.row - g1.row, 24, "pitch 24")
    T.eq(g1.top, 15, "track 15 below the row's top")
    T.eq(g1.height, 4, "track 4 px")
    T.eq(g1.hitTop, 0, "hit area from the row's top")
    T.eq(g1.hitBottom, 22, "to its bottom")
    T.eq(g1.textAnchor, "TOPLEFT", "text placed from the track's top")

    -- The text region is 0..15; its middle 7.5 snaps half up to 8. An 11 px name's baseline
    -- sits about 4 below its center (Full Row: centered on 18, baseline 13), so about 12.
    T.eq(g1.top - g1.textY, 8, "text center 8 below the row's top")
    T.eq(p.o.textCenter, 8)
    T.eq(p.rows[1].lift, 15)
end)

T.test("rows: Thin Track at 0.5333 snaps both track ends from the actual scale: pitch 20", function()
    local _, ns = load()

    -- 0.5333 over the 0.64 interface. The ends are 19 x s and 15 x s from the row's top.
    local s = 0.5333 / 0.64
    local o = ns.Panel.RowStyle("thin", s)
    T.eq(o.trackTop, 12, "15 x 0.83328 = 12.499")
    T.eq(o.trackHeight, 4, "19 x 0.83328 = 15.83 snaps to 16")
    T.eq(o.textCenter, 6)

    -- The top end lies near a half pixel: at exactly 5/6 it snaps the other way.
    local exact = ns.Panel.RowStyle("thin", 5 / 6)
    T.eq(exact.trackTop .. "+" .. exact.trackHeight, "13+3", "5/6: 12.5 and 15.83 snap to 13 and 16")
    local p = styled(ns, "thin", s)
    local g1, g2 = rowGeometry(ns, p, 1), rowGeometry(ns, p, 2)
    T.eq(g2.row - g1.row, 20, "18 + 2")
    T.eq(g1.top, 12)
    T.eq(g1.height, 4)
    T.eq(g1.hitTop, 0)
    T.eq(g1.hitBottom, 18, "the full 18 px row")
    T.eq(g1.top - g1.textY, 6, "text centered in 0..12")
end)

T.test("rows: a sweep of row and track heights keeps the track inside the row, its bottom inset, text above it", function()
    local _, ns = load()
    for _, s in ipairs({ 1, 0.5333 / 0.64 }) do
        for R = 1, 60 do
            for H = 1, 20 do
                local tag = ("s %.4f row %d track %d"):format(s, R, H)
                local o = ns.Panel.RowStyle("thin", s, { rowHeight = R, trackHeight = H })
                local rowH = math.max(1, math.floor(R * s + 0.5))
                local bottom = o.trackTop + o.trackHeight
                if o.trackTop < 0 or o.trackHeight < 1 or bottom > rowH or o.textCenter < 0 or o.textCenter > o.trackTop then
                    T.truthy(false, tag .. ": " .. o.trackTop .. "+" .. o.trackHeight .. " in " .. rowH)
                end
                if R >= 8 and R - 3 - H >= 0 then
                    local want = math.floor((R - 3) * s + 0.5 + 1e-6)
                    if bottom ~= want then T.eq(bottom, want, tag .. ": bottom 3 px up, snapped") end
                    -- Both ends of a thin track can snap to one pixel: the 1 px clamp lifts the top.
                    local top = math.min(want - 1, math.floor((R - 3 - H) * s + 0.5 + 1e-6))
                    if o.trackTop ~= top then T.eq(o.trackTop, top, tag .. ": top from the track height") end
                end
            end
        end
    end
end)

T.test("rows: extreme sizes draw without error or inverted anchors", function()
    local _, ns = load()
    for _, c in ipairs({ { 1, 20 }, { 1, 1 }, { 2, 1 }, { 3, 4 }, { 4, 40 }, { 60, 1 }, { 200, 200 }, { 8, 8 } }) do
        local R, H = c[1], c[2]
        local o = { title = "x", w = 286, h = 400, rowHeight = R, rowGap = 0, textSize = 64, valueSize = 2 }
        for k, v in pairs(ns.Panel.RowStyle("thin", 1, { rowHeight = R, trackHeight = H })) do o[k] = v end
        local p = ns.Panel.New(o)
        ns.Panel.SetRow(p, 1, 5, 10, "P", "1", { 1, 1, 1 })
        ns.Panel.SetRow(p, 2, 5, 10, "Q", "1", { 1, 1, 1 })
        local g = rowGeometry(ns, p, 1)
        local tag = ("row %d track %d"):format(R, H)
        T.truthy(g.top >= 0 and g.height >= 1 and g.top + g.height <= R, tag .. ": track inside the row")
        T.eq(g.hitTop, 0, tag)
        T.eq(g.hitBottom, R, tag .. ": the hit area is the row")
        T.truthy(g.top - g.textY >= 0, tag .. ": text region not negative")
        T.eq(rowGeometry(ns, p, 2).row - g.row, R, tag .. ": zero spacing, rows still step by their height")
    end

    -- Options that no longer fit the row (a row height set apart from the track) are clamped.
    local p = styled(ns, "thin", 1)
    ns.Panel.Configure(p, { rowHeight = 6 })
    local g = rowGeometry(ns, p, 1)
    T.truthy(g.top + g.height <= 6 and g.height >= 1, "track kept inside a 6 px row")
end)

T.test("rows: Full Row draws exactly as a row with no style; 20 px pitch at 0.64", function()
    local _, ns = load()
    local p = styled(ns, "full", 1)
    local today = ns.Panel.New({ title = "Damage Done", w = 286, h = 400, rowHeight = 18, rowGap = 2, textSize = 11 })
    for i = 1, 3 do ns.Panel.SetRow(today, i, 900 - i, 1000, "P" .. i, "1", { 0.41, 0.8, 0.94 }) end
    local g1, g2 = rowGeometry(ns, p, 1), rowGeometry(ns, p, 2)
    T.eq(g2.row - g1.row, 20, "pitch 20")
    T.eq(g1.top, 0, "the bar is the row")
    T.eq(g1.height, 18)
    T.eq(g1.hitTop, 0)
    T.eq(g1.hitBottom, 18)
    for i = 1, 3 do
        local a, b = p.rows[i], today.rows[i]
        for n = 1, 2 do
            local pa, ra, qa, xa, ya = a.bar:GetPoint(n)
            local pb, rb, qb, xb, yb = b.bar:GetPoint(n)
            T.eq(pa .. qa .. xa .. ":" .. ya, pb .. qb .. xb .. ":" .. yb, "row " .. i .. " bar point " .. n)
        end
        for _, k in ipairs({ "name", "value" }) do
            local pa, _, qa, xa, ya = a[k]:GetPoint(1)
            local pb, _, qb, xb, yb = b[k]:GetPoint(1)
            T.eq(pa .. qa .. xa .. ":" .. ya, pb .. qb .. xb .. ":" .. yb, "row " .. i .. " " .. k)
        end
    end
    T.eq(ns.Panel.RowsThatFit(p), ns.Panel.RowsThatFit(today))
end)

T.test("rows: a window fits whole rows at its style's pitch", function()
    local _, ns = load()
    local probe = styled(ns, "thin", 1)
    local h = ns.Panel.Top(probe) + 118 + ns.Construct.PANEL.pad
    T.eq(ns.Panel.RowsThatFit(styled(ns, "thin", 1, h)), 5, "(118 + 2) / 24")
    T.eq(ns.Panel.RowsThatFit(styled(ns, "full", 1, h)), 6, "(118 + 2) / 20")
    T.eq(ns.Panel.RowsThatFit(styled(ns, "thin", 1, h + 24)), 6, "(142 + 2) / 24")
end)

T.test("rows: the Continuous Edge is 1 px on the bar's top row, 100% and 22% of emphasis, in both styles", function()
    local _, ns = load()
    for _, style in ipairs({ "thin", "full" }) do
        local p = styled(ns, style, 1)
        ns.Panel.Configure(p, { background = 0.4, architecture = 0.5, edge = 0.6 })
        ns.Panel.SetRow(p, 1, 430, 1000, "P1", "1", { 0.41, 0.8, 0.94 })
        local bar = p.rows[1].bar
        local e = bar.edge
        local unit = ns.Geometry.Px(p.content, 1)
        for _, t in ipairs({ e.on, e.off }) do
            local point, rel, relPoint, _, y = t:GetPoint(1)
            T.eq(point, "TOPLEFT", style)
            T.truthy(rel == bar or rel == bar:GetStatusBarTexture(), style .. ": on the bar")
            T.eq(relPoint == "TOPLEFT" or relPoint == "TOPRIGHT", true, style)
            T.eq(y, 0, style .. ": the bar's top row")
            T.eq(math.floor(t:GetHeight() / unit + 0.5), 1, style .. ": 1 px")
        end
        local _, rel = e.on:GetPoint(2)
        T.eq(rel, bar:GetStatusBarTexture(), style .. ": the filled segment ends at the native fill")
        local _, _, _, a1 = e.on:GetVertexColor()
        local _, _, _, a2 = e.off:GetVertexColor()
        T.near(a1, 0.6, 1e-9, style .. ": 100% of emphasis, whatever the background and accents")
        T.near(a2, 0.22 * 0.6, 1e-9, style .. ": 22% of emphasis")
    end
end)

-- == Porcelain (meter contract 4.3) ==

local function addonDir() return stub.PLUGIN_DIR end

-- A 24-bit TGA's texels as rows top-down of gray bytes (the baker writes bottom-up, gray).
local function readTga(path)
    local f = assert(io.open(path, "rb"))
    local data = f:read("*a")
    f:close()
    local w = data:byte(13) + 256 * data:byte(14)
    local h = data:byte(15) + 256 * data:byte(16)
    T.eq(data:byte(17), 24, path .. " is 24-bit")
    local rows = {}
    for y = 0, h - 1 do
        local row, base = {}, 18 + (h - 1 - y) * w * 3
        for x = 0, w - 1 do
            local i = base + x * 3
            local b, g, r = data:byte(i + 1), data:byte(i + 2), data:byte(i + 3)
            T.truthy(r == g and g == b, "gray")
            row[x] = r
        end
        rows[y] = row
    end
    return rows, w, h
end

local function texel(Style, tone) return math.floor(255 * tone + 0.5) end

T.test("porcelain: the baked fields hold 255 x the documented tone at every texel", function()
    local _, ns = load()
    local Style = ns.Style
    for kind, key in pairs({ fill = "Bars", back = "Backs" }) do
        local file = ns.Media[key].Porcelain:sub(#ns.Media.ROOT + 1):gsub("\\", "/")
        local rows, w, h = readTga(addonDir() .. file)
        T.eq(w .. "x" .. h, "512x64", kind)
        local bad = 0
        for y = 0, h - 1 do
            for x = 0, w - 1 do
                if rows[y][x] ~= texel(Style, Style.PorcelainTone(x / 511, y / 63, kind)) then bad = bad + 1 end
            end
        end
        T.eq(bad, 0, kind .. ": every texel")
    end
end)

T.test("porcelain: tinting the baked tone reproduces the channel formula within one step", function()
    local _, ns = load()
    local Style = ns.Style
    local cases = { fill = { key = "Bars", k = Style.PORCELAIN.fill, i = 55 }, back = { key = "Backs", k = Style.PORCELAIN.back, i = 15 } }
    for kind, c in pairs(cases) do
        local rows = readTga(addonDir() .. ns.Media[c.key].Porcelain:sub(#ns.Media.ROOT + 1):gsub("\\", "/"))
        local worst, exact, n = 0, 0, 0
        for y = 0, 63 do
            for x = 0, 511, 7 do
                local tone = Style.PorcelainTone(x / 511, y / 63, kind)
                for src = 0, 255 do
                    -- The GPU draws texel / 255 x vertex color (src / 255 x k), back to a byte.
                    local drawn = math.floor(rows[y][x] / 255 * (src / 255 * c.k) * 255 + 0.5)
                    local d = math.abs(drawn - Style.PorcelainChannel(src, tone, c.i))
                    if d > worst then worst = d end
                    if d == 0 then exact = exact + 1 end
                    n = n + 1
                end
            end
        end
        T.truthy(worst <= 1, kind .. ": at most one channel step, got " .. worst)
        T.truthy(exact / n > 0.9, kind .. ": most channels exact")
    end

    -- The contract's Mage fixture rows at v = 0 and v = 1, u at the field's middle column.
    local mage = Style.Bytes("69CCF0")
    local rows = readTga(addonDir() .. ns.Media.Bars.Porcelain:sub(#ns.Media.ROOT + 1):gsub("\\", "/"))
    for _, y in ipairs({ 0, 63 }) do
        for j = 1, 3 do
            local drawn = math.floor(rows[y][255] / 255 * mage[j] * Style.PORCELAIN.fill + 0.5)
            local want = Style.PorcelainChannel(mage[j], Style.PorcelainTone(255 / 511, y / 63, "fill"), 55)
            T.truthy(math.abs(drawn - want) <= 1, ("Mage row %d channel %d"):format(y, j))
        end
    end
end)

local function porcelainPanel(ns, style, material)
    local p = styled(ns, style, 1)
    ns.Panel.Configure(p, { material = material, support = 0.8 })
    return p
end

T.test("porcelain: a row draws the fill field at 55% of the bar color and the track field at #4A4A4A x 15%, both styles", function()
    local _, ns = load()
    local M, L = ns.Media, ns.Style
    for _, style in ipairs({ "thin", "full" }) do
        local p = porcelainPanel(ns, style, "Porcelain")
        local c = { 0.41, 0.8, 0.94 }
        ns.Panel.SetRow(p, 1, 430, 1000, "P1", "1", c)
        local bar = p.rows[1].bar
        local fill = bar:GetStatusBarTexture()
        T.eq(fill:GetTexture(), M.Bars.Porcelain, style .. ": fill field")
        T.eq(bar.back:GetTexture(), M.Backs.Porcelain, style .. ": track field")
        local r, g, b = fill:GetVertexColor()
        T.near(r, 0.41 * 0.55, 1e-9, style)
        T.near(g, 0.8 * 0.55, 1e-9, style)
        T.near(b, 0.94 * 0.55, 1e-9, style)
        local tr, _, _, ta = bar.back:GetVertexColor()
        T.near(tr, 0x4A / 255 * 0.15, 1e-9, style .. ": track source x intensity")
        T.near(ta, 1, 1e-9, style .. ": Support 80% draws the Porcelain track opaque (ledger 1.9y)")
        local _, rel = bar.back:GetPoint(1)
        T.truthy(bar.back:GetNumPoints() == 0 or rel == bar, style .. ": the track field covers the whole bar")

        -- The Continuous Edge draws above both fields, at its own alphas.
        T.eq(bar.edge.on:GetDrawLayer(), "OVERLAY", style)
        T.eq(bar.back:GetDrawLayer(), "BACKGROUND", style)
        local _, _, _, a1 = bar.edge.on:GetVertexColor()
        local _, _, _, a2 = bar.edge.off:GetVertexColor()
        T.near(a1, 1, 1e-9, style)
        T.near(a2, 0.22, 1e-9, style)
    end
end)

T.test("porcelain: gradient mode keeps the gradient as built; Soft Relief is unchanged", function()
    local _, ns = load()
    local M, L = ns.Media, ns.Style
    local stops = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
    local p = porcelainPanel(ns, "thin", "Porcelain")
    ns.Panel.SetRow(p, 1, 430, 1000, "P1", "1", stops[1], stops)
    local bar = p.rows[1].bar
    T.eq(bar:GetStatusBarTexture():GetTexture(), M.Bars.SoftRelief, "the gradient on Soft Relief, as built")
    T.eq(bar.back:GetTexture(), M.WHITE, "flat track")
    T.eq(p.rows[1].material, "SoftRelief")
    local piece = bar.stops.pieces[1]
    T.eq(piece:GetTexture(), M.Bars.SoftRelief, "the stop pieces on the same texture")
    local tr = bar.back:GetVertexColor()
    T.near(tr, L.PANEL.track[1], 1e-9, "the 009 track")
    ns.Panel.SetRow(p, 1, 430, 1000, "P1", "1", { 0.41, 0.8, 0.94 })
    T.eq(bar:GetStatusBarTexture():GetTexture(), M.Bars.Porcelain, "a single color is Porcelain again")

    local s = porcelainPanel(ns, "full", "SoftRelief")
    ns.Panel.SetRow(s, 1, 430, 1000, "P1", "1", { 0.41, 0.8, 0.94 })
    local sb = s.rows[1].bar
    T.eq(sb:GetStatusBarTexture():GetTexture(), M.Bars.SoftRelief)
    T.eq(sb.back:GetTexture(), M.WHITE)
    local want = L.RowFill({ 0.41, 0.8, 0.94 })
    local r = sb:GetStatusBarTexture():GetVertexColor()
    T.near(r, want[1], 1e-9, "Soft Relief keeps the 72% row fill")
    local tr2 = sb.back:GetVertexColor()
    T.near(tr2, L.PANEL.track[1], 1e-9)
end)

-- Reverse fill is allowed only on the player's flat and striped signal bars (owner, 2026-12-10)
-- and on the player's cast bar and swing lanes, whose Porcelain timing finish is gradient pieces
-- on the fill (ledger 1.9br): the file and its exact call count. test_player.lua,
-- test_player_timing.lua and test_player_swing.lua check at run time that no reverse-filled bar
-- wears a field texture. PlayerTiming.lua's one call lays out every timing bar (PT.LayBar), the
-- swing lanes included. Render.lua's three are a mirrored material's bar and its two helpers
-- (Render.Material opts.mirror): a white fill painted by SetGradient, with no field texture.
-- Plates.lua's one is the plate ghost's hidden helper (a white SignalBar at alpha 0), which
-- follows Daylight UI's reverse fill setting. Druid.lua's and Daylight.lua's two each are Daylight UI's druid rows and
-- their preview's: PenUltimate UI's face lies over their hidden fills and has no field texture.
-- Render.lua's seventh is a prediction segment's clear gate, which carries no texture of its own.
local REVERSE_FILL = { ["Buffs/AuraPaper.lua"] = 1, ["UnitFrames/Player.lua"] = 5, ["UnitFrames/PlayerTiming.lua"] = 1, ["Look/Render.lua"] = 7, ["Nameplates/Plates.lua"] = 1, ["UnitFrames/Druid.lua"] = 2, ["Daylight.lua"] = 2 }

-- The paper look's ink drains down its icon: a flat color, with no field to crop.
local TURNS = { ["Buffs/AuraPaper.lua"] = "SetOrientation" }

T.test("porcelain: field-textured bars use Standard fill only, so the field stays registered to the bar", function()
    -- P1/V1: Reverse and Center fill crop from the texture's left edge. No production bar sets a
    -- fill style or orientation; reverse fill appears only where REVERSE_FILL counts it.
    local dir = addonDir()
    local _, list = stub.ReadToc(stub.PLUGIN_TOC)
    for _, f in ipairs(list) do
        local fh = io.open(dir .. f:gsub("\\", "/"), "rb")
        if fh then
            local src = fh:read("*a"):gsub("%-%-[^\n]*", "")
            fh:close()
            for _, call in ipairs({ "SetFillStyle", "SetOrientation", "SetRotatesTexture" }) do
                T.falsy(TURNS[f] ~= call and src:find(call .. "%s*%("), f .. " calls " .. call)
            end
            local n = select(2, src:gsub("SetReverseFill%s*%(", ""))
            T.eq(n, REVERSE_FILL[f] or 0, f .. " calls SetReverseFill")
        end
    end
end)

T.test("porcelain: the track takes Support as clamp(support / 0.8); fill, edge and text ignore it; Overall applies to all", function()
    local _, ns = load()
    local L = ns.Style
    for _, style in ipairs({ "thin", "full" }) do
        for _, c in ipairs({ { 0.8, 1, 1 }, { 0.4, 1, 0.5 }, { 1, 1, 1 }, { 0, 1, 0 }, { 1.3, 1, 1 }, { 0.4, 0.5, 0.25 },
                             { 0.8, 0.5, 0.5 }, { 0.8, 0, 0 } }) do
            local support, overall, want = c[1], c[2], c[3]
            local tag = ("%s support %.2f overall %.2f"):format(style, support, overall)
            local p = styled(ns, style, 1)
            ns.Panel.Configure(p, { material = "Porcelain", support = support * overall, overall = overall, edge = 1 })
            ns.Panel.SetRow(p, 1, 430, 1000, "P1", "1", { 0.41, 0.8, 0.94 })
            local bar = p.rows[1].bar
            local _, _, _, ta = bar.back:GetVertexColor()
            T.near(ta, want, 1e-9, tag .. ": track")
            local _, _, _, fa = bar:GetStatusBarTexture():GetVertexColor()
            T.near(fa, 1, 1e-9, tag .. ": fill opaque")
            local _, _, _, ea = bar.edge.on:GetVertexColor()
            T.near(ea, 1, 1e-9, tag .. ": edge at its emphasis")
            local _, _, _, na = p.rows[1].name:GetTextColor()
            T.truthy(na == nil or na == 1, tag .. ": text")
        end

        -- Soft Relief keeps support x overall on its track.
        local s = styled(ns, style, 1)
        ns.Panel.Configure(s, { material = "SoftRelief", support = 0.4 * 0.5, overall = 0.5 })
        ns.Panel.SetRow(s, 1, 430, 1000, "P1", "1", { 0.41, 0.8, 0.94 })
        local _, _, _, sa = s.rows[1].bar.back:GetVertexColor()
        T.near(sa, 0.2, 1e-9, style .. ": Soft Relief track as built")
    end
    T.near(L.TrackAlpha("Glass", 0.6, 1), 0.6, 1e-9, "other materials as built")
end)

T.test("panel: a raise sets the level of the parts that are off it alone", function()
    local _, ns = load()
    local p = ns.Panel.New({ name = "PenUltimateUITestRaiseC", title = "", w = 100, h = 80 })
    local a, b = CreateFrame("Frame", nil, p.frame), CreateFrame("Frame", nil, p.frame)
    a:SetFrameLevel(p.frame:GetFrameLevel() + 3)
    b:SetFrameLevel(p.frame:GetFrameLevel() + 5)
    ns.Panel.Raise(p)
    local over, set, n = b:GetFrameLevel() - p.frame:GetFrameLevel(), b.SetFrameLevel, 0
    for _, f in ipairs({ a, b }) do f.SetFrameLevel = function(self, l) n = n + 1; set(self, l) end end
    ns.Panel.Raise(p)
    T.eq(n, 0, "all stand right")
    set(b, 1)
    ns.Panel.Raise(p)
    T.eq(n, 1, "the one left behind")
    T.eq(b:GetFrameLevel() - p.frame:GetFrameLevel(), over, "back at its height")
end)
