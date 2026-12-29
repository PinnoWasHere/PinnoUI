-- The Party preview while a slider is held (docs/tasks/p3-preview-groups.yaml): each key's own draw is the
-- same picture as a whole one. The settings from d on are test_p3_preview_groups_held_b's.

local GW = require("group_preview_world")

T.test("groups: a held Party slider draws what a whole draw does, on every setting before d", function()
    -- A sample does not drop in. On one line the buffs have no gap of their own to the tile.
    T.eq(GW.heldParty(function(key) return key < "d" end), "auraPaper.ease buff.gap castCompleted.hold castShatter.speed",
        "settings no section's preview shows")
end)
