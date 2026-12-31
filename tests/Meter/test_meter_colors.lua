local stub = require("stub")
local W = require("meter_world")

-- A color and an opacity for each text and line of the damage meter's header and totals, in the Personal Readout and
-- in the strip under the rows (docs/tasks/lane-look-meter.yaml).

local ROWS = {
    { rank = 1, name = "Pinno", class = "ROGUE", amount = 1100, isMine = true },
    { rank = 2, name = "Kael", class = "PRIEST", amount = 900 },
}

local function open(style, o)
    o = o or {}
    o.rows = ROWS
    local ns = W.load(o)
    ns.Meter.Apply()
    ns.Meter.Set("main", "headerStyle", style)
    ns.Workspace.Open("meters")
    ns.Workspace.SelectTab(4)
    stub.RunTimers()
    return ns
end

-- The Appearance page's shown controls by label.
local function page(ns)
    local out = {}
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c and c.label and not (c.o.hidden and c.o.hidden()) then out[T.label(c)] = c end
        end
    end
    return out
end

local function text(ns, fs)
    local r, g, b, a = fs:GetTextColor()
    return fs:IsShown() and ("%s %.2f"):format(ns.Style.ToHex({ r, g, b }), a) or "off"
end

local function line(ns, v, key)
    local t = v and v.jk[key]
    if not (t and t:IsShown()) then return "off" end
    local r, g, b = t:GetVertexColor()
    return ("%s %.2f %dpx"):format(ns.Style.ToHex({ r, g, b }), v.last[t].alpha, v.last[t].h)
end

-- What panel p draws of each piece.
local function pieces(ns, p)
    local out = { title = text(ns, p.title), fight = text(ns, p.fightButton.text), clock = text(ns, p.fightButton.clock),
        headLine = line(ns, p.ruleView, "rule"),
        name = text(ns, p.rows[1].name), value = text(ns, p.rows[1].value) }
    if p.readout then
        local r = p.readout
        out.total, out.totalLabel, out.share, out.shareLabel = text(ns, r.amount), text(ns, r.caption), text(ns, r.share),
            text(ns, r.shareCaption)
        out.line = line(ns, r.view, "separator")
    end
    if p.totals then
        local t = p.totals
        out.stripTotal, out.stripLabel, out.stripShare, out.stripShareLabel = text(ns, t.amount), text(ns, t.label), text(ns, t.share),
            text(ns, t.shareLabel)
        out.stripLine = line(ns, t.view, "rule")
    end
    return out
end

-- The live window's pieces, then the preview's.
local function read(ns) return { pieces(ns, ns.Meter.Panel("main")), pieces(ns, ns.WorkspaceMeter.Specimen()) } end

