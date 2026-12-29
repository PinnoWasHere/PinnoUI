local stub = require("stub")
local W = require("target_world")
local A = require("target_amount")

-- The Target's amount in every health format and every General numbers style against its rails
-- (docs/tasks/p1-target-rail-two.yaml, corrections round three), for test_target_rail_forms_*.
-- The amount's width is the test's own model (target_amount.lua) on the text the font string
-- shows, cut at the font string's width when the client cuts it.

local M = {}

M.STYLES = { "short", "exact", "full", "upto" }

-- Maximum and health pairs of one to nine digits: all 9s (the rounding edge), all 8s and the
-- lowest, at full health; then a nine-digit maximum with lower health at each rounding edge.
M.NINE = {}
for d = 1, 9 do
    for _, s in ipairs({ ("9"):rep(d), ("8"):rep(d), "1" .. ("0"):rep(d - 1) }) do
        M.NINE[#M.NINE + 1] = { tonumber(s), tonumber(s) }
    end
end
for _, h in ipairs({ 999, 9999, 99999, 999999, 9999999, 99999999 }) do M.NINE[#M.NINE + 1] = { 999999999, h } end

M.LONG = { { 1234567890, 1234567890 }, { 9999999999, 9999999999 }, { 9999999999, 999999999 },
    { 999999999999, 999999999999 }, { 123456789012, 123456789012 } }

local function unit(c, max, health)
    local u = W.mob({ classification = c, level = c == "worldboss" and -1 or 58 })
    u.maxHealth, u.health = stub.Secret(max), stub.Secret(health)
    u.guid = "Creature-0-1-1-1-2-0000FORMS"
    return u
end

-- Every format, style and alignment at UI scale scale, for rank c, over the value pairs in
-- values. Returns the overlaps and the number of cases where the amount was cut to its box.
function M.sweep(scale, c, values)
    local DUI, ns = W.load({ target = W.mob({ classification = c }), before = function() stub.SetScreen(5120, 1440, scale) end })
    local inst = ns.Player.Target
    W.retarget(W.mob({ classification = c }))
    inst.Set("showAmount", true)

    -- The name rail draws its widest as set (D14 U4); a narrow one leaves the room to check the
    -- amount's box against the rails.

    inst.Set("rail.maxWidth", 40)
    local f = inst.Frame()
    local bad, cut, seen = {}, 0, 0
    for _, style in ipairs(M.STYLES) do
        DUI:Set("general", "numbers", style)
        for _, fmt in ipairs(ns.Player.HEALTH_FORMATS) do
            inst.Set("healthText", fmt)
            for _, align in ipairs({ "RIGHT", "LEFT" }) do
                inst.Set("amount.align", align)
                for _, v in ipairs(values) do
                    W.retarget(unit(c, v[1], v[2]))
                    local fs = f.text.amount
                    if fs:IsShown() then
                        seen = seen + 1
                        local text = stub.Text(fs) or ""
                        local set = fs:GetWidth()
                        if not fs:CanWordWrap() and set > 0 and #text * 7 > set + 1e-6 then cut = cut + 1 end
                    end
                    A.faults(ns, f, ("%s %s %s %s %d/%d"):format(scale, style, fmt, align, v[2], v[1]), bad)
                end
            end
        end
    end
    T.truthy(seen > 0, "the amount shows")
    T.eq(table.concat(stub.errors, "\n"), "")
    return bad, cut
end

return M
