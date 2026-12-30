local O = require("opacity_audit")
local G = require("group_parity")

-- Every opacity of page id, "party" or "raid" (opacity_audit.lua).
return function(id)
    T.test("opacity: " .. id .. ": 100% is full and 0% is none", function()
        local w = O.whole(G.load({ raid = id == "raid", before = function(w)
            w:key("buff.count", 3)
            w:key("debuff.count", 2)
            w:key("cc.count", 1)
            if id == "party" then w:key("showPlayer", true) end
            w.DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
            w.DUI:Set("UnitFrames", "colors.healAbsorbs", true)
        end }))

        -- Daylight UI draws a party's pets and targets itself.

        local tabs = {}
        for _, tab in ipairs(w.ns.Workspace.TabLabels(id)) do
            if tab ~= "Pets" and tab ~= "Targets" then tabs[#tabs + 1] = tab end
        end
        O.check(O.page(w, id, { tabs = tabs }), {
            { "^Auras / .* / Row opacity", "the whole row's, over the icon look's own", all = true },
            { "^Auras / Crowd control / Icon opacity", "the same", all = true },
            { "^Auras / Paper tags / Tag opacity", "the strip behind a live time lies under a solid tag alone (AuraPaper.lua)", 1, 0, bent = 0.5 },
            { "^Dispel / Health highlight / ", "the sample's debuffs are shown by the square; GroupHeader.lua gives the value on as it is" } })
    end)
end
