-- The Raid preview while a slider is held (docs/tasks/p3-preview-groups.yaml): each key's own draw is the
-- same picture as a whole one.

local GW = require("group_preview_world")
local load, open, heldAsFull, unmoved = GW.load, GW.open, GW.heldAsFull, GW.unmoved

T.test("groups: a held Raid slider draws what a whole draw does, on every setting", function()
    local _, ns = load()
    local n = ns.Raid.Editing()
    for key, v in pairs({ ["dispelTint.on"] = true, ["buff.count"] = 2, ["debuff.count"] = 2, ["private.count"] = 2,
        ["private.anchor"] = "tile", ["name.shadow"] = true, ["percent.shadow"] = true, ["shadow.alpha"] = 0.5,

        -- Layers the look ships off, on, so the settings of each show.

        ["fill.grain"] = 0.1, ["bloom.alpha"] = 0.5, ["plate.alpha"] = 1, ["shine.alpha"] = 0.35, ["keyline.size"] = 1.25, ["name.source"] = "classdark",
        ["percent.source"] = "classdark" }) do
        ns.Raid.Set(key, v, n)
    end
    local still = {}
    for _, name in ipairs({ "General", "States" }) do
        open(ns, "raid", name)
        local bad, moved, all = heldAsFull(ns, ns.Raid.SETTINGS, function(k, v) return ns.Raid.Set(k, v, n) end,
            function(k) return ns.Raid.Settings(n)[k] end, still)
        print(("  raid %s: %d of %d keys move the picture"):format(name, moved, all))
        T.eq(table.concat(bad, "\n"), "", name)
    end

    -- A sample does not drop in. The name's underline is at opacity 0. Your heals and Heal absorbs draw only with Daylight UI's own rows for them on, off here.
    T.eq(unmoved(still), "auraPaper.ease debuff.gap predict.healAbsorbsAlpha predict.ownHealsAlpha underline.size", "settings no section's preview shows")
end)
