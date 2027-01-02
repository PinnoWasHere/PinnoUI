-- Daylight UI's loot roll cards to their drawing (Study 073; docs/tasks/lane-look-rolls.yaml). Shells.lua draws a card's box. On it stand:
--
-- - Title: a band in the item's quality color, with the name and the "1 of 2" on it in ink or white, and the icon standing over its edge.
-- - Timer: a bar as high as the seconds, which stand in it.
-- - Lines: each pick's icon level with its names, and the winner's name and roll on a gold plate.
-- - Foot: the item's kind beside where the roll stands. Once it is over the result has a strip of its own, and the kind stands by the icon.
--
-- The quality line along the card's top and the line beside copies of one item are away, and the light of a won roll stays inside the card.
-- A card slides in from the side and out again, and a burst pops behind the winner's plate (Moves.lua; Study 085). One you won has "Mine!"
-- land on its corner, which beats until the card goes (Study 100).
--
-- Daylight UI keeps every word, button and click, and lays the card out with its own numbers (Style.ROLL.sizes). On with every other box,
-- behind windows.otherOn.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Passage, Moves, Pow = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Passage, ns.Moves, ns.Pow
local DS, DW, DR = Daylight.Shells, Daylight.Windows, Daylight.Rolls
local Shells, K = ns.Shells, ns.Windows.Kit
local Page = K.Page
local guard = Daylight.Fit.Guard("rolls")
local C, ROLL, ROLL_WON, MOVE = Style.COMIC, Style.ROLL, Style.ROLL_WON, Style.MOVES.card
local PAD = 8                                       -- Daylight UI's room at a card's sides

local Cards = {}
ns.RollCards = Cards

local on = false
local hook, paint                                   -- while on
local cards = setmetatable({}, { __mode = "k" })    -- card -> its record
local lines = {}                                    -- a line beside copies of one item -> the frame it belongs to
local nowhere = CreateFrame("Frame")
nowhere:Hide()

function Cards.On() return on end

local function plain(n) return Geometry.Readable(n) and n or nil end
local function long(fs) return plain(fs:GetUnboundedStringWidth()) or 0 end

-- == What goes back ==

local function points(f)
    local out = {}
    for i = 1, f:GetNumPoints() do out[i] = { f:GetPoint(i) } end
    return out
end

local function put(f, list)
    f:ClearAllPoints()
    for _, p in ipairs(list) do f:SetPoint(unpack(p, 1, 5)) end
end

-- The pieces Daylight UI places once, when it makes a card.
local function placed(r) return { r.parts.icon:GetParent(), r.more.dup, r.parts.sub, r.parts.time, r.more.hit } end

-- Text fs with no outline: in the title font size reference px high, or in the body font at Daylight UI's size ("body"). nil: its own.
local function face(r, fs, how)
    if r.faces[fs] == how then return end
    r.faces[fs] = how
    local file = how and ns.Media.FontFile(Style.TYPE[how == "body" and "body" or "title"].font) or nil
    DW.PlainFace(fs, how ~= nil, file, how ~= "body" and how or nil)
end

-- == The pieces ==

local function make(card, parts)
    local more = DR.More(card)
    local host = parts.icon:GetParent()
    local r = { parts = parts, more = more, edge = DR.IconShell(parts), faces = {}, was = {}, seen = {}, plates = {},
        ring = Render.Outline(host, "BORDER", -2), ink = Render.Outline(host, "BORDER", -1), clip = CreateFrame("Frame", nil, card),
        band = Render.Solid(card, "BACKGROUND", 1), rule = Render.Solid(card, "BACKGROUND", 2),
        strip = Render.Solid(card, "BACKGROUND", 1), line = Render.Solid(card, "BACKGROUND", 2), bar = Render.Placard(more.timer, "BACKGROUND", 0) }
    r.clip:SetAllPoints(card)
    r.clip:SetClipsChildren(true)
    r.strip:Hide()
    r.line:Hide()
    r.bar.box:SetPoint("LEFT", more.timer, "TOPLEFT", PAD, -ROLL.at)
    r.bar.box:SetPoint("RIGHT", more.timer, "TOPRIGHT", -PAD, -ROLL.at)
    r.bar.box:SetHeight(ROLL.bar)
    r.measure = Render.Text(card, nil, nil, "BACKGROUND")
    r.measure:Hide()

    -- Names already on the card were cut to its width in Daylight UI's font.

    face(r, more.measure, "body")
    if #parts.rows > 0 then C_Timer.After(0, function() if on then guard(DR.Sizes, ROLL.sizes, cards) end end) end
    return r
