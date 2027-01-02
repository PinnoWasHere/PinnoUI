-- PenUltimate UI's totem timers: the game's timers as Daylight UI places and dresses them above its player
-- frame, in one of two looks (totems.look). Paper tags (Study 082 A) draws them as the buffs are drawn.
-- The graphite housing (Study 042-B B; docs/tasks/p2-totems.yaml) stands round Daylight UI's own icon.
--
-- A totem put down drops its timer in. When a totem goes, its timer ends as Global appearance, Endings says (Look/Ending.lua), and
-- the timers beside it hold their places until then and slide over.
--
-- Daylight UI keeps everything the timers do: the game's order (fire, earth, water, air), the
-- times, expiry and removal, the right click that destroys a totem, the mover, size, gap, the
-- time's place and size, the sweep, the fade and whether edges take the element's color. PenUltimate UI
-- draws only on frames of its own on each timer, and an animation carries a timer that drops in or slides. Of the
-- game's it sets only a timer's opacity, as the timer drops in. It hooks, places and reparents nothing and writes no
-- field on a game frame; the pass follows Daylight UI's own (Daylight.Totems.OnSkin), which runs after each of the
-- game's timer updates.
--
-- Paper tags lays AuraPaper's icon over the whole timer, its art exactly on the game's, so the frame
-- grows outwards and the timers stand further apart (Daylight.Totems.Room). The tag and rim take the
-- element's color, and the ink comes down over the art as the time runs out. Daylight UI's edge and
-- text frames are clear under it, and get their opacity back with the other look.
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

local Daylight, Style, Render, Geometry, AuraPaper, Ending, Passage = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.AuraPaper, ns.Ending, ns.Passage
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
local theirs = {}               -- Daylight UI's settings of the timers, read once per pass
local houses = setmetatable({}, { __mode = "k" }) -- timer button -> its housing

function M.State() return on and "on" or "off" end

