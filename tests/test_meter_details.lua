local stub = require("stub")
local W = require("meter_world")
local P = require("parity")
require("former_look").Use()
local T = rawget(_G, "T")

-- The details window's look (D23): the meter window's own while it follows it, a look of its own
-- when the player picks one, its page in Settings and its exact preview.

-- A meter with its details open on player slot; store is the details' saved table beforehand.
local function open(o)
    o = o or {}
    local ns, fx = W.load({ rows = o.rows or W.ROWS })
    W.withDetailsData(fx)
    if o.store then ns.mod.db.instances = { [ns.MeterDetails.KEY] = o.store } end
    ns.Meter.Apply()
    W.clickRow(ns, 2)
    local w = ns.MeterDetails.Window()
    T.truthy(w and w.p.frame:IsShown(), "the details window opened")
    return ns, w, fx
end

local function set(ns, key, v) ns.Meter.Set("main", key, v) end

-- The page's controls by label; refreshed first.
local function page(ns, module, tab)
    if not ns.Workspace.IsOpen() then ns.Workspace.Open(module) end
    ns.Workspace.SelectTab(tab)
    ns.Workspace.Refresh()
    local out = {}
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        if row.section then out["#" .. (row.section.heading:GetText() or "")] = row.section end
        for _, c in ipairs(row.controls or {}) do
            local text = c and ((c.label and T.label(c)) or (c.text and c.text:GetText()))
            if text then out[text] = c end
        end
    end
    return out
end

-- How many corner strokes panel p draws.
local function corners(p)
    local n = 0
    for _, t in pairs(p.art.jk or {}) do if t:IsShown() then n = n + 1 end end
    return n
end

local function shown(c) return c ~= nil and c.frame:IsShown() end

-- fonts[fs] is the last { key, px, style } Render.Font was given for fs while f ran.
local function fontsDuring(ns, f)
    local fonts, font = {}, ns.Render.Font
    ns.Render.Font = function(fs, key, px, style)
        fonts[fs] = { key = key, px = px, outline = style and style.outline or "" }
        return font(fs, key, px, style)
    end
    f()
    ns.Render.Font = font
    return fonts
end

T.test("meter details look: the outlined body, its edge and the header's line are the meter window's", function()
    local ns, w = open()
    local mb, db = ns.Meter.Panel("main").body, w.p.body
    T.truthy(db and db:IsShown(), "the outlined body")
    T.rgb(db.housing.last.border.color, mb.housing.last.border.color, "the class color edge")
    T.near(db.housing.last.well.alpha, mb.housing.last.well.alpha, 1e-9)
    T.eq(corners(w.p), 0, "no panel corners")
    set(ns, "border.source", "custom")
    set(ns, "border.color", { 0.1, 0.2, 0.3 })
    T.rgb(db.housing.last.border.color, { 0.1, 0.2, 0.3 }, "a changed edge follows while it is open")
    set(ns, "headRule.color", { 0.9, 0.1, 0.1 })
    T.rgb({ w.p.ruleView.jk.rule:GetVertexColor() }, { 0.9, 0.1, 0.1 }, "the header's line too")
    set(ns, "windowStyle", "panel")
    T.falsy(db:IsShown(), "the Panel window style stays the panel")
    T.eq(corners(w.p), 4, "with its corners")
end)

T.test("meter details look: a font, size, outline and texture picked later reach the open window", function()
    local ns, w = open()
    local bar, fonts = w.table.rows[1], nil
    fonts = fontsDuring(ns, function()
        set(ns, "font", "MeterRow")
        set(ns, "numberFont", "MeterNumber")
        set(ns, "titleFont", "MeterHead")
        set(ns, "textSize", 15)
        set(ns, "outline", "THICKOUTLINE")
    end)
    T.eq(fonts[bar.name].key .. fonts[bar.name].px .. fonts[bar.name].outline, "MeterRow15THICKOUTLINE")
    T.eq(fonts[bar.cells[1]].key .. fonts[bar.cells[1]].px, "MeterNumber15", "the columns are numbers")
    T.eq(fonts[w.name].key, "MeterHead")
    T.eq(fonts[w.heads[1].text].key .. fonts[w.heads[1].text].outline, "MeterHeadTHICKOUTLINE")
    set(ns, "material", "Porcelain")
    T.eq(bar.bar:GetStatusBarTexture():GetTexture(), ns.Media.Bars.Porcelain)
end)