end

-- The timer's bar over Daylight UI's own, which is out of sight and still tells its value and its beat near the end.
local function drawBar(r)
    local bar = r.parts.bar
    if not r.taken then return end
    if not bar:IsShown() then return Render.PlacardAway(r.bar) end
    local unit = Geometry.Px(r.more.timer, 1)
    local W = plain(r.bar.box:GetWidth())
    local lo, hi = bar:GetMinMaxValues()
    local at = plain(bar:GetValue())
    lo, hi = plain(lo), plain(hi)
    if not (W and W > 0 and at and lo and hi and hi > lo) then return end
    W = W / unit
    local H, share = ROLL.bar / unit, math.floor((at - lo) / (hi - lo) * W + 0.5) / W
    local alpha = plain(bar.fill:GetAlpha()) or 1
    local color = r.low and Style.HARM or C.gold
    if r.bar.fill:IsShown() and r.share == share and r.beat == alpha and r.tint == color and r.wide == W then return end
    r.share, r.beat, r.tint, r.wide = share, alpha, color, W
    Render.PlacardPaint(r.bar, W, H, 0, 0, { color = C.ink, alpha = 1 }, Style.ROLL_BAR,
        { share = share, color = color, alpha = alpha, lean = H * C.barEnd.lean })
end

-- The title: its words as large as they fit, from the most ROLL.name allows to the least.
local function title(card, r, color)
    local name, dup, head = r.parts.name, r.more.dup, r.more.head
    local word = Page.Dark(color)
    local from = 2 * PAD + ROLL.sizes.ICON
    face(r, dup, ROLL.line)
    dup:ClearAllPoints()
    dup:SetPoint("RIGHT", head, "RIGHT", -PAD, 0)
    local room = (plain(card:GetWidth()) or 0) - from - PAD - (long(dup) > 0 and long(dup) + 6 or 0)
    local s = name:GetText()
    local key = not ns.Windows.Secret(s) and tostring(s) .. ":" .. room or nil
    if key == nil or r.named ~= key then
        r.named = key
        name:SetWidth(0)
        local size = ROLL.name[1]
        face(r, name, size)
        local wide = long(name)
        if wide > room and wide > 0 then face(r, name, math.max(ROLL.name[2], size * room / wide)) end
    end
    name:ClearAllPoints()
    name:SetPoint("LEFT", head, "LEFT", from, 0)
    name:SetPoint("RIGHT", dup, "LEFT", -6, 0)
    Page.Ink(name, word, 1)
    Page.Ink(dup, word, 1)
end

local function icon(card, r)
    local host, v = r.parts.icon:GetParent(), ns.Windows.Values()
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, ROLL.rise)
    local ink = v.stroke.size > 0 and 2 or 0
    Render.OutlinePaint(r.ink, r.parts.icon, C.ink, 1, ink)
    Render.OutlinePaint(r.ring, r.parts.icon, v.keyline.color, v.keyline.alpha, v.keyline.size > 0 and ink + v.keyline.size or 0)
end

-- How a word in color starts. The color presets change the colors, so this is asked anew each time.
local function code(color) return (Style.TextCode(color, ""):sub(1, -3)) end
local CODE = "|c%x%x%x%x%x%x%x%x"

-- Your pick in gold, where Daylight UI has the player's accent, which may be too dark for the card. A result is white throughout.
local function pickInk(sum, done)
    local s = sum:GetText()
    if type(s) ~= "string" or ns.Windows.Secret(s) then return end
    local new = done and s:gsub(CODE, ""):gsub("|r", "") or s:gsub(CODE, code(C.gold))
    if new ~= s then sum:SetText(new) end
end

