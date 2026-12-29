local stub = require("stub")
local W = require("secondary_world")
local TW = require("tot_world")
require("former_look").Use()
local load, mob, beast = W.load, W.mob, W.beast

-- Codex's fourth review of the secondary frames (docs/tasks/p2-secondary.yaml, fix pass 4;
-- temp/reviews/p2-secondary-round4.md): each finding's reproduction, written before its fix.
-- C1 (the Player's instant label) is in test_player_cast_round2.lua.

local function near(a, b, what, tol)
    T.truthy(type(a) == "number" and math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function instOf(ns, name)
    return name == "targettarget" and ns.Player.TargetTarget or name == "focus" and ns.Player.Focus or ns.Player.Pet
end

-- A secondary instance's world, set(DUI, ns) run before its switch turns on.
local function world(name, set)
    local DUI, ns
    if name == "targettarget" then
        DUI, ns = TW.load({ on = false, tot = mob() })
    elseif name == "focus" then
        DUI, ns = load({ focus = mob() })
    else
        DUI, ns = load({ pet = beast() })
    end
    if set then set(DUI, ns) end
    ns.mod.db[name].enabled = true
    local inst = instOf(ns, name)
    inst.Apply()
    return DUI, ns, inst
end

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

-- == C2: the target of target's caption follows the rail's height and switch in a fight ==

local function captionClear(inst, what)
    local f = inst.Frame()
    local cb = f.boxes.caption
    local bottom = cb.top + cb.px
    T.truthy(f.railBox ~= nil, what .. ": the rail drawn")
    T.truthy(bottom <= f.railBox.t + 1e-6, what .. ": the caption ends above the rail's top: " .. bottom .. " vs " .. f.railBox.t)
    return cb.top
end

local function fight(ns)
    stub.secure = true
    stub.errors = {}
    stub.EnterCombat()
end

local function after(ns, inst)
    TW.poll(ns, 12)
    captionClear(inst, "after twelve polls")
    stub.LeaveCombat()
    stub.RunTimers()
    stub.secure = false
    local top = captionClear(inst, "after the fight")
    local f = inst.Frame()
    T.truthy(f.px.head >= -f.boxes.caption.top - 1, "the head room covers it after the fight")
    T.eq(table.concat(stub.errors, "\n"), "")
    return top
end

T.test("fix4 C2: Rail height in a fight lifts the caption at once; its reset lowers it; head room follows", function()
    local _, ns, inst = world("targettarget", function(_, ns)
        ns.Layout.Store("targettarget")["caption.show"] = true
    end)
    inst.Set("rail.height", nil)
    local first = captionClear(inst, "first")
    fight(ns)
    control(ns, "targettarget", "Rail height (px)", 30)
    local during = captionClear(inst, "taller in the fight")
    T.truthy(during < first, "the caption rose: " .. during .. " vs " .. first)
    TW.poll(ns, 12)
    captionClear(inst, "taller after twelve polls")
    inst.Set("rail.height", nil)
    local reset = captionClear(inst, "reset in the fight")
    near(reset, first, "the reset caption is back", 1e-6)
    control(ns, "targettarget", "Rail height (px)", 30)
    local top = after(ns, inst)
    near(top, during, "the fight's place stands", 1e-6)
end)

T.test("fix4 C2: Name rail turned on in a fight lifts the caption at once; head room follows", function()
    local _, ns, inst = world("targettarget", function(_, ns)
        local st = ns.Layout.Store("targettarget")
        st["caption.show"], st["rail.on"] = true, false
    end)
    local f = inst.Frame()
    local first = f.boxes.caption.top
    T.truthy(f.railBox == nil, "no rail at first")
    fight(ns)
    control(ns, "targettarget", "Name rail", true)
    local during = captionClear(inst, "rail on in the fight")
    T.truthy(during < first, "the caption rose: " .. during .. " vs " .. first)
    local top = after(ns, inst)
    near(top, during, "the fight's place stands", 1e-6)
end)

-- == C3: a color change in a fight takes its shadow and its split at once ==
-- Every source defaults to the black shadow; Class (dark) splits at the fill edge
-- (docs/tasks/text-split.yaml).

-- The percent's shadow: r + g + b and alpha.
local function edge(fs)
    local c = fs.__shadowColor or { 0, 0, 0, 0 }
    return c[1] + c[2] + c[3], c[4]
end

for _, name in ipairs({ "targettarget", "focus", "pet" }) do
    T.test("fix4 C3: " .. name .. "'s percent color changed in a fight takes its shadow at once", function()
        local _, ns, inst = world(name)
        local fs = inst.Frame().text.percent
        local function is(split, what)
            local s, al = edge(fs)
            near(s, 0, what .. ": black")
            near(al, 0.9, what .. ": at 90%")
            T.eq(ns.Render.TextSplitState(fs).on, split, what .. ": split")
        end
        is(true, "Class (dark) at first")
        fight(ns)
        control(ns, name, "Percent color", "custom")
        is(false, "Solid in the fight")
        control(ns, name, "Percent color", "class")
        is(false, "Gradient in the fight")
        local top = ns.Render.TextGradientState(fs).top
        T.truthy(top and top:IsShown(), "the twin draws the gradient")
        near(top.__shadowColor and top.__shadowColor[4] or 0, 0, "the twin casts none")
        control(ns, name, "Percent color", "classdark")
        is(true, "Class (dark) in the fight")
        stub.FireEvent("UNIT_HEALTH", name)
        if name == "targettarget" then TW.poll(ns, 12) end
        is(true, "after events")
        stub.LeaveCombat()
        stub.RunTimers()
        stub.secure = false
        is(true, "after the fight")
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

T.test("fix4 C3: a shadow the player set keeps its color and opacity through a color change in a fight", function()
    local _, ns, inst = world("focus")
    inst.Set("percent.shadowColor", { 0.2, 0.3, 0.4 })
    inst.Set("percent.shadowAlpha", 0.7)
    local fs = inst.Frame().text.percent
    fight(ns)
    control(ns, "focus", "Percent color", "custom")
    local c = fs.__shadowColor
    near(c[1] + c[2] + c[3], 0.9, "its color")
    near(c[4], 0.7, "its opacity")
    inst.Set("percent.shadow", false)
    stub.LeaveCombat()
    stub.RunTimers()
    stub.secure = false
    stub.EnterCombat()
    control(ns, "focus", "Percent color", "classdark")
    near(fs.__shadowColor[4], 0, "a shadow turned off stays off")
    stub.LeaveCombat()
end)
