-- The meter's hover breakdown as a PenUltimate UI window: the hovered player's spells (and targets,
-- for damage done) beside their row. Daylight UI works out the list (Daylight.Meter.HoverData);
-- PenUltimate UI draws it with the meter window's body, content sizes, local scale and look.
-- When the list cannot be read, Daylight UI's own popup shows instead.
--
-- Names and amounts may be secret in a fight. They go to bars and font strings only; shares
-- show only while every amount is plain.

local _, ns = ...
if not ns.ready then return end

local Daylight, Panel, Layout, Style, Render, Geometry, Construct =
    ns.Daylight, ns.Panel, ns.Layout, ns.Style, ns.Render, ns.Geometry, ns.Construct

local Hover = {}
ns.MeterHover = Hover

Hover.GAP = 6       -- px between the meter window and the popup, at the meter's scale 1
Hover.WIDTH = 240   -- Daylight UI units, when its own popup width cannot be read
Hover.SUB_GAP = 4   -- px under the mode line, at the meter's scale 1

local p             -- the panel, made on first use
local shown         -- { inst, r }: the window and row the popup is for
local via           -- "puui" or "daylight": whose popup is up
local laidKey       -- the sizes the panel was last laid out at
local fades = 0     -- counts fades, so a show cancels the hide of an earlier fade-out

-- What the last draw showed, for the meter-hover probe.
Hover.last = nil

local function isSecret(v)
    local f = rawget(_G, "issecretvalue")
    return f ~= nil and f(v) == true
end

local function plainNumber(v) return type(v) == "number" and not isSecret(v) end

local function build()
    p = Panel.New({ name = "PenUltimateUIMeterHover", title = "", preset = Construct.PANEL.preset, noDrag = true })
    local f = p.frame
    f:SetFrameStrata("TOOLTIP")
    f:EnableMouse(false)
    p.total = Render.Text(f, "GameFontHighlightSmall", Style.PANEL.text)
    p.total:SetJustifyH("RIGHT")
    p.sub = Render.Text(p.content, "GameFontHighlightSmall", Style.PANEL.dim)
    p.head = Render.Text(p.content, "GameFontHighlightSmall", Style.PANEL.dim)
    p.hint = Render.Text(p.content, "GameFontHighlightSmall", Style.PANEL.dim)
    for _, fs in ipairs({ p.sub, p.head, p.hint }) do
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
    end
    p.head:SetText("Targets")
    f:Hide()
end

-- A text line of the content, y px down, full width.
local function line(fs, y, h)
    fs:ClearAllPoints()
    Geometry.At(fs, p.content, 0, y, p.w - 2 * p.o.pad, h)
end

-- Left of the meter window, or right of it when the screen has no room on the left; the
-- top lines up with the row's top, above a Thin Track bar by its lift. Clamping keeps the
-- bottom on screen.
local function place(inst, r)
    local f, mp = p.frame, inst.p
    local out = mp.o.pad + Layout.Px(Hover.GAP, Layout.Scale(mp.frame))
    local up = Geometry.Px(f, r.lift or 0)
    local left = Geometry.ScreenRect(mp.frame)
    f:ClearAllPoints()
    if left and left < p.w + out - mp.o.pad then
        f:SetPoint("TOPLEFT", r.bar, "TOPRIGHT", Geometry.Px(f, out), up)
        return "right"
    end
    f:SetPoint("TOPRIGHT", r.bar, "TOPLEFT", -Geometry.Px(f, out), up)
    return "left"
end

-- Row i: bar amount of top in color c (or its gradient stops), name and value text.
local function fill(i, amount, top, c, name, value, tc, stops)
    Panel.SetRow(p, i, amount, top, nil, nil, c, stops, tc)
    local r = p.rows[i]
    r.name:SetText(name)
    r.value:SetText(value)
end

