local stub = require("stub")
local R = require("reach")
local P = require("parity")

-- The Windows page's previews against the live windows (D17, docs/tasks/windows-one-look.yaml). A live piece of
-- Daylight UI's is dressed by PenUltimate UI; the preview's part of that kind (WindowPreview.Parts) is made on a frame of the
-- same size and scale and painted from the same settings, and the two are compared piece by piece (parity.lua) at every
-- value of every shared control. Only what PenUltimate UI draws is compared: its own textures, and Daylight UI's it recolors
-- (takes). Words, icons and places are the sample's own.

local W = {}

-- Runs fn with the fake game's textures keeping the alpha they were set last, as the client's do.
function W.test(name, fn)
    T.test(name, function()
        stub.AlphaRule = true
        local ok, err = pcall(fn)
        stub.AlphaRule = nil
        if not ok then error(err, 0) end
    end)
end

-- The fake game's color for item quality q is rgb.
function W.quality(q, rgb)
    C_Item = C_Item or {}
    local was = C_Item.GetItemQualityColor
    C_Item.GetItemQualityColor = function(n)
        if n == q then return rgb[1], rgb[2], rgb[3] end
        if was then return was(n) end
    end
end

-- Every region under frame f.
local function regions(f, out)
    out = out or {}
    for _, r in ipairs({ f:GetRegions() }) do out[r] = true end
    for _, c in ipairs({ f:GetChildren() }) do
        if c.__type ~= "AnimationGroup" and c.__type ~= "Animation" then regions(c, out) end
    end
    return out
end

-- Daylight UI's regions under root, taken before the windows go on.
function W.native(root) return regions(root) end

-- The settings of layer rows list, each at its values, every size there is: { key, value }.
local function sweep(ns, list)
    local out = {}
    for _, l in ipairs(list) do
        for _, a in ipairs({ 0, 0.01, 0.37, 1 }) do out[#out + 1] = { l[1] .. "Alpha", a } end
        if l[5] then
            for n = 0, l[5] do out[#out + 1] = { l[1] .. "Size", n } end
        end
        if l[6] == "accent" then out[#out + 1] = { l[1] .. "Source", "custom" } end
        if l[7] or l[6] == "accent" then out[#out + 1] = { l[1] .. "Color", { 0.2, 0.9, 0.4 } } end
    end
    return out
end

-- case: { name, frame, part, state, takes = { region, ... }, box, icon, only, flat }. frame holds the live piece, and box
-- (nil: frame) is the region the preview's part is sized as. icon: the live icon the part stands round. only(region):
-- the pieces of frame meant. flat compares sizes and paint alone, for a line whose place is Daylight UI's own.
local function pieces(case, native, frame, extra)
    local list = {}
    local takes = {}
    for _, t in ipairs(case.takes or {}) do takes[t] = true end
    for _, p in ipairs(P.Pieces({ frames = { frame }, from = not case.flat and case.box and { [frame] = case.box } or nil })) do
        local mine = p.region and (not native or not native[p.region] or takes[p.region])
        if (p.kind == "texture" or p.kind == "fill") and mine and not (extra and extra[p.region]) then
            if case.only == nil or case.only(p.region) then
                p.over, p.stack = nil, case.flat and nil or p.stack
                if case.flat and p.at[1] then p.at = { 0, 0, p.at[3], p.at[4] } end
                p.name, p.kind = "piece", "texture"
                list[#list + 1] = p
            end
        end
    end
    return list
end

-- Frame f has a place: the fake game leaves a scrolled list's rows with none, so one of those is put on the screen.
local function placed(f)
    if P.Solver()(f) then return end
    local w, h = f:GetWidth() or 0, f:GetHeight() or 0
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -40)
    f:SetSize(w > 0 and w or 200, h > 0 and h or 22)
end

-- The preview part of case on a frame as the live one, painted from the settings now.
local function drawn(ns, case)
    if not case.made then
        local f = CreateFrame("Frame", nil, UIParent)
        local state = {}
        for k, v in pairs(case.state or {}) do state[k] = v end
        if state.word then state.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); state.text:SetText(state.word) end
        if state.icon then state.icon = f:CreateTexture(nil, "ARTWORK") end
        case.made = { frame = f, state = state }
        f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    end
    local m, live = case.made, case.frame
    placed(live)
    m.frame:SetScale(live:GetEffectiveScale() / UIParent:GetEffectiveScale())
    local solve = P.Solver()
    local r, s = solve(case.box or live), live:GetEffectiveScale()
    if not r then error("no place for " .. case.name) end
    m.frame:SetSize((r[2] - r[1]) / s, (r[3] - r[4]) / s)
    if case.icon then
        local i = P.Solver()(case.icon)
        m.state.icon:ClearAllPoints()
        m.state.icon:SetPoint("TOPLEFT", m.frame, "TOPLEFT", (i[1] - r[1]) / s, (i[3] - r[3]) / s)
        m.state.icon:SetSize((i[2] - i[1]) / s, (i[3] - i[4]) / s)
    end
    m.paint = m.paint or ns.WindowPreview.Parts[case.part](m.frame, m.state)
    m.paint(ns.WindowPreview.Values())
    return m
end

-- One region alone, as a case's only.
function W.just(...)
    local set = {}
    for _, r in ipairs({ ... }) do set[r] = true end
    return function(r) return set[r] == true end
end

-- Frame f's own regions, but for the ones listed.
function W.of(f, ...)
    local but = W.just(...)
    return function(r) return r:GetParent() == f and not but(r) end
end

-- Compares every case at every setting. settle(): runs the live windows' motion after each. also(what), when given,
-- compares what no case can, and returns its differences as lines.
function W.check(ns, native, cases, layers, settle, also)
    local n, bad = 0, {}
    local function all(what)
        for _, case in ipairs(cases) do
            local m = drawn(ns, case)
            local a = pieces(case, native, case.frame)
            local b = pieces({ flat = case.flat }, nil, m.frame, { [m.state.icon or false] = true })
            n = n + #a
            for _, d in ipairs(P.Match(a, b)) do
                bad[#bad + 1] = ("%s, %s: %s (live %s; preview %s)"):format(case.name, what, d.what, d.live, d.preview)
            end
        end
        for _, line in ipairs(also and also(what) or {}) do bad[#bad + 1] = what .. ": " .. line end
    end
    all("as shipped")
    local w = ns.DEFAULTS.windows
    for _, s in ipairs(sweep(ns, layers)) do
        R.set(ns, s[1], s[2])
        if settle then settle() end
        all(s[1] .. " " .. tostring(type(s[2]) == "table" and "custom" or s[2]))
        if s[1]:sub(-6) ~= "Source" then
            R.set(ns, s[1], w[s[1]])
            if s[1]:sub(-5) == "Color" and w[s[1]:sub(1, -6) .. "Source"] then R.set(ns, s[1]:sub(1, -6) .. "Source", "class") end
        end
    end
    T.truthy(n > 0, "fixture: pieces drawn")
    T.eq(#bad, 0, table.concat(bad, "\n", 1, math.min(#bad, 25)) .. (#bad > 25 and ("\nand %d more"):format(#bad - 25) or ""))
    R.noErrors()
end

return W
