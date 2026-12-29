local stub = require("stub")
local W = require("target_world")
local A = require("target_amount")

-- The Target's amount against its rails for every text color it offers (Solid default, Solid
-- custom, Gradient), at ten and twelve digits, plain and secret, both alignments, three UI
-- scales. A Gradient amount is drawn by a twin font string over the primary, so the model
-- measures every string that draws the text (target_amount.lua).

local MODES = {
    { "solid", { ["amount.source"] = "neutral" } },
    { "custom", { ["amount.source"] = "custom", ["amount.custom"] = { 0, 1, 0 } } },
    { "gradient", { ["amount.source"] = "class" } },
}

local function unit(c, max, health, plain)
    local u = W.mob({ classification = c, level = 58 })
    u.maxHealth, u.health = max, health
    if not plain then u.maxHealth, u.health = stub.Secret(max), stub.Secret(health) end
    u.guid = "Creature-0-1-1-1-2-0000GRAD"
    return u
end

local VALUES = { { 1234567890, 1234567890 }, { 9999999999, 999999999 }, { 999999999999, 999999999999 },
    { 123456789012, 123456789012 } }

for _, scale in ipairs({ 1, 0.64, 0.5333 }) do
    for _, mode in ipairs(MODES) do
        T.test(("target rail amount: %s text, ten and twelve digits stay clear of the rails at UI scale %s")
            :format(mode[1], scale), function()
            local _, ns = W.load({ target = W.mob({ classification = "elite" }),
                before = function() stub.SetScreen(5120, 1440, scale) end })
            local inst = ns.Player.Target
            W.retarget(W.mob({ classification = "elite" }))
            inst.Set("showAmount", true)
            inst.Set("healthText", "fullmax")

            -- The name rail draws its widest as set (D14 U4); a narrow one leaves the room to check
            -- the amount's strings against the rails.

            inst.Set("rail.maxWidth", 40)
            for k, v in pairs(mode[2]) do inst.Set(k, v) end
            local f = inst.Frame()
            local bad, seen, twins = {}, 0, 0
            for _, align in ipairs({ "RIGHT", "LEFT" }) do
                inst.Set("amount.align", align)
                for _, plain in ipairs({ true, false }) do
                    for _, v in ipairs(VALUES) do
                        W.retarget(unit("elite", v[1], v[2], plain))
                        if f.text.amount:IsShown() then
                            seen = seen + 1
                            if ns.Render.TextGradientState(f.text.amount).on then twins = twins + 1 end
                        end
                        A.faults(ns, f, ("%s %s %s %d/%d"):format(mode[1], align, plain and "plain" or "secret", v[2], v[1]), bad)
                    end
                end
            end
            T.truthy(seen > 0, "the amount shows")
            T.truthy((mode[1] == "gradient") == (twins > 0), "the twin draws exactly when the text is a Gradient")
            T.eq(table.concat(bad, "\n"), "")
            T.eq(table.concat(stub.errors, "\n"), "")
        end)
    end
end

-- The twin keeps its primary's box and gives it up with it.
T.test("target rail amount: the gradient twin mirrors the box and clears with it", function()
    local _, ns = W.load({ target = W.mob({ classification = "elite" }) })
    local inst = ns.Player.Target
    W.retarget(W.mob({ classification = "elite" }))
    inst.Set("showAmount", true)
    inst.Set("amount.source", "class")
    local f = inst.Frame()
    W.retarget(unit("elite", 999999999999, 999999999999))
    local fs = f.text.amount
    local top = ns.Render.TextGradientState(fs).top
    T.truthy(fs:GetWidth() > 0 and not fs:CanWordWrap(), "the primary is boxed")
    T.eq(top:GetWidth(), fs:GetWidth(), "the twin's width")
    T.eq(top:CanWordWrap(), fs:CanWordWrap(), "the twin's word wrap")
    inst.Set("showAmount", false)
    T.eq(top:GetWidth(), fs:GetWidth(), "the twin's width after the box goes")
    inst.Set("showAmount", true)
    inst.Set("w", 100)
    T.eq(top:GetWidth(), fs:GetWidth(), "the twin's width after a resize")
end)
