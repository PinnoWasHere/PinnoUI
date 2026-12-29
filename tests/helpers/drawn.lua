local stub = require("stub")
-- Whether a region draws, as the client decides it: shown with every ancestor shown, and its
-- effective alpha (its own times every ancestor's) over 0. Pixel models in the rail tests read
-- these, so a hidden or clear parent hides what it holds. M.rect is the part of a region the
-- client draws: its rect cut to every ancestor that clips its children.

local clip = require("chat_clip")

local M = {}

function M.visible(r) return r:IsVisible() end

-- The region's own alpha (a texture's vertex alpha included) times every ancestor's.
function M.alpha(r)
    local a = r:GetAlpha()
    if rawget(r, "__ignoreParentAlpha") then return a end
    local p = r:GetParent()
    if p and p.GetEffectiveAlpha then a = a * p:GetEffectiveAlpha() end
    return a
end

function M.drawn(r) return M.visible(r) and M.alpha(r) > 0 end

-- A font string's screen rect as the client draws its text: the fake game gives a string with
-- no height of its own none, so it takes its font's size down from its top, and a string held
-- by one point takes its text's width out from that point.
local function textRect(r, l, rr, t, b)
    local es = r:GetEffectiveScale() or 1
    if t - b < 1e-9 then
        local _, size = r:GetFont()
        b = t - (type(size) == "number" and size or 0) * es
    end
    if rr - l < 1e-9 then
        local w = r:GetStringWidth()
        w = (type(w) == "number" and w or 0) * es
        local p = (rawget(r, "__points") or {})[1]
        local at = p and p[1] or "TOPLEFT"
        if at:find("RIGHT") then l = rr - w elseif at:find("LEFT") then rr = l + w else l, rr = l - w / 2, l + w / 2 end
    end
    return l, rr, t, b
end

-- The screen rect { l, r, t, b } (y up) of r before any clip cuts it, a font string's being its
-- text's (textRect); nil when it has no place or no area.
function M.own(r)
    local l, rr, t, b = clip.Screen(r)
    if not l then return nil end
    if r:GetObjectType() == "FontString" then l, rr, t, b = textRect(r, l, rr, t, b) end
    if rr <= l or t <= b then return nil end
    return { l = l, r = rr, t = t, b = b }
end

-- Rect s of region r cut to its masks that hide all outside them; nil when nothing is left.
function M.masked(r, s)
    for i = 1, s and r.GetNumMaskTextures and r:GetNumMaskTextures() or 0 do
        local mk = r:GetMaskTexture(i)
        local m = mk.bounds and M.own(mk)
        if m then s = { l = math.max(s.l, m.l), r = math.min(s.r, m.r), t = math.min(s.t, m.t), b = math.max(s.b, m.b) } end
    end
    return s and s.r > s.l and s.t > s.b and s or nil
end

-- The screen rect { l, r, t, b } (y up) of r that the client draws: M.own cut to every clipping
-- ancestor; nil when it has no place or nothing of it is left.
function M.rect(r)
    local s = M.own(r)
    if not s then return nil end
    local l, rr, t, b = s.l, s.r, s.t, s.b
    local p = r:GetParent()
    while p do
        if p.DoesClipChildren and p:DoesClipChildren() then
            local pl, pr, pt, pb = clip.Screen(p)
            if not pl then return nil end
            l, rr, t, b = math.max(l, pl), math.min(rr, pr), math.min(t, pt), math.max(b, pb)
        end
        p = p:GetParent()
    end
    if rr <= l or t <= b then return nil end
    return { l = l, r = rr, t = t, b = b }
end

-- Runs fn with the client's GetLeft, GetRight, GetTop and GetBottom on every widget, solved from
-- anchors (chat_clip) and a string's text (M.own), so the window can measure what a preview
-- draws as the client would let it.
function M.measured(fn)
    local W = stub.Widget
    local keep = { W.GetLeft, W.GetRight, W.GetTop, W.GetBottom }
    local function edge(key)
        return function(self)
            local s = M.own(self)
            if not s then return nil end
            return s[key] / (self:GetEffectiveScale() or 1)
        end
    end
    W.GetLeft, W.GetRight, W.GetTop, W.GetBottom = edge("l"), edge("r"), edge("t"), edge("b")
    local ok, err = pcall(fn)
    W.GetLeft, W.GetRight, W.GetTop, W.GetBottom = keep[1], keep[2], keep[3], keep[4]
    if not ok then error(err, 0) end
end

return M
