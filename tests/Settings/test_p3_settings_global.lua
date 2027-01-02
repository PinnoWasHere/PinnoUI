local stub = require("stub")

-- Global appearance and its links (docs/tasks/p3-settings-global.yaml; D13): the resolution
-- order (the key's own value, the stored global value, the key's own default), false, 0 and 100
-- on a linked key and a global key, a reload round trip, Use global, Follow global leaving
-- local-only keys alone, Reset section staying inside its scope, a calibrated link, no visible
-- change at defaults against a saved profile, and the Settings Preview writing nothing.

local function player()
    return { name = "Pinno", class = "DRUID", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- PenUltimate UI after login at 5120 x 1440 and UI scale 0.64. o.saved: Daylight UI's saved table to
-- load from; o.player: a saved player store put in place before the frame starts.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        if o.saved then _G.DaylightUIDB = o.saved end
        stub.SetUnits({ player = player() })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    if o.player then
        ns.mod.db.instances = ns.mod.db.instances or {}
        ns.mod.db.instances.player = o.player
    end
    if o.general then
        ns.mod.db.instances = ns.mod.db.instances or {}
        ns.mod.db.instances.general = o.general
    end
    if o.on ~= false then
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
    end
    return DUI, ns
end

local function store(ns) return ns.Player.Settings() end
local function setGlobal(ns, g, v)
    T.truthy(ns.Links.SetGlobal(g, v), "global " .. g .. " stored")
    ns.Workspace.GeneralChanged()
end

-- A copy holding plain values only: what the saved file keeps across a reload.
local function plain(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in next, v do c[k] = plain(x) end
    return c
end

-- A table as text, keys sorted, for comparing two values by content.
local function dump(v)
    if type(v) ~= "table" then return type(v) == "number" and ("%.6f"):format(v) or tostring(v) end
    local keys = {}
    for k in next, v do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

local function near3(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for i = 1, 3 do if math.abs(a[i] - b[i]) > 1e-9 then return false end end
    return true
end

-- The live bloom's drawn opacity.
local function bloomAlpha(ns)
    local m = ns.Player.Frame().health.material
    if not (m.bloom.on and m.bloom.pool[1]:IsShown()) then return 0 end
    return select(4, m.bloom.pool[1]:GetVertexColor())
end

-- == Resolution order ==

T.test("p3 global: a linked key reads its own value, then the stored global value, then its own default", function()
    local _, ns = load()
    local st = store(ns)
    local d = ns.Style.MaterialDefault("bloom.alpha")
    T.eq(st["bloom.alpha"], d, "untouched, no global: the key's own default")
    T.near(bloomAlpha(ns), d, 1e-9, "drawn at it")

    setGlobal(ns, "unit.bloom", 0.3)
    T.eq(st["bloom.alpha"], 0.3, "a stored global value moves the untouched key")
    T.isnil(rawget(st, "bloom.alpha"), "and nothing is copied into the player's store")
    T.near(bloomAlpha(ns), 0.3, 1e-9, "the live frame redraws at the global value")
    T.eq(ns.Links.Source("player", st, "bloom.alpha"), "global")

    T.truthy(ns.Player.Set("bloom.alpha", 0.7))
    setGlobal(ns, "unit.bloom", 0.1)
    T.eq(st["bloom.alpha"], 0.7, "a local edit survives a global edit")
    T.near(bloomAlpha(ns), 0.7, 1e-9)
    T.eq(ns.Links.Source("player", st, "bloom.alpha"), "local")

    T.truthy(ns.Player.Reset("bloom.alpha"))
    T.eq(st["bloom.alpha"], 0.1, "its value gone, the key follows the global value again")
    setGlobal(ns, "unit.bloom", nil)
    T.eq(st["bloom.alpha"], d, "the global value gone, the key's own default")
    T.near(bloomAlpha(ns), d, 1e-9)
end)

T.test("p3 global: links apply to the V2 body only; Porcelain keeps its own defaults", function()
    local _, ns = load()
    setGlobal(ns, "unit.healthWell", { 0.5, 0.25, 0.125 })
    local st = store(ns)
    T.truthy(near3(st["missing.color"], { 0.5, 0.25, 0.125 }), "V2 follows")
    ns.Player.Set("architecture", "porcelain")
    T.truthy(near3(st["missing.color"], ns.Style.PLAYER.missing), "Porcelain draws its own")
    T.isnil(ns.Links.Source("player", st, "missing.color"), "and shows no source")
end)

-- == False, 0 and 100 ==

T.test("p3 global: 0, 100 and false reach the frame from a global key and from a local key, each on its own", function()
    local _, ns = load()
    local st = store(ns)

    setGlobal(ns, "unit.bloom", 0)
    T.eq(st["bloom.alpha"], 0, "global 0 is a value, not a missing one")
    T.eq(bloomAlpha(ns), 0, "no bloom drawn")
    setGlobal(ns, "unit.bloom", 1)
    T.eq(st["bloom.alpha"], 1, "global 100%")
    T.near(bloomAlpha(ns), 1, 1e-9)

    T.truthy(ns.Player.Set("bloom.alpha", 0))
    T.eq(rawget(st, "bloom.alpha"), 0, "local 0 stored")
    T.eq(bloomAlpha(ns), 0, "local 0 wins over global 100")
    setGlobal(ns, "unit.bloom", 0)
    T.truthy(ns.Player.Set("bloom.alpha", 1))
    T.near(bloomAlpha(ns), 1, 1e-9, "local 100 wins over global 0")

    setGlobal(ns, "unit.damageFlash", false)
    T.eq(st["border.damageFlash"], false, "global false reaches the key")
    T.eq(rawget(ns.mod.db.instances.general, "unit.damageFlash"), false, "stored as false")
    T.truthy(ns.Player.Set("border.damageFlash", true))
    T.eq(st["border.damageFlash"], true, "local true over global false")
    setGlobal(ns, "unit.damageFlash", true)
    T.truthy(ns.Player.Set("border.damageFlash", false))
    T.eq(rawget(st, "border.damageFlash"), false, "local false stored")
    T.eq(st["border.damageFlash"], false, "local false over global true")

    -- Global and local opacities are separate keys: each reaches both ends on its own.

    setGlobal(ns, "unit.powerOpacity", 0)
    T.eq(st["power.alpha"], 0)
    T.eq(st["bloom.alpha"], 1, "the bloom keeps its own 100")
    T.truthy(ns.Player.Set("power.alpha", 1))
    T.eq(st["power.alpha"], 1)
    T.falsy(ns.Links.SetGlobal("unit.bloom", 1.5) and ns.mod.db.instances.general["unit.bloom"] > 1, "clamped")
    T.eq(rawget(ns.mod.db.instances.general, "unit.bloom"), 1, "a global value is held to its range")
    T.falsy(ns.Links.SetGlobal("unit.damageFlash", "yes"), "a value the key does not hold is refused")
    T.falsy(ns.Links.SetGlobal("unit.nothing", 1), "an unknown key is refused")
end)

T.test("p3 global: the nested druid mana keeps its own 90% until Power opacity is marked to follow", function()
    local _, ns = load()
    local P, L, st = ns.Player, ns.Links, store(ns)
    local own = ns.Style.UNIT_POWER.fillAlpha
    T.eq(P.Values(st).manaAlpha, own, "untouched: the stops' opacity")
    setGlobal(ns, "unit.powerOpacity", 0)
    T.eq(st["power.alpha"], 0, "the main strip follows the global 0")
    T.eq(P.Values(st).manaAlpha, own, "the nested mana keeps its own 90% (calibrated)")
    setGlobal(ns, "unit.powerOpacity", 1)
    T.eq(P.Values(st).manaAlpha, own, "a global stored at its default changes nothing")
    T.truthy(P.Set("power.alpha", 0.5))
    T.eq(P.Values(st).manaAlpha, 0.5, "a local value reaches it")

    -- Follow global on Power marks the key: the nested mana follows the global value.

    local n, ok = L.FollowSection("player", st, "power", function(k) return P.Reset(k) end)
    T.truthy(ok and n > 0, "Follow global took")
    T.eq(P.Values(st).manaAlpha, 1, "marked: the global value")
    setGlobal(ns, "unit.powerOpacity", 0.4)
    T.eq(P.Values(st).manaAlpha, 0.4, "marked: a global edit reaches it")
    setGlobal(ns, "unit.powerOpacity", nil)
    T.eq(P.Values(st).manaAlpha, 1, "marked, no global stored: the global default")
    L.ResetSection("player", st, "power", function(k) return P.Reset(k) end)
    T.eq(P.Values(st).manaAlpha, own, "Reset section drops the mark: its own 90% again")
end)

-- == Reload ==

T.test("p3 global: a reload round trip keeps 0, 100, false, local and global values exactly", function()
    local _, ns = load()
    setGlobal(ns, "unit.bloom", 0)
    setGlobal(ns, "unit.damageFlash", false)
    setGlobal(ns, "unit.powerOpacity", 1)
    setGlobal(ns, "unit.hitColor", { 1, 0, 0 })
    T.truthy(ns.Player.Set("shadow.alpha", 0))
    T.truthy(ns.Player.Set("power.alpha", 0))
    T.truthy(ns.Player.Set("border.healColor", { 0, 1, 0 }))
    local before = {}
    local st = store(ns)
    for _, k in ipairs({ "bloom.alpha", "border.damageFlash", "power.alpha", "shadow.alpha", "border.hitColor", "border.healColor" }) do
        before[k] = plain(st[k])
    end

    for i = 1, 2 do
        stub.FireEvent("PLAYER_LOGOUT")
        local _, again = load({ saved = plain(_G.DaylightUIDB) })
        ns = again
        local g, s = ns.mod.db.instances.general, store(ns)
        T.eq(rawget(g, "unit.bloom"), 0, i .. ": global 0 kept")
        T.eq(rawget(g, "unit.damageFlash"), false, i .. ": global false kept")
        T.eq(rawget(g, "unit.powerOpacity"), 1, i .. ": global 100 kept")
        T.eq(rawget(s, "shadow.alpha"), 0, i .. ": local 0 kept")
        T.eq(rawget(s, "power.alpha"), 0, i .. ": local 0 over global 100 kept")
        T.isnil(rawget(s, "bloom.alpha"), i .. ": nothing copied into the player's store")
        for k, v in pairs(before) do
            if type(v) == "table" then T.truthy(near3(s[k], v), i .. ": " .. k) else T.eq(s[k], v, i .. ": " .. k) end
        end
        T.eq(bloomAlpha(ns), 0, i .. ": drawn from the global 0")
    end
end)

-- == Use global, Follow global, Reset section ==

T.test("p3 global: Use global removes only that key's own value", function()
    local _, ns = load()
    setGlobal(ns, "unit.bloom", 0.25)
    local P, st = ns.Player, store(ns)
    P.Set("bloom.alpha", 0.9)
    P.Set("shadow.alpha", 0.4)
    P.Set("health.cut", 3)
    local reset = function(k) P.Reset(k) end
    T.truthy(ns.Links.UseGlobal("player", st, "bloom.alpha", reset))
    T.eq(st["bloom.alpha"], 0.25, "follows global again")
    T.eq(rawget(st, "shadow.alpha"), 0.4, "another linked key keeps its own value")
    T.eq(rawget(st, "health.cut"), 3, "a local-only key keeps its value")
    T.eq(rawget(ns.mod.db.instances.general, "unit.bloom"), 0.25, "the global value unchanged")
    T.falsy(ns.Links.UseGlobal("player", st, "health.cut", reset), "a local-only key has no global")
    T.eq(rawget(st, "health.cut"), 3)
end)

T.test("p3 global: Follow global on a section removes its linked values and leaves local-only keys alone", function()
    local _, ns = load()
    local P, st = ns.Player, store(ns)
    P.Set("bloom.alpha", 0.9)              -- Health, linked
    P.Set("missing.color", { 0, 0, 1 })    -- Health, linked
    P.Set("health.cut", 3)                 -- Health, local-only
    P.Set("ghost.on", false)               -- Health, local-only false
    P.Set("power.alpha", 0)                -- Power, linked
    ns.Links.FollowSection("player", st, "health", function(k) P.Reset(k) end)
    T.isnil(rawget(st, "bloom.alpha"))
    T.isnil(rawget(st, "missing.color"))
    T.eq(rawget(st, "health.cut"), 3, "local-only kept")
    T.eq(rawget(st, "ghost.on"), false, "local-only false kept")
    T.eq(rawget(st, "power.alpha"), 0, "another section untouched")
end)

T.test("p3 global: Reset section touches its own keys only: no other section, module or global value", function()
    local _, ns = load()
    local P, st = ns.Player, store(ns)
    setGlobal(ns, "unit.bloom", 0.3)
    P.Set("bloom.alpha", 0.9)
    P.Set("health.cut", 3)
    P.Set("power.alpha", 0)
    P.Set("w", 300)
    P.Set("name.size", 12)
    local target = P.Target and P.Target.Settings and select(1, P.Target.Settings())
    local targetBefore = target and plain(target)
    ns.Links.ResetSection("player", st, "health", function(k) P.Reset(k) end)
    T.isnil(rawget(st, "bloom.alpha"))
    T.isnil(rawget(st, "health.cut"), "the section's local-only key reset too")
    T.eq(st["bloom.alpha"], 0.3, "a linked key follows global again")
    T.eq(rawget(st, "power.alpha"), 0, "Power untouched")
    T.eq(rawget(st, "w"), 300, "the size untouched")
    T.eq(rawget(st, "name.size"), 12, "the texts untouched")
    T.eq(rawget(ns.mod.db.instances.general, "unit.bloom"), 0.3, "the global value untouched")
    if target then T.eq(dump(target), dump(targetBefore), "the Target's store untouched") end

    -- Reset section on Global appearance removes that section's global values only.

    setGlobal(ns, "unit.powerOpacity", 0.5)
    ns.Links.ResetGlobalSection("health")
    T.isnil(rawget(ns.mod.db.instances.general, "unit.bloom"))
    T.eq(rawget(ns.mod.db.instances.general, "unit.powerOpacity"), 0.5, "the Power section keeps its value")
end)

T.test("p3 global: a calibrated link keeps its own default until Use global; Reset section drops the mark", function()
    local _, ns = load()
    local L, P, st = ns.Links, ns.Player, store(ns)
    local was = L.MAP.player["shadow.alpha"]
    L.MAP.player["shadow.alpha"] = { global = "unit.healthShadowAlpha", calibrated = true }
    local ok, err = pcall(function()
        local d = ns.Style.MaterialDefault("shadow.alpha")
        setGlobal(ns, "unit.healthShadowAlpha", 0.1)
        T.eq(st["shadow.alpha"], d, "calibrated: its own value while not marked")
        T.eq(L.Source("player", st, "shadow.alpha"), "local")
        L.UseGlobal("player", st, "shadow.alpha", function(k) P.Reset(k) end)
        T.eq(rawget(st, L.FOLLOW_KEY)["shadow.alpha"], true, "marked to follow")
        T.eq(st["shadow.alpha"], 0.1, "follows global once asked")
        T.eq(L.Source("player", st, "shadow.alpha"), "global")
        L.ResetSection("player", st, "health", function(k) P.Reset(k) end)
        T.isnil(rawget(st, L.FOLLOW_KEY), "the mark gone with the section")
        T.eq(st["shadow.alpha"], d, "its calibration back")
    end)
    L.MAP.player["shadow.alpha"] = was
    T.truthy(ok, tostring(err))
end)

-- == No visible change at defaults ==

-- Every region under the frame: shown, alpha, color, gradient, text, in creation order.
local function picture(frame)
    local out = {}
    local function fmt(...)
        local t = {}
        for i = 1, select("#", ...) do
            local v = select(i, ...)
            t[i] = type(v) == "number" and ("%.6f"):format(v) or tostring(v)
        end
        return table.concat(t, ",")
    end
    local function walk(f, path)
        out[#out + 1] = path .. " " .. tostring(f:IsShown()) .. " " .. fmt(f:GetAlpha())
        for i, r in ipairs({ f:GetRegions() }) do
            local line = path .. "/r" .. i .. " " .. tostring(r:IsShown()) .. " " .. fmt(r:GetAlpha())
            if r.GetVertexColor then line = line .. " v" .. fmt(r:GetVertexColor()) end
            if rawget(r, "__gradient") then line = line .. " g" .. dump(rawget(r, "__gradient")) end
            if r.GetText then line = line .. " t" .. dump(r:GetText()) .. " c" .. fmt(r:GetTextColor()) end
            out[#out + 1] = line
        end
        for i, c in ipairs({ f:GetChildren() }) do walk(c, path .. "/" .. i) end
    end
    walk(frame, "f")
    return out
end

-- The lines of a picture that are shown. A layer drawn once keeps its textures, hidden.
local function shown(lines)
    local out = {}
    for _, line in ipairs(lines) do if not line:find("^%S+ false") then out[#out + 1] = line end end
    return out
end

local function diff(a, b)
    local bad = {}
    for i = 1, math.max(#a, #b) do
        if a[i] ~= b[i] then bad[#bad + 1] = tostring(a[i]) .. " | " .. tostring(b[i]) end
        if #bad >= 5 then break end
    end
    return table.concat(bad, "\n")
end

-- A profile saved before Global appearance: V2 with some own values, a General font, no
-- global unit values.
local function savedProfile()
    return {
        schema = 10, inherited = true, signalsAdopted = true, sizeRule = 3, home = { x = -200, y = -300 },
        architecture = "v2", w = 290, h = 33.333333333333336, ["bloom.alpha"] = 0.4, ["border.flash"] = false,
        ["power.alpha"] = 0, ["health.cut"] = 4, ["shadow.alpha"] = 1,
    }, { schema = 10, font = "Pinline450" }
end

T.test("p3 global: global defaults are today's V2 Player values", function()
    local _, ns = load({ on = false })
    local fresh = ns.Layout.Fill({}, ns.Player.DEFAULTS, ns.Player.FOLLOW)
    for k, g in pairs(ns.Links.MAP.player) do
        local name = type(g) == "table" and g.global or g
        local want = ns.Links.Global(name)

        -- A color's source, and a text's color while it draws the look's own ink, are not the global
        -- color itself (tests/Settings/test_global_links_casts.lua looks at what they draw).

        if name:find("^text%.") then
            -- tests/Look/test_global_text.lua looks at each.
            T.truthy(fresh[k] ~= nil, k)
        elseif name:find("^cast%.") and (type(g) == "table" and g.to or k:find("^cast%u%l+%.custom$")) then
            T.truthy(fresh[k] ~= nil, k)
        elseif type(want) == "table" then
            T.truthy(near3(fresh[k], want), k .. " = " .. name)
        else
            T.eq(fresh[k], want, k .. " = " .. name)
        end
    end
end)

T.test("p3 global: a saved profile draws the same with S1, with no global set or every global at its default", function()
    local p, g = savedProfile()
    local _, ns = load({ player = p, general = g })
    local st = store(ns)
    local f = ns.Player.Frame()
    local keys = {}
    for k, v in pairs(savedProfile()) do keys[k] = v end
    local now = {}
    for k in pairs(st) do now[k] = true end
    keys["border.flash"] = nil
    for k in pairs(keys) do T.truthy(now[k], "kept: " .. k) end
    T.isnil(rawget(st, "border.flash"), "the old flash switch is gone")
    T.eq(rawget(st, "border.damageFlash"), false, "its false reached Damage flash")
    T.eq(rawget(st, "border.healFlash"), false, "its false reached Healing flash")
    T.isnil(rawget(st, ns.Links.FOLLOW_KEY), "no follow marks written")
    for name in pairs(ns.Links.GLOBAL) do
        T.isnil(rawget(ns.mod.db.instances.general, name), "no global value written: " .. name)
    end

    local untouched = picture(f.frame)

    -- The same profile with the link stage out: what the build before Global appearance drew.

    local map, kept = ns.Links.MAP.player, {}
    for k, v in pairs(map) do kept[k] = v end
    for k in pairs(kept) do map[k] = nil end
    ns.Player.Apply()
    local without = picture(f.frame)
    for k, v in pairs(kept) do map[k] = v end
    T.eq(diff(untouched, without), "", "no link stage, no difference")

    -- Every global stored at its default: the profile's own values win, the rest draw as before.

    for name in pairs(ns.Links.GLOBAL) do T.truthy(ns.Links.SetGlobal(name, ns.Links.Global(name))) end
    ns.Workspace.GeneralChanged()
    T.eq(diff(untouched, picture(f.frame)), "", "every global at its default draws the same")
    T.eq(st["bloom.alpha"], 0.4, "the profile's own bloom")
    T.eq(st["border.damageFlash"], false, "the profile's own false")
    T.eq(st["border.healFlash"], false, "the profile's own false, on Healing flash too")
    T.eq(st["power.alpha"], 0, "the profile's own 0")
end)

T.test("p3 global: a new player draws the same with every global at its default", function()
    local _, ns = load()
    local f = ns.Player.Frame()
    local before = picture(f.frame)
    for name in pairs(ns.Links.GLOBAL) do T.truthy(ns.Links.SetGlobal(name, ns.Links.Global(name))) end
    ns.Workspace.GeneralChanged()
    T.eq(diff(before, picture(f.frame)), "")

    -- The picture sees each global value: one off its default changes it.

    for name, v in pairs({ ["unit.bloom"] = 0.3, ["unit.healthWell"] = { 1, 0, 0 }, ["unit.powerTrack"] = { 0, 1, 0 },
        ["unit.healthBorderOpacity"] = 0.5, ["unit.healthShadowAlpha"] = 0.2, ["unit.powerOpacity"] = 0.5 }) do
        setGlobal(ns, name, v)
        T.truthy(diff(before, picture(f.frame)) ~= "", name .. " off its default shows")
        setGlobal(ns, name, nil)
        T.eq(diff(shown(before), shown(picture(f.frame))), "", name .. " removed draws as before")
    end
end)

-- == Settings ==

local function labelOf(c) return c and c.label and T.label(c) or nil end

local function openTab(ns, module, tab)
    ns.Workspace.Open(module)
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(tab)
    stub.RunTimers()
    return ns.Workspace.Window()
end

local function find(win, label)
    for _, b in pairs(win.actions) do
        if b.text:GetText() == label and b.frame:IsShown() then return b end
    end
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and labelOf(c) == label then return c end
            if type(c) == "table" and c.text and c.text.GetText and c.text:GetText() == label then return c end
        end
    end
end

T.test("p3 global: the Global appearance page edits global values; a reset mark removes one", function()
    local _, ns = load()
    local win = openTab(ns, "general", 2)
    T.eq(win.title:GetText(), "Global appearance")
    local c = find(win, "Bloom opacity")
    T.truthy(c, "the Bloom opacity row")
    ns.Controls.Set(c, 20)
    T.eq(rawget(ns.mod.db.instances.general, "unit.bloom"), 0.2, "stored as the global value")
    T.near(bloomAlpha(ns), 0.2, 1e-9, "the Player follows at once")
    T.truthy(c.mark and c.mark:Wanted(), "a reset mark off the default")
    c.mark.frame:GetScript("OnClick")(c.mark.frame)
    T.isnil(rawget(ns.mod.db.instances.general, "unit.bloom"), "the reset removes the global value")
    local flash = find(win, "Damage flash")
    ns.Controls.Set(flash, false)
    T.eq(rawget(ns.mod.db.instances.general, "unit.damageFlash"), false, "false stored from the page")
    T.eq(store(ns)["border.damageFlash"], false)
    local reset = find(win, "Reset section")
    T.truthy(reset, "Reset section in the footer")
    reset.hit:GetScript("OnClick")(reset.hit)
    T.isnil(rawget(ns.mod.db.instances.general, "unit.damageFlash"))
    ns.Workspace.Close()
end)

T.test("p3 global: the Player's linked rows show Global or Local, and Use global removes only that value", function()
    local _, ns = load()
    local P, st = ns.Player, store(ns)
    P.Set("shadow.alpha", 0.3)
    local win = openTab(ns, "player", 4)
    local bloom = find(win, "Bloom opacity")
    T.truthy(bloom and bloom.src, "the bloom row has a source tag")
    T.eq(bloom.src.text:GetText(), "Global", "untouched: Global")
    T.truthy(bloom.src.frame:IsShown())
    local shadow = find(win, "Shadow opacity")
    T.truthy(shadow.src.shown:find("^Local") ~= nil, "set: Local (the tag drops \"Local · \" where the label needs the room)")
    T.truthy(shadow.src.text:GetText():find("Use global", 1, true) ~= nil, "with Use global")
    P.Set("bloom.alpha", 0.6)
    shadow.src.frame:GetScript("OnClick")(shadow.src.frame)
    T.isnil(rawget(st, "shadow.alpha"), "Use global removed the shadow's own value")
    T.eq(rawget(st, "bloom.alpha"), 0.6, "and nothing else")
    local cut = find(win, "Angle size (px)")
    T.truthy(cut, "a local-only row")
    T.falsy(cut.src and cut.src.frame:IsShown(), "shows no source tag")
    ns.Workspace.Close()
end)

T.test("p3 global: the footer's Follow global and Reset section act on the open page's Health and Power settings", function()
    local _, ns = load()
    local P, st = ns.Player, store(ns)
    P.Set("bloom.alpha", 0.9)
    P.Set("health.cut", 3)
    P.Set("power.alpha", 0)
    P.Set("power.missing.color", { 1, 1, 1 })
    P.Set("w", 333)
    local win = openTab(ns, "player", 4)
    local follow, reset = find(win, "Follow global"), find(win, "Reset section")
    T.truthy(follow and reset, "both sit in the footer")
    follow.hit:GetScript("OnClick")(follow.hit)
    T.isnil(rawget(st, "bloom.alpha"), "Health: the linked value removed")
    T.isnil(rawget(st, "power.alpha"), "and Power's")
    T.eq(rawget(st, "health.cut"), 3, "a local-only value kept")
    P.Set("power.alpha", 0)
    reset.hit:GetScript("OnClick")(reset.hit)
    T.isnil(rawget(st, "power.alpha"))
    T.isnil(rawget(st, "power.missing.color"))
    T.isnil(rawget(st, "health.cut"), "Reset section takes the local-only values too")
    T.eq(rawget(st, "w"), 333, "another page's setting stays")
    openTab(ns, "player", 2)
    T.falsy(find(win, "Follow global") or find(win, "Reset section"), "no action on a section that has none")
    ns.Workspace.Close()
end)

T.test("p3 global: the Settings Preview follows global values and writes no store", function()
    local _, ns = load()
    setGlobal(ns, "unit.bloom", 0.15)
    local before = plain(ns.mod.db.instances)
    openTab(ns, "player", 4)
    ns.Workspace.Layout()
    local preview = ns.WorkspacePlayer.Preview()
    T.truthy(preview and preview.Frame(), "the preview drew")
    local m = preview.Frame().health.material
    T.near(select(4, m.bloom.pool[1]:GetVertexColor()), 0.15, 1e-9, "the preview draws the global value")
    openTab(ns, "general", 2)
    ns.Workspace.Close()
    local after = plain(ns.mod.db.instances)
    after.workspace, before.workspace = nil, nil
    T.eq(dump(after), dump(before), "no unit or global store changed")
end)

-- == Review 1 (docs/tasks/p3-settings-global-review1.md) ==

local function resource(kind, token)
    stub.units.player.powerType, stub.units.player.powerToken = kind, token
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
    stub.RunTimers()
end

local function storeDefaults(ns)
    for name in pairs(ns.Links.GLOBAL) do T.truthy(ns.Links.SetGlobal(name, ns.Links.Global(name))) end
    ns.Workspace.GeneralChanged()
end

local function clearGlobals(ns)
    for name in pairs(ns.Links.GLOBAL) do T.truthy(ns.Links.SetGlobal(name, nil)) end
    ns.Workspace.GeneralChanged()
end

local FORMS = { { 0, "MANA", "caster" }, { 3, "ENERGY", "cat" }, { 1, "RAGE", "bear" } }

-- Finding 1: every power look, in every druid form, on a new player and a saved profile.
T.test("p3 global review1: globals stored at their defaults change no power look or druid form", function()
    for _, fixture in ipairs({ "new", "saved" }) do
        local o
        if fixture == "saved" then
            local p, g = savedProfile()
            p["power.alpha"] = nil
            o = { player = p, general = g }
        end
        local _, ns = load(o)
        local P = ns.Player
        local f = P.Frame()
        local n = 0
        for _, look in ipairs(P.POWER_LOOKS) do
            T.truthy(P.Set("power.look", look), look)
            for _, form in ipairs(FORMS) do
                resource(form[1], form[2])
                local where = fixture .. " " .. look .. " " .. form[3]
                clearGlobals(ns)
                local before = picture(f.frame)
                local mana = f.manaColors and f.manaColors.fillAlpha
                storeDefaults(ns)
                T.eq(diff(before, picture(f.frame)), "", where .. ": every global at its default draws the same")
                if form[3] ~= "caster" then
                    T.truthy(f.mana and f.mana:IsShown(), where .. ": the nested mana shows")
                    T.eq(f.manaColors.fillAlpha, mana, where .. ": the nested mana keeps its opacity")
                    T.eq(mana, ns.Style.UNIT_POWER.fillAlpha, where .. ": at the stops' 90%")
                end
                n = n + 1
            end
        end
        T.eq(n, #P.POWER_LOOKS * #FORMS, fixture .. ": every look in every form")
    end
end)

T.test("p3 global review1: a look with its own well keeps it and Porcelain stops their 90% under a stored global", function()
    local _, ns = load()
    local P, L, st = ns.Player, ns.Links, store(ns)
    local wellA = ns.Style.PowerDefault("missing.color", "A")
    T.falsy(near3(wellA, L.GLOBAL["unit.powerTrack"].default), "the defaults differ")

    T.truthy(P.Set("power.look", "A"))
    setGlobal(ns, "unit.powerTrack", { 1, 0, 0 })
    T.truthy(near3(st["power.missing.color"], wellA), "A: its own well while a global is stored")
    T.eq(L.Source("player", st, "power.missing.color"), "local", "A: shows Local")
    T.truthy(P.Set("power.look", "E"))
    T.truthy(near3(st["power.missing.color"], ns.Style.PowerDefault("missing.color", "E")), "E: its own too")
    T.truthy(P.Set("power.look", "C"))
    T.truthy(near3(st["power.missing.color"], { 1, 0, 0 }), "C: the shared well follows the global")
    T.eq(L.Source("player", st, "power.missing.color"), "global")

    T.truthy(P.Set("power.look", "porcelain"))
    setGlobal(ns, "unit.powerOpacity", 0.3)
    T.eq(st["power.alpha"], ns.Style.UNIT_POWER.fillAlpha, "Porcelain stops: their own 90%")
    T.eq(L.Source("player", st, "power.alpha"), "local")

    -- D4: a value the player stored equal to the default stays stored and local.

    T.truthy(P.Set("power.look", "C"))
    T.truthy(P.Set("power.missing.color", L.GLOBAL["unit.powerTrack"].default))
    setGlobal(ns, "unit.powerTrack", { 0, 0, 1 })
    T.truthy(near3(rawget(st, "power.missing.color"), L.GLOBAL["unit.powerTrack"].default), "kept as stored")
    T.eq(L.Source("player", st, "power.missing.color"), "local")
end)

-- Calibrated links: Use global with no stored global follows the global default (plan 3.2).
T.test("p3 global review1: a calibrated key marked by Use global follows the global default when none is stored", function()
    local _, ns = load()
    local P, L, st = ns.Player, ns.Links, store(ns)
    local wellA, wellG = ns.Style.PowerDefault("missing.color", "A"), L.Global("unit.powerTrack")
    T.truthy(P.Set("power.look", "A"))
    T.truthy(near3(st["power.missing.color"], wellA), "unmarked: its own")
    T.truthy(L.UseGlobal("player", st, "power.missing.color", function(k) return P.Reset(k) end))
    T.eq(L.Source("player", st, "power.missing.color"), "global", "the tag says Global")
    T.truthy(near3(st["power.missing.color"], wellG), "and draws the global default, not its own")
    T.truthy(near3(P.Frame().power.material and st["power.missing.color"] or wellG, wellG))
    setGlobal(ns, "unit.powerTrack", { 0, 1, 0 })
    T.truthy(near3(st["power.missing.color"], { 0, 1, 0 }), "a stored global")
    setGlobal(ns, "unit.powerTrack", nil)
    T.truthy(near3(st["power.missing.color"], wellG), "the global reset: the global default again")
    stub.FireEvent("PLAYER_LOGOUT")
    local _, again = load({ saved = plain(_G.DaylightUIDB) })
    T.truthy(near3(store(again)["power.missing.color"], wellG), "after a reload too")
    again.Links.ResetSection("player", store(again), "power", function(k) return again.Player.Reset(k) end)
    T.truthy(near3(store(again)["power.missing.color"], ns.Style.PowerDefault("missing.color", again.Player.DEFAULTS["power.look"])),
        "Reset section: the look back to the default one, no mark")
end)

-- Finding 2: an untouched hex field and a canceled picker store nothing.
T.test("p3 global review1: leaving a hex field untouched or cancelling the picker keeps the raw storage", function()
    local _, ns = load()
    local st = store(ns)
    local W = ns.DUI.Widgets
    local open = W.OpenColorPicker
    local function cancelAfterMove(start, onChange)
        onChange({ 0.9, 0.1, 0.1 })
        onChange({ start[1], start[2], start[3] })
    end

    -- The Player's linked power well, inherited.

    local win = openTab(ns, "player", 4)
    local well = find(win, "Power well color")
    T.truthy(well, "the Power well color row")
    local function leave(c)
        c.field:GetScript("OnEditFocusGained")(c.field)
        c.field:GetScript("OnEditFocusLost")(c.field)
    end
    leave(well)
    T.isnil(rawget(st, "power.missing.color"), "an untouched field stores nothing")
    T.eq(well.src.text:GetText(), "Global", "the tag stays Global")
    W.OpenColorPicker = cancelAfterMove
    well.hit:GetScript("OnClick")(well.hit)
    W.OpenColorPicker = open
    T.isnil(rawget(st, "power.missing.color"), "a canceled pick stores nothing")
    setGlobal(ns, "unit.powerTrack", { 0, 0, 1 })
    T.truthy(near3(st["power.missing.color"], { 0, 0, 1 }), "and a global edit still reaches the row")

    -- A stored value comes back exactly after a cancel; a typed change still stores.

    T.truthy(ns.Player.Set("power.missing.color", { 0.2, 0.3, 0.4 }))
    W.OpenColorPicker = cancelAfterMove
    well.hit:GetScript("OnClick")(well.hit)
    W.OpenColorPicker = open
    T.truthy(near3(rawget(st, "power.missing.color"), { 0.2, 0.3, 0.4 }), "the stored value back")
    well.field:GetScript("OnEditFocusGained")(well.field)
    well.field:SetText("#FF0000")
    well.field:GetScript("OnTextChanged")(well.field, true)
    well.field:GetScript("OnEditFocusLost")(well.field)
    T.truthy(near3(rawget(st, "power.missing.color"), { 1, 0, 0 }), "a typed color stores")
    ns.Workspace.Close()

    -- The Global appearance page: no global value appears.

    win = openTab(ns, "general", 2)
    local g = find(win, "Power well color")
    T.truthy(g, "the global Power well color row")
    setGlobal(ns, "unit.powerTrack", nil)
    ns.Workspace.Refresh()
    leave(g)
    T.isnil(rawget(ns.mod.db.instances.general, "unit.powerTrack"), "an untouched field stores no global")
    W.OpenColorPicker = cancelAfterMove
    g.hit:GetScript("OnClick")(g.hit)
    W.OpenColorPicker = open
    T.isnil(rawget(ns.mod.db.instances.general, "unit.powerTrack"), "a canceled pick stores no global")
    ns.Workspace.Close()
end)

-- Finding 3: Settings on a sparse profile with Daylight UI's player frame off.
T.test("p3 global review1: opening and closing Settings on a sparse profile writes nothing", function()
    local p, g = savedProfile()
    local saved = dump(plain(p))
    local DUI, ns = load({ player = p, general = g, on = false })
    ns.mod.db.player.enabled = true
    DUI:Set("UnitFrames", "player.enabled", false)
    ns.Player.Apply()

    -- The General store's own schema step (11) runs on its first fill and writes only its mark.

    ns.Media.GeneralStore()
    T.eq(rawget(ns.mod.db.instances.general, "schema"), ns.Layout.SCHEMA)
    local general = dump(plain(ns.mod.db.instances.general))
    for _, tab in ipairs({ 1, 2, 3, 4, 5 }) do
        openTab(ns, "player", tab)
        ns.Workspace.Layout()
    end
    T.truthy(ns.WorkspacePlayer.Preview() and ns.WorkspacePlayer.Preview().Frame(), "the preview drew")
    ns.Workspace.Close()
    T.eq(dump(plain(ns.mod.db.instances.player)), saved, "the player's store as saved")
    T.isnil(rawget(ns.mod.db.instances.player, "fade"), "no fade written")
    T.isnil(rawget(ns.mod.db.instances.player, "powerHome"), "no power home written")
    T.eq(dump(plain(ns.mod.db.instances.general)), general, "no global value written")

    -- A canceled pick on the sparse store writes nothing either.

    local win = openTab(ns, "player", 4)
    local well = find(win, "Power well color")
    local W, open = ns.DUI.Widgets, ns.DUI.Widgets.OpenColorPicker
    local opened = 0
    W.OpenColorPicker = function(start, onChange)
        opened = opened + 1
        onChange({ start[1], start[2], start[3] })
    end
    well.hit:GetScript("OnClick")(well.hit)
    W.OpenColorPicker = open
    T.eq(opened, 1, "the picker opened")
    T.eq(dump(plain(ns.mod.db.instances.player)), saved, "a canceled pick writes nothing")
    ns.Workspace.Close()

    -- The page still edits: the first edit fills the store itself.

    openTab(ns, "player", 4)
    T.truthy(ns.Player.Set("bloom.alpha", 0.2))
    T.eq(rawget(ns.mod.db.instances.player, "bloom.alpha"), 0.2, "an edit stores")
    T.eq(store(ns), ns.mod.db.instances.player, "reads move to the store itself")
    ns.Workspace.Close()
end)

-- Finding 4: Reset section under Porcelain.
T.test("p3 global review1: Reset section never erases Porcelain's settings", function()
    local _, ns = load()
    local P, L, st = ns.Player, ns.Links, store(ns)
    T.truthy(P.Set("architecture", "porcelain"))
    local mine = { ["health.source"] = "custom", ["border.alpha"] = 0.4, ["border.size"] = 2, ["power.alpha"] = 0.3,
        ["ghost.on"] = false }
    for k, v in pairs(mine) do T.truthy(P.Set(k, v), k) end
    local win = openTab(ns, "player", 4)
    local resets = { find(win, "Reset section") }
    T.eq(#resets, 1, "the footer's Reset section")
    for i, r in ipairs(resets) do
        T.eq(r.o.disabled(), true, i .. ": off under Porcelain")
        r.hit:GetScript("OnClick")(r.hit)
    end
    for k, v in pairs(mine) do T.eq(rawget(st, k), v, k .. " kept") end
    local n, ok = L.ResetSection("player", st, "health", function(k) return P.Reset(k) end)
    T.eq(n, 0, "the operation itself refuses under Porcelain")
    T.falsy(ok)
    for k, v in pairs(mine) do T.eq(rawget(st, k), v, k .. " still kept") end
    ns.Workspace.Close()
end)

-- Finding 5: a global edit in a fight paints now; protected layout waits.
T.test("p3 global review1: a global edit in combat repaints the live frame at once and defers layout", function()
    local _, ns = load()
    local P = ns.Player
    setGlobal(ns, "unit.bloom", 0.55)
    local win = openTab(ns, "general", 2)
    stub.combat = true
    stub.FireEvent("PLAYER_REGEN_DISABLED")
    local bloom = find(win, "Bloom opacity")
    ns.Controls.Set(bloom, 25)
    T.near(bloomAlpha(ns), 0.25, 1e-9, "the live bloom repaints in the fight")
    local applyBefore = P.Pending()
    T.falsy(applyBefore, "no full Apply queued")
    local width = find(win, "Health border thickness (px)")
    ns.Controls.Set(width, 3)
    T.eq(P.Frame().px and store(ns)["border.size"], 3, "the border follows in the fight")
    T.falsy(P.Pending(), "still no full Apply queued: the protected frame is not laid out in the fight")
    stub.combat = false
    stub.FireEvent("PLAYER_REGEN_ENABLED")
    stub.RunTimers()
    local apply2, layout2 = P.Pending()
    T.falsy(apply2 or layout2, "laid out after the fight")
    T.near(bloomAlpha(ns), 0.25, 1e-9)
    ns.Workspace.Close()
end)

-- Finding 6: the tag's size and color.
T.test("p3 global review1: the source tag takes only its own text's room and colors Use global in the class accent", function()
    local _, ns = load()
    local P = ns.Player
    local win = openTab(ns, "player", 4)
    local bloom = find(win, "Bloom opacity")
    local wGlobal, labelGlobal = bloom.src.w, bloom.label:GetWidth()
    T.truthy(wGlobal > 0, "Global takes its width")
    P.Set("bloom.alpha", 0.3)
    ns.Workspace.Refresh()
    local wLocal, labelLocal = bloom.src.w, bloom.label:GetWidth()
    T.truthy(wLocal > wGlobal, "Local · Use global is wider than Global")
    T.truthy(labelGlobal > labelLocal, "Global leaves the label more room")
    local hex = bloom.src.text:GetText():match("|c%x%x(%x%x%x%x%x%x)Use global")
    local a = ns.Style.AccentInk()
    T.eq(hex, ("%02x%02x%02x"):format(math.floor(a[1] * 255 + 0.5), math.floor(a[2] * 255 + 0.5),
        math.floor(a[3] * 255 + 0.5)), "Use global in the accent's ink")
    local r, g, b = ns.Style.Color("class")
    T.truthy(near3(ns.Style.Accent(), { r, g, b }), "the accent is the class color (D13)")
    T.falsy(near3(ns.Style.Accent(), ns.Style.PANEL.accent), "not the fixed Mage cyan")
    T.truthy(P.Set("architecture", "porcelain"))
    ns.Workspace.Refresh()
    T.eq(bloom.src.w, 0, "hidden: no width")
    T.truthy(bloom.label:GetWidth() > labelGlobal, "hidden: the label takes the tag's room")
    ns.Workspace.Close()
end)

-- Power opacity's reach.
T.test("p3 global review1: Reset section names what it covers, and so does the Power opacity row", function()
    local _, ns = load()
    local win = openTab(ns, "player", 4)
    local reset = find(win, "Reset section")
    T.truthy(reset.o.desc():find("Health, Power, Rail and Text", 1, true), "the button names all four")
    local row = find(win, "Power opacity")
    T.truthy(row and type(row.o.desc) == "string" and row.o.desc:find("Reset section", 1, true), "the row's tooltip")
    ns.Workspace.Close()
end)

-- == Secret values and refusals (injected) ==

T.test("p3 global review1: a secret global value, or a color with a secret channel, reads as none", function()
    local _, ns = load()
    local L, st = ns.Links, store(ns)
    local d = ns.Style.MaterialDefault("bloom.alpha")
    local gen = ns.mod.db.instances.general or {}
    ns.mod.db.instances.general = gen
    rawset(gen, "unit.bloom", stub.Secret(0.2))
    rawset(gen, "unit.healthWell", { 0.5, stub.Secret(0.5), 0.5 })
    T.isnil(L.Stored("unit.bloom"), "a secret opacity is not a value")
    T.isnil(L.Stored("unit.healthWell"), "a color with a secret channel is not a value")
    local ok, err = pcall(function()
        ns.Player.Apply()
        T.eq(st["bloom.alpha"], d, "the key reads its own default")
        T.truthy(near3(st["missing.color"], ns.Style.MaterialDefault("missing.color")), "the well its own default")
        local win = openTab(ns, "general", 2)
        ns.Workspace.Layout()
        T.truthy(find(win, "Bloom opacity"), "the Global appearance page opens")
        ns.Workspace.Close()
    end)
    T.truthy(ok, tostring(err))
    T.falsy(L.SetGlobal("unit.bloom", stub.Secret(0.3)), "a secret value is refused")
    T.falsy(L.SetGlobal("unit.hitColor", { 1, stub.Secret(0), 0 }), "a color with a secret channel is refused")
end)

T.test("p3 global review1: secret marks and local values meet no comparison", function()
    local _, ns = load()
    local L, P, st = ns.Links, ns.Player, store(ns)
    T.truthy(P.Set("power.look", "A"))
    rawset(st, L.FOLLOW_KEY, { ["power.missing.color"] = stub.Secret(true) })
    local ok, err = pcall(function()
        T.eq(L.Source("player", st, "power.missing.color"), "local", "a secret mark is no mark")
        T.truthy(near3(st["power.missing.color"], ns.Style.PowerDefault("missing.color", "A")))
        rawset(st, "bloom.alpha", stub.Secret(0.4))
        T.isnil(ns.Layout.Linked(st, "bloom.alpha"), "a secret local value is the store's own")
        T.eq(L.Source("player", st, "bloom.alpha"), "local")
        rawset(st, "bloom.alpha", nil)
    end)
    T.truthy(ok, tostring(err))
end)

T.test("p3 global review1: a refusal propagates and leaves the value and mark as they were", function()
    local _, ns = load()
    local L, P, st = ns.Links, ns.Player, store(ns)
    local refuse = function() return false end
    T.truthy(P.Set("power.look", "A"))

    -- Use global refused by the module's reset: no mark is left.

    T.truthy(P.Set("power.missing.color", { 0.1, 0.2, 0.3 }))
    T.falsy(L.UseGlobal("player", st, "power.missing.color", refuse), "Use global reports the refusal")
    T.isnil(rawget(st, L.FOLLOW_KEY), "no mark left")
    T.truthy(near3(rawget(st, "power.missing.color"), { 0.1, 0.2, 0.3 }), "the value kept")

    -- A secret mark set: nothing is removed.

    rawset(st, L.FOLLOW_KEY, stub.Secret({}))
    local removed = 0
    T.falsy(L.UseGlobal("player", st, "power.missing.color", function(k) removed = removed + 1; return P.Reset(k) end))
    T.eq(removed, 0, "the local value is not removed when the mark cannot be written")
    local n, ok = L.FollowSection("player", st, "power", function(k) removed = removed + 1; return P.Reset(k) end)
    T.eq(n, 0)
    T.falsy(ok)
    n, ok = L.ResetSection("player", st, "power", function(k) removed = removed + 1; return P.Reset(k) end)
    T.eq(n, 0)
    T.falsy(ok)
    T.eq(removed, 0, "neither section action touched a value")
    rawset(st, L.FOLLOW_KEY, nil)

    -- Reset section refused for one key: that key keeps its mark; the result says so.

    T.truthy(L.UseGlobal("player", st, "power.missing.color", function(k) return P.Reset(k) end))
    n, ok = L.ResetSection("player", st, "power", function(k)
        if k == "power.missing.color" then return false end
        return P.Reset(k)
    end)
    T.falsy(ok, "the refusal reported")
    T.eq(rawget(st, L.FOLLOW_KEY)["power.missing.color"], true, "the refused key keeps its mark")

    -- A refused global reset reports no removals.

    setGlobal(ns, "unit.bloom", 0.3)
    local gen = ns.mod.db.instances.general
    ns.mod.db.instances.general = stub.Secret(gen)
    n, ok = L.ResetGlobalSection("health")
    ns.mod.db.instances.general = gen
    T.eq(n, 0, "nothing reported removed")
    T.falsy(ok)
    T.eq(rawget(gen, "unit.bloom"), 0.3, "the global value kept")
end)

-- == Review 2 (docs/tasks/p3-settings-global-review2.md) ==

-- The game's color picker for Daylight UI's own W.OpenColorPicker: move(r, g, b) picks a color,
-- ok() closes, cancel() cancels and closes.
local function gamePicker()
    _G.IsMouseButtonDown = function() return false end
    local cp = CreateFrame("Frame", "ColorPickerFrame", UIParent)
    cp:Hide()
    function cp:SetupColorPickerAndShow(info)
        self.info, self.r, self.g, self.b = info, info.r, info.g, info.b
        self:Show()
    end
    function cp:GetColorRGB() return self.r, self.g, self.b end
    function cp:SetColorRGB(r, g, b) self.r, self.g, self.b = r, g, b end
    local P = {}
    function P.move(r, g, b)
        cp:SetColorRGB(r, g, b)
        cp.info.swatchFunc()
    end
    function P.ok() cp:Hide() end
    function P.cancel()
        cp.info.cancelFunc()
        cp:Hide()
    end
    P.frame = cp
    return P
end

-- A held drag on slider c: to(v) puts the pointer on value v and runs a held frame (the first
-- presses), up() lets go.
local function heldSlider(c)
    local was = rawget(_G, "IsMouseButtonDown")
    local down = true
    _G.IsMouseButtonDown = function() return down end
    local hit = c.hit
    hit.GetLeft = function() return 100 end
    hit.GetWidth = function() return 200 end
    local g, pressed = {}, false
    function g.to(v)
        local f = (v - c.o.min) / (c.o.max - c.o.min)
        stub.cursorPos = { (100 + f * 200) * hit:GetEffectiveScale(), 500 }
        if not pressed then
            pressed = true
            return hit:GetScript("OnMouseDown")(hit, "LeftButton")
        end
        hit:GetScript("OnUpdate")(hit, 1 / 60)
    end
    function g.up()
        down = false
        hit:GetScript("OnMouseUp")(hit, "LeftButton")
        _G.IsMouseButtonDown = was
    end
    return g
end

-- Every control on module's pages, by label: the first with each label.
local function allControls(ns, module)
    ns.Workspace.Open(module)
    local win = ns.Workspace.Window()
    local out = {}
    for i, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                local l = type(c) == "table" and labelOf(c)
                if l and not out[l] then out[l] = { c = c, tab = i } end
            end
        end
    end
    return out
end

local function sectionAction(win, text)
    return { find(win, text) }
end

local function fight(on)
    stub.combat = on
    stub.FireEvent(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
    if not on then stub.RunTimers() end
end

-- High: Porcelain chosen in a fight still draws V2 until it ends; its settings are kept.
T.test("p3 global review2: Porcelain chosen in a fight keeps its settings from Reset section and Use global", function()
    local _, ns = load()
    local P, L, st = ns.Player, ns.Links, store(ns)
    local mine = { ["border.alpha"] = 0.4, ["border.size"] = 2, ["health.source"] = "custom", ["ghost.on"] = false,
        ["power.alpha"] = 0.24 }
    for k, v in pairs(mine) do T.truthy(P.Set(k, v), k) end
    fight(true)
    T.truthy(P.Set("architecture", "porcelain"), "Porcelain chosen in the fight")
    T.truthy(L.Applies("player", st), "fixture: the frame still draws V2 until the fight ends")
    local win = openTab(ns, "player", 4)
    local resets = sectionAction(win, "Reset section")
    T.eq(#resets, 1, "the footer's Reset section")
    for i, r in ipairs(resets) do
        T.eq(r.o.disabled(), true, i .. ": off while Porcelain is chosen")
        r.hit:GetScript("OnClick")(r.hit)
    end
    for _, f in ipairs(sectionAction(win, "Follow global")) do
        T.eq(f.o.disabled(), true, "Follow global off too")
        f.hit:GetScript("OnClick")(f.hit)
    end
    T.falsy(L.UseGlobal("player", st, "power.alpha", function(k) return P.Reset(k) end), "Use global refused")
    T.eq(select(1, L.ResetSection("player", st, "health", function(k) return P.Reset(k) end)), 0,
        "Reset section refused")
    T.isnil(L.Source("player", st, "power.alpha"), "no source tag offers Use global")
    T.isnil(rawget(st, L.FOLLOW_KEY), "no follow mark written")
    for k, v in pairs(mine) do T.eq(rawget(st, k), v, k .. " kept in the fight") end
    T.falsy(L.Editable("player", st), "no link edit while Porcelain is chosen")
    fight(false)
    for k, v in pairs(mine) do T.eq(rawget(st, k), v, k .. " kept after it") end
    ns.Workspace.Close()
end)

-- High: a picker moved and cancelled, and a slider moved and brought back, on a sparse store
-- with Daylight UI's player frame off.
T.test("p3 global review2: a cancelled picker or a slider moved and returned leaves a sparse store byte-identical", function()
    local p, g = savedProfile()
    local DUI, ns = load({ player = p, general = g, on = false })
    ns.mod.db.player.enabled = true
    DUI:Set("UnitFrames", "player.enabled", false)
    ns.Player.Apply()
    local saved = dump(plain(ns.mod.db.instances.player))
    local picker = gamePicker()

    -- The inherited power well: away, back, away again, Cancel.

    local win = openTab(ns, "player", 4)
    local well = find(win, "Power well color")
    local start = well.o.get()
    well.hit:GetScript("OnClick")(well.hit)
    picker.move(0.9, 0.1, 0.1)
    T.truthy(near3(store(ns)["power.missing.color"], { 0.9, 0.1, 0.1 }), "the pick previews")
    picker.move(start[1], start[2], start[3])
    picker.move(0.1, 0.9, 0.1)
    picker.cancel()
    T.eq(dump(plain(ns.mod.db.instances.player)), saved, "a cancelled pick writes nothing")
    T.truthy(near3(store(ns)["power.missing.color"], start), "the preview back at the start")
    T.isnil(rawget(ns.mod.db.instances.player, "powerHome"), "no power home")
    T.isnil(rawget(ns.mod.db.instances.player, "fade"), "no fade")

    -- Bloom from 40% to 18% and back to 40%, released.

    local bloom = find(win, "Bloom opacity")
    T.eq(bloom.o.get(), 40, "fixture: Bloom at 40%")
    local drag = heldSlider(bloom)
    drag.to(18)
    T.near(store(ns)["bloom.alpha"], 0.18, 1e-9, "the drag draws")
    drag.to(40)
    drag.up()
    T.eq(dump(plain(ns.mod.db.instances.player)), saved, "a slider brought back writes nothing")

    -- A pick kept with Okay stores, and a slider released elsewhere stores.

    well.hit:GetScript("OnClick")(well.hit)
    picker.move(0.1, 0.2, 0.3)
    T.isnil(rawget(ns.mod.db.instances.player, "power.missing.color"), "nothing stored while the picker is open")
    picker.ok()
    T.truthy(near3(rawget(ns.mod.db.instances.player, "power.missing.color"), { 0.1, 0.2, 0.3 }), "Okay stores the pick")
    drag = heldSlider(bloom)
    drag.to(18)
    drag.up()
    T.near(rawget(ns.mod.db.instances.player, "bloom.alpha"), 0.18, 1e-9, "a release stores")
    ns.Workspace.Close()
end)

-- High: the focus, pet and target of target pickers opened and cancelled write nothing.
T.test("p3 global review2: opening and cancelling a picker on a sparse focus, pet or target of target writes nothing",
    function()
    local SW = require("secondary_world")
    local units = { focus = "Focus", pet = "Pet", targettarget = "TargetTarget" }
    for module, name in pairs(units) do
        local DUI, ns = load({ on = false })
        stub.units.focus = { name = "Frostweaver", class = "MAGE", isPlayer = true, health = 740, maxHealth = 1000,
            pct = 74, mana = 610, maxMana = 1000, powerType = 0, powerToken = "MANA", level = 60, reaction = 5,
            guid = "Player-1-0000FOCUS" }
        local sparse = { schema = 10, ["health.cut"] = 3 }
        ns.mod.db.instances = ns.mod.db.instances or {}
        ns.mod.db.instances[module] = sparse
        ns.mod.db[module].enabled = true
        local scope = { focus = "focus.enabled", pet = "pet.enabled", targettarget = "targettarget.enabled" }
        DUI:Set("UnitFrames", scope[module], false)
        ns.Player[name].Apply()
        local saved = dump(plain(sparse))
        local W, open = ns.DUI.Widgets, ns.DUI.Widgets.OpenColorPicker
        local opened = 0
        W.OpenColorPicker = function(start, onChange)
            opened = opened + 1
            onChange({ start[1], start[2], start[3] })
        end
        local all = allControls(ns, module)
        T.truthy(all["Health background color"], module .. ": the Health background color row")
        ns.Workspace.Open(module)
        local win = ns.Workspace.Window()
        local b = T.sections(win)[all["Health background color"].tab]
        b:GetScript("OnClick")(b)
        local well = find(win, "Health background color")
        well.hit:GetScript("OnClick")(well.hit)
        W.OpenColorPicker = open
        T.eq(opened, 1, module .. ": the picker opened")
        T.eq(dump(plain(ns.mod.db.instances[module])), saved, module .. ": opening and cancelling writes nothing")
        ns.Workspace.Close()
    end
    T.truthy(SW, "the secondary world loads")
end)

-- Medium: a cancel back to a start within Daylight UI's own 1e-4 keeps the inheritance.
T.test("p3 global review2: cancelling a picker on a near-equal global color keeps the Player following", function()
    local _, ns = load()
    local L, st = ns.Links, store(ns)
    setGlobal(ns, "unit.powerTrack", { 0.20005, 0.40004, 0.60003 })
    local picker = gamePicker()
    local win = openTab(ns, "player", 4)
    local well = find(win, "Power well color")
    T.eq(well.src.text:GetText(), "Global", "fixture: inherited")
    well.hit:GetScript("OnClick")(well.hit)
    picker.move(0.9, 0.1, 0.1)
    picker.move(0.2, 0.4, 0.6)
    picker.cancel()
    T.isnil(rawget(st, "power.missing.color"), "no own value left")
    T.eq(L.Source("player", st, "power.missing.color"), "global", "still Global")
    setGlobal(ns, "unit.powerTrack", { 0, 1, 0 })
    T.truthy(near3(st["power.missing.color"], { 0, 1, 0 }), "a global edit still reaches it")
    ns.Workspace.Close()
end)

-- Medium: Reset to Preset and Reset everything drop the follow marks.
T.test("p3 global review2: Reset to Preset and Reset everything clear the Global appearance follow marks", function()
    for _, part in ipairs({ "appearance", "component" }) do
        local _, ns = load()
        local P, L, st = ns.Player, ns.Links, store(ns)
        T.truthy(P.Set("power.look", "A"))
        L.FollowSection("player", st, "power", function(k) return P.Reset(k) end)
        T.truthy(P.Set("power.look", "A"))
        T.eq(rawget(st, L.FOLLOW_KEY)["power.missing.color"], true, part .. ": fixture: marked")
        P.ResetPart(part)
        T.isnil(rawget(st, L.FOLLOW_KEY), part .. ": the marks gone")
        setGlobal(ns, "unit.powerTrack", { 0, 1, 0 })
        T.truthy(P.Set("power.look", "A"))
        T.truthy(near3(st["power.missing.color"], ns.Style.PowerDefault("missing.color", "A")),
            part .. ": Original Foot keeps its own well again")
    end
end)

-- Medium: a global reset never makes a stopped Player's store; counts are real removals.
T.test("p3 global review2: a global reset leaves a stopped Player alone and counts real removals only", function()
    local _, ns = load()
    local P = ns.Player
    ns.mod.db.player.enabled = false
    P.Apply()
    T.falsy(P.Frame() and P.Frame().running, "fixture: the Player stopped")
    ns.mod.db.instances.player = nil
    local redraws = 0
    local redraw = P.Production.Redraw
    P.Production.Redraw = function(...) redraws = redraws + 1; return redraw(...) end
    local n = ns.Links.ResetGlobalSection("health")
    T.eq(n, 0, "an empty Health section removes nothing")
    T.eq(select(1, ns.Links.ResetGlobalSection("power")), 0, "an empty Power section removes nothing")
    T.truthy(ns.Links.SetGlobal("unit.bloom", 0.3))
    T.truthy(ns.Links.SetGlobal("unit.healthBorderWidth", 2))
    T.eq(select(1, ns.Links.ResetGlobalSection("health")), 2, "two stored, two removed")

    -- From the page, on an empty section and on a stored value.

    local win = openTab(ns, "general", 2)
    local reset = find(win, "Reset section")
    reset.hit:GetScript("OnClick")(reset.hit)
    T.truthy(ns.Links.SetGlobal("unit.bloom", 0.3))
    local reset = find(win, "Reset section")
    reset.hit:GetScript("OnClick")(reset.hit)
    ns.Workspace.Close()
    T.eq(redraws, 0, "no repaint of the stopped frame")
    T.isnil(ns.mod.db.instances.player, "no Player store made")
    P.Production.Redraw = redraw
end)

-- Medium: the source tag follows a resize, and a Local tag leaves its label room.
T.test("p3 global review2: the source tag is placed again on resize and leaves a narrow label its room", function()
    local _, ns = load()
    local P = ns.Player
    T.truthy(P.Set("shadow.alpha", 0.3))
    local ws = ns.mod.db.instances.workspace or {}
    ns.mod.db.instances.workspace = ws
    ws.w, ws.h = 1600, 960
    local win = openTab(ns, "player", 4)
    local shadow = find(win, "Shadow opacity")
    local right0, x0 = shadow.src.right, select(4, shadow.src.frame:GetPoint(1))
    ws.w = 1250
    ns.Workspace.Layout()
    local right1, x1 = shadow.src.right, select(4, shadow.src.frame:GetPoint(1))
    T.truthy(right1 < right0, "fixture: the line narrowed")
    ns.Workspace.Close()
    win = openTab(ns, "player", 4)
    local fresh = find(win, "Shadow opacity")
    T.eq(fresh.src.right, right1, "fixture: a fresh window at the new width")
    T.near(x1, select(4, fresh.src.frame:GetPoint(1)), 1e-6, "the tag sits where a fresh layout puts it")
    T.truthy(math.abs(x1 - x0) > 1, "it moved with the line")

    -- A narrow line: the label keeps its whole text or 60% of the line.

    T.truthy(P.Set("border.damageFlash", true))
    ns.Workspace.Refresh()
    local flash = find(win, "Damage flash")
    local src = flash.src
    src:Layout(160, src.lineY, src.lineH, src.s, 0)
    local G = ns.Geometry
    local labelPx = flash.label:GetWidth() / G.Px(flash.frame, 1)
    local full = flash.label:GetStringWidth() / G.Px(flash.frame, 1)
    T.truthy(labelPx >= math.min(full, 160 * ns.Controls.SOURCE_LABEL) - 1, ("the label keeps %d px of its %d"):format(
        labelPx, full))
    T.truthy(src.w <= 160 - math.min(full, 96) - 6 + 1, "the tag takes the rest")
    T.truthy(src.frame:IsShown() and src.frame:IsMouseEnabled(), "Use global still takes the click")
    ns.Workspace.Close()
end)

-- Medium: a color gesture writes only to the key and profile it began on.
T.test("p3 global review2: a delayed color gesture never writes to another selection or profile", function()
    local _, ns = load()
    local P, WP, st = ns.Player, ns.WorkspacePlayer, store(ns)
    for _, text in ipairs({ "amount", "percent" }) do T.truthy(P.Set(text .. ".shadow", true)) end
    T.truthy(P.Set("amount.shadowColor", { 0.5, 0.5, 0.5 }))
    T.truthy(P.Set("percent.shadowColor", { 0.4, 0.3, 0.2 }))
    local W, open = ns.DUI.Widgets, ns.DUI.Widgets.OpenColorPicker
    local pick
    W.OpenColorPicker = function(_, onChange) pick = onChange end
    WP.SelectText("amount")
    local win = openTab(ns, "player", 4)
    local swatch = find(win, "Text shadow color")
    T.truthy(swatch, "the selected text's shadow color")
    swatch.hit:GetScript("OnClick")(swatch.hit)
    pick({ 0.9, 0.1, 0.1 })
    WP.SelectText("percent")
    ns.Workspace.Refresh()
    pick({ 0.1, 0.95, 0.24 })
    pick({ 0.5, 0.5, 0.5 })
    W.OpenColorPicker = open
    T.truthy(near3(rawget(st, "amount.shadowColor"), { 0.5, 0.5, 0.5 }), "Amount back as it was")
    T.truthy(near3(rawget(st, "percent.shadowColor"), { 0.4, 0.3, 0.2 }), "Percent untouched")
    ns.Workspace.Close()

    -- A global picker open while the profile is replaced writes nothing into the new one.

    setGlobal(ns, "unit.powerTrack", { 0.3, 0.3, 0.3 })
    win = openTab(ns, "general", 2)
    local g = find(win, "Power well color")
    W.OpenColorPicker = function(_, onChange) pick = onChange end
    g.hit:GetScript("OnClick")(g.hit)
    pick({ 0.9, 0.1, 0.1 })
    local old = ns.mod.db
    local fresh = plain(old)
    fresh.instances.general["unit.powerTrack"] = { 0.6, 0.6, 0.6 }
    ns.mod.db = fresh
    pick({ 0.2, 0.2, 0.2 })
    pick({ 0.3, 0.3, 0.3 })
    W.OpenColorPicker = open
    T.truthy(near3(fresh.instances.general["unit.powerTrack"], { 0.6, 0.6, 0.6 }), "the new profile untouched")
    ns.mod.db = old
    ns.Workspace.Close()
end)

-- == Review 2: injected faults ==

T.test("p3 global review2: a protected follow entry is refused, never read as absent", function()
    local _, ns = load()
    local L, P, st = ns.Links, ns.Player, store(ns)
    T.truthy(P.Set("power.look", "A"))
    T.truthy(P.Set("power.missing.color", { 0.1, 0.2, 0.3 }))
    local entry = stub.Secret(true)
    rawset(st, L.FOLLOW_KEY, { ["power.missing.color"] = entry })
    local reset = function(k) return P.Reset(k) end
    T.falsy(L.UseGlobal("player", st, "power.missing.color", reset), "Use global refused")
    local _, ok = L.FollowSection("player", st, "power", reset)
    T.falsy(ok, "Follow global reports the refusal")
    T.truthy(near3(rawget(st, "power.missing.color"), { 0.1, 0.2, 0.3 }), "the value kept")
    _, ok = L.ResetSection("player", st, "power", reset)
    T.falsy(ok, "Reset section reports the refusal")
    T.eq(rawget(rawget(st, L.FOLLOW_KEY), "power.missing.color"), entry, "the protected entry kept")
    T.truthy(near3(rawget(st, "power.missing.color"), { 0.1, 0.2, 0.3 }), "and the value")
end)

T.test("p3 global review2: a secret power look keeps the calibrated keys at their own defaults", function()
    local _, ns = load()
    local L, st = ns.Links, store(ns)
    rawset(st, "power.look", stub.Secret("E"))
    T.truthy(L.Calibrated("player", st, "power.missing.color"), "the well's calibration holds")
    T.truthy(L.Calibrated("player", st, "power.alpha"), "the opacity's too")
    rawset(st, "power.look", nil)
end)

T.test("p3 global review2: a detached copy never walks a protected follow table", function()
    local p, g = savedProfile()
    p.globalFollow = stub.Secret({ ["power.alpha"] = true })
    local DUI, ns = load({ player = p, general = g, on = false })
    ns.mod.db.player.enabled = true
    DUI:Set("UnitFrames", "player.enabled", false)
    local realNext, walked = next, 0
    _G.next = function(t, k)
        if issecretvalue(t) then walked = walked + 1 end
        return realNext(t, k)
    end
    local ok, err = pcall(function() ns.Player.Settings() end)
    _G.next = realNext
    T.truthy(ok, tostring(err))
    T.eq(walked, 0, "the protected table is kept whole")
end)

T.test("p3 global review2: a secret local bloom opacity falls back in the repaint and on the Appearance page", function()
    local _, ns = load()
    local st = store(ns)
    rawset(st, "bloom.alpha", stub.Secret(0.4))
    local ok, err = pcall(function()
        ns.Player.Colors()
        ns.Player.Apply()
        local win = openTab(ns, "player", 4)
        ns.Workspace.Layout()
        T.truthy(find(win, "Bloom opacity"), "the Appearance page opens")
        ns.Workspace.Close()
    end)
    rawset(st, "bloom.alpha", nil)
    T.truthy(ok, tostring(err))
end)
