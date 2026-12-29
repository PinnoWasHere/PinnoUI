-- The Tooltips page's Settings Preview (docs/tasks/p3-preview-surfaces.yaml): a made-up item in the
-- tooltip look the player picked, drawn by Daylight UI's own card and box code (Daylight.Tooltips.DrawSample),
-- wearing PinnoUI's border as a live tooltip does (Tooltips.PaintSample). Exact by D17:
-- tests/Parity/test_parity_tooltips.lua. No game tooltip is made or touched.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry = ns.Daylight, ns.Geometry

local TP = {}
ns.WorkspaceTooltipPreview = TP

-- A tooltip's scale is its Size setting times General's (Tooltip Tooltip.lua:176, SampleScale). It is on no mover
-- that scales it.
local stage = ns.WorkspacePreview.NewStage({}, true)
local parts, last = {}, nil

-- What the last draw drew: { shell, frame }.
function TP.Last() return last end

local function lay()
    local host = stage.frame
    if not host.inner then
        host.inner = CreateFrame("Frame", nil, host)
        host.inner:SetPoint("TOPLEFT", host, "TOPLEFT")
        host.inner:SetSize(1, 1)
    end
    host.inner:SetScale(Daylight.Tooltips.SampleScale())
    local shell, tip = Daylight.Tooltips.DrawSample(parts, host.inner, ns.WorkspacePreview.OwnClass())
    if not shell then return false end
    local class = ns.WorkspacePreview.OwnClass()
    Daylight.Privately(host.inner, class, function() ns.Tooltips.PaintSample(shell, class) end)
    last = { shell = shell, frame = tip }
    local u = Geometry.Px(tip, 1)
    return math.floor(tip:GetWidth() / u + 0.5), math.floor(tip:GetHeight() / u + 0.5)
end

local function available() return Daylight.Tooltips.Available() and Daylight.Tooltips.SampleAvailable() end

function TP.Draw(frame)
    if available() then stage.Draw(frame, lay) end
end

-- The world's height at local scale s: what the item needs, in the look and sizes set now. It is laid out out of
-- sight the first time, for the world is sized before it is drawn in.
function TP.Height(s)
    if not stage.h and available() then
        local nest = CreateFrame("Frame", nil, UIParent)
        nest:Hide()
        stage.Show(nest)
        local _, h = stage.At(lay)
        stage.h = h
    end
    return ns.WorkspacePreview.Tall(stage.h or 0, 5, s)
end
