-- 059-J's slider, number, switch, dropdown and open list on Daylight UI's own (D21; docs/tasks/global-controls-step2.yaml), and the 14 windows'
-- field, chip and tab line on every other one (D22; docs/tasks/global-controls-step3.yaml): in its windows, in the game's windows and addons its
-- Skins dress, and in its plugins. They go on and off with the buttons (WindowButtons.lua), behind windows.otherOn and each window's own
-- switch, and the same table names what is left out.
--
-- A field, a chip and a tab's line are painted by the 14 windows' own painters (WindowLists.lua). The number beside a slider is 059-J's rule.
-- A tab with no word keeps a box, with the tab line along its foot while picked.
--
-- The art is ControlArt.lua's, as PenUltimate UI's settings draw it, in textures of the control itself. 059-J's px are the control's UI units.
-- Daylight UI's pieces are hidden under it. Its size, place, value, keys, sounds and clicks stay, and so do its words but for a slider's
-- number and an open list's rows, which take the art's color and place.

local _, ns = ...
if not ns.ready then return end

local Daylight, Style, Render, Geometry, Layout = ns.Daylight, ns.Style, ns.Render, ns.Geometry, ns.Layout
local Art, Controls, Shells, WB = ns.ControlArt, ns.Controls, ns.Shells, ns.WindowButtons
local DC, DW, DB = Daylight.Controls, Daylight.Windows, Daylight.Buttons
local K = ns.Windows.Kit
local guard, visible, readable = Daylight.Fit.Guard("controls"), K.Visible, Geometry.Readable
local KIT = Style.KIT
local floor, max, min = math.floor, math.max, math.min
local function round(n) return floor(n + 0.5) end

local WC = {}
ns.WindowControls = WC

local WEAK = { __mode = "k" }

-- == Drawing ==
--
-- A record draws from r.frame (whose textures its are), r.at (the region they are placed on, whose size it has) and its state: live, over
-- (the pointer is on it), value (a switch), held (a slider), typing (a number), open (a dropdown), picked, title, seal, more and warns (a list
-- row). r.text: the words the art colors and places. The Settings Preview draws its samples from records of its own, at a scale of their own
-- (r.scale).

WC.OFF = 0.4                                        -- 059-J's disabled control

-- The layers of the shared look each painter reads (Style.WINDOW.layers). row: an open list, its box included.
WC.LAYERS = {
    slider = { "slider", "sliderGlow", "sliderCore", "sliderHot", "sliderHotGlow", "searchEdge" },
    entry = { "searchEdge", "searchFocus", "lit", "controlText" },
    switch = { "switch", "switchOff" },
    dropdown = { "dropdown", "fieldEdge", "lit", "mark" },
    row = { "list", "listHover", "mark", "switchOff", "fieldEdge", "keyline", "controlText" },
    field = { "search", "fieldEdge", "fieldOver", "fieldOverLine", "fieldOn", "searchFocus", "keyline" },
    chip = { "chip", "searchEdge", "searchFocus", "searchWash" },
    tab = { "tab" },
    icon = { "button", "buttonEdge", "lit", "tab" },
    scroll = { "scroll", "scrollTrack" },
}

-- The words' colors, a list's as in the settings window. Each keeps its distance from number, which the control text's color takes the
-- place of. A preset puts another table in Style.SHELL, so it is read each time.
local function inks()
    return { number = Style.COMIC.text, typed = Style.FUSE.typed, bright = Style.SHELL.text, dim = Style.SHELL.muted }
end

-- The look v as the painters take it: its values, its colors by tint name, and its words' (inks).
function WC.Look(v)
    local colors, ink, words = {}, {}, inks()
    for _, layers in pairs(WC.LAYERS) do
        for _, key in ipairs(layers) do colors[key] = v[key].color end
    end
    for name, as in pairs(words) do
        ink[name] = {}
        for i, n in ipairs(v.controlText.color) do ink[name][i] = min(1, n * as[i] / words.number[i]) end
    end
    return { v = v, colors = colors, ink = ink }
end

local NONE = {}
local function newList(look) return { mode = "owner", roles = NONE, units = NONE, classes = NONE, colors = look.colors } end

-- A list laid WIDE px wide over a region of any width: a piece in its right half hangs from the region's right, one across stretches.
local WIDE = 1000
local function spread(list, r)
    list.pinW, list.pinAt, list.pinH, list.pinAtY = WIDE, WIDE / 2, r.h, 1
    return list
end

-- Reads the record's scale and size in px. False while the client has no height for it.
local function measure(r)
    local w, h = DC.Size(r.at)
    if not h then return false end
    local unit = Geometry.Px(r.at, 1)
    r.unit, r.s, r.w, r.h = unit, r.scale or Art.Scale(r.at), round((w or 0) / unit), max(1, round(h / unit))
    return true
end

local function view(r)
    r.view = r.view or Render.NewView(r.at, { id = "c", on = r.frame })
    return r.view
end

local paint = {}

-- The share a control is lit by, 0 at rest to 1 under the pointer or with its list open. A sample's record says only r.over or r.open.
local function lightOf(r) return r.light or (r.over or r.open) and 1 or 0 end

-- Opacity a on its way to b by share t.
local function between(a, b, t) return a + (b - a) * t end

-- r.fit: the share of 059-J's switch the control has room for. r.align: the side of the control it stands at, "LEFT" or "RIGHT" (nil: its middle).
function paint.switch(r, look)
    local v, s = look.v, r.s * (r.fit or 1) * look.v.switch.size / KIT.check
    local side, edge, core = Layout.Px(KIT.check, s), max(1, Layout.Px(KIT.switchEdge, s)), Layout.Px(KIT.checkInner, s)
    local k = r.live and 1 or WC.OFF
    local rim = r.value and "switch" or "switchOff"
    local x = r.align == "LEFT" and 0 or r.align == "RIGHT" and r.w - side or floor((r.w - side) / 2)
    local b, list = { x = x, y = floor((r.h - side) / 2), w = side }, newList(look)
    Art.Switch(list, b, edge, core, r.drawn.core or 0, { rim = rim, rimA = v[rim].alpha * k, core = "switch", coreA = v.switch.alpha * k })
    local light = r.live and not r.value and lightOf(r) or 0
    if light > 0 then Art.Outline(list, "hot", b.x, b.y, b.w, edge, "switch", v.switch.alpha * light, nil, "OVERLAY") end
    Render.Execute(view(r), list)
