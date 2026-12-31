local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- The level's color on an enemy plate (docs/tasks/plate-level-color.yaml): by difficulty as Daylight
-- UI's own setting says, for both sets of plates; a color the player picked stays.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function setIn(ns, set, key, v)
    ns.mod.db.plates[set] = ns.mod.db.plates[set] or {}
    ns.mod.db.plates[set][key] = v
    ns.Plates.Repaint()
end

local function is(s, want, what)
    local r, g, b = s.levelText:GetTextColor()
    T.eq(("%.3f %.3f %.3f"):format(r, g, b), ("%.3f %.3f %.3f"):format(want[1], want[2], want[3]), what)
end

local function eased(ns, c) return ns.Style.Lift({ c.r or c[1], c.g or c[2], c.b or c[3] }, ns.Style.LEVEL.lift) end

local KEYS = { [0] = "trivial", "standard", "difficult", "verydifficult", "impossible" }
local BLUE = { 0.2, 0.4, 0.8 }

T.test("plates level: each difficulty has the game's color, on both sets, and reads on the compartment", function()
    local _, ns = W.load()
    local function lum(c)
        local out = {}
        for i = 1, 3 do out[i] = c[i] <= 0.03928 and c[i] / 12.92 or ((c[i] + 0.055) / 1.055) ^ 2.4 end
        return 0.2126 * out[1] + 0.7152 * out[2] + 0.0722 * out[3]
    end
    for d = 0, 4 do
        local unit = "nameplate" .. (d + 1)
        local s = skin(ns, W.show(unit, W.mob(nil, { difficulty = d })))
        local want = eased(ns, QuestDifficultyColors[KEYS[d]])
        W.target(nil)
        is(s, want, KEYS[d] .. ", other plates")
        W.target(unit)
        T.eq(s.set, "target")
        is(s, want, KEYS[d] .. ", targeted")
        local ratio = (lum({ s.levelText:GetTextColor() }) + 0.05) / (lum(ns.Plates.Opt("levelWellColor", s.set)) + 0.05)
        T.truthy(ratio >= 4.5, KEYS[d] .. " reads: " .. ratio)
    end
    noErrors()
end)

T.test("plates level: it follows Daylight UI's Level color, and a level over the player's head stays red", function()
    local DUI, ns = W.load()
    local s = skin(ns, W.show("nameplate1", W.mob(nil, { difficulty = 0 })))
    local skull = skin(ns, W.show("nameplate2", W.mob("Boss", { level = -1 })))
    local red = eased(ns, ns.Style.LEVEL.hidden)
    is(skull, red, "??")
    DUI:Set("Nameplates", "levelCustom", BLUE)
    for mode, want in pairs({ white = ns.Style.Ink("VALUE"), accent = eased(ns, ns.Style.Accent()), custom = BLUE,
        difficulty = eased(ns, QuestDifficultyColors.trivial) }) do
        DUI:Set("Nameplates", "levelColor", mode)
        stub.RunTimers()
        is(s, want, mode)
        is(skull, red, "?? on " .. mode)
    end
    DUI:Set("Nameplates", "levelColor", "white")
    setIn(ns, "other", "levelSource", "difficulty")
    stub.RunTimers()
    is(s, eased(ns, QuestDifficultyColors.trivial), "by difficulty whatever Daylight UI's says")
    noErrors()
end)

T.test("plates level: a color picked before there was a choice stays, for its set or for both", function()
    local _, ns = W.load()
    local s = skin(ns, W.show("nameplate1", W.mob(nil, { difficulty = 0 })))
    local gray = eased(ns, QuestDifficultyColors.trivial)
    setIn(ns, "other", "levelColor", BLUE)
    T.eq(ns.Plates.Opt("levelSource", "other"), "custom")
    is(s, BLUE, "the set's own color")
    W.target("nameplate1")
    is(s, gray, "the other set follows Daylight UI")
    W.target(nil)
    setIn(ns, "other", "levelSource", "daylight")
    is(s, gray, "a later choice wins")

    ns.mod.db.plates.other = nil
    ns.mod.db.plates.levelColor = BLUE
    ns.Plates.Repaint()
    is(s, BLUE, "a color saved before the sets, on the others")
    W.target("nameplate1")
    is(s, BLUE, "and on the target")
    noErrors()
end)

T.test("plates level: a level gained changes the color with Daylight UI's own repaint", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob(nil, { difficulty = 2 }))
    local s = skin(ns, p)
    stub.units.nameplate1.difficulty = 1
    stub.FireEvent("PLAYER_LEVEL_UP", 61)
    is(s, eased(ns, QuestDifficultyColors.standard), "easier now")
    noErrors()
end)

T.test("plates level: a secret level asks by the unit and is never compared", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob(nil, { difficulty = 3 }))
    local real = _G.UnitLevel
    _G.UnitLevel = function(u) if u == "nameplate1" then return stub.Secret(57) end return real(u) end
    table.insert(stub.onReset, function() _G.UnitLevel = real end)
    ns.Plates.Repaint()
    is(skin(ns, p), eased(ns, QuestDifficultyColors.verydifficult), "the server's answer")
    _G.UnitLevel = real
    noErrors()
end)

T.test("plates level: with no answer it has the plate's own ink", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob())
    local real = ns.Daylight.LevelColor
    ns.Daylight.LevelColor = function() return nil end
    ns.Plates.Repaint()
    ns.Daylight.LevelColor = real
    is(skin(ns, p), ns.Style.PLATES.level.ink)
    noErrors()
end)
