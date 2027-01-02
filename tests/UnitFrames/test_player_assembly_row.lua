local stub = require("stub")
require("former_look").Use()

-- The Player's row under the health (docs/tasks/p1-player-assembly.yaml, corrections of review
-- round one) on the real pinned Daylight UI: the review's reference profile, a saved free swing
-- attached again, the cast and swing riding a power bar on its own, the aura rows following the
-- frame and what hangs below it, the geometry-conflict policy, interruption and instant
-- stability, a gap drag at a fractional scale, and the Ivory cast's pieces at the row's 14 px.
-- At 5120 x 1440 and UI scale 0.64 one unit is 1.2 px and one reference px is one px.

local function player()
    return { name = "Pinno", class = "MAGE", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, mana = 300,
        maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

-- PenUltimate UI after login, the player module on, V2 by default. o.saved is the player's store as a
-- reload finds it.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(o.w or 5120, o.h or 1440, o.scale or 0.64)
    end })
    if o.saved then
        ns.mod.db.instances = ns.mod.db.instances or {}
        ns.mod.db.instances.player = o.saved
    end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns, ns.Player.Frame()
end

-- The row on the default body in px: its width w and height h, the power strip's x, the cast's width cw and the row's foot.
local function row(ns)
    local C, R = ns.Style.COMIC, ns.Player.ROW
    return { w = C.width, h = C.height, x = C.width - R.power, cw = C.width - R.power - 8, foot = C.height + R.gap + R.castHeight }
end

