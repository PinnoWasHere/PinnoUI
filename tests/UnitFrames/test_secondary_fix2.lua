local stub = require("stub")
local W = require("secondary_world")
local TW = require("tot_world")
local load, mob, ally, beast = W.load, W.mob, W.ally, W.beast

-- Codex's second review of the secondary frames (docs/tasks/p2-secondary.yaml, fix pass 2;
-- temp/reviews/p2-secondary-round2.md): each finding's reproduction, written before its fix.

local function near(a, b, what, tol)
    T.truthy(type(a) == "number" and math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a and a[i], b[i], (what or "color") .. " [" .. i .. "]", 2e-3) end
end

local function instOf(ns, name)
    return name == "targettarget" and ns.Player.TargetTarget or name == "focus" and ns.Player.Focus or ns.Player.Pet
end

-- A secondary instance's world, set(DUI, ns) run before its switch turns on.
local function world(name, set, o)
    o = o or {}
    local DUI, ns
    if name == "targettarget" then
        DUI, ns = TW.load({ on = false, tot = o.tot or ally() })
    elseif name == "focus" then
        DUI, ns = load({ focus = o.focus or mob() })
    else
        DUI, ns = load({ pet = o.pet == nil and beast() or o.pet or nil })
    end
    if set then set(DUI, ns) end
    ns.mod.db[name].enabled = true
    local inst = instOf(ns, name)
    inst.Apply()
    return DUI, ns, inst
end

-- == B1: a focus cast placement change in a fight keeps one cast bar on screen ==

local function cast()
    stub.units.focus.cast = { name = "Frostbolt", spellID = 116, duration = stub.Duration(3), notInterruptible = true }
    stub.FireEvent("UNIT_SPELLCAST_START", "focus", "Cast-1", 116)
end

local function settle(Ca)
    for _ = 1, 40 do
        if Ca.revealer.__scripts and Ca.revealer.__scripts.OnUpdate then stub.RunOnUpdate(Ca.revealer, 0.02) end
    end
end

-- How many focus cast bars show the cast: Daylight UI's attached, its detached, PenUltimate UI's.
local function bars(DUI, inst)
    local uf = DUI:GetModule("UnitFrames").ns
    local function seen(bar)
        local f = bar and (bar.frame or bar)
        return f and type(f.IsVisible) == "function" and f:IsVisible() == true or false
    end
    local a, d, p = seen(uf.focusCastbar), seen(uf.focusCastbarFree), inst.cast.holder:IsVisible() == true
    return (a and 1 or 0) + (d and 1 or 0) + (p and 1 or 0), a, d, p
end

