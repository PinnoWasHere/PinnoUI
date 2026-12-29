local stub = require("stub")
local W = require("secondary_world")
local TW = require("tot_world")

-- A size on the target of target's, focus's and pet's pages is stored and drawn as set (D14;
-- docs/tasks/bug-focus-power-page.yaml).

for _, name in ipairs({ "targettarget", "focus", "pet" }) do
    T.test("secondary sizes: each slider on " .. name .. "'s page stores its lowest and highest", function()
        local _, ns
        if name == "targettarget" then
            _, ns = TW.load({ on = true, target = TW.mob({}), tot = TW.ally({}) })
        else
            _, ns = W.load({ on = name, focus = W.mob({}), pet = W.beast() })
        end
        local inst = name == "targettarget" and ns.Player.TargetTarget or name == "focus" and ns.Player.Focus or ns.Player.Pet
        inst.Set("showPower", true)
        local seen = 0
        W.visit(ns, name, function(c)
            local o = c.o
            if type(o.min) ~= "number" or (o.disabled and o.disabled()) then return end
            for _, v in ipairs({ o.min, o.max }) do
                o.set(v)
                T.near(o.get(), v, 1e-6, o.label)
                seen = seen + 1
            end
            o.reset.run()
        end)
        T.truthy(seen > 40, "values set: " .. seen)

        inst.Set("powerHeight", 1 / ns.Player.REF)
        local f = inst.Frame()
        T.eq(f.pg.P, math.max(1, math.floor(f.pg.k / ns.Player.REF + 0.5)), "1 px is drawn as 1 px")
        T.eq(table.concat(stub.errors, "\n"), "")
    end)
end

T.test("secondary sizes: the Player's power height still starts at 1 on its own page", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local seen
    W.visit(ns, "player", function(c) if c.o.label == "Power height" then seen = c.o end end)
    T.eq(seen.min, 1)
end)
