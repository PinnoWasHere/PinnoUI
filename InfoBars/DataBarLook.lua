-- Daylight UI's data bar in the comic look (Study 074), in one of three looks: "leaning", a dark strip in an ink and a white line with leaning
-- ends; "page", a straight strip that runs off the foot of the screen, the experience bar its top edge; "lettering", outlined texts and icons
-- with no strip. "daylight" leaves the bar as it was.
--
-- Daylight UI keeps the bar: its place, size, texts, clicks and tooltips, and how it slides in, fades its texts in and glides the light under
-- the pointer. PenUltimate UI hides its box, middle tab, line and dividers, and draws on the bar's body and on that light. One set of drawings
-- (dress) serves the live bar and the settings' sample.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Media, Passage = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Media, ns.Passage
local DD, get = Daylight.DataBar, ns.DataBar.Get
local L, I = Style.DATABAR_LOOK, Media.DATA_ICONS

local Look = {}
ns.DataBarLook = Look

local class = ns.Player.OwnClass()

-- The picked comic look, or nil while the bar is Daylight UI's or another plugin's.
function Look.Picked()
    local look = get("look")
    return look ~= "daylight" and ns.IsOn("enabled") and not DD.LineClaimed() and look or nil
end

local function iconColor(token) return get("iconSource") == "custom" and get("iconColor") or Style.ClassColor(token) end
local function textColor() return get("textSource") == "comic" and get("textColor") or nil end
Look.TextColor = textColor

-- The strip's lines and shadow, as Render.PlacardPaint takes them.
local function lines()
    return { ink = get("inkSize"), inkColor = get("inkColor"), white = get("rimSize"), whiteColor = get("rimColor"),
        x = get("dropSize"), y = get("dropSize"), shadow = get("dropColor"), shadowAlpha = get("dropAlpha") }
end

-- == The strip ==
--
-- Each look has its own frame on the body, so a change of look fades from one to the other.

-- Draws p's strip for look: W by H px, over px of room over the body for the experience bar, foot px the body stands over the screen's edge.
local function strip(p, look, W, H, over, foot)
    for name, host in pairs(p.hosts) do Passage.Frame(host, name == look) end
    if look == "lettering" then return end
    local host = p.hosts[look]
    if not host then
        host = CreateFrame("Frame", nil, p.body)
        host:SetAllPoints(p.body)
        host:SetFrameLevel(p.body:GetFrameLevel() + 1)
        host:EnableMouse(false)
        host:Hide()
        host.card = Render.Placard(host, "ARTWORK", -8)
        p.hosts[look] = host
    end
    local P, px, lean, out, under = lines(), Geometry.Px(host, 1), 0, 0, 0
    if look == "leaning" then
        lean = math.floor(H * get("lean") + 0.5)
        out = lean / 2
    elseif foot <= 1 then

        -- The strip's foot and its lines are under the screen's edge.

        under = P.ink + P.white + 2
    end
    local box = host.card.box
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", p.body, "TOPLEFT", -out * px, over * px)
    box:SetPoint("BOTTOMRIGHT", p.body, "BOTTOMRIGHT", out * px, -under * px)
    Render.PlacardPaint(host.card, W + 2 * out, H + over + under, lean, lean, { color = get("stripColor"), alpha = 1 }, P)
    Render.Paint(host.card.fill, get("stripColor"), get("stripAlpha"))
    Passage.Frame(host, true)
end

-- == The light under the pointer ==

local function layLight(p)
    local l, W, H = p.light, Geometry.SizePx(p.light)
    if not (p.look and W and H and W > 0 and H > 0) then return end
    local px, d = Geometry.Px(l, 1), 0
    if p.look == "leaning" then d = H * get("lean") / 2 end

    -- The piece from y0 to y1 px down the light, its ends on the strip's lean.

    local function piece(t, y0, y1, x)
        local k = 2 * d / H
        Render.SoftQuad(t, l, W, H, { { x + d - k * y0, y0 }, { W - x + d - k * y0, y0 }, { W - x + d - k * y1, y1 }, { x + d - k * y1, y1 } }, px)
    end
    local lettered = p.look == "lettering"
    local plate, line = l.puui.plate, l.puui.line
    if lettered then
        piece(plate, H - L.foot - 2 * L.inset, H, 0)
        piece(line, H - L.foot - L.inset, H - L.inset, L.inset)
        Render.Paint(plate, get("inkColor"), 1)
    else
        piece(plate, 0, H, 0)
        piece(line, H - L.foot, H, 0)
        Render.Paint(plate, get("plateColor"), get("plateAlpha"))
    end
    Render.Paint(line, iconColor(class), 1)
