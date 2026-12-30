-- A rich tooltip card in the comic look (Study 070): the name on a band in the unit's or the item's color, the level on a cell at its
-- end (a unit's in its frame's colors, an item's gold), no icon beside it, the tags solid with the first in its own color, a spell's
-- cast/cost/range/cooldown as leaning tags of their own instead of Daylight UI's touching boxes, the rules ink lines and a unit's health
-- in its color.
--
-- Daylight UI lays the card out and writes its words; Tooltips.lua calls Draw after each layout (Rich/Panel.lua PaintWash). What is drawn
-- here is made once a card, in the frame its words fade in with, and put away as the look goes.

local _, ns = ...
if not ns.ready then return end

local Style, Render, Geometry, Media, Daylight, Player = ns.Style, ns.Render, ns.Geometry, ns.Media, ns.Daylight, ns.Player
local C, T = Style.COMIC, Style.TIP

local Look = {}
ns.TipLook = Look

local WEAK = { __mode = "k" }
local cards = setmetatable({}, WEAK)                -- card -> { band, line, level, drawn, right, tag }
local chips = setmetatable({}, WEAK)                -- tag -> { cell, own: its word's color as Daylight UI wrote it, ink: the one given }
-- A spell's facts get their own cell per tag, apart from chips: Daylight UI's "tag" pool hands
-- the same frame to a header's own tag on one card and a spell's facts on another (both on the
-- same shared tooltip panel), and a frame's one cell in chips would then repaint at two widths
-- in turn, missing Render.CellPaint's cache on every draw instead of once.
local factChips = setmetatable({}, WEAK)
local health = setmetatable({}, WEAK)               -- a unit's health bar -> its color

local function secret(v)
    local is = rawget(_G, "issecretvalue")
    return type(is) == "function" and is(v) == true
end

local function plain(v) return not secret(v) and type(v) == "number" end

-- Text fs in the title face, or in its own; flat: with no outline or shadow, for dark letters on a light ground. Daylight UI sets a pooled
-- text's font again at its next use when its slot is not noted.
local function face(fs, titled, isFlat)
    local file, size, flags = fs:GetFont()
    if secret(file) or secret(flags) or not plain(size) then return end
    Render.FontFace(fs, titled and Media.FontFile(Style.TYPE.title.font) or file, size, flags, isFlat)
    fs.slot = nil
end

local tint = Render.TextColor

-- Color c, a dark one (epic, rare, Death Knight) taken toward white until black letters stand out on it.
local function lifted(c)
    local out = { c[1], c[2], c[3] }
    for k = 0.1, 0.6, 0.1 do
        if Style.Light(out) > T.dark then break end
        out = Style.Mix(c, C.white, k)
    end
    return out
end
Look.Lifted = lifted

-- The color of card p's band: a unit's class or reaction, an item's quality; nil for a card with none.
local function bandColor(p)
    local at, pair = T.banded[p.kind], p.lightPair
    if not at then return nil end
    local c = p.washColor or pair and pair[at]
    if not (c and plain(c[1]) and plain(c[2]) and plain(c[3])) then return nil end
    return lifted(c)
end

local function headerOf(p)
    for i = 1, math.min(p.count, 3) do
        if p.items[i].kind == "header" then return p.items[i], i end
    end
end

-- How far text fs stands under its card's top, and its height, in the card's units; nil when the client keeps them.
local function stand(fs)
    local _, _, _, _, y = fs:GetPoint(1)
    local h = fs:GetStringHeight()
    if not (plain(y) and plain(h)) or h <= 0 then return nil end
    return -y, h
end

-- == The level's color ==

local readers = {}                                  -- unit -> a frame of that unit that is never built: it only answers

-- The cell's color and its digits' for unit's level, as the unit's own frame shows them: the player's for the player, the target's for
-- anyone else.
local function levelTag(unit)
    local is = UnitIsUnit(unit, "player")
    local inst = not secret(is) and is and Player.Production or Player.Target
    local key = inst.key .. ":" .. unit
    readers[key] = readers[key] or Player.New({ key = "tooltip." .. key, unit = unit, description = inst.description, events = false })
    return readers[key].LevelTag((inst.Settings()))
end

local function whole(c) return plain(c[1]) and plain(c[2]) and plain(c[3]) end

local function same(a, b) return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end

-- Card own's cell and digits in fill and digits: eased there from what it shows while it is up, else at once.
local function wear(own, fill, digits, up)
    local g = own.tag
    if g and up and whole(fill) and whole(digits) and whole(g.fill) and whole(g.digits) then
        if same(g.to[1], fill) and same(g.to[2], digits) then return end
        local from, inks = g.fill, g.digits
        g.to = { fill, digits }
        if Daylight.Windows.Quests.Ease(own, 0, 1, false, function(v)
            g.fill, g.digits = Style.Toward(from, fill, v), Style.Toward(inks, digits, v)
            Render.Paint(own.level.fill, g.fill, 1)
            tint(own.right, g.digits)
        end) then return end
    end
    Daylight.Windows.Quests.Ease(own, 1, 1, true)
    own.tag = { fill = fill, digits = digits, to = { fill, digits } }
end

-- The level on its cell at the end of a band B high from `from` down, edge in from the card's side.
local function level(p, own, right, from, B, edge)
    local top, h, wide
    if right then
        top, h = stand(right)
        wide = right:GetStringWidth()
    end
    if not (top and plain(wide) and wide > 0) then return Render.CellAway(own.level) end
    face(right, true, true)
    local unit = T.leveled[p.kind] and Daylight.Tooltips.UnitOf(p)
    local fill, digits = C.gold, C.ink
    if unit then fill, digits = levelTag(unit) end
    own.right, own.unit = right, unit
    wear(own, fill, digits, own.level.fill:IsVisible())
    tint(right, own.tag.digits)
    local px, cell = Geometry.Px(p, 1), own.level
    local lean, H = B * C.tag.lean, B + 2 * T.line * px
    local w = math.floor((right:GetStringWidth() + 2 * T.pad + lean) / px + 0.5) * px
    cell.box:ClearAllPoints()
    cell.box:SetPoint("TOPRIGHT", p, "TOPRIGHT", T.line * px - edge, T.line * px - from)
    cell.box:SetSize(w, H)
    Render.CellPaint(cell, w / px, H / px, lean / px, "end", { color = own.tag.fill, alpha = 1 }, { color = C.ink, alpha = 1, size = T.line })
    right:ClearAllPoints()
    right:SetPoint("TOP", p, "TOPRIGHT", -(w - lean / 2) / 2 - edge / 2, -(from + (B - h) / 2))
end

-- A unit's level, or the player's, changed while its card is up.
local watch = CreateFrame("Frame")
watch:RegisterEvent("UNIT_LEVEL")
watch:RegisterEvent("PLAYER_LEVEL_UP")
watch:SetScript("OnEvent", function()
    for _, own in pairs(cards) do
        if own.drawn and own.unit and own.level.fill:IsVisible() then
            local fill, digits = levelTag(own.unit)
            wear(own, fill, digits, true)
        end
    end
end)

-- The room under the band of the header just added to card p, so what follows stands T.gap clear of its line. In the card's units, since
-- Daylight UI may scale the card after this.
function Look.Room(p)
    local item = headerOf(p)
    if not item or item ~= p.items[p.count] or item.spec.roomy or not bandColor(p) then return end
    item.spec.roomy = true
    Daylight.Tooltips.Room(p, item, T.under + T.line + T.gap)
end

-- The band behind card p's name, inside its border of size px. first: the header opens the card. True when it is drawn.
local function band(p, own, item, first, size)
    local title = item and item.title
    if not title then return false end
    local color, top, h = bandColor(p), stand(title)
    face(title, true, color ~= nil and top ~= nil)
    if not (color and top and plain(p.wantW)) then return false end
    local px = Geometry.Px(p, 1)
    local edge = size * px
    local from = first and edge or top - T.pad / 2
    local B = math.floor((top + h + T.under - from) / px + 0.5) * px
    own.band:ClearAllPoints()
    own.band:SetPoint("TOPLEFT", p, "TOPLEFT", edge, -from)
    own.band:SetSize(p.wantW - 2 * edge, B)
    Render.Paint(own.band, color, 1)
    own.line:ClearAllPoints()
    own.line:SetPoint("TOPLEFT", p, "TOPLEFT", edge, -from - B)
    own.line:SetSize(p.wantW - 2 * edge, T.line * px)
    Render.Paint(own.line, C.ink, 1)
    own.band:Show()
    own.line:Show()

    -- The name in one ink: the color code of a title inside it would not read on the band.

    local words = item.spec.title
    if not secret(words) and type(words) == "string" then
        title:SetText((words:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")))
    end
    tint(title, Style.Letters(color))
    local point, to, at, x = title:GetPoint(1)
    title:SetPoint(point, to, at, x, -(from + (B - h) / 2))
    if item.sub then item.sub:SetPoint(point, to, at, x, -(from + B + T.line * px + T.gap)) end
    level(p, own, item.right, from, B, edge)
    return true
end

-- Tag t solid: in its own color when it leads, else raised off the body with its word light.
-- ownText keeps the word in the color it was given (a spell's cost, in its power's color)
-- instead of the fill's ink.
-- Daylight UI's "tag" pool can hand the same frame to a header's tag on one draw and a spell's
-- fact on the next. Drop whichever of chips/factChips isn't this draw's store for t, so a stale
-- cell from its other role doesn't keep painting at that role's width underneath this one.
local function vacateOther(t, ownText)
    local other = ownText and chips or factChips
    local o = other[t]
    if o and o.ink then
        Render.CellAway(o.cell)
        o.ink = nil
    end
end

local function chip(t, leads, ownText)
    local s = Daylight.Tooltips.TagShell(t)
    local w, h = t:GetWidth(), t:GetHeight()
    local r, g, b = t.text:GetTextColor()
    if not (s and plain(w) and plain(h) and plain(r) and plain(g) and plain(b)) then return end
    vacateOther(t, ownText)
    local store = ownText and factChips or chips
    local o = store[t]
    if not o then
        o = { cell = Render.Cell(t, "BACKGROUND", 2) }
        o.cell.box:SetAllPoints(t)
        store[t] = o
    end
    if not (o.ink and math.abs(o.ink[1] - r) + math.abs(o.ink[2] - g) + math.abs(o.ink[3] - b) < 0.01) then o.own = { r, g, b } end
    local fill, px = leads and lifted(o.own) or C.button.fill, Geometry.Px(t, 1)
    o.ink = leads and Style.Letters(fill) or C.text
    s:SetAlpha(0)
    Render.CellPaint(o.cell, w / px, h / px, h * C.button.lean / px, "plate", { color = fill, alpha = 1 }, { color = C.ink, alpha = 1, size = T.chip })
    face(t.text, true, true)
    tint(t.text, ownText and o.own or o.ink)
end

local function unchip(t, ownText)
    local store = ownText and factChips or chips
    local o = store[t]
    if not (o and o.ink) then return end
    local s = Daylight.Tooltips.TagShell(t)
    if s then s:SetAlpha(1) end
    Render.CellAway(o.cell)
    tint(t.text, o.own)
    o.ink = nil
end

local function tagsOf(item) return item.tags or item.kind == "tags" and item.list or {} end

-- A joined cost whose halves are the game's own separate facts, folded into one line with a
-- break between them (below). Split it back apart so each half becomes its own tag instead of
-- one tag carrying a line Panel.Tags can't wrap.
local function splitLines(word)
    if not word:find("|n", 1, true) and not word:find("\n", 1, true) then return { word } end
    local out = {}
    for line in (word .. "\n"):gsub("|n", "\n"):gmatch("([^\n]*)\n") do
        if line ~= "" then out[#out + 1] = line end
    end
    return out
end

-- A finishing move's combo-point requirement comes from the game as its own tooltip line
-- ("1-5 Combo Points"), never joined to its energy cost. Daylight UI's own cost reader (Tips.
-- PowerIn) only recognizes Energy, Mana, Rage and Focus, so that line never becomes a cost: it
-- sits as a plain fact under the description instead, missing as a tag even when energy is also
-- paid (Rupture), and the only sign of the cost at all when it isn't (Eviscerate at 0 Energy:
-- owner, 2026-12-29). Pull it out of the facts and fold it into the cost, joined by the same
-- break splitLines (above) pulls back apart. Matched by the game's own COMBO_POINTS global, not
-- the English word, so another locale still finds it.
--
-- Only a bare requirement line counts ("1-5 Combo Points", "1 to 5 Combo Points", "2 Combo
-- Points"), never a sentence that happens to mention it, such as a builder's "Awards 2 combo
-- points" (Coordinator review, 2026-12-29): the word must be the whole line past its leading
-- number, nothing else before or after it.
local function comboWord()
    local w = rawget(_G, "COMBO_POINTS")
    return type(w) == "string" and w ~= "" and w or nil
end

local function comboFact(r)
    local word = comboWord()
    if not word then return nil end
    local w = word:lower()
    for i, f in ipairs(r.facts) do
        local t = f[1]
        if type(t) == "string" then
            local lt = t:lower()
            local pos = lt:find(w, 1, true)
            if pos then
                local lead, trail = lt:sub(1, pos - 1), lt:sub(pos + #w)
                local bareNumber = lead:match("^%d+%-?%d*%s*$") or lead:match("^%d+%s+to%s+%d+%s*$")
                if bareNumber and trail:match("^[%s%p]*$") then return i, t end
            end
        end
    end
end

local hookedSpells, originalRead
local function readWithCombo(n, lines, own)
    local r = originalRead(n, lines, own)
    local i, text = comboFact(r)
    if i then
        table.remove(r.facts, i)
        if r.cost then r.cost = r.cost .. "|n" .. text else r.cost, r.power = text, "COMBO_POINTS" end
    end
    return r
end

-- A spell card's cast/cost/range/cooldown as tags of their own, sized to their words and
-- wrapping onto a new row like a unit's "Rank 2" does, instead of Daylight UI's touching boxes
-- (owner, 2026-12-29: their cut corners clipped into each other). Daylight UI's own Panel.Tags
-- already sizes and wraps a row of tags and grows the card for the rows it takes; this sends a
-- spell's tiles through it instead of Panel.Tiles, so chip() (above) skins them the same way it
-- skins a header's tags. Only a cooldown's bare duration gets its word said, since cast, cost and
-- range read on their own. Scoped to spell cards (p.kind == "spell"): Daylight UI's settings
-- preview is one too and gets the same look, but another addon's own tiles piece (Foreign.lua)
-- keeps Daylight UI's boxes.
local hookedPanel, originalTiles
local function tilesAsTags(p, tiles)
    if p.kind ~= "spell" then return originalTiles(p, tiles) end
    local cooldown = Daylight.Tooltips.Word("Cooldown")
    local list = {}
    for _, tile in ipairs(tiles) do
        local word = tile[2] == cooldown and (tile[1] .. " " .. cooldown:lower()) or tile[1]
        for _, line in ipairs(splitLines(word)) do
            list[#list + 1] = { line, tile[3] }
        end
    end
    hookedPanel.Tags(p, list)
    p.items[p.count].pinnoFacts = true
end

-- Turned on and off with the look itself (Tooltips.lua start/stop), so Daylight UI's own tile
-- boxes come back the moment this look is off.
function Look.Hook()
    if originalTiles then return end
    local P = Daylight.Tooltips.RichPanel()
    if not P then return end
    hookedPanel, originalTiles = P, P.Tiles
    P.Tiles = tilesAsTags
    local S = Daylight.Tooltips.RichSpells()
    if S then
        hookedSpells, originalRead = S, S.Read
        S.Read = readWithCombo
    end
end

function Look.Unhook()
    if not originalTiles then return end
    hookedPanel.Tiles = originalTiles
    hookedPanel, originalTiles = nil, nil
    if hookedSpells then
        hookedSpells.Read = originalRead
        hookedSpells, originalRead = nil, nil
    end
end

-- A unit's health bar in the unit's color, after each of Daylight UI's paints of it.
function Look.Bar(bar)
    local c = health[bar]
    if not c then return end
    Render.Paint(bar:GetStatusBarTexture(), c, 1)
    if bar.shade then bar.shade:Hide() end
    local tall = bar:GetHeight()
    Render.BarFoot(bar, Geometry.Readable(tall) and tall / Geometry.Px(bar, 1) or nil, 1)
end

-- Card p as laid out now, in a border of size px.
function Look.Draw(p, size)
    local own = cards[p]
    if not own then
        local host = p.body or p
        own = { band = Render.Solid(host, "BACKGROUND", 1), line = Render.Solid(host, "BACKGROUND", 2), level = Render.Cell(host, "BACKGROUND", 3) }
        cards[p] = own
    end
    own.drawn = true
    local item, i = headerOf(p)
    if item then Daylight.Tooltips.NoIcon(p, item) end
    if band(p, own, item, i == 1, size) then
        for _, t in ipairs(p.wash or {}) do t:Hide() end
    else
        own.band:Hide()
        own.line:Hide()
        Render.CellAway(own.level)
    end
    for n = 1, p.count do
        local it = p.items[n]
        for at, t in ipairs(tagsOf(it)) do chip(t, at == 1 and it == item, it.pinnoFacts) end
        if it.kind == "rule" then
            Render.Paint(it.tex, C.ink, 1)
            it.tex:SetHeight(T.rule * Geometry.Px(p, 1))
        elseif it.kind == "bar" then
            health[it.bar] = it.spec.health and bandColor(p) or nil
            Look.Bar(it.bar)
        end
    end
end

-- Every card without this look; Daylight UI writes its own fonts and colors at its next fill.
function Look.Away()
    for p, own in pairs(cards) do
        if own.drawn then
            own.drawn = false
            own.band:Hide()
            own.line:Hide()
            Render.CellAway(own.level)
        end
    end
    for t in pairs(chips) do unchip(t) end
    for t in pairs(factChips) do unchip(t, true) end
    for bar in pairs(health) do health[bar] = nil end
end

-- What card p wears (tests): { band, line, level, drawn, right, tag }.
function Look.Of(p) return cards[p] end

-- A tag frame's chip in each store (tests): { header = chips[t], fact = factChips[t] }, to check
-- a pooled frame's stale role gets vacated when Daylight UI hands it a new one.
function Look.TagOf(t) return { header = chips[t], fact = factChips[t] } end
