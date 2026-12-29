local M = require("opacity_units")

-- Layers the comic look ships off: their kinds and sizes, so their opacities have something to fade.
local LIT = { ["texture.kind"] = "grain", ["identity.kind"] = "underline", ["rail.divider.size"] = 1, ["power.texture.kind"] = "grain",
    ["name.shadow"] = true, ["amount.shadow"] = true }

local HERE = { { "^Appearance / .* / Z opacity", "three marks, the first two fainter than the last", all = true },
    M.TAG }

M.test("player", { "Appearance" }, { keys = LIT, known = M.join(HERE, M.APPEARANCE, M.OVERSHIELD) })
