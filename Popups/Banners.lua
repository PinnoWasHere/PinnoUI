-- Text banners (D21; Study 071): Daylight UI's level up, zone title, quest progress, pull timer, reputation, death and landing banners and
-- its crowd control alert on PenUltimate UI's placards and stars, in its font and colors. Style.BANNERS holds the look.
--
-- Daylight UI decides when, where and how long each shows, and how it moves and fades. PenUltimate UI writes on Daylight UI's own pieces: a
-- text's font, color and place, and an opacity through a frame it is put in, since a text and a picture have one alpha and Daylight UI fades
-- it. What Daylight UI writes meanwhile is kept, so off gives it back at once, on the screen and in a fight. The cards, tags and stars are
-- PenUltimate UI's, under Daylight UI's texts, and fade with them. All of it runs as Daylight UI draws: nothing while no banner shows.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Media, Passage, Pow = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Media, ns.Passage, ns.Pow
local B = Style.BANNERS
local DB = Daylight.Banners

local Banners = {}
ns.Banners = Banners

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

local DEFAULTS = Style.BannerDefaults()
local ROWS = {}
for _, b in ipairs(B.banners) do ROWS[b[1]] = b end

-- A banners setting, plain, or its default. A key with no default is nil.
function Banners.Get(key)
    local default = DEFAULTS[key]
    if default == nil then return nil end
    return Style.BannerPlain(ns.Get("banners." .. key), default)
end
local get = Banners.Get

-- == A region of Daylight UI's ==

local kept = setmetatable({}, { __mode = "k" })     -- region -> { color, text: as Daylight UI last wrote them; id: its banner; on, paint, all, words: while dressed }
local mine = false                                  -- PenUltimate UI is writing

-- Each banner's own guard: its errors count for it alone (Daylight.Fit).
local guards = {}
for id in pairs(ROWS) do guards[id] = Daylight.Fit.Guard("banner." .. id) end

local function write(id, f, ...)
    local was = mine
    mine = true
    guards[id](f, ...)
    mine = was
end

local function keep(r)
    local k = kept[r]
    if k then return k end
    k = { color = {} }
    kept[r] = k
    local text = r:GetObjectType() == "FontString"
    if text then
        k.color[1], k.color[2], k.color[3] = r:GetTextColor()
        k.x, k.y = r:GetShadowOffset()
        k.text = r:GetText()
        hooksecurefunc(r, "SetText", function(_, s)
            if mine then return end
            k.text = s
            if k.on and k.words then
                write(k.id, k.words)
                if k.after then write(k.id, k.after) end
            end
        end)
    else
        k.color[1], k.color[2], k.color[3] = r:GetVertexColor()
    end
    hooksecurefunc(r, text and "SetTextColor" or "SetVertexColor", function(_, cr, cg, cb)
        if mine then return end
        k.color[1], k.color[2], k.color[3] = cr, cg, cb
        if k.on then write(k.id, k.all or k.paint) end
    end)
    return k
end

-- Draws region r at opacity a times what Daylight UI fades it to.
local function veil(r, a)
    local k = keep(r)
    if a >= 1 then
        if k.veiled then
            r:SetParent(k.home)
            k.veil:Hide()
        end
        k.veiled = false
        return
    end
    if not k.veil then
        k.home = r:GetParent()
        k.veil = CreateFrame("Frame", nil, k.home)
        k.veil.holds = true
        k.veil:SetAllPoints(k.home)
        k.veil:SetFrameLevel(k.home:GetFrameLevel())
    end
    k.veil:SetAlpha(a)
    k.veil:SetShown(a > 0)                          -- a texture blended with MOD draws at any opacity
    if not k.veiled then r:SetParent(k.veil) end
    k.veiled = true
end

-- == Words ==

-- Shows text k.text of fs through change, a function of a plain text. A secret one stays whole.
local function reword(fs, k, change)
    if secret(k.text) or type(k.text) ~= "string" then return end
    local s = change(k.text)
    if s ~= k.text or k.worded then fs:SetText(s) end
    k.worded = s ~= k.text
end

-- The pull timer's last seconds take a color of their own.
local function last(fs)
    local s = fs:GetText()
    local n = not secret(s) and tonumber(s) or nil
    return n ~= nil and n <= get("pullLast")
