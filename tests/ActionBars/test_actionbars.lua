local stub = require("stub")
require("former_look").Use()

-- The action button border hold (PenUltimateUI/ActionBars/ActionBars.lua, Daylight.ActionBars), on the real
-- Daylight UI action bars module: one batch me.Override on the ActionBars look rows while the
-- switch is on, released when it goes off, and ended by the player's own change to a held row.

local ROWS = { "look.borderStyle", "look.border", "look.borderColor", "look.borderCustom", "look.corners", "look.backBorder" }

local function load()
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = true,
        before = function() stub.SetUnits({ player = { name = "Me", class = "DRUID", friend = true } }) end })
    stub.RunTimers()
    return DUI, ns
end

local function get(DUI, path) return DUI:Get("ActionBars", path) end

local function switch(ns, on) ns.mod.db.actionbars.enabled = on; ns.ActionBars.Apply() end

local function near(c, r, g, b)
    return math.abs(c[1] - r) < 1e-6 and math.abs(c[2] - g) < 1e-6 and math.abs(c[3] - b) < 1e-6
end

T.test("actionbars: the switch ships off and nothing is held", function()
    local DUI, ns = load()
    T.eq(ns.DEFAULTS.actionbars.enabled, false)
    T.eq(ns.DEFAULTS.actionbars.border, "graphite")
    ns.ActionBars.Apply()
    T.eq(ns.ActionBars.State(), "off")
    T.falsy(ns.Daylight.ActionBars.Held())
    T.eq(get(DUI, "look.border"), 3)
    T.eq(get(DUI, "look.borderStyle"), "daylight")
end)

T.test("actionbars: on holds graphite, 2 px, square, in one hold; barLooks stay untouched", function()
    local DUI, ns = load()
    DUI:Set("ActionBars", "barLooks.bar1.border", 5)
    switch(ns, true)
    T.eq(ns.ActionBars.State(), "held")
    T.truthy(ns.Daylight.ActionBars.Held())
    T.eq(get(DUI, "look.borderStyle"), "flat")
    T.eq(get(DUI, "look.border"), 2)
    T.eq(get(DUI, "look.borderColor"), "custom")
    T.eq(get(DUI, "look.corners"), "square")
    T.eq(get(DUI, "look.backBorder"), false, "the bar panel loses its outline")
    T.truthy(near(get(DUI, "look.borderCustom"), 52 / 255, 62 / 255, 64 / 255), "graphite #343e40")
    T.eq(get(DUI, "barLooks.bar1.border"), 5, "a bar's own border is untouched")
    local root = DUI.DB.Root()
    local held = root.pluginHolds and root.pluginHolds[DUI.DB.ActiveName()]
    T.truthy(held, "Daylight UI records the player's values while held")
    for k in pairs(held) do T.falsy(k:find("barLooks", 1, true), "no per-bar hold: " .. k) end
end)

T.test("actionbars: off gives the player's values back, the color table included", function()
    local DUI, ns = load()
    DUI:Set("ActionBars", "look.borderCustom", { 0.1, 0.2, 0.3 })
    switch(ns, true)
    switch(ns, false)
    T.eq(ns.ActionBars.State(), "off")
    T.eq(get(DUI, "look.border"), 3)
    T.eq(get(DUI, "look.borderStyle"), "daylight")
    T.eq(get(DUI, "look.backBorder"), true, "the panel outline comes back")
    T.eq(get(DUI, "look.corners"), "round")
    T.truthy(near(get(DUI, "look.borderCustom"), 0.1, 0.2, 0.3), "the table comes back as the player had it")
end)

T.test("actionbars: PenUltimate UI off releases the hold and on holds again", function()
    local DUI, ns = load()
    switch(ns, true)
    ns.mod.db.enabled = false
    ns.ActionBars.Apply()
    T.eq(get(DUI, "look.border"), 3)
    ns.mod.db.enabled = true
    ns.ActionBars.Apply()
    T.eq(get(DUI, "look.border"), 2)
end)

