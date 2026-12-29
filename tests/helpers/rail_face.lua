-- A rail's face as the player sees it over the body (docs/tasks/rail-layered.yaml): the rail's
-- frame holds its whole housing, which runs on below the face by its foot and at its bevelled
-- end by the slant's run over the foot. require("rail_face") returns the helpers.

local clip = require("chat_clip")

local M = {}

-- Screen px per px on frame f's scale.
function M.unit(ns, f) return ns.Geometry.Px(f.frame, 1) * f.frame:GetEffectiveScale() end

-- The face's screen rect { l, r, t, b } of rail on frame f (y up), or nil.
function M.rect(ns, f, rail)
    local l, r, t, b = clip.Screen(rail.frame)
    if not l then return nil end
    local face, u = rail.face or { foot = 0, run = 0 }, M.unit(ns, f)
    b = b + face.foot * u
    if face.side == "left" then l = l + face.run * u else r = r - face.run * u end
    return { l = l, r = r, t = t, b = b }
end

-- The housing's bevel over the face's height, in reference px: the slant the player sees.
function M.cut(rail)
    local last, face = rail.housing.last, rail.face
    if not (last and face and last.h and last.h > 0) then return last and last.cut end
    return last.cut * face.h / last.h
end

return M