end

-- Whether p is the pull timer at zero, where Daylight UI writes a word in place of the seconds.
local function atZero(p)
    local s = p.id == "pull" and not p.sample and p.texts.Number:GetText()
    return not secret(s) and type(s) == "string" and s ~= "" and not s:find("%d")
end

-- The color of the card fs stands on where good news filled it: a met objective's, a finished quest's or a return to life's. nil elsewhere.
local function goodCard(p, key, fs, v)
    if p.id == "quest" then
        return p.kind == "done" and v.DoneBar.color or p.kind == "complete" and v.Ready.color or nil
    end
    return p.id == "death" and key == "Name" and DB.Returned(fs:GetText()) and v.Back.color or nil
end

local function inkOf(p, key, fs, k, v)
    local l = v[key]
    if p.id == "pull" and key == "Number" and last(fs) then l = v.Last end
    local card = goodCard(p, key, fs, v)
    if card then return Style.Letters(card) end
    return l.theirs and k.color or l.color
end

local ALIAS = { Old = "Number" }                    -- the level before, which rolls away
local LAYERS = {}                                   -- banner id -> layer key -> its row
for id, b in pairs(ROWS) do
    LAYERS[id] = {}
    for _, l in ipairs(b[3]) do LAYERS[id][l[1]] = l end
end

-- Daylight UI's small words are in capitals. Those of a language without other letters than A to Z are told in a tag's own case.
local function natural(s)
    s = Style.PlainText(s)
    if not s:find("^[A-Z ]+$") then return s end
    return s == "LEVEL" and "Level up" or s:sub(1, 1) .. s:sub(2):lower()
end

local arrange, zero

local function dressText(p, fs, key, v)
    local layer = LAYERS[p.id][key]
    local k = keep(fs)
    k.id, k.on = p.id, true
    if not p.sample then DB.HoldFont(fs, true) end
    local face = DB.Font(p.id) or get(layer[3] == "name" and "font" or "words")

    -- Whole quarters of a unit, as Daylight UI's own, so a slider makes few fonts.

    local size = math.floor(v[key].size * DB.TextScale() * 4 + 0.5) / 4
    p.px[key] = size / Geometry.Px(p.frame, 1)
    local outline = get("outline")
    local function lettered()
        local plain = layer.plain or goodCard(p, key, fs, v) ~= nil
        local line = not plain and outline ~= "" and Style.BURST.lines[layer.line] or nil
        Render.Font(fs, face, size / Geometry.Px(fs, 1), { outline = (plain or line) and "" or outline,
            shadow = { color = get("shadowColor"), alpha = plain and 0 or get("shadowAlpha"), x = B.shadow.x, y = B.shadow.y } })
        ns.Burst.Letters(fs, size, line, function(t) Render.Font(t, face, size / Geometry.Px(fs, 1), { outline = "", shadow = false }) end)
    end
    lettered()
    function k.paint() Render.TextColor(fs, inkOf(p, key, fs, k, v)) end
    function k.words()
        reword(fs, k, key == "Gains" and function(s) return Style.GainText(s, v.Gain.color) end or key == "Tagged" and natural or Style.PlainText)
    end

    -- An alert writes its texts every frame, and measures none.

    if not p.alert then
        function k.after()
            if p.id == "death" and key == "Name" then
                lettered()
                k.paint()
            end

            arrange(p)
            if p.id == "pull" then zero(p) end
        end
    end
    k.words()
    k.paint()
    veil(fs, p.zero and key == "Number" and 0 or v[key].alpha)
end

local function giveText(fs)
    local k = kept[fs]
    k.on = false
    ns.Burst.Letters(fs)
    reword(fs, k, function(s) return s end)
    DB.HoldFont(fs, false)
    fs:SetShadowOffset(k.x, k.y)
    Render.TextColor(fs, k.color)
    veil(fs, 1)
end

-- == The cards, tags and stars ==

local LEVEL = { burst = 0, pow = 0, card = 1, tag = 2 }      -- under the banner's own frame, which is lifted over them
local LIFT = 3

local function fade(s, a) s.frame:SetAlpha(a) end