-- The housings made so far (button -> { frame, back, edge, pigment, glow, shadow }, and under Paper tags
-- { host, art, over, time, paper (AuraPaper's parts) }). A layer is nil until it first draws. Read only.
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

-- The element of a timer's slot (1 fire, 2 earth, 3 water, 4 air), or nil, also while Daylight UI colors none.
local function element(btn)
    local i = theirs.elements and slotOf(btn)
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

local function house(btn, h, icon, tex)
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

    local e = element(btn)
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

-- == Paper tags ==

-- The Paper tags look of a timer of element e, or nil under the other look.
local function paperOf(e)
    if get("look") ~= "paper" then return nil end
    local P = ns.PlayerAuras.PaperLook(function(key, d)
        if key == "count" then return 0 end         -- a totem has no stacks
        local name = "paper" .. key:sub(1, 1):upper() .. key:sub(2)
        if type(d) == "table" then return rgb(name, d) end
        return math.max(0, num(name, d))
    end, { tagged = theirs.showTime, edge = e and rgb(e.key, e.lo) or rgb("paperColor", Style.AURA.paper.color) })
    if not theirs.swipe then P.drainAlpha = 0 end
    return P
end

-- An icon width that is not a positive number reads as 22, as in room.
local function artPx(f, iw)
    if not (plain(iw) and iw > 0) then iw = 22 end
    return Geometry.Snap(iw / Geometry.Px(f, 1))
end

-- The units a timer's Paper tags frame takes over Daylight UI's edge, on both sides (Daylight.Totems.Room).
local function apart(f, iw)
    local P = paperOf()
    if not P then return 0 end
    local art = artPx(f, iw)
    local W, _, out = AuraPaper.Around(P, art)
    return math.max(0, W + 2 * out - art - 2 * NATIVE_EDGE) * Geometry.Px(f, 1)
end

-- What AuraPaper asks of the client's aura buttons, for a frame of ours.
local Host = {
    SetDurationBar = function(self, bar) self.bar = bar end,
    ClearDurationBar = function(self) self.bar = nil end,
}

local TICK = 0.1        -- s between two writes of the time, as Daylight UI's

local up            -- slot -> how the timer of each totem down at the last pass looked (seen), nil before the first

local function makePaper(btn, h)
    local host = CreateFrame("Frame", nil, btn)
    for name, f in pairs(Host) do host[name] = f end
    h.host, h.art = host, Render.Icon(host)
    h.over = CreateFrame("Frame", nil, host)
    h.over:SetAllPoints(host)
    h.time = Render.Text(h.over)
end

-- The ink's bar runs on the totem's own time, which the client keeps for it while it is secret.
local function runInk(bar, slot)
    local d = slot and GetTotemDuration(slot)
    bar:SetShown(d ~= nil)
    if d then bar:SetTimerDuration(d, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.ElapsedTime) end
end

local function clear(parts, a)
    if not parts then return end
    parts.ring:SetAlpha(a)
    parts.top:SetAlpha(a)
end

-- Draws timer btn in look P. sample: { ring, top (Daylight UI's pieces), left, dur (s), text } of a preview's timer.
local function tag(btn, h, icon, tex, P, sample)
    local parts = sample or Daylight.Totems.Parts(btn, function(f) return f == h.frame or f == h.back or f == h.host end)
    if not parts then return end
    if not h.host then makePaper(btn, h) end
    h.frame:Hide()
    h.back:Hide()
    clear(parts, 0)
    h.parts = parts

    local host, px = h.host, Geometry.Px(btn, 1)
    local W, edge = AuraPaper.Around(P, artPx(btn, icon:GetWidth()))
    local level = icon:GetFrameLevel()
    if plain(level) then host:SetFrameLevel(level + 2) end
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT", tex, "TOPLEFT", -edge * px, edge * px)
    host:SetSize(W * px, W * px)
    host:Show()
    Render.SetIcon(h.art, tex:GetTexture())
    AuraPaper.Dress(host, h, { icon = h.art, cd = host, time = h.time, over = h.over, w = W * px, h = W * px,
        sample = { time = P.tagged or nil } }, P)

    local slot = slotOf(btn)
    if sample then
        h.time:SetText(sample.text)
        if host.bar then
            host.bar:SetMinMaxValues(0, sample.dur)
            host.bar:SetValue(sample.dur - sample.left)
        end
        return
    end
    if host.bar then Daylight.Guarded(runInk, host.bar, slot) end
    local wait = 0
    local function write()
        local words, was = Daylight.Totems.TimeText(btn, slot), up and up[slot]
        h.time:SetText(words)
        if type(was) == "table" and btn:IsShown() then was.words = words end
    end
    write()
    host:SetScript("OnUpdate", P.tagged and function(_, dt)
        wait = wait + dt
        if wait < TICK then return end
        wait = 0
        write()
    end or nil)
end

-- Takes Paper tags off a timer.
local function untag(h)
    if not h.host then return end
    h.host:Hide()
    clear(h.parts, 1)
end

-- == The pass ==

-- set: the housings btn's is kept in. sample: as tag takes it.
local function dress(btn, set, sample)
    local icon, tex = iconOf(btn)
    if not icon then return end
    local h = set[btn] or make(btn, set)
    local P = paperOf(element(btn))
    if P then return tag(btn, h, icon, tex, P, sample) end
    untag(h)
    house(btn, h, icon, tex)
end

-- slot -> its timer's way to its place { x, y (UIParent's units it starts off by), alpha (it starts at), hold, lasts, since }
local slides = {}
local movers = setmetatable({}, { __mode = "k" })   -- timer button -> the animation that carries it

-- How timer btn looks and stands: x and y its art's middle in UIParent's units. Nil where that is not plain or it is out of sight.
-- words: the time a sample shows, which has no totem to ask.
local function seen(btn, slot, words)
    local icon, tex = iconOf(btn)
    if not (icon and icon:IsVisible()) then return nil end
    local x, y = tex:GetCenter()
    local k = icon:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local own, level = btn:GetAlpha(), icon:GetFrameLevel()
    if not (plain(x) and plain(y) and plain(k) and plain(own) and plain(level)) then return nil end
    local start, duration
    if not words then start, duration = select(3, GetTotemInfo(slot)) end
    return { x = x * k, y = y * k, art = artPx(btn, icon:GetWidth()), icon = tex:GetTexture(), element = element(btn),
        alpha = own * Passage.Held(btn), strata = btn:GetFrameStrata(), level = level + 6,
        words = words or Daylight.Totems.TimeText(btn, slot), ends = plain(start) and plain(duration) and start + duration or nil }
end

-- The housing as flat pieces, as AuraPaper.Pieces gives a tag's: its edge, the strip and the icon.
local function housePieces(e, art, icon)
    local half, E = art / 2, math.max(0, num("edgeSize", S.edgeSize))
    local alpha = num("pigmentAlpha", 1)
    local strip = ns.Switch("totems.pigment", true) and alpha > 0 and math.max(0, num("pigmentSize", S.pigmentSize)) or 0
    local edge = rgb("edgeColor", S.edge)
    local color = e and rgb(e.key, e.lo) or edge
    local function rect(l, t, r, b) return { { l, t }, { l, b }, { r, t }, { r, b } } end
    local list = {}
    if E > 0 then list[1] = { pts = rect(-half - E, -half - E, half + E, half + strip + E), color = edge, alpha = num("edgeAlpha", 1) } end
    if strip > 0 then list[#list + 1] = { pts = rect(-half, half, half, half + strip), color = color, alpha = alpha } end
    list[#list + 1] = { pts = rect(-half, -half, half, half), icon = icon }
    return list, art + 2 * E, color
end

-- Ends the timer that looked as was. Its ink is down when its time was up, and while the game keeps the time secret.
local function finish(was, dx, dy)
    local P = paperOf(was.element)
    local parts, width, color
    if P then
        parts, width = AuraPaper.Pieces(P, was.art, was.icon, theirs.swipe and (was.ends == nil or GetTime() > was.ends - 1), was.words)
        color = P.edge
    else
        parts, width, color = housePieces(was.element, was.art, was.icon)
    end
    return Ending.Play(UIParent, parts, { x = was.x + dx, y = was.y + dy, width = width, color = color, alpha = was.alpha,
        strata = was.strata, level = was.level })
end

-- How far slot's timer still shows from its place, in UIParent's units, how long it still holds there and at what opacity.
local function off(slot)
    local s = slides[slot]
    if not s then return 0, 0, 0, 1 end
    local t = GetTime() - s.since - s.hold
    local left = t <= 0 and 1 or t < s.lasts and (1 - t / s.lasts) ^ 2 or 0
    return s.x * left, s.y * left, math.max(0, -t), 1 - (1 - s.alpha) * left
end

-- The timers that fade in, by their own opacity a frame at a time. The client's alpha animation would show the art Daylight UI hid
-- on the game's button.
local fading = {}   -- slot -> timer button
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self)
    for slot, btn in pairs(fading) do
        local alpha = select(4, off(slot))
        btn:SetAlpha(alpha)
        if alpha >= 1 then fading[slot] = nil end
    end
    if not next(fading) then self:Hide() end
end)

-- Every timer in its place and whole.
local function settle()
    for _, g in pairs(movers) do g:Stop() end
    for slot, btn in pairs(fading) do
        fading[slot] = nil
        btn:SetAlpha(1)
    end
    driver:Hide()
end

-- Shows btn, slot's timer, x and y units of UIParent's off its place at opacity alpha for hold s, then slides it there in
-- lasts s as it fades in.
local function slide(btn, slot, x, y, alpha, hold, lasts)
    local g = movers[btn]
    if not g then
        g = btn:CreateAnimationGroup()
        g.away, g.home = g:CreateAnimation("Translation"), g:CreateAnimation("Translation")
        g.away:SetOrder(1)
        g.away:SetDuration(0)
        g.home:SetOrder(2)
        g.home:SetSmoothing("OUT")
        movers[btn] = g
    end
    local k = UIParent:GetEffectiveScale() / btn:GetEffectiveScale()
    g.away:SetOffset(x * k, y * k)
    g.away:SetEndDelay(hold)
    g.home:SetOffset(-x * k, -y * k)
    g.home:SetDuration(lasts)
    g:Play()
    slides[slot] = { x = x, y = y, alpha = alpha, hold = hold, lasts = lasts, since = GetTime() }
    if alpha < 1 then
        fading[slot] = btn
        btn:SetAlpha(alpha)
        driver:Show()
    end
end

-- Drops btn in from over its place after hold s, kept under key in slides. How long the drop takes, in s.
local function dropIn(btn, key, hold)
    local s = num("paperEase", Style.AURA.paper.ease) / 1000
    if s > 0 or hold > 0 then
        local art = artPx(btn, iconOf(btn):GetWidth()) * Geometry.Px(UIParent, 1)
        slide(btn, key, 0, s > 0 and art * Style.AURA.paper.rise or 0, 0, hold, s)
    end
    return s
end

-- What changed since the last pass: a totem that went ends, the timers that stay slide to where the game put them, and a new one drops
-- in as the buffs do. The game fills its timers again with every update, so a button may hold another totem now.
local function moved(now, buttons)
    local hold, changed = 0, false
    for slot, was in pairs(up or {}) do
        if not now[slot] then
            changed = true
            if type(was) == "table" then
                local dx, dy = off(slot)
                hold = math.max(hold, finish(was, dx, dy))
            end
            slides[slot] = nil
        end
    end
    for slot in pairs(now) do changed = changed or up ~= nil and not up[slot] end
    for slot, btn in pairs(buttons) do
        local was, is = up and up[slot], now[slot]
        local dx, dy, wait, alpha = off(slot)
        local lasts = slides[slot] and slides[slot].lasts or Passage.Seconds()
        slides[slot] = nil
        if up and not was then
            if Passage.Moves() and num("paperEase", Style.AURA.paper.ease) > 0 then dropIn(btn, slot, hold) end
        elseif (changed or dx ~= 0 or dy ~= 0) and Passage.Moves() then
            local x, y, px = dx, dy, Geometry.Px(UIParent, 1)
            if type(was) == "table" and type(is) == "table" then x, y = x + was.x - is.x, y + was.y - is.y end
            if math.abs(x) >= px or math.abs(y) >= px then slide(btn, slot, x, y, alpha, math.max(hold, wait), lasts) end
        end
    end
end

local function follow(buttons)
    settle()
    local now, at = {}, {}
    for _, btn in ipairs(buttons) do
        local slot = btn:IsShown() and iconOf(btn) and slotOf(btn)
        if slot then now[slot], at[slot] = seen(btn, slot) or true, btn end
    end
    moved(now, at)
    up = now
end

-- Every timer the game holds now, dressed. A timer the game hides takes its housing with it.
local function dressAll()
    if not on then return end
    local tf = rawget(_G, "TotemFrame")
    if type(tf) ~= "table" or not tf.GetChildren then return end
    theirs = Daylight.Totems.Timers()
    local buttons = { tf:GetChildren() }
    for _, btn in ipairs(buttons) do Daylight.Run(dress, btn, houses) end
    Daylight.Run(follow, buttons)
end

-- Houses the Settings Preview's timers (WorkspaceTotemsPreview.lua), each with a game timer's Icon and slot, on a
-- frame with TotemFrame's spacing. samples: their housings, kept apart from the game's timers'. facts: each one's sample (tag).
function M.PaintSample(timers, samples, facts)
    theirs = Daylight.Totems.Timers()
    for i, btn in ipairs(timers) do dress(btn, samples, facts[i]) end
end

-- Ends the Settings Preview's timer btn, which shows the time words, as a totem that ran out, and drops it in again rest s later. How long
-- that takes, in s: 0 while nothing moves.
function M.PlaySample(btn, words, rest)
    local was = Passage.Moves() and seen(btn, slotOf(btn), words)
    if not was then return 0 end
    theirs = Daylight.Totems.Timers()
    local hold = finish(was, 0, 0) + rest
    return hold + dropIn(btn, btn, hold)
end

-- The room the preview's timers take, as the live ones do (Daylight.Totems.DrawSample).
M.Apart = apart

local spaced = false        -- the live timers stand apart for Paper tags

-- Spaces the live timers for the look. Daylight UI's pass is run only when that changes something.
local function space(paper)
    Daylight.Totems.Room(paper and apart or nil)
    if paper or spaced then Daylight.Totems.Refit() end
    spaced = paper
end

local function stop()
    on, up = false, nil
    Daylight.Totems.OnSkin(nil)
    settle()
    slides = {}
    for _, h in pairs(houses) do
        h.frame:Hide()
        h.back:Hide()
        untag(h)
    end
    space(false)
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
    space(get("look") == "paper")
end
