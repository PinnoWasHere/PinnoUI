local stub = require("stub")
local H = require("pu_harness")
local W = require("raid_world")

-- The raid's cost with forty members. Counted in lines of the plugin's Lua, so the numbers
-- are the same on every PC. Each cost is the run with PenUltimate UI's raid on minus the same run with
-- it off, so only the raid's own work counts. Switching waits for a fight, so it runs outside one. Fails when:
--   * a raid frame runs an OnUpdate while nothing happens, alone or in a fight;
--   * one health event per member, a roster update, two members trading groups or a power
--     wave grows past BUDGET;
--   * a raid tile handles its health event with more work than a party tile does.
-- After a real speed-up, lower the budgets.
-- The fake headers list again on each roster update, as Forever's do. Measured 2026-12-15 after
-- round one: health 27240, power 17480, roster 281750, members 2 and 40 trading groups 377675;
-- budgets about a fifth over.
local BUDGET = { health = 33000, power = 21000, roster = 400000, swap = 500000 }
-- The size switch: a roster update that crosses ten or twenty while the two sizes' settings
-- differ. It is rare, once per crossing, and waits for a fight's end (owner, 2026-12-15).
-- Measured 2026-12-15 after round two, member 21 joining with widths and the grid, text and
-- look all different: 728502. Measured 2026-12-28 on the 104 x 36 tile, whose outlines have half as many rows again, with
-- slanted predictions: 889869; budget about a tenth over.
BUDGET.switch = 980000
-- A raid tile draws less than a party tile, so it may not cost more.
local PER_TILE_SHARE = 1

-- Lines of the plugin's own files that fn runs. The fake client's event dispatch
-- grows with every registered frame, which the real client does in C, so it is left out.
local function counted(fn)
    local compiler = rawget(_G, "jit")
    if compiler then
        compiler.off()
        compiler.flush()
    end
    local lines, ours = 0, {}
    debug.sethook(function()
        local src = debug.getinfo(2, "S").source
        local mine = ours[src]
        if mine == nil then
            mine = H.IsPluginFile(src) == true
            ours[src] = mine
        end
        if mine then lines = lines + 1 end
    end, "l")
    fn()
    debug.sethook()
    if compiler then compiler.on() end
    return lines
end

local function wave(units, event, field)
    return function()
        for _, u in ipairs(units) do
            local m = stub.units[u]
            if field == "health" then m.health = m.health - 1 else m.mana = m.mana - 1 end
            stub.FireEvent(event, u, field == "power" and "MANA" or nil)
        end
    end
end

-- The cost of fn with the switch on minus with it off.
local function delta(ns, switch, fn)
    local on = counted(fn)
    ns.Daylight.SetOwn(switch, false)
    local off = counted(fn)
    ns.Daylight.SetOwn(switch, true)
    return on - off
end

local function raidUnits(n)
    local list = {}
    for i = 1, n do list[i] = "raid" .. i end
    return list
end

local function settle()
    stub.UnitWatch()
    for _ = 1, 3 do
        stub.RunTimers()
        stub.RunTickers()
    end
end

