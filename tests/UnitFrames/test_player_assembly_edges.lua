local stub = require("stub")
require("former_look").Use()

-- The Player's row outside its default (docs/tasks/p1-player-assembly-edges.yaml): aura rows
-- after hands are re-attached and the swing's text resized, a swing wider than the free power
-- strip, a power width under the row, a narrow body's row, the level offset, the two-lane look's
-- lane gap, and the joined housing at the row's 162 px. Every size and offset draws as set (D14). Each case
-- takes the product's path, a setting stored through Player.Set, then the frames as laid out.
-- At 5120 x 1440 and UI scale 0.64 one unit is 1.2 px and one reference px is one px.

local DUAL = { 2.6, 1.8, 0 }

local function player()
    return { name = "Pinno", class = "WARRIOR", isPlayer = true, health = 620, maxHealth = 1000, pct = 62, power = 50,
        maxPower = 100, powerType = 1, powerToken = "RAGE", guid = "Player-1-0000TEST", level = 60 }
end

-- PenUltimate UI after login, the player module on, V2 and its row by default. o.saved is the
-- player's store as a reload finds it.
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player() })
        stub.SetScreen(o.w or 5120, o.h or 1440, o.scale or 0.64)
        if o.speeds then stub.swing.speeds = o.speeds end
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

local function profile(changes)
    local _, ns0 = load()
    local saved = snapshot(ns0.Layout.Peek("player"))
    for k, v in pairs(changes or {}) do saved[k] = v end
    return saved
end

local function cast(ns) return ns.Player.Production.cast end
local function swing(ns) return ns.Player.Production.swing end
local function lane(ns, key) return swing(ns).lanes[key] end
local function house(ns, key) return swing(ns).houses[key] end
local function swing_(t, dur) stub.FireEvent("PLAYER_SWING", dur, Enum.PlayerSwingType[t]) end
local function near(a, b) return math.abs(a - b) < 1e-6 end

-- The swing holder's place on its host, in px from the host's top left.
local function swingAt(ns, host, og)
    local _, rel, _, x, y = swing(ns).holder:GetPoint(1)
    T.eq(rel, host, "the swing hangs from its host")
    local px = ns.Geometry.Px(host, 1)
    return x / px + og.x, -y / px + og.y
end

-- A frame's first point in px of its parent's box: x right, y down.
local function at(ns, fr)
    local _, _, _, x, y = fr:GetPoint(1)
    local px = ns.Geometry.Px(fr, 1)
    return math.floor(x / px + 0.5), math.floor(-y / px + 0.5)
end

-- == The default row and the owner's saved profile ==

