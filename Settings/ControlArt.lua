-- 059-J's controls as drawn: the Fuse's ember, the Engraved entry's rule, the elastic switch, the Hinge's field, chevron and list row.
-- PinnoUI's settings (Controls.lua) and Daylight UI's controls in the shared window look (WindowControls.lua) both draw from here.
--
-- Each function adds its pieces to list, a draw list for Render.Execute on a view of id "c", in px. Colors are tint names of the
-- list's context, each with its opacity beside it. Sizes are Style.KIT's at a local scale.

local _, ns = ...
if not ns.ready then return end

local Style, Layout, Media, Geometry = ns.Style, ns.Layout, ns.Media, ns.Geometry
local KIT = Style.KIT

local Art = {}
ns.ControlArt = Art

local floor = math.floor
local function round(n) return floor(n + 0.5) end

-- Style.KIT is 059-J's px times this (Style.SHELL).
Art.PX = 1.2

-- The local scale at which 059-J's px are region's UI units.
function Art.Scale(region) return 1 / (Geometry.Px(region, 1) * Art.PX) end

-- The tint from one name's color toward another's by share t, for a piece that lights under the pointer.
function Art.Toward(from, to, t)
    if t <= 0 then return from elseif t >= 1 then return to end
    return { a = from, to = to, by = t }
end

-- tint: a color's name, or Art.Toward's.
local function item(key, x, y, w, h, tint, alpha, layer, sub)
    return { key = key, host = "c", role = "body", layer = layer or "ARTWORK", sub = sub or 0,
        x = x, y = y, w = w, h = h, alpha = alpha or 1, tint = type(tint) == "table" and tint or { a = tint } }
end
Art.Item = item

-- An outline at x, y, n wide and h high (nil: square), rim t px, in tint at alpha a. layer: "ARTWORK" unless given.
local function outline(list, key, x, y, n, t, tint, a, h, layer)
    h = h or n
    list[#list + 1] = item(key .. "T", x, y, n, t, tint, a, layer, 1)
    if h <= t then return end                       -- one side is the whole of it
    list[#list + 1] = item(key .. "B", x, y + h - t, n, t, tint, a, layer, 1)
    list[#list + 1] = item(key .. "L", x, y + t, t, h - 2 * t, tint, a, layer, 1)
    list[#list + 1] = item(key .. "R", x + n - t, y + t, t, h - 2 * t, tint, a, layer, 1)
end
Art.Outline = outline

-- The ember's disc, core and glow, px at local scale s. grow: 0 at rest to 1 under the pointer.
function Art.EmberPx(s, grow, hot)
    local by, px = 1 + (KIT.emberHover - 1) * grow, Layout.Px
    return floor(px(KIT.ember, s) * by + 0.5), floor(px(KIT.emberCore, s) * by + 0.5),
        floor(px(hot and KIT.emberHotGlow or KIT.emberGlow, s) * by + 0.5)
end

-- The ember in a square gs px wide. ink: glow, fill and core with glowA, fillA and coreA. under: the glow's layer.
function Art.Ember(list, em, core, gs, ink, under)
    local at, off = floor(gs / 2) - floor(em / 2), floor((gs - core) / 2)
    local halo = item("glow", 0, 0, gs, gs, ink.glow, ink.glowA, under or "BACKGROUND", 0)
    local body = item("disc", at, at, em, em, ink.fill, ink.fillA, "ARTWORK", 0)
    local dot = item("core", off, off, core, core, ink.core, ink.coreA, "ARTWORK", 1)
    halo.file, body.file, dot.file = Media.SHAPES.emberGlow, Media.SHAPES.ember, Media.SHAPES.ember
    local n = #list
    list[n + 1], list[n + 2], list[n + 3] = halo, body, dot
end

-- The rule under rect r, px tall.
function Art.Rule(list, key, r, px, tint, a, layer)
    list[#list + 1] = item(key, r.x, r.y + r.h - px, r.w, px, tint, a, layer, 0)
end

-- The switch in box b (x, y, w): its rim edge px deep and its core, n px whole, grown to t (0 to 1).
-- ink: rim, rimA, core, coreA.
function Art.Switch(list, b, edge, n, t, ink)
    outline(list, "rim", b.x, b.y, b.w, edge, ink.rim, ink.rimA)
    n = round(n * t)
    if n <= 0 or n >= b.w then return end
    local off = floor((b.w - n) / 2)
    list[#list + 1] = item("core", b.x + off, b.y + off, n, n, ink.core, ink.coreA * t, "ARTWORK", 2)
end

-- The Hinge's field over rect r and its bottom rule, ink.px tall (nil: 1). ink: field, fieldA, edge, edgeA.
function Art.Hinge(list, r, ink)
    list[#list + 1] = item("field", r.x, r.y, r.w, r.h, ink.field, ink.fieldA, "BACKGROUND", 0)
    Art.Rule(list, "line", r, ink.px or 1, ink.edge, ink.edgeA)
end

-- The chevron, a V of 1 px steps cv px wide (0: none), its right end gap px in from rect r's; turned up while open. line: how
-- thick it is, in px (nil: 1).
function Art.Chevron(list, r, cv, gap, open, tint, a, line)
    if cv <= 0 then return end
    local x, half = r.x + r.w - gap - cv, floor(cv / 2)
    local y = r.y + round((r.h - half) / 2)
    for i = 0, half do
        local yy = open and (y + half - i) or (y + i)
        list[#list + 1] = item("chL" .. i, x + i, yy, 1, line or 1, tint, a, "ARTWORK", 1)
        list[#list + 1] = item("chR" .. i, x + cv - 1 - i, yy, 1, line or 1, tint, a, "ARTWORK", 1)
    end
end

-- A list row's marks, the row h px high at y: its seal at x, and picked the bar at its left and the seal's core.
-- px: seal, core, bar, and edge, how far in the bar starts (nil: 0). ink: mark, markA (picked), rest, restA. slot ends each key.
function Art.RowMarks(list, slot, x, y, h, px, picked, ink)
    if picked then list[#list + 1] = item("bar" .. slot, px.edge or 0, y, px.bar, h, ink.mark, ink.markA, "ARTWORK", 2) end
    local sy = y + floor((h - px.seal) / 2)
    outline(list, "seal" .. slot, x, sy, px.seal, 1, picked and ink.mark or ink.rest, picked and ink.markA or ink.restA)
    if not picked or px.core >= px.seal then return end
    local off = floor((px.seal - px.core) / 2)
    list[#list + 1] = item("core" .. slot, x + off, sy + off, px.core, px.core, ink.mark, ink.markA, "ARTWORK", 2)
end
