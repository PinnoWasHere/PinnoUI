local stub = require("stub")
require("former_look").Use()

-- The swing timer's joined housing (docs/tasks/p1-swing.yaml; Study 030 E2-C Joined Horizon,
-- Chromatic Bevel) on the V2 body: one housing for both hands through Render.Housing, the 65/35
-- split after an 8 px gap, the seam, each hand's pigment on its own stretch of the perimeter,
-- the tick on the moving edge, the texts under the housing, one weapon expanded or split, drain
-- and direction, the settings kept sparse, and the two-lane look still selectable. The tracking
-- is the same PLAYER_SWING clocks test_player_swing.lua holds.

-- PenUltimate UI at 5120 x 1440 and UI scale 0.64 (1.2 px a unit, 1 px a reference px), the player
-- module on, the body left at V2. The housing hangs full width under the stacked arrangement, the
-- body's 366 px these specimens measure; o.row keeps the former row (test_player_assembly.lua covers it).
local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = o.class or "WARRIOR", isPlayer = true, health = 620,
            maxHealth = 1000, pct = 62, power = 50, maxPower = 100, powerType = 1, powerToken = "RAGE",
            guid = "Player-1-0000TEST", level = 60 } })
        stub.SetScreen(5120, 1440, 0.64)
        if o.speeds then stub.swing.speeds = o.speeds end
    end })
    if o.arch then ns.Player.Set("architecture", o.arch) end
    if not o.row and not o.arch then ns.Player.Set("arrangement", "stack") end
    for k, v in pairs(o.set or {}) do ns.Player.Set(k, v) end
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return DUI, ns
end

local function swing(ns) return ns.Player.Production.swing end
local function lane(ns, key) return swing(ns).lanes[key] end
local function swing_(t, dur) stub.FireEvent("PLAYER_SWING", dur, Enum.PlayerSwingType[t]) end
local function house(ns, key) return swing(ns).houses[key] end

local function runLane(ns, key, dt)
    local d = lane(ns, key).driver
    if d.__scripts.OnUpdate then stub.RunOnUpdate(d, dt) end
end

-- A frame's first point in px of its parent's box: x right, y down.
local function at(ns, f)
    local _, _, _, x, y = f:GetPoint(1)
    local px = ns.Geometry.Px(f, 1)
    return math.floor(x / px + 0.5), math.floor(-y / px + 0.5)
end

local function near3(a, b)
    for i = 1, 3 do if math.abs(a[i] - b[i]) > 1e-6 then return false end end
    return true
end

local function color(t)
    local r, g, b, a = t:GetVertexColor()
    return { r, g, b }, a
end

