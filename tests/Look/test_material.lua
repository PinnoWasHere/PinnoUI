local stub = require("stub")

-- Render.Material, the Study 027 V2 material, on a bare status bar with no frame of PenUltimate UI's
-- around it: the angle's masks, the well, the fill in its modes, the Both split by a helper
-- bar, the clip past the fill with the ghost and the glow, the grain and the strokes. Health
-- values reach only the client's setters.

local ns

-- PenUltimate UI at 5120 x 1440 and UI scale 0.64 (1.2 px a unit), and a 368 x 30 px status bar.
local function load()
    local _
    _, ns = stub.LoadPlugin({ module = true, before = function() stub.SetScreen(5120, 1440, 0.64) end })
    local bar = CreateFrame("StatusBar", nil, UIParent)
    bar:SetSize(368 / 1.2, 30 / 1.2)
    bar:SetFrameLevel(10)
    return ns, bar
end

-- The material on a fresh bar, with Player unreachable while it builds and paints.
local function material(r)
    local N, bar = load()
    local player = N.Player
    N.Player = setmetatable({}, { __index = function(_, k) error("the material reached Player." .. tostring(k), 2) end })
    local m = N.Render.Material(bar)
    N.Render.MaterialPaint(m, r or {})
    N.Player = player
    return m, bar, N
end

local function point(region, i)
    local p, rel, rp, x, y = region:GetPoint(i)
    return { p = p, rel = rel, rp = rp, x = x, y = y }
end

local function px(N, bar, n) return N.Geometry.Px(bar, n) end

local function chassis(m)
    return { m.well, m.fill, m.lo, m.hi, m.ghost, m.glow[1], m.glow[2], m.glow[3], m.grain }
end

T.test("material: builds and paints on a bare status bar with no Player", function()
    local m, bar, N = material()
    T.eq(bar.material, m, "the bar knows its material")
    T.eq(m.past:GetFrameLevel(), 11, "the clip past the fill at L + 1")
    T.eq(m.over:GetFrameLevel(), 12, "the overlay at L + 2")
    T.eq(m.well, bar.back, "the well is the bar's back")
    T.eq(m.fill:GetTexture(), N.Media.WHITE, "a white fill")
    local w, h = N.Geometry.SizePx(bar)
    T.near(w, 368, 1e-6, "368 px wide")
    T.near(h, 30, 1e-6, "30 px tall")
    bar:SetFrameLevel(20)
    N.Render.MaterialPaint(m, {})
    T.eq(m.past:GetFrameLevel() .. "," .. m.over:GetFrameLevel(), "21,22", "a paint follows the bar's level")
end)

