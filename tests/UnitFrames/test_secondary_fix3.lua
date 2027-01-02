local stub = require("stub")
local W = require("secondary_world")
local TW = require("tot_world")
require("former_look").Use()
local load, mob, beast = W.load, W.mob, W.beast

-- Codex's third review of the secondary frames (docs/tasks/p2-secondary.yaml, fix pass 3;
-- temp/reviews/p2-secondary-round3.md): each finding's reproduction, written before its fix.

local function near(a, b, what, tol)
    T.truthy(type(a) == "number" and math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function instOf(ns, name)
    return name == "targettarget" and ns.Player.TargetTarget or name == "focus" and ns.Player.Focus or ns.Player.Pet
end

-- A secondary instance's world, set(DUI, ns) run before its switch turns on. Each unit has power
-- 30 of 100.
local function world(name, set)
    local DUI, ns
    if name == "targettarget" then
        DUI, ns = TW.load({ on = false, tot = mob() })
    elseif name == "focus" then
        DUI, ns = load({ focus = mob() })
    else
        DUI, ns = load({ pet = beast() })
    end
    stub.units[name].power = 30
    if set then set(DUI, ns) end
    ns.mod.db[name].enabled = true
    local inst = instOf(ns, name)
    inst.Apply()
    return DUI, ns, inst
end

-- The client's percent curves as a plain step at the unit's percent, answered secret, around fn.
-- Power evaluates at UnitPower / UnitPowerMax; health at the unit's pct.
local function withCurves(fn)
    local was = { cu = _G.C_CurveUtil, upp = _G.UnitPowerPercent, uhp = _G.UnitHealthPercent, pt = Enum.PowerType }
    Enum.PowerType = Enum.PowerType or { Mana = 0 }
    _G.C_CurveUtil = { CreateCurve = function()
        local c = { points = {} }
        function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
        function c:SetType() end
        return c
    end }
    local function step(curve, x)
        local y = curve.points[1][2]
        for _, p in ipairs(curve.points) do if x >= p[1] then y = p[2] end end
        return stub.Secret(y)
    end
    _G.UnitPowerPercent = function(u, kind, _, curve)
        local x = stub.Plain(UnitPower(u, kind)) / math.max(1, stub.Plain(UnitPowerMax(u, kind)))
        if type(curve) ~= "table" then return x * 100 end
        return step(curve, x)
    end
    _G.UnitHealthPercent = function(u, predicted, curve)
        local x = stub.Plain(was.uhp(u, predicted)) / 100
        if type(curve) ~= "table" then return was.uhp(u, predicted, curve) end
        return step(curve, x)
    end
    stub.AlphaRule = true
    local ok, err = pcall(fn)
    stub.AlphaRule = false
    _G.C_CurveUtil, _G.UnitPowerPercent, _G.UnitHealthPercent, Enum.PowerType = was.cu, was.upp, was.uhp, was.pt
    if not ok then error(err, 0) end
end

local function alpha(fs) return stub.Plain(fs:GetAlpha()) end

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

-- One power read at power p: the event on focus and pet, a full poll on the target of target.
local function powerRead(ns, name, p)
    stub.units[name].power = p
    if name == "targettarget" then return TW.poll(ns, ns.Player.POLL_FULL) end
    stub.FireEvent("UNIT_POWER_FREQUENT", name, "RAGE")
end

-- == B2: the power value stays hidden at full through every repaint ==

for _, name in ipairs({ "targettarget", "focus", "pet" }) do
    T.test("fix3 B2: " .. name .. "'s power value hides at full through unit events and paint controls", function()
        withCurves(function()
            local _, ns, inst = world(name, function(DUI)
                DUI:Set("UnitFrames", name .. ".showPowerText", true)
                DUI:Set("UnitFrames", name .. ".hideFullPower", true)
            end)
            inst.Set("showPower", true)
            inst.Set("powerText.alpha", 0.4)
            T.eq(inst.Settings().hideFullPower, true, "Daylight UI's hide at full")
            local t = inst.Frame().text.powerText
            T.truthy(t:IsShown(), "the value shows")

            powerRead(ns, name, 30)
            near(alpha(t), 0.4, "partial: its opacity", 1e-3)
            powerRead(ns, name, 100)
            near(alpha(t), 0, "full: hidden")

            -- The unit's own events (focus and pet) repaint the colors; each leaves it hidden,
            -- and a power read after each keeps it so.

            if name ~= "targettarget" then
                for _, e in ipairs({ "UNIT_FLAGS", "UNIT_FACTION", "UNIT_HEALTH" }) do
                    stub.FireEvent(e, name)
                    near(alpha(t), 0, e .. " at full: hidden")
                    powerRead(ns, name, 100)
                    near(alpha(t), 0, e .. ", then a power read: hidden")
                end
                stub.FireEvent("UNIT_FLAGS", name)
                powerRead(ns, name, 30)
                near(alpha(t), 0.4, "partial after UNIT_FLAGS: its opacity", 1e-3)
                stub.FireEvent("UNIT_FACTION", name)
                near(alpha(t), 0.4, "UNIT_FACTION below full: its opacity", 1e-3)
                powerRead(ns, name, 100)
            else
                TW.poll(ns, 2 * ns.Player.POLL_FULL)
                near(alpha(t), 0, "the polls at full: hidden")
            end

            -- A paint-only control (no power change) keeps it hidden at full, and its opacity
            -- below full.

            control(ns, name, "Power fill opacity (%)", 60)
            near(alpha(t), 0, "Power fill opacity at full: hidden")
            powerRead(ns, name, 100)
            near(alpha(t), 0, "then a power read: hidden")
            powerRead(ns, name, 30)
            control(ns, name, "Power fill opacity (%)", 80)
            near(alpha(t), 0.4, "Power fill opacity below full: its opacity", 1e-3)
            powerRead(ns, name, 30)
            near(alpha(t), 0.4, "then a power read: its opacity", 1e-3)
            T.eq(table.concat(stub.errors, "\n"), "")
        end)
    end)
end

-- == A1: the Player and the Target take their configured power and percent opacity ==

local function playerWorld()
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST",
            level = 60 } })
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return ns, ns.Player, "player", "MANA"
end