-- The edge items of a housing by tint name.
local function edges(o, tint)
    local out = {}
    for _, it in ipairs(o.list) do
        if it.tint and it.tint.a == tint then out[#out + 1] = it end
    end
    return out
end

local DUAL = { 2.6, 1.8, 0 }

T.test("swing joined: the look follows the body while untouched; a stored look is kept", function()
    local _, ns = load()
    local s = ns.Player.Settings()
    T.eq(s["swing.look"], "joined", "V2 draws the joined housing")
    T.isnil(rawget(s, "swing.look"), "nothing stored")
    local _, ns2 = load({ arch = "porcelain" })
    T.eq(ns2.Player.Settings()["swing.look"], "lanes", "the Porcelain body keeps its two lanes")
    local _, ns3 = load({ set = { ["swing.look"] = "lanes" } })
    T.eq(rawget(ns3.Player.Settings(), "swing.look"), "lanes", "a saved choice is kept")
    swing_("MainHand", 2.6)
    T.falsy(lane(ns3, "main").joined, "and drawn")
end)

T.test("swing joined: dual wield is one housing, 65/35 after an 8 px gap, 5 and 4 px thick", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    local o = house(ns, "melee")
    T.truthy(o and o.on, "the melee housing")
    T.eq(o.h, o.frame.housing, "drawn through Render.Housing")

    -- The body's 366 px: 1 px for the stroke's outer half each side, the 2 px inset, 360 px of lanes.

    local W, e = ns.Style.COMIC.width, ns.Style.SWING.inset
    T.eq(o.W, W - 2)
    T.eq(o.H, 5 + 2 * e, "the thicker hand plus the inset above and below")
    T.near(o.cut, math.min(5, o.H * 5 / 14), 1e-9, "min(5, 9 x 5 / 14)")
    T.eq(o.widths[1], 229, "the main hand 65% of 352")
    T.eq(o.widths[2], 123, "the off hand the rest")
    T.eq(o.widths[1] + 8 + o.widths[2], W - 2 - 2 * e, "the whole width used")
    local m, f = lane(ns, "main"), lane(ns, "off")
    T.eq(m.W, 229)
    T.eq(m.H, 5)
    T.eq(f.W, 123)
    T.eq(f.H, 4)
    local mx, my = at(ns, m.b.frame)
    local fx, fy = at(ns, f.b.frame)
    T.eq(mx, 1 + e)
    T.eq(fx, 1 + e + 229 + 8, "8 px apart")
    T.eq(my, 1 + e)
    T.eq(fy, 1 + e, "the thinner hand on the same top px (half a px of centering rounds down)")
    local hx, hy = at(ns, o.frame)
    T.eq(hx, 1)
    T.eq(hy, 1)
end)

T.test("swing joined: as shipped both hands are thin square lanes in gold and paper, with no angle, stroke, seam or tick", function()
    stub.pluginLoaded = nil
    local _, ns = load({ speeds = DUAL })
    require("former_look").Use()
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    local o, SW = house(ns, "melee"), ns.Style.SWING
    T.eq(o.W, ns.Style.COMIC.width, "the body's width")
    T.eq(o.H, SW.mainThickness + 2 * SW.inset)
    T.eq(o.cut, 0)
    T.eq(o.widths[1] + SW.splitGap + o.widths[2], o.W - 2 * SW.inset)
    T.eq(lane(ns, "main").H, SW.mainThickness)
    T.eq(lane(ns, "off").H, SW.offThickness)
    T.truthy(near3(color(lane(ns, "main").b.bar.lane.piece), SW.main), "gold")
    T.truthy(near3(color(lane(ns, "off").b.bar.lane.piece), SW.off), "paper")
    T.truthy(near3(color(o.h.well), SW.well), "on ink")
    for _, tint in ipairs({ "swingEdgeMain", "swingEdgeOff", "swingSeam" }) do T.eq(#edges(o, tint), 0, tint) end
    T.isnil(lane(ns, "main").b.bar.lane.tick, "no tick")
end)

T.test("swing joined: the well, the seam and the angle are the study's", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    local o = house(ns, "melee")
    local c, a = color(o.h.well)
    T.truthy(near3(c, ns.Style.Hex("1a2022")), "well #1a2022")
    T.eq(a, 1)
    T.eq(o.h.well:GetMaskTexture(1), o.h.masks[1], "the well wears the angle")
    local seam = edges(o, "swingSeam")
    T.eq(#seam, 1, "one seam")
    local e = ns.Style.SWING.inset
    T.eq(seam[1].x, e + 229 + 4, "in the middle of the gap")
    T.eq(seam[1].w, 1)
    T.eq(seam[1].y, e)
    T.eq(seam[1].h, 5, "the lanes' height")
    T.truthy(near3(o.list.colors.swingSeam, ns.Style.Hex("3b454a")), "seam #3b454a")
end)

T.test("swing joined: each hand's pigment on its own stretch of the perimeter, .85 at 1.25 px", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    local o = house(ns, "melee")
    local main, off = edges(o, "swingEdgeMain"), edges(o, "swingEdgeOff")
    T.truthy(#main > 0 and #off > 0, "two stretches")
    local seamAt = o.seamAt
    for _, it in ipairs(main) do T.truthy(it.x + it.w <= seamAt, "the main hand's stretch is left of the seam") end
    for _, it in ipairs(off) do T.truthy(it.x >= seamAt, "the off hand's stretch is right of it") end
    T.truthy(near3(o.list.colors.swingEdgeMain, ns.Style.Hex("b77d40")), "#b77d40")
    T.truthy(near3(o.list.colors.swingEdgeOff, ns.Style.Hex("9573ba")), "#9573ba")

    -- Together the two stretches cover the ring exactly once, at .85 of its coverage.

    local ring = ns.Construct.BorderRing(o.W, o.H, o.cut, 1.25)
    local function area(list, k)
        local n = 0
        for _, it in ipairs(list) do n = n + it.w * it.h * (k and it.alpha or it.a) end
        return n
    end
    local both = {}
    for _, it in ipairs(main) do both[#both + 1] = it end
    for _, it in ipairs(off) do both[#both + 1] = it end
    T.near(area(both, true), 0.85 * area(ring), 1e-6)
    for _, it in ipairs(both) do T.eq(it.sub, 2) end
    for _, t in ipairs(o.h.view.layer and { o.h.view.layer:GetRegions() } or {}) do
        T.falsy(t:IsShown(), "the housing's own border draws nothing (no extra bloom or ring)")
    end
    T.isnil(o.h.under, "no glow or shadow")
end)

T.test("swing joined: the lanes take the pigments, a cream tick runs on the moving edge, then goes", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.0)
    local l = lane(ns, "main")
    local bar = l.b.bar
    local c, a = color(bar.lane.piece)
    T.truthy(near3(c, ns.Style.Hex("b77d40")))
    T.eq(a, 1)
    local fa = select(4, bar:GetStatusBarTexture():GetVertexColor())
    T.eq(fa, 0, "the fill clear under the pigment")
    local tick = bar.lane.tick
    T.truthy(tick:IsShown(), "the tick while the swing runs")
    local tc, ta = color(tick)
    T.truthy(near3(tc, ns.Style.Hex("efe1c2")), "cream")
    T.near(ta, 0.8, 1e-9)
    T.near(tick:GetWidth(), ns.Geometry.Px(bar, 1.25), 1e-9, "1.25 px")
    local p, rel, rp = tick:GetPoint(1)
    T.eq(p, "TOP")
    T.eq(rel, bar:GetStatusBarTexture())
    T.eq(rp, "TOPRIGHT", "centered on the fill's moving edge")
    T.falsy(l.b.acc.tracer:IsShown() or l.b.acc.head:IsShown(), "no two-lane tracer or head")
    stub.Advance(1)
    runLane(ns, "main", 0.06)
    T.near(stub.Plain(bar:GetValue()), 0.5, 1e-6, "the client's clock drives it")
    stub.Advance(1.1)
    runLane(ns, "main", 0.01)
    T.truthy(l.graceUntil, "landed")
    T.falsy(tick:IsShown(), "no tick between swings")
    stub.Advance(0.2)
    runLane(ns, "main", 0.01)
    T.isnil(l.driver.__scripts.OnUpdate, "nothing runs at rest")
    T.falsy(l.b.frame:IsShown(), "an inactive hand hides")
end)

T.test("swing joined: the lanes are clipped to the housing's angle", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    local o = house(ns, "melee")
    local bar = lane(ns, "main").b.bar
    local mk = bar.lane.clip
    T.truthy(mk, "a mask on the lane's bar")
    T.eq(bar.lane.piece:GetMaskTexture(1), mk)
    T.eq(bar.lane.tick:GetMaskTexture(1), mk)
    local _, rel = mk:GetPoint(1)
    T.eq(rel, o.frame, "over the housing's angled end")
    T.near(mk:GetWidth(), ns.Geometry.Px(o.frame, 2 * o.cut), 1e-9, "laid with the housing: 2 x the cut")
end)

T.test("swing joined: the texts sit under the housing in the hand's pigment, 9 px", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    local l = lane(ns, "main")
    T.eq(stub.Text(l.b.label), "MH")
    local c = { l.b.label:GetTextColor() }
    T.truthy(near3(c, ns.Style.Hex("b77d40")), "the label in the main hand's pigment")
    local tc = { l.b.time:GetTextColor() }
    T.truthy(near3(tc, ns.Style.Hex("b77d40")), "the time too")
    local _, _, _, _, y = l.b.label:GetPoint(1)
    T.truthy(-y > ns.Geometry.Px(l.b.frame, l.H), "below the lane")
    local S = swing(ns)
    T.truthy(S.state.tall > house(ns, "melee").H + 2, "the group's height holds the texts")

    -- The neutral source the two-lane look keeps is still a choice.

    ns.Player.Set("swingLabel.source", "neutral")
    T.truthy(near3({ l.b.label:GetTextColor() }, ns.Style.TIMING.text))
end)

T.test("swing joined: one weapon expands by default, or keeps its share", function()
    local _, ns = load({ speeds = { 2.6, 0, 0 } })
    swing_("MainHand", 2.6)
    local o = house(ns, "melee")
    local e = ns.Style.SWING.inset
    T.eq(o.widths[1], ns.Style.COMIC.width - 2 - 2 * e, "the whole width")
    T.isnil(o.seamAt, "no seam")
    T.eq(#edges(o, "swingEdgeOff"), 0, "the whole perimeter in the main hand's pigment")
    ns.Player.Set("swing.single", "split")
    T.eq(o.widths[1], 229, "its 65% share")
    T.eq(o.W, 229 + 2 * e, "the housing around it")
end)

T.test("swing joined: drain shows the pigment past the fill; reverse grows it from the right", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    local bar = lane(ns, "main").b.bar
    local fill = bar:GetStatusBarTexture()
    ns.Player.Set("swing.progress", "drain")
    T.truthy(bar:GetReverseFill(), "the fill grows from the far end")
    local p, rel = bar.lane.piece:GetPoint(1)
    T.eq(rel, bar)
    T.eq(p, "TOPLEFT")
    local _, rel2, rp2 = bar.lane.piece:GetPoint(2)
    T.eq(rel2, fill)
    T.eq(rp2, "BOTTOMLEFT", "from the lane's start to the fill's edge")
    local _, _, trp = bar.lane.tick:GetPoint(1)
    T.eq(trp, "TOPLEFT", "the tick on the pigment's moving edge")
    ns.Player.Set("swing.progress", "fill")
    ns.Player.Set("swing.reverse", true)
    T.truthy(bar:GetReverseFill(), "attached lanes take the direction in the joined look")
    local _, rel3 = bar.lane.piece:GetPoint(1)
    T.eq(rel3, fill)
end)

T.test("swing joined: thickness, share, gap and colors are independent and reset alone", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    local P = ns.Player
    T.truthy(P.Set("swingOff.thickness", 6 / 1.2))
    local o = house(ns, "melee")
    T.eq(lane(ns, "off").H, 6)
    T.eq(lane(ns, "main").H, 5, "the main hand unchanged")
    T.eq(o.H, 6 + 2 * ns.Style.SWING.inset)
    P.Set("swing.share", 50)
    T.eq(o.widths[1], 176)
    P.Set("swing.splitGap", 2 / 1.2)
    T.eq(o.widths[1], 179, "the older note's 2 px gap is a choice")
    P.Set("swingOff.pigment", { 0, 1, 0 })
    T.truthy(near3(o.list.colors.swingEdgeOff, { 0, 1, 0 }))
    T.truthy(near3(o.list.colors.swingEdgeMain, ns.Style.Hex("b77d40")), "the main hand's unchanged")
    P.Reset("swingOff.pigment")
    T.truthy(near3(o.list.colors.swingEdgeOff, ns.Style.SWING.off), "reset alone")
    T.eq(o.widths[1], 179, "the share and gap kept")
end)

T.test("swing joined: zero, false and equal-to-default values are stored and drawn as set", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    local P = ns.Player
    local s = ns.Layout.Store("player")
    P.Set("swingEdge.alpha", 0.85)
    T.eq(rawget(s, "swingEdge.alpha"), 0.85, "an equal-to-default value is kept")
    P.Set("swingEdge.on", false)
    T.eq(rawget(s, "swingEdge.on"), false)
    local o = house(ns, "melee")
    T.eq(#edges(o, "swingEdgeMain") + #edges(o, "swingEdgeOff"), 0, "off draws no perimeter")
    P.Set("swingEdge.on", true)
    P.Set("swingSeam.alpha", 0)
    T.eq(#edges(o, "swingSeam"), 0, "opacity 0 draws no seam")
    P.Set("swingWell.alpha", 0)
    T.falsy(o.h.well:IsShown(), "opacity 0 hides the well")
    T.eq(rawget(s, "swingWell.alpha"), 0)
    P.Set("swingTick.on", false)
    T.falsy(lane(ns, "main").b.bar.lane.tick:IsShown(), "no tick")
    P.Set("swingPigment.alpha", 0)
    T.falsy(lane(ns, "main").b.bar.lane.piece:IsShown(), "opacity 0 hides the pigment")
end)

T.test("swing joined: a tick that is off makes no texture", function()
    local _, ns = load({ speeds = DUAL, set = { ["swingTick.on"] = false } })
    swing_("MainHand", 2.6)
    T.isnil(lane(ns, "main").b.bar.lane.tick)
end)

T.test("swing joined: a hand's saved custom fill color is its pigment until a pigment is set", function()
    stub.pluginLoaded = nil         -- the former look stores the pigments
    local _, ns = load({ speeds = DUAL, set = { ["swingOff.fillSource"] = "custom", ["swingOff.fillCustom"] = { 0.2, 0.4, 0.6 } } })
    require("former_look").Use()
    swing_("OffHand", 1.8)
    local s = ns.Player.Settings()
    T.truthy(near3(s["swingOff.pigment"], { 0.2, 0.4, 0.6 }), "the saved color keeps winning")
    T.isnil(rawget(s, "swingOff.pigment"))
    T.truthy(near3(s["swingMain.pigment"], ns.Style.SWING.main), "the main hand on its own")
end)

T.test("swing joined: ranged has a full-width housing of its own below the melee one", function()
    local _, ns = load({ speeds = { 2.6, 0, 3.0 } })
    swing_("MainHand", 2.6)
    swing_("Ranged", 3.0)
    local m, r = house(ns, "melee"), house(ns, "ranged")
    T.truthy(m.on and r.on)
    T.eq(r.widths[1], ns.Style.COMIC.width - 2 - 2 * ns.Style.SWING.inset)
    local _, my = at(ns, m.frame)
    local _, ry = at(ns, r.frame)
    T.truthy(ry > my + m.tall - 2, "below the melee row and its texts")
end)

T.test("swing joined: a hand on its own draws its own housing on its pod", function()
    local _, ns = load()
    ns.Player.Set("swingMain.detach", true)
    swing_("MainHand", 2.6)
    local l = lane(ns, "main")
    local o = house(ns, "pod:main")
    T.truthy(o and o.on, "a housing on the pod")
    T.eq(o.frame:GetParent(), l.pod)
    T.eq(l.b.frame:GetParent(), l.pod)
    T.eq(l.b.bar.lane.clip:GetPoint(1) and select(2, l.b.bar.lane.clip:GetPoint(1)), o.frame, "clipped by the pod's housing")
    T.falsy(house(ns, "melee") and house(ns, "melee").on, "the group's housing put away")
end)

T.test("swing joined: switching to the two lanes and back loses nothing", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    local l = lane(ns, "main")
    local o = house(ns, "melee")
    ns.Player.Set("swing.look", "lanes")
    T.falsy(o.on, "the housing put away")
    T.falsy(o.h.well:IsShown())
    T.falsy(l.b.bar.lane.piece:IsShown(), "the pigment gone")
    T.eq(l.W, 181, "the two-lane widths")
    T.eq(stub.Text(l.b.label), "Main Hand")
    ns.Player.Set("swing.look", "joined")
    T.truthy(o.on and o.h.well:IsShown(), "back")
    T.truthy(l.b.bar.lane.piece:IsShown())
    T.eq(l.W, 229)
    T.eq(stub.Text(l.b.label), "MH")
    T.truthy(l.start, "the swing's clock kept")
end)

T.test("swing joined: opt-out puts the housings away and stops every clock", function()
    local DUI, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    ns.mod.db.player.enabled = false
    ns.Player.Apply()
    local o = house(ns, "melee")
    T.falsy(o.on)
    T.falsy(o.frame:IsShown())
    for _, key in ipairs({ "main", "off" }) do T.isnil(lane(ns, key).driver.__scripts.OnUpdate) end
    T.eq(DUI.API.GetSetting("UnitFrames", "swing.enabled"), true)
end)

T.test("swing joined: the sample paints the joined lanes", function()
    local _, ns = load({ speeds = DUAL })
    local S = swing(ns)
    local ok, err = pcall(S.Sample, true)
    T.truthy(ok, tostring(err))
    T.truthy(lane(ns, "main").joined)
    T.near(stub.Plain(lane(ns, "main").b.bar:GetValue()), ns.PlayerSwing.SAMPLE.main[1], 1e-9)
end)

-- == Corrections (review round one of 39a9158) ==

-- The wind-up line's x in px from the lane's left.
local function lineX(ns, l)
    local _, _, _, x = l.line:GetPoint(1)
    return math.floor(x / ns.Geometry.Px(l.b.frame, 1) + 0.5)
end

-- Where the line belongs: share of the lane from the side the fill grows from.
local function lineWant(ns, l, rev)
    local lw = math.floor(l.line:GetWidth() / ns.Geometry.Px(l.b.frame, 1) + 0.5)
    local x = math.max(0, math.min(math.floor(l.W * l.lineShare + 0.5), l.W - lw))
    return rev and l.W - x - lw or x
end

local function hunter(set)
    local _, ns = load({ class = "HUNTER", speeds = { 2.6, 0, 3.0 }, set = set })
    ns.Player.Set("swing.stopCue", true)
    return ns
end

T.test("swing joined: the same Auto Shot lands its wind-up line in the same place, reversed from the first paint", function()
    local ns = hunter({ ["swing.reverse"] = true })
    swing_("Ranged", 3.0)
    local l = lane(ns, "ranged")
    T.truthy(l.line:IsShown())
    local first = lineX(ns, l)
    T.eq(first, lineWant(ns, l, true), "from the right on the first shot")
    stub.Advance(3.5)
    runLane(ns, "ranged", 0.01)
    swing_("Ranged", 3.0)
    T.eq(lineX(ns, l), first, "the next identical shot")
end)

T.test("swing joined: a direction or progress change mid-swing moves the wind-up line with the fill", function()
    local ns = hunter()
    swing_("Ranged", 3.0)
    local l = lane(ns, "ranged")
    T.eq(lineX(ns, l), lineWant(ns, l, false))
    stub.Advance(1)
    runLane(ns, "ranged", 0.06)
    ns.Player.Set("swing.reverse", true)
    T.eq(lineX(ns, l), lineWant(ns, l, true), "reverse mid-swing")
    T.truthy(l.b.bar:GetReverseFill())
    ns.Player.Set("swing.progress", "drain")
    T.eq(lineX(ns, l), lineWant(ns, l, false), "drain on a reversed lane grows from the left again")
    T.falsy(l.b.bar:GetReverseFill())
    ns.Player.Set("swing.progress", "fill")
    T.eq(lineX(ns, l), lineWant(ns, l, true))
end)

T.test("swing joined: a hand on its own keeps its own direction, icon and text size", function()
    local _, ns = load({ set = { ["swingMain.detach"] = true, ["swingMain.reverse"] = true, ["swingMain.showIcon"] = true,
        ["swingMain.textSize"] = 14 } })
    swing_("MainHand", 2.6)
    local l = lane(ns, "main")
    T.truthy(l.joined)
    T.truthy(l.b.bar:GetReverseFill(), "the hand's own direction")
    T.truthy(l.b.icon:IsShown(), "the hand's own icon")
    local _, px = l.b.label:GetFont()
    T.near(px, 14, 1e-6, "the hand's own text size, in units")
    local o = house(ns, "pod:main")
    local hx = at(ns, o.frame)
    local ix = at(ns, l.b.icon)
    local iw = math.floor(l.b.icon:GetWidth() / ns.Geometry.Px(o.frame, 1) + 0.5)
    T.truthy(ix + iw <= hx - o.pad, "the icon just outside the housing, before it")

    -- The group's direction does not reach a hand on its own.

    ns.Player.Set("swingMain.reverse", false)
    ns.Player.Set("swing.reverse", true)
    T.falsy(l.b.bar:GetReverseFill(), "the group's direction is the group's")
    ns.Player.Set("swingMain.showIcon", false)
    T.falsy(l.b.icon:IsShown())
end)

-- The detached group's holder width and the right edge of what it draws, in px.
local function fits(ns)
    local S = swing(ns)
    local o = house(ns, "melee")
    local right = o.pad + o.W + o.pad
    for _, key in ipairs({ "main", "off" }) do
        local l = lane(ns, key)
        local x = at(ns, l.b.frame)
        right = math.max(right, x + l.W)
    end
    return S.state.W, right, o
end

for _, case in ipairs({ { 0.64, 50 }, { 0.64, 1 }, { 0.64, 99 }, { 0.4, 65 }, { 0.4, 1 }, { 0.4, 99 } }) do
    T.test(("swing joined: an oversized gap draws as set, each lane at least a pixel, past the holder (scale %s, share %d)")
        :format(case[1], case[2]), function()
        local _, ns = stub.LoadPlugin({ module = true, before = function()
            stub.SetUnits({ player = { name = "Pinno", class = "WARRIOR", isPlayer = true, health = 620, maxHealth = 1000,
                pct = 62, power = 50, maxPower = 100, powerType = 1, powerToken = "RAGE", guid = "Player-1-0000TEST", level = 60 } })
            stub.SetScreen(5120, 1440, case[1])
            stub.swing.speeds = DUAL
        end })
        ns.mod.db.player.enabled = true
        ns.Player.Apply()
        local P = ns.Player
        P.Set("swing.attach", false)
        P.Set("swing.width", 40)
        P.Set("swing.splitGap", 40)
        P.Set("swing.share", case[2])
        swing_("MainHand", 2.6)
        swing_("OffHand", 1.8)
        local W, right, o = fits(ns)
        T.truthy(right > W, ("the set gap runs past the holder: %d of %d px"):format(right, W))
        T.truthy(o.widths[1] >= 1 and o.widths[2] >= 1, "each lane at least a pixel")
        local m, off = lane(ns, "main"), lane(ns, "off")
        local gap = at(ns, off.b.frame) - (at(ns, m.b.frame) + m.W)
        local k = ns.Layout.PxPerUnit() * ns.Layout.Scale(swing(ns).holder)
        T.eq(gap, math.floor(40 * k + 0.5), "the gap as set")
        T.truthy(off.b.frame:IsShown(), "the off hand shows")
    end)
end

-- == Corrections (review round two of 1f241ed) ==

-- A lane's drawn rectangle in px of the holder.
local function rect(ns, key)
    local l = lane(ns, key)
    local x, y = at(ns, l.b.frame)
    return { x, y, l.W, l.H }
end

T.test("swing joined: one weapon keeping its share draws exactly its dual-wield rectangle", function()
    local _, ns = load({ speeds = DUAL })
    local P = ns.Player
    P.Set("swing.attach", false)
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    for _, width in ipairs({ 40, 57, 120, 300 }) do
        for _, gap in ipairs({ 0, 3, 8, 40 }) do
            for _, share in ipairs({ 1, 35, 65, 99 }) do
                P.Set("swing.width", width)
                P.Set("swing.splitGap", gap)
                P.Set("swing.share", share)
                P.Set("swing.single", "split")
                P.Set("swing.main", true)
                P.Set("swing.off", true)
                local both = { main = rect(ns, "main"), off = rect(ns, "off") }
                local W = swing(ns).state.W
                for _, gone in ipairs({ "off", "main" }) do
                    local kept = gone == "off" and "main" or "off"
                    P.Set("swing." .. gone, false)
                    local one = rect(ns, kept)
                    local what = ("%s alone, width %d, gap %d, share %d"):format(kept, width, gap, share)
                    for i = 1, 4 do T.eq(one[i], both[kept][i], what .. (" (field %d)"):format(i)) end
                    local o = house(ns, "melee")
                    local hx = at(ns, o.frame)
                    T.eq(hx + o.W, one[1] + one[3] + o.e, what .. ": the housing ends with the lane")
                    if gap < width / 2 then T.truthy(hx + o.W + o.pad <= W, what .. ": a gap that leaves room stays inside the holder") end
                    P.Set("swing." .. gone, true)
                end
            end
        end
    end
end)

T.test("swing joined: a hand explicitly on custom with no color stored keeps the custom default", function()
    stub.pluginLoaded = nil         -- the former look stores the pigments
    local _, ns = load({ speeds = DUAL, set = { ["swingOff.fillSource"] = "custom" } })
    require("former_look").Use()
    local s = ns.Player.Settings()
    T.truthy(near3(s["swingOff.pigment"], ns.Style.PLAYER.powerCustom), "the legacy custom default")
    T.truthy(near3(s["swingMain.pigment"], ns.Style.SWING.main))
end)

-- == The tracking on the joined look ==

T.test("swing joined: a secret duration falls back to the hand's speed, else the last length", function()
    local _, ns = load()
    swing_("MainHand", 2.0)
    stub.FireEvent("PLAYER_SWING", stub.Secret(2.6), Enum.PlayerSwingType.MainHand)
    local l = lane(ns, "main")
    T.truthy(l.joined)
    T.eq(l.dur, 2.6, "the hand's plain speed")
    stub.swing.speeds = { stub.Secret(2.6), 0, 0 }
    stub.FireEvent("PLAYER_SWING", stub.Secret(2.6), Enum.PlayerSwingType.MainHand)
    T.eq(l.dur, 2.6, "the last length seen")
    T.truthy(l.b.bar.lane.tick:IsShown(), "the tick runs on the fallback")
end)

T.test("swing joined: a late swing waits full while the attack is on, a cast lets it go", function()
    local _, ns = load()
    stub.units.player.combat = true
    stub.FireEvent("PLAYER_ENTER_COMBAT")
    swing_("MainHand", 1.0)
    local l = lane(ns, "main")
    stub.Advance(1.2)
    runLane(ns, "main", 0.01)
    T.truthy(l.waiting, "waits full")
    T.isnil(l.driver.__scripts.OnUpdate, "nothing runs while it waits")
    T.falsy(l.b.bar.lane.tick:IsShown(), "no tick while it waits")
    T.truthy(l.b.frame:IsShown(), "the waiting lane shows")
    stub.FireEvent("UNIT_SPELLCAST_START", "player", "Cast-1", 1464)
    T.truthy(l.graceUntil, "a cast lets it go")
    stub.units.player.combat = false
end)

T.test("swing joined: Auto Shot holds while moving at the end, then its grace, then the housing goes", function()
    local ns = hunter()
    swing_("Ranged", 3.0)
    local l = lane(ns, "ranged")
    stub.FireEvent("PLAYER_STARTED_MOVING")
    stub.Advance(3.1)
    runLane(ns, "ranged", 0.01)
    T.truthy(l.held, "held while moving")
    T.falsy(l.b.bar.lane.tick:IsShown(), "no tick while held")
    stub.FireEvent("PLAYER_STOPPED_MOVING")
    runLane(ns, "ranged", 0.01)
    T.truthy(l.graceUntil, "the grace after the hold")
    stub.Advance(2)
    runLane(ns, "ranged", 0.01)
    T.isnil(l.driver.__scripts.OnUpdate, "nothing runs at rest")
    T.falsy(l.b.frame:IsShown())
    T.falsy(house(ns, "ranged").on, "the idle ranged housing put away")
end)

T.test("swing joined: in a pair only the swinging hand's lane shows; the housing keeps both shares", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    local o = house(ns, "melee")
    T.eq(#o.widths, 2, "both shares")
    T.truthy(lane(ns, "main").b.frame:IsShown())
    T.falsy(lane(ns, "off").b.frame:IsShown(), "the idle off hand hides")
    ns.Player.Set("swing.visibility", "always")
    T.truthy(lane(ns, "off").b.frame:IsShown(), "visibility always shows it")
end)

T.test("swing joined: zero-size tick, seam and outline draw nothing and break nothing", function()
    local _, ns = load({ speeds = DUAL })
    swing_("MainHand", 2.6)
    swing_("OffHand", 1.8)
    local P = ns.Player
    P.Set("swingTick.size", 0)
    local l = lane(ns, "main")
    T.falsy(l.b.bar.lane.tick and l.b.bar.lane.tick:IsShown(), "no tick")
    P.Set("swingSeam.size", 0)
    local o = house(ns, "melee")
    T.eq(#edges(o, "swingSeam"), 0, "no seam")
    P.Set("swingEdge.size", 0)
    T.eq(#edges(o, "swingEdgeMain") + #edges(o, "swingEdgeOff"), 0, "no outline")
    T.eq(o.pad, 0, "no room kept for a stroke")
    T.eq(o.W, ns.Style.COMIC.width, "the housing takes the stroke's room")
    T.truthy(l.b.frame:IsShown() and l.W > 0)
end)

-- Every control of the Swing timer tab, by label (the first of a label).
local function swingTab(ns)
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(7)
    win = ns.Workspace.Window()
    local out = {}
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local label = type(c) == "table" and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
            if label then out[label] = out[label] or c end
        end
    end
    return out
end

T.test("swing joined: a hand on its own's controls are live where they act, or off with their reason", function()
    local _, ns = load({ set = { ["swingMain.detach"] = true, ["swingMain.height"] = 20 / 1.2 } })
    local c = swingTab(ns)
    local function off(label) return c[label].o.disabled() end
    T.falsy(off("Hand fills from the right") or off("Icon") or off("Text size") or off("Width"), "honored, so live")
    T.truthy(off("Height") and c["Height"].o.reason():find("thickness"), "the thickness sizes it, said why")
    T.eq(rawget(ns.Layout.Store("player"), "swingMain.height"), 20 / 1.2, "the stored height kept")
    T.truthy(off("Weapon icons") and c["Weapon icons"].o.reason():find("Two lanes"))
    T.truthy(off("Gap between hands") and c["Gap between hands"].o.reason():find("Two lanes"))

    -- A disabled slider shows its reason in the game tooltip.

    local tip = { lines = {} }
    function tip:SetOwner(owner) self.owner, self.lines, self.shown = owner, {}, false end
    function tip:GetOwner() return self.owner end
    function tip:SetText(t) self.lines[#self.lines + 1] = t end
    tip.AddLine = tip.SetText
    function tip:Show() self.shown = true end
    function tip:Hide() self.shown, self.owner = false, nil end
    local was = rawget(_G, "GameTooltip")
    rawset(_G, "GameTooltip", tip)
    local h = c["Height"]
    T.truthy(h.hit:IsMouseEnabled(), "the disabled slider takes the pointer for its reason")
    h.hit:GetScript("OnEnter")(h.hit)
    T.truthy(tip.shown and tip.lines[2]:find("thickness"), "the slider's reason shows")
    h.hit:GetScript("OnLeave")(h.hit)
    T.falsy(tip.shown)
    rawset(_G, "GameTooltip", was)
    ns.Player.Set("swing.look", "lanes")
    c = swingTab(ns)
    T.falsy(off("Height"), "live under the two lanes")
    T.isnil(c["Height"].o.reason())
    T.truthy(off("Gap between hands") and c["Gap between hands"].o.reason():find("both hands"),
        "no gap to set with the main hand on its own, said why")
    ns.Workspace.Close()
end)
