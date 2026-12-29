local stub = require("stub")
local R = require("rail_profiles")
local load, PROFILES, SCALES, A0 = R.load, R.PROFILES, R.SCALES, R.A0
local apply, collisions = R.apply, R.collisions

-- The identity rail against profiles saved before it (docs/tasks/p1-player-rail.yaml; the
-- owner's ruling, Option A, 2026-12-13). With the rail off the floating name and the class label
-- stand as on commit a0eca4d, and the amount, the percent and the level at the present look's
-- places by the profile's own offsets. With it on, the floating name, the class label and the level text are not
-- drawn and their stored values wait. The amount against the rail: test_player_rail_amount.lua.

local REF = 1.2

local function round(v) return math.floor(v + 0.5) end

-- The rail-off layout of saved profile name on f, its record rec from a0eca4d.
local function railOff(ns, P, f, rec, name)
    local st, TV, k, W = P.Settings(), P.TEXT_V2, f.px.k, f.px.W
    local ascent, high = ns.Style.UNIT.ascent, 0
    local function at(t, what, x, align, base)
        local b = f.boxes[t]
        T.eq(b.align, align, name .. ": the " .. what .. "'s side")
        T.near(b.x, x + round((st[t .. ".x"] or 0) * k), 1e-6, name .. ": the " .. what .. " across")
        T.near(b.top + ascent * b.px, base - round((st[t .. ".y"] or 0) * k), 1e-6, name .. ": the " .. what .. "'s baseline")
        T.near(b.px, st[t .. ".size"] * k, 1e-6, name .. ": the " .. what .. "'s size")
    end
    local function span(t, inset, align)
        local px = round(inset * k / REF)
        return align == "RIGHT" and W - px or px, align
    end
    local ax, aa = span("amount", TV.amount.inset, st["amount.align"])
    at("amount", "amount", ax, aa, round(TV.amount.base * k / REF))
    local px, pa = span("percent", TV.percent.inset, "RIGHT")
    at("percent", "percent", px, pa, round(f.px.H / 2 + TV.percent.middle * k / REF))
    T.truthy(f.text.amount:IsShown() and f.text.percent:IsShown(), name .. ": both shown")

    -- The name and the class label as recorded; a name at the end stands as far in from it.

    local nx, na, ntop, npx, nshown = rec:match("^name=([^/]+)/(%u+)/([^/]+)/([^/]+)/(%l+)/")
    local nb = f.boxes.name
    if na == "RIGHT" then nx = W - round(TV.name.inset * k / REF) end
    T.near(nb.x, tonumber(nx), 1e-3, name .. ": the name across")
    T.eq(("%s/%s/%s/%s"):format(nb.align, R.r3(nb.top), R.r3(nb.px), tostring(f.text.name:IsShown())),
        ("%s/%s/%s/%s"):format(na, ntop, npx, nshown), name .. ": the name")
    local label = rec:match("classLabel=([^/]+/%u+/[^/]+/[^/]+)/")
    T.eq(f.boxes.classLabel and R.box(f, "classLabel") or nil, label, name .. ": the class label")
    T.eq(f.text.classLabel:IsShown(), st.showClassLabel == true, name .. ": and whether it shows")

    -- The level's baseline is on the foot of the pieces under the body; at size 0 it takes the amount's.

    local shown, lx = rec:match("level=(%l+)/([^/]+)/")
    local _, _, _, x, y = f.level:GetPoint(1)
    local size = st["level.size"] > 0 and st["level.size"] or st["amount.size"]
    T.eq(tostring(f.level:IsShown()) .. "/" .. R.r3(x), shown .. "/" .. lx, name .. ": the level")
    T.near(-y / ns.Geometry.Px(f.frame, 1) + ascent * size * k, f.px.foot - round((st["level.y"] or 0) * k), 0.01,
        name .. ": the level's baseline")

    -- The head room is the highest of the texts it covers.

    for t, on in pairs({ name = st.showName ~= false, amount = true, percent = true, classLabel = st.showClassLabel == true }) do
        if on then high = math.min(high, f.boxes[t].top) end
    end
    T.eq(f.px.head, math.ceil(-high - 1e-9), name .. ": the head room")
end

-- == The rail off ==

for _, scale in ipairs(SCALES) do
    T.test("rail profiles: with the rail off each saved profile lays out by its own offsets, UI scale " .. scale, function()
        local names = {}
        for name in pairs(PROFILES) do names[#names + 1] = name end
        table.sort(names)
        for _, name in ipairs(names) do
            local ns, P, f = load({ scale = scale })
            T.truthy(P.Set("rail.on", false))
            apply(P, PROFILES[name])
            railOff(ns, P, f, A0[scale .. "|" .. name], name)
            T.falsy(f.rail.frame:IsShown(), name .. ": no rail")
            T.eq(f.boxes.amount.shift, nil, name .. ": the amount never moved")
            T.eq(#stub.errors, 0, name)
            ns.Workspace.Close()
        end
    end)
end

T.test("rail profiles: the review's rail-off case keeps the class label hidden, as a0eca4d did", function()
    local ns, P, f = load()
    T.truthy(P.Set("rail.on", false))
    apply(P, PROFILES.reviewLabel)
    T.truthy(f.text.classLabel:IsShown(), "shown: the amount is on the bar")

    -- Raised to the class label's row, the amount at the start hides it.

    T.truthy(P.Set("amount.y", (P.TEXT_V2.amount.base + 10) / REF))
    T.falsy(f.text.classLabel:IsShown(), "hidden: it starts past the amount at the start")
    T.eq(R.box(f, "classLabel"), R.a0Box(A0["0.64|reviewLabel"], "classLabel"))
    T.eq(#stub.errors, 0)
    ns.Workspace.Close()
end)

T.test("rail profiles: a rail with no height draws nothing, reserves no room and leaves the old layout", function()
    local ns, P, f = load()
    T.truthy(P.Set("rail.height", 0))
    railOff(ns, P, f, A0["0.64|sparse"], "sparse")
    T.falsy(f.rail.frame:IsShown(), "the frame hidden")
    T.falsy(f.rail.level:IsShown() or f.rail.name:IsShown(), "no text")
    T.falsy(f.rail.divider and f.rail.divider:IsShown(), "no divider")
    T.eq(f.px.railH, nil, "no room reserved")
    T.eq(f.railBox, nil)
    P.Reset("rail.height")
    T.truthy(f.rail.frame:IsShown(), "back with its height")
    T.eq(#stub.errors, 0)
end)

T.test("rail profiles: Render draws nothing for a rail laid out with no height", function()
    local ns = load()
    local R, St = ns.Render, ns.Style
    local host = CreateFrame("Frame", nil, UIParent)
    local rail = R.IdentityRail(host, { id = "test:flat" })
    local v = St.IdentityRailValues({}, "", "DRUID")
    local IR = St.IDENTITY_RAIL
    local g = ns.Construct.IdentityRail({ k = 1, height = 0, cut = 6, level = IR.level, name = IR.name, nameW = 30,
        maxW = 178, divider = { x = 31, top = 5, bottom = 16, size = 1 } })
    local text = { on = true, font = IR.font, px = 15, outline = "", alpha = 1, ink = IR.ink }
    rail.level:SetText("60")
    rail.name:SetText("Pinno")
    R.IdentityRailPaint(rail, { g = g, scale = 1, housing = v.housing, divider = v.divider, level = text, name = text })
    T.falsy(rail.frame:IsShown(), "no frame")
    T.falsy(rail.level:IsShown() or rail.name:IsShown(), "no text")
    T.falsy(rail.divider and rail.divider:IsShown(), "no divider")
end)

-- == The rail on: it replaces the floating name, the class label and the level text ==

T.test("rail profiles: under the rail no profile draws the floating name, class label or level text; off, all return", function()
    local names = {}
    for name in pairs(PROFILES) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local ns, P, f = load()
        apply(P, PROFILES[name])
        T.falsy(f.text.name:IsShown(), name .. ": no floating name")
        T.falsy(f.text.classLabel:IsShown(), name .. ": no class label")
        T.falsy(f.level:IsShown(), name .. ": no level text")
        local st = ns.Layout.Peek("player")
        for k, v in pairs(PROFILES[name]) do T.eq(rawget(st, k), v, name .. ": " .. k .. " kept") end
        T.eq(collisions(ns, P, f), "", name .. ": nothing else on the rail")
        T.truthy(P.Set("rail.on", false))
        railOff(ns, P, f, A0["0.64|" .. name], name)
        ns.Workspace.Close()
    end
    T.eq(#stub.errors, 0)
end)
