-- The Party preview while a slider is held (docs/tasks/p3-preview-groups.yaml): each key's own draw is the
-- same picture as a whole one. The settings before d are test_p3_preview_groups_held's.

local GW = require("group_preview_world")

T.test("groups: a held Party slider draws what a whole draw does, on every setting from d on", function()
    -- The name's underline is at opacity 0. Your heals and Heal absorbs draw only with Daylight UI's own rows for them on, off here.
    T.eq(GW.heldParty(function(key) return key >= "d" end), "predict.healAbsorbsAlpha predict.ownHealsAlpha underline.size",
        "settings no section's preview shows")
end)