-- The item's kind and where the roll stands. The kind has the room the summary leaves in its row, and none when it does not fit whole.
local function foot(card, r, done)
    local sub, sum, box = r.parts.sub, r.parts.summary, r.more.foot
    face(r, sub, "body")
    face(r, sum, done and ROLL.line or "body")
    Page.Ink(sum, done and C.white or nil, 1)
    pickInk(sum, done)
    sub:ClearAllPoints()
    local fits = true
    if done then
        sub:SetPoint("LEFT", r.more.head, "BOTTOMLEFT", 2 * PAD + ROLL.sizes.ICON + 2, -ROLL.at + 4)
        sum:SetJustifyH("LEFT")
    else
        sub:SetPoint("LEFT", box, "LEFT", PAD, 0)
        sum:SetJustifyH("RIGHT")
        local ticks = r.more.ticks
        local room = (plain(card:GetWidth()) or 0) - 2 * PAD - (ticks:IsShown() and (plain(ticks:GetWidth()) or 0) + PAD or 0)
        fits = long(sub) + long(sum) + 12 <= room
    end
    Passage.Frame(sub, fits)
    local rises = done and not Passage.Shown(r.strip) and r.open == card.drop
    Passage.Frame(r.strip, done)
    Passage.Frame(r.line, done)
    if rises then Moves.Rise(r.strip, r.line, ROLL.sizes.SUM) end
end

-- A plate lies under its row's words. The client lifts it over them when Daylight UI raises the cards.
local function under(o, row) o.frame:SetFrameLevel(math.max(0, row:GetFrameLevel() - 1)) end

-- Stands a line's icon level with the middle of its first row of names.
local function level(r, row)
    local fs, pick = row.name, row.pick
    if not r.was[fs] then r.was[fs], r.was[pick] = points(fs), points(pick) end
    local high = plain(fs:GetLineHeight()) or 0
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", row.frame, "TOPLEFT", PAD + (plain(pick:GetWidth()) or 0) + 6, 0)
    fs:SetPoint("RIGHT", row.frame, "RIGHT", -PAD, 0)
    pick:ClearAllPoints()
    pick:SetPoint("RIGHT", fs, "TOPLEFT", -6, -high / 2)
    return high
end

-- "Mine!" on the corner of a card you won, as it is decided. It goes with the card.
local function mine(card, r, info)
    local you = false
    for _, p in ipairs(info and info.done and info.players or {}) do you = you or p.self and p.winner end
    if not you then
        if r.won then Pow.Leave(r.won) end
        return
    end
    if r.open ~= card.drop then return end
    local W = ROLL_WON
    if not r.won then
        local f = CreateFrame("Frame", nil, card)
        f:EnableMouse(false)
        f:Hide()
        r.won = Pow.New(f)
    end
    local f, z = r.won.front, (plain(card:GetWidth()) or 0) * W.letters
    f:SetFrameLevel(card:GetFrameLevel() + 12)
    f:ClearAllPoints()
    f:SetPoint("CENTER", card, "BOTTOMRIGHT", W.x * z, W.y * z)
    Pow.Show(r.won, { words = W.word, z = z / Geometry.Px(f, 1), wide = true })
end

-- The winner's name and roll, the first of its line, in ink on a gold plate.
local function winner(card, r, info)
    local kind
    local first = {}
    for _, p in ipairs(info and info.done and info.players or {}) do
        if p.pick and not first[p.pick] then
            first[p.pick] = true
            if p.winner then kind = p.pick end
        end
    end
    for _, row in ipairs(r.parts.rows) do
        local fs, o = row.name, r.plates[row.frame]
        face(r, fs, "body")
        local high = level(r, row)
        local s = row.kind == kind and fs:GetText() or nil
        local head, tail
        if type(s) == "string" and not ns.Windows.Secret(s) then
            head, tail = s:match("^(|c%x%x%x%x%x%x%x%x[^|]*|r |c%x%x%x%x%x%x%x%x[^|]*|r)(.*)$")
        end
        if head then
            local bare = head:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            fs:SetText(Style.TextCode(C.ink, bare) .. tail)
            Render.Face(r.measure, fs:GetFont())
            r.measure:SetText(bare)
            if not o then
                local f = CreateFrame("Frame", nil, row.frame)
                f:EnableMouse(false)
                o = Render.Cell(f, "BACKGROUND", 0)
                o.frame = f
                r.plates[row.frame] = o
            end
            under(o, row.frame)
            local unit = Geometry.Px(row.frame, 1)
            local W, H = long(r.measure) + 10, 16
            o.frame:ClearAllPoints()
            o.frame:SetPoint("LEFT", fs, "TOPLEFT", -5, -high / 2)
            o.frame:SetSize(W, H)
            o.box:SetAllPoints(o.frame)
            Render.CellPaint(o, W / unit, H / unit, 4 / unit, "plate", { color = C.gold, alpha = 1 }, { color = C.ink, alpha = 1, size = 2 })
            o.on = true
            if r.open == card.drop then Moves.Burst(card, card:GetFrameLevel() + 1, o.frame, o.box, W, H) end
        elseif o and o.on and not (type(s) == "string" and s:find(code(C.ink), 1, true) == 1) then
            o.on = false
            Render.CellAway(o)
        end
    end
    r.open = card.drop and not (info and info.done) and card.drop or nil
