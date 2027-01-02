local stub = require("stub")

-- PenUltimate UI's look on Daylight UI's personal display (PenUltimateUI/UnitFrames/Personal.lua, Study 102): the switch, one shell round both bars, the
-- class's and the resource's colors, Daylight UI's own settings still at work, secret values, and the restore.

local function load(o)
    o = o or {}
    local DUI, ns, UF = stub.LoadPlugin({ module = true, before = function()
        stub.SetScreen(2560, 1440, 0.64)
        stub.units.player = { name = "Me", isPlayer = true, class = o.class or "ROGUE", health = 720, maxHealth = 1000, pct = 72,
            powerType = o.powerType or 3, powerToken = o.token or "ENERGY", power = 58, maxPower = 100 }
    end })
    DUI:Set("UnitFrames", "personal.enabled", true)
    for k, v in pairs(o.set or {}) do DUI:Set("UnitFrames", "personal." .. k, v) end
    stub.RunTimers()
    local PR = UF.Personal
    return DUI, ns, PR, PR.frame
end

local function clean() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function set(DUI, key, v)
    DUI:Set("UnitFrames", "personal." .. key, v)
    stub.RunTimers()
end

local function own(ns, key, v)
    ns.Daylight.SetOwn("personal." .. key, v)
    stub.RunTimers()
end

local function near(a, b, what) for i = 1, 3 do T.near(a[i], b[i], 1e-3, what .. " " .. i) end end

-- The color of a face at its start: its gradient's, or its one color.
local function start(face)
    local g = rawget(face, "__gradient")
    if g then return { g[2].r, g[2].g, g[2].b } end
    return { face:GetVertexColor() }
end

T.test("personal: on by default, one leaning shell round both bars, health in the class's color and power in the resource's", function()
    for _, c in ipairs({ { "ROGUE", 3, "ENERGY" }, { "WARRIOR", 1, "RAGE" }, { "PRIEST", 0, "MANA" } }) do
        local DUI, ns, _, h = load({ class = c[1], powerType = c[2], token = c[3] })
        T.eq(ns.Personal.State(), "on")
        local d = ns.Personal.Displays()[h]
        T.falsy(DUI.Style.GetShell(h.body):IsShown(), "Daylight UI's border hidden")
        for _, kind in ipairs({ "health", "power" }) do
            T.eq(h.body[kind]:GetStatusBarTexture():GetAlpha(), 0, "its " .. kind .. " fill hidden")
            T.truthy(d[kind].face:IsShown(), "PenUltimate UI's shown")
            T.eq(select(2, d[kind].face:GetPoint(1)), h.body[kind]:GetStatusBarTexture(), "on Daylight UI's fill")
        end
        near(start(d.health.face), ns.Style.ClassPair(c[1])()[1], c[1])
        near(start(d.power.face), ns.Style.MaterialPair("resource", c[3])[1], c[3])
        local last = d.shell.stack.housing.last
        T.near(last.cut / last.h, ns.Style.STACK.lean, 1e-6, "the right end leans")
        T.eq(last.tail.cut, 0, "the left end is upright, as Daylight UI ships it")
        T.truthy(d.shell.stack.seams[1]:IsShown(), "a seam between the bars")
        clean()
    end
end)

T.test("personal: Daylight UI's size, ends, bars and colors still work", function()
    local DUI, ns, _, h = load()
    local d = ns.Personal.Displays()[h]
    local function last() return d.shell.stack.housing.last end
    local w, tall = last().w, last().h
    set(DUI, "width", 220)
    T.truthy(last().w > w + 50, "wider")
    set(DUI, "height", 20)
    T.truthy(last().h > tall + 5, "taller")
    set(DUI, "slantLeft", true)
    T.truthy(last().tail.cut > 0, "the left end leans")
    set(DUI, "slant", false)
    T.eq(last().cut, 0, "the right end upright")
    set(DUI, "slant", true)
    set(DUI, "ownAngle", true)
    set(DUI, "lean", 0.2)
    T.near(last().cut / last().h, 0.2, 1e-6, "its own angle")
    set(DUI, "showPower", false)
    T.falsy(d.power.face:IsShown(), "health alone")
    T.falsy(d.shell.stack.seams[1]:IsShown(), "no seam")
    set(DUI, "showPower", true)
    set(DUI, "showHealth", false)
    T.falsy(d.health.face:IsShown(), "power alone")
    T.truthy(d.power.face:IsShown())
    set(DUI, "showHealth", true)
    set(DUI, "colorHealth", "custom")
    set(DUI, "colorHealthCustom", { 0.1, 0.2, 0.9 })
    near(start(d.health.face), { h.body.health:GetStatusBarColor() }, "the color picked in Daylight UI")
    clean()
end)

