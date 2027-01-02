local stub = require("stub")
local W = require("banner_world")

-- The beating burst (PenUltimateUI/Look/PowBurst.lua) on a frame of its own: how it lands, beats and goes, and that nothing plays once it is still.

local function new(ns)
    local f = CreateFrame("Frame", nil, UIParent)
    f:Hide()
    return ns.Pow.New(f), f
end

local function wait(s)
    for _ = 1, math.floor(s * 20 + 0.5) do
        stub.Advance(0.05)
        stub.RunTimers()
    end
end

local function plays(p, key) return p.moves[key] ~= nil and p.moves[key]:IsPlaying() end

local function lands(p)
    local g = p.moves.land
    g:Stop()
    g:GetScript("OnFinished")(g)
end

local function load()
    local w = W.load()
    w.DUI:Set("general", "motion", true)
    w.ns.Passage.Seconds = function() return 0.2 end      -- 0 in the fake game
    stub.timeTimers = true
    return w.ns
end

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

T.test("beating burst: it lands, beats, snaps shut in its time and is away, and then nothing plays", function()
    local ns = load()
    local p, f = new(ns)
    local gone = 0
    ns.Pow.Show(p, { words = "Boom!", z = 40, wide = true, lasts = 3, gone = function() gone = gone + 1 end })
    T.truthy(f:IsShown() and plays(p, "land"))
    T.falsy(plays(p, "beat"), "no beat before it landed")
    lands(p)
    T.truthy(plays(p, "beat"))
    wait(3 - ns.Pow.Leaves() + 0.05)
    T.truthy(plays(p, "go") and not plays(p, "beat"), "snapping shut")
    wait(0.5)
    T.falsy(f:IsShown())
    for key in pairs(p.moves) do T.falsy(plays(p, key), key .. " is still") end
    T.eq(gone, 1)
    noErrors()
end)

T.test("beating burst: one painted again as it was is whole, and a new color or size shows at once", function()
    local ns = load()
    local p = new(ns)
    local P = ns.Style.POW
    local function whole()
        for _, t in pairs(p.copies) do T.truthy(t:IsShown()) end
        for _, t in ipairs(p.art) do T.truthy(t:IsShown()) end
    end
    ns.Pow.Paint(p, 40, P.letters, P.blue)
    ns.Pow.Off(p)
    ns.Pow.Paint(p, 40, P.letters, P.blue)
    whole()
    local high = p.art[2]:GetHeight()
    ns.Pow.Off(p)
    ns.Pow.Paint(p, 80, P.letters, P.red)
    whole()
    T.eq(p.art[2]:GetHeight(), 2 * high)
    T.eq((p.art[2]:GetVertexColor()), P.red[1])
    noErrors()
end)

T.test("beating burst: it beats for the seconds it is given, and no longer", function()
    local ns = load()
    local p, f = new(ns)
    ns.Pow.Show(p, { words = "Boom!", z = 40, beats = 2 })
    lands(p)
    local beat = p.moves.beat
    beat:GetScript("OnLoop")(beat)
    T.truthy(plays(p, "beat"), "a whole beat is left")
    stub.Advance(1.5)
    beat:GetScript("OnLoop")(beat)
    T.falsy(plays(p, "beat"))
    T.truthy(f:IsShown(), "it stays")
    noErrors()
end)

T.test("beating burst: no more than its limit beat at once", function()
    local ns = load()
    local most, n = ns.Style.POW.most, 0
    for _ = 1, most + 2 do
        local p = new(ns)
        ns.Pow.Show(p, { words = "Boom!", z = 40 })
        lands(p)
        if plays(p, "beat") then n = n + 1 end
    end
    T.eq(n, most)
    noErrors()
end)

T.test("beating burst: one at rest does not move", function()
    local ns = load()
    local p, f = new(ns)
    ns.Pow.Rest(p, { words = "12:34", z = 40 })
    T.truthy(f:IsShown())
    T.eq(next(p.moves), nil)
    noErrors()
end)

T.test("beating burst: its tilted letters are drawn from their outlines, with no shadow of the game's", function()
    local ns = load()
    local p = new(ns)
    ns.Pow.Show(p, { words = "Boom!", z = 40, wide = true })
    local all = { p.fs }
    for _, t in pairs(p.copies) do all[#all + 1] = t end
    T.eq(#all, 4)
    for _, t in ipairs(all) do
        local _, _, flags = t:GetFont()
        local x, y = t:GetShadowOffset()
        T.eq(flags, "SLUG")
        T.eq(x, 0)
        T.eq(y, 0)
    end
    noErrors()
end)