T.test("actionbars: the player changing a held row ends the whole hold and theirs stands", function()
    local DUI, ns = load()
    switch(ns, true)
    DUI:Set("ActionBars", "barLooks.bar1.border", 4)
    T.eq(ns.ActionBars.State(), "held", "a row that is not held is ignored")
    DUI:Set("General", "font", "x")
    T.eq(ns.ActionBars.State(), "held", "another scope is ignored")
    DUI:Set("ActionBars", "look.border", 4)
    T.eq(ns.ActionBars.State(), "off")
    T.falsy(ns.Daylight.ActionBars.Held())
    T.eq(get(DUI, "look.border"), 4, "the player's value stands")
    T.eq(get(DUI, "look.borderStyle"), "daylight", "the other rows are given back")
    T.eq(get(DUI, "look.corners"), "round")
    T.eq(ns.mod.db.actionbars.enabled, false, "the switch reads off")
end)

T.test("actionbars: a refused hold writes nothing and the switch reads off", function()
    local DUI, ns = load()
    local rival = ns.API.For("Rival")
    local all = {}
    for _, k in ipairs(ROWS) do all[k] = get(DUI, k) end
    T.truthy(rival.Override("ActionBars", all), "another plugin holds every row first")
    switch(ns, true)
    T.eq(ns.ActionBars.State(), "refused")
    T.falsy(ns.Daylight.ActionBars.Held())
    T.eq(ns.mod.db.actionbars.enabled, false)
    T.eq(get(DUI, "look.border"), 3)
end)

T.test("actionbars: one row held by another plugin refuses the whole hold", function()
    local DUI, ns = load()
    T.truthy(ns.API.For("Rival").Override("ActionBars", "look.border", 6))
    switch(ns, true)
    T.eq(ns.ActionBars.State(), "refused")
    T.eq(get(DUI, "look.border"), 6, "the rival keeps its row")
    T.eq(get(DUI, "look.borderStyle"), "daylight", "none of ours stays written")
    T.eq(get(DUI, "look.corners"), "round")
end)

T.test("actionbars: a missing me.Override reads unavailable and writes nothing", function()
    local DUI, ns = load()
    local real = ns.me
    ns.me = {}
    T.falsy(ns.Daylight.ActionBars.Available())
    ns.mod.db.actionbars.enabled = true
    ns.ActionBars.Apply()
    T.eq(ns.ActionBars.State(), "unavailable")
    T.falsy(ns.Daylight.ActionBars.Held())
    T.eq(get(DUI, "look.border"), 3)
    T.eq(get(DUI, "look.borderStyle"), "daylight")
    ns.me = real
end)

T.test("actionbars: class pigment uses class only when Daylight UI's class color is the same", function()
    local DUI, ns = load()
    local pair = ns.Style.R1Class("DRUID")
    T.truthy(pair, "the class has a pigment")
    ns.mod.db.actionbars.border = "class"

    -- Daylight UI softens the game's class color, so it differs from the pigment.
    switch(ns, true)
    T.eq(get(DUI, "look.borderColor"), "custom", "a different class color holds the pigment as custom")
    T.truthy(near(get(DUI, "look.borderCustom"), pair[1][1], pair[1][2], pair[1][3]))
    switch(ns, false)

    -- With no softening and a class color addon giving the pigment, the two are the same color.
    local g = DUI.DB.General()
    g.softness, g.brightness = 0, 1
    _G.CUSTOM_CLASS_COLORS = { DRUID = { r = pair[1][1], g = pair[1][2], b = pair[1][3] } }
    switch(ns, true)
    T.eq(get(DUI, "look.borderColor"), "class", "the same color uses Daylight UI's class mode")
    _G.CUSTOM_CLASS_COLORS = nil
end)

-- == The bar panel: its fill and PenUltimate UI's border round it ==

local FILL = "ActionBars\1look.backColor"

local function holds(DUI)
    local root = DUI.DB.Root()
    return root.pluginHolds and root.pluginHolds[DUI.DB.ActiveName()] or {}
end

local function near4(c, want)
    for i = 1, 4 do if math.abs((c[i] or -1) - want[i]) > 1e-6 then return false end end
    return true
