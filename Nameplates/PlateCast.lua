-- The cast bar under an enemy's nameplate in PenUltimate UI's look: the plate's own slant, ink and ground, the cast bars' colors and
-- the burst on the fill's end. Daylight UI runs the cast, places its bar and writes its texts, icon, glow and kick. Its strip is held out
-- of sight, and a bar of PenUltimate UI's on the same clock lies under those texts. One look serves both plate sets.

local _, ns = ...
if not ns.ready then return end

local Daylight, Geometry, Links, Plates, Render, Style = ns.Daylight, ns.Geometry, ns.Links, ns.Plates, ns.Render, ns.Style
local DP = Daylight.Plates
local CA, S = Style.CAST, Style.PLATES.cast

local PlateCast = {}
ns.PlateCast = PlateCast

local opt, NONE = Plates.Opt, {}

local function secret(v)
    local f = rawget(_G, "issecretvalue")
    return f ~= nil and f(v) == true
end

local function wanted() return opt("castLook") == "comic" and DP.CastClaimed() == false end

local function shared(name) return Links.Global("cast." .. name) end

-- The three colors of a state: "fill", "channel", "protected" or "interrupted".
local function stopsOf(name) return { shared(name .. "Start"), shared(name .. "Middle"), shared(name .. "End") } end

-- What cast bar c is drawn in: its stops, and whether it cannot be interrupted while only the client may read that.
local function colorsOf(c)
    if c.interrupted then return stopsOf("interrupted") end
    local wait, locked = DP.CastKick(c)
    if not secret(locked) then
        if locked == true then return stopsOf("protected") end
        locked = nil
    end
    if wait then return { wait, wait, wait }, locked end
    return stopsOf(c.channel and "channel" or "fill"), locked
end

-- Plate skin s's cast bar { parts (Daylight.Plates.CastParts), bar, m (its material), on, token (the cast on its clock) }, or nil.
local function castOf(s)
    if s.cast == nil then
        local q = DP.CastParts(s.p)
        if not q or Plates.Refused(q.c) then return nil end
        for _, f in ipairs(q.held) do
            if not Plates.Follow(s, f) then return nil end
        end
        local bar = Render.SignalBar(q.c)
        bar:Hide()
        s.cast = { parts = q, bar = bar, m = Render.Material(bar, { id = "plateCast" }) }
    end
    return s.cast
end

-- Lays the bar in Daylight UI's strip, as wide and as slanted as the health bar. False without a size for it.
local function place(s, r)
    local w, _, _, left = DP.BarBox(s.p)
    local body, c, u = s.bodySpec, r.parts.c, s.u
    local ink = body.border.alpha > 0 and body.border.size * s.k * u or 0
    local h = c:GetHeight() - ink
    if not w or h <= 0 or not body.h or body.h <= 0 then return false end
    r.w, r.h, r.left, r.ink, r.cut = w, h, left, ink, body.cut * s.k * u * h / (body.h * u)
    r.bar:ClearAllPoints()
    r.bar:SetPoint("TOPLEFT", c, "TOPLEFT", left, -ink / 2)
    r.bar:SetSize(w, h)
    r.bar:SetFrameLevel(c:GetFrameLevel())
    return true
end

-- Daylight UI's texts at the ends go in past the slant (its own places: Cast.Layout).
local function placeTexts(r)
    local q, c = r.parts, r.parts.c
    local pad = r.cut * S.corner + r.ink / 2 + S.pad
    local left, right = r.left + pad, c:GetWidth() - r.left - r.w + pad
    local spell, time = DP.Setting("castSpell") or NONE, DP.Setting("castTime") or NONE
    local function x(t) return tonumber(t.x) or 0 end
    local function y(t) return tonumber(t.y) or 0 end
    local timeOn, at = time.show ~= false, time.pos or "right"
    if at == "right" then
        q.time:SetPoint("RIGHT", c, "RIGHT", x(time) - right, y(time))
    elseif at == "left" then
        q.time:ClearAllPoints()
        q.time:SetPoint("LEFT", c, "LEFT", left + x(time), y(time))
    end
    if not (timeOn and at == "right") then
        q.target:SetPoint("RIGHT", c, "RIGHT", (tonumber(DP.Setting("castTargetX")) or 0) - right, tonumber(DP.Setting("castTargetY")) or 0)
    end
    if (spell.pos or "left") == "left" then q.text:SetPoint("LEFT", c, "LEFT", left + x(spell), y(spell)) end
end

