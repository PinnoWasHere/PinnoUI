local stub = require("stub")
local W = require("meter_world")
local load = W.load

-- Your total and share, at the top (the Personal Readout) and under the rows (the totals strip),
-- driven through the Settings page's own controls and read back from the texts as drawn
-- (docs/tasks/p1-meter-no-rail.yaml, the owner's two reports of 2026-12-13).

-- secret: another row's amount is secret, so the share hides and your amount stays.
local function rows(secret)
    return {
        { rank = 1, name = "Pinno", class = "MAGE", amount = 1420, isMine = true },
        { rank = 2, name = "Kael", class = "PRIEST", amount = secret and stub.Secret(580) or 580 },
    }
end

local function hex(c) return ("%.4f,%.4f,%.4f"):format(c[1], c[2], c[3]) end

-- A text's drawn size in px: its font's height over one px in its frame's units.
local NS

local function px(fs)
    local _, size = fs:GetFont()
    return size / NS.Geometry.Px(fs, 1)
end

-- A text's baseline in px below the window's top, from where it is anchored and its drawn size.
local function baseline(fs)
    local ns = NS
    local _, _, _, _, y = fs:GetPoint(1)
    local unit = ns.Geometry.Px(fs, 1)
    return -y / unit + math.floor(px(fs) * ns.Meter.BASELINE_DROP + 0.5)
end

local function near(a, b) return math.abs(a - b) < 1e-6 end

-- The Settings page's controls on tab i, by label.
local function page(ns, i)
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(i)
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label then out[T.label(c)] = c end
        end
    end
    return out
end

local CONTENT, APPEARANCE = 3, 4

local function up(o)
    local ns = load({ rows = rows(o and o.secret) })
    NS = ns
    ns.Meter.Apply()
    ns.Workspace.Open("meters")
    return ns, ns.Meter.Instance("main")
end

local function style(ns, value)
    ns.Controls.Set(page(ns, CONTENT)["Header style"], value)
end

-- == Defect 1: the readout's columns line up ==

local SIZES = {
    { 9, 38, 9, 25 },     -- curated
    { 11, 40, 11, 26 },   -- the owner's saved sizes
    { 9, 38, 18, 25 },    -- a larger share label
    { 9, 20, 9, 50 },     -- a share larger than the amount
}

for _, look in ipairs({ "rail", "panel" }) do
    T.test("meter totals: the readout's captions share one baseline and its values another on the " .. look .. " look", function()
        local ns, inst = up()
        local p = inst.p
        ns.Controls.Set(page(ns, 2)["Window style"], look)
        style(ns, "readout")
        local r = p.readout
        for _, rh in ipairs({ 16, 30 }) do
            ns.Meter.Set("main", "rowHeight", rh)
            for _, sz in ipairs(SIZES) do
                local c = page(ns, APPEARANCE)
                for i, label in ipairs({ "Total label size", "Total size", "Share label size", "Share size" }) do
                    ns.Controls.Set(c[label], sz[i])
                end
                local what = look .. " row " .. rh .. " sizes " .. table.concat(sz, "/")
                local s = ns.Layout.Scale(p.frame)
                T.truthy(near(px(r.shareCaption), ns.Layout.Px(sz[3], s)), what .. ": the share label at its size")
                T.truthy(near(baseline(r.caption), baseline(r.shareCaption)), what .. ": captions on one baseline")
                T.truthy(near(baseline(r.amount), baseline(r.share)), what .. ": values on one baseline")
                T.truthy(baseline(r.caption) < baseline(r.amount), what .. ": captions above the values")
                T.eq(p.o.lead, ns.Layout.Px(ns.Meter.ReadoutGeometry(inst.store).height, s), what .. ": the reserved height follows")
            end
        end
        ns.Workspace.Close()
    end)
end

T.test("meter totals: with the share hidden the readout's caption and amount stay where they were", function()
    local ns, inst = up()
    style(ns, "readout")
    local r = inst.p.readout
    local cap, amt = baseline(r.caption), baseline(r.amount)
    ns.Workspace.Close()
    local ns2, inst2 = up({ secret = true })
    style(ns2, "readout")
    local r2 = inst2.p.readout
    T.falsy(r2.share:IsShown() or r2.shareCaption:IsShown(), "no share from a secret")
    T.truthy(r2.amount:IsShown())
    T.truthy(near(baseline(r2.caption), cap) and near(baseline(r2.amount), amt), "nothing moves")
    ns2.Workspace.Close()
end)

-- == Defect 2: every totals control reaches the drawn strip ==

T.test("meter totals: each size control under the rows changes its text's drawn size and the strip's height", function()
    local ns, inst = up()
    local p, st = inst.p, inst.store
    T.eq(st.headerStyle, "totals")
    local t = p.totals
    local cases = {
        { "Total label size", "totalsLabel.size", t.label, 16 },
        { "Share label size", "totalsShareLabel.size", t.shareLabel, 20 },
        { "Total size", "totalsValue.size", t.amount, 24 },
        { "Share size", "totalsShare.size", t.share, 30 },
    }
    for _, case in ipairs(cases) do
        local label, key, fs, v = case[1], case[2], case[3], case[4]
        local s = ns.Layout.Scale(p.frame)
        local size0, foot0 = px(fs), p.o.foot
        ns.Controls.Set(page(ns, APPEARANCE)[label], v)
        T.eq(rawget(st, key), v, label .. " stores " .. key)
        T.truthy(near(px(fs), ns.Layout.Px(v, s)), label .. ": drawn at " .. v)
        T.truthy(px(fs) > size0, label .. ": larger than before")
        T.truthy(p.o.foot > foot0, label .. ": the strip grows")
        T.eq(p.o.foot, ns.Meter.TotalsFoot(st, s, p.o.pad))
        T.truthy(near(baseline(t.label), baseline(t.shareLabel)), label .. ": labels on one baseline")
        T.truthy(near(baseline(t.amount), baseline(t.share)), label .. ": values on one baseline")
        T.truthy(baseline(t.amount) < p.h, label .. ": the strip inside the window")
    end
    -- The readout's own keys are left alone; the controls follow the readout when it shows.
    for _, k in ipairs({ "captionSize", "amountSize", "shareCaptionSize", "shareSize" }) do
        T.isnil(rawget(st, k), k .. " untouched")
    end
    ns.Workspace.Close()
end)

T.test("meter totals: each size control at the top changes the readout's drawn size and reserved height", function()
    local ns, inst = up()
    local p, st = inst.p, inst.store
    style(ns, "readout")
    local r = p.readout
    local cases = {
        { "Total label size", "captionSize", r.caption, 16 },
        { "Share label size", "shareCaptionSize", r.shareCaption, 20 },
        { "Total size", "amountSize", r.amount, 50 },
        { "Share size", "shareSize", r.share, 60 },
    }
    for _, case in ipairs(cases) do
        local label, key, fs, v = case[1], case[2], case[3], case[4]
        local s = ns.Layout.Scale(p.frame)
        local size0, lead0 = px(fs), p.o.lead
        ns.Controls.Set(page(ns, APPEARANCE)[label], v)
        T.eq(rawget(st, key), v, label .. " stores " .. key)
        T.truthy(near(px(fs), ns.Layout.Px(v, s)), label .. ": drawn at " .. v)
        T.truthy(px(fs) > size0, label .. ": larger than before")
        T.truthy(p.o.lead > lead0, label .. ": the readout grows")
    end
    T.isnil(rawget(st, "totalsLabel.size"), "the strip's keys untouched")
    -- The band shows neither: the size controls wait.
    style(ns, "band")
    local c = page(ns, APPEARANCE)["Total size"]
    T.truthy(c.o.disabled(), "no total shows: the control waits")
    ns.Workspace.Close()
end)

T.test("meter totals: the strip's color, opacity and switch controls reach the drawn texts and rule", function()
    local ns, inst = up()
    local p = inst.p
    local t = p.totals
    local function rgb(fs) local r, g, b = fs:GetTextColor() return hex({ r, g, b }) end
    local function alpha(fs) return select(4, fs:GetTextColor()) end
    local c = page(ns, APPEARANCE)
    ns.Controls.Set(c["Totals label color"], { 1, 0, 0 })
    T.eq(rgb(t.label) .. "|" .. rgb(t.shareLabel), hex({ 1, 0, 0 }) .. "|" .. hex({ 1, 0, 0 }), "label color")
    ns.Controls.Set(page(ns, APPEARANCE)["Totals label opacity"], 40)
    T.truthy(near(alpha(t.label), 0.4) and near(alpha(t.shareLabel), 0.4), "label opacity")
    ns.Controls.Set(page(ns, APPEARANCE)["Totals value color"], { 0, 0, 1 })
    T.eq(rgb(t.amount) .. "|" .. rgb(t.share), hex({ 0, 0, 1 }) .. "|" .. hex({ 0, 0, 1 }), "value color")
    ns.Controls.Set(page(ns, APPEARANCE)["Totals value opacity"], 60)
    T.truthy(near(alpha(t.amount), 0.6) and near(alpha(t.share), 0.6), "value opacity")
    local function rule()
        local tx = t.view.jk.rule
        return tx and tx:IsShown() and t.view.last[tx] or nil
    end
    T.truthy(rule(), "the rule draws")
    ns.Controls.Set(page(ns, APPEARANCE)["Line over totals opacity"], 50)
    T.truthy(near(rule().alpha, 0.5), "rule opacity")
    ns.Controls.Set(page(ns, APPEARANCE)["Line over totals size"], 3)
    T.eq(rule().h, ns.Layout.Px(3, ns.Layout.Scale(p.frame)), "rule size")
    local cr = page(ns, APPEARANCE)["Line over totals"]
    ns.Controls.Set(cr, false)
    T.isnil(rule(), "rule off")
    ns.Controls.Set(page(ns, APPEARANCE)["Totals labels"], false)
    T.falsy(t.label:IsShown() or t.shareLabel:IsShown(), "labels off")
    ns.Controls.Set(page(ns, APPEARANCE)["Totals values"], false)
    T.falsy(t.amount:IsShown() or t.share:IsShown(), "values off")
    ns.Workspace.Close()
end)
