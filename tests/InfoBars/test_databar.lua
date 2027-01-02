local stub = require("stub")
local L = require("databar_parity")
local A = require("angled")

-- PenUltimate UI on Daylight UI's data bar (PenUltimateUI/InfoBars/DataBar.lua, WorkspaceDataBar.lua; docs/tasks/databar-page.yaml): the line's form, thickness,
-- color and opacity, the length, the place, and Daylight UI's line back when PenUltimate UI or the bar is off or a plugin claims it.

local LINE = "Line and border"

local function clean() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function own(w, key, v)
    T.truthy(w.ns.Daylight.SetOwn("databar." .. key, v), "the write of " .. key)
    stub.RunTimers()
end

local function theirs(w, key, v)
    w.DUI:Set("InfoPanel", "databar." .. key, v)
    stub.RunTimers()
end

local slant

-- Gives a mover's frame the center its anchor puts it at, which the fake game does not work out.
local function placed(f)
    function f:GetCenter()
        local _, _, at, x, y = self:GetPoint(1)
        local wide, high, half = UIParent:GetWidth(), UIParent:GetHeight(), self:GetHeight() / 2
        return wide / 2 + x, at == "BOTTOM" and y + half or at == "TOP" and high + y - half or high / 2 + y
    end
    return f
end

