local stub = require("stub")
require("former_look").Use()

-- The cast bar in E Ivory Pulse (docs/tasks/p1-cast.yaml; Study 030-B E and 030-C's states) on
-- the real pinned Daylight UI: the fill on the material in three stops, the strip's two angles,
-- the border, bloom and shadow, the glow and edge on the fill's free end, a channel's real ticks,
-- the protected hatch (a secret flag only through FromBoolean setters), the interrupted fault
-- line, the completed look on a real success, the texts under the strip, every layer's off, and
-- Porcelain still selectable.

local function player(o)
    o = o or {}
    return { name = "Pinno", class = o.class or "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62,
        mana = 300, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, o.scale or 0.64)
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
    end
end

local function startCast(ns, o)
    o = o or {}
    stub.units.player.cast = { name = o.name or "Frostbolt", texture = 135846, notInterruptible = o.ni,
        duration = o.duration or stub.Duration(1.5), spellID = o.spell or 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", o.guid or "Cast-1", o.spell or 116)
    settle(ns)
end

local function startChannel(ns, spell)
    stub.units.player.channel = { name = "Arcane Missiles", duration = stub.Duration(3), spellID = spell or 5143 }
    stub.FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-2", spell or 5143)
    settle(ns)
end

local function hex(ns, h) return ns.Style.Hex(h) end

-- A gradient's two ends as { r, g, b } and their alpha.
local function ends(t)
    local g = t.__gradient
    return { g[2].r, g[2].g, g[2].b }, { g[3].r, g[3].g, g[3].b }, g[2].a
end

local function rgbNear(actual, expected, msg)
    for i = 1, 3 do T.near(actual[i], expected[i], 1e-6, msg .. " " .. i) end
end

local function mat(ns) return cast(ns).bar.mat end

-- The ink line along the fill's slanted end.
local function edge(ns) return mat(ns).print.line end

-- == The look and its choice ==

T.test("cast ivory: a V2 player's cast draws through the material, not FillStops", function()
    local _, ns = load()
    startCast(ns)
    local b = cast(ns).bar
    local m = b.mat
    T.truthy(m and b.bar.material == m, "the cast bar carries the material")
    T.eq(m.mode, "stops")
    T.falsy(b.bar.stopsOn, "no Porcelain stops")
    T.truthy(m.lo:IsShown() and m.hi:IsShown(), "the two stop pieces draw")
    T.falsy(b.acc.tracer:IsShown() or b.acc.head:IsShown(), "no tracer or head")
    T.eq(#b.list, 0, "no Porcelain border or signature")
end)

T.test("cast ivory: Porcelain stays selectable and keeps its keys; a Porcelain body draws it untouched", function()
    local _, ns = load()
    ns.Player.Set("castFill.depth", 50)
    ns.Player.Set("cast.look", "porcelain")
    startCast(ns)
    local b = cast(ns).bar
    T.truthy(b.bar.stopsOn, "Porcelain's stops")
    T.falsy(b.mat.past:IsShown(), "the material put away")
    T.eq(ns.Player.Settings()["castFill.depth"], 50, "its own value kept")
    T.truthy(b.acc.tracer:IsShown(), "the tracer returns")
    ns.Player.Set("cast.look", "ivory")
    T.falsy(b.bar.stopsOn, "back on the material")
    T.truthy(b.mat.lo:IsShown())

    local _, ns2 = load({ body = "porcelain" })
    T.eq(ns2.Player.Settings()["cast.look"], "porcelain", "a Porcelain body's cast follows it")
    startCast(ns2)
    T.isnil(cast(ns2).bar.mat, "no material made while the look is Porcelain")
end)

-- == Ivory Pulse ==

T.test("cast ivory: three colors at 0, .78 and 1 over the fill, the split on the client's timer", function()
    local _, ns = load()
    startCast(ns)
    local m, b = mat(ns), cast(ns).bar
    local a, bb = ends(m.lo)
    rgbNear(a, hex(ns, "88652c"), "start")
    rgbNear(bb, hex(ns, "c69b4a"), "middle")
    local c, d = ends(m.hi)
    rgbNear(c, hex(ns, "c69b4a"), "middle again")
    rgbNear(d, hex(ns, "f8e3ab"), "end")
    T.near(m.split:GetWidth(), ns.Geometry.Px(b.bar, b.W * 0.78), 1e-6, "split at .78 of the strip")
    T.truthy(m.split.__timer and m.split.__timer[1] == b.bar.__timer[1], "the split runs on the same duration")
    T.eq(m.fill.__vertex[4], 0, "the fill texture clear under its stops")
end)

T.test("cast ivory: border .85 at 1.25, bloom .24 sigma 3 spread 1 in the middle color, shadow .65 down 2", function()
    local _, ns = load()
    startCast(ns)
    local r = mat(ns).last
    T.near(r.border.alpha, 0.85, 1e-9)
    T.near(r.border.size, 1.25, 1e-9)
    rgbNear(r.border.color, hex(ns, "c69b4a"), "rim in the middle color")
    T.near(r.bloom.alpha, 0.24, 1e-9)
    T.eq(r.bloom.sigma, 3)
    T.eq(r.bloom.spread, 1)
    rgbNear(r.bloom.color, hex(ns, "c69b4a"), "bloom")
    T.near(r.shadow.alpha, 0.65, 1e-9)
    T.eq(r.shadow.y, -2, "2 px down")
    T.eq(r.shadow.spread, 0)
    local m = mat(ns)
    T.truthy(m.bloom.used > 0 and m.shadow.used > 0, "both soft layers drawn")
    local v = m.bloom.pool[1].__vertex
    rgbNear(v, hex(ns, "c69b4a"), "bloom pieces")
    T.near(v[4], 0.24, 1e-9)
    T.eq(r.glow, 0, "no vibrancy")
    T.eq(r.grain, 0, "no grain")
end)

T.test("cast ivory: the strip's two angles, 5 at the top left and 4 at the bottom right", function()
    local _, ns = load({ stack = true })
    startCast(ns)
    local m = mat(ns)
    T.eq(m.last.cut, 5)
    T.eq(m.last.tail.cut, 4)
    T.near(m.shape.tail.cut, 4, 1e-6, "scale 1 at 0.64")
    T.eq(m.shape.tail.lean, "bottom")
    T.falsy(m.mirror, "the angle on the left")
    T.truthy(m.tails, "the tail masks made")
    T.truthy(m.accents.tail, "the accents wear the tail")
    T.eq(cast(ns).bar.W, ns.Player.Production.Frame().px.W, "as wide as the frame, as today")
    T.eq(cast(ns).bar.H, 24, "as tall as today")
end)

T.test("cast ivory: the 10 px glow at .65 and the 1.5 px edge at .95 on the fill's free end", function()
    local _, ns = load({ stack = true })
    startCast(ns)
    local m = mat(ns)
    local a = m.accents
    local q = ns.Construct.LeadGlow(10, 24, 1)
    for i = 1, 3 do
        local t = a.lead[i]
        T.truthy(t:IsShown(), "glow quad " .. i)
        local p, rel, rp = t:GetPoint(1)
        T.eq(p, "TOP")
        T.truthy(rel == m.fill and rp == "TOPRIGHT", "on the fill's free end")
        rgbNear(t.__vertex, hex(ns, "f8e3ab"), "glow color")
        T.near(t.__vertex[4], 0.65, 1e-9)
        T.near(t:GetWidth(), ns.Geometry.Px(m.bar, q.w), 1e-6, "glow width")
    end
    T.eq(edge(ns).__vertex[4], 0.95)
    T.eq(m.last.comic.slant.size, 1.5, "edge 1.5 px")
    T.truthy(edge(ns):IsShown())
    T.falsy(a.hatch and a.hatch:IsShown(), "no hatch on a plain cast")
    T.falsy(a.fault and a.fault:IsShown(), "no fault line")
end)

T.test("cast ivory: LeadGlow is the blurred 10 px box, its caps split a short chassis", function()
    local _, ns = load()
    local C = ns.Construct
    local q = C.LeadGlow(10, 14, 1)
    local box = math.sqrt(35)
    T.near(q.box, box, 1e-9, "stdDeviation 3 is three boxes of sqrt(35)")
    T.near(q.w, 10 + 3 * box, 1e-9)
    T.near(q.cap, 7, 1e-9, "14 px: the caps meet at the middle")
    T.eq(q.quads[2].h, 0)
    local big = C.LeadGlow(20, 60, 2)
    T.near(big.box, box * 4, 1e-9, "twice the size at twice the scale")
    T.isnil(C.LeadGlow(0, 14, 1), "size 0 is none")
end)

T.test("cast ivory: the hatch period and the fault line's place", function()
    local _, ns = load()
    local pw, ph = ns.Construct.HatchPeriod(6)
    T.near(pw, 6 / math.cos(math.rad(35)), 1e-9)
    T.near(ph, 6 / math.sin(math.rad(35)), 1e-9)
    local r = ns.Construct.FaultLine(198, 14, 1, { width = 2, inset = 6, bottom = 2 })
    T.truthy(r.x == 6 and r.w == 186 and r.y == 11 and r.h == 2, "M6 12 H192, 2 px")
end)

-- == States ==

T.test("cast ivory: a channel draws the cooler colors and its real ticks only", function()
    local DUI, ns = load()
    DUI:Set("UnitFrames", "casts.channelTicks", true)
    startChannel(ns, 5143)
    local m = mat(ns)
    local a = ends(m.lo)
    rgbNear(a, hex(ns, "516b77"), "channel start")
    local _, d = ends(m.hi)
    rgbNear(d, hex(ns, "e1f6f7"), "channel end")
    local shown = {}
    for _, t in ipairs(cast(ns).state.ticks) do if t:IsShown() then shown[#shown + 1] = t end end
    T.eq(#shown, 2, "Arcane Missiles hits three times: two marks, never 25/50/75")
    rgbNear(shown[1].__vertex, hex(ns, "e1f6f7"), "tick ink")
    T.near(shown[1].__vertex[4], 0.8, 1e-9)
    T.near(shown[1]:GetWidth(), ns.Geometry.Px(cast(ns).bar.frame, 1.5), 1e-6, "1.5 px")
    local _, _, _, _, y = shown[1]:GetPoint(1)
    T.near(y, -ns.Geometry.Px(cast(ns).bar.frame, 2), 1e-6, "inset 2 px from the top")
    ns.Player.Set("castChannel.on", false)
    rgbNear((ends(m.lo)), hex(ns, "88652c"), "channel look off: the cast's colors")
end)

T.test("cast ivory: a plain protected cast draws graphite, the hatch and its rim", function()
    local _, ns = load({ stack = true })
    startCast(ns, { ni = true })
    local m = mat(ns)
    rgbNear((ends(m.lo)), hex(ns, "3b444b"), "protected start")
    rgbNear(m.last.border.color, hex(ns, "a9b4bd"), "rim")
    local h = m.accents.hatch
    T.truthy(h and h:IsShown(), "the hatch")
    rgbNear(h.__vertex, hex(ns, "d6dce0"), "hatch ink")
    T.near(h.__vertex[4], 0.45, 1e-9)
    T.eq(h.__texture or h:GetTexture(), ns.Media.SHAPES.hatch)
    local pw, ph = ns.Construct.HatchPeriod(6)
    local tc = h.__texCoord
    T.near(tc[2], cast(ns).bar.W / pw, 1e-9, "tiled from the strip's left")
    T.near(tc[4], 24 / ph, 1e-9)
    ns.Player.Set("castHatch.on", false)
    T.falsy(m.accents.hatch:IsShown(), "hatch off draws nothing")
end)

T.test("cast ivory: a secret not-interruptible flag reaches the protected look only through FromBoolean setters", function()
    local _, ns = load()
    local Ca = cast(ns)
    local ok, err = pcall(startCast, ns, { ni = stub.Secret(true) })
    T.truthy(ok, tostring(err))
    local m = mat(ns)
    rgbNear((ends(m.lo)), hex(ns, "88652c"), "the painted look is the cast's")
    local f = m.flagged
    T.truthy(f and f.on, "the flagged look is drawn")
    T.truthy(f.view.layer.__alphaFromBoolean ~= nil, "the protected rim by the flag")
    T.truthy(m.view.layer.__alphaFromBoolean ~= nil and m.view.layer.__alphaFromBoolean[2] == 0, "the cast's rim the other way")
    T.truthy(m.lo.__alphaFromBoolean ~= nil and m.accents.flagLo.__alphaFromBoolean ~= nil, "the fills by the flag")
    rgbNear((ends(m.accents.flagLo)), hex(ns, "3b444b"), "flagged stops")
    T.truthy(m.accents.hatch.__alphaFromBoolean ~= nil, "the hatch by the flag")
    T.truthy(m.accents.lead[1].__vertexFromBoolean ~= nil, "the glow recolored by the flag")
    T.truthy(m.bloom.pool[1].__vertexFromBoolean ~= nil, "the bloom recolored by the flag")

    -- Every true reads secret while the bar paints: nothing compares the flag.

    local real = _G.issecretvalue
    _G.issecretvalue = function(v) return v == true or real(v) end
    local ok2, err2 = pcall(Ca.Paint)
    _G.issecretvalue = real
    T.truthy(ok2, tostring(err2))

    -- A plain cast puts the painted look back.

    startCast(ns, { ni = false, guid = "Cast-3" })
    T.falsy(f.on)
    T.eq(m.view.layer:GetAlpha(), 1)
    T.eq(m.lo:GetAlpha(), 1)
    T.falsy(f.view.layer:IsShown())
    T.falsy(m.accents.hatch:IsShown())
end)

T.test("cast ivory: under a secret flag the comic fill's slanted end turns with the fill", function()
    stub.pluginLoaded = nil
    local _, ns = load()
    require("former_look").Use()
    startCast(ns, { ni = stub.Secret(true) })
    local m = mat(ns)
    T.truthy(m.flagged and m.flagged.on and m.print.end_:IsShown(), "a flagged fill with a slanted end")
    T.truthy(m.fill.__alphaFromBoolean ~= nil, "the cast's fill goes by the flag")
    local e = m.print.end_
    T.truthy(e.__vertexFromBoolean ~= nil or e.__alphaFromBoolean ~= nil, "and its slanted end with it")
end)

T.test("cast ivory: an interrupt holds the bar out in #1a2022 with the fault line and a red rim, no STOP", function()
    local _, ns = load()
    startCast(ns)
    local Ca = cast(ns)
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 116)
    settle(ns)
    T.truthy(Ca.state.holding)
    T.eq(stub.Plain(Ca.bar.bar:GetValue()), 1, "held full, as today")
    local m = mat(ns)
    rgbNear((ends(m.lo)), hex(ns, "1a2022"), "out")
    local _, d = ends(m.hi)
    rgbNear(d, hex(ns, "f79582"), "the stops' last color")
    rgbNear(m.last.border.color, hex(ns, "f79582"), "red rim")
    local fl = m.accents.fault
    T.truthy(fl and fl:IsShown(), "the fault line")
    rgbNear(fl.__vertex, hex(ns, "f79582"), "fault ink")
    T.falsy(m.accents.lead[1]:IsShown(), "no glow in a hold")
    T.eq(stub.Text(Ca.bar.time) or "", "", "no STOP")
    stub.units.player.cast = nil
    stub.RunTimers()
    T.falsy(Ca.state.holding)
end)

T.test("cast ivory: a real success of the showing cast holds it full in green, then it folds", function()
    local _, ns = load()
    local Ca = cast(ns)
    startCast(ns)
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 116)
    settle(ns)
    T.truthy(Ca.state.holding, "held")
    T.eq(Ca.state.outcome, "completed")
    T.eq(stub.Plain(Ca.bar.bar:GetValue()), 1)
    local m = mat(ns)
    rgbNear((ends(m.lo)), hex(ns, "246c4c"), "green start")
    local _, d = ends(m.hi)
    rgbNear(d, hex(ns, "a7e9bc"), "green end")
    T.eq(stub.Text(Ca.bar.time) or "", "", "no DONE")
    T.eq(stub.Text(Ca.bar.label), "Frostbolt", "the spell's name stays")
    stub.units.player.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_STOP", "player", "Cast-1", 116)
    settle(ns)
    T.truthy(Ca.holder:IsShown(), "the stop waits for the hold")
    stub.RunTimers()
    settle(ns)
    T.falsy(Ca.state.holding)
    T.falsy(Ca.holder:IsShown(), "folded after the hold")
end)

T.test("cast ivory: no completed look for another spell, a channel or with it off", function()
    local _, ns = load()
    local Ca = cast(ns)
    startCast(ns)
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 133)
    T.falsy(Ca.state.holding, "another cast's success")
    stub.units.player.cast = nil
    startChannel(ns)
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 5143)
    T.falsy(Ca.state.holding, "a channel's success comes at its start")
    stub.units.player.channel = nil
    ns.Player.Set("castCompleted.on", false)
    startCast(ns, { guid = "Cast-4" })
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", 116)
    T.falsy(Ca.state.holding, "completed look off")
    ns.Player.Set("castCompleted.on", true)
    ns.Player.Set("castCompleted.hold", 0)
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", 116)
    T.falsy(Ca.state.holding, "a hold of 0")
end)

T.test("cast ivory: a spell's own color or the custom fill draws the cast in one color", function()
    local _, ns = load()
    local c = { 0.2, 0.4, 0.6 }
    ns.Player.Set("castFill.source", "custom")
    ns.Player.Set("castFill.custom", c)
    startCast(ns)
    local m = mat(ns)
    T.eq(m.mode, "flat", "one color over the whole fill")
    rgbNear(m.fill.__vertex, c, "the custom fill")
    rgbNear(m.last.border.color, c, "the rim follows")
end)

-- == Texts ==

T.test("cast ivory: the spell 12.5 px and the time 10.5 px under the strip, the reveal holding them", function()
    local _, ns = load({ stack = true })
    startCast(ns)
    local Ca = cast(ns)
    local b = Ca.bar
    local s = ns.Player.Settings()
    T.near(s["castSpell.size"], tonumber(("%.7g"):format(12.5 / 1.2)), 1e-9, "12.5 reference px, as Former.lua holds it")
    T.near(s["castTime.size"] * 1.2, 10.5, 1e-9)
    T.eq(s["castText.place"], "below")
    local p, _, _, x, y = b.label:GetPoint(1)
    T.eq(p, "TOPLEFT")
    local inset = ns.Style.CAST.text.inset
    T.near(x, ns.Geometry.Px(b.frame, inset), 1e-6, "clear of the slant")
    T.near(-y, ns.Geometry.Px(b.frame, 24 + 14 - ns.Style.UNIT.ascent * s["castSpell.size"] * 1.2), 1e-6, "baseline 14 px under the strip")
    local tp, _, _, tx = b.time:GetPoint(1)
    T.eq(tp, "TOPRIGHT")
    T.near(tx, ns.Geometry.Px(b.frame, b.W - inset), 1e-6)
    rgbNear(b.time.__textColor or { b.time:GetTextColor() }, hex(ns, "f8e3ab"), "the time in the state's last color")
    local P = Ca.state.at
    T.truthy(P.band > 0, "the texts' band")
    T.eq(Ca.Foot(), P.top + 24 + P.band, "the swing hangs under the texts")
    T.truthy(P.pad > 0, "the clip reaches the bloom")
    ns.Player.Set("castText.place", "inside")
    T.eq(Ca.state.at.band, 0)
end)

-- == Off, zero and kept choices ==

T.test("cast ivory: each layer off draws nothing; an explicit 0 is kept", function()
    local _, ns = load()
    startCast(ns)
    local m = mat(ns)
    ns.Player.Set("castBloom.on", false)
    T.falsy(m.bloom.on, "bloom off")
    ns.Player.Set("castShadow.alpha", 0)
    T.falsy(m.shadow.on, "shadow at 0")
    T.eq(ns.Player.Settings()["castShadow.alpha"], 0, "the 0 is kept")
    T.falsy(ns.Layout.IsDefault(ns.Player.Settings(), ns.Player.DEFAULTS, "castShadow.alpha"), "as the player's own")
    ns.Player.Set("castGlow.on", false)
    for i = 1, 3 do T.falsy(m.accents.lead[i]:IsShown(), "glow off") end
    T.truthy(edge(ns):IsShown(), "the edge is its own")
    ns.Player.Set("castRim.on", false)
    T.falsy(m.ink.border.on, "no ink border beside the edge")
    ns.Player.Reset("castRim.on")
    T.truthy(m.ink.border.on, "back")
    ns.Player.Set("castEdge.alpha", 0)
    T.falsy(edge(ns):IsShown(), "edge at 0")
    ns.Player.Set("castRim.on", false)
    T.falsy(m.ink.border.on, "no ink border")
    local any = false
    for _, t in pairs(m.view.jk) do if t:IsShown() then any = true end end
    T.falsy(any, "no border")
    ns.Player.Reset("castRim.on")
    T.eq(ns.Player.Settings()["castRim.on"], true, "a scoped reset")
end)

T.test("cast ivory: nothing runs at rest", function()
    local _, ns = load()
    local Ca = cast(ns)
    startCast(ns)
    stub.units.player.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_STOP", "player", "Cast-1", 116)
    settle(ns)
    T.falsy(Ca.holder:IsShown())
    for _, f in ipairs({ Ca.holder, Ca.bar.frame }) do
        for _, child in ipairs({ f:GetChildren() }) do
            T.isnil(child.__scripts and child.__scripts.OnUpdate, "no OnUpdate at rest")
        end
    end
end)
