-- Where a frame's anchors put it, as the client works it out: { l, r, t, b } in screen px from root's bottom left corner.
-- The fake game has no layout of its own. root's own place is not read; every frame on the way to it must hang on it.
local X = { LEFT = 0, RIGHT = 1 }
local Y = { BOTTOM = 0, TOP = 1 }

local function share(point, of)
    for word, v in pairs(of) do if point:find(word) then return v end end
    return 0.5
end

local function axis(size, marks)
    local a, b = marks[1], nil
    for _, m in ipairs(marks) do if m[1] ~= a[1] then b = m end end
    if b then size = (b[2] - a[2]) / (b[1] - a[1]) end
    local from = a[2] - a[1] * size
    return from, from + size
end

local function box(f, root)
    local s = 1 / _G.DaylightUI.Pixel.Unit(f)
    local w, h = f:GetWidth() * s, f:GetHeight() * s
    if f == root then return { l = 0, r = w, t = h, b = 0 } end
    local xs, ys = {}, {}
    assert(f:GetNumPoints() > 0, (f:GetName() or "a frame") .. " hangs on nothing")
    for i = 1, f:GetNumPoints() do
        local point, rel, relPoint, x, y = f:GetPoint(i)
        assert(rel and rel ~= UIParent, (f:GetName() or "a frame") .. " does not hang on the root")
        local on = box(rel, root)
        xs[i] = { share(point, X), on.l + (on.r - on.l) * share(relPoint or point, X) + (x or 0) * s }
        ys[i] = { share(point, Y), on.b + (on.t - on.b) * share(relPoint or point, Y) + (y or 0) * s }
    end
    local out = {}
    out.l, out.r = axis(w, xs)
    out.b, out.t = axis(h, ys)
    return out
end

return box
