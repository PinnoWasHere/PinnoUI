-- PenUltimate UI's look on Daylight UI's personal display, your health and power under your character (Study 102; Daylight UI's Personal.lua),
-- behind a switch of its own (personal.enabled).
--
-- Daylight UI keeps the display and every choice of it: where it stands and follows, its sizes, which bars and texts show, which ends lean,
-- the combo points, the auras and the fading. PenUltimate UI hides its border, line and empty parts and draws one shell round both bars
-- (Render.Stack): the well, an ink border with a seam between the bars, a white line. On each bar it draws the fill in the class's or the
-- resource's color with its printed dots (Render.PlatePieces), anchored to Daylight UI's own fill, so a secret value never meets
-- arithmetic. The heals and the shield past the health lean as that fill does (Render.PlateBand). A color picked for a bar in Daylight UI's
-- settings is the fill's color here too. Each combo point has a small shell of the same ink.
--
-- The sample on the settings page is laid out and painted by the same calls, so it is dressed as the live one is.
--
-- No internal is reached here; Daylight.Personal holds them all.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Player = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Player
local S, DP = Style.PERSONAL, Daylight.Personal

local P = {}
ns.Personal = P

local displays = setmetatable({}, { __mode = "k" }) -- display -> PenUltimate UI's pieces on it, kept once made
local on = false

function P.State() return on and "on" or "off" end

-- The displays dressed so far, the live one and the samples (display -> its pieces). Read only.
function P.Displays() return displays end

-- == Settings ==

local secret = rawget(_G, "issecretvalue") or function() return false end

local function get(key) return ns.Get("personal." .. key) end

local function num(key)
    local v = get(key)
    if secret(v) or type(v) ~= "number" or v ~= v then return S[key] end
    return v
end

local function rgb(key)
    local c = get(key .. "Color")
    if secret(c) or type(c) ~= "table" or type(c[1]) ~= "number" or type(c[2]) ~= "number" or type(c[3]) ~= "number" then return S[key] end
    return { c[1], c[2], c[3] }
end

local function ink() return { color = rgb("edge"), alpha = num("edgeAlpha"), size = num("edgeSize") } end

local function well() return { color = rgb("well"), alpha = num("wellAlpha") } end

-- == The bars ==

-- How far over its bar's level each stands: the bands past the health, what Daylight UI draws on the power, and the texts over all of it.
local BAND, OVER, TEXT = 2, 3, 5

local function px(frame, v) return Geometry.Snap(v / Geometry.Px(frame, 1)) end

-- A shell under everything on frame, on a frame of its own.
local function shellOn(frame, id)
    local f = CreateFrame("Frame", nil, frame)
    f:SetAllPoints(frame)
    f:EnableMouse(false)
    return { frame = f, stack = Render.Stack(f, id) }
end

local function under(shell, frame)
    local at = frame:GetFrameLevel()
    shell.frame:SetFrameLevel(math.max(0, at - 2))
    shell.stack.box:SetFrameLevel(math.max(0, at - 1))
end

-- How far in from the side of Daylight UI's outline the inside of a border of size px starts at an end leaning by lean.
local function inset(lean, size)
    if lean == 0 then return size end
    return Render.StackReach(lean, size)
end

-- The inside of a w by h px frame with a border of border px, its ends leaning by left and right.
local function inside(w, h, border, left, right)
    local l, r = inset(left, border), inset(right, border)
    return { x = l, y = border, w = math.max(1, w - l - r), h = math.max(1, h - 2 * border), left = left, right = right }
end

-- Puts bar from y0 to y1 px down the inside o of body, from end to end of it there. The bar's size and its ends' slants in px.
local function spread(body, bar, o, y0, y1)
    local unit = Geometry.Px(body, 1)
    local l, r = Render.StackSpan(o, y0, y1)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", body, "TOPLEFT", (o.x + l) * unit, -(o.y + y0) * unit)
    bar:SetPoint("TOPRIGHT", body, "TOPLEFT", (o.x + r) * unit, -(o.y + y0) * unit)
    return { w = r - l, h = y1 - y0, left = o.left * (y1 - y0), right = o.right * (y1 - y0) }
end

-- The colors of the resource in use, or nil for one PenUltimate UI has none of and for one the game hides (MaterialPair tests it).
local function resource()
    local _, token = UnitPowerType("player")
    return Style.MaterialPair("resource", token)
end

-- The class's color all over, or the resource's from the fill's start to its end; nil for a resource PenUltimate UI has no colors of.
local OWN = {
    health = function()
        local c = Style.ClassPair(Player.OwnClass())()[1]
        return c, c
    end,
    power = function()
        local pair = resource()
        if pair then return pair[1], pair[2] end
    end,
}

local PRINT = {
    health = function()
        return { tone = { color = rgb("tone"), alpha = 0, pitch = num("tonePitch") },
            shine = { color = rgb("shine"), alpha = num("shineAlpha"), size = num("shineSize"), y = 1 },
            slant = { color = rgb("slash"), alpha = num("slashAlpha"), size = num("slashSize") },
            fade = { alpha = num("fadeAlpha"), width = num("fadeWidth") } }
    end,
    power = function()
        return { tone = { color = rgb("tone"), alpha = num("toneAlpha"), pitch = num("tonePitch") }, foot = false, slant = { alpha = 0, size = 0 } }
    end,
}

local NO_WELL = { color = S.well, alpha = 0 }

-- Paints one bar of display h (kind: "health" or "power") over Daylight UI's fill, which is hidden under it.
local function paintBar(h, d, at, kind, cfg)
    local bar, box = at[kind], d.box and d.box[kind]
    if not box then return Render.PlateAway(d[kind]) end
    local lo, hi, one = DP.OwnColor(h, kind, cfg)
    if not (lo or one) then
        lo, hi = OWN[kind]()
        one = not lo and { bar:GetStatusBarColor() } or nil
    end
    Render.PlatePaint(d[kind], { well = NO_WELL, w = box.w, h = box.h, scale = 1, left = box.left, right = box.right,
        face = { lo = lo or S.well, hi = hi or S.well, alpha = 1, file = DP.Texture(h, kind, cfg) }, comic = PRINT[kind]() })
    if one then Render.PlateFlat(d[kind], one[1], one[2], one[3], 1) end
    DP.Fill(bar, true)
end

-- The heals and the shield past the health, their ends leaning as its fill's.
local function paintBands(d, at)
    for _, s in ipairs(at.segments) do
        local b = d.bands[s] or Render.PlateBand(d.health, s)
        d.bands[s] = b
        Render.PlateShadeColor(b, s:GetStatusBarColor())
        b.frame:SetFrameLevel(at.health:GetFrameLevel() + BAND)
        b.frame:Show()
        Render.PlateBandPaint(d.health, b, false, Geometry.Px(at.health, 1))
        DP.Fill(s, true)
        s.wedge:SetAlpha(0)
    end
end

-- How far the right end and the left end lean, across over down: 0 upright, below 0 the other way. lean: how far a leaning one does.
local function leans(cfg, lean)
    local right, left, flipRight, flipLeft = DP.Ends(cfg)
    return right and (flipRight and -lean or lean) or 0, left and (flipLeft and -lean or lean) or 0
end

-- Dresses display h, just laid out by Daylight UI.
local function laid(h, cfg)
    local at = DP.Pieces(h)
    local body = at and at.body
    local W, H
    if body then W, H = Geometry.SizePx(body) end
    if not (W and H and W > 0 and H > 0) then return end
    local d = displays[h]
    if not d then
        d = { shell = shellOn(body, "personal"), health = Render.PlatePieces(at.health), power = Render.PlatePieces(at.power), bands = {}, pips = {} }
        displays[h] = d
    end
    under(d.shell, body)
    DP.Bare(body, { at.health, at.power }, true)
    at.line:SetAlpha(0)
    for _, f in pairs({ mana = at.mana, cost = at.cost }) do f:SetFrameLevel(at.power:GetFrameLevel() + OVER) end
    at.over:SetFrameLevel(at.health:GetFrameLevel() + TEXT)

    local right, left = leans(cfg, DP.Angle())
    local o = inside(W, H, DP.Border(body), left, right)
    local y = 0
    d.box, o.seams = {}, {}
    if at.health:IsShown() then
        y = px(body, at.health:GetHeight())
        d.box.health = spread(body, at.health, o, 0, y)
    end
    if at.power:IsShown() then
        local top = o.h - px(body, at.power:GetHeight())
        if y > 0 then o.seams[1] = { y, top } end
        d.box.power = spread(body, at.power, o, top, o.h)
    end
    o.ink, o.well = ink(), well()
    o.line = { color = rgb("line"), alpha = num("lineAlpha"), size = num("lineSize") }
    Render.StackPaint(d.shell.stack, o)
    paintBar(h, d, at, "health", cfg)
    paintBar(h, d, at, "power", cfg)
    paintBands(d, at)
end

-- == The combo points ==

local PIP_LEAN = 0.5                                -- how far Daylight UI leans a point's ends, across over down
local NO_LINE = { color = S.line, alpha = 0, size = 0 }

-- Each point keeps Daylight UI's fill and its colors, on a well and in an ink border of PenUltimate UI's.
local function pips(h, cfg)
    local d = displays[h]
    if not d then return end
    local right, left = leans(cfg, PIP_LEAN)
    for _, pip in ipairs(DP.Pieces(h).pips) do
        local W, H = Geometry.SizePx(pip)
        if W and H and W > 0 and H > 0 then
            local shell = d.pips[pip] or shellOn(pip, "personalPip")
            d.pips[pip] = shell
            under(shell, pip)
            DP.Bare(pip, { pip.bar }, true)
            local o = inside(W, H, DP.Border(pip), left, right)
            o.seams, o.ink, o.well, o.line = {}, ink(), well(), NO_LINE
            Render.StackPaint(shell.stack, o)
        end
    end
end

-- == On and off ==

local function painted(h, kind)
    local d, cfg = displays[h], DP.Settings()
    if d and cfg then paintBar(h, d, DP.Pieces(h), kind, cfg) end
end

-- Gives display h back: PenUltimate UI's pieces hidden, Daylight UI's shown. Daylight UI's next layout places and paints its own again.
local function undress(h, d)
    local at = DP.Pieces(h)
    Render.StackAway(d.shell.stack)
    Render.PlateAway(d.health)
    Render.PlateAway(d.power)
    DP.Bare(at.body, { at.health, at.power }, false)
    at.line:SetAlpha(1)
    DP.Fill(at.health, false)
    DP.Fill(at.power, false)
    for s, b in pairs(d.bands) do
        b.frame:Hide()
        DP.Fill(s, false)
        s.wedge:SetAlpha(1)
    end
    for pip, shell in pairs(d.pips) do
        Render.StackAway(shell.stack)
        DP.Bare(pip, { pip.bar }, false)
    end
end

local HEAR = { lean = function() return Style.STACK.lean end, laid = laid, pips = pips, painted = painted }

-- Paints every display again where Daylight UI laid it out: a setting of this look moves nothing of Daylight UI's.
local function repaint()
    local cfg = DP.Settings()
    if not cfg then return end
    for h in pairs(displays) do
        laid(h, cfg)
        pips(h, cfg)
    end
end

local function apply()
    local want = ns.ModuleOn("personal") and DP.Available()
    if want == on then
        if on then repaint() end
        return
    end
    on = want
    if not on then
        for h, d in pairs(displays) do Daylight.Run(undress, h, d) end
    end
    DP.Dress(on and HEAR or nil)
    ns.Shells.Stale("personal")
end

function P.Apply() Daylight.AfterCombat(apply, "personal") end
