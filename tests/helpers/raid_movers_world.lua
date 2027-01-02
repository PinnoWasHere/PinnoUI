-- The raid movers' test world: rosters, places and handles, for tests/UnitFrames/test_raid_movers*.lua.

local stub = require("stub")
local W = require("raid_world")
local clip = require("chat_clip")

local PRE = "plugin.PenUltimateUI."
local OLD = PRE .. "raid"
local KEYS = { [10] = PRE .. "raid10", [20] = PRE .. "raid20", [40] = PRE .. "raid40" }
local DAYLIGHT = { "unitframes.raid", "unitframes.raid20", "unitframes.raid40" }

local function roster(n)
    stub.groupSize = n
    stub.FireEvent("GROUP_ROSTER_UPDATE")
end

-- Frame f's edges from the screen's center, in UIParent units.
local function edges(f)
    local l, r, t, b = clip.Screen(f)
    local es, x, y = UIParent:GetEffectiveScale(), UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    return l / es - x, r / es - x, t / es - y, b / es - y
end

local function center(f)
    local l, r, t, b = edges(f)
    return (l + r) / 2, (t + b) / 2
end

-- Where the live raid's first group starts, from the screen's center, and the raid's scale.
local function groups(R)
    local l, r, t, b = edges(R.Holder())
    local corner = R.Header(1):GetPoint(1)
    return corner:find("LEFT") and l or r, corner:find("TOP") and t or b, R.Holder():GetScale()
end

local function near(what, x, y, wantX, wantY)
    T.near(x, wantX, 0.01, what .. " x")
    T.near(y, wantY, 0.01, what .. " y")
end

-- The live raid hangs on size n's handle, whose center is x, y when given.
local function on(R, n, what, x, y)
    local l, r, t, b = edges(R.Spot(n))
    local corner = R.Header(1):GetPoint(1)
    local gx, gy = groups(R)
    near(what .. ": the groups", gx, gy, corner:find("LEFT") and l or r, corner:find("TOP") and t or b)
    if not x then return end
    T.near((l + r) / 2, x, 1, what .. " x")
    T.near((t + b) / 2, y, 1, what .. " y")
end

-- Where the one box main had for every size drew the first group: every group shown, centered on x, y (the
-- first spot when left out), kept on the screen.
local function was(R, x, y)
    local box = CreateFrame("Frame", nil, UIParent)
    box:SetScale(R.Holder():GetScale())
    box:SetSize(R.Holder():GetSize())
    box:SetClampedToScreen(true)
    x, y = x or -UIParent:GetWidth() * 0.3, y or 160
    box:SetPoint("CENTER", UIParent, "CENTER", x / box:GetScale(), y / box:GetScale())
    local l, r, t, b = edges(box)
    local corner = R.Header(1):GetPoint(1)
    return corner:find("LEFT") and l or r, corner:find("TOP") and t or b
end

local function held(R, x, y, what)
    local gx, gy = groups(R)
    near(what, gx, gy, was(R, x, y))
end

-- The next session on what this one saves.
local function reload()
    stub.FireEvent("PLAYER_LOGOUT")
    return W.Load({ raid = 10, saved = _G.DaylightUIDB })
end

local function enable(ns)
    ns.Daylight.SetOwn("raid.enabled", true)
    stub.RunTimers()
end

local function shown(DUI, key)
    local h = DUI.Movers.Handle(key)
    return h ~= nil and h:IsShown()
end

local function done(DUI)
    if DUI.Movers.unlocked then DUI.Movers.Lock() end
    stub.groupSize = nil
    stub.RunTimers()
    W.Clean()
end

local WAYS = { { "down", "right", "TOPLEFT" }, { "down", "left", "TOPRIGHT" }, { "up", "right", "BOTTOMLEFT" },
    { "up", "left", "BOTTOMRIGHT" } }

local function grow(R, way, direction)
    for _, n in ipairs(R.SIZES) do
        R.Set("growV", way[1], n)
        R.Set("growH", way[2], n)
        R.Set("direction", direction, n)
    end
end

return {
    PRE = PRE, OLD = OLD, KEYS = KEYS, DAYLIGHT = DAYLIGHT, roster = roster, edges = edges, center = center,
    groups = groups, near = near, on = on, was = was, held = held, reload = reload, enable = enable,
    shown = shown, done = done, WAYS = WAYS, grow = grow,
}
