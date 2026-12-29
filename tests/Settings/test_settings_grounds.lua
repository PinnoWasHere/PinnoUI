local stub = require("stub")

-- The settings window's grounds lie under the frames over them by parentage, never by a frame level:
-- the client gives a page shown again its child frames back over a lower sibling (owner, 2026-12-21, blank
-- cards and previews on a second visit). A frame's own textures are under all its child frames.

local function inside(f, root)
    while f do
        if f == root then return true end
        f = f:GetParent()
    end
    return false
end

T.test("settings grounds: every card's art belongs to the frame that holds the card's controls", function()
    local _, ns = stub.LoadPlugin({ module = true })
    ns.Workspace.Open("player")
    local seen = 0
    for _, id in ipairs({ "player", "party", "general", "player" }) do
        ns.Workspace.Open(id)
        local page = ns.Workspace.Window().page
        for _, row in ipairs(page.rows) do
            local card = row.section
            if card then
                T.eq(card.view.layer, page.child, id .. ": the art is the page's own")
                seen = seen + 1
            end
            for _, c in ipairs(row.controls or {}) do
                if c then T.truthy(c.frame ~= page.child and inside(c.frame, page.child), id .. ": a control is under the page") end
            end
        end
    end
    T.truthy(seen > 3, "cards seen: " .. seen)
end)

T.test("settings grounds: the preview's and the column's grounds are their frames' own", function()
    local _, ns = stub.LoadPlugin({ module = true })
    ns.Workspace.Open("target")
    local win = ns.Workspace.Window()
    T.eq(win.specimenView.layer, win.specimen)
    T.eq(win.columnView.layer, win.column)
    T.eq(win.inputs.heading.view.layer, win.inputs.frame)
    local shown = 0
    for _, c in ipairs({ win.specimen:GetChildren() }) do if c:IsShown() then shown = shown + 1 end end
    T.truthy(shown > 0, "the preview's frame shows")
end)
