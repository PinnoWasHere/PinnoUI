local stub = require("stub")
local W = require("plates_world")

-- The printed nameplate keeps its slant and its names read (owner report, 2026-12-28): Daylight UI's own pieces never
-- show past the leaning body, the shade of damage over time leans with it, a name in the class gradient reads on the
-- light rail, and a preview drawn again keeps its size.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function wears(t, mk)
    for i = 1, t:GetNumMaskTextures() do if t:GetMaskTexture(i) == mk then return true end end
    return false
end

local function leans(s, t) return wears(t, s.tex.masks[1]) and wears(t, s.tex.tails[1]) end

T.test("slant: Daylight UI's fill in a gradient is clear while held, and has its gradient back on release", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob())
    local fill = skin(ns, p).fill
    fill:SetGradient("HORIZONTAL", CreateColor(0.9, 0.2, 0.2, 1), CreateColor(0.3, 0, 0, 1))
    local _, _, _, a = fill:GetVertexColor()
    T.eq(a, 0, "clear: a gradient draws at its colors' alpha")
    local painted = {}
    hooksecurefunc(fill, "SetGradient", function(_, way, lo, hi) painted[#painted + 1] = ("%s %.1f %.1f"):format(way, lo.r, hi.r) end)
    W.switch(ns, false)
    T.eq(painted[1], "HORIZONTAL 0.9 0.3", "its gradient back, before Daylight UI paints it again")
    T.eq(fill:GetAlpha(), 1)
    noErrors()
end)

T.test("slant: with the face at 0 Daylight UI's fill shows cut to the body, and is whole again after", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    local own = s.fill:GetNumMaskTextures()
    T.falsy(leans(s, s.fill), "held: not cut")
    ns.mod.db.plates.faceAlpha = 0
    ns.Plates.Repaint()
    T.eq(s.fill:GetAlpha(), 1, "in sight")
    T.eq(own, 1, "Daylight UI leans its moving end")
    T.truthy(wears(s.fill, s.tex.tails[1]), "the end it starts from leans with the body")
    W.switch(ns, false)
    T.eq(s.fill:GetNumMaskTextures(), own, "Daylight UI's own masks alone")
    noErrors()
end)

T.test("slant: Daylight UI has room for the two masks of its own on a fill cut to the body", function()
    local _, ns = W.load()
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    while s.fill:GetNumMaskTextures() > 0 do s.fill:RemoveMaskTexture(s.fill:GetMaskTexture(1)) end
    ns.mod.db.plates.faceAlpha = 0
    ns.Plates.Repaint()
    T.truthy(leans(s, s.fill), "cut to both ends")
    local own = { s.bar:CreateMaskTexture(), s.bar:CreateMaskTexture() }
    for _, mk in ipairs(own) do s.fill:AddMaskTexture(mk) end
    ns.Plates.Repaint()
    T.eq(s.fill:GetNumMaskTextures(), 2, "none of PenUltimate UI's beside two")
    s.fill:RemoveMaskTexture(own[2])
    ns.Plates.Repaint()
    T.truthy(wears(s.fill, s.tex.tails[1]), "beside the moving end's, the end the fill starts from")
    s.fill:AddMaskTexture(own[2])
    T.truthy(wears(s.fill, own[1]) and wears(s.fill, own[2]), "Daylight UI's own took")
    W.switch(ns, false)
    noErrors()
end)

T.test("slant: the shade of damage over time is PenUltimate UI's while the look is on, and leans with the printed end", function()
    local DUI, ns = W.load()
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    local shade = s.shade.shade
    T.falsy(shade.frame:IsShown(), "no damage to come")
    local offsets = {}
    hooksecurefunc(shade.fill, "SetVertexOffset", function(_, i, x) offsets[i] = x end)
    s.tex.leaned[shade.fill], shade.cut = nil, nil
    ns.Plates.Repaint()
    DUI.Dots.PaintSample(p.dotVeil, nil, 1000, 200)
    T.truthy(shade.frame:IsShown(), "shown with Daylight UI's")
    T.eq(p.dotVeil.bar:GetStatusBarTexture():GetAlpha(), 0, "Daylight UI's square one held")
    T.eq(p.dotVeil.edge:GetAlpha(), 0)
    T.truthy(s.tex.endCut > 0, "the printed end leans")
    local lean = s.tex.endCut * ns.Geometry.Px(s.tex.bar, 1)
    T.eq(offsets[1], lean, "its back end")
    T.eq(offsets[3], lean, "its front end")
    DUI.Dots.TintVeil(p.dotVeil, { 0.2, 0.4, 0.6, 0.5 })
    local r, g, b, a = shade.fill:GetVertexColor()
    T.eq(("%.1f %.1f %.1f %.1f"):format(r, g, b, a), "0.2 0.4 0.6 0.5", "in the color picked in Daylight UI")
    W.switch(ns, false)
    T.eq(p.dotVeil.edge:GetAlpha(), 1, "Daylight UI's own back")
    noErrors()
end)

T.test("slant: each letter of a name in the class gradient reads on the light rail; a clear rail leaves it", function()
    local DUI, ns = W.load()
    DUI:Set("Nameplates", "nameColor", "classGradient")
    stub.RunTimers()
    local p = W.show("nameplate1", W.mob("Jackah"))
    local s = skin(ns, p)
    local well, n, moved = ns.Style.COMIC.paper, 0, s.nameText:GetText() ~= p.name:GetText()
    for r, g, b in s.nameText:GetText():gmatch("|c%x%x(%x%x)(%x%x)(%x%x)") do
        local c = { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }
        n = n + 1
        T.truthy(ns.Style.Contrast(c, well) >= 4.4, "letter " .. n .. " reads: " .. ns.Style.Contrast(c, well))
    end
    T.eq(n, 6)
    T.truthy(moved, "fixture: some letter was too light")
    ns.mod.db.plates.railWellAlpha = 0.3
    ns.Plates.Repaint()
    T.eq(s.nameText:GetText(), p.name:GetText(), "no ground of its own")
    noErrors()
end)

T.test("slant: a preview whose full size overflows is not grown to it again at each redraw", function()
    local _, ns = W.load()
    local WPv = ns.WorkspacePreview
    ns.Workspace.Open("plates")
    stub.RunTimers()

    -- A preview that seems to have the room for full size at 0.996, and overflows at 1.

    local need = 1.001
    local function world() return ns.Workspace.Window().world end
    WPv.FitScale = function(_, _, ceil)
        local spill = world().f == 1 and need < 1.01
        local guess = spill and 0.996 or need
        return math.min(ceil or 1, 1, guess), spill, guess
    end
    local drawn = {}
    local begin = WPv.FitBegin
    WPv.FitBegin = function(ww, hh, f, ...)
        drawn[#drawn + 1] = f
        return begin(ww, hh, f, ...)
    end
    local function again()
        drawn = {}
        WPv.Again("look")
        for _ = 1, 6 do stub.RunTimers() end
    end
    again()
    T.truthy(world().f < 1, "at rest under full size")
    local rest = world().f
    for k = 1, 3 do
        again()
        T.truthy(#drawn > 0, "drawn again")
        for _, f in ipairs(drawn) do T.eq(f, rest, "redraw " .. k) end
    end
    need = 1.02
    again()
    T.eq(world().f, 1, "it needs less room: full size again")
    noErrors()
end)

T.test("slant: heals on their way and a shield are PenUltimate UI's bands, leaning with the printed end, in Daylight UI's colors", function()
    local DUI, ns = W.load()
    local p = W.show("nameplate1", W.mob())
    local s = skin(ns, p)
    T.eq(#s.bands, 2)
    local lean = s.tex.endCut * ns.Geometry.Px(s.tex.bar, 1)
    T.truthy(lean > 0, "the printed end leans")
    for i, key in ipairs({ "heals", "absorbs" }) do
        local bar, d = p[key], s.bands[i].band
        T.eq(bar:GetStatusBarTexture():GetAlpha(), 0, key .. ": Daylight UI's square one held")
        local offsets = {}
        hooksecurefunc(d.fill, "SetVertexOffset", function(_, c, x) offsets[c] = x end)
        s.tex.leaned[d.fill], s.bands.cut = nil, nil
        ns.Plates.Repaint()
        T.eq(offsets[1], lean, key .. ": its back end")
        T.eq(offsets[3], lean, key .. ": its front end")
        T.eq(offsets[2], 0, key .. ": its foot stays")
        T.eq(d.fill:GetNumMaskTextures(), 2, key .. ": cut to the body's two ends")
        T.eq(select(2, d.fill:GetPoint(1)), bar:GetStatusBarTexture(), key .. ": on Daylight UI's own fill")
        T.eq(table.concat({ d.fill:GetVertexColor() }, " "), table.concat({ bar:GetStatusBarColor() }, " "), key .. ": its color")
        T.eq(d.frame:GetParent(), bar, key .. ": shown with it")
    end
    DUI:Set("Nameplates", "predictHeals", false)
    stub.RunTimers()
    T.falsy(s.bands[1].band.frame:IsVisible(), "off in Daylight UI, off here")
    W.switch(ns, false)
    for i, key in ipairs({ "heals", "absorbs" }) do
        T.eq(p[key]:GetStatusBarTexture():GetAlpha(), 1, key .. ": Daylight UI's own back")
        T.falsy(s.bands[i].band.frame:IsShown())
    end
    noErrors()
end)

T.test("slant: the hatch lies over the face and leans with the printed end, inside the body", function()
    local _, ns = W.load()
    local s = skin(ns, W.show("nameplate1", W.mob()))
    T.falsy(s.tex.hatch:IsShown(), "off by default")
    ns.Daylight.SetOwn("plates.hatch", true)
    T.truthy(s.tex.hatch:IsShown())
    T.near(select(4, s.tex.hatch:GetVertexColor()), 0.3, 1e-6, "strong enough to see")
    T.truthy(leans(s, s.tex.hatch) and wears(s.tex.hatch, s.tex.inside), "cut to the body")
    T.truthy(s.tex.endCut > 0, "fixture: the printed end leans")
    local lean = s.tex.leaned[s.tex.hatch]
    T.near(lean[1] - lean[2], s.tex.endCut * ns.Geometry.Px(s.tex.bar, 1), 1e-6, "as far as the printed end")
    noErrors()
end)