end

-- A slider's handle, on the client's knob, which moves it.
local function ember(r, look)
    local v = look.v
    local s, side = r.s * v.slider.size / KIT.ember, 2 * Layout.Px(KIT.trackInset, r.s)
    local k, hot = r.live and 1 or WC.OFF, r.held == true
    local em, core, gs = Art.EmberPx(s, r.drawn.grow or 0, hot)
    local fill, glow = hot and "sliderHot" or "slider", hot and "sliderHotGlow" or "sliderGlow"
    local list = newList(look)
    Art.Ember(list, em, core, gs, { glow = hot and "sliderHot" or "sliderGlow", glowA = v[glow].alpha * k, fill = fill, fillA = v[fill].alpha * k,
        core = "sliderCore", coreA = v.sliderCore.alpha * k }, "BORDER")
    local at = floor((side - gs) / 2)
    Render.Execute(view(r), list, { x = -at, y = -at })
end

-- r.wide, r.high: the slider's own size in units.
function paint.slider(r, look)
    local v, k = look.v, r.live and 1 or WC.OFF
    local inset, line = Layout.Px(KIT.trackInset, r.s), max(1, Layout.Px(KIT.ash, r.s * v.slider.size / KIT.ember))
    local ash = r.ash or {}
    r.ash = ash
    ash.x, ash.y, ash.alpha = inset, (r.high / r.unit - line) / 2, v.searchEdge.alpha * k
    Render.Ash(r.frame, v.searchEdge.color, max(0, floor(r.wide / r.unit) - 2 * inset), line, max(1, Layout.Px(KIT.ashOn, r.s)),
        Layout.Px(KIT.ashPeriod, r.s), ash)

    if not r.lit then r.lit = Render.Solid(r.frame, "BORDER", 0) end
    r.lit:ClearAllPoints()
    r.lit:SetPoint("LEFT", r.frame, "LEFT", inset * r.unit, 0)
    r.lit:SetPoint("RIGHT", r.at, "CENTER", 0, 0)
    r.lit:SetHeight(line * r.unit)
    Render.Paint(r.lit, v.slider.color, v.slider.alpha * k)
    r.lit:Show()
    ember(r, look)
end

function paint.entry(r, look)
    local v, k, list = look.v, r.live and 1 or WC.OFF, spread(newList(look), r)
    local rect, px = { x = 0, y = 0, w = WIDE, h = r.h }, v.searchEdge.size
    if r.typing then
        Art.Rule(list, "rule", rect, v.entryFocus.size, "searchFocus", v.entryFocus.alpha * k)
    elseif px > 0 then
        Art.Rule(list, "rule", rect, px, "searchEdge", v.searchEdge.alpha * k)
        local light = r.live and lightOf(r) or 0
        if light > 0 then Art.Rule(list, "hot", rect, px, "lit", v.lit.alpha * light, "OVERLAY") end
    end
    Render.Execute(view(r), list)
    if r.text then Render.TextColor(r.text, r.typing and look.ink.typed or look.ink.number, v.controlText.alpha * k) end
end

-- Look v with a typing box's layers as the chat's typing box has them (ChatField.Look), so a Reply box matches it.
local function chatLook(v, chat, geo)
    local ground = { color = chat.rest, alpha = chat.alpha }
    local line = { color = chat.color, alpha = chat.line, size = Layout.Px(chat.size, geo.scale or 1) }
    return setmetatable({
        search = ground, fieldOver = ground, fieldOn = { color = chat.typing, alpha = chat.alpha },
        fieldEdge = { color = v.fieldEdge.color, alpha = chat.edge, size = geo.edge or 0 },
        fieldOverLine = { color = chat.color, alpha = 0, size = line.size }, searchFocus = line,
        keyline = { color = v.keyline.color, alpha = 0, size = v.keyline.size },
    }, { __index = v })
end

local function isReply(frame)
    for _, e in ipairs(Daylight.Chat.Replies()) do if e == frame then return true end end
    return false
end

-- Whether control r is in a game window built to its drawing (Style.WINDOW.pages). The answer is kept with its chain.
local function onPage(r)
    local chain = r.chain
    if not chain then return false end
    if chain.page == nil then
        chain.page = false
        for _, name in ipairs(chain.names) do chain.page = chain.page or Style.WINDOW.pages[name] == true end
    end
    return chain.page
end

-- Text t of a control in such a window, in typeface file, size reference px high. The font it had is noted once.
local function pageWord(r, t, file, size)
    r.faces = r.faces or {}
    if not r.faces[t] then r.faces[t] = { t:GetFont() } end
    Render.Face(t, file, size * ns.GamePage.U)
end

local function wordsAway(r)
    for t, had in pairs(r.faces or {}) do if had[1] then Render.Face(t, unpack(had)) end end
    r.faces = nil
end

WC.ARROW = { wide = 10, line = 2 }                  -- a dropdown's arrow, in reference px
WC.PAGE_WORD = 16                                   -- the words of a typing box and a dropdown there, in reference px

function paint.field(r, look)
    if onPage(r) then
        local file, hint = ns.Media.WindowFile("body"), r.frame.Instructions
        pageWord(r, r.frame, file, WC.PAGE_WORD)
        if hint then pageWord(r, hint, file, WC.PAGE_WORD) end
    end
    local chat, geo = ns.ChatField.Look()
    K.PaintSearch(r.box, chat and isReply(r.frame) and chatLook(look.v, chat, geo) or look.v)
end

