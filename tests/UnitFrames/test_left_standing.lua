local stub = require("stub")
local S = require("stand_world")

-- Layout.Stand: Daylight UI places every mover again at each General setting. A frame that stands where it stood is not
-- laid out again (GroupHeader.Placed, Player's I.Placed), and is drawn as if it had been.

-- A single frame fits its texts to the font, so a new one lays it out.

local FITS = { player = { font = true }, target = { font = true } }

local SETTINGS = {
    { "accent", "custom" }, { "accentColor", { 0.1, 0.9, 0.3 } }, { "borderColor", "accent" }, { "borderPx", 3 }, { "cornerPx", 0 },
    { "font", "archivo" }, { "fontScale", 1.3 }, { "textOutline", "" }, { "shadowAlpha", 0.8 }, { "glow", "neon" }, { "brightness", 0.6 },
    { "softness", 0.6 }, { "barTexture", "lsm:Other" }, { "gradients.colors.MANA", { lo = { 0.1, 0.9, 0.1 }, hi = { 0.9, 0.1, 0.1 } } },
    { "gradients.palette", "classcolor" }, { "palette", { ["ink.value"] = { 0.9, 0.5, 0.1 } } },
}

for _, case in ipairs({ { "raid", "paper" }, { "party", false }, { "player", false }, { "target", false } }) do
    local kind = case[1]
    T.test(("a General setting leaves the %s's frames as they stand, and a new scale or screen lays them out"):format(kind), function()
        S.Run(function(given, sized)
            local at = S.World(kind, case[2])
            at.layout()
            local laid = S.Laid(at, sized)
            at.layout()
            T.truthy(S.Laid(at, sized) > laid, "fixture: a layout is seen")
            for _, set in ipairs(SETTINGS) do
                laid = S.Laid(at, sized)
                at.DUI:Set("general", set[1], set[2])
                S.settle()
                if not (FITS[kind] and FITS[kind][set[1]]) then T.eq(S.Laid(at, sized), laid, set[1] .. ": not laid out") end
                local left = S.Shot(at, given)
                at.layout()
                local n, first = S.Differ(left, S.Shot(at, given))
                T.eq(n, 0, set[1] .. ": as laid out, " .. first)
            end

            laid = S.Laid(at, sized)
            at.DUI:Set("general", "scale", 1.2)
            S.settle()
            T.truthy(S.Laid(at, sized) > laid, "a new scale lays it out")
            local left = S.Shot(at, given)
            at.layout()
            local n, first = S.Differ(left, S.Shot(at, given))
            T.eq(n, 0, "a new scale: " .. first)

            laid = S.Laid(at, sized)
            stub.FireEvent("DISPLAY_SIZE_CHANGED")
            S.settle()
            T.truthy(S.Laid(at, sized) > laid, "a new screen lays it out")
        end)
    end)
end

T.test("Layout.Stand is nil for a frame whose spot is hidden or not there yet", function()
    local _, ns = require("live_aura_world").world("party", false, {})
    local f = CreateFrame("Frame")
    f.GetRect = function() return 1, 2, 3, 4 end
    T.eq(type(ns.Layout.Stand(f)), "string")
    f.GetRect = function() end
    T.eq(ns.Layout.Stand(f), nil)
    f.GetRect = function() return stub.Secret(1), stub.Secret(2), 3, 4 end
    T.eq(ns.Layout.Stand(f), nil)
end)
