local stub = require("stub")

-- The Focus preview's Icons section with an NPC picked (docs/tasks/frame-icons.yaml, target-preview-type.yaml).

T.test("focus icons: an NPC in the preview wears the raid mark alone, a player his crown and flag too", function()
    local _, ns = stub.LoadPlugin({ module = true })
    local WPv, fx = ns.WorkspacePreview, {
        UnitIsPlayer = true, UnitClass = function() return "Mage", "MAGE" end,
        icons = ns.WorkspaceIcons.Sample({ marker = 4, leader = true, pvp = true }) }
    WPv.Bind(fx, { class = true, type = "player" })
    ns.Workspace.PreviewOf = function() return { lineup = "icons" } end
    T.eq(fx.icons().leader, true, "a player's crown")
    WPv.SetType("npc")
    T.eq(fx.icons().leader, nil, "an NPC's crown")
    T.eq(fx.icons().marker, 8, "an NPC's mark")
    WPv.SetType("player")
    T.eq(fx.icons().leader, true, "the player again")
end)
