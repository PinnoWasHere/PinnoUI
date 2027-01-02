local stub = require("stub")
local W = require("meter_world")
require("former_look").Use()
local load, ROWS = W.load, W.ROWS

-- The meter's outlined body with Full Chromatic rows (Study 038 A; docs/tasks/p1-meter.yaml,
-- docs/tasks/p1-meter-no-rail.yaml): the curated window with no rail, its rows and totals strip,
-- and the earlier looks kept selectable.

local function rows3()
    return {
        { rank = 1, name = "Pinno", class = "MAGE", amount = 1420, isMine = true },
        { rank = 2, name = "Kael", class = "ROGUE", amount = 580 },
        { rank = 3, name = "Mira", class = "PRIEST", amount = 0 },
    }
end

local function up(o)
    local ns, fx = load(o or { rows = rows3() })
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    return ns, fx, inst, inst.p
end

local function hex(c) return ("%.4f,%.4f,%.4f"):format(c[1], c[2], c[3]) end
local function rgb(fs) local r, g, b = fs:GetTextColor() return hex({ r, g, b }) end
local function y(fs) local _, _, _, _, v = fs:GetPoint(1) return v end
local function x(fs) local _, _, _, v = fs:GetPoint(1) return v end

-- == The window ==

-- Every frame under f, f included.
local function frames(f, out)
    out = out or {}
    out[#out + 1] = f
    for _, c in ipairs({ f:GetChildren() }) do frames(c, out) end
    return out
end

T.test("meter body: the curated window is the outlined body: class perimeter 1.25, body 80%, shadow, the window's whole size", function()
    local ns, _, inst, p = up()
    local st, s = inst.store, ns.Layout.Scale(p.frame)
    T.eq(st.windowStyle, "rail", "the outlined look keeps its stored name")
    T.isnil(rawget(st, "windowStyle"), "not stored until set")
    T.truthy(p.body and p.body:IsShown(), "the body draws")
    local _, rel, _, x, y = p.body:GetPoint(1)
    T.eq(rel, p.frame)
    T.truthy(x == 0 and y == 0, "the body's top is the window's top")
    local h = p.body.housing.last
    T.eq(h.w .. "x" .. h.h, p.w .. "x" .. p.h, "the body fills the window")
    T.eq(h.scale, s)
    T.eq(h.border.size, 1.25)
    T.eq(hex(h.border.color), hex(ns.Style.RailPigment("class", nil, select(2, UnitClass("player")))), "class pigment")
    T.eq(hex(h.well.color), hex(ns.Former.STORES.meter["body.color"]), "the #1a2022 well")
    T.eq(h.well.alpha, 0.8, "surface 80%")
    T.eq(h.shadow.alpha .. "/" .. h.shadow.sigma .. "/" .. h.shadow.y, "0.65/" .. ns.Meter.DEFAULTS["shadow.softness"] .. "/" .. ns.Style.WINDOW_RAIL.shadow.y, "the construction's shadow")
    T.eq(p.back.used and next(p.back.used), nil, "no 009 shell under it")
    T.eq(ns.Meter.DEFAULTS.w, 300, "curated width 300")
    ns.Meter.ResetPart("main", "size")
    T.eq(inst.store.w, 300, "a size reset gives the curated 300")
end)

T.test("meter body: Overall dims every body layer; a layer switched off draws nothing", function()
    local ns, _, inst, p = up()
    ns.Meter.Set("main", "overall", 0.5)
    local h = p.body.housing.last
    T.near(h.well.alpha, 0.4, 1e-9, "the well at Overall")
    T.near(h.border.alpha, 0.5, 1e-9, "the perimeter at Overall")
    T.near(h.shadow.alpha, 0.325, 1e-9, "the shadow at Overall")
    ns.Meter.Set("main", "border.on", false)
    T.eq(p.body.housing.last.border.alpha, 0, "off draws nothing")
    T.eq(rawget(inst.store, "border.on"), false, "explicit false is kept")
    ns.Meter.Set("main", "border.on", nil)
    ns.Meter.Set("main", "border.source", "graphite")
    T.eq(hex(p.body.housing.last.border.color), hex(ns.Style.WINDOW_RAIL.graphite), "Graphite by choice")
end)

-- == No rail ==

T.test("meter body: no rail, no gap, no tabs, no underline; the title's menu picks the mode", function()
    local ns, fx = load({ rows = rows3() })
    local built = {}
    for _, name in ipairs({ "RailWindow", "RailPaint", "Tabs" }) do
        local f = ns.Panel[name]
        ns.Panel[name] = function(...) built[#built + 1] = name; return f(...) end
    end
    ns.Meter.Apply()
    local p = ns.Meter.Panel("main")
    local s = ns.Layout.Scale(p.frame)
    T.eq(table.concat(built, ","), "", "no rail window and no tab strip built")
    T.isnil(p.railWin, "no rail carried")
    for _, f in ipairs(frames(p.frame)) do
        local text = f.text and stub.Text(f.text)
        T.truthy(text ~= "Damage" and text ~= "Healing", "no tab button")
    end
    T.eq(ns.Meter.BodyFrame(ns.Meter.Instance("main").store, s).rule, p.band.h, "the header starts at the top")
    T.eq(p.band.top, 0)
    p.modeButton:GetScript("OnClick")(p.modeButton)
    local list, seen = _G.PenUltimateUIDropdownList, {}
    for _, btn in ipairs(list.buttons) do
        if btn:IsShown() and btn.choice then seen[#seen + 1] = btn.choice[1] end
    end
    T.eq(table.concat(seen, ","), "damage,healing," .. ns.Meter.REPORT .. "," .. ns.Meter.RESET,
        "modes, then report and reset")
    for _, btn in ipairs(list.buttons) do
        if btn:IsShown() and btn.choice and btn.choice[1] == "healing" then btn:GetScript("OnClick")(btn) break end
    end
    T.eq(fx.modes.main, "healing", "the title's menu sets the mode through Daylight UI")
    T.eq(stub.Text(p.title), "HEALING DONE")
    -- Any mode Daylight UI offers shows, as any other.
    fx.modes.main = "threat"
    ns.Meter.Refresh()
    T.truthy(p.body:IsShown(), "the body stays")
    T.eq(table.concat(built, ","), "", "still nothing built")
    ns.Meter.Set("main", "clickThrough", "always")
    T.falsy(p.modeButton:IsMouseEnabled(), "click-through: the title takes no clicks")
end)

T.test("meter body: a store that saved the removed rail keys loads and ignores them", function()
    local ns = load({ rows = rows3() })
    ns.mod.db.instances = { meter_main = { schema = 10, inherited = true, w = 300, h = 181, tab = 30, gap = 9,
        ["rail.on"] = true, ["rail.color"] = { 1, 0, 0 }, ["rail.alpha"] = 0.5, ["underline.on"] = true,
        ["underline.source"] = "custom", ["underline.color"] = { 0, 1, 0 }, ["underline.alpha"] = 0.7,
        ["underline.size"] = 3, ["tabText.on"] = false, ["tabText.color"] = { 0, 0, 1 }, ["tabText.dim"] = { 1, 1, 0 },
        ["tabText.alpha"] = 0.2, ["tabText.size"] = 20 } }
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    local p, s = inst.p, ns.Layout.Scale(inst.p.frame)
    T.truthy(p.body:IsShown(), "the body draws")
    T.isnil(p.railWin)
    T.eq(ns.Meter.BodyFrame(inst.store, s).contentTop, ns.Meter.BodyFrame(ns.Meter.DEFAULTS, s).contentTop,
        "a stored rail height and gap move nothing")
    T.eq(rawget(inst.store, "tab"), 30, "the stored key is left as it was")
    T.eq(inst.store.h, 181, "the stored size stays")
end)

-- == Full Chromatic rows ==

T.test("meter rail: Full Chromatic rows: 16 + 3, font 12, the well at .9, the class pair at .85, text 4 px in", function()
    local ns, _, inst, p = up()
    local st, s = inst.store, ns.Layout.Scale(p.frame)
    T.eq(st.rowStyle, "chromatic")
    T.eq(p.o.rowHeight .. "/" .. p.o.rowGap, ns.Layout.Px(16, s) .. "/" .. ns.Layout.Px(3, s))
    T.eq(p.o.textSize .. "/" .. p.o.valueSize, ns.Layout.Px(12, s) .. "/" .. ns.Layout.Px(12, s), "font 12")
    T.eq(st.material, "Flat", "a flat fill")
    local bar = p.rows[1].bar
    local r, g, b, a = bar.back:GetVertexColor()
    T.eq(hex({ r, g, b }), hex(ns.Style.METER_CHROMATIC.well), "the row well #101416")
    T.near(a, 0.9, 1e-9, "at .9")
    local grad = bar:GetStatusBarTexture().__gradient
    local pair = ns.Style.MaterialPair("class", "MAGE")
    T.truthy(grad, "the fill runs a gradient")
    T.eq(hex({ grad[2].r, grad[2].g, grad[2].b }) .. ">" .. hex({ grad[3].r, grad[3].g, grad[3].b }),
        hex(pair[1]) .. ">" .. hex(pair[2]), "the class pair")
    T.near(grad[2].a, 0.85, 1e-9, "fill opacity .85")
    local er = bar.edge.on:GetVertexColor()
    T.near(er, pair[1][1], 1e-9, "the class edge on the row, the pair's start")
    -- Row x 6 and width - 12: the content inside the padding; name and value 4 px in.
    T.eq(p.o.pad, ns.Layout.Px(6, s))
    local _, _, _, cx = p.content:GetPoint(1)
    T.eq(cx, ns.Geometry.Px(p.frame, p.o.pad), "rows start 6 in")
    T.near(x(p.rows[1].name), ns.Geometry.Px(p.content, ns.Layout.Px(4, s) + ns.Layout.Px(16, s) + ns.Layout.Px(3, s)), 1e-9,
        "name past the class icon, 4 px in from the row, as tall as it, and 3 px")
    T.eq(x(p.rows[1].value), -ns.Geometry.Px(p.content, ns.Layout.Px(4, s)), "value 4 px in from the row's end")
    ns.Meter.Set("main", "fill.alpha", 0.5)
    T.near(bar:GetStatusBarTexture().__gradient[2].a, 0.5, 1e-9, "fill opacity is the player's")
    ns.Meter.Set("main", "well.on", false)
    local _, _, _, wa = bar.back:GetVertexColor()
    T.eq(wa, 0, "the well off draws nothing")
end)

T.test("meter rail: one ink per text: no contrast flip on a bright class or a full bar", function()
    local ns, _, _, p = up()
    T.eq(rgb(p.rows[1].name), rgb(p.rows[2].name), "a rogue's bright bar takes the same ink")
    T.eq(rgb(p.rows[1].value), rgb(p.rows[3].value), "a full and an empty bar alike")
    T.isnil(p.rows[1].name.twin, "no split glyphs")
end)

T.test("meter rail: Thin Track stays a row style at track 5; Full Row stays", function()
    local ns, _, inst, p = up()
    ns.Meter.Set("main", "rowStyle", "thin")
    T.eq(inst.store.trackHeight, 5)
    T.eq(inst.store.rowHeight .. "/" .. inst.store.rowGap, "22/2")
    T.eq(inst.store.material, "Porcelain")
    T.eq(p.rows[1].bar:GetStatusBarTexture():GetTexture(), ns.Media.Bars.Porcelain)
    ns.Meter.Set("main", "rowStyle", "full")
    T.eq(inst.store.rowHeight, 18)
    T.eq(p.o.rowStyle, "full")
end)

-- == Totals ==

T.test("meter rail: Your Total and Group Share are separate fields under the rows, as the study places them", function()
    local ns, _, inst, p = up()
    local st, s = inst.store, ns.Layout.Scale(p.frame)
    T.eq(st.headerStyle, "totals")
    local t = p.totals
    T.eq(stub.Text(t.label) .. "/" .. stub.Text(t.shareLabel), "YOUR TOTAL/GROUP SHARE")
    T.eq(stub.Text(t.amount), "1.4K", "your amount")
    T.eq(stub.Text(t.share), "71.0%", "1420 of 2000")
    T.eq(t.label:GetJustifyH() .. "/" .. t.shareLabel:GetJustifyH(), "LEFT/RIGHT", "total left, share right")
    T.truthy(y(t.amount) < y(t.label), "values under their labels")
    T.eq(y(t.label), y(t.shareLabel), "the labels on one line")
    T.falsy(p.readout and p.readout.amount:IsShown(), "no Personal Readout")
    T.eq(p.o.lead, 0)
    local G = ns.Meter.TotalsGeometry(st)
    T.eq(G.label .. "/" .. G.value .. "/" .. G.height, "11/24/36", "the study's strip at the curated 9 and 13")
    T.eq(p.o.foot, ns.Layout.Px(36 + 3, s) - p.o.pad, "rows end above the strip")
    T.eq(stub.Text(p.rows[1].value), "1.4K (71%)", "a row's value shows amount and share")

    -- Secret amounts: the share hides with its label; the amount stays.
    local ns2 = load({ rows = { { rank = 1, name = "Pinno", class = "MAGE", amount = stub.Secret(1420), isMine = true },
        { rank = 2, name = "Kael", class = "PRIEST", amount = 580 } } })
    ns2.Meter.Apply()
    local t2 = ns2.Meter.Panel("main").totals
    T.truthy(t2.amount:IsShown())
    T.falsy(t2.share:IsShown() or t2.shareLabel:IsShown(), "no share from a secret")
end)

T.test("meter rail: the Personal Readout and Standard Band stay selectable on the outlined body", function()
    local ns, _, inst, p = up()
    ns.Meter.Set("main", "headerStyle", "readout")
    T.truthy(p.readout.amount:IsShown(), "the readout")
    T.falsy(p.totals.amount:IsShown(), "the strip hides")
    T.eq(p.o.foot, 0)
    local g = ns.Meter.BodyFrame(inst.store, ns.Layout.Scale(p.frame))
    T.eq(ns.Panel.Top(p), g.contentTop + p.o.lead, "rows under the readout under the body's rule")
    ns.Meter.Set("main", "headerStyle", "band")
    T.falsy(p.readout.amount:IsShown() or p.totals.amount:IsShown(), "neither")
    T.eq(ns.Panel.Top(p), g.contentTop)
end)

-- == The panel stays ==

T.test("meter rail: the 009 panel stays selectable; switching to it puts the body away", function()
    local ns, _, _, p = up()
    ns.Meter.Set("main", "windowStyle", "panel")
    T.falsy(p.body:IsShown(), "the body is away")
    T.truthy(p.pure, "the Pure Tonal panel")
    T.eq(ns.Panel.Top(p), ns.Construct.PanelTop(p.o.preset, p.o) + p.o.lead, "rows under the panel header")
    ns.Meter.Set("main", "windowStyle", "rail")
    T.truthy(p.body:IsShown())
    T.eq(ns.Panel.Top(p), ns.Meter.BodyFrame(ns.Meter.Instance("main").store, ns.Layout.Scale(p.frame)).contentTop)
end)

T.test("meter rail: the close control and fight label sit in the body's header; rows fit under it", function()
    local ns, _, inst, p = up({ rows = W.rowsOf(30) })
    local g = ns.Meter.BodyFrame(inst.store, ns.Layout.Scale(p.frame))
    T.eq(p.close:GetParent(), p.frame, "the close control on the window")
    T.eq(p.closeCtl.rect.h, math.min(g.head, p.closeCtl.rect.h), "inside the header band")
    T.eq(p.band.top .. "/" .. p.band.h, "0/" .. g.head, "the band at the window's top")
    local h, gap = p.o.rowHeight, p.o.rowGap
    local room = p.h - g.contentTop - p.o.pad - p.o.foot
    T.eq(ns.Panel.RowsThatFit(p), math.floor((room + gap) / (h + gap)))
    -- The study's window, 300 x 181, at local scale 1: with no rail its body is the whole
    -- window, so a sixth row of 16 + 3 fits over the totals strip.
    ns.Meter.Set("main", "w", 300)
    ns.Meter.Set("main", "h", 181)
    T.eq(ns.Layout.Scale(p.frame), 1)
    T.eq(ns.Meter.BodyFrame(inst.store, 1).contentTop, 25, "the rows start 25 under the window's top")
    T.eq(ns.Panel.RowsThatFit(p), 6, "six rows of 16 + 3 over the totals strip")
end)

T.test("meter rail: the Settings Preview draws the outlined body with the strip and no rail", function()
    local ns = up()
    ns.Workspace.Open("meters")
    local sp = ns.WorkspaceMeter.Specimen()
    T.truthy(sp.body and sp.body:IsShown(), "the outlined body")
    T.isnil(sp.railWin, "no rail")
    T.eq(stub.Text(sp.totals.share), ("%.1f%%"):format(1420000 / (1420000 + 1164000 + 966000) * 100))
    ns.Workspace.Close()
end)

T.test("meter rail: every new look key is stored only when set and has its control's reset", function()
    local ns, _, inst = up({ rows = ROWS })
    local D, st = ns.Meter.DEFAULTS, inst.store
    local keys = {}
    for _, k in ipairs(ns.Meter.LOOK_KEYS) do keys[#keys + 1] = k end
    for _, k in ipairs(ns.Meter.BODY_KEYS) do keys[#keys + 1] = k end
    for _, k in ipairs(keys) do T.isnil(rawget(st, k), k .. " not stored") end
    ns.Meter.Set("main", "body.alpha", D["body.alpha"])
    T.eq(rawget(st, "body.alpha"), D["body.alpha"], "a set value equal to the default is kept")
    ns.Meter.Set("main", "body.alpha", nil)

    -- Each key, set off its default, shows one reset mark on the Layout, Content or Appearance tab; the
    -- mark puts that key back and stores nothing.

    local function other(v)
        if type(v) == "boolean" then return not v end
        if type(v) == "number" then return v + 1 end
        if type(v) == "table" then return { 0.123, 0.456, 0.789 } end
        if v == "rail" then return "panel" end
        if v == "class" then return "graphite" end
        return "custom"
    end
    ns.Workspace.Open("meters")
    local win = ns.Workspace.Window()
    local before = {}
    local function marked(tab)
        ns.Workspace.SelectTab(tab)
        local out = {}
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.shown and c.mark and c.mark.frame:IsShown() and not before[c] then out[#out + 1] = c end
            end
        end
        return out
    end

    -- The size copied from Daylight UI's window shows its marks from the start.

    for tab = 2, 4 do for _, c in ipairs(marked(tab)) do before[c] = true end end
    T.eq(#marked(4), 0, "no Appearance mark at the curated look")
    -- A custom pigment's color takes input while its source is Custom, and the readout's rows are on the page while it shows.
    local gate = { ["border.color"] = { "border.source", "custom" } }
    for _, k in ipairs(keys) do if k:find("^readout") then gate[k] = { "headerStyle", "readout" } end end
    for _, k in ipairs(keys) do
        if gate[k] then
            ns.Meter.Set("main", gate[k][1], gate[k][2])
            for tab = 2, 3 do for _, c in ipairs(marked(tab)) do before[c] = true end end
            for _, c in ipairs(marked(4)) do before[c] = true end
        end
        ns.Meter.Set("main", k, other(D[k]))
        local found = marked(2)
        for tab = 3, 4 do for _, c in ipairs(marked(tab)) do found[#found + 1] = c end end
        T.eq(#found, 1, k .. ": one control shows its reset")
        if found[1] then found[1].mark.frame:GetScript("OnClick")(found[1].mark.frame) end
        T.isnil(rawget(st, k), k .. ": its reset stores nothing")
        T.truthy(ns.Layout.IsDefault(st, D, k), k .. ": back at the curated value")
        if gate[k] then ns.Meter.Set("main", gate[k][1], nil) end
    end
    ns.Workspace.Close()
end)
