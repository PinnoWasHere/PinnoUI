local stub = require("stub")
local clip = require("chat_clip")
local drawn = require("drawn")

-- A preview's first showing while the client still gives a wrong place for a bar's fill and what hangs on it: on a
-- cold start the bar's texture is not loaded yet (docs/tasks/bug-preview-cold.yaml).

local function load()
    local _, ns = stub.LoadPlugin({ module = true, nameplates = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
    end })
    stub.RunTimers()
    ns.mod.db.plates = ns.mod.db.plates or {}
    ns.mod.db.plates.enabled = true
    return ns
end

-- Runs fn(settle) with every rect solved from its anchors and texts, each bar's fill sized by its value, and each fill,
-- with all that hangs on it, OFF px away until settle().
local OFF = 9000
local function misread(fn)
    local W, keep, cold, screen = stub.Widget, {}, true, clip.Screen
    clip.Screen = function(f, depth)
        local bar = f.GetParent and f:GetParent()
        if not (bar and rawget(bar, "__fill") == f) then return screen(f, depth) end
        local l, r, t, b = screen(bar, (depth or 0) + 1)
        if not l then return nil end
        local lo, hi, v = bar.__min or 0, bar.__max or 1, bar.__value or 0
        local k = hi > lo and math.max(0, math.min(1, (v - lo) / (hi - lo))) or 0
        local off = cold and OFF or 0
        return l - off, l + (r - l) * k - off, t, b
    end
    for key, side in pairs({ GetLeft = "l", GetRight = "r", GetTop = "t", GetBottom = "b" }) do
        keep[key] = W[key]
        W[key] = function(self)
            local at = drawn.own(self)
            return at and at[side] / self:GetEffectiveScale()
        end
    end
    local ok, err = pcall(fn, function() cold = false end)
    for key, f in pairs(keep) do W[key] = f end
    clip.Screen = screen
    if not ok then error(err, 0) end
end

local function frames(n)
    for _ = 1, n do
        stub.Advance(1 / 60)
        stub.RunTimersOnce()
    end
end

local function seen(ns, what)
    local w = ns.Workspace.Window().world
    T.truthy(w.frame:GetAlpha() > 0.3, what .. ": not held out of sight, " .. w.frame:GetAlpha())
    T.truthy(w.f > 0.3, what .. ": at a size to see, scale " .. w.f)
end

local function middle(ns)
    local w = ns.Workspace.Window().world
    local G = ns.Geometry
    local wl, wr = G.ScreenRect(w.frame)
    local host = next(w.at)
    local l, r = G.ScreenRect(host)
    return ((l - wl) - (wr - r)) / 2
end

local function pick(ns)
    ns.Workspace.Open("general")
    frames(5)
    ns.Workspace.Pick("plates")
    ns.Workspace.SelectTab(2)
end

T.test("cold preview: it shows while a bar's fill reads far off, and stands right once that reads right", function()
    local ns, at = load(), nil
    misread(function(settle)
        pick(ns)
        for i = 1, 60 do
            frames(1)
            if i > 8 then seen(ns, "frame " .. i) end
        end
        settle()
        frames(5)
        seen(ns, "read right")
        at = middle(ns)
    end)
    local calm = load()
    misread(function(settle)
        settle()
        pick(calm)
        frames(10)
        T.near(at, middle(calm), 1.01, "where it stands when nothing was misread")
        T.eq(ns.Workspace.Window().world.f, calm.Workspace.Window().world.f, "at the same size")
    end)
end)

T.test("cold preview: a fill misread in frames that take seconds each never makes the preview tiny", function()
    local ns = load()
    misread(function(settle)
        pick(ns)
        for i = 1, 6 do
            stub.Advance(4)
            stub.RunTimersOnce()
            T.truthy(ns.Workspace.Window().world.f > 0.3, "slow frame " .. i .. ": scale " .. ns.Workspace.Window().world.f)
        end
        settle()
        frames(5)
        seen(ns, "read right")
    end)
end)

T.test("cold preview: a fill that never reads right does not keep the measuring going", function()
    local ns = load()
    misread(function()
        pick(ns)
        frames(400)
        T.falsy(ns.Workspace.Window().measures, "it ends after some seconds")
    end)
end)
