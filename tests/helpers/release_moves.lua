-- What a player who updates finds changed since the last release on purpose, each with why. Changing a default moves everyone who
-- never touched that setting, so first try to keep the earlier value for them (Former.lua).
--
-- game: "forever" or "retail", both without it. to: the value or place it has now, so a second change of it still shows ("gone": it
-- is no longer there). new: a switch the release did not have, on for a player who updates. names: patterns for the names the
-- failing test gives. The release script empties it when it
-- writes the release's snapshot.
return {
    { why = "Full color is the preset of every player who picked no color (D44): its gold", to = "1 0.760784 0.121569",
      names = { "^instances/[%w_]+/auras%.paperCountColor$", "^instances/[%w_]+/castBloom%.custom$", "^instances/[%w_]+/castGlow%.custom$",
          "^instances/[%w_]+/castNormal%.color[123]$", "^instances/[%w_]+/happiness%.content$", "^instances/[%w_]+/rail%.box%.color$",
          "^instances/[%w_]+/rank%.elite%.ink$", "^instances/[%w_]+/swingMain%.pigment$", "^instances/[%w_]+/swingRanged%.pigment$" } },
    { why = "Full color is the preset of every player who picked no color (D44): its paper", to = "1 0.952941 0.839216",
      names = { "^instances/[%w_]+/auras%.paperColor$", "^instances/[%w_]+/power%.ghost%.color$", "^instances/[%w_]+/rail%.crest%.line%.color$",
          "^instances/[%w_]+/rail%.well%.color$", "^instances/[%w_]+/rest%.color$", "^instances/[%w_]+/swingOff%.pigment$" } },
    { why = "Full color is the preset of every player who picked no color (D44): its night ink", to = "0.0627451 0.0901961 0.227451",
      names = { "^instances/[%w_]+/body%.color$", "^instances/[%w_]+/castWell%.color$", "^instances/[%w_]+/missing%.color$",
          "^instances/[%w_]+/power%.missing%.color$", "^instances/[%w_]+/tab%.color$", "^instances/[%w_]+/trackColor$",
          "^instances/[%w_]+/window%.body%.color$", "^instances/[%w_]+/window%.rail%.color$", "^druidBars/wellColor$",
          "^minimap/wellColor$" } },
    { why = "Full color is the preset of every player who picked no color (D44): its deep night ink", to = "0.027451 0.0392157 0.101961",
      names = { "^instances/[%w_]+/field%.rest$", "^instances/[%w_]+/tickColor$" } },
    { why = "Full color is the preset of every player who picked no color (D44): its night ink under the pointer", to = "0.101961 0.141176 0.313725",
      names = { "^instances/[%w_]+/field%.typing$" } },
    { why = "Full color is the preset of every player who picked no color (D44): its red", to = "0.886275 0.196078 0.105882",
      names = { "^instances/[%w_]+/eyes%.print%.color$", "^instances/[%w_]+/plate%.color$", "^instances/[%w_]+/power%.plate%.color$" } },
    { why = "Full color is the preset of every player who picked no color (D44): its green", to = "0.309804 0.862745 0.384314",
      names = { "^instances/[%w_]+/bankedColor$", "^instances/[%w_]+/castCompleted%.color[123]$", "^instances/[%w_]+/happiness%.happy$" } },
}
