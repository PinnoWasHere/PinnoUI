-- The Party and Raid aura rows draw at the size the page sets. A row is never shrunk to fit its
-- member; the page's icon size is the size on screen (docs/tasks/p2-party-aura-size.yaml).
local stub = require("stub")
local W = require("party_world")
local RW = require("raid_world")

local function set(ns, tile)
    return ns.PlayerAuras.For(tile.key, tile.unit, tile.description.auraRules).Set()
end

local SIZES = { 10, 16, 20, 24, 28, 32 }

-- On screen, a holder's icon width in reference px. Icons and gaps stand this far apart; room kept past the last icon
-- (Daylight.GroupAuras.Trail) moves from the gap to the width.
local function shown(ns, row, kind)
    local L = row.container.__groups[kind == "debuff" and "mine" or "buffs"].layout
    local gap, px = ns.Daylight.GroupAuras.Plan(ns.PlayerAuras.ROWS[kind], 10).gap, ns.Geometry.Px(row, 1)
    local pitch = L.elementWidth + L.elementSpacing
    T.near(pitch / px, math.floor(pitch / px + 0.5), 1e-4, kind .. ": whole px from icon to icon, so every gap is as wide")
    local icon = next(ns.GroupHeader.AuraIcons.Made(row.container))
    T.near(pitch - icon:GetWidth(), gap, 0.51 * px, kind .. ": the gap")
    return icon:GetWidth() * row:GetScale() * ns.Player.REF
end

T.test("party aura size: buffs and debuffs sharing a side draw at the set size at every setting", function()
    local _, ns = W.Load()
    local P = ns.Party
    local s = set(ns, P.Tile(1))
    P.Set("buff.count", 2)
    P.Set("debuff.count", 2)
    T.eq(P.Settings()["buff.side"], P.Settings()["debuff.side"])
    for _, size in ipairs(SIZES) do
        P.Set("buff.size", size)
        P.Set("debuff.size", size)
        T.near(shown(ns, s.buff, "buff"), size)
        T.near(shown(ns, s.debuff, "debuff"), size)
    end
    -- Buffs and debuffs size on their own.
    P.Set("buff.size", 30)
    P.Set("debuff.size", 12)
    T.near(shown(ns, s.buff, "buff"), 30)
    T.near(shown(ns, s.debuff, "debuff"), 12)
    W.Clean()
end)

T.test("party aura size: the test samples draw at the set size too", function()
    local DUI, ns = W.Load({ solo = true })
    local P = ns.Party
    DUI.SetTestMode(true)
    local s = set(ns, P.Sample(2))
    for _, size in ipairs(SIZES) do
        P.Set("buff.size", size)
        P.Set("debuff.size", size)
        for _, kind in ipairs({ "buff", "debuff" }) do
            local icon = s[kind].icons[1]
            T.truthy(icon, kind .. " sample")
            T.near(icon.frame:GetWidth() * s[kind]:GetScale() * ns.Player.REF, size)
        end
    end
    W.Clean()
end)

T.test("raid aura size: rows draw at the set size", function()
    local _, ns = RW.Load({ raid = 10 })
    local R = ns.Raid
    local s = set(ns, R.Tile(2))
    R.Set("buff.count", 2)
    R.Set("debuff.count", 2)
    R.Set("debuff.filter", "groups")
    for _, size in ipairs(SIZES) do
        R.Set("buff.size", size)
        R.Set("debuff.size", size)
        T.near(shown(ns, s.buff, "buff"), size)
        T.near(shown(ns, s.debuff, "debuff"), size)
    end
    RW.Clean()
end)
