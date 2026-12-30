local stub = require("stub")
local P = require("parity")
local S = require("surface_parity")

-- What a page's opacity settings do to what is drawn, live and in the page's preview. O.page(w, id) sets each to 0, 50 and
-- 100% as a player does and reads the alpha of every texture, bar and text on the screen: its own times its parents'.
-- A row: { at = "tab / section / label", lo, hi (the slider's ends), full, zero, bent, pieces = { { art, alpha }, ... } }.
-- A layer is the textures of one frame with one art, color and draw layer, as the rows of a line are, or one text with its shadow;
-- its alpha is its strongest texture's, since a line may cover a last row in part. pieces are the layers the setting moves, full the
-- strongest of them at 100% (nil when it moved nothing), zero the strongest at 0%. O.check lowers full to the weakest layer no
-- setting of the page draws whole, and gives bent, how far the layer furthest off stands at 50% from halfway. A layer another
-- setting draws whole has its opacity there, so here it only rides along.

local O = {}
local T = rawget(_G, "T")

local function num(v) return type(v) == "number" and v or nil end

-- The one alpha of region r (parity.lua ownAlpha), with its flat color's and its gradient's. A gradient's colors replace
-- those set before it, their alpha too.
local function own(r)
    local bar = rawget(r, "__parent")
    local tint = bar and rawget(bar, "__fill") == r and rawget(bar, "__barColor")
    local a = num(rawget(r, "__vertexAlpha")) or num(rawget(r, "__alpha")) or 1
    if tint and not rawget(r, "__vertexAlpha") then a = a * (num(tint[4]) or 1) end
    local g, flat = rawget(r, "__gradient"), rawget(r, "__color")
    if g then
        if rawget(r, "__vertexAlpha") then a = 1 end
        a = a * math.max(num(g[2].a) or 1, num(g[3].a) or 1)
    elseif flat and not (rawget(r, "__texture") or rawget(r, "__atlas")) then
        a = a * (num(flat[4]) or 1)
    end
    return a
end

-- Whether texture r has neither an image nor a color, as Render.Area's have, and so draws nothing.
local function bare(r)
    return r.__type == "Texture" and not (rawget(r, "__texture") or rawget(r, "__atlas") or rawget(r, "__color"))
end

local function artOf(r)
    if r.__type == "FontString" then return "text " .. tostring(rawget(r, "__plainText")) end
    local t = rawget(r, "__atlas") or rawget(r, "__texture")
    return t and tostring(t):match("[^\\/]*$") or "color"
end

-- Region r on the screen: whether it covers no more than a few pixels, as the corner of a line does, and what tells it from
-- another piece drawn on the same texture later: its size, color and layer. Third, its color and layer alone.
local solve
local function placed(r)
    if r.__type ~= "Texture" then return false end
    local v = rawget(r, "__vertex") or {}
    local look = ("%s %s %s %s %s"):format(tostring(v[1]), tostring(v[2]), tostring(v[3]), r:GetDrawLayer())
    local at = solve(r)
    if not at then return false, nil, look end
    local _, high = GetPhysicalScreenSize()
    local k = high / 768
    local w, h, scale = at[2] - at[1], at[3] - at[4], r:GetParent():GetEffectiveScale()
    local function long(n) return n * k < 4 and "thin" or ("%.0f"):format(n / scale) end
    return w * k < 4 and h * k < 4, long(w) .. " " .. long(h) .. " " .. look, look
end

-- Every region drawn under f, but for masks, which draw nothing: into[key] = { alpha, art, tiny, who (placed), layer }. A text's shadow has a key of its own.
local function walk(f, alpha, skip, into)
    if skip[f] or not rawget(f, "__shown") then return end
    alpha = (f.__type == "AuraContainer" and 1 or alpha) * (num(rawget(f, "__alpha")) or 1)
    for _, r in ipairs({ f:GetRegions() }) do
        if rawget(r, "__shown") and r.__type ~= "MaskTexture" and not bare(r) then
            local a = alpha * own(r)
            local tiny, who, look = placed(r)
            into[r] = { a, artOf(r), tiny, who, look and tostring(f) .. artOf(r) .. look or r }
            local sh = rawget(r, "__shadowColor")
            if sh and r.__type == "FontString" then into[tostring(r) .. " shadow"] = { a * (num(sh[4]) or 1), "text shadow", nil, nil, r } end
        end
    end
    if f.__type == "Cooldown" and f:GetDrawSwipe() then
        local c = rawget(f, "__swipeColor")
        into[f] = { alpha * (c and num(c[4]) or 1), "sweep" }
    end
    for _, c in ipairs({ f:GetChildren() }) do
        if c.__type ~= "AnimationGroup" and c.__type ~= "Animation" then walk(c, alpha, skip, into) end
    end
end

-- The screen, but for the settings window, and the open page's specimen.
function O.drawn(w)
    local win, out = w.ns.Workspace.Window(), {}
    solve = P.Solver()
    walk(UIParent, 1, { [win.p.frame] = true }, out)
    if win.specimen then walk(win.specimen, 1, {}, out) end
    return out
end

-- Whether e is an opacity: a percent slider whose label says so, or a color's (the Windows page).
function O.is(e)
    local o = e.c.o
    if type(o.min) ~= "number" or type(o.max) ~= "number" then return false end
    return e.label:lower():find("opacity", 1, true) ~= nil or e.section == "Opacity" or (o.tint ~= nil and e.label:find("%%") ~= nil)
end

-- Whether a player cannot set control c now: it is gray or hidden.
local function hidden(c) return c.o.hidden ~= nil and c.o.hidden() == true end
local function off(c) return c.o.disabled ~= nil and c.o.disabled() == true or hidden(c) end

local function find(w, e)
    for _, x in ipairs(w:controls()) do
        if x.section == e.section and x.label == e.label then return x end
    end
end

local function put(w, e, v)
    local x = find(w, e)
    if not x then return false end
    x.c.o.set(v)
    stub.RunTimers()
    if w.settled then w:settled() else w:tick(1) end
    return true
end

-- The values that may wake a resting control: a switch on, each choice of a list.
local function wakes(e)
    local o = e.c.o
    if o.min then return {} end
    local list = type(o.choices) == "function" and o.choices() or o.choices
    if list then
        local out = {}
        for i, x in ipairs(list) do if i <= 8 then out[#out + 1] = x[1] end end
        return out
    end
    if type(o.get()) == "boolean" then return { true, false } end
    return {}
end

-- One setting of the open tab, measured. at: what leads its name.
function O.measure(w, e, at)
    local o = e.c.o
    local row = { at = at .. e.section .. " / " .. e.label, lo = o.min, hi = o.max, pieces = {} }
    local was = o.get()
    local seen = {}
    for i, share in ipairs({ 0, 0.5, 1 }) do
        put(w, e, o.min + (o.max - o.min) * share)
        seen[i] = O.drawn(w)
    end
    put(w, e, was)
    local layers, order, whole = {}, {}, false
    local function moved(r, p)
        local h, n = seen[2][r], seen[1][r]
        if h and n and h[1] == p[1] and n[1] == p[1] then return false end
        local none = n and n[4] == p[4] and n[1] or 0
        local half = not h and 0 or h[4] == p[4] and h[1] or p[1]
        return (math.abs(p[1] - half) > 1e-4 or math.abs(p[1] - none) > 1e-4) and none
    end
    for r, p in pairs(seen[3]) do whole = whole or not p[3] and moved(r, p) ~= false end
    for r, p in pairs(seen[3]) do
        local none = moved(r, p)
        if none and not (whole and p[3]) then
            local key = p[5] or r
            if not layers[key] then
                layers[key] = { p[2], 0, key = key }
                order[#order + 1] = layers[key]
            end
            layers[key][2] = math.max(layers[key][2], p[1])
            row.full = math.max(row.full or 0, p[1])
            row.zero = math.max(row.zero or 0, none)
        end
    end

    -- A layer that fades as the setting rises is Daylight UI's own, given back at 0%.

    for _, l in ipairs(order) do
        local at = {}
        for i = 1, 3 do
            at[i] = 0
            for r, p in pairs(seen[i]) do
                local last = seen[3][r]
                if (p[5] or r) == l.key or last and (last[5] or r) == l.key and last[4] == p[4] then at[i] = math.max(at[i], p[1]) end
            end
        end

        -- Halfway, or what the layer under it shows where that is stronger.

        if at[3] > at[1] then
            l.bent = math.min(math.abs(at[2] - (at[1] + at[3]) / 2), math.abs(at[2] - math.max(at[1], at[3] / 2)))
            row.pieces[#row.pieces + 1] = l
        end
    end
    table.sort(row.pieces, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[1] < b[1] end)
    return row
end

-- Entry e of the open tab measured as the page stands, or nil while it rests.
local function now(w, e, at)
    local x = find(w, e)
    return x and not off(x.c) and O.measure(w, x, at) or nil
end

-- Entry e measured under the first value of a switch or list of its tab that wakes it, its own section's first, and its own
-- section's alone for a hidden one.
local function woken(w, e, at)
    for _, near in ipairs(hidden(e.c) and { true } or { true, false }) do
        for _, s in ipairs(w:controls()) do
            local tries = (s.section == e.section) == near and not off(s.c) and wakes(s) or {}
            local before, row = s.c.o.get(), nil
            for _, v in ipairs(tries) do
                put(w, s, v)
                row = now(w, e, at)
                if row then break end
            end
            if #tries > 0 then put(w, s, before) end
            if row then return row end
        end
    end
end

-- Turns on every switch of the open tab, then picks picks[label] in its lists: a setup for O.page.
function O.lit(picks)
    return function(w)
        for _, e in ipairs(w:controls()) do
            local x = find(w, e)
            if x and not off(x.c) and type(x.c.o.get()) == "boolean" then put(w, e, true) end
        end
        for _, e in ipairs(w:controls()) do
            if picks and picks[e.label] ~= nil then put(w, e, picks[e.label]) end
        end
    end
end

-- Every opacity of page id; unseen marks one that stays hidden. o.tabs: these tabs alone. o.only(entry): these settings alone. o.setup(w, tab) runs once each
-- tab is open.
function O.page(w, id, o)
    o = o or {}
    local out = {}
    for _, tab in ipairs(o.tabs or w.ns.Workspace.TabLabels(id)) do
        w:open(id, tab)
        if o.setup then o.setup(w, tab) end
        for _, e in ipairs(w:controls()) do
            if O.is(e) and (not o.only or o.only(e)) then
                local at = tab .. " / "
                local unseen = hidden(e.c)
                out[#out + 1] = now(w, e, at) or woken(w, e, at) or { at = at .. e.section .. " / " .. e.label, pieces = {}, lo = e.c.o.min, hi = e.c.o.max, rests = true, unseen = unseen }
            end
        end
    end
    return out
end

-- Rows as text, a line each.
function O.text(rows)
    local t = {}
    for _, r in ipairs(rows) do
        local p = {}
        for i, x in ipairs(r.pieces) do if i <= 6 then p[i] = ("%s %.3f"):format(x[1], x[2]) end end
        t[#t + 1] = ("%s [%s..%s] full %s zero %s bent %.3f: %s"):format(r.at, tostring(r.lo), tostring(r.hi), r.rests and "RESTS" or
            r.full and ("%.3f"):format(r.full) or "NOTHING", r.zero and ("%.3f"):format(r.zero) or "-", r.bent or 0, table.concat(p, ", "))
    end
    return table.concat(t, "\n")
end

-- A world of any loaded plugin. A page whose module is off draws its preview whole here, not dimmed.
function O.world(DUI, ns) return O.whole(S.new(S.World, { DUI = DUI, ns = ns })) end
function O.whole(w)
    w.ns.Workspace.OFF.alpha = 1

    -- The band along a bar's foot has an opacity of its own (Global appearance, Colors): whole here, so each row shows its own.

    w.ns.Links.SetGlobal("foot.opacity", 1)
    w.ns.Palette.Sync()

    -- The fake game gives a frame held by its points alone no size; the client does.

    local Geometry = w.ns.Geometry
    local size = Geometry.SizePx
    function Geometry.SizePx(f)
        local pw, ph = size(f)
        if pw ~= 0 or ph ~= 0 then return pw, ph end
        local at = P.Solver()(f)
        if not at then return pw, ph end
        local u = f:GetEffectiveScale() * Geometry.Px(f, 1)
        return (at[2] - at[1]) / u, (at[3] - at[4]) / u
    end
    return w
end

-- Fails unless every row goes from 0 to 100% and draws each layer whole at 100%, halfway at 50% and not at all at 0%. known: {
-- { pattern, reason, full, zero }, ... } for a row that does not: full and zero are what it draws then; with neither, nothing
-- shows it here. One that stays hidden is none a player can set, and passes. bent: how far one of its layers is from half at 50%. A pattern marked all = true is the opacity of a whole part, over the layers' own: its strongest layer counts.
function O.check(rows, known)
    local bad, met, whole = {}, {}, {}
    for _, r in ipairs(rows) do
        for _, l in ipairs(r.pieces) do whole[l.key] = whole[l.key] or l[2] > 0.994 end
    end
    for _, r in ipairs(rows) do
        for _, l in ipairs(r.pieces) do
            if not whole[l.key] then r.full = math.min(r.full, l[2]) end
            if not whole[l.key] or l[2] > 0.994 then r.bent = math.max(r.bent or 0, l.bent) end
        end
    end
    T.truthy(#rows > 0, "it measured something")
    for _, r in ipairs(rows) do
        local k
        for i, x in ipairs(known or {}) do
            if r.at:find(x[1]) then k, met[i] = k or x, true end
        end
        if k and k.all then
            r.full = nil
            for _, l in ipairs(r.pieces) do r.full = math.max(r.full or 0, l[2]) end
        end
        local full, zero = k and k[3] or 1, k and k[4] or 0
        local fine
        if k and not (k[3] or k[4] or k.all) then fine = r.full == nil
        else fine = r.full ~= nil and math.abs(r.full - full) < 0.006 and math.abs(r.zero - zero) < 0.006 and math.abs((r.bent or 0) - (k and k.bent or 0)) < 0.006 end
        if not r.unseen and (not fine or r.lo ~= 0 or (r.hi ~= 100 and r.hi ~= 1)) then bad[#bad + 1] = r end
    end
    T.eq(O.text(bad), "", "an opacity that is limited, or not measured")
    for i, x in ipairs(known or {}) do T.truthy(met[i], "no setting is " .. x[1]) end
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end

return O
