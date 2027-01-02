local stub = require("stub")
local W = require("meter_world")
require("former_look").Use()
local load, ROWS = W.load, W.ROWS

-- The meter on the outlined body: the first review's findings on 311bbc5
-- (docs/tasks/p1-meter.yaml, corrections), each as a regression case.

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

-- A bar's fill alpha: its gradient's start, or its flat color's.
local function fillA(bar)
    local t = bar:GetStatusBarTexture()
    local g = rawget(t, "__gradient")
    if g then return g[2].a end
    return select(4, t:GetVertexColor())
end

-- The alpha a region shows: its color's alpha (a gradient's larger stop) times its effective alpha.
local function inkAlpha(r)
    local t = r:GetObjectType()
    local a
    if t == "FontString" then
        local text = r:GetText()
        if text == nil or text == "" then return 0 end
        a = select(4, r:GetTextColor())
    elseif t == "Texture" then
        local g = rawget(r, "__gradient")
        if g then a = math.max(g[2].a or 1, g[3].a or 1) else a = select(4, r:GetVertexColor()) end
    else
        return 0
    end
    return (a or 1) * (r:GetEffectiveAlpha() or 1)
end

-- Every region under frame f that shows any ink: "<type> <text or texture>" per region.
local function inked(f, out)
    out = out or {}
    for _, r in ipairs({ f:GetRegions() }) do
        if r:IsVisible() and inkAlpha(r) > 0 then
            out[#out + 1] = r:GetObjectType() .. " " .. tostring(r.GetText and r:GetText() or r:GetTexture())
        end
    end
    for _, c in ipairs({ f:GetChildren() }) do inked(c, out) end
    return out
end

-- == 1. Overall opacity ==

T.test("meter rail fixes: Overall 0 draws nothing on the outlined body: body, perimeter, shadow, rows, row text, edges, rules, totals", function()
    local ns, _, _, p = up()
    T.truthy(#inked(p.frame) > 0, "the window shows at Overall 100")
    ns.Meter.Set("main", "overall", 0)
    T.eq(table.concat(inked(p.frame), "; "), "", "nothing shows at Overall 0")
    ns.Meter.Set("main", "overall", 0.5)
    local r = p.rows[1]
    T.near(select(4, r.name:GetTextColor()), 0.5, 1e-9, "row names at Overall")
    T.near(select(4, r.value:GetTextColor()), 0.5, 1e-9, "row values at Overall")
    T.near(select(4, r.bar.edge.on:GetVertexColor()), 0.5, 1e-9, "the Continuous Edge at Overall")
    local h = p.body.housing.last
    T.near(h.well.alpha, 0.4, 1e-9, "the body's well at Overall")
    T.near(h.border.alpha, 0.5, 1e-9, "the perimeter at Overall")
    T.near(h.shadow.alpha, 0.325, 1e-9, "the shadow at Overall")
end)

T.test("meter rail fixes: Overall 0 draws nothing on the 009 panel look either", function()
    local ns, _, _, p = up()
    W.look009(ns)
    T.truthy(#inked(p.frame) > 0, "the panel shows at Overall 100")
    ns.Meter.Set("main", "overall", 0)
    T.eq(table.concat(inked(p.frame), "; "), "", "nothing shows at Overall 0")
end)

T.test("meter rail fixes: Overall 0 draws nothing in the Settings Preview", function()
    local ns = up()
    ns.Meter.Set("main", "overall", 0)
    ns.Workspace.Open("meters")
    local sp = ns.WorkspaceMeter.Specimen()
    T.eq(table.concat(inked(sp.frame), "; "), "", "the preview's window shows nothing")
    ns.Workspace.Close()
end)

-- == 2. The hover breakdown's layout cache ==

T.test("meter rail fixes: the hover breakdown follows a changed well and fill at once", function()
    local ns, fx = up({ rows = ROWS })
    W.withBreakdownData(fx)
    W.windowLeft(ns, 900)
    W.hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    local bar = hp.rows[1].bar
    T.near(select(4, bar.back:GetVertexColor()), 0.9, 1e-9, "the curated well")
    ns.Meter.Set("main", "well.on", false)
    ns.Meter.Set("main", "fill.alpha", 0)
    ns.Meter.Set("main", "well.color", { 1, 0, 0 })
    W.hoverRow(ns, 2)
    T.eq(select(4, bar.back:GetVertexColor()), 0, "the well off draws nothing")
    T.eq(fillA(bar), 0, "fill opacity 0 draws nothing")
    ns.Meter.Set("main", "well.on", true)
    W.hoverRow(ns, 2)
    local r, g, b = bar.back:GetVertexColor()
    T.eq(hex({ r, g, b }), hex({ 1, 0, 0 }), "the well's color is the window's")
end)

T.test("meter rail fixes: two windows of one size with different row settings never share hover rows", function()
    local ns, fx = load({ rows = ROWS, windows = { { id = "main", kind = "meter" }, { id = "w2", kind = "meter" } } })
    fx.modes.w2 = "damage"
    W.withBreakdownData(fx)
    fx.info.ns.Meter.ViewOf = function() return fx.view end
    ns.Meter.Apply()
    ns.Meter.Set("w2", "well.alpha", 0.3)
    ns.Meter.Set("w2", "fill.alpha", 0.4)
    W.windowLeft(ns, 900)
    W.hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    T.near(select(4, hp.rows[1].bar.back:GetVertexColor()), 0.9, 1e-9, "main's well")
    local p2 = ns.Meter.Panel("w2")
    function p2.frame:GetLeft() return 900 end
    p2.rows[2].bar:GetScript("OnEnter")(p2.rows[2].bar)
    T.near(select(4, hp.rows[1].bar.back:GetVertexColor()), 0.3, 1e-9, "the second window's well")
    T.near(fillA(hp.rows[1].bar), 0.4, 1e-9, "the second window's fill")
    W.hoverRow(ns, 2)
    T.near(select(4, hp.rows[1].bar.back:GetVertexColor()), 0.9, 1e-9, "main's well again")
end)

-- == 3. The details lists ==

T.test("meter rail fixes: the details lists draw the owning window's well, fill and text inset", function()
    local ns, fx = up({ rows = ROWS })
    W.withDetailsData(fx)
    ns.Meter.Set("main", "well.on", false)
    ns.Meter.Set("main", "fill.alpha", 0)
    W.clickRow(ns, 2)
    local w = ns.MeterDetails.Window()
    local side = w.side.rows[1]
    T.truthy(side and side.bar:IsShown(), "the player list draws")
    T.eq(select(4, side.bar.back:GetVertexColor()), 0, "the well off draws nothing")
    T.eq(fillA(side.bar), 0, "fill opacity 0")
    T.eq(w.side.o.textInset, ns.Meter.Panel("main").o.textInset, "the window's text inset")
    ns.Meter.Set("main", "well.on", true)
    ns.Meter.Set("main", "well.alpha", 0.4)
    ns.Meter.Set("main", "fill.alpha", 0.6)
    T.near(select(4, side.bar.back:GetVertexColor()), 0.4, 1e-9, "a changed well follows")
    T.near(fillA(side.bar), 0.6, 1e-9, "a changed fill follows")
    local trow = w.table.rows[1]
    T.near(select(4, trow.bar.back:GetVertexColor()), 0.4, 1e-9, "the table's rows too")
end)

-- == 4. Saved small windows ==

-- A store as the build before Study 038 saved it, written out by hand: that build's filled
-- keys, the player's 286 x 62 Standard Band, Thin Track window with an explicit track 4 and
-- the then default showShare false. Study 038's keys were never stored.
local function savedSmall()
    return {
        schema = 10, inherited = true, w = 286, h = 62, pad = 6, titleSize = 11, shown = true,
        rank = true, showTotal = true, showRate = false, showShare = false, showMe = true, numbers = "short",
        inGroup = false, inCombat = false, inInstance = false, clickThrough = "off", wheel = true,
        outline = "", shadow = true, reach = 0.4, secondaryReach = 0.192,
        barColor = "class", barCustom = { 0.41, 0.8, 0.94 },
        fade = { mode = "never", opacity = 1, alpha = 0, mouseover = true, target = false, targetEnemy = false, delay = 4.5 },
        rowStyle = "thin", trackHeight = 4, headerStyle = "band",
    }
end

T.test("meter rail fixes: a saved small window still shows a whole row on the outlined body; its stored size stays", function()
    local ns = load({ rows = ROWS })
    ns.mod.db.instances = { meter_main = savedSmall() }
    ns.Meter.Apply()
    local inst = ns.Meter.Instance("main")
    local st, p = inst.store, inst.p
    T.eq(st.windowStyle, "rail", "the outlined look, untouched")
    T.eq(st.showShare, false, "the saved showShare kept")
    T.eq(st.trackHeight, 4, "the explicit track kept")
    T.eq(st.w .. "x" .. st.h, "286x62", "the stored size is never rewritten")
    T.eq(rawget(st, "h"), 62)
    T.truthy(ns.Panel.RowsThatFit(p) >= 1, "one whole row fits")
    T.truthy(p.rows[1] and p.rows[1].bar:IsShown(), "and draws")
    local s = ns.Layout.Scale(p.frame)
    local _, minH = ns.Meter.Bounds(inst)
    T.eq(p.h, math.max(ns.Layout.Px(62, s), ns.Layout.Px(minH, s)), "laid out at the grip's minimum")
    -- The 009 panel lays the same store out at its stored size, as before.
    ns.Meter.Set("main", "windowStyle", "panel")
    T.eq(p.h, ns.Layout.Px(62, s), "the panel keeps the stored height")
    T.truthy(ns.Panel.RowsThatFit(p) >= 1, "a row fits the panel as it did")
    T.eq(st.h, 62)
end)

T.test("meter rail fixes: the layout minimum is the grip's, for any header and totals style", function()
    local ns, _, inst, p = up({ rows = ROWS })
    for _, hs in ipairs({ "totals", "readout", "band" }) do
        for _, rs in ipairs({ "chromatic", "thin", "full" }) do
            ns.Meter.Set("main", "headerStyle", hs)
            ns.Meter.Set("main", "rowStyle", rs)
            ns.Meter.Set("main", "h", 40)
            T.eq(ns.Panel.RowsThatFit(p), 1, hs .. "/" .. rs .. ": one whole row at the minimum")
            T.eq(inst.store.h, 40, "stored as set")
        end
    end
end)

-- == 5. Controls on every layer ==

T.test("meter rail fixes: the row fill has its own switch; off draws no fill", function()
    local ns, _, inst, p = up()
    T.eq(inst.store["fill.on"], true)
    T.isnil(rawget(inst.store, "fill.on"), "not stored until set")
    ns.Meter.Set("main", "fill.on", false)
    T.eq(p.rows[1].bar:GetStatusBarTexture().__gradient[2].a, 0, "no fill")
    T.near(select(4, p.rows[1].bar.back:GetVertexColor()), 0.9, 1e-9, "the well stays")
    T.near(inst.store["fill.alpha"], 0.85, 1e-9, "the fill's opacity kept for when it is back")
end)

T.test("meter rail fixes: the totals labels and values switch off apart", function()
    local ns, _, _, p = up()
    local t = p.totals
    ns.Meter.Set("main", "totalsLabel.on", false)
    T.falsy(t.label:IsShown() or t.shareLabel:IsShown(), "labels off")
    T.truthy(t.amount:IsShown() and t.share:IsShown(), "values stay")
    ns.Meter.Set("main", "totalsLabel.on", true)
    ns.Meter.Set("main", "totalsValue.on", false)
    T.falsy(t.amount:IsShown() or t.share:IsShown(), "values off")
    T.truthy(t.label:IsShown() and t.shareLabel:IsShown(), "labels stay")
    ns.Meter.Refresh()
    T.falsy(t.amount:IsShown() or t.share:IsShown(), "a redraw keeps them off")
end)

-- == 6. The title's menu picks the mode ==

T.test("meter rail fixes: a mode change Daylight UI refuses through the title's menu leaves the shown mode", function()
    local ns, fx, _, p = up()
    ns.API.SetMeterMode = function() return false end
    p.modeButton:GetScript("OnClick")(p.modeButton)
    local list = _G.PenUltimateUIDropdownList
    for _, btn in ipairs(list.buttons) do
        if btn:IsShown() and btn.choice and btn.choice[1] == "healing" then btn:GetScript("OnClick")(btn) break end
    end
    T.eq(fx.modes.main, "damage", "refused")
    T.eq(stub.Text(p.title), "DAMAGE DONE", "the title keeps the shown mode")
    stub.RunTimers()
    T.eq(stub.Text(p.title), "DAMAGE DONE")
end)

-- == 7. The body put away once ==

T.test("meter rail fixes: the 009 look puts the body away once, not on every layout", function()
    local ns, _, inst, p = up()
    local away = 0
    local housingAway = ns.Render.HousingAway
    ns.Render.HousingAway = function(h, ...)
        if h == p.body.housing then away = away + 1 end
        return housingAway(h, ...)
    end
    ns.Meter.Set("main", "windowStyle", "panel")
    T.eq(away, 1, "away once on the switch")
    T.falsy(p.body:IsShown(), "the body hides")
    away = 0
    for _ = 1, 3 do ns.Meter.Layout(inst) end
    ns.Meter.Set("main", "rowHeight", 20)
    T.eq(away, 0, "no further put-away")
    ns.Meter.Set("main", "windowStyle", "rail")
    T.truthy(p.body:IsShown() and p.body.housing.last ~= nil, "the body comes back whole")
    ns.Meter.Set("main", "windowStyle", "panel")
    T.eq(away, 1, "away once again on the next switch")
    ns.Render.HousingAway = housingAway
end)

-- == Two windows ==

T.test("meter rail fixes: two windows with different settings resolve their own body, rows and totals", function()
    local ns, fx = load({ rows = rows3(), windows = { { id = "main", kind = "meter" }, { id = "w2", kind = "meter" } } })
    fx.modes.w2 = "healing"
    ns.Meter.Apply()
    ns.Meter.Set("w2", "fill.alpha", 0.3)
    ns.Meter.Set("w2", "totalsLabel.on", false)
    ns.Meter.Set("w2", "body.alpha", 0.2)
    local a, b = ns.Meter.Panel("main"), ns.Meter.Panel("w2")
    T.near(a.rows[1].bar:GetStatusBarTexture().__gradient[2].a, 0.85, 1e-9, "main's fill")
    T.near(b.rows[1].bar:GetStatusBarTexture().__gradient[2].a, 0.3, 1e-9, "w2's fill")
    T.near(a.body.housing.last.well.alpha, 0.8, 1e-9, "main's body")
    T.near(b.body.housing.last.well.alpha, 0.2, 1e-9, "w2's body")
    T.eq(stub.Text(a.title) .. "/" .. stub.Text(b.title), "DAMAGE DONE/HEALING DONE", "each window's own mode")
    T.truthy(a.totals.label:IsShown(), "main's labels")
    T.falsy(b.totals.label:IsShown(), "w2's labels off")
    T.eq(rawget(ns.Meter.Instance("main").store, "body.alpha"), nil, "main stores nothing")
end)
