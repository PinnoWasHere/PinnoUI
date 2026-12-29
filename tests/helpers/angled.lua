-- Reads an angled line (Render.Angled), and any texture with moved corners, as the client draws it.

local A = {}

-- The corners of texture t: { upper left, lower left, upper right, lower right }, each { x, y }, in t's units. x counts from the side of the
-- region t hangs on, y up from that region's bottom, or from its middle for a line hung on that.
function A.Corners(t)
    local p, q, moved = { t:GetPoint(1) }, { t:GetPoint(2) }, rawget(t, "__vertexOffsets") or {}
    local function up(a) return a[5] + (a[3]:find("^TOP") and a[2]:GetHeight() or 0) end
    if p[1] == "CENTER" then
        local w, h = t:GetWidth() / 2, t:GetHeight() / 2
        p, q = { "", p[2], p[3], p[4] - w, p[5] + h }, { "", p[2], p[3], p[4] + w, p[5] - h }
    end
    local out = {}
    for i, at in ipairs({ { p[4], up(p) }, { p[4], up(q) }, { q[4], up(p) }, { q[4], up(q) } }) do
        local m = moved[i] or { 0, 0 }
        out[i] = { at[1] + m[1], at[2] + m[2] }
    end
    return out
end

local function mid(a, b) return { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 } end

-- Line t: { across, thick, low, high, inner, outer }: how thick it is with its soft edges and without, the middle of each end, and for each of its two edges
-- (left and right) how far right it lies at height y, as a function.
function A.Read(t)
    local c = A.Corners(t)
    assert(t:GetTexture():find("Line%-%d+%.tga$"), "not a line")
    local px = _G.DaylightUI.Pixel.Unit(t:GetParent())
    local dx, dy = c[1][1] - c[2][1], c[1][2] - c[2][2]
    local long = math.sqrt(dx * dx + dy * dy)
    local across = math.abs((c[4][1] - c[2][1]) * dy - (c[4][2] - c[2][2]) * dx) / long
    local thick = across - 2 * px            -- a soft px past each edge
    local soft = px * long / math.abs(dy)
    local function edge(at, by) return function(y) return at[1] + (y - at[2]) * dx / dy + by end end
    return { across = across, thick = thick, low = mid(c[2], c[4]), high = mid(c[1], c[3]), left = edge(c[2], soft), right = edge(c[4], -soft), corners = c }
end

return A
