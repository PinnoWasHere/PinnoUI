-- What a player who updates finds changed since the last release on purpose, each with why. Changing a default moves everyone who
-- never touched that setting, so first try to keep the earlier value for them (Former.lua).
--
-- game: "forever" or "retail", both without it. to: the value or place it has now, so a second change of it still shows ("gone": it
-- is no longer there). new: a switch the release did not have, on for a player who updates. names: patterns for the names the
-- failing test gives. The release script empties it when it
-- writes the release's snapshot.
return {
    { why = "K.O.! as a boss dies is new (owner, 2026-12-31, all six of Study 100), and new parts are on in pre-releases", new = true,
        names = { "^banners/bossOn$" } },
    { why = "\"Level Up!\" is a beating burst (the same): its color, the number's, and no color for the line that is gone",
        to = "0.203922 0.243137 0.25098", names = { "^banners/levelBurstColor$" } },
    { why = "the same", to = "0.0392157 0.0431373 0.0509804", names = { "^banners/levelNumberColor$" } },
    { why = "the same", to = "gone", names = { "^banners/levelTaggedColor$" } },
    { why = "a nameplate's hatch, off at first, can be seen when it is turned on (owner, 2026-12-31: \"not sure hatch does anything\")",
        to = "0.3", names = { "^plates/hatchAlpha$" } },
    { why = "the record of a minimap store's age: the strip's shadow and the buttons' color got settings of their own, and start as the map's and the text's were",
        to = "3", names = { "^minimap/schema$" } },
    { why = "the personal display wears PinnoUI's look (owner, 2026-12-31, Study 102), and new parts are on in pre-releases", new = true,
        names = { "^personal/enabled$" } },
    { why = "one leaning border round the druid bars (the same): thicker, with no rounded corner, glow or shadow",
        to = "gone", names = { "^druidBars/corner$" } },
    { why = "the same", to = "3", names = { "^druidBars/edgeSize$" } },
    { why = "the same", to = "0", names = { "^druidBars/glowAlpha$", "^druidBars/shadowAlpha$" } },
}
