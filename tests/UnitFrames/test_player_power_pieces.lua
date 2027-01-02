local stub = require("stub")
require("former_look").Use()

-- The power strip's own pieces (docs/tasks/p1-power.yaml, corrections): A's bridge and D's inset
-- face, inner glow and lit edge against phase-i-values.json and the Study 030 source; each zero
-- on its own; a sparse profile from before the strip; the nested druid mana's opacity; the
-- detached strip and the cost and regeneration cues over the pieces.

local SOURCE = "studio/phase1/handoff/02-visual-authority/030-assembly/PinlineUI-Study030-A-Power.html"
local VALUES = "studio/phase1/handoff/01-contracts/phase-i-values.json"

-- The approved artwork is in the private project only, so the public suite leaves out the
-- comparisons with it.
local ARTWORK = require("pu_harness").exists(VALUES)

local function read(path)
    local f = assert(io.open(path, "rb"), path)
    local s = f:read("*a")
    f:close()
    return s
end

-- A preset's block in phase-i-values.json's power.presets.
local function preset(id)
    local s = read(VALUES)
    local at = s:find('"presets"', 1, true)
    return s:match('"' .. id .. '"%s*:%s*(%b{})', at)
end

local function player(o)
    o = o or {}
    return { name = "Pinno", class = o.class or "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62,
        mana = 300, maxMana = 500, power = o.power or 40, maxPower = o.maxPower or 100, powerType = o.powerType or 0,
        powerToken = o.powerToken or "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- PenUltimate UI after login at 5120 x 1440 and UI scale 0.64, the player module on, V2 by default.
-- o.saved is the player's store as a reload finds it.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    if o.saved then
        ns.mod.db.instances = ns.mod.db.instances or {}
        ns.mod.db.instances.player = o.saved
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns, ns.Player.Frame()
end

local function snapshot(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = snapshot(x) end
    return t
end

local function resource(kind, token)
    stub.units.player.powerType, stub.units.player.powerToken = kind, token
    stub.FireEvent("UNIT_DISPLAYPOWER", "player")
end

-- The draw list's items whose key starts with prefix, and the sum of their area by alpha.
local function items(f, prefix)
    local out, area = {}, 0
    for _, it in ipairs(f.list) do
        if it.key:sub(1, #prefix) == prefix then
            out[#out + 1] = it
            area = area + it.w * it.h * it.alpha
        end
    end
    return out, area
end

local function shown(pool)
    local n = 0
    for _, t in ipairs(pool or {}) do if t:IsShown() then n = n + 1 end end
    return n
end

-- The inset pieces shown: face, glow (body and edge), lit.
local function pieces(f)
    local p = f.power.material.inset or {}
    return shown(p.face), shown(p.glow) + shown(p.edge), shown(p.lit)
end

local function rowArea(rows)
    local n = 0
    for _, r in ipairs(rows) do n = n + r.h * r.a end
    return n
end

T.test("power pieces: A draws its bridge as the source strokes it", function()
    if ARTWORK then
        local A = preset("A")
        T.truthy(A:find('"bridge"%s*:%s*true'), "phase-i-values.json: A has the bridge")
        local html = read(SOURCE)
        T.truthy(html:find('stroke="#090b0c" stroke-width="3"', 1, true), "the source: a 3 px #090b0c band")
        T.truthy(html:find('stroke="#fff" stroke-opacity=".32"', 1, true), "and a white line at .32")
        T.truthy(html:find("M${mirror?0:5} -1.5H${mirror?157:162}", 1, true), "the band from the angle's end, over the top")
    end

    local _, ns, f = load()
    local P, S = ns.Player, ns.Style
    T.eq(#items(f, "player:bridge"), 0, "E draws no bridge")
    T.truthy(P.Set("power.look", "A"))
    local k = f.pg.k / P.REF
    local W, cut, top, x0 = f.pg.W, 5 * k, f.pg.y, f.pg.x
    local band, bandArea = items(f, "player:bridge:")
    local line, lineArea = items(f, "player:bridgeLight:")
    T.truthy(#band > 0 and #line > 0, "A: the band and the line")
    T.near(bandArea, (W - cut) * 3 * k, 1e-6, "the band: 3 px over the top, from the angle's end to the end")
    T.near(lineArea, (W - cut) * 0.5 * k * 0.32, 1e-6, "the line's outer half at .32")
    for _, it in ipairs(band) do
        T.truthy(it.y + it.h <= top and it.y >= top - math.ceil(3 * k), "the band stands over the strip's top")
        T.truthy(it.x >= x0 + math.floor(cut) and it.x + it.w <= x0 + W, "between the angle's end and the end")
        T.eq(it.host, f.view.id, "on the frame's view")
    end
    T.rgb(f.list.colors.powerBridge, S.Hex("090b0c"), "#090b0c")
    T.rgb(f.list.colors.powerBridgeLight, { 1, 1, 1 }, "white")
    local t = f.view.jk[band[1].key]
    T.truthy(t and t:IsShown(), "drawn")
    T.truthy(f.view.layer:GetFrameLevel() > f.health:GetFrameLevel(), "over the health bar")
    T.truthy(f.view.layer:GetFrameLevel() < f.power.material.over:GetFrameLevel(), "under the strip's rim")
    T.truthy(P.Set("power.look", "E"))
    T.eq(#items(f, "player:bridge"), 0, "E again: none")
end)

T.test("power pieces: D draws its inset face, inner glow and lit edge as the source does", function()
    if ARTWORK then
        local D = preset("D")
        T.truthy(D:find('"insetY"%s*:%s*2') and D:find('"insetH"%s*:%s*10'), "phase-i-values.json: inset y 2, h 10")
        T.truthy(D:find('"bloom"%s*:%s*0%.15') and D:find('"softness"%s*:%s*3'), "glow .15, softness 3")
        local html = read(SOURCE)
        T.truthy(html:find("p.face==='inset'?{y:2,h:10}", 1, true), "the source's inset face")
        T.truthy(html:find("{id:'D',name:'Recessed Current'", 1, true) and html:find("glow:.15,blur:3", 1, true),
            "the source's D glow")
        T.truthy(html:find("${p.glow&&id!=='E'?`<rect x=\"${fx}\" y=\"${face.y}\"", 1, true), "the glow is the face blurred")
        T.truthy(html:find("<path d=\"M${fx} 2H${fx+fill}\" stroke=\"${b}\" stroke-width=\"1\"/>", 1, true),
            "the lit edge: 1 px in the end color on the face's top")
    end

    local _, ns, f = load()
    local P, S, C = ns.Player, ns.Style, ns.Construct
    T.truthy(P.Set("power.look", "D"))
    local m, r, o = f.power.material, f.powerMat, f.powerInset
    local k, H = r.scale, r.h
    local mana = S.M028.resources.MANA
    T.truthy(o and o.face and o.glow and o.lit, "all three")

    -- The face: rows 2 to 12 of the 14, in the pair, the fill clear under it.

    T.near(rowArea(o.face.rows), 10 * k, 1e-9, "the face covers 10 px")
    T.eq(o.face.rows[1].y, math.floor(2 * k), "from 2 px down")
    local fill = f.power:GetStatusBarTexture()
    T.eq(fill.__vertex and fill.__vertex[4], 0, "the fill texture clear")
    local face = m.inset.face[1]
    local p, rel, rp, x, y = face:GetPoint(1)
    T.eq(p .. ":" .. rp, "TOPLEFT:TOPLEFT")
    T.eq(rel, fill, "the face follows the fill")
    T.near(-y, ns.Geometry.Px(f.power, o.face.rows[1].y), 1e-9, "at its row")
    local g = face.__gradient
    T.rgb({ g[2].r, g[2].g, g[2].b }, mana[1], "Mana's start")
    T.rgb({ g[3].r, g[3].g, g[3].b }, mana[2], "to its end")
    T.eq(face:GetMaskTexture(1), m.masks[1], "cut by the angle")

    -- The glow: the face blurred at softness 3 (the browser's spread), .15 in the end color,
    -- under the face and over the well.

    local sigma = C.BlurSigma(3) * k
    T.near(o.glow.reach, 3 * sigma, 1e-9, "reach 3 sigma")
    T.near(o.glow.alpha, 0.15, 1e-12, ".15")
    T.rgb(o.glow.color, mana[2], "the end color")
    local want, step = 0, 1e-3
    for i = 0, H / step - 1 do
        local yy = (i + 0.5) * step
        want = want + (C.Phi((yy - 2 * k) / sigma) - C.Phi((yy - 12 * k) / sigma)) * step
    end
    T.near(rowArea(o.glow.rows), want, 1e-4, "each row the blur's mean down the strip")
    local body, edge = m.inset.glow[1], m.inset.edge[1]
    T.eq(select(1, body:GetDrawLayer()), "BORDER", "under the face")
    T.eq(body:GetMaskTexture(1), m.masks[1], "the angle")
    T.eq(body:GetMaskTexture(2), m.inset.rise, "the rise from the strip's start")
    T.eq(body:GetMaskTexture(3), m.inset.box, "cut to the strip")
    local _, erel, erp, ex = edge:GetPoint(1)
    T.eq(erel, fill, "the fall follows the fill's edge")
    T.eq(erp, "TOPRIGHT")
    T.near(ex, -ns.Geometry.Px(f.power, o.glow.reach), 1e-9, "reach px before it")
    T.truthy(edge:IsShown() and body:IsShown(), "drawn")

    -- The lit edge: 1 px centered on the face's top, over the grain, under the rim.

    T.near(rowArea(o.lit.rows), 1 * k, 1e-9, "1 px")
    T.rgb(o.lit.color, mana[2], "the end color")
    T.eq(o.lit.alpha, 1)
    local lit = m.inset.lit[1]
    T.eq(lit:GetParent(), m.over, "on the overlay")
    local _, sub = lit:GetDrawLayer()
    local _, grainSub = m.grain:GetDrawLayer()
    T.truthy(sub > grainSub, "over the grain")
    T.eq(lit:GetMaskTexture(1), m.masks[3], "cut by the angle")
    local _, lrel = lit:GetPoint(1)
    T.eq(lrel, fill, "along the fill")
end)

T.test("power pieces: D's fill follows a secret power value through its anchors only", function()
    local _, ns, f = load()
    T.truthy(ns.Player.Set("power.look", "D"))
    stub.units.player.mana, stub.units.player.maxMana = stub.Secret(250), stub.Secret(500)
    T.noerror(function() stub.FireEvent("UNIT_POWER_FREQUENT", "player", "MANA") end, "a secret value")
    T.noerror(function() stub.FireEvent("UNIT_POWER_FREQUENT", "player", stub.Secret("MANA")) end, "a secret token")
    T.eq(stub.Plain(f.power:GetValue()), 250, "the strip holds it")
    local _, rel = f.power.material.inset.face[1]:GetPoint(1)
    T.eq(rel, f.power:GetStatusBarTexture(), "the face on the fill")
end)

T.test("power pieces: the power event tests its token for secrecy before comparing it", function()
    local s = read(stub.PLUGIN_DIR .. "UnitFrames/Player.lua")
    local at = s:find('if e == "UNIT_POWER_FREQUENT" then\n            I.Power(true)', 1, true)
    T.truthy(at, "the handler")
    local block = s:sub(at, s:find("I.Texts()", at, true))
    local test, compare = block:find("secret(a2)", 1, true), block:find('a2 == "MANA"', 1, true)
    T.truthy(test and compare and test < compare, "secret(a2) comes first")
    T.truthy(block:find('not hidden and a2 == "MANA"', 1, true), "and only a plain token is compared")
end)

T.test("power pieces: each zero and each switch draws nothing of its own piece alone, Porcelain and back", function()
    local _, ns, f = load()
    local P = ns.Player
    local function bridge() return #items(f, "player:bridge:"), #items(f, "player:bridgeLight:") end

    -- From Porcelain back to each look, then every zero on its own.

    T.truthy(P.Set("power.look", "porcelain"))
    local m = f.power.material
    T.eq(table.concat({ pieces(f) }, ","), "0,0,0", "Porcelain: no inset pieces")
    T.eq(select(1, bridge()) + select(2, bridge()), 0, "and no bridge")
    T.truthy(P.Set("power.look", "A"))
    local b, l = bridge()
    T.truthy(b > 0 and l > 0, "A from Porcelain: the bridge")
    T.truthy(P.Set("power.look", "porcelain"))
    T.truthy(P.Set("power.look", "D"))
    local face, glow, lit = pieces(f)
    T.truthy(face > 0 and glow > 0 and lit > 0, "D from Porcelain: all three")
    T.truthy(m.over:IsShown(), "on the material")

    local function zero(key, value, check)
        T.truthy(P.Set(key, value), key)
        check()
        T.truthy(P.Reset(key))
    end
    T.truthy(P.Set("power.look", "A"))
    zero("power.bridge.alpha", 0, function() local x, y = bridge(); T.eq(x .. "," .. (y > 0 and 1 or 0), "0,1", "band 0") end)
    zero("power.bridge.size", 0, function() local x, y = bridge(); T.eq(x .. "," .. (y > 0 and 1 or 0), "0,1", "band size 0") end)
    zero("power.bridge.lightAlpha", 0, function() local x, y = bridge(); T.eq((x > 0 and 1 or 0) .. "," .. y, "1,0", "line 0") end)
    zero("power.bridge.lightSize", 0, function() local x, y = bridge(); T.eq((x > 0 and 1 or 0) .. "," .. y, "1,0", "line size 0") end)
    zero("power.bridge.on", false, function() local x, y = bridge(); T.eq(x + y, 0, "bridge off") end)
    b, l = bridge()
    T.truthy(b > 0 and l > 0, "reset: back")

    T.truthy(P.Set("power.look", "D"))
    local fill = f.power:GetStatusBarTexture()
    local function want(text, wf, wg, wl)
        local a, g, c = pieces(f)
        T.eq(((a > 0) and 1 or 0) .. "," .. ((g > 0) and 1 or 0) .. "," .. ((c > 0) and 1 or 0), wf .. "," .. wg .. "," .. wl, text)
    end
    zero("power.innerGlow.alpha", 0, function() want("glow 0", 1, 0, 1) end)
    zero("power.innerGlow.softness", 0, function() want("softness 0", 1, 0, 1) end)
    zero("power.innerGlow.on", false, function() want("glow off", 1, 0, 1) end)
    zero("power.litEdge.alpha", 0, function() want("lit 0", 1, 1, 0) end)
    zero("power.litEdge.size", 0, function() want("lit size 0", 1, 1, 0) end)
    zero("power.litEdge.on", false, function() want("lit off", 1, 1, 0) end)
    zero("power.inset.h", 0, function()
        want("inset height 0", 0, 0, 1)
        T.eq(fill.__vertex and fill.__vertex[4], 0, "the face is empty and the fill stays clear")
    end)
    zero("power.alpha", 0, function() want("fill opacity 0", 0, 0, 0) end)
    zero("power.inset.on", false, function()
        want("inset off: the full fill with its glow and edge", 0, 1, 1)
        local g = fill.__gradient
        T.truthy(g and g[2].a == 1, "the fill painted again")
    end)
    want("reset: all three", 1, 1, 1)
    T.truthy(P.Set("showPower", false))
    want("a hidden strip: none", 0, 0, 0)
    T.truthy(P.Set("showPower", true))
    want("shown: all three", 1, 1, 1)
end)

T.test("power pieces: a sparse profile from before the strip keeps its raw overrides through looks, resets and a reload", function()
    local _, ns0 = load()
    local saved = snapshot(ns0.Layout.Peek("player"))
    for key in pairs(saved) do if key:find("^power%.") then saved[key] = nil end end
    saved["power.source"], saved["power.custom"] = "custom", { 0.2, 0.4, 0.6 }
    saved["power.alpha"], saved["powerBorder.alpha"] = 0.7, 0.5

    local _, ns, f = load({ saved = saved })
    local P = ns.Player
    local st = ns.Layout.Peek("player")
    T.eq(P.Settings()["power.look"], "C", "untouched: the comic look")
    T.isnil(rawget(st, "power.look"), "nothing written for it")
    T.eq(f.powerMat.alpha, 0.7, "the raw fill opacity draws")
    T.rgb(f.powerMat.from, { 0.2, 0.4, 0.6 }, "the raw custom color draws")
    T.truthy(P.Set("power.look", "A"))
    T.truthy(#items(f, "player:bridge:") > 0, "A: the bridge")
    T.truthy(P.Set("power.look", "D"))
    T.rgb(f.powerInset.face.from, { 0.2, 0.4, 0.6 }, "D: the face in the custom color")
    T.eq(f.powerInset.face.alpha, 0.7, "at the raw opacity")
    T.truthy(P.Set("power.innerGlow.alpha", 0.4))
    T.truthy(P.Reset("power.innerGlow.alpha"))
    T.eq(P.Settings()["power.innerGlow.alpha"], 0.15, "reset: D's .15")
    T.truthy(P.Set("power.bridge.on", true))
    for key, v in pairs({ ["power.alpha"] = 0.7, ["powerBorder.alpha"] = 0.5, ["power.source"] = "custom" }) do
        T.eq(rawget(st, key), v, key .. " kept raw")
    end

    local again = snapshot(st)
    local _, ns2, f2 = load({ saved = again })
    local st2 = ns2.Layout.Peek("player")
    T.eq(ns2.Player.Settings()["power.look"], "D", "the look through a reload")
    for key, v in pairs({ ["power.alpha"] = 0.7, ["powerBorder.alpha"] = 0.5, ["power.source"] = "custom",
        ["power.bridge.on"] = true }) do
        T.eq(rawget(st2, key), v, key .. " through a reload")
    end
    T.isnil(rawget(st2, "power.innerGlow.alpha"), "a reset stays reset")
    T.truthy(#items(f2, "player:bridge:") > 0, "D with the bridge set on")
    T.eq(table.concat({ pieces(f2) }, ","):gsub("%d+", function(n) return n ~= "0" and "1" or "0" end), "1,1,1",
        "and D's three pieces")
end)

T.test("power pieces: the nested druid mana keeps its opacity; the cues stay over the pieces in every look and form", function()
    local _, ns, f = load({ unit = { class = "DRUID" } })
    local P, UP = ns.Player, ns.Style.UNIT_POWER
    stub.spellCosts = stub.spellCosts or {}
    stub.spellCosts[133], stub.spellCosts[5221] = { { type = 0, cost = 40 } }, { { type = 3, cost = 40 } }
    T.truthy(P.Set("regenSweep", "on"))
    for _, look in ipairs({ "E", "A", "D", "porcelain" }) do
        T.truthy(P.Set("power.look", look))
        for _, form in ipairs({ { 3, "ENERGY" }, { 0, "MANA" } }) do
            resource(form[1], form[2])
            local where = look .. " " .. form[2]
            if form[2] == "ENERGY" then
                T.truthy(f.mana:IsShown(), where .. ": the nested mana")
                T.eq(f.manaColors.fillAlpha, UP.fillAlpha, where .. ": the nested mana at the stops' .90")
            end
            local spell = form[2] == "MANA" and 133 or 5221
            stub.FireEvent("UNIT_SPELLCAST_START", "player", "guid-1", spell)
            T.truthy(f.cost.bar:IsShown(), where .. ": the cost shows")
            local _, rel = f.cost.bar:GetPoint(1)
            T.eq(rel, f.power:GetStatusBarTexture(), where .. ": on the strip's fill")
            stub.FireEvent("UNIT_SPELLCAST_STOP", "player", "guid-1", spell)
            stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 133)
            if form[2] == "MANA" then T.truthy(f.regen.holder:IsShown(), where .. ": regeneration shows") end
            stub.RunTimers()
            if look ~= "porcelain" then
                local over = f.power.material.over:GetFrameLevel()
                T.truthy(f.cost.holder:GetFrameLevel() > over and f.regen.holder:GetFrameLevel() > over,
                    where .. ": the cues over the rim, the grain and the lit edge")
            end
        end
    end
    resource(3, "ENERGY")
    T.truthy(P.Set("power.alpha", 0.5))
    T.eq(f.manaColors.fillAlpha, 0.5, "a set opacity reaches the nested mana")
    T.truthy(P.Set("power.look", "E"))
    T.eq(f.manaColors.fillAlpha, 0.5, "through a look change")
    T.truthy(P.Reset("power.alpha"))
    T.eq(f.manaColors.fillAlpha, UP.fillAlpha, "reset: .90 again")
    T.eq(f.powerMat.alpha, 1, "while the strip's own fill is full")
end)

T.test("power pieces: the detached strip carries its bridge and pieces onto its own holder", function()
    local _, ns, f = load()
    local P = ns.Player
    T.truthy(P.Set("power.look", "A"))
    T.truthy(P.Set("powerAt", "free"))
    local band = items(f, "player:bridge:")
    T.truthy(#band > 0, "the bridge")
    T.eq(band[1].host, f.powerView.id, "on the holder's view")
    T.truthy(f.powerView.jk[band[1].key] and f.powerView.jk[band[1].key]:IsShown(), "drawn there")
    T.isnil(f.view.jk[band[1].key], "not on the frame")
    for _, it in ipairs(band) do T.truthy(it.y + it.h <= 0, "over the detached strip's top") end
    T.eq(f.power.material.under:GetParent(), f.powerHolder, "the soft outlines beside it")
    T.truthy(f.powerView.layer:GetFrameLevel() < f.power.material.over:GetFrameLevel(), "under the rim")
    T.truthy(P.Set("power.look", "D"))
    local face, glow, lit = pieces(f)
    T.truthy(face > 0 and glow > 0 and lit > 0, "D's pieces on the detached strip")
    T.truthy(f.cost.holder:GetFrameLevel() > f.power.material.over:GetFrameLevel(), "the cost over them")
end)
