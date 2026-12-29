-- The layered rails' test helpers (docs/tasks/rail-layered.yaml), shared by the
-- test_rail_layered*.lua files. Every reading is of what the client draws: a region shown with
-- its ancestors, its effective alpha under the client's alpha rule, and its rect cut to every
-- clipping ancestor, a font string's rect being its text's (drawn.lua). require("rail_layered")
-- returns them.

local stub = require("stub")
local R = require("rail_profiles")
local TW = require("target_world")
local clip = require("chat_clip")
local drawn = require("drawn")
local Face = require("rail_face")

-- A texture has one alpha, its vertex color's or SetAlpha's, whichever came last (the client's
-- rule), in every file that reads the rails.
stub.AlphaRule = true

local M = { SCALES = { 1, 0.64, 0.5333 }, SIZES = { 1.5, 3 } }

-- The owner's Player (tests/UnitFrames/test_player_owner_profile.lua) and his saved store with the rail's
-- background off.
M.OWNER = { architecture = "v2", w = 290, h = 33.33, showName = true, showClassLabel = false,
    ["amount.align"] = "LEFT", ["amount.x"] = -21, ["amount.y"] = -28 }
M.OWNER_NO_WELL = { ["rail.well.on"] = false }
for k, v in pairs(M.OWNER) do M.OWNER_NO_WELL[k] = v end

-- The Target's ranks by the game's classification, "normal" first.
M.RANKS = { "normal", "elite", "rare", "rareelite", "worldboss" }

function M.rect(r)
    local l, rr, t, b = clip.Screen(r)
    if not l then return nil end
    return { l = l, r = rr, t = t, b = b }
end

-- The Player on profile ("defaults", "owner" or "owner, no rail background") at UI scale.
function M.player(profile, scale)
    local ns, P, f = R.load({ scale = scale })
    if profile == "owner" then R.apply(P, M.OWNER) end
    if profile == "owner, no rail background" then R.apply(P, M.OWNER_NO_WELL) end
    return ns, P, f
end

-- The Target on a mob of classification c at UI scale; returns ns, the instance and its frame.
function M.target(c, scale, o)
    local u0 = TW.mob({ classification = c, level = c == "worldboss" and -1 or 58, name = (o or {}).name })
    local _, ns = TW.load({ target = u0, before = function() stub.SetScreen(5120, 1440, scale or 0.64) end })
    TW.retarget(u0)
    local inst = ns.Player.Target
    return ns, inst, inst.Frame()
end

-- The drawn pieces of view whose key matches pattern, in px from the body's top left (x right,
-- y down), as the client draws them (cut to their clips).
function M.pieces(ns, f, view, pattern)
    local u = Face.unit(ns, f)
    local body = M.rect(f.health)
    local out = {}
    for key, tex in pairs(view.jk) do
        if key:find(pattern) and drawn.drawn(tex) then
            local t = drawn.rect(tex)
            if t then
                out[#out + 1] = { l = (t.l - body.l) / u, r = (t.r - body.l) / u, t = (body.t - t.t) / u,
                    b = (body.t - t.b) / u, tex = tex, key = key }
            end
        end
    end
    return out
end

-- The piece covering px column x and row y (their centers), or nil.
function M.at(list, x, y)
    for _, p in ipairs(list) do
        if p.l <= x + 0.5 and x + 0.5 < p.r and p.t <= y + 0.5 and y + 0.5 < p.b then return p end
    end
end

