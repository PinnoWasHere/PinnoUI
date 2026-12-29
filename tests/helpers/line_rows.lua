local clip = require("chat_clip")
local drawn = require("drawn")

-- What thin lines draw on the screen, a physical px at a time (docs/tasks/opacity-full.yaml).

local M = {}

-- Physical px per screen unit.
local function density()
    local _, high = GetPhysicalScreenSize()
    return high / 768
end

-- Frame f's edges l, r, t, b in physical px from the screen's top left, y down.
function M.edges(f)
    local l, r, t, b = clip.Screen(f)
    local k, top = density(), select(3, clip.Screen(UIParent))
    return l * k, r * k, (top - t) * k, (top - b) * k
end

-- The opacity textures draw on each px row of column x: row -> the strongest. The fake game leaves a frame between two px, where
-- the client snaps its textures to the grid, so a row is the nearest one.
function M.rows(textures, x)
    local rows = {}
    for _, t in ipairs(textures) do
        if drawn.drawn(t) then
            local l, r, y0, y1 = M.edges(t)
            if l <= x + 0.5 and x + 0.5 < r then
                for y = math.floor(y0 + 0.5), math.floor(y1 + 0.5) - 1 do rows[y] = math.max(rows[y] or 0, drawn.alpha(t)) end
            end
        end
    end
    return rows
end

-- The textures of view whose key holds pattern.
function M.of(view, pattern)
    local out = {}
    for key, t in pairs(view.jk) do if key:find(pattern) then out[#out + 1] = t end end
    return out
end

-- The strongest row from y0 to y1 and what the rows add up to.
function M.line(rows, y0, y1)
    local top, sum = 0, 0
    for y, a in pairs(rows) do
        if y >= y0 and y <= y1 then top, sum = math.max(top, a), sum + a end
    end
    return top, sum
end

return M