-- The line where the player's interrupt is back leans as the bar does. cut 0 stands it up.
local function leanMark(r, cut)
    for corner = 1, 4 do r.parts.tick:SetVertexOffset(corner, (corner % 2 == 1 and cut or -cut) / 2, 0) end
end

local function values(s, r, stops)
    local body, well, k, u = s.bodySpec, s.paintSpec.well, s.k, s.u
    local c, h, cut = r.parts.c, r.h / u, r.cut / (u * k)
    local burst = not c.interrupted and { color = opt("castBurstColor"), alpha = opt("castBurst"), size = opt("castBurstSize") * h / k,
        rate = Daylight.MotionOn() and CA.burst.rate or 0, pop = CA.burst.pop, land = CA.burst.land, swell = CA.burst.swell,
        finish = CA.burst.finish, back = c.channel == true, landed = s.fix ~= nil } or nil
    return {
        w = r.w / u, h = h, scale = k, side = "right", lean = "bottom", cut = cut, tail = { cut = cut, lean = "top" }, fillFrom = "left",
        mode = "stops", stops = stops, stopAt = CA.stopAt, alpha = shared("fillOpacity"), well = well.color, wellAlpha = well.alpha,
        ghostOn = false, glow = 0, grain = 0, identity = { kind = "none" }, bloom = { alpha = 0 }, shadow = { alpha = 0 },
        border = { color = body.border.color, alpha = body.border.alpha, size = body.border.size },
        comic = { inked = true, slant = s.comic.slant, burst = burst,
            tone = { color = opt("castDotsColor"), alpha = opt("castDots"), pitch = s.comic.tone.pitch } },
    }
end

-- The bar on the cast's own clock. A preview's stands still where Daylight UI put it, and an interrupted one is full.
local function run(r)
    local c = r.parts.c
    if not c.duration then
        r.token = nil
        return Render.MaterialValue(r.m, 0, 1, r.parts.bar:GetValue())
    end
    if r.token == c.token then return end
    r.token = c.token
    local dir = Enum.StatusBarTimerDirection
    Render.MaterialTimer(r.m, c.duration, Enum.StatusBarInterpolation.Immediate, c.channel and dir.RemainingTime or dir.ElapsedTime)
end

-- Skin s's cast bar given back to Daylight UI. False while the client refuses it.
function PlateCast.Away(s)
    local r = s.cast
    if not (r and r.on) then return true end
    local q = r.parts
    if Plates.Refused(q.c) or Plates.Refused(r.bar) then return false end
    local all = true
    for _, f in ipairs(q.held) do
        if not Plates.Let(s, f) then all = false end
    end
    r.on, r.token = false, nil
    ns.Passage.Frame(r.bar, false)
    q.clip:SetParent(q.bar)
    leanMark(r, 0)
    DP.CastLay(s.p)
    return all
end

-- Draws skin s's cast bar while a cast shows: at the end of the plate's own draw, and after Daylight UI's paint of the bar.
function PlateCast.Draw(s)
    if not DP.CastShown(s.p) then return end
    if not wanted() then return PlateCast.Away(s) end
    local r = castOf(s)
    if not r then return end
    local q = r.parts
    if Plates.Refused(q.c) or Plates.Refused(r.bar) then
        s.refused = true
        return
    end
    if not place(s, r) then return PlateCast.Away(s) end
    if not r.on then
        r.on = true
        for _, f in ipairs(q.held) do Plates.Hold(s, f) end
        if s.refused then return end

        -- The mark hangs on the held strip, so it goes beside it.

        q.clip:SetParent(q.c)
        ns.Passage.Frame(r.bar, true)
    end
    q.clip:SetFrameLevel(r.bar:GetFrameLevel() + Render.MATERIAL_LEVELS.flash)
    leanMark(r, r.cut)
    placeTexts(r)
    local stops, locked = colorsOf(q.c)
    run(r)
    Render.MaterialPaint(r.m, values(s, r, stops))
    Render.MaterialFlag(r.m, locked, type(locked) ~= "nil" and { stops = stopsOf("protected"), stopAt = CA.stopAt, alpha = shared("fillOpacity") } or nil)
end

local function onPaint(p)
    local s = Plates.States()[p]
    if s and s.on and not s.refused then Plates.Guard(p, PlateCast.Draw, s) end
end

-- Daylight UI placed its texts again.
local function onLaid(p)
    local s = Plates.States()[p]
    if s and s.on and s.cast and s.cast.on then onPaint(p) end
end

function PlateCast.Follow() return DP.FollowCast(onPaint, onLaid) end
