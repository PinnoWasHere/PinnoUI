-- Settings pages of Daylight UI's settings alone (WorkspaceTheirs.lua), for the parts PinnoUI has no settings of its own for:
-- data texts, loot and the flight timer. Each has its preview (DECISIONS D15).

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Theirs, Workspace, WPv = ns.Daylight, ns.Geometry, ns.WorkspaceTheirs, ns.Workspace, ns.WorkspacePreview
local DL, Rows = Daylight.LootFeed, Daylight.Rows
local REST = Theirs.REST

-- A sample's draw and height functions. make(root) gives lay(), which lays the sample out under root and answers its width and
-- height in root's units, or nil. scale() is what it is drawn at beside General's; tall is its height before it is first drawn.
local function preview(movers, scale, tall, make)
    local stage, root, lay = WPv.NewStage(movers, true), nil, nil
    local function draw()
        if not root then
            root = CreateFrame("Frame", nil, stage.frame)
            root:SetPoint("TOPLEFT", stage.frame, "TOPLEFT")
        end
        root:SetScale(scale())
        lay = lay or make(root)
        local w, h
        if lay then w, h = lay() end
        if not w then return false end
        root:SetSize(w, h)
        local px = Geometry.Px(root, 1)
        return math.ceil(w / px), math.ceil(h / px)
    end
    return function(frame) stage.Draw(frame, draw) end, function(s)
        return WPv.Tall(math.floor(tall * scale() / Geometry.Px(UIParent, 1) + 0.5), 5, s)
    end
end

local feedDraw, feedHeight = preview({ DL.MOVER }, function() return Daylight.Mover.Scale(DL.MOVER) end, 260, function(root)
    local rows = {}
    return function()
        local shown, w, h = DL.DrawSample(rows, root, ns.Style.LOOT.gap)
        for _, row in ipairs(shown or {}) do ns.LootFeed.PaintSample(row) end
        return w, h
    end
end)

local rollsDraw, rollsHeight = preview({}, function() return 1 end, 260, function(root)
    local frame, lay = Rows.Sample("Skins.rolls", root)
    if frame then frame:SetPoint("TOPLEFT", root, "TOPLEFT") end
    return lay
end)

local flightDraw, flightHeight = ns.WorkspaceBannersPreview.Of("flight")
local mapDraw, mapHeight = ns.WorkspaceMinimapPreview.Draw, ns.WorkspaceMinimapPreview.Height

Workspace.AddModule({
    id = "datatexts", label = "Data texts", subtitle = "The texts under the minimap, and the info panel around them",
    preview = { note = "texts" },
    tabs = {
        { id = "texts", label = "Texts", rows = Theirs.Rows(nil, { { "InfoPanel.data", REST } }), specimen = mapDraw, specimenHeight = mapHeight },
        { id = "panel", label = "Panel", rows = Theirs.Rows(nil, { { "InfoPanel.panel", REST } }), specimen = mapDraw, specimenHeight = mapHeight },
    },
})
Workspace.AddModule({
    id = "loot", label = "Loot", subtitle = "The feed of what you loot, and the rolls on group loot",
    tabs = {
        { id = "feed", label = "Loot feed", rows = Theirs.Rows(nil, { { "QoL.loot", REST } }), specimen = feedDraw, specimenHeight = feedHeight,
            preview = { note = "loot" } },
        { id = "rolls", label = "Loot rolls", rows = Theirs.Rows(nil, { { "Skins.rolls", REST } }), specimen = rollsDraw, specimenHeight = rollsHeight,
            preview = { note = "rolls" } },
    },
})
Workspace.AddModule({
    id = "flight", label = "Flight timer", subtitle = "The time left on a flight path, and the welcome on landing",
    preview = { note = "banner" },
    tabs = { { id = "timer", label = "Flight timer", rows = Theirs.Rows(nil, { { "QoL.flight", REST } }), specimen = flightDraw, specimenHeight = flightHeight } },
})