local function targetWorld()
    local _, ns = require("target_world").load({ on = true, target = mob({ health = 62, pct = 62 }) })
    return ns, ns.Player.Target, "target", "RAGE"
end

for _, make in ipairs({ { "Player", playerWorld }, { "Target", targetWorld } }) do
    T.test("fix3 A1: the " .. make[1] .. " draws its power value and percent at their set opacity", function()
        withCurves(function()
            local _, inst, unit, token = make[2]()
            local f = inst.Frame()
            inst.Set("showPowerText", true)
            inst.Set("powerText.alpha", 0.25)
            stub.FireEvent("UNIT_POWER_FREQUENT", unit, token)
            near(alpha(f.text.powerText), 0.25, "the power value at 25%", 1e-3)
            stub.FireEvent("UNIT_FLAGS", unit)
            near(alpha(f.text.powerText), 0.25, "the power value after UNIT_FLAGS", 1e-3)

            inst.Set("showPercent", true)
            inst.Set("hideFullHealth", true)
            inst.Set("percent.alpha", 0.6)
            stub.FireEvent("UNIT_HEALTH", unit)
            near(alpha(f.text.percent), 0.6, "the percent below full at 60%", 1e-3)
            stub.units[unit].health, stub.units[unit].pct = stub.units[unit].maxHealth, 100
            stub.FireEvent("UNIT_HEALTH", unit)
            near(alpha(f.text.percent), 0, "the percent at full: hidden")
            T.eq(table.concat(stub.errors, "\n"), "")
        end)
    end)
end

-- == C1: the focus's spell label, turned back on in a cast, shows the spell ==

local function cast()
    stub.units.focus.cast = { name = "Frostbolt", spellID = 116, duration = stub.Duration(3), notInterruptible = true }
    stub.FireEvent("UNIT_SPELLCAST_START", "focus", "Cast-1", 116)
end

local function settle(Ca)
    for _ = 1, 12 do
        if Ca.revealer.__scripts and Ca.revealer.__scripts.OnUpdate then stub.RunOnUpdate(Ca.revealer, 0.05) end
    end
end

local function drawn(b) return b.label:IsShown() and stub.Text(b.label) or "" end

