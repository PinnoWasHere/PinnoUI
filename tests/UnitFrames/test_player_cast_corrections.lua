local stub = require("stub")
require("former_look").Use()

-- The cast bar's Ivory Pulse corrections (docs/tasks/p1-cast.yaml, review round one): a secret
-- flag reaches its setters whole, completion only for a cast that showed and is the cached one,
-- look switches with zero opacity or mid-hold, the glow and edge in their own slots, a stored
-- time color kept, and the scoped reset of every cast key. The fake secret cannot trap a truth
-- test, so the cast path's source is scanned too, each occurrence on its own.

local function player(o)
    o = o or {}
    return { name = "Pinno", class = o.class or "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62,
        mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    if o.body then ns.Player.Set("architecture", o.body) end
    if o.stack then ns.Player.Set("arrangement", "stack") end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns
end

local function cast(ns) return ns.Player.Production.cast end

local function settle(ns)
    local Ca = cast(ns)
    for _ = 1, 40 do
        local frames = { Ca.holder:GetChildren() }
        if Ca.revealer then frames[#frames + 1] = Ca.revealer end
        if Ca.turner then frames[#frames + 1] = Ca.turner end
        for _, child in ipairs(frames) do
            if child.__scripts and child.__scripts.OnUpdate and child:IsVisible() then stub.RunOnUpdate(child, 0.02) end
        end
        if Ca.revealer and Ca.revealer.__scripts and Ca.revealer.__scripts.OnUpdate then
            stub.RunOnUpdate(Ca.revealer, 0.02)
        end
    end
end

local function arm(o)
    o = o or {}
    stub.units.player.cast = { name = o.name or "Frostbolt", texture = o.texture or 135846, notInterruptible = o.ni,
        duration = o.duration or stub.Duration(1.5), spellID = o.spell or 116, tradeSkill = o.craft,
        from = o.from, to = o.to }
end

local function startCast(ns, o)
    o = o or {}
    arm(o)
    stub.FireEvent("UNIT_SPELLCAST_START", "player", o.guid or "Cast-1", o.spell or 116)
    if o.settle ~= false then settle(ns) end
end

local function hex(ns, h) return ns.Style.Hex(h) end

local function ends(t)
    local g = t.__gradient
    return { g[2].r, g[2].g, g[2].b }, { g[3].r, g[3].g, g[3].b }, g[2].a
end

local function rgbNear(actual, expected, msg)
    for i = 1, 3 do T.near(actual[i], expected[i], 1e-6, msg .. " " .. i) end
end

local function mat(ns) return cast(ns).bar.mat end

-- == 1. The secret flag ==

T.test("cast corrections: a secret flag reaches MaterialFlag whole; the protected switch gates only the options", function()
    local _, ns = load()
    local seen = {}
    local real = ns.Render.MaterialFlag
    ns.Render.MaterialFlag = function(m, flag, o)
        seen.flag, seen.o, seen.n = flag, o, (seen.n or 0) + 1
        return real(m, flag, o)
    end
    local ni = stub.Secret(true)
    local ok, err = pcall(startCast, ns, { ni = ni })
    T.truthy(ok, tostring(err))
    T.truthy(rawequal(seen.flag, ni), "the flag itself")
    T.truthy(seen.o ~= nil, "the protected look's values")
    T.truthy(mat(ns).flagged.on, "the flagged look")
    ns.Player.Set("castProtected.on", false)
    T.truthy(rawequal(seen.flag, ni), "still the flag itself, untested")
    T.isnil(seen.o, "no protected look with it off")
    T.falsy(mat(ns).flagged.on, "the painted look back")
    ns.Render.MaterialFlag = real
end)

-- == 2. The cast path's source ==

-- The cast path is secret_scan.lua's "cast" group, scanned with the calls whose results are
-- game values (a texture or spell name joined by and/or is reported there).
local secretUses = require("secret_uses")
local S = require("secret_scan")

T.test("cast corrections: the cast path never truth-tests, compares or formats a value that can be secret", function()
    local bad = S.run("cast")

    -- A name formatted only on a line that tests it first. The scanner does not see a read
    -- inside string.format, since an argument is handed on whole.

    local src = S.body("UnitFrames/PlayerTiming.lua", "function PT.New(I, o)")
    T.truthy(#src > 1000, "PT.New found")
    for line in src:gmatch("[^\n]+") do
        if not line:match("^%s*%-%-") and line:match("format%(") and line:match("%f[%w_]name%f[^%w_]")
            and not line:find("not secret(name)", 1, true) then
            bad[#bad + 1] = "a name formatted: " .. line:gsub("^%s+", "")
        end
    end
    T.eq(table.concat(bad, "\n"), "", "every maybe-secret value tested first or handed on whole")
end)

-- Each unsafe form reports, each safe one does not.

local UNSAFE = {
    "local niSecret = secret(ni)\nif niSecret and ni then end",
    "local niSecret = secret(ni)\nlocal x = not niSecret or ni and 1",
    "if state.ni then end",
    "if not state.ni then end",
    "local x = state.ni == true",
    "if not secret(ni) then end\nif state.ni then end",
    "if ni then end",
    "if not ni then end",
    "local x = ni and 1",
    "local x = ni or 1",
    "if a and ni then end",
    "if ni == true then end",
    "if true ~= ni then end",
    "if real < 3 then end",
    "local x = ni + 1",
    "local x = 2 * real",
    "local x = -real",
    "local s = name .. \"x\"",
    "local s = \"x\" .. name",
    "local n = #name",
    "local u = name:upper()",
    "local x = ni.flag",
    "local x = ni[1]",
    "local x = t[guid]",
    "local x = { [guid] = true }",
    "local a = ni\nif a then end",
    "local a = state.ni\nlocal b = a + 1",
    "local a, b = 1, ni\nif b then end",
    "if not secret(ni) then x() end\nif ni then end",
    "if secret(ni) then x() end\nif ni then end",
    "if secret(ni) then x() else return end\nif ni then end",
    "if secret(ni) and y then return end\nif ni then end",
    "if not secret(ni) or y then if ni then end end",
    "if secret(ni) then if ni then end end",
    "local x = not secret(ni) and 1 or ni and 2",
    "local x = f(not secret(ni) and 1, ni == 2)",
    "local x = secret(ni) and ni + 1",
    "if not secret(guid) then end\nlocal x = guid .. \"\"",
    "if not secret(state.ni) then end\nif state.ni then end",
    "if not secret(ni) then x() elseif ni then end",
    "local f = function() if secret(ni) then return end end\nif ni then end",
}

local SAFE = {
    "local niSecret = secret(ni)\nif not niSecret and ni then end",
    "local niSecret = secret(ni)\nlocal x = niSecret or ni == true",
    "local niSecret = secret(ni)\nif niSecret or ni then end",
    "local niSecret = secret(ni)\nif niSecret then x() elseif ni == true then y() end",
    "if not secret(ni) and ni == true then end",
    "if not secret(ni) and y and ni then end",
    "if secret(ni) then return end\nif ni then end",
    "if secret(guid) or secret(spell) or type(spell) ~= \"number\" then return end\nlocal z = guid .. \"x\"",
    "if not secret(state.ni) then if state.ni then end end",
    "if secret(guid) then x = 1 else if guid == y then end end",
    "if secret(guid) then x = 1 elseif guid == y then end",
    "f(ni)",
    "state.ni = ni",
    "local a, b = state.ni, state.spell",
    "local x = secret(ni) or ni + 1",
    "local x = f(not secret(ni) and ni == 2)",
    "if not secret(ni) then local a = ni\nif a then end end",
    "return ni",
    "local x = type(name) == \"nil\"",
    "local s = string.format(\"%s\", name)",
    "Render.SetIcon(b.icon, texture)",
    "state.castGuid = secret(guid) and UNKNOWN or guid",
    "-- if ni then end\nlocal s = \"if ni then end\"",
}

T.test("cast corrections: the secret-use scanner reports every unsafe form and passes every safe one", function()
    local names = { "ni", "name", "texture", "real", "guid" }
    local missed, wrong = {}, {}
    for _, src in ipairs(UNSAFE) do
        if #secretUses(src, names) == 0 then missed[#missed + 1] = (src:gsub("\n", " / ")) end
    end
    for _, src in ipairs(SAFE) do
        local bad = secretUses(src, names)
        if #bad > 0 then wrong[#wrong + 1] = (src:gsub("\n", " / ")) .. " -> " .. table.concat(bad, "; ") end
    end
    T.eq(table.concat(missed, "\n"), "", "unsafe forms the scanner missed")
    T.eq(table.concat(wrong, "\n"), "", "safe forms the scanner reported")
end)

T.test("cast corrections: secret spell names reach the label whole, a craft batch's included", function()
    local _, ns = load()
    local Ca = cast(ns)
    local ok, err = pcall(startCast, ns, { name = stub.Secret("Frostbolt") })
    T.truthy(ok, tostring(err))
    T.eq(stub.Text(Ca.bar.label), "Frostbolt", "a cast's secret name")
    stub.units.player.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_STOP", "player", "Cast-1", 116)
    settle(ns)

    _G.C_TradeSkillUI = { GetRemainingRecasts = function() return 2 end }
    ok, err = pcall(startCast, ns, { name = stub.Secret("Smelt Copper"), craft = true, from = 1000, to = 3000,
        spell = 2657, guid = "Cast-5" })
    T.truthy(ok, tostring(err))
    T.eq(stub.Text(Ca.bar.label), "Smelt Copper", "a secret batch name whole, never formatted")
    stub.units.player.cast = nil
    _G.C_TradeSkillUI = nil

    local get = C_Spell.GetSpellName
    C_Spell.GetSpellName = function() return stub.Secret("Fireball") end
    ok, err = pcall(Ca.Sample, true)
    C_Spell.GetSpellName = get
    T.truthy(ok, tostring(err))
    T.eq(stub.Text(Ca.bar.label), "Fireball", "the sample's secret name")
end)

-- == 3. Completion ==

T.test("cast corrections: a secret START replaces the cached identity, so the last cast's success completes nothing", function()
    local _, ns = load()
    local Ca = cast(ns)
    startCast(ns, { guid = "Cast-A" })
    startCast(ns, { guid = stub.Secret("Cast-B"), spell = 133 })
    T.falsy(Ca.Completes("Cast-A"), "the earlier cast's identity is gone")
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-A", 116)
    T.falsy(Ca.state.holding, "no completed hold for the wrong cast")
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-B", 133)
    T.falsy(Ca.state.holding, "the unknown identity matches no success")
end)

T.test("cast corrections: a success before the bar showed holds nothing", function()
    local DUI, ns = load()
    local Ca = cast(ns)
    T.truthy(ns.Daylight.MotionOn(), "the reveal animates")
    startCast(ns, { guid = "Cast-7", settle = false })
    T.falsy(Ca.holder:IsShown(), "not shown yet")
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-7", 116)
    T.falsy(Ca.state.holding, "no completed look for an unseen cast")
    startCast(ns, { guid = "Cast-8" })
    T.truthy(Ca.holder:IsShown())
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-8", 116)
    T.eq(Ca.state.outcome, "completed", "a shown cast completes")
    T.truthy(Ca.state.holding)
end)

-- == 4. Look switches ==

T.test("cast corrections: zero face opacity on either look leaves the other look's fill whole", function()
    local _, ns = load()
    local b = cast(ns).bar
    ns.Player.Set("castFace.alpha", 0)
    startCast(ns)
    T.falsy(mat(ns).lo:IsShown(), "Ivory at 0 draws no stops")
    ns.Player.Set("cast.look", "porcelain")
    T.falsy(b.bar.fillHidden, "the material put away gives the bar back whole")
    T.truthy(b.bar.stopsOn and b.bar.onFill.stopsTop:IsShown() and b.bar.onFill.stopsLow:IsShown(), "Porcelain's stops draw")
    T.truthy(b.bar:GetStatusBarTexture():IsShown(), "and the fill texture")
    ns.Player.Set("cast.look", "ivory")
    T.falsy(mat(ns).lo:IsShown(), "back on Ivory at 0")
    T.falsy(b.bar.onFill.stopsTop:IsShown(), "no Porcelain stops under Ivory")
    ns.Player.Set("castFace.alpha", 1)
    T.truthy(mat(ns).lo:IsShown() and mat(ns).hi:IsShown(), "Ivory at 1")
    ns.Player.Set("cast.look", "porcelain")
    T.truthy(b.bar.onFill.stopsTop:IsShown(), "Porcelain again")
end)

T.test("cast corrections: glow off first, then on, gives three glow quads and the edge their own textures", function()
    local _, ns = load({ stack = true })
    ns.Player.Set("castGlow.on", false)
    startCast(ns)
    local a, edge = mat(ns).accents, mat(ns).print.line
    T.truthy(edge:IsShown(), "the edge alone")
    ns.Player.Set("castGlow.on", true)
    local seen = {}
    for i = 1, 3 do
        local t = a.lead[i]
        T.truthy(t and t ~= edge, "glow quad " .. i .. " is its own")
        T.truthy(t:IsShown(), "glow quad " .. i .. " shown")
        T.near(t.__vertex[4], 0.65, 1e-9, "glow quad " .. i .. " alpha")
        seen[t] = true
    end
    T.truthy(edge:IsShown(), "the edge stays")
    T.near(edge.__vertex[4], 0.95, 1e-9, "the edge's alpha")
    T.eq(mat(ns).last.comic.slant.size, 1.5, "the edge's width")
    seen[edge] = true
    local n = 0
    for _ in pairs(seen) do n = n + 1 end
    T.eq(n, 4, "four textures")
    ns.Player.Set("castGlow.on", false)
    for i = 1, 3 do T.falsy(a.lead[i]:IsShown(), "glow off again " .. i) end
    T.truthy(edge:IsShown(), "the edge stays on")
end)

T.test("cast corrections: the first Ivory switch mid-hold or on the sample starts the split where the bar is", function()
    local _, ns = load({ body = "porcelain" })
    local Ca = cast(ns)
    startCast(ns)
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 116)
    T.truthy(Ca.state.holding)
    T.isnil(mat(ns), "no material yet")
    ns.Player.Set("cast.look", "ivory")
    T.eq(stub.Plain(mat(ns).bar:GetValue()), 1, "the bar full")
    T.eq(stub.Plain(mat(ns).split:GetValue()), 1, "the split full with it")
    T.eq(select(2, mat(ns).split:GetMinMaxValues()), 1, "on the bar's range")
    stub.units.player.cast = nil
    stub.RunTimers()

    local _, ns2 = load({ body = "porcelain" })
    local Cb = cast(ns2)
    Cb.Sample(true)
    T.isnil(mat(ns2), "no material yet")
    ns2.Player.Set("cast.look", "ivory")
    T.near(stub.Plain(mat(ns2).split:GetValue()), ns2.PlayerTiming.SAMPLE_VALUE, 1e-9, "the sample's value")
end)

T.test("cast corrections: a completed hold is never drawn as an interruption, on either look", function()
    local _, ns = load()
    local Ca = cast(ns)
    ns.Player.Set("cast.interruptedColor", { 0.9, 0.1, 0.1 })
    startCast(ns)
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 116)
    T.eq(Ca.state.outcome, "completed")
    settle(ns)
    ns.Player.Set("cast.look", "porcelain")
    T.truthy(Ca.state.holding, "the hold goes on")
    T.isnil(Ca.bar.override, "Porcelain draws the cast's own colors")
    ns.Player.Set("cast.look", "ivory")
    rgbNear((ends(mat(ns).lo)), hex(ns, "246c4c"), "green again")
end)

-- == 5. A stored time color ==

T.test("cast corrections: a profile's stored time and fill colors keep winning; state ink only when chosen", function()
    stub.pluginLoaded = nil         -- the former look stores the state ink
    local _, ns = load()
    local P = ns.Player
    local mine, fill = { 0.1, 0.8, 0.3 }, { 0.2, 0.4, 0.6 }
    P.Set("castTime.source", "custom")
    P.Set("castTime.custom", mine)
    P.Set("castFill.source", "custom")
    P.Set("castFill.custom", fill)
    startCast(ns)
    local b = cast(ns).bar
    T.eq(P.Settings()["castTime.stateInk"], false, "state ink is off")
    rgbNear(b.time.__textColor or { b.time:GetTextColor() }, mine, "the stored time color")
    rgbNear(mat(ns).fill.__vertex, fill, "the stored fill color")
    P.Set("castTime.stateInk", true)
    rgbNear(b.time.__textColor or { b.time:GetTextColor() }, fill, "state ink when chosen: the look's last stop, the custom fill")
    P.Reset("castTime.stateInk")
    rgbNear(b.time.__textColor or { b.time:GetTextColor() }, mine, "a reset follows the stored source again")

    local _, ns2 = load()
    ns2.Player.Set("castTime.source", "class")
    startCast(ns2)
    local cls = ns2.Style.ClassTextColor("MAGE")
    rgbNear(cast(ns2).bar.time.__textColor or { cast(ns2).bar.time:GetTextColor() }, cls, "a stored class color")

    local _, ns3 = load()
    startCast(ns3)
    T.eq(ns3.Player.Settings()["castTime.stateInk"], false)
    rgbNear(cast(ns3).bar.time.__textColor or { cast(ns3).bar.time:GetTextColor() }, ns3.Style.CAST.text.ink,
        "untouched, the time is in the cast's text ink")
    require("former_look").Use()
end)

-- == 6. Resets ==

T.test("cast corrections: every cast setting is in a group Reset cast bar resets", function()
    local _, ns = load()
    local P, WT = ns.Player, ns.WorkspacePlayerTiming
    T.truthy(WT and WT.CAST_GROUPS, "the cast page")
    local groups = {}
    for _, g in ipairs(WT.CAST_GROUPS) do groups[g] = true end
    local missing = {}
    for key, bar in pairs(P.TIMING) do
        local kind = P.KIND[key]
        if bar == "cast" and P.SETTINGS[key] ~= nil and (kind == "appearance" or kind == "content")
            and not groups[P.GROUP[key]] then
            missing[#missing + 1] = key .. " (" .. tostring(P.GROUP[key]) .. ")"
        end
    end
    table.sort(missing)
    T.eq(table.concat(missing, ", "), "", "no cast key outside the reset")

    P.Set("castText.place", "below")
    P.Set("castSpell.show", false)
    P.Set("castTime.stateInk", true)
    for _, g in ipairs(WT.CAST_GROUPS) do P.ResetPart(g) end
    local s = P.Settings()
    T.eq(s["castText.place"], "inside", "the text place")
    T.eq(s["castSpell.show"], true, "the spell's switch")
    T.eq(s["castTime.stateInk"], false, "state ink")
    for _, k in ipairs({ "castText.place", "castSpell.show", "castTime.stateInk" }) do
        T.falsy(ns.Layout.Touched(s, k), k .. " follows again")
    end
end)