T.test("raid R1 lag: no idle OnUpdate of the raid's with forty members, alone or in a fight", function()
    local _, ns = W.Load({ raid = 40 })
    T.truthy(ns.Raid.StoodIn(), ns.Raid.Why())
    T.eq(ns.Raid.Tile(40).unit, "raid40")
    for _, scene in ipairs({ "raid", "fight" }) do
        if scene == "fight" then stub.EnterCombat() end
        settle()
        local over = {}
        for _, d in ipairs(H.OnUpdateFrames()) do
            if d.ours then over[#over + 1] = d.src .. ":" .. d.line end
        end
        T.eq(table.concat(over, ", "), "", scene .. ": per-frame work while nothing happens")
    end
    local fast = {}
    for _, t in ipairs(stub.tickers) do
        local src = debug.getinfo(t.fn, "S").source
        if not t.cancelled and t.interval < 0.1 and H.IsPluginFile(src) then fast[#fast + 1] = src end
    end
    T.eq(table.concat(fast, ", "), "", "tickers faster than the fade")
    stub.LeaveCombat()
    W.Clean()
end)

T.test("raid R1 lag: forty members' health, power and roster events stay inside the budget", function()
    local _, ns = W.Load({ raid = 40 })
    settle()
    local units = raidUnits(40)
    local health = delta(ns, "raid.enabled", wave(units, "UNIT_HEALTH", "health"))
    local power = delta(ns, "raid.enabled", wave(units, "UNIT_POWER_FREQUENT", "power"))
    local roster = delta(ns, "raid.enabled", function() stub.FireEvent("GROUP_ROSTER_UPDATE") end)
    -- Members 2 and 40 trade groups, and back on the run with the raid off.
    local swap = delta(ns, "raid.enabled", function() W.SwapGroups(2, 40) end)
    print(("raid R1 lag: 40 health %d, 40 power %d, roster %d, swap 2 and 40 %d plugin lines")
        :format(health, power, roster, swap))
    T.truthy(health > 0 and power > 0 and roster > 0 and swap > 0, "the measure sees the raid's work")
    T.truthy(health <= BUDGET.health, ("health %d over %d"):format(health, BUDGET.health))
    T.truthy(power <= BUDGET.power, ("power %d over %d"):format(power, BUDGET.power))
    T.truthy(roster <= BUDGET.roster, ("roster %d over %d"):format(roster, BUDGET.roster))
    T.truthy(swap <= BUDGET.swap, ("swap %d over %d"):format(swap, BUDGET.swap))
    W.Clean()
end)

T.test("raid R1 lag: a raid tile's health event costs no more than a party tile's", function()
    local _, ns = W.Load({ on = false, party = true })
    settle()
    local party = delta(ns, "party.enabled", wave({ "party1", "party2" }, "UNIT_HEALTH", "health")) / 2
    W.Clean()
    local _, ns2 = W.Load({ raid = 40 })
    settle()
    local raid = delta(ns2, "raid.enabled", wave(raidUnits(40), "UNIT_HEALTH", "health")) / 40
    print(("raid R1 lag: per tile health, party %d, raid %d plugin lines"):format(party, raid))
    T.truthy(party > 0)
    T.truthy(raid <= party * PER_TILE_SHARE, ("raid tile %d over party tile %d"):format(raid, party))
    W.Clean()
end)

-- The two sizes' settings for each case, set on from and to before the raid crosses.
local SWITCH = {
    { "equal sets", function() end },
    { "rim color", function(R, _, to) R.Set("rim.color", { 0.9, 0.1, 0.1 }, to) end },
    { "widths 60 to 110", function(R, from, to)
        R.Set("width", 60, from)
        R.Set("width", 110, to)
    end },
    { "everything mixed", function(R, from, to)
        R.Set("width", 60, from)
        R.Set("width", 110, to)
        R.Set("height", 40, to)
        R.Set("spacing", 6, to)
        R.Set("groups", 6, to)
        R.Set("growV", "up", to)
        R.Set("rim.color", { 0.9, 0.1, 0.1 }, to)
        R.Set("name.size", 14, to)
        R.Set("fill.alpha", 0.5, to)
    end },
}

local function crossing(n, case)
    local P = require("party_world")
    local function roster(count)
        stub.groupSize = count
        stub.FireEvent("GROUP_ROSTER_UPDATE")
    end
    local function join()
        local u = "raid" .. n
        stub.units[u] = P.Member("Raider" .. n, "MAGE", 90)
        stub.raidOrder[n] = { unit = u, group = math.floor((n - 1) / 5) + 1 }
        roster(n)
    end
    local function leave()
        stub.units["raid" .. n] = nil
        stub.raidOrder[n] = nil
        roster(n - 1)
    end
    local _, ns = W.Load({ raid = n - 1 })
    roster(n - 1)
    stub.RunTimers()
    case[2](ns.Raid, n == 11 and 10 or 20, n == 11 and 20 or 40)
    stub.RunTimers()
    local on = counted(join)
    leave()
    ns.Daylight.SetOwn("raid.enabled", false)
    local off = counted(join)
    leave()
    stub.groupSize = nil
    W.Clean()
    return on - off
end

for _, n in ipairs({ 11, 21 }) do
    T.test("raid R1 lag: member " .. n .. " crossing a raid size stays inside the roster or size-switch budget", function()
        for i, case in ipairs(SWITCH) do
            local cost = crossing(n, case)
            local budget, name = i == 1 and BUDGET.roster or BUDGET.switch, i == 1 and "roster" or "switch"
            print(("raid R1 lag: member %d crossing, %s: %d plugin lines (%s budget %d)")
                :format(n, case[1], cost, name, budget))
            T.truthy(cost > 0, "the measure sees the raid's work")
            T.truthy(cost <= budget, ("member %d, %s: %d over %d"):format(n, case[1], cost, budget))
        end
    end)
end
