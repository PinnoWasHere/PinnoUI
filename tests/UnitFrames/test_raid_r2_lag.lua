local stub = require("stub")
local H = require("pu_harness")
local W = require("raid_world")

-- R2's layers on forty members, counted in plugin Lua lines as test_raid_r1_lag counts them:
-- the raid on minus the raid off. Every R2 layer is on, aura rows included, and the R1
-- budgets still hold. The shared range ticker reads forty members in one tick.
local BUDGET = { health = 33000, power = 21000, roster = 400000, swap = 500000 }
-- One range tick over forty members. Measured 2026-12-15 at 12182; about a fifth over.
local RANGE = 14600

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

local function delta(ns, fn)
    local on = counted(fn)
    ns.Daylight.SetOwn("raid.enabled", false)
    local off = counted(fn)
    ns.Daylight.SetOwn("raid.enabled", true)
    return on - off
end

local function settle()
    stub.UnitWatch()
    for _ = 1, 3 do
        stub.RunTimers()
        stub.RunTickers()
    end
end

-- Only the shared range ticker's lines: other modules' tickers run on the same clock.
local function rangeTick()
    for _, t in ipairs(stub.tickers) do
        local src = debug.getinfo(t.fn, "S").source
        if not t.cancelled and src:find("UnitFrames/Player.lua", 1, true) and H.IsPluginFile(src) then t.fn() end
    end
end

T.test("raid R2 lag: forty members with every R2 layer on stay inside the R1 budgets", function()
    -- Every prediction channel: the client's calculator, your heals split from the others', heal absorbs.
    local DUI, ns = W.Load({ raid = 40 })
    stub.HealCalc()
    DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
    DUI:Set("UnitFrames", "colors.healAbsorbs", true)
    DUI:Set("UnitFrames", "range.enabled", true)
    local R = ns.Raid
    R.Set("buff.count", 2)
    R.Set("debuff.count", 2)
    R.Set("dispelTint.on", true)
    for i = 1, 40 do
        local m = stub.units["raid" .. i]
        m.incoming, m.incomingMine, m.absorbs, m.healAbsorbs = 20, 8, 10, 5
        stub.FireEvent("UNIT_HEAL_PREDICTION", "raid" .. i)
    end
    settle()
    T.truthy(ns.PlayerAuras.For(R.Tile(40).key, "raid40", "party").Set().debuff, "rows on")
    T.truthy(R.Tile(2).Frame().predict.calc, "the client's calculator")
    -- raid3 dies in the health wave.
    local health = delta(ns, function()
        for i = 1, 40 do
            local u = "raid" .. i
            local m = stub.units[u]
            m.health = m.health - 1
            if i == 3 then m.dead = true end
            stub.FireEvent("UNIT_HEALTH", u)
        end
    end)
    T.eq(stub.Text(R.Tile(3).Frame().text.percent), ns.Daylight.Text("DEAD"), "raid3 died in the wave")
    local power = delta(ns, function()
        for i = 1, 40 do
            local u = "raid" .. i
            stub.units[u].mana = stub.units[u].mana - 1
            stub.FireEvent("UNIT_POWER_FREQUENT", u, "MANA")
        end
    end)
    local roster = delta(ns, function() stub.FireEvent("GROUP_ROSTER_UPDATE") end)
    -- The swap moves the dead, the ghost and the offline member between tiles.
    stub.units.raid39.dead, stub.units.raid5.ghost, stub.units.raid37.offline = true, true, true
    for _, u in ipairs({ "raid39", "raid5", "raid37" }) do stub.FireEvent("UNIT_HEALTH", u) end
    settle()
    T.eq(stub.Text(R.Tile(37).Frame().text.percent), ns.Daylight.Text("OFFLINE"), "raid37 offline")
    local swap = delta(ns, function() W.SwapGroups(2, 40) end)
    stub.units.raid7.inRange = false
    local range = counted(rangeTick)
    print(("raid R2 lag: 40 health %d, power %d, roster %d, swap %d, range tick %d plugin lines")
        :format(health, power, roster, swap, range))
    T.truthy(health <= BUDGET.health, ("health %d over %d"):format(health, BUDGET.health))
    T.truthy(power <= BUDGET.power, ("power %d over %d"):format(power, BUDGET.power))
    T.truthy(roster <= BUDGET.roster, ("roster %d over %d"):format(roster, BUDGET.roster))
    T.truthy(swap <= BUDGET.swap, ("swap %d over %d"):format(swap, BUDGET.swap))
    T.truthy(range > 0 and range <= RANGE, ("range tick %d over %d"):format(range, RANGE))
    T.near(stub.Plain(R.Tile(7).Frame().frame:GetAlpha()), 0.45, 1e-6, "the shared tick faded raid7")
    W.Clean()
end)

T.test("raid R2 lag: no per-frame range work, and the shared ticker stops with the raid", function()
    local _, ns = W.Load({ raid = 40 })
    settle()
    local over, ours = {}, 0
    for _, d in ipairs(H.OnUpdateFrames()) do
        if d.ours then over[#over + 1] = d.src .. ":" .. d.line end
    end
    T.eq(table.concat(over, ", "), "", "per-frame work")
    for _, t in ipairs(stub.tickers) do
        if not t.cancelled and H.IsPluginFile(debug.getinfo(t.fn, "S").source) then ours = ours + 1 end
    end
    T.truthy(ours >= 1, "one shared range ticker runs")
    ns.Daylight.SetOwn("raid.enabled", false)
    settle()
    local left = 0
    for _, t in ipairs(stub.tickers) do
        if not t.cancelled and H.IsPluginFile(debug.getinfo(t.fn, "S").source) then left = left + 1 end
    end
    T.eq(left, ours - 1, "the range ticker ended with the last tile")
    W.Clean()
end)