-- Gives shape s the opacity a its text took: along with it while Daylight UI fades it by steps, over a moment where it set the end at once.
local function follow(p, s, a)
    if secret(a) then return end
    local was = s.now or 0
    s.now = a
    if a - was > 0.5 or (p.id == "pull" and was - a > 0.5) then
        Passage.Light(s, a > 0.5, fade)
    else
        Passage.Forget(s)
        s.frame:SetAlpha(a)
    end
end

local function shape(p, l)
    local s = p.shapes[l[1]]
    if s then return s end
    s = { frame = CreateFrame("Frame", nil, p.frame), layer = l, kind = l[3] }
    s.frame:EnableMouse(false)
    p.shapes[l[1]] = s
    if s.kind == "burst" then
        s.burst = ns.Burst.New(s.frame, "ARTWORK", 0)
        s.burst.box:SetPoint("CENTER")
    elseif s.kind == "pow" then
        local f = CreateFrame("Frame", nil, s.frame)
        f:EnableMouse(false)
        f:SetPoint("CENTER")
        f:Hide()
        s.pow = Pow.New(f)
        return s
    else
        s.card = Render.Placard(s.frame, "ARTWORK", 0)
        s.card.box:SetAllPoints(s.frame)
    end

    -- PenUltimate UI's own words lie on the tag itself, so they fade with it.

    if l.text and not p.texts[l.of] then
        p.texts[l.of] = Render.Text(s.frame)
        p.texts[l.of]:SetText(l.text)
    end
    if s.kind == "burst" then return s end
    local lead = l.lead and p.lead or p.texts[l.with or l.of]
    s.now = lead:GetAlpha()
    s.frame:SetAlpha(s.now)
    hooksecurefunc(lead, "SetAlpha", function(_, a) follow(p, s, a) end)
    return s
end

local function theirs(p) return keep(p.texts.Tagged).color end

-- What colors card or tag s now, and the part of it that is filled.
local function colorOf(p, s)
    local key, v = s.layer[1], p.v
    local color, part = v[key].theirs and theirs(p) or v[key].color, nil
    if p.alert and p.alert.whole then return v[p.alert.quiet and "Quiet" or "Bar"].color end
    if p.id == "death" and key == "Card" and DB.Returned(p.texts.Name:GetText()) then color = v.Back.color end
    if s.layer.bar then
        if p.kind == "complete" then return v.Ready.color end
        local bar = p.kind == "done" and v.DoneBar.color or v.Bar.theirs and Style.Mix(theirs(p), Style.COMIC.ink, 0.25) or v.Bar.color
        part = p.bar.bar:IsShown() and { share = p.share or 0, color = bar, alpha = v.Bar.alpha, texture = Media.BarFile(v.Bar.texture) } or nil
    end
    return color, part
end

local function paintCard(p, s)
    local color, part = colorOf(p, s)
    local P, a = s.kind == "tag" and B.lines or s.layer.alert and B.alert.lines or Style.PLACARD, p.v[s.layer[1]].alpha
    local lean = s.H * P.lean
    Render.PlacardPaint(s.card, s.W, s.H, lean, lean, { color = color, alpha = a }, P, part)
end

-- A text's width in physical px, or nil where it cannot be measured.
local function widthOf(p, fs)
    if secret(fs:GetText()) then return nil end
    local w = fs:GetStringWidth()
    if secret(w) or type(w) ~= "number" then return nil end
    return w / Geometry.Px(p.frame, 1)
end

local function empty(fs)
    local s = fs:GetText()
    return not secret(s) and (s == nil or s == "")
end

-- == Words on a beating burst ==

-- What Pow.Show draws shape s with, for lasts seconds (nil: until it is told to go).
local function burstOf(p, s, lasts)
    local v = p.v[s.layer[1]]
    return { words = s.layer.text, z = v.size * DB.TextScale() / Geometry.Px(p.frame, 1), text = p.v.Word.color, fill = v.color, wide = true, lasts = lasts }
end

-- Where the middle of the level's burst stands over that of its number, in Daylight UI's units.
local function overNumber(p) return 1.3 * p.v.Burst.size * DB.TextScale() end

