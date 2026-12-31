-- What a player who updates finds changed since the last release on purpose, each with why. Changing a default moves everyone who
-- never touched that setting, so first try to keep the earlier value for them (Former.lua).
--
-- game: "forever" or "retail", both without it. to: the value or place it has now, so a second change of it still shows ("gone": it
-- is no longer there). new: a switch the release did not have, on for a player who updates. names: patterns for the names the
-- failing test gives. The release script empties it when it
-- writes the release's snapshot.
return {
    { why = "crowd control stands beside your debuffs on an enemy's nameplate, a new choice that is on for everyone until the first full release (D39)",
        to = "true", new = true, names = { "^plates/ccBeside$" } },
    { why = "numbers stay a little longer (owner, 2026-12-31: \"can the crits and stuff linger a bit longer?\")", to = "1.8", names = { "^combattext/time$" } },
    { why = "your hits at one spot start over the middle of the screen, clear of an enemy's nameplate (owner, 2026-12-31: \"the normal damage numbers being direct center is annoying and clutters the nameplate\")",
        to = "CENTER UIParent CENTER 0.0 230.0 108.3 x 25.0 scale 1", names = { "^plugin%.PinnoUI%.combattext%.hit$" } },
    { why = "the plate under a stack count is a little taller, so the holes in 8 and 9 stay open (owner, 2026-12-31: \"the yellow tags are a bit blurry too\")",
        to = "0.46", names = { "/auras%.paperCount$", "^buffs/paperCount$", "^plates/auraCount$" } },
}
