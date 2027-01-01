-- What a player who updates finds changed since the last release on purpose, each with why. Changing a default moves everyone who
-- never touched that setting, so first try to keep the earlier value for them (Former.lua).
--
-- game: "forever" or "retail", both without it. to: the value or place it has now, so a second change of it still shows ("gone": it
-- is no longer there). new: a switch the release did not have, on for a player who updates. names: patterns for the names the
-- failing test gives. The release script empties it when it
-- writes the release's snapshot.
return {
    { why = "Basic takes the place of the Bursts look of combat text, and a miss is written in its words' color (owner, 2026-12-31, Study 103)",
        to = "gone", names = { "^combattext/HitBurstColor$", "^combattext/MissColor$" } },
}