local function layPow(p, s)
    s.frame:SetFrameLevel(math.max(0, p.frame:GetFrameLevel() - LIFT))
    s.frame:ClearAllPoints()
    if p.sample and p.id == "pull" then

        -- The sample has both, the word right of the number.

        s.frame:SetPoint("CENTER", p.middle, "CENTER", 3 * p.v.Number.size * DB.TextScale(), 0)
    else
        s.frame:SetPoint("CENTER", p.middle, "CENTER", 0, p.id == "level" and overNumber(p) or 0)
    end
    s.frame:SetSize(1, 1)
    s.frame:Show()

    -- At rest in the settings, and on one that is up, whose colors or size changed.

    if p.sample or s.pow.on then Pow.Rest(s.pow, burstOf(p, s)) end
end

-- Has p's burst land, and go after lasts seconds.
local function landPow(p, key, lasts)
    if p.on then Pow.Show(p.shapes[key].pow, burstOf(p, p.shapes[key], lasts)) end
end

-- The pull timer's word at zero takes the place of the number and its star. Daylight UI keeps it for a second.
function zero(p)
    local now = atZero(p)
    if now == (p.zero == true) then return end
    p.zero = now
    veil(p.texts.Number, now and 0 or p.v.Number.alpha)
    p.shapes.Burst.frame:SetShown(not now)
    if now then landPow(p, "Go", 1 + Pow.Leaves()) else Pow.Leave(p.shapes.Go.pow) end
end

local function layShape(p, s)
    if s.kind == "pow" then return layPow(p, s) end
    local l, u = s.layer, Geometry.Px(p.frame, 1)
    local fs = p.texts[l.of]
    local z = p.px[l.of]
    s.frame:SetFrameLevel(math.max(0, p.frame:GetFrameLevel() - LIFT + (l.alert and 0 or LEVEL[s.kind])))
    s.frame:SetShown(l.alert or not empty(p.texts[l.needs or l.of]) and not (p.zero and s.kind == "burst"))
    s.frame:ClearAllPoints()
    if l.alert then
        local v = p.v[l[1]]
        s.H, s.W, s.icon = Geometry.Even(v.BarHeight / u), Geometry.Even(v.BarWidth / u), Geometry.Even(v.IconSize / u)
        s.frame:SetPoint("CENTER", p.frame, "CENTER", s.icon / 4 * u, 0)
        s.frame:SetSize(s.W * u, s.H * u)
        paintCard(p, s)
        return
    end
    if s.kind == "burst" then
        local star, v = Media.COMIC.star, p.v[l[1]]

        -- "Pull" and a long count are wider than a second's digits: the star grows with them.

        local r = z * l.tall
        local wide = p.id == "pull" and widthOf(p, fs) or 0
        r = math.max(r, wide * 0.62)
        s.W, s.H = Geometry.Even(2 * r * star.wide), Geometry.Even(2 * r * star.high)
        s.frame:SetPoint("CENTER", p.middle or fs, "CENTER")
        s.frame:SetSize(s.W * u, s.H * u)
        ns.Burst.Paint(s.burst, r, v.color, v.alpha, u)
        return
    end
    local w = widthOf(p, fs)
    if w and p.texts.Count then w = w + (empty(p.texts.Count) and 0 or B.count + (widthOf(p, p.texts.Count) or 0)) end
    s.H = Geometry.Even(z * l.tall)
    s.W = Geometry.Even(math.max((l.wide or not w and p.wide * 0.6 or 0) / u, w and w + 2 * z * l.pad or 0))
    if p.id == "quest" then
        s.frame:SetPoint("TOP", p.frame, "TOP")
    else
        s.frame:SetPoint("CENTER", l.lead and p.middle or fs, "CENTER")
    end
    s.frame:SetSize(s.W * u, s.H * u)
    paintCard(p, s)
end

-- == Where the texts stand ==

-- On the card's top left corner. rise: how far Daylight UI still has it to go.
local function onCorner(p, r, _, rise)
    local c, t, u = p.shapes.Card, p.shapes.Tag, Geometry.Px(p.frame, 1)
    r:SetPoint("CENTER", c.frame, "TOPLEFT", (t.W / 2 - B.hang) * u, (t.H / 2 - B.over) * u + (rise or 0))
