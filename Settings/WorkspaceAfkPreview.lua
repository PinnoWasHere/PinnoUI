-- The AFK screen page's Settings Preview (docs/tasks/afk-screen.yaml): the page at rest over the preview's world, drawn by the live code
-- (AfkLook.lua) at the screen's own size with sample texts. The live screen is not touched.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Style, WPv = ns.Daylight, ns.Geometry, ns.Style, ns.WorkspacePreview

local AP = {}
ns.WorkspaceAfkPreview = AP

-- The screen has no scale of its own.
local stage = WPv.NewStage({}, true)
local view

-- What the preview is drawn with, or nil before its first draw.
function AP.View() return view end

local function sample(token)
    local T = Daylight.Text
    local c = Style.ClassTextColor(token)
    local me = WPv.Me()
    local number, fact = ns.AfkLook.Number(T("%s quests done. That's a lot of boar livers."):format("412"))
    return { name = me.name, sub = T("Level %d"):format(me.level) .. " " .. Style.TextCode(c, me.class), away = "4:07", clock = "20:30",
        rows = { { T("Zone"), "Tarren Mill, Hillsbrad Foothills" }, { T("Experience"), "94%" }, { T("Rested"), T("%d%% of a level"):format(38) },
            { T("Played"), T("%dd %dh"):format(6, 4) } },
        head = T("Quests"), number = number, fact = fact, shown = 1, hint = T("Move or press any key to come back") }
end

local function lay()
    local frame = stage.frame
    if not view then
        local host = CreateFrame("Frame", nil, frame)
        host:SetPoint("TOPLEFT", frame, "TOPLEFT")
        view = ns.AfkLook.New(host)
    end
    local px = Geometry.Px(UIParent, 1)
    local w, h = math.floor(UIParent:GetWidth() / px + 0.5), math.floor(UIParent:GetHeight() / px + 0.5)
    view.host:SetSize(Geometry.Px(view.host, w), Geometry.Px(view.host, h))
    local token = WPv.OwnClass()
    view:Draw(sample(token), token, w, h, 0, 0)
    view:Pose(nil)
    return w, h
end

-- What a click on the page opens (WorkspaceReveal.lua).
AP.PARTS = { ns.WorkspaceReveal.Part("afk", "screen", "Screen", function(add) add(view and view.host) end) }

function AP.Draw(frame) stage.Draw(frame, lay) end
