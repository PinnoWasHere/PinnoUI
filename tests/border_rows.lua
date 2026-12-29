-- What a border's pieces cover, pixel by pixel, beside what Construct.BorderRing draws for the chat and the meters (D25).

local clip = require("chat_clip")

local M = {}

-- The pixels of textures list round region at, "x:y" in px from its top left, y down -> the covered share (a texture's alpha). Pieces
-- that overlap cover as the client blends them.
function M.pixels(ns, list, at)
    local u = ns.Geometry.Px(UIParent, 1) * UIParent:GetEffectiveScale()
    local l, _, t = clip.Screen(at)
    local out = {}
    for _, r in pairs(list) do
        if r:IsShown() then
            local a = select(4, r:GetVertexColor()) * r:GetAlpha()
            local x0, x1, y0, y1 = clip.Screen(r)
            local px = { (x0 - l) / u, (x1 - l) / u, (t - y0) / u, (t - y1) / u }
            for i, v in ipairs(px) do
                px[i] = math.floor(v + 0.5)
                T.near(v, px[i], 0.021, "a piece's side on a whole pixel, but for the hair (Render.lua, HAIR)")
            end
            for x = px[1], px[2] - 1 do
                for y = px[3], px[4] - 1 do
                    local key = x .. ":" .. y
                    out[key] = 1 - (1 - (out[key] or 0)) * (1 - a)
                end
            end
        end
    end
    return out
end

-- The pixels of a border size px wide on a W by H px box, as the chat's are drawn.
function M.ring(ns, W, H, size)
    local out = {}
    for _, r in ipairs(ns.Construct.BorderRing(W, H, 0, size)) do
        for x = r.x, r.x + r.w - 1 do for y = r.y, r.y + r.h - 1 do out[x .. ":" .. y] = r.a end end
    end
    return out
end

-- got is the chat's border of size px on a W by H px box, but for a corner pixel where two rows covered in part meet outside the filled
-- ones, or two sides under 1 px thick meet.
function M.same(ns, got, W, H, size, what)
    local want = M.ring(ns, W, H, size)
    local near, far = ns.Construct.Band(size), ns.Construct.Band(size, false, true)
    local x0, x1 = near.from - 1, far.to
    local left, bad = {}, {}
    if size < 1 then
        for _, x in ipairs({ -1, W - 1 }) do for _, y in ipairs({ -1, H - 1 }) do left[x .. ":" .. y] = true end end
    end
    for _, x in ipairs({ { x0, near.before }, { x1, far.after } }) do
        for _, y in ipairs({ { x0, near.before }, { x1, far.after } }) do
            if x[2] > 0 and y[2] > 0 then
                left[(x[1] == x1 and W + x1 or x[1]) .. ":" .. (y[1] == x1 and H + x1 or y[1])] = true
            end
        end
    end
    local function look(a, b)
        for key in pairs(a) do
            if not left[key] and math.abs((a[key] or 0) - (b[key] or 0)) > 1e-4 then
                bad[#bad + 1] = ("%s want %.2f got %.2f"):format(key, want[key] or 0, got[key] or 0)
            end
        end
    end
    look(want, got)
    look(got, want)
    T.eq(#bad, 0, what .. ": " .. #bad .. " pixels differ: " .. table.concat(bad, ", ", 1, math.min(6, #bad)))
end

-- The textures of box edges o (Render.Edges).
function M.edges(o)
    local out = { o.top, o.bottom, o.left, o.right }
    for _, t in pairs(o.soft) do out[#out + 1] = t end
    return out
end

return M
