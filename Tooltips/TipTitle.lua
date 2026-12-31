-- A plain tooltip's name (Study 094, A): comic letters, with one line under it in the tooltip's color. The rest of the tooltip stays Daylight
-- UI's. A tooltip of one line gets the letters alone. Rich cards are TipLook.lua's.
--
-- The client places a tooltip's lines, one under the other from the first, and takes no gap for one of them. So the room under the name is
-- top padding: every line of the game's stands lower by it, the game's first line is out of sight and its words are written where it stood.
-- They hang on the game's line, so nothing is measured and a name the game keeps secret is written like any other.

local _, ns = ...
if not ns.ready then return end

local Style, Render, Geometry, Media, Daylight = ns.Style, ns.Render, ns.Geometry, ns.Media, ns.Daylight
local Tips = Daylight.Tooltips
local C, T = Style.COMIC, Style.TIP.title

local Title = {}
ns.TipTitle = Title

local WEAK = { __mode = "k" }
local titles = setmetatable({}, WEAK)               -- tooltip -> { left, right, name, side, line, on, up, stale, done, ... }
local others = setmetatable({}, WEAK)               -- tooltip -> true while it shows with no name of ours
local ghosts = setmetatable({}, WEAK)               -- ghost -> { run, line }
local samples = setmetatable({}, WEAK)              -- preview box -> its line

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

local function plain(v) return not secret(v) and type(v) == "number" end

local function whole(r, g, b) return plain(r) and plain(g) and plain(b) end

-- The room under the name on frame f, and the line's height, in f's units.
local function room(f)
    local line = T.line * Geometry.Px(f, 1)
    return T.under + line + T.gap, line
end

-- The line's color: the tooltip's own, else its name's, else gold for a name in white or one that cannot be read.
local function lineColor(own, r, g, b)
    if own and whole(own[1], own[2], own[3]) then return ns.TipLook.Lifted(own) end
    if whole(r, g, b) and math.max(r, g, b) - math.min(r, g, b) > T.tinted then return ns.TipLook.Lifted({ r, g, b }) end
    return C.gold
end

local function nameColor(r, g, b)
    if whole(r, g, b) then return ns.TipLook.Lifted({ r, g, b }) end
    return { r, g, b }
end

-- Text fs in the comic letters at the player's title size.
local function letters(fs)
    local _, size, flags = GameTooltipHeaderText:GetFont()
    if not plain(size) then return end
    Render.FontFace(fs, Media.FontFile(Style.TYPE.title.font), size, flags)
end

-- The game's first line in the letters too, so the client makes the tooltip as wide as they are. Set again when the setting changed or
-- somebody gave the line another font. True when it was set.
local function face(own)
    local _, size = GameTooltipHeaderText:GetFont()
    local file = Media.FontFile(Style.TYPE.title.font)
    local reads, high = own.left:GetFont()
    if secret(reads) or not plain(high) or own.file == file and own.size == size and own.reads == reads and own.high == high then return end
    letters(own.left)
    letters(own.name)
    own.file, own.size = file, size
    own.reads, own.high = own.left:GetFont()
    return true
end

local function make(tip, left, right)
    local own = { left = left, right = right, stale = true, line = Render.Solid(tip, "ARTWORK", 1),
        name = Render.Text(tip, "GameTooltipHeaderText", nil, "ARTWORK"), side = Render.Text(tip, "GameTooltipHeaderText", nil, "ARTWORK") }
    own.name:SetJustifyH("LEFT")
    own.side:SetJustifyH("RIGHT")
    for _, t in ipairs({ own.line, own.name, own.side }) do t:Hide() end
    titles[tip] = own
    return own
end

-- fs over the game's text src, h higher and more wide: the last leaning letter reaches past its measured end.
local function over(fs, src, h, more)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", src, "TOPLEFT", 0, h)
    fs:SetPoint("BOTTOMRIGHT", src, "BOTTOMRIGHT", more, h)
end

local function hide(fs)
    local a = fs:GetAlpha()
    if secret(a) or a > 0 then fs:SetAlpha(0) end
end

