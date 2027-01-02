-- The preview parity comparer (D17, docs/DECISIONS.md): what a live frame draws against what its
-- Settings Preview draws, piece by piece. A side is
--   { frames = { frame, ... }, from = { [frame] = frame }, skip = { [frame] = true },
--     alpha = { [frame] = its parents' }, names = { name = table or widget, ... }, unit = scale }
-- frames[1] is the unit's own frame: every rectangle is measured from its top left. unit is the effective
-- scale one unit is measured at: a live side's is the screen's, a preview's the screen's times the world's
-- fit (P.Screen), so the fit alone is let be and a wrong scale of any part shows. Without it each part is
-- measured in units of its own. The rest are what stands beside it (a cast bar's
-- holder); from gives one a frame of its own to be measured from, for a part on its own mover. skip
-- leaves a frame and all under it out. names are the tables the frame keeps its parts in; a piece is
-- called by its path in them. What holds the frames counts: a hidden parent hides a side, a clipping one cuts it, a clear one
-- fades it (alpha says what the parents' alpha is in its place).
--
-- A piece is anything the client paints: a texture, a text, a status bar's fill, a cooldown's
-- sweep. One that is hidden, clear, empty or cut away by a clip counts as absent. The fake game
-- lays nothing out, so rectangles are solved here from anchors and sizes; a bar's fill and what
-- hangs from it follow the bar's value. A secret value is read plain, as the client draws it. A region
-- with no point at all draws nothing in the client; one that has points this file cannot solve is
-- never equal to anything ("unresolved"), since nothing is known of it.
--
-- P.Diff(live, preview, tol) -> { { name, kind, words, what, live, preview }, ... }, empty when both draw
-- the same. words: the properties that differ, or "missing" (live alone draws it), "extra", "unresolved"
-- or "order" (of two pieces that overlap, another is on top); what is words as text. a and b: the two
-- pieces themselves, for a property that differs. tol: px a place or a
-- size may differ by; a share, a color or a crop has its own.

local plain = require("stub").Plain

local P = {}

local abs, max, min = math.abs, math.max, math.min

local FRAC = {
    TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 },
    RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 },
}

-- == Geometry ==

-- The share of status bar f that is filled, now.
local function share(f)
    local t = rawget(f, "__timer")
    if t then
        local d, dir = t[1], t[3]
        local total = plain(d:GetTotalDuration())
        if not total or total <= 0 then return 0 end
        local left = plain(d:GetRemainingDuration())
        local v = dir == Enum.StatusBarTimerDirection.RemainingTime and left or total - left
        return max(0, min(1, v / total))
    end
    local lo, hi, v = plain(rawget(f, "__min") or 0), plain(rawget(f, "__max") or 0), plain(rawget(f, "__value") or 0)
    if hi <= lo then return 0 end
    return max(0, min(1, (v - lo) / (hi - lo)))
end

local Solver = {}
Solver.__index = Solver

-- Effective scale of w, kept for the pass.
function Solver:scale(w)
    local s = self.scales[w]
    if not s then
        if rawget(w, "__ignoreScale") then
            s = w.__scale
        else
            local p = rawget(w, "__parent")
            s = (w.__scale or 1) * (p and self:scale(p) or 1)
        end
        self.scales[w] = s
    end
    return s
end

local NOWHERE = {}

-- A letter's width, as the fake game measures texts.
local LETTER = 7

-- w's edges { l, r, t, b } in screen units (y up), or nil when an anchor chain ends in nothing.
function Solver:rect(w)
    local r = self.rects[w]
    if r == nil then
        self.rects[w] = NOWHERE
        r = self:solve(w) or NOWHERE
        self.rects[w] = r
    end
    if r == NOWHERE then return nil end
    return r
end

function Solver:solve(w)
    local es = self:scale(w)
    if w == UIParent then return { 0, w:GetWidth() * es, w:GetHeight() * es, 0 } end
    local parent = rawget(w, "__parent")

    -- A bar's fill covers its share of the bar.

    if parent and rawget(parent, "__fill") == w then
        local b = self:rect(parent)
        if not b then return nil end
        local v = share(parent)
        if rawget(parent, "__orientation") == "VERTICAL" then
            local tall = (b[3] - b[4]) * v
            if rawget(parent, "__reverse") then return { b[1], b[2], b[3], b[3] - tall } end
            return { b[1], b[2], b[4] + tall, b[4] }
        end
        local wide = (b[2] - b[1]) * v
        if rawget(parent, "__reverse") then return { b[2] - wide, b[2], b[3], b[4] } end
        return { b[1], b[1] + wide, b[3], b[4] }
    end
    local points = rawget(w, "__points") or {}
    if #points == 0 then return nil end
    if points[1][1] == "ALL" then return self:rect(points[1][2] or parent) end
    local x, y = {}, {}
    for _, p in ipairs(points) do
        local rel, to, dx, dy = p[2], p[3], p[4], p[5]

        -- SetPoint(point, x, y) and SetPoint(point, rel, x, y).

        if type(rel) == "number" then rel, to, dx, dy = nil, nil, rel, to end
        if type(to) == "number" then to, dx, dy = nil, to, dx end
        if type(rel) == "string" then rel = _G[rel] end
        local at = self:rect(rel or parent)
        if not at then return nil end
        local f, own = FRAC[to or p[1]], FRAC[p[1]]
        x[own[1]] = at[1] + f[1] * (at[2] - at[1]) + (dx or 0) * es
        y[own[2]] = at[4] + f[2] * (at[3] - at[4]) + (dy or 0) * es
    end
    local wide, tall = rawget(w, "__w") or 0, rawget(w, "__h") or 0
    if rawget(w, "__type") == "FontString" then
        if wide == 0 then
            local text = rawget(w, "__plainText")
            wide = type(text) == "string" and #text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") * LETTER or 0
        end
        if tall == 0 then
            local _, size = w:GetFont()
            tall = size or 0
        end
    end
    wide, tall = wide * es, tall * es
    local function edges(t, size)
        local lo, hi = t[0], t[1]
        if lo and hi then return lo, hi end
        if lo then return lo, lo + size end
        if hi then return hi - size, hi end
        if t[0.5] then return t[0.5] - size / 2, t[0.5] + size / 2 end
    end
    local l, r = edges(x, wide)
    local b, t = edges(y, tall)
    if not (l and b) then return nil end
    return { l, r, t, b }
end

-- Whether region w has a place to draw at: a point, or a bar's to fill.
local function anchored(w)
    local parent = rawget(w, "__parent")
    return #(rawget(w, "__points") or {}) > 0 or (parent ~= nil and rawget(parent, "__fill") == w)
end

-- A solver of its own: a function giving region w's edges { l, r, t, b } in screen units (y up), nil when
-- its place cannot be solved. It keeps what it solved, so take a new one once anything moved.
function P.Solver()
    local self = setmetatable({ rects = {}, scales = {} }, Solver)
    return function(w) return self:rect(w) end
end

-- == Names ==

-- Calls every widget reachable through the tables in names by its path there.
local function namesOf(names)
    local out, seen, queue = {}, {}, {}
    local keys = {}
    for k in pairs(names) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do queue[#queue + 1] = { k, names[k], 0 } end
    local i = 1
    while queue[i] do
        local path, v, depth = queue[i][1], queue[i][2], queue[i][3]
        i = i + 1
        if type(v) == "table" and not seen[v] then
            seen[v] = true
            local widget = rawget(v, "__type") ~= nil
            if widget then out[v] = out[v] or path end
            if depth < 7 then
                local kids = {}
                for k, x in next, v do
                    if type(x) == "table" and not (type(k) == "string" and k:sub(1, 2) == "__")
                        and (type(k) == "string" or type(k) == "number") then kids[#kids + 1] = k end
                end
                table.sort(kids, function(a, b)
                    if type(a) == type(b) then return a < b end
                    return type(a) == "number"
                end)
                for _, k in ipairs(kids) do
                    queue[#queue + 1] = { path .. (type(k) == "number" and ("[%d]"):format(k) or "." .. k), v[k], depth + 1 }
                end
            end
        end
    end
    return out
end

-- == Pieces ==

local function num(v) return type(v) == "number" and v or 0 end

local function color(c, a)
    if c.GetRGBA then
        local r, g, b, own = c:GetRGBA()
        return { r, g, b, own * a }
    end
    return { c.r or c[1] or 1, c.g or c[2] or 1, c.b or c[3] or 1, (c.a or c[4] or 1) * a }
end

-- A texture's one alpha: the vertex color's when it was set last (stub.AlphaRule), else its own.
local function ownAlpha(w)
    local a = rawget(w, "__vertexAlpha")
    if a == nil then a = rawget(w, "__alpha") end
    return num(a == nil and 1 or a)
end

local function playing(w)
    local n = 0
    for _, g in ipairs({ w:GetChildren() }) do
        if rawget(g, "__type") == "AnimationGroup" and rawget(g, "__playing") then n = n + 1 end
    end
    return n
end

-- The unit of a side drawn on the screen (world nil) or in a Settings Preview's world.
function P.Screen(world) return UIParent:GetEffectiveScale() * (world and world:GetScale() or 1) end

P.PORTRAIT = "the game's portrait of "

-- What texture w paints, or nil when it paints nothing. barColor: its status bar's color.
local function paintOf(self, w, alpha, barColor)
    local tex, flat = rawget(w, "__atlas") or rawget(w, "__texture"), rawget(w, "__color")

    -- SetPortraitTexture paints the game's own picture of a unit.

    if tex == nil and rawget(w, "__portraitUnit") then tex = P.PORTRAIT .. w.__portraitUnit end
    if tex == nil and not flat then return nil end
    local a = alpha * ownAlpha(w)
    local out = { art = tostring(tex or "color"), blend = w:GetBlendMode() }
    local g = rawget(w, "__gradient")
    if g then
        out.art = out.art .. " gradient " .. tostring(g[1])
        out.color, out.color2 = color(g[2], a), color(g[3], a)
    else
        local v = rawget(w, "__vertex") or barColor or { 1, 1, 1 }
        local f = flat and not tex and flat or { 1, 1, 1, 1 }
        out.color = { num(v[1]) * num(f[1]), num(v[2]) * num(f[2]), num(v[3]) * num(f[3]), a * (f[4] or 1) }
    end
    if out.color[4] <= 0 and (not out.color2 or out.color2[4] <= 0) then return nil end
    out.crop = { w:GetTexCoord() }
    out.turn = num(rawget(w, "__rotation"))
    out.gray = w:GetDesaturation()
    out.masks = {}
    for i, m in ipairs(rawget(w, "__masks") or {}) do
        local r = self:rect(m)
        out.masks[i] = { tostring(rawget(m, "__atlas") or rawget(m, "__texture")), r and self:near(r) or nil }
    end
    table.sort(out.masks, function(a, b) return a[1] < b[1] end)
    local vx = rawget(w, "__vertexOffsets")
    if vx then
        out.corners = {}
        for i = 1, 4 do
            out.corners[#out.corners + 1] = vx[i] and vx[i][1] or 0
            out.corners[#out.corners + 1] = vx[i] and vx[i][2] or 0
        end
    end
    return out
end

-- Rect r from the root's top left, y down, in px at the root's scale 1.
function Solver:near(r)
    local o, k = self.origin, self.unit
    return { (r[1] - o[1]) / k, (o[3] - r[3]) / k, (r[2] - r[1]) / k, (r[3] - r[4]) / k }
end

local function cut(r, c)
    if not c then return r end
    local l, rr, t, b = max(r[1], c[1]), min(r[2], c[2]), min(r[3], c[3]), max(r[4], c[4])
    if rr - l <= 1e-6 or t - b <= 1e-6 then return nil end
    return { l, rr, t, b }
end

local LAYERS = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6,
    FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

-- Where a region of frame f on draw layer over stands in the stack: strata, level, layer, sublevel.
local function stack(f, over)
    return { STRATA[f:GetFrameStrata() or "MEDIUM"] or 3, rawget(f, "__level") or 0, LAYERS[over[1]] or 3, over[2] or 0 }
end

-- What the parents of frame f do to it: whether they are all shown, the rect their clips leave (nil for
-- all) and their alpha. lost: a clip that cannot be solved.
function Solver:outside(f)
    local shown, clip, alpha, lost = true, nil, 1, false
    local p = rawget(f, "__parent")
    while p do
        if not rawget(p, "__shown") then shown = false end
        alpha = alpha * num(rawget(p, "__alpha") == nil and 1 or p.__alpha)
        if rawget(p, "__clips") then
            local r = self:rect(p)
            if not r then
                lost = true
            else
                clip = cut(r, clip)
                if not clip then shown = false break end
            end
        end
        p = rawget(p, "__parent")
    end
    return shown, clip, alpha, lost
end

-- Every piece of side s: { name, kind, at = { x, y, w, h }, ... }.
function P.Pieces(s)
    local self = setmetatable({ rects = {}, scales = {} }, Solver)
    local root = s.root or s.frames[1]
    local names = namesOf(s.names or {})
    local out, skip, done = {}, s.skip or {}, {}
    local base

    local function lost(name, kind, w)
        out[#out + 1] = { name = name, kind = kind, region = w, lost = true, at = {}, art = "a place that cannot be solved" }
    end

    -- f: the frame w is drawn by.
    local function add(f, w, name, kind, clip, paint)
        if not (paint and anchored(w)) then return end
        local r = self:rect(w)
        if not r then return lost(name, kind, w) end
        if r[2] - r[1] <= 1e-6 or r[3] - r[4] <= 1e-6 then return end
        -- A mask that hides all outside itself cuts w first, so a frame's clip counts only where it cuts what is left.

        local whole = r
        for _, m in ipairs(rawget(w, "__masks") or {}) do
            local mr = m.bounds and self:rect(m)
            if mr then whole = cut(whole, mr) or whole end
        end
        local seen = cut(whole, clip)
        if not seen then return end
        paint.name, paint.kind, paint.at = name, kind, self:near(r)
        for i = 1, 4 do
            if abs(seen[i] - whole[i]) > 1e-6 then paint.seen = self:near(seen) end
        end
        paint.over = { w:GetDrawLayer() }
        paint.stack, paint.base, paint.region = stack(f, paint.over), base, w
        out[#out + 1] = paint
    end

    local function walk(f, alpha, clip, path)
        if skip[f] or done[f] or not rawget(f, "__shown") then return end
        done[f] = true
        path = names[f] or path

        -- The game's aura containers pass no alpha on (Daylight UI's Units.lua, ns.FadeWith): one keeps
        -- its own under any parent.

        if f.__type == "AuraContainer" then alpha = 1 end
        alpha = alpha * num(rawget(f, "__alpha") == nil and 1 or f.__alpha)
        if rawget(f, "__clips") then
            local r = self:rect(f)
            if not r then return anchored(f) and lost(path, "clip") or nil end
            clip = cut(r, clip)
            if not clip then return end
        end
        local fill = rawget(f, "__fill")
        for i, w in ipairs({ f:GetRegions() }) do
            if rawget(w, "__shown") and w ~= fill then
                local kind = w.__type
                local name = names[w] or ("%s/%s%d"):format(path, kind:lower(), i)
                if kind == "Texture" then
                    add(f, w, name, "texture", clip, paintOf(self, w, alpha))
                elseif kind == "FontString" then
                    local text = rawget(w, "__plainText")
                    local c = rawget(w, "__textColor") or { 1, 1, 1, 1 }
                    local a = alpha * ownAlpha(w)
                    if type(text) == "string" and text ~= "" and a > 0 then
                        local file, size, flags = w:GetFont()
                        local so, sc = rawget(w, "__shadowOffset") or { 0, 0 }, rawget(w, "__shadowColor") or { 0, 0, 0, 0 }
                        local k = s.unit and self:scale(w) / s.unit or 1
                        add(f, w, name, "text", clip, { art = ("%q %s %s"):format(text, tostring(file), tostring(flags or "")),
                            size = num(size) * k, color = { num(c[1]), num(c[2]), num(c[3]), a },
                            shadow = { num(so[1]), num(so[2]), num(sc[1]), num(sc[2]), num(sc[3]), num(sc[4] or 1) },
                            align = w:GetJustifyH() })
                    end
                end
            end
        end
        local kind = f.__type
        if kind == "StatusBar" and fill and rawget(fill, "__shown") then
            add(f, fill, names[fill] or path .. "/fill", "fill", clip, paintOf(self, fill, alpha, rawget(f, "__barColor")))
        elseif kind == "Cooldown" and f:GetDrawSwipe() then
            local cd = rawget(f, "__cooldown")
            if cd and num(cd[2]) > 0 and alpha > 0 then
                add(f, f, path .. "/sweep", "sweep", clip, { art = f:GetReverse() and "filling" or "emptying",
                    color = color(rawget(f, "__swipeColor") or { 0, 0, 0, 0.8 }, alpha), share = (GetTime() - cd[1]) / cd[2] })
            end
        end
        local n = 0
        for _, c in ipairs({ f:GetChildren() }) do
            if c.__type ~= "AnimationGroup" and c.__type ~= "Animation" then
                n = n + 1
                walk(c, alpha, clip, ("%s/%d"):format(path, n))
            end
        end
        local anims = playing(f)
        if anims > 0 then out[#out + 1] = { name = path, kind = "motion", at = { 0, 0, 0, 0 }, art = tostring(anims) } end
    end
    for i, f in ipairs(s.frames) do
        base = s.from and s.from[f] or root
        local name = names[f] or ("frame%d"):format(i)
        self.origin = self:rect(base)
        self.unit = s.unit or self:scale(base)
        local shown, clip, alpha, blind = self:outside(f)
        if shown and rawget(f, "__shown") and not (skip[f] or done[f]) then
            if self.origin and not blind then
                walk(f, s.alpha and s.alpha[f] or alpha, clip, name)
            else
                lost(name, "frame")
            end
        end
    end
    return out
end

-- == Differences ==

local FIELDS = { "art", "blend", "align", "size", "share", "color", "color2", "crop", "turn", "gray", "shadow", "corners", "at",
    "seen", "over" }
local WORD = { art = "art", at = "place", seen = "clip", over = "layer" }

-- How far apart two of a property may be: px for a length, a part of the whole for a share.
local PX = { at = true, seen = true, size = true, corners = true }
local SHARE, REST = 1e-4, 0.002

local function same(a, b, tol)
    if type(a) == "number" and type(b) == "number" then return abs(a - b) <= tol end
    if type(a) == "table" and type(b) == "table" then
        if #a ~= #b then return false end
        for i = 1, #a do
            if not same(a[i], b[i], tol) then return false end
        end
        return true
    end
    return a == b
end

-- The properties a and b differ in, as words. tol: px a place may differ by. A corner is where two edges meet, each up to tol
-- off, so it may be off by twice that.
local function unlike(a, b, tol)
    local out = {}
    if a.lost or b.lost then return { "unresolved" } end
    if a.kind ~= b.kind then return { "kind" } end
    for _, k in ipairs(FIELDS) do
        local t = k == "corners" and 2 * tol or PX[k] and tol or k == "share" and SHARE or REST
        if not same(a[k], b[k], t) then out[#out + 1] = WORD[k] or k end
    end
    local m, n = a.masks or {}, b.masks or {}
    if #m ~= #n then
        out[#out + 1] = "mask"
    else
        for i = 1, #m do
            if m[i][1] ~= n[i][1] or not same(m[i][2], n[i][2], tol) then out[#out + 1] = "mask" break end
        end
    end
    return out
end

local function show(v)
    if type(v) == "number" then return (("%.3f"):format(v):gsub("%.?0+$", "")) end
    if type(v) ~= "table" then return tostring(v) end
    local t = {}
    for i, x in ipairs(v) do t[i] = show(x) end
    return "{" .. table.concat(t, " ") .. "}"
end

-- 1 when piece a is drawn over b, -1 under it, 0 when neither is set over the other.
local function above(a, b)
    for i = 1, 4 do
        if a.stack[i] ~= b.stack[i] then return a.stack[i] > b.stack[i] and 1 or -1 end
    end
    return 0
end

local function overlap(a, b)
    local x, y = a.seen or a.at, b.seen or b.at
    return a.base == b.base and x[1] + x[3] > y[1] + 0.01 and y[1] + y[3] > x[1] + 0.01
        and x[2] + x[4] > y[2] + 0.01 and y[2] + y[4] > x[2] + 0.01
end

-- Adds to out each pair of pieces that lie over each other and are stacked the other way in the preview.
-- pairs_: { { live, preview }, ... }.
local function restacked(pairs_, out)
    local said = { [-1] = "under ", [0] = "level with ", [1] = "over " }
    for i, p in ipairs(pairs_) do
        for j = i + 1, #pairs_ do
            local q = pairs_[j]
            if p[1].stack and p[2].stack and q[1].stack and q[2].stack and overlap(p[1], q[1]) then
                local a, b = above(p[1], q[1]), above(p[2], q[2])
                if a ~= b then
                    out[#out + 1] = { name = p[1].name, kind = p[1].kind, words = { "order" }, what = "order",
                        live = said[a] .. q[1].name, preview = said[b] .. q[1].name }
                    break
                end
            end
        end
    end
end

local BACK = {}
for k, w in pairs(WORD) do BACK[w] = k end
local function props(p, words)
    local t = {}
    if words[1] == "unresolved" then return tostring(p.art) end
    for _, w in ipairs(words) do t[#t + 1] = w .. " " .. show(p[BACK[w] or w == "mask" and "masks" or w]) end
    return table.concat(t, ", ")
end

function P.Diff(live, preview, tol) return P.Match(P.Pieces(live), P.Pieces(preview), tol) end

-- The same for two lists of pieces: a the live frame's, b the preview's.
function P.Match(a, b, tol)
    tol = tol or 0.025
    local byName = {}
    for _, p in ipairs(b) do
        byName[p.name] = byName[p.name] or {}
        table.insert(byName[p.name], p)
    end
    local used, left, out, both = {}, {}, {}, {}
    local function take(p, list, exact)
        local best, words
        for _, q in ipairs(list or {}) do
            if not used[q] then
                local u = unlike(p, q, tol)
                if #u == 0 then best, words = q, u break end
                if not exact and (not words or #u < #words) then best, words = q, u end
            end
        end
        return best, words
    end

    -- Equal pieces first, by name and then anywhere; the rest pair by name.

    for _, p in ipairs(a) do
        local q = take(p, byName[p.name], true)
        if q then used[q], both[#both + 1] = true, { p, q } else left[#left + 1] = p end
    end
    local rest = {}
    for _, p in ipairs(left) do
        local q = take(p, b, true)
        if q then used[q], both[#both + 1] = true, { p, q } else rest[#rest + 1] = p end
    end
    for _, p in ipairs(rest) do
        local q, words = take(p, byName[p.name])
        if q then
            used[q], both[#both + 1] = true, { p, q }
            out[#out + 1] = { name = p.name, kind = p.kind, words = words, what = table.concat(words, ", "), a = p, b = q,
                live = props(p, words), preview = props(q, words) }
        else
            local what = p.lost and "unresolved" or "missing"
            out[#out + 1] = { name = p.name, kind = p.kind, words = { what }, what = what,
                live = show(p.at) .. " " .. tostring(p.art), preview = "nothing" }
        end
    end
    for _, q in ipairs(b) do
        if not used[q] then
            local what = q.lost and "unresolved" or "extra"
            out[#out + 1] = { name = q.name, kind = q.kind, words = { what }, what = what,
                live = "nothing", preview = show(q.at) .. " " .. tostring(q.art) }
        end
    end
    restacked(both, out)
    return out
end

-- All a list of pieces shows, as one text: equal texts are drawn the same. What a setting must change (effects.lua).
function P.Signature(pieces)
    local t = {}
    for i, p in ipairs(pieces) do
        local l = { p.name:gsub("%[%d+%]", "[]"), p.kind }
        for _, k in ipairs(FIELDS) do l[#l + 1] = show(p[k]) end
        for _, m in ipairs(p.masks or {}) do l[#l + 1] = show(m) end
        l[#l + 1] = p.stack and p.stack[1] .. "." .. p.stack[2] or ""
        t[i] = table.concat(l, " ")
    end
    table.sort(t)
    return table.concat(t, "\n")
end

-- Differences d as lines, at most n of them.
function P.Text(d, n)
    local t = {}
    for i, x in ipairs(d) do
        if n and i > n then t[#t + 1] = ("and %d more"):format(#d - n) break end
        t[#t + 1] = ("%s: %s (live %s; preview %s)"):format(x.name, x.what, x.live, x.preview)
    end
    return table.concat(t, "\n")
end

return P
