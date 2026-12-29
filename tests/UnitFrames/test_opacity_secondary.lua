local O = require("opacity_audit")
local M = require("opacity_units")

-- Every opacity of the target of target's, Focus, Focus target and Pet pages (opacity_audit.lua).

for _, id in ipairs({ "targettarget", "focus", "focustarget", "pet" }) do
    T.test("opacity: " .. id .. ": 100% is full and 0% is none", function()
        O.check(O.page(M.load(), id, { setup = O.lit({ Texture = "grain", ["Identity stroke"] = "underline" }) }), M.SECONDARY[id])
    end)
end
