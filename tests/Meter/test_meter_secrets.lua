local stub = require("stub")
local W = require("meter_world")
local Trap = require("secret_trap")
local T = rawget(_G, "T")

-- A fight as the client gives it: names, amounts, rates and overkill are secret, and any read of
-- one but handing it on is refused (secret_trap.lua).

local FILES = { "Meter/Meter.lua", "Meter/MeterDetails.lua", "Meter/MeterHover.lua", "Look/Panel.lua", "Daylight.lua", "Look/Render.lua",
    "Look/Style.lua", "Look/Layout.lua" }
local S = stub.Secret

local function rows()
    return { { rank = 1, name = S("Pinno-Silvermoon"), class = "MAGE", amount = S(1420000), perSecond = S(2000.4), isMine = true },
        { rank = 2, name = S("Kael"), class = "PRIEST", amount = S(1164000), perSecond = S(1500) } }
end

local function fight(fx)
    W.withDetailsData(fx)
    fx.sources = { { id = "s1", name = S("Pinno"), classFilename = "MAGE", totalAmount = S(1420000), guid = "g1" },
        { id = "s2", name = S("Kael"), classFilename = "PRIEST", totalAmount = S(1164000), guid = "g2" } }
    fx.spells = { s2 = { { name = S("Smite"), id = S(585), icon = S(135924), amount = S(600), rate = S(12.5), overkill = S(40) },
        { name = S("Melee"), amount = S(100) } } }
    fx.targets = {}
    fx.view.FightTitle = function() return S("Sadeas") end
end

-- Runs f(ns, fx) on a fight under the trap; every refusal fails it, one a guard swallowed too.
local function trapped(f)
    Trap.with(FILES, function()
        local ns, fx = W.load({ rows = rows() })
        fight(fx)
        ns.Meter.Apply()
        f(ns, fx)
    end)
    T.eq(table.concat(Trap.raised, "\n"), "", "secret reads")
end

T.test("secret trap: it refuses what the fake game lets through, and lets a secret be handed on", function()
    Trap.with({ "Meter/MeterDetails.lua" }, function()
        local ns = W.load({ rows = {} })
        T.falsy(pcall(ns.MeterDetails.Size, S("w")), "a secret used as a key")
    end)
    T.eq(#Trap.raised, 1)
end)

T.test("meter in a fight: every row, value and total is drawn with nothing secret read", function()
    for _, header in ipairs({ "totals", "readout", "band" }) do
        for _, numbers in ipairs({ "short", "full" }) do
            trapped(function(ns)
                for k, v in pairs({ headerStyle = header, numbers = numbers, showRate = true }) do ns.Meter.Set("main", k, v) end
                local r = ns.Meter.Panel("main").rows[2]
                T.eq(stub.Text(r.name), "2. Kael")
                T.truthy((stub.Text(r.value) or "") ~= "", "its value")
            end)
        end
    end
end)

T.test("meter details in a fight: spells, targets and death are drawn with nothing secret read", function()
    trapped(function(ns)
        W.clickRow(ns, 2)
        local w = ns.MeterDetails.Window()
        T.truthy(w and w.p.frame:IsShown(), "opened")
        T.eq(stub.Text(w.name), "Kael")
        local r = w.table.rows[1]
        T.eq(stub.Text(r.name), "Smite")
        for k = 1, 2 do T.truthy((stub.Text(r.cells[k]) or "") ~= "", "column " .. k) end
        T.truthy((stub.Text(r.cells[4]) or "") ~= "", "overkill")
        for tab = 3, 1, -1 do w.tabs.buttons[tab]:GetScript("OnClick")(w.tabs.buttons[tab]) end
        w.heads[2]:GetScript("OnClick")(w.heads[2])
        T.eq(stub.Text(w.table.rows[1].name), "Smite", "the game's order")
    end)
end)

T.test("meter hover in a fight: the breakdown is drawn with nothing secret read", function()
    trapped(function(ns)
        W.windowLeft(ns, 900)
        W.hoverRow(ns, 2)
        local p = ns.MeterHover.Panel()
        T.truthy(p and p.frame:IsShown(), "shown")
        T.eq(stub.Text(p.rows[1].name), "Smite")
    end)
end)
