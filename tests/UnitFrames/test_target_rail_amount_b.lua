local A = require("target_amount")

-- The Target's amount against its rails at every width (target_amount.lua): rareelite, worldboss.

for _, c in ipairs({ "rareelite", "worldboss" }) do
    for _, align in ipairs({ "RIGHT", "LEFT" }) do
        T.test(("target rail amount: %s, amount %s: both rails as set at every width, alive, revived, on a secret or the widest maximum")
            :format(c, align), function()
            local bad = {}
            A.sweep(c, align, bad)
            T.eq(table.concat(bad, "\n"), "")
        end)
    end
end
