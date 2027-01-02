local W = require("import_world")
local R = require("redraw_steps")
local settle, step = R.settle, R.step

-- The borders laid out again after a new scale (Daylight.lua, "A redraw that leaves standing shapes alone") go a few a frame, and
-- leave the buffs' icons alone once the game locks them.

-- PenUltimate UI with every part on.
local function world()
    local DUI, ns = W.load(W.file())
    DUI:Set("general", "glow", "neon")
    R.finish(ns)
    return DUI, ns
end

T.test("a raid's restrictions that start while borders wait for their turn leave the buffs' icons alone", function()
    local DUI, ns = world()
    local D, S = ns.Daylight, DUI.Style
    local late, lay, waiting, asked = D.Late, S.LayoutShell, 0, 0
    D.Late = function(f, s, ...)
        if type(s) == "table" and s.lean then waiting = waiting + 1 end
        return late(f, s, ...)
    end
    D.REDRAW_SLICE, D.HIDDEN_SLICE, D.FIRST_SLICE = 0, 0, 0          -- one call a frame
    DUI:Set("general", "scale", 1.2)
    settle()
    while waiting == 0 and D.RedrawLeft() do step() end
    T.truthy(waiting > 0, "fixture: icons wait")
    local restricted = DUI.Restricted
    DUI.Restricted = function() return true end
    S.LayoutShell = function(s) if s.lean then asked = asked + 1 end return lay(s) end
    while D.RedrawLeft() do step() end
    DUI.Restricted = restricted
    T.eq(asked, 0)
end)

-- Hundreds of borders laid out in one frame are a freeze.
for _, key in ipairs({ "uiScale", "scale", "fontScale" }) do
    T.test("no frame of a redraw for a new " .. key .. " lays out a crowd of borders", function()
        local DUI, ns = world()
        local laid, lay = 0, DUI.Style.LayoutShell
        DUI.Style.LayoutShell = function(s) laid = laid + 1 return lay(s) end
        ns.Daylight.REDRAW_SLICE, ns.Daylight.HIDDEN_SLICE, ns.Daylight.FIRST_SLICE = 0, 0, 0          -- one call a frame
        if key == "uiScale" then DUI.Pixel.SetUIScale(0.8) else DUI:Set("general", key, 1.2) end
        settle()
        T.truthy(ns.Daylight.RedrawLeft(), "fixture: it is spread")
        local most, frames = 0, 0
        while ns.Daylight.RedrawLeft() do
            laid = 0
            step()
            most, frames = math.max(most, laid), frames + 1
            T.truthy(frames < 20000, "the redraw never ends")
        end
        T.truthy(most <= 60, most .. " in one frame")
    end)
end

-- A settings preview is laid out at its live frame's scale and shown at the fit of its room.
T.test("a new scale leaves the borders of a settings preview at their live frame's width", function()
    local DUI, ns = world()
    local D, waits = ns.Daylight, {}
    local late = D.Late
    D.Late = function(f, s, ...)
        if type(s) == "table" and s.geo then waits[s] = true end
        return late(f, s, ...)
    end
    DUI:Set("general", "scale", 1.2)
    R.finish(ns)
    local one = next(waits)
    T.truthy(one and next(waits, one), "fixture: borders are laid out again")
    D.ShownShrunk(one:GetParent())
    wipe(waits)
    DUI:Set("general", "scale", 0.9)
    R.finish(ns)
    T.truthy(next(waits), "fixture: others are laid out again")
    T.eq(waits[one], nil)
end)
