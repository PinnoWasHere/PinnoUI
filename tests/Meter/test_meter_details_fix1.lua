local stub = require("stub")
local W = require("meter_world")
require("former_look").Use()
local T = rawget(_G, "T")

-- The details window's behaviour beside its meter: closed and changed meters, sorting, profiles,
-- undo, and what a redraw costs (docs/tasks/meter-details-look.yaml, review 1).

local function open(o)
    local ns, fx = W.load(o or { rows = W.ROWS })
    W.withDetailsData(fx)
    ns.Meter.Apply()
    W.clickRow(ns, 2)
    local w = ns.MeterDetails.Window()
    T.truthy(w and w.p.frame:IsShown(), "the details window opened")
    return ns, w, fx
end

local function click(b) b:GetScript("OnClick")(b) end
local function names(w)
    local out = {}
    for _, r in ipairs(w.table.rows) do if r.bar:IsShown() then out[#out + 1] = stub.Text(r.name) end end
    return table.concat(out, ",")
end

T.test("meter details: with its meter closed the window stays, follows the fight and the meter's look", function()
    local ns, w, fx = open()
    ns.Meter.SetShown("main", false)
    T.falsy(ns.Meter.Panel("main").frame:IsShown(), "the meter is closed")
    T.truthy(w.p.frame:IsShown(), "as Daylight UI's own window stays")
    fx.spells.s2 = { { name = "Holy Fire", amount = 900 } }
    stub.Advance(5)
    ns.Meter.Refresh()
    stub.RunTimers()
    T.eq(names(w), "Holy Fire", "the fight's new numbers")
    ns.Meter.Set("main", "border.source", "custom")
    ns.Meter.Set("main", "border.color", { 0.1, 0.2, 0.3 })
    T.rgb(w.p.body.housing.last.border.color, { 0.1, 0.2, 0.3 }, "a changed look")
    T.falsy(ns.Meter.Panel("main").frame:IsShown(), "the meter stays closed")
end)

T.test("meter details: Daylight UI's window opening takes PinnoUI's down", function()
    local ns, w, fx = open()
    fx.breakdown.Spells = nil
    W.clickRow(ns, 1)
    T.truthy(table.concat(fx.calls, ","):find("breakdown:main:1", 1, true), "Daylight UI's opened")
    T.falsy(w.p.frame:IsShown(), "one details window at a time")
end)

T.test("meter details: the last column sorts by the word it shows for damage taken, both ways", function()
    local ns, w, fx = open()
    fx.modes.main = "taken"
    fx.spells.s2 = { { name = "Melee", amount = 500, overkill = 0 }, { name = "Fire", amount = 400, overkill = 9, avoidable = true },
        { name = "Slam", amount = 300, overkill = 0, deadly = true }, { name = "Void", amount = 200, overkill = 0, avoidable = true } }
    ns.MeterDetails.Refill(true)
    click(w.heads[5])
    T.eq(names(w):match("^[^,]+"), "Slam", "Deadly first, over a bigger overkill that is not shown")
    T.eq(names(w):match("[^,]+$"), "Melee", "no word last")
    click(w.heads[5])
    T.eq(names(w):match("^[^,]+"), "Melee", "reversed: no word first")
    T.eq(names(w):match("[^,]+$"), "Slam", "Deadly last")
end)

T.test("meter details: a General numbers font picked in Settings reaches the player amounts at once", function()
    local ns, w = open()
    local font, fonts = ns.Render.Font, {}
    ns.Render.Font = function(fs, key, ...) fonts[fs] = ns.Media.FontFile(key); return font(fs, key, ...) end
    ns.Media.GeneralStore(true).numberFont = "AsapCondensed700"
    ns.Workspace.GeneralChanged()
    ns.Render.Font = font
    local file = ns.Media.Fonts.AsapCondensed700
    T.eq(fonts[w.table.rows[1].cells[1]], file, "the spells' amounts")
    T.eq(fonts[w.side.rows[1].value], file, "the players' amounts")
end)

T.test("meter details: Overall dims the open tab's line once, and Label opacity takes the resting tabs", function()
    local ns, w = open()
    ns.MeterDetails.Set("look", "own")
    ns.MeterDetails.Set("overall", 0.5)
    local line = w.tabs.top.jk["line:1"]
    local _, _, _, tint = line:GetVertexColor()
    T.near(line:GetAlpha() * (tint or 1) * w.top:GetAlpha(), 0.5, 1e-6, "the line beside the picked player's mark at 50%")
    ns.MeterDetails.Set("labels.alpha", 0)
    local function alpha(i) return select(4, w.tabs.buttons[i].text:GetTextColor()) end
    T.near(alpha(2), 0, 1e-9, "a resting tab")
    T.near(alpha(1), 1, 1e-9, "the open one keeps the row text's")
end)

T.test("meter details profiles: a look brings where each color comes from and the text shadow", function()
    local PW = require("profiles_world")
    local _, ns = PW.fresh()
    local key = ns.MeterDetails.KEY
    local own = { barColor = "custom", barCustom = { 0.1, 0.2, 0.3 }, spellBars = "bar", shadow = false, ["accent.source"] = "custom",
        ["name.source"] = "custom", ["border.source"] = "custom" }
    ns.mod.db.instances = { [key] = PW.deep(own) }
    ns.Profiles.Copy(PW.id(ns, "Default"), "Raid")
    ns.mod.db.instances[key] = { barColor = "gradient" }
    T.eq(ns.Profiles.Use(PW.id(ns, "Raid")), true)
    local s = PW.db(ns).instances[key]
    for k, v in pairs(own) do T.eq(PW.text(s[k]), PW.text(v), k) end
end)

T.test("meter details settings: Escape puts an older table back as it was, its copies too", function()
    local PW = require("profiles_world")
    local ns = W.load({ rows = W.ROWS })
    ns.Meter.Apply()
    local old = { inherited = true, w = 900, h = 600, header = 18, pad = 9, rowHeight = 30, rowGap = 9, textSize = 19,
        font = "Old", titleFont = "Old", titleSize = 14 }
    ns.mod.db.instances[ns.MeterDetails.KEY] = PW.deep(old)
    ns.Workspace.Open("meters")
    ns.Workspace.SelectTab(6)
    ns.Workspace.Refresh()
    local width
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do if c and c.label and T.label(c) == "Details width" then width = c end end
    end
    local g = width.o.keep()
    width.o.set(1000)
    T.eq(ns.mod.db.instances[ns.MeterDetails.KEY].w, 1000)
    T.isnil(ns.mod.db.instances[ns.MeterDetails.KEY].font, "the first write drops the copies")
    g.undo()
    T.eq(PW.text(ns.mod.db.instances[ns.MeterDetails.KEY]), PW.text(old))
    ns.Workspace.Close()
end)

T.test("meter details settings: with the meters off the sample still wears the saved meter's look", function()
    local ns = W.load({ rows = W.ROWS })
    local key = ns.Meter.Key("main")
    ns.mod.db.instances = { [key] = { schema = ns.Layout.SCHEMA, ["body.color"] = { 0.3, 0.1, 0.1 }, rowHeight = 25 } }
    T.isnil(ns.Meter.Instance("main"), "no meter window is made")
    local world = CreateFrame("Frame", nil, UIParent)
    world:SetSize(2000, 1200)
    ns.WorkspaceMeter.DrawDetails(world, 2000, 1200, 1)
    local v = ns.WorkspaceMeter.DetailView()
    T.rgb(v.p.body.housing.last.well.color, { 0.3, 0.1, 0.1 })
    T.eq(v.table.o.rowHeight, 25)
    T.isnil(ns.mod.db.instances[key].w, "reading saved nothing")
end)

T.test("meter details: a redraw that changes nothing and refills nothing sorts nothing", function()
    local ns, w = open()
    ns.MeterDetails.Refill(true)
    local inst, sort, n = ns.Meter.Instance("main"), table.sort, 0
    table.sort = function(...) n = n + 1; return sort(...) end
    ns.MeterDetails.Changed(inst)
    table.sort = sort
    T.eq(n, 0, "tables sorted")
    T.truthy(w.p.frame:IsShown())
end)