-- The pieces that changed between two readings.
local function changes(a, b)
    local out = {}
    for k, v in pairs(b) do if a[k] ~= v then out[#out + 1] = k .. " " .. tostring(a[k]) .. " > " .. v end end
    table.sort(out)
    return table.concat(out, ", ")
end

-- CLASS in a wanted text is the player's class color, WORDS that color as it reads as words.
local function worded(ns, want) return (want:gsub("CLASS", ns.Style.ToHex(ns.Style.Accent())):gsub("WORDS", ns.Style.ToHex(ns.Style.AccentWords()))) end

local READOUT = {
    value = "#E5D6B9 1.00", title = "#E5D6B9 1.00", fight = "#AAAAAA 1.00",
    totalLabel = "WORDS 1.00", total = "#E5D6B9 1.00", shareLabel = "#A5B3B6 1.00", share = "#E5D6B9 1.00",
    line = "CLASS 0.58 2px",
}

T.test("meter colors: untouched, the readout draws its shipped colors, at any scale", function()
    local ns = open("readout")
    local p = ns.Meter.Panel("main")
    for _, scale in ipairs({ 1, 0.6, 1.5 }) do
        p.frame:SetScale(scale)
        ns.Meter.Redraw("main")
        local now = pieces(ns, p)
        for k, want in pairs(READOUT) do T.eq(now[k], worded(ns, want), k .. " at " .. scale) end
        T.eq(p.o.lead, math.floor(ns.Meter.ReadoutGeometry(ns.Meter.DEFAULTS).height * ns.Layout.Scale(p.frame) + 0.5), "its room at " .. scale)
    end
    local st = ns.Meter.Instance("main").store
    for k in pairs(ns.Meter.DEFAULTS) do
        if k:find("^readout") then T.isnil(rawget(st, k), k .. " is not saved") end
    end
end)

-- Each control, the value put in, and what alone changes to what.
local CASES = {
    readout = {
        { "Value text color", { 1, 0, 0 }, "value #E5D6B9 1.00 > #FF0000 1.00" },
        { "Title color", { 1, 0, 0 }, "title #E5D6B9 1.00 > #FF0000 1.00" },
        { "Current / Overall color", { 1, 0, 0 }, "fight #AAAAAA 1.00 > #FF0000 1.00" },
        { "Current / Overall opacity", 40, "fight #AAAAAA 1.00 > #AAAAAA 0.40" },
        { "Header line color", { 1, 0, 0 }, "headLine #3B454A 1.00 1px > #FF0000 1.00 1px" },
        { "Header line opacity", 40, "headLine #3B454A 1.00 1px > #3B454A 0.40 1px" },
        { "Header line size", 3, "headLine #3B454A 1.00 1px > #3B454A 1.00 3px" },
        { "Your total label color", { 1, 0, 0 }, "totalLabel WORDS 1.00 > #FF0000 1.00" },
        { "Your total label opacity", 40, "totalLabel WORDS 1.00 > WORDS 0.40" },
        { "Your total value color", { 1, 0, 0 }, "total #E5D6B9 1.00 > #FF0000 1.00" },
        { "Your total value opacity", 40, "total #E5D6B9 1.00 > #E5D6B9 0.40" },
        { "Group share label color", { 1, 0, 0 }, "shareLabel #A5B3B6 1.00 > #FF0000 1.00" },
        { "Group share label opacity", 40, "shareLabel #A5B3B6 1.00 > #A5B3B6 0.40" },
        { "Group share value color", { 1, 0, 0 }, "share #E5D6B9 1.00 > #FF0000 1.00" },
        { "Group share value opacity", 40, "share #E5D6B9 1.00 > #E5D6B9 0.40" },
        { "Line under totals", false, "line CLASS 0.58 2px > off" },
        { "Line under totals color", { 1, 0, 0 }, "line CLASS 0.58 2px > #FF0000 0.58 2px" },
        { "Line under totals opacity", 90, "line CLASS 0.58 2px > CLASS 0.90 2px" },
        { "Line under totals size", 1, "line CLASS 0.58 2px > CLASS 0.58 1px" },
        { "Line under totals size", 5, "line CLASS 0.58 2px > CLASS 0.58 5px" },
    },
    totals = {
        { "Totals label color", { 1, 0, 0 }, "stripLabel #C8B291 1.00 > #FF0000 1.00, stripShareLabel #C8B291 1.00 > #FF0000 1.00" },
        { "Totals value color", { 1, 0, 0 }, "stripShare #EFE1C2 1.00 > #FF0000 1.00, stripTotal #EFE1C2 1.00 > #FF0000 1.00" },
        { "Line over totals color", { 1, 0, 0 }, "stripLine #3B454A 1.00 1px > #FF0000 1.00 1px" },
    },
}

for _, style in ipairs({ "readout", "totals" }) do
    T.test("meter colors: with the " .. style .. " shown, each control changes its own piece alone, live and in the preview, and"
        .. " its reset puts it back", function()
        local ns = open(style)
        for _, case in ipairs(CASES[style]) do
            local label, value, want = case[1], case[2], worded(ns, case[3])
            local c, was = page(ns)[label], read(ns)
            T.truthy(c, label .. " is on the page")
            T.truthy(c.o.reset.isDefault(), label .. ": untouched")
            ns.Controls.Set(c, value)
            stub.RunTimers()
            local now = read(ns)
            T.eq(changes(was[1], now[1]), want, label .. ", live")
            T.eq(changes(was[2], now[2]), want, label .. ", in the preview")
            c = page(ns)[label]
            T.falsy(c.o.reset.isDefault(), label .. ": its reset shows")
            c.o.reset.run()
            stub.RunTimers()
            T.eq(changes(was[1], read(ns)[1]), "", label .. ": reset")
        end
    end)
end

T.test("meter colors: a thicker line under the totals pushes the rows down by what it has over 2 px", function()
    local ns = open("readout")
    local p = ns.Meter.Panel("main")
    local was = p.o.lead
    for size, more in pairs({ [0] = 0, [1] = 0, [2] = 0, [8] = 6 }) do
        ns.Meter.Set("main", "readoutLine.size", size)
        T.eq(p.o.lead, was + more, size .. " px")
    end
    ns.Meter.Set("main", "readoutLine.on", false)
    T.eq(p.o.lead, was, "off")
end)

T.test("meter colors: a header style shows its own totals rows, and none of the other's", function()
    local ns = open("readout")
    local ONLY = { readout = { "Your total label color", "Group share value opacity", "Line under totals size" },
        totals = { "Totals label color", "Totals values", "Line over totals size" } }
    for _, style in ipairs({ "totals", "band", "readout" }) do
        ns.Meter.Set("main", "headerStyle", style)
        ns.Workspace.Refresh()
        local c = page(ns)
        for of, labels in pairs(ONLY) do
            for _, l in ipairs(labels) do T.eq(c[l] ~= nil, of == style, l .. " with " .. style) end
        end
    end
end)

T.test("meter colors: each meter window has its own", function()
    local ns = open("readout", { windows = { { id = "main", kind = "meter" }, { id = "w1", kind = "meter" } } })
    ns.Meter.Set("w1", "headerStyle", "readout")
    ns.WorkspaceMeter.selected = "w1"
    ns.Workspace.Refresh()
    ns.Controls.Set(page(ns)["Your total label color"], { 1, 0, 0 })
    ns.Controls.Set(page(ns)["Line under totals color"], { 0, 1, 0 })
    stub.RunTimers()
    local main, own = pieces(ns, ns.Meter.Panel("main")), pieces(ns, ns.Meter.Panel("w1"))
    T.eq(main.totalLabel .. ", " .. main.line, worded(ns, READOUT.totalLabel .. ", " .. READOUT.line))
    T.eq(own.totalLabel .. ", " .. own.line, "#FF0000 1.00, #00FF00 0.58 2px")
end)

T.test("meter colors: YOUR TOTAL and the line under it start in the player's class color, live and in the preview", function()
    local ns = open("readout")
    rawset(_G, "UnitClass", function() return "Rogue", "ROGUE" end)
    for _, c in ipairs({ { 1, 0.96, 0.41 }, { 0, 0.44, 0.87 } }) do
        ns.API.ClassColor = function() return c[1], c[2], c[3] end
        ns.Meter.Redraw("main")
        ns.Workspace.Refresh()
        stub.RunTimers()
        for i, p in ipairs(read(ns)) do
            T.eq(p.totalLabel, ns.Style.ToHex(ns.Style.Readable(c, ns.Style.HeaderGrounds(ns.Style.COMIC.panel))) .. " 1.00", "the label, as it reads, " .. i)
            T.eq(p.line, ns.Style.ToHex(c) .. " 0.58 2px", "the line, " .. i)
        end
    end
end)
