-- Junction defaults: data only. Every value is provisional and experimental until the
-- Junction Lab tunes it on the owner's display. Sizes are whole physical pixels.

local _, ns = ...
if not ns.ready then return end

ns.Recipes = ns.Recipes or {}

ns.Recipes.Junction = {
    -- Desired decorative allowance outside each body edge.
    reserve = 3,

    -- Relation config: groups, rank and the contact thresholds.
    config = {
        rank = { "health", "power", "cast", "accessory" },
        minSpan = 4,
        cornerClear = 3,
        maxGap = { mode = "hybrid", px = 16, rel = 1.0 },
    },

    -- Default visual groups by component id. A component with no group draws standalone.
    groups = {
        ["player.health"] = "player", ["player.power"] = "player", ["player.cast"] = "player",
        ["target.health"] = "target", ["target.power"] = "target", ["target.cast"] = "target",
    },

    style = "continuation",

    -- Art params. Changing one reruns only the style stage.
    art = {
        thickness = 1,
        accent = 10,
        accentMin = 4,
        accentThickness = 2,
        opacity = 1,
        blend = "BLEND",
        borders = 1,
        color = "neutral",
        colorFrom = "owner",
        fill = false,
        fillAlpha = 0.35,
        echoAlpha = 0.5,
        inset = false,
        insetAlpha = 0.6,
    },

    -- Degradation ladder, levels 0 to 6. Level k holds when every measure is at least its
    -- row's value; level 7 always holds. Each column never rises down the list.
    ladder = {
        { len = 40, short = 16, depth = 3, run = 40 },
        { len = 20, short = 10, depth = 2, run = 20 },
        { len = 12, short = 6, depth = 2, run = 12 },
        { len = 8, short = 4, depth = 1, run = 8 },
        { len = 6, short = 3, depth = 1, run = 6 },
        { len = 3, short = 2, depth = 1, run = 3 },
        { len = 1, short = 1, depth = 1, run = 1 },
    },

    -- Party and raid collective.
    collective = {
        envelope = "tile",
        quietMembers = true,
        spacing = 4,
        reserve = 3,
    },
}
