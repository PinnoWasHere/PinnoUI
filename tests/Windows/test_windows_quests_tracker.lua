-- Daylight UI's own tracker checks (tests/test_quests.lua: clicks, the card, folding, sorting,
-- filtering and the zone drag) with PenUltimate UI's quest surfaces dressed (docs/tasks/p3-quests.yaml).

local N = require("quests_native")

local KEEP = { "^quests clicks", "^quests details", "^zone order", "^sort:", "^quests filter row", "fold",
    "^quests tracker: the box only when asked", "^quests: the details card" }

N.run("test_quests", function(title)
    for _, p in ipairs(KEEP) do
        if title:find(p) then return true end
    end
    return false
end, {

    -- Daylight UI's own box and row wash, which PenUltimate UI holds hidden under its body and wash
    -- while the tracker is dressed (test_windows_quests.lua checks both on PenUltimate UI's pieces).

    ["quests tracker: the box only when asked"] = true,
    ["quests clicks: a hovered quest wears the list row wash, eased in and out"] = true,

    -- PenUltimate UI gives the heads the accent as it reads on the card (Daylight.HoldAccent, Style.AccentWords).

    ["quests: the details card's heads pop, its level in the difficulty color"] = true,

    -- Fails the same with the windows off: PenUltimate UI's loaded meter changes the docked meter window
    -- this check measures (not a quest surface).

    ["quests tracker: with its box on, the box keeps clear of the fold tab and a docked meter window"] = true,
})
