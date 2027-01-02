-- The game's color picker in the comic look (Study 091): the windows' box with its title on the corner tag, the wheel, brightness and opacity
-- bars in ink, the new and old color as two swatches, the color code in a field, and Okay as the main action. On with every other box, behind
-- windows.otherOn, wherever the game opens it.
--
-- On retail Daylight UI's Skins give it a shell, which Shells.lua draws the box on. Forever's has none, so the box is made here.
--
-- The game keeps every click, drag and color. It is dressed while closed, because the wheel's and bars' marks stand where they were put for
-- the size the picker had as its color was set. Colors follow a setting at once.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry = ns.Daylight, ns.Style, ns.Render, ns.Geometry
local Passage, Media, Links, Ending = ns.Passage, ns.Media, ns.Links, ns.Ending
local C = Style.COMIC
local Kit = ns.Windows.Kit
local Game = ns.GamePage
local U, hang = Game.U, Game.Hang

local Picker = {}
ns.WindowColorPicker = Picker

-- In reference px from the picker's top left (Study 091). more: how much further right the last column stands with an opacity bar.
local AT = { wide = 400, high = 300, more = 64, tag = 28, words = 16, ink = 3,
    select = { 20, 54, 170 }, wheel = { 26, 60, 156 }, bar = { 212, 60, 22, 156 }, alpha = 276,
    side = 266, swatch = { 104, 30 }, new = 82, old = 144, label = 15, field = { 190, 27, 16 },
    mark = { ring = 22, white = 18, hole = 12, wide = 40, high = 14, line = 3 },
    buttons = { 248, 170, 30, 22, 208, 16 } }

local page = Game.New()
local undo = page.undo
local on, stale = false, false
local made                                          -- PenUltimate UI's pieces, once dressed

-- Read only (tests).
function Picker.On() return on end
function Picker.Made() return made end

local function frame() return rawget(_G, "ColorPickerFrame") end

-- Whether the picker has the parts dressed here.
local function whole(f)
    local c, foot = f.Content, f.Footer
    local s = c and c.ColorPicker
    return s and s.Wheel and s.WheelThumb and s.Value and s.ValueThumb and s.Alpha and s.AlphaThumb and c.HexBox and c.ColorSwatchCurrent
        and c.ColorSwatchOriginal and foot and foot.OkayButton and foot.CancelButton and f.Header and true or false
end

-- == The pieces ==

local function edged(host, r)
    local t = Render.Solid(host, "BACKGROUND")
    t:SetPoint("TOPLEFT", r, "TOPLEFT", -AT.ink * U, AT.ink * U)
    t:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", AT.ink * U, -AT.ink * U)
    return t
end

local function disc(host, r, size, layer, sub)
    local t = Render.Solid(host, layer, sub)
    t:SetTexture(Media.DISC[size > 64 and 128 or 32])
    t:SetPoint("CENTER", r, "CENTER", 0, 0)
    t:SetSize(size * U, size * U)
    return t
end

-- The mark on a bar, round the game's own thumb.
local function slab(host, thumb)
    local M, o = AT.mark, {}
    for i, key in ipairs({ "ink", "paper" }) do
        local less = (i - 1) * 2 * M.line
        o[key] = Render.Solid(host, "OVERLAY", i)
        o[key]:SetPoint("CENTER", thumb, "CENTER", 0, 0)
        o[key]:SetSize((M.wide - less) * U, (M.high - less) * U)
    end
    return o
end

local function lightField(o, share)
    local v = ns.Windows.Values()
    if v then Render.Paint(o.edge, Style.Toward(C.ink, v.tab.color, share), 1) end
end

local function build(f)
    local c = f.Content
    local s = c.ColorPicker
    local M, o = AT.mark, {}
    o.tag = CreateFrame("Frame", nil, f)
    o.tag:EnableMouse(false)
    o.cell, o.words = Render.Cell(o.tag, "BACKGROUND", 1), Render.Text(o.tag)
    o.wheel = disc(s, s.Wheel, AT.wheel[3] + 2 * AT.ink, "BACKGROUND")
    o.ring = disc(s, s.WheelThumb, M.ring, "OVERLAY", 1)
    o.white = disc(s, s.WheelThumb, M.white, "OVERLAY", 2)
    o.hole = disc(s, s.WheelThumb, M.hole, "OVERLAY", 3)
    o.bar, o.barMark = edged(s, s.Value), slab(s, s.ValueThumb)
    o.alpha, o.alphaMark = edged(s, s.Alpha), slab(s, s.AlphaThumb)
    o.new, o.old = edged(c, c.ColorSwatchCurrent), edged(c, c.ColorSwatchOriginal)
    o.newWords, o.oldWords = Render.Text(c), Render.Text(c)
    o.edge = edged(c.HexBox, c.HexBox)
    o.well = Render.Solid(c.HexBox, "BACKGROUND", 1)
    o.well:SetAllPoints(c.HexBox)
    o.okay = Game.Plate(f.Footer.OkayButton, AT.buttons[2], AT.buttons[3], nil, "main")
    o.cancel = Game.Plate(f.Footer.CancelButton, AT.buttons[2], AT.buttons[3])

    -- What is shown and hidden as one.
    o.pieces = { o.tag, o.wheel, o.ring, o.white, o.hole, o.bar, o.barMark.ink, o.barMark.paper, o.new, o.old, o.newWords, o.oldWords, o.edge,
        o.well, o.okay.f, o.cancel.f }
    o.alphas = { o.alpha, o.alphaMark.ink, o.alphaMark.paper }

    s:HookScript("OnColorSelect", function(_, r, g, b) if on then Render.Paint(o.hole, { r, g, b }, 1) end end)
    c.HexBox:HookScript("OnEditFocusGained", function() if on then Passage.Light(o, true, lightField) end end)
    c.HexBox:HookScript("OnEditFocusLost", function() if on then Passage.Light(o, false, lightField) end end)
    return o
