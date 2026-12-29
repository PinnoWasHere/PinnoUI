-- PinnoUI's totem timers (Study 042-B B Graphite Instrument; docs/tasks/p2-totems.yaml): the
-- game's timers as Daylight UI places and dresses them above its player frame, wearing a graphite
-- housing of PinnoUI's. It ships off behind its own switch (totems.enabled).
--
-- Daylight UI keeps everything the timers do: the game's order (fire, earth, water, air), the
-- times, expiry and removal, the right click that destroys a totem, the mover, size, gap, the
-- time's place and size, the sweep, the fade and whether edges take the element's color. PinnoUI
-- draws only on two frames of its own on each timer. Nothing of the game's is set, hooked, moved or
-- reparented, and no field is written on a game frame; the pass follows Daylight UI's own
-- (Daylight.Totems.OnSkin), which runs after each of the game's timer updates.
--
-- The housing, from the outside in: a hard drop, a faint glow in the element's color, the
-- graphite perimeter over Daylight UI's edge, and under the icon a pigment strip in the element's
-- pair, so the element reads through the dark housing. Sizes are physical px, as Daylight UI's
-- 2 px edge is, so the default perimeter covers that edge exactly.
--
-- The perimeter and strip sit a level over Daylight UI's edge and under its time text. The drop
-- and glow sit a level under the icons, so a neighbour's icon and sweep always draw over them.
-- Sideways, every piece stops halfway to the next timer, so Daylight UI's layout never changes.
-- Where halfway falls short of Daylight UI's own edge, the housing still covers that edge, and it
-- never reaches the next icon.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry = ns.Daylight, ns.Style, ns.Render, ns.Geometry
local S = Style.TOTEMS

local M = {}
ns.Totems = M

local function get(key) return ns.Get("totems." .. key) end

local function plain(...)
    local f = rawget(_G, "issecretvalue")
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) ~= "number" or (f and f(v)) then return false end
    end
    return true
end

local function num(key, fallback)
    local v = get(key)
    return plain(v) and v == v and v or fallback
end

local function rgb(key, fallback)
    local v = get(key)
    if type(v) == "table" and plain(v[1], v[2], v[3]) then return { v[1], v[2], v[3] } end
    return fallback
end

local on = false
local byElement = true          -- Daylight UI's "Color by element", read once per pass
local houses = setmetatable({}, { __mode = "k" }) -- timer button -> its housing

function M.State() return on and "on" or "off" end

-- The housings made so far (button -> { frame, back, edge, pigment, glow, shadow }). A layer is
-- nil until it first draws. Read only.
function M.Houses() return houses end

function M.Available() return Daylight.Totems.Available() end

-- A timer's icon frame and texture, as Daylight UI reads them (Totems.lua skinTotem), or nil.
local function iconOf(btn)
    local icon = type(btn) == "table" and btn.Icon
    local tex = type(icon) == "table" and (icon.Texture or icon.texture)
    if type(tex) ~= "table" or not tex.GetObjectType or not icon.GetFrameLevel then return nil end
    return icon, tex
end

-- A timer's plain slot: its slot field, or its ID when it has no slot field. A secret is
-- rejected before anything compares it.
local function slotOf(btn)
    local slot = btn.slot
    if plain(slot) then return slot end
    if type(slot) ~= "nil" or not btn.GetID then return nil end
    slot = btn:GetID()
    if plain(slot) then return slot end
    return nil
end

-- The element of a timer's slot (1 fire, 2 earth, 3 water, 4 air), or nil.
local function element(btn)
    local i = slotOf(btn)
    return i and S.elements[i] or nil
end

-- Daylight UI's edge, in physical px (Totems.lua BORDER_PX).

local NATIVE_EDGE = 2

-- A timer's sideways room, in its units. side is whole physical px to halfway to the next timer,
-- rounded down. cover is Daylight UI's edge, which the perimeter always covers, short of the
-- next icon. Daylight UI makes each timer its icon plus its edges and gap wide, rounded to whole
-- units, and the game lays them spacing apart (Totems.lua TimerWidth). An icon width that is not
-- a positive number reads as 22, the width Daylight UI falls back on while the game has not laid
-- the timer out (Totems.lua fitTimer), and an unreadable timer width as Daylight UI's
-- narrowest, at no gap and rounded down.
local function room(btn, icon)
    local unit = Geometry.Px(btn, 1)
    if not (plain(unit) and unit > 0) then return 0, 0 end
    local T = NATIVE_EDGE * unit
    local tf = btn:GetParent()
    local spacing = type(tf) == "table" and tf.spacing
    if not plain(spacing) then spacing = -6 end
    local iw = icon:GetWidth()
    if not (plain(iw) and iw > 0) then iw = 22 end
    local bw = btn:GetWidth()
    if not (plain(bw) and bw > 0) then bw = iw + 2 * T - spacing - 0.5 end
    local between = math.max(0, bw + spacing - iw)
    local side = math.floor(between / 2 / unit + 1e-6) * unit
    return side, math.min(T, between)
