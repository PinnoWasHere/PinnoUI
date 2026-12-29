local stub = require("stub")
local W = require("plates_world")

-- An enemy plate's rail narrower than its slant (docs/tasks/p3-window-reach-review2.md finding 2):
-- 1x scale, a fixed rail 30 px long and 10 px tall, the default 25 px level compartment and a 5 px
-- slant, 5.5 px over the foot. The rail's bottom side collapses, and its outline still closes inside the rail.

T.test("plates: a rail whose bevel collapses still draws its whole outline", function()
    local DUI, ns = W.load({ before = function() stub.SetScreen(1366, 768, 1) end })
    DUI:Set("Nameplates", "scale", 1)
    DUI:Set("Nameplates", "height", 16)
    stub.RunTimers()
    local p = W.show("nameplate1", W.mob("Imp", { level = 56 }))
    local s = ns.Plates.States()[p]
    for _, len in ipairs({ 29, 30, 31, 32 }) do
        ns.mod.db.plates.railHeight = 10
        ns.mod.db.plates.other = { railWidth = "length", railLength = len }
        ns.Plates.Repaint()
        stub.RunTimers()
        T.eq(s.k, 1, "1x scale")
        T.truthy(s.rail:IsShown(), len .. ": the rail shows")
        local lines = W.Outline(s.railHousing)
        T.truthy(#lines >= 4, len .. ": its outline is drawn: " .. #lines)
        -- The sharp corner of a slant wider than the rail reaches a little past it.
        local right = W.OutlineRight(s.railHousing, s.railSpec.w * s.u) / s.u
        T.truthy(right <= s.railSpec.w + 4, len .. ": it ends with the rail: " .. right .. " of " .. s.railSpec.w)
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)
