-- What a player who updates finds changed since the last release on purpose, each with why. Changing a default moves everyone who
-- never touched that setting, so first try to keep the earlier value for them (Former.lua).
--
-- game: "forever" or "retail", both without it. to: the value or place it has now, so a second change of it still shows ("gone": it
-- is no longer there). new: a switch the release did not have, on for a player who updates. names: patterns for the names the
-- failing test gives. The release script empties it when it
-- writes the release's snapshot.
return {
    { why = "your hits stand over your target's nameplate (owner, 2026-12-31: \"combat text needs to either be over the targeted nameplate or scrolling combat text around my character\")",
        to = "target", names = { "^combattext/foes$" } },
    { why = "healing on you scrolls around your character (the same)", to = "CENTER UIParent CENTER 150.0 98.5 108.3 x 25.0 scale 1",
        names = { "^plugin%.PinnoUI%.combattext%.heal$" } },
    { why = "damage you take scrolls around your character (the same)", to = "CENTER UIParent CENTER -150.0 98.5 108.3 x 25.0 scale 1",
        names = { "^plugin%.PinnoUI%.combattext%.hurt$" } },
}
