-- The Minimap page's Settings Preview (docs/tasks/p3-preview-surfaces.yaml): PinnoUI's map border, shadow and
-- strip drawn by the live code (Minimap.PaintSample, DressSample) on a frame of the map's size, with the texts
-- picked for the strip in a sample's values (Daylight.Minimap.SampleTexts). The game has one map and draws it in
-- one place, so a still stands in for it, and another for Daylight UI's meter while it docks between the map
-- and the strip. Exact by D17 but for the stills: tests/Parity/test_parity_minimap.lua.

local _, ns = ...
if not ns.ready then return end

local floor, max = math.floor, math.max

local Daylight, Geometry, Media, Render, Style, MM = ns.Daylight, ns.Geometry, ns.Media, ns.Render, ns.Style, ns.Minimap

local MP = {}
ns.WorkspaceMinimapPreview = MP

-- The still: a quiet ground and the game's own player arrow, at the size the map draws it.
MP.ARROW = 32

-- The map has the scale of Daylight UI's info panel, General's in it (PanelScale). The strip, the border and
-- the shadow are PinnoUI's own on the screen, at its scale.
local stage = ns.WorkspacePreview.NewStage({ "infopanel" }, true)
local map, meter, set
local texts = {}        -- Daylight UI's texts on the map: location, coords, clock and fps

-- What the preview is made of: { ring, shade, strip, mail, slots }, the map's and the meter's frames, and the map's texts.
function MP.Set() return set, map, meter, texts end

local function text(key, row)
    return { to = { page = "minimap", section = "general", row = row }, at = function(add) add(texts[key]) end }
end

-- What a click on each part opens (WorkspaceReveal.lua).
MP.PARTS = {
    { to = { page = "minimap", section = "general", row = "Map size, scale and place" }, at = function(add) add(map) end },
    text("location", "Zone name size"), text("coords", "Coordinates size"), text("clock", "Clock size"), text("fps", "Framerate size"),
    { to = { page = "minimap", section = "general", row = "Strip" }, at = function(add) add(set and set.strip) end },
    { to = { page = "minimap", section = "general", row = "Mail icon" }, at = function(add) add(set and set.mail) end },
}

local hooks
ns.WorkspacePreview.WhileOpen(function()
    hooks = Daylight.Minimap.OnLook(function(picked)

        -- A text picked by the strip's own menu shows in the page's list too.

        if picked and map and map:IsVisible() then return ns.WorkspacePreview.Soon("picked", ns.Workspace.Refresh) end
        ns.WorkspacePreview.LookChanged(stage)
    end)
end, function()
    for _, h in ipairs(hooks or {}) do Daylight.Unhook(h) end
    hooks = nil
end)

local function still(host, alpha)
    local f = CreateFrame("Frame", nil, host)
    local ground = Render.Solid(f, "BACKGROUND", 0)
    ground:SetAllPoints(f)
    Render.Paint(ground, Style.MINIMAP.still, alpha)
    return f
end

local function build(host)
    map = still(host, 1)
    map:SetPoint("TOPLEFT", host, "TOPLEFT")
    local arrow = Render.Solid(map, "ARTWORK", 0)
    arrow:SetTexture(Media.MAP_ARROW)
    arrow:SetSize(MP.ARROW, MP.ARROW)
    arrow:SetPoint("CENTER")
    meter = still(host, 0.5)
    meter:SetPoint("TOPLEFT", map, "BOTTOMLEFT")
    meter:SetPoint("TOPRIGHT", map, "BOTTOMRIGHT")
    set = MM.NewSample(host)
end

local function lay()
    local host = stage.frame
    if not map then build(host) end
    local side, token = MM.MapSize(), ns.WorkspacePreview.OwnClass()
    map:SetFrameLevel(host:GetFrameLevel() + 2)
    map:SetScale(Daylight.Minimap.PanelScale())
    map:SetSize(side, side)
    meter:SetScale(map:GetScale())
    local down = Daylight.Minimap.SampleMeter(meter)
    meter:SetShown(down > 0)
    meter:SetHeight(max(down, 1))

    -- The three hang from the map's sides; their sizes are set too, for what is laid out in them now, before the
    -- client has worked their places out.

    local wide = side * map:GetEffectiveScale() / set.strip:GetEffectiveScale()
    set.ring:SetSize(wide, wide)
    set.shade:SetSize(wide, wide)
    set.strip:SetWidth(wide)

    -- The live map, its border and its shadow are a strata under the strip. Here they share one strata, so their levels say the same.

    set.strip:SetFrameLevel(map:GetFrameLevel() + 20)

    -- The name goes back to its own font for the draw: Daylight UI sizes no text that is held.

    if texts.location then MM.ZoneOff(texts.location.text, texts.coords) end
    Daylight.Minimap.DrawMapTexts(texts, map, token)
    local zone = texts.location and texts.location.text
    if zone and texts.location:IsShown() then MM.ZoneTag(zone, map, texts.coords) elseif zone then MM.ZoneOff(zone, texts.coords) end
    MM.PaintSample(set, map, down > 0 and meter or map, token, zone)
    local words, least = Daylight.Minimap.SampleTexts(MM.PANEL, MM.SPEC, token)
    if words then MM.DressSample(set, words, least, wide, set.strip:GetHeight()) end
    local on = MM.StripOn()
    set.strip:SetShown(on)
    local gap, tall = MM.Joined() and MM.Joint() or ns.Get("minimap.gap") or 6, ns.Get("minimap.height") or 24
    if not on then gap, tall = 0, 0 end
    return floor(side / Geometry.Px(map, 1) + 0.5), floor((side + down) / Geometry.Px(map, 1) + gap + tall + 0.5)
end

function MP.Draw(frame)
    if Daylight.Minimap.SampleAvailable() then stage.Draw(frame, lay) end
end

-- The world's height at local scale s: what the shipped map, gap and strip need. Fixed, so the world does not
-- change its height as a slider that sizes the map is let go.
function MP.Height(s)
    local D = ns.DEFAULTS.minimap
    return ns.WorkspacePreview.Tall(floor(MM.MAP_SIZE / Geometry.Px(UIParent, 1) + D.gap + D.height + 0.5), 5, s)
end