end

-- at share of the star's number over (or under) its middle.
local function byStar(at)
    return function(p, r) r:SetPoint("CENTER", p.middle, "CENTER", 0, at * p.px.Number * Geometry.Px(p.frame, 1)) end
end

local PLACE = {
    level = {
        { "middle", function(p, r, from)
            local at = from[1]
            if at then r:SetPoint(at[1], at[2], at[3], at[4], at[5] - overNumber(p)) end
        end },
        { "Gains", byStar(-1.35) }, { "Talents", byStar(-1.98) },
    },
    pull = { { "Tagged", byStar(-0.8) } },
    death = { { "Tagged", onCorner } },
    flight = { { "Tagged", onCorner } },
    rep = { { "Tagged", function(p, r, from) onCorner(p, r, nil, from[1] and from[1][5] - 6) end } },
    zone = {
        { "Tagged", onCorner },
        { "Sub", function(p, r)
            local u = Geometry.Px(p.frame, 1)
            r:SetPoint("CENTER", p.shapes.Card.frame, "BOTTOM", 0, -(B.below + p.shapes.SubCard.H / 2) * u)
        end },
        { "Pvp", function(p, r)
            local card = empty(p.texts.Sub) and p.shapes.Card or p.shapes.SubCard
            r:SetPoint("TOP", card.frame, "BOTTOM", 0, -B.below * Geometry.Px(p.frame, 1))
        end },
    },
    cc = {
        { "Name", function(p, r)
            local s, u = p.shapes.Card, Geometry.Px(p.frame, 1)
            r:SetPoint("LEFT", s.frame, "LEFT", (s.icon / 2 + B.alert.words * s.H) * u, 0)
            r:SetPoint("RIGHT", p.texts.Time, "LEFT", -B.count * u, 0)
        end },
        { "Time", function(p, r)
            local s = p.shapes.Card
            r:SetPoint("RIGHT", s.frame, "RIGHT", -B.alert.time * s.H * Geometry.Px(p.frame, 1), 0)
        end },
    },
    quest = {
        { "Words", function(p, r)
            local u, card = Geometry.Px(p.frame, 1), p.shapes.Card.frame
            r:SetPoint("LEFT", card, "LEFT", B.words * u, 0)
            if secret(r:GetText()) then r:SetPoint("RIGHT", card, "RIGHT", -B.count * u, 0) end
        end },
        { "Count", function(p, r) r:SetPoint("RIGHT", p.shapes.Card.frame, "RIGHT", -B.count * Geometry.Px(p.frame, 1), 0) end },
        { "row", function(p, r, from)
            local step = (p.shapes.Card.H + 2 * (Style.PLACARD.ink + Style.PLACARD.white) + B.over) * Geometry.Px(p.frame, 1)
            r:SetPoint("TOP", from[1][2], "TOP", 0, -(p.index - 1) * step)
        end },
    },
}

local stands = setmetatable({}, { __mode = "k" })   -- region -> { from = Daylight UI's points, put = PenUltimate UI's place while on }

local function points(r)
    local out = {}
    for i = 1, r:GetNumPoints() do out[i] = { r:GetPoint(i) } end
    return out
end

local function stand(p, r, put)
    local s = stands[r]
    if not s then
        s = { from = points(r) }
        stands[r] = s
        hooksecurefunc(r, "ClearAllPoints", function() if not mine then s.from = {} end end)
        hooksecurefunc(r, "SetPoint", function(_, point, ...)
            if mine then return end
            local at = #s.from + 1
            for i, f in ipairs(s.from) do if f[1] == point then at = i end end
            s.from[at] = { point, ... }
            if s.put then write(p.id, s.put) end
        end)
    end
    function s.put()
        r:ClearAllPoints()
        put(p, r, s.from)
    end
    s.put()
end

local function giveStand(r)
    local s = stands[r]
    if not s then return end
    s.put = nil
    r:ClearAllPoints()
    for _, f in ipairs(s.from) do r:SetPoint(unpack(f, 1, 5)) end
end

local function regionOf(p, key) return key == "row" and p.frame or key == "middle" and p.middle or p.texts[key] end

