local stub = require("stub")
local W = require("plates_world")

-- The box the game keeps stacked nameplates apart by is the plate as drawn, with room for a cast bar, on every plate
-- alike (owner, 2026-12-31: "nameplates are stacked really high").

-- owner's own Daylight UI settings that size a plate.
local OWN = { width = 140, height = 13, castHeight = 9, offsetY = 0, scale = 1.2, ["others.scale"] = 0.85, ["target.scale"] = 1.3 }

local SPREAD = 1.1  -- the game keeps plates this many times their box apart (nameplateOverlapV, as it comes)

local function load(o)
    local DUI, ns = W.load(o)
    local cvars, real = C_CVar, C_CVar and C_CVar.GetCVar
    _G.C_CVar = setmetatable({ GetCVar = function(name)
        if name == "nameplateOverlapV" then return tostring(SPREAD) end
        return real and real(name)
    end }, { __index = cvars })
    table.insert(stub.onReset, function() _G.C_CVar = cvars end)
    for key, v in pairs(OWN) do DUI:Set("Nameplates", key, v) end
    stub.RunTimers()
    return DUI, ns
end

-- Plate p's room in a stack: its height, its top and its bottom from the middle of the game's plate, in the plates' units.
local function box(p)
    local _, h = p.stack:GetSize()
    local _, _, _, _, y = p.stack:GetPoint(1)
    h = h * SPREAD
    return h, y + h / 2, y - h / 2
end
local function near(a, b, what) T.truthy(math.abs(a - b) < 0.01, ("%s: %.2f, not %.2f"):format(what, a, b)) end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

T.test("nameplate stack: the box ends just over the name's strip and under the cast bar, far under Daylight UI's own", function()
    local _, ns = load()
    local p = W.show("nameplate1", W.mob())
    local h, top, bottom = box(p)
    local z, strip = 0.85, ns.Plates.Opt("railHeight", "other") * 13 / 16
    local s = ns.Plates.States()[p]
    T.truthy(math.abs(s.railTop - strip) < 1, ("the strip as drawn: %.2f, not %.2f"):format(s.railTop, strip))
    near(top, (13 / 2 + strip + 2) * z, "top")
    near(bottom, -(13 / 2 + 3 + 9 + 1) * z, "bottom")
    T.truthy(h < p.stackH * 0.68, ("%.1f of Daylight UI's %.1f"):format(h, p.stackH))
    noErrors()
end)

T.test("nameplate stack: normal, elite, casting and target plates have one box, and a change of target moves none", function()
    load()
    local a = W.show("nameplate1", W.mob())
    local b = W.show("nameplate2", W.mob("Vor'danaar Priestess", { classification = "elite" }))
    local c = W.show("nameplate3", W.mob("Chillhowl", { classification = "elite", level = -1 }))
    local h, top = box(a)
    for i, p in ipairs({ b, c }) do
        local h2, top2 = box(p)
        near(h2, h, "height, plate " .. i)
        near(top2, top, "top, plate " .. i)
    end
    local sized = 0
    for _, p in ipairs({ a, b, c }) do
        local set = p.stack.SetSize
        p.stack.SetSize = function(...) sized = sized + 1 return set(...) end
    end
    W.target("nameplate2")
    W.target("nameplate3")
    W.target(nil)
    T.eq(sized, 0, "boxes sized by target changes")
    near((box(b)), h, "after")
    noErrors()
end)

T.test("nameplate stack: Daylight UI's own box is back with the plates off, and stays on plates PenUltimate UI does not draw", function()
    local _, ns = load()
    local p = W.show("nameplate1", W.mob())
    T.truthy((box(p)) < p.stackH)
    W.switch(ns, false)
    near((box(p)) / SPREAD, p.stackH, "off")
    local _, _, _, _, y = p.stack:GetPoint(1)
    near(y, p.stackY, "its place")
    W.switch(ns, true)
    T.truthy((box(p)) < p.stackH, "on again")
    local totem = W.show("nameplate2", W.minion())
    near((box(totem)) / SPREAD, totem.stackH, "a totem")
    ns.mod.db.plates.other = { rail = false }
    ns.Plates.Repaint()
    near((box(p)) / SPREAD, p.stackH, "no name strip")
    noErrors()
end)

T.test("nameplate stack: a game plate used again for another unit gets that unit's box", function()
    load()
    local p = W.show("nameplate1", W.mob())
    local h, top = box(p)
    W.hide("nameplate1")
    local t = W.show("nameplate1", W.minion())
    near((box(t)) / SPREAD, t.stackH, "a totem")
    W.hide("nameplate1")
    local again = W.show("nameplate1", W.mob())
    local h2, top2 = box(again)
    near(h2, h, "height")
    near(top2, top, "top")
    noErrors()
end)

T.test("nameplate stack: PenUltimate UI leaves Daylight UI's choice to stack or overlap alone", function()
    local set = {}
    local DUI = load({ before = function()
        _G.Enum.NamePlateStackType = _G.Enum.NamePlateStackType or { Enemy = 0, Friendly = 1 }
        _G.C_CVar = setmetatable({
            SetCVarBitfield = function(_, i, v) set[i] = v end,
            GetCVarBitfield = function(_, i) return set[i] end,
            GetCVar = function() return "0" end,
        }, { __index = _G.C_CVar })
    end })
    W.show("nameplate1", W.mob())
    DUI:Set("Nameplates", "stacking", "overlap")
    stub.RunTimers()
    T.eq(set[0], false, "overlap")
    DUI:Set("Nameplates", "stacking", "stack")
    stub.RunTimers()
    T.eq(set[0], true, "stack")
    T.eq(set[1], false, "friendly plates by Daylight UI's own switch")
    noErrors()
end)
