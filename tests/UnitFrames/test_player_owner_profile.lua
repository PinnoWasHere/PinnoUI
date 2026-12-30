local stub = require("stub")
local R = require("rail_profiles")

-- The owner's saved profile on the identity rail and the row together, at 5120 x 1440 and UI
-- scale 0.64 (one unit is 1.2 px): every drawn rectangle in px from the health's top left.

local OWNER = { architecture = "v2", w = 290, h = 33.33, showName = true, showClassLabel = false,
    ["amount.align"] = "LEFT", ["amount.x"] = -21, ["amount.y"] = -28 }

local function rect(r) return ("%d..%d x %d..%d"):format(r.l, r.r, r.t, r.b) end

T.test("owner's profile: health 348x40, the name tag on it, the amount where he put it, the strips under it", function()
    local ns, P, f = R.load({ scale = 0.64 })
    local saved = {}
    for k, v in pairs(OWNER) do saved[k] = v end
    ns.Former.Bring({ instances = { player = saved } })
    for _, k in ipairs({ "w", "h", "showName", "showClassLabel", "amount.align" }) do T.eq(saved[k], OWNER[k], "keeps " .. k) end
    R.apply(P, saved)
    local stored = ns.Layout.Peek("player")
    for k, v in pairs(saved) do T.eq(rawget(stored, k), v, "stores " .. k) end
    local IR, TAG, U = ns.Style.IDENTITY_RAIL, ns.Construct.TAG, P.UNDER
    local function round(v) return math.floor(v + 0.5) end
    local g = f.px
    T.eq(g.W .. "x" .. g.H, "348x40", "the health")

    -- The tag at the right end, past it and over the top line as every tag, with the level and the name.

    local rail = R.railSpan(f)
    T.truthy(f.rail.frame:IsShown(), "the rail draws")
    local out, lift = round(TAG.out * IR.height), round(TAG.lift * IR.height)
    T.eq(rect(rail), ("%d..%d x %d..%d"):format(rail.l, 348 + out, -IR.height - lift, -lift), "the rail")
    T.truthy(rail.l > 348 / 2, "at the right end: " .. rail.l)
    T.eq(stub.Text(f.rail.level), "60", "the rail's level")
    T.eq(stub.Text(f.rail.name), "Pinno", "the rail's name")
    T.falsy(f.text.name:IsShown(), "no floating name")
    T.falsy(f.text.classLabel:IsShown(), "no class label")
    T.falsy(f.level:IsShown(), "no separate level text")

    -- The amount on the line the owner put it, clear of the slanted end; the three strips under the health.

    local a = R.span(ns, P, f, "amount")
    T.near(a.l, P.TEXT_V2.amount.inset, 0.01, "the amount's start")
    T.truthy(a.t <= 15.2 and a.b >= 26.2, ("over the line it stood on, 15.2..26.2: %s..%s"):format(a.t, a.b))
    local at = ns.Player.Production.cast.state.at
    T.eq(("%d,%d %dx%d"):format(at.x, at.top, at.W, at.H), ("%d,%d %dx%d"):format(U.castIn, 40 + U.castGap, 348 - U.castLess, U.castHeight), "the cast")
    T.eq(("%d,%d %dx%d"):format(f.pg.x, f.pg.y, f.pg.W, f.pg.P), ("%d,%d %dx%d"):format(348 - U.power - U.inset, 40 + U.gap, U.power, 14), "the power strip")
    if not DaylightUI.IS_RETAIL then           -- retail has no swing timer
        local holder = ns.Player.Production.swing.holder
        local _, rel, _, sx, sy = holder:GetPoint(1)
        T.eq(rel, f.frame, "the swing hangs from the frame")
        local px = ns.Geometry.Px(f.frame, 1)
        T.eq(("%d,%d %d"):format(math.floor(sx / px + f.origin.x + 0.5), math.floor(-sy / px + f.origin.y + 0.5),
            math.floor(holder:GetWidth() / px + 0.5)), ("%d,%d %d"):format(348 - U.swing - U.inset, 40 + U.gap + 14 + U.swingGap, U.swing), "the swing")
    end

    -- Nothing overlaps: the rail, the texts and the strips.

    local boxes = { rail, a, R.span(ns, P, f, "percent"),
        { l = at.x, r = at.x + at.W, t = at.top, b = at.top + at.H, what = "cast" },
        { l = f.pg.x, r = f.pg.x + f.pg.W, t = f.pg.y, b = f.pg.y + f.pg.P, what = "power" } }
    local hits = {}
    for i = 1, #boxes do
        for j = i + 1, #boxes do
            local p, q = boxes[i], boxes[j]
            if p and q and R.overlaps(p, q) then hits[#hits + 1] = (p.what or "amount") .. "/" .. (q.what or "?") end
        end
    end
    T.eq(table.concat(hits, ", "), "", "nothing overlaps")

    -- The mover's box covers the rail above and the row below; the click area is the health.

    T.truthy(g.head >= -rail.t, "the head room covers the rail: " .. g.head)
    T.eq(g.frameH, g.foot, "the frame reaches the strips' foot")
    T.eq(g.total, g.H, "clicks stay on the health")

    -- Buffs above clear the rail; debuffs below clear the strips.

    T.truthy(P.Set("auras.buffSpot", "above"))
    T.truthy(P.Set("auras.debuffSpot", "below"))
    local PA, G = ns.PlayerAuras, ns.Style.AURA.gap
    local set = PA.Set()
    local _, _, _, _, by = set.buff:GetPoint(1)
    T.truthy(stub.Plain(by) >= ns.Geometry.Px(f.frame, -rail.t) + G - 1e-6, "the buff row above the rail")
    local reach = 0
    for _, part in ipairs(P.Production.Parts() or {}) do
        local r = part.Reach and part.Reach()
        if r then reach = math.max(reach, r) end
    end
    T.truthy(reach >= g.foot, "the parts reach the strips' foot: " .. reach)
    T.truthy(set.plan.debuff.top >= ns.Geometry.Px(f.frame, reach), "the debuff row under the strips")
    T.eq(#stub.errors, 0)
end)