-- The body's border drawn whole on f: every ring piece drawn, and its top line covered on every
-- column along the top's straight run. Returns a list of faults.
function M.wholeBorder(ns, f, what)
    local out = {}
    local m = f.material
    local k = m.scale or 1
    local list = M.pieces(ns, f, f.health.material.view, "^mat:border")
    local W, H = f.px.W, f.px.H
    local cut = (m.cut or 0) * k
    local ring = ns.Construct.BorderRing(math.floor(W + 0.5), math.floor(H + 0.5), cut, m.border.size * k,
        f.health.material.mirror)
    if (m.border.alpha or 1) > 0 and m.border.size > 0 and #list ~= #ring then
        out[#out + 1] = ("%s: %d body border pieces drawn, the ring has %d"):format(what, #list, #ring)
    end
    local mirror = f.health.material.mirror
    local x0, x1 = mirror and 2 or math.ceil(2 * cut) + 2, mirror and W - math.ceil(2 * cut) - 2 or W - 2
    local rows = {}
    for y = -4, 3 do if M.at(list, math.floor((x0 + x1) / 2), y) then rows[#rows + 1] = y end end
    if #rows == 0 then return { what .. ": no top line" } end
    for x = x0, x1 do
        for _, y in ipairs(rows) do
            if not M.at(list, x, y) then
                out[#out + 1] = ("%s: the body's top line open at column %d row %d"):format(what, x, y)
                return out
            end
        end
    end
    return out
end

-- == The pixel model ==
--
-- The body's rect is 0..W by 0..H px from its top left (y down).

function M.body(ns, f)
    return { W = f.px.W, H = f.px.H, rect = M.rect(f.health), u = Face.unit(ns, f) }
end

-- Screen rect s as px from the body's top left (y down).
local function toPx(b, s)
    return { l = (s.l - b.rect.l) / b.u, r = (s.r - b.rect.l) / b.u, t = (b.rect.t - s.t) / b.u, b = (b.rect.t - s.b) / b.u }
end

-- Each region a rail draws by its job: the housing's strokes, well and glow, the divider, the
-- marks, and each text with its gradient twin.
function M.roles(ns, rail)
    local out, h = {}, rail.housing
    for key, tex in pairs(h.view.jk) do out["stroke " .. key] = tex end
    local tag = rail.tag
    if tag then
        for i, t in ipairs(tag.ink.quads) do out["outline " .. i] = t end
        out["tag well"], out["level box"] = tag.well, tag.box
    end
    if h.well then out.well = h.well end
    if h.bloom then for i, t in ipairs(h.bloom.pool) do out["glow " .. i] = t end end
    if h.shadow then for i, t in ipairs(h.shadow.pool) do out["shadow " .. i] = t end end
    for _, key in ipairs({ "divider", "crest", "skull" }) do if rail[key] then out[key] = rail[key] end end
    for _, key in ipairs({ "level", "name" }) do
        out[key] = rail[key]
        local tw = ns.Render.TextGradientState(rail[key])
        if tw.top then out[key .. " twin"] = tw.top end
    end
    return out
end

-- The rule (owner, 2026-12-14, D10, corrections round two): a rail is one whole housing layered
-- behind the body, and nothing cuts it. Its frame stands on whole px; its strokes are the
-- housing's ring, every piece drawn; every region it draws shows its whole rect, at its own
-- alpha times the frame's. Where the body overlaps it the body draws in front (M.levels).
-- Returns a list of faults, the first few of each kind.
function M.wholeRail(ns, f, rail, what)
    local out, seen = {}, {}
    local function fault(kind, msg)
        seen[kind] = (seen[kind] or 0) + 1
        if seen[kind] <= 2 then out[#out + 1] = what .. ": " .. msg end
    end
    if not rail.frame:IsShown() then return out end
    local b = M.body(ns, f)

    -- The frame on whole px, and its strokes the housing's ring.

    local last = rail.housing.last
    local fp = toPx(b, M.rect(rail.frame))
    local fx, fy = math.floor(fp.l + 0.5), math.floor(fp.t + 0.5)
    if math.abs(fp.l - fx) > 1e-6 or math.abs(fp.t - fy) > 1e-6 or math.abs(fp.r - math.floor(fp.r + 0.5)) > 1e-6 then
        fault("grid", ("the rail's frame off the px grid [%.3f %.3f %.3f]"):format(fp.l, fp.r, fp.t))
    end
    local k = last.scale or 1
    local ring = {}
    if (last.border.alpha or 1) > 0 and (last.border.size or 0) > 0 and last.border.color then
        ring = ns.Construct.BorderRing(math.floor(last.w + 0.5), math.floor(last.h + 0.5), (last.cut or 0) * k,
            last.border.size * k, last.side == "right", (last.inset or 0) > 0 and { inset = last.inset } or nil)
    end
    local want = {}
    for _, p in ipairs(ring) do
        want[("%d:%d:%d:%d:%.6f"):format(fx + p.x, fy + p.y, p.w, p.h, p.a * (last.border.alpha or 1))] = true
    end
    local got, n = {}, 0
    for _, tex in pairs(rail.housing.view.jk) do
        local d = drawn.drawn(tex) and drawn.rect(tex)
        if d then
            local p = toPx(b, d)
            local _, _, _, a = tex:GetVertexColor()
            got[("%d:%d:%d:%d:%.6f"):format(math.floor(p.l + 0.5), math.floor(p.t + 0.5), math.floor(p.r - p.l + 0.5),
                math.floor(p.b - p.t + 0.5), a)] = true
            n = n + 1
        end
    end
    if n ~= #ring then fault("ring", ("%d rail stroke pieces drawn, its ring has %d"):format(n, #ring)) end
    for key in pairs(want) do if not got[key] then fault("ring", "the ring's piece " .. key .. " not drawn as such") end end

    -- Each region drawn whole, at its own alpha times the frame's.

    local fa = drawn.alpha(f.frame)
    for job, r in pairs(M.roles(ns, rail)) do
        if drawn.drawn(r) then
            local own, d = drawn.own(r), drawn.rect(r)
            if own and not (d and math.abs(d.l - own.l) + math.abs(d.r - own.r) + math.abs(d.t - own.t) + math.abs(d.b - own.b) < 1e-6) then
                fault("cut " .. job, ("its %s cut by a clip"):format(job))
            end
            if math.abs(drawn.alpha(r) - r:GetAlpha() * fa) > 1e-6 then
                fault("alpha " .. job, ("its %s at alpha %.4f, the rail's %.4f"):format(job, drawn.alpha(r), r:GetAlpha() * fa))
            end
        end
    end
    return out
end

-- The faults of rail's name tag on f (Render.lua Ink.Tag): its outline whole as set, on its frame,
-- and no ancestor cutting it.
function M.wholeTag(ns, f, rail, what)
    local out, t, h = {}, rail.tag, rail.housing.last
    if not rail.frame:IsShown() then return out end
    local b = (rail == f.rankRail and f.rankBox or f.railBox).border
    local size = b.size * h.scale
    local on = size > 0 and (b.alpha or 1) > 0
    if (t.ink.on == true) ~= on then out[#out + 1] = what .. ": its outline on " .. tostring(t.ink.on) end
    if on then
        for i = 1, 4 do
            local q = t.ink.quads[i]
            if not (q and drawn.drawn(q)) then out[#out + 1] = ("%s: its outline's side %d not drawn"):format(what, i) end
        end
        local want = table.concat({ h.w, h.h, 0, size, ns.Geometry.Px(rail.frame, 1) }, ":") .. ":"
        if t.ink.key:sub(1, #want) ~= want then out[#out + 1] = ("%s: its outline %s, want %s"):format(what, t.ink.key, want) end
    end
    if t.ink.at ~= rail.frame then out[#out + 1] = what .. ": its outline off its frame" end
    local p = rail.frame
    while p do
        if p.DoesClipChildren and p:DoesClipChildren() then out[#out + 1] = what .. ": cut by a clip" end
        p = p:GetParent()
    end
    return out
end

-- The frames that hold every region a rail draws: its frame and its housing's under frame.
function M.railFrames(rail)
    return { rail.frame, rail.housing.under }
end

-- Every region the rail draws: its frame's subtree (the housing, texts and marks) and its glow.
function M.railRegions(rail)
    local out = {}
    local function walk(fr)
        for _, r in ipairs({ fr:GetRegions() }) do out[#out + 1] = r end
        for _, c in ipairs({ fr:GetChildren() }) do walk(c) end
    end
    for _, fr in ipairs(M.railFrames(rail)) do walk(fr) end
    return out
end

-- The rail drawn on the body's top border: its well, stroke and texts over the border and under the body's texts, its glow behind the
-- health bar and over the body's bloom and shadow and the frame's own level.
function M.levels(f, rail, what)
    local out = {}
    local L = f.health:GetFrameLevel()
    local under = f.health.material.under:GetFrameLevel()
    local h = rail.housing
    local border, texts = f.health.material.view.layer:GetFrameLevel(), f.text.layer:GetFrameLevel()
    for _, it in ipairs({ { h.under, "glow" }, { rail.frame, "well" }, { h.view.layer, "stroke" }, { rail.layer, "texts" } }) do
        if it[1] then
            local lv = it[1]:GetFrameLevel()
            if it[2] == "glow" then
                if not (lv < L) then out[#out + 1] = ("%s: the rail's glow at %d, not under the bar's %d"):format(what, lv, L) end
            elseif not (lv > border and lv < texts) then
                out[#out + 1] = ("%s: the rail's %s at %d, not between the border's %d and the texts' %d"):format(what, it[2], lv, border, texts)
            end
            if not (lv > under and lv > f.frame:GetFrameLevel()) then
                out[#out + 1] = ("%s: the rail's %s at %d, not over the body's soft outlines %d"):format(what, it[2], lv, under)
            end
        end
    end
    return out
end

-- One drawn region as a line: its tag, effective alpha, color, drawn rect, and a text's string
-- and font; nil when it draws nothing.
local function line(r, tag)
    local seen = drawn.drawn(r) and drawn.rect(r)
    if not seen then return nil end
    local c, font = { 0, 0, 0, 0 }, ""
    if r.GetVertexColor then c = { r:GetVertexColor() } end
    if r:GetObjectType() == "FontString" then
        c = { r:GetTextColor() }
        local file, size = r:GetFont()
        font = tostring(file) .. "/" .. tostring(size)
    end
    return ("%s %.4f %.3f,%.3f,%.3f [%.3f %.3f %.3f %.3f] %s %s"):format(tag, drawn.alpha(r), c[1] or 0, c[2] or 0, c[3] or 0,
        seen.l, seen.r, seen.t, seen.b, tostring(r.GetText and stub.Text(r) or ""), font)
end

-- What the client draws of the rails and of the body's border, flash, bloom and shadow on f, as
-- one string: each region drawn, its effective alpha, color and drawn rect, and each text's
-- string and font.
function M.picture(f)
    local lines = {}
    local function add(r, tag)
        local s = line(r, tag)
        if s then lines[#lines + 1] = s end
    end
    for _, rail in ipairs({ f.rail, f.rankRail or false }) do
        if rail then for _, r in ipairs(M.railRegions(rail)) do add(r, "rail") end end
    end
    local m = f.health.material
    for _, v in ipairs({ m.view, m.flash.view }) do
        for key, tex in pairs(v.jk) do if key:find("border") or key:find("flash") then add(tex, "border") end end
    end
    for _, layer in ipairs({ m.bloom, m.shadow }) do
        for i = 1, layer.used or 0 do add(layer.pool[i], "soft") end
    end
    table.sort(lines)
    return table.concat(lines, "\n")
end

-- Everything the client draws on f's frame but the rails, as one string.
function M.rest(f)
    local skip = {}
    for _, rail in ipairs({ f.rail, f.rankRail or false }) do
        if rail then for _, fr in ipairs(M.railFrames(rail)) do skip[fr] = true end end
    end
    local lines = {}
    local function walk(fr)
        if skip[fr] then return end
        for _, r in ipairs({ fr:GetRegions() }) do
            local s = line(r, "")
            if s then lines[#lines + 1] = s end
        end
        for _, c in ipairs({ fr:GetChildren() }) do walk(c) end
    end
    walk(f.frame)
    table.sort(lines)
    return table.concat(lines, "\n")
end

return M
