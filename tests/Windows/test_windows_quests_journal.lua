-- Daylight UI's own journal checks (tests/test_journal.lua) with PenUltimate UI's quest surfaces dressed
-- (docs/tasks/p3-quests.yaml): map links, folding, sort, search, clicks, the controller, Track,
-- Share and Abandon answer as Daylight UI's own tests expect.

local N = require("quests_native")

-- These read Daylight UI's row wash (hi:IsShown), which PenUltimate UI holds hidden under its own wash
-- while the journal is dressed. The same lighting, on PenUltimate UI's wash, is checked in
-- test_windows_quests.lua ("a quest hovered on the map lights its row's wash").
N.run("test_journal", function() return true end, {
    ["journal: hovering a quest's icon on the map lights its row"] = true,
    ["journal: the game's hidden list stops rebuilding for the map's quest pins"] = true,
    ["journal: a quest hovered on the map further down the list glides into view"] = true,
})
