-- What a player who updates finds changed since the last release on purpose, each with why. Changing a default moves everyone who
-- never touched that setting, so first try to keep the earlier value for them (Former.lua).
--
-- game: "forever" or "retail", both without it. to: the value or place it has now, so a second change of it still shows ("gone": it
-- is no longer there). new: a switch the release did not have, on for a player who updates. names: patterns for the names the
-- failing test gives. The release script empties it when it
-- writes the release's snapshot.
return {
    { why = "the combat text is new, and a new part is on for everyone until the first full release (owner, 2026-12-30)", new = true,
      names = { "^combattext/enabled$", "^combattext/hurt$", "^combattext/heal$", "^combattext/misses$" } },
    { why = "retail's healer mana list is on for a player who uses PinnoUI's party or raid frames (D39)", game = "retail", to = "true",
      names = { "^healerMana/enabled$" } },
    { why = "the healer mana list's page is new, and its fade goes while the pointer is on the list", game = "retail", new = true,
      names = { "^instances/healermana/fade/mouseover$" } },
}