end

-- Where the pieces on the card itself hang.
local function lay(card, r, v)
    local side, rule = Geometry.Px(card, Render.EdgePx(v.border)), Geometry.Px(card, v.stroke.size)
    r.band:ClearAllPoints()
    r.band:SetPoint("TOPLEFT", card, "TOPLEFT", side, -side)
    r.band:SetPoint("BOTTOMRIGHT", r.more.head, "BOTTOMRIGHT", -side, 0)
    r.rule:ClearAllPoints()
    r.rule:SetPoint("TOPLEFT", r.band, "BOTTOMLEFT", 0, 0)
    r.rule:SetPoint("TOPRIGHT", r.band, "BOTTOMRIGHT", 0, 0)
    r.rule:SetHeight(rule)
    r.strip:ClearAllPoints()
    r.strip:SetPoint("TOPLEFT", r.more.foot, "TOPLEFT", side, 0)
    r.strip:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -side, side)
    r.line:ClearAllPoints()
    r.line:SetPoint("BOTTOMLEFT", r.strip, "TOPLEFT", 0, 0)
    r.line:SetPoint("BOTTOMRIGHT", r.strip, "TOPRIGHT", 0, 0)
    r.line:SetHeight(rule)
    Render.Paint(r.rule, v.stroke.color, v.stroke.alpha)
    Render.Paint(r.strip, v.strip.color, v.strip.alpha)
    Render.Paint(r.line, v.stroke.color, v.stroke.alpha)
end

-- == On and off ==

local function give(card, r)
    r.taken = false
    r.parts.line:Show()
    r.edge:GetParent():SetAlpha(1)
    r.parts.bar:SetAlpha(1)
    Render.OutlineAway(r.ring)
    Render.OutlineAway(r.ink)
    Render.PlacardAway(r.bar)
    for _, t in ipairs({ r.band, r.rule }) do t:Hide() end
    for _, t in ipairs({ r.strip, r.line }) do Passage.Frame(t, false) end
    for _, o in pairs(r.plates) do
        o.on = false
        Render.CellAway(o)
    end
    for fs in pairs(r.faces) do face(r, fs, nil) end
    if r.won then Pow.Leave(r.won) end
    r.named = nil
    Page.Ink(r.parts.name, nil)
    Page.Ink(r.more.dup, nil)
    Page.Ink(r.parts.time, nil)
    Page.Ink(r.parts.summary, nil)
    for f in pairs(r.was) do f:ClearAllPoints() end      -- some hang from each other
    for f, list in pairs(r.was) do put(f, list) end
    wipe(r.was)
    Passage.Frame(r.parts.sub, true)
    r.parts.summary:SetJustifyH("LEFT")
    DR.Light(card):SetParent(card)
end

