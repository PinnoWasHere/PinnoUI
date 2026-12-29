local stub = require("stub")
require("former_look").Sizes()
local W = require("meter_world")
local load, ROWS = W.load, W.ROWS

-- The meter on the outlined body: the second review's findings on 9830276 (docs/tasks/p1-meter.yaml,
-- corrections). Overall holds at every moment of every fade and motion, the details lists' columns
-- take the row text's opacity, Overall and inset, and a live setting change reaches the open
-- details and hover windows through the product's own path.

local function step(dt)
    local d = DaylightUI.Motion.Driver()
    if d then stub.RunOnUpdate(d, dt or 0.05) end
end

local function settle()
    stub.RunTimers()
    for _ = 1, 20 do step(0.05) end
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

-- Every region under frame f that shows more ink than limit: "<type> <text or texture> <alpha>".
local function over(f, limit, out)
    out = out or {}
    for _, r in ipairs({ f:GetRegions() }) do
        local bare = r:IsObjectType("Texture") and not (r:GetTexture() or r:GetAtlas() or rawget(r, "__color"))     -- it draws nothing
        local a = not bare and r:IsVisible() and inkAlpha(r) or 0
        if a > limit + 1e-9 then
            out[#out + 1] = ("%s %s %.3f"):format(r:GetObjectType(), tostring(r.GetText and r:GetText() or r:GetTexture()), a)
        end
    end
    for _, c in ipairs({ f:GetChildren() }) do over(c, limit, out) end
    return out
end

local function fillA(bar)
    local t = bar:GetStatusBarTexture()
    local g = rawget(t, "__gradient")
    if g then return g[2].a end
    return select(4, t:GetVertexColor())
end

local function header(p) return { p.title, p.fightButton, p.close } end

local function hoverHeader(look)
    local ns, fx = load({ rows = ROWS, settings = { ["meter.header"] = "hover" } })
    ns.Meter.Apply()
    if look then look(ns) end
    local inst = ns.Meter.Instance("main")
    settle()
    return ns, fx, inst, inst.p
end

-- == Overall during the header's fade ==

local function fadeInThenOverallZero(look)
    local ns, _, inst, p = hoverHeader(look)
    for _, r in ipairs(header(p)) do T.eq(r:GetAlpha(), 0, "the header rests hidden") end
    p.frame.__over = true
    ns.Meter.HeaderHover(inst)
    step(0.05)
    T.truthy(p.title:GetAlpha() > 0, "the fade-in is under way")
    ns.Meter.Set("main", "overall", 0)
    for i = 1, 20 do
        for _, r in ipairs(header(p)) do T.eq(r:GetAlpha(), 0, "step " .. i .. ": the header holds at Overall 0") end
        step(0.05)
    end
    T.eq(table.concat(over(p.frame, 0), "; "), "", "nothing shows")
end

T.test("meter rail live: Overall 0 during the header's fade-in holds at every step on the outlined body", function()
    fadeInThenOverallZero()
end)

T.test("meter rail live: Overall 0 during the header's fade-in holds at every step on the 009 panel", function()
    fadeInThenOverallZero(W.look009)
end)

T.test("meter rail live: Overall lowered mid fade never shows the header above it; the next fade goes to it", function()
    local ns, _, inst, p = hoverHeader()
    p.frame.__over = true
    ns.Meter.HeaderHover(inst)
    step(0.12)
    ns.Meter.Set("main", "overall", 0.4)
    for i = 1, 20 do
        for _, r in ipairs(header(p)) do T.truthy(r:GetAlpha() <= 0.4 + 1e-9, "step " .. i .. ": at most Overall") end
        step(0.05)
    end
    T.near(p.title:GetAlpha(), 0.4, 1e-9, "at Overall once settled")
    p.frame.__over = false
    ns.Meter.HeaderHover(inst)
    settle()
    T.eq(p.title:GetAlpha(), 0, "hover-out fades to 0")
    p.frame.__over = true
    ns.Meter.HeaderHover(inst)
    for i = 1, 20 do
        T.truthy(p.title:GetAlpha() <= 0.4 + 1e-9, "fade-in step " .. i .. ": at most Overall")
        step(0.05)
    end
    T.near(p.title:GetAlpha(), 0.4, 1e-9, "the fade's target is Overall")
end)

T.test("meter rail live: a layout during the header's fade keeps it at its target", function()
    local ns, _, inst, p = hoverHeader()
    p.frame.__over = true
    ns.Meter.HeaderHover(inst)
    step(0.05)
    ns.Meter.Set("main", "rowHeight", 18)
    settle()
    for _, r in ipairs(header(p)) do T.eq(r:GetAlpha(), 1, "shown at Overall") end
end)

-- == The header's alpha is at most Overall at every moment ==

local LOOK_009 = { windowStyle = "panel", rowStyle = "thin", headerStyle = "readout" }

-- Loads with saved stores per window id (o.stores) and o.settings; the "w1" window when a store
-- names it. Returns ns, fx and a check that every built header is at most its Overall.
local function saved(o)
    local windows = { { id = "main", kind = "meter" } }
    if o.stores.w1 then windows[2] = { id = "w1", kind = "meter" } end
    local ns, fx = load({ rows = ROWS, windows = windows, settings = o.settings })
    fx.modes.w1 = "damage"
    ns.mod.db.instances = {}
    for id, st in pairs(o.stores) do
        st.inherited = true
        ns.mod.db.instances[ns.Meter.Key(id)] = st
    end
    local function check(what)
        for id in pairs(o.stores) do
            local inst = ns.Meter.Instance(id)
            local p = inst and inst.p
            if p then
                local overall = inst.store.overall
                for k, r in ipairs(header(p)) do
                    T.truthy(r:GetAlpha() <= overall + 1e-9,
                        ("%s: %s region %d at %.4f, Overall %.2f"):format(what, id, k, r:GetAlpha(), overall))
                end
            end
        end
    end
    return ns, fx, check
end

-- Steps Daylight UI's driver n times, checking after each step.
local function run(check, what, n)
    for i = 1, n or 10 do
        step(0.05)
        check(what .. ", step " .. i)
    end
end

local function motion(on)
    DaylightUI.Motion.On = function() return on end
end

local function store(look, t)
    for k, v in pairs(look or {}) do t[k] = v end
    return t
end

for _, case in ipairs({ { "outlined body" }, { "009 panel", LOOK_009 } }) do
    local name, look = case[1], case[2]

    T.test("meter rail live: a header built at a saved Overall 0 shows nothing at any step on the " .. name, function()
        local ns, _, check = saved({ stores = { main = store(look, { overall = 0 }) },
            settings = { ["meter.header"] = "hover" } })
        ns.Meter.Apply()
        check("built")
        for _, r in ipairs(header(ns.Meter.Panel("main"))) do T.eq(r:GetAlpha(), 0, "built at its resting alpha") end
        run(check, "after build")
    end)

    T.test("meter rail live: an always-shown header is built at Overall, never above it, on the " .. name, function()
        local ns, _, check = saved({ stores = { main = store(look, { overall = 0.4 }) },
            settings = { ["meter.header"] = "always" } })
        ns.Meter.Apply()
        for _, r in ipairs(header(ns.Meter.Panel("main"))) do T.near(r:GetAlpha(), 0.4, 1e-9, "built at Overall") end
        run(check, "after build")
    end)

    T.test("meter rail live: motion switched off mid fade, then Overall 0, holds the header at 0 on the " .. name, function()
        local ns, _, check = saved({ stores = { main = store(look, { overall = 1 }) },
            settings = { ["meter.header"] = "hover" } })
        ns.Meter.Apply()
        local inst = ns.Meter.Instance("main")
        local p = inst.p
        settle()
        T.eq(p.title:GetAlpha(), 0, "the header rests hidden")
        p.frame.__over = true
        ns.Meter.HeaderHover(inst)
        step(0.05)
        T.truthy(p.title:GetAlpha() > 0 and p.title:GetAlpha() < 1, "the fade-in is under way")
        motion(false)
        ns.Meter.Set("main", "overall", 0)
        for _, r in ipairs(header(p)) do T.eq(r:GetAlpha(), 0, "at Overall 0 at once") end
        run(check, "motion off")
        ns.Meter.Layout(inst)
        for _, r in ipairs(header(p)) do T.eq(r:GetAlpha(), 0, "still 0 after a layout") end
        ns.Meter.Set("main", "overall", 0.6)
        for _, r in ipairs(header(p)) do T.near(r:GetAlpha(), 0.6, 1e-9, "a raised Overall, at once") end
        motion(true)
        p.frame.__over = false
        ns.Meter.HeaderHover(inst)
        run(check, "motion back on")
        for _, r in ipairs(header(p)) do T.eq(r:GetAlpha(), 0, "hover-out ends at 0") end
    end)
end

T.test("meter rail live: the header is at most Overall across windows, looks, motion and Overall changes", function()
    local ns, _, check = saved({ stores = { main = { overall = 0 }, w1 = store(LOOK_009, { overall = 0.3 }) },
        settings = { ["meter.header"] = "hover", ["meters.windows.w1.header"] = "hover" } })
    ns.Meter.Apply()
    check("two new windows")
    run(check, "two new windows")
    local a, b = ns.Meter.Instance("main"), ns.Meter.Instance("w1")
    T.truthy(a.p and b.p, "both windows built")

    -- Fades in, an Overall raised and lowered mid fade, a look change mid fade.

    ns.Meter.Set("main", "overall", 0.8)
    run(check, "Overall raised at rest")
    for _, inst in ipairs({ a, b }) do inst.p.frame.__over = true; ns.Meter.HeaderHover(inst) end
    step(0.05)
    check("fading in")
    ns.Meter.Set("w1", "overall", 0.1)
    check("w1 Overall lowered mid fade")
    W.look009(ns, "main")
    check("main's look changed mid fade")
    run(check, "after the look change")
    T.near(a.p.title:GetAlpha(), 0.8, 1e-9, "main settles at Overall")
    T.near(b.p.title:GetAlpha(), 0.1, 1e-9, "w1 settles at Overall")

    -- Motion off and on, with Overall changed at rest and mid fade.

    for _, inst in ipairs({ a, b }) do inst.p.frame.__over = false; ns.Meter.HeaderHover(inst) end
    step(0.05)
    motion(false)
    ns.Meter.Set("main", "overall", 0.2)
    check("motion off, Overall lowered mid fade-out")
    run(check, "motion off")
    for _, inst in ipairs({ a, b }) do inst.p.frame.__over = true; ns.Meter.HeaderHover(inst) end
    check("motion off, shown")
    T.near(a.p.title:GetAlpha(), 0.2, 1e-9, "set at once to Overall")
    motion(true)
    ns.Meter.Set("main", "rowHeight", 18)
    run(check, "motion on, a layout")
    for _, inst in ipairs({ a, b }) do inst.p.frame.__over = false; ns.Meter.HeaderHover(inst) end
    step(0.05)
    ns.Meter.Set("w1", "overall", 0)
    W.look009(ns, "w1")
    run(check, "Overall 0 and a look mid fade-out")
    for _, inst in ipairs({ a, b }) do T.eq(inst.p.title:GetAlpha(), 0, "both at rest hidden") end
end)

-- == Overall during the hover popup's fade ==

T.test("meter rail live: Overall 0 while the hover breakdown fades in draws nothing in it", function()
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    W.withBreakdownData(fx)
    W.windowLeft(ns, 900)
    W.hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    step(0.03)
    T.truthy(#over(hp.frame, 0) > 0, "the breakdown is showing")
    ns.Meter.Set("main", "overall", 0)
    T.truthy(hp.frame:IsShown(), "still up")
    for i = 1, 10 do
        T.eq(table.concat(over(hp.frame, 0), "; "), "", "step " .. i)
        step(0.03)
    end
    ns.Meter.Set("main", "overall", 0.5)
    settle()
    T.eq(table.concat(over(hp.frame, 0.5), "; "), "", "nothing above Overall .5")
end)

-- == The details lists ==

local function details(o)
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    W.withDetailsData(fx)
    for k, v in pairs(o or {}) do ns.Meter.Set("main", k, v) end
    W.clickRow(ns, 2)
    local w = ns.MeterDetails.Window()
    T.truthy(w and w.p.frame:IsShown(), "the details window opened")
    return ns, fx, w
end

T.test("meter rail live: the details columns take the row text opacity and Overall", function()
    local ns, _, w = details({ ["rowText.alpha"] = 0 })
    local r = w.table.rows[1]
    T.truthy(r.cells and r.cells[1]:GetText() ~= "", "the amount column has text")
    T.eq(select(4, r.name:GetTextColor()), 0, "the name at row text opacity 0")
    for k, fs in ipairs(r.cells) do T.eq(inkAlpha(fs), 0, "cell " .. k .. " at row text opacity 0") end
    ns.Meter.Set("main", "rowText.alpha", 1)
    ns.Meter.Set("main", "overall", 0.5)
    for k, fs in ipairs(r.cells) do
        if fs:GetText() ~= "" then T.near(inkAlpha(fs), 0.5, 1e-9, "cell " .. k .. " at Overall") end
    end
    T.near(inkAlpha(r.name), 0.5, 1e-9, "the name at Overall")
end)

T.test("meter rail live: Overall 0 draws nothing in the open details window", function()
    local ns, _, w = details()
    T.truthy(#over(w.p.frame, 0) > 0, "the details window shows")
    ns.Meter.Set("main", "overall", 0)
    T.eq(table.concat(over(w.p.frame, 0), "; "), "", "nothing shows at Overall 0")
    ns.Meter.Set("main", "overall", 0.5)
    T.eq(table.concat(over(w.p.frame, 0.5), "; "), "", "nothing above Overall .5")
end)

T.test("meter rail live: the details columns end at the chromatic row's right inset", function()
    local ns, _, w = details()
    local l = w.table
    local inset = ns.Meter.Panel("main").o.textInset
    T.eq(l.o.rowHeight, ns.Layout.Px(16, ns.Layout.Scale(w.p.frame)), "row 16")
    local spans = ns.Panel.CellSpans(l, { { w = 40 }, { w = 30 } })
    T.eq(spans[2].x + spans[2].w, l.w - inset, "the last column ends at the text inset")
    local _, _, _, x = l.rows[1].name:GetPoint(1)
    T.eq(x, ns.Geometry.Px(l.content, inset), "the name starts at the inset")
    local s = ns.Layout.Scale(w.p.frame)
    local tx = w.side.w + ns.Layout.Px(ns.MeterDetails.Size("gap"), s)
    local lead = l.o.rowHeight + ns.Layout.Px(2, s)
    T.eq(select(4, w.heads[1]:GetPoint(1)), ns.Geometry.Px(w.p.content, tx + lead + inset), "the name column's header starts at the inset")
end)

-- == Live changes while Details is open ==

T.test("meter rail live: the open details follow a changed well, fill, text opacity and row style at once", function()
    local ns, _, w = details()
    local side, trow = w.side.rows[1], w.table.rows[1]
    T.near(select(4, side.bar.back:GetVertexColor()), 0.9, 1e-9, "the curated well")
    ns.Meter.Set("main", "well.on", false)
    T.eq(select(4, side.bar.back:GetVertexColor()), 0, "the well off: player list")
    T.eq(select(4, trow.bar.back:GetVertexColor()), 0, "the well off: table")
    ns.Meter.Set("main", "well.on", true)
    ns.Meter.Set("main", "well.alpha", 0.4)
    ns.Meter.Set("main", "fill.alpha", 0.6)
    T.near(select(4, side.bar.back:GetVertexColor()), 0.4, 1e-9, "a changed well follows")
    T.near(fillA(side.bar), 0.6, 1e-9, "a changed fill follows")
    T.near(select(4, trow.bar.back:GetVertexColor()), 0.4, 1e-9, "the table's rows too")
    ns.Meter.Set("main", "rowText.alpha", 0.3)
    T.near(select(4, side.name:GetTextColor()), 0.3, 1e-9, "row text opacity follows")
    ns.Meter.Set("main", "rowStyle", "thin")
    T.eq(w.side.o.rowStyle, "thin", "the row style follows")
    T.eq(w.table.o.rowStyle, "thin")
end)

T.test("meter rail live: a hover breakdown that stays up follows a changed well and fill", function()
    local ns, fx = load({ rows = ROWS })
    ns.Meter.Apply()
    W.withBreakdownData(fx)
    W.windowLeft(ns, 900)
    W.hoverRow(ns, 2)
    local bar = ns.MeterHover.Panel().rows[1].bar
    ns.Meter.Set("main", "well.on", false)
    ns.Meter.Set("main", "fill.alpha", 0.2)
    T.eq(select(4, bar.back:GetVertexColor()), 0, "the well off")
    T.near(fillA(bar), 0.2, 1e-9, "the fill's opacity")
    ns.Meter.Set("main", "rowText.alpha", 0.3)
    T.near(select(4, ns.MeterHover.Panel().rows[1].name:GetTextColor()), 0.3, 1e-9, "row text opacity")
end)
