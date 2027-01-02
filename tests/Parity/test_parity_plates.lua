local L = require("plates_parity")

-- The Enemy nameplates page's preview is what live plates draw (D17; plates_parity.lua): every control of
-- every tab for both sets of plates.

local function editing(set) return function(w) w:edit(set) end end
local function threatened(w) w.DUI:Set("Nameplates", "threat", true) end        -- the Threat look waits for Daylight UI's threat colors

local UNLIT = { { "Threat fill opacity", "hidden while the Threat look is Off; swept below" },
    { "Track height", "the low track is body D's, which only the other plates have; swept below" } }
local SWEEPS = {
    { "General", "other", left = { { "Glow color", "swept with the glow on its own color" } } },
    { "General", "target", left = { { "Glow color", "swept with the glow on its own color" } } },
    { "General", "target", words = "the glow in its own color", setup = function(w)
        w:edit("target")
        w:put("plates", "General", "Target highlight", "glow")
        w:put("plates", "General", "Target highlight in accent color", false)
    end },
    { "Body", "other", left = UNLIT }, { "Body", "target", left = UNLIT },
    { "Rail", "other" }, { "Rail", "target" },
}

for _, s in ipairs(SWEEPS) do
    T.test(("parity: nameplates, %s, %s plates%s"):format(s[1], s[2], s.words and ", " .. s.words or ""), function()
        local w = L.load()
        threatened(w)
        w:whole("plates", s[1], s.left, s.setup or editing(s[2]))
        w:told(L.KNOWN)
        w:clean(s[1])
    end)
end

T.test("parity: nameplates, Track height, the other plates with the low track", function()
    local w = L.load()
    w:open("plates", "General")
    w:edit("other")
    w:put("plates", "General", "Body", "D")
    w:open("plates", "Body")
    local seen = 0
    w:sweep("plates", { only = function(e)
        local it = e.label:find("^Track height") ~= nil
        if it then seen = seen + 1 end
        return it
    end })
    T.eq(seen, 1)
    w:clean("Track height")
end)

for _, set in ipairs({ "other", "target" }) do
    T.test("parity: nameplates, Threat fill opacity, " .. set .. " plates", function()
        local w = L.load()
        threatened(w)
        w:open("plates", "Body")
        w:edit(set)
        w:put("plates", "Body", "Threat look", "fill")
        local seen = 0
        w:sweep("plates", { only = function(e)
            local it = e.label:find("^Threat fill opacity") ~= nil
            if it then seen = seen + 1 end
            return it
        end })
        T.eq(seen, 1)
        w:clean("Threat fill opacity")
    end)
end

for _, points in ipairs({ false, true }) do
    T.test("parity: nameplates, Combo points, a rogue, PenUltimate UI's look " .. (points and "on" or "off"), function()
        local w = L.load({ class = "ROGUE", points = points, module = true })
        w:whole("plates", "Combo points")
        w:told(L.POINTS)
        w:clean("Combo points")
    end)
end

-- A mage has no points and no live row, so his tab is held to a rogue's, which the test above holds to a live
-- plate. The class's own color is each one's, so both use a picked one.

T.test("parity: nameplates, Combo points, a mage's tab draws what a rogue's does", function()
    local P = require("parity")
    local STATES = { { "Nameplates", "comboPosition", "above" }, { "Nameplates", "comboHeight", 9 }, { "Nameplates", "comboWidth", 0.6 },
        { "Nameplates", "comboGap", 6 }, { "Nameplates", "comboPosition", "below" }, { "Nameplates", "comboSlant", true },
        { "Nameplates", "comboBorder", 1 }, { "Nameplates", "targetScale", true }, { "Nameplates", "scale", 1.4 }, { "Nameplates", "percentPos", "top" } }
    for _, points in ipairs({ false, true }) do
        local function drawn(class)
            local w = L.load({ class = class, points = points, module = true })
            w.DUI:Set("general", "accent", "gradient")
            w:open("plates", w.ns.Daylight.Plates.PointsName(class))
            local d = w.ns.WorkspacePlatePreview.View("combo").plates[1]
            local out = {}
            for i = 0, #STATES do
                if i > 0 then
                    w.DUI:Set(unpack(STATES[i]))
                    w:tick(1)
                end
                out[i] = P.Pieces({ frames = { d.p }, names = { plate = d.p, skin = d.skin } })
            end
            return out
        end
        local rogue, mage = drawn("ROGUE"), drawn("MAGE")
        for i = 0, #STATES do
            local at = i == 0 and "as it opens" or STATES[i][2] .. " = " .. tostring(STATES[i][3])
            T.truthy(#mage[i] > 30, "it drew: " .. at)
            T.eq(P.Text(P.Match(rogue[i], mage[i]), 5), "", at)
        end
    end
end)

T.test("parity: nameplates, a druid's points on his target in cat form, whatever Daylight UI's unit frames show", function()
    local stub = require("stub")
    for _, o in ipairs({ { "ENERGY", 3 }, { "RAGE", 1 }, { "MANA", 0 } }) do
        local w = L.load({ class = "DRUID", module = true })
        w.DUI:Set("UnitFrames", "combo.enabled", false)
        stub.units.player.powerToken, stub.units.player.powerType = o[1], o[2]
        _G.UnitPowerType = function() return o[2], o[1] end
        stub.FireEvent("UNIT_DISPLAYPOWER", "player")
        w:open("plates", "Body")
        w:edit("target")
        w:check("a druid on " .. o[1])
        w:clean("a druid on " .. o[1])
    end
end)
