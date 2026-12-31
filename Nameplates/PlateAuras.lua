-- The buffs and debuffs round an enemy's nameplate under Paper tags, as the target frame's have them (Study 071 B): your debuffs with the
-- crowd control at the end of their row, in their types' colors, and the enemy's buffs on plain paper. Daylight UI makes the icons, picks
-- what they show and places them. One look serves both plate sets, since the game locks an icon in a fight and a plate becomes the target there.

local _, ns = ...
if not ns.ready then return end

local AuraPaper, Daylight, Geometry, Plates, Render, Style = ns.AuraPaper, ns.Daylight, ns.Geometry, ns.Plates, ns.Render, ns.Style
local DP = Daylight.Plates

local PlateAuras = {}
ns.PlateAuras = PlateAuras

local icons = setmetatable({}, { __mode = "k" })    -- a live icon -> { parts, w, h, paper (AuraPaper's), over }
local samples = setmetatable({}, { __mode = "k" })  -- the same for a sample plate's

local function wanted() return Plates.On() and Plates.Opt("auraLook") == "paper" end

-- An icon with a buff on it, by its row.
local function isBuff(what) return what == "buffs" or what == "defensives" end

-- The look from its settings (plates.aura<Name>), a buff's or a debuff's.
local function paperOf(buff)
    return ns.PlayerAuras.PaperLook(function(key, d)
        local v = Plates.Opt("aura" .. key:sub(1, 1):upper() .. key:sub(2))
        if v == nil then return d end
        return v
    end, { tagged = true, buff = buff, none = Plates.Opt("auraNone") })
end

local function papers() return { [true] = paperOf(true), [false] = paperOf(false) } end

-- A crowd control icon has its texts on itself, under the tag. The game lets no text it writes move to another frame, so a live one
-- gets a layer with texts of ours for it to write (Render.AuraTextLayer).
local function textsOf(btn, rec, q)
    if q.top then return { over = q.top, time = q.time, count = q.count } end
    if rec.sample then
        if not rec.over then
            rec.over = CreateFrame("Frame", nil, btn)
            rec.over:SetAllPoints(btn)
            rec.over:EnableMouse(false)
        end
        return { over = rec.over, time = q.time, count = q.count }
    end
    rec.layer = rec.layer or Render.AuraTextLayer(btn, q.time, q.count)
    return rec.layer
end

local function partsOf(btn, rec, q)
    local L = textsOf(btn, rec, q)
    return { icon = q.icon, shade = q.shade, cd = not rec.sample and q.cd or nil, time = L.time, count = L.count, over = L.over,
        buff = isBuff(q.kind), w = rec.w, h = rec.h, sample = rec.sample }
end

-- The icon's texts to the ones the look wears (on), or back to Daylight UI's own.
local function hand(btn, rec, q, on)
    if q.top or rec.handed == on then return end
    rec.handed = on
    if rec.sample then
        q.time:SetParent(on and rec.over or btn)
        q.count:SetParent(on and rec.over or btn)
        return
    end
    local L = on and rec.layer or q
    Daylight.Buffs.SetTime(btn, L.time, false)
    btn:SetApplicationCount(L.count)
    rec.layer.over:SetShown(on)
    q.time:SetAlpha(on and 0 or 1)
    q.count:SetAlpha(on and 0 or 1)
end

-- The refresh light's edge shows in the rim's place, over the ink.
local function light(btn, rec, on)
    local edge = DP.AuraLight(btn, rec.parts)
    if edge then edge:SetDrawLayer("BACKGROUND", on and 4 or 2) end
end

local function dress(btn, rec, P)
    local q = rec.parts
    if not wanted() then
        if not (rec.paper and rec.paper.on) then return end
        AuraPaper.Away(btn, rec, partsOf(btn, rec, q))
        hand(btn, rec, q, false)
        Render.TextColor(q.time, rec.ink.time)
        Render.TextColor(q.count, rec.ink.count)
        light(btn, rec, false)
        DP.AuraBack(btn, q)
        return
    end
    rec.ink = rec.ink or { time = { q.time:GetTextColor() }, count = { q.count:GetTextColor() } }
    AuraPaper.Dress(btn, rec, partsOf(btn, rec, q), P and P[isBuff(q.kind)] or paperOf(isBuff(q.kind)))
    hand(btn, rec, q, true)
    if q.cd then q.cd:SetDrawSwipe(false) end
    light(btn, rec, true)
end

local function recordOf(list, btn, q, w, h)
    local rec = list[btn] or {}
    list[btn] = rec
    rec.parts, rec.w, rec.h = q, w, h
    return rec
end

-- Daylight UI makes forty plates at login, eight hundred icons, so they are dressed STEP a frame.
local STEP = 40
local queue, running = {}, false
local function step()
    running = false
    if not next(queue) then return end
    if ns.PlayerAuras.Restricted() then return ns.PlayerAuras.After("plateAuras", step) end
    local P, n = wanted() and papers() or nil, 0
    for btn in pairs(queue) do
        queue[btn] = nil
        Daylight.Guarded(dress, btn, icons[btn], P)
        n = n + 1
        if n == STEP then break end
    end
    if next(queue) then
        running = true
        C_Timer.After(0, step)
    end
end

local function start()
    if running then return end
    running = true
    C_Timer.After(0, step)
end

-- The game locks an icon it makes in a fight or a raid, so that one is dressed as it is made. One in the look has just lost
-- its places, so it gets them back before it is drawn.
DP.OnAuraFit(function(btn, q, w, h)
    local rec = recordOf(icons, btn, q, w, h)
    if ns.PlayerAuras.Restricted() or rec.paper and rec.paper.on then return ns.Early(function() dress(btn, rec) end) end
    queue[btn] = true
    start()
end)

local function shown(btn, q, aura, w, h)
    local rec = recordOf(samples, btn, q, w, h)
    rec.sample = { dispel = aura.dispel, time = aura.time, count = aura.count }
    dress(btn, rec)
end

-- How far a row's tags hang under its icons. Asked at every layout of every plate, so it makes no look for it.
local shape = { tagged = true }
local function drop(what)
    shape.rim, shape.line, shape.tag = Plates.Opt("auraRim"), Plates.Opt("auraLine"), Plates.Opt("auraTag")
    return AuraPaper.Drop(shape, DP.AuraSize(what))
end

-- Where a row anchored by point goes (Daylight.Plates.FollowAuras). The tags hang under the icons, toward the plate from above it. The
-- crowd control stands after the debuffs, the feet of their tags on one line.
local function placed(what, point)
    local paper = wanted()
    local after = what == "cc" and Plates.On() and Plates.Opt("ccBeside") == true and DP.Setting("debuffs") == true
    local ink = paper and Plates.Opt("auraLine") * DP.AuraSize(what) or 0
    if after then return paper and drop("cc") - drop("debuffs") or 0, ink, true end
    if not paper or point:find("^TOP") then return 0, ink end
    return point:find("^BOTTOM") and drop(what) or drop(what) / 2, ink
end

function PlateAuras.Follow() return DP.FollowAuras(placed, shown) end

-- The look and the rows' places follow the settings: at once, the icons once the game lets go of them.
function PlateAuras.Apply()
    PlateAuras.Follow()
    local rows = {}
    for btn, rec in pairs(icons) do
        rows[rec.parts.row] = rec.parts
        queue[btn] = true
    end
    for row, q in pairs(rows) do DP.PlaceAuras(q.plate, q.kind, row) end
    start()
end

-- The live icons, for checks.
function PlateAuras.Icons() return icons end