local function take(card, r, info)
    local v = ns.Windows.Values()
    if not r.taken then
        for _, f in ipairs(placed(r)) do r.was[f] = points(f) end
    end
    r.taken = true
    if info ~= nil then r.info = info end
    info = r.info
    r.low = info and info.timeLow == true
    r.parts.line:SetShown(DW.Claimed("line", "rollcard") ~= false)
    r.edge:GetParent():SetAlpha(0)
    r.parts.bar:SetAlpha(0)
    lay(card, r, v)
    local color = Style.QualityInk(DS.Signal(r.edge) or v.rarity.color)
    Render.Paint(r.band, color, 1)
    r.band:Show()
    r.rule:Show()
    title(card, r, color)
    icon(card, r)
    r.more.hit:ClearAllPoints()
    r.more.hit:SetPoint("TOPLEFT", r.more.head, "TOPLEFT", 2 * PAD + ROLL.sizes.ICON, 0)
    r.more.hit:SetPoint("BOTTOMRIGHT", r.more.head, "BOTTOMRIGHT", 0, 0)
    face(r, r.parts.time, ROLL.line)
    Page.Ink(r.parts.time, C.white, 1)
    r.parts.time:ClearAllPoints()
    r.parts.time:SetPoint("RIGHT", r.bar.box, "RIGHT", -6, 0)
    foot(card, r, info ~= nil and info.done == true)
    mine(card, r, info)
    winner(card, r, info)
    drawBar(r)
    r.clip:SetFrameLevel(card:GetFrameLevel() + 1)
    DR.Light(card):SetParent(r.clip)
end

local function draw(card, r, info)
    if Shells.Why(DS.Of(card)) == nil then take(card, r, info) elseif r.taken then give(card, r) end
end

local function painted(card, parts, info)
    if not on then return end
    local r = cards[card]
    if not r then
        r = make(card, parts)
        cards[card] = r
        hooksecurefunc(parts.bar, "SetValue", function() if r.taken then guard(drawBar, r) end end)
    end
    draw(card, r, info)
end

local moving = false          -- whether cards that come and go slide: not those that stand as PenUltimate UI takes them
local nextAt = 0              -- when the next card may come

-- Slides in the cards that came with this layout and out those that left.
local function slide()
    local standing = {}
    for _, card in ipairs(DR.Cards()) do
        local r = cards[card]
        standing[card] = true
        if r and r.taken and r.stood ~= card.drop then
            r.stood = card.drop
            Moves.Out(card)
            if moving and Passage.Moves() then
                local now = GetTime()
                local at = math.max(now, nextAt)
                nextAt = at + Moves.Seconds(MOVE.apart)
                DR.Come(card, Moves.Px(card, MOVE.far), Moves.Seconds(MOVE.come), at - now)
            end
        end
    end
    for card, r in pairs(cards) do
        if r.stood and not standing[card] then
            r.stood = nil
            if r.won then Pow.Leave(r.won) end
            if r.taken and moving and Passage.Moves() and card:IsVisible() then
                DR.Go(card, Moves.Seconds(MOVE.go))
                Moves.Out(card, Moves.Px(card, MOVE.far), Moves.Seconds(MOVE.go))
            end
        end
    end
end

local function laid()
    if not on then return end
    slide()
    for _, r in pairs(cards) do for row, o in pairs(r.plates) do under(o, row) end end
    for _, b in ipairs(DR.Brackets()) do
        if not lines[b] then
            lines[b] = b:GetParent()
            b:SetParent(nowhere)
        end
    end
end

local function stop()
    on, moving = false, false
    DW.Unhook(hook)
    DW.Off(paint)
    hook, paint = nil, nil
    for b, home in pairs(lines) do
        b:SetParent(home)
        lines[b] = nil
    end
    for card, r in pairs(cards) do
        if r.taken then guard(give, card, r) end
    end
    guard(DR.Room, 0)
    guard(DR.Sizes, nil, cards)
end

local function wanted() return Shells.State() == "on" and ns.ModuleOn("windows") and ns.Switch("windows.otherOn", true) and DR.Available() end

-- Off is heard at once, in a fight too, as the boxes hear it (Shells.lua listen).
local listening = false
local function listen()
    if listening then return end
    listening = DW.OnSetting(function(scope) if on and scope == "PenUltimateUI" and not wanted() then stop() end end)
end

-- Takes the cards, gives them back, or draws them again after a windows setting changed.
function Cards.Apply()
    if not wanted() then
        if on then stop() end
        return
    end
    if on then
        for card, r in pairs(cards) do guard(draw, card, r) end
        return
    end
    hook = DR.Hook(Daylight.Fit.Heard("rolls", laid))
    if not hook then return end
    on = true
    listen()
    paint = DW.Paint(Daylight.Fit.Heard("rolls", painted), "rollcard")
    guard(DR.Room, ROLL.room)
    guard(DR.Sizes, ROLL.sizes, cards)
    guard(laid)
    moving = true
end
