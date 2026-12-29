-- A border as the slow way draws it: the chassis's outline moved out and in, scanned a pixel at a time
-- (Construct.Ring). Where a side runs level or upright, its stroke stands on the pixel before the side's line,
-- worked out here from the line's place alone.

-- The span of a line size px thick centered at c, moved by the least that fills the pixel c lies in.
local function span(c, size)
    local a, b = c - size / 2, c + size / 2
    local first = math.ceil(c - 1e-9) - 1
    if size >= 1 then
        if a > first then return first, first + size end
        if b < first + 1 then return first + 1 - size, first + 1 end
    else
        if a < first then return first, first + size end
        if b > first + 1 then return first + 1 - size, first + 1 end
    end
    return a, b
end

local M = { span = span }

-- The chassis's outline and how far each side moves to the stroke's outer and inner edge.
local function moves(C, W, H, cut, size, mirror, shape, offset)
    offset = offset or 0
    local body = C.Chassis(W, H, cut, mirror, shape)
    local far, near, area = {}, {}, 0
    for i, p in ipairs(body) do
        local q = body[i % #body + 1]
        area = area + p[1] * q[2] - q[1] * p[2]
    end
    local turn = area > 0 and 1 or -1
    for i, p in ipairs(body) do
        local q = body[i % #body + 1]
        local axis = p[2] == q[2] and 2 or p[1] == q[1] and 1 or nil
        far[i], near[i] = offset + size / 2, offset - size / 2
        if axis and (p[1] ~= q[1] or p[2] ~= q[2]) then
            local at, out = p[axis], axis == 2 and (p[1] - q[1]) * turn > 0 or axis == 1 and (q[2] - p[2]) * turn > 0
            local a, b = span(at + (out and offset or -offset), size)
            far[i], near[i] = out and b - at or at - a, out and a - at or at - b
        end
    end
    return body, far, near
end

-- The line the stroke is centered on, as a polygon.
function M.center(C, ...)
    local body, far, near = moves(C, ...)
    local mid = {}
    for i = 1, #body do mid[i] = (far[i] + near[i]) / 2 end
    return C.Offset(body, mid)
end

-- The stroke's outer and inner outline.
function M.outlines(C, ...)
    local body, far, near = moves(C, ...)
    return C.Offset(body, far), C.Offset(body, near)
end

function M.scan(C, ...)
    local outer, inner = M.outlines(C, ...)
    return outer and C.Ring(outer, inner) or {}
end

return M
