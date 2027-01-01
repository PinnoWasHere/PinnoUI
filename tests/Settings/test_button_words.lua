-- The words of every button on the settings pages end inside its plate.
local S = require("settings_off")

T.test("button words: they fit on every settings page", function()
    local ns = S.world(nil, true)
    local bad, seen = {}, 0
    for _, id in ipairs(ns.Workspace.Listed()) do
        S.each(ns, id, function(name, c)
            if c.kind ~= "action" or S.Hides(c) or not c.rect then return end
            seen = seen + 1
            local words = c.text:GetStringWidth() / ns.Geometry.Px(c.frame, 1)
            local room = c.rect.w - 2 * c.rect.h * ns.Style.COMIC.button.lean
            if words > room then bad[#bad + 1] = ("%s, %s: %d px of words, room for %d"):format(id, name, words, room) end
        end)
    end
    T.truthy(seen >= 20, seen .. " buttons")
    T.eq(table.concat(bad, "\n"), "")
end)