local function draw(inst, r, data)
    local Meter, st = ns.Meter, inst.store
    if not p then build() end

    -- The meter window's content sizes and look, at its local scale.
    local s = Layout.Scale(inst.p.frame)
    local o = Meter.SizesFor(st, s)

    -- A transient foreground popup draws an opaque body so the windows under it do not show
    -- through. Overall opacity still applies (ledger 1.9z).

    o.background = o.overall or 1
    o.outline = Meter.BarOutline(st)
    local g = Meter.BodyFrame(st, s)
    o.w = Layout.Px((data.width or Hover.WIDTH) * Layout.PxPerUnit(), s)
    local text = o.textSize + 4
    local step = o.rowHeight + o.rowGap
    local spells, targets = data.spells, data.targets
    local n = data.reason and 1 or #spells
    local rowsAt = text + Layout.Px(Hover.SUB_GAP, s)
    local headAt = rowsAt + n * step + 2
    local targetsAt = #targets > 0 and headAt + text or headAt
    local hintAt = targetsAt + #targets * step + 2
    o.h = (g and g.contentTop or Construct.PanelTop(o.preset, o)) + hintAt + text + o.pad

    -- A window's own settings always change the key (Meter.LookKey).

    local key = Meter.LookKey(o, s) .. Meter.BodyKey(st)
    if key ~= laidKey then
        laidKey = key
        local band = Panel.DrawBody(p, setmetatable({ ["body.on"] = true, ["body.alpha"] = 1 }, { __index = st }), s, o, g)
        p.total:SetParent(p.ink)
        Render.Font(p.total, o.titleFont, o.titleSize)
        p.total:ClearAllPoints()
        p.total:SetPoint("RIGHT", p.frame, "TOPRIGHT", -Geometry.Px(p.frame, o.pad + 2), -Geometry.Px(p.frame, band.h / 2))
        p.title:SetPoint("RIGHT", p.total, "LEFT", -Geometry.Px(p.frame, o.pad), 0)
        p.title:SetWordWrap(false)
        p.title:SetJustifyH("LEFT")
        for _, fs in ipairs({ p.sub, p.head, p.hint }) do Render.Font(fs, o.font, o.textSize) end
    end
    line(p.sub, 0, text)
    line(p.head, headAt, text)
    line(p.hint, hintAt, text)

    -- The popup's own texts take Overall; its rows take it through their ink.

    for _, fs in ipairs({ p.title, p.total, p.sub, p.head, p.hint }) do fs:SetAlpha(o.overall or 1) end

    -- Header: the player as their row names them (rank when the window shows it) in their
    -- class color, their total at the right.
    Meter.NameText(p.title, st, r.rank, r.row and r.row.name)
    Render.TextColor(p.title, Style.ClassTextColor(data.class))
    local total = data.total
    if type(total) == "nil" then total = 0 end
    p.total:SetText(Meter.Number(st, total))
    local fight = data.fight
    if type(fight) == "nil" then fight = "" end
    p.sub:SetFormattedText("%s  ·  %s", Meter.ModeName(data.mode), fight)
    p.hint:SetFormattedText("%s: details  ·  %s: report", Style.AccentText("Click"), Style.AccentText("Shift-click"))

    -- Spells: the spell's icon (none for a secret spell), bars against the first (the biggest;
    -- a death's hits against the biggest plain hit), each in its own color; shares while every
    -- amount is plain.
    local barColor, stops, textColor = Meter.RowColors(st, data.class, inst.id)
    local top = 1
    if data.reason then
        Panel.RowIcon(p, 1, false)
        Panel.RowAt(p, 1, rowsAt)
        fill(1, 0, 1, Style.PANEL.dim, data.reason, "", Style.PANEL.dim)
    else
        if n > 0 then top = spells[1].amount end
        local sum = not data.death and Meter.PlainTotal(spells) or nil
        if data.death then
            for i = 2, n do
                local a = spells[i].amount
                if plainNumber(a) and plainNumber(top) and a > top then top = a end
            end
        end
        for i, sp in ipairs(spells) do
            Panel.RowIcon(p, i, true, sp.icon)
            Panel.RowAt(p, i, rowsAt + (i - 1) * step)
            local value = Meter.Number(st, sp.amount)
            if sum and sum > 0 then value = string.format("%s (%d%%)", value, math.floor(100 * sp.amount / sum + 0.5)) end
            fill(i, sp.amount, top, data.colors[i] or barColor, sp.name, value, textColor, not data.colors[i] and stops or nil)
        end
    end

    -- Targets, in the player's own bar color or gradient.
    p.head:SetShown(#targets > 0)
    local ttop, tsum = 1, Meter.PlainTotal(targets)
    if #targets > 0 then ttop = targets[1].amount end
    for i, t in ipairs(targets) do
        Panel.RowIcon(p, n + i, false)
        Panel.RowAt(p, n + i, targetsAt + (i - 1) * step)
        local value = Meter.Number(st, t.amount)
        if tsum and tsum > 0 then value = string.format("%s (%d%%)", value, math.floor(100 * t.amount / tsum + 0.5)) end
        fill(n + i, t.amount, ttop, barColor, t.name, value, textColor, stops)
    end
    Panel.HideRowsFrom(p, n + #targets)

    local side = place(inst, r)

    -- Fades in from where it is: moving between rows keeps it up, a fade-out reverses.
    fades = fades + 1
    if not p.frame:IsShown() then
        p.frame:SetAlpha(0)
        p.frame:Show()
    end
    Daylight.Fade(p.frame, 1, "FAST")
    Hover.last = { window = inst.id, rank = r.rank, mode = data.mode, spells = #spells, targets = #targets, reason = data.reason,
        death = data.death == true, secret = isSecret(top),
        side = side, w = p.w, h = p.h, scale = s }
end

-- Fades the popup out and hides it after; now hides it at once (Daylight UI's popup takes
-- its place).
local function hideOwn(now)
    if not (p and p.frame:IsShown()) then return end
    fades = fades + 1
    if now then p.frame:Hide() return end
    local mine = fades
    Daylight.Fade(p.frame, 0, "FAST")
    C_Timer.After(Daylight.Speed("FAST"), function()
        if fades == mine then p.frame:Hide() end
    end)
end

-- Shows the breakdown for row r of meter window inst.
function Hover.Show(inst, r)
    shown = { inst = inst, r = r }
    Hover.Refresh(inst)
end

-- Draws the open breakdown again from the data (the meter's redraw calls this), or hides it
-- when its row or window is gone. inst: only when the popup belongs to that window.
function Hover.Refresh(inst)
    if not shown or (inst and shown.inst ~= inst) then return end
    local w, r = shown.inst, shown.r
    if not (w.p and w.p.frame:IsShown() and r.rank and r.bar:IsShown()) then return Hover.Hide() end
    local data = Daylight.Meter.HoverData(w.id, r.rank)
    if data == nil then
        -- Daylight UI's own popup: shown once, then refreshed.
        hideOwn(true)
        local again = via == "daylight"
        via = "daylight"
        Hover.last = { window = w.id, rank = r.rank, via = "daylight" }
        Daylight.Meter.Hover(w.id, r.bar, r.rank, again)
        return
    end
    if via == "daylight" then Daylight.Meter.Hover(w.id, nil, nil) end
    if data == false then
        -- Daylight UI would show nothing for this row either.
        via = nil
        hideOwn()
        return
    end
    via = "puui"
    draw(w, r, data)
    Hover.last.via = "puui"
end

-- Hides the breakdown, whoever's it is. inst: only when it belongs to that window.
function Hover.Hide(inst)
    if inst and shown and shown.inst ~= inst then return end
    if via == "daylight" and shown then Daylight.Meter.Hover(shown.inst.id, nil, nil) end
    shown, via = nil, nil
    hideOwn()
end

function Hover.Shown() return via ~= nil and via or nil end
function Hover.Panel() return p end