-- A table's whole content as text.
local function whole(t)
    if type(t) ~= "table" then return tostring(t) end
    local keys, out = {}, {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. whole(t[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

local function control(w, label)
    for _, e in ipairs(w:controls()) do if e.label == label then return e.c.o end end
end

-- Types text into the number box of the control named label, then sends it key: "OnEnterPressed", "OnEscapePressed" or nil to go on
-- typing. Settings stay open.
local function typing(w, label, text, key)
    w.ns.Workspace.Escape = function() end
    local c
    for _, e in ipairs(w:controls()) do if e.label == label then c = e.c end end
    if not c.typing then c.field:SetFocus() end
    c.field:SetText(text)
    c.field:GetScript("OnTextChanged")(c.field, true)
    if key then c.field:GetScript(key)(c.field) end
    stub.RunTimers()
    return c
end

local function daylightLine(w, what)
    T.eq(slant(w), nil, what .. ": no slanted line")
    T.truthy(w.bar.line:IsShown(), what .. ": Daylight UI's line shows")
    T.near(w.bar.line:GetHeight(), w.DUI.Pixel.Px(w.bar.body, w.bar.LINE_PX), 1e-6, what .. ": as thick as it draws it")
end

local function saved(w, key) return w.DUI:Get("InfoPanel", "databar." .. key) end

-- The slanted line on the live bar in the bar's units from its top left, y up: where the run starts and ends and each tip, or nil.
slant = function(w)
    local o = w.ns.DataBar.Live() and w.ns.DataBar.Live().own
    if not (o and o.run:IsShown()) then return nil end
    local wide, high = w.bar.frame:GetWidth(), w.bar.frame:GetHeight()
    local _, _, _, x, y = o.run:GetPoint(1)
    local out = { from = wide / 2 + x - o.run:GetWidth() / 2, to = wide / 2 + x + o.run:GetWidth() / 2, y = y - high / 2, own = o }
    for _, k in ipairs({ "left", "right" }) do
        if o[k]:IsShown() then
            local tip = A.Read(o[k])[k == "left" and "low" or "high"]
            out[k] = { x = wide / 2 + tip[1], y = tip[2] - high / 2 }
        end
    end
    return out
end

T.test("data bar: with nothing changed the line is Daylight UI's, as thick as it draws it", function()
    local w = L.load()
    T.truthy(w.bar.line:IsShown())
    T.near(w.bar.line:GetHeight(), w.DUI.Pixel.Px(w.bar.body, w.bar.LINE_PX), 1e-6)
    T.eq(slant(w), nil, "no slanted line")
    T.eq(w.bar.frame:GetWidth(), math.floor(UIParent:GetWidth() * 0.6), "Daylight UI's own width")
    clean()
end)

T.test("data bar: the thickness is drawn as set in both forms, and none hides the line", function()
    local w = L.load()
    own(w, "lineSize", 7)
    T.near(w.bar.line:GetHeight(), w.DUI.Pixel.Px(w.bar.body, 7), 1e-6)
    theirs(w, "height", 30)
    T.near(w.bar.line:GetHeight(), w.DUI.Pixel.Px(w.bar.body, 7), 1e-6, "after Daylight UI lays the bar again")
    own(w, "lineForm", "slanted")
    T.falsy(w.bar.line:IsShown(), "one line at a time")
    T.near(slant(w).own.run:GetHeight(), w.DUI.Pixel.Px(w.bar.body, 7), 1e-6)
    theirs(w, "height", 24)
    T.falsy(w.bar.line:IsShown(), "after Daylight UI lays the bar again")
    own(w, "lineSize", 0)
    T.eq(slant(w), nil)
    own(w, "lineForm", "daylight")
    T.falsy(w.bar.line:IsShown())
    clean()
end)

T.test("data bar: Daylight UI's accent line switch is the switch of both forms", function()
    local w = L.load()
    own(w, "lineForm", "slanted")
    theirs(w, "line", false)
    T.eq(slant(w), nil)
    theirs(w, "line", true)
    T.truthy(slant(w))
    clean()
end)

-- How far point x, y stands sideways from the bar's end line at side, which goes from its top corner to its bottom one.
local function off(w, side, p, cut)
    local wide, high = w.bar.frame:GetWidth(), w.bar.frame:GetHeight()
    local at = side == "left" and -p.y * cut / high or wide + p.y * cut / high
    return p.x - at
end

T.test("data bar: the slanted line follows the left end down and goes on up in line with the right end", function()
    local w = L.load()
    own(w, "lineForm", "slanted")
    local s = slant(w)
    T.near(s.from, 0, 1e-6, "the run starts at the bar's corner")
    T.near(s.to, w.bar.frame:GetWidth(), 1e-6)
    T.near(s.left.y - s.y, -12, 1e-6, "the left tip is down")
    T.near(s.right.y - s.y, 12, 1e-6, "the right tip is up")

    -- Half the thickness in from the end line, measured across it, as the border's line is.

    local half = w.DUI.Pixel.Px(w.bar.body, 3) / 2 * math.sqrt(1 + 0.25)
    T.near(off(w, "left", s.left, 12), half, 1e-6)
    T.near(off(w, "right", s.right, 12), -half, 1e-6)

    -- Every form of both ends: each bend lies half the thickness inside its end line, the right one on that line's way up.

    local high = w.bar.frame:GetHeight()
    local ends = { { true, false }, { true, true }, { false, false } }
    for _, l in ipairs(ends) do
        for _, r in ipairs(ends) do
            theirs(w, "angled", l[1])
            theirs(w, "flipLeft", l[2])
            theirs(w, "angledRight", r[1])
            theirs(w, "flipRight", r[2])
            s = slant(w)
            local what = ("left %s %s, right %s %s"):format(tostring(l[1]), tostring(l[2]), tostring(r[1]), tostring(r[2]))
            local function lies(tip, on, flipped, side)
                local lean = on and (flipped and -12 or 12) / high or 0
                local corner = flipped and 12 or 0
                local x = side == "left" and corner - tip.y * lean or w.bar.frame:GetWidth() - corner + tip.y * lean
                local inside = w.DUI.Pixel.Px(w.bar.body, 3) / 2 * math.sqrt(1 + lean * lean)
                T.near(tip.x - x, side == "left" and inside or -inside, 1e-6, what .. ": the " .. side .. " bend")
            end
            lies(s.left, l[1], l[2], "left")
            lies(s.right, r[1], r[2], "right")
        end
    end
    clean()
end)

T.test("data bar: the slanted line's color, opacity and end length are the player's", function()
    local w = L.load()
    own(w, "lineForm", "slanted")
    local o = slant(w).own
    local pair = w.ns.Style.MaterialPair("class", "SHAMAN")
    for i = 1, 3 do
        T.near(({ o.left:GetVertexColor() })[i], pair[1][i], 1e-6, "the class pair's start")
        T.near(({ o.right:GetVertexColor() })[i], pair[2][i], 1e-6, "and its end")
    end
    own(w, "lineColor", { 0.2, 0.4, 0.6 })
    own(w, "lineSource", "custom")
    own(w, "lineAlpha", 0.5)
    local r, g, b, a = o.left:GetVertexColor()
    T.eq(("%.2f %.2f %.2f %.2f"):format(r, g, b, a), "0.20 0.40 0.60 0.50")
    own(w, "lineSlant", 30)
    T.near(slant(w).right.y - slant(w).y, 30, 1e-6)
    own(w, "lineSlant", 0)
    T.falsy(o.left:IsShown() or o.right:IsShown(), "a straight line")
    T.truthy(o.run:IsShown())
    clean()
end)

T.test("data bar: as wide as the screen, both ends of the slanted line stay on it", function()
    local w = L.load()
    own(w, "lineForm", "slanted")
    theirs(w, "widthPct", 100)
    local s = slant(w)
    T.truthy(s.right.x <= UIParent:GetWidth(), "right tip at " .. s.right.x)
    T.truthy(s.right.x > UIParent:GetWidth() - 5, "and near the edge")
    theirs(w, "angled", false)
    s = slant(w)
    T.truthy(s.left.x >= 0, "left tip at " .. s.left.x)
    clean()
end)

T.test("data bar: the length is Daylight UI's width, 30 to 100 percent, reset and canceled as its other settings", function()
    local w = L.load()
    w:put("databar", "Bar", "Data bar width", 45)
    T.eq(w.bar.frame:GetWidth(), math.floor(UIParent:GetWidth() * 0.45))
    T.eq(saved(w, "widthPct"), 45)
    local o = control(w, "Data bar width")
    local row = w.ns.Daylight.SettingInfo("InfoPanel", "databar.widthPct")
    T.eq(row.min .. " " .. row.max, "30 100")
    local kept = o.keep()
    o.set(100)
    stub.RunTimers()
    T.eq(w.bar.frame:GetWidth(), math.floor(UIParent:GetWidth()))
    T.truthy(kept.undo())
    stub.RunTimers()
    T.eq(saved(w, "widthPct"), 45)
    o.reset.run()
    stub.RunTimers()
    T.eq(saved(w, "widthPct"), 60)
    T.eq(w.ns.DEFAULTS.databar.length, nil, "PenUltimate UI has no length of its own")
    clean()
end)

T.test("data bar: Daylight UI's own width is in place through each layout, and a plugin's override leaves it as saved", function()
    local w = L.load()
    local db = w.DUI:GetModule("InfoPanel").db.databar
    own(w, "lineForm", "slanted")
    local other, seen, handle = w.DUI.API.For("Neon"), {}, nil
    other.On("FramePlaced", function(key)
        if key == "infopanel.databar" then seen[#seen + 1] = db.widthPct end
    end)
    for _, on in ipairs({ true, false }) do
        w.ns.Daylight.SetOwn("enabled", on)
        stub.RunTimers()
        handle = other.Override("InfoPanel", "databar.widthPct", 80)
        stub.RunTimers()
        T.eq(w.bar.frame:GetWidth(), math.floor(UIParent:GetWidth() * 0.8))
        w.DUI.Movers.Apply("infopanel.databar")
        w.DUI.API.Off(handle)
        stub.RunTimers()
        T.eq(saved(w, "widthPct"), 60, "PenUltimate UI " .. (on and "on" or "off"))
        T.eq(w.bar.frame:GetWidth(), math.floor(UIParent:GetWidth() * 0.6))
    end

    -- Typed over the plugin's width and canceled: the player's own is saved again, not the plugin's.

    w:open("databar", "Bar")
    local o = control(w, "Data bar width")
    for _, typed in ipairs({ false, 45 }) do
        handle = other.Override("InfoPanel", "databar.widthPct", 80)
        stub.RunTimers()
        local kept = o.keep()
        if typed then o.set(typed) end
        stub.RunTimers()
        T.truthy(kept.undo())
        stub.RunTimers()
        if not typed then T.eq(saved(w, "widthPct"), 80, "with nothing typed the plugin still holds it") end
        w.DUI.API.Off(handle)
        stub.RunTimers()
        T.eq(saved(w, "widthPct"), 60)
    end
    T.truthy(#seen > 0, "the plugin heard the bar placed")
    for _, v in ipairs(seen) do T.truthy(v == 60 or v == 80 or v == 45, "it read " .. tostring(v)) end
    clean()
end)

T.test("data bar: a size that cannot be read leaves Daylight UI's line as it is", function()
    local w = L.load()
    local f = w.bar.frame
    local real = f.GetWidth
    for what, v in pairs({ ["a secret one"] = stub.Secret(900), ["a missing one"] = false }) do
        own(w, "lineForm", "daylight")
        f.GetWidth = function() return v or nil end
        stub.EnterCombat()
        own(w, "lineForm", "slanted")
        daylightLine(w, what)
        f.GetWidth = real
        stub.LeaveCombat()
        stub.RunTimers()
        T.truthy(slant(w), what .. ": drawn as the fight ends")

        -- With the slanted line up, one that can no longer be read brings Daylight UI's back.

        f.GetWidth = function() return v or nil end
        w.ns.DataBar.Apply()
        daylightLine(w, what .. ", later")
        f.GetWidth = real
    end
    clean()
end)

T.test("data bar: the line stands with the windows off, and goes back whole with the bar off", function()
    local w = L.load()
    own(w, "lineForm", "slanted")
    own(w, "lineSize", 8)
    w.ns.Daylight.SetOwn("windows.enabled", false)
    stub.RunTimers()
    T.truthy(slant(w), "with the windows off")
    theirs(w, "enabled", false)
    daylightLine(w, "the bar off")
    theirs(w, "enabled", true)
    T.truthy(slant(w), "the bar on again")
    clean()
end)

local function rgba(t)
    local r, g, b, a = t:GetVertexColor()
    return ("%.2f %.2f %.2f %.2f"):format(r, g, b, a)
end

T.test("data bar: Daylight UI's line takes a color and an opacity, and has its own again after a reset", function()
    local w = L.load()
    local line = w.bar.line
    local before = rgba(line)
    w:open("databar", LINE)
    local border = w.ns.Windows.Values().border
    T.eq(control(w, "Data bar line opacity").get(), math.floor(border.alpha * 100 + 0.5), "the slider shows what is drawn")

    own(w, "lineSource", "custom")
    own(w, "lineColor", { 0.2, 0.4, 0.6 })
    T.eq(rgba(line), "0.20 0.40 0.60 1.00")
    own(w, "lineAlpha", 0.25)
    theirs(w, "height", 30)
    T.eq(rgba(line), "0.20 0.40 0.60 0.25", "after Daylight UI lays the bar again")
    w.ns.Daylight.SetOwn("windows.borderAlpha", 0.4)
    stub.RunTimers()
    T.eq(rgba(line), "0.20 0.40 0.60 0.25", "after the windows color it again")
    w.ns.Daylight.SetOwn("windows.enabled", false)
    stub.RunTimers()
    T.eq(rgba(line), "0.20 0.40 0.60 0.25", "with the windows off")
    w.ns.Daylight.SetOwn("windows.enabled", true)
    w.ns.Daylight.SetOwn("windows.borderAlpha", w.ns.DEFAULTS.windows.borderAlpha)
    stub.RunTimers()

    own(w, "lineSource", "auto")
    local c = border.color
    T.eq(rgba(line), ("%.2f %.2f %.2f 0.25"):format(c[1], c[2], c[3]), "the opacity alone keeps the color")
    own(w, "lineAlpha", -1)
    T.eq(rgba(line), before)
    w.ns.Daylight.SetOwn("windows.enabled", false)
    stub.RunTimers()
    own(w, "lineSource", "class")
    own(w, "lineSource", "auto")
    local r, g, b = w.DUI.Style.Accent()
    if not w.DUI.Style.AccentPair() then T.eq(rgba(line), ("%.2f %.2f %.2f 0.55"):format(r, g, b), "Daylight UI's accent") end
    T.near(select(4, line:GetVertexColor()), w.bar.LINE_ALPHA, 1e-6)
    clean()
end)

T.test("data bar: a plugin that claims the line keeps it, and the sample and the page say the same", function()
    for _, part in ipairs({ "line", "dataBar" }) do
        local w = L.load()
        w:open("databar", LINE)
        own(w, "lineForm", "slanted")
        own(w, "lineSource", "custom")
        own(w, "lineColor", { 0.2, 0.4, 0.6 })
        w.DUI.API.For("Neon").Paint("infopanel", function(_, parts)
            local line = parts.dataBar.line
            line:SetHeight(8)
            line:SetVertexColor(1, 0, 0, 1)
            line:Show()
        end, { owns = { part } })
        stub.RunTimers()
        w.DUI.Movers.Apply("infopanel.databar")
        own(w, "lineSize", 5)
        T.eq(slant(w), nil, part)
        T.truthy(w.bar.line:IsShown())
        T.eq(w.bar.line:GetHeight(), 8, part)
        if part == "line" then T.eq(rgba(w.bar.line), "1.00 0.00 0.00 1.00") end
        local d = w.ns.WorkspaceDataBarPreview.Bar()
        T.falsy(d.own and d.own.run:IsShown(), "no slanted line on the sample")
        T.truthy(d.line:IsShown())
        for _, label in ipairs({ "Data bar accent line", "Data bar line form", "Data bar line thickness", "Data bar line color", "Data bar line opacity", "Slanted end length" }) do
            local o = control(w, label)
            T.truthy(o.disabled(), label .. " rests")
            T.eq(o.reason(), "Another addon draws this line.")
        end
        clean()
    end
end)

T.test("data bar: at the screen's top and bottom the ends reach no further than its edge, and the setting stays", function()
    local w = L.load()
    placed(w.bar.frame)
    own(w, "lineForm", "slanted")
    own(w, "lineSlant", 40)
    theirs(w, "height", 18)
    local M, U = w.DUI.Movers, UIParent:GetHeight()
    local f = w.bar.frame
    local function tips()
        w.ns.DataBar.Apply()
        local s = slant(w)
        local _, y = f:GetCenter()
        return y + 9 + s.left.y, y + 9 + s.right.y
    end
    local down, up = tips()
    T.truthy(down >= 0 and down < 3, "at home the left tip stands at the bottom edge: " .. down)
    T.near(up, 18 + 40 - w.DUI.Pixel.Px(w.bar.body, 3) / 2, 1, "and the right one reaches as set")
    M.SetExact("infopanel.databar", 0, U / 2 - 9)
    down, up = tips()
    T.truthy(up <= U and up > U - 3, "at the top the right tip stands at the edge: " .. U - up)
    T.near(down, U - 40 - w.DUI.Pixel.Px(w.bar.body, 3) / 2, 1)
    T.eq(w.ns.Get("databar.lineSlant"), 40)
    clean()
end)

T.test("data bar: an angle picked in a fight waits with the bar it is on", function()
    local w = L.load()
    own(w, "lineForm", "slanted")
    local x = slant(w).left.x
    stub.EnterCombat()
    w.DUI:Set("InfoPanel", "databar.cut", 24)
    own(w, "lineAlpha", 0.4)
    T.near(slant(w).left.x, x, 1e-6, "on the bar as it stands")
    stub.LeaveCombat()
    stub.RunTimers()
    T.truthy(math.abs(slant(w).left.x - x) > 1, "with the bar after the fight")
    clean()
end)

T.test("data bar: PenUltimate UI off and on again makes no new pieces", function()
    local w = L.load()
    own(w, "lineForm", "slanted")
    local piece = slant(w).own
    for _ = 1, 3 do
        w.ns.Daylight.SetOwn("enabled", false)
        stub.RunTimers()
        daylightLine(w, "off")
        w.ns.Daylight.SetOwn("enabled", true)
        stub.RunTimers()
        T.eq(slant(w).own, piece)
    end
    clean()
end)

T.test("data bar: opening each section of the page changes no saved setting of Daylight UI's", function()
    local w = L.load()
    placed(w.bar.frame)
    local general = w.DUI.DB.General()
    general.frameLocks, general.frameGroups = nil, nil
    local function all() return whole(general) .. whole(w.DUI.DB.Positions()) .. whole(w.DUI:GetModule("InfoPanel").db) end
    local before = all()
    for _, tab in ipairs({ "Bar", LINE, "Slots", "Box", "Fade" }) do
        w:open("databar", tab)
        stub.RunTimers()
        for _, e in ipairs(w:controls()) do
            if e.c.o.disabled then e.c.o.disabled() end
            if e.c.o.keep then e.c.o.keep() end
        end
        T.truthy(all() == before, tab .. ": a setting was written")
    end
    clean()
end)

T.test("data bar: in a fight the line changes at once and the length waits, the line on the bar as it is", function()
    local w = L.load()
    own(w, "lineForm", "slanted")
    local wide = w.bar.frame:GetWidth()
    stub.EnterCombat()
    own(w, "lineAlpha", 0.3)
    T.near(select(4, slant(w).own.left:GetVertexColor()), 0.3, 1e-6)
    theirs(w, "widthPct", 40)
    T.eq(w.bar.frame:GetWidth(), wide)
    T.near(slant(w).to - slant(w).from, wide, 1e-6)
    stub.LeaveCombat()
    stub.RunTimers()
    T.eq(w.bar.frame:GetWidth(), math.floor(UIParent:GetWidth() * 0.4))
    T.near(slant(w).to - slant(w).from, w.bar.frame:GetWidth(), 1e-6)
    clean()
end)

T.test("data bar: PenUltimate UI off gives Daylight UI's line back at once in a fight", function()
    local w = L.load()
    own(w, "lineForm", "slanted")
    own(w, "lineSize", 8)
    stub.EnterCombat()
    T.truthy(w.ns.Daylight.SetOwn("enabled", false))
    daylightLine(w, "off")
    T.truthy(w.ns.Daylight.SetOwn("enabled", true))
    T.truthy(slant(w), "and PenUltimate UI's again")
    stub.LeaveCombat()
    stub.RunTimers()
    T.truthy(slant(w))
    clean()
end)

T.test("data bar: X and Y move the bar and its group as unlock mode's editor once the number is entered, Reset the bar alone", function()
    local w = L.load()
    local M, KEY = w.DUI.Movers, "infopanel.databar"
    placed(w.bar.frame)
    local mate = placed(CreateFrame("Frame", nil, UIParent))
    mate:SetSize(100, 40)
    M.Register(mate, "demo", "Demo", { "CENTER", nil, "CENTER", 50, 60 })
    M.SetExact(KEY, 0, -500)
    local pos = w.DUI.DB.Positions()
    M.ToggleInGroup(KEY, "demo")

    w:open("databar", "Bar")
    typing(w, "Data bar X", "12")
    typing(w, "Data bar X", "120")
    T.near(select(1, M.Position(KEY)), 120, 1, "the bar follows the typing")
    T.near(select(1, M.Position("demo")), 50, 1, "its group waits for the number")
    T.eq(whole(pos.demo) .. whole(pos[KEY]), "nil" .. whole({ 0, -500 }), "and nothing is saved")
    typing(w, "Data bar X", "120", "OnEscapePressed")
    T.near(select(1, M.Position(KEY)), 0, 1)
    T.eq(whole(pos.demo) .. whole(pos[KEY]), "nil" .. whole({ 0, -500 }), "nor after Escape")

    typing(w, "Data bar X", "120", "OnEnterPressed")
    typing(w, "Data bar Y", "-300", "OnEnterPressed")
    T.near(pos[KEY][1], 120, 1)
    T.near(pos[KEY][2], -300, 1)
    T.near(select(1, M.Position("demo")), 170, 1, "the rest of the group")
    T.near(select(2, M.Position("demo")), 260, 1)
    for _, row in ipairs(w.ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do if c and c.text and c.text:GetText() == "Reset position" then c.o.run() end end
    end
    T.eq(pos[KEY], nil)
    T.near(select(1, M.Position("demo")), 170, 1, "the rest stays")

    M.SetLocked(KEY, true)
    T.truthy(control(w, "Data bar X").disabled())
    T.falsy(w.ns.Daylight.Mover.SetExact(KEY, 5, 5) or w.ns.Daylight.Mover.Reset(KEY))
    clean()
end)

T.test("data bar: the border's switch is here, rests while Windows is off, and the bar's own switch is in the header", function()
    local w = L.load()
    w:put("databar", LINE, "Data bar border", true)
    T.eq(w.ns.Get("windows.dataBarBorder"), true, "its setting keeps its key")
    w.ns.Daylight.SetOwn("windows.otherOn", false)
    stub.RunTimers()
    local rests
    for _, e in ipairs(w:controls()) do if e.label == "Data bar border" then rests = e.c.o.disabled() end end
    T.truthy(rests)
    theirs(w, "enabled", false)
    T.truthy(w:note():find("data bar is off"), w:note())
    clean()
end)

T.test("data bar: Escape after X or Y leaves the bags grouped with the bar where Daylight UI's bags keep them", function()
    for _, spot in ipairs({ false, { 300, 700, at = "TOPLEFT" } }) do
        local w = L.load({ bags = true })
        local M, KEY = w.DUI.Movers, "infopanel.databar"
        placed(w.bar.frame)
        w.DUI:Set("Bags", "position", spot or nil)
        stub.RunTimers()
        local e = M.Get("bags.bag")
        placed(e.frame)
        M.ToggleInGroup(KEY, "bags.bag")
        w:open("databar", "Bar")
        local function kept() return whole(w.DUI:Get("Bags", "position")) .. whole(w.DUI.DB.Positions()) end
        local before = kept()
        for _, label in ipairs({ "Data bar X", "Data bar Y" }) do
            typing(w, label, "-120", "OnEscapePressed")
            T.eq(kept(), before, label)
        end
        typing(w, "Data bar X", "-120", "OnEnterPressed")
        T.truthy(whole(w.DUI:Get("Bags", "position")) ~= whole(spot or nil), "an entered number moves the bags")
        clean()
    end
end)

T.test("data bar: a profile changed while X is typed keeps its own places, on Escape and on Enter", function()
    for _, key in ipairs({ "OnEscapePressed", "OnEnterPressed" }) do
        local w = L.load()
        local M, KEY, DB = w.DUI.Movers, "infopanel.databar", w.DUI.DB
        placed(w.bar.frame)
        local mate = placed(CreateFrame("Frame", nil, UIParent))
        M.Register(mate, "demo", "Demo", { "CENTER", nil, "CENTER", 50, 60 })
        M.SetExact(KEY, 0, -500)
        M.ToggleInGroup(KEY, "demo")
        w:open("databar", "Bar")
        local c = typing(w, "Data bar X", "120")
        local new, old = { [KEY] = { 200, -400 }, demo = { 320, 60 } }, DB.Positions()
        local before, was = whole(new), whole(old)
        local db = {}
        for k, v in pairs(w.ns.mod.db) do db[k] = v end
        w.ns.mod.db, DB.Positions = db, function() return new end
        M.ApplyAll()
        c.field:GetScript(key)(c.field)
        stub.RunTimers()
        T.eq(whole(new), before, key)
        T.eq(whole(old), was, key .. ": the one left")
        T.near(select(1, M.Position(KEY)), 200, 1, key)
        clean()
    end
end)

T.test("data bar: an X typed as a fight starts is entered when it ends, with the group", function()
    local w = L.load()
    local M, KEY = w.DUI.Movers, "infopanel.databar"
    placed(w.bar.frame)
    local mate = placed(CreateFrame("Frame", nil, UIParent))
    M.Register(mate, "demo", "Demo", { "CENTER", nil, "CENTER", 50, 60 })
    M.SetExact(KEY, 0, -500)
    M.ToggleInGroup(KEY, "demo")
    w:open("databar", "Bar")
    local c = typing(w, "Data bar X", "120")
    stub.EnterCombat()
    c.field:GetScript("OnEnterPressed")(c.field)
    T.near(w.DUI.DB.Positions()[KEY][1], 0, 1, "nothing is moved in the fight")
    stub.LeaveCombat()
    stub.RunTimers()
    T.near(w.DUI.DB.Positions()[KEY][1], 120, 1)
    T.near(select(1, M.Position("demo")), 170, 1)
    clean()
end)

T.test("data bar: the automatic line takes the new look's color as the windows go off and on, at the picked opacity", function()
    for _, switch in ipairs({ "windows.enabled", "windows.otherOn" }) do
        local w = L.load()
        w.ns.Daylight.SetOwn("windows.borderSource", "custom")
        w.ns.Daylight.SetOwn("windows.borderColor", { 1, 0, 0 })
        own(w, "lineAlpha", 0.33)
        local c = w.ns.Windows.Values().border.color
        local dressed = ("%.2f %.2f %.2f 0.33"):format(c[1], c[2], c[3])
        T.eq(rgba(w.bar.line), dressed)
        w.ns.Daylight.SetOwn(switch, false)
        stub.RunTimers()
        local r, g, b = w.DUI.Style.Accent()
        T.eq(rgba(w.bar.line), w.DUI.Style.AccentPair() and "1.00 1.00 1.00 0.33" or ("%.2f %.2f %.2f 0.33"):format(r, g, b), switch .. " off")
        w.ns.Daylight.SetOwn(switch, true)
        stub.RunTimers()
        T.eq(rgba(w.bar.line), dressed, switch .. " on")
        clean()
    end
end)

T.test("data bar: a windows border of no size or opacity does not hide the line, live or in the sample", function()
    local w = L.load()
    w:open("databar", LINE)
    local alpha = w.ns.Windows.Values().border.alpha
    local function both(want, what)
        w.ns.Workspace.Refresh()
        stub.RunTimers()
        T.near(select(4, w.bar.line:GetVertexColor()), want, 1e-6, what)
        T.near(select(4, w.ns.WorkspaceDataBarPreview.Bar().line:GetVertexColor()), want, 1e-6, what .. ", the sample")
        T.eq(control(w, "Data bar line opacity").get(), math.floor(want * 100 + 0.5), what .. ", the slider")
    end
    w.ns.Daylight.SetOwn("windows.borderSize", 0)
    both(alpha, "size 0")
    w.ns.Daylight.SetOwn("windows.borderAlpha", 0)
    both(w.bar.LINE_ALPHA, "opacity 0")
    own(w, "lineAlpha", 0.2)
    both(0.2, "its own opacity")
    own(w, "lineAlpha", 0)
    both(0, "its own at 0")
    clean()
end)

T.test("data bar: Escape saves the player's width again when a plugin's override shows the same one", function()
    local w = L.load()
    w:open("databar", "Bar")
    local c = typing(w, "Data bar width", "45")
    local handle = w.DUI.API.For("Neon").Override("InfoPanel", "databar.widthPct", 60)
    c.field:GetScript("OnEscapePressed")(c.field)
    stub.RunTimers()
    w.DUI.API.Off(handle)
    stub.RunTimers()
    T.eq(saved(w, "widthPct"), 60)
    clean()
end)

T.test("data bar: a text at Daylight UI's accent has the class color, and any other pick stays", function()
    local w = L.load({ class = "HUNTER" })
    local DT = stub.infopanel.DataTexts
    local S = w.DUI.Style
    w.DUI:Set("general", "accent", "custom")
    stub.RunTimers()
    local function same(a, b) return math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) < 0.01 end
    local class = { S.ClassTextColor("HUNTER") }
    T.truthy(same({ DT.Ink({ ink = "accent", spot = 0.5 }) }, class), "the accent")
    T.truthy(same({ DT.Ink({ spot = 0.5 }) }, class), "nothing picked")
    T.truthy(same({ DT.Ink({ ink = "custom", inkCustom = { 0.1, 0.2, 0.3 } }) }, { 0.1, 0.2, 0.3 }), "one color")
    T.truthy(same({ DT.Ink({ ink = "white" }) }, S.INK.VALUE), "white")
    w.ns.Daylight.SetOwn("enabled", false)
    stub.RunTimers()
    T.falsy(same({ DT.Ink({ ink = "accent", spot = 0.5 }) }, class), "the player's own with PenUltimate UI off")
    clean()
end)