T.test("edges: the owner's saved 290 x 33.33 profile and the default row draw as verified", function()
    local function rows(ns, f)
        local C = cast(ns).state.at
        local sx, sy = swingAt(ns, f.frame, f.origin)
        return ("health %dx%d cast %dx%d at %d,%d power %dx%d at %d,%d swing %g at %g,%g"):format(f.px.W, f.px.H, C.W, C.H,
            C.x, C.top, f.pg.W, f.pg.P, f.pg.x, f.pg.y, swing(ns).holder:GetWidth() / ns.Geometry.Px(f.frame, 1), sx, sy)
    end
    local _, ns, f = load({ saved = profile({ architecture = "v2", w = 290, h = 33.33 }) })
    T.eq(rows(ns, f), "health 348x40 cast 178x14 at 0,43 power 162x14 at 186,43 swing 162 at 186,61")
    local _, ns2, f2 = load()
    local C = ns2.Style.COMIC
    local x, y = C.width - 162, C.height + 3
    T.eq(rows(ns2, f2), ("health %dx%d cast %dx14 at 0,%d power 162x14 at %d,%d swing 162 at %d,%d"):format(C.width, C.height,
        x - 8, y, x, y, x, y + 18))
    T.eq(#stub.errors, 0)
end)

-- == Aura rows follow the swing's reach ==

-- The debuff row below sits under the frame and under the swing as drawn: the holder's top plus
-- the rows it holds.
local function clearsSwing(ns, f, what)
    local plan = ns.PlayerAuras.Set().plan
    local S = swing(ns)
    local _, sy = swingAt(ns, f.frame, f.origin)
    local floor = math.max(f.frame:GetHeight(), ns.Geometry.Px(f.frame, sy + S.state.tall))
    T.truthy(S.state.rows > 0, what .. ": the swing draws its rows")
    T.truthy(plan.debuff.top >= floor - 1e-6, ("%s: debuffs at %s under the swing's %s"):format(what, plan.debuff.top, floor))
    return plan.debuff.top
end

T.test("edges: debuffs clear the swing after detached hands are attached again with a 35 px main hand", function()
    local _, ns, f = load({ speeds = DUAL })
    local P = ns.Player
    T.truthy(P.Set("auras.debuffSpot", "below"))
    T.truthy(P.Set("swing.visibility", "always"))
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    clearsSwing(ns, f, "the defaults")
    T.truthy(P.Set("swingMain.detach", true))
    T.truthy(P.Set("swingOff.detach", true))
    T.truthy(P.Set("swingMain.thickness", 35 / 1.2))
    T.truthy(P.Set("swingMain.detach", false))
    T.truthy(P.Set("swingOff.detach", false))
    local before = clearsSwing(ns, f, "attached again")
    T.truthy(P.Set("swingLabel.size", 30))
    T.truthy(P.Set("swingTime.size", 30))
    local after = clearsSwing(ns, f, "larger swing texts")
    T.truthy(after > before, "the row moved down with the taller texts")
    T.eq(#stub.errors, 0)
end)

-- == A swing wider than the free power strip ==

T.test("edges: a 180 px swing under a 120 px free power strip stays right-aligned at x -60", function()
    local saved = profile({ powerAt = "free", ["cast.from"] = "power", ["powerWidth"] = 120 / 1.2,
        ["swing.width"] = 180 / 1.2 })
    local _, ns, f = load({ saved = saved })
    local P = cast(ns).state.at
    T.truthy(P.onPower)
    T.eq(f.pg.W, 120)
    local x = swingAt(ns, f.powerHolder, P.og)
    T.truthy(near(x, -60), "its right end on the strip's: " .. x)
    T.near(swing(ns).holder:GetWidth(), ns.Geometry.Px(f.powerHolder, 180), 1e-6, "the stored width")
end)

-- == A power width under the row ==

T.test("edges: a 544 px power strip draws 544 px on its own and attached under the row", function()
    local _, ns, f = load({ saved = profile({ powerAt = "free", powerWidth = 544 / 1.2 }) })
    T.eq(f.pg.W, 544, "drawn at its own width")
    T.truthy(ns.Player.Set("powerAt", "inside"))
    T.truthy(f.px.row)
    T.eq(f.pg.W, 544, "under the row too, past the body")
    T.isnil(ns.Player.Clamped, "no clamp note remains")
end)

-- == A narrow body's row ==

T.test("edges: on a 75 px body the row stays a row; a gap change moves the power strip without resizing it", function()
    local _, ns, f = load({ scale = 1 })
    local P = ns.Player
    T.truthy(P.Set("w", 40))
    T.truthy(f.px.row, "the row the player chose, at any width")
    local s = P.Settings()
    local want = math.floor(s.powerHeight * f.px.k + 0.5)
    T.eq(want, 22, "the stored 21.875 px snaps to 22")
    local castH
    for _, gap in ipairs({ 2, 2.5, 2.25, 3, 1.75 }) do
        T.truthy(P.Set("gap", gap))
        T.truthy(f.px.row)
        T.eq(f.pg.P, want, "gap " .. gap .. ": the power strip's height")
        castH = castH or cast(ns).state.at.H
        T.eq(cast(ns).state.at.H, castH, "gap " .. gap .. ": the cast's height")
    end
    T.eq(#stub.errors, 0)
end)

-- == The level offset ==

T.test("edges: a level offset draws as set, over the row's strips too", function()
    local _, ns, f = load()
    local P = ns.Player
    local px = ns.Geometry.Px(f.frame, 1)
    local function right()
        local _, _, _, x = f.level:GetPoint(1)
        return x / px + f.origin.x
    end
    local home = right()
    T.truthy(home < 0, "the default ends left of the frame")
    T.truthy(P.Set("level.x", 50))
    T.truthy(near(right(), home + 60), "x 50 draws 60 px right, over the cast: " .. right())
    T.truthy(P.Set("level.x", -10))
    T.truthy(near(right(), home - 12), "an offset to the left draws as set")
    T.truthy(P.Set("level.x", 50))
    T.truthy(P.Set("level.y", 40))
    T.truthy(near(right(), home + 60), "above the row: " .. right())
end)

-- == The two-lane look's lane gap ==

T.test("edges: two lanes 40 wide with a 40 gap draw the gap as set, each lane a pixel at least", function()
    local _, ns = load({ speeds = DUAL })
    local P = ns.Player
    P.Set("swing.look", "lanes")
    P.Set("swing.attach", false)
    P.Set("swing.width", 40)
    P.Set("swing.laneGap", 40)
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    local W = swing(ns).state.W
    T.eq(W, 48)
    local m, o = lane(ns, "main"), lane(ns, "off")
    T.truthy(m.W >= 1 and o.W >= 1, ("each lane at least a pixel: %d and %d"):format(m.W, o.W))
    local mx = at(ns, m.b.frame)
    local ox = at(ns, o.b.frame)
    T.eq(ox - (mx + m.W), 48, "the 40 gap drawn at 48 px")
    T.truthy(ox + o.W > W, "the off hand runs past the holder")
    P.Set("swing.laneGap", 2)
    m, o = lane(ns, "main"), lane(ns, "off")
    T.eq(at(ns, o.b.frame) - (at(ns, m.b.frame) + m.W), 2, "a small gap as set too")
    T.eq(#stub.errors, 0)
end)

-- == The joined housing at the row's 162 px ==

T.test("edges: the joined housing under the row: 160 px inside 162, 96/52 lanes, the seam at 102", function()
    local _, ns, f = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    T.truthy(f.px.row)
    local S = swing(ns)
    T.eq(S.state.W, 162, "the row's swing width")
    local o = house(ns, "melee")
    T.truthy(o and o.on, "the melee housing")
    T.eq(o.W, 160)
    local hx = at(ns, o.frame)
    T.truthy(hx >= 0 and hx + o.W + o.pad <= S.state.W, "inside the holder")
    T.eq(o.widths[1] .. "/" .. o.widths[2], "96/52", "65/35 of 148 after the 8 px gap")
    T.eq(160 - 2 * ns.Style.SWING.inset, 96 + 8 + 52, "inside the inset")
    T.eq(lane(ns, "main").W, 96)
    T.eq(lane(ns, "off").W, 52)
    local mx = at(ns, lane(ns, "main").b.frame)
    local ox = at(ns, lane(ns, "off").b.frame)
    T.eq(ox - (mx + 96), 8, "8 px apart")
    local seam
    for _, it in ipairs(o.list) do
        if it.tint and it.tint.a == "swingSeam" then seam = it end
    end
    T.truthy(seam, "the seam")
    T.eq(seam.x, 102, "in the middle of the gap")
end)

T.test("edges: the joined split gap draws as set under the row, each lane a pixel at least", function()
    local _, ns = load({ speeds = DUAL })
    local P = ns.Player
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    for _, width in ipairs({ 162 / 1.2, 12 / 1.2, 5 / 1.2 }) do
        P.Set("swing.width", width)
        P.Set("swing.splitGap", 40)
        local S = swing(ns)
        local o = house(ns, "melee")
        local what = ("width %d"):format(S.state.W)
        local m = lane(ns, "main")
        T.eq(at(ns, lane(ns, "off").b.frame) - (at(ns, m.b.frame) + m.W), 48, what .. ": the 40 gap drawn at 48 px")
        T.truthy(o.widths[1] >= 1 and o.widths[2] >= 1, what .. ": each lane at least a pixel")
        T.truthy(lane(ns, "off").b.frame:IsShown(), what .. ": the off hand shows")
    end
end)

