local stub = require("stub")

-- Render.Housing, the material's shell on a plain frame: the well, the border, the glow and the
-- shadow with no status bar, one cut on either end or none, each layer off at its endpoints,
-- and its art pooled across a release.

-- PenUltimate UI at 5120 x 1440 and UI scale 0.64 (1.2 px a unit), and a 124 x 21 px plain frame.
local function load(w, h)
    local _, N = stub.LoadPlugin({ module = true, before = function() stub.SetScreen(5120, 1440, 0.64) end })
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize((w or 124) / 1.2, (h or 21) / 1.2)
    f:SetFrameLevel(10)
    return N, f
end

local CLASS = { 1, 0.49, 0.04 }

-- The Player rail's values (030): a 6 px cut, class stroke 1.5, glow 3 px at .22, sigma 3.
local function rail(o)
    local r = { cut = 6, side = "left", well = { color = { 0.1, 0.125, 0.133 }, alpha = 1 },
        border = { color = CLASS, alpha = 1, size = 1.5 }, glow = { alpha = 0.22, sigma = 3, spread = 1.5 } }
    for k, v in pairs(o or {}) do r[k] = v end
    return r
end

local function point(region, i)
    local p, rel, rp, x, y = region:GetPoint(i)
    return { p = p, rel = rel, rp = rp, x = x, y = y }
end

