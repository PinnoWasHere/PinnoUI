local W = require("import_world")
local stub = require("stub")
local R = require("redraw_steps")
local finish = R.finish

-- After frames change their size or their scale, a General setting's redraw (Daylight.lua, "A redraw that leaves standing shapes
-- alone") leaves every slanted end, shadow and glow it asks for where placing all of them again puts them.

local function points(t)
    local out = { tostring(t:IsShown()), ("%.3f %.3f"):format(t:GetWidth() or 0, t:GetHeight() or 0) }
    for i = 1, t:GetNumPoints() do
        local p, rel, q, x, y = t:GetPoint(i)
        out[#out + 1] = ("%s %s %s %.3f %.3f"):format(p, tostring(rel), q, x or 0, y or 0)
    end
    return table.concat(out, ", ")
end

-- PenUltimate UI with every part on, and what the two functions were given: { frame = true }, { set = shell }.
local function world()
    local DUI, ns = W.load(W.file())
    local S = DUI.Style
    DUI:Set("general", "glow", "neon")
    local slants, rings = {}, {}
    local laySlant, layRing = S.LayoutSlant, S.PlaceSoftRing
    S.LayoutSlant = function(f, ...)
        if S.GetSlant(f) then slants[f] = true end
        return laySlant(f, ...)
    end
    S.PlaceSoftRing = function(s, set, ...)
        rings[set] = s
        return layRing(s, set, ...)
    end
    finish(ns)
    DUI:Set("general", "shadowAlpha", 0.31)
    finish(ns)
    return DUI, slants, rings, ns
end

-- A redraw, with slants and rings what it asked to be placed.
local function redraw(DUI, slants, rings, ns)
    wipe(slants)
    wipe(rings)
    DUI:Set("general", "shadowAlpha", 0.44)
    finish(ns)
    local n = 0
    for _ in pairs(slants) do n = n + 1 end
    for _ in pairs(rings) do n = n + 1 end
    T.truthy(n > 100, "fixture: it asked for " .. n)
end

local function look(S, slants, rings)
    local out = {}
    for f in pairs(slants) do
        for i, clip in ipairs(S.GetSlant(f).clips) do
            for _, kind in ipairs({ "masked", "stopped" }) do
                for side, m in pairs(clip[kind] or {}) do out[{ f, i, kind, side }] = { m, points(m) } end
            end
        end
    end
    for set, s in pairs(rings) do
        for key, t in pairs(set) do out[{ s, key }] = { t, points(t) } end
    end
    return out
end

-- Has Daylight UI place all of it again and counts what moved.
local function moved(DUI, slants, rings)
    local S = DUI.Style
    local before, n, first = look(S, slants, rings), 0, nil
    for _, s in pairs(rings) do if s.geo and s.opts then S.LayoutShell(s) end end
    for f in pairs(slants) do S.LayoutSlant(f) end
    for _, x in pairs(before) do
        local now = points(x[1])
        if now ~= x[2] then n, first = n + 1, first or x[2] .. " -> " .. now end
    end
    return n, first
end

local CHANGES = {
    { "a wider and higher frame", function(f) f:SetSize((f:GetWidth() or 0) * 1.37 + 3, (f:GetHeight() or 0) * 1.21 + 2) end },
    { "a smaller scale", function(f) f:SetScale(0.8) end },
    { "a lower frame at a larger scale", function(f)
        f:SetScale(1.3)
        f:SetHeight((f:GetHeight() or 0) * 0.7 + 1)
    end },
}

for _, change in ipairs(CHANGES) do
    T.test("after " .. change[1] .. " a redraw leaves each slant, shadow and glow where it belongs", function()
        local DUI, slants, rings, ns = world()
        local frames = {}
        for f in pairs(slants) do frames[f] = true end
        for _, s in pairs(rings) do if s.opts then frames[s:GetParent()] = true end end
        local many = 0
        for f in pairs(frames) do
            change[2](f)
            many = many + 1
        end
        T.truthy(many > 40, "fixture: " .. many .. " frames")
        redraw(DUI, slants, rings, ns)
        local n, first = moved(DUI, slants, rings)
        T.eq(n, 0, "moved when placed again, the first " .. tostring(first))
    end)
end

-- Daylight UI's own redraw puts the scale on some frames after their borders.
for _, scale in ipairs({ 0.8, 1.2 }) do
    for _, whole in ipairs({ true, false }) do
        T.test(("Daylight UI's scale at %.1f leaves each shape where it belongs, %s"):format(scale, whole and "in one redraw" or "spread over frames"), function()
            local DUI, slants, rings, ns = world()
            wipe(slants)
            wipe(rings)
            DUI:Set("general", "scale", scale)
            if whole then DUI.NotifyStyleChanged() end          -- asked for by more than the setting, so it is not spread
            finish(ns)
            local off = 0
            for set, s in pairs(rings) do
                if s.dirty then rings[set], off = nil, off + 1 end          -- laid out when next shown
            end
            for f in pairs(slants) do
                local s = DUI.Style.GetShell(f)
                if s and s.dirty then slants[f] = nil end
            end
            T.truthy(off > 0 and next(rings), "fixture: hidden and shown shapes")
            local n, first = moved(DUI, slants, rings)
            T.eq(n, 0, "moved when placed again, the first " .. tostring(first))
        end)
    end
end

T.test("after a new scale of the whole screen a redraw leaves each slant, shadow and glow where it belongs", function()
    local DUI, slants, rings, ns = world()
    UIParent:SetScale(0.9)
    redraw(DUI, slants, rings, ns)
    local n, first = moved(DUI, slants, rings)
    T.eq(n, 0, "moved when placed again, the first " .. tostring(first))
end)
