local stub = require("stub")
local W = require("secondary_world")
local TW = require("tot_world")

-- The power value's Gradient on the target of target, focus and pet
-- (docs/tasks/bug-secondary-gradient.yaml), through the pages' own controls.

local NAMES = { "targettarget", "focus", "pet" }
local FROM, TO = { 0.1, 0.2, 0.3 }, { 0.6, 0.5, 0.4 }
local START, END = "Power value gradient start", "Power value gradient end"

local function world(name)
    local DUI, ns
    if name == "targettarget" then
        DUI, ns = TW.load({ on = true, target = TW.mob({}), tot = TW.ally({}) })
    else
        DUI, ns = W.load({ on = name, focus = W.mob({}), pet = W.beast() })
    end
    local inst = name == "targettarget" and ns.Player.TargetTarget or name == "focus" and ns.Player.Focus
        or ns.Player.Pet
    inst.Set("showPower", true)
    inst.Set("showPowerText", true)
    return ns, inst, DUI
end

-- The control labelled label on module's pages: its o, for get, set, reset and disabled.
local function control(ns, module, label)
    local found
    W.visit(ns, module, function(c) if c.o.label == label then found = found or c.o end end)
    T.truthy(found, module .. ": the control " .. label)
    return found
end

local function near3(a, b) return math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) < 0.01 end

-- The drawn ends of fs: the twin's color (start) and the string's own (end); nil while no twin draws.
local function drawn(ns, fs)
    local s = ns.Render.TextGradientState(fs)
    if not s.on or not s.top:IsShown() then return nil end
    local a, b, c = s.top:GetTextColor()
    local d, e, f = fs:GetTextColor()
    return { a, b, c }, { d, e, f }, s
end

-- The open page's preview instance's power value.
local function previewText(ns, name)
    ns.Workspace.Open(name)
    stub.RunTimers()
    for _, b in ipairs(T.sections(ns.Workspace.Window())) do
        if b.text:GetText() == "Power" then b:GetScript("OnClick")(b) end
    end
    stub.RunTimers()
    return ns.Workspace.PreviewOf().instance().Frame().text.powerText
end