T.test("meter details look: what an earlier build copied goes once; sizes and place stay", function()
    local ns, w = open({ store = { inherited = true, w = 900, h = 600, side = 240, font = "Old", titleFont = "Old", textSize = 19,
        titleSize = 14, header = 18, pad = 9, rowHeight = 30, rowGap = 9 } })
    local s = ns.mod.db.instances[ns.MeterDetails.KEY]
    for _, k in ipairs({ "inherited", "font", "titleFont", "textSize", "titleSize", "header", "pad", "rowHeight", "rowGap" }) do
        T.isnil(rawget(s, k), k .. " was a copy")
    end
    T.eq(s.w .. "/" .. s.h .. "/" .. s.side, "900/600/240", "the player's sizes")
    T.eq(w.p.o.rowHeight, ns.Meter.Panel("main").o.rowHeight, "the rows are the meter's")
    ns.MeterDetails.Set("look", "own")
    ns.MeterDetails.Set("textSize", 19)
    ns.MeterDetails.Close()
    W.clickRow(ns, 2)
    T.eq(rawget(s, "textSize"), 19, "one the player sets now stays")
end)

local function lum(c)
    local function f(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
    return 0.2126 * f(c[1]) + 0.7152 * f(c[2]) + 0.0722 * f(c[3])
end

T.test("meter details look: every text over a bar is outlined and reads against its outline, whatever the bar", function()
    local ns, w, fx = open()
    fx.modes.main = "taken"
    fx.spells.s2[1].deadly, fx.spells.s2[2].avoidable = true, true
    for tab = 1, 3 do
        local fonts = fontsDuring(ns, function()
            if tab > 1 then w.tabs.buttons[tab]:GetScript("OnClick")(w.tabs.buttons[tab]) else ns.MeterDetails.Layout() end
        end)
        local n = 0
        for _, l in ipairs({ w.side, w.table }) do
            for _, r in ipairs(l.rows) do
                local texts = { r.name, r.value }
                for _, fs in ipairs(r.cells or {}) do texts[#texts + 1] = fs end
                for _, fs in ipairs(r.bar:IsShown() and texts or {}) do
                    if fs:IsShown() and (stub.Text(fs) or "") ~= "" then
                        n = n + 1
                        local what = ns.MeterDetails.TABS[tab] .. " " .. stub.Text(fs)
                        T.eq(fonts[fs] and fonts[fs].outline, "OUTLINE", what)
                        local ratio = (lum({ fs:GetTextColor() }) + 0.05) / 0.05
                        T.truthy(ratio >= 7, what .. ": " .. ratio)
                    end
                end
            end
        end
        T.truthy(n > 6, "texts were checked")
    end
    T.eq(rawget(ns.Meter.Instance("main").store, "outline"), "", "the meter's own None stays")
end)

T.test("meter details settings: a look of its own starts as the meter's, changes one part and gives it back", function()
    local ns, w = open()
    local D = ns.MeterDetails
    local c = page(ns, "meters", 6)
    for _, label in ipairs({ "Row font", "Bar texture", "Body color", "Primary reach", "#Fonts", "#Colors", "#Outlined window" }) do
        T.falsy(shown(c[label]), label .. ": nothing to set while it follows the meter")
    end
    T.truthy(shown(c["Details width"]), "its size is always its own")
    ns.Controls.Set(c["Details look"], "own")
    c = page(ns, "meters", 6)
    for _, label in ipairs({ "Row font", "Numbers font", "Row text size", "Bar texture", "Row text color", "Row text opacity",
        "Border color", "Border opacity", "Border size", "Body color", "Body opacity", "Label color", "Label opacity", "#Fonts" }) do
        T.truthy(shown(c[label]), label)
    end
    T.falsy(shown(c["#Accents"]) or shown(c["Primary reach"]) or shown(c["Background"]), "the outlined window draws no Accents")
    local body = c["Body opacity"]
    T.near(body.o.get(), 80, 1e-9, "the meter's value")
    ns.Controls.Set(body, 30)
    T.near(w.p.body.housing.last.well.alpha, 0.3, 1e-9, "the open window follows")
    T.near(ns.Meter.Panel("main").body.housing.last.well.alpha, 0.8, 1e-9, "the meter does not")
    T.isnil(rawget(ns.Meter.Instance("main").store, "body.alpha"))
    set(ns, "body.color", { 0.3, 0.1, 0.1 })
    T.rgb(w.p.body.housing.last.well.color, { 0.3, 0.1, 0.1 }, "a part not set follows still")
    body.o.reset.run()
    T.isnil(rawget(ns.mod.db.instances[D.KEY], "body.alpha"))
    T.near(w.p.body.housing.last.well.alpha, 0.8, 1e-9, "the meter's again")
    ns.Controls.Set(c["Row text size"], 20)
    ns.Controls.Set(c["Details look"], "meter")
    T.eq(w.table.o.textSize, ns.Meter.Panel("main").o.textSize, "Same as the meter leaves its own values out")
    ns.Controls.Set(c["Details look"], "own")
    T.eq(w.table.o.textSize, 20, "and keeps them")
    T.eq(w.table.o.valueSize, 20, "the numbers follow a text size of its own")
    D.ResetLook()
    T.eq(w.table.o.textSize, ns.Meter.Panel("main").o.textSize)
    ns.Workspace.Close()
end)

T.test("meter details settings: a gradient of its own leaves the meter's, and each color resets to it", function()
    local ns = open()
    ns.MeterDetails.Set("look", "own")
    local c = page(ns, "meters", 6)
    ns.Controls.Set(c["Bar color"], "gradient")
    local was = ns.Meter.Instance("main").store.barStops.colors[1]
    c["Color 1"].o.set({ 0.2, 0.4, 0.6 })
    local s = ns.mod.db.instances[ns.MeterDetails.KEY]
    T.rgb(s.barStops.colors[1], { 0.2, 0.4, 0.6 })
    T.rgb(ns.Meter.Instance("main").store.barStops.colors[1], was, "the meter's gradient")
    T.falsy(c["Color 1"].o.reset.isDefault())
    c["Color 1"].o.reset.run()
    T.rgb(s.barStops.colors[1], was)
    ns.Workspace.Close()
end)

T.test("meter settings: Accents shows with the Panel window style alone, its card with it", function()
    local ns = open()
    local ACCENTS = { "#Accents", "Primary reach", "Secondary reach", "Primary corner length", "Secondary corner length",
        "Primary corner weight", "Secondary corner weight", "Background", "Accents" }
    local c = page(ns, "meters", 4)
    for _, label in ipairs(ACCENTS) do T.falsy(shown(c[label]), label .. ": the outlined window draws none") end
    T.truthy(shown(c["Edge emphasis"]) and shown(c["Border size"]) and shown(c["#Outlined window"]))
    set(ns, "headerStyle", "readout")
    c = page(ns, "meters", 4)
    T.truthy(shown(c["Accents"]), "the readout's separator reads the Accents opacity")
    set(ns, "windowStyle", "panel")
    c = page(ns, "meters", 4)
    for _, label in ipairs(ACCENTS) do T.truthy(shown(c[label]), label .. " on the panel") end
    T.falsy(shown(c["Border size"]) or shown(c["#Outlined window"]))
    ns.Workspace.Close()
end)

T.test("meter details settings: searching report and details finds its page", function()
    local ns = open()
    ns.Workspace.Open("meters")
    local index = ns.WorkspaceSearch.NewIndex(ns.Workspace.Window().search.o.group)
    index:Want(ns.Workspace.Window().search.o.modules())
    index:Step()
    for _, word in ipairs({ "report", "details" }) do
        local found = index:Find(word, { meters = true })
        T.truthy(#found > 5, word .. ": " .. #found)
        for i = 1, 3 do T.eq(found[i].place.section, "Details window", word) end
    end
    ns.Workspace.Close()
end)

T.test("meter hover: the breakdown stands on the meter window's outlined body, opaque, and follows its edge", function()
    local ns, fx = W.load({ rows = W.ROWS })
    ns.Meter.Apply()
    W.withBreakdownData(fx)
    W.windowLeft(ns, 900)
    W.hoverRow(ns, 2)
    local hp = ns.MeterHover.Panel()
    T.truthy(hp.body and hp.body:IsShown())
    T.near(hp.body.housing.last.well.alpha, 1, 1e-9, "windows under it do not show through")
    T.eq(hp.total:GetParent(), hp.ink, "its total over the body")
    set(ns, "border.source", "custom")
    set(ns, "border.color", { 0.1, 0.2, 0.3 })
    T.rgb(hp.body.housing.last.border.color, { 0.1, 0.2, 0.3 })
    set(ns, "windowStyle", "panel")
    T.falsy(hp.body:IsShown(), "the panel's with the Panel window style")
end)

-- == The preview (D17) ==

T.test("meter details preview: each tab in each look is the live window on the same lists", function()
    local ns, _, fx = open()
    local WM, D = ns.WorkspaceMeter, ns.MeterDetails
    local S = WM.DETAILS
    fx.rows = WM.FIXTURE
    fx.sources = { { id = "s1", name = S.info.name, classFilename = S.info.class, totalAmount = 1420000, guid = "g1", deathRecapID = 7 } }
    fx.view.FightTitle = function() return S.info.fight end
    fx.breakdown.Spells = function() return S.spells end
    fx.targets = { s1 = S.targets }
    fx.deaths = { [7] = { events = S.death } }
    D.Close()
    ns.Meter.Refresh()
    local world = CreateFrame("Frame", nil, UIParent)
    world:SetSize(2000, 1200)
    world:SetPoint("CENTER")
    local looks = {
        {}, { windowStyle = "panel" }, { rowStyle = "thin", material = "Porcelain" }, { overall = 0.5, outline = "THICKOUTLINE" },
        { barColor = "gradient" }, own = { spellBars = "bar", textSize = 17, ["labels.color"] = { 0.2, 0.6, 0.4 },
            ["name.source"] = "custom", ["accent.source"] = "custom", ["border.size"] = 4, ["body.alpha"] = 0.2 },
    }
    local function compare(what)
        for tab = 1, 3 do
            ns.Meter.Refresh()
            W.clickRow(ns, 1)
            local w = D.Window()
            if D.State().tab ~= tab then w.tabs.buttons[tab]:GetScript("OnClick")(w.tabs.buttons[tab]) end
            w.tabs.driver:SetScript("OnUpdate", nil)
            ns.Panel.DrawTabs(w.tabs)
            WM.DrawDetails(world, 2000, 1200, 1)
            local v = WM.DetailView()
            v.state.tab = tab
            WM.DrawDetails(world, 2000, 1200, 1)
            local diff = P.Diff({ frames = { w.p.frame }, names = { v = w }, skip = {} },
                { frames = { v.p.frame }, names = { v = v } }, 0.01)
            T.eq(P.Text(diff, 6), P.Text({}, 6), what .. ", tab " .. tab)
        end
    end
    for name, look in pairs(looks) do
        for k, v in pairs(look) do
            if name == "own" then D.Set("look", "own"); D.Set(k, v) else set(ns, k, v) end
        end
        compare("look " .. name)
        for k in pairs(look) do
            if name == "own" then D.Set(k, nil); D.Set("look", "meter") else set(ns, k, ns.Meter.DEFAULTS[k]) end
        end
    end
end)

T.test("meter details profiles: a look brings the window's own colors, never an old copy, its size or whether it uses them", function()
    local PW = require("profiles_world")
    local _, ns = PW.fresh()
    local key = ns.MeterDetails.KEY
    ns.mod.db.instances = { [key] = { inherited = true, font = "Old", w = 900, ["body.color"] = { 0.1, 0.2, 0.3 }, look = "own" } }
    ns.Profiles.Copy(PW.id(ns, "Default"), "Raid")
    ns.mod.db.instances[key] = { w = 700 }
    T.eq(ns.Profiles.Use(PW.id(ns, "Raid")), true)
    local s = PW.db(ns).instances[key]
    T.rgb(s["body.color"], { 0.1, 0.2, 0.3 })
    T.isnil(s.font, "a copied font is no choice")
    T.eq(s.w, 700)
    T.truthy(s.look ~= "own", "the choice stays the player's")
end)

-- Nothing pops: the meter and its details fade in and out.
T.test("meter: a window and its details fade both ways", function()
    stub.timeAnimations = true
    local function pass() stub.Advance(1) stub.RunTimers() end
    local ns, w = open()
    local f = w.p.frame
    T.truthy(stub.AnimatedAlpha(f) < 0.1, "the details are not there at once")
    pass()
    T.eq(stub.AnimatedAlpha(f), 1)
    ns.MeterDetails.Close()
    T.falsy(ns.MeterDetails.IsOpen())
    T.truthy(f:IsShown(), "still seen as it goes")
    pass()
    T.falsy(f:IsShown())
    local m = ns.Meter.Instance("main").p.frame
    ns.Meter.SetShown("main", false)
    T.truthy(m:IsShown(), "the meter too")
    pass()
    T.falsy(m:IsShown())
    ns.Meter.SetShown("main", true)
    T.truthy(m:IsShown() and stub.AnimatedAlpha(m) < 0.1)
    pass()
    T.eq(stub.AnimatedAlpha(m), 1)
    stub.timeAnimations = nil
end)
