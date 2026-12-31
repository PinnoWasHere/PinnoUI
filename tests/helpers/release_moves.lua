-- What a player who updates finds changed since the last release on purpose, each with why. Changing a default moves everyone who
-- never touched that setting, so first try to keep the earlier value for them (Former.lua).
--
-- game: "forever" or "retail", both without it. to: the value or place it has now, so a second change of it still shows ("gone": it
-- is no longer there). new: a switch the release did not have, on for a player who updates. names: patterns for the names the
-- failing test gives. The release script empties it when it
-- writes the release's snapshot.
return {
    { why = "one size for the text banners, and no opacities (owner, 2026-12-30: yes to item 12)", to = "gone",
      names = { "^banners/%a+Alpha$", "^banners/%a+Size$", "^banners/%a+Glow%a+$" } },
    { why = "windows follow Global appearance, and small ones share one switch (owner, 2026-12-30: the rest can be cut)", to = "gone",
      names = { "^windows/%a+Alpha$", "^windows/%a+Color$", "^windows/%a+Size$", "^windows/%a+Source$", "^windows/%a+On$" } },
    { why = "a tooltip's border is Global appearance's (owner, 2026-12-30: item 14), and the settings' mark for it", to = "3", names = { "^tooltips/schema$" } },
    { why = "the windows settings' mark for that change", to = "9", names = { "^windows/schema$" } },
    { why = "the AFK screen is either off or on (owner, 2026-12-30)", to = "gone", names = { "^afk/%u", "^afk/form$", "^afk/time$" } },
    { why = "a speech bubble keeps its look, text size and word colors (owner, 2026-12-30: item 17)", to = "gone",
      names = { "^bubbles/%a+Alpha$", "^bubbles/%a+Color$", "^bubbles/%a+Size$" } },
}
