local M = require("opacity_units")

-- Layers the comic look ships off: their kinds and sizes, so their opacities have something to fade.
local LIT = { ["texture.kind"] = "grain", ["identity.kind"] = "underline", ["rail.divider.size"] = 1, ["power.texture.kind"] = "grain" }

-- Measured on this body too.
local HERE = { { "^Appearance / Predictions / Incoming heals opacity", "drawn here", 1, 0 },
    { "^Appearance / Fonts / Text opacity", "the health amount's", 1, 0 },
    { "^Appearance / Fonts / Text shadow opacity", "the health amount's", 1, 0 } }
local EYES = { { "^Appearance / Comic art / ", "a creature has no class art; the player's page has the same painter" },
    { "^Appearance / Impact word / ", "a creature has no class art; the player's page has the same painter" } }

M.test("target", { "Appearance" }, { keys = LIT, known = M.join(HERE, EYES, M.APPEARANCE, M.OVERSHIELD, { { "^Appearance / Fonts / ", "the player's page has the same texts" } }) })
