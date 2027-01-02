-- The look's one visual authority: tokens, color resolution and text roles. Colors are
-- { r, g, b } tables, 0..1, except the byte colors (0..255). A spec is "accent" or "class".
-- Junction art colors come from JunctionColor. tests/Look/test_style.lua holds every token and
-- resolved color to tests/data/style_snapshot.lua.

local _, ns = ...
if not ns.ready then return end

local API = ns.API

local Style = {}
ns.Style = Style

-- ====================================================================================
-- Color math. Lightness, chroma and hue (OKLCH) follow Ottosson's OKLab;
-- tests/Look/test_color.lua holds them to tests/data/color_vectors.lua.

-- A hex string "RRGGBB" as { r, g, b }.
function Style.Hex(h)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 }
end

-- "#RRGGBB" for a color { r, g, b } (0-1).
function Style.ToHex(c)
    local function byte(v) return math.max(0, math.min(255, math.floor((v or 0) * 255 + 0.5))) end
    return ("#%02X%02X%02X"):format(byte(c[1]), byte(c[2]), byte(c[3]))
end

-- A color from "#RRGGBB" or "RRGGBB" typed by a player, or nil.
function Style.ParseHex(text)
    local h = type(text) == "string" and text:match("^%s*#?(%x%x%x%x%x%x)%s*$")
    return h and Style.Hex(h) or nil
end

-- Plain RGB mix of two colors, t from 0 (a) to 1 (b).
function Style.Mix(a, b, t)
    if a.GetRGB or b.GetRGB then return a.GetRGB and a or b end
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end

-- Color a on its way to b by share t: a itself at 0 and b itself at 1.
function Style.Toward(a, b, t)
    if t <= 0 then return a elseif t >= 1 then return b end
    return Style.Mix(a, b, t)
end

-- The light and the dark tone of an icon in color c. The dark one is richer as well as darker, and a pure color darkens more than a pale one.
function Style.IconTones(c)
    local top = math.max(c[1], c[2], c[3], 1e-6)
    local mid = c[1] + c[2] + c[3] - top - math.min(c[1], c[2], c[3])
    local by = top * (0.66 + 0.15 * mid / top)
    local function dark(v) return by * (v / top) ^ 1.6 end
    return Style.Mix(c, Style.TINT_WHITE, 0.45), { dark(c[1]), dark(c[2]), dark(c[3]) }
end

-- ------------------------------------------------------------------------------------
-- Byte colors: { r, g, b } as whole sRGB channels, 0..255. The contracts' constructions
-- round after every step, so their math works on bytes.

local function byte(v)
    v = math.floor(v + 0.5)
    if v < 0 then return 0 elseif v > 255 then return 255 end
    return v
end

-- "#RRGGBB" or "RRGGBB" as byte channels.
function Style.Bytes(h)
    h = h:gsub("^#", "")
    return { tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16) }
end

-- "#RRGGBB" for byte channels.
function Style.BytesHex(c)
    return ("#%02X%02X%02X"):format(c[1], c[2], c[3])
end

-- Byte blend, t from 0 (a) to 1 (b). Each channel is a + (b - a) x t in doubles, rounded
-- half up and clamped to 0..255.
function Style.Blend(a, b, t)
    return { byte(a[1] + (b[1] - a[1]) * t), byte(a[2] + (b[2] - a[2]) * t), byte(a[3] + (b[3] - a[3]) * t) }
end

-- ------------------------------------------------------------------------------------
-- OKLCH: lightness L (0 black .. 1 white), chroma C (0 gray), hue h in degrees.

local EPS = 1e-4    -- how far past 0..1 a channel may sit and still count as in gamut
local ACH = 0.02    -- chroma under this has no usable hue
local RAD = math.pi / 180

local function lin(c)
    if c <= 0.04045 then return c / 12.92 end
    return ((c + 0.055) / 1.055) ^ 2.4
end

local function gam(c)
    if c <= 0.0031308 then return 12.92 * c end
    return 1.055 * c ^ (1 / 2.4) - 0.055
end

local function cbrt(x)
    if x >= 0 then return x ^ (1 / 3) end
    return -((-x) ^ (1 / 3))
end

local function clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

function Style.ToLch(r, g, b)
    r, g, b = lin(r), lin(g), lin(b)
    local l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    local m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    local s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    local L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    local A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    local B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    local C = math.sqrt(A * A + B * B)
    if C <= 1e-7 then return L, C, 0 end
    return L, C, (math.atan2(B, A) / RAD) % 360
end

