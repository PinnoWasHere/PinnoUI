-- What a player who updates finds changed since the last release on purpose, each with why. Changing a default moves everyone who
-- never touched that setting, so first try to keep the earlier value for them (Former.lua).
--
-- game: "forever" or "retail", both without it. to: the value or place it has now, so a second change of it still shows ("gone": it
-- is no longer there). new: a switch the release did not have, on for a player who updates. names: patterns for the names the
-- failing test gives. The release script empties it when it
-- writes the release's snapshot.
return {
    { why = "yells in the hand-inked bubbles are a purer red (Study 098, 1b)", to = "0.784314 0.0901961 0.0588235", names = { "^bubbles/TextYellColor$" } },
    { why = "and creatures speak in ink, as everyone does", to = "0.0392157 0.0431373 0.0509804", names = { "^bubbles/TextNpcColor$" } },
    { why = "short messages such as a ready spell are in the comic letters until the first full release (D39; Study 096, owner, 2026-12-30)", new = true,
      names = { "^combattext/notes$" } },
    { why = "a nameplate's empty health has the unit frames' ground (owner, 2026-12-31: \"nameplate backdrop same as target and unitframes?\")",
      to = "0.0823529 0.0862745 0.101961", names = { "^plates/wellColor$" } },
    { why = "and its dots end as soon as theirs (owner, 2026-12-31: \"a lot of dots compared to the frames\")", to = "48", names = { "^plates/fadeWidth$" } },
    { why = "your name in a chat line stands on a gold tag (owner, 2026-12-31: option B)", new = true, names = { "^instances/chat/name%.tag$" } },
}
