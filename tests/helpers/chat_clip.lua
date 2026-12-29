-- Screen rects for frames of the fake game, solved from their anchors and sizes as the client
-- lays them out. The harness lays nothing out, so a test that needs Daylight UI's tab strip and
-- the lines' spot where the client puts them measures those two frames with this. A frame
-- clamped to the screen is kept on it, as the client does (Daylight UI's movers clamp every
-- frame they place, Movers.lua 130).

local M = {}

local FRAC = {
    TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 },
    RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 },
}

local function scaleOf(f) return f:GetEffectiveScale() or 1 end

-- Frame f's edges l, r, t, b in screen units (UI units times effective scale), or nil when an
-- anchor chain ends in a frame with no place. A scroll child with no points of its own hangs from
-- its scroll frame's top left, moved up by the scroll, as the client places it.
function M.Screen(f, depth)
    depth = depth or 0
    if depth > 40 then return nil end
    local es = scaleOf(f)
    if f == UIParent then return 0, f:GetWidth() * es, f:GetHeight() * es, 0 end
    local points = rawget(f, "__points") or {}
    if #points == 0 then
        local sf = f:GetParent()
        if not (sf and sf.GetScrollChild and sf:GetScrollChild() == f) then return nil end
        local sl, _, st = M.Screen(sf, depth + 1)
        if not sl then return nil end
        local t = st + (sf:GetVerticalScroll() or 0) * scaleOf(sf)
        return sl, sl + f:GetWidth() * es, t, t - f:GetHeight() * es
    end
    if points[1][1] == "ALL" then return M.Screen(points[1][2] or f:GetParent(), depth + 1) end
    local x, y = {}, {}
    for _, p in ipairs(points) do
        local rel = p[2]
        if type(rel) == "string" then rel = _G[rel] end
        rel = rel or f:GetParent()
        local rl, rr, rt, rb = M.Screen(rel, depth + 1)
        if not rl then return nil end
        local to = FRAC[p[3] or p[1]]
        local ax = rl + to[1] * (rr - rl) + (p[4] or 0) * es
        local ay = rb + to[2] * (rt - rb) + (p[5] or 0) * es
        local own = FRAC[p[1]]
        x[own[1]], y[own[2]] = ax, ay
    end
    local w, h = f:GetWidth() * es, f:GetHeight() * es
    local function solve(t, size)
        local lo, hi = t[0], t[1]
        if lo and hi then return lo, hi end
        if lo then return lo, lo + size end
        if hi then return hi - size, hi end
        if t[0.5] then return t[0.5] - size / 2, t[0.5] + size / 2 end
    end
    local l, r = solve(x, w)
    local b, t = solve(y, h)
    if not (l and b) then return nil end
    if f.IsClampedToScreen and f:IsClampedToScreen() then l, r, t, b = M.Clamp(l, r, t, b) end
    return l, r, t, b
end

-- Rect l, r, t, b (screen units) moved inside the screen, as the client keeps a frame clamped
-- to the screen: a frame past one edge slides back in by the overflow; one larger than the
-- screen keeps its left and top on the screen.
function M.Clamp(l, r, t, b)
    local es = UIParent:GetEffectiveScale() or 1
    local sw, sh = UIParent:GetWidth() * es, UIParent:GetHeight() * es
    local dx = (r > sw and sw - r or 0)
    if l + dx < 0 then dx = -l end
    local dy = (b < 0 and -b or 0)
    if t + dy > sh then dy = sh - t end
    return l + dx, r + dx, t + dy, b + dy
end

-- Gives frame f the client's GetLeft, GetRight, GetTop and GetBottom, in its own units.
function M.Measure(f)
    local function edge(i)
        return function(self)
            local e = { M.Screen(self) }
            if e[i] == nil then return nil end
            return e[i] / scaleOf(self)
        end
    end
    f.GetLeft, f.GetRight, f.GetTop, f.GetBottom = edge(1), edge(2), edge(3), edge(4)
end

-- Daylight UI's corner tab strip, its holder and the chat's lines' spot, measured.
function M.Lay(ns)
    local strip = ns.Daylight.Chat.Strip(false)
    local inst = ns.ChatPanel.Instance()
    local area = inst and (inst.area or ns.Daylight.Chat.Lines())
    if strip then M.Measure(strip) end
    local holder = ns.Daylight.Chat.Holder()
    if holder then M.Measure(holder) end
    if area then M.Measure(area) end
    return strip, area
end

-- Daylight UI's second panel, once it has one: its strip, its row and its lines' spot measured, the spot sized as the
-- client sizes it from its anchors.
function M.LaySide(ns)
    local strip, side = ns.Daylight.Chat.Strip(true), DaylightUI:GetModule("Chat").ns.Box.side
    if not (strip and side.area) then return end
    local win = ns.ChatPanel.Panel(true)
    for _, f in ipairs({ strip, strip:GetParent(), side.area, win and win.frame }) do M.Measure(f) end
    local l, r, t, b = M.Screen(side.area)
    if l then side.area:SetSize((r - l) / scaleOf(side.area), (t - b) / scaleOf(side.area)) end
end

-- f's vertical edges top and bottom in px above area's top.
function M.Above(ns, f, area)
    local _, _, t, b = ns.Geometry.ScreenRect(f)
    local _, _, at = ns.Geometry.ScreenRect(area)
    return t - at, b - at
end

return M
