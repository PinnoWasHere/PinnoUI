local secretUses = require("secret_uses")
local S = require("secret_scan")

-- The threat window's title, rows and the mob's name hand a secret on whole: each fallback tests
-- for a secret before it tests the value (review round one's advisory point). The fake secret
-- cannot trap a truth test, so the paths' source is scanned, with negative controls.

-- The paths are secret_scan.lua's "threat" group, scanned with the calls whose results are
-- game values (a client read joined by and/or would test what it returns).

T.test("threat secret: the title, row and mob name paths test a secret before any truth test or comparison", function()
    T.eq(table.concat(S.run("threat"), "\n"), "", "unguarded uses")
end)

T.test("threat secret: the scan reports the forms the review found (negative controls)", function()
    for _, src in ipairs({
        "function f(p, text)\n    text = text or \"\"\nend",
        "function f(p)\n    if p.titleRaw then g(p.titleRaw) end\nend",
        "function f(r, amount)\n    r.bar:SetValue(amount or 0)\nend",
        "function f(r, top)\n    r.bar:SetMinMaxValues(0, top or 1)\nend",
    }) do
        T.truthy(#secretUses(src, { "text", "titleRaw", "amount", "top" }) > 0, "caught: " .. src)
    end
end)
