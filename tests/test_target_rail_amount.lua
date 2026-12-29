local A = require("target_amount")

-- The Target's amount against its rails at every width (target_amount.lua): normal, elite.

for _, c in ipairs({ "normal", "elite" }) do
    for _, align in ipairs({ "RIGHT", "LEFT" }) do
        T.test(("target rail amount: %s, amount %s: both rails as set at every width, alive, revived, on a secret or the widest maximum")
            :format(c, align), function()
            local bad = {}
            A.sweep(c, align, bad)
            T.eq(table.concat(bad, "\n"), "")
        end)
    end
end

local stub = require("stub")
local W = require("target_world")
local clip = require("chat_clip")
local Face = require("rail_face")
local mob, load, retarget = W.mob, W.load, W.retarget
local rect, unit, faults, secretMob, SECRET = A.rect, A.unit, A.faults, A.secretMob, A.SECRET

-- The reviewer's two cases at the three UI scales, at the default width.
for _, scale in ipairs({ 1, 0.64, 0.5333 }) do
    T.test(("target rail amount: at UI scale %s a revived Rare Elite stays clear of the rails; a secret maximum draws"):format(scale),
        function()
        local u0 = mob({ classification = "rareelite", dead = true, health = 0 })
        local _, ns = load({ target = u0, before = function() stub.SetScreen(5120, 1440, scale) end })
        local inst = ns.Player.Target
        retarget(u0)
        inst.Set("showAmount", true)
        local f = inst.Frame()
        local bad = {}
        stub.units.target.dead, stub.units.target.health = nil, 64
        stub.FireEvent("UNIT_HEALTH", "target")
        T.truthy(f.text.amount:IsShown(), "revived: the amount shows")
        faults(ns, f, scale .. " revived", bad)
        T.eq(table.concat(bad, "\n"), "")

        -- The secret maximum reserves nine digits; the name rail keeps its widest and may meet it (D14 U4).

        retarget(mob({ classification = "rareelite" }))
        retarget(secretMob("rareelite"))
        T.truthy(f.text.amount:IsShown() and f.rail.frame:IsShown() and f.rankRail.frame:IsShown(), "all drawn")

        -- Both rails' faces on whole physical px.

        local frac = {}
        local u = unit(ns, f)
        local body = rect(f.health)
        for _, it in ipairs({ { f.rail, "name" }, { f.rankRail, "rank" } }) do
            if it[1].frame:IsShown() then
                local r = Face.rect(ns, f, it[1])
                for _, x in ipairs({ r.l, r.r }) do
                    local p = (x - body.l) / u
                    if math.abs(p - math.floor(p + 0.5)) > 1e-3 then frac[#frac + 1] = ("%s rail edge at %.3f px"):format(it[2], p) end
                end
            end
        end
        T.eq(table.concat(frac, "\n"), "", "whole px")
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

-- A health event or a new target never lays the rails out again for the amount: the box is fixed.
T.test("target rail amount: health events and a new maximum leave the rails where they are", function()
    local u0 = mob({ classification = "rareelite" })
    local _, ns = load({ target = u0 })
    local inst = ns.Player.Target
    retarget(u0)
    inst.Set("showAmount", true)
    local f = inst.Frame()
    local before = rect(f.rankRail.frame)
    local laid = 0
    local real = ns.Render.IdentityRailPaint
    ns.Render.IdentityRailPaint = function(...) laid = laid + 1 return real(...) end
    for _, step in ipairs({
        function() stub.units.target.health = 10 end,
        function() stub.units.target.maxHealth = 88888888 end,
        function() stub.units.target.maxHealth = stub.Secret(SECRET) end,
        function() stub.units.target.dead, stub.units.target.health = true, 0 end,
        function() stub.units.target.dead, stub.units.target.health = nil, 50 end,
    }) do
        step()
        stub.FireEvent("UNIT_HEALTH", "target")
        stub.FireEvent("UNIT_MAXHEALTH", "target")
    end
    ns.Render.IdentityRailPaint = real
    T.eq(laid, 0, "no rail paint on a health event")
    local after = rect(f.rankRail.frame)
    T.truthy(math.abs(after.l - before.l) < 1e-9, "the rank rail stays")
    T.eq(table.concat(stub.errors, "\n"), "")
end)