T.test("material: one angle mask on every chassis texture; cut 0 is solid", function()
    local m, bar, N = material()
    for i, t in ipairs(chassis(m)) do T.eq(t:GetNumMaskTextures(), 1, "texture " .. i .. " wears one mask") end
    T.eq(#m.masks, 3, "one mask for each frame: the bar, the clip and the overlay")
    T.eq(m.well:GetMaskTexture(1), m.masks[1], "the bar's textures wear the bar's mask")
    T.eq(m.ghost:GetMaskTexture(1), m.masks[2], "the clip's textures wear the clip's mask")
    T.eq(m.grain:GetMaskTexture(1), m.masks[3], "the grain wears the overlay's")
    for _, mk in ipairs(m.masks) do
        T.eq(mk:GetTexture(), N.Media.SHAPES.slant[32], "a 30 px tall cut takes the 32 px image")
        T.near(mk:GetWidth(), px(N, bar, 20), 1e-9, "the mask is twice the 10 px cut wide")
        local tl, bl = point(mk, 1), point(mk, 2)
        T.eq(tl.p .. ">" .. tl.rp, "TOPLEFT>TOPLEFT", "on the bar's top left")
        T.eq(bl.p .. ">" .. bl.rp, "BOTTOMLEFT>BOTTOMLEFT", "and bottom left")
        T.eq(tl.rel, bar, "anchored to the bar")
    end
    -- The slanted side's border is part of the strokes' exact outline: pixels along the angle.
    local slanted = 0
    for key, t in pairs(m.view.jk) do
        local _, _, _, x = t:GetPoint(1)
        if key:find("^mat:border") and t:IsShown() and x < px(N, bar, 9) then slanted = slanted + 1 end
    end
    T.truthy(slanted > 0, "the angle's side drawn with the outline")
    N.Render.MaterialPaint(m, { cut = 0 })
    for _, mk in ipairs(m.masks) do T.eq(mk:GetTexture(), N.Media.WHITE, "cut 0: solid white") end
end)

T.test("material: the fill's gradient ends carry the opacity", function()
    local m, _, N = material({ alpha = 0.5 })
    local R, M = N.Style.R1, N.Style.M028
    local g = m.fill.__gradient
    T.eq(g[1], "HORIZONTAL", "left to right")
    T.rgb({ g[2].r, g[2].g, g[2].b }, M.classes.DRUID[1], "primary at the left")
    T.rgb({ g[3].r, g[3].g, g[3].b }, M.classes.DRUID[2], "secondary at the right")
    T.eq(g[2].a .. "," .. g[3].a, "0.5,0.5", "the opacity in both ends")
    N.Render.MaterialPaint(m, { mode = "dark", alpha = 0.8 })
    g = m.fill.__gradient
    T.rgb({ g[2].r, g[2].g, g[2].b }, R.dark, "Dark: one color")
    T.rgb({ g[3].r, g[3].g, g[3].b }, R.dark, "at both ends")
    T.eq(g[3].a, 0.8, "at the opacity")
    T.falsy(m.lo:IsShown() or m.hi:IsShown(), "no Both pieces outside Both")
    local mage = M.classes.MAGE
    N.Render.MaterialPaint(m, { from = mage[1], to = mage[2] })
    g = m.fill.__gradient
    T.rgb({ g[3].r, g[3].g, g[3].b }, mage[2], "a class pair from the caller")
end)

T.test("material: Both splits at 68% through a helper bar given the same values", function()
    local m, bar, N = material({ mode = "both", alpha = 0.9 })
    local R = N.Style.R1
    T.near(m.split:GetWidth(), bar:GetWidth() * 0.68, 1e-9, "the helper is 68% of the bar")
    T.eq(m.split:GetAlpha(), 0, "and draws nothing")
    local _, _, _, a = m.fill:GetVertexColor()
    T.eq(a, 0, "the fill goes clear under the pieces")
    T.truthy(m.lo:IsShown() and m.hi:IsShown(), "both pieces shown")
    local edge = m.split:GetStatusBarTexture()
    T.eq(point(m.lo, 2).rel, edge, "the low piece ends on the helper's fill")
    T.eq(point(m.hi, 1).rel, edge, "the high piece starts there")
    T.eq(point(m.hi, 2).rel, m.fill, "and ends on the fill's edge")
    local lo, hi = m.lo.__gradient, m.hi.__gradient
    T.rgb({ lo[2].r, lo[2].g, lo[2].b }, R.both[1], "stop 0")
    T.rgb({ lo[3].r, lo[3].g, lo[3].b }, R.both[2], "the middle stop")
    T.rgb({ hi[2].r, hi[2].g, hi[2].b }, R.both[2], "the middle stop again")
    T.rgb({ hi[3].r, hi[3].g, hi[3].b }, N.Style.M028.classes.DRUID[1], "the class primary at the end")
    T.eq(lo[2].a .. "," .. hi[3].a, "0.9,0.9", "the opacity in the pieces")
    N.Render.MaterialValue(m, 0, 3200, 2240)
    T.eq(table.concat({ m.split:GetMinMaxValues() }, ","), "0,3200", "the helper's range")
    T.eq(m.split:GetValue(), 2240, "the helper's value")
    T.eq(m.bar:GetValue(), 2240, "the bar's value")
    T.eq(table.concat({ m.ghostBar:GetMinMaxValues() }, ","), "0,3200", "the ghost's range")
    N.Render.MaterialPaint(m, { mode = "both", bothAt = 0.5 })
    T.near(m.split:GetWidth(), bar:GetWidth() * 0.5, 1e-9, "a set split moves the helper")
end)

T.test("material: secret health reaches only the setters", function()
    local m, _, N = material({ mode = "both" })
    local hp, max = stub.Secret(1500), stub.Secret(3200)
    T.noerror(function() N.Render.MaterialValue(m, 0, max, hp) end, "a secret value and range")
    T.noerror(function() N.Render.MaterialGhost(m, hp) end, "a secret ghost value")
    T.eq(m.bar:GetValue(), hp, "the bar holds the value as given")
    T.eq(m.split:GetValue(), hp, "the helper holds the same value")
    T.eq(stub.Plain(select(2, m.split:GetMinMaxValues())), 3200, "and the same range")
    T.noerror(function() N.Render.MaterialPaint(m, { mode = "both" }) end, "a paint after a secret value")
    local col = { GetRGB = function() return stub.Secret(0.2), stub.Secret(0.8), stub.Secret(0.3) end }
    T.noerror(function() N.Render.MaterialPaint(m, { mode = "flat", flat = col, alpha = 0.7 }) end,
        "a secret curve color")
    local r, _, _, a = m.fill:GetVertexColor()
    T.eq(stub.Plain(r), 0.2, "the flat fill takes the curve's color")
    T.eq(a, 0.7, "at the fill's opacity")
    T.eq(stub.Plain((m.glow[2]:GetVertexColor())), 0.2, "the glow takes it too")
end)

T.test("material: glow hidden at 0, drawn from 1, no dead zone", function()
    local m, bar, N = material({ glow = 0 })
    for i = 1, 3 do T.falsy(m.glow[i]:IsShown(), "strength 0 hides quad " .. i) end
    for _, s in ipairs({ 1, 5, 20, 21, 46, 100 }) do
        N.Render.MaterialPaint(m, { glow = s })
        T.truthy(m.glow[1]:IsShown() and m.glow[3]:IsShown(), "strength " .. s .. " draws its caps")
    end
    N.Render.MaterialPaint(m, { glow = 46 })
    local q = N.Construct.GlowQuads(46, 30, 5.6)
    for i = 1, 3 do
        T.eq(m.glow[i]:GetParent(), m.past, "quad " .. i .. " in the clip past the fill")
        T.eq(m.glow[i]:GetTexture(), N.Media.SHAPES.glowEdge, "the glow image")
        T.eq(point(m.glow[i], 1).rel, m.fill, "anchored to the fill's edge")
    end
    T.near(m.glow[1]:GetWidth(), px(N, bar, q.w), 1e-9, "as wide as the glow reaches")
    T.near(m.glow[1]:GetHeight(), px(N, bar, q.cap), 1e-9, "a cap's height")
    T.eq(table.concat({ m.glow[3]:GetTexCoord() }, ","), "0,1,1,0", "the bottom cap turned over")
    T.eq(table.concat({ m.glow[2]:GetTexCoord() }, ","), "0,1,1,1", "the middle at full strength")
    local r, g, b, a = m.glow[2]:GetVertexColor()
    T.rgb({ r, g, b }, N.Style.M028.classes.DRUID[2], "the fill's end color")
    T.eq(a, 1, "at the fill's opacity")
    N.Render.MaterialPaint(m, { glow = 100 })
    T.falsy(m.glow[2]:IsShown(), "caps that meet leave no middle")
end)

T.test("material: the fill's opacity hides the fill, pieces and glow, not the ghost or well", function()
    local m, _, N = material({ mode = "both", alpha = 0 })
    T.falsy(m.fill:IsShown(), "fill hidden")
    T.falsy(m.lo:IsShown() or m.hi:IsShown(), "Both pieces hidden")
    for i = 1, 3 do T.falsy(m.glow[i]:IsShown(), "glow hidden") end
    T.truthy(m.ghost:IsShown(), "the ghost stays")
    T.truthy(m.well:IsShown(), "the well stays")
    N.Render.MaterialPaint(m, { mode = "both", alpha = 0.5 })
    T.truthy(m.fill:IsShown() and m.lo:IsShown() and m.glow[1]:IsShown(), "back at 50%")
    N.Render.MaterialPaint(m, { wellAlpha = 0, ghostAlpha = 0 })
    T.falsy(m.well:IsShown(), "the well at 0 is hidden")
    T.falsy(m.ghost:IsShown(), "the ghost at 0 is hidden")
    N.Render.MaterialPaint(m, { ghostOn = false })
    T.falsy(m.ghost:IsShown(), "the ghost off")
end)

T.test("material: the ghost lives in the clip past the fill", function()
    local m, bar, N = material()
    local R = N.Style.R1
    T.eq(m.ghost:GetParent(), m.past, "the ghost is the clip's")
    T.truthy(m.past:DoesClipChildren(), "the clip clips")
    local tl, br = point(m.past, 1), point(m.past, 2)
    T.eq(tl.rel, m.fill, "the clip starts on the fill")
    T.eq(tl.p .. ">" .. tl.rp, "TOPLEFT>TOPRIGHT", "at its edge")
    T.eq(br.rel, bar, "and runs to the bar's end")
    T.eq(point(m.ghost, 1).rel, m.ghostBar:GetStatusBarTexture(), "the ghost follows its own helper bar")
    T.eq(m.ghostBar:GetAlpha(), 0, "which draws nothing")
    local r, g, b, a = m.ghost:GetVertexColor()
    T.rgb({ r, g, b }, R.ghost, "the ghost's crimson")
    T.eq(a, R.ghostAlpha, "at 0.78")
    N.Render.MaterialGhost(m, 2600, 2)
    T.eq(m.ghostBar:GetValue(), 2600, "the ghost's value")
    T.eq(m.ghostBar.__interp, 2, "with the caller's glide")
end)

T.test("material: grain tiles one texel a pixel; smooth hides it", function()
    local m, _, N = material()
    T.eq(m.grain:GetTexture(), N.Media.SHAPES.grain, "the grain image")
    T.eq(m.grain.__wrap .. "," .. m.grain.__filter, "REPEAT,NEAREST", "repeated, unfiltered")
    local c = { m.grain:GetTexCoord() }
    T.near(c[2], 368 / 256, 1e-9, "368 texels across")
    T.near(c[4], 30 / 256, 1e-9, "30 texels down")
    local _, _, _, a = m.grain:GetVertexColor()
    T.eq(a, 0.065, "at the source's opacity")
    N.Render.MaterialPaint(m, { grain = 0 })
    T.falsy(m.grain:IsShown(), "smooth: no grain")
end)

T.test("material: the strokes draw through the overlay view", function()
    local m, _, N = material()
    local R = N.Style.R1
    local border, identity = 0, 0
    for key, t in pairs(m.view.jk) do
        T.truthy(t:IsShown(), key .. " shown")
        if key:find("^mat:border") then
            border = border + 1
            local r, g, b = t:GetVertexColor()
            T.rgb({ r, g, b }, N.Style.M028.classes.DRUID[1], "the border in the pair's start color")
        elseif key:find("^mat:underline") then
            identity = identity + 1
            local r, g, b = t:GetVertexColor()
            T.rgb({ r, g, b }, R.cream, "the identity's cream")
        end
    end
    T.truthy(border > 0, "border pieces")
    T.truthy(identity > 0, "underline pieces")
    N.Render.MaterialPaint(m, { identity = { kind = "none" }, border = { alpha = 0 } })
    T.eq(T.count(m.view.jk), 0, "no identity and a clear border draw no strokes")
    T.eq(T.count(m.view.jk), 0, "nor the angle's side")
    N.Render.MaterialPaint(m, { identity = { kind = "spine", color = R.darkInk } })
    local spine = 0
    for key, t in pairs(m.view.jk) do
        if key:find("^mat:spine") then
            spine = spine + 1
            local r, g, b = t:GetVertexColor()
            T.rgb({ r, g, b }, R.darkInk, "the caller's identity color")
        end
    end
    T.truthy(spine > 0, "the spine draws")
end)

T.test("material: one switch takes the glow's angle mask off and puts it back", function()
    local m, _, N = material()
    T.eq(N.Render.GlowMasked, true, "masked by default")
    N.Render.GlowMasked = false
    N.Render.MaterialPaint(m, {})
    for i = 1, 3 do T.eq(m.glow[i]:GetNumMaskTextures(), 0, "glow quad " .. i .. " unmasked") end
    T.eq(m.ghost:GetNumMaskTextures(), 1, "the ghost keeps its mask")
    N.Render.GlowMasked = true
    N.Render.MaterialPaint(m, {})
    for i = 1, 3 do T.eq(m.glow[i]:GetNumMaskTextures(), 1, "glow quad " .. i .. " masked again") end
end)

T.test("material: a paint with the same values sets nothing again; one value changed repaints", function()
    local m, _, N = material({ glow = 46 })
    local calls = 0
    local set = m.glow[1].SetVertexColor
    m.glow[1].SetVertexColor = function(...) calls = calls + 1 return set(...) end
    N.Render.MaterialPaint(m, { glow = 46 })
    T.eq(calls, 0, "unchanged: no repaint")
    N.Render.MaterialPaint(m, { glow = 60 })
    T.eq(calls, 1, "changed: repainted")
    N.Render.MaterialAway(m)
    N.Render.MaterialPaint(m, { glow = 60 })
    T.eq(calls, 2, "after Away the same values paint again")
    T.truthy(m.past:IsShown(), "and the material is back")
end)
T.test("material: a bare bar resized repaints at its new size with the same values", function()
    local m, bar, N = material({ mode = "both" })
    T.near(m.split:GetWidth(), bar:GetWidth() * 0.68, 1e-9, "68% at 368 px")
    bar:SetSize(200 / 1.2, 30 / 1.2)
    N.Render.MaterialPaint(m, { mode = "both" })
    T.near(m.split:GetWidth(), bar:GetWidth() * 0.68, 1e-9, "68% of the new 200 px with no other value changed")
end)
T.test("material: Away takes every mask off; each paint after puts one back, the glow's by its switch", function()
    local m, _, N = material({ bloom = { alpha = 0.25, sigma = 4 }, shadow = { alpha = 0.5, sigma = 3, y = -2 } })
    local soft = {}
    for _, l in ipairs({ m.bloom, m.shadow }) do for i = 1, l.used do soft[#soft + 1] = l.pool[i] end end
    T.truthy(#soft > 0, "soft pieces drawn")
    local widths = {}
    for i, mk in ipairs(m.masks) do widths[i] = mk:GetWidth() end
    for round = 1, 4 do
        N.Render.MaterialAway(m)
        for i, t in ipairs(chassis(m)) do T.eq(t:GetNumMaskTextures(), 0, round .. ": chassis texture " .. i .. " unmasked") end
        for i, t in ipairs(soft) do T.eq(t:GetNumMaskTextures(), 0, round .. ": soft piece " .. i .. " unmasked") end
        N.Render.MaterialPaint(m, { bloom = { alpha = 0.25, sigma = 4 }, shadow = { alpha = 0.5, sigma = 3, y = -2 } })
        for i, t in ipairs(chassis(m)) do T.eq(t:GetNumMaskTextures(), 1, round .. ": chassis texture " .. i .. " wears one mask") end
        T.eq(m.well:GetMaskTexture(1), m.masks[1], round .. ": the well the bar's mask")
        T.eq(m.ghost:GetMaskTexture(1), m.masks[2], round .. ": the ghost the clip's")
        T.eq(m.grain:GetMaskTexture(1), m.masks[3], round .. ": the grain the overlay's")
        for i, t in ipairs(soft) do
            T.eq(t:GetNumMaskTextures(), 1, round .. ": soft piece " .. i .. " wears one mask")
            T.eq(t:GetMaskTexture(1), m.underMask, round .. ": the outside mask")
        end
        for i, mk in ipairs(m.masks) do
            T.eq(mk:GetTexture(), N.Media.SHAPES.slant[32], round .. ": mask " .. i .. " the same slant")
            T.near(mk:GetWidth(), widths[i], 1e-9, round .. ": mask " .. i .. " the same width")
        end
    end
    N.Render.GlowMasked = false
    N.Render.MaterialPaint(m, {})
    N.Render.MaterialAway(m)
    N.Render.MaterialPaint(m, {})
    for i = 1, 3 do T.eq(m.glow[i]:GetNumMaskTextures(), 0, "switched off: glow quad " .. i .. " stays unmasked") end
    T.eq(m.ghost:GetNumMaskTextures(), 1, "the ghost masked")
    N.Render.GlowMasked = true
    N.Render.MaterialPaint(m, {})
    for i = 1, 3 do T.eq(m.glow[i]:GetNumMaskTextures(), 1, "switched on: glow quad " .. i .. " masked once") end
end)

T.test("material: a new effective scale with the same px size and values repaints", function()
    local m, bar, N = material({ w = 368, h = 30 })
    bar:SetScale(1.25)
    bar:SetSize(368 / 1.5, 30 / 1.5)
    local w, h = N.Geometry.SizePx(bar)
    T.near(w, 368, 1e-9, "the same 368 px wide")
    T.near(h, 30, 1e-9, "and 30 px tall")
    N.Render.MaterialPaint(m, { w = 368, h = 30 })
    for i, mk in ipairs(m.masks) do T.near(mk:GetWidth(), px(N, bar, 20), 1e-9, "mask " .. i .. " at the new scale's 20 px") end
end)

T.test("material: a collapsed chassis draws nothing; area brings it back", function()
    local r = { w = 0, h = 30, cut = 0, bloom = { alpha = 0.25, sigma = 4 }, shadow = { alpha = 0.5, sigma = 3, y = -2 } }
    local m, bar, N = material(r)
    T.falsy(m.well:IsShown(), "no well")
    T.falsy(m.bloom.on or m.shadow.on or m.under:IsShown(), "no bloom, no shadow")
    T.falsy(m.grain:IsShown(), "no grain")
    T.falsy(m.glowOn, "no vibrancy")
    for key, t in pairs(m.view.jk) do T.falsy(t:IsShown(), key .. " no stroke") end
    N.Render.MaterialPaint(m, { cut = 0, bloom = { alpha = 0.25, sigma = 4 }, shadow = { alpha = 0.5, sigma = 3, y = -2 } })
    T.truthy(m.well:IsShown() and m.bloom.on and m.shadow.on and m.grain:IsShown(), "area again: drawn whole")
    local n = 0
    for _, t in pairs(m.view.jk) do if t:IsShown() then n = n + 1 end end
    T.truthy(n > 0, "and its strokes")
end)

-- == The soft outlines (bloom and shadow) and the border flash ==

T.test("material: the bloom is the chassis grown and blurred under the bar, in the fill's start color", function()
    local m, bar, N = material({ bloom = { alpha = 0.25, sigma = 4, spread = 2 } })
    local R = N.Style.M028
    T.truthy(m.bloom.on and m.under:IsShown(), "drawn")
    T.eq(m.under:GetFrameLevel(), 8, "two levels under the bar (10), the collar's 9 left free")
    T.eq(m.under:GetParent(), bar:GetParent(), "beside the bar, so the frame's fade and alpha reach it")
    local pieces = N.Construct.SoftOutline(368, 30, 10, N.Construct.BlurSigma(4), 0, 0, 2)
    T.eq(m.bloom.used, #pieces, "one texture a piece")
    local mk = m.underMask
    T.eq(mk:GetTexture(), N.Media.SHAPES.slantOut[32], "the angle's outside mask")
    T.eq(mk.__wrap, "CLAMPTOWHITE", "white past it")
    T.near(mk:GetWidth(), px(N, bar, 20), 1e-9, "twice the cut wide")
    for i = 1, m.bloom.used do
        local t, p = m.bloom.pool[i], pieces[i]
        T.truthy(t:IsShown(), i .. " shown")
        T.eq(t:GetNumMaskTextures(), 1, i .. " wears the mask")
        local _, sub = t:GetDrawLayer()
        T.eq(sub, N.Render.SOFT_SUBLEVEL.bloom, i .. " over the shadow")
        local r, g, b, a = t:GetVertexColor()
        T.truthy(math.abs(r - R.classes.DRUID[1][1]) < 1e-9 and math.abs(b - R.classes.DRUID[1][3]) < 1e-9, i .. " start color")
        T.eq(a, 0.25, i .. " at its alpha exactly")
        local want = p.kind == "corner" and N.Media.SHAPES.softWedge[p.wedge] or p.kind == "edge" and N.Media.SHAPES.softEdge
            or N.Media.WHITE
        T.eq(t:GetTexture(), want, i .. " " .. p.kind)
        local a1, a2 = point(t, 1), point(t, 2)
        T.near(a1.x, px(N, bar, p.x), 1e-9, i .. " left")
        T.near(a2.x - a1.x, px(N, bar, p.w), 1e-9, i .. " width")
        T.near(a1.y - a2.y, px(N, bar, p.h), 1e-9, i .. " height")
    end
    N.Render.MaterialPaint(m, { bloom = { alpha = 0.25, sigma = 4, color = { 0.1, 0.9, 0.2 } } })
    T.eq(select(2, m.bloom.pool[1]:GetVertexColor()), 0.9, "its own color when set")
    N.Render.MaterialPaint(m, { bloom = { alpha = 0, sigma = 4 } })
    T.falsy(m.bloom.on, "alpha 0 draws nothing")
    for i = 1, #m.bloom.pool do T.falsy(m.bloom.pool[i]:IsShown(), i .. " hidden") end
    N.Render.MaterialPaint(m, { bloom = { alpha = 0.3, sigma = 0 } })
    T.falsy(m.bloom.on, "sigma 0 draws nothing")
    N.Render.MaterialPaint(m, { cut = 0, bloom = { alpha = 0.3, sigma = 4 } })
    T.eq(m.underMask:GetTexture(), N.Media.WHITE, "a square end: the mask solid")
end)

T.test("material: the bloom's saturation, 1 the color, 0 a gray of the same luminance", function()
    local m, _, N = material({ bloom = { color = { 1, 0.5, 0 }, saturation = 0 } })
    local r, g, b = m.bloom.pool[1]:GetVertexColor()
    local y = 0.213 + 0.715 * 0.5
    T.near(r, y, 1e-9, "gray red")
    T.near(g, y, 1e-9, "gray green")
    T.near(b, y, 1e-9, "gray blue")
    N.Render.MaterialPaint(m, { bloom = { color = { 1, 0.5, 0 }, saturation = 1 } })
    r, g, b = m.bloom.pool[1]:GetVertexColor()
    T.eq(r .. "," .. g .. "," .. b, "1,0.5,0", "full saturation: the color itself")
end)

T.test("material: the bloom and the shadow stay at zero health", function()
    local m, bar, N = material({ bloom = { alpha = 0.25, sigma = 4 }, shadow = { alpha = 0.5, sigma = 4, x = 0, y = -2 } })
    N.Render.MaterialValue(m, 0, 100, 0)
    N.Render.FillShown(bar, false)
    for i = 1, m.bloom.used do T.truthy(m.bloom.pool[i]:IsShown(), "bloom " .. i .. " kept") end
    for i = 1, m.shadow.used do T.truthy(m.shadow.pool[i]:IsShown(), "shadow " .. i .. " kept") end
    N.Render.MaterialPaint(m, { glow = 0, bloom = { alpha = 0.25, sigma = 4 } })
    T.truthy(m.bloom.on, "no vibrancy: the bloom still draws")
end)

T.test("material: the shadow is grown, moved by its offset, y up, under the bloom", function()
    local m, bar, N = material({ shadow = { alpha = 0.5, sigma = 3, spread = 2, x = 3, y = -2, color = { 0, 0, 0 } } })
    T.truthy(m.shadow.on, "drawn")
    local pieces = N.Construct.SoftOutline(368, 30, 10, N.Construct.BlurSigma(3), 3, 2, 2)
    T.eq(m.shadow.used, #pieces, "the outline grown 2, moved 3 right and 2 down")
    T.near(point(m.shadow.pool[1], 1).x, px(N, bar, pieces[1].x), 1e-9, "placed as the outline")
    local _, sub = m.shadow.pool[1]:GetDrawLayer()
    T.eq(sub, N.Render.SOFT_SUBLEVEL.shadow, "under the bloom")
    T.eq(select(4, m.shadow.pool[1]:GetVertexColor()), 0.5, "at its alpha exactly")
    N.Render.MaterialPaint(m, { shadow = { alpha = 0, sigma = 3 }, bloom = { alpha = 0 } })
    T.falsy(m.shadow.on or m.under:IsShown(), "alpha 0 draws nothing")
    N.Render.MaterialAway(m)
    N.Render.MaterialPaint(m, { shadow = { alpha = 0.5, sigma = 3, x = 3, y = -2 } })
    T.truthy(m.shadow.on, "back after Away")
    N.Render.MaterialAway(m)
    T.falsy(m.under:IsShown() or m.shadow.on, "Away puts it away")
end)

T.test("material: the soft outlines are placed again only when their shape changes", function()
    local base = { bloom = { alpha = 0.25, sigma = 4 }, ghostAlpha = 0.5 }
    local m, _, N = material(base)
    local built = 0
    local was = N.Construct.SoftOutline
    N.Construct.SoftOutline = function(...) built = built + 1 return was(...) end
    N.Render.MaterialPaint(m, { bloom = { alpha = 0.25, sigma = 4 }, ghostAlpha = 0.6 })
    T.eq(built, 0, "another value: the pieces stay")
    N.Render.MaterialPaint(m, { bloom = { alpha = 0.4, sigma = 4 }, ghostAlpha = 0.6 })
    T.eq(built, 0, "its alpha: recolored, not placed")
    T.eq(select(4, m.bloom.pool[1]:GetVertexColor()), 0.4)
    N.Render.MaterialPaint(m, { bloom = { alpha = 0.4, sigma = 5 }, ghostAlpha = 0.6 })
    T.eq(built, 1, "its sigma: placed again")
    N.Render.MaterialPaint(m, { bloom = { alpha = 0.4, sigma = 5, spread = 1 }, ghostAlpha = 0.6 })
    T.eq(built, 2, "its spread: placed again")
    N.Construct.SoftOutline = was
end)

T.test("material: with no values it draws Study 028's recipe", function()
    local m, bar, N = material()
    local M, C = N.Style.M028, N.Construct
    local r, g, b, a = m.well:GetVertexColor()
    T.rgb({ r, g, b }, M.well, "the well #1a2022")
    T.eq(a, 1, "opaque")
    T.eq(m.bloom.alpha, 0.55, "bloom at 55%")
    T.eq(m.bloom.used, #C.SoftOutline(368, 30, 10, C.BlurSigma(5), 0, 0, 3), "bloom: sigma 5, grown 3")
    r, g, b = m.bloom.pool[1]:GetVertexColor()
    T.rgb({ r, g, b }, M.classes.DRUID[1], "in the pair's start color")
    local sh = C.SoftOutline(368, 30, 10, C.BlurSigma(5), 0, 3, 2)
    T.eq(m.shadow.used, #sh, "shadow: sigma 5, grown 2, 3 down")
    T.near(point(m.shadow.pool[1], 1).y, -px(N, bar, sh[1].y), 1e-9, "placed 3 down")
    T.eq(select(4, m.shadow.pool[1]:GetVertexColor()), 0.8, "shadow at 80%")
    T.eq(table.concat({ m.shadow.pool[1]:GetVertexColor() }, ",", 1, 3), "0,0,0", "black")
    local q = C.GlowQuads(75, 30, 5.6)
    T.near(m.glow[1]:GetWidth(), px(N, bar, q.w), 1e-9, "vibrancy 75: sigma 4.2")
    local border = 0
    for key in pairs(m.view.jk) do if key:find("^mat:border") then border = border + 1 end end
    T.eq(border, #C.BorderRing(368, 30, 10, 1.5), "a 1.5 px border")
end)

T.test("material: sizes are reference px through the caller's scale", function()
    local m, bar, N = material()
    local C = N.Construct
    local k = 1 / 1.2
    bar:SetSize(307 / 1.2, 25 / 1.2)
    N.Render.MaterialPaint(m, { scale = k })
    T.near(m.masks[1]:GetWidth(), px(N, bar, 20 * k), 1e-9, "the angle scales")
    T.eq(m.bloom.used, #C.SoftOutline(307, 25, 10 * k, C.BlurSigma(5) * k, 0, 0, 3 * k), "the bloom scales")
    local border = 0
    for key in pairs(m.view.jk) do if key:find("^mat:border") then border = border + 1 end end
    T.eq(border, #C.BorderRing(307, 25, 10 * k, 1.5 * k), "the border scales")
    T.near(m.glow[1]:GetWidth(), px(N, bar, C.GlowQuads(75, 25, 5.6, k).w), 1e-9, "the vibrancy scales")
end)

T.test("material: mirrored, the angle is at the top right and the bar fills from the right", function()
    local N, bar = load()
    bar:SetSize(250 / 1.2, 28 / 1.2)
    local m = N.Render.Material(bar, { mirror = true })
    N.Render.MaterialPaint(m, { cut = 9 })
    T.eq(bar:GetReverseFill(), true, "fills from the right")
    T.eq(m.ghostBar:GetReverseFill() and m.split:GetReverseFill(), true, "so do its helpers")
    for _, mk in ipairs(m.masks) do
        T.eq(mk:GetTexture(), N.Media.SHAPES.slantMirror[32], "the mirrored angle")
        T.eq(point(mk, 1).p, "TOPRIGHT", "on the bar's right end")
    end
    T.eq(m.underMask:GetTexture(), N.Media.SHAPES.slantOutMirror[32], "its outside")
    local tl, br = point(m.past, 1), point(m.past, 2)
    T.eq(tl.p .. ">" .. tl.rp .. "," .. br.p .. ">" .. br.rp, "TOPRIGHT>TOPLEFT,BOTTOMLEFT>BOTTOMLEFT",
        "the clip from the fill's left edge to the bar's left end")
    T.eq(point(m.glow[1], 1).p .. ">" .. point(m.glow[1], 1).rp, "TOPRIGHT>TOPLEFT", "the vibrancy reaches left")
    T.eq((m.glow[2]:GetTexCoord()), 1, "its image turned over")
    local g = m.fill.__gradient
    T.rgb({ g[2].r, g[2].g, g[2].b }, N.Style.M028.classes.DRUID[1], "the start at the left, as the reference probe")
    T.rgb({ m.glow[2]:GetVertexColor() }, N.Style.M028.classes.DRUID[1], "the vibrancy in the leading edge's color")
    N.Render.MaterialPaint(m, { cut = 9, mode = "both" })
    T.near(m.split:GetWidth(), bar:GetWidth() * 0.32, 1e-9, "Both: the helper's free edge at 68% from the fill's left")
    T.eq(point(m.lo, 2).rp, "BOTTOMLEFT", "the low piece ends on the helper's free edge")
    local C = N.Construct
    T.eq(m.bloom.used, #C.SoftOutline(250, 28, 9, C.BlurSigma(5), 0, 0, 3, true), "the outline mirrored")
end)

T.test("material: two components, each its own size, orientation and values (D7)", function()
    local N, a = load()
    local b = CreateFrame("StatusBar", nil, UIParent)
    b:SetSize(70 / 1.2, 24 / 1.2)
    local ma, mb = N.Render.Material(a, { id = "one" }), N.Render.Material(b, { id = "two", mirror = true })
    N.Render.MaterialPaint(ma, {})
    N.Render.MaterialPaint(mb, { cut = 8, bloom = { alpha = 0.2 }, border = { size = 1 } })
    T.eq(ma.bloom.alpha .. "," .. mb.bloom.alpha, "0.55,0.2", "each its own bloom")
    T.falsy(a:GetReverseFill(), "one fills from the left")
    T.truthy(b:GetReverseFill(), "the other from the right")
    local C = N.Construct
    T.eq(mb.bloom.used, #C.SoftOutline(70, 24, 8, C.BlurSigma(5), 0, 0, 3, true), "the small one's outline")
end)

T.test("material: a flat fill's color by health reaches a following bloom through setters", function()
    local m, _, N = material({ mode = "flat", flat = { 0.2, 0.3, 0.4 }, bloom = { alpha = 0.25, sigma = 4 } })
    T.eq(select(3, m.bloom.pool[1]:GetVertexColor()), 0.4, "the flat color")
    local S = stub.Secret
    N.Render.MaterialFlat(m, { GetRGB = function() return S(0.9), S(0.1), S(0.1) end }, 1)
    local r, _, _, a = m.bloom.pool[1]:GetVertexColor()
    T.truthy(issecretvalue(r), "the secret color went to the setter")
    T.eq(a, 0.25, "its own alpha kept")
    N.Render.MaterialPaint(m, { mode = "flat", flat = { 0.2, 0.3, 0.4 }, bloom = { alpha = 0.25, sigma = 4, color = { 1, 1, 1 } } })
    N.Render.MaterialFlat(m, { 0.5, 0.5, 0.5 }, 1)
    T.eq(select(1, m.bloom.pool[1]:GetVertexColor()), 1, "a bloom with its own color does not follow")
end)

T.test("material: the flash is its own outline over the border, faded by the client from 1 to 0", function()
    local m, bar, N = material({})
    stub.timeAnimations, stub.timeTimers = true, true
    local fl = m.flash
    T.eq(fl.view.layer:GetFrameLevel(), 13, "over the overlay at L + 3")
    N.Render.MaterialFlash(m, "hit", { color = { 1, 0, 0 }, size = 2, time = 0.4 })
    T.eq(fl.kind, "hit")
    T.eq(T.count(fl.view.jk), #N.Construct.BorderRing(368, 30, 10, 2), "the 2 px outline")
    T.eq(fl.view.layer:GetAlpha(), 1)
    T.near(stub.AnimatedAlpha(fl.view.layer), 1, 1e-9)
    stub.Advance(0.1)
    T.near(stub.AnimatedAlpha(fl.view.layer), 0.75, 1e-6, "a quarter through: 0.75")
    stub.Advance(0.3)
    T.near(stub.AnimatedAlpha(fl.view.layer), 0, 1e-6, "clear at its time")
    stub.RunTimers()
    T.falsy(fl.view.layer:IsShown() or fl.kind, "ended")
    N.Render.MaterialFlash(m, "heal", { color = { 0, 1, 0 }, size = 1.25, time = 0 })
    T.falsy(fl.view.layer:IsShown(), "a time of 0 draws none")
    N.Render.MaterialFlash(m, "heal", { color = { 0, 1, 0 }, size = 1.25, time = 0.3 })
    N.Render.MaterialAway(m)
    T.falsy(fl.view.layer:IsShown() or fl.fade:IsPlaying(), "Away ends it at once")
    stub.timeAnimations, stub.timeTimers = nil, nil
end)

-- == The adapter: a store that is not the Player's (Style.MaterialFrom) ==

T.test("material: the adapter draws from its own store with a reaction pair and a cut of 0", function()
    local N, bar = load()
    bar:SetSize(224 / 1.2, 30 / 1.2)
    local S = N.Style
    local over = { cut = 0, width = 224, height = 30, mode = "chromatic", ["border.source"] = "class", ["bloom.alpha"] = 0.3, ["border.size"] = 1.25 }
    local props = {}
    for _, p in ipairs(S.MaterialProps("target.health.", "target.", over)) do props[p.key] = p.default end
    T.eq(props["target.health.cut"], 0, "the consumer's cut is its default")
    T.eq(props["target.bloom.alpha"], 0.3, "and its bloom")
    T.eq(props["target.shadow.alpha"], 0, "what it does not name keeps the material's")
    local st = { ["target.ghost.on"] = false, ["target.glow.strength"] = 40 }
    local hostile = S.COMIC.reactions.HOSTILE
    local player = N.Player
    N.Player = setmetatable({}, { __index = function(_, k) error("the adapter reached Player." .. tostring(k), 2) end })
    local r = S.MaterialFrom(st, "target.health.", "target.", function() return S.MaterialPair("reaction", "HOSTILE") end,
        { over = over, scale = 1 })
    local m = N.Render.Material(bar)
    N.Render.MaterialPaint(m, r)
    N.Player = player
    T.eq(r.cut, 0, "cut 0")
    T.eq(r.w .. "x" .. r.h, "224x30", "the consumer's width at scale 1")
    T.eq(r.ghostOn, false, "the store's own false stays false")
    T.eq(r.glow, 40, "the store's value wins")
    T.eq(r.border.size .. "," .. r.bloom.alpha, "1.25,0.3", "the consumer's border and bloom")
    for _, mk in ipairs(m.masks) do T.eq(mk:GetTexture(), N.Media.WHITE, "cut 0: a square end") end
    local g = m.fill.__gradient
    T.rgb({ g[2].r, g[2].g, g[2].b }, hostile[1], "the reaction's start at the left")
    T.rgb({ g[3].r, g[3].g, g[3].b }, hostile[2], "its end at the right")
    local border = 0
    for _, t in ipairs(m.ink.border.quads) do        -- a printed body's border is an ink outline
        if t:IsShown() then
            border = border + 1
            T.rgb({ t:GetVertexColor() }, hostile[1], "the border in the reaction's start")
        end
    end
    T.truthy(border > 0, "border pieces")
    T.truthy(m.bloom.on, "the bloom drawn")
    T.rgb({ m.bloom.pool[1]:GetVertexColor() }, hostile[1], "in the reaction's start")
    T.eq(select(4, m.bloom.pool[1]:GetVertexColor()), 0.3, "at the consumer's alpha")
end)

T.test("material: the pair resolver answers class, reaction and resource, nil without a pair", function()
    local N = load()
    local S = N.Style
    T.eq(S.MaterialPair("class", "MAGE"), S.M028.classes.MAGE, "a class")
    T.eq(S.MaterialPair("reaction", "NEUTRAL"), S.COMIC.reactions.NEUTRAL, "a reaction")
    T.eq(S.MaterialPair("resource", "MANA"), S.COMIC.resources.MANA, "a resource")
    T.rgb(S.MaterialPair("resource", "MANA")[1], N.Palette.Of(S.Hex("3f7ff0")), "Mana starts bright")
    T.rgb(S.MaterialPair("reaction", "FRIENDLY")[2], S.Hex("2f8a45"), "Friendly ends dark")
    T.isnil(S.MaterialPair("resource", "FOCUS"), "a resource with no approved pair")
    T.isnil(S.MaterialPair("class", "BOGUS"), "a class with no approved pair")
    T.isnil(S.MaterialPair("reaction", stub.Secret("HOSTILE")), "a secret key")
    T.isnil(S.MaterialPair("resource", nil), "no key")
    T.isnil(S.MaterialPair("other", "MANA"), "an unknown kind")
    T.errors(function() S.MaterialProps("x.", "x.", { ["bloom.alpah"] = 1 }) end, "a misspelled override fails")
    local s = S.MaterialRead({}, "x.", "x.")
    local from, to = S.MaterialEnds(s, function() return nil end)
    T.rgb(from, S.R1.dark, "a resolver with no pair falls back to Dark")
    T.eq(from, to, "at both ends")
end)

-- == The power strip's consumer defaults (Style.POWER_LOOK; docs/tasks/p1-power.yaml) ==

T.test("material: the resource pairs are the comic look's, start then end", function()
    local N = load()
    local S = N.Style
    local want = { MANA = { "3f7ff0", "2a5fc4" }, ENERGY = { "f0c13a", "c9971c" }, RAGE = { "b5402f", "7f2519" } }
    for token, hex in pairs(want) do
        local pair = S.MaterialPair("resource", token)
        T.rgb(pair[1], N.Palette.Of(S.Hex(hex[1])), token .. " start")
        T.rgb(pair[2], S.Hex(hex[2]), token .. " end")
    end
    T.eq(T.count(S.COMIC.resources), 3, "no pair the partnership has not given")
end)

T.test("material: a nil pair goes from MaterialFrom to MaterialPaint as Dark at both ends", function()
    local N, bar = load()
    local S = N.Style
    local r = S.MaterialFrom({}, "power.", "power.", function() return nil end, { over = S.PowerOver("E") })
    T.rgb(r.from, S.R1.dark, "Dark at the start")
    T.rgb(r.to, S.R1.dark, "and at the end")
    T.rgb(r.border.color, S.R1.dark, "the end rim follows it")
    T.rgb(r.bloom.color, S.R1.dark, "and the bloom")
    local m = N.Render.Material(bar)
    T.noerror(function() N.Render.MaterialPaint(m, r) end, "it paints")
    local g = m.fill.__gradient
    T.rgb({ g[2].r, g[2].g, g[2].b }, S.R1.dark, "the fill's start")
    T.rgb({ g[3].r, g[3].g, g[3].b }, S.R1.dark, "the fill's end")
    r = S.MaterialFrom({}, "power.", "power.", nil, { over = S.PowerOver("E") })
    T.rgb(r.to, S.R1.dark, "no resolver at all is Dark too")
end)

T.test("material: stored zero and equal-to-default values win over the power consumer's defaults", function()
    local N = load()
    local S = N.Style
    local E = S.PowerOver("E")
    local st = { ["power.bloom.alpha"] = 0, ["power.border.alpha"] = E["border.alpha"], ["power.shadow.y"] = 0,
        ["power.texture.kind"] = "smooth", ["power.cut"] = 0 }
    local s = S.MaterialRead(st, "power.", "power.", S.PowerOver("B"))
    T.eq(s.bloomAlpha, 0, "a stored zero")
    T.eq(s.borderAlpha, 0.85, "a stored value equal to E's, read under B")
    T.eq(s.shadowY, 0, "a stored zero offset")
    T.eq(s.cut, 0, "a stored square end")
    T.eq(s.texture, "smooth", "a stored smooth surface")
    T.eq(s.shadowAlpha, 0.55, "what the store lacks takes B's")
    T.eq(s.borderSize, 1, "B's rim size")
    local r = S.MaterialValues(s, function() return S.MaterialPair("resource", "MANA") end)
    T.eq(r.bloom.alpha .. "," .. r.grain .. "," .. r.cut, "0,0,0", "zeros reach the paint")
    local props = {}
    for _, p in ipairs(S.MaterialProps("power.", "power.", E)) do props[p.key] = p.default end
    T.eq(props["power.cut"], 5, "the strip's angle is the consumer's default")
    T.eq(props["power.border.source"], "end", "its rim in the end color")
    T.eq(props["power.health.cut"], nil, "own names take the consumer's prefix")
    T.eq(props["power.shadow.alpha"], 0.65, "E's shadow")
    T.eq(S.PowerDefault("missing.color", "A")[1], S.Hex("090b0c")[1], "A's well")
    T.eq(S.PowerOver("porcelain"), S.PowerOver("C"), "a look that is not a preset reads the comic strip")
end)

T.test("material: the strip's height and width at a scale that is not 1", function()
    local N = load()
    local S = N.Style
    local k = 0.5333 / 0.64
    local r = S.MaterialFrom({}, "power.", "power.", nil, { over = S.PowerOver("E"), scale = k })
    T.eq(r.w, math.floor(162 * k + 0.5), "162 reference px wide")
    T.eq(r.h, math.floor(14 * k + 0.5), "14 reference px tall")
    T.eq(r.h, 12, "12 px at UI scale 0.5333")
    r = S.MaterialFrom({}, "power.", "power.", nil, { over = { height = 20 }, scale = 0.5 })
    T.eq(r.h .. "x" .. r.w, "10x183", "a height override alone, the material's own width")
    r = S.MaterialFrom({}, "power.", "power.", nil, { over = S.PowerOver("E"), scale = k, h = 9 })
    T.eq(r.h, 9, "a caller's px height wins")
end)

-- The game takes three masks on a texture and raises on a fourth.
T.test("material: a second angle made while the material is away puts each mask on once", function()
    local m, bar, N = material()
    N.Render.MaterialAway(m)
    N.Render.MaterialWear(m, bar:CreateTexture(nil, "ARTWORK"))
    for i, t in ipairs(chassis(m)) do T.eq(t:GetNumMaskTextures(), 0, "texture " .. i .. " wears none while away") end
    N.Render.MaterialPaint(m, {})
    T.eq(m.ghost:GetNumMaskTextures(), 2, "the ghost wears its angle and its tail")
    T.truthy(m.ghost:GetMaskTexture(1) ~= m.ghost:GetMaskTexture(2), "two masks, not one twice")
end)
