local U = require("unit_parity")
local G = require("group_parity")
local stub = require("stub")

-- PenUltimate UI's painter on every aura button of Daylight UI's is the live rows' (GroupHeader.AuraIcons). A Party or Raid
-- preview adds none.

for _, id in ipairs({ "party", "raid" }) do
    T.test("preview isolation: the " .. id .. " preview puts no aura painter with Daylight UI", function()
        local w = U.load({ alone = true })
        if id == "raid" then w.ns.Raid.Set("buff.count", 3, w.ns.Raid.Editing()) else w.ns.Party.Set("buff.count", 3) end
        w:open(id, "General")
        local seen = 0
        for _, tile in pairs(w.ns.Workspace.PreviewOf().group.tiles) do
            local row = w.ns.PlayerAuras.For(tile.key).Set().buff
            seen = seen + (row and #row.container.placed or 0)
        end
        T.truthy(seen > 3, "its icons are drawn")
        T.eq(w.DUI.APIReport.Painting("aura"), false, "a painter")
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    end)

    T.test("preview isolation: the live " .. id .. "'s icons have the painter, a preview drawn before them or not", function()
        local w = G.load({ raid = id == "raid", before = function(w) w:key("buff.count", 3) end })
        T.eq(w.DUI.APIReport.Painting("aura"), true, "a painter")
        T.eq(#w:diff(), 0, "and are drawn as the preview's")
    end)
end