end

T.test("actionbars panel: the fill is held only once set here, over the player's own value", function()
    local DUI, ns = load()
    T.isnil(ns.DEFAULTS.actionbars.panelColor, "no fill shipped")
    T.isnil(ns.DEFAULTS.actionbars.panelAlpha)
    DUI:Set("ActionBars", "look.backColor", { 0.2, 0.3, 0.4, 0.5 })
    switch(ns, true)
    T.eq(ns.ActionBars.State(), "held")
    T.isnil(holds(DUI)[FILL], "untouched: not held")
    T.truthy(near4(get(DUI, "look.backColor"), { 0.2, 0.3, 0.4, 0.5 }), "the player's fill stands")

    -- Opacity alone keeps the player's color.
    ns.mod.db.actionbars.panelAlpha = 0.3
    ns.ActionBars.Apply()
    T.truthy(holds(DUI)[FILL], "held in the same batch")
    T.truthy(near4(get(DUI, "look.backColor"), { 0.2, 0.3, 0.4, 0.3 }))

    -- Color alone keeps the player's opacity, read with nothing held.
    ns.mod.db.actionbars.panelAlpha = nil
    ns.mod.db.actionbars.panelColor = { 1, 0, 0 }
    ns.ActionBars.Apply()
    T.truthy(near4(get(DUI, "look.backColor"), { 1, 0, 0, 0.5 }))

    -- Both, then off: the player's value comes back whole.
    ns.mod.db.actionbars.panelAlpha = 0
    ns.ActionBars.Apply()
    T.truthy(near4(get(DUI, "look.backColor"), { 1, 0, 0, 0 }), "opacity 0 is held as 0")
    switch(ns, false)
    T.truthy(near4(get(DUI, "look.backColor"), { 0.2, 0.3, 0.4, 0.5 }), "off gives it back")
    T.isnil(holds(DUI)[FILL])

    -- Reset both: on again holds no fill.
    ns.mod.db.actionbars.panelAlpha, ns.mod.db.actionbars.panelColor = nil, nil
    switch(ns, true)
    T.isnil(holds(DUI)[FILL], "reset: not held")
end)

T.test("actionbars panel: a new fill gives back and holds again in one redraw of the bars", function()
    local DUI, ns = load()
    DUI:Set("ActionBars", "look.backColor", { 0.2, 0.3, 0.4, 0.5 })
    switch(ns, true)
    local mod = DUI:GetModule("ActionBars")
    local one, many = 0, 0
    local wasOne, wasMany = mod.OnSettingChanged, mod.OnSettingsChanged
    mod.OnSettingChanged = function(...) one = one + 1; return wasOne(...) end
    mod.OnSettingsChanged = function(...) many = many + 1; return wasMany(...) end
    for _, a in ipairs({ 0.3, 0.4, 0.5 }) do
        ns.mod.db.actionbars.panelAlpha = a
        ns.ActionBars.Apply()
        T.truthy(near4(get(DUI, "look.backColor"), { 0.2, 0.3, 0.4, a }), "held at " .. a)
    end
    mod.OnSettingChanged, mod.OnSettingsChanged = wasOne, wasMany
    T.eq(many, 3, "one batched redraw a change")
    T.eq(one, 0, "no redraw a path")
    switch(ns, false)
    T.truthy(near4(get(DUI, "look.backColor"), { 0.2, 0.3, 0.4, 0.5 }), "off gives the player's fill back")
end)

T.test("actionbars panel: the player changing the fill in Daylight UI ends the hold", function()
    local DUI, ns = load()
    ns.mod.db.actionbars.panelAlpha = 0.25
    switch(ns, true)
    DUI:Set("ActionBars", "look.backColor", { 0, 0, 1, 1 })
    T.eq(ns.ActionBars.State(), "off")
    T.truthy(near4(get(DUI, "look.backColor"), { 0, 0, 1, 1 }), "theirs stands")
    T.eq(get(DUI, "look.border"), 3, "the rest is given back")
end)

