local stub = require("stub")

-- Damage flash and Healing flash on the Player and the Target (docs/tasks/flash-split.yaml; D15
-- Q8): each switch on its own, each color on its own, the old one switch migrated both ways and
-- never written again, the shared links (global, local, Use global, Follow global, Reset
-- section), the Settings Preview's Hit and Heal, and a reload.

local function player()
    return { name = "Pinno", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function mob()
    return { name = "Dark Iron Sapper", class = "WARRIOR", isPlayer = false, health = 64, maxHealth = 100, pct = 64,
        power = 30, maxPower = 100, powerType = 1, powerToken = "RAGE", level = 58, reaction = 2,
        classification = "normal", guid = "Creature-0-1-1-1-1-0000SAPPER" }
end

-- PinnoUI after login with the Player and the Target on. o.saved: Daylight UI's saved table;
-- o.player, o.target, o.general: saved stores put in place before the frames start.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        if o.saved then _G.DaylightUIDB = o.saved end
        stub.SetUnits({ player = player(), target = mob() })
        stub.SetScreen(5120, 1440, 0.64)
        _G.C_NamePlate = { GetNamePlateForUnit = function() end }
    end })
    for _, id in ipairs({ "player", "target", "general" }) do
        if o[id] then
            ns.mod.db.instances = ns.mod.db.instances or {}
            ns.mod.db.instances[id] = o[id]
        end
    end
    ns.mod.db.player.enabled = true
    ns.mod.db.target.enabled = true
    ns.Player.Apply()
    ns.Player.Target.Apply()
    return DUI, ns
end