end

local SIDES = { "top", "bottom", "left", "right" }

-- A layer's four strips on holder, made the first time the layer draws.
local function four(h, key, holder, layer, sub)
    local s = h[key]
    if s then return s end
    s = {}
    for _, k in ipairs(SIDES) do s[k] = Render.Solid(holder, layer, sub) end
    h[key] = s
    return s
end

local function make(btn, set)
    local h = { frame = CreateFrame("Frame", nil, btn), back = CreateFrame("Frame", nil, btn) }
    set[btn] = h
    return h
end

-- Shows or hides one of the housing's textures. Daylight UI sets every texture under a timer it
-- dresses for the first time to alpha 0, so each pass sets the region's own alpha back, before
-- its paint: a texture has one alpha, and the paint's must win.
local function put(t, shown)
    t:SetAlpha(1)
    t:SetShown(shown)
end

local function hide(s)
    if not s then return end
    for _, k in ipairs(SIDES) do
        s[k]:ClearAllPoints()
        put(s[k], false)
    end
end

-- The ring of strips h[key], drawn on holder, round f's inside (inset true) or outside, wx deep
-- at the sides and wy deep at the top and bottom, in c at alpha a.
local function ring(h, key, holder, f, layer, sub, wx, wy, c, a, inset)
    if a <= 0 or (wx <= 0 and wy <= 0) then return hide(h[key]) end
    local s = four(h, key, holder, layer, sub)
    for _, k in ipairs(SIDES) do
        local t = s[k]
        t:ClearAllPoints()
        put(t, (k == "top" or k == "bottom") and wy > 0 or wx > 0)
        Render.Paint(t, c, a)
    end
    if inset then
        s.top:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        s.top:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, -wy)
        s.bottom:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, wy)
        s.bottom:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
        s.left:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -wy)
        s.left:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", wx, wy)
        s.right:SetPoint("TOPLEFT", f, "TOPRIGHT", -wx, -wy)
        s.right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, wy)
    else
        s.top:SetPoint("BOTTOMLEFT", f, "TOPLEFT", -wx, 0)
        s.top:SetPoint("TOPRIGHT", f, "TOPRIGHT", wx, wy)
        s.bottom:SetPoint("TOPLEFT", f, "BOTTOMLEFT", -wx, 0)
        s.bottom:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", wx, -wy)
        s.left:SetPoint("TOPRIGHT", f, "TOPLEFT", 0, 0)
        s.left:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -wx, 0)
        s.right:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, 0)
        s.right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", wx, 0)
    end
end

-- The hard drop: the housing's rect spread sx past each side, sp past the top and bottom, and
-- dropped d down, drawn only where the housing does not cover it.
local function drop(h, f, back, sx, sp, d, c, a)
    if a <= 0 or (sx <= 0 and sp + d <= 0) then return hide(h.shadow) end
    local s = four(h, "shadow", back, "BACKGROUND", -8)
    local shown = { bottom = sp + d > 0, left = sx > 0, right = sx > 0, top = sp > d }
    for _, k in ipairs(SIDES) do
        local t = s[k]
        t:ClearAllPoints()
        put(t, shown[k])
        Render.Paint(t, c, a)
    end
    local lift = math.min(0, sp - d)
    s.bottom:SetPoint("TOPLEFT", f, "BOTTOMLEFT", -sx, 0)
    s.bottom:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", sx, -sp - d)
    s.left:SetPoint("TOPRIGHT", f, "TOPLEFT", 0, lift)
    s.left:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -sx, 0)
    s.right:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, lift)
    s.right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", sx, 0)
    if shown.top then
        s.top:SetPoint("BOTTOMLEFT", f, "TOPLEFT", -sx, 0)
        s.top:SetPoint("TOPRIGHT", f, "TOPRIGHT", sx, sp - d)
    end