-- Lays every shape of banner p round its text of now, and the texts that stand by one.
function arrange(p)
    for _, l in ipairs(ROWS[p.id][3]) do if LEVEL[l[3]] then layShape(p, shape(p, l)) end end
    for _, at in ipairs(PLACE[p.id]) do stand(p, regionOf(p, at[1]), at[2]) end
end

-- == The bars ==

local function dressBar(p)
    local bar = p.bar.bar
    if not p.share then
        p.share = p.bar.share
        if not p.sample then
            p.share = bar:GetValue()
            hooksecurefunc(bar, "SetValue", function(_, s)
                if secret(s) then return end
                p.share = s
                if p.on then guards[p.id](paintCard, p, p.shapes.Card) end
            end)
        end
    end
    if p.bar.veil then
        for _, r in pairs(p.bar.veil()) do veil(r, 0) end
    elseif not p.sample then
        bar:SetAlpha(0)
    end
end

local function giveBar(p)
    if p.bar.veil then
        for _, r in pairs(p.bar.veil()) do veil(r, 1) end
        return
    end
    p.bar.bar:SetAlpha(1)
end

-- == The crowd control alert ==
--
-- The client runs its bar down from a duration no Lua may read, so the card is filled by a bar of PenUltimate UI's that takes the same one. Its
-- name, icon and time may be secret: they stay in Daylight UI's own texts and texture.

local alerts = setmetatable({}, { __mode = "k" })   -- Daylight UI's alert -> its part

local function paintAlert(p)
    local a, s, v = p.alert, p.shapes.Card, p.v
    local u = Geometry.Px(p.frame, 1)
    local lean = s.H * Style.PLACARD.lean
    paintCard(p, s)

    -- A full bar ends where the card starts to lean: its own leaning end is the rest.

    a.fill:SetSize((s.W - lean) * u, s.H * u)
    a.fill:SetFrameLevel(s.frame:GetFrameLevel() + 1)
    a.fill:SetStatusBarTexture(Media.BarFile(v.Bar.texture))
    local color, alpha = v[a.quiet and "Quiet" or "Bar"].color, v.Bar.alpha
    a.fill:SetStatusBarColor(color[1], color[2], color[3], alpha)
    a.fill:SetShown(not a.whole)
    Render.BarEnd(a.fill, s.H, color, alpha, Style.PLACARD.lean, Style.COMIC.barEnd.dots, { color = color, alpha = 1, size = 2 }, true)
end

-- The live alert's bar was set: a for its part's alert. timed: the effect has an end to run down to.
local function onTimed(p, timed)
    local a = p.alert
    a.whole, a.quiet = not timed, DB.Quiet()
    local left = timed and DB.HeldFor()
    a.ends = left and GetTime() + left or nil
    if p.on then write(p.id, paintAlert, p) end
end

local function makeAlert(p)
    local a, s = p.alert, p.shapes.Card
    a.fill = CreateFrame("StatusBar", nil, s.frame)
    a.fill:EnableMouse(false)
    a.fill:SetPoint("TOPLEFT", s.frame, "TOPLEFT")
    a.fill:SetMinMaxValues(0, 1)
    a.fill:SetValue(a.share or 0)
    a.ring = { ink = Render.Ink(a.art, "OVERLAY", 2), white = Render.Ink(a.art, "OVERLAY", 1) }
    if a.kind ~= "frame" then return end
    a.whole = not a.bar:IsShown()
    a.quiet = DB.Quiet()
    hooksecurefunc(a.bar, "SetTimerDuration", function(_, ...)
        a.timer = { n = select("#", ...), ... }
        a.fill:SetTimerDuration(...)
    end)
    hooksecurefunc(a.bar, "SetShown", function(_, timed) onTimed(p, timed) end)
    p.frame:HookScript("OnHide", function() a.landed = nil end)
end

local function liveAlert()
    for _, q in pairs(alerts) do if q.alert.kind == "frame" then return q end end
end

