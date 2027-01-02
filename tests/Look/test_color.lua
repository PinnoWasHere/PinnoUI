local stub = require("stub")

-- PenUltimate UI's color engine (Style.lua) against its reference math. tests/data/color_vectors.lua
-- holds the rows Daylight-SundownUI's studio/beams/oklch.py wrote; never edit it by hand.

local function load()
    local _, ns = stub.LoadPlugin({ module = true })
    local V = dofile(stub.PLUGIN_DIR .. "tests/data/color_vectors.lua")
    return ns.Style, V
end

local TOL = 1e-6

local function rgbNear(got, want, at, what)
    for i = 1, 3 do T.near(got[i], want[at + i - 1], TOL, what .. " channel " .. i) end
    for i = 1, 3 do T.truthy(got[i] >= 0 and got[i] <= 1, what .. " channel " .. i .. " in 0..1") end
end

T.test("color: ns.Style holds the engine and no PALETTE table", function()
    local Style = load()
    for _, name in ipairs({ "ToLch", "Fit", "MaxChroma", "MixOk", "Mix", "Rich", "Shade", "Hex" }) do
        T.eq(type(Style[name]), "function", "Style." .. name)
    end
    T.eq(Style.PALETTE, nil, "no palette")
end)

T.test("color: sRGB to lightness, chroma and hue", function()
    local Style, V = load()
    T.truthy(#V.lch >= 50, "vectors")
    for i, v in ipairs(V.lch) do
        local L, C, h = Style.ToLch(v[1], v[2], v[3])
        T.near(L, v[4], TOL, "L " .. i)
        T.near(C, v[5], TOL, "C " .. i)
        if v[5] > 0.01 then T.near(h, v[6], 1e-4, "h " .. i) end
    end
end)

T.test("color: gray has no chroma and hue 0", function()
    local Style = load()
    local _, C, h = Style.ToLch(0.5, 0.5, 0.5)
    T.truthy(C < 1e-6, "chroma " .. C)
    T.eq(h, 0)
    T.near(select(1, Style.ToLch(0, 0, 0)), 0, 1e-9, "black L")
    T.near(select(1, Style.ToLch(1, 1, 1)), 1, 1e-4, "white L")
end)

T.test("color: an OKLCH color fitted into sRGB", function()
    local Style, V = load()
    T.truthy(#V.fit >= 30, "vectors")
    for i, v in ipairs(V.fit) do rgbNear({ Style.Fit(v[1], v[2], v[3]) }, v, 4, "fit " .. i) end
end)

T.test("color: MaxChroma is the edge of sRGB", function()
    local Style = load()
    T.eq(Style.MaxChroma(0, 120), 0, "black holds no chroma")
    T.eq(Style.MaxChroma(1, 120), 0, "white holds no chroma")
    for _, h in ipairs({ 0, 40, 100, 150, 210, 265, 330 }) do
        for _, L in ipairs({ 0.2, 0.5, 0.8 }) do
            local m = Style.MaxChroma(L, h)
            T.truthy(m > 0, ("chroma at L %.1f h %d"):format(L, h))
            -- At the edge Fit keeps the chroma; past it Fit lowers the chroma to fit.
            local r, g, b = Style.Fit(L, m, h)
            local _, C = Style.ToLch(r, g, b)
            T.near(C, m, 2e-3, ("Fit at the edge, L %.1f h %d"):format(L, h))
            local r2, g2, b2 = Style.Fit(L, m + 0.2, h)
            local _, C2 = Style.ToLch(r2, g2, b2)
            T.truthy(C2 <= m + 2e-3, "Fit lowers chroma that does not fit")
            for _, ch in ipairs({ r2, g2, b2 }) do T.truthy(ch >= 0 and ch <= 1, "channel in 0..1") end
        end
    end
end)

T.test("color: a gradient mixes round the hue circle", function()
    local Style, V = load()
    T.truthy(#V.mix >= 20, "vectors")
    for i, v in ipairs(V.mix) do
        rgbNear(Style.MixOk({ v[1], v[2], v[3] }, { v[4], v[5], v[6] }, v[7]), v, 8, "mix " .. i)
    end
end)

T.test("color: richer and lighter keep the hue", function()
    local Style, V = load()
    for i, v in ipairs(V.rich) do rgbNear(Style.Rich({ v[1], v[2], v[3] }, v[4]), v, 5, "rich " .. i) end
    for i, v in ipairs(V.shade) do rgbNear(Style.Shade({ v[1], v[2], v[3] }, v[4]), v, 5, "shade " .. i) end
    local c = { 0.55, 0.2, 1 }
    local same = Style.Rich(c, 1)
    for i = 1, 3 do T.near(same[i], c[i], 1e-5, "gain 1 returns the color") end
    local gray = Style.Rich({ 0.4, 0.4, 0.4 }, 3)
    for i = 1, 3 do T.near(gray[i], 0.4, 1e-9, "gray stays gray") end
end)

T.test("color: a gradient with gray at one end keeps the other end's hue", function()
    local Style = load()
    local mid = Style.MixOk({ 0.9, 0.2, 0.2 }, { 0.5, 0.5, 0.5 }, 0.5)
    T.truthy(mid[1] > mid[2] and mid[1] > mid[3], "the middle is still red: " .. table.concat(mid, " "))
end)

T.test("color: plain mix and hex", function()
    local Style = load()
    local m = Style.Mix({ 0, 0, 0 }, { 1, 0.5, 0.25 }, 0.5)
    T.near(m[1], 0.5, 1e-9); T.near(m[2], 0.25, 1e-9); T.near(m[3], 0.125, 1e-9)
    local a = Style.Mix({ 0.1, 0.2, 0.3 }, { 0.9, 0.8, 0.7 }, 0)
    T.eq(a[1], 0.1); T.eq(a[3], 0.3)
    local h = Style.Hex("FF8000")
    T.near(h[1], 1, 1e-9); T.near(h[2], 128 / 255, 1e-9); T.near(h[3], 0, 1e-9)
end)

T.test("color: Ceiling leaves colors under it alone and brings brighter ones to it", function()
    local Style = load()
    local dark = { 0.2, 0.3, 0.5 }
    local same = Style.Ceiling(dark, 0.72)
    for i = 1, 3 do T.eq(same[i], dark[i], "under the ceiling: unchanged") end
    for _, c in ipairs({ { 1, 1, 1 }, { 1, 0.96, 0.41 }, { 0, 1, 0.6 }, { 0.25, 0.78, 0.92 } }) do
        local L0, _, h0 = Style.ToLch(c[1], c[2], c[3])
        local out = Style.Ceiling(c, 0.72)
        local L, C, h = Style.ToLch(out[1], out[2], out[3])
        T.truthy(L0 > 0.72, "this color starts above the ceiling")
        T.near(L, 0.72, 1e-3, "brought to the ceiling")
        if C > 0.02 then T.near((h - h0 + 180) % 360 - 180, 0, 1.5, "hue kept") end
        for i = 1, 3 do T.truthy(out[i] >= 0 and out[i] <= 1, "in gamut") end
    end
    local v = Style.Ceiling({ 1, 0.5, 0.25 }, 0.72, "value")
    T.near(v[1], 0.72, 1e-9, "value: the largest channel to the ceiling")
    T.near(v[2], 0.36, 1e-9, "the others scaled alike")
    local u = Style.Ceiling({ 0.5, 0.4, 0.1 }, 0.72, "value")
    T.eq(u[1], 0.5, "value: under the ceiling unchanged")
end)
