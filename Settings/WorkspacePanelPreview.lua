-- Global appearance's panel preview (docs/tasks/global-links-panels.yaml): a damage meter and an
-- experience bar at their default sizes, drawn by their pages' own preview code from empty stores, so
-- every linked setting reads its global value or the default. Nothing is saved, and no live panel is touched.

local _, ns = ...
if not ns.ready then return end

local Layout, Meter, XPBar, WPv = ns.Layout, ns.Meter, ns.XPBar, ns.WorkspacePreview

local PP = {}
ns.WorkspacePanelPreview = PP

local MOVER = "meter.main"

local settings
local function stores()
    settings = settings or { meter = Layout.Fill({}, Meter.DEFAULTS, Meter.FOLLOW), xp = Layout.Fill({}, XPBar.DEFAULTS, XPBar.FOLLOW) }
    return settings.meter, settings.xp
end

local stage = WPv.NewStage({ MOVER, XPBar.KEY })
local meter, xp

-- The meter window's panel and the bar after a draw, or nil.
function PP.Meter() return meter end
function PP.XP() return xp end

local function lay()
    local WM, WX = ns.WorkspaceMeter, ns.WorkspaceXP
    local M, X = stores()
    meter = meter or WM.NewSample(stage.frame)
    xp = xp or WX.NewSample(stage.frame)
    xp.frame:SetScale(stage.Part(XPBar.KEY))
    local ms, xs = Layout.Scale(meter.frame), Layout.Scale(xp.frame)
    local w, h = WM.DrawSample(meter, M, ms, Layout.Px(M.w, ms), Layout.Px(M.h, ms), "main")
    local xw, xh = WX.SizeSample(xp, X, xs)
    local wide, tall = stage.Stack({ { frame = meter.frame, w = w, h = h }, { frame = xp.frame, w = xw, h = xh } }, WPv.APART)
    WX.DrawSample(xp, X, xs)
    return wide, tall
end

function PP.Draw(frame) stage.Draw(frame, lay) end

-- The world's height for both at their own size.
function PP.Px(s)
    local M, X = stores()
    return WPv.Tall(Layout.Px(M.h, Layout.MoverScale(MOVER)) + WPv.APART + Layout.Px(X.h, Layout.MoverScale(XPBar.KEY)), 8, s)
end

-- Calls add for the rows' ground, or for each sample whole, whose edge is what the ground leaves of it.
function PP.Ground(add) add(meter and meter.content) end
function PP.Edges(add)
    add(meter and meter.frame)
    add(xp and xp.frame)
end