-- Unclamped: a channel outside 0..1 means the color is out of gamut.
local function toRgb(L, C, h)
    local a, b = C * math.cos(h * RAD), C * math.sin(h * RAD)
    local l = (L + 0.3963377774 * a + 0.2158037573 * b) ^ 3
    local m = (L - 0.1055613458 * a - 0.0638541728 * b) ^ 3
    local s = (L - 0.0894841775 * a - 1.2914855480 * b) ^ 3
    return gam(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
           gam(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
           gam(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
end

local function inGamut(r, g, b)
    return r >= -EPS and r <= 1 + EPS and g >= -EPS and g <= 1 + EPS and b >= -EPS and b <= 1 + EPS
end

-- The most chroma sRGB holds at this lightness and hue.
function Style.MaxChroma(L, h)
    if L <= 0 or L >= 1 then return 0 end
    local lo, hi = 0, 0.4
    for _ = 1, 24 do
        local mid = (lo + hi) / 2
        if inGamut(toRgb(L, mid, h)) then lo = mid else hi = mid end
    end
    return lo
end

-- An OKLCH color as sRGB, its chroma lowered until it fits.
function Style.Fit(L, C, h)
    local r, g, b = toRgb(L, math.min(C, Style.MaxChroma(L, h)), h)
    return clamp(r, 0, 1), clamp(g, 0, 1), clamp(b, 0, 1)
end

-- Between two colors along the shorter way round the hue circle, as { r, g, b }. A color
-- with no hue takes the other's, so a gradient into gray never swings through a third hue.
function Style.MixOk(a, b, t)
    local L1, C1, h1 = Style.ToLch(a[1], a[2], a[3])
    local L2, C2, h2 = Style.ToLch(b[1], b[2], b[3])
    if C1 < ACH then h1 = h2 end
    if C2 < ACH then h2 = h1 end
    local dh = (h2 - h1 + 180) % 360 - 180
    return { Style.Fit(L1 + (L2 - L1) * t, C1 + (C2 - C1) * t, (h1 + dh * t) % 360) }
end

-- A flat color richer or plainer: its chroma, as a share of what its lightness and hue
-- allow, times gain. Lightness and hue stay; gain 1 returns the color.
function Style.Rich(c, gain)
    local L, C, h = Style.ToLch(c[1], c[2], c[3])
    if C < ACH then return { c[1], c[2], c[3] } end
    local m = Style.MaxChroma(L, h)
    local share = m > 0 and math.min(1, C / m) or 0
    return { Style.Fit(L, m * math.min(1, share * gain), h) }
end

-- A color under a brightness ceiling. A color at or under max comes back unchanged; one
-- above it is brought down to max, the same transformation for every color. by "oklch"
-- (default) caps OKLCH lightness and keeps hue and as much chroma as fits; "value" caps
-- the HSV value (the largest channel) and scales all three channels alike.
function Style.Ceiling(c, max, by)
    if by == "value" then
        local v = math.max(c[1], c[2], c[3])
        if v <= max or v <= 0 then return { c[1], c[2], c[3] } end
        local k = max / v
        return { c[1] * k, c[2] * k, c[3] * k }
    end
    local L, C, h = Style.ToLch(c[1], c[2], c[3])
    if L <= max then return { c[1], c[2], c[3] } end
    return { Style.Fit(max, C, h) }
end

-- The same color dL lighter (negative: darker), its hue kept.
function Style.Shade(c, dL)
    local L, C, h = Style.ToLch(c[1], c[2], c[3])
    return { Style.Fit(clamp(L + dL, 0, 1), C, h) }
end

-- ====================================================================================
-- Constructions. tests/Look/test_primitives.lua holds them to tests/data/porcelain_vectors.lua.

-- Porcelain timing construction (timing-power contract 4.3). Three stop inputs carry the
-- reference hue's gradient; a source hue moves them by its offset from the reference.
-- Formula C (Neutral Chroma) moves them by the hue's offset from its own gray; formula A
-- (Relative RGB) by the raw channel difference.
Style.PORCELAIN_TIMING = {
    inputs = { "8EBEC8", "4E7F90", "203944" },
    reference = "69CCF0",
    dark = "161616",
    quiet = 0.14,
    divisors = { 170, 120, 110 },    -- look-ok: depth divisors, not a color
    depth = { dark = 35, quiet = 45 },
    gain = { A = 0.55, C = 0.8 },
}

-- The three mapped stop colors for source bytes S, method "C" or "A".
function Style.PorcelainMapped(S, method)
    local P = Style.PORCELAIN_TIMING
    local R = Style.Bytes(P.reference)
    local out = {}
    for i, hex in ipairs(P.inputs) do
        local p, m = Style.Bytes(hex), {}
        if method == "A" then
            for j = 1, 3 do m[j] = byte(p[j] + (S[j] - R[j]) * P.gain.A) end
        else
            local mS, mR = (S[1] + S[2] + S[3]) / 3, (R[1] + R[2] + R[3]) / 3
            for j = 1, 3 do m[j] = byte(p[j] + P.gain.C * ((S[j] - mS) - (R[j] - mR))) end
        end
        out[i] = m
    end
    return out
end

-- The base under the stops: "dark", or "quiet" (the dark base mixed 14% toward S).
function Style.PorcelainBase(S, preset)
    local dark = Style.Bytes(Style.PORCELAIN_TIMING.dark)
    if preset == "quiet" then return Style.Blend(dark, S, Style.PORCELAIN_TIMING.quiet) end
    return dark
end

-- The three gradient stops (top, 32%, bottom) for source bytes S. depth defaults to the
-- preset's. Returns stops, mapped, base.
function Style.PorcelainStops(S, method, preset, depth)
    local P = Style.PORCELAIN_TIMING
    depth = depth or P.depth[preset] or P.depth.dark
    local base, mapped = Style.PorcelainBase(S, preset), Style.PorcelainMapped(S, method)
    local stops = {}
    for i = 1, 3 do stops[i] = Style.Blend(base, mapped[i], depth / P.divisors[i]) end
    return stops, mapped, base
end

-- A Gaussian bump of width w centered on c.
local function gauss(v, c, w) return math.exp(-((v - c) / w) ^ 2) end

-- Porcelain field (unit contract 4.2, meter contract 4.3): a gray tone over the bar,
-- u across and v down, each 0..1. kind "fill" or "back" (a track's background).
function Style.PorcelainTone(u, v, kind)
    local edge = gauss(u, 0, 0.018) + gauss(u, 1, 0.018)
    local t
    if kind == "back" then
        t = 0.76 - 0.30 * gauss(v, 0, 0.13) - 0.12 * gauss(v, 1, 0.12) - 0.12 * edge
    else
        t = 0.98 - 0.18 * gauss(v, 0, 0.12) - 0.23 * gauss(v, 1, 0.22) - 0.055 * edge - 0.025 * gauss(u, 0.82, 0.45)
    end
    if t < 0 then return 0 elseif t > 1 then return 1 end
    return t
end

-- A field channel: source byte c times tone at intensity (55 fill, 15 track), rounded.
function Style.PorcelainChannel(c, tone, intensity)
    return byte(c * tone * intensity / 100)
end

-- The source byte for a gray body brightness (unit contract 4.2): 22 gives 40.
function Style.PorcelainSource(brightness)
    return math.min(255, byte(brightness / 0.55))
end

-- Experience bar track and blend factors (XP contract 4.1, 4.2, 4.5).
-- border, borderAlpha: the 1 px ring, #424448 at 0.7 (4.1 Border). trace and head: the edge
-- color's alphas (4.5 Trace, Head). tagInset: the left and right tags' inset in reference px
-- (4.4 Left, Right).
-- thinTags: tags hide on a bar under this many reference px tall (U-X4, from 017-G's 9 px;
-- approved, ledger 1.9ar). The tags' colors are XPText.lua's.
Style.XP = {
    track = "090A0B",
    stops = { 0.30, 0.23, 0.12 },    -- look-ok: blend factors, not a color
    rested = 0.32, banked = 0.75, pale = 0.35, trace = 0.8, head = 1,
    border = "424448", borderAlpha = 0.7,
    tagInset = 6, thinTags = 9,
}

-- The bar's curated colors as its settings store them (0..1). rested and banked: Daylight
-- UI's shipped xp.restedColor and xp.bankedColor at the pinned release (API.GetDefault); the
-- C4 values #638FB4 and #C3A16C are adoption values (XP contract 4.2, Q-017), never a
-- default. track: the background, the approved near-black track.
Style.XP_COLORS = { rested = { 0.58, 0.32, 0.88 }, friendly = { 0, 0.6, 0.1 }, banked = { 0.55, 0.85, 0.55 }, track = Style.Hex(Style.XP.track) }

-- Experience bar colors from earned, rested and banked bytes. intensity 20..300 (100
-- default); each stop's factor stops at 1. lanes "overlap" (default) or "split". track: the
-- background's bytes, the blend base (default Style.XP.track). Returns stops (top, 32%,
-- bottom), rested, banked, edge (the pale trace and head color), trace (the edge at its 0.8
-- alpha over the bottom stop, for contrast checks) and track.
function Style.XPColors(earned, rested, banked, intensity, lanes, track)
    local X = Style.XP
    local k = (intensity or 100) / 100
    track = track or Style.Bytes(X.track)
    local stops = {}
    for i, f in ipairs(X.stops) do stops[i] = Style.Blend(track, earned, math.min(1, f * k)) end
    local rc = Style.Blend(track, rested, X.rested)
    local qc = Style.Blend(lanes == "split" and track or rc, banked, X.banked)
    local edge = Style.Blend(earned, { 255, 255, 255 }, X.pale)
    return { stops = stops, rested = rc, banked = qc, edge = edge, trace = Style.Blend(stops[3], edge, X.trace),
        track = { track[1], track[2], track[3] } }
end

-- A 0..1 color, { r, g, b } or { r = , g = , b = } as Daylight UI and the game give them, as
-- byte channels rounded half up. Nil for anything else.
function Style.FloatBytes(c)
    if type(c) ~= "table" then return nil end
    local r, g, b = c[1] or c.r, c[2] or c.g, c[3] or c.b
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return nil end
    return { byte(r * 255), byte(g * 255), byte(b * 255) }
end

-- The draw list context for Construct.XPDrawList from Style.XPColors' result c: the bar's
-- colors by tint name, 0..1 (the track in c's background), and the alphas of the border,
-- trace and head.
function Style.XPContext(c)
    local X = Style.XP
    local function f(b) return { b[1] / 255, b[2] / 255, b[3] / 255 } end
    local ctx = Style.PanelContext({
        xpTrack = f(c.track or Style.Bytes(X.track)), xpBorder = f(Style.Bytes(X.border)),
        xpTop = f(c.stops[1]), xpMid = f(c.stops[2]), xpBottom = f(c.stops[3]),
        xpRested = f(c.rested), xpBanked = f(c.banked), xpEdge = f(c.edge),
    })
    ctx.alphas = { border = X.borderAlpha, trace = X.trace, head = X.head }

    -- Chromatic Current's segment pairs, start and end, and the border and tick colors when the
    -- palette carries them (XPBar.Palette).

    for name, pair in pairs(c.pairs or {}) do
        local id = "xp" .. name:sub(1, 1):upper() .. name:sub(2)
        ctx.colors[id .. "A"], ctx.colors[id .. "B"] = f(pair[1]), f(pair[2])
    end
    if c.border then ctx.colors.xpBorder = f(c.border) end
    if c.tick then ctx.colors.xpTick = f(c.tick) end
    return ctx
end

-- Study 036 B, Chromatic Current (D10; studio/phase1/handoff/01-contracts/phase-i-values.json,
-- "progression"). Each segment is a horizontal gradient from a shade of its end color to the end
-- color: earned the Blue pair (Ivory gold the other fixed pair; Accent and One color a .64
-- shade), finished quests a .65 shade of #49b885, rested a .63 shade of #a78bfa, a watched
-- reputation a .66 shade of the standing's color. well: the empty housing. graphite: the
-- border's Graphite choice; the curated border takes the class pair's start (Style.M028).
-- border, bloom, shadow and ticks are reference px: bloom and shadow blur by a Gaussian of
-- sigma (the browser's spread, Construct.BlurSigma), the bloom grown by spread, the shadow moved
-- y px down; ticks are count lines of size px, full height, at i / (count + 1) of the width.
-- classicBorder: Material C's border color (Style.XP.border) as a 0..1 color for the classic look.
Style.XP_B = {
    earned = { Style.Hex("0284c7"), Style.Hex("38bdf8") }, ivory = { Style.Hex("c69b4a"), Style.Hex("f8e3ab") },
    rested = Style.Hex("a78bfa"), banked = Style.Hex("49b885"), well = Style.Hex("15161a"), ink = Style.Hex("0a0b0d"),
    graphite = Style.Hex("343e40"), black = Style.Hex("000000"), classicBorder = Style.Hex(Style.XP.border),
    shade = { earned = 0.64, banked = 0.65, rested = 0.63, rep = 0.66 },
    border = { size = 3, alpha = 1 },
    bloom = { alpha = 0.24, sigma = 2, spread = 1 },
    shadow = { alpha = 0.65, sigma = 2, y = 2 },
    ticks = { count = 9, color = Style.Hex("0b0d0f"), alpha = 0.22, size = 1 },
    lift = 0.45,    -- look-ok: how far a gain's light is blended toward white
}

-- The game's own colors (SharedColorConstants.lua), for what a preview draws as the game would.
Style.GAME = { white = Style.Hex("ffffff"), green = Style.Hex("00ff00"), yellow = Style.Hex("ffd100"), black = Style.Hex("000000") }

-- Byte color c with each channel times m, rounded half up (the study's shadeHex).
function Style.XPShade(c, m)
    return { byte(c[1] * m), byte(c[2] * m), byte(c[3] * m) }
end

-- ====================================================================================
-- Tokens and color resolution.

-- Turns a color spec into r, g, b. "accent" is Style.Accent, which Daylight UI's accent is
-- too while PenUltimate UI is on (Daylight.HoldAccent). "class" is the class color of unit, or the
-- player's when unit is nil or has none. Anything else gets Daylight UI's accent. A secret class token counts as none.
function Style.Color(spec, unit)
    if spec == "accent" then
        local c = Style.Accent()
        return c[1], c[2], c[3]
    elseif spec == "class" then
        local isSecret = rawget(_G, "issecretvalue")
        local function plainToken(u)
            local _, token = UnitClass(u)
            if isSecret and isSecret(token) then return nil end
            return token
        end
        local token = unit and plainToken(unit)
        if not token then token = plainToken("player") end
        if token then return API.ClassColor(token) end
    end
    return API.Accent()
end

-- ------------------------------------------------------------------------------------
-- Junction art. Experimental, Lab only, owner approval pending (docs/archive/look.md).

-- The neutral architectural accent, the Lab's color baseline.
Style.JUNCTION_NEUTRAL = Style.Hex("d9cfba")

-- Study 006 Chromatic Identity (approved art, native validation pending). Flagship Dark:
-- neutral health material, class-colored junctions. Alternative Class: class-colored
-- material under a lightness ceiling, cream junctions. Both Soft Relief at 15% depth.
Style.MATERIAL_DARK = Style.Hex("1e1e1e")
Style.MATERIAL_DARK_ALT = Style.Hex("242424")
Style.JUNCTION_CREAM = Style.Hex("e5d6b9")
Style.MATERIAL_CEILING = 0.72
Style.MATERIAL_DEPTH = 0.15

-- Study 009 architectural panels (selected art; Round 15 starred). Layer colors from
-- 009-spec.json; the accent is the player's, the Mage cyan of the studies until settings exist.
-- Neutral text is cream (ledger 1.9s item 8, 1.9v item 2).
Style.PANEL = {
    body = Style.Hex("1e1e1e"), header = Style.Hex("212121"), ledge = Style.Hex("2a2a2a"),
    gap = Style.Hex("080808"), track = Style.Hex("292929"), nav = Style.Hex("151515"),
    active = Style.Hex("262626"), rail = Style.Hex("343434"), accent = Style.Hex("69ccf0"),
    text = Style.Hex("e5d6b9"), dim = Style.Hex("aaaaaa"), label = Style.Hex("cccccc"),
}

-- Gameplay window body (panel contract 4.3, ledger 1.9v item 2): unlit Pure Tonal, flat, at
-- the background multiplier.
Style.PURE_TONAL = Style.Hex("161616")

-- Gameplay separation tints over the Pure Tonal body (panel contract 4.2): white header and
-- ledge factors, each times support (2.0% and 9.4% at the default support 80%).
Style.WINDOW_TINTS = { header = 0.025, ledge = 0.1175 }
-- A meter row's fill shows the class color at this opacity over its track (009-I).
Style.ROW_FILL = 0.72

-- Meter color defaults (sitting round 2): the custom bar starts at the 009 accent, the
-- gradient runs from it to a deeper blue, custom text starts at the 009 text color.
Style.METER_COLORS = {
    barCustom = Style.Hex("69ccf0"),
    stops = { Style.Hex("69ccf0"), Style.Hex("295c9e"), Style.Hex("8a63d2"), Style.Hex("d26394"), Style.Hex("e0a04a") },
    textCustom = Style.PANEL.text,
}

-- The custom text color builds before touched-value storage filled into every meter store.
-- Only the one-time migration reads it (Meter.FOLLOW); it is never drawn.
Style.FILLED_TEXT_CUSTOM = Style.Hex("eeeeee")

-- The color at t (0-1) along evenly spaced stops.
function Style.StopsAt(stops, t)
    local n = #stops
    if n == 1 then return stops[1] end
    local x = math.max(0, math.min(1, t)) * (n - 1)
    local i = math.min(n - 2, math.floor(x))
    local a, b, k = stops[i + 1], stops[i + 2], x - i
    return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k }
end

-- Study 009 functional control kit (L5-L8 selected, 009-spec.json "controls", "section",
-- "workspace"). Colors join the panel context by name; sizes are px at scale 1, the spec's
-- reference px taken as UI units at the owner's 1.2 (memory owner-frame-sizes). The type and
-- control sizes match Daylight UI's options window (Style.SIZE, Options/Widgets.lua) at that
-- 1.2 (D13, docs/tasks/p3-settings-scale.yaml); a size it has no counterpart for is 1.2 times
-- the 009 one.
Style.PANEL.line = Style.Hex("444444")     -- dropdown and field bottom line
Style.PANEL.field = Style.Hex("151515")    -- embedded fields, slider track, checkbox well
Style.PANEL.step = Style.Hex("aaaaaa")     -- step symbols at rest (mixed with the accent)
Style.PANEL.spine = Style.Hex("181818")    -- workspace spine band and specimen well (L3 SVG)
Style.PANEL.spineEdge = Style.Hex("303030")-- the spine's 1 px right edge
Style.PANEL.hover = Style.Hex("303030")    -- a control field under the mouse
-- The Fuse's own colors (059-J, Cel Ink): the ash (--edge), the ember's core and the entry's number
-- (--text), the ember while held (--hot), the number while typed (.number:focus #fff). glow and
-- hotGlow are the ember's box-shadow alphas at rest and held (#..6e, #..77).
Style.FUSE = {
    edge = Style.Hex("49545a"), text = Style.Hex("efe1c2"), hot = Style.Hex("e97532"),
    typed = Style.Hex("ffffff"), glow = 0x6e / 255, hotGlow = 0x77 / 255,
}
Style.FUSE_HOT = Style.FUSE.hot
-- The settings window's parts on its comic page (Style.SHEET). Sizes are px at scale 1; 1 px strokes stay 1 px. The accent is
-- Style.Accent(), never a token.
do
    local H = Style.Hex
    Style.SHELL = {
        -- Its text: plain, second and muted.
        text = H("fff4df"), secondary = H("d8d1c0"), muted = H("bdb7a6"),
        -- A field in a row (.pdrop .head) at its opacity, and one under the pointer.
        field = H("0b0c0e"), fieldHover = H("2b2d36"),

        -- The foot: the room at its ends, the gap between two buttons, and the mark before the status line.
        footer = { pad = 18, gap = 10, dot = 9, dotGap = 9 },

        -- A card of rows: the room beside and under its rows, its head's height with the ink line under it, what each further line of its name adds, and that ink line.
        card = { pad = 13, bottom = 6, head = 35, line = 22, rule = 3 },

        -- .desc: its padding, its line and the share of a wrapped line its text fills.
        note = { top = 8, line = 17, bottom = 6, fill = 0.92 },

        -- A button's height and the room beside its words. Its colors are Style.COMIC.button.
        button = { height = 31, pad = 20 },

        -- The search field: its size, its padding, the glyph and its gap, and the Inset Sweep: ms to open and close, px it slides in from, and
        -- its wash's opacity at the left and right. right: the room past the close button, apart: between two things in the head. tag: the
        -- height of the profile's tag, tagPad the room beside its words and profile the most they take.
        search = { width = 246, height = 34, pad = 10, gap = 10, glyph = 13, right = 16, apart = 14, open = 220, close = 160, slide = 8,
            tag = 27, tagPad = 13, profile = 160, wash = { 0x17 / 255, 0x08 / 255 } },

        -- A search's result: its colors, its padding and the gap between its lines. mark: how long a found row stays marked and fades, in s.
        result = { fill = H("22242b"), hover = H("30333d"), pad = 11, inner = 5 },
        mark = { hold = 1.6, fade = 0.8 },

        -- .previewworld [data-reveal]:hover: the line round the part under the pointer, in the accent, and the room it
        -- leaves to the part. 059-J's 16% more light cannot be seen on a dark part.
        reveal = { gap = 2, line = 2 },

        -- The center's scroll bar: its width, its least thumb and its colors.
        scroll = { width = 14, least = 29, inset = 3 },

    }
end

-- The color at share t (0 to 1) along ramp (a list of { share, color }).
function Style.RampAt(ramp, t)
    if t <= ramp[1][1] then return ramp[1][2] end
    for i = 2, #ramp do
        local a, b = ramp[i - 1], ramp[i]
        if t <= b[1] then return Style.Mix(a[2], b[2], b[1] > a[1] and (t - a[1]) / (b[1] - a[1]) or 1) end
    end
    return ramp[#ramp][2]
end

Style.KIT = {
    text = 16, small = 14, heading = 18, control = 32, gap = 14, columnGap = 31,
    track = 5, handle = 10, fill = 0.6, edgeRest = 0.22,
    check = 19, checkInner = 10,
    stepMix = 0.35, chevron = 8,
    -- 059-J's control identity, its px x 1.2: the Fuse's ash line, its dash and dash period
    -- (2 px on, 3 off, rounded), the track's side inset and height, the ember, its core and its
    -- glow (box-shadow 8 px, 9 held); the ember's hover scale (a ratio); the Engraved entry's
    -- width, gap and number size; the switch's rim; a choice's seal, its core (the Seal's runner)
    -- and the gap to its text; the focus line and the Fuse's focus offset.
    ash = 2, ashOn = 2, ashPeriod = 6, trackInset = 8, trackBox = 17, ember = 12, emberCore = 5,
    emberGlow = 32, emberHotGlow = 36, emberHover = 1.18, entry = 55, entryGap = 11, entryText = 17,
    -- The unit after the number (.unit): its size, the gap before it and the room it keeps.
    unit = 12, unitGap = 8, unitRoom = 20,
    switchEdge = 2, seal = 14, sealCore = 7, sealGap = 7, focus = 1, fuseFocus = 5,
    -- The comic controls (Study 091): the ink line round a field, a list's white line, the line of a lit field, the switch's box, the
    -- slider's track and handle, its number's box, and a color's piece in its field with its lean.
    edge = 3, frame = 2, lit = 2, box = 26, bar = 13, gripW = 15, gripH = 25, number = 62, patch = 64, patchLean = 8, picked = 5,
}

-- A step symbol's color: neutral mixed with the accent (Quiet Chromatic, 35% at rest, full
-- on hover).
function Style.StepColor(accent, hover)
    local k = hover and 1 or Style.KIT.stepMix
    local n = Style.PANEL.step
    return { n[1] + (accent[1] - n[1]) * k, n[2] + (accent[2] - n[2]) * k, n[3] + (accent[3] - n[3]) * k }
end

-- The color context Render.Execute reads for a 009 panel: owner mode, the panel layers by
-- tint name, plus extra { key = color } entries (row class colors).
function Style.PanelContext(extra, accent)
    local colors = {}
    for k, v in pairs(Style.PANEL) do colors[k] = v end
    if accent then colors.accent = accent end
    for k, v in pairs(extra or {}) do colors[k] = v end
    return { mode = "owner", roles = {}, units = {}, classes = {}, colors = colors }
end

-- Material separation: the header and ledge's lightness step over the body, as a share.
-- Style.PANEL's header and ledge (#212121, #2A2A2A over #1E1E1E) are the 18% step; the
-- production value is 40% (ledger 1.9d). Returns the two colors for a panel context (nil
-- gives the production value), or nil at 18%.
Style.SEPARATION_BASE = 0.18
Style.SEPARATION = 0.4
function Style.Separation(k)
    k = k or Style.SEPARATION
    if k == Style.SEPARATION_BASE then return nil end
    local P, f = Style.PANEL, k / Style.SEPARATION_BASE
    local function step(c)
        return { P.body[1] + (c[1] - P.body[1]) * f, P.body[2] + (c[2] - P.body[2]) * f, P.body[3] + (c[3] - P.body[3]) * f }
    end
    return { header = step(P.header), ledge = step(P.ledge) }
end

-- The separation step as translucent tints over any surface: for header, ledge and gap, white
-- (lighter than the body) or black (darker) at the alpha that turns the flat body color into
-- that layer's color at separation k (Style.Separation). Used by the tinted-header Lab option.
Style.TINT_WHITE, Style.TINT_BLACK = Style.Hex("ffffff"), Style.Hex("000000")
function Style.SeparationTints(k)
    local P = Style.PANEL
    local sep = Style.Separation(k) or { header = P.header, ledge = P.ledge }
    local body = (P.body[1] + P.body[2] + P.body[3]) / 3
    local out = {}
    for name, c in pairs({ header = sep.header, ledge = sep.ledge, gap = P.gap }) do
        local v = (c[1] + c[2] + c[3]) / 3
        if v >= body then out[name] = { tint = "tintWhite", alpha = (v - body) / (1 - body) }
        else out[name] = { tint = "tintBlack", alpha = (body - v) / body } end
    end
    return out
end

-- The gameplay window's tints over the Pure Tonal body: white header and ledge at
-- Style.WINDOW_TINTS (Construct.Panel multiplies them by support). The hairline sits on the
-- body with no gap tint (C2, owner 2026-12-07).
function Style.WindowTints()
    local W = Style.WINDOW_TINTS
    return { header = { tint = "tintWhite", alpha = W.header }, ledge = { tint = "tintWhite", alpha = W.ledge } }
end

-- A meter row's fill color: the class color mixed over the track at ROW_FILL.
function Style.RowFill(c)
    local t, k = Style.PANEL.track, Style.ROW_FILL
    return { c[1] * k + t[1] * (1 - k), c[2] * k + t[2] * (1 - k), c[3] * k + t[3] * (1 - k) }
end

-- Porcelain (meter contract 4.3): the baked fields carry the tone; the vertex color is the
-- source times the intensity, fill the bar color at 55, track #4A4A4A at 15. The fill is not
-- mixed over the track.
Style.PORCELAIN = { fill = 0.55, back = 0.15, track = { 0x4A / 255, 0x4A / 255, 0x4A / 255 }, supportFull = 0.8 }

-- A bar's fill vertex color for its material: Porcelain's bar color x 0.55, else the 009 row
-- fill (Style.RowFill).
function Style.MaterialFill(material, c)
    if material == "Porcelain" then
        local k = Style.PORCELAIN.fill
        return { c[1] * k, c[2] * k, c[3] * k }
    end
    return Style.RowFill(c)
end

-- A bar's track vertex color for its material: Porcelain's #4A4A4A x 0.15, else the 009 track.
function Style.MaterialTrack(material)
    if material == "Porcelain" then
        local t, k = Style.PORCELAIN.track, Style.PORCELAIN.back
        return { t[1] * k, t[2] * k, t[3] * k }
    end
    return Style.PANEL.track
end

-- Personal Readout (meter contract 4.2, C2:14): the "GROUP SHARE" caption's muted color and
-- the separator's share of the accent.
Style.READOUT = { muted = Style.Hex("a5b3b6"), separator = 0.58 }

-- Study 038 A, Full Chromatic rows (D10; phase-i-values.json meter, latestCarryForward): the row
-- well under the whole row, the class pair's gradient over the fill at fill opacity, the text
-- inset from the row's ends. The meter body's header rule and totals strip: rule, label and value
-- inks.
Style.METER_CHROMATIC = { well = Style.Hex("101416"), wellAlpha = 0.9, fill = 0.85, inset = 7 }
Style.METER_RAIL = { rule = Style.Hex("3b454a"), label = Style.Hex("c8b291"), value = Style.Hex("efe1c2") }

-- Player frame (unit contract 4.1 to 4.5, player only, ledger 1.9as). Health body: missing
-- region, remaining fill at brightness 22 (#161616), the Porcelain field at depth 35, the Quiet
-- Class tint, the 1 px border, the 2 px origin signature. Text: name cream, amount muted,
-- percent cream. ascent is the share of a text's size that sits above its baseline, so a
-- baseline from the contract places the string (engineering; checked in game, 4.5).
Style.UNIT = {
    missing = "050607", missingAlpha = 0.80,
    brightness = 22, depth = 35, quiet = 0.14,
    border = "45494B", borderAlpha = 0.55,
    signatureAlpha = 0.96, signatureWeight = 2,
    ascent = 0.8,
}

-- Player power bar (timing-power contract 4.5): the empty track, the formula C fill's opacity,
-- the border and the height under which it is not drawn (physical px), and the middle stop.
Style.UNIT_POWER = {
    track = "0E0E0E", trackAlpha = 0.80, fillAlpha = 0.90,
    border = "455155", borderAlpha = 0.65, borderMin = 6, split = 0.32,
}

-- The player frame's colors, 0..1, for preset "dark" or "quiet" and the class color (a 0..1
-- { r, g, b }): missing, base (the fill under the field), field (the field's vertex color)
-- and fieldAlpha, tint (nil for Dark) and tintAlpha, border, signature, text and muted, with
-- their alphas.
function Style.UnitColors(preset, class)
    local U = Style.UNIT
    local c = Style.PorcelainSource(U.brightness) / 255
    local quiet = preset == "quiet"
    return { missing = Style.Hex(U.missing), missingAlpha = U.missingAlpha, base = Style.Hex(Style.PORCELAIN_TIMING.dark),
        field = Style.MaterialFill("Porcelain", { c, c, c }), fieldAlpha = U.depth / 100,
        tint = quiet and class or nil, tintAlpha = U.quiet, border = Style.Hex(U.border), borderAlpha = U.borderAlpha,
        signature = class, signatureAlpha = U.signatureAlpha, text = Style.PANEL.text, muted = Style.READOUT.muted }
end

-- Level text (Daylight UI v2.8.2 UnitFrames.lua UF.LEVEL_LIFT, reused under ledger 1.9bk): a
-- class color eased this far toward white. The self color is Daylight UI's INK.VALUE
-- (API.Colors().VALUE), value its fallback. hidden: the red of a level the game hides.
Style.LEVEL = { lift = 0.3, value = { 1, 1, 1 }, hidden = { 1, 0.15, 0.15 } }

-- A color eased share a toward white.
function Style.Lift(c, a)
    return { c[1] + (1 - c[1]) * a, c[2] + (1 - c[2]) * a, c[3] + (1 - c[3]) * a }
end

-- The color of another unit's level, on every frame: red for a level the game hides (under 1), else c, the game's color
-- for how hard the unit is, both eased toward white. level is plain or nil. Nil with no color.
function Style.LevelTone(level, c)
    if level and level < 1 then c = Style.LEVEL.hidden end
    return c and Style.Lift(c, Style.LEVEL.lift) or nil
end

-- Text wrapped in color c { r, g, b } as a color escape, for one part of a composed line.
function Style.TextCode(c, text)
    if c.GetRGB then return text end
    local function hex(v) return math.floor(math.max(0, math.min(1, v or 1)) * 255 + 0.5) end
    return string.format("|cff%02x%02x%02x%s|r", hex(c[1]), hex(c[2]), hex(c[3]), text)
end

-- The client's color object for c { r, g, b }, opaque (a color curve's point).
function Style.ColorObject(c)
    return CreateColor(c[1], c[2], c[3], 1)
end

-- The supporting stroke (look.md `support`, Study 003-C): 1 px, 80%, 60% of the run's length,
-- in the signature's (junction) color; off by default (ledger 1.9s item 3).
Style.SUPPORT = { weight = 1, alpha = 0.8, length = 0.6 }

-- The player frame's per-instance color defaults (P4; unit contract 4.1 to 4.5, timing-power
-- 4.5): the Dark body (#161616, brightness 22), the missing region, the borders, the track, the
-- text inks and the power bar's custom color (the formula's reference hue). Each instance
-- stores its own values; these are the curated defaults.
Style.PLAYER = {
    neutral = Style.Hex(Style.PORCELAIN_TIMING.dark), missing = Style.Hex(Style.UNIT.missing),
    border = Style.Hex(Style.UNIT.border), track = Style.Hex(Style.UNIT_POWER.track),
    powerBorder = Style.Hex(Style.UNIT_POWER.border), cream = Style.PANEL.text, muted = Style.READOUT.muted,
    powerCustom = Style.Hex(Style.PORCELAIN_TIMING.reference),
}

-- Color by health value (ledger 1.9bk, 1.9bh): Daylight UI's Health.GRADIENT stops and where they
-- sit, held as data; source DaylightUI/Health.lua v2.8.2 Health.GRADIENT.
Style.HEALTH_GRADIENT = { { 0.85, 0.2, 0.2 }, { 0.95, 0.8, 0.25 }, { 0.35, 0.8, 0.35 } }
Style.HEALTH_GRADIENT_AT = { 0, 0.5, 1 }

-- A color richer or plainer (saturation, 1 unchanged), brighter or darker (brightness, a channel
-- multiplier, 1 unchanged) and under an OKLCH ceiling (1 or nil: none). The ceiling comes first,
-- so a player's own saturation or brightness can lift a color past a preset's ceiling.
function Style.Adjust(c, saturation, brightness, ceiling)
    if c.GetRGB then return c end
    local out = { c[1], c[2], c[3] }
    if type(ceiling) == "number" and ceiling < 1 then out = Style.Ceiling(out, ceiling) end
    if type(saturation) == "number" and saturation ~= 1 then out = Style.Rich(out, saturation) end
    if type(brightness) == "number" and brightness ~= 1 then
        for i = 1, 3 do out[i] = clamp(out[i] * brightness, 0, 1) end
    end
    return out
end

-- The Porcelain field's vertex color over a body color B (unit contract 4.2): each channel's
-- source byte min(255, round(B / 0.55)), times the field's intensity (0.55 by default).
-- Brightness 22 gives 40, the contract's value.
function Style.FieldOf(B, intensity)
    if B.GetRGB then return B end
    local k = Style.PORCELAIN.fill
    local out = {}
    for i = 1, 3 do out[i] = math.min(255, byte(B[i] * 255 / k)) / 255 * (intensity or k) end
    return out
end

-- Every color of one player frame instance (P4) from its resolved values v (Player.Values):
-- the health body's sources, the missing region, the field, the tint, the borders, the
-- signature and the text inks, each with its alpha. class is the unit's class color, ink the
-- class text color. A "value" body gives stops (three { color, at }) for the client's color
-- curves in place of a base color: base, field and ghost each take their own.
function Style.PlayerColors(v, class, ink)
    local P = Style.PLAYER
    local function source(kind, custom, neutral)
        if kind == "class" then return class end
        if kind == "custom" and type(custom) == "table" then return custom end
        return neutral
    end
    local ceiling = v.ceiling
    local function body(c) return Style.Adjust(c, v.saturation, v.brightness, ceiling) end
    local out = { missing = v.missingColor, missingAlpha = v.missingAlpha, fieldAlpha = v.fieldAlpha,
        baseAlpha = v.bodyAlpha, border = v.borderColor, borderAlpha = v.borderAlpha,
        tintAlpha = v.tintAlpha, signatureAlpha = v.signatureAlpha, supportAlpha = v.supportAlpha }
    if v.source == "value" then
        local stops = {}
        for i, c in ipairs(v.stops) do
            local b = body(Style.Softened(c, v.softness, v.generalBrightness))
            local field = Style.FieldOf(b, v.intensity)
            stops[i] = { at = Style.HEALTH_GRADIENT_AT[i], base = b, field = field,
                ghost = Style.Mix(b, field, v.fieldAlpha) }
        end
        out.stops = stops
        out.base, out.field = stops[2].base, stops[2].field
    else
        out.base = body(source(v.source, v.custom, v.neutral))
        out.field = Style.FieldOf(out.base, v.intensity)
    end
    out.tint = v.tintOn and source(v.tintSource, v.tintCustom, P.cream) or nil
    out.signature = source(v.signatureSource, v.signatureCustom, P.cream)
    out.text = P.cream
    out.muted = P.muted
    local function textInk(kind, custom, neutral)
        if kind == "class" then return ink end
        if kind == "custom" and type(custom) == "table" then return custom end
        return neutral
    end
    -- Porcelain's amount is muted; V2's is cream at its own opacity (Study 027).

    out.texts = {}
    local mutedAmount = v.architecture ~= "v2"
    for name, t in pairs(v.texts or {}) do
        out.texts[name] = textInk(t.source, t.custom, name == "amount" and mutedAmount and P.muted or P.cream)
    end
    return out
end

-- The player power bar's colors (P4; timing-power 4.3, 4.5) from resolved values v: the source
-- (the game's resource bytes S, the class color or a custom color) as bytes, adjusted, then the
-- construction ("C" or "A" formula stops at the base and depth, or "Flat"), the fill alpha, the
-- track and the border.
function Style.PlayerPowerColors(v, S, class)
    if v.source == "class" and Style.Whole(class) then
        return { stops = { class, class, class }, fillAlpha = v.alpha, track = v.trackColor, trackAlpha = v.trackAlpha,
            border = v.borderColor, borderAlpha = v.borderAlpha }
    end
    local src = S
    if v.source == "class" and type(class) == "table" then src = Style.FloatBytes(class) or S end
    if v.source == "custom" and type(v.custom) == "table" then src = Style.FloatBytes(v.custom) or S end
    if (v.saturation or 1) ~= 1 or (v.brightness or 1) ~= 1 then
        local c = Style.Adjust({ src[1] / 255, src[2] / 255, src[3] / 255 }, v.saturation, v.brightness)
        src = Style.FloatBytes(c) or src
    end
    local out = {}
    if v.build == "Flat" then
        local c = { src[1] / 255, src[2] / 255, src[3] / 255 }
        out = { c, c, c }
    else
        local stops = Style.PorcelainStops(src, v.build == "A" and "A" or "C", v.base == "quiet" and "quiet" or "dark",
            v.depth)
        for i, s in ipairs(stops) do out[i] = { s[1] / 255, s[2] / 255, s[3] / 255 } end
    end
    return { stops = out, fillAlpha = v.alpha, track = v.trackColor, trackAlpha = v.trackAlpha,
        border = v.borderColor, borderAlpha = v.borderAlpha }
end

-- The game's public resource color for a power token or type (its PowerBarColor table, read at
-- run time) as bytes, and whether it was found. Not found: the formula's reference hue, which
-- maps to the stop inputs unchanged.
function Style.ResourceColor(token, kind)
    local t = rawget(_G, "PowerBarColor")
    local c = type(t) == "table" and (type(token) == "string" and t[token] or type(kind) == "number" and t[kind]) or nil
    local b = Style.FloatBytes(c)
    if b then return b, true end
    return Style.Bytes(Style.PORCELAIN_TIMING.reference), false
end

-- The player power bar's colors from resource bytes S and the preset (timing-power 4.3, 4.5):
-- stops (top, 32%, bottom; 0..1) by formula C at the preset's depth, fillAlpha, track and its
-- alpha, border and its alpha.
function Style.PowerColors(S, preset)
    local P = Style.UNIT_POWER
    local stops = Style.PorcelainStops(S, "C", preset == "quiet" and "quiet" or "dark")
    local out = {}
    for i, s in ipairs(stops) do out[i] = { s[1] / 255, s[2] / 255, s[3] / 255 } end
    return { stops = out, fillAlpha = P.fillAlpha, track = Style.Hex(P.track), trackAlpha = P.trackAlpha,
        border = Style.Hex(P.border), borderAlpha = P.borderAlpha }
end

-- == Player signals ==

-- Health predictions as Daylight UI draws them (ledger 1.9av, 1.9aw item 1). Daylight UI's
-- values, held as data; source DaylightUI_UnitFrames/UnitFrames.lua v2.8.2 UF.PREDICTION,
-- UF.OVERSHIELD (glowWidth in logical units) and UF.HEAL_OVERFLOW. Its colors.* settings come
-- first (Style.PredictionColors); bad is Daylight UI's INK.BAD, the heal absorb's fallback.
Style.PREDICTION = {
    heals = { 0.55, 0.95, 0.6 }, healsAlpha = 0.82, ownHeals = { 0.5, 1, 0 }, ownHealsAlpha = 0.82,
    absorbs = { 0.85, 0.92, 1.0 }, absorbsAlpha = 0.55, healAbsorbsAlpha = 0.55, bad = { 0.93, 0.36, 0.30 },
    overshieldAlpha = 0.55, glowWidth = 10, overflow = 1.25,
}

-- PenUltimate UI's own prediction colors and opacities under V2 (docs/tasks/predict-colors.yaml).
-- Full strength, since the owner could not see the paler ones (2026-12-28). Every layer has an ink line on its start, so a green
-- heal reads against a green class too.
Style.PREDICTION_V2 = {
    heals = { 0x12 / 255, 0xd6 / 255, 0x5a / 255 }, healsAlpha = 1,
    ownHeals = { 0xc8 / 255, 0xff / 255, 0x2e / 255 }, ownHealsAlpha = 1,
    absorbs = { 0xe4 / 255, 0xf4 / 255, 0xff / 255 }, absorbsAlpha = 1,
    overshield = { 0xe4 / 255, 0xf4 / 255, 0xff / 255 }, overshieldAlpha = 1,
    healAbsorbs = { 0x9c / 255, 0x0c / 255, 0x24 / 255 }, healAbsorbsAlpha = 1,
}

-- A prediction's segment (Render.Segment): how far its ground goes from its color to ink under stripes.
Style.SEGMENT = { shade = 0.55 }

-- The ghost bar (Daylight UI v2.8.2 UnitFrames.lua UF.GHOST_ALPHA, UF.GHOST_LIFT, UF.GHOST_FADE
-- (Motion.SLOW); Defaults.lua colors.ghostDelay): its opacity, the white lift's share of it,
-- the fade's seconds, the wait when the setting is missing, and the seconds after which a glide down is over.
Style.GHOST = { alpha = 0.35, lift = 0.3, fade = 0.4, delay = 0.8, drained = 1, white = { 1, 1, 1 } }

-- The incoming heal's looks (Daylight UI v2.8.2 DaylightUI_UnitFrames/HealLook.lua HL.GLOW,
-- HL.FLOW and HL.BlockAlpha, reused under ledger 1.9bk; values as data, 1.9bh). Glow: the fade
-- from the health's edge to the heal's end, the landing line in px and its lift toward white,
-- the tip's width and reach past the line, the overheal gold's lift and spill. Flow: the dim
-- block, the arrows' opacity, a 64 px tile drifting 16.7 px a second, the 1 px line. warn is
-- Daylight UI's INK.WARN (Style.lua v2.8.2), used when its public API.Colors gives none.
Style.HEAL_LOOK = {
    glow = { from = 0.12, to = 0.9, line = 2, white = 0.78, tipW = 16, ahead = 5, tipAlpha = 0.9, goldWhite = 0.65,
        spillFrom = 0.95, spillTo = 0.15 },
    flow = { base = 0.3, arrows = 0.9, tile = 64, speed = 16.7, line = 1, lineAlpha = 0.9 },
    warn = { 0.95, 0.72, 0.32 },
}
Style.HEAL_LOOKS = { flat = true, glow = true, flow = true }

-- The heal's own block under a look: gone under the glow, dim under the arrows.
function Style.HealBlockAlpha(look, alpha)
    if look == "glow" then return 0 end
    if look == "flow" then return Style.HEAL_LOOK.flow.base end
    return alpha
end

-- c lifted toward white by share k.
function Style.Lift(c, k) return { c[1] + (1 - c[1]) * k, c[2] + (1 - c[2]) * k, c[3] + (1 - c[3]) * k } end

-- The glow tip's colors over heal color c: the line, the tip, and their overheal gold.
function Style.HealTipColors(c)
    local G = Style.HEAL_LOOK.glow
    local gold = Style.InkOf("WARN") or Style.HEAL_LOOK.warn
    return { line = Style.Lift(c, G.white), glow = c, goldLine = Style.Lift(gold, G.goldWhite), gold = gold,
        tipAlpha = G.tipAlpha }
end

local function secret(v)
    local isSecret = rawget(_G, "issecretvalue")
    return type(isSecret) == "function" and isSecret(v) == true
end

-- Daylight UI's accent as { r, g, b }. classOf(unit): the class token to use instead of the game's answer
-- where the accent is the player's class color (a preview's), so no unit is asked.
function Style.OwnerAccent(classOf)
    local own = classOf and ns.Daylight.ClassAccent(classOf("player"))
    return own or { Style.Color("accent") }
end

-- The buff border glow's two ends (Daylight UI v2.8.2 ShellGlow.lua Glow.Colors, reused under
-- ledger 1.9bk) for an icon's plain buff border: mode "border" matches the General border
-- (accent, class or custom; Daylight UI's own dark outline glows in the accent), "accent",
-- "class", "custom" (custom) or "custom2" (custom to custom2). general: General's borderColor and
-- borderCustom, read through public GetSetting. classOf(unit): the class token to use instead of the
-- game's answer (a preview's). Returns lo, hi.
function Style.GlowEnds(mode, custom, custom2, general, classOf)
    local function ok(c) return type(c) == "table" and type(c[1]) == "number" end
    local function accent()
        local c = Style.OwnerAccent(classOf)
        return c, c
    end
    if mode == "border" then
        local bc = type(general) == "table" and general.borderColor
        if bc == "class" then mode = "class" elseif bc == "custom" and ok(general.borderCustom) then
            return general.borderCustom, general.borderCustom
        else mode = "accent" end
    end
    if mode == "class" then
        local token
        if classOf then token = classOf("player") else token = select(2, UnitClass("player")) end
        if secret(token) then token = nil end
        local c = token and Style.ClassColor(token)
        if c and c ~= Style.PANEL.text then return c, c end
        return accent()
    end
    if mode == "custom" and ok(custom) then return custom, custom end
    if mode == "custom2" and ok(custom) and ok(custom2) then return custom, custom2 end
    return accent()
end

-- The prediction colors from Daylight UI's colors.* rows (c, read through GetSetting), each
-- falling back to Style.PREDICTION: heals, ownHeals, absorbs, overshield, healAbsorbs.
function Style.PredictionColors(c, bad)
    local P = Style.PREDICTION
    c = type(c) == "table" and c or {}
    local function pick(v, fallback) return type(v) == "table" and type(v[1]) == "number" and v or fallback end
    local absorbs = pick(c.absorbColor, P.absorbs)
    return { heals = pick(c.healColor, P.heals), ownHeals = pick(c.ownHealColor, P.ownHeals), absorbs = absorbs,
        overshield = c.overshieldPaint == "custom" and pick(c.overshieldColor, absorbs) or absorbs,
        healAbsorbs = pick(c.healAbsorbColor, pick(bad, P.bad)) }
end

-- The ghost's color over a fill of color c: the ghost's opacity in the color and the lift.
function Style.GhostColors(c, k)
    local G = Style.GHOST
    local a = G.alpha * (k or 1)
    return { color = c, alpha = a, lift = G.white, liftAlpha = a * G.lift }
end

-- == Study 027-R1 V2 material (frozen source, renderParadigmV2; tests/test_study027_v2_health.lua) ==
--
-- classes: each class's health gradient, primary at the left, secondary at the right. well: the
-- empty chassis. dark: the Dark mode fill. both: the Both mode stops at 0, bothAt and 1 (the
-- last is the class primary). ghost: the lost health at ghostAlpha, falling ghostRate points a
-- second. border, hit and heal: the outline at rest and in its two flashes, sizes in px;
-- flashes decay from 1 at flash.hit and flash.heal a second and show above flash.threshold.
-- cream and darkInk: the identity stroke, dark on the bright classes in Chromatic; cream is
-- also the texts' Solid default (D9). highlight: each class's hpHighlight, the class label's
-- Solid default. identity:
-- the stroke's px weight, alpha and inset; the frozen file's corner brackets are retired by D3,
-- so its kinds are the underline and the spine. glow: sigma is strength / 100 x factor px. grain:
-- the noise's opacity, frequency and octaves. width, height and cut: the reference chassis in px
-- (cut is the top-left angle). Study 028 (Style.M028) replaces the class pairs, the well, the
-- border's color and size, the glow's strength, and the bloom and shadow.
Style.R1 = {
    classes = {
        DRUID = { Style.Hex("ff7b14"), Style.Hex("d95800") }, SHAMAN = { Style.Hex("1d4ed8"), Style.Hex("1e3a8a") },
        MAGE = { Style.Hex("67e8f9"), Style.Hex("06b6d4") }, PALADIN = { Style.Hex("f472b6"), Style.Hex("db2777") },
        ROGUE = { Style.Hex("fef9c3"), Style.Hex("f5d061") }, WARRIOR = { Style.Hex("c79c6e"), Style.Hex("8c6239") },
        WARLOCK = { Style.Hex("a855f7"), Style.Hex("6b21a8") }, PRIEST = { Style.Hex("f8fafc"), Style.Hex("cbd5e1") },
        HUNTER = { Style.Hex("4ade80"), Style.Hex("15803d") },
    },
    well = Style.Hex("090b0c"), dark = Style.Hex("202021"),
    both = { Style.Hex("1b2021"), Style.Hex("272d30") }, bothAt = 0.68,
    ghost = Style.Hex("d9483b"), ghostAlpha = 0.78, ghostRate = 28,
    border = Style.Hex("343e40"), borderSize = 1.25,
    hit = Style.Hex("d9483b"), hitSize = 2, heal = Style.Hex("49b885"), healSize = 1.25,
    flash = { hit = 2.8, heal = 2.6, threshold = 0.05 },
    cream = Style.Hex("e5d6b9"), darkInk = Style.Hex("262b2d"), darkInkClasses = { PRIEST = true, ROGUE = true },
    highlight = {
        DRUID = Style.Hex("ffb870"), SHAMAN = Style.Hex("7fa6ff"), MAGE = Style.Hex("cffafe"),
        PALADIN = Style.Hex("fbcfe8"), ROGUE = Style.Hex("fef9c3"), WARRIOR = Style.Hex("e8c49e"),
        WARLOCK = Style.Hex("e9d5ff"), PRIEST = Style.Hex("ffffff"), HUNTER = Style.Hex("bbf7d0"),
    },
    identity = { weight = 1.5, alpha = 0.78, inset = 2.5 },
    glow = { strength = 46, factor = 5.6 },
    grain = { alpha = 0.065, frequency = 0.9, octaves = 2 },
    width = 368, height = 30, cut = 10,
}

-- == Study 028 health material (studio/study028/spec/approved.json; D6; tests/test_study028_health.lua) ==
--
-- Where 028 and 027 disagree, 028 governs; Style.R1 keeps 027's geometry, grain, motion, ghost,
-- flashes and identity stroke. classes: each class's pair, start at the anchored end. well: the
-- empty housing. border: on the housing's outline in the class pair's start color. shadow: a
-- black copy of the housing grown by spread px, blurred by a Gaussian of sigma px and moved y px
-- down. bloom: a copy in the class pair's start color, grown, blurred and drawn at alpha with its
-- saturation (1 full, 0 a gray of the same luminance). vibrancy: the blurred fill under the crisp
-- fill, 027's glow strength (sigma = vibrancy / 100 x Style.R1.glow.factor, 4.2 px at 75). Sizes
-- are reference px, at 1.2 px a unit.
Style.M028 = {
    classes = {
        DRUID = { Style.Hex("ff8917"), Style.Hex("e54c08") }, SHAMAN = { Style.Hex("388fff"), Style.Hex("195be5") },
        MAGE = { Style.Hex("32e5ff"), Style.Hex("009fd1") }, PALADIN = { Style.Hex("ff92cc"), Style.Hex("e7509f") },
        ROGUE = { Style.Hex("ffdf49"), Style.Hex("eab308") }, WARRIOR = { Style.Hex("e6b17e"), Style.Hex("ba7d48") },
        WARLOCK = { Style.Hex("c084ff"), Style.Hex("9348e8") }, PRIEST = { Style.Hex("f5fcff"), Style.Hex("c2d7e2") },
        HUNTER = { Style.Hex("b6df63"), Style.Hex("80a52f") }, DEATHKNIGHT = { Style.Hex("dc2f4c"), Style.Hex("c41c40") },
        DEMONHUNTER = { Style.Hex("b548dc"), Style.Hex("9632c0") }, MONK = { Style.Hex("1fe59a"), Style.Hex("10bd7c") },
        EVOKER = { Style.Hex("3fae97"), Style.Hex("2c9480") },
    },
    well = Style.Hex("1a2022"),
    border = { size = 1.5, alpha = 1 },
    shadow = { alpha = 0.8, sigma = 5, y = 3, spread = 2, color = Style.Hex("000000") },
    bloom = { alpha = 0.55, sigma = 5, spread = 3, saturation = 1 },
    vibrancy = 75,

    -- NPC reaction and resource pairs (Phase I, 01-contracts/phase-i-values.json npcReaction and
    -- health.resource), each { start, end } in the order the package writes it, as the classes.

    reactions = {
        HOSTILE = { Style.Hex("ef6252"), Style.Hex("b52c32") },
        NEUTRAL = { Style.Hex("e9c35c"), Style.Hex("b88825") },
        FRIENDLY = { Style.Hex("70d398"), Style.Hex("32905f") },
    },
    resources = {
        MANA = { Style.Hex("0284c7"), Style.Hex("38bdf8") },
        ENERGY = { Style.Hex("ca8a04"), Style.Hex("facc15") },
        RAGE = { Style.Hex("991b1b"), Style.Hex("dc2626") },
    },
}

-- The comic look's short moves (Moves.lua; Study 085). Seconds are for Daylight UI's NORMAL at normal s and follow it. Sizes are px at 1440
-- lines.
-- grow: a window out of the button that opened it, and back. from: its share of its size at the button, over: how far it swells past its size,
-- swell the share of coming that takes. seen, stay and gone: the seconds it fades in, stands whole and fades out.
-- card: a loot roll card from the side and back: far: from how far, apart: the seconds between two that come.
-- burst: the star behind a winner's plate, wide and high in shares of the plate's: tight: its size as it starts, over: how far the plate swells
-- past its size. dots: those round it, a ring wide and high, big and small: their radii, ink: the line round each. strip: the foot rising.
-- alert: the crowd control alert. land: its seconds, how much larger it starts and from how far left, then a shake of shake px in jolt s. out:
-- the seconds it runs out in and its size by then. cut: broken early: slash the seconds the slash takes to cross and to fade, apart those the
-- halves take. at: where it is cut, a share of the card's width. The rest are shares of the card's height: lean the cut's, ends and rise how
-- far the slash runs past it, thick the slash's, side, up and fall how far the halves go.
-- lines: the strokes that pop round that button. near and far: their ends from its edge, side: how far each leans out, spread: the outer ones'
-- place on its half width, tight: their size as they start.
Style.MOVES = {
    normal = 0.2,
    grow = { come = 0.24, go = 0.18, from = 0.08, over = 0.045, swell = 0.6, seen = 0.06, stay = 0.12, gone = 0.06 },
    card = { come = 0.26, go = 0.2, far = 150, apart = 0.08 },
    burst = { wide = 1.62, high = 2.9, tight = 0.72, grow = 0.17, stay = 0.13, fade = 0.2, pop = { come = 0.18, from = 0.6, over = 0.08 },
        dots = { n = 10, wide = 0.94, high = 1.35, big = 2.5, small = 1.8, ink = 1 } },
    strip = 0.2,
    alert = { land = 0.11, from = 1.55, left = 46, shake = 3, jolt = 0.09, out = 0.18, thin = { 0.88, 0.5 },
        cut = { slash = 0.08, fade = 0.12, apart = 0.34, at = 0.52, lean = 0.82, ends = 1.4, rise = 0.75, thick = 0.3, side = 0.65, up = 0.2, fall = 0.3 } },
    icon = { come = 0.16, from = 0.3, over = 0.07 },
    mail = { come = 0.18, from = 0.4, over = 0.08, rise = 14, shake = { { 0.045, 0.21 }, { 0.09, -0.36 }, { 0.09, 0.24 }, { 0.09, -0.12 }, { 0.045, 0.03 } } },
    lines = { near = 12, far = 34, side = 0.5, spread = 0.62, wide = 3.5, ink = 1.75, tight = 0.7, fly = 0.16, stay = 0.08, fade = 0.14 },
}

-- An action button's shapes (Study 071, ActionKeys.lua). Sizes are shares: of the button's width, wide how much further the shape
-- reaches on each side, count how far the count moves in, dropX and dropY the shadow's place; of the key's text size, lean how far
-- the tag's right end leans each way and pad the room past the text. empty is the tag's opacity on a slot
-- with nothing in it. box is a square button, on a comic page or plain. pagePad is the room round the buttons on a page, in units, and
-- pageInk how much wider than a button's its frame's ink is. corners is the shape's outline from its top left,
-- clockwise, as shares of its box (tools/comic_assets.py KEYS).
--
-- For a Cooldown Manager icon (CooldownKeys.lua): tab is a buff's time, over how far it starts above the icon's foot, inset how far in
-- from its sides, as shares of the icon, and text the number's size as a share of the tab, in an aura tag's font. beat is how small the rays start, and dip how
-- small the icon goes as its cooldown starts, and in how many seconds it is back.
Style.KEYS = {
    font = "pinlineDisplay", dropX = 0.045, dropY = 0.055, empty = 0.5, pagePad = 6, pageInk = 2,
    lean = { wide = 0.1, count = 0.1, lean = 0.13, pad = 0.3, corners = { { 1 / 6, 0 }, { 1, 0 }, { 5 / 6, 1 }, { 0, 1 } } },
    box = { wide = 0, count = 0, lean = 0.13, pad = 0.3 },
    cut = { wide = 0, count = 0.13, lean = 0.13, pad = 0.3, corners = { { 0, 0 }, { 1, 0 }, { 1, 0.76 }, { 0.76, 1 }, { 0, 1 } } },
    tab = { over = 0.043, inset = 0.05, text = 0.98, font = "pinnoName" },
    beat = 0.9, dip = { to = 0.9, time = 0.2 },
}

-- The one green for good news: ready, finished, raised, friendly, uncommon.
Style.GOOD = Style.Hex("6fe07a")
-- And the red for what is wrong or not met.
Style.BAD = Style.Hex("ff6a5c")

-- The health of a battle pet on retail's Pet Journal.
Style.PET_HEALTH = Style.Hex("3fae55")

-- == The comic look (Studies 066 to 069; the owner's Color cut) ==
--
-- Sizes are px at 1440 lines, reference px. ink draws every outline; keyline is the white line
-- outside it; plate a red print out of register under the bar, x right and y up. tone is the
-- dots over the lower part of a fill, light the ones on a bright class. shine is the light line
-- near a fill's top, slant the ink line along its end, fade the dots past it. paper and gold are
-- the name tag's two boxes. reactions and resources replace Study 028's flat pairs.
-- slot is an icon button's ink border in whole px.
Style.COMIC = {
    slot = 3,
    width = 366, height = 40, cut = 18, well = Style.Hex("15161a"),
    ink = Style.Hex("0a0b0d"), border = 4,
    keyline = { color = Style.Hex("ffffff"), size = 2 },
    -- A title's tag: its end's lean and how far its foot rises to that end in a box's corner, as shares of its height, the room past its
    -- text and its ink line's size, in reference px.
    -- high, x and room: a window's own tag in its corner, its height, where its words start and the room it has beside them.
    tag = { lean = 0.32, lift = 0.12, pad = 13, line = 4, high = 32, x = 14, room = 38 },
    -- The plate beside a window's tag: tuck is how far it starts under the tag, lead and room its words' distance from the tag and from its
    -- own leaning end, least the shortest its words are cut to. In reference px.
    beside = { high = 27, lean = 0.28, line = 3, size = 16, tuck = 15, lead = 6, room = 8, least = 28 },
    -- A button's lean as a share of its height, how many times as wide as tall it is at least to lean, and PenUltimate UI's own buttons' line
    -- and colors: at rest, under the pointer, and the primary action's under the pointer.
    button = { lean = 0.3, wide = 2, line = 3, fill = Style.Hex("2a2c35"), lit = Style.Hex("363944"), mainLit = Style.Hex("ffe08a") },
    -- How a button moves (ButtonMotion.lua), sizes in px on a button height px tall. dots: their pitch, where their front starts and how far
    -- past the far end it stops, their opacity and the share a press takes off it. shadow: how far it reaches. square: the share of the shadow a square button gets. press and
    -- call: seconds in and out, wait the pause before a call comes back. snap: the outline off a button let go. pale: the slash's bright
    -- band, the color this far toward white.
    buttonMotion = {
        height = 32, shadow = 4.5, square = 0.55, pale = 0.66, pressed = Style.Hex("141418"),
        dots = { step = 5, from = -6, past = 22, alpha = 0.5, press = 0.6 },
        press = { down = 0.07, up = 0.16, alpha = 0.85 }, call = { away = 0.2, back = 0.35, wait = 0.2 },
        snap = { time = 0.3, from = 1, reach = 7, wide = 3, least = 0.4, rise = 0.15 },
        -- A pass takes time of every seconds, the first after wait. bright and thin: the bands' x past the slash's and their widths.
        slash = { every = 2.667, time = 0.85, wait = 0.5, from = -24, past = 71, slow = 1.6, trail = 12, dots = 0.8,
            bright = { x = -1.25, wide = 13.5 }, thin = { x = 14.5, wide = 5 } },
    },
    -- How a thing that runs out goes (Ending.lua). lasts: each style's seconds while Daylight UI's NORMAL is normal s. most: how many play at
    -- once; one more only fades. Lengths are shares of the
    -- thing's width, turns in radians clockwise from the right. dot: the radius of a big and a small one, and their ink. shards: where each
    -- flies, how far and how long it is. tip and fall: how far a deflating one turns and drops. air: the strokes of its air.
    ending = {
        normal = 0.2, lasts = { quick = 0.24, burst = 0.34, deflate = 0.36, fade = 0.12 }, most = 4, heart = Style.Hex("fffdf4"),
        dot = { big = 0.077, small = 0.053, ink = 0.03 },
        shards = { { turn = -2.5, far = 1, long = 0.3 }, { turn = -0.75, far = 1.08, long = 0.333, dark = true }, { turn = 0.35, far = 0.98, long = 0.267 },
            { turn = 2.25, far = 1.02, long = 0.267, dark = true }, { turn = -1.55, far = 0.9, long = 0.233 } },
        tip = math.rad(34), fall = { x = 0.167, y = 0.367 }, air = { -2.75, -2.35, -1.95 }, airWide = 0.167,
    },
    -- A meter bar's leaning end: its lean and its dots' opacity as shares of the bar's own, its ink line's size, the rows of dots in their
    -- picture and the least px a row takes.
    barEnd = { lean = 0.25, dots = 0.6, line = 3, rows = 6, row = 4 },
    -- The boxes that are no unit frame: their background, and the flat shadow x right and y down of them.
    panel = Style.Hex("15161a"), panelAlpha = 0.9, drop = { color = Style.Hex("060709"), alpha = 0.6, x = 6, y = 7 },
    plate = { color = Style.Hex("e53439"), x = 4, y = -6 },
    tone = { dark = Style.Hex("06102e"), warm = Style.Hex("8a5a1a"), warmShare = 0.76, light = {}, alpha = 0.5, pitch = 5.5,
        lightClasses = { ROGUE = true, PRIEST = true, MAGE = true } },
    shine = { color = Style.Hex("ffffff"), alpha = 0.35, y = 4, size = 3 },
    slant = { size = 3 }, fade = { alpha = 0.85, width = 110 },
    paper = Style.Hex("f5f3ea"), gold = Style.Hex("ffcf49"), text = Style.Hex("fff4df"), white = Style.Hex("ffffff"), warband = Style.Hex("6fc4ff"),
    reactions = {
        HOSTILE = { Style.Hex("c8473d"), Style.Hex("7d1f1b") }, NEUTRAL = Style.M028.reactions.NEUTRAL,
        FRIENDLY = { Style.GOOD, Style.Hex("2f8a45") },
    },
    resources = {
        MANA = { Style.Hex("3f7ff0"), Style.Hex("2a5fc4") }, ENERGY = { Style.Hex("f0c13a"), Style.Hex("c9971c") },
        RAGE = { Style.Hex("b5402f"), Style.Hex("7f2519") },
    },
}

-- The comic page (Sheet.lua; Study 091): the settings window's ground, and any large window's with panels on it. Sizes are px at scale 1.
-- edge: the box's ink border, keyline the white line outside it. gutter: the paper between two panels, line: a panel's own ink line. head and
-- foot: the two strips' heights with their ink line. mast: the plain part of the head, its rays and its dots.
-- logo: the warm red corner behind the logo, never the class's color: its width at the foot, how far its end leans, the logo's place and
-- its rays' middle, the height of its dots, then its end's two lines, ink and white, each { from the end, its width }.
-- splash: the wide panel over the cards: its height and its height in a small window, how far its foot rises, its rays' middle as shares and
-- the dots over its lower part. scenes: how far the class's deep color goes to ink, or to paper for a bright one, as the ground and the rays.
-- aside: the slanted panel at its right: its width at the top, how much wider it is at the foot, and the least page width it stands in.
-- rail: the list of pages' width. world: what the splash keeps free over, under and beside the preview. cards: the least height left for them.
-- tabs: the strip of sections, its height at the left. name and group: the page's name tag and the plate beside it. note: the paper tag in the
-- splash's low corner. column: the least width a column of cards takes, and the scroll bar's room.
do
    local H, C = Style.Hex, Style.COMIC
    Style.SHEET = {
        edge = C.border, keyline = C.keyline.size, gutter = 9, line = 4, head = 62, foot = 59,
        paper = C.paper, side = H("1b1c21"), raised = H("22242b"), plate = H("30333d"), row = H("1b1c21"), field = H("0b0c0e"),
        fieldOver = H("2b2d36"), muted = H("bdb7a6"), off = H("6f6e69"),
        mast = { fill = H("30333d"), ray = H("22242b"), dot = H("474b58") },
        logo = { width = 208, lean = 18, x = 1, y = 4, high = 108, ray = 92, fill = H("cf3019"), rays = H("8f1c10"), dot = H("f0622c"),
            dots = 36, ink = { 0, 8.5 }, white = { 1.5, 3.5 } },
        splash = { high = 284, small = 218, rise = 16, x = 0.43, y = 0.56, dots = 0.65, dotAlpha = 0.55, dot = 11,
            scenes = { mid = { 0.62, 0.45 }, dark = { 0.84, 0.74 }, bright = { 0.5, 0.36, bright = true } } },
        aside = { width = 272, lean = 46, least = 760 }, rail = 190, world = { top = 44, foot = 36, pad = 8 }, cards = 200,
        tabs = { high = 40, plate = 28, text = 17, pad = 10, gap = 16 },
        name = { high = 38, text = 23, x = 14, room = 30, lean = 11 },
        group = { high = 29, text = 16, lean = 8, pad = 18 },
        note = { high = 25, text = 15, x = 12, foot = 9 },
        column = { least = 428, bar = 16 },
    }
end

-- The class's deeper color: the splash's ground.
function Style.AccentDeep()
    local _, token = UnitClass("player")
    local pair = Style.M028.classes[token]
    return pair and pair[2] or Style.Mix(Style.Accent(), Style.COMIC.ink, 0.35)
end

-- A placard (Render.Placard; Study 071): its ink and white lines and its flat shadow in physical px, and its ends' lean as a share of its height.
Style.PLACARD = { ink = 4, white = 2, x = 5, y = 6, lean = 0.29, inkColor = Style.COMIC.ink, whiteColor = Style.COMIC.white,
    shadow = Style.COMIC.drop.color, shadowAlpha = Style.COMIC.drop.alpha }

-- A burst and the line round big lettering (Look/Burst.lua; Studies 071 and 078). points, turn, short, keep and wide: its shape, as in StarFill.tga
-- (tools/comic_assets.py). ink and white: its two lines, in shares of its longest point up. lines: the line round big lettering, in shares of
-- the letters' size: a number on a burst, a banner's words.
Style.BURST = { points = 13, turn = -0.3, short = 0.673, keep = 0.86, wide = 1.35, ink = 0.067, white = 0.029,
    lines = { number = 0.1, words = 0.083 } }

-- The experience bar's comic look (XPComic.lua; Study 074). pitch: a printed dot's room, px. under: how far the ground under the dots goes from
-- the track to their color. line: the ink line at a part's end, px. gap: from the bar to a text beside it, up: to one over it, px. before and
-- after: the room those texts take, in text sizes. On the data bar's top edge (dock): its height and the ink line under it, px, and its parts' lean.
Style.XP_COMIC = { pitch = 4.5, under = 0.4, line = 2.5, gap = 8, up = 5, before = 6, after = 8, dock = { high = 10, line = 4, lean = 0.9 },
    lean = 0.3, rim = 1.5, border = 2.5, shadow = 4, text = 13, banked = Style.GOOD }

-- The loot feed's ribbons (LootFeed.lua): their fill, the quality stripe's width as a share of their height, the ink round their icon in
-- px, and the room between two in Daylight UI's units.
Style.LOOT = { color = Style.Hex("0b0c0e"), alpha = 0.96, stripe = 0.21, ring = 3, gap = 14 }

-- A loot roll's card (RollCards.lua; Study 073), in Daylight UI's units. sizes: Daylight UI's own numbers for its parts, with the drawing's
-- values. rise: how far the icon stands over the card's top. room: the units this adds to the player's Spacing between cards. bar: the
-- timer's height, at: its middle under the title. name: the title's letters in reference px and the least of them, line: the size of the
-- words under it.
Style.ROLL = { sizes = { HEAD = 26, ICON = 34, TIMER = 27, SUM = 26, FOOT = 0 }, rise = 6, room = 18, bar = 12, at = 17, name = { 17, 13 }, line = 15 }
Style.ROLL_BAR = setmetatable({ ink = 2, white = 0, x = 0, y = 0, shadowAlpha = 0 }, { __index = Style.PLACARD })

-- A harmful button's fill, and a bar about to run out.
Style.HARM = Style.Hex("c93a32")

-- The talent trees (WindowTalents.lua; Study 073). size: a panel's height as a share of Daylight UI's tile, wide and lean shares of that height.
-- line, thin, halo, ink: px on a panel drawn px high. drop: how far the accent stands out behind one with some points, a share of its height.
-- crop: the icon's own edge left out. rows and dots: the rows of dots over a locked one, the lowest of their picture, and their opacity. plate: the rank's, in shares of
-- the panel's height, wide: its least width in shares of its own height, room: px as line's on each side of the widest rank. link: tuck is how far a link's ends go under a tile. band: the heading, in Daylight UI's
-- units. run: the star along a gold link (Study 079): the seconds it takes, those to the next, and those each row waits after the one over
-- it; it starts edge of a tile from the tile's middle. star: its radius, turn: radians a second, grow: seconds to its size. tail: how far it
-- reaches behind, back: from the star's middle, wide and ink: its width at the star and the line round it, px as line's. land: the burst
-- at the end. pop: the burst as the last point goes in: its radius from and by, shares of a tile's height, the share of its time it takes to
-- its peak, how soon it is solid and how far right of the middle it stands. climb: the dots' height, a share of the tree's, and what each point adds, up to most.
Style.TALENT = {
    drawn = 52, size = 0.86, wide = 1.17, lean = 0.25, line = 5.5, thin = 3.5, halo = 8, ink = 2.5, drop = 0.19, crop = 0.07, rows = 9, dots = 0.85,
    staged = Style.GOOD, lockedPlate = Style.Hex("1c1d22"), lockedWord = Style.Hex("6b6d78"),
    plate = { high = 0.42, wide = 1.8, room = 4, line = 3, word = 0.3, least = 10, x = 0.06, y = 0.2 },
    link = { line = 4, ink = 3, tuck = 0.1, off = Style.Hex("5d5f6b") },
    run = { time = 0.8, rest = 1.9, wait = 0.35, ease = 1.6, edge = 0.56, star = 12, turn = 5, grow = 0.1, tail = 30, back = 3, wide = 5.2, ink = 2.25,
        land = { time = 0.3, peak = 0.3, reach = 11 } },
    band = { high = 27, low = 32, line = 4, x = 12, name = 19, points = 23 },
    pop = { from = 0.62, by = 0.3, peak = 0.4, solid = 1.6, x = 0.04 },
    climb = { from = 0.085, by = 0.0255, most = 12, alpha = 0.14 },
}

-- The flight timer (FlightLook.lua), in Daylight UI's units but for tick, a stop's width in px: its bar's height, the room beside and under
-- things, and its tag's letters in shares of its small text's size, and height in shares of those.
Style.FLIGHT = { bar = 18, gap = 10, under = 8, tick = 3, tag = 1.25, tall = 1.65, well = Style.Hex("0b0c0e") }

-- A bright class's warm dots, toned toward its own fill, so that they stay soft at full opacity.
do
    local T = Style.COMIC.tone
    for token in pairs(T.lightClasses) do T.light[token] = Style.Mix(Style.M028.classes[token][1], T.warm, T.warmShare) end
end

-- The comic look on a small body h reference px tall (Study 068's small frames), as the material's
-- overrides: its ends' angle a share of the height, thinner lines, finer dots and no red print.
function Style.ComicSmall(h)
    local cut = math.floor(h * 0.47 + 0.5)
    return { cut = cut, tail = cut, ["border.size"] = 2.5, ["keyline.size"] = 1.25, ["plate.alpha"] = 0,
        ["tone.alpha"] = Style.COMIC.tone.alpha, ["tone.pitch"] = 4.5, ["shine.y"] = 3, ["shine.size"] = 2, ["slant.size"] = 2.5, ["fade.width"] = 80 }
end

-- The eye panel over a body (Studies 068 to 070; Eyes.lua). rest and full are its heights and foot
-- its distance over the body, reference px; time the seconds it takes to open. zoom and drift are
-- the picture's zoom and its shift across at rest. cut is an interrupt's: how far each part moves
-- out and, at full height, up or down, and the seconds they take to open, hold and close. lifeless is a dead unit's opacity, under
-- the levels it stands below the body, rests the Z marks'. print is the Color panel style's flat color behind the
-- panel, size px up and out. figure is a class's own picture: aspect its shape, dead a lifeless unit's light;
-- breakout leaps up behind the body in a fight and splash always stands at its end, each x px past the body's end and size
-- px tall. word is an interrupt's: size its width, burst the burst's share of it, x, in_, y and up where it lands off the body's
-- inner foot, then the seconds it lands, holds and fades in. art holds each picture's shape, the shares
-- of it that sit in the middle, its zoom and its middle down at rest (temp/study070-class-art/placement.json).
Style.EYES = {
    rest = 46, full = 96, foot = 6, time = 0.22, zoom = 1.42, drift = 0.10, lifeless = 0.35, under = 5,
    well = Style.Hex("0b0c0e"), cool = Style.Hex("fff6e2"), warm = { 0.788, 0.541, 0.11 }, lift = 0.29,
    border = 2, keyline = 2,
    cut = { x = 10, y = 5, open = 0.09, hold = 0.9, close = 0.15 },
    print = { color = Style.Hex("e53439"), alpha = 1, size = 5 },
    figure = { aspect = 1.5048, dead = 0.6,
        breakout = { x = -106, size = 148, sink = 10, from = 0.82, slide = 26, drop = 40, rush = 2.2, away = 1.6, z = 24 },
        splash = { x = -178, size = 172, z = 86 } },
    word = { size = 170, burst = 1.44, x = 38, in_ = 0.62, y = 22, up = 0.38, grow = 0.35, land = 0.12, hold = 0.45, fade = 0.12 },
    rests = { size = 15, grow = 6, fade = 0.15, x = 8, y = 24, dx = 15, dy = 17 },
    art = {
        SHAMAN = { aspect = 4.284, x = 0.57, y = 0.57, zoom = 1.08, rest = 0.59 },
        ROGUE = { aspect = 4.1931, x = 0.55, y = 0.41, zoom = 1.08, rest = 0.43 },
        PRIEST = { aspect = 3.6004, x = 0.51, y = 0.52, zoom = 1.08, rest = 0.54 },
        MAGE = { aspect = 3.8852, x = 0.49, y = 0.59, zoom = 1.08, rest = 0.61 },
        WARRIOR = { aspect = 2.8392, x = 0.53, y = 0.44, zoom = 1.08, rest = 0.46 },
        PALADIN = { aspect = 2.8029, x = 0.68, y = 0.54, zoom = 1.08, rest = 0.56 },
        HUNTER = { aspect = 2.7877, x = 0.36, y = 0.5, zoom = 1.08, rest = 0.52 },
        WARLOCK = { aspect = 2.8339, x = 0.51, y = 0.54, zoom = 1.08, rest = 0.56 },
        DRUID = { aspect = 2.8497, x = 0.5, y = 0.52, zoom = 1.08, rest = 0.54 },
        DEATHKNIGHT = { aspect = 3.2405, x = 0.52, y = 0.55, zoom = 1.08, rest = 0.57 },
        DEMONHUNTER = { aspect = 3.2542, x = 0.55, y = 0.58, zoom = 1.08, rest = 0.6 },
        MONK = { aspect = 3.2611, x = 0.52, y = 0.54, zoom = 1.08, rest = 0.56 },
        EVOKER = { aspect = 3.2611, x = 0.52, y = 0.62, zoom = 1.08, rest = 0.64 },
        HUMANOID = { aspect = 4.0738, x = 0.47, y = 0.51, zoom = 1.08, rest = 0.53 },
        BEAST = { aspect = 2.808, x = 0.6, y = 0.49, zoom = 1.08, rest = 0.51 },
        UNDEAD = { aspect = 2.8235, x = 0.5, y = 0.39, zoom = 1.08, rest = 0.41 },
        DEMON = { aspect = 2.82, x = 0.5, y = 0.33, zoom = 1.08, rest = 0.35 },
        ELEMENTAL = { aspect = 2.8235, x = 0.5, y = 0.47, zoom = 1.08, rest = 0.49 },
        DRAGON = { aspect = 2.8497, x = 0.37, y = 0.51, zoom = 1.08, rest = 0.53 },
        BOSS = { aspect = 2.8392, x = 0.5, y = 0.65, zoom = 1.08, rest = 0.67 },
        GIANT = { aspect = 2.8331, x = 0.5, y = 0.56, zoom = 1.08, rest = 0.58 },
        MECHANICAL = { aspect = 2.8304, x = 0.53, y = 0.48, zoom = 1.08, rest = 0.5 },
        ABERRATION = { aspect = 2.8304, x = 0.54, y = 0.48, zoom = 1.08, rest = 0.5 },
        CRITTER = { aspect = 2.8304, x = 0.5, y = 0.52, zoom = 1.08, rest = 0.54 },
        TOTEM = { aspect = 2.8304, x = 0.5, y = 0.47, zoom = 1.08, rest = 0.49 },
        UNKNOWN = { aspect = 2.8304, x = 0.5, y = 0.53, zoom = 1.08, rest = 0.55 },
        HIDDEN = { aspect = 4.0738, x = 0.5, y = 0.51, zoom = 1.08, rest = 0.53, rows = 8, cols = 2, w = 1024, h = 256 },
    },
}

-- The boss frames' own colors (Boss.lua, BossPortrait.lua, Study 078): the power lane's fixed
-- gold fill (a boss's power rarely means anything a player tracks, so it gets one plain look
-- instead of switching on whatever the boss happens to report), and the portrait panel's back
-- fill, the art's fixed left-to-right tint standing in for a unit's own class-color pair, and
-- the dots drawn over the art's lower share.
Style.BOSS = {
    power = Style.Hex("d8b13a"),
    portrait = {
        back = Style.Hex("0b0c0e"),
        tint = { near = Style.Hex("ff8a7d"), far = Style.Hex("ffd9c9") },
        dots = Style.Hex("7d1f1b"),
    },
}

-- The color an eye panel takes from a unit's own color c: a class's as it is, another unit's
-- brought to full strength and lightened, so the dark picture still reads.
function Style.EyeColor(c, class)
    if class then return c end
    local top = math.max(c[1], c[2], c[3], 0.01)
    local out = {}
    for i = 1, 3 do out[i] = c[i] / top + (1 - c[i] / top) * Style.EYES.lift end
    return out
end

-- The action button border's flat graphite (#343e40, Study 033).
Style.GRAPHITE = Style.Hex("343e40")

-- A class token's V2 health pair { start, end } (Study 028), or nil for a class the study has
-- no pair for or a secret token.
function Style.R1Class(token)
    local isSecret = rawget(_G, "issecretvalue")
    if isSecret and isSecret(token) then return nil end
    return Style.M028.classes[token]
end

-- How light color c is, from 0.05 (black) to 1.05 (white): WCAG's relative luminance plus its 0.05.
function Style.Light(c)
    local r, g, b = c[1], c[2], c[3]
    return 0.2126 * (r <= 0.04045 and r / 12.92 or ((r + 0.055) / 1.055) ^ 2.4)
        + 0.7152 * (g <= 0.04045 and g / 12.92 or ((g + 0.055) / 1.055) ^ 2.4)
        + 0.0722 * (b <= 0.04045 and b / 12.92 or ((b + 0.055) / 1.055) ^ 2.4) + 0.05
end

-- How far color a stands out from color b, 1 (not at all) to 21 (WCAG contrast).
function Style.Contrast(a, b)
    local x, y = Style.Light(a), Style.Light(b)
    return math.max(x, y) / math.min(x, y)
end

-- The approved material pair { start, end } for kind "class" (a class token), "reaction"
-- (HOSTILE, NEUTRAL, FRIENDLY) or "resource" (a power token: MANA, ENERGY, RAGE). nil for a key
-- with no approved pair or a secret key, so the caller keeps its own color.
function Style.MaterialPair(kind, key)
    local isSecret = rawget(_G, "issecretvalue")
    if isSecret and isSecret(key) then return nil end
    if type(key) ~= "string" then return nil end
    if kind == "class" then return Style.R1Class(key) end
    if kind == "reaction" then return Style.COMIC.reactions[key] end
    if kind == "resource" then return Style.COMIC.resources[key] end
    return nil
end

-- The pair resolver for a class token: the class's Study 028 pair, else the game class color at
-- both ends.
function Style.ClassPair(token)
    return function()
        local pair = Style.MaterialPair("class", token)
        if pair then return pair end
        local c = Style.ClassColor(token)
        return { c, c }
    end
end

-- The reaction key of a plain UnitReaction answer, as Daylight UI groups it (UF.ReactionColor,
-- Colors.lua): 1 to 3 hostile, 4 neutral, above friendly. nil for a secret or missing answer.
function Style.ReactionKey(reaction)
    if secret(reaction) or type(reaction) ~= "number" then return nil end
    if reaction <= 3 then return "HOSTILE" end
    if reaction == 4 then return "NEUTRAL" end
    return "FRIENDLY"
end

-- The pair resolver for a unit that is not a player: tapped (a plain color, Daylight UI's
-- colors.tapped) at both ends, else the reaction's pair, else Daylight UI's neutral gray at both.
function Style.UnitPair(reactionKey, tapped)
    return function()
        if type(tapped) == "table" then return { tapped, tapped } end
        local pair = Style.MaterialPair("reaction", reactionKey)
        if pair then return pair end
        local n = Style.NPC_NEUTRAL
        return { n, n }
    end
end

-- Daylight UI's gray for a unit with no reaction (Style.NEUTRAL, DaylightUI/Style.lua).
Style.NPC_NEUTRAL = Style.Hex("6b6b70")

-- Study 029 rank colors (phase-i-values.json target.rankColors): the icon's ink per rank.
Style.RANKS = {
    normal = { ink = Style.Hex("c8b291") },
    elite = { ink = Style.Hex("ffcf49") },
    rare = { ink = Style.Hex("c3cfde") },
    rareElite = { ink = Style.Hex("c3cfde") },
    boss = { ink = Style.Hex("f0453f") },
}

local RANK_OF = { elite = "elite", rare = "rare", rareelite = "rareElite", worldboss = "boss" }

local function askGame(name, unit)
    local f = rawget(_G, name)
    if type(f) == "function" then return f(unit) end
end

-- unit's rank, one answer for nameplates, unit frames, eyes and tooltips: "elite", "rare", "rareElite", "boss", or nil for none.
-- read(name, unit, of), optional, answers in the place of the game's function name, for a preview. The game calls a raid boss elite and
-- gives its level as -1. A player far above you has that level too, and no rank. While the level is secret, or whether it is a player,
-- UnitIsBossMob says it, as for the game's own target frame.
function Style.RankOf(unit, read, of)
    read = read or askGame
    local level = read("UnitLevel", unit, of)
    if secret(level) or level == -1 then
        local player = read("UnitIsPlayer", unit, of)
        if not secret(player) then
            if player == true then return nil end
            if not secret(level) then return "boss" end
        end
        local boss = read("UnitIsBossMob", unit, of)
        if not secret(boss) and boss == true then return "boss" end
    end
    local class = read("UnitClassification", unit, of)
    if secret(class) or type(class) ~= "string" then return nil end
    return RANK_OF[class]
end

-- The dark box a rank's icon stands in, on a nameplate and on the target frame.
Style.RANK_WELL = { color = Style.Hex("342c1e"), alpha = 1 }

-- The rank's icon in its box at the end of the target's name (Study 090), in reference px: pad is the room on each side of it, gap the
-- name's room before the box, line the light one outside the tag's top and end. Tinted by its rank's ink unless color is picked.
Style.RANK_CREST = { size = 18, alpha = 1, color = Style.Hex("e7c47c"), pad = 5, gap = 5, well = Style.RANK_WELL,
    line = { color = Style.COMIC.paper, alpha = 1, size = 1.25 } }

-- A hidden class's color (Daylight.HiddenClass): a player's class color as the client's secret
-- numbers, kept whole behind GetRGB as a client color object is, so only a setter takes it. id is
-- the class's secret id, for the layers that pick by it. Every color function below gives one back
-- as it is, since nothing can lift, darken or mix it.
function Style.HiddenColor(r, g, b, id)
    return { GetRGB = function() return r, g, b end, id = id }
end

-- Hidden color c marked as the start of its class's V2 pair (Style.M028.classes), the lines' color:
-- Render.Execute draws it exactly, from Media.CLASS_LINES.
function Style.ClassStart(c)
    if type(c.id) == "nil" then return c end
    return { GetRGB = c.GetRGB, id = c.id, start = true }
end

-- Whether c is a color object, whose channels only setters may take.
function Style.Whole(c) return type(c) == "table" and c.GetRGB ~= nil end

-- Color c, { r, g, b } or a color object, as r, g, b for a setter.
function Style.Channels(c)
    if c.GetRGB then return c:GetRGB() end
    return c[1], c[2], c[3]
end

-- Every class's V2 pair under saturation and brightness (Style.Adjust), token -> { start, end }:
-- what a hidden class's layers draw.
function Style.ClassPairs(saturation, brightness)
    local out = {}
    for token, p in pairs(Style.M028.classes) do
        out[token] = { Style.Adjust(p[1], saturation, brightness), Style.Adjust(p[2], saturation, brightness) }
    end
    return out
end

-- Color c ({ r, g, b }) at saturation s, by the Filter Effects saturate matrix in sRGB (the
-- browser's feColorMatrix type "saturate"): 1 unchanged, 0 a gray of the same luminance.
function Style.Saturate(c, s)
    if s == nil or s == 1 or c.GetRGB then return c end
    local r, g, b = c[1], c[2], c[3]
    local function clamp(v) return v < 0 and 0 or v > 1 and 1 or v end
    return {
        clamp((0.213 + 0.787 * s) * r + (0.715 - 0.715 * s) * g + (0.072 - 0.072 * s) * b),
        clamp((0.213 - 0.213 * s) * r + (0.715 + 0.285 * s) * g + (0.072 - 0.072 * s) * b),
        clamp((0.213 - 0.213 * s) * r + (0.715 - 0.715 * s) * g + (0.072 + 0.928 * s) * b),
    }
end

-- The identity stroke's auto color: dark ink on the bright classes in Chromatic, else cream.
function Style.R1Ink(token, mode)
    local isSecret = rawget(_G, "issecretvalue")
    local R = Style.R1
    if mode == "chromatic" and not (isSecret and isSecret(token)) and R.darkInkClasses[token] then return R.darkInk end
    return R.cream
end

-- The V2 material's settings (plan "Settings"; Study 028's recipe where it governs) as data:
-- { name, group, default, spec }. spec
-- is a range { lo, hi }, a list of values, "color" or "switch". own names take the material's
-- prefix; the rest take the layer prefix (Style.MaterialProps). A default given as a function is
-- worked out when the settings are listed. The ghost's wait and style default to Daylight UI's
-- (colors.ghostDelay, colors.ghostDrain; owner, 2026-12-12), in PenUltimate UI's own keys. The fill
-- mode "value" is color by health, a flat curve color. source and custom are the health color
-- keys Porcelain shares: "custom" draws Chromatic from custom to custom2, anything else the class
-- pair. Damage flash (hit) and Healing flash (heal) are separate switches. A flash fades over its
-- own time in ms, by default the frozen flash's (Construct.FlashTime) on the 5 ms step. Sizes are
-- reference px (1.2 px a unit), scaled with the frame. The border and the bloom take the class pair's start ("class", "auto"), its end ("end") or their own color; the shadow's and
-- the bloom's softness is a Gaussian's sigma, their spread how far the housing grows first.
local R1, M, C = Style.R1, Style.M028, Style.COMIC
local UNIT_SHARE = { lo = 0, hi = 1 }
local G = Style.HEALTH_GRADIENT

local function fadeMs(decay)
    return function() return math.floor(ns.Construct.FlashTime(decay, R1.flash.threshold) * 1000 / 5 + 0.5) * 5 end
end

Style.MATERIAL_PROPS = {
    { "cut", "health", C.cut, { lo = 0, hi = 40 }, own = true },
    { "tail", "health", C.cut, { lo = 0, hi = 40 }, own = true },
    { "mode", "health", "solid", { "solid", "chromatic", "dark", "both", "value" }, own = true },
    { "source", "health", "class", { "class", "custom" }, own = true },
    { "custom", "health", M.classes.DRUID[1], "color", own = true },
    { "custom2", "health", M.classes.DRUID[2], "color", own = true },
    { "dark", "health", R1.dark, "color", own = true },
    { "both1", "health", R1.both[1], "color", own = true },
    { "both2", "health", R1.both[2], "color", own = true },
    { "bothAt", "health", R1.bothAt, UNIT_SHARE, own = true },
    { "low", "health", G[1], "color", own = true },
    { "mid", "health", G[2], "color", own = true },
    { "high", "health", G[3], "color", own = true },
    { "missing.color", "missing", C.well, "color" },
    { "missing.alpha", "missing", 1, UNIT_SHARE },
    { "ghost.on", "ghost", true, "switch" },
    { "ghost.color", "ghost", R1.ghost, "color" },
    { "ghost.alpha", "ghost", R1.ghostAlpha, UNIT_SHARE },
    { "ghost.delay", "ghost", Style.GHOST.delay, { lo = 0.2, hi = 3 } },
    { "ghost.style", "ghost", "drain", { "drain", "fade" } },
    { "glow.strength", "glow", 0, { lo = 0, hi = 100 } },
    { "glow.source", "glow", "auto", { "auto", "custom" } },
    { "glow.custom", "glow", M.classes.DRUID[2], "color" },
    { "bloom.alpha", "bloom", 0, UNIT_SHARE },
    { "bloom.softness", "bloom", M.bloom.sigma, { lo = 0, hi = 20 } },
    { "bloom.spread", "bloom", M.bloom.spread, { lo = 0, hi = 20 } },
    { "bloom.source", "bloom", "auto", { "auto", "custom", "end" } },
    { "bloom.custom", "bloom", M.classes.DRUID[1], "color" },
    { "bloom.saturation", "bloom", M.bloom.saturation, UNIT_SHARE },
    { "shadow.alpha", "shadow", 0, UNIT_SHARE },
    { "shadow.color", "shadow", M.shadow.color, "color" },
    { "shadow.softness", "shadow", M.shadow.sigma, { lo = 0, hi = 20 } },
    { "shadow.spread", "shadow", M.shadow.spread, { lo = 0, hi = 20 } },
    { "shadow.x", "shadow", 0, { lo = -100, hi = 100 } },
    { "shadow.y", "shadow", -M.shadow.y, { lo = -100, hi = 100 } },
    { "fill.texture", "texture", "Flat", "list" },
    { "texture.kind", "texture", "smooth", { "grain", "smooth" } },
    { "texture.grainAlpha", "texture", R1.grain.alpha, UNIT_SHARE },
    { "identity.kind", "identity", "none", { "underline", "spine", "none" } },
    { "identity.source", "identity", "auto", { "auto", "cream", "custom" } },
    { "identity.custom", "identity", R1.cream, "color" },
    { "identity.alpha", "identity", R1.identity.alpha, UNIT_SHARE },
    { "identity.weight", "identity", R1.identity.weight, { lo = 0, hi = 8 } },
    { "tone.source", "dots", "auto", { "auto", "custom" } },
    { "tone.custom", "dots", C.tone.dark, "color" },
    { "tone.alpha", "dots", C.tone.alpha, UNIT_SHARE },
    { "tone.pitch", "dots", C.tone.pitch, { lo = 3, hi = 14 } },
    { "fade.alpha", "dots", C.fade.alpha, UNIT_SHARE },
    { "fade.width", "dots", C.fade.width, { lo = 0, hi = 300 } },
    { "shine.color", "shine", C.shine.color, "color" },
    { "shine.alpha", "shine", C.shine.alpha, UNIT_SHARE },
    { "shine.size", "shine", C.shine.size, { lo = 0, hi = 12 } },
    { "shine.y", "shine", C.shine.y, { lo = 0, hi = 60 } },
    { "slant.color", "slant", C.ink, "color" },
    { "slant.alpha", "slant", 1, UNIT_SHARE },
    { "slant.size", "slant", C.slant.size, { lo = 0, hi = 8 } },
    { "keyline.color", "keyline", C.keyline.color, "color" },
    { "keyline.alpha", "keyline", 1, UNIT_SHARE },
    { "keyline.size", "keyline", C.keyline.size, { lo = 0, hi = 8 } },
    { "plate.color", "plate", C.plate.color, "color" },
    { "plate.alpha", "plate", 1, UNIT_SHARE },
    { "plate.x", "plate", C.plate.x, { lo = -20, hi = 20 } },
    { "plate.y", "plate", C.plate.y, { lo = -20, hi = 20 } },
    { "border.source", "border", "custom", { "class", "custom", "end" } },
    { "border.color", "border", C.ink, "color" },
    { "border.alpha", "border", M.border.alpha, UNIT_SHARE },
    { "border.size", "border", C.border, { lo = 0, hi = 8 } },
    { "border.damageFlash", "border", true, "switch" },
    { "border.hitColor", "border", R1.hit, "color" },
    { "border.hitSize", "border", C.border, { lo = 0, hi = 8 } },
    { "border.hitFade", "border", fadeMs(R1.flash.hit), { lo = 0, hi = 3000 } },
    { "border.healFlash", "border", true, "switch" },
    { "border.healColor", "border", R1.heal, "color" },
    { "border.healFade", "border", fadeMs(R1.flash.heal), { lo = 0, hi = 3000 } },
}

local PROP_OF = {}
for _, p in ipairs(Style.MATERIAL_PROPS) do PROP_OF[p[1]] = p end

-- Names a consumer may override besides the settings: the chassis in reference px.
local SIZE_OF = { width = C.width, height = C.height }

-- And inked (true): its border is an ink outline with every printed layer off too.
local LOOK_OF = { inked = true }

-- Fails on an override name the material does not have, so a typo is caught where it is made.
local function checkOver(over)
    for name in pairs(over or {}) do
        if not (PROP_OF[name] or SIZE_OF[name] or LOOK_OF[name]) then error("no material default named " .. tostring(name), 3) end
    end
end

-- The default of material setting name ("cut", "bloom.alpha", "width"...), over[name] first
-- when the consumer overrides it. A consumer's over table names only what differs.
function Style.MaterialDefault(name, over)
    if over and type(over[name]) ~= "nil" then return over[name] end
    if SIZE_OF[name] then return SIZE_OF[name] end
    local p = PROP_OF[name]
    if not p then return nil end
    local d = p[3]
    if type(d) == "function" then d = d() end
    return d
end

-- The material's settings as { key, group, default, spec }: own names under prefix ("health."
-- gives "health.cut"), the rest under layers ("" for the health bar gives "ghost.on"). over
-- (optional) replaces the defaults it names (Style.MaterialDefault).
function Style.MaterialProps(prefix, layers, over)
    checkOver(over)
    local out = {}
    for i, p in ipairs(Style.MATERIAL_PROPS) do
        out[i] = { key = (p.own and prefix or layers or "") .. p[1], group = p[2],
            default = Style.MaterialDefault(p[1], over), spec = p[4] }
    end
    return out
end

-- The printed layers' and outlines' settings as { name, group, default, spec }, for a consumer with
-- a settings list of its own (Style.PARTY_PROPS). over replaces the defaults it names.
local PRINT_GROUPS = { dots = true, shine = true, slant = true, keyline = true, plate = true }
function Style.PrintProps(over)
    checkOver(over)
    local out = {}
    for _, p in ipairs(Style.MATERIAL_PROPS) do
        if PRINT_GROUPS[p[2]] then out[#out + 1] = { p[1], p[2], Style.MaterialDefault(p[1], over), p[4] } end
    end
    return out
end

-- == The material's adapter: a store to Render.MaterialPaint's values ==
--
-- Any unit or bar draws the material from its own store through these. Style.MaterialRead reads
-- the settings; Style.MaterialValues resolves them with a pair resolver; Style.MaterialFrom does
-- both. A resolver is a function that returns { start, end } (Style.MaterialPair, or the caller's
-- own), or nil to fall back to the Dark color.

-- Each field of the read settings and the setting it reads. saturation, brightness and alpha
-- are the body's own keys, outside Style.MATERIAL_PROPS, and have no material default.
local FIELDS = {
    cut = "cut", tail = "tail", mode = "mode", source = "source", custom = "custom", custom2 = "custom2", dark = "dark",
    both1 = "both1", both2 = "both2", bothAt = "bothAt",
    saturation = "saturation", brightness = "brightness", alpha = "alpha",
    well = "missing.color", wellAlpha = "missing.alpha",
    ghostOn = "ghost.on", ghost = "ghost.color", ghostAlpha = "ghost.alpha", ghostDelay = "ghost.delay",
    ghostStyle = "ghost.style",
    glow = "glow.strength", glowSource = "glow.source", glowCustom = "glow.custom",
    bloomAlpha = "bloom.alpha", bloomSoftness = "bloom.softness", bloomSpread = "bloom.spread",
    bloomSource = "bloom.source", bloomCustom = "bloom.custom", bloomSaturation = "bloom.saturation",
    shadowAlpha = "shadow.alpha", shadowColor = "shadow.color", shadowSoftness = "shadow.softness",
    shadowSpread = "shadow.spread", shadowX = "shadow.x", shadowY = "shadow.y",
    fillTexture = "fill.texture", texture = "texture.kind", grain = "texture.grainAlpha",
    identity = "identity.kind", identitySource = "identity.source", identityCustom = "identity.custom",
    identityAlpha = "identity.alpha", identityWeight = "identity.weight",
    borderSource = "border.source", borderColor = "border.color", borderAlpha = "border.alpha",
    borderSize = "border.size",
    toneSource = "tone.source", toneCustom = "tone.custom", toneAlpha = "tone.alpha", tonePitch = "tone.pitch",
    fadeAlpha = "fade.alpha", fadeWidth = "fade.width",
    shineColor = "shine.color", shineAlpha = "shine.alpha", shineSize = "shine.size", shineY = "shine.y",
    slantColor = "slant.color", slantAlpha = "slant.alpha", slantSize = "slant.size",
    keylineColor = "keyline.color", keylineAlpha = "keyline.alpha", keylineSize = "keyline.size",
    plateColor = "plate.color", plateAlpha = "plate.alpha", plateX = "plate.x", plateY = "plate.y",
    damageFlash = "border.damageFlash", healFlash = "border.healFlash", hit = "border.hitColor", hitSize = "border.hitSize", hitFade = "border.hitFade",
    heal = "border.healColor", healFade = "border.healFade",
}
local OWN = { saturation = true, brightness = true, alpha = true }
for _, p in ipairs(Style.MATERIAL_PROPS) do if p.own then OWN[p[1]] = true end end

-- Each field's store key under a prefix and layers, joined once.
local KEYS = {}
local function keysOf(prefix, layers)
    local set = KEYS[prefix]
    if not set then
        set = {}
        KEYS[prefix] = set
    end
    local keys = set[layers]
    if not keys then
        keys = {}
        for field, name in pairs(FIELDS) do keys[field] = (OWN[name] and prefix or layers) .. name end
        set[layers] = keys
    end
    return keys
end

-- The material's settings from store st: own names under prefix, the rest under layers (as
-- Style.MaterialProps). A key the store does not hold takes its default, over's first. width and
-- height are the chassis in reference px. A secret value takes the default too: nothing that
-- draws the material compares it. The client's test is read once here: this runs on every held
-- frame of a material slider. A store that never changes in place (reads in its metatable, Raid.lua)
-- gives every caller the same settings, so nothing writes to them.
local secretTest = rawget(_G, "issecretvalue")
function Style.MaterialRead(st, prefix, layers, over)
    local mt = getmetatable(st)
    local reads = mt and mt.reads
    local held = reads and reads[prefix]
    if held and held.layers == layers and held.over == over then return held.s end
    checkOver(over)
    local s = {}
    for field, key in pairs(keysOf(prefix, layers or "")) do
        local v = st[key]
        if type(v) == "nil" or (secretTest and secretTest(v)) then v = Style.MaterialDefault(FIELDS[field], over) end
        s[field] = v
    end
    s.width, s.height = Style.MaterialDefault("width", over), Style.MaterialDefault("height", over)
    s.inked = over ~= nil and over.inked == true
    if reads then reads[prefix] = { layers = layers, over = over, s = s } end
    return s
end

-- The fill's two ends from settings s and resolver pair: the store's own pair (source "custom":
-- custom to custom2), else the resolver's, else Dark; each under the body's saturation and
-- brightness (Style.Adjust). Returns from, to.
function Style.MaterialEnds(s, pair)
    local p = s.source == "custom" and { s.custom, s.custom2 } or (pair and pair())
    if not p then p = { s.dark, s.dark } end
    local from = Style.Adjust(p[1], s.saturation, s.brightness)
    local to = p[2] == p[1] and from or Style.Adjust(p[2], s.saturation, s.brightness)
    return from, to
end

-- The dots' color over a fill of class token (nil for a unit with none): warm on a bright class,
-- else dark. Returns the color and alpha.
function Style.Tone(token, alpha)
    local T = Style.COMIC.tone
    local plain = type(token) == "string" and not (secretTest and secretTest(token))
    return plain and T.light[token] or T.dark, alpha
end

-- The printed layers and outlines from settings s for class token, as Render.MaterialPaint's comic.
function Style.ComicValues(s, token)
    local tone, alpha = s.toneCustom, s.toneAlpha
    if s.toneSource ~= "custom" then tone, alpha = Style.Tone(token, alpha) end
    return {
        inked = s.inked,
        tone = { color = tone, alpha = alpha, pitch = s.tonePitch }, fade = { alpha = s.fadeAlpha, width = s.fadeWidth },
        shine = { color = s.shineColor, alpha = s.shineAlpha, size = s.shineSize, y = s.shineY },
        slant = { color = s.slantColor, alpha = s.slantAlpha, size = s.slantSize },
        keyline = { color = s.keylineColor, alpha = s.keylineAlpha, size = s.keylineSize },
        plate = { color = s.plateColor, alpha = s.plateAlpha, x = s.plateX, y = -s.plateY },
    }
end

-- Render.MaterialPaint's values from settings s (Style.MaterialRead) and resolver pair. The fill
-- runs from the pair's start to its end ("solid": its start all over); fill "value" (by health) and a hidden unit (o.hidden)
-- draw Dark flat, and the caller paints a curve's color over it. A hidden class's color at both ends
-- brings every class's own pair (r.pairs), for the layers that show the right one. The border and the bloom take
-- the pair's start, or its end when their source is "end", unless set to their own color. The identity stroke's auto ink is dark on the
-- bright classes in Chromatic (o.token, a class token), else cream. o (optional): token, hidden,
-- and scale (px per reference px), w and h (the chassis in px; from width and height at scale
-- when left out). Without scale, w or h the paint measures the bar.
function Style.MaterialValues(s, pair, o)
    o = o or {}
    local R = Style.R1
    local from, to = Style.MaterialEnds(s, pair)
    local mode = s.mode
    local dark = Style.Adjust(s.dark, s.saturation, s.brightness)
    local r = { cut = s.cut, mode = mode, from = from, to = mode == "solid" and from or to, dark = dark,
        both = { Style.Adjust(s.both1, s.saturation, s.brightness), Style.Adjust(s.both2, s.saturation, s.brightness) },
        bothAt = s.bothAt, alpha = s.alpha, well = s.well, wellAlpha = s.wellAlpha, ghostOn = s.ghostOn,
        ghost = s.ghost, ghostAlpha = s.ghostAlpha, glow = s.glow,
        texture = s.fillTexture, grain = s.texture == "grain" and s.grain or 0 }
    local line = from
    if from.GetRGB then
        r.pairs = Style.ClassPairs(s.saturation, s.brightness)
        if (s.saturation or 1) == 1 and (s.brightness or 1) == 1 then line = Style.ClassStart(from) end
    end
    if o.hidden or mode == "value" then r.mode, r.flat = "flat", dark end
    if s.glowSource == "custom" then r.glowColor = s.glowCustom end
    r.bloom = { alpha = s.bloomAlpha, sigma = s.bloomSoftness, spread = s.bloomSpread, saturation = s.bloomSaturation,
        color = s.bloomSource == "custom" and s.bloomCustom or s.bloomSource == "end" and to or from }
    r.shadow = { alpha = s.shadowAlpha, sigma = s.shadowSoftness, spread = s.shadowSpread, x = s.shadowX, y = s.shadowY,
        color = s.shadowColor }
    local ink = s.identitySource == "custom" and s.identityCustom
        or s.identitySource == "cream" and R.cream or Style.R1Ink(not o.hidden and o.token or nil, mode)
    r.identity = { kind = s.identity, color = ink, alpha = s.identityAlpha, weight = s.identityWeight }
    r.border = { color = s.borderSource == "custom" and s.borderColor or s.borderSource == "end" and to or line,
        alpha = s.borderAlpha, size = s.borderSize }
    r.tail = { cut = s.tail, lean = "bottom" }
    r.comic = Style.ComicValues(s, not o.hidden and o.token or nil)
    if o.scale then r.scale = o.scale end
    r.w = o.w or (o.scale and math.floor(s.width * o.scale + 0.5)) or nil
    r.h = o.h or (o.scale and math.floor(s.height * o.scale + 0.5)) or nil
    return r
end

-- Whether settings s draw the flash of kind "hit" (Damage flash) or "heal" (Healing flash).
function Style.MaterialFlashOn(s, kind)
    if type(s) ~= "table" then return false end
    if kind == "hit" then return s.damageFlash == true end
    if kind == "heal" then return s.healFlash == true end
    return false
end

-- A flash of kind "hit" or "heal" from settings s, for Render.MaterialFlash: its color, its size
-- (a heal takes the border's rest size, as the frozen file draws it) and its fade in seconds.
function Style.MaterialFlashValues(s, kind)
    local ms = kind == "hit" and s.hitFade or s.healFade
    return { color = kind == "hit" and s.hit or s.heal, size = kind == "hit" and s.hitSize or s.borderSize,
        time = (type(ms) == "number" and ms or 0) / 1000 }
end

-- Render.MaterialPaint's values straight from store st (Style.MaterialRead, then
-- Style.MaterialValues). o.over overrides the consumer's defaults. Returns r and the settings.
function Style.MaterialFrom(st, prefix, layers, pair, o)
    o = o or {}
    local s = Style.MaterialRead(st, prefix, layers, o.over)
    return Style.MaterialValues(s, pair, o), s
end

-- == Study 030 power strip (01-contracts/phase-i-values.json power; AUTHORITY 030) ==
--
-- The power strip is the material's second consumer. Each look is data: the settings its preset
-- changes, applied as the consumer's overrides (Style.MaterialProps). Every look has the strip's
-- 5 px angle at its start, no vibrancy, identity stroke or flash, and a black shadow
-- blurred 3 px and moved 2 px down. width and height are the study's 162 by 14 strip. E is the
-- curated default. "end" puts the rim and the bloom in the resource's end color. D's glow is drawn
-- inside the strip in the source, so it is not the outer bloom here (docs/tasks/p1-power.yaml).
-- C is the comic strip and the default; its size is Study 068's.
Style.POWER_LOOKS = { "C", "E", "A", "B", "D" }
local NO_PRINT = { tail = 0, ["tone.alpha"] = 0, ["fade.alpha"] = 0, ["shine.alpha"] = 0, ["slant.alpha"] = 0,
    ["keyline.alpha"] = 0, ["plate.alpha"] = 0, mode = "chromatic" }
local POWER_BASE = {
    width = 162, height = 14, cut = 5, ["glow.strength"] = 0, ["glow.custom"] = M.resources.MANA[2],
    ["ghost.on"] = false, ["ghost.color"] = C.paper, ["ghost.alpha"] = 0.35, ["identity.kind"] = "none", ["border.damageFlash"] = false,
    ["border.healFlash"] = false, ["missing.color"] = M.well,
    ["border.color"] = Style.Hex("343e40"), ["bloom.source"] = "end", ["bloom.custom"] = M.resources.MANA[2],
    ["bloom.softness"] = 3, ["bloom.spread"] = 0, ["shadow.softness"] = 3, ["shadow.spread"] = 0, ["shadow.y"] = -2,
    ["texture.kind"] = "grain",
}
for name, v in pairs(NO_PRINT) do POWER_BASE[name] = v end
Style.POWER_LOOK = {
    C = { inked = true, width = 210, height = 13, cut = 4, tail = 4, mode = "solid", ["missing.color"] = C.well, ["border.source"] = "custom",
        ["border.color"] = C.ink, ["border.alpha"] = 1, ["border.size"] = 3, ["bloom.alpha"] = 0, ["shadow.alpha"] = 0,
        ["texture.kind"] = "smooth", ["tone.alpha"] = 0.4, ["tone.pitch"] = 5, ["ghost.alpha"] = 0.9 },
    E = { ["border.source"] = "end", ["border.alpha"] = 0.85, ["border.size"] = 1.25, ["bloom.alpha"] = 0.3,
        ["bloom.spread"] = 1, ["shadow.alpha"] = 0.65 },
    A = { ["missing.color"] = Style.Hex("090b0c"), ["border.source"] = "custom", ["border.alpha"] = 1,
        ["border.size"] = 1.15, ["bloom.alpha"] = 0, ["shadow.alpha"] = 0, ["texture.kind"] = "smooth" },
    B = { ["border.source"] = "end", ["border.alpha"] = 0.55, ["border.size"] = 1, ["bloom.alpha"] = 0,
        ["shadow.alpha"] = 0.55 },
    D = { ["border.source"] = "custom", ["border.alpha"] = 1, ["border.size"] = 1, ["bloom.alpha"] = 0,
        ["shadow.alpha"] = 0.65 },
}

local powerOver = {}

-- A power look's overrides (one of Style.POWER_LOOKS; anything else is C), for Style.MaterialRead,
-- Style.MaterialProps and Style.MaterialFrom.
function Style.PowerOver(look)
    look = Style.POWER_LOOK[look] and look or "C"
    local over = powerOver[look]
    if over then return over end
    over = {}
    for k, v in pairs(POWER_BASE) do over[k] = v end
    for k, v in pairs(Style.POWER_LOOK[look]) do over[k] = v end
    powerOver[look] = over
    return over
end

-- The default of material setting name under a power look.
function Style.PowerDefault(name, look)
    return Style.MaterialDefault(name, Style.PowerOver(look))
end

-- The strip's own pieces beyond the material, as { name, default, spec }, sizes in reference px.
-- A's bridge is a dark band over the strip's top from the angle to the end, with a light line on
-- the top edge. D's inset draws the fill from inset.y down inset.h; its inner glow blurs that
-- face inside the strip, and its lit edge runs along the face's top. "end" and "start" take the
-- fill's pair. Each look turns its own pieces on (Style.POWER_PIECE_LOOK).
local SHARE_SPEC = { lo = 0, hi = 1 }
Style.POWER_PIECES = {
    { "bridge.on", false, "switch" },
    { "bridge.color", Style.Hex("090b0c"), "color" },
    { "bridge.alpha", 1, SHARE_SPEC },
    { "bridge.size", 3, { lo = 0, hi = 8 } },
    { "bridge.light", { 1, 1, 1 }, "color" },
    { "bridge.lightAlpha", 0.16, SHARE_SPEC },
    { "bridge.lightSize", 1, { lo = 0, hi = 8 } },
    { "inset.on", false, "switch" },
    { "inset.y", 2, { lo = 0, hi = 14 } },
    { "inset.h", 10, { lo = 0, hi = 14 } },
    { "innerGlow.on", false, "switch" },
    { "innerGlow.alpha", 0.15, SHARE_SPEC },
    { "innerGlow.softness", 3, { lo = 0, hi = 10 } },
    { "innerGlow.source", "end", { "end", "start", "custom" } },
    { "innerGlow.custom", M.resources.MANA[2], "color" },
    { "litEdge.on", false, "switch" },
    { "litEdge.alpha", 1, SHARE_SPEC },
    { "litEdge.size", 1, { lo = 0, hi = 8 } },
    { "litEdge.source", "end", { "end", "start", "custom" } },
    { "litEdge.custom", M.resources.MANA[2], "color" },
}
Style.POWER_PIECE_LOOK = {
    A = { ["bridge.on"] = true },
    D = { ["inset.on"] = true, ["innerGlow.on"] = true, ["litEdge.on"] = true },
}

local PIECE_OF = {}
for _, p in ipairs(Style.POWER_PIECES) do PIECE_OF[p[1]] = p end

-- The default of the strip's piece name under a power look.
function Style.PowerPieceDefault(name, look)
    local over = Style.POWER_PIECE_LOOK[look]
    if over and type(over[name]) ~= "nil" then return over[name] end
    local p = PIECE_OF[name]
    return p and p[2]
end

-- Power signals (timing-power contract 4.5; ledger 1.9ay, 1.9az): the cost preview's band and
-- edge, the regeneration mark, and Daylight UI's regeneration timing (PowerBar.lua v2.8.2: the
-- five second rule and a tick's two seconds).
Style.POWER_SIGNALS = {
    costBand = Style.Hex("C4A071"), costBandAlpha = 0.34, costEdge = Style.Hex("D8AA70"), costEdgeAlpha = 0.90, costEdgeW = 2, costInset = 1,
    regen = Style.Hex("8B9FA3"), regenAlpha = 0.68, regenW = 2, regenInset = 2, fiveSecond = 5, tick = 2,
}

-- The player's cast bar and swing lanes (timing-power contract 4.2 to 4.4, 4.6; ledger 1.9at):
-- the empty track, the fill's opacity, the 1 px border, the attached tracer and head at full
-- strength and their weight in physical px, the detached signature's opacity, the cream text,
-- the middle stop's place, and the label and time sizes in reference px (G:113) with the
-- smallest bar that carries text.
Style.TIMING = {
    track = Style.Hex("0E0E0E"), trackAlpha = 0.80, fillAlpha = 0.90, border = Style.Hex("455155"), borderAlpha = 0.65,
    tracerAlpha = 0.8, headAlpha = 1, weight = 2, signatureAlpha = 0.96, split = 0.32, text = Style.PANEL.text,
    label = { cast = 12, swing = 10 }, time = { cast = 17, swing = 12 }, textMin = 9, inset = 7,
}

-- Daylight UI's cast and swing cues as data (ledger 1.9bq, Q-030): its colors where its own
-- rows are not read, the channel tick and wind-up line inks' opacity and widths, the instant
-- light, the out-of-range dim. Sources, Daylight UI v2.8.3: CastBar.lua CB.cfg (interrupted,
-- locked), CB.PlaceTicks, CB.LIGHT_W, CB.LIGHT_ALPHA; Swing.lua ST.QUEUED, ST.CLEAVE,
-- ST.OUT_OF_RANGE_TEXT, ST.OUT_OF_RANGE_ALPHA, ST.LINE_W, ST.LINE_ALPHA.
Style.TIMING_CUES = {
    interrupted = Style.Hex("852B26"), locked = Style.Hex("6B6B73"), queued = Style.Hex("DB7052"),
    cleave = Style.Hex("6BC780"), outOfRange = Style.Hex("FF5247"), outAlpha = 0.4,
    tickAlpha = 0.7, tickW = 2, lineAlpha = 0.85, lineW = 2, lightW = 68, lightAlpha = 0.75,
    value = Style.Hex("FFFFFF"), text = Style.Hex("F2EEE6"), warn = Style.Hex("F2B852"),
}

-- The swing timer's joined housing (Study 068: a gold line in an ink box; the off hand in paper).
-- Sizes are reference px: the hands' thickness, the split gap, the housing's inset round the lanes, the angle's largest cut and its share
-- of the housing's height, the perimeter and tick strokes, the seam, the text and its baseline
-- under the lanes, and the lane width under which the time drops below the label.
Style.SWING = {
    main = C.gold, off = C.paper, well = C.ink, seam = C.ink,
    tick = C.white, mainThickness = 3, offThickness = 3, share = 65, splitGap = 4, inset = 2,
    cut = 0, cutShare = 5 / 14, edgeSize = 1.25, edgeAlpha = 0.85, seamSize = 0, tickSize = 1.25, tickAlpha = 0.8,
    fillAlpha = 1, text = 9, textDrop = 10, narrow = 52, descent = 0.3,
}

-- The cast bar (Study 068; docs/tasks/p1-cast.yaml). Sizes are reference px. states:
-- each state's three fill colors at stops 0, stopAt and 1 from the fill's origin. rim: a state's
-- own border color where the study gives one, else the state's middle color. cut and tail: the
-- strip's two angles. lead: the glow on the fill's free end (Construct.LEAD) and the ink line along
-- its slanted end. dots: the print over the fill. burst: the spark on a running cast's end, size its star's width,
-- rate its drawings a second. It grows in over land seconds, past its size by pop; as the cast ends it goes over finish
-- seconds, growing by swell on a finished cast and by snuff on an interrupted one that does not shatter. shatter: an interrupt, its
-- times in seconds at speed 1 and its lengths in px at size 84. A slash of color slash sweeps over reach across and down, thick wide, by hit; all
-- is still until freeze; then the bar jolts by jolt px, the crack runs crack px back through the fill, the flash covers the
-- spark and the shards fly out and fall (px a second a second), gone by time. The bar stays hold seconds. A sample plays from replay. A shard
-- is its angle, speed, length, width, spin, where it starts and its drawing (Media.COMIC.shatter.shards). turn: the seconds a cast's end takes to change the bar's look. ticks: a channel's real ticks, inset
-- from the top and bottom. hatch: the protected cast's lines (Construct.HATCH). fault: the
-- interrupted line (M6 12 H192). text: the spell label's and the time's sizes, their baseline
-- below the strip's bottom and their inset from its ends, and the label's ink; the time takes
-- the state's third color. hold: how long a completed cast stays, as the interrupt hold.
Style.CAST = {
    states = {
        normal = { Style.Hex("ffcf49"), Style.Hex("ffcf49"), Style.Hex("ffcf49") },
        channel = { Style.Hex("7fdcf5"), Style.Hex("7fdcf5"), Style.Hex("7fdcf5") },
        protected = { Style.Hex("8b949c"), Style.Hex("8b949c"), Style.Hex("8b949c") },
        interrupted = { Style.Hex("8b2226"), Style.Hex("8b2226"), Style.Hex("8b2226") },
        completed = { Style.GOOD, Style.GOOD, Style.GOOD },
    },
    stopAt = 0.78,
    rim = { protected = Style.Hex("a9b4bd"), interrupted = Style.Hex("f79582") },
    well = C.well,
    border = { alpha = 1, size = 3.5, color = C.ink },
    bloom = { alpha = 0, sigma = 3, spread = 1 },
    shadow = { alpha = 0, sigma = 3, spread = 0, y = 2, color = Style.Hex("000000") },
    cut = 9, tail = 9,
    lead = { glow = 10, glowAlpha = 0, edge = 3, edgeAlpha = 1, color = C.ink },
    dots = { color = Style.Hex("962800"), alpha = 0.5, pitch = 5.5 },
    burst = { color = C.white, alpha = 1, size = 84, rate = 14, pop = 0.35, land = 0.18, swell = 0.9, finish = 0.2, snuff = -0.75 },
    shatter = { color = Style.Hex("e23430"), slash = C.white, alpha = 1, size = 84, speed = 1,
        hit = 0.05, freeze = 0.1, time = 0.62, hold = 0.95, replay = 0.22, jolt = { 9, 5 }, fall = 430,
        reach = { 30, 52 }, thick = 15, flash = { 85, 68 }, crack = 82,
        shards = {
            { -0.03, 265, 32, 10, 0.1, 8, 1 }, { 0.23, 249, 26, 12, -7.3, 6, 3 }, { 0.59, 353, 27, 7, 8.7, 10, 2 }, { 1.35, 285, 16, 7, 0.5, 4, 1 },
            { 1.49, 154, 13, 10, -1.1, 9, 4 }, { 2.11, 294, 23, 11, -0.8, 5, 1 }, { 2.81, 418, 30, 11, -3.3, 5, 3 }, { 2.81, 94, 29, 9, 6.2, 6, 2 },
            { 3.63, 366, 13, 8, 7.4, 7, 1 }, { 4.06, 209, 14, 11, 5.0, 5, 4 }, { 3.94, 186, 33, 12, -6.9, 5, 1 }, { 4.37, 90, 29, 8, 1.1, 7, 3 },
            { 4.84, 326, 15, 11, -6.9, 6, 2 }, { 5.27, 164, 33, 12, -3.5, 10, 1 }, { 5.69, 207, 30, 11, -7.2, 10, 4 },
        } },
    turn = 0.16,
    ticks = { color = Style.Hex("e1f6f7"), width = 1.5, alpha = 0.8, inset = 2 },
    hatch = { color = Style.Hex("d6dce0"), alpha = 0.45, pitch = 6 },
    fault = { color = Style.Hex("f79582"), alpha = 0, width = 2, inset = 6, bottom = 2 },
    text = { label = 15, time = 15, below = 14, inset = 14, ink = C.white },
    hold = 0.6,
}

-- One of Daylight UI's inks (API.Colors), else its value held in Style.TIMING_CUES.
function Style.CueInk(name)
    local fallback = { VALUE = "value", TEXT = "text", WARN = "warn" }
    return Style.InkOf(name) or Style.TIMING_CUES[fallback[name] or "value"]
end

-- Status groups (unit contract 4.8; ledger 1.9ay): the COMBAT and PvP countdown red, their
-- sizes in reference px, the COMBAT bar's width and the gaps (reference px). portrait holds the
-- icons' places on a portrait (Portrait.lua), as shares of its half side from its middle: the
-- crown up, the Zzz out and up, the PvP flag out and down, the level down. Its size holds each
-- icon's side as a share of the half side at Icon size iconSize, the combat mark at the Zzz's. These are the spots
-- and sizes Daylight UI's icons take on its ring (DaylightUI_UnitFrames/UnitFrames.lua
-- UF.LayoutStatus and UF.STATUS).
Style.STATUS = {
    pop = { leader = Style.COMIC.gold, pvp = Style.COMIC.paper, combat = Style.Hex("E76569"), rest = Style.Hex("8fc4ff") },
    red = Style.Hex("E76569"), combatSize = 12, combatBar = 2, combatGap = 4, countdownSize = 11, countdownGap = 3, gap = 2,
    portrait = { crown = 0.98, shoulder = 0.82, hip = 0.82, foot = 0.9, levelText = 0.38, levelMin = 8, iconSize = 20,
        size = { leader = 0.52, rest = 0.48, pvp = 0.66, combat = 0.48 } },
}

-- The player's aura icons in Daylight UI's look (owner 2026-12-10; ledger 1.9bh). Daylight
-- UI's values, held as data; source DaylightUI_UnitFrames/Auras.lua v2.8.2: Auras.ASPECT,
-- Auras.BORDER_PX, Auras.DEBUFF_BORDER, Auras.DISPEL_COLORS (Bleed; the other four come from
-- colors.dispel* first), Auras.TIME_COLOR (INK.VALUE), Auras.SWIPE_ALPHA, Auras.GAP, Auras.SHORT,
-- the icon crop (iconCoords), the inner shadow's black tint (Auras.InitButton) and the time and
-- count anchors; Style.lua v2.8.2 Style.BORDER and
-- Style.DURATION_STEPS.
Style.AURA = {
    aspect = 0.88, borderPx = 2, borderMax = 4, debuffBorder = { 0.6, 0.16, 0.18 }, border = { 0.024, 0.024, 0.027 },
    dispel = { Magic = { 0.25, 0.55, 0.95 }, Curse = { 0.62, 0.3, 0.9 }, Disease = { 0.7, 0.5, 0.18 },
        Poison = { 0.3, 0.7, 0.25 }, Bleed = { 0.78, 0.14, 0.14 } },
    time = { 1, 1, 1 }, swipe = { 0, 0, 0 }, shade = { 0, 0, 0 }, swipeAlpha = 0.6, gap = 3, short = 60, crop = 0.84, side = 0.08,
    countInset = 1, timeRise = 0.6, lineExtra = 4,
    -- The buff border glow's custom colors (Daylight UI v2.8.2 DB.lua General glowCustom,
    -- glowCustom2).
    glowCustom = { 0.184, 0.420, 1.000 }, glowCustom2 = { 1.000, 0.227, 0.549 },
    steps = {
        { threshold = 0, format = "" },
        { threshold = 0.001, format = "%ds" },
        { threshold = 59.0001, format = "%dm", div = 60 },
        { threshold = 3599.0001, format = "%dh", div = 3600 },
        { threshold = 86399.0001, format = "%dd", div = 86400 },
    },
}

-- Study 041-B R1 B Quiet Helpful, the Player and Target aura look (D11). Sizes are physical px.
-- An ordinary buff's rim is black ink; the client tints harmful and purgeable rims and the halo,
-- and owns those textures' alpha, so the rims take the dispel colors at full strength.
-- The shadow sits 1 px past each side and shadowPx lower. The time warms in its last warnAt s.
Style.AURA.quiet = {
    edge = Style.COMIC.ink, edgeAlpha = 1, rimAlpha = 1,
    halo = true, haloAlpha = 0.65, haloPx = 2, haloGap = 1,
    shadow = true, shadowColor = Style.Hex("090b0c"), shadowAlpha = 0.8, shadowPx = 2, shadowSide = 1,
    ink = Style.Hex("fff4df"), inkAlpha = 1, outline = "OUTLINE",
    expire = true, warn = Style.Hex("ffb777"), warnAt = 5,
}

-- Paper tags (Study 071 B), the comic look of every aura row. Sizes are shares of the icon's width, so they follow the icon:
-- line the ink's thickness, rim the colored or paper one inside it and count the stack plate's height. tag is the paper tag's height as a share of
-- the art's width inside them. font has small letters (Media.NAME): in the comic letters' capitals an "s" reads as a 5. The rest are shares of the piece they belong to: lean how far the tag's end leans, textSize the time's
-- size, countRoom the room round the stacks' digits, digits a digit's height as a share of its font's size, dots the printed dots under the ink, rise how far over its place an icon starts. ease is the time an icon takes to come in, in ms. dispel and none are a debuff's colors while the player's
-- Daylight UI colors are its own defaults.
Style.AURA.paper = {
    ink = Style.COMIC.ink, line = 0.045, rim = 0.07, tag = 0.5, color = Style.COMIC.paper, alpha = 1, text = Style.COMIC.ink,
    count = 0.46, countColor = Style.COMIC.gold, drain = Style.Hex("08090b"), drainAlpha = 0.74, ease = 180,
    font = "pinnoName", lean = 0.25, textSize = 0.94, countRoom = 0.12, digits = 0.715, dots = 0.26, rise = 0.34,
    none = Style.Hex("ff4b42"),
    dispel = { Magic = Style.Hex("4aa3ff"), Curse = Style.Hex("b06bff"), Poison = Style.Hex("45d06a"), Disease = Style.Hex("d99a4a"),
        Bleed = Style.Hex("ff4b42") },
}

-- Daylight UI's softening of a color by the player's General softness and brightness (its
-- Style.Soften, v2.8.2, as behavior): toward the color's own gray, then dimmed.
Style.SOFTEN = { softness = 0.15, brightness = 0.95 }
function Style.Softened(c, softness, brightness)
    local S = Style.SOFTEN
    local a = type(softness) == "number" and softness or S.softness
    local k = type(brightness) == "number" and brightness or S.brightness
    local gray = c[1] * 0.299 + c[2] * 0.587 + c[3] * 0.114
    return { (c[1] + (gray - c[1]) * a) * k, (c[2] + (gray - c[2]) * a) * k, (c[3] + (gray - c[3]) * a) * k }
end

-- The close X (Study 097, C): a light X on a tag in a window's top right corner, facing the gold title tag. Under the pointer the tag is gold
-- and the X ink, and a press pales the gold and draws the X smaller. high: the tag's height in UI units, wide its width in heights. share
-- and least: the most of a header it takes, and the px it takes of a low one all the same. line: its ink line's reference px. x, ink and
-- stroke: how far the X stands right of the tag's middle, its width and its strokes', as shares of the tag's height. brush: a stroke's
-- width at its top and foot, lean how far its ends lean, press what a press takes off the X. near: how far in from a window's corner, in
-- UI units, an X counts as the window's. plain: the least width of a window's own X in UI units, and the width of an X with no tag as a
-- share of Daylight UI's.
Style.CLOSE = { high = 24, wide = 1.5, share = 0.67, least = 18, line = 3, x = 0.1, ink = 0.47, stroke = 0.125, brush = { 1.25, 0.7 }, lean = 0.16,
    press = 0.16, near = 48, plain = { from = 11, wide = 0.85 } }

-- The close X's tag and X, heat (0 to 1) of the way to the pointer's colors and press to its pressed ones, and the color of an X with no tag.
function Style.CloseColors(heat, press)
    local C = Style.COMIC
    local lit = Style.InkOn({ C.gold }, { C.ink, 0 }, { C.white, 1 })
    return Style.Mix(Style.Mix(Style.SHEET.plate, C.gold, heat), C.button.mainLit, heat * press), Style.Mix(C.text, lit, heat), Style.Mix(C.text, C.gold, heat)
end

-- The reset mark's arrow at rest (settings contract 5.8, ledger 1.9ai). On hover it takes the
-- accent (Style.Accent), at once.
Style.RESET = { rest = Style.Hex("888888") }

-- Precision Line utility icons at rest (ledger 1.9ak). On hover they take the accent
-- (Style.Accent), as the close control does; no wash, border or glow.
Style.ICON = { rest = Style.Hex("e5d6b9") }

-- Chat's Architectural Tonal window (chat contract 4.1 to 4.4, C3-R2, ledger 1.9ab), chat only.
-- Its header band is the gameplay window's (Style.WindowTints; chat contract 8.6). The corners
-- and the separation take the player's accent, the tabs' and the typing field's highlight the
-- class color (D16), at these alphas. The field is Study 071's edit box, unseen at rest: fieldOn is its ground, field the whispers' Reply box's at rest, fieldLineActive,
-- fieldLineSize its line while typed in. fieldShade is the luminance of the class's shade in the ground (Style.Dusk),
-- fieldWash that shade's share of it.
Style.CHAT = {
    body = Style.Hex("121212"), border = Style.Hex("353535"), hover = Style.Hex("ffffff"),
    field = Style.Hex("0b0d0f"), fieldOn = Style.Hex("15161a"),
    hoverAlpha = 7 / 255, wash = 0.18, indicator = 0.75, secondary = 0.8,
    fieldLineActive = 1, fieldLineSize = 2, fieldWash = 1, fieldShade = 0.025,
    supportFull = 0.8,
}

-- The tag round the channel's name in the typing field (ChatField.lua): its lean as a share of its height, the room beside the name and
-- before the words in reference px, and its ink line in px. text: its dark letters. light: its letters on a color black cannot be read on,
-- off white because the field knows its own letters from the game's by their color, and the game's /say is white.
Style.CHAT_TAG = { lean = 0.28, pad = 5, gap = 6, inset = 4, text = Style.COMIC.ink, light = Style.Hex("f7f7f7"),
    lines = setmetatable({ ink = 2, white = 0, x = 0, y = 0, shadowAlpha = 0 }, { __index = Style.PLACARD }) }

-- The tag on the player's name in a chat line (ChatName.lua). lean, left, right: shares of its height, the last two the room beside the
-- name. line: its ink line, px. slack: how far, in letter heights, the name may measure off the place the game gives for it.
Style.CHAT_NAME = { lean = 0.12, left = 0.1, right = 0.15, line = 1, slack = 0.25 }

-- PenUltimate UI's own lines in the chat (Say.lua). kinds: the tag's color for each kind of line, and the word that says it where the chat has no
-- tags. from, to: the name's first and last letter there. text: the words. edge: the white
-- line round the tag, px. lean: the tag's, as a share of its height. pad: the room between its leaning ends and the name, px.
Style.SAY = { from = Style.Hex("ff5a4c"), to = Style.COMIC.gold, text = Style.COMIC.text, edge = 1, lean = 0.25, pad = 2 }
Style.SAY.kinds = {
    note = { color = Style.COMIC.gold }, warn = { color = Style.COMIC.gold, word = "Heads up!" },
    good = { color = Style.Hex("6fa8ff"), word = "Done!" }, bad = { color = Style.SAY.from, word = "Error!" },
    taint = { color = Style.SAY.from, word = "Taint!" },
}

-- The Settings Preview's sample chat line colors (guild, party, say).
Style.CHAT_SAMPLE = { guild = { 0.25, 1, 0.25 }, party = { 0.67, 0.67, 1 }, say = { 1, 1, 1 } }

-- A color setting with no value shows white in its swatch.
Style.SWATCH_FALLBACK = { 1, 1, 1 }

-- The alpha of chat's border from the Supporting and Overall roles. The contract draws it
-- opaque (U-E1); it takes Supporting as clamp(support / 0.8, 0, 1), as the Porcelain track does
-- (ledger 1.9y), so the curated 80% draws it opaque, times Overall.
function Style.ChatStructureAlpha(support, overall)
    local k = (support or Style.CHAT.supportFull) / Style.CHAT.supportFull
    if k < 0 then k = 0 elseif k > 1 then k = 1 end
    return k * (overall or 1)
end

-- The color context of chat's window and field: the panel context plus chat's own layers and
-- the header band's white tint by tint name. on: the field's ground while it is typed in (nil: chat's own).
function Style.ChatContext(accent, on)
    local C = Style.CHAT
    return Style.PanelContext({ chatBody = C.body, chatBorder = C.border, chatHover = C.hover,
        chatFieldOn = on or C.fieldOn, chatInk = Style.COMIC.ink, tintWhite = Style.TINT_WHITE }, accent)
end

-- A bar track's opacity. support is the Support role already times Overall (as the panel
-- options carry it), overall the Overall role. The Porcelain track takes Support as
-- clamp(support / 0.8, 0, 1), so the curated 80% draws it opaque (ledger 1.9y), times Overall.
-- Every other material's track draws at support x overall, as built.
function Style.TrackAlpha(material, support, overall)
    support, overall = support or 0.8, overall or 1
    if material ~= "Porcelain" then return support end
    if overall <= 0 then return 0 end
    local role = support / overall / Style.PORCELAIN.supportFull
    if role < 0 then role = 0 elseif role > 1 then role = 1 end
    return role * overall
end

-- A class token's color as { r, g, b }, or the neutral text color.
function Style.ClassColor(token)
    if token and API.ClassColor then
        local ok, r, g, b = ns.DUI.SafeReturn(API.ClassColor, token)
        if ok and type(r) == "number" then return { r, g, b } end
    end
    return Style.PANEL.text
end

-- One of Daylight UI's ink colors by name (API.Colors: VALUE, TEXT, LABEL, OFF, GOOD, WARN,
-- BAD) as { r, g, b }, or the 009 text color.
function Style.Ink(name)
    local colors = API.Colors and API.Colors()
    local c = type(colors) == "table" and colors[name]
    return type(c) == "table" and c or Style.PANEL.text
end

-- The same ink, or nil when Daylight UI does not give it (a caller with its own fallback).
function Style.InkOf(name)
    local colors = API.Colors and API.Colors()
    local c = type(colors) == "table" and colors[name]
    return type(c) == "table" and c or nil
end

-- 009-P window surface: the unlit base is baked in Media.SURFACE textures (colors from the
-- 009-P SVGs, tools/surface.py), drawn untinted.
Style.SURFACE_TINT = Style.Hex("ffffff")

-- Text in a class color: the class color lifted toward white, so it reads on dark panels.
-- The standard for every class-colored name or text (owner, 2026-12-04); bars keep
-- Style.ClassColor.
Style.NAME_LIFT = 0.35
function Style.ClassTextColor(token)
    local c, k = Style.ClassColor(token), Style.NAME_LIFT
    return { c[1] + (1 - c[1]) * k, c[2] + (1 - c[2]) * k, c[3] + (1 - c[3]) * k }
end

-- The accent of the settings window (D13) and of every highlight that sweeps in on activation
-- (D16) as { r, g, b }: the player's class color. Every such accent reads it here, so the accent
-- setting, when it comes, changes one place. Style.PANEL.accent when the class color cannot be read.
function Style.Accent()
    local r, g, b = Style.Color("class")
    local isSecret = rawget(_G, "issecretvalue")
    local function plain(v) return type(v) == "number" and not (isSecret and isSecret(v)) end
    if not (plain(r) and plain(g) and plain(b)) then return Style.PANEL.accent end
    return { r, g, b }
end

-- The accent as text on the dark panels: lifted toward white as class-colored text is
-- (Style.NAME_LIFT).
function Style.AccentInk()
    local c, k = Style.Accent(), Style.NAME_LIFT
    return { c[1] + (1 - c[1]) * k, c[2] + (1 - c[2]) * k, c[3] + (1 - c[3]) * k }
end

-- Text wrapped in the player's accent as a color escape (Style.AccentWords), for one key word in a line.
function Style.AccentText(text)
    local r, g, b = unpack(Style.AccentWords())
    local function hex(v) return math.floor(math.max(0, math.min(1, v or 1)) * 255 + 0.5) end
    return string.format("|cff%02x%02x%02x%s|r", hex(r), hex(g), hex(b), text)
end

-- A component's own color for the owner and OKLCH modes, by its role: health takes the
-- class color (class, a token, else the unit's), power the player's accent, anything else
-- the neutral.
function Style.ComponentColor(role, unit, class)
    if role == "health" then
        if class then return { API.ClassColor(class) } end
        return { Style.Color("class", unit) }
    end
    if role == "power" then return { Style.Color("accent") } end
    local n = Style.JUNCTION_NEUTRAL
    return { n[1], n[2], n[3] }
end

-- A junction draw item's color as r, g, b. ctx is the draw list: mode ("neutral",
-- "owner", "oklch" or "cream"), and roles, units, optional class tokens and optional
-- explicit colors ({ r, g, b }, winning over the role's) by component id. The item's tint names its pair,
-- color source first; t places it across the junction. In "owner" mode tint.to and tint.by take its color toward another of ctx.colors.
function Style.JunctionColor(item, ctx)
    local mode, tint = ctx and ctx.mode or "neutral", item.tint
    if mode == "cream" then
        local c = Style.JUNCTION_CREAM
        return c[1], c[2], c[3]
    end
    if mode ~= "owner" and mode ~= "oklch" or not tint then
        local n = Style.JUNCTION_NEUTRAL
        return n[1], n[2], n[3]
    end
    local roles, units, classes, own = ctx.roles or {}, ctx.units or {}, ctx.classes or {}, ctx.colors or {}
    local a = own[tint.a] or Style.ComponentColor(roles[tint.a], units[tint.a], classes[tint.a])
    if tint.to and mode == "owner" then a = Style.Toward(a, own[tint.to], tint.by) end
    if mode == "owner" or tint.b == nil or tint.b == tint.a then return Style.Channels(a) end
    local b = own[tint.b] or Style.ComponentColor(roles[tint.b], units[tint.b], classes[tint.b])
    local c = Style.MixOk(a, b, tint.t or 0.5)
    return c[1], c[2], c[3]
end

-- ====================================================================================
-- Text roles.

-- Typography roles (Study 013, approved 2026-12-04): the one role table, role to font key.
-- Media.FontFile resolves a key to its file, with the player's font settings, when
-- Render.Font sets it. Body text follows PenUltimate UI's General font (Asap Condensed 600 by default),
-- headings its General heading font (the General font until picked), numbers its General numbers font
-- (Asap Condensed 500; Media.GENERAL_DEFAULTS).
-- Defaults only; every component keeps its own font, size, outline and shadow settings.
-- Headings are uppercase as the reference; case stays the component's choice.
Style.TYPE = {
    heading = { font = "pinlineHeading", case = "upper" },
    body = { font = "pinlineGeneral" },
    numbers = { font = "pinlineNumbers" },
    title = { font = "pinlineDisplay", case = "natural", size = 19 },    -- on a title tag
}

-- The words in Daylight UI's windows (WindowText.lua; Study 071): each role's face (Media.WindowFile) and size in reference px. A
-- text with no role is "body" at the size Daylight UI gives it. foot: the words on a window's foot strip, in the font of the buttons beside
-- them; footCount: the talent points left before them. title: the name a recipe page is about; amount: a
-- standing, a rank or a count at a row's end; subject and standing: the same two on the pane beside a list.
Style.WINDOW_TEXT = {
    body = { face = "body" }, name = { face = "strong", size = 17 }, line = { face = "body", size = 15 },
    enchant = { face = "body", size = 14 }, stat = { face = "body", size = 16 }, value = { face = "numbers", size = 16 },
    level = { font = "pinlineDisplay", size = 16 }, foot = { font = "pinlineDisplay", size = 17 },
    footCount = { font = "pinlineDisplay", size = 24 }, tab = { font = "AsapCondensed700", size = 17 },
    title = { font = "pinlineDisplay", size = 22 }, amount = { font = "pinlineDisplay", size = 18 },
    subject = { font = "pinlineDisplay", size = 25 }, standing = { font = "pinlineDisplay", size = 19 },
}

-- The Character window's header (Study 071), in reference px: the strip's foot, the page's top, the middle its words stand on, the
-- first tab's least x, the level's plate to the first tab, tab to tab, and a picked tab's and a button's words' size.
Style.WINDOW_HEAD = { foot = 50, page = 54, mid = 27, tabs = 418, clear = 34, gap = 36, words = 17 }

-- The lines round the guild's message of the day, a paper strip under its header.
Style.WINDOW_PAPER = setmetatable({ ink = 3, white = 2, x = 0, y = 0, shadowAlpha = 0 }, { __index = Style.PLACARD })

-- A raised stat's color.
Style.RAISED = Style.GOOD

-- An item quality's color in the comic look, by quality. One not here keeps the game's.
Style.QUALITY = { [1] = Style.Hex("f5f3ea"), [2] = Style.GOOD, [3] = Style.Hex("6fb0ff"), [4] = Style.Hex("c79bff"),
    [5] = Style.Hex("ffb054") }

do
local GAME = { Style.Hex("ffffff"), Style.Hex("1eff00"), Style.Hex("0070dd"), Style.Hex("a335ee"), Style.Hex("ff8000") }

-- Color c in the comic look when it is the game's own color of a quality, else c: a player's own colors stay.
function Style.QualityInk(c)
    if type(c) ~= "table" then return c end
    for q, g in ipairs(GAME) do
        if math.abs(c[1] - g[1]) < 0.01 and math.abs(c[2] - g[2]) < 0.01 and math.abs(c[3] - g[3]) < 0.01 then return Style.QUALITY[q] end
    end
    return c
end

-- The same for the color codes in text s.
function Style.QualityCodes(s)
    return (s:gsub("|cff(%x%x)(%x%x)(%x%x)", function(r, g, b)
        local c = Style.QualityInk({ tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 })
        return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
    end))
end
end

-- The minimap's look (Study 035 C; Minimap.lua): the strip's well, the shadow under the map and
-- the strip, the strip's dividers, the slot text's cream, and its font role (the General font).
Style.MINIMAP = { mail = Style.COMIC.gold, well = Style.COMIC.panel, shadow = Style.COMIC.drop.color, divider = Style.COMIC.ink,
    text = Style.COMIC.text, font = Style.TYPE.body.font,
    still = Style.Hex("2b3326") }   -- the ground in the map's place in its settings preview

-- The standalone buff and debuff bars (Study 041-A B Semantic Housing; Buffs.lua): the hard drop
-- under each icon (1 px spread, 2 px down, physical px like Daylight UI's edge), the clock sweep,
-- the stacks' cream, and the text sizes in logical units: the 11 and 12 px references at
-- 1440p/0.64, 1.2 px per unit. The perimeter is Daylight UI's category or dispel color.
Style.BUFFS = { shadow = Style.Hex("030505"), shadowAlpha = 0.7, shadowSpread = 1, shadowDrop = 2,
    swipe = { 0, 0, 0 }, swipeAlpha = 0.44, shade = 0, stacks = Style.Hex("fff4df"),
    timeSize = 11 / 1.2, stacksSize = 12 / 1.2, font = Style.TYPE.numbers.font, outline = "OUTLINE" }

-- The totem timers (Study 042-B B Graphite Instrument; Totems.lua): the graphite perimeter, the
-- hard drop (#090b0c, 1 px spread, 2 px down), the element glow at 042-B's glow 20 (20% of 0.45),
-- and each element's pigment pair in the game's slot order: fire, earth, water, air. Sizes are
-- physical px, like Daylight UI's 2 px timer edge. native: the color Daylight UI gives that edge,
-- before its softness, for the Settings Preview.
Style.TOTEMS = { edge = Style.COMIC.ink, edgeSize = 2, shadow = Style.Hex("090b0c"), shadowAlpha = 1,
    shadowSpread = 1, shadowDrop = 2, pigmentSize = 3, glowAlpha = 0.09, glowSize = 2,
    elements = {
        { key = "fire", label = "Fire", lo = Style.Hex("ff8917"), hi = Style.Hex("d95800"), native = { 0.9, 0.35, 0.15 } },
        { key = "earth", label = "Earth", lo = Style.Hex("b6a179"), hi = Style.Hex("786849"), native = { 0.6, 0.45, 0.25 } },
        { key = "water", label = "Water", lo = Style.Hex("38bdf8"), hi = Style.Hex("0284c7"), native = { 0.2, 0.55, 0.95 } },
        { key = "air", label = "Air", lo = Style.Hex("b9d6ed"), hi = Style.Hex("638fb6"), native = { 0.7, 0.85, 0.95 } },
    } }
-- Bars stacked in one leaning shell (Study 102): lean, how far its ends lean, across over down, as the player frame's do; most, the widest
-- seam between two bars of one shell, in its ink border's sizes. Sizes are physical px.
Style.STACK = { lean = 0.45, most = 3 }

-- Daylight UI's druid form bars in that shell (DruidBars.lua): the well, one ink border and one white line round the rows, each row's fill its
-- resource's pair { start, end } with dots along its foot.
Style.DRUID = {
    well = Style.COMIC.well, wellAlpha = 1,
    edge = Style.COMIC.ink, edgeSize = 3, edgeAlpha = 1, lean = Style.STACK.lean,
    line = Style.COMIC.keyline.color, lineAlpha = 1, lineSize = 1,
    tone = Style.COMIC.tone.dark, toneAlpha = 0.45, tonePitch = Style.COMIC.tone.pitch,
    glowAlpha = 0, glowSpread = 1.5, glowSoft = 1,
    shadow = Style.Hex("090b0c"), shadowAlpha = 0, shadowSpread = 1.5, shadowDrop = 2, shadowSoft = 0.5,
    hatch = Style.Hex("ffffff"), hatchAlpha = 0,
    fillAlpha = 1,
    pairs = {
        mana = Style.COMIC.resources.MANA,
        rage = Style.COMIC.resources.RAGE,
        energy = Style.COMIC.resources.ENERGY,
    },
}

-- Daylight UI's personal display in the same shell (Personal.lua). Its health bar has the light line, the slash and the fading dots of a unit
-- frame's, its power bar the dots along its foot.
Style.PERSONAL = {
    well = Style.COMIC.well, wellAlpha = 1, edge = Style.COMIC.ink, edgeAlpha = 1, edgeSize = 2,
    line = Style.COMIC.keyline.color, lineAlpha = 1, lineSize = 1,
    tone = Style.COMIC.tone.dark, toneAlpha = 0.45, tonePitch = 4,
    shine = Style.COMIC.shine.color, shineAlpha = Style.COMIC.shine.alpha, shineSize = 1,
    slash = Style.COMIC.ink, slashAlpha = 1, slashSize = 1.5,
    fadeAlpha = Style.COMIC.fade.alpha, fadeWidth = 30,
}
-- Combo points (Study 042-B C Engraved Register; Combo.lua) on Daylight UI's own pips: a dark
-- housing per pip, a graphite edge, a hard drop, the fill as a track with a faint hatch and a
-- pigment stroke on each lit pip. The pigment is Daylight UI's combo color for each pip (pigment
-- here only when it cannot be read). The track fills the whole inside of the edge by default and
-- no number is drawn (owner, 2026-12-18: the study's 5/18 track and its number were unreadable),
-- so a lit pip is mostly pigment and an unlit one stays dark housing. Edge, glow and drop sizes
-- are physical px; track is a part of the pip's inside.
Style.COMBO = { pigment = Style.Hex("facc15"), housing = Style.COMIC.well, housingAlpha = 1, edge = Style.COMIC.ink, edgeAlpha = 1, edgeSize = 2,
    shadow = Style.Hex("090b0c"), shadowAlpha = 1, shadowSpread = 1, shadowDrop = 2,
    track = 1, trackAlpha = 1, hatch = { 1, 1, 1 }, hatchAlpha = 0, hatchPitch = 7,
    glowAlpha = 0.25, glowSize = 1 }

-- The same look on Daylight UI's nameplate row, with its own values sized for the small pip
-- (5 units, 6 or 7 px at 0.5333 and 0.64): a 1 px edge and a 1 px drop.
Style.COMBO_PLATE = { pigment = Style.COMBO.pigment, housing = Style.COMBO.housing, housingAlpha = 1,
    edge = Style.COMIC.ink, edgeAlpha = 1, edgeSize = 1,
    shadow = Style.COMBO.shadow, shadowAlpha = 0.9, shadowSpread = 0, shadowDrop = 1,
    track = 1, trackAlpha = 1, hatch = { 1, 1, 1 }, hatchAlpha = 0, hatchPitch = 5,
    glowAlpha = 0.25, glowSize = 1, width = 1, x = 0, y = 0 }

-- The fonts earlier builds filled into every store, by role. Layout.Migrate's step 8 lets a store
-- still holding one follow the General font; they never change when a default does.
Style.FILLED_FONTS = { body = "Pinline600", numbers = "Pinline450Tabular" }

-- Text shadow when a component turns it on: the same as Daylight UI's own TEXT_SHADOW, offset
-- in physical px.
Style.TEXT_SHADOW = { offset = 1, color = { 0, 0, 0, 0.6 } }

-- The unit texts' drop shadow (docs/tasks/text-shadow.yaml): black at 90%, 1 physical px right
-- and 1 down. Cream on the brightest class fills is near 1:1; this shadow's edge reads at 6.3:1
-- or more against every class pair's ends and 12:1 or more against the cream.
-- Each text keeps its own switch, color, opacity and offset (Style.TextShadowProps).
Style.UNIT_TEXT_SHADOW = { color = { 0, 0, 0 }, alpha = 0.9, x = 1, y = -1 }
Style.TEXT_SHADOW_OFFSET = { lo = -10, hi = 10 }

-- Class (dark) text (docs/tasks/text-classdark.yaml): the end color of the unit's fill, scaled
-- toward black by darkness. At 0.9 it reads at 4.5:1 or more against both ends of every class
-- and reaction pair that black can reach 4.5:1 on. On the well it reads near 1:1, so the text
-- splits at the fill edge and draws cream past it (Render.TextSplit, docs/tasks/text-split.yaml).
Style.TEXT_DARK = { darkness = 0.9, range = { lo = 0, hi = 1 } }

-- Color c scaled toward black by darkness (0 keeps it, 1 is black). nil for a missing color. A
-- hidden class's color cannot be scaled: a neutral gray is, so the ink reads on every class.
function Style.DarkInk(c, darkness)
    if type(c) ~= "table" then return nil end
    if c.GetRGB then c = Style.NPC_NEUTRAL end
    local d = type(darkness) == "number" and math.max(0, math.min(1, darkness)) or Style.TEXT_DARK.darkness
    local k = 1 - d
    return { c[1] * k, c[2] * k, c[3] * k }
end

-- The least contrast (WCAG) a text on a fill is drawn at where black or white can reach it.
Style.TEXT_READS = 4.5

-- The ink of a text over a stretch of ground whose colors there are grounds: first where it reads,
-- else second. Each { color, pole } moves toward its pole (0 black, 1 white) only as far as it must
-- to read on every one of grounds; where neither does, the one that stands out more is taken.
function Style.InkOn(grounds, first, second)
    local lo, hi = 2, 0
    for _, g in ipairs(grounds) do
        local l = Style.Light(g)
        lo, hi = math.min(lo, l), math.max(hi, l)
    end
    local function stands(ink)
        local l = Style.Light(ink)
        return math.min(math.max(l, lo) / math.min(l, lo), math.max(l, hi) / math.min(l, hi))
    end
    local best, most = nil, 0
    for _, c in ipairs({ first, second }) do
        local ink, pole = c[1], c[2]
        local at = { pole, pole, pole }
        local far = stands(at)
        if far >= Style.TEXT_READS then
            for i = 0, 10 do
                local k = i / 10
                at = { ink[1] + (pole - ink[1]) * k, ink[2] + (pole - ink[2]) * k, ink[3] + (pole - ink[3]) * k }
                if stands(at) >= Style.TEXT_READS then return at end
            end
        elseif far > most then
            best, most = at, far
        end
    end
    return best
end

-- The letters on a color c: ink, or white where black cannot be read on it.
function Style.Letters(c, white) return Style.InkOn({ c }, { Style.COMIC.ink, 0 }, { white or Style.COMIC.white, 1 }) end

-- Color c as letters on grounds: c itself where it reads on every one of them, else moved toward white, or toward black where white cannot
-- be read there, only as far as it must.
function Style.Readable(c, grounds) return Style.InkOn(grounds, { c, 1 }, { c, 0 }) end

-- text with each color code in it as Style.Readable has it.
function Style.ReadableCodes(text, grounds)
    return (text:gsub("|c[fF][fF](%x%x%x%x%x%x)", function(h) return "|cff" .. Style.ToHex(Style.Readable(Style.Hex(h), grounds)):sub(2):lower() end))
end

-- The colors behind the words in a header of color under: its title bar's and the bar's dots', or under itself without one.
function Style.HeaderGrounds(under)
    local bar = Style.TitleBar
    if not bar then return { under } end
    local ground = Style.Mix(under, bar.color, bar.alpha)
    return { ground, Style.Mix(ground, bar.dots.color, bar.alpha * bar.dots.alpha) }
end

-- The accent as words on PenUltimate UI's panels and their headers. Shared: don't change it. A window asks for it once a word, so it is worked out
-- again only for another accent or ground. r, g, b: the accent where the caller has it, so the class is not asked again.
do
local at, words = {}, nil
function Style.AccentWords(r, g, b)
    local ground, bar = Style.COMIC.panel, Style.TitleBar
    if not r then r, g, b = unpack(Style.Accent()) end
    if words and at.bar == bar and at[1] == r and at[2] == g and at[3] == b and at[4] == ground[1] and at[5] == ground[2] and at[6] == ground[3] then return words end
    at = { r, g, b, ground[1], ground[2], ground[3], bar = bar }
    words = Style.Readable({ r, g, b }, Style.HeaderGrounds(ground))
    return words
end
end

-- Dark letters in the speech bubbles' face are drawn twice (Render.TextColor): again beside px to the right, at share of their opacity. dark: the
-- most red, green or blue a dark color has.
Style.TAG_LETTERS = { dark = 0.06, beside = 1, share = 1 }

-- The default shadow color and opacity of a text: the unit texts' black for every source. A
-- split Class (dark) text casts it on both sides.
function Style.TextShadowColor()
    local c = Style.UNIT_TEXT_SHADOW.color
    return { c[1], c[2], c[3] }
end
function Style.TextShadowAlpha()
    return Style.UNIT_TEXT_SHADOW.alpha
end

-- A text's shadow settings under prefix (say "percent."), as { key, default, spec } rows:
-- the switch, the color, the opacity and the offsets in physical px (y up).
function Style.TextShadowProps(prefix, on)
    local S = Style.UNIT_TEXT_SHADOW
    return {
        { prefix .. "shadow", on ~= false, "switch" },
        { prefix .. "shadowColor", { S.color[1], S.color[2], S.color[3] }, "color" },
        { prefix .. "shadowAlpha", S.alpha, { lo = 0, hi = 1 } },
        { prefix .. "shadowX", S.x, Style.TEXT_SHADOW_OFFSET },
        { prefix .. "shadowY", S.y, Style.TEXT_SHADOW_OFFSET },
    }
end

-- Heading capitalization choices, { case, label }.
Style.CASES = { { "upper", "Uppercase" }, { "natural", "As written" } }

-- Outline choices for a component's text, { flags, label }.
Style.OUTLINES = { { "", "None" }, { "OUTLINE", "Outline" }, { "THICKOUTLINE", "Thick outline" } }

-- The curated colors a text element inherits by role name (settings contract 7.11.3).
Style.TEXT_ROLES = { text = Style.PANEL.text, dim = Style.PANEL.dim, accent = Style.PANEL.accent,
    muted = Style.READOUT.muted }

-- ====================================================================================
-- == Window rail (Studies 037 and 038; docs/tasks/p1-window-rail.yaml; D10) ==
--
-- A window drawn as a tab rail over a body, a gap between them, each with its own perimeter and
-- shadow (Panel.RailWindow). With no gap the two are one box, the border between them its divider.
-- Sizes are reference px. The perimeter is black ink by default, and the underline takes the class
-- pair's start. The shadow's y is up, as the housing's; with no softness it is flat. tab is the rail's height: 18 for chat. The meter's outlined body reads the
-- body, border and shadow values.

Style.WINDOW_RAIL = {
    rail = { color = Style.COMIC.panel, alpha = Style.COMIC.panelAlpha },
    body = { color = Style.COMIC.panel, alpha = Style.COMIC.panelAlpha },
    graphite = Style.Hex("343e40"),
    border = { size = Style.COMIC.border, alpha = 1, color = Style.COMIC.ink },
    shadow = { color = Style.COMIC.drop.color, alpha = Style.COMIC.drop.alpha, sigma = 0, spread = 0, x = Style.COMIC.drop.x,
        y = -Style.COMIC.drop.y },
    underline = { size = 1.25, alpha = 1, inset = 3, clear = 2 },
    gap = 0, pad = 6, tab = { chat = 30 }, textPx = 10,
}

-- The rail window's settings as data, { name, group, default, spec }, as Style.MATERIAL_PROPS.
-- Every layer has on, color, alpha and a size. Off, alpha 0 and size 0 draw nothing.
local WR = Style.WINDOW_RAIL
local SHARE = { lo = 0, hi = 1 }
local PIGMENTS = { "class", "graphite", "custom" }

Style.WINDOW_RAIL_PROPS = {
    { "tab", "rail", WR.tab.chat, { lo = 0, hi = 60 } },
    { "gap", "rail", WR.gap, { lo = 0, hi = 40 } },
    { "pad", "body", WR.pad, { lo = 0, hi = 40 } },
    { "rail.on", "rail", true, "switch" },
    { "rail.color", "rail", WR.rail.color, "color" },
    { "rail.alpha", "rail", WR.rail.alpha, SHARE },
    { "body.on", "body", true, "switch" },
    { "body.color", "body", WR.body.color, "color" },
    { "body.alpha", "body", WR.body.alpha, SHARE },
    { "border.on", "border", true, "switch" },
    { "border.source", "border", "custom", PIGMENTS },
    { "border.color", "border", WR.border.color, "color" },
    { "border.alpha", "border", WR.border.alpha, SHARE },
    { "border.size", "border", WR.border.size, { lo = 0, hi = 8 } },
    { "shadow.on", "shadow", true, "switch" },
    { "shadow.color", "shadow", WR.shadow.color, "color" },
    { "shadow.alpha", "shadow", WR.shadow.alpha, SHARE },
    { "shadow.softness", "shadow", WR.shadow.sigma, { lo = 0, hi = 20 } },
    { "shadow.spread", "shadow", WR.shadow.spread, { lo = 0, hi = 20 } },
    { "shadow.x", "shadow", WR.shadow.x, { lo = -100, hi = 100 } },
    { "shadow.y", "shadow", WR.shadow.y, { lo = -100, hi = 100 } },
    { "underline.on", "underline", true, "switch" },
    { "underline.source", "underline", "class", PIGMENTS },
    { "underline.color", "underline", WR.graphite, "color" },
    { "underline.alpha", "underline", WR.underline.alpha, SHARE },
    { "underline.size", "underline", WR.underline.size, { lo = 0, hi = 8 } },
    { "underline.inset", "underline", WR.underline.inset, { lo = 0, hi = 40 } },
    { "underline.clear", "underline", WR.underline.clear, { lo = 0, hi = 20 } },
}

local RAIL_PROP = {}
for _, p in ipairs(Style.WINDOW_RAIL_PROPS) do RAIL_PROP[p[1]] = p end

-- The pigment for source "class" (the class pair's start), "graphite" or "custom" (color). A
-- class with no approved pair, or a secret one, takes Graphite.
function Style.RailPigment(source, color, class)
    if source == "custom" then return color or WR.graphite end
    if source == "class" then
        local pair = Style.MaterialPair("class", class)
        if pair then return pair[1] end
    end
    return WR.graphite
end

-- The values Panel.RailPaint draws from: settings st (flat, by prop name; nil reads as the
-- default), over (a consumer's own defaults, such as { tab = 20 } for the meter) and the class
-- token for the class pigment. A layer that is off comes back at alpha 0.
function Style.WindowRailValues(st, class, over)
    st, over = st or {}, over or {}
    for name in pairs(over) do
        if RAIL_PROP[name] == nil then error("no window rail setting named " .. tostring(name), 2) end
    end
    local function get(name)
        if RAIL_PROP[name] == nil then error("no window rail setting named " .. tostring(name), 3) end
        local v = st[name]
        if type(v) == "nil" then v = over[name] end
        if type(v) == "nil" then v = RAIL_PROP[name][3] end
        return v
    end
    local function on(layer, alpha) return get(layer .. ".on") and alpha or 0 end
    local pigment = Style.RailPigment(get("border.source"), get("border.color"), class)
    return {
        tab = get("tab"), gap = get("gap"), pad = get("pad"),
        rail = { color = get("rail.color"), alpha = on("rail", get("rail.alpha")) },
        body = { color = get("body.color"), alpha = on("body", get("body.alpha")) },
        border = { color = pigment, alpha = on("border", get("border.alpha")), size = get("border.size") },
        shadow = { color = get("shadow.color"), alpha = on("shadow", get("shadow.alpha")), sigma = get("shadow.softness"),
            spread = get("shadow.spread"), x = get("shadow.x"), y = get("shadow.y") },
        underline = { color = Style.RailPigment(get("underline.source"), get("underline.color"), class),
            alpha = on("underline", get("underline.alpha")), size = get("underline.size"),
            inset = get("underline.inset"), clear = get("underline.clear") },
    }
end

-- == Identity rail (Study 030 G R1; docs/tasks/p1-player-rail.yaml) ==
--
-- The level and name rail over a unit's body, in reference px. The housing has a height, a
-- cut (the bevel), a well, a class border and a same-path glow: a stroke size px wide blurred
-- by sigma, drawn outside the outline as the material's bloom is. The divider is a vertical
-- line at x, from top to bottom px below the rail's top. Texts sit x px from the rail's square
-- end with their baseline base px above its bottom. The name's box ends pad px before the bevel
-- and is at most max px wide. ink is the name's Solid default. font is both texts' face: Asap
-- Condensed 700, the specimen's weight (owner, 2026-12-13: "Use the Asap Condensed 700").
Style.IDENTITY_RAIL = {
    height = 25, cut = 8, out = 6, lift = 3,
    well = { color = Style.COMIC.paper, alpha = 1 }, box = { color = Style.COMIC.gold, alpha = 1 },
    border = { size = 2.5, alpha = 1, color = Style.COMIC.ink },
    glow = { alpha = 0, sigma = 3, size = 3 },
    divider = { color = Style.COMIC.ink, alpha = 1, size = 0, x = 32, top = 0, bottom = 25 },
    level = { x = 9, base = 7, size = 15 },
    name = { x = 40, base = 7, size = 17, pad = 12, max = 220 },
    ink = Style.Hex("08090a"),
    font = "AsapCondensed700",
}

-- The rail's settings as data, { name, group, default, spec }, as Style.WINDOW_RAIL_PROPS. A
-- consumer registers each under its own prefix. Every layer and text has on, color, opacity and
-- a size. Off, opacity 0 and size 0 draw nothing. Sizes are reference px.
local IR = Style.IDENTITY_RAIL
local INKS = { "neutral", "custom", "class" }

Style.IDENTITY_RAIL_PROPS = {
    { "on", "rail", true, "switch" },
    { "flip", "rail", true, "switch" },
    { "height", "rail", IR.height, { lo = 0, hi = 60 } },
    { "cut", "rail", IR.cut, { lo = 0, hi = 30 } },
    { "maxWidth", "rail", IR.name.max, { lo = 0, hi = 600 } },
    { "well.on", "railWell", true, "switch" },
    { "well.color", "railWell", IR.well.color, "color" },
    { "well.alpha", "railWell", IR.well.alpha, SHARE },
    { "box.on", "railWell", true, "switch" },
    { "box.color", "railWell", IR.box.color, "color" },
    { "box.alpha", "railWell", IR.box.alpha, SHARE },
    { "border.on", "railBorder", true, "switch" },
    { "border.source", "railBorder", "custom", { "class", "custom" } },
    { "border.color", "railBorder", IR.border.color, "color" },
    { "border.alpha", "railBorder", IR.border.alpha, SHARE },
    { "border.size", "railBorder", IR.border.size, { lo = 0, hi = 8 } },
    { "glow.on", "railGlow", true, "switch" },
    { "glow.source", "railGlow", "class", { "class", "custom" } },
    { "glow.color", "railGlow", WR.graphite, "color" },
    { "glow.alpha", "railGlow", IR.glow.alpha, SHARE },
    { "glow.size", "railGlow", IR.glow.size, { lo = 0, hi = 20 } },
    { "glow.softness", "railGlow", IR.glow.sigma, { lo = 0, hi = 20 } },
    { "divider.on", "railDivider", true, "switch" },
    { "divider.color", "railDivider", IR.divider.color, "color" },
    { "divider.alpha", "railDivider", IR.divider.alpha, SHARE },
    { "divider.size", "railDivider", IR.divider.size, { lo = 0, hi = 8 } },
}
for _, t in ipairs({ "level", "name" }) do
    local g = t == "level" and "railLevel" or "railName"
    for _, p in ipairs({
        { "on", true, "switch" }, { "font", IR.font, "list" }, { "size", IR[t].size, { lo = 0, hi = 60 } },
        { "outline", "", { "", "OUTLINE", "THICKOUTLINE" } }, { "shadow", false, "switch" }, { "alpha", 1, SHARE },
        { "source", "neutral", INKS }, { "custom", IR.ink, "color" },
        { "from", Style.M028.classes.DRUID[1], "color" }, { "to", Style.M028.classes.DRUID[2], "color" },
    }) do
        Style.IDENTITY_RAIL_PROPS[#Style.IDENTITY_RAIL_PROPS + 1] = { t .. "." .. p[1], g, p[2], p[3] }
    end
end

local IR_PROP = {}
for _, p in ipairs(Style.IDENTITY_RAIL_PROPS) do IR_PROP[p[1]] = p end

-- The pigment for source "class" (the class pair's start, else the class color) or "custom". class
-- is a token, or a hidden class's color itself.
function Style.IdentityRailPigment(source, color, class)
    if source == "custom" then return color or WR.graphite end
    if Style.Whole(class) then return Style.ClassStart(class) end
    local pair = Style.MaterialPair("class", class)
    if pair then return pair[1] end
    local isSecret = rawget(_G, "issecretvalue")
    if type(class) == "string" and not (isSecret and isSecret(class)) then return Style.ClassColor(class) end
    return WR.graphite
end

-- The rail's own values from settings st under prefix (nil reads as the default) and the class
-- token: on, flip, height, cut, maxWidth, the housing as Render.HousingPaint takes it, and the
-- divider. A layer that is off comes back at alpha 0.
function Style.IdentityRailValues(st, prefix, class)
    st, prefix = st or {}, prefix or ""
    local function get(name)
        local p = IR_PROP[name]
        if p == nil then error("no identity rail setting named " .. tostring(name), 2) end
        local v = st[prefix .. name]
        if type(v) == "nil" then v = p[3] end
        return v
    end
    local function on(layer, alpha) return get(layer .. ".on") and alpha or 0 end
    local size = get("glow.size")
    return {
        on = get("on"), flip = get("flip"), height = get("height"), cut = get("cut"), maxWidth = get("maxWidth"),
        housing = {
            cut = get("cut"),
            well = { color = get("well.color"), alpha = on("well", get("well.alpha")) },
            border = { color = Style.IdentityRailPigment(get("border.source"), get("border.color"), class),
                alpha = on("border", get("border.alpha")), size = get("border.size") },
            glow = { color = Style.IdentityRailPigment(get("glow.source"), get("glow.color"), class),
                alpha = size > 0 and on("glow", get("glow.alpha")) or 0, sigma = get("glow.softness"), spread = size / 2 },
        },
        box = { color = get("box.color"), alpha = on("box", get("box.alpha")) },
        divider = { color = get("divider.color"), alpha = on("divider", get("divider.alpha")), size = get("divider.size") },
    }
end

-- == Party frames (Study 068's small frames; docs/contracts/party.md) ==
--
-- Reference px at 1.2 px a unit. body: the housing, its ends slanted by min(bevel, h / 2). rail: the
-- name tag on the body's top line, the level in its box. strip: the power strip gap px under the
-- body. percent: the health text. aggro: the body's outline moved offset px out, stroked size px.
-- spacing: the clearance from one member's power strip to the next member's tag, also used for the
-- cast strip.
Style.PARTY = {
    body = { w = 290, h = 40, bevel = 19 },
    rim = { size = 2.5, alpha = 1, color = Style.COMIC.ink },
    underline = { color = Style.Hex("e5d6b9"), alpha = 0, size = 1.25, bottom = 2 },
    bloom = { alpha = 0, sigma = 3, spread = 1 },
    shadow = { color = Style.Hex("000000"), alpha = 0, sigma = 3, y = 2 },
    grain = 0,
    stripe = { color = Style.Hex("ffffff"), pitch = 7 },
    well = Style.COMIC.well,
    rail = { h = 22, cut = 8, rim = 2, minW = 78, inset = 0, well = Style.COMIC.paper, box = Style.COMIC.gold,
        level = { x = 9, base = 6, size = 14 }, divider = { x = 32, top = 0, bottom = 22, size = 0, color = Style.COMIC.ink },
        name = { x = 40, base = 6, size = 15.5, pad = 9 }, ink = Style.IDENTITY_RAIL.ink },
    strip = { gap = 5, h = 8, rim = 2, rimAlpha = 1, well = Style.COMIC.well, lane = 19 },
    -- The cast at strip scale.
    cast = { h = 10, gap = 4, text = 12, cut = 2, tail = 1.5, line = 1, glow = 5, softness = 1, burst = 30 },
    percent = { size = 23, x = 0, base = 0.75, ink = Style.COMIC.white },
    state = { size = 20, fillAlpha = 0.22 },
    aggro = { offset = 4.5, size = 2.5, color = Style.Hex("f15b54") },
    -- The two side rows use Daylight's icons. Their optional wells start clear.
    -- On one line the debuffs come first and the buffs start join past the last of them.
    buff = { size = 24, count = 4 },
    debuff = { size = 32, count = 3 },
    join = 13,
    private = { size = 14, count = 2, gap = 6, spacing = 3 },
    cc = { size = 21.6 },
    -- On the body's outer line, which it covers; the aggro stroke runs outside it.
    mark = { size = 2.5, offset = 1.9 },
    dispel = { x = 3, y = 4, size = 8, rim = 1, ink = Style.Hex("151719"),
        types = { "Magic", "Curse", "Disease", "Poison", "Bleed", "Enrage", "None" },
        colors = { Magic = Style.Hex("72b6ff"), Curse = Style.AURA.dispel.Curse, Disease = Style.AURA.dispel.Disease,
            Poison = Style.AURA.dispel.Poison, Bleed = Style.AURA.dispel.Bleed, Enrage = Style.Hex("ff983e"),
            None = Style.AURA.debuffBorder } },
    spacing = 20,
    font = "AsapCondensed700",
}

-- The Party's settings as data, { name, group, default, spec }, as Style.IDENTITY_RAIL_PROPS.
-- Sizes are reference px. The cast uses the timing factory's properties in Party.lua.
local PA = Style.PARTY
Style.PARTY_PROPS = {
    { "width", "size", PA.body.w, { lo = 120, hi = 400 } },
    { "height", "size", PA.body.h, { lo = 16, hi = 60 } },
    { "bevel", "size", PA.body.bevel, { lo = 0, hi = 30 } },
    { "lean", "size", "bottom", { "top", "bottom" } },
    { "fillFrom", "fill", "left", { "right", "left" } },
    { "railHeight", "size", PA.rail.h, { lo = 10, hi = 30 } },
    { "stripHeight", "size", PA.strip.h, { lo = 2, hi = 16 } },
    { "stripGap", "size", PA.strip.gap, { lo = 0, hi = 24 } },
    { "spacing", "size", PA.spacing, { lo = 0, hi = 60 } },
    { "cast.height", "cast", PA.cast.h, { lo = 5, hi = 36 } },
    { "cast.gap", "cast", PA.cast.gap, { lo = 0, hi = 24 } },
    { "fill.source", "fill", "class", { "class", "custom" } },
    { "fill.from", "fill", Style.M028.classes.DRUID[1], "color" },
    { "fill.to", "fill", Style.M028.classes.DRUID[2], "color" },
    { "fill.alpha", "fill", 1, SHARE },
    { "fill.texture", "fill", "Flat", "list" },
    { "fill.grain", "fill", PA.grain, SHARE },
    { "stripe.color", "fill", PA.stripe.color, "color" },
    { "stripe.pitch", "fill", PA.stripe.pitch, { lo = 2, hi = 24 } },
    { "well.color", "well", PA.well, "color" },
    { "well.alpha", "well", 1, SHARE },
    { "rim.source", "rim", "custom", { "class", "custom" } },
    { "rim.color", "rim", Style.COMIC.ink, "color" },
    { "rim.alpha", "rim", PA.rim.alpha, SHARE },
    { "rim.size", "rim", PA.rim.size, { lo = 0, hi = 8 } },
    { "underline.color", "underline", PA.underline.color, "color" },
    { "underline.alpha", "underline", PA.underline.alpha, SHARE },
    { "underline.size", "underline", PA.underline.size, { lo = 0, hi = 6 } },
    { "bloom.source", "bloom", "class", { "class", "custom" } },
    { "bloom.color", "bloom", WR.graphite, "color" },
    { "bloom.alpha", "bloom", PA.bloom.alpha, SHARE },
    { "bloom.softness", "bloom", PA.bloom.sigma, { lo = 0, hi = 12 } },
    { "bloom.spread", "bloom", PA.bloom.spread, { lo = 0, hi = 8 } },
    { "shadow.color", "shadow", PA.shadow.color, "color" },
    { "shadow.alpha", "shadow", PA.shadow.alpha, SHARE },
    { "shadow.softness", "shadow", PA.shadow.sigma, { lo = 0, hi = 12 } },
    { "shadow.y", "shadow", PA.shadow.y, { lo = -8, hi = 8 } },
    { "rail.well.color", "rail", PA.rail.well, "color" },
    { "rail.well.alpha", "rail", 1, SHARE },
    { "rail.box.color", "rail", PA.rail.box, "color" },
    { "rail.box.alpha", "rail", 1, SHARE },
    { "rail.rim.source", "rail", "custom", { "class", "custom" } },
    { "rail.rim.color", "rail", Style.COMIC.ink, "color" },
    { "rail.rim.alpha", "rail", 1, SHARE },
    { "rail.rim.size", "rail", PA.rail.rim, { lo = 0, hi = 6 } },
    { "rail.level.on", "railText", true, "switch" },
    { "rail.level.size", "railText", PA.rail.level.size, { lo = 6, hi = 32 } },
    { "rail.level.color", "railText", PA.rail.ink, "color" },
    { "rail.level.alpha", "railText", 1, SHARE },
    { "rail.divider.color", "railText", PA.rail.divider.color, "color" },
    { "rail.divider.alpha", "railText", 1, SHARE },
    { "rail.divider.size", "railText", PA.rail.divider.size, { lo = 0, hi = 4 } },
    { "rail.name.size", "railText", PA.rail.name.size, { lo = 6, hi = 32 } },
    { "rail.name.color", "railText", PA.rail.ink, "color" },
    { "rail.name.alpha", "railText", 1, SHARE },
    { "percent.on", "percent", true, "switch" },
    { "percent.size", "percent", PA.percent.size, { lo = 6, hi = 32 } },
    { "percent.color", "percent", PA.percent.ink, "color" },
    { "percent.alpha", "percent", 1, SHARE },
    { "percent.x", "percent", PA.percent.x, { lo = 0, hi = 60 } },
    { "percent.y", "percent", 0, { lo = -20, hi = 20 } },
    { "state.color", "state", PA.percent.ink, "color" },
    { "state.alpha", "state", 1, SHARE },
    { "state.size", "state", PA.state.size, { lo = 6, hi = 30 } },
    { "state.fillAlpha", "state", PA.state.fillAlpha, SHARE },
    { "strip.source", "strip", "custom", { "resource", "custom" } },
    { "strip.color", "strip", Style.COMIC.ink, "color" },
    { "strip.alpha", "strip", PA.strip.rimAlpha, SHARE },
    { "strip.size", "strip", PA.strip.rim, { lo = 0, hi = 4 } },
    { "strip.fill.source", "strip", "resource", { "resource", "custom" } },
    { "strip.fill.from", "strip", Style.COMIC.resources.MANA[1], "color" },
    { "strip.fill.to", "strip", Style.COMIC.resources.MANA[2], "color" },
    { "strip.fill.alpha", "strip", 1, SHARE },
    { "strip.fill.texture", "strip", "Flat", "list" },
    { "strip.well.color", "strip", PA.strip.well, "color" },
    { "strip.well.alpha", "strip", 1, SHARE },
    { "aggro.color", "aggro", PA.aggro.color, "color" },
    { "aggro.alpha", "aggro", 1, SHARE },
    { "aggro.size", "aggro", PA.aggro.size, { lo = 0, hi = 8 } },
    { "aggro.offset", "aggro", PA.aggro.offset, { lo = 0, hi = 10 } },
    { "private.count", "auras", PA.private.count, { lo = 0, hi = 4 } },
    { "private.size", "auras", PA.private.size, { lo = 10, hi = 32 } },
    { "private.side", "auras", "debuff", { "debuff", "left", "right" } },
    { "private.grow", "auras", "right", { "left", "right" } },
    { "private.gap", "auras", PA.private.gap, { lo = 0, hi = 60 } },
    { "private.spacing", "auras", PA.private.spacing, { lo = 0, hi = 20 } },
    { "private.alpha", "auras", 1, SHARE },
    { "private.color", "auras", PA.well, "color" },
    { "private.wellAlpha", "auras", 0, SHARE },
    { "private.sampleColor", "auras", Style.TINT_WHITE, "color" },
    { "dispel.size", "dispel", PA.dispel.size, { lo = 3, hi = 14 } },
    { "dispel.alpha", "dispel", 1, SHARE },
    { "dispelRim.color", "dispel", PA.dispel.ink, "color" },
    { "dispelRim.alpha", "dispel", 1, SHARE },
    { "dispelRim.size", "dispel", PA.dispel.rim, { lo = 0, hi = 3 } },
    { "dispelTint.on", "dispel", false, "switch" },
    { "dispelTint.color", "dispel", PA.dispel.colors.Magic, "color" },
    { "dispelTint.alpha", "dispel", 0.18, SHARE },
    { "dispelTint.size", "dispel", PA.body.h, { lo = 1, hi = 60 } },
}
for _, p in ipairs(Style.PrintProps((function()
    local over = Style.ComicSmall(PA.body.h)
    over.cut, over.tail, over["border.size"] = nil, nil, nil
    return over
end)())) do table.insert(Style.PARTY_PROPS, p) end
for _, key in ipairs(PA.dispel.types) do
    table.insert(Style.PARTY_PROPS, { "dispel." .. key, "dispel", PA.dispel.colors[key], "color" })
end
for _, p in ipairs(Style.TextShadowProps("percent.", false)) do
    table.insert(Style.PARTY_PROPS, { p[1], "percent", p[2], p[3] })
end

-- A member text's color source and Class (dark) darkness (docs/tasks/text-classdark.yaml).
-- "custom" draws its color, the default.
function Style.MemberTextProps(text, group)
    return { { text .. ".source", group, "custom", { "classdark", "custom" } },
        { text .. ".dark", group, Style.TEXT_DARK.darkness, Style.TEXT_DARK.range } }
end
for _, p in ipairs(Style.MemberTextProps("percent", "percent")) do table.insert(Style.PARTY_PROPS, p) end

-- The computed defaults of a member text (Style.MemberTextProps) for a follow table's computed:
-- its shadow's color and opacity default to the black shadow (Style.TextShadowColor).
function Style.MemberTextFollow(computed, text)
    computed[text .. ".shadowColor"] = function() return Style.TextShadowColor() end
    computed[text .. ".shadowAlpha"] = function() return Style.TextShadowAlpha() end
end
for _, kind in ipairs({ "buff", "debuff", "private" }) do
    local anchor = kind == "private" and "name" or "tile"
    table.insert(Style.PARTY_PROPS, { kind .. ".anchor", "auras", anchor, { "tile", "name" } })
    table.insert(Style.PARTY_PROPS, { kind .. ".x", "auras", 0, { lo = -400, hi = 400 } })
    table.insert(Style.PARTY_PROPS, { kind .. ".y", "auras", 0, { lo = -120, hi = 120 } })
end
for _, kind in ipairs({ "buff", "debuff" }) do
    local function row(key, default, spec)
        table.insert(Style.PARTY_PROPS, { kind .. "." .. key, "auras", default, spec })
    end
    row("count", PA[kind].count, { lo = 0, hi = 10 })
    row("size", PA[kind].size, { lo = 10, hi = 64 })
    row("grow", "right", { "left", "right" })
    row("side", "right", { "left", "right" })
    row("gap", 8, { lo = 0, hi = 60 })
    row("alpha", 1, SHARE)
    row("color", PA.well, "color")
    row("wellAlpha", 0, SHARE)
end

-- What each row shows (GroupHeader.Which): "daylight" follows Daylight UI's setting for the frame, "groups" your debuffs, the ones
-- you can dispel and the rest, each up to the count. Then the crowd control icon in the middle, off as Daylight UI's party has it,
-- and the outline of the member you target, past the aggro stroke. Its switch and color are Daylight UI's (GroupTarget.lua).
for _, p in ipairs({
    { "buff.filter", "auras", "daylight", { "daylight", "heals", "mine", "all" } },
    { "debuff.filter", "auras", "groups", { "groups", "daylight", "all", "dispel", "raid" } },
    { "debuff.timer", "auras", true, "switch" },
    { "auras.join", "auras", "line", { "line", "stack" } },
    { "cc.count", "auras", 0, { lo = 0, hi = 4 } },
    { "cc.size", "auras", PA.cc.size, { lo = 10, hi = 48 } },
    { "cc.grow", "auras", "right", { "left", "right" } },
    { "cc.x", "auras", 0, { lo = -400, hi = 400 } },
    { "cc.y", "auras", 0, { lo = -120, hi = 120 } },
    { "cc.alpha", "auras", 1, SHARE },
    { "cc.timer", "auras", true, "switch" },
    { "cc.swipe", "auras", false, "switch" },
    { "mark.alpha", "mark", 1, SHARE },
    { "mark.size", "mark", PA.mark.size, { lo = 0, hi = 8 } },
    { "mark.offset", "mark", PA.mark.offset, { lo = -8, hi = 14 } },
}) do
    table.insert(Style.PARTY_PROPS, p)
end

-- Study 041-C B Quiet Helpful on the Party and Raid aura icons (docs/tasks/p2-group-auras.yaml),
-- the study's restIcon at border 2, in reference px. Ordinary helpful icons take a black ink
-- outline as black as every other; a debuff keeps the client's dispel edge. A backing under the icon, a drop shadow and
-- cream ink. Text sizes are Daylight UI's own AuraRow sizes (Auras.TIME_SIZE, COUNT_SIZE). The
-- ink's font follows the General font and its outline follows Daylight UI's until the player picks one.
Style.GROUP_AURA = {
    edge = { color = Style.COMIC.ink, alpha = 1, size = 2 },
    back = { color = Style.Hex("151719"), alpha = 1, size = 0 },
    shadow = { color = Style.Hex("090b0c"), alpha = 0.8, spread = 1, drop = 2 },
    ink = { color = Style.Hex("fff4df"), alpha = 1, buffTime = 9, debuffTime = 12, count = 10,
        font = "pinlineGeneral", outline = "general" },
}
local GA = Style.GROUP_AURA
local TEXT_SIZE = { lo = 4, hi = 40 }
local PAPER = Style.AURA.paper
for _, p in ipairs({
    { "auraLook.on", true, "switch" },
    { "auraLook.style", "paper", { "paper", "quiet" } },
    { "auraPaper.ink", PAPER.ink, "color" },
    { "auraPaper.line", PAPER.line, { lo = 0, hi = 0.15 } },
    { "auraPaper.rim", PAPER.rim, { lo = 0, hi = 0.2 } },
    { "auraPaper.color", PAPER.color, "color" },
    { "auraPaper.alpha", PAPER.alpha, SHARE },
    { "auraPaper.tag", PAPER.tag, { lo = 0.2, hi = 1 } },
    { "auraPaper.text", PAPER.text, "color" },
    { "auraPaper.countColor", PAPER.countColor, "color" },
    { "auraPaper.count", PAPER.count, { lo = 0, hi = 1 } },
    { "auraPaper.drain", PAPER.drain, "color" },
    { "auraPaper.drainAlpha", PAPER.drainAlpha, SHARE },
    { "auraPaper.ease", PAPER.ease, { lo = 0, hi = 600 } },
    { "auraEdge.color", GA.edge.color, "color" },
    { "auraEdge.alpha", GA.edge.alpha, SHARE },
    { "auraEdge.size", GA.edge.size, { lo = 0, hi = 4 } },
    { "auraBack.color", GA.back.color, "color" },
    { "auraBack.alpha", GA.back.alpha, SHARE },
    { "auraBack.size", GA.back.size, { lo = 0, hi = 4 } },
    { "auraShadow.color", GA.shadow.color, "color" },
    { "auraShadow.alpha", GA.shadow.alpha, SHARE },
    { "auraShadow.size", GA.shadow.spread, { lo = 0, hi = 4 } },
    { "auraShadow.drop", GA.shadow.drop, { lo = 0, hi = 6 } },
    { "auraInk.color", GA.ink.color, "color" },
    { "auraInk.alpha", GA.ink.alpha, SHARE },
    { "auraInk.buffTime", GA.ink.buffTime, TEXT_SIZE },
    { "auraInk.debuffTime", GA.ink.debuffTime, TEXT_SIZE },
    { "auraInk.count", GA.ink.count, TEXT_SIZE },
    { "auraInk.font", GA.ink.font, "list" },
    { "auraInk.outline", GA.ink.outline, { "general", "", "OUTLINE", "THICKOUTLINE" } },
}) do
    table.insert(Style.PARTY_PROPS, { p[1], "auraLook", p[2], p[3] })
end

-- == Secondary frames (Study 068's small frames; docs/tasks/p2-secondary.yaml) ==
--
-- Reference px. Each is the comic look at its small size (Style.ComicSmall). rail: the name tag, h
-- tall and fitted to the name, at least minW wide; the name x px in, its baseline base px over the
-- tag's bottom, pad px before its cut. value: the percent, inset px from the right end, its baseline
-- at fraction of the height, share of the height in size up to size px. name: the pet's name inside
-- the body. power and cast: the lanes under the body, gap px apart. hatch: diagonal lines over the
-- fill, off.
Style.SECONDARY = {
    hatch = { color = Style.Hex("ffffff"), alpha = 0, pitch = 7 },
    rail = { h = 17, cut = 6, rim = 2, minW = 40, x = 7, base = 4.5, pad = 7, size = 12, ink = Style.IDENTITY_RAIL.ink },
    value = { inset = 11, fraction = 0.75, size = 18, share = 0.62 },
    name = { inset = 14, fraction = 0.71, size = 14, share = 0.5 },
    power = { gap = 4, h = 6, rim = 2 },
    cast = { gap = 4, h = 17, text = 11, burst = 56 },
    -- The tag's texts.
    font = "AsapCondensed700",
    -- The focus's aggro stroke outside the body (the group's stroke): red on aggro, the timing
    -- cues' warn gold when close to pulling. warnPct is Daylight UI's Threat.WARN_PCT.
    aggro = { offset = 2.5, size = 2, color = Style.PARTY.aggro.color, warn = Style.TIMING_CUES.warn, warnPct = 80 },
}

-- The Target's signals (docs/tasks/target-extras.yaml), sizes in reference px. aggro: the focus's stroke, heavier, in a
-- red and an orange apart from a hostile body's coral, a boss's salmon and an elite's gold. tag: the threat percent's
-- housing, gap from the body. dots: the shade over what damage over time still takes, the line at its end, the skull once
-- that kills (size 0 fits its place: fit of the portrait's side, else free) and gap past the body.
Style.TARGET_SIGNALS = {
    aggro = { offset = 3, size = 2.5, color = Style.Hex("ff1f2d"), warn = Style.Hex("ff8a1e") },
    tag = { well = Style.M028.well, wellAlpha = 1, border = Style.Hex("536167"), borderAlpha = 1, borderSize = 1.5, gap = 10,
        fit = 0.62, least = 8 },
    dots = { color = { 0, 0, 0 }, alpha = 0.45, edge = { color = { 0, 0, 0 }, alpha = 0.55, size = 2 },
        skull = { color = Style.Hex("f0453f"), fit = 0.55, free = 30, least = 14, gap = 6 } },
}

-- The class portraits (Study 058-C-R2, the owner's selection JSON; docs/tasks/p3-portraits.yaml),
-- in reference px. A square of art in a housing: the well under the art, the edge stroke centered
-- on the outline. The bevel cuts two opposite corners, cut px (at most a quarter of the side).
-- A round one (Study 068's party badge) is a circle, and like a square one has an outer line, keyline, around its
-- edge. The edge's pigments: black ink, the unit's class (or reaction) color, graphite or ivory.
-- tagGap is the Player's and the Target's gap, clear of the name tag's end, which runs past the body.
-- riders: how many levels over a portrait on a layer of its own the icons and the level on it stand.
-- faceCrop trims the game's 2D face to its icon area, as Daylight UI crops its faces
-- (DaylightUI/Style.lua:141 ICON_CROP, UnitFrames.lua:3597 UF.FaceCoords).
Style.PORTRAIT = {
    collection = "Figure", shape = "round", cut = 5, cutShare = 0.25,
    size = 40, gap = 4, tagGap = 12, alpha = 1, riders = 4,
    party = { size = 66, gap = 9, alpha = 1 },
    tint = Style.TINT_WHITE,
    housing = { color = Style.Hex("1a2022"), alpha = 0.85 },
    edge = { size = 3, alpha = 1, ink = Style.COMIC.ink, graphite = Style.Hex("3b454a"), ivory = Style.Hex("efe1c2") },
    keyline = { color = Style.COMIC.keyline.color, alpha = 1, size = 1.5 },
    faceCrop = { 0.08, 0.92, 0.08, 0.92 },
}

-- A hunter pet's mood beside the pet (docs/tasks/p2-secondary.yaml), where Daylight UI's pet
-- frame shows it: a cut-out face (Media.ICONS) in the mood's color (Study
-- 072's red, gold and green), size px, gap px left of
-- the body. 042-A draws no mood; these are PenUltimate UI's.
Style.PET_HAPPINESS = { MOODS = { "unhappy", "content", "happy" }, size = 26, gap = 4,
    colors = { Style.Hex("f0453f"), Style.Hex("ffcf49"), Style.GOOD } }

-- The percent's size in px for a body h px tall (s42tile's fs).
function Style.SecondaryValueSize(h)
    local V = Style.SECONDARY.value
    return math.min(V.size, h * V.share)
end

-- == Raid frames (Study 068's raid tiles) ==
--
-- Reference px. tile: the whole tile, the power strip inside its foot; bevel: its ends' slant, at
-- most half the height. name and percent: baselines from the body's top, as fractions of the
-- body with a floor; single: the baseline's share of the body when one line shows. print: the
-- printed layers' own defaults. dispel: the room R2's square takes at the top left, which the name clears.
Style.RAID = {
    tile = { w = 104, h = 36, bevel = 6 },
    strip = { h = 4, well = Style.COMIC.well },
    rim = { size = 2.5, alpha = 1 },
    underline = { color = Style.Hex("e5d6b9"), alpha = 0, size = 1, bottom = 1.5 },
    bloom = { alpha = 0, sigma = 2, spread = 1 },
    shadow = { color = Style.Hex("000000"), alpha = 0, sigma = 2, y = 1 },
    stripe = { color = Style.Hex("ffffff"), pitch = 7, alpha = 0 },
    print = { ["tone.pitch"] = 5, ["tone.alpha"] = 0.42, ["fade.width"] = 42, ["fade.alpha"] = 0.8, ["shine.alpha"] = 0,
        ["shine.y"] = 2, ["shine.size"] = 1.5, ["slant.size"] = 1.5, ["keyline.size"] = 0, ["plate.alpha"] = 0 },
    well = Style.COMIC.well,
    name = { size = 13, base = 0.39, floor = 12, single = 0.62, ink = Style.COMIC.text },
    percent = { size = 14.5, base = 4, single = 0.64, ink = Style.COMIC.white },
    dispel = { x = 4, y = 4, size = 7 },
    spacing = 6, groupSpacing = 6, groups = 8, perGroup = 5,
    font = "AsapCondensed700",
}

-- The Raid's settings as data, { name, group, default, spec }, as Style.PARTY_PROPS.
local RA = Style.RAID
Style.RAID_PROPS = {
    { "sortBy", "order", "index", { "index", "role", "name" } },
    { "groups", "order", RA.groups, { lo = 1, hi = 8 } },
    { "direction", "order", "columns", { "columns", "rows" } },
    { "growV", "order", "down", { "down", "up" } },
    { "growH", "order", "right", { "right", "left" } },
    { "width", "size", RA.tile.w, { lo = 40, hi = 160 } },
    { "height", "size", RA.tile.h, { lo = 14, hi = 60 } },
    { "bevel", "size", RA.tile.bevel, { lo = 0, hi = 12 } },
    { "lean", "size", "bottom", { "top", "bottom" } },
    { "fillFrom", "fill", "left", { "right", "left" } },
    { "stripHeight", "size", RA.strip.h, { lo = 0, hi = 10 } },
    { "spacing", "size", RA.spacing, { lo = 0, hi = 30 } },
    { "groupSpacing", "size", RA.groupSpacing, { lo = 0, hi = 60 } },
    { "fill.source", "fill", "class", { "class", "custom" } },
    { "fill.from", "fill", Style.M028.classes.DRUID[1], "color" },
    { "fill.to", "fill", Style.M028.classes.DRUID[2], "color" },
    { "fill.alpha", "fill", 1, SHARE },
    { "fill.texture", "fill", "Flat", "list" },
    { "fill.grain", "fill", RA.stripe.alpha, SHARE },
    { "stripe.color", "fill", RA.stripe.color, "color" },
    { "stripe.pitch", "fill", RA.stripe.pitch, { lo = 2, hi = 24 } },
    { "well.color", "well", RA.well, "color" },
    { "well.alpha", "well", 1, SHARE },
    { "rim.source", "rim", "custom", { "class", "custom" } },
    { "rim.color", "rim", Style.COMIC.ink, "color" },
    { "rim.alpha", "rim", RA.rim.alpha, SHARE },
    { "rim.size", "rim", RA.rim.size, { lo = 0, hi = 8 } },
    { "underline.color", "underline", RA.underline.color, "color" },
    { "underline.alpha", "underline", RA.underline.alpha, SHARE },
    { "underline.size", "underline", RA.underline.size, { lo = 0, hi = 4 } },
    { "bloom.source", "bloom", "class", { "class", "custom" } },
    { "bloom.color", "bloom", WR.graphite, "color" },
    { "bloom.alpha", "bloom", RA.bloom.alpha, SHARE },
    { "bloom.softness", "bloom", RA.bloom.sigma, { lo = 0, hi = 8 } },
    { "bloom.spread", "bloom", RA.bloom.spread, { lo = 0, hi = 6 } },
    { "shadow.color", "shadow", RA.shadow.color, "color" },
    { "shadow.alpha", "shadow", RA.shadow.alpha, SHARE },
    { "shadow.softness", "shadow", RA.shadow.sigma, { lo = 0, hi = 8 } },
    { "shadow.y", "shadow", RA.shadow.y, { lo = -6, hi = 6 } },
    { "name.on", "name", true, "switch" },
    { "name.color", "name", RA.name.ink, "color" },
    { "name.alpha", "name", 1, SHARE },
    { "name.size", "name", RA.name.size, { lo = 6, hi = 32 } },
    { "percent.on", "percent", true, "switch" },
    { "percent.color", "percent", RA.percent.ink, "color" },
    { "percent.alpha", "percent", 1, SHARE },
    { "percent.size", "percent", RA.percent.size, { lo = 6, hi = 32 } },
    { "text.outline", "name", true, "switch" },
    { "strip.fill.source", "strip", "resource", { "resource", "custom" } },
    { "strip.fill.from", "strip", Style.COMIC.resources.MANA[1], "color" },
    { "strip.fill.to", "strip", Style.COMIC.resources.MANA[2], "color" },
    { "strip.fill.alpha", "strip", 1, SHARE },
    { "strip.fill.texture", "strip", "Flat", "list" },
    { "strip.well.color", "strip", RA.strip.well, "color" },
    { "strip.well.alpha", "strip", 1, SHARE },
}

-- R2: the state word, aggro, aura rows, private anchors and the dispel cue take Party's rows
-- with the raid's own defaults. 032 A strokes aggro 3 px inside the tile (a negative offset
-- moves it in) and puts a 5 px square with a .7 px dark rim at x 3, y 3. One private slot sits
-- centered on the tile, as Daylight UI's raid places its boss debuff.
--
-- Two debuffs and one crowd control icon show, at Daylight UI's sizes, with no time. Daylight UI's
-- debuffs stand in the bottom right corner, where the percent is on this tile: the first stands
-- just past the widest percent, the second beside it. The buff
-- row starts off and shows every buff.
local INSIDE = { "tile", "center", "corner" }
RA.r2 = {
    ["debuff.count"] = { 2 }, ["debuff.size"] = { 14.4 }, ["debuff.anchor"] = { "corner", INSIDE }, ["debuff.x"] = { -20.5 },
    ["debuff.filter"] = { "daylight" }, ["debuff.timer"] = { false }, ["buff.filter"] = { "all" },
    ["cc.count"] = { 1 }, ["cc.size"] = { 19.2 }, ["cc.timer"] = { false },
    ["mark.size"] = { 1.75 }, ["mark.offset"] = { 2 },
    ["state.color"] = { RA.percent.ink }, ["state.size"] = { RA.percent.size },
    ["aggro.size"] = { 3 }, ["aggro.offset"] = { -1.5, { lo = -8, hi = 10 } },
    ["buff.count"] = { 0 }, ["buff.size"] = { 12 }, ["auras.join"] = { "stack" },
    ["buff.gap"] = { 2 }, ["debuff.gap"] = { 2 },
    ["buff.anchor"] = { "tile", INSIDE },
    ["private.anchor"] = { "center", { "center", "tile" } }, ["private.count"] = { 1 },
    ["dispel.size"] = { RA.dispel.size }, ["dispelRim.color"] = { Style.Hex("101416") },
    ["dispelRim.size"] = { 0.75 }, ["dispelTint.size"] = { RA.tile.h - RA.strip.h },
}
for _, text in ipairs({ "name", "percent" }) do
    for _, p in ipairs(Style.TextShadowProps(text .. ".", false)) do
        table.insert(Style.RAID_PROPS, { p[1], text, p[2], p[3] })
    end
    for _, p in ipairs(Style.MemberTextProps(text, text)) do table.insert(Style.RAID_PROPS, p) end
end
local FROM_PARTY = { state = true, aggro = true, auras = true, auraLook = true, dispel = true, mark = true }
for _, p in ipairs(Style.PARTY_PROPS) do
    if FROM_PARTY[p[2]] then
        local o = RA.r2[p[1]] or {}
        local default = o[1]
        if default == nil then default = p[3] end
        table.insert(Style.RAID_PROPS, { p[1], p[2], default, o[2] or p[4] })
    end
end
for _, p in ipairs(Style.PrintProps(RA.print)) do table.insert(Style.RAID_PROPS, p) end

-- == Enemy nameplates (Study 040-A C and D, 040-R2 I Split Identity; docs/tasks/p2-plates.yaml) ==
--
-- Reference px on the study's 170 x 16 body, scaled by the plate's own body height. The body is a
-- comic look at its small size (Style.ComicSmall): a slanted dark well, a face in the unit's class or
-- reaction color with the printed layers over it, and an ink outline, the targeted plate's with the
-- white line round it (target). D keeps the face to the bottom track on an unselected plate. The
-- rail is the name tag: a level box and a paper slab with ink text. The bloom's own color is
-- Daylight UI's target glow color, for a bloom that stands in for it.
Style.PLATES = {
    body = 16, comic = Style.ComicSmall(16),
    -- The room over a plate when the game stacks them.
    stackGap = 2,
    -- The glow of a threat, past the plate's outer line.
    threatGlow = { alpha = 0.9, sigma = 4, spread = 1 },
    -- The cast bar: the room between its slant and a text, how far up the slant a text's corner lies (a share), and the burst's
    -- size in heights of the bar.
    cast = { pad = 3, corner = 0.85, burst = 1.8 },
    -- The lost health's dots reach as far over the bar as the target frame's do, in as many rows.
    fade = { width = 48, rows = 4 },
    target = { keylineAlpha = 1, ghostAlpha = 1, ghostColor = Style.Hex("ffd500"), questSource = "custom", questColor = Style.Hex("6fd2c8") },
    well = { color = Style.COMIC.well, alpha = 1 },
    face = { alpha = 1, track = 0.36, light = Style.COMIC.reactions.HOSTILE[1],
        dark = Style.COMIC.reactions.HOSTILE[2] },
    hatch = { color = Style.Hex("ffffff"), alpha = 0.3 },
    edge = { size = 2.5, alpha = 1, color = Style.COMIC.ink },
    bloom = { alpha = 0, size = 3, custom = { 0.72, 0.7, 0.66 } },
    shadow = { color = Style.Hex("080b0c"), alpha = 0, size = 2, y = 1.5 },
    ghost = { color = Style.R1.ghost, alpha = Style.R1.ghostAlpha, delay = Style.GHOST.delay },
    -- The line where the damage over time still to come ends, its size in whole px.
    shadeLine = { color = Style.Hex("000000"), alpha = 0.55, size = 2 },
    rail = { height = 17, cut = 5, pad = 5, gap = 16, min = 54, room = 4, length = 170,
        well = { color = Style.COMIC.paper, alpha = 1 }, edge = { size = 2, alpha = 1 } },
    level = { width = 25, well = { color = Style.COMIC.gold, alpha = 1 }, size = 11,
        ink = Style.COMIC.gold, text = Style.COMIC.ink, alpha = 1 },
    name = { size = 12, ink = Style.COMIC.ink, alpha = 1, font = "AsapCondensed700" },
    -- The rank crest in its box at the rail's end. pad: the least room on each side of it.
    crest = { size = 14, pad = 2, alpha = 1, well = Style.RANK_WELL },
    -- Daylight UI's faction crest, moved left of the rail: the gap between them.
    faction = { gap = 3 },
    tapped = { Style.Hex("9a9a9a"), Style.Hex("5c5c5c") },
    -- A quest tint's dark end: the tint mixed this far toward the well.
    questDark = Style.COMIC.well, questMix = 0.45, quest = Style.Hex("f2d94d"),
}

-- == Chromatic window (D18; Study 044-045 B Chromatic Workspace; docs/tasks/windows-one-look.yaml) ==
--
-- One shared look styles every window. layers is its controls, one a row: { key, label, alpha, size, max,
-- paint, color }, with group, the page section it sits in. paint is "own" (the layer's own color),
-- "accent" (the class pigment, or a custom color, the default where the row has one), "quality" (the item's quality color; color is the
-- empty slot's) or "group" (a bag category's own color; color is a folded category's). Alphas run 0 to
-- 1, sizes are physical px, max is the size control's top and step its step (1). A size with no max has no control, and
-- sizeOf names the layer whose size a row shares. The accent is the player's class pair. The body's
-- alpha is the one background of every window but the tracker's.
--
-- tracker: the quest tracker's own rows, an opacity (and the header rule's size) in place of the shared
-- layer's; its colors are the shared ones, but for its tags', which are its own.
--
-- opacities: an opacity of its own for a piece that takes its color from the layer of, whose row it stands after.
--
-- pieces: what a window draws from another layer: { layer, alpha (a set opacity), share (of the
-- layer's), alphaOf (the row whose opacity it takes), colorOf (whose color), size, sizeOf }. A piece named like its layer needs
-- no row. surfaces: a window family with pieces of its own over those.
--
-- windows: the Daylight UI windows the builder dresses, one switch each ({ id, label, surface,
-- since }). since is the windows schema (Windows.SCHEMA) that brought the switch: 1 the Character
-- window, 2 when absent, 3 the quest surfaces, 4 the world map. The last, "other", is every box Daylight UI draws beside the
-- windows (Shells.lua). It has no host, and a profile saved before it takes it on (D19). hosts: each window's global name
-- (its paint info's name) -> its id. kinds: the Paint kind that reaches a host id, when it is not
-- "window" (the world map is the game's window Daylight UI's Skins dress: "gamewindow",
-- docs/tasks/p3-gamewindow.yaml). The quest surfaces are not "window" paint hosts:
-- docs/tasks/p3-quests.yaml.

local BLACK, C = Style.Hex("000000"), Style.COMIC
-- The quest tracker's words (TrackerLook.lua): titles, a ready quest's, the zone names and counts, and how far a heading's class color
-- goes to white. headUnits: Daylight UI's default heading size, at which a heading is as high as a window's title.
-- zone: a zone name's tag. units is Daylight UI's default zone name size, at which the name is size reference px high. The tag's height, its
-- lean and the room past the name at each end are shares of the name's height. top and gap: the room over and under a tagged name in its row,
-- in Daylight UI's units.
-- badge: a heading's, cut as a zone's tag: its name's size reference px, and the gap units at each end of its line. kinds: Daylight UI's
-- section -> its badge's layer; any other section has "other". mark: a quest's symbol, gap: beside the word of a ready one, in units.
-- corner: a heading at the top of the list is a block in the box's corner, and quests have no symbol. Forever's list is so (below).
-- tight: the shorter list's sizes in place of these, title a share of a corner block's, and rooms, Daylight UI's own numbers for it
-- (Daylight.Windows.Quests.Room).
-- tracked: the mark of the quest you track, in px at a title of size px. The plate goes out px past the row at each side, leans as a row up to
-- cap px high does, and has dots over its last px. The pointer is wide by high with a notch, its tip gap px from the row, at an edge of edge px.
Style.TRACKER = { headUnits = 12, badge = { size = 17, gap = 6 }, mark = 14, gap = 5,
    kinds = { campaign = "campaign", quests = "quests", world = "world", bonus = "bonus" }, zone = { units = 10, size = 16, high = 1.35, lean = 0.36, pad = 0.4, top = 5, gap = 10,
    lines = setmetatable({ ink = 2, white = 0, x = 0, y = 0, shadowAlpha = 0 }, { __index = Style.PLACARD }) },
    title = C.text, ready = Style.GOOD, quiet = Style.Hex("bdb7a6"), headLift = 0.35,
    tight = { badge = 15, zone = 14, title = 0.88, mark = 13, top = 3, gap = 5,
        rooms = { LEADING = 2, LINE_GAP = 0, HEADER_PAD = 2, HEADER_GAP = 2, ["QUEST_GAP.normal"] = 4 } },
    tracked = { size = 17, out = 8, lean = 0.28, cap = 30, dots = { wide = 110, alpha = 0.16, pitch = 6 },
        pointer = { edge = 7, wide = 32, high = 22, head = 11, notch = 7, gap = 3, ink = 3 } } }

-- A rich tooltip card (TipLook.lua): the kinds with a color band and which of the card's light pair is their color, the kinds whose level is
-- a unit's, the room beside its words, under the name and under the band in the card's units, the ink lines' sizes in px (the band's, a
-- tag's, a rule's), and how light a band or a tag is at least. title: a plain tooltip's name (TipTitle.lua): the room over and under its line in
-- the tooltip's units, the line's px, how far it ends from the tooltip's side, the room for the last leaning letter, and how far from gray a name's color colors it.
-- swap: a compare card's tag for a stat gained or lost. least: the smallest a name beside a close tag is set to fit.
-- row: a line's height for its font's size, the room a skull in it has.
Style.TIP = { banded = { unit = 2, mob = 2, item = 1, compare = 1 }, leveled = { unit = true, mob = true }, pad = 12, under = 3, gap = 10, least = 9,
    line = 3, chip = 2, rule = 2, dark = 0.3, row = 1.2, title = { under = 2, line = 2, gap = 4, edge = 10, lean = 4, tinted = 0.1 },
    swap = { gain = Style.Hex("6fc07a"), loss = Style.Hex("d65a4c") } }

Style.WINDOW = {
    layers = {
        { "body", "Background", 0.97, nil, nil, "own", C.panel, group = "window" },
        { "border", "Border", 1, C.border, 8, "accent", C.ink, group = "window", step = 0.25 },
        { "keyline", "Outer line", 1, C.keyline.size, 4, "own", C.keyline.color, group = "window", step = 0.25 },
        { "drop", "Flat shadow", C.drop.alpha, C.drop.x, 16, "own", C.drop.color, group = "window" },
        { "shadow", "Inner shadow", 0, 16, nil, "own", BLACK, group = "window" },
        { "header", "Header tint", 0, nil, nil, "accent", group = "window" },
        { "topLine", "Top line", 0, 2, 4, "accent", group = "window" },
        { "rule", "Header rule", 0.40, nil, nil, "accent", sizeOf = "section", group = "window" },
        { "tab", "Active tab line", 1, 3, 6, "accent", group = "window" },
        { "section", "Section rules", 0.40, 1, 4, "accent", group = "window", sizeLabel = "Rule size" },
        { "side", "Side panes", 1, nil, nil, "own", Style.Hex("1b1c21"), group = "window" },
        { "strip", "Title strip, foot strip and stat boxes", 1, nil, nil, "own", Style.Hex("22242b"), group = "window" },
        { "stripHead", "Stat box titles", 1, nil, nil, "own", Style.Hex("30333d"), group = "window" },
        { "stroke", "Dividing lines", 1, C.border, 8, "own", C.ink, group = "window" },
        { "stage", "Dots beside your character", 0.34, nil, nil, "accent", group = "window" },
        { "footer", "Footer rule", 0.30, nil, nil, "accent", sizeOf = "section", group = "window" },
        { "button", "Button background", 1, nil, nil, "own", Style.Hex("2a2c35"), group = "controls" },
        { "buttonEdge", "Button border", 1, 3, 4, "accent", Style.COMIC.ink, group = "controls", sizeLabel = "Button, field and tile border size" },
        { "buttonPrimary", "Primary button edge", 1, nil, nil, "accent", Style.COMIC.gold, group = "controls" },
        { "search", "Search background", 1, nil, nil, "own", Style.Hex("0b0d0f"), group = "controls" },
        { "fieldEdge", "Typing box border", 1, nil, nil, "own", C.ink, sizeOf = "buttonEdge", group = "controls" },
        { "fieldOver", "Typing box under the pointer", 1, nil, nil, "own", Style.Hex("2b2d36"), group = "controls" },
        { "fieldOverLine", "Typing box line under the pointer", 0.45, nil, nil, "own", C.paper, sizeOf = "searchFocus", group = "controls" },
        { "fieldOn", "Typing box while you type", 1, nil, nil, "own", Style.Hex("22242b"), group = "controls" },
        { "searchFocus", "Typing line and chip mark", 1, 2, 4, "accent", group = "controls", sizeLabel = "Typing line size" },
        { "searchEdge", "Chip border and control lines", 1, nil, nil, "own", Style.FUSE.edge, sizeOf = "buttonEdge", group = "controls" },
        { "chip", "Chip and tag background", 1, nil, nil, "own", Style.Hex("1a1d20"), group = "controls" },
        { "slider", "Slider line and handle", 1, 12, 24, "accent", group = "controls", sizeLabel = "Slider handle size" },
        { "sliderGlow", "Slider handle glow", 0.43, nil, nil, "accent", group = "controls" },
        { "sliderCore", "Slider handle center", 1, nil, nil, "own", Style.FUSE.text, group = "controls" },
        { "sliderHot", "Slider handle while dragged", 1, nil, nil, "own", Style.FUSE.hot, group = "controls" },
        { "switch", "Switch while on", 1, 19, 30, "accent", group = "controls", sizeLabel = "Switch size" },
        { "switchOff", "Switch and list mark while off", 1, nil, nil, "own", Style.Hex("a89d8a"), group = "controls" },
        { "dropdown", "Dropdown background", 1, nil, nil, "own", Style.Hex("0b0c0e"), group = "controls" },
        { "mark", "Dropdown arrow and picked row", 1, 14, 24, "accent", group = "controls", sizeLabel = "Dropdown arrow and list mark size" },
        { "list", "Open list background", 1, nil, nil, "own", Style.Hex("0b0c0e"), group = "controls" },
        { "listHover", "Open list row under the pointer", 1, nil, nil, "own", Style.Hex("363944"), group = "controls" },
        { "controlText", "Control text", 1, nil, nil, "own", C.text, group = "controls" },
        { "quietText", "Empty slots' and missing enchants' text", 1, nil, nil, "own", Style.Hex("6f6e69"), group = "controls" },
        { "scroll", "Scrollbar", 1, 8, 16, "accent", group = "controls" },
        { "scrollTrack", "Scrollbar track", 1, nil, nil, "own", C.ink, group = "controls" },
        { "tile", "Item tile background", 0.10, nil, nil, "own", Style.Hex("77757a"), group = "items" },
        { "tileEdge", "Item tile border", 0.18, nil, nil, "accent", sizeOf = "buttonEdge", group = "items" },
        { "rarity", "Rarity edge", 1, 2, 4, "quality", Style.GRAPHITE, group = "items" },
        { "slotWell", "Slot and icon background", 0.85, nil, nil, "own", Style.GRAPHITE, group = "items" },
        { "emptySlot", "Empty gear slots", 1, nil, nil, "own", Style.Hex("0b0c0e"), group = "items" },
        { "hover", "Hover tint", 0.12, nil, nil, "accent", group = "items" },
        { "lit", "Hover edge and icons", 1, nil, nil, "accent", group = "items" },
        { "wash", "Selected row", 0.21, 3, 6, "accent", group = "items", sizeFor = "edge", sizeLabel = "Selected row edge size" },
        { "groupRule", "Bag category rules", 0.40, nil, nil, "group", Style.Hex("777980"), sizeOf = "section", group = "items" },
        { "track", "Progress track", 0.30, nil, nil, "own", Style.Hex("777980"), group = "progress" },
        { "fill", "Progress fill", 1, nil, nil, "accent", group = "progress" },
    },
    tracker = {
        { "trackerBody", "Background", C.panelAlpha },
        { "trackerBorder", "Border", 1 },
        { "trackerShadow", "Shadow", 0 },
        { "trackerQuests", "Quests badge", 1, nil, nil, "own", C.gold },
        { "trackerCampaign", "Campaign badge", 1, nil, nil, "own", Style.Hex("b58cff"), retail = true },
        { "trackerWorld", "World Quests badge", 1, nil, nil, "own", Style.Hex("4fd2ee"), retail = true },
        { "trackerBonus", "Bonus Objectives badge", 1, nil, nil, "own", Style.Hex("ff8dbd"), retail = true },
        { "trackerOther", "Other headings badge", 1, nil, nil, "own", Style.Hex("8fabff") },
        { "trackerRule", "Header rule", 0.5, 2, 6 },
        { "trackerMark", "Quest symbols", 1, retail = true },
        { "trackerZone", "Zone name tag", 1, nil, nil, "own", C.paper },
        { "trackerPlate", "Tracked quest plate", 1, nil, nil, "own", Style.Hex("34363f") },
        { "trackerPoint", "Tracked quest edge and pointer", 1, 7, 14 },
        { "trackerTag", "Tag background", 0.30, nil, nil, "own", Style.Hex("6a9de5") },
    },
    tracked = { { "plate", "Plate" }, { "pointer", "Pointer" } },
    opacities = {
        { "searchWash", "Picked chip wash", 0.18, of = "searchFocus" },
        { "sliderHotGlow", "Slider handle glow while dragged", 0.47, of = "sliderHot" },
    },
    pieces = {
        edge = { "wash", alpha = 1, sizeOf = "wash" },
        searchWash = { "searchFocus", alphaOf = "searchWash" },
        entryFocus = { "searchFocus", size = 2 },
        chipSeal = { "searchFocus", size = 8 },
        sliderHotGlow = { "sliderHot", alphaOf = "sliderHotGlow" },
        boxEdge = { "stroke", size = 3 },
        inkRule = { "stroke", size = 2 },
        iconWell = { "slotWell", size = 2 },
    },
    surfaces = {
        tracker = {
            body = { "body", alphaOf = "trackerBody" },
            border = { "border", alphaOf = "trackerBorder", sizeOf = "border" },
            shadow = { "shadow", alphaOf = "trackerShadow", size = 10 },
            rule = { "rule", alphaOf = "trackerRule", sizeOf = "trackerRule" },
            chip = { "chip", alphaOf = "trackerTag", colorOf = "trackerTag" },
            zone = { "chip", alphaOf = "trackerZone", colorOf = "trackerZone" },
            quests = { "chip", alphaOf = "trackerQuests", colorOf = "trackerQuests" },
            campaign = { "chip", alphaOf = "trackerCampaign", colorOf = "trackerCampaign" },
            world = { "chip", alphaOf = "trackerWorld", colorOf = "trackerWorld" },
            bonus = { "chip", alphaOf = "trackerBonus", colorOf = "trackerBonus" },
            other = { "chip", alphaOf = "trackerOther", colorOf = "trackerOther" },
            mark = { "chip", alphaOf = "trackerMark" },
            plate = { "chip", alphaOf = "trackerPlate", colorOf = "trackerPlate" },
            point = { "chip", alphaOf = "trackerPoint", sizeOf = "trackerPoint" },
        },

        -- The quest journal is a pane inside the world map: ink lines and no outer line or shadow, which the map has round both.

        pane = { border = { "border", sizeOf = "border" } },

        -- A window built to its drawing has its title on a strip with a dividing line under it.

        character = {
            header = { "strip" },
            headerFoot = { "stroke", sizeOf = "stroke" },
            rule = { "rule", alpha = 0, sizeOf = "section" },
        },
    },
    -- Each window's id and surface. of: the window whose switch it goes with.

    windows = {
        { "character", "character" },
        { "bags" },
        { "bank", "character", of = "bags" },
        { "viewer", "character", of = "bags" },
        { "book", "character" },
        { "craft", "character" },
        { "guild", "character" },
        { "social", "character", of = "guild" },
        { "map" },
        { "journal", "pane", of = "map" },
        { "tracker", "tracker" },
        { "card", "tracker", of = "tracker" },
        { "npc", "character", of = "other" },
        { "details", "pane", of = "other" },
        { "other" },
    },

    -- The switches: { window id, label, the windows schema that brought it }. The big windows have one each, and Windows is every other's.

    switches = {
        { "other", "Windows", 1 },
        { "character", "Character", 1 },
        { "bags", "Bags and bank", 2 },
        { "book", "Spellbook and talents", 2 },
        { "craft", "Professions", 2 },
        { "guild", "Guild and social", 2 },
        { "map", "World map and quest journal", 4 },
        { "tracker", "Quest tracker", 3 },
    },
    hosts = {
        DaylightUICharacter = "character",
        DaylightUINpc = "npc", DaylightUINpcScene = "npc",
        DaylightUICraft = "craft", DaylightUICraftView = "craft",
        DaylightUIBag = "bags", DaylightUIBank = "bank", DaylightUIBagViewer = "viewer",
        DaylightUIBook = "book", DaylightUIGuild = "guild", DaylightUISocial = "social",
        WorldMapFrame = "map",
    },
    kinds = { map = "gamewindow" },

    -- The game's own windows built to their drawing (GamePage.lua): a tab is a word or a leaning plate in the header, and a dropdown a box.

    pages = { CollectionsJournal = true, EncounterJournal = true, HousingDashboardFrame = true },

    -- The windows built to their own drawing: their header and their words' font are PenUltimate UI's.

    drawn = { character = true, npc = true, craft = true, bank = true, viewer = true, book = true, guild = true, social = true },
}

-- Retail's group finder is built to its drawing (WindowFinder.lua; Study 078), behind the switch of everything else, whose files dress the
-- pages it has no drawing for.
if rawget(_G, "DaylightUI") and DaylightUI.IS_RETAIL then
    Style.WINDOW.hosts.DaylightUILfg = "other"
    Style.WINDOW.drawn.other = true
    for _, w in ipairs(Style.WINDOW.windows) do if w[1] == "other" then w[2] = "character" end end
end

-- The layers a search or typing box draws (WindowLists.lua, paintSearch).
Style.FIELD = { "search", "fieldEdge", "fieldOver", "fieldOverLine", "fieldOn", "searchFocus", "keyline" }

do

local W = Style.WINDOW
local LAYER, SURFACE, SWITCH = {}, {}, {}

-- Only retail's list has these kinds of quests and the symbols. Forever's keeps its block in the corner, and no line under a heading.

if not (type(DaylightUI) == "table" and DaylightUI.IS_RETAIL == true) then
    for i = #W.tracker, 1, -1 do
        local l = W.tracker[i]
        if l[1] == "trackerRule" then l[3] = 0 end
        if l.retail then table.remove(W.tracker, i) end
    end
    for _, kind in ipairs({ "campaign", "world", "bonus", "mark" }) do W.surfaces.tracker[kind] = nil end
    Style.TRACKER.corner, Style.TRACKER.mark, Style.TRACKER.zone.gap, Style.TRACKER.tight.gap = true, nil, 6, 4
end

for _, list in ipairs({ W.layers, W.opacities, W.tracker }) do
    for _, l in ipairs(list) do LAYER[l[1]] = l end
end
for _, w in ipairs(W.windows) do
    SURFACE[w[1]] = w[2]
    SWITCH[w[1]] = (w.of or w[1]) .. "On"
end

-- A layer's or a tracker row's data, or nil.
function Style.WindowLayer(key) return LAYER[key] end

-- A window id's surface name (nil: the shared look alone).
function Style.WindowSurface(id) return SURFACE[id] end

-- The Paint kind that reaches host window id: "window" unless Style.WINDOW.kinds names another.
function Style.WindowKind(id) return W.kinds[id] or "window" end

-- The switch setting window id goes by: its own, or that of the window it goes with.
function Style.WindowSwitch(id) return SWITCH[id] end

-- The values of the look, as WindowValues reads them where get has none: <key>Alpha, <key>Size, <key>Color, and <key>Source
-- ("class" or "custom") on an accent layer; and each switch, on.
function Style.WindowDefaults()
    local out = {}
    for key, l in pairs(LAYER) do
        local paint, color = l[6], l[7]
        out[key .. "Alpha"] = l[3]
        if l[5] then out[key .. "Size"] = l[4] end
        if paint == "accent" then
            out[key .. "Source"] = color and "custom" or "class"
            color = color or Style.GRAPHITE
        end
        if color then out[key .. "Color"] = { color[1], color[2], color[3] } end
    end
    for _, w in ipairs(W.switches) do out[w[1] .. "On"] = true end

    -- The data bar's full border (Shells.lua). Daylight UI draws none there, so it starts off.

    out.dataBarBorder = false

    -- Quest titles in the color of their level, as the game's own are.

    out.trackerLevels = false

    -- The mark of the tracked quest, one of Style.WINDOW.tracked, and the shorter list.

    out.trackerTracked, out.trackerTight = W.tracked[1][1], false
    return out
end

-- The windows settings a profile has, as defaults (D42): the switches, the one opacity, the quest tracker's rows and the data bar's border.
-- global(key): whether Global appearance gives the value of that key, which is read through its link. Every other value is the look's own.
function Style.WindowSettings(global)
    local out = {}
    for key, v in pairs(Style.WindowDefaults()) do
        if type(v) == "boolean" or key:find("^tracker") or global(key) then out[key] = v end
    end
    return out
end

local function rgbOf(v, fallback)
    if type(v) == "table" and not secret(v) then
        local r, g, b = v[1], v[2], v[3]
        if type(r) == "number" and type(g) == "number" and type(b) == "number" and not (secret(r) or secret(g)
            or secret(b)) then
            return { r, g, b }
        end
    end
    return { fallback[1], fallback[2], fallback[3] }
end

local function numOf(v, fallback, lo, hi)
    if type(v) ~= "number" or secret(v) or v ~= v then return fallback end
    if v < lo then return lo end
    if hi and v > hi then return hi end
    return v
end

local defaults

local function defaultOf(key)
    defaults = defaults or Style.WindowDefaults()
    return defaults[key]
end

-- Reads settings get(name), nil or secret as the default: read(name), and a layer's opacity, size and color. A color with none is read
-- from its layer, which a color preset changes.
local function readers(get)
    local function read(name)
        local v = get(name)
        if secret(v) or v == nil then v = defaultOf(name) end
        return v
    end
    local function alphaOf(key) return numOf(read(key .. "Alpha"), LAYER[key][3], 0, 1) end
    local function sizeOf(key) return numOf(read(key .. "Size"), LAYER[key][4], 0, LAYER[key][5]) end
    local function colorOf(key) return rgbOf(get(key .. "Color"), LAYER[key][7] or Style.GRAPHITE) end
    return read, alphaOf, sizeOf, colorOf
end

-- Layer l as WindowValues gives it; pair is the class pair.
local function layerOf(l, pair, read, alphaOf, sizeOf, colorOf)
    local key = l[1]
    local v = { alpha = alphaOf(key) }
    if l.sizeOf then
        v.size = sizeOf(l.sizeOf)
    elseif l[5] and not l.sizeFor then
        v.size = sizeOf(key)
    elseif not l[5] then
        v.size = l[4]
    end
    if l[6] == "accent" and read(key .. "Source") ~= "custom" then
        local a = pair and pair[1] or Style.GRAPHITE
        local b = pair and pair[2] or Style.GRAPHITE
        v.color = { a[1], a[2], a[3] }
        v.pair = { v.color, { b[1], b[2], b[3] } }
    else
        v.color = colorOf(key)
        v.pair = { v.color, v.color }
    end
    return v
end

-- One layer of the look alone, for a surface that wears only that (the tooltips' border).
function Style.WindowLayerValue(get, class, key)
    return layerOf(LAYER[key], Style.MaterialPair("class", class), readers(get))
end

-- The whole look from settings get(name) (nil or secret reads as the default) and the player's class
-- token: layer or piece -> { color, alpha, size, pair }, and tracker, the same for the quest tracker. An
-- accent layer on "class" takes the class pair's start, and pair is the class pair { start, end }; a class with
-- no approved pair takes Graphite. Any other layer's pair is its color at both ends. only: a set of
-- layers, whose pieces alone are read again. into: the table to fill (nil: a new one).
function Style.WindowValues(get, class, only, into)
    local out = into or {}
    local pair = Style.MaterialPair("class", class)
    local read, alphaOf, sizeOf, colorOf = readers(get)
    for _, l in ipairs(W.layers) do
        if only == nil or only[l[1]] then out[l[1]] = layerOf(l, pair, read, alphaOf, sizeOf, colorOf) end
    end
    local function pieces(list, to)
        for name, p in pairs(list) do
            local from = p[1]
            if only == nil or only[from] or only[p.alphaOf] or only[p.sizeOf] then
                local l = out[from]
                local own = p.colorOf and colorOf(p.colorOf)
                to[name] = { color = own or l.color, pair = own and { own, own } or l.pair,
                    alpha = p.alpha or (p.alphaOf and alphaOf(p.alphaOf)) or l.alpha * (p.share or 1),
                    size = p.size or (p.sizeOf and sizeOf(p.sizeOf)) or nil }
            end
        end
    end
    pieces(W.pieces, out)
    for name, list in pairs(W.surfaces) do
        out[name] = out[name] or setmetatable({}, { __index = out })
        pieces(list, out[name])
    end
    if only == nil or only.trackerLevels then out.levelTitles = read("trackerLevels") == true end
    if only == nil or only.trackerTight then out.tight = read("trackerTight") == true end
    if only == nil or only.trackerTracked then out.tracked = Style.WindowPlain("trackerTracked", read("trackerTracked"), W.tracked[1][1]) end

    -- A preset's title bar and box headers (Style.TitleBar, Style.BoxHead) stand where the player gave these no color of their own, at the
    -- opacity the player gave them.

    local function untouched(layer)
        local c, d = layer.color, LAYER[layer == out.strip and "strip" or "stripHead"][7]
        return c[1] == d[1] and c[2] == d[2] and c[3] == d[3]
    end
    out.titleBar = out.header.alpha <= 0 and Style.TitleBar or false
    local bar, head = Style.TitleBar, untouched(out.stripHead) and Style.BoxHead or nil
    out.character.titleBar = bar and untouched(out.strip) and { color = bar.color, alpha = bar.alpha * out.strip.alpha, dots = bar.dots } or false
    out.boxHead = { color = head and head.color or out.stripHead.color, alpha = (head and head.alpha or 1) * out.stripHead.alpha,
        text = head and head.text or Style.Mix(out.tab.color, C.white, 0.35) }
    for _, look in ipairs({ out, out.tracker }) do look.border.keyline, look.border.drop = out.keyline, out.drop end
    return out
end

-- The class pigment an accent layer draws with for the player's class.
function Style.WindowPigment()
    local _, class = UnitClass("player")
    if secret(class) then class = nil end
    local pair = Style.MaterialPair("class", class)
    return pair and pair[1] or Style.GRAPHITE
end

-- What a windows setting of that key changes: the set of layers (Style.WindowValues' only), or nil for a
-- key of no layer. A size reaches every layer that shares it.
function Style.WindowReach(key)
    if key == "trackerTracked" or key == "trackerTight" then return { [key] = true } end
    for _, what in ipairs({ "Alpha", "Color", "Source", "Size" }) do
        local layer = key:sub(-#what) == what and key:sub(1, -#what - 1) or nil
        if layer and LAYER[layer] then
            local out = { [layer] = true }
            if layer == "keyline" or layer == "drop" then out.border = true end     -- both hang on the border
            if what == "Size" then
                for _, l in ipairs(W.layers) do if l.sizeOf == layer then out[l[1]] = true end end
            end
            return out
        end
    end
    return nil
end

-- One windows setting's plain value v, as the Windows page shows it: a switch's true or false, a
-- color's own { r, g, b }, an opacity from 0 to 1, a size inside its range, a source of "class" or
-- "custom". Anything else (missing, secret, the wrong kind, a secret component) reads as default.
function Style.WindowPlain(key, v, default)
    if secret(v) then v = nil end
    if type(default) == "boolean" then
        if type(v) == "boolean" then return v end
        return default
    end
    if type(default) == "table" then return rgbOf(v, default) end
    if type(default) == "number" then
        if key:sub(-5) == "Alpha" then return numOf(v, default, 0, 1) end
        local l = LAYER[key:sub(1, -5)]
        return numOf(v, default, 0, l and l[5])
    end
    if key == "trackerTracked" then
        for _, way in ipairs(W.tracked) do if v == way[1] then return v end end
        return default
    end
    if type(default) == "string" then
        if v == "class" or v == "custom" then return v end
        return default
    end
    return default
end

end

-- == Text banners (D21; Study 071) ==
--
-- Daylight UI's seven banners and its crowd control alert, on leaning placards and stars. banners: { id, label, layers, own }. own: each layer has
-- settings for its opacity and size, for what shows in a fight; the others share one size and have none for opacity (owner, 2026-12-30). A layer:
-- { key, label, kind, opacity, size (none: it has none), most the size can be set to, color, from }. kind:
--   name, words   a text, in the font for names and numbers or the one for the rest; its size is in Daylight UI's units, before its Text size.
--                 plain: it lies on a light color, so it has no outline and no shadow. line: its heavy line (Style.BURST.lines)
--   tint          a second color of the layer before it
--   card, tag     a placard round text of, tall its height and pad its room at each side in shares of that text's height, wide the least
--                 width in Daylight UI's units. bar: it fills like one. alert: its bar's height and width and its icon's size, each a setting, in
--                 those units. An alert's card is a bar
--                 the client runs down fills it. A tag has an ink line alone and lies over a card's top left corner;
--                 text: words of PenUltimate UI's own on it, shown while needs has some
--   burst         a star behind text of, tall its half height in shares of the text's
--   pow           words of PenUltimate UI's own on a beating burst (Look/PowBurst.lua), its size its letters'
--   bar           what fills the card
-- with: the text a card or tag fades with, where that is another than its own. lead: with Daylight UI's own small words, which do not show.
-- from: "class" (the class's until a color is picked), "daylight" (Daylight UI's, which says something there) or nil (color).
-- setting: the color is that setting of Daylight UI's, and what the row gives stands in for its accent and plain colors
-- (Daylight.Banners.Color).

do

local C = Style.COMIC
local TEXT, INK, PAPER, GOLD, GRAY = C.text, C.ink, C.paper, C.gold, Style.GRAPHITE
local KEY, WELL, RED, GOOD = C.button.fill, Style.Hex("0b0c0e"), Style.Hex("c9352f"), Style.GOOD
local VIOLET = Style.Hex("8a4fd8")

local function layer(l, o)
    for k, v in pairs(o) do l[k] = v end
    return l
end
local function card(key, label, color, o) return layer({ key, label, "card", 1, nil, nil, color, tall = 1.35, pad = 0.76 }, o) end
local function tag(color, o) return layer({ "Tag", "Tag", "tag", 1, nil, nil, color, of = "Tagged", tall = 1.65, pad = 0.85 }, o or {}) end
local function letters(label) return { "Word", label, "tint", nil, nil, nil, Style.Hex("ffc21f") } end
local function burst(color, tall) return { "Burst", "Star", "burst", 1, nil, nil, color, of = "Number", tall = tall } end
local function tagged(label, size, o) return layer({ "Tagged", label, "name", 1, size, 32, INK, plain = true }, o or {}) end

Style.BANNERS = {
    shadow = { x = 1, y = -1 },
    -- In physical px: how far a tag stands out left of its card and lies over its top, the room under a card, and a quest line's words' and
    -- count's room to its sides.
    hang = 6, over = 4, below = 10, words = 22, count = 20,
    -- The crowd control alert, in shares of its bar's height: the words' room right of the icon and the time's before the bar's end. The icon
    -- stands half out of the bar's left end.
    -- Its lines and shadow are thinner than a placard's: it is a slim bar.
    alert = { words = 0.3, time = 0.55,
        lines = setmetatable({ ink = 2, white = 1, x = 3, y = 3 }, { __index = Style.PLACARD }) },
    lines = setmetatable({ white = 0, shadowAlpha = 0 }, { __index = Style.PLACARD }),
    banners = {
        { "level", "Level up", {
            { "Burst", "Burst", "pow", 1, 70, 110, GRAY, from = "class", text = "Level Up!" },
            letters("\"Level up!\""),
            tag(PAPER, { of = "Number", lead = true, tall = 1.25, pad = 0.5 }),
            { "Number", "Level number", "name", 1, 52, 80, INK, plain = true },
            card("GainsCard", "Gains card", KEY, { of = "Gains", tall = 1.9, pad = 1.4 }),
            { "Gains", "Stat gains", "words", 1, 15, 32, TEXT },
            { "Gain", "Gained numbers", "tint", nil, nil, nil, TEXT },
            { "Talents", "Talent points", "name", 1, 18, 32, GOLD },
        } },
        { "zone", "Zone title", {
            card("Card", "Card", PAPER, { of = "Place" }),
            { "Place", "Zone name", "name", 1, 38, 72, INK, plain = true, setting = "zoneTitleColor" },
            tag(GOLD, { text = "Entering", needs = "Place", with = "Place" }),
            tagged("\"Entering\"", 14),
            card("SubCard", "Subzone card", KEY, { of = "Sub", tall = 1.6, pad = 1.1 }),
            { "Sub", "Subzone", "name", 1, 17, 40, TEXT, setting = "zoneTitleSubColor" },
            { "Pvp", "PvP status", "words", 1, 15, 32, GRAY, setting = "zoneTitlePvPColor" },
        } },
        { "quest", "Quest progress", {
            card("Card", "Card", WELL, { of = "Words", tall = 1.9, pad = 1.1, wide = 300, bar = true }),
            { "Words", "Objective", "name", 1, 16, 32, TEXT },
            { "Count", "Count", "name", 1, 16, 32, TEXT },
            { "Bar", "Bar", "bar", 1, nil, nil, GRAY, from = "class" },
            { "DoneBar", "Finished objective", "tint", nil, nil, nil, GOOD },
            { "Ready", "Finished quest", "tint", nil, nil, nil, GOOD },
        } },
        { "pull", "Pull timer", {
            burst(Style.Hex("e8443a"), 0.98),
            { "Number", "Number", "name", 1, 70, 128, TEXT, line = "number" },
            { "Last", "Last seconds", "tint", nil, nil, nil, TEXT },
            tag(GOLD),
            tagged("\"Pull\"", 14),
            { "Go", "\"Go!\"", "pow", nil, 84, 128, nil, text = "Go!", color = "Burst" },
            letters("\"Go!\""),
        } },
        { "boss", "Boss down", {
            { "Burst", "Burst", "pow", 1, 84, 128, Style.Hex("e5302a"), text = "K.O.!" },
            letters("\"K.O.!\""),
            card("Card", "Name card", PAPER, { of = "Name", tall = 1.6 }),
            { "Name", "Boss name", "name", 1, 26, 48, INK, plain = true },
        }, apart = true },
        { "rep", "Reputation", {
            card("Card", "Card", WELL, { of = "Faction", tall = 1.67, pad = 1, wide = 275, bar = true, with = "Tagged" }),
            { "Faction", "Faction", "name", 1, 20, 40, TEXT },
            { "Bar", "Bar", "bar", 1, nil, nil, GOOD, from = "daylight" },
            layer(tag(GOOD), { from = "daylight" }),
            tagged("Standing", 15),
        } },
        { "death", "Death", {
            card("Card", "Card", RED, { of = "Name", tall = 1.38, pad = 0.83 }),
            { "Back", "Back to life", "tint", nil, nil, nil, GOOD },
            { "Name", "Main words", "name", 1, 35, 72, TEXT, line = "words" },
            tag(PAPER),
            tagged("Small words", 14),
        } },
        { "flight", "Flight landing", {
            card("Card", "Card", PAPER, { of = "Place" }),
            { "Place", "Place", "name", 1, 38, 72, INK, plain = true },
            tag(GOLD),
            tagged("\"Welcome to\"", 14),
            { "Timer", "Flight timer's bar", "tint", nil, nil, nil, GOLD },
        } },
        { "cc", "Crowd control alert", {
            card("Card", "Card", WELL, { of = "Name", alert = { BarHeight = 18, BarWidth = 180, IconSize = 24 } }),
            { "Name", "Effect", "name", 1, 13, 48, TEXT },
            { "Time", "Time left", "name", 1, 13, 48, TEXT },
            { "Bar", "Bar", "bar", 1, nil, nil, RED },
            { "Quiet", "Silences and lockouts", "tint", nil, nil, nil, VIOLET },
        }, own = true },
    },
}

-- Retail's talking head (HeadLook.lua; Study 078, look A). It is on the Text banners page and has none of the banners' cards, so Banners.lua
-- leaves it alone (apart). HEAD, in Daylight UI's units but for divide, over and mark, which are px: line and small: the voice line's height
-- in the two sizes, over the ink line on it. ground: the panel behind the head, a share of the head's width, and lean its edge's, a share of the
-- height; dark: how far its color goes to ink under the dots. least: the smallest the words shrink to. tag: the name tag's height and the room
-- at its ends, in letter sizes, and how much of it stands over the bar, and its share in the small version. mark: a line's mark, wide, high, lean and apart, and the room round them.
Style.HEAD = { line = 11, small = 7, over = 4, ground = 0.9, lean = 0.2, dark = 0.45, divide = 5, least = 10, tag = { tall = 1.5, pad = 0.6, up = 0.57, small = 0.87 },
    mark = { w = 16, h = 13, lean = 6, step = 17, pad = 11 }, off = Style.Hex("565a68"), well = Style.Hex("0b0c0e") }

-- Retail's boss timeline (TimelineLook.lua; Study 078), apart too. Shares are of the track's thickness, or of an icon's side for an icon's; ink,
-- white, line, pitch and gap are px. solid: how much of the last seconds is flat red, before dots pitch apart. crop: an icon's own edge left out.
-- dim: a waiting or held icon's opacity. row: a line of names, and words: the width a name is given, in letter sizes. room: what the names take round the track in the preview, in
-- Daylight UI's units. finish: the bar where abilities land, wide, out past the track on each side, by outside its end. tag: tall and pad in
-- letter sizes, grow how much larger it is full grown, over and side how far it lies on the icon. cut: where the slash crosses the icon's top
-- and foot, how far the halves part, rise and fall, the slash's width and how far it runs past the icon.
Style.TIMELINE = { ink = 3, white = 2, lean = 0.3, solid = 0.42, pitch = 6, crop = 0.07, dim = 0.6, gap = 9, row = 1.15, words = 7.5, room = 90, held = "Held",
    tick = { ink = 5, line = 2, gap = 10 }, finish = { wide = 0.4, out = 0.35, lean = 0.2, by = 0.2 }, icon = { ink = 2, white = 2, lean = 0.2 },
    tag = { ink = 2, tall = 1.4, pad = 0.4, grow = 0.3, over = 0.2, side = 0.3 },
    cut = { top = 0.58, foot = 0.42, apart = 0.53, rise = 0.35, fall = 0.4, slash = 0.12, past = 0.4 } }
if rawget(_G, "DaylightUI") and DaylightUI.IS_RETAIL then
    table.insert(Style.BANNERS.banners, { "head", "Talking head", {
        card("Card", "Panel", Style.Hex("15161a"), { of = "Words" }),
        { "Ground", "Behind the head", "tint", 1, nil, nil, GRAY, from = "class" },
        { "Words", "Words", "words", 1, 14, 24, TEXT },
        tag(GOLD),
        tagged("Name", 14),
        { "Mark", "Marks of the lines so far", "tint", nil, nil, nil, GOLD },
        { "Bar", "Voice line", "bar", 1, nil, nil, GRAY, from = "class" },
    }, apart = true })
    table.insert(Style.BANNERS.banners, { "timeline", "Boss timeline", {
        card("Card", "Track", WELL, { of = "Name" }),
        { "Hot", "About to land", "tint", 1, nil, nil, Style.Hex("e8443a") },
        { "Name", "Ability names", "words", 1, 13, 32, TEXT },
        tag(PAPER),
        tagged("Time left", 12),
        { "HotWords", "Time about to land", "tint", nil, nil, nil, INK },
        { "Held", "Tag of a held ability", "tint", nil, nil, nil, KEY },
        { "Status", "Queued and blocked", "tint", nil, nil, nil, GOLD },
        { "Line", "Line round an icon", "tint", nil, nil, nil, C.white },
        { "Mark", "Marks on the track", "tint", 1, nil, nil, Style.Hex("8d8c86") },
        { "Second", "Seconds beside the track", "name", 1, 12, 24, TEXT },
        { "End", "Bar where they land", "tint", 1, nil, nil, PAPER },
    }, apart = true, own = true })
end

-- The banners settings as defaults. <id> is a banner's, <layer> its layer's key: <id>On, <id><layer>Color, and Source where the
-- color can follow the class or Daylight UI; a bar's Texture; Alpha and Size on a banner of its own. A color that is a setting of Daylight UI's
-- has neither. size: the shared size, a share.
function Style.BannerDefaults()
    local out = { enabled = true, font = ns.Media.DISPLAY, words = ns.Media.GENERAL, outline = "OUTLINE", shadowColor = { 0, 0, 0 }, shadowAlpha = 0.8,
        pullLast = 3, size = 1 }
    for _, b in ipairs(Style.BANNERS.banners) do
        out[b[1] .. "On"] = true
        for _, l in ipairs(b[3]) do
            local key = b[1] .. l[1]
            if b.own then out[key .. "Alpha"], out[key .. "Size"] = l[4], l[5] end
            if l[7] and not l.setting then out[key .. "Color"], out[key .. "Source"] = { l[7][1], l[7][2], l[7][3] }, l.from end
            if l[3] == "bar" then out[key .. "Texture"] = "Flat" end
            for k, size in pairs(l.alert or {}) do out[b[1] .. k] = size end
        end
    end
    return out
end

-- v, a banners setting's plain value, or default when it is missing, secret or of another kind.
function Style.BannerPlain(v, default)
    local bad = rawget(_G, "issecretvalue")
    local function plain(x, kind) return not (bad and bad(x)) and type(x) == kind end
    if not plain(v, type(default)) then return default end
    if type(default) == "table" and not (plain(v[1], "number") and plain(v[2], "number") and plain(v[3], "number")) then return default end
    return v
end

-- Banner b (a row of Style.BANNERS.banners) from settings get(name), each plain, for a player of class token: layer key ->
-- { color, alpha, size, texture, theirs }. picked(setting): the
-- color a layer's setting of Daylight UI's gives, or nil; not asked without it. theirs: the color is the one Daylight UI wrote.
function Style.BannerValues(get, b, token, picked)
    local out = {}
    local pair = Style.MaterialPair("class", token) or { GRAY, GRAY }
    for _, l in ipairs(b[3]) do
        local key, kind = b[1] .. l[1], l[3]
        local v = { alpha = l[4], size = l[5] and l[5] * get("size"), texture = kind == "bar" and get(key .. "Texture") or nil,
            color = get(key .. "Color") or l[7] }
        if b.own then v.alpha, v.size = get(key .. "Alpha"), get(key .. "Size") end
        local source = l.from and (get(key .. "Source") or l.from)
        local theirs = l.setting and picked and picked(l.setting)
        if theirs then v.color, source = theirs, nil end
        if source == "class" then v.color = pair[2] end
        v.theirs = source == "daylight"
        if l.color then v.color = out[l.color].color end
        for k in pairs(l.alert or {}) do v[k] = get(b[1] .. k) end
        out[l[1]] = v
    end
    return out
end

-- A banner's text without Daylight UI's color codes.
function Style.PlainText(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- The level up's gains ("+18 Health", "+15 Mana", dots between): each number in color c, and room between them in place of Daylight UI's dots.
function Style.GainText(s, c)
    return (Style.PlainText(s):gsub("  \194\183  ", "    "):gsub("%+%d+", "|cff" .. Style.ToHex(c):sub(2) .. "%0|r"))
end

end

-- == The data bar's line (D22, docs/tasks/databar-page.yaml) ==
--
-- size is Daylight UI's own thickness (DataBar.lua LINE_PX), so its line starts as it was. slant is how far each bent end reaches, in Daylight
-- UI's units: half the bar's default height.

Style.DATABAR = {
    forms = { { "daylight", "Daylight UI's" }, { "slanted", "Slanted" } },
    size = 3, slant = 12,
    looks = { { "leaning", "Leaning strip" }, { "page", "Page foot" }, { "lettering", "Lettering only" }, { "daylight", "Daylight UI's" } },
}

-- The data bar's comic looks (DataBarLook.lua; Study 074), in physical px. lift: how far the bar stands off the screen's edge past its lines.
-- foot: the line under the pointed-at text, inset its ink's room round it with no strip. face and clock: the texts' and the middle one's
-- letters. empty: what is worn off the shield. bad and warn: the shield of gear about to break and of worn gear.
Style.DATABAR_LOOK = { lift = 1, foot = 3, inset = 2, face = "AsapCondensed600", clock = "AsapCondensed600Italic",
    empty = Style.Hex("4a4c58"), bad = Style.BAD, warn = Style.COMIC.gold }

-- The databar settings as defaults. lineSource "auto": Daylight UI's line keeps the color it has (Shells.lua's, or its accent), the slanted one
-- takes the class color. lineAlpha below 0: the opacity that goes with the color.
function Style.DataBarDefaults()
    local g, C, P = Style.GRAPHITE, Style.COMIC, Style.PLACARD
    local function own(c) return { c[1], c[2], c[3] } end
    return { lineForm = "daylight", lineSize = Style.DATABAR.size, lineSlant = Style.DATABAR.slant, lineAlpha = -1,
        lineSource = "auto", lineColor = { g[1], g[2], g[3] },
        look = "leaning", lean = 0.3, stripColor = own(C.well), stripAlpha = 1, inkColor = own(C.ink), inkSize = P.ink,
        rimColor = own(C.white), rimSize = P.white, dropColor = own(C.drop.color), dropAlpha = C.drop.alpha, dropSize = P.x,
        plateColor = own(C.button.lit), plateAlpha = 1, iconSource = "class", iconColor = own(C.gold), textSource = "comic",
        textColor = own(C.text), textFace = "comic" }
end

-- == The AFK screen (AfkLook.lua) ==
--
-- Sizes and places are px on a page 2560 by 1440 px. layers: { key, color, opacity (nil: it has its owner's), from }; from "class": the
-- class's color, color for a class not known. time: how long a piece takes to come in, in seconds. art: the bottom of the world's dimming, the top of it as
-- a share of that and how far up its dots come. lines: a card's ink and white lines and its shadow; big: the panel's, slim: a tag's.
-- wraps: how much of its lines' room a wrapped text can count on, least: the share of its size it may shrink to.
-- steps: when each piece starts to come in and from how far, in shares of the time a piece takes and px; Dim comes with the screen.

do
local C = Style.COMIC
local BLACK, INK = Style.Hex("08090c"), C.ink

local function lines(ink, white, x, y, alpha)
    return { ink = ink, white = white, x = x, y = y, shadow = C.drop.color, shadowAlpha = alpha }
end

Style.AFK = {
    page = { 2560, 1440 }, time = 0.35,
    layers = {
        { "Dim", BLACK, 1 },
        { "Panel", C.panel, 1, "class" },
        { "Figure", C.white, 1 },
        { "Name", C.paper, 1 },
        { "NameText", INK, 1 },
        { "Level", Style.Hex("262832"), 1 },
        { "LevelText", C.text, 1 },
        { "Tag", C.gold, 1 },
        { "TagText", INK, 1 },
        { "Cloud", C.white, 1 },
        { "Clock", Style.Hex("ffc21f"), 1 },
        { "Card", C.panel, 0.97 },
        { "Label", Style.Hex("bdb7a6"), 1 },
        { "Text", C.text, 1 },
        { "Fact", C.paper, 1 },
        { "FactHead", Style.Hex("a3660a"), 1 },
        { "FactText", INK, 1 },
        { "FactBurst", Style.Hex("ffdf49"), 1 },
        { "FactDots", Style.Hex("e9a800"), 1 },
        { "FactNumber", C.white, 1 },
        { "Hint", C.text, 0.92 },
        { "Line", C.ink },
        { "Edge", C.white },
    },
    art = { bottom = 0.74, top = 0.51, dots = 0.55, dotsAlpha = 0.72 },
    lines = lines(4.5, 2.5, 6, 8, 0.55), big = lines(6, 3, 10, 14, 0.5), slim = lines(4.5, 2.5, 0, 0, 0),
    wraps = 0.88, least = 0.6, dots = 0.95, light = 0.35, bob = { away = 4, pace = 1.6, after = 1 },
    steps = { Panel = { 0.3, -110, 0 }, Figure = { 0.6, -190, 0 }, Name = { 0.8, -90, 0 }, Level = { 1.4, 0, 22 }, Tag = { 1.6, 0, -22 },
        Clock = { 1.3, 80, 0 }, Card = { 1.5, 80, 0 }, Fact = { 1.7, 80, 0 }, Hint = { 2.3, 0, 0 } },
}

-- Layer l's color and opacity for a player of class token, and a second, lighter color for its dots.
function Style.AfkLayer(l, token)
    local color, alpha = l[2], l[3] or 1
    if l[4] == "class" then
        local pair = Style.MaterialPair("class", token)
        if pair then return pair[2], alpha, pair[1] end
        color = Style.ClassColor(token)
    end
    return color, alpha, Style.Mix(color, C.white, Style.AFK.light)
end
end

-- == The beating burst (Look/PowBurst.lua; Study 101) ==
--
-- In letter heights. half and high: from its words' end to its side and from its middle to its top. box: what its picture has round that. tilt in
-- radians. dots and shine: how much darker and whiter than its color and its letters. The rest is how it lands, beats and goes: { from, to, seconds,
-- smoothing }, for a Normal speed of normal s but for the beat. come: the seconds it fades in. most: how many beat at once.
Style.POW = {
    half = 0.62, high = 1.12, box = 1.28, tilt = 0.1, dots = -0.16, shine = 0.45, come = 0.04, normal = 0.2, most = 6,
    letters = Style.Hex("ffc21f"), red = Style.Hex("e5302a"), blue = Style.Hex("2f6fe0"),
    steps = { { 2.2, 0.95, 0.09, "IN" }, { 0.95, 1.14, 0.06, "OUT" }, { 1.14, 1, 0.1, "IN_OUT" } },
    beat = { { 1, 1.075, 0.25, "OUT" }, { 1.075, 0.925, 0.5, "IN_OUT" }, { 0.925, 1, 0.25, "IN" } }, go = { { 1, 0.5, 0.13, "IN" } },
}

-- A boss's end (Popups/BossDown.lua; Study 100): the seconds it stays and those before its name comes, and how far the name stands under the
-- burst, in the letters' size. again: one another banner drove away sooner than this comes back after it. home: its place from the middle of
-- the screen, in Daylight UI's units.
Style.BOSS_DOWN = { lasts = 4, name = 0.24, under = 1.75, again = 2, home = { x = 0, y = 330 } }

-- A won roll's burst: its letters as a share of its card's width, and its middle from the card's lower right corner, in letters' sizes.
Style.ROLL_WON = { word = "Mine!", letters = 0.15, x = 0, y = 0.35 }

-- == The combat text (Popups/CombatText.lua; Study 090) ==
--
-- Sizes and places are px on a screen 1440 px high, times seconds. looks: { id, name }. layers: { key, label, color, the looks that have it },
-- each color a setting. face: the letters. fits: how wide a number is taken to be, in letter heights, where the game hides it.
--
-- move: how a line lives. fade: its way in and out, push: how long the older ones take to make room, rise and climb: how far it comes up
-- and how fast it goes on, late: how much longer a critical one stays, most: the lines one stream has, rings: the outlines that open at once.
-- streams: how far a line goes right for each px it goes up, how its text hangs, and its place from the middle of the screen, in the units
-- Preset.lua's places have: off the outer end of the player frame, clear of every bar. over: how far the lines on an enemy start over the
-- middle of its nameplate.
--
-- drawn, by look: hit, crit and miss each { letters, the room a line takes }, crit a slam's and miss one with no burst. tag: { side, height }
-- added to the letters. burst: a slam's room beside the letters and half its height, in letter heights. own: what a critical hit is there.

do
local C = Style.COMIC
local WHITE, GOLD, GREEN = Style.Hex("ffffff"), C.gold, Style.Hex("6fe07a")

Style.COMBAT_TEXT = {
    looks = { { "ink", "Ink letters" }, { "tags", "Paper tags" }, { "basic", "Basic" } },
    foes = { { "target", "At your target's nameplate" }, { "all", "At every enemy's nameplate" }, { "spot", "At one spot on the screen" },
        { "off", "Off" } },
    beside = { { "sides", "Left and right in turn" }, { "right", "Out to the right" }, { "list", "A list at the right" } },
    crits = { { "pow", "The look's own" }, { "slam", "Slam" } }, words = { { "pow", "Beating burst" }, { "plain", "Letters" } },
    numbers = { { "full", "Full (1,230)" }, { "short", "Short (1.2K)" } },
    size = { 0.5, 2 }, critSize = { 0.5, 2 }, time = { 0.6, 4 }, critTime = { 0.6, 6 }, over = { -60, 200 },
    layers = {
        { "Hit", "Your hits", WHITE, "ink basic" },
        { "HitTag", "Your hits' tag", C.paper, "tags" },
        { "Crit", "Critical hits", GOLD, "ink tags basic" },
        { "PowBurst", "Critical hits' burst and back tag", Style.POW.red, "ink tags", when = { "crits", "pow" } },
        { "WordBurst", "Ready abilities' beating burst", Style.POW.blue, "ink tags basic", when = { "words", "pow" } },
        { "CritBurst", "Critical hits' slam", Style.Hex("ff7a1a"), "ink tags basic", when = { "crits", "slam" } },
        { "CritHeart", "Inside of critical hits' slam", Style.Hex("fff3a8"), "ink tags basic", when = { "crits", "slam" } },
        { "Heal", "Healing", GREEN, "ink tags basic" },
        { "Hurt", "Damage you take", Style.Hex("ff6a5c"), "ink basic" },
        { "HurtTag", "Damage you take, tag and burst", C.plate.color, "ink tags basic", when = { "crits", "slam", but = "ink tags" } },
        { "HurtText", "Words on what you take", WHITE, "tags" },
        { "MissTag", "Misses' burst", C.well, "ink tags basic" },
        { "MissText", "Words on misses", Style.Hex("d8d2c2"), "ink tags basic" },
        { "Heart", "Inside of slams on you", Style.Hex("fffdf4"), "ink tags basic", when = { "crits", "slam" } },
        { "Ink", "Words on tags", C.ink, "tags" },
        { "Holy", "Holy hits", Style.Hex("fff08a"), "ink tags basic", when = { "schools", true } },
        { "Fire", "Fire hits", Style.Hex("ff8a2b"), "ink tags basic", when = { "schools", true } },
        { "Nature", "Nature hits", Style.Hex("a6e64a"), "ink tags basic", when = { "schools", true } },
        { "Frost", "Frost hits", Style.Hex("6cc8ff"), "ink tags basic", when = { "schools", true } },
        { "Shadow", "Shadow hits", Style.Hex("b088ff"), "ink tags basic", when = { "schools", true } },
        { "Arcane", "Arcane hits", Style.Hex("ff8fe0"), "ink tags basic", when = { "schools", true } },
        { "Note", "Short messages", WHITE, "ink tags basic", source = "noteSource" },
        { "Warn", "Warnings", C.plate.color, "ink tags basic" },
    },
    -- The bit the game gives each kind of magic in a report. A hit of more than one is in the first one's color.
    schools = { { 2, "Holy" }, { 4, "Fire" }, { 8, "Nature" }, { 16, "Frost" }, { 32, "Shadow" }, { 64, "Arcane" } },
    -- A short message (ShortMessages.lua; Study 096): the seconds it comes and goes in, the shares of its size on the way, and the share of
    -- each movement after which it turns back. stays: how long it holds its last size, for Daylight UI to take it away.
    note = { come = 0.16, from = 0.35, over = 1.1, go = 0.18, swell = 1.1, to = 0.6, turn = 0.6, stays = 0.1 },
    face = "AsapCondensed700Italic", fits = 2.5,
    move = { fade = 0.22, come = 0.1, push = 0.12, most = 6, bursts = 6, normal = 0.2 },
    -- Where your hits go beside a nameplate, by setting beside. from: the nameplate's side it is measured from, or its middle. out and up: px to the
    -- outside and over the nameplate's middle. A lane's hits take way, dir to the left or right, and are written away from the nameplate. spot: a
    -- critical one's own place. half: half a nameplate's width where there is none to hang on. mark: the room of a quest's count at its left.
    places = {
        sides = { { from = "RIGHT", out = 15, up = 10, way = "bow", dir = 1 }, { from = "LEFT", out = 15, up = 10, way = "bow", dir = -1 },
            spot = { from = "CENTER", out = 0, up = 140 } },
        right = { { from = "RIGHT", out = 15, up = -8, way = "over", dir = 1 }, spot = { from = "RIGHT", out = 130, up = 110 } },
        list = { { from = "RIGHT", out = 17, up = -30, way = "list", dir = 1 }, spot = { from = "LEFT", out = 144, up = 82 } },
        half = 135, mark = 72,
    },
    -- How far out and up a hit is at share p of a way: out[1] p + out[2] p², and up alike. still: it moves only to make room.
    ways = { bow = { out = { 0, 34 }, up = { 150, 0 } }, over = { out = { 140, 0 }, up = { 170, -270 } }, list = { out = { 18, 0 }, up = { 150, 0 }, still = true } },
    -- A ready ability's beating burst: its letters over its plain size.
    pow = { word = 1.18 },
    -- A critical hit as its look has it: z its letters in px, and beside that of one on you. In letter heights, high: half its height, and side: how
    -- far it goes past the number. beats: it beats on once it has landed. A ripped tag's number and its small word are turned by tilt and turn, and
    -- that word stands x right of the number and y up, z high.
    own = {
        pow = { z = 50, beside = 0.62, high = Style.POW.high, beats = true },
        ripped = { z = 44, beside = 0.62, high = 0.98, side = 1.25, beats = true, tilt = 0.087, call = { words = "CRIT!", x = 0.66, y = 0.84, z = 0.34, turn = -0.122 } },
        strokes = { z = 48, beside = 0.62, high = 0.62, side = 1.05 },
    },
    -- A miss on its dark burst, in every look: its letters and the room it takes.
    miss = { 16, 46 },
    streams = { foe = { side = 0 }, hit = { home = { x = 0, y = 230 } }, hurt = { side = -1, home = { x = -150, y = 98.5 } },
        heal = { side = 1, home = { x = 150, y = 98.5 } } },
    arc = { high = 180, bow = 44 },
    box = { 130, 30 },
    drawn = {
        ink = { hit = { 26, 29 }, crit = { 58, 70 }, miss = { 21, 25 }, outline = "THICKOUTLINE", heavy = 0.095, burst = { 0.5, 0 }, own = "pow" },
        tags = { hit = { 20, 33 }, crit = { 42, 62 }, miss = { 17, 29 }, outline = "", tag = { 10, 7 }, critTag = { 19, 13 }, burst = { 0.45, 0.5 }, own = "ripped" },
        basic = { hit = { 24, 27 }, crit = { 54, 66 }, miss = { 19, 23 }, outline = "THICKOUTLINE", heavy = 0.08, burst = { 0.5, 0 }, own = "strokes" },
    },
    lines = { ink = 2.5, white = 0, x = 3, y = 4, lean = 0.32, inkColor = C.ink, whiteColor = C.white, shadow = C.drop.color, shadowAlpha = C.drop.alpha },
    slam = { steps = { { 3.1, 1, 0.1, "IN" }, { 1, 0.86, 0.05, "OUT" }, { 0.86, 1.06, 0.08, "IN_OUT" }, { 1.06, 1, 0.07, "IN_OUT" } }, come = 0.05, lands = 0.1,
        holds = 0.3, shake = { 7, 4, 0.24, 95 }, opens = 0.09, from = 0.6, goes = { 0.2, 0.42 }, swell = 0.12, body = 0.82, flat = 0.62 },
}

-- The combattext settings as defaults. size is a share of the drawn one, critSize a critical one's on top, time how long a line stays in s, over the px of Style's over.
function Style.CombatTextDefaults()
    local out = { enabled = true, look = "ink", foes = "target", hurt = true, heal = true, misses = true, notes = true, noteSource = "class", numbers = "full", schools = false, size = 1, critSize = 1, time = 1.8,
        critTime = 2.6, beside = "sides", crits = "pow", words = "pow", over = 30, alpha = 1 }
    for _, l in ipairs(Style.COMBAT_TEXT.layers) do out[l[1] .. "Color"] = { l[3][1], l[3][2], l[3][3] } end
    return out
end
end

-- == The first-time setup (Setup/; Study 093) ==
--
-- tile: the one flat color behind every picture. picture: what the sample things in them are drawn in: grass, road, lake and tree the map's,
-- enemy a hostile bar, well the empty part of a bar, quests and meter the grounds of those windows, line a sample's ink line and white the white one outside it, px as
-- drawn. corner: the side of the area a shape's points are measured from.
do
local H, C = Style.Hex, Style.COMIC
Style.SETUP = {
    tile = H("29396f"),
    picture = { grass = H("55693a"), road = H("b99a62"), lake = H("3c608a"), tree = H("405030"), enemy = H("e0331c"), well = C.well, dim = H("aeb6d8"),
        quests = H("26356c"), meter = H("141c40"), line = 2.5, white = 1, drop = 4, corner = 8 },
}
end

-- == Speech bubbles (Windows/Bubble.lua; Study 098, direction 1b) ==
--
-- As drawn for words high px high; everything but the lines grows with them. shaped: the looks that give each kind of talk a shape and paper
-- of its own (forms, grounds, shades). ends: a leaning panel's colored end, cap px wide. drop: its shadow's place.
--
-- faces: the letters of most talk, of a yell and of a creature's whisper: { font, their size as a share of high }. own: their sizes in the
-- font the player picked for headings. ratio: how many times as wide as high the words run. wide: the longest word that is not cut, in px.
-- tag: the name's, turn: how far it is turned, over: how far it stands over the body's top, and single: how much more over
-- one line of words.
--
-- line: a line's thickness, and heavy how much thicker it is at the lower right, as a brush leaves it: { x, y }. edge: a dark look's white
-- line. dash: a whisper's. shade: how far the darker paper reaches in from the lower right, { x, y }, party: party talk's, all in px.
-- layers: { key, color, opacity }. text: the words' colors { key, name, color, the looks that have it }, each a setting <key>Color.

do
local C = Style.COMIC
local PAPER, DARK = "balloon shapes names", "lean dark"

Style.BUBBLE = {
    high = 22, cap = 9, drop = { 5, 6 }, ratio = 3.3, wide = 330,
    looks = { { "names", "Shapes with a name tag" }, { "shapes", "A shape for each kind" }, { "balloon", "Classic balloon" },
        { "lean", "Leaning panel" }, { "dark", "Dark balloon" } },
    shaped = { shapes = true, names = true },
    forms = { yell = "burst", npc = "parchment", emote = "box", whisper = "whisper" },
    grounds = { yell = "Yell", npc = "Npc", whisper = "Whisper" },
    shades = { say = "PaperShade", yell = "YellShade", party = "Party", npc = "NpcShade", emote = "PaperShade" },
    ends = { yell = "YellEnd", party = "Party", npc = "NpcEnd", whisper = "NpcEnd" },
    words = { say = "Say", yell = "Yell", party = "Party", npc = "Npc", emote = "Emote", whisper = "Whisper" },
    faces = { words = { "BalsamiqSans700Italic", 0.95 }, yell = { "Bangers400", 1.4 }, whisper = { "BalsamiqSans700Italic", 0.77 } },
    own = { words = 1, yell = 1.2, whisper = 0.82 },
    tag = { words = 15, high = 21, pad = 9, line = 1.8, heavy = { 1.4, 1.8 }, turn = 0.055,
        single = 5, over = { balloon = 4, whisper = 4, burst = 5, parchment = 4, box = 5 } },
    line = 2.2, heavy = { 2, 2.5 }, edge = 2.5, dash = 1.3, shade = { 3, 4 }, party = { 4.5, 6 },
    layers = {
        { "Paper", C.paper, 1 },
        { "PaperShade", Style.Hex("ecd9ae"), 1 },
        { "Yell", Style.Hex("ffd83a"), 1 },
        { "YellShade", Style.Hex("ffb01f"), 1 },
        { "Npc", Style.Hex("efd9a0"), 1 },
        { "NpcShade", Style.Hex("d3ae63"), 1 },
        { "Whisper", Style.Hex("e9e4d8"), 1 },
        { "WhisperLine", Style.Hex("33343c"), 1 },
        { "Dark", C.panel, 1 },
        { "DarkShade", Style.Hex("0a0f26"), 1 },
        { "Line", C.ink, 1 },
        { "Edge", C.white, 1 },
        { "Party", Style.Hex("6fa8ff"), 1 },
        { "YellEnd", Style.Hex("ff5a4c"), 1 },
        { "NpcEnd", C.gold, 1 },
        { "Shadow", C.drop.color, 0.8 },
        { "Tag", C.gold, 1 },
    },
    text = {
        { "TextSay", "Say words", C.ink, PAPER },
        { "TextYell", "Yell words", Style.Hex("c8170f"), PAPER },
        { "TextParty", "Party words", Style.Hex("1f56b8"), "balloon" },
        { "TextNpc", "NPC words", C.ink, PAPER },
        { "TextWhisper", "NPC whispers", Style.Hex("33343c"), PAPER },
        { "TextEmote", "Emote words", Style.Hex("a8480f"), PAPER },
        { "DarkSay", "Say words on dark", C.text, DARK },
        { "DarkYell", "Yell words on dark", Style.Hex("ff6a5c"), DARK },
        { "DarkParty", "Party words on dark", Style.Hex("8fb8ff"), DARK },
        { "DarkNpc", "NPC words on dark", Style.Hex("ffe27a"), DARK },
        { "DarkWhisper", "NPC whispers on dark", Style.Hex("c9cee0"), DARK },
        { "DarkEmote", "Emote words on dark", Style.Hex("ff9d5c"), DARK },
    },
}
end

-- The bubbles settings as defaults (D42).
function Style.BubbleDefaults()
    local out = { look = "names", capitals = false }
    for _, l in ipairs(Style.BUBBLE.text) do out[l[1] .. "Color"] = { l[3][1], l[3][2], l[3][3] } end
    return out
end

-- == Color presets (Study 092; Look/Palette.lua) ==
--
-- SHADES: the look's shared colors. Each is { setting, label, tooltip, the colors above that are this one }. deep: the colors that are its
-- dark half, stray: colors above that a preset with one of its own turns into it, lit: those that are it under the pointer. The colors above
-- are Dark Mode's. Palette.lua puts the player's own, or their preset's, in their place. Class colors are in no list.
-- PRESETS: { id, name, tooltip, the settings it has a value of its own for }. The first is the default.
-- PRESET: deep and lit make those shades of a color. bar and dots are the luminance of a title bar in a class's color and of its dots, which
-- lie over share of it at pitch px, at most across of them. custom, foot and footSize are the first values of the settings of those names.

do
local BLUE, GOLD, PAPER = Style.Hex("2f80ff"), Style.Hex("ffc21f"), Style.Hex("fff3d6")
local ACCENTS = { ["color.gold"] = GOLD, ["color.paper"] = PAPER, ["color.good"] = Style.Hex("4fdc62"), ["color.red"] = Style.Hex("e2321b"), ["color.blue"] = BLUE }
local NIGHT = { ["color.ground"] = Style.Hex("10173a"), ["color.side"] = Style.Hex("141c44"), ["color.strip"] = Style.Hex("1a2450"),
    ["color.head"] = Style.Hex("2b3a7a"), ["color.button"] = Style.Hex("2a3872"), ["color.field"] = Style.Hex("070a1a"),
    ["color.quiet"] = Style.Hex("bcc3e6"), ["color.off"] = Style.Hex("7079a6") }
local HEADERS = { ["bar.source"] = "class", ["box.source"] = "class" }

local function all(...)
    local out = {}
    for _, t in ipairs({ ... }) do for k, v in pairs(t) do out[k] = v end end
    return out
end

Style.SHADES = {
    { "color.ground", "Background", "Windows, panels and empty bars.", { "15161a" } },
    { "color.side", "Side panes", "The panes beside a window's main part, and every other row of a list.", { "1b1c21", "1c1d22" } },
    { "color.strip", "Strips and boxes", "A window's foot, its boxes, and its title strip while Title bars is Plain.", { "22242b" } },
    { "color.head", "Plain box headers", "The headers of boxes while Box headers is Plain.", { "30333d", "34363f" } },
    { "color.button", "Buttons", "Buttons that are not a window's main one.", { "2a2c35" }, lit = { "363944", "2b2d36" } },
    { "color.field", "Boxes you type in", "Boxes you type in, empty slots and the dark of a bar.", { "0b0c0e", "0b0d0f" } },
    { "color.quiet", "Quiet words", "Labels and objectives.", { "bdb7a6" } },
    { "color.off", "Words at rest", "Empty slots, missing enchants and locked talents.", { "6f6e69", "6b6d78" } },
    { "color.gold", "Gold", "Title tags, main buttons and quest badges.", { "ffcf49" } },
    { "color.paper", "Paper", "Name tags and zone names.", { "f5f3ea" }, stray = { "ff8dbd" } },
    { "color.good", "Green", "Ready, done and friendly.", { "6fe07a" } },
    { "color.red", "Red", "Enemies, warnings and danger.", { "c93a32", "c9352f", "e8443a", "e53439", "e8574c", "c8473d" }, deep = { "a32a24", "7d1f1b" },
        stray = { "b58cff" } },
    { "color.blue", "Blue", "Mana and world quests.", { "3f7ff0" }, stray = { "8a4fd8", "4fd2ee" } },
}

for _, p in ipairs(Style.SHADES) do p.color = Style.Hex(p[4][1]) end

Style.ACCENTS = ACCENTS
Style.TitleBar, Style.BoxHead, Style.Foot = false, false, false    -- set by Palette.lua

Style.PRESETS = {
    { "full", "Full color", "Night-blue ink, title bars and headers in your class color, and a darker band along each bar.",
        all(ACCENTS, NIGHT, HEADERS, { ["foot.opacity"] = 0.3 }) },
    { "headers", "Class headers", "Black ink, with title bars and headers in your class color.", all(ACCENTS, HEADERS) },
    { "night", "Night ink", "Night-blue ink with plain title bars.", all(ACCENTS, NIGHT) },
    { "dark", "Dark Mode", "Black ink with plain title bars and softer colors.", {} },
}

Style.PRESET = { deep = 0.65, lit = 0.1, bar = 0.05, dots = 0.085, custom = Style.Mix(BLUE, Style.COMIC.ink, 0.55), foot = Style.Hex("080a28"),
    footSize = 0.34, share = 0.55, pitch = 7, across = 64 }
end

-- A dark shade of color c in c's own hue, its luminance at most light. A pale color is made fuller first,
-- or its shade would be gray, and a pure one a little less full. A gray stays gray.
function Style.Dusk(c, light)
    local top = math.max(c[1], c[2], c[3])
    if top <= 0 then return { 0, 0, 0 } end
    local full = 1 - math.min(c[1], c[2], c[3]) / top
    local more = full > 0 and math.min(0.85, math.sqrt(full)) / full or 1
    local function at(k)
        local out = {}
        for i = 1, 3 do out[i] = k * top * (1 - (1 - c[i] / top) * more) end
        return out
    end
    if Style.Light(at(1)) - 0.05 <= light then return at(1) end
    local lo, hi = 0, 1
    for _ = 1, 10 do
        local k = (lo + hi) / 2
        if Style.Light(at(k)) - 0.05 > light then hi = k else lo = k end
    end
    return at(lo)
end

-- Class color c darkened toward ink until its luminance is at most light, so that pale words read on it.
function Style.Sink(c, light)
    local ink, k, out = Style.COMIC.ink, 0.2, c
    while Style.Light(out) - 0.05 > light and k < 0.95 do
        k = k + 0.02
        out = Style.Mix(c, ink, k)
    end
    return out
end