end

-- == Colors ==

local function paintTag(f, o)
    local look = Links.TitleTag() or { color = C.gold, alpha = 0, text = C.text }
    local px, inset = Geometry.Px(f, 1), Kit.Inset(f, ns.Windows.Values(), 0)
    Render.Face(o.words, Media.FontFile(Style.TYPE.title.font), AT.words * U)
    o.words:SetText(f.Header.Text and f.Header.Text:GetText() or rawget(_G, "COLOR_PICKER") or "")
    Render.TextColor(o.words, look.text, 1)
    local H, pad = Geometry.Even(AT.tag * U / px), C.tag.pad * U / px
    local W = Geometry.Even(o.words:GetStringWidth() / px + 2 * pad + H * C.tag.lean)
    o.tag:ClearAllPoints()
    o.tag:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -inset)
    o.tag:SetSize(W * px, H * px)
    o.cell.box:SetAllPoints(o.tag)
    Render.CellPaint(o.cell, W, H, H * C.tag.lean, "corner", look, { color = C.ink, alpha = 1, size = C.tag.line })
    o.words:ClearAllPoints()
    o.words:SetPoint("LEFT", o.tag, "LEFT", pad * px, 0)
end

local function paint()
    local v, f, o = ns.Windows.Values(), frame(), made
    if not (on and v) then return end
    if o.box then Kit.PaintShell(o.box, v) end
    paintTag(f, o)
    for _, t in ipairs({ o.wheel, o.ring, o.bar, o.barMark.ink, o.alpha, o.alphaMark.ink, o.new, o.old }) do Render.Paint(t, C.ink, 1) end
    Render.Paint(o.white, C.white, 1)
    for _, m in ipairs({ o.barMark, o.alphaMark }) do Render.Paint(m.paper, C.text, 1) end
    Render.Paint(o.hole, { f.Content.ColorPicker:GetColorRGB() }, 1)
    Render.Paint(o.well, v.search.color, 1)
    lightField(o, Passage.Lit(o))
    for _, fs in ipairs({ o.newWords, o.oldWords }) do Render.TextColor(fs, v.quietText.color, 1) end
    Render.TextColor(f.Content.HexBox, v.controlText.color, 1)
    if f.Content.HexBox.Hash then Render.TextColor(f.Content.HexBox.Hash, v.quietText.color, 1) end
    for _, b in ipairs({ o.okay, o.cancel }) do b.paint(nil, Passage.Lit(b)) end
end

-- == On and off ==

-- The last column's place, and the picker's size, which the game sets as it opens.
local function columns(f)
    local more, o, c = f.hasOpacity and AT.more or 0, made, f.Content
    f:SetSize((AT.wide + more) * U, AT.high * U)
    local x = AT.side + more
    for _, row in ipairs({ { c.ColorSwatchCurrent, o.newWords, AT.new }, { c.ColorSwatchOriginal, o.oldWords, AT.old } }) do
        local swatch, words, y = row[1], row[2], row[3]
        hang(swatch, f, x, y, AT.swatch[1], AT.swatch[2])
        words:ClearAllPoints()
        words:SetPoint("BOTTOMLEFT", swatch, "TOPLEFT", 0, 2 * AT.ink * U)
    end
    hang(c.HexBox, f, x, AT.field[1], AT.swatch[1], AT.field[2])
    for _, t in ipairs(o.alphas) do Passage.Frame(t, more > 0) end
    local B = AT.buttons
    for i, b in ipairs({ f.Footer.OkayButton, f.Footer.CancelButton }) do hang(b, f, B[3 + i] + more / 2, B[1], B[2], B[3]) end
end

-- As the game lays it out, before it is moved.
local function keep(r)
    page.Place(r, nil, nil, r:GetPoint(1))
end

