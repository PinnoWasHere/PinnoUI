-- Raid R3 round 3 (docs/tasks/raid-r3.yaml corrections.round3): a size switch lays out again
-- when a setting drawn by whether the player set it is set on only one of the two sizes.
local stub = require("stub")
local P = require("party_world")
local W = require("raid_world")

local function roster(n)
    stub.groupSize = n
    stub.FireEvent("GROUP_ROSTER_UPDATE")
end

local function cue(ns, tile)
    local d = ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set().dispel
    return d and d.look and d.look.tint
end

for _, n in ipairs({ 11, 21 }) do
    local from, to = n == 11 and 10 or 20, n == 11 and 20 or 40

    T.test("raid R3 round 3: member " .. n .. " joining takes an explicit highlight color on every tile", function()
        local _, ns = W.Load({ raid = n - 1 })
        roster(n - 1)
        stub.RunTimers()
        local R = ns.Raid
        for _, size in ipairs({ from, to }) do R.Set("dispelTint.on", true, size) end
        R.Set("name.alpha", 0.5, to)
        R.Set("dispelTint.color", R.DEFAULTS["dispelTint.color"], to)
        local u = "raid" .. n
        stub.units[u] = P.Member("Raider" .. n, "MAGE", 90)
        stub.raidOrder[n] = { unit = u, group = math.floor((n - 1) / 5) + 1 }
        roster(n)
        stub.RunTimers()
        local want = ns.Style.ToHex(R.DEFAULTS["dispelTint.color"])
        for i = 1, n do
            local tint = cue(ns, R.Tile(i))
            T.truthy(tint, "tile " .. i .. " has the highlight")
            T.eq(ns.Style.ToHex(tint.colors.Curse), want, "tile " .. i .. "'s Curse highlight")
        end
        T.eq(R.Tile(1).Store()["name.alpha"], 0.5, "the tiles draw Raid " .. to .. "'s settings")
        stub.groupSize = nil
        W.Clean()
    end)
end