T.test("fix3 C1: Daylight UI's spell label off then on in a cast: empty, then the spell; the cast runs on", function()
    local _, ns, inst = world("focus", function(DUI) DUI:Set("UnitFrames", "focusCastbar.spell.show", false) end)
    cast()
    settle(inst.cast)
    local b = inst.cast.bar
    T.truthy(inst.cast.holder:IsShown(), "the cast shows")
    T.eq(drawn(b), "", "label off: nothing drawn")
    local taken = inst.cast.Taken()

    T.truthy(ns.me.SetSetting("UnitFrames", "focusCastbar.spell.show", true))
    settle(inst.cast)
    T.eq(drawn(b), "Frostbolt", "label on in the cast: the spell")
    T.truthy(inst.cast.holder:IsShown(), "the cast still shows")
    T.eq(inst.cast.Taken(), taken, "ownership unchanged")

    T.truthy(ns.me.SetSetting("UnitFrames", "focusCastbar.spell.show", false))
    settle(inst.cast)
    T.eq(drawn(b), "", "label off again: nothing drawn")
    T.truthy(ns.me.SetSetting("UnitFrames", "focusCastbar.spell.show", true))
    settle(inst.cast)
    T.eq(drawn(b), "Frostbolt", "on again: the spell")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("fix3 C1: PenUltimate UI's own spell label switch off then on in a cast: empty, then the spell", function()
    local _, _, inst = world("focus")
    cast()
    settle(inst.cast)
    local b = inst.cast.bar
    T.eq(drawn(b), "Frostbolt", "on: the spell")
    T.truthy(inst.Set("castSpell.show", false))
    settle(inst.cast)
    T.eq(drawn(b), "", "off in the cast: nothing drawn")
    T.truthy(inst.Set("castSpell.show", true))
    settle(inst.cast)
    T.eq(drawn(b), "Frostbolt", "on again in the cast: the spell")
    T.truthy(inst.cast.holder:IsShown(), "the cast still shows")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == C2: the target of target's caption stays clear of its rail in a fight ==

local function captionClear(inst, what)
    local f = inst.Frame()
    local cb = f.boxes.caption
    local bottom = cb.top + cb.px
    T.truthy(bottom <= f.railBox.t + 1e-6, what .. ": the caption ends above the rail's top: " .. bottom .. " vs " .. f.railBox.t)
    return cb.top
end

T.test("fix3 C2: Rail Y in a fight moves the caption with the rail at once; head room follows after", function()
    local _, ns, inst = world("targettarget", function(_, ns)
        ns.Layout.Store("targettarget")["caption.show"] = true
    end)
    local first = captionClear(inst, "first")
    stub.secure = true
    stub.errors = {}
    stub.EnterCombat()
    control(ns, "targettarget", "Rail Y", 10)
    local during = captionClear(inst, "in the fight")
    T.truthy(during < first, "the caption rose in the fight: " .. during .. " vs " .. first)
    TW.poll(ns, 12)
    captionClear(inst, "after twelve polls")
    stub.LeaveCombat()
    stub.RunTimers()
    stub.secure = false
    local after = captionClear(inst, "after the fight")
    near(after, during, "the fight's place stands", 1e-6)
    local f = inst.Frame()
    T.truthy(f.px.head >= -f.boxes.caption.top - 1, "the head room covers it after the fight")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == Class (dark) on the focus's and pet's pages (docs/tasks/text-classdark.yaml, merged in) ==

for _, name in ipairs({ "focus", "pet" }) do
    T.test("fix3 merge: " .. name .. "'s percent and name take Class (dark); its page offers it and Solid", function()
        local _, ns, inst = world(name)
        local S, f = ns.Style, inst.Frame()
        T.eq(inst.Settings()["percent.source"], "classdark", "the percent's default")
        T.eq(inst.Settings()["name.source"], "classdark", "the in-body name's default")
        local r, g, b = f.text.percent:GetTextColor()
        local pair = name == "pet" and S.M028.reactions.FRIENDLY or S.M028.reactions.HOSTILE
        local want = S.DarkInk(pair[2], S.TEXT_DARK.darkness)
        near(r, want[1], "red", 2e-3)
        near(g, want[2], "green", 2e-3)
        near(b, want[3], "blue", 2e-3)
        local found = {}
        W.visit(ns, name, function(c) if c.o.label then found[c.o.label] = c end end)
        T.eq(found["Percent color"].o.get(), "classdark", "the dropdown shows it")
        T.falsy(found["Percent darkness (%)"].o.disabled(), "its darkness is live")
        found["Percent color"].o.set("custom")
        T.eq(inst.Settings()["percent.source"], "neutral", "Solid")
        T.truthy(found["Percent darkness (%)"].o.disabled(), "its darkness rests")
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end