local function dress(f)
    made = made or build(f)
    on = true
    local o, c = made, f.Content
    local s = c.ColorPicker

    if not Daylight.Shells.Of(f) then
        o.box = o.box or Kit.MakeShell(f)
        o.box.shell = "general"
        Passage.Frame(o.box, true)
        undo[#undo + 1] = function() Passage.Frame(o.box, false) end
        if f.Border then page.Fade(f.Border) end
    end
    page.Fade(f.Header)
    if f.Header.Text then page.Fade(f.Header.Text) end

    local W, H = f:GetSize()
    undo[#undo + 1] = function() f:SetSize(W, H) end
    for _, r in ipairs({ c.ColorSwatchCurrent, c.ColorSwatchOriginal, c.HexBox, f.Footer.OkayButton, f.Footer.CancelButton }) do keep(r) end

    local high = s:GetHeight()
    undo[#undo + 1] = function() s:SetHeight(high) end
    page.Points(s, { "TOPLEFT", f, "TOPLEFT", AT.select[1] * U, -AT.select[2] * U })
    s:SetHeight(AT.select[3] * U)
    page.Place(s.Wheel, AT.wheel[3], AT.wheel[3], "TOPLEFT", f, "TOPLEFT", AT.wheel[1] * U, -AT.wheel[2] * U)
    page.Place(s.Value, AT.bar[3], AT.bar[4], "TOPLEFT", f, "TOPLEFT", AT.bar[1] * U, -AT.bar[2] * U)
    page.Place(s.Alpha, AT.bar[3], AT.bar[4], "TOPLEFT", f, "TOPLEFT", AT.alpha * U, -AT.bar[2] * U)
    if c.AlphaBackground then page.Place(c.AlphaBackground, AT.bar[3], AT.bar[4], "TOPLEFT", s.Alpha, "TOPLEFT", 0, 0) end
    for _, t in ipairs({ s.WheelThumb, s.ValueThumb, s.AlphaThumb }) do page.Fade(t) end

    local hex = c.HexBox
    for _, key in ipairs({ "Left", "Middle", "Right" }) do if hex[key] then page.Fade(hex[key]) end end
    page.Face(hex, Media.WindowFile("strong"), AT.field[3])
    if hex.Hash then
        page.Face(hex.Hash, Media.WindowFile("strong"), AT.field[3])
        page.Place(hex.Hash, nil, nil, "LEFT", hex, "LEFT", 6 * U, 0)
    end
    for _, b in ipairs({ f.Footer.OkayButton, f.Footer.CancelButton }) do
        for _, r in ipairs({ b:GetRegions() }) do page.Fade(r) end
    end
    o.okay.Say(rawget(_G, "OKAY") or "Okay", AT.buttons[6])
    o.cancel.Say(rawget(_G, "CANCEL") or "Cancel", AT.buttons[6])
    for fs, word in pairs({ [o.newWords] = "New", [o.oldWords] = "Before" }) do
        Render.Face(fs, Media.WindowFile("body"), AT.label * U)
        fs:SetText(word)
    end

    for _, r in ipairs(o.pieces) do Passage.Frame(r, true) end
    undo[#undo + 1] = function()
        for _, list in ipairs({ o.pieces, o.alphas }) do for _, r in ipairs(list) do Passage.Frame(r, false) end end
    end
    columns(f)
    paint()
end

local function away()
    if not on then return end
    on = false
    page.Back()
end

local function wanted()
    return ns.ModuleOn("windows") and ns.Switch("windows.otherOn", true) and ns.Windows.Values() ~= nil
end

-- == Coming and going ==

-- The game takes the picker away in one step, so what goes is its picture.
local function leave(f)
    local v = ns.Windows.Values()
    local x, y = f:GetCenter()
    if not (v and x) then return end
    local k, px = f:GetEffectiveScale() / UIParent:GetEffectiveScale(), Geometry.Px(UIParent, 1)
    local w, h = f:GetWidth() * k / px / 2, f:GetHeight() * k / px / 2
    local function box(by, look)
        local a, b = w + by, h + by
        return { pts = { { -a, -b }, { -a, b }, { a, -b }, { a, b } }, color = look.color, alpha = look.alpha }
    end
    local line = Links.Keyline()
    Ending.Play(UIParent, { box(line.size, line), box(0, v.border), box(-v.border.size, v.body) },
        { x = x * k, y = y * k, width = 2 * w, color = v.body.color, strata = f:GetFrameStrata(), level = f:GetFrameLevel() })
end

local hooked = false
local function settle()
    local f = frame()
    if not (f and f.Content and whole(f)) then return end
    if not hooked then
        hooked = true
        f:HookScript("OnShow", function()
            if not on then return end
            Daylight.Run(columns, f)
            paint()
            Passage.In(f)
            Passage.Grow(f, 0.3)
        end)
        f:HookScript("OnHide", function()
            if on then Daylight.Run(leave, f) end
            if stale then settle() end
        end)
    end
    stale = f:IsShown()
    if stale then return paint() end
    away()
    if wanted() and not Daylight.Run(dress, f) then away() end
end

Daylight.Windows.OnSetting(function(scope, path)
    if type(path) ~= "string" then return end
    if scope == "general" or scope == "PenUltimateUI" and (path == "enabled" or path:find("^windows%.")) then settle() end
end)
ns.me.On("Login", settle)
ns.me.On("StyleChanged", settle)