T.test("personal: the look's own settings repaint it", function()
    local _, ns, _, h = load()
    local d = ns.Personal.Displays()[h]
    own(ns, "edgeColor", { 0.3, 0.1, 0.2 })
    own(ns, "edgeSize", 4)
    T.deq(d.shell.stack.housing.last.border.color, { 0.3, 0.1, 0.2 })
    T.eq(d.shell.stack.housing.last.border.size, 4)
    clean()
end)

T.test("personal: secret health and power in a fight meet no arithmetic", function()
    local _, ns, PR, h = load()
    stub.EnterCombat()
    stub.units.player.health, stub.units.player.power = stub.Secret(400), stub.Secret(30)
    stub.FireEvent("UNIT_HEALTH", "player")
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "ENERGY")
    PR.UpdateHealth()
    PR.UpdatePower()
    stub.RunTimers()
    T.truthy(ns.Personal.Displays()[h].health.face:IsShown())
    clean()
end)

T.test("personal: a resource the game hides takes the color Daylight UI gave its bar", function()
    local _, ns, _, h = load()
    local was = _G.UnitPowerType
    _G.UnitPowerType = function() return stub.Secret(3), stub.Secret("ENERGY") end
    h.body.power:SetStatusBarColor(0.2, 0.4, 0.6)
    own(ns, "toneAlpha", 0.5)
    _G.UnitPowerType = was
    near(start(ns.Personal.Displays()[h].power.face), { 0.2, 0.4, 0.6 }, "the bar's own color")
    clean()
end)

T.test("personal: off gives Daylight UI's display back, and on takes it again", function()
    local DUI, ns, _, h = load()
    local d = ns.Personal.Displays()[h]
    own(ns, "enabled", false)
    T.eq(ns.Personal.State(), "off")
    T.truthy(DUI.Style.GetShell(h.body):IsShown(), "its border")
    T.eq(h.body.separator:GetAlpha(), 1, "its line")
    for _, kind in ipairs({ "health", "power" }) do
        T.eq(h.body[kind]:GetStatusBarTexture():GetAlpha(), 1, "its " .. kind)
        T.truthy(DUI.Style.BarBack(h.body[kind]):IsShown(), "and the empty part")
        T.falsy(d[kind].face:IsShown(), "PenUltimate UI's away")
    end
    T.falsy(d.shell.stack.box:IsShown())
    set(DUI, "width", 200)
    T.falsy(d.health.face:IsShown(), "a later layout leaves it so")
    own(ns, "enabled", true)
    T.truthy(d.health.face:IsShown() and d.shell.stack.box:IsShown(), "on again")
    clean()
end)

T.test("personal: the combo points stand in the same ink", function()
    local DUI, ns, _, h = load()
    if not h.combo then return end                  -- retail's points are the resource bar's
    local d = ns.Personal.Displays()[h]
    for _, pip in ipairs(h.combo.pips) do
        T.truthy(d.pips[pip].stack.box:IsShown())
        T.falsy(DUI.Style.GetShell(pip):IsShown())
    end
    own(ns, "enabled", false)
    for _, pip in ipairs(h.combo.pips) do T.truthy(DUI.Style.GetShell(pip):IsShown(), "given back") end
    clean()
end)

T.test("personal: the settings page has the switch, a control for each layer, and a dressed sample", function()
    local _, ns, PR = load()
    ns.Workspace.Open("personal")
    local win = ns.Workspace.Window()
    for _, b in ipairs(T.sections(win)) do if b.text:GetText() == "Look" then b:GetScript("OnClick")(b) end end
    stub.RunTimers()
    local n = 0
    for _, r in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(r.controls or {}) do if type(c) == "table" and c.o then n = n + 1 end end
    end
    local keys = 0
    for k in pairs(ns.DEFAULTS.personal) do if k ~= "enabled" then keys = keys + 1 end end
    T.eq(n, keys, "a control for each setting")
    local count = 0
    for _ in pairs(ns.Personal.Displays()) do count = count + 1 end
    T.truthy(count >= 2, "the live display and the sample")

    -- A held slider paints both again, and Daylight UI lays nothing out for it.

    local layouts, shape, dragging = 0, PR.Shape, ns.Controls.Dragging
    PR.Shape = function(...) layouts = layouts + 1 return shape(...) end
    ns.Controls.Dragging = function() return true end
    for _, r in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(r.controls or {}) do
            if type(c) == "table" and c.o and c.o.label == "Edge thickness (px)" then c.o.set(5) end
        end
    end
    stub.RunTimers()
    ns.Controls.Dragging, PR.Shape = dragging, shape
    T.eq(layouts, 0, "layouts of Daylight UI's")
    for _, d in pairs(ns.Personal.Displays()) do T.eq(d.shell.stack.housing.last.border.size, 5, "the edge") end
    ns.Workspace.Close()
    clean()
end)
