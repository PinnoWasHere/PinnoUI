local stub = require("stub")
local R = require("reach")
local C = require("controls_world")
local L = require("parts_lists")

-- What Codex found in the fix of PenUltimate UI's fields, chips and tabs (docs/tasks/global-controls-step3.yaml, fix2), on Daylight UI's real builders.

local room = C.room

local function put(f, at, w, h)
    f:ClearAllPoints()
    f:SetPoint("CENTER", at, "CENTER", 0, 0)
    if w then f:SetSize(w, h) end
    return f
end

-- The textures of f that show and are none of those listed.
local function strays(f, listed)
    local mine, n = {}, 0
    for _, t in pairs(listed) do mine[t] = true end
    for _, t in ipairs({ f:GetRegions() }) do
        if t:GetObjectType() == "Texture" and t:IsShown() and not mine[t] then n = n + 1 end
    end
    return n
end

T.test("fields review 2, 1: the Report window's Lines number is a rule, typed in and left, and Daylight UI's box with the look off", function()
    local DUI, ns = C.load(true, nil, nil, true)
    L.ns = ns
    local Report = stub.infopanel.Report
    Report.Toggle(stub.infopanel.Meter)
    stub.RunTimers()
    local e, WC = Report.frame.lines.control.box, ns.WindowControls
    local function rule(what)
        local r = WC.Of(e)
        T.truthy(r.on and r.d.kind == "entry" and C.drawn(r.view, "rule"), what .. ": the rule")
        T.eq(strays(e, r.view.jk), 0, what .. ": and no box")
    end
    local function frames()
        C.frames(10)
        if L.stepper() then for _ = 1, 30 do L.stepper()(0.03) end end
    end
    rule("at rest")
    e:SetFocus()
    e:GetScript("OnEditFocusGained")(e)
    C.frames(1)
    if L.stepper() then L.stepper()(0.03) end
    rule("as it is clicked into")
    frames()
    rule("typed in")
    e:ClearFocus()
    e:GetScript("OnEditFocusLost")(e)
    frames()
    rule("left")
    R.set(ns, "otherOn", false)
    frames()
    T.truthy(e.bg:IsShown() and e.edge:IsShown(), "off: Daylight UI's box")
    T.eq(strays(e, { e.bg, e.edge, e.lit }), 0, "off: and nothing of PenUltimate UI's")
    R.noErrors()
end)

T.test("fields review 2, 2: a frame with some of a control's parts, or one that raises, does not end the search", function()
    local bad, raises, e
    local _, ns = C.load(false, nil, function(DUI)
        local at = CreateFrame("Frame", nil, UIParent)
        bad = CreateFrame("Frame", nil, at)
        bad.Ease = function() end                   -- Blizzard's FadeToBlackMixin
        raises = CreateFrame("Frame", nil, at)
        raises.Ease = function() end
        raises.bg = setmetatable({}, { __index = function() error("a frame's own error") end })
        raises.edge, raises.lit, raises.Paint = {}, {}, function() end
        e = put(DUI.Widgets.Input(at, { search = true }), at, 180, 24)
    end)
    R.set(ns, "enabled", true)
    for _ = 1, 60 do stub.RunTimers() end
    T.truthy(ns.WindowButtons.Searched(), "fixture: the search is over")
    T.isnil(ns.WindowControls.Of(bad), "no control")
    T.isnil(ns.WindowControls.Of(raises), "nor this one")
    T.truthy(ns.WindowControls.On(e), "the field made after them is found")
    T.falsy(table.concat(stub.errors, "\n"):find("bg", 1, true), "the first raises nothing")
end)

T.test("fields review 2, 4: the search asks a forbidden field nothing", function()
    local e, asked = nil, 0
    local _, ns = C.load(false, nil, function(DUI)
        local at = CreateFrame("Frame", nil, UIParent)
        e = put(DUI.Widgets.Input(at), at, 180, 24)
        e.__forbidden = true
        local function refuse()
            asked = asked + 1
            error("calling 'GetParent' on a forbidden object")
        end
        e.GetParent, e.bg.GetParent = refuse, refuse
    end)
    R.set(ns, "enabled", true)
    for _ = 1, 60 do stub.RunTimers() end
    T.truthy(ns.WindowButtons.Searched(), "fixture: the search is over")
    T.eq(asked, 0, "asked")
    T.falsy(ns.WindowControls.On(e), "left as it is")
end)

T.test("fields review 2, 4: a window that became forbidden is not asked for its parent", function()
    local DUI, ns = C.load()
    local at = room(ns)
    local c = put(DUI.Widgets.Chip(at, "All"), at, 50, 24)
    stub.RunTimers()
    T.truthy(ns.WindowControls.On(c), "fixture: dressed")
    at.__forbidden = true
    at.GetParent = function() error("calling 'GetParent' on a forbidden object") end
    ns.WindowControls.Apply()
    T.falsy(ns.WindowControls.On(c), "let go")
    R.noErrors()
end)

