local stub = require("stub")
local H = require("pu_harness")
local W = require("plates_world")
require("former_look").Use()

-- What drawing the enemy nameplates may cost (docs/tasks/p2-plates.yaml "Fix pass 1 design", finding A1).

local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

-- Lines of the plugin's own files fn runs, and the set of Plates.lua lines it ran.
local function counted(fn)
    local compiler = rawget(_G, "jit")
    if compiler then
        compiler.off()
        compiler.flush()
    end
    local lines, ours, plates = 0, {}, {}
    debug.sethook(function(_, line)
        local src = debug.getinfo(2, "S").source
        local mine = ours[src]
        if mine == nil then
            mine = H.IsPluginFile(src) == true
            ours[src] = mine
        end
        if mine then
            lines = lines + 1
            if src:find("Plates%.lua$") and not src:find("Workspace") then plates[line] = true end
        end
    end, "l")
    fn()
    debug.sethook()
    if compiler then compiler.on() end
    return lines, plates
end

-- Plates.lua's lines that build a table or a closure (a function expression; a one-line
-- named function's body runs on its own line).
local CLOSURE_AFTER = { ["="] = true, ["("] = true, [","] = true, ["return"] = true, ["{"] = true }
local function buildingLines()
    local A = require("lua_ast")
    local src = H.read(stub.PLUGIN_DIR .. "Nameplates/Plates.lua")
    local out, prev = {}, nil
    for _, t in ipairs(A.tokens(src)) do
        if t.v == "{" or (t.v == "function" and prev and CLOSURE_AFTER[prev.v]) then out[t.line] = true end
        prev = t
    end
    return out
end

-- Lines of PenUltimate UI's Lua, the same on every PC. Measured 2026-12-16 on the redesign fix pass
-- (each draw first asks every region it calls IsForbidden): cold build over 24 plates 381193;
-- 24 plates arriving 2248152 (Daylight UI paints a new plate four times as it fills it in, and
-- the rail's housings are built on the first paints); 24 target switches 2463093 to 2610183 by
-- the order plates are visited (the old and new target redraw on their flag, their layout and
-- Daylight UI's recheck of the target); 24 threat changes 52792. Fix pass 4 asks IsForbidden
-- of every region of the three housings too (about 130 on a ranked plate) on each draw: threat
-- changes 69593, the rest within their budgets.
-- Budgets about a fifth over the most seen; after a real speed-up, lower them.
-- threat rose from 84000 with the two settings sets and the ghost (first look, 2026-12-16).
-- cold rose from 460000: main measured 458950, and the portraits' housing masks (a tail, the
-- corner lay, retryable mask bookkeeping; p3-portraits, 2026-12-17) add about 1400 lines. Review
-- 5 added 1892 more (461546 to 463438, Codex review 6): Render's mask reconcile (h.unworn) 1104
-- and the module switch predicates (ns.ModuleOn) 788. Layout's and Media's secret tests add none.
-- threat rose from 90000 with the level's color by difficulty (2026-12-24): 85769 to 90351.
-- threat rose from 102000 with the shade of damage over time drawn to the slant, its three regions held and asked
-- (2026-12-28): 99772 to 103325.
-- threat rose from 107000 with a ranked unit's crest in a box of its own, 19 of the 24 plates (2026-12-29): 106824 to 110032.
-- threat rose from 111500 with every color read asking the color preset (2026-12-30): 110928 to 115298.
-- threat rose from 117500 with the skull for a hidden level and the stacking box (2026-12-31): 115298 to 118028.
-- threat rose from 120400 with each draw asking for a cast bar (2026-12-31): 120380 to 120572.
-- arrive rose from 2700000 with the enemy's buffs and big defensive on paper tags too, twenty more icons a plate, which the game gets
-- 40 a frame (2026-12-31): 3240504.
local BUDGET = { cold = 464500, arrive = 3400000, target = 3150000, threat = 121400 }

-- A rogue has Daylight UI's nameplate combo row; with PenUltimate UI's look on it off, the budgets
-- are the same.

for _, class in ipairs({ "MAGE", "ROGUE" }) do
T.test("fix1 A1: cold build, dense arrival, target switching and threat churn within budget (" .. class .. ")", function()
    local _, ns = W.load({ on = false, class = class })
    local ranks = { "normal", "elite", "rare", "rareelite", "worldboss" }
    for i = 1, 24 do W.show("nameplate" .. i, W.mob("Mob " .. i, { classification = ranks[i % #ranks + 1] })) end
    local cold = counted(function() W.switch(ns, true) end)
    local n = 0
    for _, s in pairs(ns.Plates.States()) do if s.on then n = n + 1 end end
    T.eq(n, 24, "every plate skinned")
    local arrive = counted(function()
        for i = 25, 48 do W.show("nameplate" .. i, W.mob("Late " .. i)) end
    end)
    local stats = ns.Plates.Stats
    local draws = stats.draws

    -- The plates drawn on each switch: only the ones Daylight UI touched (the old and the new
    -- target, with default sizing), each a few times (target flag, layout, recheck).

    local paintNow, widest = ns.Render.PlatePaint, 0
    local drawn = {}
    ns.Render.PlatePaint = function(t, o)
        drawn[t] = true
        return paintNow(t, o)
    end
    local target, warm = counted(function()
        for i = 1, 24 do
            for t in pairs(drawn) do drawn[t] = nil end
            W.target("nameplate" .. i)
            local n = 0
            for _ in pairs(drawn) do n = n + 1 end
            widest = math.max(widest, n)
        end
    end)
    ns.Render.PlatePaint = paintNow
    T.truthy(widest <= 2, "a target switch draws at most two plates (" .. widest .. ")")
    T.truthy(stats.draws - draws <= 6 * 24, "draws on 24 switches (" .. (stats.draws - draws) .. ")")
    local threat, warm2 = counted(function()
        for i = 1, 24 do
            local p = stub.nameplates.Manager.byUnit["nameplate" .. i]
            p.threatNow = (i % 2 == 0) and { 0.92, 0.2, 0.18 } or nil
            stub.nameplates.Plate.Painted(p)
        end
    end)
    print(string.format("    plates: cold %d, arrive %d, target %d, threat %d lines", cold, arrive, target, threat))
    for what, v in pairs({ cold = cold, arrive = arrive, target = target, threat = threat }) do
        T.truthy(v <= BUDGET[what], what .. " " .. v .. " within " .. BUDGET[what])
    end
    local building, bad = buildingLines(), {}
    for _, set in ipairs({ warm, warm2 }) do
        for line in pairs(set) do if building[line] then bad[#bad + 1] = line end end
    end
    table.sort(bad)
    T.eq(table.concat(bad, ", "), "", "Plates.lua lines run in a warm draw that build a table or closure")
    noErrors()
end)
end
