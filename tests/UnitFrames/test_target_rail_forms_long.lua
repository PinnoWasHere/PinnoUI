local stub = require("stub")
local W = require("target_world")
local A = require("target_amount")
local F = require("target_forms")
local Face = require("rail_face")

-- Ten and twelve digits: the amount's font string is its box's width, one line, so the client
-- cuts a longer text inside the box and nothing crosses a rail (target_forms.lua). The box
-- stays sized for nine digits.

for _, scale in ipairs({ 1, 0.64, 0.5333 }) do
    T.test(("target rail forms: ten and twelve digits are cut inside the amount's box, clear of the rails, at UI scale %s")
        :format(scale), function()
        local bad, cut = F.sweep(scale, "elite", F.LONG)
        T.eq(table.concat(bad, "\n"), "")
        T.truthy(cut > 0, "a long value is cut to the box")
    end)
end

-- The rails against the amount's box, within a tenth of a px, so a quarter-px shift fails. They
-- take the wider room beside the box, the pad clear of it in whole px. On the left room the rank
-- rail ends the pad before the box; on the right room the name rail starts the pad after it and
-- the rank rail ends at the top of the body's bevel. Each tag stands from there by Construct.TAG:
-- out to its fixed end and lifted. The amount is on the bar by default, so the test raises it to
-- the rails' rows.

local TOL = 0.1
local RAISED = 35 / 1.2

local function px(ns, f, x) return (x - A.rect(f.health).l) / A.unit(ns, f) end

-- The faults of the drawn rails against the amount's drawn box on f, into bad.
local function railsAtBox(ns, f, pad, what, bad)
    local fs = f.text.amount
    local k = f.px.k / 1.2
    local box = A.rect(fs)
    local bl, br = px(ns, f, box.l), px(ns, f, box.r)
    if fs:GetWidth() <= 0 or fs:CanWordWrap() then bad[#bad + 1] = what .. ": the amount has no box" end
    local rr, nr, body = Face.rect(ns, f, f.rankRail), Face.rect(ns, f, f.rail), A.rect(f.health)
    local bevel = f.px.W - math.floor((f.values.mat.cut or 0) * k + 0.5)
    local start, stop = 0, bevel
    if br > 0 and bl < bevel then
        local left, right = math.floor(bl - pad + 1e-3), math.ceil(br + pad - 1e-3)
        if left >= bevel - right then stop = math.min(bevel, left) else start = right end
    end
    local TAG, h = ns.Construct.TAG, f.railBox.geo.h
    local out, lift = math.floor(TAG.out * h + 0.5), math.floor(TAG.lift * h + 0.5)
    start, stop = start - out, stop - out
    local gotR = px(ns, f, rr.r)
    if math.abs(gotR - stop) > TOL then
        bad[#bad + 1] = ("%s: rank rail's right %.3f px, want %d (box %.3f..%.3f)"):format(what, gotR, stop, bl, br)
    end
    local drop = (body.t - rr.b) / A.unit(ns, f)
    if math.abs(drop + lift) > TOL then bad[#bad + 1] = ("%s: rank rail's bottom %.3f px off its lift"):format(what, drop + lift) end
    if f.rail.frame:IsShown() then
        local gotL = px(ns, f, nr.l)
        if math.abs(gotL - start) > TOL then
            bad[#bad + 1] = ("%s: name rail's left %.3f px, want %d"):format(what, gotL, start)
        end
    end
end

-- The default format (fullmax) and the narrow percent, so a Rare Elite's rank rail also stands
-- beside a box.
T.test("target rail forms: with Show amount on the drawn rank rail stands where the amount's box puts it, to a quarter px", function()
    local bad, beside = {}, {}
    for _, scale in ipairs({ 1, 0.64, 0.5333 }) do
        for _, c in ipairs({ "elite", "rare", "rareelite", "worldboss" }) do
            local u0 = W.mob({ classification = c, level = c == "worldboss" and -1 or 58 })
            local _, ns = W.load({ target = u0, before = function() stub.SetScreen(5120, 1440, scale) end })
            local inst = ns.Player.Target
            W.retarget(u0)
            inst.Set("showAmount", true)
            inst.Set("amount.y", RAISED)
            local f = inst.Frame()
            local pad = math.floor(ns.Style.IDENTITY_RAIL.name.pad * f.px.k / 1.2 + 0.5)
            for _, fmt in ipairs({ "fullmax", "percent" }) do
                inst.Set("healthText", fmt)
                for _, align in ipairs({ "RIGHT", "LEFT" }) do
                    inst.Set("amount.align", align)
                    for w = 368, 40, scale == 0.64 and -1 or -8 do
                        inst.Set("w", w)
                        if f.rankRail.frame:IsShown() and f.text.amount:IsShown() then
                            local key = c .. " " .. fmt
                            beside[key] = (beside[key] or 0) + 1
                            railsAtBox(ns, f, pad, ("%s %s %s %s width %d"):format(scale, c, fmt, align, w), bad)
                        end
                    end
                end
            end
            T.eq(table.concat(stub.errors, "\n"), "")
        end
    end
    local counts = {}
    for key, n in pairs(beside) do counts[#counts + 1] = key .. " " .. n end
    table.sort(counts)
    print("cases with the rank rail beside the box: " .. table.concat(counts, ", "))
    T.truthy((beside["elite fullmax"] or 0) > 0, "an Elite's rank rail stands beside the default box")
    T.truthy((beside["rareelite percent"] or 0) > 0, "a Rare Elite's rank rail stands beside the percent's box")
    T.eq(table.concat(bad, "\n"), "")
end)


T.test("target rail forms: in a fight with enforcement on, the amount's box follows its settings and touches nothing protected", function()
    local u0 = W.mob({ classification = "elite" })
    local DUI, ns = W.load({ target = u0 })
    local inst = ns.Player.Target
    W.retarget(u0)
    local f = inst.Frame()
    stub.secure = true
    stub.EnterCombat()
    for i, step in ipairs({
        function() inst.Set("showAmount", true) end,
        function() inst.Set("amount.size", 16) end,
        function() inst.Set("healthText", "valuemax") end,
        function() DUI:Set("general", "numbers", "full") end,
        function() inst.Set("showAmount", false) end,
        function() inst.Set("showAmount", true) end,
    }) do
        local ok, err = pcall(step)
        T.truthy(ok, "step " .. i .. ": " .. tostring(err))
    end
    T.truthy(f.text.amount:GetWidth() > 0 and not f.text.amount:CanWordWrap(), "the amount boxed in the fight")
    stub.LeaveCombat()
    stub.secure = false
    T.eq(table.concat(stub.errors, "\n"), "")
end)

T.test("target rail forms: an Elite at width 368 shows its rank rail beside the amount's box", function()
    local u0 = W.mob({ classification = "elite" })
    local _, ns = W.load({ target = u0 })
    local inst = ns.Player.Target
    W.retarget(u0)
    inst.Set("showAmount", true)
    inst.Set("w", 368)
    local f = inst.Frame()
    T.truthy(f.rankRail.frame:IsShown() and f.text.amount:IsShown(), "the rank rail and the amount both drawn")
end)
