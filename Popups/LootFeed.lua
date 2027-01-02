-- Daylight UI's loot feed in the comic look (Study 071): each ribbon is a placard, straight where the feed lines up and leaning at the icon's
-- end, with a stripe in the item's quality at the straight end and the icon in a ring of it. On with every other box, behind windows.otherOn.
--
-- Daylight UI keeps every ribbon: what it says, its size, place, clicks, light and how it slides, bumps and fades. What is drawn here lies on
-- the ribbon's own frame, so it moves with it. The ribbons stand further apart, for their lines.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry = ns.Daylight, ns.Style, ns.Render, ns.Geometry
local DL = Daylight.LootFeed
local P, C, L = Style.PLACARD, Style.COMIC, Style.LOOT

local Feed = {}
ns.LootFeed = Feed

local NO_SHADOW = setmetatable({ shadowAlpha = 0 }, { __index = P })

local on = false
local dressed = setmetatable({}, { __mode = "k" })  -- ribbon -> { card, stripe, ring, box, on }

function Feed.On() return on end

-- What is drawn on ribbon row (tests), or nil.
function Feed.Of(row) return dressed[row] end

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

-- What a ribbon's own look starts from: the placard as it is.
function Feed.Start()
    return { borderPx = P.ink, borderAlpha = P.inkAlpha or 1, shadowPx = P.x, shadowAlpha = P.shadowAlpha, windowAlpha = L.alpha }
end

-- The placard's lines and shadow, and its fill's color and opacity, in the look the player gave the feed alone. color: the item's.
local function ownLines(color)
    local o, back = Daylight.OwnLook("QoL", "lootFeedFrame"), DL.Backed()
    if not o then
        if back then return P, L.color, L.alpha end
        return NO_SHADOW, L.color, 0
    end
    local alpha = back and o.backAlpha or 0
    return setmetatable({ ink = o.borderPx, inkAlpha = o.borderAlpha, whiteAlpha = o.borderAlpha,
        inkColor = o.quality and color or o.border or P.inkColor, x = o.shadowPx, y = math.floor(o.shadowPx * P.y / P.x + 0.5),
        shadow = o.shadow or P.shadow, shadowAlpha = o.shadowAlpha * alpha }, { __index = P }), o.back or L.color, alpha
end

local function paint(row)
    local w, h = Geometry.SizePx(row)
    local r, g, b = row.edge:GetVertexColor()
    if not (w and h) or secret(r) then return end
    local d = dressed[row]
    if not d then
        d = { card = Render.Placard(row, "BACKGROUND", 0), stripe = Render.Solid(row, "BACKGROUND", 5), ring = Render.Ink(row, "ARTWORK", 0) }
        d.card.box:SetAllPoints(row)
        dressed[row] = d
    end
    d.on = true
    DL.Box(row, 0)
    local e, right = row.entry, DL.Flipped()        -- flipped: the feed lines up on the left, its icons at the right
    local color = (e.money or e.skill) and C.gold or { r, g, b }
    local lean = h * P.lean
    local lines, fill, alpha = ownLines(color)
    local whole = lines == P and alpha or 1
    Render.PlacardPaint(d.card, w, h, right and 0 or lean, right and lean or 0, { color = fill, alpha = whole }, lines)
    if whole ~= alpha then Render.Paint(d.card.fill, fill, alpha) end
    local px = Geometry.Px(row, 1)
    local side = right and "LEFT" or "RIGHT"
    d.stripe:ClearAllPoints()
    d.stripe:SetPoint("TOP" .. side, row, "TOP" .. side)
    d.stripe:SetPoint("BOTTOM" .. side, row, "BOTTOM" .. side)
    d.stripe:SetWidth(math.floor(h * L.stripe + 0.5) * px)
    Render.Paint(d.stripe, color, 1)
    d.stripe:Show()
    Render.Paint(row.edge, color, 1)
    local size = row.edge:GetWidth() / px
    Render.InkPaint(d.ring, row.edge, size, size, { { size, 0 }, { size, size }, { 0, size }, { 0, 0 } }, 0, L.ring, C.ink, 1)
    if e.money then Render.TextColor(row.name, C.gold) end
    if e.skill then Render.TextColor(row.name, C.text) end
    Render.TextColor(row.count, e.skill and Style.TRACKER.quiet or C.gold)
end

local function draw(row)
    if on and row.entry then paint(row) end
end

-- A ribbon of the settings' sample (Daylight.LootFeed.DrawSample) in the same look.
Feed.PaintSample = paint

local function wanted()
    return ns.ModuleOn("windows") and ns.Switch("windows.otherOn", true) and ns.Windows.Values() ~= nil and DL.Available()
end

local watched = false
function Feed.Apply()
    local want = wanted()
    if want == on then
        if on then for _, row in ipairs(DL.Rows()) do draw(row) end end
        return
    end
    watched = watched or want and DL.Watch(draw)
    if want and not watched then return end
    on = want
    ns.Shells.Stale("loot")
    if not on then
        for row, d in pairs(dressed) do
            d.on = false
            Render.PlacardAway(d.card)
            Render.InkAway(d.ring)
            d.stripe:Hide()
            DL.Box(row, 1)
        end
    end
    DL.Space(on and L.gap or nil)
end

Daylight.Windows.OnSetting(function(scope, path)
    if type(path) ~= "string" then return end
    if scope == "PenUltimateUI" and (path == "enabled" or path:find("^windows%.")) or on and scope == "QoL" and path:find("^lootFeed[BF]") then Feed.Apply() end
end)
ns.me.On("Login", Feed.Apply)
ns.me.On("StyleChanged", Feed.Apply)