for _, name in ipairs(NAMES) do
    T.test("secondary gradient: " .. name .. "'s power value saves, draws, previews and resets its two ends", function()
        local ns, inst = world(name)
        local t = inst.Frame().text.powerText
        T.falsy(drawn(ns, t), "untouched: no gradient")
        T.eq(inst.Settings()["powerText.source"], "neutral", "untouched: Solid")

        control(ns, name, "Power value color").set("class")
        T.truthy(drawn(ns, t), "Gradient draws a gradient")
        local start, finish = control(ns, name, START), control(ns, name, END)
        local from, to = drawn(ns, previewText(ns, name))
        T.truthy(near3(from, start.get()) and near3(to, finish.get()), "unset: the pickers show the preview's ends")
        ns.Workspace.Close()

        start.set(FROM)
        finish.set(TO)
        T.truthy(near3(inst.Saved()["powerText.from"], FROM), "the start is saved")
        T.truthy(near3(inst.Saved()["powerText.to"], TO), "the end is saved")
        from, to = drawn(ns, t)
        T.truthy(from and near3(from, FROM) and near3(to, TO), "the frame draws them")

        local pt = previewText(ns, name)
        local pfrom, pto = drawn(ns, pt)
        T.truthy(pfrom and near3(pfrom, FROM) and near3(pto, TO), "the preview draws them")
        ns.Workspace.Close()

        control(ns, name, START).reset.run()
        control(ns, name, END).reset.run()
        T.eq(rawget(inst.Saved(), "powerText.from"), nil, "the start's reset")
        T.eq(rawget(inst.Saved(), "powerText.to"), nil, "the end's reset")

        control(ns, name, "Power value color").reset.run()
        T.falsy(drawn(ns, t), "Solid again: no gradient")
        T.eq(table.concat(stub.errors, "\n"), "")
    end)

    T.test("secondary gradient: " .. name .. "'s twin takes the power value's opacity and hides with it", function()
        stub.AlphaRule = true
        local ns, inst = world(name)
        local t = inst.Frame().text.powerText
        control(ns, name, "Power value color").set("class")
        control(ns, name, "Power value opacity (%)").set(40)
        local _, _, s = drawn(ns, t)
        T.truthy(s, "the gradient draws")
        T.truthy(math.abs(t:GetAlpha() - 0.4) < 1e-3, "the text at 40%")
        T.truthy(math.abs(s.top:GetAlpha() - 0.4) < 1e-3, "its twin at 40%")
        inst.Set("showPowerText", false)
        T.falsy(s.top:IsShown(), "hidden with the text")
        stub.AlphaRule = false
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

T.test("secondary gradient: a secret focus power takes the gradient over its widest form", function()
    local ns, inst = world("focus")
    local t = inst.Frame().text.powerText
    inst.Set("powerFormat", "valuemax")
    control(ns, "focus", "Power value color").set("class")
    stub.EnterCombat()
    stub.units.focus.power = stub.Secret(30)
    stub.units.focus.maxPower = stub.Secret(100)
    stub.FireEvent("UNIT_POWER_FREQUENT", "focus", "RAGE")
    local s = ns.Render.TextGradientState(t)
    T.eq(s.count, nil, "the secret text is not counted")
    T.eq(stub.Text(s.top), stub.Text(t), "the twin shows the same secret text")
    T.eq(s.n, #"100 / 100", "the last plain maximum in full")
    T.eq(stub.secretArgErrors or 0, 0, "no secret refused")
    T.eq(table.concat(stub.errors, "\n"), "")
    stub.LeaveCombat()
end)

T.test("secondary gradient: a polled druid that turns from mana to rage fades over rage's widest form", function()
    local _, ns = TW.load({ on = true, target = TW.mob({}), tot = TW.ally({ class = "DRUID" }) })
    local u = stub.units.targettarget
    u.mana, u.maxMana = 3000, 5000
    local inst = ns.Player.TargetTarget
    for k, v in pairs({ showPower = true, showPowerText = true, powerFormat = "full" }) do inst.Set(k, v) end
    control(ns, "targettarget", "Power value color").set("class")
    TW.poll(ns, 5)
    T.eq(ns.Render.TextGradientState(inst.Frame().text.powerText).n, #"5,000", "mana")
    u.powerType, u.powerToken, u.power, u.maxPower = 1, "RAGE", stub.Secret(30), 100
    TW.poll(ns, 5)
    T.eq(ns.Render.TextGradientState(inst.Frame().text.powerText).n, #"100", "rage")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("secondary gradient: a percent whose maximum was never seen fades over its own widest form", function()
    local ns, inst = world("focus")
    inst.Set("powerFormat", "percent")
    control(ns, "focus", "Power value color").set("class")
    stub.EnterCombat()
    local u = W.mob({})
    u.guid, u.power, u.maxPower = "Creature-0-0-0-0-99-0", stub.Secret(30), stub.Secret(100)
    stub.units.focus = u
    stub.FireEvent("PLAYER_FOCUS_CHANGED")
    local t = inst.Frame().text.powerText
    for sign, n in pairs({ [true] = 4, [false] = 3 }) do
        inst.Set("powerPercentSign", sign)
        T.eq(ns.Render.TextGradientState(t).n, n, "with the sign: " .. tostring(sign))
    end
    T.eq(table.concat(stub.errors, "\n"), "")
    stub.LeaveCombat()
end)

T.test("secondary gradient: the Player's power value offers no gradient and takes no twin", function()
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST",
            level = 60 } })
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local P = ns.Player
    P.Set("showPowerText", true)
    P.Set("powerText.source", "class")
    local t = P.Frame().text.powerText
    T.falsy(ns.Render.TextGradientState(t).on, "Class color stays one color")
    T.falsy(P.Set("powerText.from", FROM), "no gradient end to store")
    T.eq(table.concat(stub.errors, "\n"), "")
end)
