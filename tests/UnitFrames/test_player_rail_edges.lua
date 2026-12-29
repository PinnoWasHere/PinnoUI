local stub = require("stub")
local R = require("rail_profiles")

-- The identity rail at its edges (docs/tasks/p1-player-rail.yaml, Codex check three): turned on
-- or off in a fight, a displaced amount against the body's edges, and the amount's reserved
-- width under secret health. At 5120 x 1440 and UI scale 0.64 one unit is 1.2 px.

-- The amount's offset up that puts it on the rail's rows, from its place on the bar.
local RAISED = 38 / 1.2

local function rename(name)
    stub.units.player.name = name
    stub.FireEvent("UNIT_NAME_UPDATE", "player")
end

-- == In a fight ==

T.test("rail edges: turned off in a fight, the rail goes away with the floating texts back; a new name after it draws", function()
    local _, P, f = R.load()
    T.truthy(f.rail.frame:IsShown(), "the rail at the start")
    stub.EnterCombat()
    T.truthy(P.Set("rail.on", false))
    T.truthy(f.text.name:IsShown(), "the floating name back")
    T.falsy(f.rail.frame:IsShown(), "the rail away at once")
    T.eq(f.railBox, nil, "no rail box")
    T.eq(f.boxes.amount.shift or 0, 0, "the amount at its own place")
    rename("Pinnoagain")
    T.eq(stub.Text(f.text.name), "Pinnoagain", "the floating name follows")
    T.falsy(f.rail.frame:IsShown())
    T.eq(#stub.errors, 0, "no error in the fight")
    T.truthy(f.px.railH, "the rail's room waits for the fight's end")
    stub.LeaveCombat()
    T.eq(f.px.railH, nil, "after the fight: no rail room")
    T.truthy(f.px.head > 0, "the head room holds the floating name")
    T.eq(#stub.errors, 0)
end)

T.test("rail edges: turned on in a fight, the rail draws with the floating texts gone; its room follows after", function()
    local _, P, f = R.load()
    T.truthy(P.Set("rail.on", false))
    stub.EnterCombat()
    T.truthy(P.Set("rail.on", true))
    T.falsy(f.text.name:IsShown(), "no floating name")
    T.falsy(f.level:IsShown(), "no level text")
    T.truthy(f.rail.frame:IsShown(), "the rail draws at once")
    T.eq(stub.Text(f.rail.name), "Pinno")
    rename("Pinnoagain")
    T.eq(stub.Text(f.rail.name), "Pinnoagain", "the rail's name follows")
    T.eq(#stub.errors, 0, "no error in the fight")
    stub.LeaveCombat()
    T.truthy(f.px.railH and f.px.head >= -f.railBox.t, "after the fight: the head room holds the rail")
    T.eq(#stub.errors, 0)
end)

-- == The displaced amount against the body's edges ==

-- The amount's reserved span { l, r } with its shift, from its box and the reserved width.
local function reserved(f)
    local a, w = f.boxes.amount, f.amountReserve.w
    local l = a.align == "RIGHT" and a.x - w or a.x
    return l + (a.shift or 0), l + w + (a.shift or 0)
end

T.test("rail edges: a displaced amount never leaves the body; the rail draws as set beside or over it", function()
    for _, flip in ipairs({ true, false }) do
        local what = flip and "flipped, LEFT" or "unflipped, RIGHT"
        local _, P, f = R.load({ unit = { health = stub.Secret(2624), maxHealth = stub.Secret(3200), pct = stub.Secret(82) } })
        if not flip then T.truthy(P.Set("rail.flip", false)) end
        T.truthy(P.Set("w", 175))
        T.truthy(P.Set("amount.align", flip and "LEFT" or "RIGHT"))
        T.truthy(P.Set("amount.y", RAISED))
        stub.FireEvent("UNIT_HEALTH", "player")
        local W = f.px.W
        T.eq(W, 210, what .. ": a 210 px body")
        local l, r = reserved(f)
        if (f.boxes.amount.shift or 0) ~= 0 then
            T.truthy(l >= -1e-6 and r <= W + 1e-6, what .. ": a moved amount stays inside the body: " .. l .. ".." .. r)
        end
        T.truthy(f.rail.frame:IsShown(), what .. ": the rail draws")
        local clear = r + 8 <= f.railBox.l + 1e-6 or l - 8 >= f.railBox.r - 1e-6
        local edge = l < 1 or r > W - 1
        T.truthy(clear or edge, what .. ": clear of the rail, or pressed to the body's edge")
        T.eq(#stub.errors, 0, what)
        T.eq(stub.secretArgErrors or 0, 0, what .. ": no secret refused")
    end
end)

T.test("rail edges: the rail never hides for the amount's room", function()
    local ns, P, f = R.load({ unit = { health = stub.Secret(2624), maxHealth = stub.Secret(3200), pct = stub.Secret(82) } })
    T.truthy(P.Set("w", 175))
    T.truthy(P.Set("amount.align", "LEFT"))
    T.truthy(P.Set("amount.y", RAISED))
    stub.FireEvent("UNIT_HEALTH", "player")
    T.truthy(f.rail.frame:IsShown(), "drawn at 175")
    T.truthy(P.Set("w", 290))
    T.truthy(f.rail.frame:IsShown(), "back at 290")
    T.eq(R.collisions(ns, P, f), "", "nothing on the rail")
    T.eq(#stub.errors, 0)
end)

-- == The reserved width under secret health ==

T.test("rail edges: with secret health and a plain maximum, the amount reserves its form at that maximum", function()
    local ns, P, f = R.load({ unit = { health = stub.Secret(2624), maxHealth = 3200, pct = stub.Secret(82) } })
    T.truthy(P.Set("w", 175))
    T.truthy(P.Set("amount.align", "LEFT"))
    T.truthy(P.Set("amount.y", RAISED))
    stub.FireEvent("UNIT_HEALTH", "player")
    T.falsy(issecretvalue(UnitHealthMax("player")), "a plain maximum")
    T.eq(f.amountReserve, nil, "no stand-in reserve")
    local st = P.Settings()
    local real = ns.Render.TextWidth(f.measure, st["amount.font"], f.boxes.amount.px, st["amount.outline"],
        ns.Player.Number(3200))
    T.truthy(real < 60, "the form at 3200 is narrow: " .. real)
    T.truthy(f.rail.frame:IsShown(), "the rail draws beside it")
    local geo = f.railBox.geo
    T.truthy(geo.name.r - geo.name.l > 1, "its name box wider than the chrome")
    local l, r = f.boxes.amount.x + (f.boxes.amount.shift or 0), f.boxes.amount.x + (f.boxes.amount.shift or 0) + real
    T.truthy(l >= 0, "the amount never moves past the body's left end")
    T.truthy(r + 8 <= f.railBox.l + 1e-6, "clear of the rail")
    T.eq(stub.secretArgErrors or 0, 0, "no secret refused")
    T.eq(#stub.errors, 0)
end)