-- The word of a chip with a box makes room for it, and goes back to where its maker had it.
local function placeWord(b, o, shift)
    if (o.shift or 0) == shift then return end
    o.shift = shift
    local text = b.text
    if not o.spot then
        o.spot = {}
        for i = 1, text:GetNumPoints() do o.spot[i] = { text:GetPoint(i) } end
    end
    text:ClearAllPoints()
    if shift ~= 0 then return text:SetPoint("CENTER", b, "CENTER", shift, 0) end
    for _, p in ipairs(o.spot) do text:SetPoint(unpack(p)) end
    o.spot = nil
end

function paint.chip(r, look)
    if K.PaintChip(r.frame, r.box, look.v, placeWord) > 0.5 then Render.TextColor(r.text, Style.PANEL.text, 1) end
end

-- A tab of such a window: its word, and as far as Daylight UI's pick has come a leaning plate behind it. Daylight UI's line stays unseen.
WC.PLATE = { pad = 12, high = 30, size = 17 }

local function plate(r, look)
    local s, l, C, U = r.d.s, look.v.tab, Style.COMIC, ns.GamePage.U
    local text = s.text
    Render.Paint(s.line, l.color, 0)
    r.tint = { s.line:GetVertexColor() }
    if WB.Owned(r.frame) then return Render.CellAway(r.plate) end
    local lit = readable(s.lit) and s.lit or s.picked and 1 or 0
    r.wordAt = r.wordAt or { text:GetPoint(1) }
    r.wordWide = r.wordWide or text:GetWidth()
    text:SetWidth(0)                                     -- the game cuts it to its own font's width
    text:SetPoint("CENTER", r.frame, "CENTER", 0, 0)     -- the game drops a picked tab's word
    pageWord(r, text, ns.Media.FontFile(Style.TYPE.title.font), WC.PLATE.size)
    if lit <= 0 then
        local quiet = Daylight.Retail() and Style.Toward(Style.PANEL.dim, Style.PANEL.text, lightOf(r))      -- its Skins make every word light
        ns.GamePage.Letters(text, quiet or nil)
        return Render.CellAway(r.plate)
    end
    local wide = text:GetUnboundedStringWidth()
    if not readable(wide) then return end
    local o, unit = r.plate, Geometry.Px(r.frame, 1)
    if not o then
        o = Render.Cell(r.frame, "BACKGROUND", 0)
        o.box:SetPoint("CENTER", r.frame, "CENTER", 0, 0)
        r.plate = o
    end
    local W, H = wide + 2 * WC.PLATE.pad * U, WC.PLATE.high * U
    o.box:SetSize(W, H)
    Render.CellPaint(o, W / unit, H / unit, H / unit * C.button.lean, "plate", { color = l.color, alpha = K.Shown(l) * lit },
        { color = C.ink, alpha = lit, size = C.button.line })
    ns.GamePage.Letters(text, Style.Toward(Style.PANEL.dim, Style.InkOn({ l.color }, { C.ink, 0 }, { C.white, 1 }), lit))
end

-- The line is Daylight UI's own, which moves from tab to tab. r.unseen: its maker keeps it so. r.high: its height, once the client has one.
function paint.tab(r, look)
    if onPage(r) then return plate(r, look) end
    local line, l = r.d.s.line, look.v.tab
    if r.unseen then return end
    Render.Paint(line, l.color, K.Shown(l))
    r.tint = { line:GetVertexColor() }
    if r.high and l.size > 0 then r.at:SetHeight(Geometry.Px(r.frame, l.size)) end
end

-- r.bare: its box lies round an icon, with no ground.
function paint.icon(r, look)
    local v, list = look.v, spread(newList(look), r)
    if not r.bare then list[1] = Art.Item("ground", 0, 0, WIDE, r.h, "button", v.button.alpha, "BACKGROUND", -7) end
    local px, light = v.buttonEdge.size, v.lit.alpha > 0 and lightOf(r) or 0
    if px > 0 then
        Art.Outline(list, "edge", 0, 0, WIDE, px, Art.Toward("buttonEdge", "lit", light), between(v.buttonEdge.alpha, v.lit.alpha, light), r.h,
            "BORDER")
    end
    if r.picked and v.tab.size > 0 then Art.Rule(list, "line", { x = 0, y = 0, w = WIDE, h = r.h }, v.tab.size, "tab", v.tab.alpha) end
    Render.Execute(view(r), list)
end

-- Study 091's menu field: dark in an ink line, which turns to the hover color while it is lit.
function paint.dropdown(r, look)
    local v, k, list = look.v, r.live and 1 or WC.OFF, spread(newList(look), r)
    local px, light = v.fieldEdge.size, r.live and lightOf(r) or 0
    if onPage(r) and r.frame.Text then pageWord(r, r.frame.Text, ns.Media.WindowFile("body"), WC.PAGE_WORD) end
    list[1] = Art.Item("field", 0, 0, WIDE, r.h, "dropdown", v.dropdown.alpha * k, "BACKGROUND")
    if px > 0 then
        Art.Outline(list, "edge", 0, 0, WIDE, px, "fieldEdge", v.fieldEdge.alpha * k, r.h, "BORDER")
        if light > 0 then Art.Outline(list, "hot", 0, 0, WIDE, px, "lit", v.lit.alpha * light, r.h, "OVERLAY") end
    end
    Art.Chevron(list, { x = 0, y = 0, w = WIDE, h = r.h }, Layout.Px(WC.ARROW.wide, r.s * v.mark.size / KIT.seal), Layout.Px(KIT.gap, r.s),
        r.open, "mark", v.mark.alpha * k, Layout.Px(WC.ARROW.line, r.s))
    Render.Execute(view(r), list)
end

-- A list row's words: past its seal, and cut where the row ends. With no seal they are where Daylight UI has them, r.from and r.till units
-- from the row's sides.
local function placeWords(r, v)
    local unit = r.scale and r.scale * Art.PX * r.unit or 1
    local from, till = r.from, r.till
    if r.seal and not r.title and v.mark.size > 0 then
        from = (KIT.gap + v.mark.size + KIT.sealGap) / Art.PX
        if not r.more then till = KIT.gap / Art.PX end
        if r.w > 0 then till = min(till, r.w * r.unit / unit - from - 1) end
    end
    r.text:SetPoint("LEFT", r.frame, "LEFT", from * unit, 0)
    r.text:SetPoint("RIGHT", r.frame, "RIGHT", -till * unit, 0)
