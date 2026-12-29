local stub = require("stub")

-- The client's letters under an alpha gradient: they take the string's color as they are built, and are built
-- again only for another text (inferred from the owner's focus, docs/tasks/bug-focus-power-page.yaml). While
-- this is installed such a string reads back the color its letters have. Install it after the addon loads; the next load
-- undoes it.

local function install()
    local Widget = stub.Widget
    local keep = {}
    local names = { "SetText", "SetFormattedText", "SetAlphaGradient", "GetTextColor" }
    for _, name in ipairs(names) do keep[name] = rawget(Widget, name) end
    local function builds(name)
        Widget[name] = function(self, ...)
            local was = stub.Text(self)
            local done = keep[name](self, ...)
            if stub.Text(self) ~= was then self.__letters = { keep.GetTextColor(self) } end
            return done
        end
    end
    builds("SetText")
    builds("SetFormattedText")
    function Widget:SetAlphaGradient() self.__faded = true end
    function Widget:GetTextColor()
        local r, g, b, a = keep.GetTextColor(self)
        local l = rawget(self, "__faded") and rawget(self, "__letters")
        if l then return l[1], l[2], l[3], a end
        return r, g, b, a
    end
    stub.onReset = stub.onReset or {}
    table.insert(stub.onReset, function() for _, name in ipairs(names) do Widget[name] = keep[name] end end)
end

return { install = install }
