local D = require("lag_drag")

-- D15 (owner, 2026-12-20): a slider moves the frame as it slides, so players can place parts
-- precisely. Each held frame that changes the value moves the live frame and the preview in that
-- same frame, not at the release.

T.test("live drag: a held drag of the Target's name rail X moves the live rail and the preview at each step", function()
    local frames = D.liveSteps("target", "target / Appearance / Name rail X")
    local changed, live, preview = 0, 0, 0
    for _, f in ipairs(frames) do
        if f.changed then
            changed = changed + 1
            if f.live then live = live + 1 end
            if f.preview then preview = preview + 1 end
        end
    end
    T.truthy(changed >= 4, ("the drag changed the value in %d of %d frames"):format(changed, #frames))
    T.eq(live, changed, "the live rail moved in each frame that changed the value")
    T.eq(preview, changed, "the preview moved in each frame that changed the value")
end)