local function snapshot(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = snapshot(x) end
    return t
end

-- A fresh V2 player's store as saved, with changes on top: an old sparse profile.
local function profile(changes)
    local _, ns0 = load()
    local saved = snapshot(ns0.Layout.Peek("player"))
    for k, v in pairs(changes or {}) do saved[k] = v end
    return saved
end

local function cast(ns) return ns.Player.Production.cast end
local function swing(ns) return ns.Player.Production.swing end

-- The swing holder's place on its host, in px from the host's top left, and its host.
local function swingAt(ns, host, og)
    local p, rel, rp, x, y = swing(ns).holder:GetPoint(1)
    T.eq(p .. " " .. rp, "TOPLEFT TOPLEFT")
    T.eq(rel, host, "the swing hangs from its host")
    local px = ns.Geometry.Px(host, 1)
    return x / px + og.x, -y / px + og.y
end

local function powerAt(ns, f)
    local _, _, _, x, y = f.power:GetPoint(1)
    local px = ns.Geometry.Px(f.frame, 1)
    return x / px + f.pg.og.x, -y / px + f.pg.og.y
end

local function settle(ns)
    local Ca = cast(ns)
    for _ = 1, 40 do
        local frames = { Ca.holder:GetChildren() }
        if Ca.revealer then frames[#frames + 1] = Ca.revealer end
        for _, child in ipairs(frames) do
            if child.__scripts and child.__scripts.OnUpdate and child:IsVisible() then stub.RunOnUpdate(child, 0.02) end
        end
        if Ca.revealer.__scripts and Ca.revealer.__scripts.OnUpdate then stub.RunOnUpdate(Ca.revealer, 0.02) end
    end
end

local function startCast(ns, o)
    o = o or {}
    stub.units.player.cast = { name = "Frostbolt", texture = 135846, notInterruptible = o.ni,
        duration = stub.Duration(1.5), spellID = 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 116)
    settle(ns)
end

local function near(a, b) return math.abs(a - b) < 1e-6 end
local function rect(r) return ("%d,%d %dx%d"):format(r.x, r.y, r.W, r.H) end
local function mat(ns) return cast(ns).bar.mat end
local function hex(ns, h) return ns.Style.Hex(h) end

local function rgbNear(actual, expected, msg)
    for i = 1, 3 do T.near(actual[i], expected[i], 1e-6, msg .. " " .. i) end
end

-- == The review's reference profile ==

T.test("row: a saved 290 x 33.33 V2 profile draws health 348x40, cast 178x14, power 162x14, swing at 186,61", function()
    local _, ns, f = load({ saved = profile({ architecture = "v2", w = 290, h = 33.33 }) })
    local g = f.px
    T.eq(g.W .. "x" .. g.H, "348x40", "the health")
    T.eq(rect(cast(ns).state.at.x and { x = cast(ns).state.at.x, y = cast(ns).state.at.top, W = cast(ns).state.at.W,
        H = cast(ns).state.at.H } or {}), "0,43 178x14", "the cast")
    T.eq(f.pg.x .. "," .. f.pg.y .. " " .. f.pg.W .. "x" .. f.pg.P, "186,43 162x14", "the power strip")
    local x, y = powerAt(ns, f)
    T.truthy(near(x, 186) and near(y, 43), "the strip's region at 186, 43")
    local sx, sy = swingAt(ns, f.frame, f.origin)
    T.truthy(near(sx, 186) and near(sy, 61), "the swing at 186, 61: " .. sx .. ", " .. sy)
    T.near(swing(ns).holder:GetWidth(), ns.Geometry.Px(f.frame, 162), 1e-6, "162 wide")
    T.eq(g.frameH, 57, "the frame reaches the row's foot")
    T.eq(#stub.errors, 0)
end)

-- == A saved free swing attached again ==

T.test("row: a profile that saved the swing on its own takes the row's place and width when attached again", function()
    local _, ns, f = load({ saved = profile({ ["swing.attach"] = false }) })
    T.falsy(f.px.swing and f.px.swing.W == 162, "on its own the row keeps no 162 px swing room")
    T.truthy(ns.Player.Set("swing.attach", true))
    T.eq(rect({ x = f.px.swing.x, y = f.px.swing.y, W = f.px.swing.W, H = 0 }), row(ns).x .. "," .. row(ns).foot .. " 162x0", "the row's swing room")
    local x, y = swingAt(ns, f.frame, f.origin)
    T.truthy(near(x, row(ns).x) and near(y, row(ns).foot + 4), "under the power strip: " .. x .. ", " .. y)
    T.near(swing(ns).holder:GetWidth(), ns.Geometry.Px(f.frame, 162), 1e-6, "162 wide, not 348")
end)

-- == The cast riding a power bar on its own ==

T.test("row: a cast and swing under a free power strip keep stored widths and add nothing to the frame", function()
    local saved = profile({ powerAt = "free", ["cast.from"] = "power", ["cast.width"] = 120 / 1.2,
        ["swing.width"] = 132 / 1.2, ["cast.height"] = 30 / 1.2 })
    local _, ns, f = load({ saved = saved })
    local Ca, S = cast(ns), swing(ns)
    local P = Ca.state.at
    T.truthy(P.onPower, "the cast hangs from the free strip")
    T.eq(P.W, 120, "the stored cast width")
    T.falsy(f.px.cast, "no cast room in the frame's row")
    T.eq(f.px.frameH, row(ns).foot, "the frame keeps the row without the cast")
    T.near(f.frame:GetHeight(), ns.Geometry.Px(f.frame, row(ns).foot), 1e-6)
    local host = f.powerHolder
    local x, y = swingAt(ns, host, P.og)
    T.near(S.holder:GetWidth(), ns.Geometry.Px(host, 132), 1e-6, "the stored swing width")
    T.truthy(near(x, f.pg.W - 132), "right-aligned under the strip: " .. x)
    T.truthy(near(y, P.top + P.H + P.band + 4), "under the cast's whole room: " .. y)
    startCast(ns)
    local x2, y2 = swingAt(ns, host, P.og)
    T.truthy(near(x, x2) and near(y, y2), "a cast moves nothing")
    stub.units.player.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_STOP", "player", "Cast-1", 116)
    settle(ns)
    local x3, y3 = swingAt(ns, host, P.og)
    T.truthy(near(x, x3) and near(y, y3), "the cast gone: the swing stays")
    T.eq(f.px.frameH, row(ns).foot)

    -- Untouched, both take the free strip's width.

    local _, ns2 = load({ saved = profile({ powerAt = "free", ["cast.from"] = "power" }) })
    local f2 = ns2.Player.Frame()
    T.eq(cast(ns2).state.at.W, f2.pg.W, "an untouched cast is the strip's width")
    T.near(swing(ns2).holder:GetWidth(), ns2.Geometry.Px(f2.powerHolder, f2.pg.W), 1e-6, "and so is the swing")
end)

-- == Aura rows follow the frame and what hangs below it ==

T.test("row: debuffs below move with the frame's height and clear the swing under the row", function()
    local _, ns, f = load()
    local P, PA = ns.Player, ns.PlayerAuras
    T.truthy(P.Set("auras.debuffSpot", "below"))
    local function check(what)
        local plan = PA.Set().plan
        local reach = 0
        for _, part in ipairs(P.Production.Parts() or {}) do
            local r = part.Reach and part.Reach()
            if r then reach = math.max(reach, r) end
        end
        local floor = math.max(f.frame:GetHeight(), ns.Geometry.Px(f.frame, reach))
        T.truthy(plan.debuff.top >= floor, what .. ": the row under the frame and the swing (" .. plan.debuff.top
            .. " >= " .. floor .. ")")
        local _, rel, _, _, y = PA.Set().debuff:GetPoint(1)
        T.eq(rel, f.frame)
        T.near(-stub.Plain(y), plan.debuff.top, 1e-6, what .. ": the container placed at the plan")
        return plan.debuff.top
    end
    local before = check("the defaults")
    T.truthy(P.Set("cast.height", 50 / 1.2))
    T.eq(f.px.frameH, row(ns).h + 3 + 50, "the health, the gap and the cast")
    local after = check("a taller cast")
    T.near(after - before, ns.Geometry.Px(f.frame, 36), 1e-6, "moved down with the frame's 36 px")
    T.truthy(P.Reset("cast.height"))
    T.near(check("reset"), before, 1e-6, "back where it was")
    T.truthy(P.Set("swing.attach", false))
    T.truthy(check("the swing on its own") < before, "no swing below: the row moves up")
end)

-- == Geometry conflicts ==

T.test("row: a narrow body keeps the row the player chose; the strips overlap", function()
    local _, ns, f = load()
    local P = ns.Player
    T.isnil(P.RowMins, "no row minimums remain")
    T.truthy(P.Set("w", 54 / 1.2))
    T.truthy(f.px.row, "54 px still draws the row")
    T.eq(f.pg.W, 162, "the power strip at its set width, past the body")
    T.eq(f.pg.x, 54 - 162, "right-aligned, so it runs past the left end")
    local C = cast(ns).state.at
    T.truthy(C.row)
    T.eq(C.W, 1, "the untouched cast's derived room floors at a px")
    T.eq(#stub.errors, 0)
end)

T.test("row: an oversized power width draws as set; the untouched cast keeps a px", function()
    local _, ns, f = load()
    local P = ns.Player
    T.truthy(P.Set("powerWidth", 340))
    T.eq(f.pg.W, 408, "340 units at 1.2 px")
    T.eq(f.pg.x, row(ns).w - 408, "past the body's left end")
    local C = cast(ns).state.at
    T.eq(C.x .. " " .. C.W, "0 1", "the untouched cast's derived room floors at a px")
    T.near(P.Settings().powerWidth, 340, 1e-9, "storage is never rewritten")
end)

T.test("row: an oversized cast or swing width draws as set, over the power strip and past the body", function()
    local _, ns, f = load()
    local P = ns.Player
    T.truthy(P.Set("cast.width", 300 / 1.2))
    local C = cast(ns).state.at
    T.eq(C.W, 300, "as set")
    T.eq(cast(ns).bar.W, 300, "drawn so")
    T.truthy(C.x + C.W > f.pg.x, "over the power strip")
    T.truthy(P.Set("swing.width", 500 / 1.2))
    local x = swingAt(ns, f.frame, f.origin)
    T.truthy(near(x, row(ns).w - 500), "right-aligned, past the body's left end: " .. x)
    T.near(swing(ns).holder:GetWidth(), ns.Geometry.Px(f.frame, 500), 1e-6, "its set width")
end)

T.test("row: the width controls carry no drawn-limit note; the row's controls say why while off", function()
    local _, ns = load()
    local P = ns.Player
    T.truthy(P.Set("powerWidth", 340))
    T.truthy(P.Set("cast.width", 300 / 1.2))
    T.truthy(P.Set("swing.width", 500 / 1.2))
    local found = {}
    ns.Workspace.Open("player")
    local strip = T.sections(ns.Workspace.Window())
    for tab = 1, #strip do
        strip[tab]:GetScript("OnClick")(strip[tab])
        for _, row in ipairs(ns.Workspace.Window().page.rows) do
            for _, c in ipairs(row.controls or {}) do
                local label = type(c) == "table" and c.label and T.label(c)
                if label then found[label] = found[label] or c end
            end
        end
    end
    for _, label in ipairs({ "Power bar width", "Cast bar width", "Swing timer width", "Arrangement" }) do
        local c = found[label]
        T.truthy(c, label)
        T.falsy(c.o.disabled and c.o.disabled(), label .. " live under the row")
        local desc = type(c.o.desc) == "function" and c.o.desc() or c.o.desc
        T.falsy(type(desc) == "string" and desc:find("Drawn"), label .. ": no drawn-limit note")
    end
    T.truthy(P.Set("arrangement", "stack"))
    local split = found["Gap between cast and power"]
    T.truthy(split.o.disabled(), "the split is off under the stack")
    T.truthy(split.o.reason():find("side%-by%-side row"), split.o.reason())
    ns.Workspace.Close()
end)

-- == Stability under the row ==

T.test("row: an interruption and an instant move neither the power strip nor the swing", function()
    local _, ns, f = load()
    local P = ns.Player
    P.Set("cast.instant", true)
    local px, py = powerAt(ns, f)
    local sx, sy = swingAt(ns, f.frame, f.origin)
    local H = f.frame:GetHeight()
    local function same(what)
        local px2, py2 = powerAt(ns, f)
        local sx2, sy2 = swingAt(ns, f.frame, f.origin)
        T.truthy(near(px, px2) and near(py, py2), what .. ": the power strip stays")
        T.truthy(near(sx, sx2) and near(sy, sy2), what .. ": the swing stays")
        T.eq(f.frame:GetHeight(), H, what .. ": the frame's height")
    end
    startCast(ns)
    same("a cast")
    stub.units.player.cast = nil
    stub.FireEvent("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 116)
    settle(ns)
    T.eq(cast(ns).state.outcome, "interrupted")
    same("interrupted")
    stub.RunTimers()
    settle(ns)
    same("the hold over")
    local saved = { C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration, C_Spell.IsAutoRepeatSpell }
    C_Spell.GetSpellCooldown = function() return { isActive = true, isEnabled = true } end
    C_Spell.GetSpellCooldownDuration = function() return stub.Duration(1.5) end
    C_Spell.IsAutoRepeatSpell = function() return false end
    stub.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 1953)
    settle(ns)
    T.truthy(cast(ns).state.instant, "the instant shows")
    same("an instant")
    stub.RunTimers()
    settle(ns)
    same("the instant over")
    C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration, C_Spell.IsAutoRepeatSpell = saved[1], saved[2], saved[3]
    T.eq(#stub.errors, 0)
end)

-- == A gap drag at a fractional scale ==

T.test("row: a held health-to-power gap at UI scale 0.71 moves the strips without resizing them", function()
    local _, ns, f = load({ w = 2560, h = 1440, scale = 0.71 })
    T.truthy(f.px.k % 1 ~= 0, "a fractional px per unit: " .. f.px.k)
    ns.Player.Reset("cast.gap")         -- untouched, though the former look stores one
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(1)
    local c
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, x in ipairs(row.controls or {}) do
            if type(x) == "table" and x.label and T.label(x) == "Health to power gap" then c = x end
        end
    end
    T.truthy(c and c.hit, "the gap slider")
    c.hit.GetLeft = function() return 100 end
    c.hit.GetWidth = function() return 200 end
    local was = rawget(_G, "IsMouseButtonDown")
    _G.IsMouseButtonDown = function() return true end
    local function at(frac) stub.cursorPos = { (100 + frac * 200) * c.hit:GetEffectiveScale(), 500 } end
    at(0.05)
    c.hit:GetScript("OnMouseDown")(c.hit, "LeftButton")
    local heights, tops = {}, {}
    for i = 1, 40 do
        at(0.05 + 0.6 * i / 40)
        local fn = c.hit:GetScript("OnUpdate")
        if fn then fn(c.hit, 1 / 60) end
        local g = f.px
        heights[#heights + 1] = g.cast.H .. "/" .. g.P .. "/" .. cast(ns).bar.H
        tops[g.cast.y] = true
    end
    _G.IsMouseButtonDown = function() return false end
    c.hit:GetScript("OnMouseUp")(c.hit, "LeftButton")
    _G.IsMouseButtonDown = was
    local n = 0
    for _ in pairs(tops) do n = n + 1 end
    T.truthy(n > 3, "the drag moved the row: " .. n .. " places")
    for i = 2, #heights do T.eq(heights[i], heights[1], "frame " .. i .. ": cast, power and drawn heights") end
    ns.Workspace.Close()
end)

-- == The Ivory cast at the row's 14 px ==

T.test("row: the cast's angles, tail masks and accents at the row's size", function()
    local _, ns = load()
    startCast(ns)
    local m = mat(ns)
    T.eq(m.last.cut, 5)
    T.eq(m.last.tail.cut, 4)
    T.near(m.shape.tail.cut, 4, 1e-6)
    T.eq(m.shape.tail.lean, "bottom")
    T.falsy(m.mirror, "the angle on the left")
    T.truthy(m.tails, "the tail masks made")
    T.truthy(m.accents.tail, "the accents wear the tail")
    T.eq(cast(ns).bar.W .. "x" .. cast(ns).bar.H, row(ns).cw .. "x14")
end)

T.test("row: the glow's two caps and the 1.5 px edge on the fill's free end; the middle quad collapses at 14 px", function()
    local _, ns = load()
    startCast(ns)
    local m = mat(ns)
    local a = m.accents
    local q = ns.Construct.LeadGlow(10, 14, 1)
    T.eq(q.quads[2].h, 0, "14 px: the caps meet at the middle")
    for _, i in ipairs({ 1, 3 }) do
        local t = a.lead[i]
        T.truthy(t:IsShown(), "glow cap " .. i)
        local p, rel, rp = t:GetPoint(1)
        T.eq(p, "TOP")
        T.truthy(rel == m.fill and rp == "TOPRIGHT", "on the fill's free end")
        rgbNear(t.__vertex, hex(ns, "f8e3ab"), "glow color")
        T.near(t.__vertex[4], 0.65, 1e-9)
        T.near(t:GetWidth(), ns.Geometry.Px(m.bar, q.w), 1e-6, "glow width")
    end
    local mid = a.lead[2]
    T.truthy(not mid:IsShown() or near(mid:GetHeight(), 0), "the middle quad draws nothing")
    T.eq(m.print.line.__vertex[4], 0.95)
    T.eq(m.last.comic.slant.size, 1.5, "edge 1.5 px")
    T.truthy(m.print.line:IsShown())
end)

T.test("row: a protected cast's hatch tiles from the strip's left over the whole strip", function()
    local _, ns = load()
    startCast(ns, { ni = true })
    local m = mat(ns)
    rgbNear(m.last.border.color, hex(ns, "a9b4bd"), "rim")
    local h = m.accents.hatch
    T.truthy(h and h:IsShown(), "the hatch")
    local pw, ph = ns.Construct.HatchPeriod(6)
    local tc = h.__texCoord
    T.near(tc[2], row(ns).cw / pw, 1e-9, "tiled from the strip's left")
    T.near(tc[4], 14 / ph, 1e-9)
    ns.Player.Set("castHatch.on", false)
    T.falsy(m.accents.hatch:IsShown(), "hatch off draws nothing")
end)

T.test("row: the reveal clips the strip and its texts and moves neither neighbour", function()
    local _, ns, f = load()
    local Ca = cast(ns)
    local P = Ca.state.at
    T.truthy(P.row)
    stub.units.player.cast = { name = "Frostbolt", texture = 135846, duration = stub.Duration(1.5), spellID = 116 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 116)
    local sx, sy = swingAt(ns, f.frame, f.origin)
    local px = powerAt(ns, f)
    stub.RunOnUpdate(Ca.revealer, 0.02)
    local mid = Ca.holder:GetHeight()
    local full = ns.Geometry.Px(Ca.holder, P.H + P.band + 2 * P.pad)
    T.truthy(mid > 0 and mid < full, "part way: the clip opens (" .. mid .. " of " .. full .. ")")
    local sx2, sy2 = swingAt(ns, f.frame, f.origin)
    T.truthy(near(sx, sx2) and near(sy, sy2), "the swing holds still while the cast reveals")
    settle(ns)
    T.near(Ca.holder:GetHeight(), full, 1e-6, "open: the strip, its texts and the bloom's pad")
    T.eq(Ca.Foot(), P.top + 14 + P.band, "the foot under the texts")
    T.truthy(P.pad > 0, "the clip reaches the bloom")
    T.truthy(near(px, (powerAt(ns, f))), "the power strip stays")
end)

T.test("row: glow off first, then on, gives the caps and the edge their own textures", function()
    local _, ns = load()
    ns.Player.Set("castGlow.on", false)
    startCast(ns)
    local a, edge = mat(ns).accents, mat(ns).print.line
    T.truthy(edge:IsShown(), "the edge alone")
    ns.Player.Set("castGlow.on", true)
    local seen = {}
    for i = 1, 3 do
        local t = a.lead[i]
        T.truthy(t and t ~= edge, "glow quad " .. i .. " is its own")
        seen[t] = true
    end
    for _, i in ipairs({ 1, 3 }) do
        T.truthy(a.lead[i]:IsShown(), "glow cap " .. i .. " shown")
        T.near(a.lead[i].__vertex[4], 0.65, 1e-9, "glow cap " .. i .. " alpha")
    end
    T.truthy(edge:IsShown(), "the edge stays")
    T.near(edge.__vertex[4], 0.95, 1e-9, "the edge's alpha")
    seen[edge] = true
    local n = 0
    for _ in pairs(seen) do n = n + 1 end
    T.eq(n, 4, "four textures")
    ns.Player.Set("castGlow.on", false)
    for i = 1, 3 do T.falsy(a.lead[i]:IsShown(), "glow off again " .. i) end
    T.truthy(edge:IsShown(), "the edge stays on")
end)

-- == The level under the row ==

T.test("row: the level's baseline sits on the row's foot, left of the frame, clear of the strips", function()
    local _, ns, f = load()
    local fs = f.level
    local p, rel, rp, x, y = fs:GetPoint(1)
    T.eq(p .. " " .. rp, "TOPRIGHT TOPLEFT")
    T.eq(rel, f.text.layer)
    local px = ns.Geometry.Px(f.frame, 1)
    T.truthy(x / px + f.origin.x < 0, "it ends left of the frame, so it never meets the cast or power strip")
    local s = ns.Player.Settings()
    local size = (s["level.size"] > 0 and s["level.size"] or s["amount.size"]) * f.px.k
    local base = -y / px + f.origin.y + ns.Style.UNIT.ascent * size
    T.near(base, row(ns).foot, 1e-6, "the baseline on the row's foot")
end)
