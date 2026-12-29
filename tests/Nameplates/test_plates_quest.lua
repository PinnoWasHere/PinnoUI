local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- A quest mob's color on both plate sets (owner report 2026-12-18, docs/tasks/p2-plates.yaml
-- quest_color): the owner's saved choices (Custom quest color on both sets, Custom face colors on
-- Other plates, Daylight UI's quest bar color on) give every quest mob the set's quest color,
-- targeted or not, solo or in a group, through every target change. A mob Daylight UI does not
-- read as a quest mob keeps the set's face.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors(what) T.eq(table.concat(stub.errors, "\n"), "", what) end

local function near(a, b, what)
    T.truthy(type(a) == "number" and type(b) == "number" and math.abs(a - b) <= 1e-4,
        (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

local function setIn(ns, set, key, v)
    ns.mod.db.plates[set] = ns.mod.db.plates[set] or {}
    ns.mod.db.plates[set][key] = v
    ns.Plates.Repaint()
end

local BLUE = { 0.388, 0.612, 0.788 }
local CORAL = { 0.937, 0.384, 0.322 }

-- Tooltip lines for a loot objective; in a group each member's name heads their objectives.
local function questTooltip(group)
    _G.C_TooltipInfo = { GetUnit = function()
        local L = Enum.TooltipDataLineType
        local lines = { { type = L.QuestTitle, leftText = "Wild Eyes" } }
        if group then
            lines[#lines + 1] = { type = L.QuestPlayer, leftText = "Briscol" }
            lines[#lines + 1] = { type = L.QuestObjective, leftText = "Murloc Eye: 3/3" }
            lines[#lines + 1] = { type = L.QuestPlayer, leftText = "Pinno" }
        end
        lines[#lines + 1] = { type = L.QuestObjective, leftText = "Murloc Eye: 1/3" }
        return { lines = lines }
    end }
end

-- The owner's saved plates and Daylight UI choices (SavedVariables, profile Pinno).
local function ownerWorld(group)
    local DUI, ns = W.load({ class = "ROGUE" })
    questTooltip(group)
    DUI:Set("Nameplates", "questBar", true)
    DUI:Set("Nameplates", "questColor", { 1, 0.42, 0.74 })
    stub.RunTimers()
    for _, set in ipairs({ "other", "target" }) do
        setIn(ns, set, "questSource", "custom")
        setIn(ns, set, "questColor", BLUE)
    end
    setIn(ns, "other", "faceSource", "custom")
    setIn(ns, "other", "faceLight", CORAL)
    return DUI, ns
end

local function faceLo(s) return s.tex.face.__gradient[2] end

local function isBlue(s, what)
    local c = faceLo(s)
    near(c.r, BLUE[1], what)
    near(c.g, BLUE[2], what)
    near(c.b, BLUE[3], what)
end

for _, group in ipairs({ false, true }) do
    local where = group and "in a group" or "solo"

    T.test("plates quest: a quest mob takes each set's quest color, targeted or not, " .. where, function()
        local _, ns = ownerWorld(group)
        local p = W.show("nameplate1", W.mob("Vile Fin Shredder", { health = 100, pct = 100 }))
        local s = skin(ns, p)
        T.truthy(p.questUnit, "Daylight UI reads a quest mob")
        T.eq(s.set, "other")
        isBlue(s, "other plates")

        W.target("nameplate1")
        T.eq(s.set, "target")
        isBlue(s, "the targeted plate")

        setIn(ns, "target", "questColor", { 0.9, 0.8, 0.1 })
        near(faceLo(s).r, 0.9, "the targeted plate follows its own set")
        setIn(ns, "target", "questColor", BLUE)

        W.target(nil)
        T.eq(s.set, "other")
        isBlue(s, "other plates again")
        noErrors()
    end)

    T.test("plates quest: a plate shown already targeted takes the target set's quest color, " .. where, function()
        local _, ns = ownerWorld(group)
        stub.units.nameplate1 = W.mob("Vile Fin Shredder", { health = 100, pct = 100 })
        W.target("nameplate1")
        local p = W.show("nameplate1")
        local s = skin(ns, p)
        T.truthy(p.isTarget)
        T.eq(s.set, "target")
        isBlue(s, "the targeted plate")

        -- A second mob shown while the first is targeted keeps the other set's color.

        local q = W.show("nameplate2", W.mob("Vile Fin Puddlejumper", { health = 100, pct = 100 }))
        T.eq(skin(ns, q).set, "other")
        isBlue(skin(ns, q), "other plates")

        W.target("nameplate2")
        isBlue(s, "the first, no longer targeted")
        isBlue(skin(ns, q), "the second, targeted")
        noErrors()
    end)
end

T.test("plates quest: a mob Daylight UI does not read as a quest mob keeps each set's face", function()
    local _, ns = ownerWorld(false)
    _G.C_TooltipInfo = { GetUnit = function() return { lines = {} } end }
    local p = W.show("nameplate1", W.mob("Vile Fin Shredder", { health = 100, pct = 100 }))
    local s = skin(ns, p)
    T.falsy(p.questUnit)
    near(faceLo(s).r, CORAL[1], "other plates: the custom face")
    W.target("nameplate1")
    near(faceLo(s).r, ns.Style.M028.reactions.HOSTILE[1][1], "the targeted plate: the pair")
    noErrors()
end)

T.test("plates quest: in a group, only the player's own unfinished objective makes a quest mob", function()
    local _, ns = ownerWorld(false)
    _G.C_TooltipInfo = { GetUnit = function()
        local L = Enum.TooltipDataLineType
        return { lines = {
            { type = L.QuestTitle, leftText = "Wild Eyes" },
            { type = L.QuestPlayer, leftText = "Briscol" },
            { type = L.QuestObjective, leftText = "Murloc Eye: 1/3" },
            { type = L.QuestPlayer, leftText = "Pinno" },
            { type = L.QuestObjective, leftText = "Murloc Eye: 3/3" },
        } }
    end }
    local p = W.show("nameplate1", W.mob("Vile Fin Shredder", { health = 100, pct = 100 }))
    T.falsy(p.questUnit, "a party member's need is not the player's")
    near(faceLo(skin(ns, p)).r, CORAL[1], "the custom face")
    noErrors()
end)