T.test("fields review 2, 5: a secret color or opacity is never compared, and goes back as it was", function()
    local DUI, ns = C.load(false)
    local at, WC = room(ns), ns.WindowControls
    local c, t = put(DUI.Widgets.Chip(at, "All"), at, 50, 24), put(DUI.Widgets.Tab(at, "One"), at, 50, 24)
    c.SetOn(true)
    t.Pick(true)
    C.frames(10)
    local ink = { c.text:GetTextColor() }
    c.text:SetText(stub.Secret("Kaladin"))          -- its color reads back secret
    local color, alpha = t.line.GetVertexColor, t.line.GetAlpha

    -- The client raises on a comparison, which the fake game's secrets do for two of them alone. A look at the opacity must ask first.

    local meta, is, opacity, asked = getmetatable(stub.Secret(1)), issecretvalue, nil, false
    meta.__eq = function() error("attempt to compare a secret value") end
    _G.issecretvalue = function(v)
        asked = asked or opacity ~= nil and rawequal(v, opacity)
        return is(v)
    end

    -- The client calls a secret number a number.

    local kind = type
    _G.type = function(v)
        if opacity ~= nil and rawequal(v, opacity) then return "number" end
        return kind(v)
    end
    stub.onReset = stub.onReset or {}
    stub.onReset[#stub.onReset + 1] = function() meta.__eq, _G.issecretvalue, _G.type = nil, is, kind end
    t.line.GetVertexColor = function(...)
        local r, g, b, a = color(...)
        return stub.Secret(r), stub.Secret(g), stub.Secret(b), stub.Secret(a)
    end
    t.line.GetAlpha = function(...)
        opacity = stub.Secret(alpha(...))
        return opacity
    end
    R.set(ns, "enabled", true)
    T.truthy(WC.On(c) and WC.On(t), "dressed")
    T.truthy(asked, "the line's opacity is checked")
    R.set(ns, "chipAlpha", 0.5)
    c.Paint()
    t.Paint(false)
    T.truthy(WC.On(c) and WC.On(t), "and drawn again")
    R.set(ns, "otherOn", false)
    T.truthy(c.base:IsShown() and not WC.On(c) and not WC.On(t), "off")
    T.eq(t.lineRest:GetHeight(), 2, "the tab line's height")
    local now = { c.text:GetTextColor() }
    for i = 1, 3 do now[i] = stub.Plain(stub.Plain(now[i])) end
    R.near(now, ink, "the chip's word")
    T.eq(ns.Daylight.Controls.Warns(c), false, "a list row with a secret name does not ask to click again")
    R.noErrors()
end)

T.test("fields review 2, 3: a peer that changes the opacity of a tab line alone keeps it", function()
    local DUI, ns = C.load()
    local at = room(ns)
    local t = put(DUI.Widgets.Tab(at, "One"), at, 50, 24)
    t.Pick(true)
    stub.RunTimers()
    local c = R.vc(t.line)
    t.line:SetVertexColor(c[1], c[2], c[3], 0.3)
    R.set(ns, "otherOn", false)
    T.near(R.vc(t.line)[4], 0.3, 1e-6, "its opacity")
    R.noErrors()
end)

T.test("fields review 2, 6: a plugin's color of a chip's word since its last paint stays with the look off", function()
    local DUI, ns = C.load()
    local at = room(ns)
    local rest, picked = put(DUI.Widgets.Chip(at, "All"), at, 50, 24), put(DUI.Widgets.Chip(at, "One"), at, 50, 24)
    picked.SetOn(true)
    C.frames(10)
    rest.text:SetTextColor(0.1, 0.9, 0.2, 1)
    picked.text:SetTextColor(0.9, 0.1, 0.2, 1)
    R.set(ns, "otherOn", false)
    R.near({ rest.text:GetTextColor() }, { 0.1, 0.9, 0.2 }, "unpicked")
    R.near({ picked.text:GetTextColor() }, { 0.9, 0.1, 0.2 }, "picked")
    R.noErrors()
end)

T.test("fields review 2, 7: a field beside another control's slider is found", function()
    local e, slider
    local _, ns = C.load(false, nil, function(DUI)
        local at = CreateFrame("Frame", nil, UIParent)
        e = put(DUI.Widgets.Input(at), at, 180, 24)
        slider = C.slider(DUI, at)
        at.slider = slider.slider
    end)
    R.set(ns, "enabled", true)
    for _ = 1, 60 do stub.RunTimers() end
    T.truthy(ns.WindowControls.On(e), "the field")
    T.isnil(ns.WindowControls.Of(slider.box), "a slider's own number stays with it")
    R.noErrors()
end)