end

-- The width in px of the bar at a picked row's left, at local scale s.
local function barPx(v, s) return Layout.Px(KIT.picked, s * v.mark.size / KIT.seal) end

-- Study 091's list row: lit under the pointer, a bar at the left of the picked one, and in a list of switches a seal in the bar's place. All
-- of it lies inside the list's border.
function paint.row(r, look)
    local v, list = look.v, spread(newList(look), r)
    local by, edge = v.mark.size / KIT.seal, v.fieldEdge.size
    if not r.title then
        local light = lightOf(r)
        if light > 0 then list[1] = Art.Item("ground", edge, 0, WIDE - 2 * edge, r.h, "listHover", v.listHover.alpha * light, "BACKGROUND") end
        if by > 0 and r.seal then
            Art.RowSeal(list, Layout.Px(KIT.gap, r.s), r.h, { seal = Layout.Px(KIT.seal, r.s * by), core = Layout.Px(KIT.sealCore, r.s * by) }, r.picked,
                { mark = "mark", markA = v.mark.alpha, rest = "switchOff", restA = v.switchOff.alpha })
        elseif by > 0 and r.picked then
            list[#list + 1] = Art.Item("bar", edge, 0, barPx(v, r.s), r.h, "mark", v.mark.alpha, "ARTWORK", 2)
        end
        if not r.warns then Render.TextColor(r.text, Style.Toward(look.ink.dim, look.ink.bright, r.picked and 1 or light), v.controlText.alpha) end
    end
    Render.Execute(view(r), list)
    placeWords(r, v)
end

-- A scrollbar: the handle inside its track, both square, in the middle of Daylight UI's own bar. They hang on its unseen handle, so they move
-- as it does. The handle grows brighter under the pointer.
WC.SCROLL = { inset = 2, glow = 0.35 }
function paint.scroll(r, look)
    local v, unit = look.v, Geometry.Px(r.frame, 1)
    if not r.handle then
        r.ground, r.handle = Render.Solid(r.frame, "BACKGROUND", 1), Render.Solid(r.frame, "ARTWORK", 1)
    end
    local wide = Layout.Px(v.scroll.size, Art.Scale(r.frame))
    local inset = r.d.bare and 0 or min(WC.SCROLL.inset, floor(wide / 3))
    local function lay(t, at, w, y)
        t:ClearAllPoints()
        t:SetPoint("TOP", at, "TOP", 0, -y * unit)
        t:SetPoint("BOTTOM", at, "BOTTOM", 0, y * unit)
        t:SetWidth(max(1, w) * unit)
    end
    lay(r.ground, r.frame, wide, 0)
    lay(r.handle, r.d.thumb, wide - 2 * inset, inset)
    Render.Paint(r.ground, v.scrollTrack.color, v.scrollTrack.alpha)
    Render.Paint(r.handle, Style.Mix(v.scroll.color, Style.COMIC.white, WC.SCROLL.glow * lightOf(r)), v.scroll.alpha)
    r.ground:SetShown(wide > 0 and not r.d.bare)
    r.handle:SetShown(wide > 0)
end

-- What every value that kind's painter reads is in look v, as one string.
function WC.Stamp(v, kind)
    local out = {}
    for _, key in ipairs(WC.LAYERS[kind]) do
        local l, c = v[key], v[key].color
        out[#out + 1] = table.concat({ l.alpha, l.size or "", c[1], c[2], c[3] }, ",")
    end
    return table.concat(out, ";")
end

-- The kinds whose art hangs from the control's sides, so it is drawn at a size nobody can read.
local HUNG = { field = true, chip = true, tab = true, scroll = true }

-- Draws record r of that kind in look (WC.Look). glided: only a slider's handle moved. False while the client has no size for it.
function WC.Paint(kind, r, look, glided)
    if glided and kind == "slider" then
        ember(r, look)
        return true
    end
    if not (HUNG[kind] or measure(r)) then return false end
    paint[kind](r, look)
    return true
end

-- A new record on frame, placed on at.
function WC.Record(frame, at) return { frame = frame, at = at or frame, drawn = {}, glides = {} } end

-- An open list's box (Shells.Wear): its ground in an ink line, with the windows' white line outside it.
function WC.ListLook(v)
    local e = v.fieldEdge
    return { body = v.list, border = { color = e.color, alpha = e.alpha, size = e.size, inside = true, keyline = v.keyline },
        shadow = { color = v.shadow.color, alpha = 0, size = v.shadow.size } }
end

-- == One control ==

local on = false
local look                                          -- WC.Look of the shared look (Windows.Values)
local known = setmetatable({}, WEAK)                -- a control's frame -> its record, with d, what Daylight UI made
local boxes = setmetatable({}, WEAK)                -- a Kit dropdown's box -> its record
local opened                                        -- the record of the dropdown whose list is open

function WC.On(frame) return known[frame] ~= nil and known[frame].on == true end
function WC.Of(frame) return known[frame] end

-- How many of each kind wear the look. Read only.
function WC.Dressed()
    local out = {}
    for kind in pairs(WC.LAYERS) do out[kind] = 0 end
    for _, r in pairs(known) do if r.on then out[r.d.kind] = out[r.d.kind] + 1 end end
    return out
end

-- Runs f on control r, as every path to one does. A control the client keeps from addons is let go as it is, and never asked anything.
local function reach(f, r)
    if DC.Forbidden(r.frame) then
        r.on, r.unsized = false, false
        return false
    end
    return guard(f, r)
end

-- Leaves r with Daylight UI's pieces hidden, each noted once.
local function hide(r)
    if r.d.art and not r.art then
        r.art = r.d.art:GetTexture()
        r.d.art:SetTexture(nil)
    end
    for i, t in ipairs(r.d.pieces) do
        if t:IsShown() then
            t:Hide()
            r.hid[i] = true
        end
    end
end

-- A glide's frame (Controls.Glide). Its driver is made with the first one and runs only while something moves.
local function step(r) WC.Paint(r.d.kind, r, look, true) end
local function glided(r) if r.on then reach(step, r) end end

local function glide(r, name, to, now, spec)
    if not now and not r.driver then r.driver = CreateFrame("Frame") end
    Controls.Glide(r, name, to, now, spec)
end

-- Whether color c can be compared: the client may keep any part of it secret.
local function plain(c)
    for i = 1, 4 do if not readable(c[i]) then return false end end
    return true
end

local function sameColor(a, b)
    return a ~= nil and plain(a) and plain(b) and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4]
end

-- Notes the color Daylight UI or an addon gave the words the art colors since, for their way back. One that is secret can be the art's own,
-- so only the first is noted.
local function noteInk(r)
    local c = { r.text:GetTextColor() }
    if r.had and not plain(c) or sameColor(r.ink, c) then return end
    r.had = c
end

-- Reads what Daylight UI has control r at now.
local read = {}
function read.switch(r)
    local value, slides = DC.Switched(r.d)
    if r.value ~= value or r.drawn.core == nil then
        r.own = slides                              -- Daylight UI places its knob at once when it should not move
        glide(r, "core", value and 1 or 0, not slides)
        r.own = nil
    end
    r.value = value
    local room = DC.SwitchRoom(r.d) * Art.PX
    r.align = DC.SwitchSide(r.d)
    r.fit = room > 0 and min(1, room / (KIT.check - 1)) or 1
end
function read.slider(r)
    r.wide, r.high = DC.Size(r.frame)
    r.held = DC.Held(r.d)
    r.side = 2 * Layout.Px(KIT.trackInset, Art.Scale(r.frame)) * Geometry.Px(r.frame, 1)
    DC.HoldKnob(r.d, r.side)
end
function read.entry(r)
    r.typing = r.frame:HasFocus() == true
    if r.justify then return end
    r.justify = r.text:GetJustifyH()
    r.text:SetJustifyH("RIGHT")
end
function read.dropdown() end
function read.scroll() end

local function sweeps(o) return o.r.on end
local function paintBox(r) paint.field(r, look) end
local function sweep(o) reach(paintBox, o.r) end

function read.field(r)
    local new = not r.box
    if new then
        r.box = { r = r, at = r.at, runs = sweeps, draws = sweep, deaf = r.d.typed ~= nil }
        K.MakeSearch(r.frame, r.box)
    end

    -- Daylight UI gives a search box its magnifier after its look.

    K.FieldIcon(r.frame, r.box, r.d.s.icon)
    r.box.dim = not r.live and WC.OFF or nil

    -- A box heard inside its builder may have a HasFocus of its own that cannot answer yet. One Daylight UI has not lit has no focus to ask for.

    if new and r.d.s.glow == 0 then return end
    K.FollowField(DC.Typed(r.d), r.box)
end

function read.chip(r)
    r.box = r.box or K.MakeChip(r.frame)
    r.box.sealed = DC.Switches(r.frame)
end

function read.tab(r)
    r.high = r.high or select(2, DC.Size(r.at))
    if r.unseen ~= nil then return end
    local a = r.d.s.line:GetAlpha()
    r.unseen = readable(a) and a == 0
end

function read.icon(r)
    r.picked, r.bare = DC.Picked(r.d), r.d.shell.opts.noBackground == true
    r.d.mark:SetAlpha(0)
end

-- False while the client has no size for r.
local function draw(r)
    r.live = DC.Live(r.d)
    read[r.d.kind](r)
    if r.d.kind == "slider" and not (r.wide and r.high) then return false end
    if r.text then noteInk(r) end
    local drawn = WC.Paint(r.d.kind, r, look)
    if r.text then r.ink = { r.text:GetTextColor() } end
    return drawn
end

-- What a kind gives back beyond its pieces and its words' color.
local back = {}

function back.field(r)
    if r.box then K.ClearSearch(r.box) end
    wordsAway(r)
end

back.dropdown = wordsAway

function back.chip(r)
    if not r.box then return end
    K.ClearChip(r.box)
    placeWord(r.frame, r.box, 0)
end

-- A line another painter colored since keeps its color.
function back.tab(r)
    ns.GamePage.Letters(r.d.s.text, nil)
    Render.CellAway(r.plate)
    wordsAway(r)
    if r.wordAt then
        r.d.s.text:SetPoint(unpack(r.wordAt))
        r.d.s.text:SetWidth(r.wordWide)
    end
    r.wordAt, r.wordWide = nil, nil
    if r.high then r.at:SetHeight(r.high) end
    local ours = sameColor(r.tint, { r.d.s.line:GetVertexColor() })
    r.high, r.unseen, r.tint = nil, nil, nil
    if ours then DC.RepaintTab(r.d) end
end

function back.icon(r) r.d.mark:SetAlpha(1) end

function back.scroll(r)
    if not r.handle then return end
    r.ground:Hide()
    r.handle:Hide()
end

function back.slider(r) DC.GiveKnob(r.d, r.over) end

function back.entry(r)
    if r.justify then r.text:SetJustifyH(r.justify) end
    r.justify = nil
end

-- Daylight UI's pieces show before any code of its own runs.
local function give(r)
    r.on = false
    Render.HideView(r.view)
    if r.lit then r.lit:Hide() end
    for i = 1, r.ash and r.ash.shown or 0 do r.ash[i]:Hide() end
    if r.ash then r.ash.shown = 0 end
    for name in pairs(r.glides) do r.glides[name] = nil end
    r.drawn.core = nil
    for i, t in ipairs(r.d.pieces) do
        if r.hid[i] then t:Show() end
        r.hid[i] = nil
    end
    if r.art then r.d.art:SetTexture(r.art) end
    r.art = nil
    if r.ink then noteInk(r) end
    if r.had then Render.TextColor(r.text, r.had, r.had[4]) end
    r.had, r.ink = nil, nil
    if back[r.d.kind] then back[r.d.kind](r) end
end

local hears

local function paintLit(r) WC.Paint(r.d.kind, r, look) end
local function relit(r, share)
    r.light = share
    if r.on then reach(paintLit, r) end
end

-- Lights control r while the pointer is on it or its list is open.
local function light(r, now) ns.Passage.Light(r, r.over == true or r.open == true, relit, now) end

-- What tells of the pointer on a control Daylight UI says nothing of: its own frame, or for a switch the row that takes the mouse. Its maker
-- says so only after making it, so it is asked at each dressing.
local POINTED = { switch = true, entry = true, dropdown = true, scroll = true }

-- Those followed whether or not they take the mouse now: a scrollbar takes it only while its list is longer than its view.
local ALWAYS = { entry = true, scroll = true }

local function follow(r)
    if not POINTED[r.d.kind] or r.d.shell then return end
    local at = r.d.kind == "switch" and DC.PointerRow(r.d) or r.frame
    if r.pointed == at or not ALWAYS[r.d.kind] and not at:IsMouseEnabled() then return end
    r.pointed = at
    local function pointer(is)
        return function()
            if r.pointed ~= at then return end
            r.over = is
            light(r)
        end
    end
    at:HookScript("OnEnter", pointer(true))
    at:HookScript("OnLeave", pointer(false))
    if at ~= r.frame then at:HookScript("OnHide", pointer(false)) end
end

local function dress(r)
    if not r.watched then
        r.watched = true
        DC.Watch(r.d, hears)
    end
    if r.d.kind == "slider" and not r.on then
        r.knob = DC.Size(r.d.thumb)
        r.over = r.knob ~= nil and DC.Over(r.d, r.knob)
        glide(r, "grow", r.over and 1 or 0, true)
    end
    r.on, r.unsized = true, false
    hide(r)
    guard(follow, r)

    -- A control that cannot be drawn is never left bare. One with no size yet is asked again at what it hears next.

    local ok, drawn = guard(draw, r)
    if ok and drawn then return end
    give(r)
    r.unsized = ok
end

local function bring(r)
    if WB.LeftOut(r) == nil then return dress(r) end
    if r.on then give(r) end
end

-- A game window's page gave the control on frame another size.
function WC.Sized(frame)
    local r = known[frame]
    if r and r.on then reach(draw, r) end
end

-- Windows.lua or WindowLists.lua takes over the field, chip or tab on frame.
function WC.Leave(frame)
    local r = known[frame]
    if r and r.on then reach(give, r) end
end

-- == The next frames ==
--
-- A control just made is asked again on the next frame, for its maker places it after. Hidden ones wait their turn, EACH a frame, since
-- nothing tells when they show.

WC.EACH = 20

local queue, due = {}, false
local settle

local function wake()
    if due then return end
    due = true
    C_Timer.After(0, settle)
end

local function later(r)
    queue[r] = true
    wake()
end

local function seen(r) return visible(r.frame) end

local function soon(r, f)
    local ok, is = reach(seen, r)
    if not ok then return end
    if is then reach(f, r) else later(r) end
end

settle = function()
    due = false
    if not on then return end
    if not DC.Available() then return WC.Stop() end
    local n = 0
    for r in pairs(queue) do
        queue[r], r.chain = nil, nil
        reach(bring, r)
        n = n + 1
        if n == WC.EACH then break end
    end
    if next(queue) then wake() end
end

-- == The open list ==

local rows = setmetatable({}, WEAK)                 -- Daylight UI's row -> its record

-- open, for whom (owner), whether its rows are switches, its box (shell), and on while it wears the look. filling: Daylight UI is opening it.
local list = {}

function WC.ListRow(row) return rows[row] end

-- The popup hangs from no window, so its owner is asked. A list of PenUltimate UI's own frames is dressed all the same.
local ASKED = { window = true, options = true }

local function noteLight(r, share) r.light = share end
local function paintRow(r) WC.Paint("row", r, look) end
local function relitRow(r, share)
    r.light = share
    if r.on then guard(paintRow, r) end
end

-- Notes what Daylight UI filled row r with.
local function noteRow(r)
    local row = r.frame
    r.picked, r.title, r.over = row.check:IsShown(), row.title and true or false, row.hl:IsShown() and not row.title
    r.more, r.warns, r.had = row.more:IsShown(), DC.Warns(row), { row.text:GetTextColor() }
    ns.Passage.Light(r, r.over, noteLight, true)
end

local function giveRow(r)
    r.on, r.seal = false, false
    Render.HideView(r.view)
    r.frame.hl:SetAlpha(r.wash)
    r.frame.check:SetShown(r.picked == true)
    placeWords(r, look.v)
    Render.TextColor(r.text, r.had, r.had[4])
end

local function dressRow(r)
    if not r.on then
        noteRow(r)
        r.wash = r.frame.hl:GetAlpha()
    end

    -- A row that opens a submenu is a way on, and no switch.

    r.on, r.seal = true, list.switches and not r.more
    r.frame.check:Hide()
    r.frame.hl:SetAlpha(0)
    WC.Paint("row", r, look)
end

local rowHears = {
    filled = function(row)
        if not list.on then return end
        local r = rows[row]
        if r.on then guard(noteRow, r) end
        if not list.filling then guard(dressRow, r) end
    end,
    lit = function(row, is)
        local r = rows[row]
        if not r.on or r.title or r.over == is then return end
        r.over = is
        ns.Passage.Light(r, is, relitRow)
    end,
}

-- as: what its box is from now on (Shells.Wear).
local function giveList(as)
    if list.on then
        list.on = false
        for _, r in pairs(rows) do if r.on then guard(giveRow, r) end end
    end
    if list.shell then Shells.Wear(list.shell, as) end
end

local function dressList(made)
    list.on = true
    Shells.Wear(list.shell, WC.ListLook(look.v))
    for _, row in ipairs(made) do
        local r = rows[row]
        if not r then
            r = WC.Record(row)
            r.text, r.from, r.till = row.text, select(4, row.text:GetPoint(1)), -select(4, row.text:GetPoint(2))
            rows[row] = r
            DC.WatchRow(row, rowHears)
        end
        if row:IsShown() then guard(dressRow, r) end
    end
end

-- The open list in line with its owner's window.
local function bringList()
    if not list.open then return end
    local menu, shell, made = DC.List()
    if not (menu and shell) then return end
    if not list.shell then DC.WatchList(menu, function() list.filling = true end) end
    list.shell = shell
    if list.owner and WB.LeftOut({ d = { frame = list.owner } }, ASKED) then giveList(false) else guard(dressList, made) end
end

-- == The game's own menus ==
--
-- A right-click menu's and a game dropdown's list (Blizzard_Menu), after the Skins dress it. The client reuses its frames, and nothing may be
-- made on an open one, so the bar beside a picked row is on the Skins' box behind it (holder), hung on the row. What a row has already takes
-- the list's colors. No size or place of a menu is read, for one that holds a secret name has none to give.

local menus = setmetatable({}, WEAK)                -- a menu's box -> its bars

local function dressMenu(o, holder, menu)
    local v, n = look.v, 0
    Shells.Wear(Daylight.Shells.Of(holder), WC.ListLook(v))
    local px = Geometry.Px(holder, 1)
    local wide = barPx(v, Art.Scale(holder)) * px
    DC.MenuRows(menu, holder, function(row, m)
        if m.wash then Render.Paint(m.wash, v.listHover.color, v.listHover.alpha * (m.live and 1 or WC.OFF)) end
        if m.arrow then Render.Paint(m.arrow, v.mark.color, v.mark.alpha) end
        if m.box then Render.Paint(m.box, v.button.color, v.button.alpha) end
        if m.box and m.tick then Render.Paint(m.tick, v.mark.color, v.mark.alpha) end
        if m.choice and m.live then
            for _, text in ipairs(m.words) do Render.TextColor(text, m.picked and look.ink.bright or look.ink.dim, v.controlText.alpha) end
        end
        if not m.picked or wide <= 0 then return end
        n = n + 1
        local bar = o[n] or Render.Solid(holder, "ARTWORK", 2)
        o[n] = bar
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", row, "TOPLEFT", 0, 0)
        bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMLEFT", 0, 0)
        bar:SetWidth(wide)
        Render.Paint(bar, v.mark.color, v.mark.alpha)
        bar:Show()
    end)
    for i = n + 1, #o do o[i]:Hide() end
end

-- Off, an open menu keeps the colors on the client's own pieces until it opens again, when the Skins paint each of them.
local function giveMenus()
    for holder, o in pairs(menus) do
        for _, bar in ipairs(o) do bar:Hide() end
        Shells.Wear(Daylight.Shells.Of(holder), nil)
    end
end

-- == What Daylight UI tells ==

local function heard()
    if on and not DC.Available() then WC.Stop() end
    return on
end

local function again(d, f)
    local r = known[d.frame]
    if r.d ~= d or not (r.on or r.unsized) or not heard() then return end
    reach(r.on and (f or draw) or bring, r)
end

-- Daylight UI paints a field at each step of its own fade, so it is drawn when something it shows changed.
local function restate(r)
    if K.FollowField(DC.Typed(r.d), r.box) or r.live ~= DC.Live(r.d) then draw(r) end
end

local function turned(r, is)
    if r.open == is then return end
    r.open = is
    if r.on then reach(draw, r) end
    light(r)
end

-- Notes control d. False when it is known as what it is.
local function note(d)
    local r = known[d.frame]

    -- The number box of a slider is a field until the slider is made. The field's record, with its art, its sweep and what it hears, ends there.

    if r and not (r.d.kind == "field" and d.kind == "entry") then return nil end
    if r then
        WC.Leave(d.frame)
        queue[r] = nil
    end
    r = WC.Record(d.frame, d.at)
    r.d, r.hid, r.on = d, {}, false                 -- hid: the pieces Daylight UI last had shown
    r.text = d.kind == "entry" and d.frame or d.kind == "chip" and d.s.text or nil
    r.Paint = glided
    known[d.frame] = r
    if d.shell then boxes[d.shell] = r end
    return r
end

-- A control made before its builder was followed (WindowButtons.lua's search).
function WC.Found(d)
    local r = note(d)
    if r then later(r) end
end

-- == Links ==
--
-- A word to click (Widgets.Link): Daylight UI writes it in its faintest ink and brings it to its accent as its underline grows under the
-- pointer. In the look it has the control text's color, and the hover layer's under the pointer.

local links = setmetatable({}, WEAK)                -- link -> { d = { frame }, was = Daylight UI's color of now, on }
local inking = false

local function inkLink(r)
    local b = r.d.frame
    r.on = on and WB.LeftOut(r) == nil
    if not r.on then return end
    local wide = b:GetWidth()
    local p = b.line:IsShown() and readable(wide) and wide > 0 and min(1, b.line:GetWidth() / wide) or 0
    inking = true
    Render.TextColor(b.text, Style.Mix(look.ink.number, look.v.lit.color, p), look.v.controlText.alpha)
    inking = false
end

local function linkMade(b)
    if links[b] then return end
    local r = { d = { frame = b, kind = "link" }, was = { b.text:GetTextColor() } }
    links[b] = r
    hooksecurefunc(b.text, "SetTextColor", function(_, cr, cg, cb, ca)
        if inking then return end
        r.was[1], r.was[2], r.was[3], r.was[4] = cr, cg, cb, ca
        if on then guard(inkLink, r) end
    end)
    if on then guard(inkLink, r) end
end

local function inkLinks()
    for _, r in pairs(links) do
        local had = r.on
        guard(inkLink, r)
        if had and not r.on then Render.TextColor(r.d.frame.text, r.was, r.was[4]) end
    end
end

hears = {
    made = function(d)
        local r = note(d)
        if not (r and heard()) then return end
        reach(bring, r)
        later(r)
    end,
    stated = function(d)
        if d.kind == "tab" and d.s.picked then known[d.frame].unseen = nil end      -- its maker painted the line
        again(d, d.kind == "field" and restate or nil)
    end,
    shown = function(d)
        again(d, function(r)
            r.hid[1] = nil
            hide(r)
            draw(r)
        end)
    end,
    sized = function(d, now)
        again(d, function(r)
            local over = DC.Over(d, now, r.knob)
            r.knob = now
            DC.HoldKnob(d, r.side)
            local held = DC.Held(d)
            if over == r.over and held == r.held then return end
            r.over, r.held = over, held
            glide(r, "grow", over and 1 or 0, false, Controls.FUSE_HOVER)
            glided(r)
        end)
    end,

    bared = function(d) again(d, function(r) DC.HoldKnob(d, r.side) end) end,

    -- The client moves the handle with the value, so only a new width or a lost hold draws.
    filled = function(d)
        again(d, function(r)
            if DC.Size(r.frame) ~= r.wide or DC.Held(d) ~= r.held then draw(r) end
        end)
    end,

    link = function(b) linkMade(b) end,

    -- A control hidden under the pointer or mid-drag may not hear it leave.
    hidden = function(d)
        local r = known[d.frame]
        r.over, r.held, r.knob = false, false, nil
        if d.kind == "slider" then glide(r, "grow", 0, true) else light(r, true) end
        again(d)
    end,
    boxed = function(shell, hot)
        local r = boxes[shell]
        if not r or r.over == hot then return end
        r.over = hot
        if heard() then light(r) end
    end,
    open = function(d, is) turned(known[d.frame], is) end,

    opened = function(owner, _, _, _, _, _, opts)
        if opened then turned(opened, false) end
        opened = owner and known[owner]
        if opened then turned(opened, true) end
        list.open, list.owner, list.filling = true, owner, false
        list.switches = opts ~= nil and opts.checked ~= nil
        if heard() then bringList() end
    end,
    menu = function(holder, menu)
        local o = menus[holder] or {}
        menus[holder] = o
        if heard() then guard(dressMenu, o, holder, menu) end
    end,
    closed = function()
        if opened then turned(opened, false) end
        opened, list.open, list.owner = nil, false, nil
    end,
    scaled = function()
        if not on then return end
        for _, r in pairs(known) do later(r) end
    end,
}

for name, f in pairs(hears) do hears[name] = Daylight.Fit.Heard("controls", f) end

-- The chat's typing box took another look, came or went: the Reply boxes follow.
function WC.ReplyLook()
    if not on then return end
    for _, e in ipairs(Daylight.Chat.Replies()) do
        local r = known[e]
        if r and r.on and r.box then reach(paintBox, r) end
    end
end

-- == On and off ==

-- PenUltimate UI's chat, or another plugin that claims the windows' tabs, took or gave back what it draws: every field, chip and tab is asked again.
function WC.Stale()
    if not on then return end
    for _, r in pairs(known) do if WB.CHAT[r.d.kind] then later(r) end end
end

function WC.Stop()
    on, queue = false, {}
    for _, r in pairs(known) do if r.on then reach(give, r) end end
    inkLinks()
    guard(giveList)
    guard(giveMenus)
end

local function wanted()
    return ns.ModuleOn("windows") and ns.Switch("windows.otherOn", true) and ns.Windows.Values() ~= nil and DC.Available()
end

-- Off is heard at once, in a fight too, as the buttons hear it (WindowButtons.lua listen).
local listening = false

-- Whether another plugin draws the windows' tabs. Asked a frame after a plugin's change, for Daylight UI tells of one that stops before it
-- frees what that one claimed.
local claimed, asking = false, false

local function readClaim()
    asking = false
    local now = DW.Claimed("tabs")
    if now == claimed then return end
    claimed = now
    WC.Stale()
end

local function dropLeftOut(r) if WB.LeftOut(r) then give(r) end end

local function listen()
    if listening then return end
    ns.me.On("StyleChanged", hears.scaled)
    claimed = DW.Claimed("tabs")
    DW.OnPlugins(function()
        if asking then return end
        asking = true
        C_Timer.After(0, readClaim)
    end)
    listening = DW.OnSetting(function(scope, path)
        if not on then return end
        if type(path) == "string" and path:lower():find("scale$") then
            Daylight.AfterCombat(function() DB.AfterScale(hears.scaled, "controls.scaled") end, "controls.scale")
        end
        if scope ~= "PenUltimateUI" then return end
        if not wanted() then return WC.Stop() end
        if type(path) ~= "string" or not path:find("^windows%.%a+On$") then return end
        for _, r in pairs(known) do if r.on then reach(dropLeftOut, r) end end
        inkLinks()
        bringList()
    end)
end

local function reaches(kind, layers)
    for _, l in ipairs(WC.LAYERS[kind]) do if layers[l] then return true end end
    return false
end

-- Takes the controls, gives them back, or draws the kinds that show the windows setting at path again (nil: all).
function WC.Apply(path)
    if not wanted() then
        if on then WC.Stop() end
        return
    end
    local layers = on and type(path) == "string" and Style.WindowReach(path:match("^windows%.(.+)$") or "") or nil
    local drawn = {}
    for kind in pairs(WC.LAYERS) do drawn[kind] = not layers or reaches(kind, layers) or nil end
    if not next(drawn) then return end
    look = WC.Look(ns.Windows.Values())
    if not on then
        on = true
        DC.Follow(hears)
        listen()
    end
    for _, r in pairs(known) do
        if not layers then soon(r, bring) elseif r.on and drawn[r.d.kind] then soon(r, draw) end
    end
    if drawn.row then
        bringList()
        inkLinks()
    end
end

-- The builders are followed from here on, so no control made while the look is off is missed. Until it is on each is only noted.
DC.Follow(hears)