for _, other in ipairs({ "free", "below" }) do
    T.test("fix2 B1: focus cast power -> " .. other .. " -> power in a fight: one bar throughout", function()
        local DUI, ns, inst = world("focus")
        local me = ns.me
        cast()
        settle(inst.cast)
        local n, _, _, p = bars(DUI, inst)
        T.eq(n, 1, "before the fight: one bar")
        T.truthy(p, "before the fight: PenUltimate UI's")

        stub.secure = true
        stub.EnterCombat()
        T.truthy(me.SetSetting("UnitFrames", "focusCastbar.at", other), "the change is saved")
        settle(inst.cast)
        n, _, _, p = bars(DUI, inst)
        T.eq(n, 1, "in the fight after -> " .. other .. ": one bar")
        T.truthy(p, "in the fight: PenUltimate UI's keeps it until Daylight UI's layout runs")

        stub.LeaveCombat()
        stub.RunTimers()
        settle(inst.cast)
        n, _, _, p = bars(DUI, inst)
        T.eq(n, 1, "after the fight: one bar")
        T.falsy(p, "after the fight: Daylight UI's " .. other .. " bar")

        stub.EnterCombat()
        T.truthy(me.SetSetting("UnitFrames", "focusCastbar.at", "power"), "back inside, saved")
        settle(inst.cast)
        n, _, _, p = bars(DUI, inst)
        T.eq(n, 1, "in the fight after -> power: one bar")
        T.falsy(p, "in the fight: Daylight UI's bar keeps it")

        stub.LeaveCombat()
        stub.RunTimers()
        settle(inst.cast)
        n, _, _, p = bars(DUI, inst)
        T.eq(n, 1, "after the fight: one bar")
        T.truthy(p, "after the fight: PenUltimate UI's shows the cast in progress")
        stub.secure = false
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end


-- == B4: the power value keeps its opacity through every power refresh ==

-- Sets the page's control labelled label on module to v.
local function control(ns, module, label, v)
    local hit = false
    W.visit(ns, module, function(c)
        if not hit and c.o.label == label then
            c.o.set(v)
            hit = true
        end
    end)
    T.truthy(hit, module .. ": the control " .. label)
end

-- One power read for the unit: the event on focus and pet, the poll on the target of target.
local function powerRead(ns, name)
    if name == "targettarget" then return TW.poll(ns, 2) end
    stub.units[name].power = 30
    stub.FireEvent("UNIT_POWER_FREQUENT", name, "MANA")
end

for _, name in ipairs({ "targettarget", "focus", "pet" }) do
    T.test("fix2 B4: " .. name .. "'s power value opacity holds through a power read, hide at full on and off", function()
        stub.AlphaRule = true
        local _, ns, inst = world(name)
        inst.Set("showPower", true)
        inst.Set("showPowerText", true)
        local t = inst.Frame().text.powerText
        for _, hide in ipairs({ false, true }) do
            inst.Set("hideFullPower", hide)
            control(ns, name, "Power value opacity (%)", 0)
            T.eq(inst.Settings()["powerText.alpha"], 0, "stored")
            near(t:GetAlpha(), 0, name .. " hide " .. tostring(hide) .. ": after the control")
            powerRead(ns, name)
            near(t:GetAlpha(), 0, name .. " hide " .. tostring(hide) .. ": after a power read")
            control(ns, name, "Power value opacity (%)", 40)
            powerRead(ns, name)
            near(t:GetAlpha(), 0.4, name .. " hide " .. tostring(hide) .. ": 40% after a power read", 1e-3)
        end
        stub.AlphaRule = false
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

T.test("fix2 B4: the Player's power value keeps its opacity through a power event; full by default", function()
    stub.AlphaRule = true
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST",
            level = 60 } })
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local P = ns.Player
    P.Set("showPowerText", true)
    local t = P.Frame().text.powerText
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    near(t:GetAlpha(), 1, "the default")
    P.Set("powerText.alpha", 0.25)
    stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    near(t:GetAlpha(), 0.25, "its own opacity after a power event", 1e-3)
    stub.AlphaRule = false
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == B3: a saved target of target name gradient reaches the rail ==

local FROM, TO = { 0.1, 0.2, 0.3 }, { 0.4, 0.5, 0.6 }

-- The rail name's drawn ends: the twin's color (from) and the text's own (to), or nil, to.
local function drawnEnds(ns, fs)
    local s = ns.Render.TextGradientState(fs)
    local r, g, b = fs:GetTextColor()
    if not s.on then return nil, { r, g, b } end
    local fr, fg, fb = s.top:GetTextColor()
    return { fr, fg, fb }, { r, g, b }
end

local function findControl(ns, label)
    local found
    W.visit(ns, "targettarget", function(c) if c.o.label == label then found = found or c end end)
    return found
end

