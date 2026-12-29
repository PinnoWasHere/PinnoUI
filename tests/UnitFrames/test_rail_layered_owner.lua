local L = require("rail_layered")
local drawn = require("drawn")

-- The Player's name tag as drawn, to the physical px, at UI scales 1, 0.64 and 0.5333 on the
-- defaults and the owner's profile: its place and its outline's corners, worked out here from the
-- settings and the tag's proportions (Construct.TAG). Beside test_player_owner_profile.lua, which
-- reads the stored face box.

local function round(x) return math.floor(x + 0.5) end

T.test("rail owner outline: the drawn tag's place and corners follow the settings, at three scales", function()
    for _, scale in ipairs({ 1, 0.64, 0.5333 }) do
        for _, prof in ipairs({ "defaults", "owner" }) do
            local ns, inst, f = L.player(prof, scale)
            local st, TAG, what = inst.Store(), ns.Construct.TAG, prof .. "|" .. scale
            local k = f.px.k / inst.REF
            local h, cut = round(st["rail.height"] * k), round(st["rail.cut"] * k)

            -- Its place: lifted over the body's top line, out past the body's square end.

            local b, d = L.body(ns, f), drawn.rect(f.rail.frame)
            local right = f.px.W + round(TAG.out * h) + round(st["rail.x"] * f.px.k)
            local up = round(TAG.lift * h) + round(st["rail.y"] * f.px.k)
            T.near((d.r - b.rect.l) / b.u, right, 1e-6, what .. ": its end")
            T.near((d.b - b.rect.t) / b.u, up, 1e-6, what .. ": over the top line")
            T.near((d.t - d.b) / b.u, h, 1e-6, what .. ": its height")

            -- Its outline: the four corners, from the lifted end round to the foot.

            local ink, W = f.rail.tag.ink, (d.r - d.l) / b.u
            local at = {}
            for n in ink.key:gmatch("[^:]+") do at[#at + 1] = tonumber(n) end
            local want = { W, h, 0, st["rail.border.size"] * k, ns.Geometry.Px(f.rail.frame, 1),
                0, TAG.fall * h, W, 0, W - TAG.slip * cut, h, cut, h - TAG.rise * h }
            T.eq(#at, #want, what .. ": the outline's corners")
            for i, x in ipairs(want) do T.near(at[i], x, 1e-6, what .. ": outline value " .. i) end
            for i = 1, 4 do T.truthy(drawn.drawn(ink.quads[i]), what .. ": side " .. i .. " drawn") end
        end
    end
end)