local function plain(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in next, v do c[k] = plain(x) end
    return c
end

local function near3(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for i = 1, 3 do if math.abs(a[i] - b[i]) > 1e-9 then return false end end
    return true
end

-- The two units: their instance, unit token and store id.
local UNITS = {
    { name = "player", inst = function(ns) return ns.Player.Production end, unit = "player" },
    { name = "target", inst = function(ns) return ns.Player.Target end, unit = "target" },
}

-- The kinds of flash each combat event starts on u's frame, in order, as Render.MaterialFlash
-- hears them.
local function strikes(ns, u)
    local got, was = {}, ns.Render.MaterialFlash
    local m = u.inst(ns).Frame().health.material
    ns.Render.MaterialFlash = function(mm, kind, o)
        if mm == m then got[#got + 1] = kind end
        return was(mm, kind, o)
    end
    stub.FireEvent("UNIT_COMBAT", u.unit, "WOUND", "", 1, 1)
    ns.Render.MaterialFlashStop(m)
    got[#got + 1] = "|"
    stub.FireEvent("UNIT_COMBAT", u.unit, "HEAL", "", 1, 1)
    ns.Render.MaterialFlashStop(m)
    ns.Render.MaterialFlash = was
    return table.concat(got, "")
end

-- == Each switch alone ==

T.test("flash split: Damage flash and Healing flash each switch only their own flash, Player and Target", function()
    for _, u in ipairs(UNITS) do
        local _, ns = load()
        local I = u.inst(ns)
        T.eq(I.Frame().arch, "v2", u.name .. ": the V2 body")
        T.eq(strikes(ns, u), "hit|heal", u.name .. ": both on by default")
        T.truthy(I.Set("border.damageFlash", false))
        T.eq(strikes(ns, u), "|heal", u.name .. ": Damage flash off, heals still flash")
        T.truthy(I.Set("border.damageFlash", true))
        T.truthy(I.Set("border.healFlash", false))
        T.eq(strikes(ns, u), "hit|", u.name .. ": Healing flash off, hits still flash")
        T.truthy(I.Set("border.damageFlash", false))
        T.eq(strikes(ns, u), "|", u.name .. ": both off, none")
        T.eq(table.concat(stub.errors, "\n"), "", u.name)
    end
end)

T.test("flash split: turning one switch off ends only its own running flash", function()
    for _, u in ipairs(UNITS) do
        local _, ns = load()
        local I = u.inst(ns)
        local fl = I.Frame().health.material.flash
        stub.timeAnimations = true
        stub.FireEvent("UNIT_COMBAT", u.unit, "WOUND", "", 1, 1)
        T.eq(fl.kind, "hit", u.name)
        T.truthy(I.Set("border.healFlash", false))
        T.eq(fl.kind, "hit", u.name .. ": Healing flash off leaves the running hit")
        T.truthy(fl.view.layer:IsShown())
        T.truthy(I.Set("border.damageFlash", false))
        T.isnil(fl.kind, u.name .. ": Damage flash off ends it at once")
        T.falsy(fl.view.layer:IsShown())
        T.truthy(I.Set("border.healFlash", true))
        stub.FireEvent("UNIT_COMBAT", u.unit, "HEAL", "", 1, 1)
        T.eq(fl.kind, "heal", u.name)
        T.truthy(I.Set("border.damageFlash", true))
        T.eq(fl.kind, "heal", u.name .. ": Damage flash on leaves the running heal")
        T.truthy(I.Set("border.healFlash", false))
        T.isnil(fl.kind, u.name .. ": Healing flash off ends the heal")
        stub.timeAnimations = false
    end
end)

-- == Colors ==

T.test("flash split: each flash draws its own color; setting one leaves the other", function()
    for _, u in ipairs(UNITS) do
        local _, ns = load()
        local I = u.inst(ns)
        local m = I.Frame().health.material
        local R1 = ns.Style.R1
        T.truthy(I.Set("border.hitColor", { 1, 0, 0 }))
        stub.FireEvent("UNIT_COMBAT", u.unit, "WOUND", "", 1, 1)
        T.truthy(near3(m.flash.o.color, { 1, 0, 0 }), u.name .. ": the hit in its own color")
        ns.Render.MaterialFlashStop(m)
        stub.FireEvent("UNIT_COMBAT", u.unit, "HEAL", "", 1, 1)
        T.truthy(near3(m.flash.o.color, R1.heal), u.name .. ": the heal keeps its default")
        ns.Render.MaterialFlashStop(m)
        T.truthy(I.Set("border.healColor", { 0, 0, 1 }))
        stub.FireEvent("UNIT_COMBAT", u.unit, "HEAL", "", 1, 1)
        T.truthy(near3(m.flash.o.color, { 0, 0, 1 }), u.name .. ": the heal in its own color")
        ns.Render.MaterialFlashStop(m)
        stub.FireEvent("UNIT_COMBAT", u.unit, "WOUND", "", 1, 1)
        T.truthy(near3(m.flash.o.color, { 1, 0, 0 }), u.name .. ": the hit keeps its own")
    end
end)

-- == Migration ==

-- A store saved before the split: schema 10 and the old one switch.
local function before(on, extra)
    local s = { schema = 10, inherited = true, signalsAdopted = true, sizeRule = 3, architecture = "v2",
        ["border.flash"] = on }
    for k, v in pairs(extra or {}) do s[k] = v end
    return s
end

T.test("flash split: the old switch on gives both on, off gives both off, on Player and Target", function()
    for _, on in ipairs({ true, false }) do
        local _, ns = load({ player = before(on), target = before(on) })
        for _, u in ipairs(UNITS) do
            local st = u.inst(ns).Settings()
            local raw = ns.mod.db.instances[u.name]
            T.isnil(rawget(raw, "border.flash"), u.name .. ": the old key is gone")
            T.eq(rawget(raw, "border.damageFlash"), on, u.name .. ": Damage flash takes " .. tostring(on))
            T.eq(rawget(raw, "border.healFlash"), on, u.name .. ": Healing flash takes " .. tostring(on))
            T.eq(st["border.damageFlash"], on)
            T.eq(st["border.healFlash"], on)
            T.eq(raw.schema, ns.Layout.SCHEMA)
            T.eq(strikes(ns, u), on and "hit|heal" or "|", u.name .. ": draws as migrated")
        end
    end
end)

T.test("flash split: a store without the old key gains nothing; a new key already set keeps its value", function()
    local _, ns = load({ player = before(nil), target = before(false, { ["border.healFlash"] = true }) })
    local p, t = ns.mod.db.instances.player, ns.mod.db.instances.target
    T.isnil(rawget(p, "border.damageFlash"), "untouched: follows its default")
    T.isnil(rawget(p, "border.healFlash"))
    T.eq(ns.Player.Settings()["border.damageFlash"], true)
    T.eq(rawget(t, "border.damageFlash"), false, "the old false reaches the unset key")
    T.eq(rawget(t, "border.healFlash"), true, "the set key keeps its own")
end)

T.test("flash split: the migration runs once, and no edit, reset or link writes the old key", function()
    local _, ns = load({ player = before(false) })
    local raw = ns.mod.db.instances.player
    ns.Layout.Migrate(raw, ns.Player.FOLLOW)
    T.eq(rawget(raw, "border.damageFlash"), false, "a second run changes nothing")
    T.falsy(ns.Player.Set("border.flash", true), "the old key takes no edit")
    T.truthy(ns.Player.Set("border.damageFlash", true))
    T.truthy(ns.Player.Reset("border.healFlash"))
    ns.Links.UseGlobal("player", raw, "border.damageFlash", function(k) return ns.Player.Reset(k) end)
    T.isnil(rawget(raw, "border.flash"), "never written again")
    T.isnil(rawget(ns.mod.db.instances.target or {}, "border.flash"))
end)

T.test("flash split: the old global switch reaches both global keys, off and on", function()
    for _, on in ipairs({ false, true }) do
        local _, ns = load({ general = { schema = 10, font = "Pinline450", ["unit.hitFlash"] = on } })
        local g = ns.mod.db.instances.general
        T.eq(ns.Links.Global("unit.damageFlash"), on)
        T.eq(ns.Links.Global("unit.healFlash"), on)
        T.isnil(rawget(g, "unit.hitFlash"), "the old global key is gone")
        T.eq(rawget(g, "font"), "Pinline450", "the rest stays")
        for _, u in ipairs(UNITS) do
            T.eq(strikes(ns, u), on and "hit|heal" or "|", u.name .. ": follows the migrated global")
        end
    end
end)

-- == Links ==

T.test("flash split: both switches and both colors link to Global appearance on Player and Target", function()
    local _, ns = load()
    local L = ns.Links
    for _, u in ipairs(UNITS) do
        T.eq(L.Of(u.name, "border.damageFlash"), "unit.damageFlash", u.name)
        T.eq(L.Of(u.name, "border.healFlash"), "unit.healFlash", u.name)
        T.eq(L.Of(u.name, "border.hitColor"), "unit.hitColor", u.name)
        T.eq(L.Of(u.name, "border.healColor"), "unit.healColor", u.name)
        T.isnil(L.Of(u.name, "border.flash"), u.name .. ": the old key links to nothing")
    end
    T.isnil(L.GLOBAL["unit.hitFlash"], "the old global key is gone")
    T.eq(L.GLOBAL["unit.damageFlash"].label, "Damage flash")
    T.eq(L.GLOBAL["unit.healFlash"].label, "Healing flash")
end)

T.test("flash split: a global edit reaches both units; a local value wins; Use global, Follow global, Reset", function()
    local _, ns = load()
    local L = ns.Links
    T.truthy(L.SetGlobal("unit.healFlash", false))
    L.Changed("unit.healFlash")
    for _, u in ipairs(UNITS) do
        T.eq(strikes(ns, u), "hit|", u.name .. ": global Healing flash off")
        T.eq(L.Source(u.name, u.inst(ns).Settings(), "border.healFlash"), "global")
    end

    -- The Target's own value wins over the global; the Player keeps following.

    local tI = ns.Player.Target
    T.truthy(tI.Set("border.healFlash", true))
    T.eq(L.Source("target", tI.Settings(), "border.healFlash"), "local")
    T.eq(strikes(ns, UNITS[2]), "hit|heal", "target: local on over global off")
    T.eq(strikes(ns, UNITS[1]), "hit|", "player: still global")

    -- Use global gives it back.

    T.truthy(L.UseGlobal("target", tI.Store(), "border.healFlash", function(k) return tI.Reset(k) end))
    T.eq(strikes(ns, UNITS[2]), "hit|", "target: Use global")

    -- Follow global and Reset section on the Target's Health section.

    T.truthy(tI.Set("border.healFlash", true))
    T.truthy(tI.Set("border.hitColor", { 1, 0, 0 }))
    local n, ok = L.FollowSection("target", tI.Store(), "health", function(k) return tI.Reset(k) end)
    T.truthy(ok and n >= 2, "Follow global took on the Target")
    T.isnil(rawget(tI.Store(), "border.healFlash"))
    T.isnil(rawget(tI.Store(), "border.hitColor"))
    T.truthy(tI.Set("border.damageFlash", false))
    L.ResetSection("target", tI.Store(), "health", function(k) return tI.Reset(k) end)
    T.isnil(rawget(tI.Store(), "border.damageFlash"), "Reset section")
    T.eq(strikes(ns, UNITS[2]), "hit|", "target: global again")
end)

T.test("flash split: the Target's Appearance page tags its flash rows Global or Local", function()
    local _, ns = load()
    ns.Workspace.Open("target")
    local win = ns.Workspace.Window()
    local found = {}
    local function walk(t, seen)
        if type(t) ~= "table" or seen[t] then return end
        seen[t] = true
        if t.label and type(t.label) == "table" and t.label.GetText then
            local text = t.label:GetText()
            if text == "Damage flash" or text == "Healing flash" then found[text] = t end
        end
        for _, v in pairs(t) do walk(v, seen) end
    end
    for i = 1, #T.sections(win) do
        ns.Workspace.SelectTab(i)
        walk(ns.Workspace.Window(), {})
    end
    T.truthy(found["Damage flash"], "a Damage flash row")
    T.truthy(found["Healing flash"], "a Healing flash row")
    for name, c in pairs(found) do T.truthy(c.src, name .. ": its source tag") end
    ns.Workspace.Close()
end)

-- == Preview ==

T.test("flash split: the Settings Preview's Hit follows Damage flash, Heal follows Healing flash", function()
    for _, page in ipairs({ { "player", function(ns) return ns.WorkspacePlayer.Preview() end, ns = "Player" },
        { "target", function(ns) return ns.WorkspacePlayer.Target.Preview() end, ns = "Target" } }) do
        local _, ns = load()
        local I = page.ns == "Player" and ns.Player or ns.Player.Target
        local function press()
            ns.Workspace.Open(page[1])
            local win = ns.Workspace.Window()
            ns.Workspace.SelectTab(1)
            local got, was = {}, ns.Render.MaterialFlash
            local m = page[2](ns).Frame().health.material
            ns.Render.MaterialFlash = function(mm, kind, o)
                if mm == m then got[#got + 1] = kind end
                return was(mm, kind, o)
            end
            local s = ns.Workspace.Window().inputs
            s.hit.hit:GetScript("OnClick")(s.hit.hit)
            ns.Render.MaterialFlashStop(m)
            got[#got + 1] = "|"
            s.heal.hit:GetScript("OnClick")(s.heal.hit)
            ns.Render.MaterialFlash = was
            ns.Workspace.Close()
            return table.concat(got, "")
        end
        T.eq(press(), "hit|heal", page[1] .. ": both on")
        T.truthy(I.Set("border.damageFlash", false))
        T.eq(press(), "|heal", page[1] .. ": Hit draws none with Damage flash off")
        T.truthy(I.Set("border.damageFlash", true))
        T.truthy(I.Set("border.healFlash", false))
        T.eq(press(), "hit|", page[1] .. ": Heal draws none with Healing flash off")
    end
end)

-- == Reload ==

T.test("flash split: a reload keeps each switch, each color and each global exactly", function()
    local _, ns = load()
    T.truthy(ns.Player.Set("border.damageFlash", false))
    T.truthy(ns.Player.Target.Set("border.healFlash", false))
    T.truthy(ns.Player.Target.Set("border.hitColor", { 1, 0, 0 }))
    T.truthy(ns.Links.SetGlobal("unit.healFlash", false))
    for i = 1, 2 do
        stub.FireEvent("PLAYER_LOGOUT")
        local _, again = load({ saved = plain(_G.DaylightUIDB) })
        ns = again
        local p, t, g = ns.mod.db.instances.player, ns.mod.db.instances.target, ns.mod.db.instances.general
        T.eq(rawget(p, "border.damageFlash"), false, i .. ": player Damage flash")
        T.isnil(rawget(p, "border.healFlash"), i .. ": player Healing flash follows")
        T.eq(rawget(t, "border.healFlash"), false, i .. ": target Healing flash")
        T.truthy(near3(rawget(t, "border.hitColor"), { 1, 0, 0 }), i .. ": target hit color")
        T.eq(rawget(g, "unit.healFlash"), false, i .. ": global Healing flash")
        for _, s in ipairs({ p, t, g }) do T.isnil(rawget(s, "border.flash") or rawget(s, "unit.hitFlash")) end
        T.eq(strikes(ns, UNITS[1]), "|", i .. ": player draws none")
        T.eq(strikes(ns, UNITS[2]), "hit|", i .. ": target draws hits")
    end
end)
