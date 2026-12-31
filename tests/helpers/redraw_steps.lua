local stub = require("stub")
local H = require("pu_harness")

-- Drives a General setting's redraw that goes over several frames (Daylight.lua, "A redraw over several frames").

local function settle() for _ = 1, 4 do stub.RunTimers() end end

-- Runs a redraw that goes over several frames to its end.
local function finish(ns)
    settle()
    for _ = 1, 500 do
        if not ns.Daylight.RedrawLeft() then return end
        local f = EnumerateFrames()
        while f do
            if f:GetParent() == nil and f:IsShown() then stub.RunOnUpdate(f, 0.05) end
            f = EnumerateFrames(f)
        end
        settle()
    end
    error("the redraw never ends")
end

-- Runs one frame of the redraw's own driver.
local function step()
    for _, d in ipairs(H.OnUpdateFrames()) do
        if d.ours and d.src:find("Daylight.lua", 1, true) then stub.RunOnUpdate(d.frame, 0.02) end
    end
end

return { settle = settle, finish = finish, step = step }