-- Every border stroke shown on a PenUltimate UI panel border.
local function strokes(f)
    local n, list = 0, {}
    for key, t in pairs(f.housing.view.jk) do
        if key:find("^housing:border") and t:IsShown() then
            n = n + 1
            list[#list + 1] = t
        end
    end
    return n, list
end

-- Daylight UI's bar background on, the switch and the panel border on, and every panel sized
-- (the fake game does not follow anchors, so a test gives each frame its size).
local function panels(o)
    local DUI, ns = load()
    stub.secure = true
    DUI:Set("ActionBars", "look.back", true)
    ns.mod.db.actionbars.panelBorder = true
    for k, v in pairs(o or {}) do ns.mod.db.actionbars[k] = v end
    switch(ns, true)
    return DUI, ns, stub.actionbars.Bars
end

local function sized(ns, Bars, w, h)
    for _, f in pairs(ns.ActionBars.Borders()) do f:SetSize(w, h) end
    Bars.PaintBacks()
end

T.test("actionbars panel border: ships off; the switch alone draws none", function()
    local DUI, ns = load()
    local d = ns.DEFAULTS.actionbars
    T.eq(d.panelBorder, false)
    T.eq(d.panelBorderColor, "graphite")
    T.eq(d.panelBorderAlpha, 1)
    T.eq(d.panelBorderSize, ns.Former.STORES.chat["window.border.size"], "the chat's")
    DUI:Set("ActionBars", "look.back", true)
    switch(ns, true)
    T.eq(ns.ActionBars.BorderState(), "off")
    T.isnil(next(ns.ActionBars.Borders()), "no frame made")
end)

T.test("actionbars panel border: one plain child per panel, graphite, mouse off, no OnUpdate", function()
    local DUI, ns, Bars = panels()
    T.eq(ns.ActionBars.BorderState(), "on")
    local back = Bars.backs.main
    local f = ns.ActionBars.Borders()[back]
    T.truthy(f, "a border on bar 1's panel")
    T.eq(f:GetParent(), back, "the panel's child, not the holder's")
    T.eq(f:GetPoint(1), "ALL", "on all the panel's points")
    T.falsy(f:IsMouseEnabled(), "never takes the mouse")
    T.isnil(f:GetScript("OnUpdate"), "no per-frame work")
    T.falsy(stub.ProtectedTree(f), "not protected")
    sized(ns, Bars, 300, 40)
    local n, list = strokes(f)
    T.truthy(n > 0, "a border is drawn")
    local top = 0
    for _, t in ipairs(list) do
        local r, g, b = t:GetVertexColor()
        T.truthy(near({ r, g, b }, 52 / 255, 62 / 255, 64 / 255), "graphite")
        top = math.max(top, t:GetAlpha())
    end
    T.eq(top, 1, "its filled rows at full strength")
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("actionbars panel border: class pigment, custom, opacity and thickness", function()
    local DUI, ns, Bars = panels({ panelBorderColor = "class", panelBorderAlpha = 0.5, panelBorderSize = 3 })
    local f = ns.ActionBars.Borders()[Bars.backs.main]
    sized(ns, Bars, 300, 40)
    local pair = ns.Style.MaterialPair("class", "DRUID")
    local _, list = strokes(f)
    T.truthy(#list > 0)
    local r, g, b = list[1]:GetVertexColor()
    T.truthy(near({ r, g, b }, pair[1][1], pair[1][2], pair[1][3]), "the class pair's first color")
    local top = 0
    for _, t in ipairs(list) do top = math.max(top, t:GetAlpha()) end
    T.eq(top, 0.5, "at the border's opacity (edge pieces scale it down)")
    T.eq(f.housing.last.border.size, 3, "3 px")
    ns.mod.db.actionbars.panelBorderColor = "custom"
    ns.mod.db.actionbars.panelBorderCustom = { 0.9, 0.1, 0.2 }
    ns.ActionBars.Apply()
    _, list = strokes(f)
    r, g, b = list[1]:GetVertexColor()
    T.truthy(near({ r, g, b }, 0.9, 0.1, 0.2), "custom")
end)

T.test("actionbars panel border: opacity 0, thickness 0 and off draw nothing", function()
    local DUI, ns, Bars = panels()
    local f = ns.ActionBars.Borders()[Bars.backs.main]
    sized(ns, Bars, 300, 40)
    T.truthy(strokes(f) > 0)
    ns.mod.db.actionbars.panelBorderAlpha = 0
    ns.ActionBars.Apply()
    T.eq(strokes(f), 0, "opacity 0")
    ns.mod.db.actionbars.panelBorderAlpha, ns.mod.db.actionbars.panelBorderSize = 1, 0
    ns.ActionBars.Apply()
    T.eq(strokes(f), 0, "thickness 0")
    ns.mod.db.actionbars.panelBorderSize = 2
    ns.ActionBars.Apply()
    T.truthy(strokes(f) > 0, "back again")
    ns.mod.db.actionbars.panelBorder = false
    ns.ActionBars.Apply()
    T.eq(strokes(f), 0, "off")
    T.falsy(f:IsShown())
    T.eq(ns.ActionBars.BorderState(), "off")
end)

T.test("actionbars panel border: follows Daylight UI's panel through size, grouping, hide and fade", function()
    local DUI, ns, Bars = panels()
    local main, bar2 = Bars.holders.main, Bars.holders.bar2
    local f = ns.ActionBars.Borders()[Bars.backs.main]
    sized(ns, Bars, 300, 40)
    local h1 = f.housing.lastH
    sized(ns, Bars, 300, 90)
    T.truthy(f.housing.lastH > h1, "repainted at the new size on Daylight UI's paint")

    -- Bar 2 stacked on bar 1: one panel round both, and only its border shows.
    local _, h = main:GetSize()
    main.__center = { 500, 100 }
    bar2.__center = { 500, 100 + h + 2 }
    Bars.PaintBacks()
    T.truthy(f:IsVisible(), "bar 1's panel holds both, with its border")
    local f2 = ns.ActionBars.Borders()[Bars.backs.bar2]
    T.falsy(f2 and f2:IsVisible(), "no second border across it")

    -- Apart, each has its own.
    bar2.__center = { 500, 400 }
    Bars.PaintBacks()
    f2 = ns.ActionBars.Borders()[Bars.backs.bar2]
    T.truthy(f2 and f2:IsVisible(), "bar 2's own border")

    -- A hidden bar hides its panel, and the border with it; the bar's fade reaches it as a child.
    bar2:Hide()
    Bars.PaintBacks()
    T.falsy(f2:IsVisible())
    bar2:Show()
    T.eq(f:GetParent():GetParent(), main, "under the holder whose alpha fades it")

    -- Daylight UI's bar background off: no panel, no border.
    DUI:Set("ActionBars", "look.back", false)
    T.falsy(f:IsVisible())
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("actionbars panel border: a panel first shown in combat is bordered with nothing protected touched", function()
    local DUI, ns = load()
    local Bars = stub.actionbars.Bars
    stub.secure = true
    local holder = Bars.holders.left
    holder:Hide()
    DUI:Set("ActionBars", "look.back", true)
    ns.mod.db.actionbars.panelBorder = true
    switch(ns, true)
    stub.RunTimers()
    T.isnil(Bars.backs.left, "no panel for a hidden bar yet")

    -- The bar's state driver shows it in a fight; Daylight UI makes its panel on the next frame.
    stub.EnterCombat()
    stub.inSecure = (stub.inSecure or 0) + 1
    holder.__center = { 900, 700 }
    holder:Show()
    stub.inSecure = stub.inSecure - 1
    stub.RunTimers()
    local back = Bars.backs.left
    T.truthy(back and back:IsShown(), "Daylight UI's panel made in the fight")
    local f = ns.ActionBars.Borders()[back]
    T.truthy(f and f:IsShown(), "bordered at once")
    T.eq(f:GetParent(), back)
    T.falsy(stub.ProtectedTree(f), "a plain frame")
    T.falsy(stub.ProtectedTree(back), "on a plain frame")
    ns.mod.db.actionbars.panelBorderAlpha = 0.4
    ns.ActionBars.Apply()
    stub.LeaveCombat()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("actionbars panel border: switch off, PenUltimate UI off and a yielded hold release it", function()
    local DUI, ns, Bars = panels()
    local f = ns.ActionBars.Borders()[Bars.backs.main]
    sized(ns, Bars, 300, 40)
    switch(ns, false)
    T.falsy(f:IsShown(), "switch off")
    T.eq(strokes(f), 0)
    Bars.PaintBacks()
    T.falsy(f:IsShown(), "Daylight UI's next paint leaves it away")
    switch(ns, true)
    T.truthy(f:IsShown())
    ns.mod.db.enabled = false
    ns.ActionBars.Apply()
    T.falsy(f:IsShown(), "PenUltimate UI off")
    ns.mod.db.enabled = true
    ns.ActionBars.Apply()
    T.truthy(f:IsShown())
    DUI:Set("ActionBars", "look.corners", "round")
    T.eq(ns.ActionBars.State(), "off")
    T.falsy(f:IsShown(), "a yielded hold")
    T.eq(ns.ActionBars.BorderState(), "off")
end)

T.test("actionbars panel border: no route reads unavailable and the hold still works", function()
    local DUI, ns = load()
    DUI:Set("ActionBars", "look.back", true)
    ns.mod.db.actionbars.panelBorder = true
    local real = ns.me
    ns.me = setmetatable({ Hook = false }, { __index = real })
    T.falsy(ns.Daylight.ActionBars.PanelsAvailable(), "no hook")
    switch(ns, true)
    T.eq(ns.ActionBars.State(), "held", "the button border still holds")
    T.eq(ns.ActionBars.BorderState(), "unavailable")
    T.isnil(next(ns.ActionBars.Borders()), "nothing drawn")
    ns.me = real
    switch(ns, false)

    -- The panels table renamed in a Daylight UI update.
    local Bars = stub.actionbars.Bars
    Bars.panels, Bars.backs = Bars.backs, nil
    T.falsy(ns.Daylight.ActionBars.PanelsAvailable())
    T.isnil(ns.Daylight.ActionBars.Panels())
    T.falsy(ns.Daylight.ActionBars.OnPanel(function() end), "nothing to hook")
    Bars.backs, Bars.panels = Bars.panels, nil
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)

T.test("actionbars: the held look is the Cooldown Manager's too unless it has its own fields", function()
    local DUI, ns = load()
    local skin = stub.actionbars and stub.actionbars.Skin
    T.truthy(skin, "the real Skin loaded")
    switch(ns, true)
    skin.Configure()
    T.eq(skin.LookFor("cdm").border, 2, "the Cooldown Manager reads the shared rows")
    DUI:Set("ActionBars", "barLooks.cdm.border", 5)
    skin.Configure()
    T.eq(skin.LookFor("cdm").border, 5, "its own field wins")
end)

T.test("action bars: the page's rows stand only where they change something", function()
    local w = require("bars_parity").load()
    local function shown()
        local out = {}
        w:open("actionbars", "Look")
        for _, e in ipairs(w:controls()) do out[e.section .. " / " .. e.label] = not (e.c.o.hidden and e.c.o.hidden()) end
        return out
    end
    local PANEL, SIZE = "Bar panel / Panel fill color", "Action button border / Border thickness (px)"
    w.ns.Daylight.SetOwn("actionbars.style", "lean")
    T.truthy(not shown()[PANEL], "no bar has a panel")
    w.DUI:Set("ActionBars", "barLooks.bar2.back", true)
    T.truthy(shown()[PANEL], "the second bar has one")
    T.truthy(not shown()[SIZE], "Leaning keys have a line of their own")
    w.ns.Daylight.SetOwn("actionbars.style", "page")
    T.truthy(not shown()[PANEL], "a comic page has its own color")
    T.truthy(shown()[SIZE], "the Cooldown Manager's icons wear it beside a comic page")
    w.ns.Daylight.SetOwn("actionbars.style", "plain")
    T.truthy(shown()[SIZE] and shown()[PANEL], "plain buttons wear it")
end)
