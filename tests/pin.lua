-- The Daylight UI release the suite runs against. Its test harness loads from a
-- checkout at this tag (tests/pu_harness.lua). CI clones the tag; locally, point
-- DUI_ROOT at a checkout or clone it into .daylight/DaylightUI.
return {
    tag = "v3.4",
    version = "3.4",
    commit = "1fbce98",
    repo = "https://github.com/dayightt/DaylightUI",
}
