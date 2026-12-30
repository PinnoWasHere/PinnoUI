-- Daylight UI's question box (a name to type, a reload to confirm) and the game's own popups grow out of the button that asked, as
-- PinnoUI's windows do (Moves.lua; Study 085). Daylight UI and the game show, fade and hide them. The game hides its popups in one step, so
-- only their coming moves. On with every other box, behind windows.otherOn.

local _, ns = ...
if not ns.ready then return end

local Daylight, Moves, Shells = ns.Daylight, ns.Moves, ns.Shells
local DQ = Daylight.Questions

-- Whether box f wears PinnoUI's look now.
local function ours(f)
    local s = Daylight.Shells.Of(f)
    return s ~= nil and Shells.On(s)
end

local function asked(f, lasts)
    if not ours(f) then return end
    Moves.From(f, Moves.Pressed())
    Moves.Grow(f, true, lasts)
end

local function popped(f)
    if not ours(f) then return end
    Moves.From(f, Moves.Pressed(), true)
    Moves.Grow(f, true)
end

local function answered(f, lasts)
    if ours(f) then Moves.Grow(f, false, lasts) end
end

ns.me.On("Login", function()
    if DQ.Available() then DQ.Watch(asked, answered) end
    DQ.WatchGame(popped)
end)
