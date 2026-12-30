-- The Daylight UI release the suite runs against. Its test harness loads from a
-- checkout at this tag (tests/pu_harness.lua). CI clones the tag; locally, point
-- DUI_ROOT at a checkout or clone it into .daylight/DaylightUI.
return {
    tag = "v3.5",
    version = "3.5",
    commit = "e40b903",
    repo = "https://github.com/dayightt/DaylightUI",
}
