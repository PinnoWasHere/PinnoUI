local stub = require("stub")
local W = require("target_world")

-- The focus's and pet's test world (docs/tasks/p2-secondary.yaml): the Target's world with a
-- unit on "focus" and "pet". o.focus and o.pet are their unit tables (nil: none); o.on names the
-- switch to turn on and apply ("focus" or "pet"; nil: neither).

local function load(o)
    o = o or {}
    local DUI, ns = W.load({ on = false, target = o.target, before = function()
        stub.units.focus = o.focus
        stub.units.pet = o.pet
        if o.before then o.before() end
    end })
    if o.on == "focus" then
        ns.mod.db.focus.enabled = true
        ns.Player.Focus.Apply()
    elseif o.on == "pet" then
        ns.mod.db.pet.enabled = true
        ns.Player.Pet.Apply()
    end
    return DUI, ns
end

-- A hunter's pet: a friendly beast with focus as its power.
local function beast(o)
    o = o or {}
    return { name = o.name or "Duskfang", isPlayer = false, health = o.health or 860, maxHealth = 1000, pct = 86,
        power = 45, maxPower = 100, powerType = 2, powerToken = "FOCUS", level = 60, reaction = 5,
        dead = o.dead, guid = o.guid or "Pet-0-1-1-1-1-0000DUSKFANG" }
end

-- The focus is someone else now: the game's PLAYER_FOCUS_CHANGED and its unit watch.
local function refocus(unit)
    stub.units.focus = unit
    stub.FireEvent("PLAYER_FOCUS_CHANGED")
    stub.UnitWatch()
end

-- The player's pet changed: the game's UNIT_PET on the player and its unit watch.
local function repet(unit)
    stub.units.pet = unit
    stub.FireEvent("UNIT_PET", "player")
    stub.UnitWatch()
end

-- Visits every control on module's pages: fn(control, tab label).
local function visit(ns, module, fn)
    ns.Workspace.Open(module)
    local win = ns.Workspace.Window()
    if win.switch then fn(win.switch, "header") end
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c then fn(c, b.text:GetText()) end
            end
        end
    end
    ns.Workspace.Close()
end

-- Every control with a reset on module's pages but switch, at its default, changed and reset.
-- Returns the labels seen (label -> tab) and the count swept.
local function sweep(ns, module, switch)
    local labels, swept = {}, 0
    visit(ns, module, function(c, tab)
        local o = c.o
        if o.label then labels[o.label] = tab end
        local off = type(o.disabled) == "function" and o.disabled() or type(o.hidden) == "function" and o.hidden()
        if not (o.get and o.set and o.reset) or o.label == switch or off then return end
        T.truthy(o.reset.isDefault(), "at its default: " .. o.label)
        local v = o.get()
        if type(v) == "boolean" then
            o.set(not v)
        elseif type(v) == "table" then
            o.set({ 0.1, 0.2, 0.35 })
        elseif type(v) == "number" then
            o.set(math.abs(v - o.min) > 1e-6 and o.min or o.max)
        else
            local pick
            for _, ch in ipairs(o.choices()) do if ch[1] ~= v then pick = pick or ch[1] end end
            o.set(pick)
        end
        T.falsy(o.reset.isDefault(), "changed: " .. o.label)
        o.reset.run()
        T.truthy(o.reset.isDefault(), "reset: " .. o.label)
        swept = swept + 1
    end)
    return labels, swept
end

return { load = load, beast = beast, refocus = refocus, repet = repet, mob = W.mob, ally = W.ally,
    setting = W.setting, visit = visit, sweep = sweep }