-- The fading copy goes on from where the live alert was.
local function copyAlert(p)
    local a, live = p.alert, liveAlert()
    if not (live and live.alert.fill) then return end
    a.whole, a.quiet = live.alert.whole, live.alert.quiet
    if live.alert.timer then a.fill:SetTimerDuration(unpack(live.alert.timer, 1, live.alert.timer.n)) end
    p.texts.Time:SetText(live.texts.Time:GetText())
    p.texts.Time:SetShown(live.texts.Time:IsShown())
end

local function dressAlert(p)
    local a, s, u = p.alert, p.shapes.Card, Geometry.Px(p.frame, 1)
    if not a.fill then makeAlert(p) end
    if a.kind == "ghost" then copyAlert(p) end
    if a.bar then a.bar:SetAlpha(0) end
    paintAlert(p)

    local P, z = B.alert.lines, s.icon
    if a.kind then DB.BareIcon(p.frame, true) end
    a.art:ClearAllPoints()
    a.art:SetPoint("CENTER", s.frame, "LEFT")
    a.art:SetSize(z * u, z * u)
    a.icon:ClearAllPoints()
    a.icon:SetAllPoints(a.art)
    local box = { { z, 0 }, { z, z }, { 0, z }, { 0, 0 } }
    Render.InkPaint(a.ring.white, a.art, z, z, box, -0.5, P.white, P.whiteColor, 1)
    Render.InkPaint(a.ring.ink, a.art, z, z, box, -P.ink, 0, P.inkColor, 1)
end

local function giveAlert(p)
    local a = p.alert
    Render.InkAway(a.ring.white)
    Render.InkAway(a.ring.ink)
    if a.kind == "ghost" then p.texts.Time:Hide() end
    if a.bar then a.bar:SetAlpha(1) end
    if a.kind then DB.BareIcon(p.frame, false) end
end

-- == One banner ==

local class = ns.Player.OwnClass()

local function values(p)
    return Style.BannerValues(get, ROWS[p.id], class, function(setting) return DB.Color(setting, p.frame) end)
end

local function dress(p, v)
    if not p.level then
        p.level, p.px, p.shapes = p.frame:GetFrameLevel(), {}, {}
        for _, l in ipairs(ROWS[p.id][3]) do if l.text then shape(p, l) end end
    end
    if not p.on then p.frame:SetFrameLevel(p.level + LIFT) end
    p.v, p.on, p.stale = v, true, nil

    -- Daylight UI has settled the zone's status, or the standing's color, once it colors this one.

    if p.last then keep(p.last).all = function() dress(p, values(p)) end end
    for key, fs in pairs(p.texts) do dressText(p, fs, ALIAS[key] or key, v) end
    for _, list in ipairs({ p.veil, p.glow }) do
        for _, r in ipairs(list) do veil(r, 0) end
    end
    if p.bar then dressBar(p) end
    arrange(p)
    if p.alert then dressAlert(p) end
end

local function undress(p)
    p.on, p.stale = false, nil
    p.frame:SetFrameLevel(p.level)
    for _, at in ipairs(PLACE[p.id]) do giveStand(regionOf(p, at[1])) end
    for _, fs in pairs(p.texts) do giveText(fs) end
    for _, list in ipairs({ p.veil, p.glow }) do
        for _, r in ipairs(list) do veil(r, 1) end
    end
    for _, s in pairs(p.shapes) do s.frame:Hide() end
    if p.bar then giveBar(p) end
    if p.alert then giveAlert(p) end
    if p.id == "quest" then DB.Fit(p.frame) end
end

-- Dresses a sample's part (Daylight.Banners.Sample) as the live banner is.
function Banners.PaintSample(p)
    if p.again then p.again() end
    write(p.id, dress, p, values(p))
end

-- == On and off ==

local parts = {}                                    -- id -> its parts, once Daylight UI made them
local on = {}                                       -- id -> true while PenUltimate UI dresses it
local quests, flights, alerting, landing, leveling  -- the hooks

local function wanted(id) return ns.ModuleOn("banners") and get(id .. "On") and DB.Available(id) end

-- Whether PenUltimate UI draws banner id once Daylight UI makes it.
Banners.Wanted = wanted

local function dressAll(id)
    parts[id] = parts[id] or DB.Parts(id)
    if id == "cc" then for _, p in ipairs(parts.cc or {}) do alerts[p.frame] = p end end
    local v = parts[id] and values(parts[id][1])
    for _, p in ipairs(parts[id] or {}) do write(id, dress, p, v) end
    on[id] = parts[id] and true