-- Every texture the housing has made: on the frame, its border's view and its under frame.
local function textures(h)
    local out = {}
    for _, f in ipairs({ h.host, h.view.layer, h.under or false }) do
        if f then
            for _, t in ipairs({ f:GetRegions() }) do
                if t:GetObjectType() == "Texture" then out[#out + 1] = t end
            end
        end
    end
    return out
end

local function shown(list)
    local n = 0
    for _, t in ipairs(list) do if t:IsShown() then n = n + 1 end end
    return n
end

local function borderCount(h)
    local n = 0
    for key, t in pairs(h.view.jk) do if key:find("^housing:border") and t:IsShown() then n = n + 1 end end
    return n
end

T.test("housing: builds and paints on a plain frame with no status bar and no Player", function()
    local N, f = load()
    local player = N.Player
    N.Player = setmetatable({}, { __index = function(_, k) error("the housing reached Player." .. tostring(k), 2) end })
    local h = N.Render.Housing(f)
    N.Render.HousingPaint(h, rail())
    N.Player = player
    T.eq(f:GetObjectType(), "Frame", "a plain frame")
    T.eq(N.Render.Housing(f), h, "one housing a frame")
    T.eq(h.view.layer:GetFrameLevel(), 11, "the border at L + 1")
    T.eq(h.under:GetFrameLevel(), 9, "the glow and shadow at L - 1")
    T.eq(h.under:GetParent(), f:GetParent(), "beside the frame, so its parent's fade reaches them")
    local r, g, b, a = h.well:GetVertexColor()
    T.rgb({ r, g, b }, { 0.1, 0.125, 0.133 }, "the well's color")
    T.eq(a, 1, "at its alpha")
    T.eq(h.well:GetParent(), f, "the frame holds the well")
    T.eq(borderCount(h), #N.Construct.BorderRing(124, 21, 6, 1.5), "a 1.5 px border on the chassis's outline")
    for key, t in pairs(h.view.jk) do
        local tr, tg, tb = t:GetVertexColor()
        T.rgb({ tr, tg, tb }, CLASS, key .. " in the class pigment")
    end
    local C = N.Construct
    local pieces = C.SoftOutline(124, 21, 6, C.BlurSigma(3), 0, 0, 1.5)
    T.eq(h.bloom.used, #pieces, "the glow: the chassis grown 1.5 and blurred by sigma 3")
    for i = 1, h.bloom.used do
        local t = h.bloom.pool[i]
        local tr, tg, tb, ta = t:GetVertexColor()
        T.rgb({ tr, tg, tb }, CLASS, i .. " the glow takes the border's color")
        T.eq(ta, 0.22, i .. " at .22 exactly")
        T.eq(t:GetMaskTexture(1), h.underMask, i .. " kept out of the chassis")
        T.near(point(t, 1).x, N.Geometry.Px(f, pieces[i].x), 1e-9, i .. " placed as the outline")
    end
    T.eq(h.shadow.used, 0, "no shadow asked, none drawn")
end)

T.test("housing: cut left, cut right and no cut", function()
    local N, f = load()
    local S = N.Media.SHAPES
    local h = N.Render.Housing(f)
    N.Render.HousingPaint(h, rail())
    local mk = h.masks[1]
    T.eq(h.well:GetMaskTexture(1), mk, "the well wears the angle mask")
    T.eq(mk:GetTexture(), S.slant[16], "the left angle, a 21 px tall cut on the 16 px image")
    T.near(mk:GetWidth(), N.Geometry.Px(f, 12), 1e-9, "twice the 6 px cut wide")
    T.eq(point(mk, 1).p .. "," .. point(mk, 2).p, "TOPLEFT,BOTTOMLEFT", "on the left end")
    T.eq(h.underMask:GetTexture(), S.slantOut[16], "the glow's outside mask on the left")
    T.eq(point(h.underMask, 1).p, "TOPLEFT")
    local left = {}
    for key, t in pairs(h.view.jk) do left[key] = point(t, 1).x end

    N.Render.HousingPaint(h, rail({ side = "right" }))
    T.eq(mk:GetTexture(), S.slantMirror[16], "the right angle")
    T.eq(point(mk, 1).p .. "," .. point(mk, 2).p, "TOPRIGHT,BOTTOMRIGHT", "on the right end, the same mask")
    T.eq(point(mk, 1).rel, f, "anchored to the frame")
    T.eq(h.underMask:GetTexture(), S.slantOutMirror[16], "the outside mask turned over")
    T.eq(point(h.underMask, 1).p, "TOPRIGHT", "and moved to the right end")
    local C = N.Construct
    T.eq(h.bloom.used, #C.SoftOutline(124, 21, 6, C.BlurSigma(3), 0, 0, 1.5, true), "the glow's outline turned over")
    T.eq(borderCount(h), #C.BorderRing(124, 21, 6, 1.5, true), "the border's outline turned over")
    local moved = false
    for key, t in pairs(h.view.jk) do if left[key] and left[key] ~= point(t, 1).x then moved = true end end
    T.truthy(moved, "the border drawn again on the other side")

    N.Render.HousingPaint(h, rail({ cut = 0 }))
    T.eq(mk:GetTexture(), N.Media.WHITE, "no cut: the angle mask solid")
    T.eq(h.underMask:GetTexture(), N.Media.WHITE, "and the outside mask")
    T.eq(borderCount(h), #C.BorderRing(124, 21, 0, 1.5), "a square outline")
    T.eq(h.bloom.used, #C.SoftOutline(124, 21, 0, C.BlurSigma(3), 0, 0, 1.5), "a square glow")
end)

T.test("housing: a flat shadow falls to the side its X and Y give, each on its own", function()
    local N, f = load()
    local h = N.Render.Housing(f)
    local function at(x, y)
        N.Render.HousingPaint(h, rail({ cut = 0, border = false, glow = false, shadow = { alpha = 1, sigma = 0, x = x, y = y } }))
        local out = {}
        for _, t in ipairs({ h.print.drop.right, h.print.drop.bottom }) do
            if t:IsShown() then
                local _, _, r1, x1, y1 = t:GetPoint(1)
                local _, _, r2, x2, y2 = t:GetPoint(2)
                out[#out + 1] = ("%s %.0f %.0f, %s %.0f %.0f"):format(r1, x1, y1, r2, x2, y2)
            end
        end
        return (table.concat(out, " | "):gsub("%-0%f[%D]", "0"))
    end
    T.eq(at(6, -12), "TOPRIGHT 0 -10, BOTTOMRIGHT 5 -10 | BOTTOMLEFT 5 0, BOTTOMRIGHT 0 -10", "right and down")
    T.eq(at(-6, -12), "TOPLEFT -5 -10, BOTTOMLEFT 0 -10 | BOTTOMLEFT 0 0, BOTTOMRIGHT -5 -10", "left and down")
    T.eq(at(6, 12), "TOPRIGHT 0 10, BOTTOMRIGHT 5 10 | TOPLEFT 5 10, TOPRIGHT 0 0", "right and up")
    T.eq(at(0, -12), "BOTTOMLEFT 0 0, BOTTOMRIGHT 0 -10", "straight down")
    T.eq(at(-6, 0), "TOPLEFT -5 0, BOTTOMLEFT 0 0", "straight left")
end)

T.test("housing: a layer left out makes no texture; each layer's endpoints draw nothing (D4)", function()
    local N, f = load()
    local h = N.Render.Housing(f)
    N.Render.HousingPaint(h, {})
    T.eq(#textures(h), 0, "nothing asked: no texture made")
    T.falsy(h.well or h.under, "no well, no under frame")
    T.eq(T.count(h.view.jk), 0, "no border")
    N.Render.HousingPaint(h, { well = { color = { 0, 0, 0 }, alpha = 0 }, border = { color = CLASS, size = 0 },
        glow = { color = CLASS, alpha = 0, sigma = 3 }, shadow = { alpha = 0.65, sigma = 0 } })
    T.eq(#textures(h), 0, "alpha 0, size 0 and sigma 0: still no texture made")
    N.Render.HousingPaint(h, { border = { color = CLASS, size = 1.5, alpha = 0 }, glow = { color = CLASS, alpha = 0.5 },
        shadow = { alpha = 0, sigma = 3 } })
    T.eq(#textures(h), 0, "border alpha 0, glow sigma 0, shadow alpha 0: none")
    N.Render.HousingPaint(h, { glow = { alpha = 0.5, sigma = 3 } })
    T.eq(#textures(h), 0, "a glow with no color and no border to follow: none")

    N.Render.HousingPaint(h, rail({ shadow = { alpha = 0.65, sigma = 3, y = -3 } }))
    T.truthy(h.well:IsShown() and h.bloom.on and h.shadow.on and borderCount(h) > 0, "all four drawn")
    N.Render.HousingPaint(h, rail({ well = { color = { 0, 0, 0 }, alpha = 0 }, shadow = { alpha = 0.65, sigma = 3, y = -3 } }))
    T.falsy(h.well:IsShown(), "well alpha 0: hidden")
    N.Render.HousingPaint(h, rail({ border = { color = CLASS, size = 0 }, glow = { color = CLASS, alpha = 0, sigma = 3 },
        shadow = { alpha = 0.65, sigma = 3, y = -3 } }))
    T.eq(T.count(h.view.jk), 0, "border size 0: no stroke shown")
    T.falsy(h.bloom.on, "glow alpha 0: off")
    for i = 1, #h.bloom.pool do T.falsy(h.bloom.pool[i]:IsShown(), "glow piece " .. i .. " hidden") end
    T.truthy(h.shadow.on and h.under:IsShown(), "the shadow alone keeps the under frame shown")
    N.Render.HousingPaint(h, rail({ border = { color = CLASS, size = 1.5, alpha = 0 }, glow = { alpha = 0 },
        shadow = { alpha = 0, sigma = 3 } }))
    T.eq(T.count(h.view.jk), 0, "border alpha 0: no stroke")
    T.falsy(h.under:IsShown(), "glow and shadow off: the under frame hidden")
    T.eq(shown(textures(h)), 1, "only the well shows")
end)

T.test("housing: the shadow moves by its offset, y up, under the glow, in black by default", function()
    local N, f = load(252, 18)
    local h = N.Render.Housing(f)
    N.Render.HousingPaint(h, { well = { color = { 0.08, 0.09, 0.1 } }, border = { color = CLASS, size = 1.25 },
        shadow = { alpha = 0.65, sigma = 3, y = -3 } })
    local C = N.Construct
    local pieces = C.SoftOutline(252, 18, 0, C.BlurSigma(3), 0, 3, 0)
    T.eq(h.shadow.used, #pieces, "the square window outline moved 3 down")
    T.near(point(h.shadow.pool[1], 1).y, -N.Geometry.Px(f, pieces[1].y), 1e-9, "placed 3 down")
    local r, g, b, a = h.shadow.pool[1]:GetVertexColor()
    T.eq(table.concat({ r, g, b }, ","), "0,0,0", "black")
    T.eq(a, 0.65, "at .65 exactly")
    local _, sub = h.shadow.pool[1]:GetDrawLayer()
    T.eq(sub, N.Render.SOFT_SUBLEVEL.shadow, "under the glow")
    T.eq(select(4, h.well:GetVertexColor()), 1, "alpha left out is 1")
    T.eq(borderCount(h), #C.BorderRing(252, 18, 0, 1.25), "a 1.25 px perimeter")
    T.eq(h.bloom.used, 0, "no glow asked")
end)

T.test("housing: sizes are reference px through the caller's scale", function()
    local N, f = load(103, 18)
    local k = 1 / 1.2
    local h = N.Render.Housing(f)
    N.Render.HousingPaint(h, rail({ scale = k, w = 103, h = 18 }))
    local C = N.Construct
    T.near(h.masks[1]:GetWidth(), N.Geometry.Px(f, 12 * k), 1e-9, "the angle scales")
    T.eq(h.bloom.used, #C.SoftOutline(103, 18, 6 * k, C.BlurSigma(3) * k, 0, 0, 1.5 * k), "the glow scales")
    T.eq(borderCount(h), #C.BorderRing(103, 18, 6 * k, 1.5 * k), "the border scales")
end)

T.test("housing: unchanged values set nothing again; a change repaints only what it touches", function()
    local N, f = load()
    local h = N.Render.Housing(f)
    N.Render.HousingPaint(h, rail())
    local built, drawn = 0, 0
    local soft, exec = N.Construct.SoftOutline, N.Render.Execute
    N.Construct.SoftOutline = function(...) built = built + 1 return soft(...) end
    N.Render.Execute = function(...) drawn = drawn + 1 return exec(...) end
    local calls = 0
    local set = h.well.SetVertexColor
    h.well.SetVertexColor = function(...) calls = calls + 1 return set(...) end
    N.Render.HousingPaint(h, rail())
    T.eq(calls + built + drawn, 0, "the same values: nothing set")
    N.Render.HousingPaint(h, rail({ glow = { alpha = 0.4, sigma = 3, spread = 1.5 } }))
    T.eq(built .. "," .. drawn, "0,0", "the glow's alpha: recolored, not placed, the border untouched")
    T.eq(select(4, h.bloom.pool[1]:GetVertexColor()), 0.4)
    N.Render.HousingPaint(h, rail({ glow = { alpha = 0.4, sigma = 4, spread = 1.5 } }))
    T.eq(built, 1, "the glow's sigma: placed again")
    N.Render.HousingPaint(h, rail({ glow = { alpha = 0.4, sigma = 4, spread = 1.5 }, border = { color = { 0, 1, 0 }, size = 1.5 } }))
    T.eq(drawn, 1, "the border's color: drawn again")
    N.Construct.SoftOutline, N.Render.Execute = soft, exec
end)

T.test("housing: art is pooled; a release hides it all and the next paint reuses it", function()
    local N, f = load()
    local h = N.Render.Housing(f)
    N.Render.HousingPaint(h, rail({ shadow = { alpha = 0.65, sigma = 3, y = -3 } }))
    local made = #textures(h)
    T.truthy(made > 0, "drawn")
    N.Render.HousingAway(h)
    T.eq(shown(textures(h)), 0, "released: nothing shows")
    T.eq(T.count(h.view.jk), 0, "the border's textures back in its pool")
    T.falsy(h.under:IsShown(), "the under frame hidden")
    N.Render.HousingPaint(h, rail({ shadow = { alpha = 0.65, sigma = 3, y = -3 } }))
    T.eq(#textures(h), made, "the same paint after a release makes no texture")
    T.truthy(h.well:IsShown() and h.bloom.on and h.shadow.on and borderCount(h) > 0, "and draws it whole")
    N.Render.HousingPaint(h, rail({ cut = 0, shadow = { alpha = 0.65, sigma = 3, y = -3 } }))
    N.Render.HousingPaint(h, rail({ side = "right", shadow = { alpha = 0.65, sigma = 3, y = -3 } }))
    T.eq(#textures(h), made, "another shape and side reuse the pools")
    T.falsy(f:GetScript("OnUpdate") or h.view.layer:GetScript("OnUpdate") or h.under:GetScript("OnUpdate"),
        "no per-frame work at rest")
end)

T.test("housing: the frame's own size when none is given; a resize repaints", function()
    local N, f = load(124, 21)
    local h = N.Render.Housing(f)
    N.Render.HousingPaint(h, rail())
    T.eq(borderCount(h), #N.Construct.BorderRing(124, 21, 6, 1.5))
    f:SetSize(160 / 1.2, 21 / 1.2)
    N.Render.HousingPaint(h, rail())
    T.eq(borderCount(h), #N.Construct.BorderRing(160, 21, 6, 1.5), "the new 160 px with no value changed")
end)

-- Every texture the housing has made that wears a mask, by its mask count.
local function masked(h)
    local out = {}
    for _, t in ipairs(textures(h)) do out[#out + 1] = t:GetNumMaskTextures() end
    return out
end

T.test("housing: a release takes every mask off its pooled art; each reuse puts one back", function()
    local N, f = load()
    local h = N.Render.Housing(f)
    local full = rail({ shadow = { alpha = 0.65, sigma = 3, y = -3 } })
    N.Render.HousingPaint(h, full)
    local soft = {}
    for _, l in ipairs({ h.bloom, h.shadow }) do for i = 1, l.used do soft[#soft + 1] = l.pool[i] end end
    T.eq(h.well:GetNumMaskTextures(), 1, "painted: the well wears the angle mask")
    for i, t in ipairs(soft) do T.eq(t:GetNumMaskTextures(), 1, "painted: soft piece " .. i .. " wears the outside mask") end
    for round = 1, 4 do
        N.Render.HousingAway(h)
        for i, n in ipairs(masked(h)) do T.eq(n, 0, round .. ": released texture " .. i .. " wears no mask") end
        N.Render.HousingPaint(h, full)
        T.eq(h.well:GetNumMaskTextures(), 1, round .. ": the well wears one mask again")
        T.eq(h.well:GetMaskTexture(1), h.masks[1], round .. ": the angle mask")
        for i, t in ipairs(soft) do
            T.eq(t:GetNumMaskTextures(), 1, round .. ": soft piece " .. i .. " wears one mask")
            T.eq(t:GetMaskTexture(1), h.underMask, round .. ": the outside mask")
        end
    end
end)

T.test("housing: a glow or shadow turned off and on with the same shape and tint draws again", function()
    local N, f = load()
    local h = N.Render.Housing(f)
    local shadow = { alpha = 0.65, sigma = 3, y = -3 }
    N.Render.HousingPaint(h, rail({ shadow = shadow }))
    local glowN, shadowN = h.bloom.used, h.shadow.used
    N.Render.HousingPaint(h, rail({ glow = { alpha = 0, sigma = 3, spread = 1.5 }, shadow = shadow }))
    T.falsy(h.bloom.on, "the glow off")
    N.Render.HousingPaint(h, rail({ shadow = shadow }))
    T.truthy(h.bloom.on, "the glow on again")
    T.eq(h.bloom.used, glowN, "with its pieces")
    for i = 1, h.bloom.used do
        local t = h.bloom.pool[i]
        T.truthy(t:IsShown(), "glow piece " .. i .. " shown")
        T.eq(select(4, t:GetVertexColor()), 0.22, "glow piece " .. i .. " at its alpha")
        T.eq(t:GetNumMaskTextures(), 1, "glow piece " .. i .. " wears one mask")
    end
    N.Render.HousingPaint(h, rail({ shadow = { alpha = 0, sigma = 3, y = -3 } }))
    T.falsy(h.shadow.on, "the shadow off")
    N.Render.HousingPaint(h, rail({ shadow = shadow }))
    T.truthy(h.shadow.on and h.under:IsShown(), "the shadow on again")
    T.eq(h.shadow.used, shadowN, "with its pieces")
    for i = 1, h.shadow.used do
        local t = h.shadow.pool[i]
        T.truthy(t:IsShown(), "shadow piece " .. i .. " shown")
        T.eq(select(4, t:GetVertexColor()), 0.65, "shadow piece " .. i .. " at its alpha")
        T.eq(t:GetNumMaskTextures(), 1, "shadow piece " .. i .. " wears one mask")
    end
end)

T.test("housing: a new effective scale with the same px size and values repaints", function()
    local N, f = load()
    local h = N.Render.Housing(f)
    N.Render.HousingPaint(h, rail({ w = 124, h = 21 }))
    f:SetScale(1.25)
    f:SetSize(124 / 1.5, 21 / 1.5)
    local w, hh = N.Geometry.SizePx(f)
    T.near(w, 124, 1e-9, "the same 124 px wide")
    T.near(hh, 21, 1e-9, "and 21 px tall")
    N.Render.HousingPaint(h, rail({ w = 124, h = 21 }))
    T.near(h.masks[1]:GetWidth(), N.Geometry.Px(f, 12), 1e-9, "the angle mask at the new scale's 12 px")
    T.near(h.underMask:GetWidth(), N.Geometry.Px(f, 12), 1e-9, "and the outside mask")
    local pieces = N.Construct.SoftOutline(124, 21, 6, N.Construct.BlurSigma(3), 0, 0, 1.5)
    T.near(point(h.bloom.pool[1], 1).x, N.Geometry.Px(f, pieces[1].x), 1e-9, "the glow placed at the new scale")
end)

T.test("housing: a collapsed chassis draws nothing; area brings it back", function()
    local N, f = load()
    local h = N.Render.Housing(f)
    local full = rail({ shadow = { alpha = 0.65, sigma = 3, y = -3 } })
    N.Render.HousingPaint(h, full)
    local flat = rail({ w = 0, h = 21, cut = 0, shadow = { alpha = 0.65, sigma = 3, y = -3 } })
    N.Render.HousingPaint(h, flat)
    T.eq(shown(textures(h)), 0, "w 0, cut 0: nothing shows")
    T.falsy(h.bloom.on or h.shadow.on or h.under:IsShown(), "no glow, no shadow")
    T.eq(borderCount(h), 0, "no border")
    f:SetSize(0, 21 / 1.2)
    N.Render.HousingPaint(h, rail({ cut = 0, shadow = { alpha = 0.65, sigma = 3, y = -3 } }))
    T.eq(shown(textures(h)), 0, "a frame 0 px wide: nothing shows")
    local N2, f2 = load()
    local h2 = N2.Render.Housing(f2)
    N2.Render.HousingPaint(h2, flat)
    T.eq(shown(textures(h2)), 0, "a first paint with no area shows nothing")
    f:SetSize(124 / 1.2, 21 / 1.2)
    N.Render.HousingPaint(h, full)
    T.truthy(h.well:IsShown() and h.bloom.on and h.shadow.on and borderCount(h) > 0, "area again: drawn whole")
end)

T.test("housing: its shadow and glow stay in its own frame's strata, under what lies over that", function()
    local N = load()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(120, 30)
    f:SetFrameStrata("LOW")
    f:SetFrameLevel(20)
    local h = N.Render.Housing(f, { id = "strata" })
    local shadow = { w = 120, h = 30, cut = 0, shadow = { alpha = 0.8, sigma = 3, y = -2 } }
    N.Render.HousingPaint(h, shadow)
    T.eq(h.under:GetFrameStrata(), "LOW", "not its parent's")
    N.Render.HousingStrata(h, "HIGH")
    T.eq(f:GetFrameStrata(), "HIGH")
    T.eq(h.under:GetFrameStrata(), "HIGH", "moved with it")
    T.eq(h.under:GetFrameLevel(), 19)
end)