-- The game's first line back, and the room under it.
local function lower(tip, own)
    if not own.up then return end
    own.up = false
    for _, t in ipairs({ own.line, own.name, own.side }) do t:Hide() end
    own.left:SetAlpha(1)
    if own.right then own.right:SetAlpha(1) end
    local r, b, l, t = tip:GetPadding()
    if whole(r, b, l) and plain(t) and math.abs(t - own.room) < 0.1 then tip:SetPadding(r, b, l, 0) end
end

-- The words of the game's first line, in their colors, and the line in color c.
local function write(tip, own, words, c)
    local r, g, b = own.left:GetTextColor()
    own.name:SetText(words)
    Render.TextColor(own.name, nameColor(r, g, b))
    Render.Paint(own.line, lineColor(c, r, g, b), 1)
    own.words, own.tint, own.stale = not secret(words) and words or nil, c, false
    own.r, own.g, own.b = nil, nil, nil
    if whole(r, g, b) then own.r, own.g, own.b = r, g, b end
    local right = own.right
    local beside = false
    if right and right:IsShown() then
        local t = right:GetText()
        beside = secret(t) or t ~= nil and t ~= ""
    end
    if beside then
        local file, size, flags = right:GetFont()
        if not secret(file) and plain(size) then Render.FontFace(own.side, file, size, flags) end
        own.side:SetText(right:GetText())
        Render.TextColor(own.side, { right:GetTextColor() })
    end
    own.side:SetShown(beside)
end

-- Whether what stands written is what the game's first line says now. A secret line is written once a fill.
local function current(own, words, c)
    if own.stale or own.tint ~= c then return false end
    if secret(words) then return true end
    if words ~= own.words then return false end
    local r, g, b = own.left:GetTextColor()
    return not whole(r, g, b) or r == own.r and g == own.g and b == own.b
end

local function raise(tip, own, words)
    local h, thick = room(tip)
    local r, b, l, t = tip:GetPadding()
    if not (whole(r, b, l) and plain(t)) then return lower(tip, own) end
    if not own.up or own.room ~= h then
        over(own.name, own.left, h, T.lean)
        if own.right then over(own.side, own.right, h, 0) end
        own.line:ClearAllPoints()
        own.line:SetPoint("TOPLEFT", own.left, "BOTTOMLEFT", 0, h - T.under)
        own.line:SetPoint("RIGHT", tip, "RIGHT", -T.edge, 0)
        own.line:SetHeight(thick)
        own.room, own.up, own.stale = h, true, true
        own.name:Show()
        own.line:Show()
    end
    if math.abs(t - h) > 0.1 then
        tip:SetPadding(r, b, l, h)
        t = select(4, tip:GetPadding())
    end
    own.pad = plain(t) and t or nil
    local c = Tips.TintOf(tip)
    if not current(own, words, c) then write(tip, own, words, c) end
    hide(own.left)
    if own.right then hide(own.right) end
end

-- Whether tooltip tip stands as its last Sync left it. Asked on each frame Daylight UI keeps the main tooltip, so it reads the least.
function Title.Settled(tip)
    if others[tip] then return true end
    local own = titles[tip]
    if not (own and own.done) then return false end
    if not own.up then
        local n = tip:NumLines()
        return plain(n) and n < 2
    end
    local _, _, _, t = tip:GetPadding()
    if not plain(t) or t ~= own.pad then return false end
    local words = own.left:GetText()
    return secret(words) or words == own.words
end

-- Shown tooltip tip's name as its lines are now: after a show, a paint of its colors and a fill. Its show clears its padding, so one that is
-- still being filled waits for that.
function Title.Sync(tip)
    local left, right = Tips.NameLine(tip)
    others[tip] = not left or nil
    if not left then return Title.Give(tip) end
    local own = titles[tip] or make(tip, left, right)
    own.on, own.done = true, true

    -- The client measured the line in its old font. A tooltip given its padding is measured again.

    if face(own) then tip:SetPadding(tip:GetPadding()) end
    local n, words = tip:NumLines(), left:GetText()
    if plain(n) and n > 1 and (secret(words) or type(words) == "string" and words ~= "") then return raise(tip, own, words) end
    lower(tip, own)
