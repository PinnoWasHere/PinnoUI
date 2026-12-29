local F = require("target_forms")

-- The Target's amount box holds every text a value of up to nine digits takes, in every health
-- format and General numbers style, abbreviated forms and their rounding edge included
-- (target_forms.lua). Nothing of it crosses a rail, amount right or left, at three UI scales.

for _, scale in ipairs({ 1, 0.64, 0.5333 }) do
    T.test(("target rail forms: up to nine digits in every format and numbers style stay clear of the rails at UI scale %s")
        :format(scale), function()
        local bad, cut = F.sweep(scale, "elite", F.NINE)
        T.eq(table.concat(bad, "\n"), "")
        T.eq(cut, 0, "no value of up to nine digits is cut")
    end)
end
