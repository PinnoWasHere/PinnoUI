-- What a player who updates finds changed since the last release on purpose, each with why. Changing a default moves everyone who
-- never touched that setting, so first try to keep the earlier value for them (Former.lua).
--
-- game: "forever" or "retail", both without it. to: the value or place it has now, so a second change of it still shows ("gone": it
-- is no longer there). new: a switch the release did not have, on for a player who updates. names: patterns for the names the
-- failing test gives. The release script empties it when it
-- writes the release's snapshot.
return {
    { why = "the target's rank icon stands alone in a box at the end of its name (Study 090 A, D41): the tag with the word is gone", to = "gone",
      names = { "^instances/target/rank%.%a+%.edge$", "^instances/target/rank%.label%.", "^instances/target/rank%.[xy]$" } },
    { why = "the icon fits in that box (Study 090 A, D41)", to = "18", names = { "^instances/target/rail%.crest%.size$" } },
    { why = "that box and the light line round the tag are on for every player until the first full release (D39)", new = true,
      names = { "^instances/target/rail%.crest%.box%.on$", "^instances/target/rail%.crest%.line%.on$" } },
}
