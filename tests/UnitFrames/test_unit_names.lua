local stub = require("stub")
local TW = require("target_world")
local SW = require("secondary_world")
local TT = require("tot_world")
local PW = require("party_world")
local RW = require("raid_world")
require("former_look").Use()

-- Names as Daylight UI writes them (docs/tasks/lane-final-units.yaml): last names, each frame's Name style and Total
-- RP 3 names, on every unit frame and in the previews.

local function text(inst)
    local f = inst.Frame()
    return stub.Text(f.rail.name)
end

local function named(unit, first, last)
    unit.name, unit.lastName = first, last
    return unit
end

local function clean() T.eq(table.concat(stub.errors, "\n"), "") end

T.test("names: the player and the target carry their last names", function()
    local _, ns = TW.load({ target = named(TW.ally(), "Briscol", "Ashford"), before = function()
        stub.units.player.lastName = "Stonehand"
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    T.eq(text(ns.Player.Target), "Briscol Ashford")
    T.eq(stub.Text(ns.Player.Frame().rail.name), "Pinno Stonehand")
    clean()
end)

T.test("names: Daylight UI's Name style applies at once, to its own frame alone", function()
    local DUI, ns = TW.load({ target = named(TW.ally(), "Briscol", "Ashford") })
    DUI:Set("general", "lastNames.player", "last")
    T.eq(text(ns.Player.Target), "Briscol Ashford")
    for style, want in pairs({ first = "Briscol", last = "Ashford", initialLast = "B. Ashford", firstInitial = "Briscol A.",
        initials = "B. A." }) do
        DUI:Set("general", "lastNames.target", style)
        T.eq(text(ns.Player.Target), want, style)
    end
    clean()
end)

T.test("names: a name the game hides goes to the text whole", function()
    local _, ns = TW.load({ target = named(TW.ally(), stub.Secret("Briscol"), stub.Secret("Ashford")) })
    T.eq(stub.Text(ns.Player.Target.Frame().rail.name), "Briscol")
    clean()
end)

T.test("names: Total RP 3 learning a name draws it again", function()
    local DUI, ns = TW.load({ target = named(TW.ally(), "Briscol", "Ashford") })
    stub.units.target.lastName = "Vane"
    DUI.Fire("NamesChanged")
    T.eq(text(ns.Player.Target), "Briscol Vane")
    clean()
end)

T.test("names: focus and pet", function()
    local _, ns = SW.load({ on = "focus", focus = named(SW.ally(), "Ironfell", "Hale") })
    T.eq(text(ns.Player.Focus), "Ironfell Hale")
    local DUI, ns2 = SW.load({ on = "pet", pet = SW.beast({ name = "Old Duskfang" }) })
    T.eq(stub.Text(ns2.Player.Pet.Frame().text.name), "Old Duskfang")
    DUI:Set("general", "lastNames.pet", "last")
    T.eq(stub.Text(ns2.Player.Pet.Frame().text.name), "Duskfang")
    clean()
end)

T.test("names: the target of target", function()
    local _, ns = TT.load({ tot = named(TT.ally(), "Kael", "Thorn") })
    T.eq(text(ns.Player.TargetTarget), "Kael Thorn")
    clean()
end)

T.test("names: party members, by the party's own style", function()
    local DUI, ns = PW.Load()
    local tile
    for i = 1, 5 do
        local t = ns.Party.Tile(i)
        if t and t.Present() and t.unit ~= "player" then tile = t break end
    end
    stub.units[tile.unit].lastName = "Ashford"
    stub.FireEvent("UNIT_NAME_UPDATE", tile.unit)
    local first = stub.units[tile.unit].name
    T.eq(text(tile), first .. " Ashford")
    DUI:Set("general", "lastNames.party", "last")
    T.eq(text(tile), "Ashford")
    PW.Clean()
end)

T.test("names: raid members, by the raid's own style", function()
    local DUI, ns = RW.Load({ raid = 5 })
    local tile
    for i = 1, 40 do
        local t = ns.Raid.Tile(i)
        if t and t.unit == "raid2" then tile = t end
    end
    T.truthy(tile, "a member's tile")
    stub.units[tile.unit].lastName = "Ashford"
    DUI:Set("general", "lastNames.raid", "last")
    T.eq(stub.Text(tile.Frame().text.name), "Ashford")
    RW.Clean()
end)

T.test("names: a long name is not cut to a number of letters, and its rail keeps to its width", function()
    local _, ns = TW.load({ target = named(TW.ally(), "Bartholomeus", "Featherstonehaugh"), before = function()
        stub.units.player.name, stub.units.player.lastName = "Bartholomeus", "Featherstonehaugh"
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    for _, f in ipairs({ ns.Player.Frame(), ns.Player.Target.Frame() }) do
        T.eq(stub.Text(f.rail.name), "Bartholomeus Featherstonehaugh")
        T.truthy(f.railBox.r - f.railBox.l <= f.px.W * 0.75, "the rail stays on the body")
    end
    clean()
end)

T.test("names: a preview's sample takes the Name style, a creature's name too", function()
    local DUI, ns = TW.load({})
    local fixture = { UnitExists = true, UnitName = "Brightward", UnitLastName = "Ashford", UnitLevel = 60, UnitIsPlayer = true,
        UnitHealth = 1, UnitHealthMax = 1 }
    local inst = ns.Player.New({ key = "names.test", unit = "target", description = ns.Player.UNITS.target, fixture = fixture,
        sealed = true, sample = true, events = false, store = function() return (ns.Player.Target.Settings()) end })
    T.eq(inst.UnitName(), "Brightward Ashford")
    DUI:Set("general", "lastNames.target", "initialLast")
    T.eq(inst.UnitName(), "B. Ashford")
    fixture.UnitName, fixture.UnitLastName = "Dark Iron Sapper", false
    T.eq(inst.UnitName(), "D. I. Sapper")
    clean()
end)

T.test("stale texts: a focus who levels, and a target who goes AFK", function()
    local _, ns = SW.load({ on = "focus", focus = SW.ally({ level = 41 }) })
    local f = ns.Player.Focus.Frame()
    T.eq(stub.Text(f.rail.level), "41")
    stub.units.focus.level = 42
    stub.FireEvent("UNIT_LEVEL", "focus")
    T.eq(stub.Text(f.rail.level), "42")

    local _, ns2 = TW.load({ target = TW.ally() })
    local inst = ns2.Player.Target
    inst.Set("t1.show", true)
    inst.Set("t1.kind", "status")
    local afk = false
    local was = _G.UnitIsAFK
    _G.UnitIsAFK = function(u) return u == "target" and afk end
    stub.FireEvent("PLAYER_FLAGS_CHANGED", "target")
    T.falsy(tostring(stub.Text(inst.Frame().extra[1])):find("AFK"))
    afk = true
    stub.FireEvent("PLAYER_FLAGS_CHANGED", "target")
    T.truthy(tostring(stub.Text(inst.Frame().extra[1])):find("AFK"))
    _G.UnitIsAFK = was
    clean()
end)
