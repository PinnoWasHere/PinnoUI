local O = require("opacity_audit")
local U = require("unit_parity")

-- The unit pages' opacities (opacity_audit.lua), in parts, a test file each. The lists of what a part does not measure are here,
-- with where it is measured, or the code that hands the value on.

local M = {}

M.FADED = { { "Fade / Faded opacity$", "how far the whole part fades out; Daylight UI's fade takes it as it is" } }
M.CHANNEL = {
    { "^Cast bar / Ticks, hatch and fault line / ", "only in a channel or a failed cast; the Party's cast bar has the same painter (test_opacity_groups.lua)" },
    { "^Cast bar / Interrupt shatter / ", "only on an interrupted cast; the Party's cast bar has the same painter (test_opacity_groups.lua)" },
}
M.PORCELAIN_CAST = { { "^Cast bar / Fill / ", "the other cast look's" }, { "^Cast bar / Track and border / ", "the other cast look's" },
    { "^Cast bar / Tracer and head / ", "the other cast look's" } }
M.SIGNATURE = { { "^Cast bar / Signature on its own / ", "rests until the cast bar stands alone; the swing timer's has the same painter" } }
M.GHOST = { { "[Gg]host opacity", "shows only from a hit until it has gone (test_player_v2.lua, test_player_power.lua)" } }
M.OVERSHIELD = { { "Overshield opacity$", "the sample has none; Player.lua gives Render.ShieldGlow the value as it is" } }
M.TAG = { "^Appearance / Aura borders / Tag opacity", "the strip behind a live time lies under a solid tag alone (AuraPaper.lua)", 1, 0, bent = 0.5 }
M.APPEARANCE = {
    M.GHOST[1],
    { "^Appearance / Power inset / Power inner glow opacity", "a blur is under 1 all through; its softness is the setting beside it", 0.972 },
    { "^Appearance / Colors / Power track opacity", "the other body's; measured there" },
    { "^Appearance / Colors / Incoming heals opacity", "the other body's; measured there" },
    { "^Appearance / Accents / ", "the other body's; measured there" },
}

-- One list of lists.
function M.join(...)
    local out = {}
    for _, list in ipairs({ ... }) do for _, x in ipairs(list) do out[#out + 1] = x end end
    return out
end

local INSIDE = { { "^Text / Name inside the body", "needs the rail off; the pet's, with no rail, has the same painter" } }
M.SECONDARY = { targettarget = M.join(M.OVERSHIELD, M.GHOST, INSIDE), focustarget = M.join(M.OVERSHIELD, M.GHOST, INSIDE), pet = M.join(M.OVERSHIELD, M.GHOST),
    focus = M.join(M.FADED, M.OVERSHIELD, M.GHOST, M.CHANNEL, M.PORCELAIN_CAST, M.SIGNATURE, INSIDE,
        { { "^Cast bar / Fade / Opacity", "the whole bar's; Daylight UI's fade takes it as it is" } }) }

-- A world with your own heals and heal absorbs drawn, as Daylight UI's rows for them turn them on.
function M.load()
    local w = O.whole(U.load({ combo = true, class = "ROGUE" }))
    w.settled = function(self) self:tick(2) end
    w.DUI:Set("UnitFrames", "colors.ownHealPaint", "custom")
    w.DUI:Set("UnitFrames", "colors.healAbsorbs", true)
    return w
end

-- Tabs of page id. o.keys: stored first. o.only: a pattern of "section / label". o.known: O.check's.
function M.test(id, tabs, o)
    T.test(("opacity: %s, %s%s: 100%% is full and 0%% is none"):format(id, table.concat(tabs, ", "), o.words and ", " .. o.words or ""), function()
        local w = M.load()
        for k, v in pairs(o.keys or {}) do w:key(id, k, v) end
        O.check(O.page(w, id, { tabs = tabs, only = function(e) return not o.only or (e.section .. " / " .. e.label):find(o.only) ~= nil end }), o.known)
    end)
end

return M
