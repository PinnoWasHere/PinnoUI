-- The settings control kit: 059-J's cards, page head and buttons, and its one column of rows (label left,
-- control right) of Fuse sliders, switches, Hinge dropdowns, Transfer Seals, actions, steppers,
-- swatches and fields. Every control binds get() and set(v), applies at once, and is disabled in
-- place when o.disabled() says so.
-- Drawing goes through Render (draw lists in px); colors and sizes come from Style.

local _, ns = ...
if not ns.ready then return end

local Render, Style, Geometry, Layout, Construct, Media = ns.Render, ns.Style, ns.Geometry, ns.Layout, ns.Construct, ns.Media
local Shell, Art = ns.Shell, ns.ControlArt
local item, outline = Art.Item, Art.Outline

local Controls = {}
ns.Controls = Controls

local floor, max, min = math.floor, math.max, math.min
local function round(n) return floor(n + 0.5) end

-- == Shared ==

-- Workaround, until Daylight UI fixes it (docs/tasks/stuck-options-tooltip.md): an options row
-- of Daylight UI's keeps its tooltip on leave while the pointer is still inside the row's
-- rectangle, so a window drawn over the row leaves the tooltip stuck. Entering a PinnoUI frame
-- hides a game tooltip whose owner sits outside that frame's window.
local function windowOf(f)
    local top, root = f, rawget(_G, "UIParent")
    while top:GetParent() and top:GetParent() ~= root do top = top:GetParent() end
    return top
end

function Controls.ClearForeignTip(frame)
    local tip = rawget(_G, "GameTooltip")
    local owner = tip and tip:GetOwner()
    if not owner or not frame then return end
    local window, f = windowOf(frame), owner
    while f do
        if f == window then return end
        f = f:GetParent()
    end
    tip:Hide()
end

-- A control's frame with its view, its label and its scale; c.s is the local scale, c.k the
-- kit sizes at that scale. o.reset = { isDefault(), run() } gives it a reset mark. o.reason()
-- gives a slider, check, dropdown, stepper or swatch its reason while disabled (reasonShow).
local function base(parent, o, kind)
    local f = CreateFrame("Frame", nil, parent)
    local c = { frame = f, o = o, kind = kind, enabled = true }
    c.view = Render.NewView(f, { id = "c", level = f:GetFrameLevel() })
    if o.label then
        c.label = Render.Text(f, "GameFontHighlightSmall", Style.SHELL.text)
        c.label:SetJustifyH("LEFT")
    end
    if o.reset then c.mark = Controls.Reset(f, c) end
    if o.source then c.src = Controls.Source(f, c) end
    return c
end

local function k(c, key) return Layout.Px(Style.KIT[key], c.s) end

-- Places a control's reset mark at the right end of its label's line (lineY, lineH px down
-- from the control's top), above the control's own hit area. A source tag sits left of the
-- mark's place, and the label (starting labelX px in) is cut short of what the tag shows.
local function placeMark(c, w, lineY, lineH, labelX)
    if c.src then
        if c.hit then c.src.frame:SetFrameLevel(c.hit:GetFrameLevel() + 1) end
        c.src:Layout(w - Layout.Px(Controls.RESET.w + 4, c.s), lineY, lineH, c.s, labelX)
    end
    if not c.mark then return end
    if c.hit then c.mark.frame:SetFrameLevel(c.hit:GetFrameLevel() + 1) end
    c.mark:Layout(w, lineY, lineH, c.s)
end

-- Draws a control's items in the 009 panel colors (tint names resolve through the panel
-- context; extra adds { name = color }, e.g. a swatch's own color).
local function inContext(list, extra)
    local ctx = Style.PanelContext(extra)
    for i, it in ipairs(list) do ctx[i] = it end
    return ctx
end

local function draw(c, list, extra)
    Render.Execute(c.view, inContext(list, extra))
end

-- The settings controls' own field, line and dim colors (059-J, Cel Ink) by tint name.
local COOL = { field = Style.SHELL.field, line = Style.SHELL.edge, hover = Style.SHELL.fieldHover,
    active = Style.SHELL.fieldHover, dim = Style.SHELL.muted }

local function drawCool(c, list, extra)
    if not extra then return draw(c, list, COOL) end
    local all = {}
    for name, color in pairs(COOL) do all[name] = color end
    for name, color in pairs(extra) do all[name] = color end
    draw(c, list, all)
end

local function placeText(c, fs, x, y, px, color)
    Render.Font(fs, c.font, px)
    if color then Render.TextColor(fs, color) end
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", c.frame, "TOPLEFT", Geometry.Px(c.frame, x), -Geometry.Px(c.frame, y))
end

-- A control's label as declared: o.label, or what o.label() says now (a label that tracks its
-- setting).
local function labelOf(o)
    if type(o.label) == "function" then return o.label() end
    return o.label or ""
end

-- A number's label and its unit: a declared label ends in its unit, "Width (px)" or "Vibrancy %",
-- and the unit is drawn after the number (059-J .unit).
function Controls.SplitUnit(label)
    local text, unit = label:match("^(.-)%s*%((%S+)%)$")
    if text and Controls.UNITS[unit] then return text, unit end
    text = label:match("^(.-)%s*%%$")
    if text then return text, "%" end
    return label, nil
end
Controls.UNITS = { px = true, ["%"] = true, ms = true, s = true }

-- The room c's unit keeps right of the number, its gap included.
local function unitRoom(c)
    return Layout.Px(Style.KIT.unitGap, c.s) + Layout.Px(Style.KIT.unitRoom, c.s)
end

-- Hangs c's unit from region's right side. Placed again only for a new scale or font.
local function placeUnit(c, region)
    local px = Geometry.Px(c.frame, 1)
    local key = tostring(c.fontFile or c.font) .. ":" .. c.s .. ":" .. px
    if c.unitKey == key then return end
    c.unitKey = key
    Render.Font(c.unit, c.font, Layout.Px(Style.KIT.unit, c.s))
    c.unit:ClearAllPoints()
    c.unit:SetPoint("LEFT", region, "RIGHT", Layout.Px(Style.KIT.unitGap, c.s) * px, 0)
end

-- Text fs in color at share a of its strength, as one opaque color on its way to the card's. In the client a fade of the
-- page round a text can end with the text's own opacity lost.
local function inkText(fs, color, a)
    Render.TextColor(fs, a < 1 and Style.Mix(Style.SHELL.card.fill[2][2], color, a) or color)
end

local function dimUnit(c, a)
    if c.unitA == a then return end
    c.unitA = a
    inkText(c.unit, Style.SHELL.muted, a)
end

-- The label as drawn. A control that shows its unit apart (c.unit) draws the label without it.
local function shownLabel(c)
    local text = labelOf(c.o)
    if not c.unit then return text end
    return (Controls.SplitUnit(text))
end

-- Gives number control c its unit text: o.unit, else the label's own. Its layout places it once
-- beside the number, so a width change moves it with the field.
local function withUnit(c)
    c.unit = Render.Text(c.frame, "GameFontHighlightSmall", Style.SHELL.muted)
    local _, unit = Controls.SplitUnit(labelOf(c.o))
    c.unitText = c.o.unit or unit
    c.unit:SetText(c.unitText or "")
end

-- Redraws the label (its text when it tracks its setting, and alpha a) and the reset mark.
local function relabel(c, a)
    if type(c.o.label) == "function" then c.label:SetText(shownLabel(c)) end
    inkText(c.label, Style.SHELL.text, a)
    if c.mark then c.mark:Refresh() end
    if c.src then c.src:Refresh() end
end

-- Where a dropdown's or a seal's field starts: under its label, or at its top with o.bare,
-- which draws no label line (a field that sits in a row of its own, as the preview's Scene).
local function bareTop(c, tp)
    c.label:SetShown(not c.o.bare)
    if c.o.bare then return 0 end
    return tp + k(c, "gap")
end

-- Where a control's field sits in a control w px wide, as x, width and top. Stacked, it runs
-- under the label across the width. In a row (c.split, set by Controls.Grid) it starts c.split px
-- in, at the top, and the label sits beside it.
local function field(c, w, tp)
    if c.o.bare then return 0, w, 0 end
    if c.split then return c.split, max(1, w - c.split), 0 end
    return 0, w, tp + k(c, "gap")
end

-- Whether the control takes input: its own state and its o.disabled(). One its page took away (Controls.Grid) takes none
-- while it fades out.
local function live(c)
    return c.shown ~= false and not (c.o.disabled and c.o.disabled())
end

-- How strongly c is drawn, from OFF while it takes no input to 1, easing from one to the other while c is in sight.
local OFF = 0.4
local function unlit() end
local function strength(c)
    local on = live(c)
    if c.strongFor ~= on then
        local now = c.strongFor == nil or not c.frame:IsVisible()
        c.strongFor, c.strong = on, c.strong or {}
        ns.Passage.Light(c.strong, on, now and unlit or function() c:Refresh() end, now)
    end
    return OFF + (1 - OFF) * ns.Passage.Lit(c.strong)
end

-- Step counts within this of a half round up, so float error never decides a midpoint.
local STEP_EPS = 1e-9

-- A grid value without float residue (0.2 + 0.1 reads 0.3).
local function clean(v) return floor(v * 1e9 + 0.5) / 1e9 end

-- A value held to the range and rounded to the step grid from min: a whole number of steps from
-- min, a midpoint rounding up. Each end is a value of its own, so a range that is not a whole
-- number of steps reaches its max: past the last grid value, the nearer of it and max wins.
local function clamp(c, v)
    local o = c.o
    v = tonumber(v) or o.min or 0
    if o.max and v >= o.max then return o.max end
    if o.min and v <= o.min then return o.min end
    if not (o.step and o.step > 0) then return v end
    local from, st = o.min or 0, o.step
    local n = floor((v - from) / st + 0.5 + STEP_EPS)
    if o.max then
        local last = floor((o.max - from) / st + STEP_EPS)
        local g = clean(from + last * st)
        if n >= last and g < o.max then
            return (v - g) / st + STEP_EPS >= (o.max - v) / st and o.max or g
        end
        n = min(n, last)
    end
    v = clean(from + n * st)
    return max(o.min or v, min(o.max or v, v))
end

-- A value as its field shows it: whole when it is whole, else to two decimals with trailing
-- zeros dropped, so a stored 6.5 reads 6.5 and 0.5 reads 0.5 whatever the step.
local function fmt(c, v)
    if c.o.format then return c.o.format(v) end
    if math.abs(v - round(v)) < 1e-9 then return tostring(round(v)) end
    local text = ("%.2f"):format(v):gsub("0+$", ""):gsub("%.$", "")
    return text
end

-- The value a numeric field shows: the setting as stored, held to the range but not to the step,
-- so a value between steps reads as it is.
local function exact(c, v)
    local o = c.o
    v = tonumber(v) or o.min or 0
    return max(o.min or v, min(o.max or v, v))
end

-- A typed value: held to the range and to what the field can show, whole numbers where the steps are whole and
-- two decimals elsewhere. The step grid is the drag's and the keys'.
local function entry(c, v)
    v = exact(c, v)
    if (c.o.step or 1) % 1 == 0 then return round(v) end
    return clean(floor(v * 100 + 0.5) / 100)
end

-- Shows text in a numeric field and keeps it, so leaving the field unedited writes nothing.
local function showText(field, text)
    field.shown = text
    field:SetText(text)
end

-- A commit that comes later than its gesture's start (a field left, the color picker's
-- answer) goes through the binding o.hold() gave at the start, { get, set }, when the control
-- has o.hold. The target the gesture began on keeps the value.
local function hold(c)
    return c.o.hold and c.o.hold() or nil
end

-- == Gestures: live while they change (D15) ==

