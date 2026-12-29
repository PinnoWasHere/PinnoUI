local stub = require("stub")
local W = require("target_world")
require("former_look").Use()
local mob, ally, load, retarget = W.mob, W.ally, W.load, W.retarget

-- The Target's look (docs/tasks/p1-target.yaml; Study 029 B Outer Readout, B Engraved Rail,
-- C Inset Crest): the mirrored Study 028 body, the reaction pairs, the name's place and the
-- mirrored power and cast row.

local REF = 1.2

local function near(a, b, what, tol)
    T.truthy(math.abs(a - b) <= (tol or 1e-6), (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function sameColor(a, b, what)
    for i = 1, 3 do near(a[i], b[i], (what or "color") .. " [" .. i .. "]", 1e-4) end
end

T.test("target body: the bevel and the remaining health sit at the right (MaterialPaint side and fillFrom)", function()
    local _, ns = load({ target = mob() })
    local f = ns.Player.Target.Frame()
    T.eq(f.arch, "v2")
    T.truthy(ns.Player.Target.Mirrored())
    T.eq(f.material.side, "right", "the bevel on the mirrored side")
    T.eq(f.material.fillFrom, "right", "the fill grows from the right")
    T.eq(f.health:GetReverseFill(), true, "the bar fills from its right end")
    T.eq(f.powerMat.side, "right", "the power strip mirrors too")
    T.eq(f.powerMat.fillFrom, "right")
    local pf = ns.Player.Frame and ns.Player.Frame()
    T.isnil(pf, "the player's frame is not built")
end)

T.test("target body: reaction pairs for units that are not players; a player target keeps its class pair", function()
    local R = nil
    for _, c in ipairs({ { 2, "HOSTILE" }, { 4, "NEUTRAL" }, { 6, "FRIENDLY" } }) do
        local _, ns = load({ target = mob({ reaction = c[1] }) })
        R = ns.Style.M028.reactions
        local m = ns.Player.Target.Frame().material
        sameColor(m.from, R[c[2]][1], c[2] .. " start")
        sameColor(m.to, R[c[2]][2], c[2] .. " end")
    end
    local _, ns = load({ target = ally({ class = "SHAMAN" }) })
    local m = ns.Player.Target.Frame().material
    sameColor(m.from, ns.Style.M028.classes.SHAMAN[1], "a player's class pair")
    sameColor(m.to, ns.Style.M028.classes.SHAMAN[2])
end)

T.test("target body: the approved reaction values", function()
    local _, ns = load({ on = false })
    local R, H = ns.Style.M028.reactions, ns.Style.Hex
    sameColor(R.HOSTILE[1], H("ef6252")) sameColor(R.HOSTILE[2], H("b52c32"))
    sameColor(R.NEUTRAL[1], H("e9c35c")) sameColor(R.NEUTRAL[2], H("b88825"))
    sameColor(R.FRIENDLY[1], H("70d398")) sameColor(R.FRIENDLY[2], H("32905f"))
    T.eq(ns.Style.ReactionKey(3), "HOSTILE")
    T.eq(ns.Style.ReactionKey(4), "NEUTRAL")
    T.eq(ns.Style.ReactionKey(5), "FRIENDLY")
    T.isnil(ns.Style.ReactionKey(stub.Secret(2)), "a secret reaction has no key")
end)

T.test("target body: a tapped unit takes Daylight UI's tapped color; a secret reaction its neutral gray", function()
    local DUI, ns = load({ target = mob({ tapped = true }) })
    local tapped = DUI.API.GetSetting("UnitFrames", "colors.tapped")
    local m = ns.Player.Target.Frame().material
    sameColor(m.from, tapped, "tapped start")
    sameColor(m.to, tapped, "tapped end")
    retarget(mob({ reaction = stub.Secret(2) }))
    m = ns.Player.Target.Frame().material
    sameColor(m.from, ns.Style.NPC_NEUTRAL, "a secret reaction draws the neutral gray")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target body: a reaction change while the target stays repaints (UNIT_FACTION)", function()
    local _, ns = load({ target = mob({ reaction = 4 }) })
    local f = ns.Player.Target.Frame()
    sameColor(f.material.from, ns.Style.M028.reactions.NEUTRAL[1])
    stub.units.target.reaction = 2
    stub.FireEvent("UNIT_FACTION", "target")
    sameColor(f.material.from, ns.Style.M028.reactions.HOSTILE[1])
end)

T.test("target body: power 162 x 14 at x 0 and cast 198 x 14 at x 170 on one row under the body", function()
    local _, ns = load({ target = mob() })
    local f = ns.Player.Target.Frame()
    local g = f.px
    local k = g.k / REF
    T.truthy(g.row, "the row")
    T.eq(g.x2, 0, "the power strip at the body's left")
    near(g.PW, math.floor(162 * k + 0.5), "power width", 1)
    near(g.cast.W, math.floor(198 * k + 0.5), "cast width", 1)
    T.eq(g.cast.x, g.W - g.cast.W, "the cast's outer end at the body's right")
    near(g.cast.x, math.floor(170 * k + 0.5), "cast at x 170", 1)
    T.eq(g.cast.y, g.y2, "on the power strip's row")
    local timing = 0
    for _, p in ipairs(ns.Player.Target.Parts()) do if not (p.Box or p.kinds or p.Tag or p.Veil or p.Out) then timing = timing + 1 end end
    T.eq(timing, 2, "no swing timer: the cast bar and the eyes beside the portrait, the raid marker and the signals")
end)

T.test("target body: the cast strip mirrors (0,0 193,0 198,14 4,14) and fills from the right by default", function()
    local _, ns = load({ target = mob() })
    local Ca = ns.Player.Target.cast
    local b = Ca.bar
    T.eq(b.mirror, true)
    T.eq(b.bar.reversed, true, "Mirrored fill: cast.reverse is on for the target")
    local seen
    local real = ns.Render.MaterialPaint
    ns.Render.MaterialPaint = function(m, r) if m == b.mat then seen = r end return real(m, r) end
    stub.units.target.cast = { name = "Shadow Bolt", spellID = 686, duration = stub.Duration(3) }
    stub.FireEvent("UNIT_SPELLCAST_START", "target", "Cast-1", 686)
    ns.Render.MaterialPaint = real
    T.truthy(seen, "the target's real cast painted the strip")
    T.truthy(Ca.state.active and b.frame:IsShown(), "the cast shows")
    T.eq(stub.Text(b.label), "Shadow Bolt", "the target's own spell")
    T.eq(seen.side, "right", "the angle on the right end")
    T.eq(seen.lean, "top")
    T.eq(seen.tail.lean, "bottom", "the tail on the left end's bottom")
    T.eq(seen.fillFrom, "right")
    local P = ns.PlayerTiming
    local r = P.IvoryValues(ns.Player.Target.Store(), P.IvoryState(ns.Player.Target.Store(), "normal"), 198, 14, 1, false,
        false, true)
    T.eq(r.side, "right")
    T.eq(r.cut, 5)
    T.eq(r.tail.cut, 4)
end)

T.test("target body: the predictions grow left from the mirrored fill", function()
    local _, ns = load({ target = mob() })
    local f = ns.Player.Target.Frame()
    local p = f.predict
    local fill = f.health:GetStatusBarTexture()
    local point, rel, relPoint = p.heals:GetPoint(1)
    T.eq(point, "TOPRIGHT")
    T.eq(rel, fill)
    T.eq(relPoint, "TOPLEFT")
    T.eq(p.heals:GetReverseFill(), true)
    T.eq(p.healAbsorbs:GetReverseFill(), false, "the heal absorb fills from the fill's free end inward")
end)

T.test("target body: no outward name; the name rail carries the name; the rails off put it over the body's right end", function()
    local _, ns = load({ target = mob() })
    local f = ns.Player.Target.Frame()
    local g, k = f.px, f.px.k / REF
    T.falsy(f.text.name:IsShown(), "no name outside the rail")
    T.truthy(f.rail.frame:IsShown(), "the name rail shows")
    T.eq(stub.Text(f.rail.name), "Dark Iron Sapper", "the name in the rail")
    T.eq(f.boxes.percent.align, "LEFT", "the percent at the left, mirrored")
    T.falsy(f.text.amount:IsShown(), "no amount by default, as 029-B")
    ns.Player.Target.Set("showAmount", true)
    T.truthy(f.text.amount:IsShown(), "its own switch shows it")
    ns.Player.Target.Set("rail.on", false)
    T.truthy(f.text.name:IsShown(), "the rails off: the name over the body")
    T.falsy(f.rail.frame:IsShown())
    T.falsy(f.rankRail.frame:IsShown())
    local b = f.boxes.name
    T.eq(b.align, "RIGHT")
    T.eq(b.x, g.W - math.floor(8 * k + 0.5), "8 px in from the right end")
    T.eq(f.text.name:GetText(), "Dark Iron Sapper")
end)

T.test("target body: dead, and offline for players only, read as Daylight UI's target frame reads them", function()
    local _, ns = load({ target = mob({ dead = true }) })
    local f = ns.Player.Target.Frame()
    T.eq(ns.Player.Target.State(), "dead")
    T.eq(f.text.percent:GetText(), ns.Daylight.Text("DEAD"), "the state word in the percent's place")
    T.falsy(f.health.material.fill and f.health.material.fill:IsShown() or false, "no fill")
    retarget(ally({ offline = true }))
    T.eq(ns.Player.Target.State(), "offline")
    retarget(mob({ name = "Ghostly Mob" }))
    stub.units.target.offline = true
    T.isnil(ns.Player.Target.State(), "an NPC is never offline")
end)
