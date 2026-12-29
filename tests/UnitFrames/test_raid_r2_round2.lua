local stub = require("stub")
local RW = require("raid_world")
local PW = require("party_world")

-- Codex's round-two finding on R2 (docs/tasks/raid-r2.yaml corrections.round2).

local function ink(ns, fs)
    local r, g, b = fs:GetTextColor()
    return ns.Style.ToHex({ stub.Plain(r), stub.Plain(g), stub.Plain(b) })
end

-- The pin marks every percent secret. These tests read a plain one.
local function plainPercent(member)
    local read = UnitHealthPercent
    stub.onReset[#stub.onReset + 1] = function() _G.UnitHealthPercent = read end
    _G.UnitHealthPercent = function(u, ...)
        if stub.units[u] == member then return member.pct end
        return read(u, ...)
    end
end

local EVENT = { offline = "UNIT_CONNECTION", dead = "UNIT_HEALTH", ghost = "UNIT_HEALTH" }

-- A member's state comes and goes while their class is hidden. The repaint on the first
-- health event after it ends finds the class again and the percent its ink at 96%: want, or
-- want(class).
local function recover(ns, fs, unit, member, wanted)
    for _, class in ipairs({ "ROGUE", "MAGE", "PRIEST" }) do
        local want = type(wanted) == "function" and wanted(class) or wanted
        for _, state in ipairs({ "offline", "dead", "ghost" }) do
            local label = ("%s %s on %s"):format(class, state, unit)
            member.class, member.classHidden = class, false
            stub.FireEvent("GROUP_ROSTER_UPDATE")
            stub.FireEvent("UNIT_HEALTH", unit)
            T.eq(ink(ns, fs), want, label .. ": ink at 96% before")
            member[state], member.classHidden = true, true
            stub.FireEvent(EVENT[state], unit)
            -- A full repaint while the class is hidden finds no bright class.
            stub.FireEvent("GROUP_ROSTER_UPDATE")
            member[state], member.classHidden = false, false
            stub.FireEvent("UNIT_HEALTH", unit)
            T.eq(stub.Text(fs), "96%", label .. ": the percent is back")
            T.eq(ink(ns, fs), want, label .. ": ink on the first health event after")
        end
    end
end

-- A Solid percent keeps its own ink through the same states.
T.test("raid R2 round 2: a raid tile's percent keeps its own ink when a state ends", function()
    local _, ns = RW.Load({ raid = 5 })
    T.eq(ns.Raid.Settings()["percent.source"], "custom", "a Solid percent")
    local tile = ns.Raid.Tile(2)
    local member = stub.units[tile.unit]
    member.pct, member.health = 96, 960
    plainPercent(member)
    recover(ns, tile.Frame().text.percent, tile.unit, member, ns.Style.ToHex(ns.Style.RAID.percent.ink))
    RW.Clean()
end)

-- Class (dark), an option (docs/tasks/text-classdark.yaml), finds the class again too.
T.test("raid R2 round 2: a raid tile's Class (dark) percent takes its class back when a state ends", function()
    local _, ns = RW.Load({ raid = 5 })
    local S = ns.Style
    T.truthy(ns.Raid.Set("percent.source", "classdark"))
    local tile = ns.Raid.Tile(2)
    local member = stub.units[tile.unit]
    member.pct, member.health = 96, 960
    plainPercent(member)
    recover(ns, tile.Frame().text.percent, tile.unit, member, function(class)
        return S.ToHex(S.DarkInk(S.M028.classes[class][2], S.TEXT_DARK.darkness))
    end)
    RW.Clean()
end)

T.test("raid R2 round 2: a party tile's percent keeps its own ink when a state ends", function()
    local _, ns = PW.Load()
    T.eq(ns.Party.Settings()["percent.source"], "custom", "a Solid percent")
    local member = PW.Member("Quickblade", "ROGUE", 96)
    stub.units.party1 = member
    plainPercent(member)
    stub.FireEvent("GROUP_ROSTER_UPDATE")
    recover(ns, ns.Party.Tile(1).Frame().text.percent, "party1", member, ns.Style.ToHex(ns.Style.PARTY.percent.ink))
    PW.Clean()
end)
