-- Which Daylight UI frames PenUltimate UI reaches, and when it paints them. This file decides
-- nothing about the look. It records a view per frame and hands it to Render.

local _, ns = ...
if not ns.ready then return end

local DUI, API, Render = ns.DUI, ns.API, ns.Render

local Frames = {}
ns.Frames = Frames

-- The frame kinds PenUltimate UI paints (Paint's kinds).
Frames.KINDS = { "unit" }

-- The parts PenUltimate UI claims from Daylight UI. None yet, so Daylight UI keeps its own look
-- and PenUltimate UI paints on top.
Frames.OWNS = {}

local views = setmetatable({}, { __mode = "k" })  -- frame -> its view
local made = setmetatable({}, { __mode = "k" })   -- frame -> its kind, from FrameMade
local handles = {}                                -- Paint handles while PenUltimate UI is on

function Frames.On()
    return ns.IsOn("enabled")
end

-- Runs on every frame of a kind now and after each of Daylight UI's paints.
local function paint(frame, parts, info)
    if not (parts and parts.health) then return end
    local v = views[frame]
    if not v then
        local holder = API.Attach(frame)
        if not holder then return end
        v = Render.NewView(holder)
        v.redraw = function() Render.Draw(v) end
        views[frame] = v
    end
    v.frame, v.parts = frame, parts
    v.unit = type(info) == "string" and info or nil
    Render.Draw(v)
end
Frames.Paint = paint

-- A setting changed that only affects PenUltimate UI's own textures: draw them again at once,
-- without asking Daylight UI to repaint.
function Frames.Repaint()
    if #handles == 0 then return end
    for _, v in pairs(views) do
        if v.parts then Render.Draw(v) end
    end
end

-- Holds the paint while PenUltimate UI is on and Render has a painter; with none it would draw
-- nothing, so nothing is registered. Off hides PenUltimate UI's textures and gives any claimed part
-- back to Daylight UI at once.
function Frames.Refresh()
    if Frames.On() and Render.HasPainters() then
        if #handles == 0 then
            for _, kind in ipairs(Frames.KINDS) do
                handles[#handles + 1] = ns.me.Paint(kind, paint, { owns = Frames.OWNS })
            end
        end
    else
        for _, h in ipairs(handles) do API.Off(h) end
        wipe(handles)
        for _, v in pairs(views) do Render.HideView(v) end
    end

    -- Starting a paint paints every frame of the kind and stopping one repaints it, so only a
    -- claim needs Daylight UI's full style pass.
    if next(Frames.OWNS) then DUI.NotifyStyleChanged() end
end

-- True while the unit paint is registered (for tests and the developer tools).
function Frames.Painting() return #handles > 0 end

-- Every frame with a view now (for tests and the developer tools).
function Frames.Views() return views end

-- Every frame Daylight UI has made since PenUltimate UI loaded, by kind.
function Frames.Made() return made end

ns.me.On("FrameMade", function(kind, frame)
    made[frame] = kind
end)