end

-- The size all banners share changed. One on screen takes it at once, a hidden one as it next shows, so a drag draws only what is seen.
local function resizeAll()
    for id in pairs(on) do
        if not ROWS[id].own then
            local v = values(parts[id][1])
            for _, p in ipairs(parts[id]) do
                if p.frame:IsVisible() then
                    write(id, dress, p, v)
                else
                    p.v, p.stale = v, true
                    if not p.waits then
                        p.waits = true
                        p.frame:HookScript("OnShow", function() if p.stale then write(id, dress, p, p.v) end end)
                    end
                end
            end
        end
    end
end

-- Heard while the look is off too: a row does not hold what kind of line it shows.
local function questDrawn(row, kind)
    parts.quest = parts.quest or DB.Parts("quest")
    for _, p in ipairs(parts.quest or {}) do
        if p.frame == row then
            p.kind = kind
            if on.quest then write("quest", dress, p, p.v) end
        end
    end
end

local function landed()
    if wanted("flight") and not on.flight then dressAll("flight") end
end

-- Daylight UI laid out alert f, or made it just now.
local function alertDrawn(f)
    if not wanted("cc") then return end
    if not parts.cc then return dressAll("cc") end
    local p = alerts[f]
    if not p then
        p = DB.AlertPart(f)
        alerts[f] = p
        table.insert(parts.cc, p)
    end
    write("cc", dress, p, values(p))
    if p.on and p.alert.kind == "ghost" and f:IsShown() then ns.AlertMoves.Leave(p, liveAlert()) end
end

-- An effect landed on alert f.
local function alertLands(f)
    local p = on.cc and alerts[f]
    if p and p.on then ns.AlertMoves.Land(p) end
end

-- Daylight UI began to play a level up, and holds it for lasts seconds.
local function leveled(lasts)
    if not on.level then return end
    for _, p in ipairs(parts.level) do write("level", landPow, p, "Burst", lasts + Pow.Leaves()) end
end

local function hook()
    leveling = leveling or DB.Available("level") and DB.OnLevel(leveled)
    landing = landing or DB.Available("cc") and DB.OnAlertLand(alertLands)
    alerting = alerting or DB.Available("cc") and DB.OnAlert(alertDrawn)
    quests = quests or DB.Available("quest") and DB.OnQuest(questDrawn)
    local flight = wanted("flight") and not parts.flight
    if flight and not flights then
        flights = DB.OnFlight(landed)
    elseif flights and not flight then
        for _, h in ipairs(flights) do Daylight.Unhook(h) end
        flights = nil
    end
end

function Banners.State(id) return on[id] and "on" or "off" end

-- Banner id's parts as they are drawn. Read only.
function Banners.Parts(id) return parts[id] end

-- Dresses the banners that are on and gives back the others.
function Banners.Apply()
    for _, b in ipairs(B.banners) do
        local id = b[1]
        local want = not b.apart and wanted(id)
        if want then
            dressAll(id)
        elseif on[id] then
            on[id] = nil
            for _, p in ipairs(parts[id]) do write(id, undress, p) end
        end
    end
    hook()
end

-- What a banner is drawn from: the settings, which Daylight UI tells of at once in a fight too, its mover's scale and General's look. The last
-- two Daylight UI tells of once it has scaled the frames, set the fonts and made the bars' textures.
Daylight.Windows.OnSetting(function(scope, path)
    if type(path) ~= "string" then return end
    if scope == "PenUltimateUI" and path == "banners.size" then return resizeAll() end
    if scope == "PenUltimateUI" and (path == "enabled" or path:find("^banners%."))
        or scope == "QoL" and (path:find("^zoneTitle") or path:find("^flight")) or scope == "Quests" and path:find("^sizes%.") then
        Banners.Apply()
    end
end)
ns.me.On("FramePlaced", function(key)
    for id in pairs(on) do if DB.MOVER[id] == key then dressAll(id) end end
end)
ns.me.On("StyleChanged", Banners.Apply)
ns.me.On("Login", Banners.Apply)
