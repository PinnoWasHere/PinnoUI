-- What a player who updates finds changed since the last release on purpose, each with why. Changing a default moves everyone who
-- never touched that setting, so first try to keep the earlier value for them (Former.lua).
--
-- game: "forever" or "retail", both without it. to: the value or place it has now, so a second change of it still shows ("gone": it
-- is no longer there). new: a switch the release did not have, on for a player who updates. names: patterns for the names the
-- failing test gives. The release script empties it when it
-- writes the release's snapshot.
return {
    { why = "boss frames, druid form bars and the focus target are on until the first full release (D39; owner, 2026-12-31)", to = "true",
      names = { "^boss/enabled$", "^druidBars/enabled$", "^focustarget/enabled$" } },
    { why = "the focus target's frame is there now, and retail's boss frames, with their own settings (one pattern: only retail has a boss)", new = true,
      names = { "^instances/[bf]o%l-[es][st]/" } },
    { why = "the chat's typing box is a dark shade of the class color", to = "0.0627451 0.0901961 0.227451", names = { "^instances/chat/field%.typing$" } },
    { why = "that shade covers the whole box", to = "1", names = { "^instances/chat/field%.wash$" } },
    { why = "words in the class color read on every panel", to = "0.826 0.826 0.832", names = { "^instances/meter_main/readoutLabel%.color$" } },
}
