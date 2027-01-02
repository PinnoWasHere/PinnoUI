local stub = require("stub")

-- The Player's assembly under the health (docs/tasks/p1-player-assembly.yaml; Study 030) on the
-- real pinned Daylight UI: V2's own arrangement, the power strip and the swing timer under the
-- percent's end with the cast bar below them; the row as an option, the cast bar and the power
-- strip side by side and the swing timer right-aligned under them; the stack kept selectable
-- and Porcelain's default; stored sizes, gaps and free placements kept; nothing moving when a
-- cast starts or ends; the frame, its click area and the grip's room following the row; combat
-- deferring the protected layout. At 5120 x 1440 and UI scale 0.64 one reference px is one px.

local function player()
    return { name = "Pinno", class = "WARRIOR", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, power = 50,
        maxPower = 100, powerType = 1, powerToken = "RAGE", guid = "Player-1-0000TEST", level = 60 }
end

-- PenUltimate UI after login, the player module on, V2 by default, the row picked. o.saved is the player's store as a
-- reload finds it; o.body picks a body first; o.shipped leaves the arrangement alone.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    if o.saved then
        ns.mod.db.instances = ns.mod.db.instances or {}
        ns.mod.db.instances.player = o.saved
    end
    if o.body then ns.Player.Set("architecture", o.body)
    elseif not o.saved and not o.shipped then ns.Player.Set("arrangement", "row") end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns, ns.Player.Frame()
end

-- The row's numbers in px: the body w by h, the strips' top y, the power strip's x, the cast's width cw, the row's
-- foot, and the swing's top.
local function row(ns)
    local C, R = ns.Style.COMIC, ns.Player.ROW
    local x = C.width - R.power
    local y = C.height + R.gap
    return { w = C.width, h = C.height, x = x, y = y, cw = x - 8, foot = y + R.castHeight, swing = y + R.castHeight + R.swingGap,
        pw = R.power }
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

-- The swing holder's place on the frame, in px from the frame's top left.
local function swingAt(ns, f)
    local p, rel, rp, x, y = swing(ns).holder:GetPoint(1)
    T.eq(p .. " " .. rp, "TOPLEFT TOPLEFT")
    T.eq(rel, f.frame, "the swing hangs from the frame")
    local px = ns.Geometry.Px(f.frame, 1)
    return x / px + f.origin.x, -y / px + f.origin.y
end

-- The power strip's region place on its host, in px.
local function powerAt(ns, f)
    local _, _, _, x, y = f.power:GetPoint(1)
    local px = ns.Geometry.Px(f.frame, 1)
    return x / px + f.pg.og.x, -y / px + f.pg.og.y
end

local function startCast(ns)
    stub.units.player.cast = { name = "Slam", texture = 132340, duration = stub.Duration(1.5), spellID = 1464 }
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 1464)
    local Ca = cast(ns)
    for _ = 1, 30 do
        if Ca.revealer.__scripts and Ca.revealer.__scripts.OnUpdate then stub.RunOnUpdate(Ca.revealer, 0.02) end
    end
end

local function near(a, b) return math.abs(a - b) < 1e-6 end

-- == V2's own arrangement ==