T.test("fix2 B3: saved name.from and name.to draw on the rail; each rail end overrides alone", function()
    local _, ns, inst = world("targettarget", function(_, ns)
        local s = ns.Layout.Store("targettarget")
        s["rail.on"] = true
        s["name.source"], s["name.from"], s["name.to"] = "class", { FROM[1], FROM[2], FROM[3] }, { TO[1], TO[2], TO[3] }
    end, { tot = ally() })
    local fs = inst.Frame().rail.name
    local from, to = drawnEnds(ns, fs)
    sameColor(from, FROM, "drawn start, the saved name.from")
    sameColor(to, TO, "drawn end, the saved name.to")
    local _, pf, pt = inst.TextColors("rail.name", inst.Settings())
    sameColor(pf, FROM, "the page's start picker")
    sameColor(pt, TO, "the page's end picker")

    local mine = { 0.9, 0.1, 0.1 }
    T.truthy(inst.Set("rail.name.from", mine))
    from, to = drawnEnds(ns, fs)
    sameColor(from, mine, "an explicit rail start wins")
    sameColor(to, TO, "the end keeps the saved name.to")
    T.truthy(inst.Reset("rail.name.from"))
    from = drawnEnds(ns, fs)
    sameColor(from, FROM, "reset: the saved name.from again")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("fix2 B3: Solid on the rail name's color sticks over an inherited Gradient; reset gives it back", function()
    local _, ns, inst = world("targettarget", function(_, ns)
        local s = ns.Layout.Store("targettarget")
        s["rail.on"] = true
        s["name.source"], s["name.from"], s["name.to"] = "class", { FROM[1], FROM[2], FROM[3] }, { TO[1], TO[2], TO[3] }
    end, { tot = ally() })
    local fs = inst.Frame().rail.name
    local pick = findControl(ns, "Rail name color")
    T.truthy(pick, "the dropdown")
    T.eq(pick.o.get(), "class", "inherited Gradient")
    pick.o.set("custom")
    pick = findControl(ns, "Rail name color")
    T.eq(pick.o.get(), "custom", "Solid now")
    local solid = findControl(ns, "Rail name solid color")
    T.falsy(solid.o.disabled(), "the Solid picker is live")
    local from = drawnEnds(ns, fs)
    T.eq(from, nil, "no gradient drawn")
    T.falsy(pick.o.reset.isDefault(), "a choice of the player's")

    solid.o.set({ 0.3, 0.7, 0.2 })
    local _, to = drawnEnds(ns, fs)
    sameColor(to, { 0.3, 0.7, 0.2 }, "its own Solid color")

    findControl(ns, "Rail name solid color").o.reset.run()
    pick = findControl(ns, "Rail name color")
    pick.o.reset.run()
    T.eq(findControl(ns, "Rail name color").o.get(), "class", "reset: the inherited Gradient")
    local f2, t2 = drawnEnds(ns, fs)
    sameColor(f2, FROM, "reset: the saved start")
    sameColor(t2, TO, "reset: the saved end")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == C1: the target of target's caption moves with its rail ==

local function clear(inst, what)
    local f = inst.Frame()
    local cb = f.boxes.caption
    local bottom = cb.top + cb.px
    T.truthy(bottom <= f.railBox.t + 1e-6, what .. ": the caption ends above the rail's top: " .. bottom .. " vs " .. f.railBox.t)
    T.truthy(f.px.head >= -cb.top - 1, what .. ": the head room covers it: " .. f.px.head .. " vs " .. -cb.top)
    return cb.top
end

T.test("fix2 C1: moving the rail up or resetting it lays the caption and head room out at once", function()
    local _, _, inst = world("targettarget", function(_, ns)
        local s = ns.Layout.Store("targettarget")
        s["caption.show"], s["rail.on"] = true, true
    end)
    local first = clear(inst, "first")
    T.truthy(inst.Set("rail.y", 10))
    local up = clear(inst, "rail up 10")
    T.truthy(up < first, "the caption rose: " .. up .. " vs " .. first)
    T.truthy(inst.Reset("rail.y"))
    near(clear(inst, "reset"), first, "reset: back where it was", 1e-6)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("fix2 C1: in a fight the rail moves at once and the caption follows when it ends, nothing refused", function()
    local _, _, inst = world("targettarget", function(_, ns)
        local s = ns.Layout.Store("targettarget")
        s["caption.show"], s["rail.on"] = true, true
    end)
    local first = clear(inst, "first")
    stub.secure = true
    stub.errors = {}
    stub.EnterCombat()
    T.truthy(inst.Set("rail.y", 10))
    stub.LeaveCombat()
    stub.RunTimers()
    stub.secure = false
    T.truthy(clear(inst, "after the fight") < first, "the caption rose after the fight")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == C2: the pet's fitted name follows the occupant's widest health text ==

-- The name's width now, and after a full layout (the factory's own answer).
local function nameWidths(inst)
    local fs = inst.Frame().text.name
    local now = fs:GetWidth()
    inst.Layout()
    return now, fs:GetWidth()
end

T.test("fix2 C2: a pet summoned into an empty frame, another pet and a new maximum each refit the name", function()
    local _, ns, inst = world("pet", function(DUI)
        DUI:Set("UnitFrames", "pet.healthText", "fullmax")
    end, { pet = false })
    T.eq(inst.Store().healthText, "fullmax", "follows Daylight UI's pet health text")

    W.repet(beast({ health = 9231 }))
    stub.units.pet.maxHealth = 9437
    stub.FireEvent("UNIT_MAXHEALTH", "pet")
    local now, laid = nameWidths(inst)
    near(now, laid, "summoned: the name's room is the factory's", 1e-6)

    W.repet(beast({ name = "Tiny", health = 12, guid = "Pet-0-1-1-1-2-0000TINY" }))
    stub.units.pet.maxHealth = 15
    stub.FireEvent("UNIT_MAXHEALTH", "pet")
    local small = inst.Frame().text.name:GetWidth()
    now, laid = nameWidths(inst)
    near(small, laid, "another pet: the factory's room", 1e-6)

    stub.units.pet.maxHealth = 1500000
    stub.units.pet.health = 1200000
    stub.FireEvent("UNIT_MAXHEALTH", "pet")
    now, laid = nameWidths(inst)
    near(now, laid, "a new maximum: the factory's room", 1e-6)
    T.truthy(laid < small, "the wider form leaves the name less room: " .. laid .. " vs " .. small)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == B2: Daylight UI's text choices for the unit reach the drawn texts ==

-- The client's full-health curve as a plain step evaluated at the unit's percent
-- (test_player_v2_text's stand-in), around fn.
local function withCurve(fn)
    local was = { cu = _G.C_CurveUtil, uhp = _G.UnitHealthPercent }
    _G.C_CurveUtil = { CreateCurve = function()
        local c = { points = {} }
        function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
        function c:SetType() end
        return c
    end }
    _G.UnitHealthPercent = function(u, predicted, curve)
        local x = stub.Plain(was.uhp(u, predicted)) / 100
        if type(curve) ~= "table" then return was.uhp(u, predicted, curve) end
        local y = curve.points[1][2]
        for _, p in ipairs(curve.points) do if x >= p[1] then y = p[2] end end
        return y
    end
    local ok, err = pcall(fn)
    _G.C_CurveUtil, _G.UnitHealthPercent = was.cu, was.uhp
    if not ok then error(err, 0) end
end

local function focusWith(choices)
    return world("focus", function(DUI)
        for path, v in pairs(choices) do DUI:Set("UnitFrames", path, v) end
    end)
end

T.test("fix2 B2: the focus's native text choices, set before it turns on, draw", function()
    local _, ns, inst = focusWith({ ["focus.showPercent"] = false })
    T.falsy(inst.Frame().text.percent:IsShown(), "showPercent false: no health value")

    _, ns, inst = focusWith({ ["focus.showPowerText"] = true, ["focus.powerFormat"] = "valuemax" })
    local pt = inst.Frame().text.powerText
    T.truthy(pt:IsShown(), "the power value shows")
    T.truthy(tostring(pt:GetText()):find("/", 1, true), "valuemax: " .. tostring(pt:GetText()))

    _, ns, inst = focusWith({ ["focus.nameLimitLen"] = 4 })
    T.eq(inst.Frame().rail.name:GetText(), ns.Player.Cut("Dark Iron Sapper", 4), "the name cut at 4")

    _, ns, inst = focusWith({ ["focus.hideFullHealth"] = true, ["focus.hideFullPower"] = true,
        ["focus.powerPercentSign"] = true })
    local st = inst.Store()
    T.eq(st.hideFullHealth, true, "hideFullHealth")
    T.eq(st.hideFullPower, true, "hideFullPower")
    T.eq(st.powerPercentSign, true, "powerPercentSign")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("fix2 B2: the focus cast bar's spell and clock follow Daylight UI's text switches", function()
    local _, _, inst = focusWith({ ["focusCastbar.spell.show"] = false, ["focusCastbar.time.show"] = false })
    cast()
    settle(inst.cast)
    local b = inst.cast.bar
    T.truthy(inst.cast.holder:IsShown(), "the cast shows")
    T.eq(inst.Store()["castSpell.show"], false, "the spell label off")
    T.eq(inst.Store()["castTime.show"], false, "the clock off")
    T.falsy(b.label:IsShown() and b.label:GetText() == "Frostbolt", "no Frostbolt drawn")
    T.falsy(b.time:IsShown(), "no clock drawn")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("fix2 B2: missing health in the percent's place hides at full, as Daylight UI's does", function()
    stub.AlphaRule = true
    withCurve(function()
        local _, _, inst = world("focus", function(DUI)
            DUI:Set("UnitFrames", "focus.healthText", "missing")
        end, { focus = mob({ health = 100, pct = 100 }) })
        local t = inst.Frame().text.percent
        stub.FireEvent("UNIT_HEALTH", "focus")
        T.truthy(t:IsShown())
        T.eq(stub.Plain(t:GetAlpha()), 0, "hidden at full: " .. tostring(t:GetText()))
        stub.units.focus.health, stub.units.focus.pct = 60, 60
        stub.FireEvent("UNIT_HEALTH", "focus")
        near(stub.Plain(t:GetAlpha()), inst.Store()["percent.alpha"], "below full: its opacity")
    end)
    stub.AlphaRule = false
end)

T.test("fix2 B2: changes while it shows redraw; PenUltimate UI's own value wins; reset follows again", function()
    local DUI, _, inst = world("focus")
    local f = inst.Frame()
    T.truthy(f.text.percent:IsShown(), "Daylight UI's focus shows its value by default")
    DUI:Set("UnitFrames", "focus.showPercent", false)
    T.falsy(f.text.percent:IsShown(), "native off while shown: hidden at once")
    T.truthy(inst.Set("showPercent", true))
    T.truthy(f.text.percent:IsShown(), "PenUltimate UI's true wins")
    T.truthy(inst.Reset("showPercent"))
    T.falsy(f.text.percent:IsShown(), "reset: follows Daylight UI again")
    DUI:Set("UnitFrames", "focus.nameLimitLen", 4)
    T.eq(f.rail.name:GetText(), "Dark", "a name limit while shown")
    DUI:Set("UnitFrames", "focus.showPowerText", true)
    DUI:Set("UnitFrames", "focus.powerFormat", "valuemax")
    T.truthy(tostring(f.text.powerText:GetText()):find("/", 1, true), "valuemax while shown")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("fix2 B2: at Daylight UI's defaults the target of target and pet keep 042-A's value and sign", function()
    for _, name in ipairs({ "targettarget", "pet" }) do
        local DUI, _, inst = world(name)
        T.eq(inst.Store().showPercent, true, name .. ": 042-A's value")
        T.eq(inst.Store().percentSign, true, name .. ": 042-A's sign")
        DUI:Set("UnitFrames", name .. ".percentSign", true)
        DUI:Set("UnitFrames", name .. ".showPercent", true)
        T.eq(inst.Store().showPercent, true, name .. ": the player's own native choice")
    end
end)