end

-- Tooltip tip is emptied for new lines, or painted.
function Title.Stale(tip)
    others[tip] = nil
    local own = titles[tip]
    if own then own.stale, own.done = true, false end
end

-- Tooltip tip's name in Daylight UI's font again. A font object brings its own color, so the line's is put back.
function Title.Give(tip)
    local own = titles[tip]
    if not (own and own.on) then return end
    own.on, own.done = false, false
    lower(tip, own)
    local r, g, b = own.left:GetTextColor()
    own.left:SetFontObject(GameTooltipHeaderText)
    Render.TextColor(own.left, { r, g, b })
    own.file = nil
end

function Title.Away()
    for tip in pairs(titles) do Title.Give(tip) end
end

local function shift(fs, by)
    local point, to, at, x, y = fs:GetPoint(1)
    fs:SetPoint(point, to, at, x, y + by)
end

-- The fading copy of tooltip tip, just made: the name and its line as they stood. Daylight UI copies the game's own first line, out of sight,
-- and the game may have taken the padding back by then, which leaves the lines under it too high.
function Title.Ghost(tip)
    local own = titles[tip]
    local g = own and Tips.GhostParts(tip)
    if not g then return end
    local seen = ghosts[g.frame]
    if not seen then
        seen = { line = Render.Solid(g.words, "ARTWORK", 1) }
        ghosts[g.frame] = seen
    end
    if seen.run == g.run then return end
    seen.run = g.run
    seen.line:Hide()
    local name = g.texts[1]
    if not (own.on and name and name:IsShown()) or name:GetText() ~= own.left:GetText() then return end
    letters(name)
    if not own.up then return end
    local h = own.room
    local beside = own.side:IsShown() and g.texts[2] or nil
    local _, _, _, x, y = name:GetPoint(1)
    local padded = -y > T.edge + h / 2
    for _, fs in ipairs(g.texts) do
        local titled = fs == name or fs == beside
        local _, _, _, _, top = fs:GetPoint(1)
        if fs:IsShown() and top <= 0 and titled == padded then shift(fs, titled and h or -h) end
    end
    if not padded then
        for _, icon in ipairs(g.icons) do
            if icon:IsShown() then shift(icon, -h) end
        end
    end
    Render.TextColor(name, nameColor(own.name:GetTextColor()))
    name:SetAlpha(1)
    if beside then beside:SetAlpha(1) end
    local _, thick = room(tip)
    local at = (padded and y + h or y) - name:GetHeight() - T.under
    seen.line:ClearAllPoints()
    seen.line:SetPoint("TOPLEFT", g.frame, "TOPLEFT", x, at)
    seen.line:SetPoint("TOPRIGHT", g.frame, "TOPRIGHT", -T.edge, at)
    seen.line:SetHeight(thick)
    Render.Paint(seen.line, lineColor(own.tint, own.r, own.g, own.b), 1)
    seen.line:Show()
end

-- The Settings Preview's box f with its name on text fs, colored c { r, g, b }, in a tooltip of color own, or nil. many: lines follow it. The room
-- they stand lower by. The name has the live one's room for its last leaning letter.
function Title.Sample(f, fs, c, own, many)
    letters(fs)
    fs:SetWidth(0)
    Render.TextColor(fs, nameColor(c[1], c[2], c[3]))
    local line = samples[f] or Render.Solid(f, "ARTWORK", 1)
    samples[f] = line
    line:SetShown(many)
    if not many then return 0 end
    fs:SetWidth(fs:GetStringWidth() + T.lean)
    local h, thick = room(f)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -T.under)
    line:SetPoint("RIGHT", f, "RIGHT", -T.edge, 0)
    line:SetHeight(thick)
    Render.Paint(line, lineColor(own, c[1], c[2], c[3]), 1)
    return h
end

-- What tooltip tip wears (tests): { left, right, name, side, line, on, up, room }.
function Title.Of(tip) return titles[tip] end

-- The line on tooltip ghost g (tests).
function Title.GhostLine(g) return ghosts[g] and ghosts[g].line end