T.test("assembly: V2 stands the power strip and the swing timer under the percent's end, the cast bar below them", function()
    local _, ns, f = load({ shipped = true })
    local s, UN, C = ns.Player.Settings(), ns.Player.UNDER, ns.Style.COMIC
    T.eq(s.arrangement, "under", "V2's curated arrangement")
    T.eq(f.px.W .. "x" .. f.px.H, C.width .. "x" .. C.height)
    local x, y = powerAt(ns, f)
    T.truthy(near(x, C.width - UN.inset - UN.power) and near(y, C.height + UN.gap), "the power strip under the percent's end")
    T.eq(f.pg.W, UN.power)
    local sx, sy = swingAt(ns, f)
    T.truthy(near(sx, C.width - UN.inset - UN.swing) and near(sy, y + f.pg.P + UN.swingGap), "the swing under the strip")
    local P = cast(ns).state.at
    T.eq(P.x .. "," .. P.top .. " " .. P.W .. "x" .. P.H,
        UN.castIn .. "," .. C.height + UN.castGap .. " " .. C.width - UN.castLess .. "x" .. UN.castHeight, "the cast strip")
    stub.swing.speeds = { 2.6, 1.8, 0 }
    stub.FireEvent("PLAYER_SWING", 2.6, Enum.PlayerSwingType.MainHand)
    stub.FireEvent("PLAYER_SWING", 1.8, Enum.PlayerSwingType.OffHand)
    local o = swing(ns).houses.melee
    T.truthy(o and o.on and sy + o.H <= P.top, "both hands clear of the cast bar")
    T.eq(f.px.frameH, P.top + P.H, "the frame reaches the cast bar's foot")
    T.eq(f.px.total, C.height, "clicks stay on the housing")
    T.eq(#stub.errors, 0)
end)

-- == The row ==

T.test("assembly: the row puts the cast bar at the left and the power strip at the right, side by side", function()
    local _, ns, f = load()
    local s, r = ns.Player.Settings(), row(ns)
    T.eq(f.px.W .. "x" .. f.px.H, r.w .. "x" .. r.h)
    T.eq(f.pg.x .. "," .. f.pg.y .. " " .. f.pg.W .. "x" .. f.pg.P, r.x .. "," .. r.y .. " 162x14", "the power strip")
    local x, y = powerAt(ns, f)
    T.truthy(near(x, r.x) and near(y, r.y), "the strip's region there")
    local P = cast(ns).state.at
    T.truthy(P.row, "the cast in the row")
    T.eq(P.x .. "," .. P.top .. " " .. P.W .. "x" .. P.H, "0," .. r.y .. " " .. r.cw .. "x14", "the cast strip")
    T.eq(cast(ns).bar.W .. "x" .. cast(ns).bar.H, r.cw .. "x14", "the bar drawn at that size")
    T.eq(P.W + 8 + 162, f.px.W, "the 8 px split fills the body")
    for _, key in ipairs({ "rowSplit", "gap", "powerWidth", "cast.gap", "cast.height", "cast.width",
        "swing.width", "swing.gap" }) do
        T.truthy(ns.Layout.IsDefault(s, ns.Player.DEFAULTS, key), key .. " at its curated default")
    end
    T.near(s.rowSplit * 1.2, 8, 1e-9)
    T.near(s["cast.width"] * 1.2, r.cw, 1e-9)
    T.near(s.powerWidth * 1.2, 162, 1e-9)
    T.eq(#stub.errors, 0)
end)

T.test("assembly: both strips slant on both ends", function()
    local _, ns, f = load()
    startCast(ns)
    local m, CA = cast(ns).bar.mat, ns.Style.CAST
    T.eq(m.last.cut, CA.cut, "the cast's top left")
    T.eq(m.last.tail.cut, CA.tail, "and its bottom right")
    T.eq(m.shape.tail.lean, "bottom")
    T.truthy(f.powerMat.cut > 0, "the power's angle on its left")
    T.eq(f.powerMat.tail.cut, f.powerMat.cut, "and on its right")
    T.eq(f.powerMat.w or f.pg.W, 162)
end)

T.test("assembly: the spell and the time below the strip stand clear of its slants, baselines 28 under its top", function()
    local _, ns = load()
    T.truthy(ns.Player.Set("castText.place", "below"))
    startCast(ns)
    local b, TX = cast(ns).bar, ns.Style.CAST.text
    local A = ns.Style.UNIT.ascent
    local p, _, _, x, y = b.label:GetPoint(1)
    T.eq(p, "TOPLEFT")
    T.near(x, ns.Geometry.Px(b.frame, TX.inset), 1e-6)
    T.near(-y, ns.Geometry.Px(b.frame, 28 - A * TX.label), 1e-6, "baseline y 28")
    local tp, _, _, tx, ty = b.time:GetPoint(1)
    T.eq(tp, "TOPRIGHT")
    T.near(tx, ns.Geometry.Px(b.frame, b.W - TX.inset), 1e-6)
    T.near(-ty, ns.Geometry.Px(b.frame, 28 - A * TX.time), 1e-6, "baseline y 28")
end)

T.test("assembly: the swing timer 162 wide under the power strip, its top at the row's foot plus the 4 px attachment gap", function()
    local _, ns, f = load()
    T.truthy(ns.Player.Set("castText.place", "below"))
    local S, r = swing(ns), row(ns)
    local x, y = swingAt(ns, f)
    T.truthy(near(x, r.x), "right-aligned: " .. x)
    T.truthy(near(y, r.foot + 4), "4 under the foot: " .. y)
    T.near(S.holder:GetWidth(), ns.Geometry.Px(S.holder, 162), 1e-6, "162 wide")
    T.near(ns.Player.Settings()["swing.gap"] * 1.2, 4, 1e-9)

    -- The band under the cast holds its texts: at the default places the swing stands right of
    -- them, so the band does not push it down.

    local P = cast(ns).state.at
    T.truthy(P.band > 0, "the cast's texts take a band")
    T.truthy(x >= P.x + P.W, "the swing starts right of the cast's column")
end)

T.test("assembly: a swing reaching under the cast drops below the cast's texts", function()
    local _, ns, f = load()
    local r = row(ns)
    T.truthy(ns.Player.Set("castText.place", "below"))
    T.truthy(ns.Player.Set("swing.width", 300 / 1.2))
    local x, y = swingAt(ns, f)
    T.truthy(near(x, r.w - 300), "right-aligned")
    local P = cast(ns).state.at
    T.truthy(near(y, P.top + P.H + P.band + 4), "under the band plus the gap: " .. y)
    T.truthy(y > r.swing)
    T.truthy(ns.Player.Reset("swing.width"))
    x, y = swingAt(ns, f)
    T.truthy(near(x, r.x) and near(y, r.swing), "reset: back under the power")
end)

T.test("assembly: the frame reaches the row's foot, clicks stay on the housing, the grip counts the row", function()
    local _, ns, f = load()
    T.truthy(ns.Player.Set("auras.debuffSpot", "below"), "the rows below placed before the frame changes")
    T.truthy(ns.Player.Set("cast.height", 50 / 1.2))
    T.truthy(ns.PlayerAuras.Set().plan.debuff.top >= f.frame:GetHeight(), "a taller row moves the rows below it")
    T.truthy(ns.Player.Reset("cast.height"))
    local frame, g, r = f.frame, f.px, row(ns)
    T.eq(g.frameH, r.foot, "the row's foot")
    T.near(frame:GetHeight(), ns.Geometry.Px(frame, r.foot), 1e-6, "the button and the mover's box")
    T.eq(g.total, r.h, "the click area is the health housing")
    T.near(frame.__hitRect[4], ns.Geometry.Px(frame, 17), 1e-6, "no clicks below the housing")
    local s = ns.Player.Settings()
    T.near(ns.Player.Rest(s) * 1.2, 17, 1e-9, "the grip's room under the health")
    T.truthy(ns.Player.Set("auras.debuffSpot", "below"))
    local plan = ns.PlayerAuras.Set().plan
    T.truthy(plan and plan.debuff.top >= frame:GetHeight(), "rows below hang under the row")
end)

-- == Nothing jumps ==

T.test("assembly: with no cast the power strip and the swing keep their places; a cast moves nothing", function()
    local _, ns, f = load()
    local Ca = cast(ns)
    T.falsy(Ca.holder:IsShown(), "no cast: the cast's room is empty")
    local px, py = powerAt(ns, f)
    local sx, sy = swingAt(ns, f)
    local frameH = f.frame:GetHeight()
    startCast(ns)
    T.truthy(Ca.holder:IsShown(), "a cast shows")
    local px2, py2 = powerAt(ns, f)
    local sx2, sy2 = swingAt(ns, f)
    T.truthy(near(px, px2) and near(py, py2), "the power strip stays")
    T.truthy(near(sx, sx2) and near(sy, sy2), "the swing stays")
    T.eq(f.frame:GetHeight(), frameH)
    stub.FireEvent("UNIT_SPELLCAST_STOP", "player", "Cast-1", 1464)
    for _ = 1, 60 do
        if Ca.revealer.__scripts and Ca.revealer.__scripts.OnUpdate then stub.RunOnUpdate(Ca.revealer, 0.02) end
    end
    local sx3, sy3 = swingAt(ns, f)
    T.truthy(near(sx, sx3) and near(sy, sy3), "the cast gone: the swing stays")
    local px3 = powerAt(ns, f)
    T.truthy(near(px, px3), "and so does the strip")
end)

-- == The stack and Porcelain ==

T.test("assembly: the stack stays selectable on V2 and gives today's places; resetting brings V2's own back", function()
    local _, ns, f = load({ shipped = true })
    local C, UN = ns.Style.COMIC, ns.Player.UNDER
    T.truthy(ns.Player.Set("arrangement", "stack"))
    T.eq(f.pg.x .. "," .. f.pg.y .. " " .. f.pg.W .. "x" .. f.pg.P, "0," .. C.height + 2 .. " " .. C.width .. "x14",
        "full width, 2 under the health")
    local P = cast(ns).state.at
    T.falsy(P.row)
    T.eq(P.top .. " " .. P.W .. "x" .. P.H, C.height + 18 .. " " .. C.width .. "x24", "the cast full width under the power")
    T.eq(f.px.total, C.height + 16, "clicks on the power strip as before")
    T.truthy(ns.Player.Reset("arrangement"))
    T.eq(f.pg.x .. " " .. f.pg.W, C.width - UN.inset - UN.power .. " " .. UN.power, "under the percent's end again")
end)

T.test("assembly: Porcelain keeps the stack by default", function()
    local _, ns, f = load({ body = "porcelain" })
    T.eq(ns.Player.Settings().arrangement, "stack")
    T.eq(f.pg.x .. "," .. f.pg.y .. " " .. f.pg.W .. "x" .. f.pg.P, "0,42 348x14")
    T.falsy(f.px.row)
    T.eq(cast(ns).state.at.W, 348)
    T.truthy(ns.Player.Set("arrangement", "row"), "and can take the row")
    T.eq(f.pg.x + f.pg.W, 348, "right-aligned to its own body")
end)

-- == Old sparse profiles ==

T.test("assembly: an untouched profile takes V2's own arrangement; one that set the row keeps it", function()
    local saved = profile()
    saved.arrangement = nil
    local _, ns, f = load({ saved = saved })
    local C, UN = ns.Style.COMIC, ns.Player.UNDER
    T.eq(f.pg.x .. " " .. f.pg.W, C.width - UN.inset - UN.power .. " " .. UN.power)
    T.eq(cast(ns).state.at.W, C.width - UN.castLess)
    local _, ns2, f2 = load({ saved = profile() })
    local r = row(ns2)
    T.eq(f2.pg.x .. " " .. f2.pg.W, r.x .. " 162", "the row")
    T.eq(cast(ns2).state.at.W, r.cw)
end)

T.test("assembly: a profile that set the power's width keeps it; the cast fills the rest, the swing follows", function()
    local _, ns, f = load({ saved = profile({ powerWidth = 120 }) })
    local r = row(ns)
    T.eq(f.pg.x .. " " .. f.pg.W, r.w - 144 .. " 144", "144 px, right-aligned")
    T.eq(cast(ns).state.at.W, r.w - 144 - 8, "the room left")
    local x = swingAt(ns, f)
    T.truthy(near(x, r.w - 144), "the swing under the strip")
    T.near(swing(ns).holder:GetWidth(), ns.Geometry.Px(f.frame, 144), 1e-6)
end)

T.test("assembly: a profile that detached the cast bar keeps it where it was; the power stays in the row", function()
    local saved = profile({ ["cast.at"] = "free" })
    local _, ns, f = load({ saved = saved })
    local Ca = cast(ns)
    T.truthy(Ca.state.at.free, "still on its own")
    local p, rel = Ca.holder:GetPoint(1)
    T.eq(p, "CENTER")
    T.eq(rel, UIParent, "on its own mover's spot")
    T.eq(Ca.bar.W .. "x" .. Ca.bar.H, "348x24", "its own size, as before the row")
    local r = row(ns)
    T.eq(f.pg.x .. " " .. f.pg.W, r.x .. " 162", "the power strip in the row")
    T.falsy(f.px.cast, "no cast room in the row")
    T.eq(f.px.frameH, r.foot, "the row's foot is the power's")

    -- The same profile with the stack draws the free cast the same.

    local stacked = snapshot(saved)
    stacked.arrangement = "stack"
    local _, ns2 = load({ saved = stacked })
    local C2 = cast(ns2)
    local _, _, _, x1, y1 = Ca.holder:GetPoint(1)
    local _, _, _, x2, y2 = C2.holder:GetPoint(1)
    T.truthy(x1 == x2 and y1 == y2, "the same spot under either arrangement")
    T.eq(C2.bar.W .. "x" .. C2.bar.H, "348x24")
end)

T.test("assembly: a profile that set the swing's gap keeps it", function()
    local _, ns, f = load({ saved = profile({ ["swing.gap"] = 5 / 1.2 }) })
    local _, y = swingAt(ns, f)
    T.truthy(near(y, row(ns).foot + 5), "5 under the foot: " .. y)
end)

T.test("assembly: a stored cast height or gap keeps winning under the row", function()
    local _, ns, f = load({ saved = profile({ ["cast.height"] = 20, ["cast.gap"] = 5 / 1.2 }) })
    local P = cast(ns).state.at
    local r = row(ns)
    T.eq(P.top .. " " .. P.H, r.h + 5 .. " 24", "5 under the health, 24 tall")
    T.eq(f.pg.y, r.y, "the power keeps the row's gap")
    T.eq(f.px.frameH, r.h + 29, "the frame reaches the taller cast")
    local _, y = swingAt(ns, f)
    T.truthy(near(y, r.h + 33), "the swing under the row's foot: " .. y)
end)

-- == Settings ==

T.test("assembly: the split is a setting with a curated reset; a stored false-y zero is kept", function()
    local _, ns = load()
    local P, r = ns.Player, row(ns)
    T.truthy(P.Set("rowSplit", 20 / 1.2))
    T.eq(cast(ns).state.at.W, r.x - 20, "the wider split")
    T.truthy(P.Set("rowSplit", 0))
    T.eq(cast(ns).state.at.W, r.x, "a zero split is kept")
    T.eq(rawget(ns.Layout.Peek("player"), "rowSplit"), 0)
    T.truthy(P.Reset("rowSplit"))
    T.eq(cast(ns).state.at.W, r.cw)
    T.truthy(P.Set("cast.width", 150 / 1.2))
    T.eq(cast(ns).state.at.W, 150, "a stored width wins")
    T.truthy(P.Reset("cast.width"))
    T.eq(cast(ns).state.at.W, r.cw)
end)

T.test("assembly: in a fight a row change waits for its end", function()
    local _, ns, f = load()
    stub.secure = true
    stub.EnterCombat()
    T.truthy(ns.Player.Set("rowSplit", 20 / 1.2))
    local r = row(ns)
    T.eq(cast(ns).state.at.W, r.cw, "the protected layout waits")
    T.eq(f.pg.x, r.x)
    T.truthy(select(2, ns.Player.Pending()), "pending")
    stub.LeaveCombat()
    T.eq(cast(ns).state.at.W, r.x - 20, "laid out when the fight ends")
    stub.secure = false
end)
