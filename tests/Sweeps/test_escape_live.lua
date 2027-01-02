local D = require("lag_drag")
local stub = require("stub")

-- Escape in a number box draws the live frame back (docs/tasks/bug-escape-live.yaml). A page that
-- reads the saved settings themselves, not a detached copy, restores through the component's set.

local function width(module, name, setup)
    local r = D.escape(module, name, nil, setup)
    T.truthy(r.typed ~= r.start, name .. ": the typing changed the value")
    T.eq(r.after, r.start, name .. ": the value is back")
    T.eq(table.concat(r.stale, ", "), "", name .. ": the live frame and the preview draw the start value")
end

T.test("escape live: the Player's Width stepper, at its default and at a stored value", function()
    width("player", "player / Layout / Width")
    width("player", "player / Layout / Width", function(ns) ns.Player.Set("w", 367) end)
end)

T.test("escape live: the Player frame itself is as wide as before", function()
    local _, ns = stub.LoadPlugin({ module = true })
    ns.Daylight.SetOwn("player.enabled", true)
    ns.Player.Set("w", 367)
    ns.Workspace.Open("player")
    ns.Workspace.SelectTab(2)
    local box
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and c.kind == "slider" and c.o.label == "Width" then box = c.field end
        end
    end
    local before = _G.PenUltimateUIPlayerFrame:GetWidth()
    box:SetFocus()
    box:SetText("420")
    box:GetScript("OnTextChanged")(box, true)
    T.truthy(_G.PenUltimateUIPlayerFrame:GetWidth() > before, "the typing drew")
    box:GetScript("OnEscapePressed")(box)
    T.eq(_G.PenUltimateUIPlayerFrame:GetWidth(), before)
end)
