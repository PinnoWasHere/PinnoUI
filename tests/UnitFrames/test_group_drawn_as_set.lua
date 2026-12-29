require("former_look").Use()
-- Party and Raid draw each size the player sets as set, overlapping the frame when it is larger
-- (docs/DECISIONS.md D14; docs/tasks/d14-group.yaml).
local W = require("party_world")
local RW = require("raid_world")

local function set(ns, tile)
    return ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
end

T.test("group D14: the Party dispel square and tint draw at their set size on the shortest member", function()
    local _, ns = W.Load()
    local P = ns.Party
    T.truthy(P.Set("height", P.SETTINGS.height.lo))
    T.truthy(P.Set("dispel.size", P.SETTINGS["dispel.size"].hi))
    T.truthy(P.Set("dispelTint.on", true))
    T.truthy(P.Set("dispelTint.size", P.SETTINGS["dispelTint.size"].hi))
    local d = set(ns, P.Tile(1)).dispel
    local f = P.Tile(1).Frame()
    local w, h = ns.Geometry.SizePx(d.square)
    T.near(w, P.SETTINGS["dispel.size"].hi, 1e-6, "square width")
    T.near(h, P.SETTINGS["dispel.size"].hi, 1e-6, "square height")
    local _, th = ns.Geometry.SizePx(d.tint)
    T.near(th, P.SETTINGS["dispelTint.size"].hi, 1e-6, "tint height")
    T.truthy(th > f.px.H, "the tint overhangs the member")
    W.Clean()
end)

T.test("group D14: the Raid dispel square draws at its set size and the name clears the set square", function()
    local _, ns = RW.Load({ raid = 10 })
    local R, RA = ns.Raid, ns.Style.RAID
    T.truthy(R.Set("height", R.SETTINGS.height.lo))
    local size = R.SETTINGS["dispel.size"].hi
    T.truthy(R.Set("dispel.size", size))
    local d = set(ns, R.Tile(2)).dispel
    local w = ns.Geometry.SizePx(d.square)
    T.near(w, size, 1e-6, "square at its set size")
    T.eq(R.NameInset(R.Settings()), RA.dispel.x + size + 1, "the name's inset follows the set square")
    RW.Clean()
end)

T.test("group D14: Party and Raid bevels draw as set up to half the height (U1)", function()
    local _, ns = W.Load()
    local P = ns.Party
    local f = P.Tile(1).Frame()
    T.truthy(P.Set("height", 30))
    T.truthy(P.Set("bevel", 12))
    T.eq(f.material.cut, 12, "past a quarter of the height")
    T.truthy(P.Set("height", 16))
    T.truthy(P.Set("bevel", 20))
    T.eq(f.material.cut, 8, "held at half the height")
    W.Clean()
    local _, rns = RW.Load({ raid = 10 })
    local R = rns.Raid
    T.truthy(R.Set("bevel", 9))
    local u = R.Tile(2).Store()
    T.near(u["health.cut"], 9, 1e-6, "past a fifth of the 24 px tile")
    RW.Clean()
end)

T.test("group D14: a Raid centered private aura row draws at its set size on the shortest tile", function()
    local _, ns = RW.Load({ raid = 10 })
    local R = ns.Raid
    T.truthy(R.Set("height", R.SETTINGS.height.lo))
    T.eq(R.Settings()["private.anchor"], "center")
    local size = R.SETTINGS["private.size"].hi
    T.truthy(R.Set("private.size", size))
    local slot = set(ns, R.Tile(2)).private.slots[1]
    T.near(slot:GetWidth() * ns.Player.REF, size, 1e-6, "the set size")
    T.truthy(size > R.SETTINGS.height.lo, "larger than the tile")
    RW.Clean()
end)