end

local function light(p, on)
    local l = p.light
    if not l then return end
    if on and not l.puui then
        l.puui = { plate = Render.Unsnapped(Render.Solid(l, "ARTWORK", 1)), line = Render.Unsnapped(Render.Solid(l, "ARTWORK", 2)) }
        l:HookScript("OnSizeChanged", function() layLight(p) end)
    end
    if not l.puui then return end
    for _, t in pairs(l.puui) do t:SetShown(on) end
    l.wash:SetShown(not on)
    l.line:SetShown(not on)
    layLight(p)
end

-- == The texts and icons ==

-- Shows picture i of the sheet (Media.DATA_ICONS) on t, h px high, from share top of its height down.
local function picture(t, i, h, top)
    local n = I.sizes[#I.sizes]
    for k = #I.sizes, 1, -1 do if I.sizes[k] >= h - 0.5 then n = I.sizes[k] end end
    local cell = n > I.cell and 2 * I.cell or I.cell
    local x, y = i % I.cols * cell, math.floor(i / I.cols) * cell
    t:SetTexture(I.file[n])
    t:SetTexCoord(x / (I.cols * cell), (x + n) / (I.cols * cell), (y + n * top) / (I.rows * cell), (y + n) / (I.rows * cell))
end

-- The shield is as full as the worst gear's durability.
local function shield(s, i, h, color)
    local pct, warn, bad = DD.Durability()
    pct = math.max(0, math.min(100, pct or 100))
    local f = s.puuiFull
    if not f then
        f = Render.Area(s, "ARTWORK", 1)
        f:SetPoint("BOTTOMLEFT", s.icon, "BOTTOMLEFT")
        f:SetPoint("BOTTOMRIGHT", s.icon, "BOTTOMRIGHT")
        s.puuiFull = f
    end
    local was, share = f.pct, math.max(0.01, pct / 100)
    f.pct = pct
    f:SetHeight(s.icon:GetHeight() * share)
    picture(f, i, h, 1 - share)
    Render.Paint(f, pct <= bad and L.bad or pct <= warn and L.warn or color, 1)
    f:Show()
    Render.Paint(s.icon, L.empty, 1)
    if was and math.abs(was - pct) > 5 then Passage.In(f) end
end

local function icon(s, color)
    local name = s.key and s.icon:IsShown() and DD.Icon(s.key)
    local i = name and I.at[name]
    if s.puuiFull and name ~= "durability" then s.puuiFull:Hide() end
    if not i then return end
    local h = s.icon:GetHeight() / Geometry.Px(s, 1)
    picture(s.icon, i, h, 0)
    if name == "durability" then return shield(s, i, h, color) end
    Render.Paint(s.icon, color, 1)
end

-- Text s in the font it had. PlainFace knows its own by their having no outline.
local function unface(s)
    if not Daylight.Windows.HasPlainFace(s.text) then return end
    local file, size = s.text:GetFont()
    Render.Face(s.text, file, size)
    Daylight.Windows.PlainFace(s.text, false)
end

-- Text s in the comic look's letters, outlined with no strip under it.
local function face(s, look, clock)
    unface(s)
    local comic = get("textFace") == "comic"
    Daylight.Windows.PlainFace(s.text, true, comic and Media.FontFile(clock and L.clock or L.face) or nil)
    if look ~= "lettering" then return end
    local file, size = s.text:GetFont()
    Render.Face(s.text, file, size, "THICKOUTLINE")
end

local function each(p, f)
    for i, slots in ipairs(p.slots) do
        for k, s in ipairs(slots) do if s.key then f(s, i == 2, i, k) end end
    end
end

-- == One bar ==

-- Draws the strip, the light and the icons' color of bar p in look: all that is not its letters.
local function paint(p, look, token, W, H, over, foot)
    strip(p, look, W, H, over, foot)
    light(p, true)
    local color = iconColor(token)
    each(p, function(s) icon(s, color) end)
end

-- What is drawn on bar p, the live one or the sample: { body, shell, tab, light, slots, hosts, look }.
local function dress(p, look, token, W, H, over, foot)
    p.look = look
    p.tab:Hide()
    if p.shell then Passage.Frame(p.shell, false) end
    paint(p, look, token, W, H, over, foot)
    each(p, function(s, clock) face(s, look, clock) end)
end

local function undress(p)
    if not p.look then return end
    p.look = nil
    for _, host in pairs(p.hosts) do Passage.Frame(host, false) end
    if p.shell then Passage.Frame(p.shell, true) end
    light(p, false)
    p.tab:SetShown(DD.Middle())
    each(p, function(s)
        unface(s)
        if s.puuiFull then s.puuiFull:Hide() end
    end)
end

-- == The settings' sample ==

local sample = { hosts = {} }

-- Dresses sample d (Daylight.DataBar.DrawSample), just laid and not spread, for a player of class token. Its dividers are hidden after (Dressed).
function Look.Sample(d, s, token, shell)
    sample.body, sample.tab, sample.shell, sample.slots = d.body, d.tab, shell, {}
    for i, z in ipairs(d.zones) do sample.slots[i] = z.slots end
    local look, px = Look.Picked(), Geometry.Px(d.body, 1)
    if not look then return undress(sample) end
    dress(sample, look, token, math.floor(s.wide / px + 0.5), math.floor(s.high / px + 0.5), 0, 0)
end

function Look.Dressed(d)
    if not sample.look then return end
    for _, z in ipairs(d.zones) do for _, t in ipairs(z.seps) do t:Hide() end end
end

-- == The live bar ==

local live                                          -- as sample, with areas and strips, once the bar was seen
local said = setmetatable({}, { __mode = "k" })     -- slot -> { key, words, font }: what it said, for a change to fade
local shape

function Look.Live() return live end

-- How far over its place the body stands, px, so that the lines round the strip stay on the screen. Second, how far its own place is over the
-- screen's edge.
local function lift(look)
    local _, y = Daylight.Mover.Position(DD.MOVER)
    if not (y and shape and live) then return 0, 0 end
    local at = (y - shape.high / 2 + UIParent:GetHeight() / 2) / Geometry.Px(live.body, 1)
    if look == "page" then return 0, at end
    return math.max(0, math.floor(get("inkSize") + get("rimSize") + L.lift - at + 0.5)), at
end

-- Daylight UI set the body y under its place. The lines and the edge over it slide out of sight with it.
local function slid(y)
    if not (live and live.look and shape) then return end
    local up, px = lift(live.look), Geometry.Px(live.body, 1)
    local more = (up + 2 * (get("inkSize") + get("rimSize"))) * px + Look.Over() * px
    local down = y * (1 + more / math.max(1, shape.high)) - up * px
    live.body:ClearAllPoints()
    live.body:SetPoint("TOPLEFT", live.body:GetParent(), "TOPLEFT", 0, -down)
    live.body:SetPoint("BOTTOMRIGHT", live.body:GetParent(), "BOTTOMRIGHT", 0, -down)
end

-- The room the experience bar takes on the strip's top edge, px.
function Look.Over()
    local bar, D = ns.XPBar.Bar(), Style.XP_COMIC.dock
    return bar and bar.dock and bar.frame:IsShown() and D.high + D.line or 0
end

local function sizePx()
    local px = Geometry.Px(live.body, 1)
    return math.floor(shape.wide / px + 0.5), math.floor(shape.high / px + 0.5)
end

-- The edge the experience bar stands on (XPBar.lua place): { at, wide, level }, level a frame level over the strip, or nil while it keeps its own place.
function Look.Dock()
    if not (live and live.look == "page" and shape and shape.on) then return nil end
    return { at = live.body, wide = (sizePx()), level = live.body:GetFrameLevel() + 2 }
end

local function grown(_, share)
    if live.look ~= "page" then return end
    local D, W, H = Style.XP_COMIC.dock, sizePx()
    live.over = math.floor((D.high + D.line) * share + 0.5)
    strip(live, "page", W, H, live.over, select(2, lift("page")))
end

-- The experience bar came to the strip's edge or left it: the strip grows its room, or closes it.
function Look.Edge()
    if live and live.look == "page" and shape then Passage.Light(live, Look.Over() > 0, grown) end
end

-- The words of a text without colors and with every digit alike: a number that ticks is no change to fade.
local function words(s) return (Style.PlainText(s):gsub("%d", "0")) end

-- A text that says something else fades from the old words to the new.
local function changed(s)
    local now, was = s.text:GetText(), said[s]
    if type(now) ~= "string" then return end
    said[s] = { key = s.key, text = now }
    if not was or was.key ~= s.key or was.text == now or words(was.text) == words(now) or not s:IsVisible() then return end
    local g = s.puuiGhost
    if not g then
        g = Render.Text(s)
        g:SetShadowOffset(0, 0)
        g:SetPoint("CENTER", s.text, "CENTER")
        s.puuiGhost = g
    end
    Passage.End(g)
    Render.Face(g, s.text:GetFont())
    local r, green, b, a = s.text:GetTextColor()
    Render.TextColor(g, { r, green, b }, a)
    g:SetText(was.text)
    g:Show()
    Passage.Frame(g, false)
    Passage.In(s.text)
end

local writing = false
local function written(strip)
    if writing or not (live and live.look) then return end
    local color = iconColor(class)
    for i, s in ipairs(live.strips) do
        if s == strip then
            DD.Dividers(live.areas[i], false)
            for k = 1, #(s.keys or {}) do
                changed(s.slots[k])
                if s.slots[k].key == "durability" then icon(s.slots[k], color) end
            end
        end
    end
end

-- The settings the letters are written with, as one string.
local function lettering()
    local c = textColor()
    return get("textFace") .. (c and table.concat(c, " ", 1, 3) or "")
end

local function arrive() each(live, function(slot) if slot:IsShown() then Passage.In(slot) end end) end

local following, shelled = false, false
local function follow()
    following = following or DD.Follow(slid, written)
    if following and live.shell and not shelled then
        shelled = true
        live.shell:HookScript("OnShow", function(s) if live.look then s:Hide() end end)
    end
    return following
end

-- Draws the live bar of that shape (Daylight.DataBar.Shape). why: DataBar.lua's drawLive. Laid, its texts are as Daylight UI writes them.
function Look.Draw(s, why)
    local parts = DD.Parts()
    if not parts then return end
    shape = s
    live = live or { hosts = {} }
    for k, v in pairs(parts) do live[k] = v end
    live.slots = { live.strips[1].slots, live.strips[2].slots, live.strips[3].slots }
    local look = Look.Picked()
    if why == "placed" and look == live.look then
        if not look then return end
        local W, H = sizePx()
        strip(live, look, W, H, live.over, select(2, lift(look)))
        return DD.Settle()
    end
    if not look then
        if not live.look then return end
        undress(live)
        for _, area in ipairs(live.areas) do DD.Dividers(area, true) end
        DD.Settle()
        ns.XPBar.Redock()
        DD.Again()

        -- Laid by PenUltimate UI's own call, the bar has Daylight UI's colors where the windows' belong.

        ns.Shells.Relight(live.line)
        ns.Shells.Relight(live.tab.fill)
        arrive()
        return
    end
    if not follow() then return end

    -- Changed letters start from the texts as Daylight UI writes them, which comes back here. Any other setting is only painted.

    if why == "placed" then return end
    if why ~= "laid" then
        if look ~= live.look or live.letters ~= lettering() then return DD.Again() end
        local W, H = sizePx()
        paint(live, look, class, W, H, live.over, select(2, lift(look)))
        return DD.Settle()
    end
    local ink = textColor()
    live.letters = lettering()
    local W, H = sizePx()
    if look ~= "page" then
        Passage.Forget(live)
        live.over = 0
    end
    live.over = live.over or 0
    local was, seen = live.look, live.seen
    live.seen = true
    dress(live, look, class, W, H, live.over, select(2, lift(look)))
    writing = true
    for i, strip in ipairs(live.strips) do
        if strip.keys then DD.Rewrite(strip, ink) end
        DD.Dividers(live.areas[i], false)
    end
    writing = false
    each(live, function(slot) said[slot] = { key = slot.key, text = slot.text:GetText() or "" } end)
    DD.Settle()

    -- The letters of another look fade in. The bar's first texts come as Daylight UI brings them.

    if seen and was ~= look then arrive() end
    ns.XPBar.Redock()
    Look.Edge()
end