end

-- set: the housings btn's is kept in.
local function dress(btn, set)
    local icon, tex = iconOf(btn)
    if not icon then return end
    local h = set[btn] or make(btn, set)
    local f, back = h.frame, h.back

    -- The perimeter over Daylight UI's edge (icon + 1) and under its time text (icon + 3); the
    -- drop and glow under every timer's icon (icon - 1, the buttons' own level).

    local level = icon:GetFrameLevel()
    if plain(level) then
        f:SetFrameLevel(level + 2)
        back:SetFrameLevel(math.max(0, level - 1))
    end

    local px = function(key) return Geometry.Px(btn, math.max(0, num(key, S[key]))) end
    -- Sideways the perimeter keeps to the room, but never narrower than Daylight UI's edge
    -- under it.

    local side, cover = room(btn, icon)
    local E = px("edgeSize")
    local EX = math.min(E, math.max(side, cover))
    local pigmentAlpha = num("pigmentAlpha", 1)
    local P = ns.Switch("totems.pigment", true) and pigmentAlpha > 0 and px("pigmentSize") or 0
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", tex, "TOPLEFT", -EX, E)
    f:SetPoint("BOTTOMRIGHT", tex, "BOTTOMRIGHT", EX, -E - P)

    local e = byElement and element(btn) or nil
    local edge = rgb("edgeColor", S.edge)
    ring(h, "edge", f, f, "BORDER", 0, EX, E, edge, num("edgeAlpha", 1), true)

    local t = h.pigment
    if P > 0 then
        t = t or Render.Solid(f, "ARTWORK", 0)
        h.pigment = t
        t:ClearAllPoints()
        put(t, true)
        t:SetPoint("TOPLEFT", tex, "BOTTOMLEFT", 0, 0)
        t:SetPoint("BOTTOMRIGHT", tex, "BOTTOMRIGHT", 0, -P)
        local lo = e and rgb(e.key, e.lo) or edge
        local hi = e and rgb(e.key .. "End", e.hi) or edge
        Render.PaintPair(t, lo, hi, pigmentAlpha)
    elseif t then
        t:ClearAllPoints()
        put(t, false)
    end

    -- Sideways, the drop and glow keep to what the perimeter leaves of the room.

    local spare = math.max(0, side - EX)
    local function outer(v) return math.min(v, spare) end
    local G = e and px("glowSize") or 0
    local glow = e and rgb(e.key .. "Glow", e.lo) or edge
    ring(h, "glow", back, f, "BACKGROUND", 0, outer(G), G, glow, num("glowAlpha", S.glowAlpha), false)
    local sp = px("shadowSpread")
    drop(h, f, back, outer(sp), sp, px("shadowDrop"), rgb("shadowColor", S.shadow), num("shadowAlpha", S.shadowAlpha))
    f:Show()
    back:Show()
end

local function readElements() byElement = Daylight.Setting("ActionBars", "totemTimersElements") ~= false end

-- Every timer the game holds now, dressed. A timer the game hides takes its housing with it.
local function dressAll()
    if not on then return end
    local tf = rawget(_G, "TotemFrame")
    if type(tf) ~= "table" or not tf.GetChildren then return end
    readElements()
    for _, btn in ipairs({ tf:GetChildren() }) do Daylight.Run(dress, btn, houses) end
end

-- Houses the Settings Preview's timers (WorkspaceTotemsPreview.lua), each with a game timer's Icon and slot, on a
-- frame with TotemFrame's spacing. samples: their housings, kept apart from the game's timers'.
function M.PaintSample(timers, samples)
    readElements()
    for _, btn in ipairs(timers) do dress(btn, samples) end
end

local function stop()
    on = false
    Daylight.Totems.OnSkin(nil)
    for _, h in pairs(houses) do
        h.frame:Hide()
        h.back:Hide()
    end
end

-- Takes the timers, gives them back, or paints again after a setting changed. In a fight the
-- first take waits for its end, because Daylight UI sets its timers up only then (Bars.Refresh)
-- and a housing painted before would keep a recycled timer's old element.
function M.Apply()
    if not (ns.ModuleOn("totems") and Daylight.Totems.Available()) then return stop() end
    if not on and InCombatLockdown() then return Daylight.AfterCombat(M.Apply, "totems") end
    on = true
    if not Daylight.Totems.OnSkin(dressAll) then return stop() end
    dressAll()
end