-- Every setting applies live while it changes: each value a drag passes or a keystroke types is
-- stored through the binding at once, so the live frames and the Settings Preview draw it. A
-- gesture (a drag, a number or color typed, the color picker open) notes the value it began on
-- and o.keep()'s undo; one whose last input is that value puts the stored value back exactly, so
-- a followed key stays followed. The input decides, since the store a control reads can go live
-- under a gesture (a fight's end) and show another value. Controls.Dragging() is the slider held
-- now; Controls.Gesturing() is true while any gesture runs; Controls.OnGestureEnd(fn) hears each
-- gesture's end. A keep with a done() stores its value itself: done runs last, however the gesture ended.
local dragging
local gestures = 0
local gestureEnds = {}
function Controls.Dragging() return dragging end
function Controls.Gesturing() return gestures > 0 end
function Controls.OnGestureEnd(fn) gestureEnds[#gestureEnds + 1] = fn end

local function gestureBegin(c)
    local now = c.o.get and c.o.get()
    gestures = gestures + 1
    return { from = now, input = now, held = hold(c), keep = c.o.keep and c.o.keep() or nil, wrote = false }
end

-- Whether two stored values are the same: numbers within 1e-9, colors channel by channel. A
-- secret value is never compared.
local function same(a, b)
    local test = rawget(_G, "issecretvalue")
    local function plain(v) return not (test and test(v) == true) end
    if not (plain(a) and plain(b)) then return false end
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-9 end
    if type(a) == "table" and type(b) == "table" then
        for i = 1, 3 do
            local x, y = a[i], b[i]
            if type(x) ~= "number" or type(y) ~= "number" or not (plain(x) and plain(y)) or math.abs(x - y) > 1e-4 then
                return false
            end
        end
        return true
    end
    return type(a) ~= "table" and a == b
end

-- Stores v as the gesture's next value through the binding the gesture began with. A new input is
-- stored even when the control already shows it. typed: v comes from the number field (entry).
-- True when it wrote (and the control redrew).
local function gestureSet(c, g, v, typed)
    if not live(c) then return false end
    if typed then v = entry(c, v) elseif c.kind == "slider" or c.kind == "stepper" then v = clamp(c, v) end
    local new = not same(v, g.input)
    g.input = v
    if Controls.Set(c, v, g.held, new, typed) then
        g.wrote = true
        return true
    end
    return false
end

-- Ends gesture g: with its first value as the last input, the stored value goes back exactly
-- (undo), or stays as set without one. Then each OnGestureEnd listener runs.
local function gestureEnd(c, g)
    if g.ended then return end
    g.ended = true
    gestures = math.max(0, gestures - 1)
    if g.wrote and g.keep and same(g.input, g.from) then ns.Daylight.Run(g.keep.undo) end
    if g.keep and g.keep.done then ns.Daylight.Run(g.keep.done) end
    for _, fn in ipairs(gestureEnds) do ns.Daylight.Run(fn, c, g.wrote) end
end

-- Puts gesture g's start back (Escape, Cancel). o.keep's undo restores what was saved and nothing
-- is written after it: the value a control shows may not be the one saved. A control without one,
-- or whose undo raised, stores the first value through the binding.
local function gestureRevert(c, g)
    if not g.wrote then return end
    if g.keep and ns.Daylight.Run(g.keep.undo) then
        g.wrote = false
        return
    end
    local b = g.held or c.o
    if g.from ~= nil and not same(b.get and b.get(), g.from) then
        Controls.Set(c, g.from, g.held)
    end
    g.wrote = false
end

-- A font string's full text width in px of frame's scale.
local function textPx(fs, frame)
    local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()
    if type(w) ~= "number" then w = fs:GetStringWidth() end
    return round((w or 0) / Geometry.Px(frame, 1))
end

-- Places a control's label, source tag and reset mark. Stacked: the label line on top across w.
-- In a row: the label column left of the field, the label centered on the field's cp px line,
-- cut short of the mark only when its text is wider than its room. The text's width is measured
-- once per font file, size and text; a source tag cuts the label itself (Controls.Source). A row
-- whose label column, font and text are unchanged (a grip step) leaves them as they are.
local function placeLabel(c, w, tp, cp)
    if not c.split then
        c.labelKey = nil
        placeText(c, c.label, 0, 0, tp, Style.SHELL.text)
        placeMark(c, w, 0, tp)
        return
    end
    local right = c.split - Layout.Px(Controls.ROW.gap, c.s)
    local fs = c.label
    local key = tostring(c.fontFile or c.font) .. ":" .. tp .. ":" .. cp .. ":" .. Geometry.Px(c.frame, 1) .. ":" .. (fs:GetText() or "")
    if c.labelKey ~= key then
        c.labelKey, c.labelCut, c.labelRight = key, nil, nil
        placeText(c, fs, 0, round((cp - tp) / 2), tp, Style.SHELL.text)
        fs:SetWordWrap(false)
        fs:SetWidth(0)
        c.labelW = textPx(fs, c.frame)
    end
    if c.labelRight == right then return end
    c.labelRight = right
    local room = max(1, right - (c.mark and Layout.Px(Controls.RESET.w + 4, c.s) or 0))
    local cut = c.labelW > room and room or 0
    if c.labelCut ~= cut then
        c.labelCut = cut
        fs:SetWidth(cut > 0 and Geometry.Px(c.frame, cut) or 0)
    end
    placeMark(c, right, 0, cp, 0)
end

-- Draws a control's items in the class accent (Style.Accent), as the 059-J controls are drawn;
-- c.colors adds the control's own named colors.
-- The context is the control's own, made again only for a new accent, so a glide frame copies no
-- colors.
local function drawLit(c, list)
    local ctx = c.ctx
    if not ctx or c.ctxAccent ~= c.accent then
        ctx = Style.PanelContext(c.colors or COOL, c.accent or Style.Accent())
        c.ctx, c.ctxAccent, c.ctxN = ctx, c.accent, 0
    end
    local n = #list
    for i = 1, n do ctx[i] = list[i] end
    local last = c.ctxN
    while last > n do
        ctx[last] = nil
        last = last - 1
    end
    c.ctxN = n
    Render.Execute(c.view, ctx)
end

local function sameColor3(a, b)
    return type(a) == "table" and type(b) == "table" and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

-- Reads the class accent; a changed one draws the control's art again.
local function readAccent(c)
    local acc = Style.Accent()
    if not sameColor3(acc, c.accent) then
        c.accent = acc
        c.art = nil
    end
end

-- == Motion: the 059-J control identity ==

-- Every control motion runs 320 ms on cubic-bezier(.22, .7, .2, 1) (059-J --dur, --ease).
Controls.MOTION = { ms = 320 }
Controls.Ease = Construct.ControlEase

-- Whether c's motion runs: o.motionOn(), else Daylight UI's motion setting.
local function moving(c)
    local f = c.o and c.o.motionOn
    if f then return f() ~= false end
    return ns.Daylight.MotionOn()
end

-- Gives c its glides: c.drawn holds each value as drawn, c.glides what moves, c.driver the frame
-- that runs only while something moves.
local function withMotion(c)
    c.drawn, c.glides = {}, {}
    c.driver = CreateFrame("Frame", nil, c.frame)
end

-- Runs fn as c's own input: what it changes glides (glide). An error in fn is reported
-- (Daylight.Run) and c.own goes back to what it was.
local function own(c, fn, ...)
    local was = c.own
    c.own = true
    ns.Daylight.Run(fn, ...)
    c.own = was
end

-- One frame of c's glides, then c:Paint(). A glide eases from where it was drawn to its target;
-- with motion off every value lands at once. The driver stops when nothing moves.
local function tick(c, elapsed)
    local on, left = moving(c), false
    for name, g in pairs(c.glides) do
        g.ms = g.ms + (elapsed or 0) * 1000
        local dur = g.dur or Controls.MOTION.ms
        if not on or g.ms >= dur then
            c.drawn[name], c.glides[name] = g.to, nil
        else
            c.drawn[name] = g.from + (g.to - g.from) * (g.ease or Controls.Ease)(g.ms / dur)
            left = true
        end
    end
    if not left then c.driver:SetScript("OnUpdate", nil) end
    c:Paint()
end

-- Sends c's drawn value name toward to. It glides only for the control's own input (c.own: a
-- key, the entry, a click, its reset mark or Use global); the first value, a change from anywhere
-- else, now, and motion off draw it at once. A new target mid-way glides on from what is drawn.
-- spec { ms, ease, any } gives a glide its own time and curve; any lets it glide for any cause
-- (a hover).
local function glide(c, name, to, now, spec)
    local d, g = c.drawn, c.glides
    local was = g[name]
    if not now and was and was.to == to then return end
    if d[name] == nil or now or not (c.own or (spec and spec.any)) or not moving(c) then
        d[name], g[name] = to, nil
        return
    end
    if d[name] == to then
        g[name] = nil
        return
    end
    g[name] = { from = d[name], to = to, ms = 0, dur = spec and spec.ms, ease = spec and spec.ease }
    if not c.driver:GetScript("OnUpdate") then
        c.driver:SetScript("OnUpdate", function(_, e) tick(c, e) end)
    end
end
Controls.Glide = glide

-- == Keys: the focused control ==

-- One control holds the keys after a click on it (Controls.Focus) until a click elsewhere, its
-- frame hiding, or Escape. The window's key frame takes them (WorkspaceSpine.Key asks
-- Controls.Key first); a key the control does not use passes on to the game. c.keyShown draws
-- its focus line once a key has moved it.
local focused
local popupChanged

local focusWatch = CreateFrame("Frame")
focusWatch:SetScript("OnEvent", function()
    local c = focused
    if not c then return end
    local list = rawget(_G, "PinnoUIDropdownList")
    if c.frame:IsMouseOver() or (list and list:IsShown() and list:IsMouseOver()) then return end
    Controls.Blur()
end)

function Controls.Focus(c)
    if focused == c then return end
    local was = focused
    focused = c
    c.keyShown = false
    if not c.blurOnHide then
        c.blurOnHide = true
        c.frame:HookScript("OnHide", function() if focused == c then Controls.Blur() end end)
    end
    if was then
        was.keyShown = false
        was:Refresh()
        if was.card then was.card:Light(false) end
    end
    if c.card then c.card:Light(true) end
    focusWatch:RegisterEvent("GLOBAL_MOUSE_DOWN")
    popupChanged()
end

local function within(f, root)
    while f do
        if f == root then return true end
        f = f:GetParent()
    end
    return false
end

-- root: only a control in it lets go.
function Controls.Blur(root)
    local was = focused
    if not was or root and not within(was.frame, root) then return end
    focused = nil
    was.keyShown = false
    focusWatch:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    was:Refresh()
    if was.card then was.card:Light(false) end
    popupChanged()
end

-- The control holding the keys while it is shown and takes input, else nil.
function Controls.Focused()
    local c = focused
    if c and c.frame:IsVisible() and live(c) then return c end
    return nil
end

-- The focus line: a 1 px accent frame 2 px around rect r while c holds the keys and a key moved it.
local function focusRing(c, list, r)
    if focused ~= c or not c.keyShown then return end
    local t, p = k(c, "focus"), 2
    local x, y, w, h = r.x - p, r.y - p, r.w + 2 * p, r.h + 2 * p
    list[#list + 1] = item("focusT", x, y, w, t, "accent", 1, "OVERLAY", 0)
    list[#list + 1] = item("focusB", x, y + h - t, w, t, "accent", 1, "OVERLAY", 0)
    list[#list + 1] = item("focusL", x, y, t, h, "accent", 1, "OVERLAY", 0)
    list[#list + 1] = item("focusR", x + w - t, y, t, h, "accent", 1, "OVERLAY", 0)
end

-- Escape in a numeric field: the windows that close on Escape (Controls.OnEscape), each with
-- the frame it holds.
local escapes = {}

-- fn() runs when Escape is pressed in a numeric field inside root, after the field lets go and
-- commits. Settings closes its open list, else itself (D13).
function Controls.OnEscape(root, fn) escapes[#escapes + 1] = { root = root, fn = fn } end

-- The numeric field holding the keyboard, if any. A fight makes it let go (and commit), so every
-- key is the game's.
local editing
local editWatch = CreateFrame("Frame")
editWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
editWatch:SetScript("OnEvent", function()
    local e = editing
    if e and e:HasFocus() then e:ClearFocus() end
end)

-- A bare text field that takes the keyboard only when asked: the kit's one maker of them.
function Controls.Edit(parent, justify)
    local e = CreateFrame("EditBox", nil, parent) -- look-ok: the kit's own embedded field
    e:SetAutoFocus(false)
    e:SetJustifyH(justify)
    return e
end

-- An embedded numeric field: each keystroke whose text reads as a number stores it as typed, held to
-- the range (entry), so the live frame follows the typing. Enter or a click away lets it go;
-- Escape puts the value it began on back, lets it go, then runs its window's Escape
-- (Controls.OnEscape).
local function numberBox(c)
    local e = Controls.Edit(c.frame, "CENTER")
    e:SetScript("OnEscapePressed", function(self)
        local g = c.typing
        if g then gestureRevert(c, g) end
        self:ClearFocus()
        for _, w in ipairs(escapes) do
            if within(self, w.root) then return w.fn() end
        end
    end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    e:SetScript("OnTextChanged", function(self, user)
        local g = c.typing
        if not (user and g) then return end
        local v = tonumber(self:GetText())
        if v then gestureSet(c, g, v, true) end
    end)
    e:SetScript("OnEditFocusGained", function(self)
        editing = self
        c.typing = gestureBegin(c)
        if c.Paint then c:Paint() end
    end)
    e:SetScript("OnEditFocusLost", function(self)
        if editing == self then editing = nil end
        local g = c.typing
        c.typing = nil
        if g then gestureEnd(c, g) end
        c:Refresh()
    end)
    return e
end

-- What the tooltip of a control made from o says now, or nil: a disabled control's reason
-- (o.reason() gives its text or nil), a live one's description (o.desc, or what o.desc() says).
function Controls.TipText(o)
    local text
    if not (o.disabled and o.disabled()) then
        text = o.desc
        if type(text) == "function" then text = text() end
    elseif o.reason then
        text = o.reason()
    end
    return type(text) == "string" and text ~= "" and text or nil
end

-- A control's line in the game tooltip while the pointer is over its hit area. It adds no hover
-- look.
local function reasonShow(c)
    local tip = rawget(_G, "GameTooltip")
    if not tip then return end
    local text = Controls.TipText(c.o)
    if not text then return end
    tip:SetOwner(c.hit or c.frame, "ANCHOR_TOP")
    tip:SetText(text, nil, nil, nil, nil, true)
    tip:Show()
end

local function reasonHide(c)
    local tip = rawget(_G, "GameTooltip")
    if (c.o.reason or c.o.desc) and tip and tip:GetOwner() == (c.hit or c.frame) then tip:Hide() end
end

local toward = Art.Toward

-- c.light is the share the pointer lights c by, 0 at rest to 1. Its Refresh draws each step.
local function relit(c, share)
    c.light = share
    c:Refresh()
end

-- The same for part b of control c, drawn by c.
local function lightPart(c, b, on)
    b.hover = on
    ns.Passage.Light(b, on, function(_, share)
        b.light = share
        if c.Paint then c:Paint() else c:Refresh() end
    end)
end

-- Lights a control while the mouse is over its hit area (c.hover, c.light). paced: its Refresh moves to c.hover in its own time.
local function hoverable(c, paced)
    local function point(on)
        c.hover = on
        if paced then c:Refresh() else ns.Passage.Light(c, on, relit) end
    end
    c.hit:SetScript("OnEnter", function() Controls.ClearForeignTip(c.hit); point(true); reasonShow(c) end)
    c.hit:SetScript("OnLeave", function() point(false); reasonHide(c) end)
end

-- Sets a value through the binding, or through held ({ get, set } from o.hold), and redraws
-- the control. A slider or stepper set to the value it already shows writes nothing: each write
-- may cost a redraw of what the setting drives. force writes it all the same. typed: v is taken off the step grid too. True when it wrote.
function Controls.Set(c, v, held, force, typed)
    local b = held or c.o
    if c.kind == "slider" or c.kind == "stepper" then
        v = typed and entry(c, v) or clamp(c, v)
        local now = b.get and b.get()
        if not force and type(now) == "number" and math.abs(now - v) < 1e-9 then return false end
    end
    -- A setter that raises is reported (Daylight.Run); the input was still used, and the control
    -- draws what is stored.
    own(c, function()
        ns.Daylight.Run(b.set, v)
        c:Refresh()
    end)
    return true
end

-- == Note (059-J .desc) ==

-- A line of text among a card's rows, wrapped to their width, in o.color or muted.
function Controls.Note(parent, o)
    local f = CreateFrame("Frame", nil, parent)
    local c = { frame = f, o = o, kind = "note" }
    c.text = Render.Text(f, "GameFontHighlightSmall", o.color or Style.SHELL.muted)
    c.text:SetJustifyH("LEFT")
    c.text:SetJustifyV("TOP")

    -- The text it shows from its next layout on.
    function c:SetText(text)
        o.text = text
        self.text:SetText(text)
    end
    c:SetText(o.text)

    -- Returns its height: the lines its text takes in w px, measured once per font and scale, and
    -- its padding.
    function c:Layout(x, y, w, s)
        self.s = s
        local N = Style.SHELL.note
        local small, line = k(self, "small"), Layout.Px(N.line, s)
        local key = table.concat({ tostring(Media.FontFile(self.font)), s, Geometry.Px(f, 1), o.text }, ":")
        if self.key ~= key then
            self.key = key
            Render.Font(self.text, self.font, small)
            self.text:SetWidth(0)
            self.textW = textPx(self.text, f)
            self.text:ClearAllPoints()
            self.text:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -Geometry.Px(f, Layout.Px(N.top, s)))
            self.text:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        end
        -- Wrapping leaves each line a little short.
        local lines = self.textW <= w and 1 or math.ceil(self.textW / (w * N.fill))
        local h = Layout.Px(N.top, s) + lines * line + Layout.Px(N.bottom, s)
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, h)
        return h
    end
    return c
end

-- A card's title and the note in it: "Tile size (changes wait for combat to end)" is too long for a
-- header plate, so the part in brackets goes on its own line under it.
Controls.TITLE_MOST = 40
function Controls.SplitTitle(title)
    if #title <= Controls.TITLE_MOST then return title, nil end
    local text, note = title:match("^(.-)%s*%((.+)%)$")
    if not text then return title, nil end
    return text, note:sub(1, 1):upper() .. note:sub(2)
end

-- == Card (059-J .controlgroup) ==

-- A group of rows: a header plate with a cut right end and the heading in bold italic, over a
-- graded ground with rounded right corners, a line at its left and fine dots at its right. o.title
-- is the heading, or a function whose answer it shows at each layout and refresh (its note under the
-- plate, Controls.SplitTitle, or o.note); none draws no plate. o.framed draws a rim all the way round with the accent on the left (059-J
-- #previewControls). o.right() (px) is the room parent keeps right of the card.
--
-- Layout places the card's top and returns the height of its plate and note; its rows go from there, in from
-- Controls.CardInset at each side. Close gives it the height its rows took and draws it. The card
-- hangs from parent's right, so a live width change stretches it without a draw.
function Controls.Section(parent, o)
    local f = CreateFrame("Frame", nil, parent)
    local c = { frame = f, o = o, kind = "section" }

    -- The art lies under the rows and the lines parent draws between them: parent's own textures.
    c.view = Render.NewView(f, { id = "card", on = parent })
    c.heading = Render.Text(f, "GameFontHighlight", Style.SHELL.text)
    local function title()
        local text = o.title
        if type(text) == "function" then text = text() end
        local head, note = Controls.SplitTitle(text or "")
        return head, note or o.note
    end

    -- Shows the title as it is now; true when its note came or went.
    local function retitle()
        local text, note = title()
        if c.heading:GetText() ~= text then c.heading:SetText(text) end
        if note == c.noted then return false end
        c.noted = note
        if note and c.note then c.note:SetText(note) end
        if note and not c.note then c.note = Controls.Note(f, { text = note }) end
        c.note.frame:SetShown(note ~= nil)
        return true
    end
    retitle()

    function c:Layout(x, y, w, s)
        retitle()
        self.s = s
        self.head = o.title and Layout.Px(Style.SHELL.card.head, s) or 0
        self.w = w
        local unit, right = Geometry.Px(f, 1), o.right and o.right() or 0
        local at = table.concat({ x, y, unit, right }, ":")
        if self.at ~= at then
            self.at = at
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", parent, "TOPLEFT", x * unit, -y * unit)
            f:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -right * unit, -y * unit)
        end
        local face = Media.FontFile(self.font == Style.TYPE.body.font and Media.HeadingKey() or self.font)
        local key = table.concat({ tostring(face), s, unit }, ":")
        if self.headKey ~= key then
            self.headKey = key
            local px = k(self, "heading")
            Render.Font(self.heading, self.font == Style.TYPE.body.font and Media.HeadingKey() or self.font, px,
                { shadow = Style.SHELL.cardShadow })
            Render.TextColor(self.heading, Style.SHELL.text)
            self.heading:ClearAllPoints()
            self.heading:SetPoint("LEFT", f, "TOPLEFT", Geometry.Px(f, 1 + Layout.Px(Style.SHELL.card.headPad, s)),
                -Geometry.Px(f, self.head / 2))
        end
        if not self.noted then return self.head end
        self.note.font = self.font
        local left, inset = Controls.CardInset(s)
        return self.head + self.note:Layout(left, self.head, max(1, w - left - inset), s)
    end

    -- Draws the card h px tall. live (a grip step) leaves a card already drawn at that height while
    -- its art stretches to the width (Render.Least).
    function c:Close(h, live)
        if live and self.h == h and self.drawn and self.w >= self.leastW then return end
        self.h = h
        f:SetHeight(Geometry.Px(f, h))
        self:Paint()
    end

    function c:Paint()
        if not (self.h and self.w) then return end
        local acc = Style.Accent()
        self.accent = acc
        local tinted = o.framed or self.lit
        local key = table.concat({ self.w, self.h, self.head, self.s, Geometry.Px(f, 1), tostring(self.lit),
            tinted and Style.ToHex(acc) or "" }, ":")
        if self.drawn == key then return end
        self.drawn = key
        local list = Shell.Card("card", self.w, self.h, self.head, self.s, { framed = o.framed, lit = self.lit, accent = acc })
        Render.Execute(self.view, list)
        self.leastW = Render.Least(list)
        local D = Style.SHELL.card.dots
        Render.Dots(self.view, Shell.CardDots(self.w, self.h, self.s), D.color, D.alpha, Layout.Px(D.period, self.s))
    end

    -- The left line takes the accent while a control inside holds the keys (:focus-within).
    function c:Light(on)
        if self.lit == (on or nil) then return end
        self.lit = on or nil
        self:Paint()
    end

    -- Puts the card away while none of its rows shows; the next Layout and Close draw it whole.
    function c:Away()
        self.h, self.drawn = nil, nil
        f:Hide()
        Render.HideView(self.view)
    end

    function c:Refresh()
        local moved = retitle()
        self:Paint()
        return moved
    end
    return c
end

-- The px a card keeps beside its rows at each side, at local scale s: left (its line and pad)
-- and right.
function Controls.CardInset(s)
    local pad = Layout.Px(Style.SHELL.card.pad, s)
    return 1 + pad, pad
end

-- == Page head (059-J .breadcrumb, .paneheading, .subhead) ==

-- Its parts' tops and its height, px at local scale s: the title's top, the summary's, the whole.
-- sizes: title and subtitle (px at scale 1).
local function headPx(s, sizes)
    local H = Style.SHELL.head
    local P = function(n) return Layout.Px(n, s) end
    local ty = P(Style.KIT.small) + P(H.crumb)
    local sy = ty + P(sizes.title) + P(H.title)
    return ty, sy, sy + P(sizes.subtitle) + P(H.bottom)
end
function Controls.PageHeadPx(s, sizes) return (select(3, headPx(s, sizes))) end

-- The top of a page: where it sits in the spine, its title and a line about it. The window places
-- the page's switch on the title's line.
function Controls.PageHead(parent)
    local f = CreateFrame("Frame", nil, parent)
    local c = { frame = f, kind = "pagehead" }
    c.crumb = Render.Text(f, "GameFontHighlightSmall", Style.SHELL.muted)
    c.title = Render.Text(f, "GameFontHighlightLarge", Style.SHELL.text)
    c.summary = Render.Text(f, "GameFontHighlightSmall", Style.SHELL.secondary)

    -- Lays it out w px wide at x, y. Returns its height;
    -- c.titleMid is the middle of the title's line.
    function c:Layout(x, y, w, s, sizes)
        local tp, ty, sy = Layout.Px(sizes.title, s), nil, nil
        ty, sy, self.h = headPx(s, sizes)
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, self.h)
        placeText(self, self.crumb, 0, 0, Layout.Px(Style.KIT.small, s))
        Render.Font(self.title, Media.HeadingKey(), tp, { shadow = Style.SHELL.titleShadow })
        self.title:ClearAllPoints()
        self.title:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -Geometry.Px(f, ty))
        placeText(self, self.summary, 0, sy, Layout.Px(sizes.subtitle, s))
        self.summary:SetWordWrap(false)
        self.summary:SetJustifyH("LEFT")
        self.summary:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        self.titleMid = ty + floor(tp / 2)
        return self.h
    end
    return c
end

-- == Button (059-J .button, .livecontrols button) ==

-- o: label, run(), kind ("plain", "primary" or "flat"), disabled(), selected() (a flat one drawn
-- picked), desc, reason(). A graded plate with its top right corner rounded, or, flat, an outlined
-- box; the rim takes the accent under the pointer.
function Controls.Button(parent, o)
    local c = base(parent, { disabled = o.disabled, desc = o.desc, reason = o.reason, run = o.run }, "button")
    c.kindOf = o.kind or "plain"
    c.text = Render.Text(c.frame, "GameFontHighlightSmall", Style.SHELL.text)
    c.text:SetText(o.label or "")
    c.hit = CreateFrame("Button", nil, c.frame)
    c.hit:SetAllPoints(c.frame)
    c.hit:SetScript("OnClick", function() if live(c) then o.run() end end)
    hoverable(c)

    -- A leaning plate with an ink line: gold for the primary action, an accent line inside while lit (a share, 0 to 1).
    function c:Plate(r, lit, acc)
        local C, B = Style.COMIC, Style.COMIC.button
        local W, H, line = r.w, r.h, Layout.Px(B.line, self.s)
        local lean, host = H * B.lean, self.view.layer
        if not self.cell then
            self.cell = Render.Cell(host, "ARTWORK", 0)
            self.ring = Render.Ink(host, "ARTWORK", 2)
            self.cell.box:SetAllPoints(self.frame)
        end
        local main = self.kindOf == "primary"
        Render.CellPaint(self.cell, W, H, lean, "plate", { color = main and Style.Toward(C.gold, B.mainLit, lit) or Style.Toward(B.fill, B.lit, lit), alpha = 1 },
            { color = C.ink, alpha = 1, size = line })
        Render.InkPaint(self.ring, self.cell.box, W, H, { { lean, 0 }, { W, 0 }, { W - lean, H }, { 0, H } }, -line - Layout.Px(2, self.s), -line,
            acc, main and 0 or lit)
    end

    -- The width it takes whole at local scale s.
    function c:Need(s)
        self.s = s
        Render.Font(self.text, self.font, k(self, "text"))
        return textPx(self.text, self.frame) + 2 * Layout.Px(Style.SHELL.button.pad, s)
    end

    function c:Layout(x, y, w, s, h)
        self.s = s
        local f = self.frame
        h = h or Layout.Px(Style.SHELL.button.height, s)
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, h)
        Render.Font(self.text, self.font, k(self, self.kindOf == "flat" and "small" or "text"))
        self.text:ClearAllPoints()
        self.text:SetPoint("CENTER", f, "CENTER", 0, 0)
        self.rect = { x = 0, y = 0, w = w, h = h }
        self:Refresh()
        return h
    end

    function c:Refresh()
        local r = self.rect
        if not r then return end
        local on, acc = live(self), Style.Accent()
        local picked = o.selected ~= nil and o.selected() == true
        local lit = picked and 1 or on and self.light or 0
        local key = table.concat({ r.w, r.h, self.s, lit, Style.ToHex(acc), Geometry.Px(self.frame, 1) }, ":")
        if self.drawn ~= key then
            self.drawn = key
            if self.kindOf == "flat" then Render.Execute(self.view, Shell.Button("c", r.w, r.h, self.s, self.kindOf, lit, acc))
            else self:Plate(r, lit, acc) end
        end
        local a = strength(self)
        self.view.layer:SetAlpha(a)
        local ink = picked and Style.AccentInk() or self.kindOf == "primary" and Style.COMIC.ink or Style.SHELL.text
        inkText(self.text, ink, a)
    end
    return c
end

-- == Scroll bar ==

-- A bar right of ScrollFrame scroll: a track and a thumb as long as the share of the page in view,
-- shown while the page is taller than its area. Dragging the thumb scrolls, and so does the wheel
-- over the page, the track or the thumb, by wheel() px a notch.
function Controls.ScrollBar(parent, scroll, wheel)
    local f = CreateFrame("Frame", nil, parent)
    local c = { frame = f, kind = "scrollbar" }
    c.track = Render.Solid(f, "BACKGROUND", 0)
    c.track:SetAllPoints(f)
    c.thumb = CreateFrame("Button", nil, f)
    c.fill = Render.Solid(c.thumb, "ARTWORK", 0)
    c.fill:SetAllPoints(c.thumb)

    local function most()
        local child = scroll:GetScrollChild()
        return child and max(0, child:GetHeight() - scroll:GetHeight()) or 0
    end
    local function paint()
        local S = Style.SHELL.scroll
        Render.Paint(c.track, S.track, 1)
        Render.Paint(c.fill, Style.Toward(S.thumb, Style.Accent(), c.light or 0), 1)
    end
    local function relight()
        ns.Passage.Light(c, c.hover or c.grab ~= nil, function(_, share)
            c.light = share
            paint()
        end)
    end
    local function pointer()
        local _, y = GetCursorPosition()
        return y / f:GetEffectiveScale()
    end
    local function release()
        c.grab = nil
        c.thumb:SetScript("OnUpdate", nil)
        relight()
    end
    local function drag()
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return release() end
        local travel = f:GetHeight() - c.thumb:GetHeight()
        if travel <= 0 then return end
        Controls.ClosePopup()
        scroll:SetVerticalScroll(max(0, min(most(), c.grab.at + (c.grab.y - pointer()) / travel * most())))
        c:Refresh()
    end
    local function onWheel(_, d)
        Controls.ClosePopup()
        scroll:SetVerticalScroll(max(0, min(most(), scroll:GetVerticalScroll() - d * Geometry.Px(scroll, wheel()))))
        c:Refresh()
    end
    for _, on in ipairs({ scroll, f, c.thumb }) do
        on:EnableMouseWheel(true)
        on:SetScript("OnMouseWheel", onWheel)
    end
    scroll:SetScript("OnVerticalScroll", function() c:Refresh() end)
    c.thumb:SetScript("OnMouseDown", function(_, button)
        if button and button ~= "LeftButton" then return end
        c.grab = { y = pointer(), at = scroll:GetVerticalScroll() }
        c.thumb:SetScript("OnUpdate", drag)
        relight()
    end)
    c.thumb:SetScript("OnMouseUp", release)
    c.thumb:SetScript("OnHide", release)
    c.thumb:SetScript("OnEnter", function() Controls.ClearForeignTip(c.thumb); c.hover = true; relight() end)
    c.thumb:SetScript("OnLeave", function() c.hover = nil; relight() end)

    -- Hangs it gap px right of the scroll area, as tall as that is.
    function c:Layout(gap, s)
        self.s = s
        local key = gap .. ":" .. s .. ":" .. Geometry.Px(f, 1)
        if self.at ~= key then
            self.at = key
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", scroll, "TOPRIGHT", Geometry.Px(f, gap), 0)
            f:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", Geometry.Px(f, gap), 0)
            f:SetWidth(Geometry.Px(f, Layout.Px(Style.SHELL.scroll.width, s)))
            paint()
        end
        self:Refresh()
    end

    -- The thumb at the scroll as it is now. A page that now ends higher is scrolled back to its end.
    function c:Refresh()
        if not self.s then return end
        local range, view = most(), scroll:GetHeight()
        if scroll:GetVerticalScroll() > range then scroll:SetVerticalScroll(range) end
        ns.Passage.Frame(f, range > 0.5)
        if range <= 0.5 then return end
        local h = max(Geometry.Px(f, Layout.Px(Style.SHELL.scroll.least, self.s)), view * view / (view + range))
        local y = (view - h) * min(1, scroll:GetVerticalScroll() / range)
        c.thumb:ClearAllPoints()
        c.thumb:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
        c.thumb:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, -y - h)
    end
    return c
end

-- == Color ==

local function secret(v)
    local test = rawget(_G, "issecretvalue")
    return test ~= nil and test(v) == true
end

-- How close two channels are to count as one color: Daylight UI's picker's own test, so a
-- color it does not pass on (its Cancel back to a start this close) is never one this tells
-- apart (DaylightUI/Options/Widgets.lua sameColor).
Controls.SAME_COLOR = 1e-4

-- Whether colors a and b hold the same three plain channels.
local function sameColor(a, b)
    if type(a) ~= "table" or type(b) ~= "table" or secret(a) or secret(b) then return false end
    for i = 1, 3 do
        local x, y = a[i], b[i]
        if type(x) ~= "number" or type(y) ~= "number" or secret(x) or secret(y)
            or math.abs(x - y) > Controls.SAME_COLOR then
            return false
        end
    end
    return true
end

-- Opens the color picker on color control c (o.get, o.set, o.keep). Each pick is stored as it is made; the
-- picker coming back to the color it opened on (Cancel) runs the gesture's undo.
local function pickColor(c)
    if not live(c) then return end
    local start = c.o.get()
    local g = gestureBegin(c)
    local opened = ns.Daylight.OpenColorPicker(start, function(col)
        if g.ended then return end
        if sameColor(col, start) then
            gestureRevert(c, g)
            return c:Refresh()
        end
        gestureSet(c, g, { col[1], col[2], col[3] })
    end, function()
        gestureEnd(c, g)
        c:Refresh()
    end)
    if not opened then gestureEnd(c, g) end
end

-- == Slider: Fuse ==

-- The ember's hover growth: 150 ms on CSS ease (059-J .ember transition: transform 150ms).
local FUSE_HOVER = { ms = 150, ease = Construct.CssEase, any = true }
Controls.FUSE_HOVER = FUSE_HOVER

-- o: label, min, max, step, get(), set(v), format(v), keep(), hold(), motionOn(). 059-J's Fuse
-- (.slider, .track, .ash, .lit, .ember): a track inset from each side, an ash of dashes in the
-- edge color, a lit line in the accent up to the value and a round ember with a light core and a
-- glow. The ember grows 1.18 times over 150 ms under the pointer and turns hot while held. Then
-- the Engraved entry (.engraved.number): the number right-aligned over a 1 px edge rule, the
-- rule lit under the pointer, 2 px lit and the number white while typed. A value set by a key,
-- the entry or a reset glides there (Controls.MOTION); a drag draws where it is held. A key move
-- draws a 1 px focus line around the track (.slider:has(input:focus-visible) .track).
--
-- A drag holds its value in c.drag and stores each changed value as it draws it (D15), so the
-- live frame and the Settings Preview follow the pointer. Release, the button found up or the
-- slider hiding ends it (gestureEnd). Left and Down step down, Right and Up step up, Home and End
-- go to the ends, each through Controls.Set (clamped and rounded as a drag or the entry is).
--
-- o.tint { get() -> { r, g, b }, set, keep }: a color square before the track, for a layer whose color
-- and opacity are one control. A click opens the color picker (pickColor).
function Controls.Slider(parent, o)
    local c = base(parent, o, "slider")
    withMotion(c)
    c.colors = { fuseEdge = Style.FUSE.edge, fuseText = Style.FUSE.text }
    c.drawn.grow = 0
    withUnit(c)
    c.label:SetText(shownLabel(c))
    local L = c.frame:GetFrameLevel()

    -- The ash: dashes placed once on their own frame (Render.Ash); a new width shows or hides the
    -- last few.

    c.ashFrame = CreateFrame("Frame", nil, c.frame)
    c.ashFrame:SetFrameLevel(L)
    Render.Raise(c.view, nil, L + 1)
    -- The ember: its glow, disc and core on a frame of their own, so a move is one anchor.

    c.ember = CreateFrame("Frame", nil, c.frame)
    c.ember:SetFrameLevel(L + 2)
    c.emberView = Render.NewView(c.ember, { id = "c", level = L + 2 })
    c.field = numberBox(c)
    c.field:SetJustifyH("RIGHT")
    c.hit = CreateFrame("Button", nil, c.frame)
    local tint                                      -- the color square's gestures (o.tint)
    if o.tint then
        local t = { kind = "swatch", o = o.tint, frame = c.frame, hit = CreateFrame("Button", nil, c.frame) }
        function t:Refresh() c:Refresh() end
        t.o.disabled, t.o.desc, t.o.reason = t.o.disabled or o.disabled, t.o.desc or o.desc, t.o.reason or o.reason
        t.hit:SetScript("OnClick", function() pickColor(t) end)
        hoverable(t)
        c.tint, tint = t, t
    end

    -- The snapped value under the pointer, or nil while the track has no size. The track's ends
    -- are the range's ends; between them the value rounds to the grid as typing does (clamp).
    local function fromCursor()
        local l = c.hit:GetLeft()
        local w = c.hit:GetWidth()
        if not (l and w and w > 0) then return end
        local x = GetCursorPosition() / c.hit:GetEffectiveScale()
        local frac = (x - l) / w
        if frac >= 1 then return clamp(c, o.max or 1) end
        if frac <= 0 then return clamp(c, o.min or 0) end
        return clamp(c, (o.min or 0) + frac * ((o.max or 1) - (o.min or 0)))
    end

    -- Ends the gesture once.
    local function release()
        c.hit:SetScript("OnUpdate", nil)
        local g = c.gesture
        if g == nil then return end
        c.gesture, c.drag = nil, nil
        if dragging == c then dragging = nil end
        gestureEnd(c, g)
        c:Refresh()
    end

    -- Each changed value is stored, then drawn.
    local function step()
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return release() end
        local v = fromCursor()
        if v == nil or v == c.drag then return end
        c.drag = v
        if not gestureSet(c, c.gesture, v) then c:Refresh() end
    end

    -- Only the left button drags; another button changes nothing and takes no keys. A press takes
    -- the drawing over at once, on the value it holds too: the ember turns hot and a running glide
    -- stops there.
    c.hit:SetScript("OnMouseDown", function(_, button)
        if button and button ~= "LeftButton" then return end
        if c.drag ~= nil or not live(c) then return end
        Controls.Focus(c)
        c.gesture = gestureBegin(c)
        dragging = c
        c.drag = clamp(c, o.get())
        step()
        if c.drag ~= nil then
            c:Refresh()
            c.hit:SetScript("OnUpdate", step)
        end
    end)
    c.hit:SetScript("OnMouseUp", function(_, button)
        if button and button ~= "LeftButton" then return end
        release()
    end)
    c.hit:SetScript("OnHide", release)
    c.hit:SetScript("OnEnter", function()
        Controls.ClearForeignTip(c.hit)
        c.hover = true
        glide(c, "grow", 1, false, FUSE_HOVER)
        c:Paint()
        reasonShow(c)
    end)
    c.hit:SetScript("OnLeave", function()
        c.hover = false
        glide(c, "grow", 0, false, FUSE_HOVER)
        c:Paint()
        reasonHide(c)
    end)
    c.field:SetScript("OnEnter", function() lightPart(c, c.field, true) end)
    c.field:SetScript("OnLeave", function() lightPart(c, c.field, false) end)

    -- The wheel scrolls the page, never the value (owner, 2026-12-08).

    c.hit:EnableMouseWheel(false)

    -- A step lands on the next value of the step grid from min, so a value between steps or a max
    -- off the grid steps to its neighbor on the grid. While a drag is held the drag owns the
    -- value: a key is used (it does not reach the game) and changes nothing.
    function c:Key(key)
        if self.drag ~= nil then
            return key == "LEFT" or key == "RIGHT" or key == "UP" or key == "DOWN" or key == "HOME" or key == "END"
        end
        local v, by, from = o.get(), o.step or 1, o.min or 0
        if type(v) ~= "number" then v = from end
        local at = (v - from) / by
        local to
        if key == "LEFT" or key == "DOWN" then to = from + (math.ceil(at - 1e-9) - 1) * by
        elseif key == "RIGHT" or key == "UP" then to = from + (floor(at + 1e-9) + 1) * by
        elseif key == "HOME" then to = o.min
        elseif key == "END" then to = o.max end
        if to == nil then return false end
        Controls.Set(self, to)
        return true
    end

    function c:Layout(x, y, w, s)
        self.s, self.w = s, w
        local f = self.frame
        local tp, cp = k(self, "text"), k(self, "control")
        local fx, fw, ty = field(self, w, tp)
        local h = ty + cp
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, h)
        self.h = h
        placeLabel(self, w, tp, cp)
        if tint then
            local side = round(cp * 1.5)
            tint.rect = { x = fx, y = ty, w = side, h = cp }
            tint.hit:ClearAllPoints()
            Geometry.At(tint.hit, f, fx, ty, side, cp)
            fx, fw = fx + side + k(self, "gap"), max(1, fw - side - k(self, "gap"))
        end
        local inset, ash = k(self, "trackInset"), k(self, "ash")
        local ew = min(k(self, "entry"), floor(fw * 0.4))
        local room = unitRoom(self)
        local tw = max(1, fw - room - ew - k(self, "entryGap") - 2 * inset)
        self.entryRect = { x = fx + fw - room - ew, y = ty, w = ew, h = cp }
        self.track = { x = fx + inset, y = ty + floor((cp - ash) / 2), w = tw, mid = ty + floor(cp / 2),
            box = min(cp, k(self, "trackBox")) }
        self.field:ClearAllPoints()
        Geometry.At(self.field, f, self.entryRect.x, ty, ew, cp)
        placeUnit(self, self.field)
        Render.Font(self.field, self.font, k(self, "entryText"))
        self.hit:ClearAllPoints()
        Geometry.At(self.hit, f, self.track.x, ty, tw, cp)
        self.ashFrame:ClearAllPoints()
        Geometry.At(self.ashFrame, f, self.track.x, self.track.y, tw, ash)
        Render.Ash(self.ashFrame, Style.FUSE.edge, tw, ash, k(self, "ashOn"), k(self, "ashPeriod"))
        self.art = nil
        self:Refresh()
        return h
    end

    function c:Refresh()
        if not self.track then return end
        readAccent(self)
        local v = clamp(self, self.drag or o.get())
        local span = (o.max or 1) - (o.min or 0)
        local frac = span == 0 and 0 or (v - (o.min or 0)) / span
        glide(self, "frac", frac, self.drag ~= nil)
        self.on, self.a = live(self), strength(self)
        if not self.field:HasFocus() then showText(self.field, fmt(self, exact(self, self.drag or o.get()))) end
        self.field:EnableMouse(self.on)
        if tint then
            local col = o.tint.get()
            if not sameColor3(col, self.colors.tint) then self.colors.tint, self.ctx = col, nil end
        end
        self:Paint()
        relabel(self, self.a)
        dimUnit(self, self.a)
    end

    -- The ember (glow, disc, core) is drawn once per size, color and state; each frame moves it
    -- and draws the lit line, the entry's rule and the focus line.
    function c:Paint()
        local t = self.track
        if not t then return end
        local on, a = self.on, self.a
        local hot = self.drag ~= nil
        local em, core, gs = Art.EmberPx(self.s, self.drawn.grow or 0, hot)
        local art = (hot and 1 or 0) + a / 2 + em * 4 + core * 100 + gs * 10000
        if self.art ~= art then
            self.ashFrame:SetAlpha(a)
            self.art, self.glowSize = art, gs
            local fill = hot and "hot" or "accent"
            local ctx = Style.PanelContext({ hot = Style.FUSE.hot, fuseText = Style.FUSE.text }, self.accent)
            Art.Ember(ctx, em, core, gs, { glow = fill, glowA = (hot and Style.FUSE.hotGlow or Style.FUSE.glow) * a,
                fill = fill, fillA = a, core = "fuseText", coreA = a })
            Render.Execute(self.emberView, ctx)
            self.emberX = nil
        end
        local gs = self.glowSize
        local half = floor(gs / 2)
        local cx = t.x + round(t.w * (self.drawn.frac or 0))
        if self.emberX ~= cx or self.emberT ~= t then
            self.emberX, self.emberT = cx, t
            Geometry.At(self.ember, self.frame, cx - half, t.mid - half, gs, gs)
        end
        local r = self.entryRect
        local typing = self.field:HasFocus()
        local rule = typing and 2 or 1
        local ink = typing and Style.FUSE.typed or Style.FUSE.text
        if self.ink ~= ink or self.inkA ~= a then
            self.ink, self.inkA = ink, a
            inkText(self.field, ink, a)
        end
        local list = {
            item("lit", t.x, t.y, max(0, cx - t.x), k(self, "ash"), "accent", a, "ARTWORK", 0),
        }
        Art.Rule(list, "rule", r, rule, toward("fuseEdge", "accent", on and (typing and 1 or self.field.light) or 0), a)
        if tint then
            local q = tint.rect
            list[3] = item("tint", q.x, q.y, q.w, q.h, "tint", a, "ARTWORK", 0)
            local lit = on and tint.light or 0
            if lit > 0 then outline(list, "tintEdge", q.x, q.y, q.w, 1, "accent", lit, q.h) end
        end
        if focused == self and self.keyShown then
            local p, lw = k(self, "fuseFocus"), k(self, "focus")
            local x, y = t.x - p - lw, t.mid - floor(t.box / 2) - p - lw
            local w, h = t.w + 2 * (p + lw), t.box + 2 * (p + lw)
            list[#list + 1] = item("focusT", x, y, w, lw, "fuseText", 1, "OVERLAY", 0)
            list[#list + 1] = item("focusB", x, y + h - lw, w, lw, "fuseText", 1, "OVERLAY", 0)
            list[#list + 1] = item("focusL", x, y, lw, h, "fuseText", 1, "OVERLAY", 0)
            list[#list + 1] = item("focusR", x + w - lw, y, lw, h, "fuseText", 1, "OVERLAY", 0)
        end
        drawLit(self, list)
    end
    return c
end

-- == Check: the elastic switch ==

-- o: label, get(), set(bool), motionOn(). 059-J's switch: the label at the left, a square seal
-- at the right end whose core grows in when on and out when off (Controls.MOTION), and "On" or
-- "Off" beside it. A click, Space or Enter toggles it. A bare one (c.bare, set before its layout)
-- draws no label, as the header's.
Controls.SWITCH = { on = "On", off = "Off" }

function Controls.Check(parent, o)
    local c = base(parent, o, "check")
    withMotion(c)
    c.label:SetText(labelOf(o))
    c.state = Render.Text(c.frame, "GameFontHighlightSmall", Style.SHELL.muted)
    c.hit = CreateFrame("Button", nil, c.frame)
    c.hit:SetScript("OnClick", function()
        if not live(c) then return end
        Controls.Focus(c)
        Controls.Set(c, not o.get())
    end)
    hoverable(c)
    function c:Key(key)
        if key ~= "SPACE" and key ~= "ENTER" then return false end
        Controls.Set(self, not o.get())
        return true
    end
    function c:Layout(x, y, w, s)
        self.s, self.w = s, w
        local f = self.frame
        local cp, gap, b = k(self, "control"), k(self, "gap"), k(self, "check")
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, cp)
        local sp = k(self, "small")
        Render.Font(self.state, self.font, sp)
        -- The wider of On and Off, measured once per font and size.
        local measured = tostring(self.font) .. ":" .. sp .. ":" .. Geometry.Px(f, 1)
        if self.stateFor ~= measured then
            local widest = 0
            for _, word in ipairs({ Controls.SWITCH.on, Controls.SWITCH.off }) do
                self.state:SetText(word)
                widest = max(widest, textPx(self.state, f))
            end
            self.stateFor, self.stateW = measured, widest
        end
        local widest = self.stateW
        -- The width it needs whole: its label (none when bare), the mark's room, the state and the switch.
        self.label:SetShown(not self.bare)
        self.need = (self.bare and 0 or textPx(self.label, f)) + (self.mark and Layout.Px(Controls.RESET.w + 4, s) or 0)
            + (self.bare and 0 or gap) + widest + floor(gap / 2) + b
        self.state:ClearAllPoints()
        -- In a row the switch, then its word; a bare one ends on the switch.
        local half = floor(gap / 2)
        if self.bare then
            self.box = { x = w - b, y = floor((cp - b) / 2), w = b }
            self.state:SetPoint("RIGHT", f, "TOPLEFT", Geometry.Px(f, w - b - half), -Geometry.Px(f, cp / 2))
        else
            self.box = { x = w - widest - half - b, y = floor((cp - b) / 2), w = b }
            self.state:SetPoint("LEFT", f, "TOPLEFT", Geometry.Px(f, w - widest), -Geometry.Px(f, cp / 2))
        end
        local room = max(1, w - b - floor(gap / 2) - widest - gap)
        placeText(self, self.label, 0, round((cp - k(self, "text")) / 2), k(self, "text"), Style.SHELL.text)
        self.label:SetWordWrap(false)
        self.label:SetWidth(Geometry.Px(f, max(1, room - (self.mark and Layout.Px(Controls.RESET.w + 4, s) or 0))))
        self.hit:ClearAllPoints()
        self.hit:SetAllPoints(f)
        placeMark(self, room, 0, cp, 0)
        self:Refresh()
        return cp
    end
    function c:Refresh()
        if not self.box then return end
        readAccent(self)
        self.on, self.a = live(self), strength(self)
        local v = o.get() and true or false
        self.value = v
        self.state:SetText(v and Controls.SWITCH.on or Controls.SWITCH.off)
        inkText(self.state, Style.SHELL.muted, self.a)
        glide(self, "core", v and 1 or 0)
        self:Paint()
        relabel(self, self.a)
    end
    function c:Paint()
        local b = self.box
        if not b then return end
        local a = self.a
        local rim = toward("dim", "accent", self.value and 1 or self.on and self.light or 0)
        local list = {}
        Art.Switch(list, b, k(self, "switchEdge"), k(self, "checkInner"), self.drawn.core or 0,
            { rim = rim, rimA = a, core = "accent", coreA = a })
        focusRing(self, list, { x = b.x, y = b.y, w = b.w, h = b.w })
        drawLit(self, list)
    end
    return c
end

-- == Dropdown: Hinge ==

-- o: label, choices() -> { { value, text, textureFile, fontKey } }, get(), set(v), motionOn(). A
-- texture choice shows its texture behind the name, a font choice its name in that font, in the
-- list and in the field. o.boxed outlines the field (059-J's Scene and Class). 059-J's Hinge: a field with only its bottom rule, lit on hover and while
-- the list is open, the value and an accent chevron that turns up while open. The list unfolds
-- from the field's foot (Controls.MOTION); each row carries a seal (a texture none), the picked one a 2 px accent
-- bar and its seal's core. Down, Up, Enter or Space opens it; in the list Up and Down move
-- (wrapping), Home and End jump, Enter or Space picks and Escape closes it, the keys back on the
-- field.
local popup
Controls.LIST_ROWS = 12   -- rows a dropdown list shows before it scrolls

local letGo
local function closePopup()
    if not popup then return end
    letGo()
    ns.Passage.Frame(popup, false)
end

-- What hears the list open and close and the keys change hands (Controls.WatchPopup).
local popupWatchers = {}
popupChanged = function()
    for _, fn in ipairs(popupWatchers) do ns.Daylight.Run(fn) end
end

-- fn() runs each time a dropdown's list opens or closes, or a control takes or lets go the keys.
function Controls.WatchPopup(fn) popupWatchers[#popupWatchers + 1] = fn end

-- The one of choices that value stands for and its place, or nil. A pick saved under an old SharedMedia name of
-- PinnoUI's stands for the file's entry (Media.Listed).
local function chosen(choices, value)
    for i, ch in ipairs(choices) do if ch[1] == value then return i, ch end end
    local key, shared = Media.Listed(value)
    if not key then return nil end
    for i, ch in ipairs(choices) do if ch[1] == key or ch[1] == shared then return i, ch end end
end

-- A choice's name, outlined where its texture lies behind it.
local OUTLINED = { outline = "OUTLINE" }
local OFF_NAME = 0.7   -- a disabled field's name over its faded texture
local function nameFont(fs, font, px, texture)
    Render.Font(fs, font, px, texture and OUTLINED or nil)
end

-- The list's lit row: the one under the mouse or moved to by a key (a choice's index).
local function litSlot(slot) return popup.lit ~= nil and popup.lit == popup.offset + slot end

-- Whether the list is open. One that fades out belongs to nobody.
local function isOpen() return popup ~= nil and popup.owner ~= nil end

-- Draws the open list: the rows from its scroll offset, the picked and lit ones marked, each
-- texture choice with its texture behind the name.
local function drawPopup()
    local c = popup.owner
    if not c then return end
    local choices, cp, tp = popup.choices, k(c, "control"), k(c, "text")
    local w, n = popup.w, popup.rows
    local gap, marks = k(c, "gap"), { seal = k(c, "seal"), core = k(c, "sealCore"), bar = 2 }
    local ink = { mark = "accent", markA = 1, rest = "dim", restA = 1 }
    local current = chosen(choices, c.o.get())
    local accent = Style.Accent()
    local list = {}
    for slot = 1, n do
        local i = popup.offset + slot
        local ch = choices[i]
        local b = popup.buttons[slot]
        local y = (slot - 1) * cp
        local picked = i == current
        local tint = toward(picked and "picked" or "field", "hover", b.light or 0)
        list[#list + 1] = item("row" .. slot, 0, y, w, cp, tint, 1, "BACKGROUND", 0)
        if ch[3] then
            local pv = item("pv" .. slot, 2, y + 2, w - 4, cp - 4, "accent", 0.85, "BACKGROUND", 1)
            pv.file = ch[3]
            list[#list + 1] = pv
        end
        if not popup.textured then Art.RowMarks(list, slot, gap, y, cp, marks, picked, ink) end
        -- A font choice draws its name in that font (choice[4], a font key).
        nameFont(b.text, ch[4] or c.font, tp, ch[3])
        b.text:SetText(ch[2])
        Render.TextColor(b.text, Style.Toward(Style.PANEL.dim, Style.PANEL.text, picked and 1 or b.light or 0))
        b.choice = ch
    end
    if #choices > n then
        local barH = math.max(k(c, "gap"), round(n * cp * n / #choices))
        local barY = round((n * cp - barH) * popup.offset / (#choices - n))
        list[#list + 1] = item("thumb", w - 2, barY, 2, barH, "step", 0.6, "ARTWORK", 1)
    end
    list[#list + 1] = item("lineB", 0, n * cp - 1, w, 1, "line", 1, "ARTWORK", 3)
    list[#list + 1] = item("lineL", 0, 0, 1, n * cp, "line", 1, "ARTWORK", 3)
    list[#list + 1] = item("lineR", w - 1, 0, 1, n * cp, "line", 1, "ARTWORK", 3)
    -- A settings field's list takes the shell's colors; a menu keeps the panel's.
    local tints = { accent = accent }
    if c.kind ~= "menu" then
        for name, color in pairs(COOL) do tints[name] = color end
    end
    tints.picked = Style.Mix(tints.field or Style.PANEL.field, accent, 0.09)
    Render.Execute(popup.view, inContext(list, tints))
end

local function relitSlot(b, share)
    b.light = share
    drawPopup()
end

-- Draws the list with its light on the way to the lit row. now: there at once.
local function lightPopup(now)
    drawPopup()
    for slot = 1, popup.rows do ns.Passage.Light(popup.buttons[slot], litSlot(slot), relitSlot, now) end
end

-- Closes the list on a click anywhere but the list and its own field.
local outside = CreateFrame("Frame")
outside:SetScript("OnEvent", function()
    if not isOpen() then return end
    local c = popup.owner
    if popup:IsMouseOver() or (c and c.hit:IsMouseOver()) then return end
    closePopup()
end)

-- Takes the list from its field, which draws itself closed; the picture may still be fading.
letGo = function()
    local owner = popup.owner
    if not owner then return end
    popup.owner, popup.lit, popup.unfold = nil, nil, nil
    outside:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    if owner.Refresh then owner:Refresh() end
    popupChanged()
end

-- The list's height in px as unfolded so far.
local function unfolded(t) return popup.full * (0.55 + 0.45 * t) end

local function openPopup(c, lit)
    if not popup then
        -- Built whole before any call that may fail: its view, rows and scripts first, the clip
        -- (the unfold's) last and guarded, so a refusal there costs the clip alone.
        popup = CreateFrame("Frame", "PinnoUIDropdownList", UIParent)
        popup.view = Render.NewView(popup, { id = "c", level = popup:GetFrameLevel() })
        popup.buttons = {}
        popup:SetFrameStrata("FULLSCREEN_DIALOG")
        popup:EnableMouse(true)
        popup:EnableMouseWheel(true)
        -- A list hidden with its parent (UIParent hidden) closes for good, so it never comes
        -- back without its owner, its outside click and its Escape.
        popup:SetScript("OnHide", function(self)
            if self:IsShown() then self:Hide() end
            letGo()
        end)
        -- The field or header that opened it hidden (its window closed, its page changed): the
        -- list closes. While it unfolds it grows from 55% of its height and fades in.
        popup:SetScript("OnUpdate", function(self, elapsed)
            local c = self.owner
            if c and not (c.frame and c.frame:IsVisible()) then return closePopup() end
            if not self.unfold then return end
            self.unfold = self.unfold + (elapsed or 0) * 1000
            if not (c and moving(c)) or self.unfold >= Controls.MOTION.ms then
                self.unfold = nil
                self:SetHeight(Geometry.Px(self, self.full))
                self:SetAlpha(1)
                return
            end
            local t = Controls.Ease(self.unfold / Controls.MOTION.ms)
            self:SetHeight(Geometry.Px(self, unfolded(t)))
            self:SetAlpha(t)
        end)
        -- The wheel scrolls the rows under a still pointer: the lit row is the one under it now.
        popup:SetScript("OnMouseWheel", function(self, d)
            local most = #self.choices - self.rows
            self.offset = math.max(0, math.min(most, self.offset - d))
            for slot = 1, self.rows do
                local b = self.buttons[slot]
                if b and b:IsShown() and b:IsMouseOver() then self.lit = self.offset + slot end
            end
            lightPopup()
        end)
        ns.Daylight.Run(popup.SetClipsChildren, popup, true)
    end
    -- The list its field closes and opens again is back before it is gone.
    local back = popup:IsShown() and not isOpen() and popup.last == c.frame
    popup.last = c.frame
    if not back then ns.Passage.End(popup) end
    local choices = c.o.choices()
    local f = c.frame
    local cp = k(c, "control")
    local w = c.fieldRect.w
    local n = math.min(#choices, Controls.LIST_ROWS)
    popup:SetScale(f:GetEffectiveScale() / UIParent:GetEffectiveScale())
    -- A list of textures has no marks: its rows are the textures, the picked one's name in the light ink.
    popup.textured = choices[1] ~= nil and choices[1][3] ~= nil
    local pad = k(c, "gap")
    local textX = popup.textured and pad or pad + k(c, "seal") + k(c, "sealGap")
    -- A menu (Controls.Menu) widens to its longest label; a dropdown's list keeps its field's
    -- width. A label still too long is cut with "..." inside its row.
    if c.kind == "menu" then
        if not popup.measure then popup.measure = Render.Text(popup, "GameFontHighlightSmall", Style.PANEL.text) end
        local m = popup.measure
        local widest = 0
        for _, ch in ipairs(choices) do
            Render.Font(m, ch[4] or c.font, k(c, "text"))
            m:SetText(ch[2])
            widest = max(widest, textPx(m, popup) + 1)
        end
        m:SetText("")
        w = max(w, textX + widest + pad)
    end
    popup.owner, popup.choices, popup.rows, popup.w = c, choices, n, w
    -- Opens scrolled to the picked choice; a key opens it lit there.
    popup.offset, popup.lit = 0, nil
    local current = chosen(choices, c.o.get())
    if current then
        popup.offset = math.max(0, math.min(#choices - n, current - math.ceil(n / 2)))
        if lit then popup.lit = current end
    end
    if lit and not popup.lit and #choices > 0 then popup.lit = 1 end
    popup:ClearAllPoints()
    popup:SetPoint("TOPLEFT", f, "TOPLEFT", Geometry.Px(f, c.fieldRect.x), -Geometry.Px(f, c.fieldRect.y + cp))
    popup:SetFrameStrata(c.kind == "menu" and "DIALOG" or "FULLSCREEN_DIALOG")
    popup.full = cp * n
    popup:SetSize(Geometry.Px(popup, w), Geometry.Px(popup, cp * n))
    for slot = 1, n do
        local b = popup.buttons[slot]
        if not b then
            b = CreateFrame("Button", nil, popup)
            b:SetFrameLevel(popup:GetFrameLevel() + 2)
            b.text = Render.Text(b, "GameFontHighlightSmall", Style.PANEL.text)
            b:SetScript("OnEnter", function() Controls.ClearForeignTip(b); popup.lit = popup.offset + slot; lightPopup() end)
            b:SetScript("OnLeave", function() popup.lit = nil; lightPopup() end)
            b:SetScript("OnClick", function(self)
                local owner, ch = popup.owner, self.choice
                if not owner then return end
                closePopup()
                if owner and ch then Controls.Set(owner, ch[1]) end
            end)
            popup.buttons[slot] = b
        end
        b:ClearAllPoints()
        Geometry.At(b, popup, 0, (slot - 1) * cp, w, cp)
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", b, "LEFT", Geometry.Px(popup, textX), 0)
        b.text:SetJustifyH("LEFT")
        b.text:SetWordWrap(false)
        b.text:SetWidth(Geometry.Px(popup, max(1, w - textX - pad)))
        b:Show()
    end
    for slot = n + 1, #popup.buttons do popup.buttons[slot]:Hide() end
    if moving(c) and n > 0 and not back then
        popup.unfold = 0
        popup:SetHeight(Geometry.Px(popup, unfolded(0)))
        popup:SetAlpha(0)
    else
        popup.unfold = nil
        popup:SetAlpha(1)
    end
    lightPopup(true)
    if back then ns.Passage.Frame(popup, true) else popup:Show() end
    outside:RegisterEvent("GLOBAL_MOUSE_DOWN")
    if c.Refresh then c:Refresh() end
    popupChanged()
end
Controls.ClosePopup = closePopup

-- Whether a dropdown's list is open (the spine's Escape closes it first).
function Controls.PopupShown() return isOpen() end

-- Whether the open list belongs to root: its field or menu anchor is root or inside it. A list
-- opened elsewhere (a chat tab's, a meter header's) does not.
function Controls.PopupIn(root)
    local c = isOpen() and popup.owner
    return c and c.frame and within(c.frame, root) or false
end

-- Moves the open list's lit row to i (wrapping past either end), scrolled into view.
local function litTo(i)
    local n = #popup.choices
    i = ((i - 1) % n) + 1
    popup.lit = i
    if i <= popup.offset then popup.offset = i - 1 end
    if i > popup.offset + popup.rows then popup.offset = i - popup.rows end
    lightPopup()
end

-- A key while the list is open. Escape closes it and hands the keys back to its field; Up, Down,
-- Home and End move the lit row; Enter and Space pick it. True when used.
local function popupKey(key)
    local owner = popup and popup.owner
    local field = owner and owner.kind ~= "menu" and owner or nil
    if key == "ESCAPE" then
        Controls.ClosePopup()
        if field then
            Controls.Focus(field)
            field.keyShown = true
            field:Refresh()
        end
        return true
    end
    local n = owner and #popup.choices or 0
    if n == 0 then return false end
    local at = popup.lit
    if not at and owner then at = chosen(popup.choices, owner.o.get()) end
    if key == "DOWN" then litTo(at and at + 1 or 1)
    elseif key == "UP" then litTo(at and at - 1 or n)
    elseif key == "HOME" then litTo(1)
    elseif key == "END" then litTo(n)
    elseif key == "ENTER" or key == "SPACE" then
        local ch = at and popup.choices[at]
        Controls.ClosePopup()
        if owner and ch then Controls.Set(owner, ch[1]) end
        if field then
            Controls.Focus(field)
            field.keyShown = true
            field:Refresh()
        end
    else
        return false
    end
    return true
end

-- A key for the open list, else for the control holding the keys. True when used; any other key
-- is the game's. With root, a list open outside root (Controls.PopupIn) takes no key here.
function Controls.Key(key, root)
    if Controls.PopupShown() then
        if root and not Controls.PopupIn(root) then return false end
        return popupKey(key)
    end
    local c = Controls.Focused()
    if not (c and c.Key) then return false end
    local used = c:Key(key)
    if used and focused == c then
        c.keyShown = true
        c:Refresh()
    end
    return used == true
end

-- A menu in the dropdown list's look, opened from a frame that is not a dropdown (a panel's
-- header). o: choices() -> { { value, text } }, get() (the lit value, or nil), set(v), w, x, y
-- (px: the list's width and its top left from anchor's top left), s (local scale), font, hit
-- (the button that opened it; a click on it again closes the list). Returns the open list's
-- owner, or nil when that click closed it.
function Controls.Menu(anchor, o)
    local hit = o.hit or anchor
    if isOpen() and popup.owner.kind == "menu" and popup.owner.hit == hit then
        closePopup()
        return nil
    end
    local s = o.s or 1
    local c = { kind = "menu", o = o, frame = anchor, hit = hit, s = s, font = o.font }
    c.fieldRect = { x = o.x or 0, y = (o.y or 0) - Layout.Px(Style.KIT.control, s), w = o.w }
    function c:Refresh() end
    if not o.get then o.get = function() return nil end end
    openPopup(c)
    return c
end

function Controls.Dropdown(parent, o)
    local c = base(parent, o, "dropdown")
    c.label:SetText(labelOf(o))
    local ink = o.boxed and Style.SHELL.text or Style.SHELL.secondary
    c.value = Render.Text(c.frame, "GameFontHighlightSmall", ink)
    c.hit = CreateFrame("Button", nil, c.frame)
    c.hit:SetScript("OnClick", function()
        if not live(c) then return end
        Controls.Focus(c)
        if isOpen() and popup.owner == c then closePopup() else openPopup(c) end
    end)
    hoverable(c)
    -- A cut value's whole text goes in the game tooltip under the control's own line, if any.
    local enter, leave = c.hit:GetScript("OnEnter"), c.hit:GetScript("OnLeave")
    c.hit:SetScript("OnEnter", function(...)
        enter(...)
        local tip = rawget(_G, "GameTooltip")
        if not (tip and c.cut) then return end
        if tip:IsShown() and tip:GetOwner() == c.hit then
            tip:AddLine(c.cut, 1, 1, 1, true)
        else
            tip:SetOwner(c.hit, "ANCHOR_TOP")
            tip:SetText(c.cut, nil, nil, nil, nil, true)
        end
        tip:Show()
    end)
    c.hit:SetScript("OnLeave", function(...)
        leave(...)
        local tip = rawget(_G, "GameTooltip")
        if c.cut and tip and tip:GetOwner() == c.hit then tip:Hide() end
    end)
    -- Down, Up, Home, End, Enter or Space opens the list lit on the picked row (059-J's keydown
    -- opens a closed Hinge on the arrows, Home and End).
    local OPENS = { DOWN = true, UP = true, HOME = true, END = true, ENTER = true, SPACE = true }
    function c:Key(key)
        if not OPENS[key] then return false end
        openPopup(self, true)
        return true
    end
    function c:Layout(x, y, w, s)
        self.s = s
        local f = self.frame
        local tp, cp = k(self, "text"), k(self, "control")
        bareTop(self, tp)
        local fx, fw, fy = field(self, w, tp)
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, fy + cp)
        placeLabel(self, w, tp, cp)
        self.fieldRect = { x = fx, y = fy, w = fw, h = cp }
        placeText(self, self.value, fx + k(self, "gap"), fy + round((cp - tp) / 2), tp, ink)
        self.hit:ClearAllPoints()
        Geometry.At(self.hit, f, fx, fy, fw, cp)
        self:Refresh()
        return fy + cp
    end
    function c:Refresh()
        if not self.fieldRect then return end
        readAccent(self)
        local r, on = self.fieldRect, live(self)
        local a = strength(self)
        local open = isOpen() and popup.owner == self
        local current = o.get()
        local text, file, face = tostring(current), nil, nil
        local _, ch = chosen(o.choices(), current)
        if ch then text, file, face = ch[2], ch[3], ch[4] end
        nameFont(self.value, face or self.font, k(self, "text"), file)
        -- The field's text stays on one line between its left gap and the chevron, cut with the
        -- client's ellipsis; the hover tooltip then carries the whole name.
        local cv = k(self, "chevron")
        self.value:SetWordWrap(false)
        self.value:SetJustifyH("LEFT")
        self.value:SetWidth(0)
        self.value:SetText(text)
        local room = max(1, r.w - 3 * k(self, "gap") - cv)
        self.cut = textPx(self.value, self.frame) > room and text or nil
        if self.cut then self.value:SetWidth(Geometry.Px(self.frame, room)) end
        inkText(self.value, file and Style.SHELL.text or ink, file and OFF_NAME + (1 - OFF_NAME) * (a - OFF) / (1 - OFF) or a)
        relabel(self, a)
        local edge = toward("line", "accent", on and (open and 1 or self.light) or 0)
        local list = {}
        Art.Hinge(list, r, { field = "field", fieldA = o.boxed and a or a * Style.SHELL.fieldAlpha, edge = edge, edgeA = a })
        if o.boxed then
            list[#list + 1] = item("lineT", r.x, r.y, r.w, 1, edge, a, "ARTWORK", 0)
            list[#list + 1] = item("lineL", r.x, r.y + 1, 1, r.h - 2, edge, a, "ARTWORK", 0)
            list[#list + 1] = item("lineR", r.x + r.w - 1, r.y + 1, 1, r.h - 2, edge, a, "ARTWORK", 0)
        end
        -- A texture choice shows its texture behind the name, as in the list.
        if file then
            local pv = item("preview", r.x + 2, r.y + 2, r.w - 4 - k(self, "chevron") - k(self, "gap"), r.h - 4, "accent", 0.85 * a, "BACKGROUND", 1)
            pv.file = file
            list[#list + 1] = pv
        end
        Art.Chevron(list, r, cv, k(self, "gap"), open, "accent", a)
        focusRing(self, list, r)
        drawLit(self, list)
    end
    return c
end

-- == Seal: Transfer ==

-- o: label, choices() -> { { value, text } }, get(), set(v), motionOn(). 059-J's Transfer Seal: a
-- segmented row over one rule, a seal outline for each choice, and one core, the runner, that
-- travels to the pressed choice's seal (Controls.MOTION). A click, Left, Right, Home and End
-- choose. A label too long for its segment is cut with "..." inside it. o.boxes (px at scale 1)
-- draws the choices as outlined boxes that far apart, the picked one in the accent, with no seals
-- (059-J .livecontrols).
function Controls.Seal(parent, o)
    local c = base(parent, o, "seal")
    withMotion(c)
    c.label:SetText(labelOf(o))
    c.segs = {}

    local function index()
        local cur = o.get()
        for i, ch in ipairs(o.choices()) do if ch[1] == cur then return i end end
    end
    local function pick(i)
        local ch = o.choices()[i]
        if ch and live(c) then Controls.Set(c, ch[1]) end
    end
    local function seg(i)
        local b = c.segs[i]
        if b then return b end
        b = CreateFrame("Button", nil, c.frame)
        b.text = Render.Text(b, "GameFontHighlightSmall", Style.PANEL.dim)
        b:SetScript("OnClick", function()
            if not live(c) then return end
            Controls.Focus(c)
            pick(i)
        end)
        b:SetScript("OnEnter", function() Controls.ClearForeignTip(b); lightPart(c, b, true); reasonShow(c) end)
        b:SetScript("OnLeave", function() lightPart(c, b, false); reasonHide(c) end)
        c.segs[i] = b
        return b
    end

    function c:Key(key)
        local n = #o.choices()
        if n == 0 then return false end
        local i = index() or 0
        local to
        if key == "LEFT" then to = max(1, i - 1)
        elseif key == "RIGHT" then to = min(n, i + 1)
        elseif key == "HOME" then to = 1
        elseif key == "END" then to = n end
        if to == nil then return false end
        if to ~= i then pick(to) end
        return true
    end

    -- Lays the segments out for the choices there are now.
    function c:Segments()
        local f, r = self.frame, self.row
        local list = o.choices()
        local n = #list
        self.n = n
        self.seals = {}
        local seal, sg, pad = k(self, "seal"), k(self, "sealGap"), floor(k(self, "gap") / 2)
        local sw = n > 0 and floor(r.w / n) or r.w
        if o.boxes then
            local gap = Layout.Px(o.boxes, self.s)
            sw = n > 0 and floor((r.w + gap) / n) or r.w
            for i, ch in ipairs(list) do
                local b, x = seg(i), r.x + (i - 1) * sw
                local w = i == n and (r.x + r.w - x) or sw - gap
                b:ClearAllPoints()
                Geometry.At(b, f, x, r.y, w, r.h)
                b:Show()
                Render.Font(b.text, self.font, k(self, "small"))
                b.text:SetText(ch[2])
                b.text:ClearAllPoints()
                b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
                self.seals[i] = { x = x, y = r.y, seg = x, w = w }
            end
            for i = n + 1, #self.segs do self.segs[i]:Hide() end
            return
        end
        for i, ch in ipairs(list) do
            local b = seg(i)
            local x = r.x + (i - 1) * sw
            local w = i == n and (r.x + r.w - x) or sw
            b:ClearAllPoints()
            Geometry.At(b, f, x, r.y, w, r.h)
            b:Show()
            Render.Font(b.text, self.font, k(self, "small"))
            b.text:SetWordWrap(false)
            b.text:SetWidth(0)
            b.text:SetText(ch[2])
            local tw = min(textPx(b.text, f), max(1, w - seal - sg - 2 * pad))
            b.text:SetWidth(Geometry.Px(f, tw))
            local start = x + max(pad, floor((w - seal - sg - tw) / 2))
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT", f, "TOPLEFT", Geometry.Px(f, start + seal + sg), -Geometry.Px(f, r.y + r.h / 2))
            self.seals[i] = { x = start, y = r.y + floor((r.h - seal) / 2), seg = x, w = w }
        end
        for i = n + 1, #self.segs do self.segs[i]:Hide() end
    end

    function c:Layout(x, y, w, s)
        self.s = s
        local f = self.frame
        local tp, cp = k(self, "text"), k(self, "control")
        bareTop(self, tp)
        local fx, fw, fy = field(self, w, tp)
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, fy + cp)
        placeLabel(self, w, tp, cp)
        self.row = { x = fx, y = fy, w = fw, h = cp }
        self:Segments()
        self:Refresh()
        return fy + cp
    end

    function c:Refresh()
        if not self.row then return end
        if #o.choices() ~= self.n then self:Segments() end
        readAccent(self)
        self.on, self.a = live(self), strength(self)
        self.pressed = index()
        local p = self.pressed and self.seals[self.pressed]
        if p then glide(self, "run", p.x + k(self, "seal") / 2) end
        -- Segments take the mouse while disabled too, so a hover shows the reason (reasonShow);
        -- a click then does nothing.
        for i, b in ipairs(self.segs) do b:EnableMouse(i <= self.n) end
        self:Paint()
        relabel(self, self.a)
    end

    function c:Paint()
        local r = self.row
        if not r then return end
        local a = self.a
        if o.boxes then
            local list = {}
            for i, q in ipairs(self.seals) do
                local picked = i == self.pressed
                local lit = picked and 1 or self.on and self.segs[i].light or 0
                list[#list + 1] = item("rim" .. i, q.x, q.y, q.w, r.h, toward("line", "accent", lit), a, "BACKGROUND", 0)
                list[#list + 1] = item("box" .. i, q.x + 1, q.y + 1, q.w - 2, r.h - 2, "field", 1, "BACKGROUND", 1)
                inkText(self.segs[i].text, picked and Style.AccentInk() or Style.SHELL.text, a)
            end
            focusRing(self, list, r)
            return drawLit(self, list)
        end
        local seal, core = k(self, "seal"), k(self, "sealCore")
        local list = { item("rule", r.x, r.y + r.h - 1, r.w, 1, "line", a, "ARTWORK", 0) }
        for i, q in ipairs(self.seals) do
            local lit = i == self.pressed
            local b = self.segs[i]
            local light = self.on and b.light or 0
            if light > 0 then
                list[#list + 1] = item("hover" .. i, q.seg, r.y, q.w, r.h - 1, "accent", 0.08 * light, "BACKGROUND", 0)
            end
            outline(list, "s" .. i, q.x, q.y, seal, 1, lit and "accent" or "line", a)
            inkText(b.text, Style.Toward(Style.SHELL.muted, Style.SHELL.text, lit and 1 or light), a)
        end
        local run = self.drawn.run
        if self.pressed and run then
            local q = self.seals[self.pressed]
            list[#list + 1] = item("runner", round(run - core / 2), q.y + floor((seal - core) / 2), core, core,
                "accent", a, "ARTWORK", 2)
        end
        focusRing(self, list, r)
        drawLit(self, list)
    end
    return c
end

-- == Action: Structural Edge, or Junction Response ==

-- o: label (the button's text), run(). 009-P Junction Response (owner, 2026-12-05): corner
-- junctions whose run and opacity follow normal, hover, pressed, selected and disabled
-- (Construct.RESPONSE), moving over 180 ms from where they are drawn, at once with motion
-- off. o.weight (px, default Construct.RESPONSE.weight), o.selected(), o.state (a fixed state,
-- for Lab specimens). o.primary: a primary action shows its junctions at rest; any other is
-- quiet (Selective) and shows them from hover on. o.response = "edge" draws the earlier
-- Structural Edge (Lab comparison). o.text: the button's text, with o.label beside it as any row's. In a card its body takes the shell's button color. o.desc and o.reason() give its tooltip, live and disabled.
function Controls.Action(parent, o)
    local c = base(parent, { label = o.text and o.label, disabled = o.disabled, hidden = o.hidden, desc = o.desc, reason = o.reason }, "action")
    c.o.run = o.run
    c.text = Render.Text(c.frame, "GameFontHighlightSmall", Style.PANEL.text)
    c.text:SetText(o.text or o.label or "")
    if c.label then c.label:SetText(o.label) end
    c.hit = CreateFrame("Button", nil, c.frame)
    c.hit:SetScript("OnClick", function() if live(c) then o.run() end end)
    c.hit:SetScript("OnMouseDown", function() c.pressed = true; c:Refresh() end)
    c.hit:SetScript("OnMouseUp", function() c.pressed = false; c:Refresh() end)
    hoverable(c, true)
    c.driver = CreateFrame("Frame", nil, c.frame)
    function c:Layout(x, y, w, s)
        self.s = s
        local f = self.frame
        local tp, cp = k(self, "text"), k(self, "control")
        -- In a row it takes the control column; stacked, o.alignBelowLabel lines it up with
        -- the fields of labelled controls beside it.
        local ax, aw, top = 0, w, (o.alignBelowLabel or self.label) and (tp + k(self, "gap")) or 0
        if self.split then ax, aw, top = self.split, max(1, w - self.split), 0 end
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, top + cp)
        if self.label then placeLabel(self, w, tp, cp) end
        self.rect = { x = ax, y = top, w = aw, h = cp }
        Render.Font(self.text, self.font, tp)
        self.text:ClearAllPoints()
        self.text:SetPoint("CENTER", f, "TOPLEFT", Geometry.Px(f, ax + aw / 2), -Geometry.Px(f, top + cp / 2))
        self.hit:ClearAllPoints()
        Geometry.At(self.hit, f, ax, top, aw, cp)
        self:Refresh()
        return top + cp
    end
    function c:State()
        if o.state then return o.state end
        if not live(self) then return "disabled" end
        if self.pressed and self.hover then return "pressed" end
        if self.hover then return "hover" end
        if o.selected and o.selected() then return "selected" end
        return "normal"
    end
    -- The junctions at run share len and opacity a, in the button's rect; none at 0, so a button at rest is its body.
    local function junctions(self, len, a, dim)
        local r = self.rect
        local list = { item("body", r.x, r.y, r.w, r.h, "action", dim, "BACKGROUND", 0) }
        for i, q in ipairs(a > 0 and Construct.JunctionResponse(r.w, r.h, len, o.weight or Construct.RESPONSE.weight) or {}) do
            list[#list + 1] = item("j" .. i, r.x + q.x, r.y + q.y, q.w, q.h, "accent", a, "ARTWORK", 0)
        end
        draw(self, list, { accent = Style.Accent(), action = self.card and Style.SHELL.button.top or nil })
    end
    function c:Refresh()
        if not self.rect then return end
        local r = self.rect
        local a = strength(self)
        inkText(self.text, Style.PANEL.text, a)
        if self.label then relabel(self, a) end
        if o.response == "edge" then
            local lit = self.hover and live(self)
            local edge = lit and 1 or Style.KIT.actionLine
            draw(self, {
                item("body", r.x, r.y, r.w, r.h, lit and "hover" or "action", a, "BACKGROUND", 0),
                item("edge", r.x, r.y + r.h - 1, r.w, 1, "accent", edge * a, "ARTWORK", 0),
            }, { accent = Style.Accent() })
            return
        end
        local R = Construct.RESPONSE
        local state = self:State()
        local toL, toA = R.length[state], R.alpha[state]
        if state == "normal" and not o.primary then toA = 0 end
        local motionOn = o.motionOn or function() return ns.Daylight.MotionOn() end
        local fromL, fromA = self.len or toL, self.alpha or toA
        if not motionOn() or (fromL == toL and fromA == toA) then
            self.driver:SetScript("OnUpdate", nil)
            self.len, self.alpha = toL, toA
            junctions(self, toL, toA, a)
            return
        end
        local ms = 0
        self.driver:SetScript("OnUpdate", function(drv, elapsed)
            ms = ms + (elapsed or 0) * 1000
            local t = Construct.EaseInOut(math.min(ms / R.duration, 1))
            self.len, self.alpha = fromL + (toL - fromL) * t, fromA + (toA - fromA) * t
            junctions(self, self.len, self.alpha, a)
            if ms >= R.duration then drv:SetScript("OnUpdate", nil) end
        end)
    end
    return c
end

-- == Close: the shared close control ==

-- Every PinnoUI window's close control (owner, 2026-12-08): a × of two strokes drawn
-- through Render, independent of any font. ink and area are logical UI units, so they follow
-- the UI scale: 25/3 and 20 are the reference's 10 and 24 physical px at 1.2 px per unit
-- (5120x1440 at 0.64). stroke is physical px and stays 1.5 at every scale. glyph is the ink
-- in px at the reference. #BBBBBB at rest (Style.CLOSE.rest), the accent on hover, a 180 ms
-- color change (none with motion off). No wash, border or container.
Controls.CLOSE = { ink = 25 / 3, area = 20, stroke = 1.5, glyph = 10, ms = 180 }

-- o: run(), disabled(), motionOn(). c.frame is the button (its alpha and mouse are the
-- host's to set).
--
-- Placement: the interaction cell is the full area wide and sits flush with the window's
-- content padding, so its right edge lines up with the rows below. The ink centers in the
-- cell, which puts it 7 px inside the padding at the reference. The cell is as tall as the
-- area or the header, whichever is less; the ink's horizontal place never moves with the
-- header's height.
function Controls.Close(parent, o)
    local b = CreateFrame("Button", nil, parent)
    local c = { frame = b, o = o, kind = "close" }
    c.view = Render.NewView(b, { id = "c", level = b:GetFrameLevel() })
    c.driver = CreateFrame("Frame", nil, b)
    b:SetScript("OnClick", function() if live(c) then o.run() end end)
    b:SetScript("OnEnter", function() Controls.ClearForeignTip(b); c.hover = true; c:Refresh() end)
    b:SetScript("OnLeave", function() c.hover = false; c:Refresh() end)

    -- Physical px for n logical units at local scale s.
    local function units(n, s) return n * Layout.PxPerUnit() * (s or 1) end

    -- The ink's size in whole physical px at local scale s.
    function c:GlyphPx(s) return math.max(4, Geometry.Snap(units(Controls.CLOSE.ink, s))) end

    -- Places it in host's header band headerH px tall with the cell's right edge right px (the
    -- window's padding) in from the host's right. The ink centers in the cell across and in the
    -- band down, in whole px. Returns the cell's width.
    function c:Layout(host, headerH, right, s)
        self.s = s
        local g = self:GlyphPx(s)
        local w = math.max(g, Geometry.Snap(units(Controls.CLOSE.area, s)))
        local h = math.max(g, math.min(w, math.floor(headerH)))
        local rx = math.max(0, right)
        local top = math.floor((headerH - h) / 2 + 0.5)
        local inkTop = math.floor((headerH - g) / 2 + 0.5)
        b:ClearAllPoints()
        b:SetSize(Geometry.Px(b, w), Geometry.Px(b, h))
        b:SetPoint("TOPRIGHT", host, "TOPRIGHT", -Geometry.Px(b, rx), -Geometry.Px(b, top))
        self.rect = { w = w, h = h, glyph = g, right = rx, top = top,
            inkX = math.floor((w - g) / 2), inkY = inkTop - top }
        self.ink = Construct.CloseInk(g, Controls.CLOSE.stroke)
        self:Paint(self.color or Style.CLOSE.rest)
        self:Refresh()
        return w
    end

    -- The ink's right edge in px from the host's right, as laid out.
    function c:InkRight()
        local r = self.rect
        return r and r.right + r.w - r.inkX - r.glyph
    end

    -- Draws the ink in color: each run at its pixel coverage.
    function c:Paint(color)
        self.color = color
        if not self.rect then return end
        local x0, y0, list = self.rect.inkX, self.rect.inkY, {}
        for i, r in ipairs(self.ink) do
            list[i] = item("x" .. i, x0 + r.x, y0 + r.y, r.w, 1, "closeInk", r.a, "ARTWORK", 0)
        end
        draw(self, list, { closeInk = color })
    end

    -- Moves the ink's color to rest or hover over Controls.CLOSE.ms from the color drawn, or
    -- at once with motion off. The driver runs only while the color moves.
    function c:Refresh()
        if not self.rect then return end
        local to = (self.hover and live(self)) and Style.Accent() or Style.CLOSE.rest
        local from = self.color or to
        local motionOn = o.motionOn or function() return ns.Daylight.MotionOn() end
        if not motionOn() or (from[1] == to[1] and from[2] == to[2] and from[3] == to[3]) then
            self.driver:SetScript("OnUpdate", nil)
            self:Paint(to)
            return
        end
        local ms = 0
        self.driver:SetScript("OnUpdate", function(drv, elapsed)
            ms = ms + (elapsed or 0) * 1000
            local t = Construct.EaseInOut(math.min(ms / Controls.CLOSE.ms, 1))
            self:Paint(t >= 1 and to or Style.Mix(from, to, t))
            if ms >= Controls.CLOSE.ms then drv:SetScript("OnUpdate", nil) end
        end)
    end
    return c
end

-- == Icon: Precision Line utility icons ==

-- Every PinnoUI utility icon (ledger 1.9ak): a glyph from Construct.ICON_INK drawn through
-- Render by pixel coverage. ink and area are logical UI units: 40/3 and 20 are the reference's
-- 16 and 24 physical px at 1.2 px per unit. stroke is physical px and stays 1.5 at every scale.
-- Style.ICON.rest at rest, the class color on hover, the close control's 180 ms color change (none
-- with motion off). No wash, border or glow.
Controls.ICON = { ink = 40 / 3, area = 20, stroke = 1.5, glyph = 16, ms = 180 }

-- The side of an icon's square in whole physical px at local scale s, its glyph k times the reference's.
function Controls.IconArea(k, s)
    return math.max(1, Geometry.Snap(Controls.ICON.area * k * Layout.PxPerUnit() * (s or 1)))
end

-- o: glyph (a Construct.ICON_INK name, or a function returning one, read on each Refresh, so
-- an alternate state such as lock and unlock swaps there), run(), tip (title and text, or a
-- function returning them), disabled(), motionOn(). o.colors() returns the rest and hover
-- colors, Style.ICON.rest and the class color when absent. o.size() returns the glyph's size in
-- reference px (Controls.ICON.glyph when absent); the area keeps its 24 to 16 share of it.
-- c.frame is the button; the host anchors it.
function Controls.Icon(parent, o)
    local b = CreateFrame("Button", nil, parent)
    local c = { frame = b, o = o, kind = "icon" }
    c.view = Render.NewView(b, { id = "c", level = b:GetFrameLevel() })
    c.driver = CreateFrame("Frame", nil, b)

    local function tip()
        local t = o.tip
        if type(t) == "function" then return t() end
        if type(t) == "table" then return t[1], t[2] end
    end
    local function tipHide()
        local gt = rawget(_G, "GameTooltip")
        if gt and gt:GetOwner() == b then gt:Hide() end
    end
    b:SetScript("OnClick", function()
        if not live(c) then return end
        if o.run then o.run() end
        c:Refresh()
    end)
    b:SetScript("OnEnter", function()
        Controls.ClearForeignTip(b)
        c.hover = true
        c:Refresh()
        local title, text = tip()
        local gt = rawget(_G, "GameTooltip")
        if gt and title then
            gt:SetOwner(b, "ANCHOR_TOP")
            gt:SetText(title)
            if text then gt:AddLine(text, nil, nil, nil, true) end
            gt:Show()
        end
    end)
    b:SetScript("OnLeave", function()
        c.hover = false
        c:Refresh()
        tipHide()
    end)

    -- The glyph's size as a share of the reference glyph.
    local function share()
        local n = o.size and o.size()
        return type(n) == "number" and n / Controls.ICON.glyph or 1
    end

    -- The rest and hover colors.
    local function colors()
        if not o.colors then return Style.ICON.rest, Style.Accent() end
        local rest, hover = o.colors()
        return rest or Style.ICON.rest, hover or Style.Accent()
    end

    -- The glyph's frame in whole physical px at local scale s. A configured size has no floor.
    function c:GlyphPx(s)
        local px = Geometry.Snap(Controls.ICON.ink * share() * Layout.PxPerUnit() * (s or 1))
        return math.max(o.size and 1 or 8, px)
    end

    -- The glyph's name as o.glyph gives it now.
    function c:Glyph()
        local g = o.glyph
        if type(g) == "function" then g = g() end
        return g
    end

    -- Sizes the button to the square interaction area at local scale s, with the glyph's frame
    -- centered in it in whole px. Returns the area's side in px.
    function c:Layout(s)
        self.s = s
        local g = self:GlyphPx(s)
        local a = math.max(g, Controls.IconArea(share(), s))
        b:SetSize(Geometry.Px(b, a), Geometry.Px(b, a))
        self.rect = { w = a, h = a, glyph = g, inkX = floor((a - g) / 2), inkY = floor((a - g) / 2) }
        self.name = nil
        self:Refresh()
        return a
    end

    -- Draws the glyph in color: each run at its pixel coverage. Runs left over from a larger
    -- glyph are hidden.
    function c:Paint(color)
        self.color = color
        if not self.rect then return end
        local x0, y0, list = self.rect.inkX, self.rect.inkY, {}
        for i, r in ipairs(self.ink) do
            list[i] = item("x" .. i, x0 + r.x, y0 + r.y, r.w, 1, "iconInk", r.a, "ARTWORK", 0)
        end
        draw(self, list, { iconInk = color })
    end

    -- Reads the glyph (an alternate state redraws at once) and moves the color to rest or hover
    -- over Controls.ICON.ms from the color drawn, or at once with motion off. The driver runs
    -- only while the color moves.
    function c:Refresh()
        if not self.rect then return end
        local name = self:Glyph()
        if name ~= self.name then
            self.name = name
            self.ink = Construct.IconInk(name, self.rect.glyph, Controls.ICON.stroke)
            self:Paint(self.color or (colors()))
        end
        local rest, hover = colors()
        local to = (self.hover and live(self)) and hover or rest
        local from = self.color or to
        local motionOn = o.motionOn or function() return ns.Daylight.MotionOn() end
        if not motionOn() or (from[1] == to[1] and from[2] == to[2] and from[3] == to[3]) then
            self.driver:SetScript("OnUpdate", nil)
            self:Paint(to)
            return
        end
        local ms = 0
        self.driver:SetScript("OnUpdate", function(drv, elapsed)
            ms = ms + (elapsed or 0) * 1000
            local t = Construct.EaseInOut(math.min(ms / Controls.ICON.ms, 1))
            self:Paint(t >= 1 and to or Style.Mix(from, to, t))
            if ms >= Controls.ICON.ms then drv:SetScript("OnUpdate", nil) end
        end)
    end
    return c
end

-- == Reset: the reset mark ==

-- Every resettable setting's reset mark (settings contract 5.8, ledger 1.9ai): an arrow drawn
-- through Render (Construct.ResetInk), shown only while its setting is off its default, as
-- Daylight UI's own. ink and the w by h interaction box are px at scale 1; stroke is physical
-- px at every scale. Style.RESET.rest at rest, the accent on hover.
Controls.RESET = { ink = 12, w = 14, h = 19, stroke = 1.5 }

-- Daylight UI's reset tooltip wording.
Controls.RESET_TIP = { "Reset", "Put this back to its default." }

-- owner is the control it resets: owner.o.reset = { isDefault(), run() }, and the mark is shown
-- only while owner takes input (owner.o.disabled).
function Controls.Reset(parent, owner)
    local b = CreateFrame("Button", nil, parent)
    b:Hide()
    local c = { frame = b, kind = "reset" }
    c.view = Render.NewView(b, { id = "c", level = b:GetFrameLevel() })
    local r = owner.o.reset

    local function point(on)
        c.hover = on
        ns.Passage.Light(c, on, function(_, share)
            c.light = share
            c:Paint()
        end)
    end
    local function tipHide()
        local tip = rawget(_G, "GameTooltip")
        if tip and tip:GetOwner() == b then tip:Hide() end
    end
    b:SetScript("OnEnter", function()
        Controls.ClearForeignTip(b)
        point(true)
        local tip = rawget(_G, "GameTooltip")
        if tip then
            tip:SetOwner(b, "ANCHOR_RIGHT")
            tip:SetText(Controls.RESET_TIP[1])
            tip:AddLine(Controls.RESET_TIP[2], nil, nil, nil, true)
            tip:Show()
        end
    end)
    b:SetScript("OnLeave", function()
        point(false)
        tipHide()
    end)
    b:SetScript("OnClick", function()
        if not c:Wanted() then return end
        tipHide()
        own(owner, r.run)
        owner:Refresh()
    end)

    -- Whether the mark shows: owner takes input and its setting is off its default.
    function c:Wanted()
        return live(owner) and r.isDefault() == false
    end

    -- Places the w by h box at the right end of a line lineY px down and lineH px tall, in a
    -- control w px wide, with the ink centered in it on whole px. The owner's own Refresh,
    -- which follows, draws it (relabel).
    function c:Layout(w, lineY, lineH, s)
        local R = Controls.RESET
        local g = math.max(4, Layout.Px(R.ink, s))
        local bw, bh = math.max(g, Layout.Px(R.w, s)), math.max(g, Layout.Px(R.h, s))
        local y = lineY + floor((lineH - bh) / 2 + 0.5)
        b:ClearAllPoints()
        Geometry.At(b, parent, w - bw, y, bw, bh)
        self.rect = { glyph = g, x = floor((bw - g) / 2), y = floor((bh - g) / 2) }
        self.ink = Construct.ResetInk(g, R.stroke)
    end

    -- Draws the ink in the rest or hover color. Ink already drawn in the same place and color is
    -- left as it is, so a held slider's refreshes do not repaint it.
    function c:Paint()
        if not self.rect then return end
        local color = Style.Toward(Style.RESET.rest, Style.Accent(), live(owner) and self.light or 0)
        if self.painted == self.rect and sameColor3(self.paintedColor, color) then return end
        self.painted, self.paintedColor = self.rect, color
        local list = {}
        for i, q in ipairs(self.ink) do
            list[i] = item("r" .. i, self.rect.x + q.x, self.rect.y + q.y, q.w, 1, "resetInk", q.a, "ARTWORK", 0)
        end
        draw(self, list, { resetInk = color })
    end

    function c:Refresh()
        local want = self.rect ~= nil and self:Wanted()
        ns.Passage.Frame(b, want)
        if not want then
            point(false)
            tipHide()
            return
        end
        self:Paint()
    end
    return c
end

-- == Source: Global or Local ==

-- A linked setting's source tag (059-J sourceLabel): "Global" while it follows Global appearance,
-- "Local · Use global" while it holds its own value. Clicking "Use global" removes only that
-- value. owner.o.source = { state() ("global", "local" or nil: no tag), use() }. The tag shows
-- only while owner takes input.
Controls.SOURCE = { global = "Global", local_ = "Local", use = "Use global", sep = " \194\183 " }
Controls.SOURCE_TIP = { "Use global", "Remove this setting's own value, so it follows Global appearance." }

-- The share of a line its label keeps beside a source tag, when its text is wider.
Controls.SOURCE_LABEL = 0.6

function Controls.Source(parent, owner)
    local b = CreateFrame("Button", nil, parent)
    b:Hide()
    local c = { frame = b, kind = "source" }
    local src = owner.o.source
    c.text = Render.Text(b, "GameFontHighlightSmall", Style.PANEL.dim)

    local function state()
        if not live(owner) then return nil end
        return src.state()
    end

    local function tipHide()
        local tip = rawget(_G, "GameTooltip")
        if tip and tip:GetOwner() == b then tip:Hide() end
    end
    -- The accent's text color (Style.AccentInk), read at each layout and hover rather than on
    -- every refresh.
    local function readAccent()
        local use = Style.AccentInk()
        c.hex = ("%02x%02x%02x"):format(round(use[1] * 255), round(use[2] * 255), round(use[3] * 255))
    end
    local function point(on)
        c.hover = on
        readAccent()
        ns.Passage.Light(c, on, relit)
    end

    b:SetScript("OnEnter", function()
        Controls.ClearForeignTip(b)
        point(true)
        local tip = rawget(_G, "GameTooltip")
        if tip and state() == "local" then
            tip:SetOwner(b, "ANCHOR_RIGHT")
            tip:SetText(Controls.SOURCE_TIP[1])
            tip:AddLine(Controls.SOURCE_TIP[2], nil, nil, nil, true)
            tip:Show()
        end
    end)
    b:SetScript("OnLeave", function()
        point(false)
        tipHide()
    end)
    b:SetScript("OnClick", function()
        if state() ~= "local" then return end
        tipHide()
        own(owner, src.use)
        owner:Refresh()
    end)

    -- The tag's text for state st, the "Use global" part in the accent, lit on hover. short
    -- drops "Local · ": Use global shows only on a local value, so it still says so.
    local function words(st, short)
        local S = Controls.SOURCE
        if st == "global" then return S.global end
        local use = ("|c%02x"):format(round(0xb3 + (0xff - 0xb3) * (c.light or 0))) .. c.hex .. S.use .. "|r"
        if short then return use end
        return S.local_ .. S.sep .. use
    end

    -- Sizes the tag to its text (none: hidden, taking no room), its right end at the line's
    -- right, and gives the label the room left of it. The label keeps its whole text, or
    -- Controls.SOURCE_LABEL of the line when that is less; a tag that would take more drops
    -- "Local · ", then is cut short by the client's ellipsis.
    local function place(self, st)
        local w, text = 0, st and words(st) or nil
        local label, gap = owner.label, Layout.Px(6, self.s)
        local line = max(1, self.right - self.labelX)
        if text then
            local need = label and min(textPx(label, owner.frame), floor(line * Controls.SOURCE_LABEL)) or 0
            local room = max(1, line - need - gap)
            self.text:SetWidth(0)
            self.text:SetText(text)
            w = textPx(self.text, b) + 2
            if w > room and st == "local" then
                text = words(st, true)
                self.text:SetText(text)
                w = textPx(self.text, b) + 2
            end
            if w > room then
                w = room
                self.text:SetWidth(Geometry.Px(b, w))
            end
            b:ClearAllPoints()
            Geometry.At(b, parent, max(0, self.right - w), self.lineY, w, self.lineH)
        end
        self.w = w
        if label then
            local left = w > 0 and (self.right - w - gap) or self.right
            label:SetWordWrap(false)
            label:SetWidth(Geometry.Px(owner.frame, max(1, left - self.labelX)))
        end
    end

    -- Places the tag on the line lineY px down and lineH px tall, ending at right; the label
    -- starts labelX px in. Each layout places it again: the line's width, scale or font changed.
    function c:Layout(right, lineY, lineH, s, labelX)
        self.s, self.right, self.lineY, self.lineH, self.labelX = s, right, lineY, lineH, labelX or 0
        Render.Font(self.text, owner.font, Layout.Px(Style.KIT.small, s))
        self.text:ClearAllPoints()
        self.text:SetPoint("RIGHT", b, "RIGHT", 0, 0)
        readAccent()
        self.w = nil
        self:Refresh()
    end

    function c:Refresh()
        if not self.right then return end
        local st = state()
        local text = st and words(st) or nil
        if text ~= self.shown or self.w == nil then
            self.shown = text
            place(self, st)
        end
        ns.Passage.Frame(b, text ~= nil)
        if not st then
            point(false)
            tipHide()
            return
        end
        b:EnableMouse(st == "local")
    end
    return c
end

-- == Stepper: Step mechanism ==

-- o: label, min, max, step, get(), set(v). Neutral side buttons (− and +) around an embedded
-- number; symbols mix 35% accent at rest, full accent on hover, disabled at a range limit.
function Controls.Stepper(parent, o)
    local c = base(parent, o, "stepper")
    withUnit(c)
    c.label:SetText(shownLabel(c))
    c.field = numberBox(c)
    local function side(sign)
        local b = CreateFrame("Button", nil, c.frame)
        b.text = Render.Text(b, "GameFontHighlight", Style.PANEL.step)
        b.text:SetPoint("CENTER")
        b.text:SetText(sign < 0 and "−" or "+")
        b:SetScript("OnClick", function() if live(c) then Controls.Set(c, o.get() + sign * (o.step or 1)) end end)
        b:SetScript("OnEnter", function() Controls.ClearForeignTip(b); lightPart(c, b, true) end)
        b:SetScript("OnLeave", function() lightPart(c, b, false) end)
        return b
    end
    c.minus, c.plus = side(-1), side(1)

    -- Disabled, its buttons and field take no mouse, so the frame itself shows the reason; live,
    -- it shows the description where there is one.

    c.frame:SetScript("OnEnter", function() Controls.ClearForeignTip(c.frame); reasonShow(c) end)
    c.frame:SetScript("OnLeave", function() reasonHide(c) end)
    function c:Layout(x, y, w, s)
        self.s = s
        local f = self.frame
        local tp, cp = k(self, "text"), k(self, "control")
        local fx, fw, fy = field(self, w, tp)
        if self.unitText then fw = max(1, fw - unitRoom(self)) end
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, fy + cp)
        placeLabel(self, w, tp, cp)
        self.rect = { x = fx, y = fy, w = fw, h = cp }
        for i, b in ipairs({ self.minus, self.plus }) do
            b:ClearAllPoints()
            Geometry.At(b, f, i == 1 and fx or fx + fw - cp, fy, cp, cp)
            Render.Font(b.text, self.font, k(self, "heading"))
        end
        self.field:ClearAllPoints()
        Geometry.At(self.field, f, fx + cp, fy, fw - 2 * cp, cp)
        Render.Font(self.field, self.font, tp)
        placeUnit(self, self.plus)
        self:Refresh()
        return fy + cp
    end
    function c:Refresh()
        if not self.rect then return end
        local r, on = self.rect, live(self)
        local a = strength(self)
        local v = clamp(self, o.get())
        drawCool(self, {
            item("field", r.x, r.y, r.w, r.h, "field", a, "BACKGROUND", 0),
            item("line", r.x, r.y + r.h - 1, r.w, 1, "line", a, "ARTWORK", 0),
            item("minus", r.x, r.y, r.h, r.h, toward("field", "active", on and self.minus.light or 0), a, "BACKGROUND", 1),
            item("plus", r.x + r.w - r.h, r.y, r.h, r.h, toward("field", "active", on and self.plus.light or 0), a, "BACKGROUND", 1),
        })
        for _, pair in ipairs({ { self.minus, o.min and v <= o.min }, { self.plus, o.max and v >= o.max } }) do
            local b, limit = pair[1], pair[2]
            local acc = Style.Accent()
            local col = Style.Toward(Style.StepColor(acc), Style.StepColor(acc, true), on and not limit and b.light or 0)
            inkText(b.text, col, limit and 0.35 or a)
            b:EnableMouse(on)
        end
        if not self.field:HasFocus() then showText(self.field, fmt(self, exact(self, self.drag or o.get()))) end
        inkText(self.field, Style.SHELL.text, a)
        self.field:EnableMouse(on)
        self.frame:EnableMouse((not on and o.reason ~= nil) or (on and o.desc ~= nil))
        relabel(self, a)
        dimUnit(self, a)
    end
    return c
end

-- == Swatch: Color + value ==

-- o: label, get() -> { r, g, b }, set({ r, g, b }), keep() and hold() (optional). keep() starts a
-- gesture: { undo() } puts the stored value back. hold() binds the gesture's writes to its start
-- (Controls.Set). A color square that opens the color picker, beside its editable "#RRGGBB"
-- value. Each pick is stored as it is made, a held drag in the picker included, and each
-- keystroke that makes a whole color in the field (D15). The picker coming back to the color it
-- opened on (Cancel) or Escape in the field runs the undo, so the stored value is exactly what it
-- was, none included; without o.keep it sets that color.
function Controls.Swatch(parent, o)
    local c = base(parent, o, "swatch")
    c.label:SetText(labelOf(o))
    c.field = Controls.Edit(c.frame, "CENTER")
    c.field:SetScript("OnEscapePressed", function(self)
        local g = c.typing
        if g then gestureRevert(c, g) end
        self:ClearFocus()
    end)
    c.field:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    c.field:SetScript("OnTextChanged", function(self, user)
        local g = c.typing
        if not (user and g) then return end
        local col = Style.ParseHex(self:GetText())
        if col and not (sameColor(col, g.input) and sameColor(col, (g.held or o).get())) then gestureSet(c, g, col) end
    end)
    c.field:SetScript("OnEditFocusGained", function() c.typing = gestureBegin(c) end)
    c.field:SetScript("OnEditFocusLost", function()
        local g = c.typing
        c.typing = nil
        if g then gestureEnd(c, g) end
        c:Refresh()
    end)
    c.hit = CreateFrame("Button", nil, c.frame)
    c.hit:SetScript("OnClick", function() pickColor(c) end)
    hoverable(c)
    function c:Layout(x, y, w, s)
        self.s = s
        local f = self.frame
        local tp, cp = k(self, "text"), k(self, "control")
        local fx, fw, fy = field(self, w, tp)
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, fy + cp)
        placeLabel(self, w, tp, cp)
        local sw = round(cp * 2.3)
        self.rect = { x = fx, y = fy, w = fw, h = cp, sw = sw }
        self.hit:ClearAllPoints()
        Geometry.At(self.hit, f, fx, fy, sw, cp)
        self.field:ClearAllPoints()
        Geometry.At(self.field, f, fx + sw + 2, fy, fw - sw - 2, cp)
        Render.Font(self.field, self.font, tp)
        self:Refresh()
        return fy + cp
    end
    function c:Refresh()
        if not self.rect then return end
        local r, on = self.rect, live(self)
        local a = strength(self)
        local col = o.get()
        drawCool(self, {
            item("swatch", r.x, r.y, r.sw, r.h, "swatch", a, "BACKGROUND", 1),
            item("field", r.x + r.sw + 2, r.y, r.w - r.sw - 2, r.h, toward("field", "hover", on and self.light or 0), a, "BACKGROUND", 0),
            item("line", r.x + r.sw + 2, r.y + r.h - 1, r.w - r.sw - 2, 1, "line", a, "ARTWORK", 0),
        }, { swatch = col })
        if not self.field:HasFocus() then self.field:SetText(Style.ToHex(col)) end
        inkText(self.field, Style.SHELL.text, a)
        self.field:EnableMouse(on)
        relabel(self, a)
    end
    return c
end

-- == Field: Embedded text field ==

-- o: label, get() -> text, set(text) at each keystroke (D15). The Embedded field with its quiet
-- bottom line, holding free text. Escape puts back the text typing began on.
function Controls.Field(parent, o)
    local c = base(parent, o, "field")
    c.label:SetText(labelOf(o))
    c.field = Controls.Edit(c.frame, "LEFT")
    c.field:SetScript("OnEscapePressed", function(self)
        local g = c.typing
        if g then gestureRevert(c, g) end
        self:ClearFocus()
    end)
    c.field:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    c.field:SetScript("OnTextChanged", function(self, user)
        local g = c.typing
        local text = self:GetText()
        if user and g and not (text == (g.input or "") and text == (o.get() or "")) then gestureSet(c, g, text) end
    end)
    c.field:SetScript("OnEditFocusGained", function() c.typing = gestureBegin(c) end)
    c.field:SetScript("OnEditFocusLost", function()
        local g = c.typing
        c.typing = nil
        if g then gestureEnd(c, g) end
        c:Refresh()
    end)
    c.hit = c.field
    hoverable(c)
    function c:Layout(x, y, w, s)
        self.s = s
        local f = self.frame
        local tp, cp = k(self, "text"), k(self, "control")
        local fx, fw, fy = field(self, w, tp)
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, fy + cp)
        placeLabel(self, w, tp, cp)
        self.rect = { x = fx, y = fy, w = fw, h = cp }
        self.field:ClearAllPoints()
        Geometry.At(self.field, f, fx + k(self, "gap"), fy, fw - 2 * k(self, "gap"), cp)
        Render.Font(self.field, self.font, tp)
        self:Refresh()
        return fy + cp
    end
    function c:Refresh()
        if not self.rect then return end
        local r, on = self.rect, live(self)
        local a = strength(self)
        drawCool(self, {
            item("field", r.x, r.y, r.w, r.h, toward("field", "hover", on and self.light or 0), a, "BACKGROUND", 0),
            item("line", r.x, r.y + r.h - 1, r.w, 1, "line", a, "ARTWORK", 0),
        })
        if not self.field:HasFocus() then self.field:SetText(o.get() or "") end
        inkText(self.field, Style.SHELL.text, a)
        self.field:EnableMouse(on)
        relabel(self, a)
    end
    return c
end

-- == List: rows to pick one from (059-J .profile-row) ==

-- o: items() gives { id, text, detail, tag } in order, get() the picked id and set(id) picks. It takes the
-- whole width; its height follows the items at the next layout. Sizes are px at scale 1.
Controls.LIST = { row = 38, gap = 5, pad = 12 }

function Controls.List(parent, o)
    local c = base(parent, { disabled = o.disabled, hidden = o.hidden }, "list")
    c.o.label, c.o.items, c.o.get, c.o.set = o.label, o.items, o.get, o.set
    c.lines = {}

    local function line(i)
        local l = c.lines[i]
        if l then return l end
        l = { hit = CreateFrame("Button", nil, c.frame) }
        l.text = Render.Text(l.hit, "GameFontHighlightSmall", Style.SHELL.text)
        l.text:SetJustifyH("LEFT")
        l.text:SetWordWrap(false)
        l.detail = Render.Text(l.hit, "GameFontHighlightSmall", Style.SHELL.muted)
        l.detail:SetJustifyH("RIGHT")
        l.hit:SetScript("OnClick", function() if live(c) and l.id ~= nil then o.set(l.id) end end)
        l.hit:SetScript("OnEnter", function() Controls.ClearForeignTip(l.hit); lightPart(c, l, true) end)
        l.hit:SetScript("OnLeave", function() lightPart(c, l, false) end)
        c.lines[i] = l
        return l
    end

    function c:Layout(x, y, w, s)
        self.s = s
        local L, f, items = Controls.LIST, self.frame, o.items()
        local rh, gap, pad = Layout.Px(L.row, s), Layout.Px(L.gap, s), Layout.Px(L.pad, s)
        local h = max(1, #items * (rh + gap) - gap)
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, h)
        self.rect = { w = w, rh = rh, gap = gap }
        for i = 1, #items do
            local l = line(i)
            l.hit:ClearAllPoints()
            Geometry.At(l.hit, f, 0, (i - 1) * (rh + gap), w, rh)
            Render.Font(l.text, self.font, k(self, "text"))
            Render.Font(l.detail, self.font, k(self, "small"))
            l.detail:ClearAllPoints()
            l.detail:SetPoint("RIGHT", l.hit, "RIGHT", -Geometry.Px(f, pad), 0)
            l.text:ClearAllPoints()
            l.text:SetPoint("LEFT", l.hit, "LEFT", Geometry.Px(f, pad), 0)
            l.text:SetPoint("RIGHT", l.detail, "LEFT", -Geometry.Px(f, pad), 0)
        end
        self:Refresh()
        return h
    end

    function c:Refresh()
        local r = self.rect
        if not r then return end
        local items, picked, list, R = o.items(), o.get(), {}, Style.SHELL.result
        for i, it in ipairs(items) do
            local l, y = self.lines[i], (i - 1) * (r.rh + r.gap)
            if not l then break end
            l.id = it[1]
            l.text:SetText(it[2])
            l.detail:SetText(it[4] and it[3] .. " \194\183 " .. it[4] or it[3])
            local on = it[1] == picked
            list[#list + 1] = item("rim" .. i, 0, y, r.w, r.rh, "listRim", 1, "BACKGROUND", 0)
            list[#list + 1] = item("fill" .. i, 1, y + 1, r.w - 2, r.rh - 2, toward("listFill", "listHover", on and 1 or l.light or 0), 1, "BACKGROUND", 1)
            if on then list[#list + 1] = item("on" .. i, 0, y, Layout.Px(2, self.s), r.rh, "accent", 1, "ARTWORK", 0) end
        end
        for i, l in ipairs(self.lines) do ns.Passage.Frame(l.hit, items[i] ~= nil) end
        drawCool(self, list, { accent = Style.Accent(), listRim = R.rim, listFill = R.fill, listHover = R.hover })
    end
    return c
end

-- == Ask ==

-- Asks under button c before what cannot be undone: yes is the words of the choice that runs run(), and Cancel stands under it.
function Controls.Ask(c, yes, run)
    Controls.Menu(c.frame, { hit = c.hit, x = 0, y = c.rect and (c.rect.y + c.rect.h) or 0, w = c.rect and c.rect.w or 160, s = c.s, font = c.font,
        choices = function() return { { "yes", yes }, { "no", "Cancel" } } end,
        set = function(v) if v == "yes" then run() end end })
end

-- == Host: a row drawn by someone else ==

-- o: build(frame) fills the frame once, when it first has its width, and fit(frame, control) draws it as it is now and returns
-- its height in the frame's units. o.label names it for the search; o.titled draws that name over it.
function Controls.Host(parent, o)
    local c = base(parent, { label = o.titled and o.label, disabled = o.disabled, hidden = o.hidden }, "host")
    c.o.label = o.label
    c.body = CreateFrame("Frame", nil, c.frame)
    if c.label then c.label:SetText(o.label) end
    function c:Layout(x, y, w, s)
        self.s = s
        local f, tp = self.frame, k(self, "text")
        local top = self.label and tp + k(self, "gap") or 0
        f:ClearAllPoints()
        Geometry.At(f, parent, x, y, w, 1)
        self.body:ClearAllPoints()
        self.body:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -Geometry.Px(f, top))
        self.body:SetWidth(Geometry.Px(f, w))
        if self.label then
            Render.Font(self.label, self.font, tp)
            placeText(self, self.label, 0, 0, tp, Style.SHELL.text)
        end
        if not self.built then
            self.built = true
            o.build(self.body)
        end
        self.w = w
        self.fit = o.fit(self.body, self)
        self.body:SetHeight(self.fit)
        local h = top + math.ceil(self.fit / Geometry.Px(f, 1))
        f:SetHeight(Geometry.Px(f, h))
        return h
    end

    -- "grown" when it needs another height, so its page is laid out again (Controls.RefreshAll).
    function c:Refresh()
        if not self.built then return end
        local a = strength(self)
        self.body:SetAlpha(a)
        if self.label then relabel(self, a) end
        if o.fit(self.body, self) ~= self.fit then return "grown" end
    end
    return c
end

-- == Described ==

-- Runs fn(...) with each maker giving a row's description, { kind, o }, in place of a control, and
-- making no frame: the search reads a page's rows this way (WorkspaceSearch.lua). each() runs for
-- every one. fn must not raise.
local describing
local function undescribed(...)
    describing = nil
    return ...
end
function Controls.Describe(each, fn, ...)
    describing = each
    return undescribed(fn(...))
end

local function still() end
for kind, name in pairs({ slider = "Slider", check = "Check", dropdown = "Dropdown", seal = "Seal", action = "Action",
    stepper = "Stepper", swatch = "Swatch", field = "Field", list = "List", section = "Section",
    note = "Note", host = "Host" }) do
    local make = Controls[name]
    Controls[name] = function(parent, o)
        if not describing then return make(parent, o) end
        describing()
        return { kind = kind, o = o, Refresh = still, Layout = still }
    end
end

-- == Rows: one column (059-J .row) ==

-- 059-J's restored row, its px x 1.2: least height, padding above and below, the gap between the
-- label and control columns, each column's least width, the control column's share beside the
-- label's 1 (1.22fr). The label column's least, 192, holds a kit label on one line; the control
-- column's is 059-J's 136 and the unit's room.
Controls.ROW = { min = 43, pad = 4, gap = 10, label = 192, control = 191, share = 1.22 }

-- A Seal with this many choices or more takes the whole row under its label (059-J
-- .row:has(.seg button:nth-of-type(4))).
Controls.ROW_SPAN = 4

-- The narrowest row, px at scale s: both columns at their least, the gap between and the card's
-- sides.
function Controls.RowNeed(s)
    local R = Controls.ROW
    local left, right = Controls.CardInset(s)
    return Layout.Px(R.label, s) + Layout.Px(R.gap, s) + Layout.Px(R.control, s) + left + right
end

-- Where the control column starts in a row w px wide, px at scale s. Extra width goes to both
-- columns in 059-J's proportion; a narrow row gives the label column its least first.
function Controls.RowSplit(w, s)
    local R = Controls.ROW
    local gap = Layout.Px(R.gap, s)
    local lw = floor((w - gap) / (1 + R.share))
    lw = max(Layout.Px(R.label, s), min(lw, w - gap - Layout.Px(R.control, s)))
    return lw + gap
end

local function spans(c)
    return c.kind == "seal" and #c.o.choices() >= Controls.ROW_SPAN
end

local function shownOf(c) return not (c.o.hidden and c.o.hidden()) end

-- Whether the card of section rows[i] has controls and none of them shows.
local function emptied(rows, i)
    local any = false
    for k = i + 1, #rows do
        local row = rows[k]
        if row.section then break end
        if row.note then return false end
        for _, c in ipairs(row.controls) do
            if c then
                if shownOf(c) then return false end
                any = true
            end
        end
    end
    return any
end

-- Lays a list of rows out down parent from y, one control to a row: label left, control right.
-- A section is a card across the width that holds the rows after it, up to the next one. Rows
-- before the first section lie in a card with no heading. A hidden control takes no row, and a card
-- whose controls are all hidden is not drawn. A row of
-- controls lays them out in turn, so the order stays. A rule, a texture of parent's own, runs under
-- each row but a card's last. items: { section = control }, { note = control } or
-- { controls = { control or false, ... } }.
-- live (a grip step) keeps each label where it is when its column, font and text are unchanged,
-- and each card as it is drawn; otherwise every label is placed again. Returns the height used.
function Controls.Grid(parent, rows, x, y, w, s, font, live)
    local R, C = Controls.ROW, Style.SHELL.card
    local pad, least = Layout.Px(R.pad, s), Layout.Px(R.min, s)
    local left, right = Controls.CardInset(s)
    local rx, rw = x + left, max(1, w - left - right)
    local split = Controls.RowSplit(rw, s)
    -- The font's file, read once a layout: a new General font places each label again.
    local file = Media.FontFile(font)
    -- A row's control is one control line tall, so its top is known before it lays out.
    local cp = Layout.Px(Style.KIT.control, s)
    local inset = floor((max(least, cp + 2 * pad) - cp) / 2)
    local rules = parent.pinnoRules or {}
    parent.pinnoRules = rules
    local n, cy, last = 0, y, nil
    local card, top, body
    local function open(c)
        card, top = c, cy
        c.frame:Show()
        c.font = font
        cy = cy + c:Layout(x, cy, w, s)
        body = cy
    end
    -- Ends the open card under its last row.
    local function close()
        if last then last:Hide() end
        last = nil
        if not card then return end
        if cy > body then cy = cy + Layout.Px(C.bottom, s) end
        card:Close(cy - top, live)
        cy = cy + Layout.Px(C.gap, s)
        card = nil
    end
    local function loose()
        if card then return end
        parent.pinnoLoose = parent.pinnoLoose or Controls.Section(parent, {})
        open(parent.pinnoLoose)
    end
    for i, row in ipairs(rows) do
        if row.section then
            close()
            if emptied(rows, i) then row.section:Away() else open(row.section) end
        elseif row.note then
            loose()
            row.note.font = font
            cy = cy + row.note:Layout(rx, cy, rw, s)
        else
            for _, c in ipairs(row.controls) do
                if c then
                    local shown = shownOf(c)
                    if c.shown == nil then c.frame:SetShown(shown) else ns.Passage.Frame(c.frame, shown) end
                    c.shown = shown
                    if shown then
                        loose()
                        c.card = card
                        c.font, c.fontFile = font, file
                        if not live then c.labelKey = nil end
                        c.split = not spans(c) and split or nil
                        local rt = c.split and inset or pad
                        local h = c:Layout(rx, cy + rt, rw, s)
                        local rh = max(least, h + 2 * pad)
                        c.rowTop, c.rowH = cy, rh
                        local want = floor((rh - h) / 2)
                        if want ~= rt then
                            c.frame:ClearAllPoints()
                            Geometry.At(c.frame, parent, rx, cy + want, rw, h)
                        end
                        cy = cy + rh
                        n = n + 1
                        -- The rule spans parent from rx, so a new width alone leaves it be.
                        local t = rules[n]
                        if not t then
                            t = Render.Solid(parent, "BACKGROUND", 0)
                            Render.Paint(t, C.row.color, C.row.alpha)
                            rules[n] = t
                        end
                        if t.x ~= rx or t.y ~= cy or t.s ~= s then
                            t.x, t.y, t.s = rx, cy, s
                            local unit = Geometry.Px(parent, 1)
                            t:ClearAllPoints()
                            t:SetPoint("TOPLEFT", parent, "TOPLEFT", rx * unit, (1 - cy) * unit)
                            t:SetPoint("BOTTOMRIGHT", parent, "TOPRIGHT", -right * unit, -cy * unit)
                        end
                        t:Show()
                        last = t
                    end
                end
            end
        end
    end
    close()
    for i = n + 1, #rules do rules[i]:Hide() end
    return cy - y
end

-- Redraws every control in rows (after a setting changed elsewhere).
-- Returns true when a control was shown, hidden or grown, so the rows need laying out again (Grid).
function Controls.RefreshAll(rows)
    local moved = false
    for _, row in ipairs(rows) do
        if row.section and row.section:Refresh() then moved = true end
        for _, c in ipairs(row.controls or {}) do
            if c then
                local shown = shownOf(c)
                if c.shown ~= nil and shown ~= c.shown then moved = true end
                c.frame:SetShown(shown)
                if shown and c:Refresh() == "grown" then moved = true end
            end
        end
    end
    return moved
end
