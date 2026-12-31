local stub = require("stub")
local W = require("plates_world")

-- One mob's level box has one color, on its nameplate and on the target frame, by how hard the game
-- says the mob is and red where the game hides its level.

local function text(c) return ("%.3f %.3f %.3f"):format(c[1], c[2], c[3]) end

-- The level box's color as each of the two was last painted: read(u) targets mob u and answers both.
local function reader()
    local _, ns = W.load({ module = true })
    local box
    local real = ns.Render.IdentityRailPaint
    ns.Render.IdentityRailPaint = function(rail, o)
        if rail == (ns.Player.Target.Frame() or {}).rail then box = o.box.color end
        return real(rail, o)
    end
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    return ns, function(u)
        local plate = W.show("nameplate1", u)
        stub.units.target = u
        W.target("nameplate1")
        stub.FireEvent("PLAYER_TARGET_CHANGED")
        stub.UnitWatch()
        ns.Plates.Repaint()
        ns.Player.Target.Rail()
        return text(ns.Plates.States()[plate].levelSpec.well.color), text(box)
    end
end

T.test("level box: the nameplate and the target frame agree at every difficulty", function()
    local ns, read = reader()
    local seen, kinds = {}, 0
    for d = 0, 4 do
        local plate, target = read(W.mob(nil, { difficulty = d }))
        T.eq(target, plate, "difficulty " .. d)
        if not seen[plate] then seen[plate], kinds = true, kinds + 1 end
    end
    T.eq(kinds, 5, "fixture: five difficulties, five colors")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("level box: a hidden level is the same red on both, whatever difficulty the game gives", function()
    local ns, read = reader()
    local red = text(ns.Style.LevelTone(-1))
    for d = 0, 4 do
        local plate, target = read(W.mob("Boss", { level = -1, difficulty = d, classification = "elite" }))
        T.eq(plate, red, "nameplate, difficulty " .. d)
        T.eq(target, red, "target, difficulty " .. d)
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("level box: a secret level has the difficulty's color on both", function()
    local _, read = reader()
    local plate, target = read(W.mob(nil, { level = stub.Secret(-1), difficulty = 3 }))
    T.eq(target, plate)
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("level box: each level color of Daylight UI's own draws on the nameplate, its accent lightened as every level is", function()
    local DUI, ns = W.load({})
    ns.mod.db.plates.other = { levelSource = "daylight" }
    local own = { 0.2, 0.7, 0.4 }
    DUI:Set("Nameplates", "levelCustom", own)
    for mode, want in pairs({ white = ns.Style.Ink("VALUE"), accent = ns.Style.LevelTone(nil, ns.Style.Accent()), custom = own }) do
        DUI:Set("Nameplates", "levelColor", mode)
        stub.RunTimers()
        local plate = W.show("nameplate1", W.mob())
        ns.Plates.Repaint()
        T.truthy(ns.Plates.Drawn(plate), mode .. ": the plate is drawn")
        T.eq(text(ns.Plates.States()[plate].levelSpec.well.color), text(want), mode)
        T.eq(table.concat(stub.errors, "\n"), "", mode)
    end
end)
